-- Mineros, acompañantes y ayudantes especiales con broca y mochila independiente.
-- La animación nunca decide cuánto se cobra. El servidor conserva los lotes.
-- Tienda de robots (RobotShop): remoto RobotWork (RemoteFunction) con "State" (estado de la
-- tienda), "Upgrade" (mejorar con monedas) y "Work" ({ id, where = "conmigo" | zona |
-- "privada" }), y RobotState (RemoteEvent) con lo que enseña la tienda (MinerService.state).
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
local Packs = require(Shared.Config.MochilasRobots)
local Zonas = require(Shared.Zonas)
local Parcelas = require(Shared.Config.Parcelas)
local RobotWork = require(Shared.RobotWork)
local NumberFormat = require(Shared.NumberFormat)

local DataService = require(script.Parent.DataService)
local MapService = require(script.Parent.MapService)
local PlotService = require(script.Parent.PlotService)
local GameService = require(script.Parent.GameService)
local MechanicsService = require(script.Parent.MechanicsService)
local MissionService = require(script.Parent.MissionService)
local Sales = require(script.Parent.VentaRobotsService)
local GachaService = require(script.Parent.GachaService)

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

local MinerService = {}
local folder
-- [Player] = { list = robots, groundY, target, onHit, focus, dirty, crews, rates, carry, byKey, byPlace, turn, nextRate }
-- robot = { id, interval, model, escort, slot, place, home, position, target, nextHit, phase }
--   place = mina donde trabaja (zona o "privada"); home = su sitio allí (CFrame mirando a la roca)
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
		return workspace:Raycast(at + Vector3.new(0, 40, 0), Vector3.new(0, -120, 0), rayParams)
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
		parcelSpots[field.id] = Parcelas.robotSpots(field, function(x, z)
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

local function rebuildSquad(player)
	local old = squads[player]
	clearSquad(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local mine = PlotService.get(player) -- mina privada, solo si el mapa tiene parcelas
	local hasPrivate = mine ~= nil
	local root = rootOf(player)
	local squad = {
		list = {}, groundY = root and root.Position.Y - 3 or 0, target = old and old.target, onHit = old and old.onHit, focus = old and old.focus,
		carry = old and old.carry or {}, rates = {}, crews = RobotWork.crews(data, hasPrivate), nextRate = 0,
		byKey = {}, byPlace = {}, turn = old and old.turn or {},
	}
	local atMine, escorts = 0, 0
	local perPlace = {}
	for _, def in Formulas.ownedDefs(data) do
		for n = 1, data.miners[def.id] or 0 do
			local escort = n <= (data.followers[def.id] or 0)
			local place = RobotWork.placeOf(data, def.id, hasPrivate)
			local miner = {
				id = def.id, interval = def.interval, escort = escort, nextHit = 0, phase = math.random() * 6, place = place,
			}
			-- Sitio en su mina (los que te acompañan vuelven ahí cuando vas en mecha).
			perPlace[place] = (perPlace[place] or 0) + 1
			if place == RobotWork.PRIVATE then
				-- Sitio de descanso: filas junto a la entrada de la parcela.
				local offset = Vector3.new(-15 + atMine % 5 * 4, MapService.PLOT_FLOOR + Models.MINER_HEIGHT[def.id], -13.5 - math.floor(atMine / 5) * 3.5)
				miner.home = mine.plot.cf * CFrame.new(offset) * CFrame.Angles(0, math.pi, 0)
				if not escort then
					atMine += 1
				end
			else
				miner.home = zoneSpot(place, perPlace[place], def.id)
			end
			miner.position = miner.home.Position
			if escort then
				escorts += 1
				miner.slot = escorts
				if root then
					miner.position = formation(root, squad.groundY, miner)
				end
			end
			miner.model = Models.miner(def.id)
			miner.model:SetAttribute("OwnerId", player.UserId)
			miner.model:SetAttribute("Escort", escort)
			miner.model:SetAttribute("Mina", if type(place) == "number" then place else 0)
			if not escort and place ~= RobotWork.PRIVATE then
				miner.model:SetAttribute("Banco",miner.home)
				miner.model:SetAttribute("AlturaBanco",Models.MINER_HEIGHT[def.id])
				miner.model:SetAttribute("Polvo", Fields[RobotWork.zoneOf(data, place)].rocks[1].color)
			end
			miner.model:PivotTo(if escort then CFrame.new(miner.position) else miner.home)
			attach(squad, data, miner, n)
			miner.model.Parent = folder
		end
	end
	-- Un especial, siempre en su propia veta. No es una montura ni escolta.
	local extra=RobotWork.helper(data)
	if extra then
		local id,place=extra.id,extra.zone
		local home=zoneSpot(place,(perPlace[place] or 0)+1,id)
		local model=Models.miner(id)
		model:SetAttribute("OwnerId",player.UserId)
		model:SetAttribute("Especial",data.brainbots.active)
		model:SetAttribute("Escort",false)
		model:SetAttribute("Mina",place)
		model:SetAttribute("Banco",home)
		model:SetAttribute("AlturaBanco",Models.MINER_HEIGHT[id])
		model:SetAttribute("Polvo",Fields[place].rocks[1].color)
		model:PivotTo(home)
		squad.helper=id
		squad.helperZone=place
		attach(squad,data,{id=id,interval=extra.interval,escort=false,nextHit=0,phase=math.random()*6,
			place=place,home=home,position=home.Position,model=model},1)
		model.Parent=folder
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

local function workAtMine(player, squad, miner, data, mine, taken, now, dt)
	if not miner.target then
		-- Cada robot a su roca; si no quedan libres, ayudan en la más cercana.
		miner.target = nearestRock(mine.rocks, miner.position, taken) or nearestRock(mine.rocks, miner.position, {})
		if miner.target then
			taken[miner.target] = true
		end
	end
	if not drillRock(player, squad, miner, data, mine.plot.cf.Position.Y + MapService.PLOT_FLOOR, MINE_SPEED, now, dt) then
		setState(miner, "anda")
		move(miner, miner.home.Position, miner.home.LookVector, MINE_SPEED, dt, now)
	end
end

------------------------------------------------------------------ EL PASEO A VENDER
-- Cada mochila recorre un trayecto hasta un puesto existente de su propia
-- parcela. Los acompañantes parten del punto en el que acabaron de picar.
local function pathToStall(miner)
	local home = miner.position
	local field = not miner.escort and type(miner.place) == "number" and Fields[miner.place]
	local best, length, counter
	for _, point in MapService.sellPoints do
		local offset = (point.Position - (field and field.center or home)) * FLAT
		if point.Parent and offset.Magnitude < 105 and math.abs(point.Position.Y - home.Y) < 14 then
			local front = point.Position + point.CFrame.LookVector * FLAT * 4.5
			local stop = Vector3.new(front.X, home.Y, front.Z)
			local corner = if math.abs(point.CFrame.LookVector.Z) > .5
				then Vector3.new(home.X, home.Y, front.Z) else Vector3.new(front.X, home.Y, home.Z)
			local total = (corner - home).Magnitude + (stop - corner).Magnitude
			if not length or total < length then
				best, length, counter = { home, corner, stop }, total, point
			end
		end
	end
	return best, length, counter
end

local function route(player, data, key)
	local squad = squads[player]
	local miner = squad and squad.byKey[key]
	if not miner or not miner.model.Parent then return nil end
	local path, length, counter = pathToStall(miner)
	if not path then return nil end
	miner.target = nil
	miner.courier = { path = path, length = length, look = (counter.Position - path[3]) * FLAT }
	return length / Packs.SPEED, counter.Position
end

local function along(path, distance)
	for i = 1, #path - 1 do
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
	local at, leg = along(courier.path, distance)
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

-- Reparto por turnos. El ritmo teórico de la cuadrilla se conserva durante
-- los viajes. Las rocas pendientes se asignan al regresar, nunca en el puesto.
local function mineZones(player, squad, data, now, dt)
	if now >= squad.nextRate then
		squad.nextRate = now + RATE_EVERY
		local rates = {}
		for place, crew in squad.crews do
			if place ~= RobotWork.PRIVATE then rates[place] = (RobotWork.rate(data, place, crew)) end
		end
		squad.rates = rates
	end
	for place, rocks in squad.rates do
		local carry = (squad.carry[place] or 0) + rocks * dt
		local crew = squad.byPlace[place]
		if crew and carry >= 1 then
			local last = squad.turn[place] or 0
			for i = 1, #crew do
				local n = (last + i - 1) % #crew + 1
				local worker = crew[n]
				if worker.phaseSale or worker.units >= Packs.CAPACITY or worker.courier then continue end
				local zone = RobotWork.zoneOf(data, place)
				local def = RobotWork.pickRock(zone, rng:NextNumber())
				local _, value = Formulas.mineRock(data, def)
				if Sales.deposit(player, data, def, value, RobotWork.ORES_PER_ROCK, worker.key) <= 0 then continue end
				squad.turn[place] = n
				carry -= 1
				data.rocksBroken += 1
				MissionService.event(player, data, "mine", { amount = 1 })
				squad.dirty = squad.dirty or now
				count(worker, "Rotas")
				worker.model:SetAttribute("Mena", def.color)
				displayLoad(worker, Packs.load(data.silo, worker.key), nil)
				if carry < 1 then break end
			end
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
		local mine = PlotService.get(player)
		local root = rootOf(player)
		local humanoid = root and player.Character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.FloorMaterial ~= Enum.Material.Air then
			squad.groundY = root.Position.Y - 3 -- no suben cuando el jugador salta
		end
		if squad.target and not squad.target:IsDescendantOf(workspace) then
			squad.target, squad.onHit = nil, nil
		end
		local rocks
		local fieldId = root and MapService.fieldAt(root.Position)
		local field = fieldId and Formulas.fieldUnlocked(data, fieldId) and MapService.fields[fieldId]
		local rockFolder = field and field:FindFirstChild("Rocks")
		if rockFolder then
			rocks = rockFolder:GetChildren()
		end
		local taken = {}
		for _, miner in squad.list do
			if miner.target and not (miner.target.Parent and miner.target:HasTag("Rock")) then
				miner.target = nil
			end
			if miner.target then
				taken[miner.target] = true
			end
		end
		-- En mecha los robots no te siguen: vuelven a su mina hasta que bajes.
		local parked = player:GetAttribute("CombatDisabled") == true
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
			elseif miner.place == RobotWork.PRIVATE and mine then
				workAtMine(player, squad, miner, data, mine, taken, now, delta)
			else
				workAtZone(squad, miner, now, delta)
			end
		end
		mineZones(player, squad, data, now, delta)
		spread(squad.list)
		if squad.dirty and now - squad.dirty > SYNC_EVERY then
			squad.dirty = nil
			GameService.sync(player)
		end
	end
end

------------------------------------------------------------------ TIENDA DE ROBOTS
-- Lo que enseña la tienda: cada robot que se puede comprar (zonas abiertas y la siguiente, con
-- candado) o que ya tienes, con su precio, su mejora con monedas y dónde trabaja; y las minas.
function MinerService.state(player, data)
	local hasPrivate = PlotService.get(player) ~= nil
	local robots = {}
	local function add(def)
		local active, stored = data.miners[def.id] or 0, data.stored[def.id] or 0
		robots[def.id] = {
			count = active, stored = stored, followers = math.min(data.followers[def.id] or 0, active),
			level = data.minerLevels[def.id] or 0,
			power = Formulas.minerPower(data, def.id),
			price = if def.currency == "coins" then Formulas.minerPrice(def, data) else false,
			forSale = Formulas.minerForSale(data, def),
			upgrade = (active + stored > 0) and RobotWork.upgradeCost(data, def.id) or false,
			place = RobotWork.placeOf(data, def.id, hasPrivate),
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
	local mult = Formulas.coinMultiplier(data)
	local crews = RobotWork.crews(data, hasPrivate)
	local places = {}
	for _, place in RobotWork.places(data, hasPrivate) do
		local crew, robotsThere = crews[place], 0
		for _, n in crew or {} do
			robotsThere += n
		end
		local perSecond = if crew then select(2, RobotWork.rate(data, place, crew)) else 0
		table.insert(places, {
			id = place, name = RobotWork.placeName(data, place), zone = RobotWork.zoneOf(data, place),
			robots = robotsThere, perMinute = math.floor(perSecond * 60 * mult),
		})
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
		loads = Sales.summary(data),
	}
end

-- Cuánto suma de verdad cada compra, en monedas por minuto, y si casi no ayuda (RobotWork.weak):
-- buyGain/buyWeak y upGain/upWeak en cada robot; slotGain/slotWeak en el paquete, si no cabe ninguno más.
-- Va aparte de state porque es la cuenta cara: solo se hace cuando se va a mandar.
local function addGains(player, data, packet)
	local hasPrivate = PlotService.get(player) ~= nil
	local now = RobotWork.total(data, hasPrivate)
	local mult = Formulas.coinMultiplier(data) * 60
	local full = packet.used >= packet.slots
	local slotCost = if full then packet.slotCost or 0 else 0
	local best = math.huge -- lo que tarda en pagarse la mejor forma de llenar un sitio más
	for id, r in packet.robots do
		if r.price then
			r.buyGain = RobotWork.gain(data, hasPrivate, id, "buy", now) * mult
			r.buyWeak = RobotWork.weak(r.price + slotCost, r.buyGain)
		end
		if full and packet.slotCost and (r.stored > 0 or (r.price and r.forSale)) then
			local gain = r.buyGain or RobotWork.gain(data, hasPrivate, id, "buy", now) * mult
			local cost = slotCost + (if r.stored > 0 then 0 else r.price)
			if gain > 0 and cost / gain < best then
				best = cost / gain
				packet.slotGain, packet.slotWeak = gain, RobotWork.weak(cost, gain)
			end
		end
		r.upWeak = false
		if r.upgrade then
			r.upGain = RobotWork.gain(data, hasPrivate, id, "up", now) * mult
			-- Los guardados y los que te acompañan no suman en la mina: ahí no se avisa.
			r.upWeak = r.count > 0 and r.followers == 0 and RobotWork.weak(r.upgrade, r.upGain)
		end
	end
	return packet
end

local function signature(packet): string
	local parts = { packet.base, packet.zones, packet.used, packet.slots, tostring(packet.slotCost), packet.escorts, packet.maxEscorts, tostring(packet.loads.units), tostring(packet.loads.delivering), tostring(packet.loads.sold) }
	local ids = {}
	for id in packet.robots do
		table.insert(ids, id)
	end
	table.sort(ids)
	for _, id in ids do
		local r = packet.robots[id]
		table.insert(parts, string.format("%s:%d:%d:%d:%d:%s:%s:%s:%s:%.4g", id, r.count, r.stored, r.followers, r.level, tostring(r.place), tostring(r.price), tostring(r.forSale), tostring(r.upgrade), r.power))
	end
	for _, p in packet.places do
		table.insert(parts, string.format("%s:%d:%d", tostring(p.id), p.robots, p.perMinute))
	end
	return table.concat(parts, "|")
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

local actions = {}

-- Mejorar con monedas (todos los robots de ese tipo suben juntos).
function actions.Upgrade(player, data, id)
	local def = type(id) == "string" and Miners.byId[id]
	if not def or (data.miners[id] or 0) + (data.stored[id] or 0) == 0 then
		return false, "Primero consigue ese robot"
	end
	local cost = RobotWork.upgradeCost(data, id)
	if not cost then
		return false, "Nivel máximo"
	end
	if data.coins < cost then
		return false, "Te faltan " .. NumberFormat(cost - data.coins) .. " monedas"
	end
	data.coins -= cost
	data.minerLevels[id] = (data.minerLevels[id] or 0) + 1
	return true, string.format("¡%s sube a nivel %d!", def.name, data.minerLevels[id])
end

-- Dónde trabajan los robots de ese tipo: arg = { id, where = "conmigo" | zona | "privada" }.
function actions.Work(player, data, arg)
	local id = type(arg) == "table" and arg.id
	local def = type(id) == "string" and Miners.byId[id]
	if not def then
		return false
	end
	local where = arg.where
	local hasPrivate = PlotService.get(player) ~= nil
	if where ~= WITH_ME and not RobotWork.valid(data, where, hasPrivate) then
		return false, "Esa mina aún está cerrada"
	end
	-- Uno guardado en el almacén sale a trabajar si cabe.
	if (data.miners[id] or 0) == 0 then
		if (data.stored[id] or 0) == 0 then
			return false, "Primero consigue ese robot"
		elseif Formulas.minerCount(data) >= Formulas.mineSlots(data) then
			return false, "No caben más robots trabajando: compra un sitio más"
		end
		data.stored[id] -= 1
		data.miners[id] = (data.miners[id] or 0) + 1
	end
	local count, following = data.miners[id], math.min(data.followers[id] or 0, data.miners[id])
	if where == WITH_ME then
		local free = Formulas.maxEscorts(data) - Formulas.escortCount(data)
		if free <= 0 and following == 0 then
			return false, "Ya te acompañan " .. Formulas.maxEscorts(data) .. " robots: no caben más"
		end
		data.followers[id] = math.min(count, following + math.max(free, 0))
		return true
	end
	if type(data.robotMine) ~= "table" then
		data.robotMine = {}
	end
	data.robotMine[id] = where
	data.followers[id] = 0
	return true
end

-- «Poner a trabajar» un robot del almacén: a un hueco libre o en el sitio del que menos saca, que
-- pasa al almacén. Nadie se pierde ni se desguaza.
function actions.Relevo(_, data, id)
	local def = type(id) == "string" and Miners.byId[id]
	if not def or (data.stored[id] or 0) <= 0 then
		return false
	end
	if Formulas.minerCount(data) >= Formulas.mineSlots(data) then
		local worst = GachaService.swapFor(data, id)
		if not worst then
			return false, "Los que trabajan ya sacan más que ese"
		end
		data.miners[worst] -= 1
		data.stored[worst] = (data.stored[worst] or 0) + 1
	end
	data.stored[id] -= 1
	data.miners[id] = (data.miners[id] or 0) + 1
	return true, "¡" .. def.name .. " ya trabaja!"
end

local function onRobotWork(player, action, arg)
	local data = DataService.get(player)
	if data and action == "State" then
		-- La tienda lo pide al abrirse por primera vez (luego le llega por RobotState).
		return addGains(player, data, MinerService.state(player, data))
	end
	local handler = type(action) == "string" and actions[action]
	if not data or not handler then
		return false
	end
	local now = os.clock()
	if now - (lastAsk[player] or -math.huge) < REQUEST_GAP then
		return false
	end
	lastAsk[player] = now
	local ok, message = handler(player, data, arg)
	if message then
		GameService.notify(player, message)
	end
	if ok then
		GameService.MinersChangedFire(player) -- rehace la cuadrilla y manda la tienda
		GameService.syncNow(player)
	end
	return ok == true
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
		rebuildSquad(player)
		MinerService.pushState(player, true)
	end)
	Players.PlayerRemoving:Connect(forget)
	RunService.Heartbeat:Connect(step)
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
					local crews = RobotWork.crews(data, PlotService.get(player) ~= nil)
					local extra=RobotWork.helper(data)
					local moved = squad.helper~=(extra and extra.id) or squad.helperZone~=(extra and extra.zone)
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
