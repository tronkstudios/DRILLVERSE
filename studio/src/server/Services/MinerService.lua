-- Robots mineros. Por defecto pican sin parar en la mina privada de su dueño, esté
-- donde esté. Los que él elige (data.followers) le siguen en formación, pican las rocas
-- de la zona en la que esté y le ayudan en los combates. Lo que rompen va a la Caja Fuerte
-- (CajaFuerteService): minerales con su valor, que el jugador vende allí o en un vendedor.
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

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Formulas = require(Shared.Formulas)
local Models = require(Shared.Models)
local Miners = require(Shared.Config.Miners)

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
local FLAT = Vector3.new(1, 0, 1)

local MinerService = {}
local folder
-- [Player] = { list = robots, groundY, target, onHit, focus, dirty }
-- robot = { id, interval, model, escort, slot, home, position, target, nextHit, phase }
local squads = {}

local function clearSquad(player)
	local squad = squads[player]
	if squad then
		for _, miner in squad.list do
			miner.model:Destroy()
		end
		squads[player] = nil
	end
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

local function rebuildSquad(player)
	local old = squads[player]
	clearSquad(player)
	local data, mine = DataService.get(player), PlotService.get(player)
	if not data or not mine then
		return
	end
	local root = rootOf(player)
	local squad = { list = {}, groundY = root and root.Position.Y - 3 or 0, target = old and old.target, onHit = old and old.onHit, focus = old and old.focus }
	local atMine, escorts = 0, 0
	for _, def in Formulas.ownedDefs(data) do
		for n = 1, data.miners[def.id] or 0 do
			local escort = n <= (data.followers[def.id] or 0)
			-- Sitio de descanso: filas junto a la entrada de la mina.
			local offset = Vector3.new(-15 + atMine % 5 * 4, MapService.PLOT_FLOOR + Models.MINER_HEIGHT[def.id], -13.5 - math.floor(atMine / 5) * 3.5)
			local miner = {
				id = def.id, interval = def.interval, escort = escort, nextHit = 0, phase = math.random() * 6,
				home = mine.plot.cf * CFrame.new(offset) * CFrame.Angles(0, math.pi, 0),
			}
			miner.position = miner.home.Position
			if escort then
				escorts += 1
				miner.slot = escorts
				if root then
					miner.position = formation(root, squad.groundY, miner)
				end
			else
				atMine += 1
			end
			miner.model = Models.miner(def.id)
			miner.model:SetAttribute("OwnerId", player.UserId)
			miner.model:SetAttribute("Escort", escort)
			miner.model:PivotTo(CFrame.new(miner.position))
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
		local data, mine = DataService.get(player), PlotService.get(player)
		if not data or not mine then
			continue
		end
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
		if fieldId and Formulas.fieldUnlocked(data, fieldId) then
			rocks = MapService.fields[fieldId].Rocks:GetChildren()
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
		-- En mecha los robots no te siguen: se quedan en la mina hasta que bajes.
		local parked = player:GetAttribute("CombatDisabled") == true
		for _, miner in squad.list do
			if miner.escort and parked and not miner.parked then
				miner.parked = true
				miner.position, miner.target = miner.home.Position, nil
			elseif miner.escort and not parked then
				miner.parked = nil
			end
			if not miner.escort or parked then
				workAtMine(player, squad, miner, data, mine, taken, now, delta)
			elseif root then
				escort(player, squad, miner, data, root, rocks, taken, now, delta)
			end
		end
		spread(squad.list)
		if squad.dirty and now - squad.dirty > SYNC_EVERY then
			squad.dirty = nil
			GameService.sync(player)
		end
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
	GameService.MinersChanged:Connect(rebuildSquad)
	Players.PlayerRemoving:Connect(clearSquad)
	RunService.Heartbeat:Connect(step)
end

return MinerService
