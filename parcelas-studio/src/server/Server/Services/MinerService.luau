-- Mineros, acompañantes y ayudantes especiales con broca y mochila independiente.
-- La animación nunca decide cuánto se cobra. El servidor conserva los lotes.
-- Tienda de robots (RobotShop): remoto RobotWork (RemoteFunction) con "State" (estado de la
-- tienda), "Upgrade" (mejorar con monedas), "Work" ({ id, where = "conmigo" | "mejor" | zona }) y las de la mina
-- privada: "Enviar" ({ id }), "Recoger" ({ id }, o {} para todos) y "Mejores". RobotState (RemoteEvent) lleva lo que
-- enseña la tienda (MinerService.state).
-- La compra sigue en GameService (Request "BuyMiner").
--
-- API para el combate (la usa CombatService; MinerService no reparte daño a enemigos):
--   getFollowers(player)              -> { { id, model, power }, ... }
--   followerDps(player)               -> daño por segundo de todos los acompañantes
--   setCombatTarget(player, model, onHit) -> dejan de picar y van a por ese modelo;
--        onHit(id, power, model) es opcional y se llama en cada golpe. nil = terminar.
--   setSpectating(player, true, posición) -> se apartan en semicírculo y miran el choque.
--   setSpectating(player, false)      -> vuelven a lo suyo.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Formulas = require(Shared.Formulas)
local Models = require(Shared.Models)
local Miners = require(Shared.Config.Miners)
local Fields = require(Shared.Config.Fields)
local Products = require(Shared.Config.Products)
local LuckyBlock = require(Shared.Config.LuckyBlock)
local Packs = require(Shared.Config.MochilasRobots)
local Brainbots = require(Shared.Config.Brainbots)
local Zonas = require(Shared.Zonas)
local Parcelas = require(Shared.Config.Parcelas)
local RobotWork = require(Shared.RobotWork)
local Compra = require(Shared.Compra)
local NumberFormat = require(Shared.NumberFormat)

local DataService = require(script.Parent.DataService)
local MapService = require(script.Parent.MapService)
local PlotService = require(script.Parent.PlotService)
local GameService = require(script.Parent.GameService)
local MechanicsService = require(script.Parent.MechanicsService)
local MissionService = require(script.Parent.MissionService)
local Sales = require(script.Parent.VentaRobotsService)

local ORES_PER_ROCK = 4  -- media de minerales por roca (3 a 5)
local MINE_SPEED = 13    -- studs por segundo en la mina
local ESCORT_SPEED = 36  -- más que el jugador, para no quedarse atrás
local WORK_RANGE = 42    -- distancia al jugador a la que buscan rocas
local SNAP_DISTANCE = 140 -- si se quedan más lejos, aparecen a su lado
local SPECTATE_RADIUS = 18
local TICK = 1 / 20
local SYNC_EVERY = 0.3   -- como mucho, un aviso de monedas cada 0,3 s
local RATE_EVERY = 5     -- cada cuánto se rehace la cuenta de lo que sacan las minas
local STATE_EVERY = 2    -- cada cuánto se mira si ha cambiado lo que enseña la tienda
local REQUEST_GAP = 0.15 -- entre dos peticiones de la tienda del mismo jugador
local FLAT = Vector3.new(1, 0, 1)
local WITH_ME = "conmigo"
local BEST = "mejor" -- su mejor mina, y la siguiente en cuanto se abra

local MinerService = {}
local folder
-- [Player] = { list = robots, groundY, target, onHit, focus, dirty, crews, rates, carry, byKey, byPlace, turn, nextRate }
-- robot = { id, interval, model, escort, slot, place, plot, home, position, target, nextHit, phase }
--   place = dónde gana (zona o "privada"); home = su sitio allí (CFrame mirando a la roca)
--   plot = la mina del valle en la que se le ve (nil si está en una parcela)
local squads = {}
local remotes = {} -- RobotWork y RobotState (se crean al arrancar GameService)
local shown = {} -- [Player] = firma de lo último que se mandó a la tienda
local lastAsk = {} -- [Player] = os.clock() de su última petición
local rng = Random.new()

local function clearSquad(player)
	local squad = squads[player]
	if squad then
		for _, miner in squad.list do
			miner.model:Destroy()
		end
		squads[player] = nil
	end
end

local function forget(player)
	clearSquad(player)
	shown[player], lastAsk[player] = nil, nil
end

local function rootOf(player)
	return player.Character and player.Character:FindFirstChild("HumanoidRootPart")
end

-- Sitio de cada acompañante: filas de tres detrás del jugador.
local function formation(root, groundY, miner)
	local row, column = math.floor((miner.slot - 1) / 3), (miner.slot - 1) % 3 - 1
	local look = root.CFrame.LookVector * FLAT
	look = look.Magnitude > 0.1 and look.Unit or -Vector3.zAxis
	local side = look:Cross(Vector3.yAxis)
	local at = root.Position - look * (7 + row * 4.5) + side * column * 5
	return Vector3.new(at.X, groundY + Models.MINER_HEIGHT[miner.id], at.Z), look
end

-- Suelo bajo un punto (las bocas de mina están en el terreno del mapa). Sin suelo, el punto tal cual.
local rayParams
local function ground(at: Vector3): (Vector3, boolean)
	local ok, hit = pcall(function()
		if not rayParams then
			rayParams = RaycastParams.new()
			rayParams.FilterType = Enum.RaycastFilterType.Exclude
		end
		local ignore = { folder }
		for _, other in Players:GetPlayers() do
			if other.Character then
				table.insert(ignore, other.Character)
			end
		end
		rayParams.FilterDescendantsInstances = ignore
		-- Desde poco más arriba: en las cuevas hay techo (mapa/4-cuevas.luau).
		return workspace:Raycast(at + Vector3.new(0, 18, 0), Vector3.new(0, -98, 0), rayParams)
	end)
	if ok and hit then
		return hit.Position, true
	end
	return at, false
end

-- Sitios al fondo de cada parcela (modo parcelas), calculados una vez por zona.
local parcelSpots = {}
local function spotsOf(field): { Vector3 }
	if not parcelSpots[field.id] then
		local map = workspace:FindFirstChild("Map")
		local caves = map and map:FindFirstChild("Cuevas")
		local cave = caves and caves:FindFirstChild("Cueva_" .. field.id)
		local point = cave and cave:FindFirstChild("PuntoRobots", true) -- su galería, en la orilla: el pozo se hunde
		parcelSpots[field.id] = if point then Parcelas.gallerySpots(point.CFrame) else Parcelas.robotSpots(field, function(x, z)
			local at, found = ground(Vector3.new(x, field.center.Y, z))
			return if found then at.Y else nil
		end)
	end
	return parcelSpots[field.id]
end

-- Sitio del robot número k de una mina de zona: en la boca de sus cuevas, mirando hacia dentro.
-- Se reparten entre las cuevas de la zona (Zonas.mines); en las zonas cuadradas, junto a su centro.
local function zoneSpot(zone: number, k: number, id: string): CFrame
	local field = Fields[math.clamp(zone, 1, #Fields)]
	local mines = Zonas.mines(field)
	local at, look
	if #mines > 0 then
		local mine = mines[(k - 1) % #mines + 1]
		local n = math.floor((k - 1) / #mines)
		local side = mine.out:Cross(Vector3.yAxis)
		at = mine.mouth - mine.out * (8 + math.floor(n / 3) * 4.5) + side * ((n % 3) - 1) * 5
		look = -mine.out
	elseif Parcelas.ON then
		-- Modo parcelas: en fila al fondo de la parcela (lejos de la puerta), picando el montón de
		-- mineral de los robots (ParcelasHorno lo pone ahí). No pican las rocas de los jugadores.
		local spots = spotsOf(field)
		at = if #spots > 0 then spots[(k - 1) % #spots + 1] else field.center
		look = Vector3.new(if field.entry == "W" then 1 else -1, 0, 0)
	else
		at = field.center + Vector3.new(-12 + ((k - 1) % 5) * 6, 0, -30 - math.floor((k - 1) / 5) * 4.5)
		look = -Vector3.zAxis
	end
	at = (ground(at))
	at = Vector3.new(at.X, at.Y + Models.MINER_HEIGHT[id], at.Z)
	return CFrame.lookAt(at, at + look)
end

-- Sitio del robot número k en la mina privada: en fila en el patio, de cara al fondo, con su veta delante.
local MINE_ROW = { -5, 5, -15, 15 }
local function mineSpot(plot, k: number, id: string): CFrame
	local x = MINE_ROW[(k - 1) % #MINE_ROW + 1]
	return plot.cf * CFrame.new(x, MapService.PLOT_FLOOR + Models.MINER_HEIGHT[id], 6) * CFrame.Angles(0, math.pi, 0)
end

local function attach(squad, data, miner, n)
	local key = Packs.key(miner.id, n)
	miner.key = key
	miner.units = Packs.load(Packs.state(data), key)
	miner.model:SetAttribute("Reparto", key)
	miner.model:SetAttribute("Capacidad", Packs.CAPACITY)
	miner.model:SetAttribute("Carga", miner.units)
	squad.byKey[key] = miner
	if not miner.escort then
		squad.byPlace[miner.place] = squad.byPlace[miner.place] or {}
		table.insert(squad.byPlace[miner.place], miner)
	end
	table.insert(squad.list, miner)
end

-- Pone en el mundo los robots que tiene ahora. Los que siguen en el mismo sitio no se tocan: ni parpadean ni pierden
-- el viaje a vender que llevaban. fresh = rehacerlos todos (han llegado las piezas talladas).
local function rebuildSquad(player, fresh: boolean?)
	local old = squads[player]
	local data = DataService.get(player)
	if not data or fresh then
		clearSquad(player)
	end
	if not data then
		return
	end
	local mine = PlotService.get(player) -- su mina del valle, si le ha tocado una
	local root = rootOf(player)
	local squad = {
		list = {}, groundY = root and root.Position.Y - 3 or 0, target = old and old.target, onHit = old and old.onHit, focus = old and old.focus,
		carry = old and old.carry or {}, rates = {}, crews = RobotWork.crews(data), nextRate = 0,
		owed = old and old.owed or {}, ores = old and old.ores or {}, -- por mochila: lo ganado sin guardar y cuándo toca guardar
		byKey = {}, byPlace = {}, turn = old and old.turn or {},
	}
	local inside = RobotWork.inside(data)
	local extra = RobotWork.helper(data)
	-- Quién va dónde: los que siguen en el mismo sitio se quedan con su hueco y los demás ocupan el primero libre.
	local rows, busy, kept = {}, {}, {}
	local function add(id: string, n: number, def, escort: boolean, place: any, plot: any, spot: any)
		busy[spot] = busy[spot] or {}
		local row = { id = id, n = n, def = def, escort = escort, place = place, plot = plot, spot = spot }
		local was = old and not fresh and old.byKey[Packs.key(id, n)]
		if was and was.model.Parent and was.escort == escort and was.place == place and was.plot == plot and was.spot == spot then
			row.same, kept[was], busy[spot][was.k] = was, true, true
		end
		table.insert(rows, row)
	end
	for _, def in Formulas.ownedDefs(data) do
		for n = 1, data.miners[def.id] or 0 do
			local site = RobotWork.siteOf(data, def.id, n, inside)
			local escort = site == WITH_ME
			local place = if escort then RobotWork.placeOf(data, def.id) else site
			local plot = if place == RobotWork.PRIVATE and mine then mine.plot else nil
			-- Los que te acompañan vuelven al suyo cuando vas en mecha. Sin mina libre en el valle, los enviados se
			-- ven en su parcela.
			add(def.id, n, def, escort, place, plot, if place == RobotWork.PRIVATE and not plot then RobotWork.placeOf(data, def.id) else place)
		end
	end
	if extra then -- un especial, siempre en su propia veta: no es una montura ni escolta
		add(extra.id, 1, nil, false, extra.zone, nil, extra.zone)
		squad.helper, squad.helperZone = extra.id, extra.zone
	end
	local escorts = 0
	for _, row in rows do
		if row.escort then
			escorts += 1
		end
		if row.same then
			row.same.slot = if row.escort then escorts else nil
			attach(squad, data, row.same, row.n)
			continue
		end
		local id, k = row.id, 1
		while busy[row.spot][k] do
			k += 1
		end
		busy[row.spot][k] = true
		local tall = Models.MINER_HEIGHT[id]
		local home = if row.plot then mineSpot(row.plot, k, id) else zoneSpot(row.spot, k, id)
		local miner = {
			id = id, interval = if row.def then row.def.interval else extra.interval, escort = row.escort, nextHit = 0, phase = math.random() * 6,
			place = row.place, plot = row.plot, spot = row.spot, k = k, home = home, position = home.Position,
		}
		if row.escort then
			miner.slot = escorts
			if root then
				miner.position = formation(root, squad.groundY, miner)
			end
		elseif old and not fresh and row.plot then -- recién enviado: entra andando por la puerta
			local x = math.clamp(row.plot.cf:PointToObjectSpace(home.Position).X, -6, 6)
			miner.position = (row.plot.cf * CFrame.new(x, MapService.PLOT_FLOOR + tall, -21)).Position
			miner.arriving = true
		end
		local model = Models.miner(id)
		miner.model = model
		model:SetAttribute("OwnerId", player.UserId)
		model:SetAttribute("Escort", row.escort)
		model:SetAttribute("Mina", if type(row.place) == "number" then row.place else 0)
		model:SetAttribute("Privada", if row.place == RobotWork.PRIVATE then true else nil)
		model:SetAttribute("Llega", miner.arriving)
		model:SetAttribute("Caracter", RobotWork.caracter(Packs.key(id, row.n)))
		if row.def then
			model:SetAttribute("Oficio", row.def.role)
		else
			model:SetAttribute("Especial", data.brainbots.active)
		end
		if not row.escort then
			model:SetAttribute("Banco", home)
			model:SetAttribute("AlturaBanco", tall)
			model:SetAttribute("Polvo", Fields[RobotWork.zoneOf(data, row.place)].rocks[1].color)
		end
		model:PivotTo(home.Rotation + miner.position)
		attach(squad, data, miner, row.n)
		model.Parent = folder
	end
	for _, miner in old and not fresh and old.list or {} do
		if not kept[miner] then
			miner.model:Destroy()
		end
	end
	squads[player] = squad
end

local function nearestRock(rocks, position, taken, around, range)
	local best, bestDist = nil, math.huge
	for _, rock in rocks do
		if not taken[rock] and rock:HasTag("Rock") and (not around or (rock.Position - around).Magnitude < range) then
			local dist = (rock.Position - position).Magnitude
			if dist < bestDist then
				best, bestDist = rock, dist
			end
		end
	end
	return best
end

-- Lo que hace el robot, para que el cliente lo anime (StarterPlayerScripts.Robots):
-- "pica", "lucha", "mira" o "anda". Solo se escribe cuando cambia.
local function setState(miner, state)
	if miner.state ~= state then
		miner.state = state
		miner.model:SetAttribute("Estado", state)
	end
end

-- Suma uno a un contador del modelo: "Golpes" (cada golpe) o "Rotas" (roca rota: lo celebra).
local function count(miner, name)
	miner.model:SetAttribute(name, (miner.model:GetAttribute(name) or 0) + 1)
end

-- Mueve el robot hacia goal mirando a look; push lo adelanta un poco al dar un golpe.
local function move(miner, goal, look, speed, dt, now, push, hop)
	local offset = goal - miner.position
	local distance = offset.Magnitude
	if distance > 0 then
		miner.position += offset.Unit * math.min(distance, speed * dt)
	end
	if distance > 2 then
		local flat = offset * FLAT
		look = flat.Magnitude > 0.5 and flat.Unit or look
	end
	-- El balanceo al andar lo pone el cliente; aquí solo los saltitos de animar.
	local bob = Vector3.new(0, hop and math.abs(math.sin(now * 7 + miner.phase)) * 0.9 or 0, 0)
	local at = miner.position + bob + look * (push or 0)
	local root = miner.model.PrimaryPart
	local turn = root.CFrame.Rotation:Lerp(CFrame.lookAt(at, at + look).Rotation, math.min(dt * 10, 1))
	root.CFrame = CFrame.new(at) * turn
	return distance
end

local function ready(miner, now)
	if now < miner.nextHit then
		return false
	end
	miner.nextHit = now + miner.interval
	return true
end

local function displayLoad(miner, units, phase)
	if miner.units ~= units then
		miner.units = units
		miner.model:SetAttribute("Carga", units)
	end
	if miner.phaseSale ~= phase then
		miner.phaseSale = phase
		miner.model:SetAttribute("Venta", phase)
	end
end

-- Pica la roca miner.target. Devuelve false si no tiene.
local function drillRock(player, squad, miner, data, baseY, speed, now, dt)
	local rock = miner.target
	if not rock then
		return false
	end
	local side = (miner.position - rock.Position) * FLAT
	side = side.Magnitude > 0.1 and side.Unit or Vector3.xAxis
	local goal
	local reach = miner.model:GetAttribute("Alcance") or 2.4 -- del centro a la punta de la broca
	if Models.isFlyer(miner.id) then -- su broca mira hacia abajo: taladra desde arriba
		goal = Vector3.new(rock.Position.X, baseY + rock:GetAttribute("Height") + reach - 0.7, rock.Position.Z) + side * 0.5
	else
		goal = rock.Position + side * (rock:GetAttribute("Radius") + reach - 0.8)
		goal = Vector3.new(goal.X, baseY + Models.MINER_HEIGHT[miner.id], goal.Z)
	end
	local push = 0
	if (goal - miner.position).Magnitude < 1.5 and ready(miner, now) then
		push = 0.3
		local power = Formulas.minerPower(data, miner.id)
		local robot = Formulas.minerDef(miner.id)
		if robot.role == "especialista" and rock:GetAttribute("FieldId") == robot.zone and not rock:GetAttribute("OwnerId") then
			power *= 3 -- los especialistas, en su zona, triple
		end
		if miner.dust ~= rock.Color then
			miner.dust = rock.Color
			miner.model:SetAttribute("Polvo", rock.Color)
		end
		count(miner, "Golpes")
		local def, value = GameService.damageRock(rock, power, player)
		if def then
			miner.target = nil
			count(miner, "Rotas")
			data.rocksBroken += 1
			if rock:GetAttribute("OwnerId") then
				MissionService.event(player, data, "mine", { amount = 1 })
			end
			if rock:GetAttribute("Giant") then -- la geoda gigante reparte su propio premio
				MechanicsService.broken(player, data, rock, def, value)
			else
				Sales.deposit(player, data, def, value, ORES_PER_ROCK, miner.key)
				miner.model:SetAttribute("Mena", def.color)
				displayLoad(miner, Packs.load(data.silo, miner.key), nil)
			end
			squad.dirty = squad.dirty or now
		end
	end
	setState(miner, "pica")
	move(miner, goal, -side, speed, dt, now, push)
	return true
end

------------------------------------------------------------------ EL PASEO A VENDER
-- Cada mochila recorre un trayecto hasta un puesto existente de su propia
-- parcela. Los acompañantes parten del punto en el que acabaron de picar: si es
-- otra altura (el fondo del pozo), van por su túnel, se hunden taladrando y
-- asoman junto al puesto. Así nunca suben por el aire ni venden sin que se vea.
local TUNNEL = 7 -- lo que se hunde bajo el suelo
local function pathToStall(miner)
	local home = miner.position
	local field = not miner.escort and type(miner.place) == "number" and Fields[miner.place]
	local best, length, counter, tunnel
	for _, point in MapService.sellPoints do
		local offset = (point.Position - (field and field.center or home)) * FLAT
		if point.Parent and offset.Magnitude < 105 and math.abs(point.Position.Y - home.Y) >= 14 then
			if not best or (tunnel and offset.Magnitude < tunnel) then
				local front = point.Position + point.CFrame.LookVector * FLAT * 4.5
				local floor, found = ground(front)
				local stop = Vector3.new(front.X, (if found then floor.Y else point.Position.Y - point.Size.Y / 2) + Models.MINER_HEIGHT[miner.id], front.Z)
				local down = Vector3.new(0, TUNNEL, 0)
				best, length, counter, tunnel = { home, home - down, stop - down, stop }, 2 * TUNNEL, point, offset.Magnitude
			end
		elseif point.Parent and offset.Magnitude < 105 then
			local front = point.Position + point.CFrame.LookVector * FLAT * 4.5
			local stop = Vector3.new(front.X, home.Y, front.Z)
			local corner = if math.abs(point.CFrame.LookVector.Z) > .5
				then Vector3.new(home.X, home.Y, front.Z) else Vector3.new(front.X, home.Y, home.Z)
			local total = (corner - home).Magnitude + (stop - corner).Magnitude
			if not best or tunnel or total < length then -- a pie manda sobre el túnel
				best, length, counter, tunnel = { home, corner, stop }, total, point, nil
			end
		end
	end
	return best, length, counter, tunnel ~= nil
end

-- De la mina privada se sale por la puerta y se vende en su puesto, que está al lado. El suelo de fuera está a la
-- altura del centro de la mina (el patio, PLOT_FLOOR más arriba) y el del puesto, a la de su mostrador.
local function pathFromMine(miner, plot)
	local gate = (plot.cf * CFrame.new(0, 0, -28)).Position
	local counter, near = nil, 40
	for _, point in MapService.sellPoints do
		local away = ((point.Position - gate) * FLAT).Magnitude
		if point.Parent and away < near then
			counter, near = point, away
		end
	end
	if not counter then return nil end
	local front = counter.Position + counter.CFrame.LookVector * FLAT * 4.5
	local tall = Models.MINER_HEIGHT[miner.id]
	local stop = Vector3.new(front.X, counter.Position.Y - counter.Size.Y / 2 + tall, front.Z)
	local x = math.clamp(plot.cf:PointToObjectSpace(front).X, -6, 6) -- por el hueco de la puerta
	local before = (plot.cf * CFrame.new(x, MapService.PLOT_FLOOR + tall, -19)).Position
	local after = (plot.cf * CFrame.new(x, tall, -28)).Position
	local path = { miner.position, before, after, stop }
	local length = 0
	for i = 1, #path - 1 do length += (path[i + 1] - path[i]).Magnitude end
	return path, length, counter, false
end

local function route(player, data, key)
	local squad = squads[player]
	local miner = squad and squad.byKey[key]
	if not miner or not miner.model.Parent then return nil end
	local path, length, counter, tunnel
	if miner.plot then
		path, length, counter, tunnel = pathFromMine(miner, miner.plot)
	else
		path, length, counter, tunnel = pathToStall(miner)
	end
	if not path then return nil end
	miner.target = nil
	miner.courier = { path = path, length = length, look = (counter.Position - path[#path]) * FLAT, skip = if tunnel then 2 else nil }
	return length / Packs.SPEED, counter.Position
end

-- skip = tramo que va bajo tierra: no cuenta distancia ni se ve.
local function along(path, distance, skip)
	for i = 1, #path - 1 do
		if i == skip then continue end
		local leg = path[i + 1] - path[i]
		if distance <= leg.Magnitude then
			return path[i] + (if leg.Magnitude > 0 then leg.Unit * distance else Vector3.zero), leg
		end
		distance -= leg.Magnitude
	end
	return path[#path], path[#path] - path[#path - 1]
end

local function walkToSell(data, miner, now, dt): boolean
	local phase, fraction, trip = Sales.trip(data, now, miner.key)
	if not phase then
		miner.courier = nil
		if miner.phaseSale then displayLoad(miner, Packs.load(data.silo, miner.key), nil) end
		return false
	end
	displayLoad(miner, if trip.paid then 0 else miner.units, phase)
	local courier = miner.courier
	if not courier then
		-- Si se reconstruye el equipo durante un viaje se respeta el cobro ya
		-- programado. En la nueva ubicación espera hasta terminar el recorrido.
		setState(miner, "mira")
		return true
	end
	local distance = if phase == "carga" then 0 elseif phase == "entrega" then courier.length elseif phase == "va" then fraction * courier.length else (1 - fraction) * courier.length
	local at, leg = along(courier.path, distance, courier.skip)
	local look = (if phase == "vuelve" then -leg else leg) * FLAT
	if phase == "entrega" then
		look = courier.look
	elseif phase == "carga" then
		look = miner.home.LookVector
	end
	look = if look.Magnitude > 0.1 then look.Unit else miner.home.LookVector
	if phase == "entrega" and trip.paid and not courier.cheered then
		courier.cheered = true
		count(miner, "Rotas") -- suelta la carga y lo celebra
	end
	setState(miner, if phase == "carga" or phase == "entrega" then "mira" else "anda")
	miner.position = at
	local root = miner.model.PrimaryPart
	local turn = root.CFrame.Rotation:Lerp(CFrame.lookAt(at, at + look).Rotation, math.min(dt * 10, 1))
	root.CFrame = CFrame.new(at) * turn
	return true
end

-- Robot en la boca de una mina de zona: va a su sitio y pica (solo se ve; lo que saca lo cuenta
-- mineZones). Quieto en su sitio no se mueve la pieza en cada paso: solo al dar un golpe.
local function workAtZone(squad, miner, now, dt)
	local goal = miner.home.Position
	local look = miner.home.LookVector
	if (goal - miner.position).Magnitude > 0.05 or miner.pushed then
		miner.pushed = nil
		setState(miner, "anda")
		move(miner, goal, look, MINE_SPEED * 2, dt, now)
		if (goal - miner.position).Magnitude > 0.05 then
			return
		end
	end
	if miner.arriving then
		miner.arriving = nil
		miner.model:SetAttribute("Llega", nil)
	end
	if miner.escort then
		setState(miner, "mira")
		return
	end
	setState(miner, "pica")
	if ready(miner, now) then
		count(miner, "Golpes")
		miner.pushed = true
		move(miner, goal, look, MINE_SPEED, dt, now, 0.3)
	end
end

-- Cada robot guarda en SU mochila lo que gana él: un mineral cada Packs.ORE segundos, con el valor justo de ese
-- rato. El tiempo de ir a vender también cuenta y se guarda al volver. Las rocas (misiones, contador) van por la
-- cuenta de siempre, RobotWork.rate, aparte: no deciden cuánto se cobra.
local function mineZones(player, squad, data, now, dt)
	local silo = Packs.state(data)
	local starting = silo.trips == 0 and silo.sold == 0 -- aún no ha vendido nada nunca
	if now >= squad.nextRate then
		squad.nextRate = now + RATE_EVERY
		local rates = {}
		for place, crew in squad.crews do
			local each = {}
			for id in crew do
				each[id] = select(2, RobotWork.rate(data, place, { [id] = 1 }))
			end
			rates[place] = { rocks = (RobotWork.rate(data, place, crew)), each = each }
		end
		squad.rates = rates
	end
	for place, rate in squad.rates do
		for _, worker in squad.byPlace[place] or {} do
			local key, each = worker.key, rate.each[worker.id] or 0
			if starting and not squad.owed[key] and next(silo.bags) == nil then
				squad.owed[key], starting = each * Packs.GIFT, false
			end
			squad.owed[key] = (squad.owed[key] or 0) + each * dt
			local due = squad.ores[key]
			if not due then
				due = now + (if silo.trips == 0 then Packs.ORE_FIRST else Packs.ORE * (0.5 + 0.5 * rng:NextNumber())) -- cada uno a su paso
				squad.ores[key] = due
			end
			if now < due or worker.phaseSale or worker.courier or worker.units >= Packs.CAPACITY then continue end
			-- En la mina privada sale mineral de cualquier parcela abierta, y solo de esas.
			local def = if place == RobotWork.PRIVATE then (RobotWork.loot(data, rng:NextNumber(), rng:NextNumber()))
				else RobotWork.pickRock(RobotWork.zoneOf(data, place), rng:NextNumber())
			local value = squad.owed[key]
			-- En la primera carga, el regalo se reparte entre los minerales que caben antes de salir.
			if silo.trips == 0 then value = math.min(value, math.max(value / 3, each * Packs.ORE)) end
			if Sales.deposit(player, data, def, value, 1, key) <= 0 then continue end
			squad.owed[key] -= value
			squad.ores[key] = now + (if silo.trips == 0 then Packs.ORE_FIRST else Packs.ORE)
			worker.model:SetAttribute("Mena", def.color)
			displayLoad(worker, Packs.load(data.silo, key), nil)
			worker.dug = (worker.dug or 0) + 1
			if worker.dug % RobotWork.ORES_PER_ROCK == 0 then
				count(worker, "Rotas") -- su veta se rompe y sale otra: solo se ve
			end
		end
		local carry = (squad.carry[place] or 0) + rate.rocks * dt
		if carry >= 1 and squad.byPlace[place] then
			local rocks = math.floor(carry)
			carry -= rocks
			data.rocksBroken += rocks
			MissionService.event(player, data, "mine", { amount = rocks })
			squad.dirty = squad.dirty or now
		end
		squad.carry[place] = carry
	end
end

local function escort(player, squad, miner, data, root, rocks, taken, now, dt)
	local goal, look = formation(root, squad.groundY, miner)
	if (miner.position - root.Position).Magnitude > SNAP_DISTANCE then
		miner.position, miner.target = goal, nil
	end

	if squad.focus then -- choque de taladros: en semicírculo, mirando y dando saltitos
		miner.target = nil
		local back = (root.Position - squad.focus) * FLAT
		back = back.Magnitude > 0.1 and back.Unit or Vector3.zAxis
		local angle = (miner.slot - (Formulas.escortCount(data) + 1) / 2) * math.rad(32)
		local out = CFrame.Angles(0, angle, 0):VectorToWorldSpace(back)
		local at = squad.focus + out * SPECTATE_RADIUS
		at = Vector3.new(at.X, squad.groundY + Models.MINER_HEIGHT[miner.id], at.Z)
		setState(miner, "mira")
		local glance = math.sin(now * 1.3 + miner.phase) * 0.5 -- de vez en cuando mira a los lados
		move(miner, at, CFrame.Angles(0, glance, 0):VectorToWorldSpace(-out), ESCORT_SPEED, dt, now, 0, true)
		return
	end

	local enemy = squad.target
	if enemy then
		miner.target = nil
		local center, size = enemy:GetBoundingBox()
		local angle = miner.slot * 2.4
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local at = center.Position + out * (math.max(size.X, size.Z) / 2 + 2)
		at = Vector3.new(at.X, squad.groundY + Models.MINER_HEIGHT[miner.id], at.Z)
		local push = 0
		if (at - miner.position).Magnitude < 3 and ready(miner, now) then
			push = 1.4
			count(miner, "Golpes")
			if squad.onHit then
				task.spawn(squad.onHit, miner.id, Formulas.minerCombatPower(data, miner.id), miner.model)
			end
		end
		setState(miner, "lucha")
		move(miner, at, -out, ESCORT_SPEED, dt, now, push)
		return
	end

	if miner.target and (miner.target.Position - root.Position).Magnitude > WORK_RANGE + 8 then
		miner.target = nil -- el jugador se ha ido: a seguirle
	end
	if not miner.target and rocks then
		miner.target = nearestRock(rocks, miner.position, taken, root.Position, WORK_RANGE)
		if miner.target then
			taken[miner.target] = true
		end
	end
	local rock = miner.target
	if not rock or not drillRock(player, squad, miner, data, rock:GetAttribute("SpawnPos").Y, ESCORT_SPEED, now, dt) then
		setState(miner, "anda")
		move(miner, goal, look, ESCORT_SPEED, dt, now)
	end
end

-- Los que pican la misma roca se reparten alrededor en vez de amontonarse (los que vuelan,
-- solo entre ellos). Mitad del ancho de cada cuerpo, en studs:
local HALF_WIDTH = { tracked = 1.4, walker = 1.5, crawler = 2.1, flyer = 1.9, big = 2.9, wheeler = 1.9, mole = 1.9 }
local function spread(list)
	for i, a in list do
		for j = i + 1, a.target and #list or 0 do
			local b = list[j]
			if b.target == a.target and Models.isFlyer(a.id) == Models.isFlyer(b.id) then
				local offset = (b.position - a.position) * FLAT
				local distance = offset.Magnitude
				local need = (HALF_WIDTH[a.model:GetAttribute("Cuerpo")] or 1.5) + (HALF_WIDTH[b.model:GetAttribute("Cuerpo")] or 1.5)
				if distance < need then
					local away = distance > 0.05 and offset.Unit or Vector3.xAxis
					local push = away * math.min((need - distance) * 0.2, 0.35)
					a.position -= push
					b.position += push
				end
			end
		end
	end
end

local elapsed = 0
local function step(dt)
	elapsed += dt
	if elapsed < TICK then
		return
	end
	local delta = elapsed
	elapsed = 0
	local now = os.clock()
	for player, squad in squads do
		local data = DataService.get(player)
		if not data then
			continue
		end
		-- Otra parcela abierta u otro sitio comprado, otros precios: la tienda no puede seguir con los de antes.
		if squad.zones ~= data.zones or squad.slots ~= data.mine.Slots then
			squad.zones, squad.slots = data.zones, data.mine.Slots
			task.spawn(MinerService.pushState, player)
		end
		local root = rootOf(player)
		local humanoid = root and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.FloorMaterial ~= Enum.Material.Air then
			squad.groundY = root.Position.Y - 3 -- no suben cuando el jugador salta
		end
		if squad.target and not squad.target:IsDescendantOf(workspace) then
			squad.target, squad.onHit = nil, nil
		end
		-- Con la partida guardándose para irse (o abierta en otro servidor) siguen moviéndose, pero ni pican ni producen:
		-- lo que sacaran aquí ya no llegaría (josemi, 25-12). Si el viaje falla, siguen donde estaban.
		local open = DataService.abierta(player)
		local rocks
		local fieldId = open and root and MapService.fieldAt(root.Position)
		local field = fieldId and Formulas.fieldUnlocked(data, fieldId) and MapService.fields[fieldId]
		local rockFolder = field and field:FindFirstChild("Rocks")
		if rockFolder then
			rocks = rockFolder:GetChildren()
		end
		local taken = {}
		for _, miner in squad.list do
			if miner.target and not (open and miner.target.Parent and miner.target:HasTag("Rock")) then
				miner.target = nil
			end
			if miner.target then
				taken[miner.target] = true
			end
		end
		-- En un mecha de combate los robots no te siguen: vuelven a su mina hasta que bajes. En el de picar, sí.
		local mode = player:GetAttribute("MecaModo")
		local parked = mode == "titan" or (mode == nil and player:GetAttribute("CombatDisabled") == true)
		for _, miner in squad.list do
			if walkToSell(data, miner, now, delta) then
				continue
			end
			if miner.units >= Packs.CAPACITY then
				setState(miner, "mira")
				continue
			end
			if miner.escort and parked and not miner.parked then
				miner.parked = true
				miner.position, miner.target = miner.home.Position, nil
			elseif miner.escort and not parked then
				miner.parked = nil
			end
			if miner.escort and not parked then
				if root then
					escort(player, squad, miner, data, root, rocks, taken, now, delta)
				end
			else
				workAtZone(squad, miner, now, delta)
			end
		end
		if open then
			mineZones(player, squad, data, now, delta)
		end
		spread(squad.list)
		if squad.dirty and now - squad.dirty > SYNC_EVERY then
			squad.dirty = nil
			GameService.sync(player)
		end
	end
end

------------------------------------------------------------------ TIENDA DE ROBOTS
-- Claves de las mochilas de los que están en la mina privada.
local function mineKeys(data): { string }
	local keys = {}
	for id, n in (RobotWork.inside(data)) do
		local with = math.min(data.followers[id] or 0, data.miners[id])
		for i = with + 1, with + n do
			table.insert(keys, Packs.key(id, i))
		end
	end
	table.sort(keys)
	return keys
end

-- Tu mina privada: si está abierta, cuántos caben y hay, lo que ganan y lo que cobrarías al recogerlos.
local function mineState(player, data, perMinute: number)
	local seats, nextZone = RobotWork.seats(data)
	local inside, used = RobotWork.inside(data)
	local crew = RobotWork.crews(data)[RobotWork.PRIVATE]
	local mina = RobotWork.mina(data)
	return {
		abierta = seats > 0, zona = RobotWork.zoneOf(data, RobotWork.PRIVATE), sitios = seats, usados = used, robots = inside,
		bonus = RobotWork.MINE_BONUS, siguiente = nextZone, libre = PlotService.get(player) ~= nil,
		porMinuto = if crew then math.floor(select(2, RobotWork.rate(data, RobotWork.PRIVATE, crew)) * perMinute) else 0,
		botin = Sales.worth(data, mineKeys(data)), viajes = mina.viajes, ganado = math.floor(mina.ganado),
	}
end

-- Lo que enseña la tienda: cada robot que se puede comprar (zonas abiertas y la siguiente, con
-- candado) o que ya tienes, con su precio, su mejora con monedas y dónde trabaja; las parcelas y la mina privada.
function MinerService.state(player, data)
	local robots = {}
	local mult = Formulas.coinMultiplier(data)
	local plain = 60 * mult * Formulas.sellBonus(data) -- lo mismo que cobra VentaRobotsService
	-- «Robots a tope» (Bloque de la Suerte): mientras dura, lo que pican vale más. Se cuenta en lo que ganan ahora, no en
	-- lo que suma una compra, que es para siempre (josemi, 25-12: producían 41 por minuto y ponía 20).
	local boost = LuckyBlock.boost(data, "robots")
	local perMinute = plain * boost
	local share = RobotWork.share(data)
	local inside = RobotWork.inside(data)
	local function add(def)
		local active, stored = data.miners[def.id] or 0, data.stored[def.id] or 0
		robots[def.id] = {
			count = active, stored = stored, followers = math.min(data.followers[def.id] or 0, active),
			level = data.minerLevels[def.id] or 0,
			power = Formulas.minerPower(data, def.id),
			price = if def.currency == "coins" then Formulas.minerPrice(def, data) else false,
			forSale = Formulas.minerForSale(data, def),
			upgrade = (active + stored > 0) and RobotWork.upgradeCost(data, def.id) or false,
			place = RobotWork.placeOf(data, def.id), mina = inside[def.id] or 0, -- los que están en la mina privada
			perMinute = math.floor((share[def.id] or 0) * perMinute), -- entre todos los de ese tipo
			each = RobotWork.each(data, def.id) * plain, -- uno solo, trabaje o no, sin el premio
		}
	end
	for _, def in Miners.list do
		local owned = (data.miners[def.id] or 0) + (data.stored[def.id] or 0) > 0
		if owned or (def.currency == "coins" and def.zone <= data.zones + 1) or (def.currency == "robux" and Products.onSale(def.id)) then
			add(def)
		end
	end
	for _, def in Formulas.ownedDefs(data) do
		if def.mutation then
			add(def)
		end
	end
	local crews = RobotWork.crews(data)
	local places, total = {}, 0
	if crews[RobotWork.PRIVATE] then
		total = select(2, RobotWork.rate(data, RobotWork.PRIVATE, crews[RobotWork.PRIVATE]))
	end
	for _, place in RobotWork.places(data) do
		local crew, robotsThere = crews[place], 0
		for _, n in crew or {} do
			robotsThere += n
		end
		local perSecond = if crew then select(2, RobotWork.rate(data, place, crew)) else 0
		total += perSecond
		table.insert(places, {
			id = place, name = RobotWork.placeName(data, place), zone = RobotWork.zoneOf(data, place),
			robots = robotsThere, perMinute = math.floor(perSecond * perMinute),
		})
	end
	local extra = RobotWork.helper(data)
	-- Sin ningún robot: cuál es el primero que puede comprar, a su precio de verdad, y cuánto le falta. Lo leen la
	-- ventana y la guía. Es el mismo que manda la instantánea del juego (robotId, robotPrice).
	local first
	if Formulas.minerCount(data) + Formulas.storedCount(data) == 0 then
		for _, def in Miners.list do
			local price = robots[def.id] and robots[def.id].price
			if price and robots[def.id].forSale and (not first or price < first.precio) then
				first = { id = def.id, nombre = def.name, precio = price, falta = math.max(price - math.floor(data.coins), 0) }
			end
		end
	end
	-- Lo que cambia lo que suma cada compra sin que se note en lo demás (mejoras de la mina y multiplicador).
	local mine = {}
	for kind, level in data.mine do
		table.insert(mine, kind .. tostring(level))
	end
	table.sort(mine)
	return {
		base = table.concat(mine, ",") .. string.format(":%.2f", mult),
		robots = robots, places = places, zones = data.zones,
		used = Formulas.minerCount(data), slots = Formulas.mineSlots(data), slotCost = RobotWork.slotCost(data) or false,
		escorts = Formulas.escortCount(data), maxEscorts = Formulas.maxEscorts(data),
		loads = Sales.summary(data), primero = first, mina = mineState(player, data, perMinute),
		total = math.floor(total * perMinute), -- monedas por minuto entre todos: parcelas, mina privada, ayudante especial y premio
		normal = math.floor(total * plain), -- lo mismo sin el premio
		ventaja = if boost > 1 then { mult = boost, segundos = data.boosts.robots } else nil,
		helper = extra and { id = extra.id, name = Brainbots.byId[data.brainbots.active].name, perMinute = math.floor((share[extra.id] or 0) * perMinute) } or nil,
	}
end

-- Cuánto suma de verdad cada compra, en monedas por minuto, y si casi no ayuda (RobotWork.weak):
-- buyGain/buyWeak y upGain/upWeak en cada robot. Si no cabe ninguno más, un sitio vacío no gana nada: el paquete
-- dice con quién se llena (slotRobot), lo que cuesta ese robot (slotPrice; 0 si descansa en el almacén, que entra
-- solo) y lo que suman los dos juntos (slotGain/slotWeak). Antes anunciaba +12 y pagabas por 0 (Codex, 25-12).
-- Con el equipo lleno, buyGain es lo que gana de más el equipo entero con el mejor relevo (swap = quién descansa), 0 si
-- ninguno mejora, y roomGain, lo que sumaría con un sitio más. workGain: lo mismo para uno que ya descansa en el almacén.
-- mineGain: lo que suma mandar uno a la mina privada (0 si no se puede); mina.mejores, lo que suma la acción "Mejores".
-- Todo esto, sin el premio «Robots a tope»: lo que se compra dura más que él.
-- Va aparte de state porque es la cuenta cara: solo se hace cuando se va a mandar.
local function addGains(player, data, packet)
	local now = RobotWork.total(data)
	local mult = Formulas.coinMultiplier(data) * Formulas.sellBonus(data) * 60
	local full = packet.used >= packet.slots
	local slotCost = if full then packet.slotCost or 0 else 0
	local function gains(id: string, what: string): number
		return RobotWork.gain(data, id, what, now) * mult
	end
	-- Un sitio más: con alguno descansando entra ese, sin pagarlo (el mismo que saca GameService); si no, el que antes se paga.
	local rests, more = nil, 0
	if full and packet.slotCost then
		rests, more = RobotWork.suplente(data, now)
		if rests then
			packet.slotRobot, packet.slotPrice, packet.slotGain, packet.slotWeak = rests, 0, more * mult, RobotWork.weak(slotCost, more * mult)
		end
	end
	local best = math.huge
	local ids = {}
	for id in packet.robots do
		table.insert(ids, id)
	end
	table.sort(ids) -- si dos empatan, siempre el mismo
	for _, id in ids do
		local r = packet.robots[id]
		if r.price or r.stored > 0 then
			local gain
			if full then
				r.swap, gain = RobotWork.weakest(data, id, now)
				gain *= mult
			else
				gain = gains(id, "buy")
			end
			if r.price then
				r.buyGain = gain
				r.roomGain = if full then gains(id, "buy") else nil
				r.buyWeak = RobotWork.weak(r.price, gain)
			end
			r.workGain = if r.stored > 0 then gain else nil
		end
		if full and packet.slotCost and not rests and r.price and r.forSale then
			local gain = r.roomGain
			local cost = slotCost + r.price
			if gain > 0 and cost / gain < best then
				best = cost / gain
				packet.slotRobot, packet.slotPrice, packet.slotGain, packet.slotWeak = id, r.price, gain, RobotWork.weak(cost, gain)
			end
		end
		if r.count + r.stored > 0 and packet.mina.usados < packet.mina.sitios then
			r.mineGain = gains(id, "mine")
		end
		r.upWeak = false
		if r.upgrade then
			r.upGain = gains(id, "up")
			-- Los guardados y los que te acompañan no suman en la mina: ahí no se avisa.
			r.upWeak = r.count > 0 and r.followers == 0 and RobotWork.weak(r.upgrade, r.upGain)
		end
	end
	if packet.primero then
		packet.primero.porMinuto = math.floor(packet.robots[packet.primero.id].buyGain)
	end
	packet.mina.mejores = if packet.mina.abierta then select(2, RobotWork.mejores(data, now)) * mult else 0
	return packet
end

local function signature(packet): string
	local parts = { packet.base, packet.zones, packet.used, packet.slots, tostring(packet.slotCost), packet.escorts, packet.maxEscorts, packet.total, if packet.helper then packet.helper.id else "", if packet.primero then packet.primero.falta else "" }
	local ids = {}
	for id in packet.robots do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local r = packet.robots[id]
		table.insert(parts, string.format("%s:%d:%d:%d:%d:%s:%s:%s:%s:%.4g:%d", id, r.count, r.stored, r.followers, r.level, tostring(r.place), tostring(r.price), tostring(r.forSale), tostring(r.upgrade), r.power, r.mina))
	end
	if packet.ventaja then -- lo que le queda al premio, de minuto en minuto
		table.insert(parts, string.format("x%g:%d", packet.ventaja.mult, math.ceil(packet.ventaja.segundos / 60)))
	end
	-- El botín no: cambia con cada mineral y va por el atributo MinaBotin.
	table.insert(parts, string.format("mina:%d:%d:%d:%d:%s", packet.mina.sitios, packet.mina.usados, packet.mina.porMinuto, packet.mina.viajes, tostring(packet.mina.libre)))
	for _, p in packet.places do
		table.insert(parts, string.format("%s:%d:%d", tostring(p.id), p.robots, p.perMinute))
	end
	return table.concat(parts, "|")
end

-- Atributos del jugador para las guías y el HUD (solo informan).
local function publishMine(player, data)
	local seats = RobotWork.seats(data)
	local _, used = RobotWork.inside(data)
	local row = { MinaPrivada = seats > 0, MinaSitios = seats, MinaRobots = used, MinaBotin = Sales.worth(data, mineKeys(data)), MinaViajes = RobotWork.mina(data).viajes }
	for name, value in row do
		if player:GetAttribute(name) ~= value then
			player:SetAttribute(name, value)
		end
	end
end

-- Manda el estado a la tienda si ha cambiado (o siempre, con force).
function MinerService.pushState(player, force: boolean?)
	local data = DataService.get(player)
	if not data or not remotes.RobotState then
		return
	end
	local packet = MinerService.state(player, data)
	local sig = signature(packet)
	if force or shown[player] ~= sig then
		shown[player] = sig
		remotes.RobotState:FireClient(player, addGains(player, data, packet))
	end
end

-- Le han dado o quitado robots desde fuera (geodas, premios): los pone en el mundo y refresca la tienda y el HUD.
function MinerService.cambiado(player)
	GameService.MinersChangedFire(player)
	GameService.syncNow(player)
end

local actions = {}

-- Mejorar con monedas (todos los robots de ese tipo suben juntos). También vale { id, precio } en un argumento.
function actions.Upgrade(player, data, id, visto)
	if type(id) == "table" then
		id, visto = id.id, id
	end
	local def = type(id) == "string" and Miners.byId[id]
	if not def or (data.miners[id] or 0) + (data.stored[id] or 0) == 0 then
		return false, "Primero consigue ese robot"
	end
	local cost = RobotWork.upgradeCost(data, id)
	if not cost then
		return false, "Nivel máximo"
	end
	local wrong, info = Compra.revisar(visto, cost, data.coins)
	if wrong then
		return false, wrong, info
	end
	data.coins -= cost
	data.minerLevels[id] = (data.minerLevels[id] or 0) + 1
	return true, string.format("¡%s sube a nivel %d!", def.name, data.minerLevels[id])
end

-- Dónde trabajan los robots de ese tipo: arg = { id, where = "conmigo" | "mejor" | zona }. Cambian todos los de ese
-- tipo, también los que estuvieran en la mina privada.
function actions.Work(player, data, arg)
	local id = type(arg) == "table" and arg.id
	local def = type(id) == "string" and Miners.byId[id]
	if not def then
		return false
	end
	local where = arg.where
	if where == RobotWork.PRIVATE then
		return actions.Enviar(player, data, arg)
	elseif where ~= WITH_ME and where ~= BEST and not RobotWork.valid(data, where) then
		return false, "Esa mina aún está cerrada"
	end
	local mina = RobotWork.mina(data)
	local inside = RobotWork.inside(data)[id] or 0
	-- Uno guardado en el almacén sale a trabajar si cabe. Primero se comprueba todo y luego se mueve: pedir
	-- «Conmigo» con los tres sitios de acompañante llenos lo sacaba del almacén aunque se rechazara (josemi, 25-12).
	local count = data.miners[id] or 0
	local wakes = count == 0
	if wakes then
		if (data.stored[id] or 0) == 0 then
			return false, "Primero consigue ese robot"
		elseif Formulas.minerCount(data) >= Formulas.mineSlots(data) then
			return false, "No caben más robots trabajando: compra un sitio más"
		end
	end
	local following = math.min(data.followers[id] or 0, count)
	local free = Formulas.maxEscorts(data) - Formulas.escortCount(data)
	if where == WITH_ME and free <= 0 and following == 0 then
		return false, "Ya te acompañan " .. Formulas.maxEscorts(data) .. " robots: no caben más"
	end
	if wakes then
		data.stored[id] -= 1
		count = 1
		data.miners[id] = count
	end
	if where == WITH_ME then
		data.followers[id] = math.min(count, following + math.max(free, 0))
		mina.robots[id] = math.min(inside, count - data.followers[id]) -- los que siguen en la mina
		if mina.robots[id] == 0 then
			mina.robots[id] = nil
		end
		return true
	end
	if type(data.robotMine) ~= "table" then
		data.robotMine = {}
	end
	data.robotMine[id] = if where == BEST then nil else where
	data.followers[id] = 0
	mina.robots[id] = nil
	return true
end

-- ENVIAR un robot de ese tipo a tu mina privada: arg = { id }. Va el que está en la parcela; si no hay, uno de los
-- que te acompañan; si no, uno del almacén, si cabe otro trabajando. Primero se comprueba todo y luego se mueve.
function actions.Enviar(player, data, arg)
	local id = type(arg) == "table" and arg.id
	local def = type(id) == "string" and Miners.byId[id]
	if not def then
		return false
	end
	local ok, why = RobotWork.enviar(data, id)
	if not ok then
		return false, if why == "cerrada" then "Tu mina se abre con la segunda parcela"
			elseif why == "llena" then (if select(2, RobotWork.seats(data)) then "Tu mina está llena. Abre más parcelas y cabrán más robots" else "Tu mina está llena: recoge a uno antes")
			elseif why == "dentro" then "Ya está en tu mina"
			elseif why == "equipo" then "No caben más robots trabajando: compra un sitio más"
			else "Primero consigue ese robot"
	end
	MissionService.event(player, data, "minaEnviar", { amount = 1 })
	return true, "¡" .. def.name .. " va a tu mina!"
end

-- Los que más ganan, a la mina: llena los sitios que haya sin quitarte a los que te acompañan.
function actions.Mejores(player, data)
	if RobotWork.seats(data) == 0 then
		return false, "Tu mina se abre con la segunda parcela"
	end
	local inside, used = RobotWork.inside(data)
	local best, gain = RobotWork.mejores(data)
	local moved = 0
	for id, n in best do
		moved += math.max(n - (inside[id] or 0), 0)
	end
	if gain <= 0 or moved == 0 then
		return false, if used > 0 then "Ya están los que más ganan" else "Primero consigue un robot"
	end
	RobotWork.mina(data).robots = best
	MissionService.event(player, data, "minaEnviar", { amount = moved })
	return true, "¡Los que más ganan van a tu mina!"
end

-- RECOGER: arg = { id } trae a uno de ese tipo; {} los trae a todos. Vende en el acto lo que lleven en la mochila,
-- una sola vez aunque fueran de camino al puesto, y vuelven a su parcela.
function actions.Recoger(player, data, arg)
	if type(arg) ~= "table" or (arg.id ~= nil and type(arg.id) ~= "string") then
		return false
	end
	local inside, used = RobotWork.inside(data)
	if used == 0 or (arg.id and not inside[arg.id]) then
		return false, "No hay ninguno en tu mina"
	end
	local keys, back = {}, 0
	if arg.id then
		local id = arg.id
		table.insert(keys, Packs.key(id, math.min(data.followers[id] or 0, data.miners[id]) + inside[id])) -- el último que entró
		inside[id] = if inside[id] > 1 then inside[id] - 1 else nil
		back = 1
	else
		keys, back, inside = mineKeys(data), used, {}
	end
	local paid = Sales.collect(player, data, keys)
	local mina = RobotWork.mina(data)
	mina.robots = inside
	mina.viajes += 1
	MissionService.event(player, data, "minaRecoger", { amount = back })
	return true, if paid > 0 then "¡Vuelven con +" .. NumberFormat(paid) .. " monedas!" elseif back == 1 then "¡Ya vuelve!" else "¡Ya vuelven!", { cobrado = paid }
end

-- «Poner a trabajar» un robot del almacén: a un hueco libre o en el sitio de otro, que pasa al almacén, si así el
-- equipo gana más. Nadie se pierde ni se desguaza.
function actions.Relevo(player, data, id)
	local def = type(id) == "string" and Miners.byId[id]
	if not def or (data.stored[id] or 0) <= 0 then
		return false
	end
	if Formulas.minerCount(data) >= Formulas.mineSlots(data) then
		local worst = RobotWork.weakest(data, id)
		if not worst then
			return false, "Tu equipo ya gana más sin él"
		end
		data.stored[id] -= 1
		RobotWork.relieve(data, worst, id)
		return true, "¡" .. def.name .. " ya trabaja! " .. Miners.byId[worst].name .. " descansa"
	end
	data.stored[id] -= 1
	data.miners[id] = (data.miners[id] or 0) + 1
	return true, "¡" .. def.name .. " ya trabaja!"
end

-- visto = { precio } en lo que cuesta monedas (Shared.Compra). Contesta ok, texto, info.
local function onRobotWork(player, action, arg, visto)
	local data = DataService.get(player)
	if data and action == "State" then
		-- La tienda lo pide al abrirse por primera vez (luego le llega por RobotState).
		return addGains(player, data, MinerService.state(player, data))
	end
	local handler = type(action) == "string" and actions[action]
	if not data or not handler then
		return false
	end
	-- De viaje a otro mapa, o con la partida abierta en otro servidor, lo que cambiara aquí se perdería: RECOGER
	-- contestaba «+55» y esas monedas no llegaban (josemi, 25-12). La mochila sí llega, y se cobra allí.
	if not DataService.abierta(player) then
		GameService.notify(player, GameService.DE_VIAJE)
		return false, GameService.DE_VIAJE
	end
	local now = os.clock()
	if now - (lastAsk[player] or -math.huge) < REQUEST_GAP then
		return false
	end
	lastAsk[player] = now
	local ok, message, info = handler(player, data, arg, visto)
	if message then
		GameService.notify(player, message)
	end
	if ok then
		GameService.MinersChangedFire(player) -- rehace la cuadrilla, y manda la tienda y la mochila
		GameService.syncNow(player)
	else -- lo pidió con la ficha atrasada (nivel máximo, precio, sitio…): se le manda lo que hay ahora
		MinerService.pushState(player, true)
		MissionService.sync(player)
	end
	return ok == true, message, info
end

local function bindRemotes()
	local remotesFolder = ReplicatedStorage:WaitForChild("Remotes")
	local work = Instance.new("RemoteFunction")
	work.Name = "RobotWork"
	work.OnServerInvoke = onRobotWork
	work.Parent = remotesFolder
	local state = Instance.new("RemoteEvent")
	state.Name = "RobotState"
	state.Parent = remotesFolder
	remotes.RobotWork, remotes.RobotState = work, state
	for _, player in Players:GetPlayers() do
		MinerService.pushState(player, true)
	end
end

------------------------------------------------------------------ API DE COMBATE
function MinerService.getFollowers(player)
	local result = {}
	local squad, data = squads[player], DataService.get(player)
	for _, miner in squad and data and squad.list or {} do
		if miner.escort then
			table.insert(result, { id = miner.id, model = miner.model, power = Formulas.minerCombatPower(data, miner.id) })
		end
	end
	return result
end

function MinerService.followerDps(player)
	local total = 0
	for _, follower in MinerService.getFollowers(player) do
		total += follower.power / Formulas.minerDef(follower.id).interval
	end
	return total
end

function MinerService.setCombatTarget(player, model, onHit)
	local squad = squads[player]
	if squad then
		squad.target = model
		squad.onHit = model and onHit or nil
	end
end

function MinerService.setSpectating(player, active, focusPosition)
	local squad = squads[player]
	if squad then
		squad.focus = active and focusPosition or nil
	end
end

function MinerService.start()
	Sales.route = route
	folder = Instance.new("Folder")
	folder.Name = "Miners"
	folder.Parent = workspace
	GameService.MinersChanged:Connect(function(player)
		local data = DataService.get(player)
		if data then
			MissionService.apuntar(player, data) -- comprado, de una geoda o de premio: a la colección ya, con lo que toque
		end
		rebuildSquad(player)
		if data then
			publishMine(player, data)
		end
		MinerService.pushState(player, true)
		MissionService.sync(player) -- la mochila (Inventory) enseña robots, niveles y sitios con QuestState
	end)
	Players.PlayerRemoving:Connect(forget)
	RunService.Heartbeat:Connect(step)
	-- Talla las chapas y la broca de los robots (una vez). Los que ya estén en el mundo se rehacen con ellas.
	task.spawn(function()
		local parts = require(ReplicatedStorage.Shared.RobotParts)
		parts.publicar()
		while not parts.listo() do
			task.wait(0.2)
		end
		for player in squads do
			rebuildSquad(player, true)
		end
	end)
	-- La tienda: cada STATE_EVERY s se mira si ha cambiado algo (zona nueva, mejoras de mina...).
	task.spawn(bindRemotes) -- la carpeta Remotes la crea GameService.start, que arranca después
	task.spawn(function()
		while true do
			task.wait(STATE_EVERY)
			for player in squads do
				local ok, err = pcall(MinerService.pushState, player)
				if not ok then
					warn("[MinerService] estado de la tienda:", err)
				end
				-- Si al abrir zona cambia la mina de alguno («la mejor»), se recolocan.
				local data = DataService.get(player)
				local squad = squads[player]
				if data and squad then
					local given = PlotService.assign(player) -- al abrir la segunda parcela, o al quedar una libre
					publishMine(player, data)
					local crews = RobotWork.crews(data)
					local extra=RobotWork.helper(data)
					local moved = given or squad.helper~=(extra and extra.id) or squad.helperZone~=(extra and extra.zone)
					for place in crews do
						moved = moved or squad.crews[place] == nil
					end
					if moved then
						rebuildSquad(player)
					end
				end
			end
		end
	end)
end

return MinerService
