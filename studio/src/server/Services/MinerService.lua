-- Robots mineros (rehecho el 19-12-2026 para el mapa nuevo, sin parcela «Mi mina»).
-- Cada robot trabaja en una MINA o te ACOMPAÑA:
--   * Mina de una zona abierta (Shared.RobotWork): se ponen en la boca de esa mina picando y lo que
--     sacan (la cuenta de RobotWork.rate) va a la Caja Fuerte, estés donde estés. Si la Caja está
--     llena, paran («mira») hasta que vendas.
--   * Mina privada (cuando el mapa tenga parcelas: PlotService): pican sus rocas de verdad, como antes.
--   * Los que te acompañan (data.followers) te siguen en formación, pican las rocas de la zona en la
--     que estés y ayudan en los combates. Lo que rompen también va a la Caja Fuerte.
-- Antes, sin parcela no aparecía ningún robot (rebuildSquad salía sin hacer nada).
--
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
local CajaFuerte = require(Shared.Config.CajaFuerte)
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
local CajaFuerteService = require(script.Parent.CajaFuerteService)

local ORES_PER_ROCK = 4  -- media de minerales por roca (3 a 5)
local MINE_SPEED = 13    -- studs por segundo en la mina
local ESCORT_SPEED = 36  -- más que el jugador, para no quedarse atrás
local WORK_RANGE = 42    -- distancia al jugador a la que buscan rocas
local SNAP_DISTANCE = 140 -- si se quedan más lejos, aparecen a su lado
local SPECTATE_RADIUS = 18
local TICK = 1 / 20
local SYNC_EVERY = 0.3   -- como mucho, un aviso de monedas cada 0,3 s
local RATE_EVERY = 5     -- cada cuánto se rehace la cuenta de lo que sacan las minas (y si la Caja está llena)
local STATE_EVERY = 2    -- cada cuánto se mira si ha cambiado lo que enseña la tienda
local REQUEST_GAP = 0.15 -- entre dos peticiones de la tienda del mismo jugador
local FLAT = Vector3.new(1, 0, 1)
local WITH_ME = "conmigo"

local MinerService = {}
local folder
-- [Player] = { list = robots, groundY, target, onHit, focus, dirty, crews, rates, carry, full, nextRate }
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
		carry = old and old.carry or {}, rates = {}, crews = RobotWork.crews(data, hasPrivate), nextRate = 0, full = false,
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
				miner.model:SetAttribute("Polvo", Fields[RobotWork.zoneOf(data, place)].rocks[1].color)
			end
			miner.model:PivotTo(if escort then CFrame.new(miner.position) else miner.home)
			miner.model.Parent = folder
			table.insert(squad.list, miner)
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
				-- A la Caja Fuerte, no a monedas: el jugador la vende allí (Config/CajaFuerte).
				CajaFuerteService.deposit(player, data, def, value, ORES_PER_ROCK)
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
	if squad.full or miner.escort then -- Caja llena (o acompañante aparcado): esperan mirando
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

-- Lo que sacan las minas de zona: rocas enteras a la Caja Fuerte, con el mineral de esa zona.
local function mineZones(player, squad, data, now, dt)
	if now >= squad.nextRate then
		squad.nextRate = now + RATE_EVERY
		local rates = {}
		for place, crew in squad.crews do
			if place ~= RobotWork.PRIVATE then
				rates[place] = (RobotWork.rate(data, place, crew))
			end
		end
		squad.rates = rates
		squad.full = CajaFuerte.ENABLED and CajaFuerte.total(data) >= CajaFuerteService.capacity(data)
	end
	if squad.full then
		return
	end
	for place, rocks in squad.rates do
		local carry = (squad.carry[place] or 0) + rocks * dt
		while carry >= 1 do
			carry -= 1
			local zone = RobotWork.zoneOf(data, place)
			local def = RobotWork.pickRock(zone, rng:NextNumber())
			local _, value = Formulas.mineRock(data, def)
			if CajaFuerteService.deposit(player, data, def, value, RobotWork.ORES_PER_ROCK) <= 0 then
				squad.full = true
				carry = 0
				break
			end
			data.rocksBroken += 1
			MissionService.event(player, data, "mine", { amount = 1 })
			squad.dirty = squad.dirty or now
			-- Celebra uno de los que trabajan ahí (por turnos).
			squad.cheer = (squad.cheer or 0) + 1
			local workers = {}
			for _, miner in squad.list do
				if miner.place == place and not miner.escort then
					table.insert(workers, miner)
				end
			end
			if #workers > 0 then
				count(workers[(squad.cheer - 1) % #workers + 1], "Rotas")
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
	return {
		robots = robots, places = places, zones = data.zones,
		used = Formulas.minerCount(data), slots = Formulas.mineSlots(data), slotCost = RobotWork.slotCost(data) or false,
		escorts = Formulas.escortCount(data), maxEscorts = Formulas.maxEscorts(data),
		full = CajaFuerte.ENABLED and CajaFuerte.total(data) >= CajaFuerteService.capacity(data),
	}
end

local function signature(packet): string
	local parts = { packet.zones, packet.used, packet.slots, tostring(packet.slotCost), packet.escorts, packet.maxEscorts, tostring(packet.full) }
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
		remotes.RobotState:FireClient(player, packet)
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

local function onRobotWork(player, action, arg)
	local data = DataService.get(player)
	if data and action == "State" then
		-- La tienda lo pide al abrirse por primera vez (luego le llega por RobotState).
		return MinerService.state(player, data)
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
					local moved = false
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
