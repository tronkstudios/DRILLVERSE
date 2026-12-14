-- Combate de taladros a pie (servidor). Todo se decide aquí; el cliente solo
-- pide "atacar" y "machacar" y dibuja los efectos.
--
--  * Enemigos cubo con nivel, que salen del suelo cuando el medidor de temblor
--    de un campo llega a 100.
--  * Golpes normales con el taladro; si el golpe del jugador y el del enemigo
--    coinciden hay CHOQUE: quick time, aplastamiento o victoria instantánea
--    según la diferencia de nivel.
--  * Matar a un enemigo siempre es atravesarlo (remate); morir rompe tu taladro.
--
-- API pública: ver docs/COMBATE.md.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Config.Combat)
local Fields = require(Shared.Config.Fields)
local Formulas = require(Shared.Formulas)
local CombatFormulas = require(Shared.CombatFormulas)
local EnemyModels = require(Shared.EnemyModels)
local NumberFormat = require(Shared.NumberFormat)

local DataService = require(script.Parent.DataService)
local MapService = require(script.Parent.MapService)
local GameService = require(script.Parent.GameService)
local MissionService = require(script.Parent.MissionService)

local ENEMY_TAG = "DrillEnemy"
local RISE_TIME = 1.1
local UP = Vector3.yAxis

local CombatService = {}

local remotes = {}
local remoteFolder
local enemyFolder
local debrisFolder
local enemies = {}     -- [Model] = registro del enemigo
local fieldStates = {} -- [fieldId] = { tremor, alive, lastPlayers }
local playerStates = {} -- [Player] = { lastAttack, lastActive, clash, invulnUntil, level, lastPress }

local enemyKilled = Instance.new("BindableEvent")
local playerDefeated = Instance.new("BindableEvent")
local quakeStarted = Instance.new("BindableEvent")
CombatService.EnemyKilled = enemyKilled.Event     -- (player, info { model, fieldId, level, elite, reward, position })
CombatService.PlayerDefeated = playerDefeated.Event -- (player, enemyModel?)  muerte por choque o golpe de enemigo
CombatService.QuakeStarted = quakeStarted.Event   -- (fieldId, cantidadDeEnemigos)

------------------------------------------------------------------ ROBOTS ACOMPAÑANTES
-- Enganche opcional con MinerService (robots que siguen al jugador): ayudan en
-- combate y se quedan mirando durante los choques. Si MinerService no tiene
-- estas funciones, no pasa nada.
local MinerService = nil

local function miners(name: string, ...): any
	local fn = MinerService and MinerService[name]
	if type(fn) ~= "function" then
		return nil
	end
	local ok, result = pcall(fn, ...)
	if not ok then
		warn("[CombatService] MinerService." .. name .. " ha fallado:", result)
		return nil
	end
	return result
end

------------------------------------------------------------------ UTILIDADES
local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function unitOr(v: Vector3, fallback: Vector3): Vector3
	if v.Magnitude < 1e-3 then
		return fallback
	end
	return v.Unit
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function humanoidOf(player: Player): Humanoid?
	local character = player.Character
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function isAlive(player: Player): boolean
	local humanoid = humanoidOf(player)
	return humanoid ~= nil and humanoid.Health > 0 and rootOf(player) ~= nil
end

local function equippedDrill(player: Player): Tool?
	local character = player.Character
	if character then
		for _, item in character:GetChildren() do
			if item:IsA("Tool") and item:GetAttribute("DrillId") then
				return item
			end
		end
	end
	return nil
end

local function stateOf(player: Player)
	local ps = playerStates[player]
	if not ps then
		ps = { lastAttack = 0, lastActive = 0, clash = nil, invulnUntil = 0, level = 1, lastPress = 0 }
		playerStates[player] = ps
	end
	return ps
end

local function fieldState(fieldId: number)
	local fs = fieldStates[fieldId]
	if not fs then
		fs = { tremor = 0, alive = 0, lastPlayers = os.clock() }
		fieldStates[fieldId] = fs
	end
	return fs
end

function CombatService.playerLevel(player: Player): number
	local data = DataService.get(player)
	return data and CombatFormulas.playerLevel(data) or 1
end

-- Activa o desactiva el combate a pie para un jugador (p. ej. mientras va en
-- un mecha): los enemigos lo ignoran y no puede atacar.
function CombatService.setEnabled(player: Player, enabled: boolean)
	player:SetAttribute("CombatDisabled", not enabled)
end

local function combatEnabled(player: Player): boolean
	return player:GetAttribute("CombatDisabled") ~= true
end

-- Hasta dónde llega la punta del taladro por delante del jugador.
local function drillReach(player: Player): number
	local root = rootOf(player)
	local tool = equippedDrill(player)
	if not root or not tool then
		return 3.5
	end
	local reach = 2
	for _, part in tool:GetDescendants() do
		if part:IsA("BasePart") then
			local z = -root.CFrame:PointToObjectSpace(part.Position).Z + math.max(part.Size.X, part.Size.Z) / 2
			reach = math.max(reach, z)
		end
	end
	return math.min(reach, 12)
end

local function groundY(position: Vector3): number
	local ignore = { enemyFolder, debrisFolder }
	for _, rock in CollectionService:GetTagged("Rock") do
		table.insert(ignore, rock)
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local result = workspace:Raycast(position + Vector3.new(0, 60, 0), Vector3.new(0, -300, 0), params)
	return result and result.Position.Y or position.Y
end

-- Centro de una zona como CFrame (Y = altura del suelo). Vale para el mapa
-- nuevo (Fields[id].center) y para el antiguo (MapService.fieldCFrames).
local function fieldCFrame(fieldId: number?): CFrame?
	if not fieldId then
		return nil
	end
	local field = Fields[fieldId]
	if field and typeof(field.center) == "Vector3" then
		return CFrame.new(field.center)
	end
	return MapService.fieldCFrames and MapService.fieldCFrames[fieldId] or nil
end

local function clampToField(fieldId: number?, position: Vector3): Vector3
	local cf = fieldCFrame(fieldId)
	if not cf then
		return position
	end
	local half = Combat.FIELD_HALF_SIZE
	local p = cf:PointToObjectSpace(position)
	local clamped = cf:PointToWorldSpace(Vector3.new(math.clamp(p.X, -half, half), p.Y, math.clamp(p.Z, -half, half)))
	return Vector3.new(clamped.X, position.Y, clamped.Z)
end

------------------------------------------------------------------ ENEMIGOS
local function setState(enemy, state: string, duration: number?)
	enemy.state = state
	enemy.stateStart = os.clock()
	enemy.stateUntil = os.clock() + (duration or 0)
	enemy.model:SetAttribute("State", state)
end

local function place(enemy, yOffset: number?)
	local pos = Vector3.new(enemy.pos.X, enemy.groundY + (yOffset or 0), enemy.pos.Z)
	enemy.model:PivotTo(CFrame.lookAt(pos, pos + enemy.look))
end

local function removeEnemy(enemy)
	if enemies[enemy.model] then
		enemies[enemy.model] = nil
		if enemy.fieldId then
			local fs = fieldState(enemy.fieldId)
			fs.alive = math.max(fs.alive - 1, 0)
		end
	end
	enemy.model:Destroy()
end

-- Crea un enemigo en una posición cualquiera del mundo.
-- options (todo opcional):
--   fieldId   campo al que pertenece (no sale de él; usa su aspecto y sus minerales)
--   level     nivel (por defecto, el del campo con su variación)
--   elite     true para forzar un élite
--   look      { name, body, accent, size } para un aspecto propio
--   reward    monedas que da (por defecto, según campo y nivel)
--   target    Player al que persigue siempre (p. ej. el piloto eyectado de un mecha)
--   leash     distancia máxima de persecución si no tiene campo (por defecto 150)
--   rise      false para que aparezca ya en pie en vez de salir del suelo
function CombatService.spawnEnemyAt(position: Vector3, options)
	options = options or {}
	local fieldId = options.fieldId
	local elite = options.elite
	local level = options.level
	if not level then
		local base = fieldId and CombatFormulas.fieldBaseLevel(fieldId) or 1
		if elite == nil then
			elite = math.random() < Combat.ELITE_CHANCE
		end
		level = base + math.random(Combat.LEVEL_SPREAD[1], Combat.LEVEL_SPREAD[2]) + (elite and Combat.ELITE_BONUS or 0)
	end
	level = math.max(1, math.floor(level))
	local look = options.look or Combat.Enemies[fieldId or 1] or Combat.Enemies[1]
	local lookField = Fields[fieldId or 1]
	look = {
		name = look.name,
		size = look.size or 5,
		body = look.body or (lookField and (lookField.stone or lookField.ground)) or Color3.fromRGB(120, 120, 140),
		accent = look.accent or (lookField and lookField.accent) or Color3.fromRGB(255, 220, 90),
	}

	local model = EnemyModels.enemy(look, elite == true)
	local enemy = {
		model = model,
		fieldId = fieldId,
		level = level,
		elite = elite == true,
		maxHp = CombatFormulas.enemyMaxHp(level),
		hp = 0,
		reward = options.reward or CombatFormulas.enemyReward(fieldId or 1, level),
		size = model:GetAttribute("Size"),
		pos = flat(position),
		groundY = (fieldId and Fields[fieldId] and typeof(Fields[fieldId].center) == "Vector3") and Fields[fieldId].center.Y or groundY(position),
		look = Vector3.new(0, 0, -1),
		home = flat(position),
		leash = options.leash or 150,
		forcedTarget = options.target,
		target = nil,
		nextThink = 0,
		state = "Rising",
		stateStart = 0,
		stateUntil = 0,
		strikeFrom = flat(position),
		hasHit = false,
		accent = look.accent,
	}
	enemy.hp = enemy.maxHp

	model:SetAttribute("EnemyName", (enemy.elite and "★ " or "") .. look.name)
	model:SetAttribute("Level", level)
	model:SetAttribute("MaxHP", enemy.maxHp)
	model:SetAttribute("HP", enemy.hp)
	model:SetAttribute("Elite", enemy.elite)
	model:SetAttribute("FieldId", fieldId or 0)
	model:SetAttribute("Accent", look.accent)
	if options.rise == false then
		setState(enemy, "Chase")
		place(enemy)
	else
		setState(enemy, "Rising", RISE_TIME)
		place(enemy, -enemy.size * 1.6)
	end
	model:AddTag(ENEMY_TAG)
	model.Parent = enemyFolder

	enemies[model] = enemy
	if fieldId then
		fieldState(fieldId).alive += 1
	end
	return model
end

-- Crea un enemigo dentro de un campo (posición aleatoria si no se da).
function CombatService.spawnEnemy(fieldId: number, position: Vector3?, options)
	local cf = fieldCFrame(fieldId)
	if not cf then
		return nil
	end
	local half = Combat.FIELD_HALF_SIZE - 6
	local pos = position or cf:PointToWorldSpace(Vector3.new(math.random(-half, half), 0, math.random(-half, half)))
	local opts = table.clone(options or {})
	opts.fieldId = fieldId
	return CombatService.spawnEnemyAt(clampToField(fieldId, pos), opts)
end

function CombatService.enemyCount(fieldId: number?): number
	if fieldId then
		return fieldState(fieldId).alive
	end
	local total = 0
	for _ in enemies do
		total += 1
	end
	return total
end

function CombatService.clearEnemies(fieldId: number?)
	for _, enemy in table.clone(enemies) do
		if (not fieldId or enemy.fieldId == fieldId) and enemy.state ~= "Clash" then
			removeEnemy(enemy)
		end
	end
end

------------------------------------------------------------------ MUERTES
-- El taladro del jugador estalla en pedazos (lo ven todos).
local function shatterDrill(player: Player)
	local tool = equippedDrill(player)
	local root = rootOf(player)
	if not tool or not root then
		return
	end
	local center = root.Position
	local colors = {}
	for _, part in tool:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(colors, part.Color)
			if part.Transparency < 1 then
				local piece = part:Clone()
				for _, child in piece:GetChildren() do
					child:Destroy()
				end
				piece.Anchored = false
				piece.CanCollide = true
				piece.Massless = false
				piece.Parent = debrisFolder
				local away = unitOr(piece.Position - center, UP)
				piece.AssemblyLinearVelocity = away * math.random(12, 26) + Vector3.new(0, math.random(18, 34), 0)
				piece.AssemblyAngularVelocity = Vector3.new(math.random(-20, 20), math.random(-20, 20), math.random(-20, 20))
				Debris:AddItem(piece, 5)
				center = part.Position
			end
			part.Transparency = 1
		end
	end
	-- Esquirlas extra en forma de cubitos.
	for _ = 1, 16 do
		local shard = Instance.new("Part")
		local size = math.random(2, 6) / 10
		shard.Size = Vector3.new(size, size, size)
		shard.Color = colors[math.random(1, math.max(#colors, 1))] or Color3.fromRGB(200, 200, 210)
		shard.Material = Enum.Material.Metal
		shard.CFrame = CFrame.new(center) * CFrame.Angles(math.random() * 6, math.random() * 6, math.random() * 6)
		shard.Parent = debrisFolder
		shard.AssemblyLinearVelocity = Vector3.new(math.random(-25, 25), math.random(15, 40), math.random(-25, 25))
		Debris:AddItem(shard, 4)
	end
	remotes.Shatter:FireAllClients(player, center)
end

local endClash
local endPvpClash, updatePvpClash, mashPvp

local function onCharacterAdded(player: Player, character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10)
	if not humanoid or not humanoid:IsA("Humanoid") then
		return
	end
	humanoid.Died:Connect(function()
		shatterDrill(player)
		local ps = stateOf(player)
		ps.streak, ps.combo = 0, 0
		player:SetAttribute("KillStreak", 0)
		if ps.clash then
			endClash(player, "abort")
		end
	end)
end

local function killPlayer(player: Player, enemy)
	local humanoid = humanoidOf(player)
	if humanoid and humanoid.Health > 0 then
		humanoid.Health = 0
		playerDefeated:Fire(player, enemy and enemy.model or nil)
	end
end

-- El jugador atraviesa al enemigo: recompensa, remate y adiós.
local function killEnemy(enemy, player: Player?, noDash: boolean?)
	if enemy.state == "Dying" then
		return
	end
	setState(enemy, "Dying", Combat.FINISHER_TIME)
	enemy.hp = 0
	enemy.model:SetAttribute("HP", 0)

	local enemyPos = Vector3.new(enemy.pos.X, enemy.groundY, enemy.pos.Z)
	if player then
		local ps = stateOf(player)
		if noDash then
			-- Muerte por habilidad: revienta en el sitio, sin cinemática.
			remotes.Finisher:FireAllClients(nil, enemy.model, enemyPos, enemyPos)
		else
			ps.invulnUntil = os.clock() + Combat.FINISHER_TIME
			local root = rootOf(player)
			local from = root and root.Position or enemyPos
			local dir = unitOr(flat(enemyPos - from), -enemy.look)
			local exit = enemyPos + dir * (enemy.size / 2 + 6)
			exit = clampToField(enemy.fieldId, exit)
			exit = Vector3.new(exit.X, from.Y, exit.Z)
			remotes.Finisher:FireAllClients(player, enemy.model, from, exit)
		end

		local data = DataService.get(player)
		if data then
			-- Racha: matar seguido da más monedas.
			local now = os.clock()
			local streak = (now - (ps.lastKill or -math.huge) <= Combat.STREAK_WINDOW) and (ps.streak or 0) + 1 or 1
			ps.streak, ps.lastKill = streak, now
			player:SetAttribute("KillStreak", streak)
			local bonus = 1 + math.min(streak - 1, Combat.STREAK_MAX) * Combat.STREAK_BONUS
			local gained = GameService.addCoins(player, data, enemy.reward * bonus)
			data.enemiesBeaten = (data.enemiesBeaten or 0) + 1 -- clasificación de enemigos derrotados
			MissionService.event(player, data, "enemies", { amount = 1 })
			GameService.sync(player)
			local text = string.format("⚔️ ¡%s atravesado! +%s monedas", enemy.model:GetAttribute("EnemyName"), NumberFormat(gained))
			if streak > 1 then
				text ..= string.format(" (racha x%d, +%d %%)", streak, math.floor((bonus - 1) * 100 + 0.5))
			end
			GameService.notify(player, text)
		end
		enemyKilled:Fire(player, {
			model = enemy.model, fieldId = enemy.fieldId, level = enemy.level,
			elite = enemy.elite, reward = enemy.reward, position = enemyPos,
		})
	else
		remotes.Finisher:FireAllClients(nil, enemy.model, enemyPos, enemyPos)
	end
	task.delay(Combat.FINISHER_TIME, function()
		removeEnemy(enemy)
	end)
end

-- Mata a un enemigo desde fuera (p. ej. un mecha que lo pisa). Con jugador,
-- este lo atraviesa y cobra la recompensa.
function CombatService.killEnemy(model: Model, player: Player?)
	local enemy = enemies[model]
	if enemy then
		killEnemy(enemy, player)
	end
end

------------------------------------------------------------------ CHOQUES
local function startClash(player: Player, enemy)
	local ps = stateOf(player)
	local root = rootOf(player)
	if ps.clash or not root then
		return
	end
	local playerLevel = CombatService.playerLevel(player)
	local mode = CombatFormulas.clashMode(playerLevel, enemy.level)
	if mode == "instant" then
		remotes.ClashStart:FireAllClients(player, enemy.model, mode, playerLevel, enemy.level)
		killEnemy(enemy, player)
		return
	end

	-- Cara a cara, con las puntas de los taladros tocándose.
	local playerPos = flat(root.Position)
	local dir = unitOr(enemy.pos - playerPos, flat(root.CFrame.LookVector))
	local right = dir:Cross(UP)
	local reach = drillReach(player)
	local tipAhead = enemy.size * 1.44
	enemy.pos = playerPos + dir * (reach + tipAhead + 0.4) + right * (1.5 - enemy.size * 0.66)
	enemy.look = -dir
	enemy.target = player
	setState(enemy, "Clash")
	place(enemy)

	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
	root.CFrame = CFrame.lookAt(root.Position, root.Position + dir)

	local perPress, enemyPerSec = CombatFormulas.clashRates(playerLevel, enemy.level)
	local now = os.clock()
	ps.clash = {
		enemy = enemy,
		mode = mode,
		progress = 0.5,
		perPress = perPress,
		enemyPerSec = enemyPerSec,
		activeAt = now + Combat.CLASH_INTRO,
		endsAt = now + (mode == "crushed" and Combat.OVERWHELM_TIME or Combat.CLASH_INTRO + Combat.CLASH_MAX_TIME),
		lastSent = 0,
	}
	ps.lastActive = now
	remotes.ClashStart:FireAllClients(player, enemy.model, mode, playerLevel, enemy.level)
	miners("setSpectating", player, true, root.Position + dir * (reach + 0.2))
end

function endClash(player: Player, result: string)
	local ps = stateOf(player)
	local clash = ps.clash
	if not clash then
		return
	end
	if clash.pvp then
		endPvpClash(clash, "abort")
		return
	end
	ps.clash = nil
	miners("setSpectating", player, false)
	local enemy = clash.enemy
	local root = rootOf(player)
	if root then
		root.Anchored = false
	end
	remotes.ClashEnd:FireAllClients(player, enemy.model, result)
	if result == "win" then
		killEnemy(enemy, player)
	elseif result == "lose" then
		if enemy.state == "Clash" then
			setState(enemy, "Recover", Combat.RECOVER_TIME * 2)
		end
		killPlayer(player, enemy)
	else -- "draw" o "abort": se separan
		if enemy.state == "Clash" then
			if result == "draw" then
				enemy.pos = clampToField(enemy.fieldId, enemy.pos - enemy.look * 6)
			end
			setState(enemy, "Stagger", 1.4)
		end
		ps.invulnUntil = os.clock() + 1
	end
end

local function updateClash(player: Player, ps, dt: number)
	local clash = ps.clash
	local now = os.clock()
	if clash.pvp then
		if clash.a == player then
			updatePvpClash(clash, dt)
		end
		return
	end
	if not isAlive(player) or not enemies[clash.enemy.model] then
		endClash(player, "abort")
		return
	end
	if clash.mode == "crushed" then
		if now >= clash.endsAt then
			endClash(player, "lose")
		end
		return
	end
	if now < clash.activeAt then
		return
	end
	clash.progress -= clash.enemyPerSec * dt
	if clash.progress <= 0 then
		endClash(player, "lose")
	elseif clash.progress >= 1 then
		endClash(player, "win")
	elseif now >= clash.endsAt then
		endClash(player, "draw")
	elseif now - clash.lastSent > 0.08 then
		clash.lastSent = now
		remotes.ClashProgress:FireClient(player, clash.progress)
	end
end

local function onMash(player: Player)
	local ps = stateOf(player)
	local clash = ps.clash
	local now = os.clock()
	if not clash or clash.mode ~= "qte" or now < clash.activeAt then
		return
	end
	if now - ps.lastPress < 1 / Combat.MAX_PRESSES_PER_SEC then
		return
	end
	ps.lastPress = now
	if clash.pvp then
		mashPvp(clash, player)
		return
	end
	clash.progress += clash.perPress
	if clash.progress >= 1 then
		endClash(player, "win")
	end
end

------------------------------------------------------------------ PVP
-- Mismas reglas que contra enemigos, pero entre jugadores. Solo cuenta si los
-- dos tienen el PvP activado y están dentro de un campo (nunca en la plaza ni
-- en la mina privada, que no son campos).
local pvpKill = Instance.new("BindableEvent")
CombatService.PvpKill = pvpKill.Event -- (asesino, víctima)

local function pvpZone(player: Player): boolean
	local root = rootOf(player)
	local fieldId = root and MapService.fieldAt(root.Position)
	return fieldId ~= nil and not Combat.PVP.safeFields[fieldId]
end

local function canPvp(attacker: Player, victim: Player, now: number): boolean
	if not Combat.PVP.enabled or attacker == victim then
		return false
	end
	if attacker:GetAttribute("PvP") ~= true or victim:GetAttribute("PvP") ~= true then
		return false
	end
	if not isAlive(victim) or not combatEnabled(victim) or not pvpZone(attacker) or not pvpZone(victim) then
		return false
	end
	local vs = stateOf(victim)
	return vs.clash == nil and now >= vs.invulnUntil
end

local function findPvpTarget(player: Player, root: BasePart, now: number)
	local origin = flat(root.Position)
	local facing = unitOr(flat(root.CFrame.LookVector), Vector3.new(0, 0, -1))
	local best, bestDistance = nil, math.huge
	for _, other in Players:GetPlayers() do
		if canPvp(player, other, now) then
			local otherRoot = rootOf(other) :: BasePart
			local offset = flat(otherRoot.Position) - origin
			local distance = offset.Magnitude - 1
			if distance <= Combat.ATTACK_RANGE_PLAYER and math.abs(otherRoot.Position.Y - root.Position.Y) < 8
				and (distance < 2.5 or unitOr(offset, facing):Dot(facing) > 0.15) and distance < bestDistance then
				best, bestDistance = other, distance
			end
		end
	end
	return best, bestDistance
end

-- El ganador atraviesa al perdedor (mismo remate que con los enemigos).
local function pvpFinish(killer: Player, victim: Player)
	local killerRoot = rootOf(killer)
	local victimRoot = rootOf(victim)
	if killerRoot and victimRoot and victim.Character then
		local from = killerRoot.Position
		local dir = unitOr(flat(victimRoot.Position - from), flat(killerRoot.CFrame.LookVector))
		local exit = victimRoot.Position + dir * 7
		stateOf(killer).invulnUntil = os.clock() + Combat.FINISHER_TIME
		remotes.Finisher:FireAllClients(killer, victim.Character, from, Vector3.new(exit.X, from.Y, exit.Z))
	end
	local now = os.clock()
	stateOf(killer).pvpLock = now
	stateOf(victim).pvpLock = 0
	local humanoid = humanoidOf(victim)
	if humanoid and humanoid.Health > 0 then
		humanoid.Health = 0
	end
	-- Recompensa según el nivel de la víctima: matar principiantes casi no da nada.
	local data = DataService.get(killer)
	local killerState = stateOf(killer)
	killerState.pvpVictims = killerState.pvpVictims or {}
	local repeated = now - (killerState.pvpVictims[victim.UserId] or -math.huge) < Combat.PVP.repeatSeconds
	killerState.pvpVictims[victim.UserId] = now
	local message = "⚔️ ¡Has atravesado a " .. victim.DisplayName .. "!"
	if data then
		data.pvpKills = (data.pvpKills or 0) + 1
		if repeated then
			message ..= " (sin recompensa: acabas de matarle)"
		else
			local reward = CombatFormulas.pvpReward(CombatService.playerLevel(killer), CombatService.playerLevel(victim))
			local gained = GameService.addCoins(killer, data, reward)
			GameService.sync(killer)
			message ..= " +" .. NumberFormat(gained) .. " monedas"
		end
	end
	GameService.notify(killer, message)
	GameService.notify(victim, "💥 " .. killer.DisplayName .. " te ha roto el taladro")
	playerDefeated:Fire(victim, nil)
	pvpKill:Fire(killer, victim)
end

local function startPvpClash(a: Player, b: Player)
	local rootA, rootB = rootOf(a), rootOf(b)
	local psA, psB = stateOf(a), stateOf(b)
	if not rootA or not rootB or psA.clash or psB.clash then
		return
	end
	local levelA, levelB = CombatService.playerLevel(a), CombatService.playerLevel(b)
	-- Modo visto desde A: "crushed" (B le aplasta), "dominate" (A aplasta) o "qte".
	local mode = CombatFormulas.clashMode(levelA, levelB)
	if mode == "instant" then
		mode = "dominate"
	end

	local dir = unitOr(flat(rootB.Position - rootA.Position), flat(rootA.CFrame.LookVector))
	local right = dir:Cross(UP)
	local gap = drillReach(a) + drillReach(b) + 0.4
	for _, root in { rootA, rootB } do
		root.AssemblyLinearVelocity = Vector3.zero
		root.Anchored = true
	end
	rootA.CFrame = CFrame.lookAt(rootA.Position, rootA.Position + dir)
	-- B enfrente, desplazado para que las dos manos derechas queden en línea.
	local posB = rootA.Position + dir * gap + right * 3
	posB = Vector3.new(posB.X, rootB.Position.Y, posB.Z)
	rootB.CFrame = CFrame.lookAt(posB, posB - dir)

	local now = os.clock()
	local pressA = CombatFormulas.clashRates(levelA, levelB)
	local pressB = CombatFormulas.clashRates(levelB, levelA)
	local clash = {
		pvp = true,
		a = a,
		b = b,
		mode = mode,
		progress = 0.5, -- 1 = gana A, 0 = gana B
		pressA = pressA,
		pressB = pressB,
		activeAt = now + Combat.CLASH_INTRO,
		endsAt = now + (mode == "qte" and Combat.CLASH_INTRO + Combat.CLASH_MAX_TIME or Combat.OVERWHELM_TIME),
		lastSent = 0,
	}
	psA.clash, psB.clash = clash, clash
	psA.lastActive, psB.lastActive = now, now
	psA.pvpLock, psB.pvpLock = now, now
	remotes.ClashStart:FireAllClients(a, b.Character, mode, levelA, levelB, b)
	local middle = rootA.Position + dir * gap / 2
	miners("setSpectating", a, true, middle)
	miners("setSpectating", b, true, middle)
end

-- result: "win" (gana A), "lose" (gana B), "draw" o "abort".
function endPvpClash(clash, result: string)
	local a, b = clash.a, clash.b
	for _, who in { a, b } do
		local ps = playerStates[who]
		if ps and ps.clash == clash then
			ps.clash = nil
			ps.invulnUntil = os.clock() + 1
		end
		local root = rootOf(who)
		if root then
			root.Anchored = false
		end
		miners("setSpectating", who, false)
	end
	remotes.ClashEnd:FireAllClients(a, b.Character, result, b)
	if result == "win" then
		pvpFinish(a, b)
	elseif result == "lose" then
		pvpFinish(b, a)
	end
end

function updatePvpClash(clash, _dt: number)
	local now = os.clock()
	if not isAlive(clash.a) or not isAlive(clash.b) or not clash.a.Parent or not clash.b.Parent then
		endPvpClash(clash, "abort")
	elseif clash.mode ~= "qte" then
		if now >= clash.endsAt then
			endPvpClash(clash, clash.mode == "dominate" and "win" or "lose")
		end
	elseif now >= clash.endsAt then
		endPvpClash(clash, "draw")
	elseif now - clash.lastSent > 0.08 then
		clash.lastSent = now
		remotes.ClashProgress:FireClient(clash.a, clash.progress)
		remotes.ClashProgress:FireClient(clash.b, 1 - clash.progress)
	end
end

function mashPvp(clash, player: Player)
	if player == clash.a then
		clash.progress += clash.pressA
	else
		clash.progress -= clash.pressB
	end
	if clash.progress >= 1 then
		endPvpClash(clash, "win")
	elseif clash.progress <= 0 then
		endPvpClash(clash, "lose")
	end
end

-- Golpe de un jugador a otro (o choque, si los dos atacan a la vez).
local function pvpAttack(attacker: Player, victim: Player, now: number)
	local as, vs = stateOf(attacker), stateOf(victim)
	as.pvpLock, vs.pvpLock = now, now
	-- ¿El otro también acaba de atacar mirándome? -> choque.
	local rootA, rootV = rootOf(attacker) :: BasePart, rootOf(victim) :: BasePart
	local toAttacker = unitOr(flat(rootA.Position - rootV.Position), Vector3.new(0, 0, -1))
	if now - vs.lastAttack <= Combat.CLASH_WINDOW and flat(rootV.CFrame.LookVector):Dot(toAttacker) > 0.15 then
		startPvpClash(attacker, victim)
		return
	end
	local humanoid = humanoidOf(victim) :: Humanoid
	local diff = CombatService.playerLevel(attacker) - CombatService.playerLevel(victim)
	local damage = math.clamp(Combat.PVP.baseDamage * Combat.DAMAGE_GROWTH ^ diff, 2, 1000)
	remotes.PlayerHit:FireAllClients(victim, attacker.Character, damage)
	if damage >= humanoid.Health then
		pvpFinish(attacker, victim)
	else
		humanoid:TakeDamage(damage)
	end
end

------------------------------------------------------------------ HABILIDADES
-- Cada taladro tiene una habilidad (Combat.Abilities). El servidor decide a
-- quién alcanza y cuánto daño hace; los clientes dibujan el efecto.
local function abilityTargets(def, origin: Vector3, dir: Vector3)
	local flatOrigin = flat(origin)
	local list = {}
	local function inShape(position: Vector3, size: number): boolean
		local rel = position - flatOrigin
		if def.shape == "line" then
			local along = rel:Dot(dir)
			local across = (rel - dir * along).Magnitude
			return along >= -1 and along <= def.length + size / 2 and across <= def.width / 2 + size / 2
		end
		return rel.Magnitude <= (def.radius or def.range) + size / 2
	end
	for _, enemy in enemies do
		if enemy.state ~= "Dying" and enemy.state ~= "Rising" and enemy.state ~= "Clash" and inShape(enemy.pos, enemy.size) then
			table.insert(list, enemy)
		end
	end
	if def.shape == "chain" then
		-- Salta del más cercano al siguiente más cercano.
		local chain, from = {}, flatOrigin
		while #chain < def.count and #list > 0 do
			local bestIndex, bestDistance = 0, def.range
			for index, enemy in list do
				local distance = (enemy.pos - from).Magnitude - enemy.size / 2
				if distance <= bestDistance then
					bestIndex, bestDistance = index, distance
				end
			end
			if bestIndex == 0 then
				break
			end
			local enemy = table.remove(list, bestIndex)
			table.insert(chain, enemy)
			from = enemy.pos
		end
		return chain, inShape
	end
	return list, inShape
end

local function abilityStrike(player: Player, def, origin: Vector3, dir: Vector3, power: number)
	local now = os.clock()
	local targets, inShape = abilityTargets(def, origin, dir)
	local points = {}
	for _, enemy in targets do
		table.insert(points, Vector3.new(enemy.pos.X, enemy.groundY + enemy.size * 0.8, enemy.pos.Z))
		local damage = power * def.mult
		enemy.hp -= damage
		enemy.model:SetAttribute("HP", math.max(enemy.hp, 0))
		enemy.target = enemy.target or player
		if enemy.hp <= 0 then
			killEnemy(enemy, player, true)
		else
			remotes.Hit:FireAllClients(enemy.model, damage, player, 3)
			if def.stagger and def.stagger > 0 then
				setState(enemy, "Stagger", def.stagger)
			end
		end
	end
	-- PvP: mismas condiciones que un golpe normal.
	if def.shape ~= "chain" then
		for _, other in Players:GetPlayers() do
			local otherRoot = rootOf(other)
			if otherRoot and canPvp(player, other, now) and inShape(flat(otherRoot.Position), 2) then
				local humanoid = humanoidOf(other) :: Humanoid
				local diff = CombatService.playerLevel(player) - CombatService.playerLevel(other)
				local damage = math.clamp(Combat.PVP.baseDamage * Combat.DAMAGE_GROWTH ^ diff * def.mult * Combat.ABILITY_PVP_MULT, 2, 1000)
				stateOf(player).pvpLock, stateOf(other).pvpLock = now, now
				table.insert(points, otherRoot.Position)
				remotes.PlayerHit:FireAllClients(other, player.Character, damage)
				if damage >= humanoid.Health then
					pvpFinish(player, other)
				else
					humanoid:TakeDamage(damage)
				end
			end
		end
	end
	return points
end

-- Lanza una habilidad por nombre. origin/dir/power son opcionales (por
-- defecto: posición, dirección y potencia del jugador). Sirve también para
-- que otros sistemas (mechas) reutilicen las habilidades con su propia potencia.
function CombatService.useAbility(player: Player, abilityName: string, origin: Vector3?, dir: Vector3?, power: number?): boolean
	local def = Combat.Abilities[abilityName]
	local root = rootOf(player)
	local data = DataService.get(player)
	if not def or not root or not isAlive(player) then
		return false
	end
	local from = origin or root.Position
	local aim = unitOr(flat(dir or root.CFrame.LookVector), Vector3.new(0, 0, -1))
	local strength = power or (data and Formulas.power(data)) or 1
	stateOf(player).lastActive = os.clock()
	local points = abilityStrike(player, def, from, aim, strength)
	remotes.Ability:FireAllClients(player, abilityName, from, aim, points)
	for tick = 2, def.ticks or 1 do
		task.delay((tick - 1) * (def.interval or 0.3), function()
			local current = rootOf(player)
			if current and isAlive(player) and not stateOf(player).clash then
				abilityStrike(player, def, current.Position, aim, strength)
			end
		end)
	end
	return true
end

local function onAbility(player: Player)
	local ps = stateOf(player)
	local tool = equippedDrill(player)
	local now = os.clock()
	if not tool or ps.clash or not combatEnabled(player) or not isAlive(player) then
		return
	end
	local style = CombatFormulas.drillStyle(tool:GetAttribute("DrillId"))
	local def = Combat.Abilities[style.ability]
	if not def or now - (ps.lastAbility or -math.huge) < def.cooldown * 0.95 then
		return
	end
	ps.lastAbility = now
	if def.dash then
		ps.invulnUntil = math.max(ps.invulnUntil, now + 0.5) -- no te pegan mientras embistes
	end
	CombatService.useAbility(player, style.ability)
end

-- Esquiva: un paso rápido con un instante de invulnerabilidad.
local function onDodge(player: Player)
	local ps = stateOf(player)
	local now = os.clock()
	if not isAlive(player) or ps.clash or not combatEnabled(player) or now - (ps.lastDodge or 0) < Combat.DODGE_COOLDOWN * 0.9 then
		return
	end
	ps.lastDodge = now
	ps.lastActive = now
	ps.invulnUntil = math.max(ps.invulnUntil, now + Combat.DODGE_INVULN)
	remotes.Dodge:FireAllClients(player)
end

local function onTogglePvp(player: Player, wanted)
	local ps = stateOf(player)
	local now = os.clock()
	if not Combat.PVP.enabled or ps.clash or now - (ps.lastToggle or 0) < 1 then
		return
	end
	local on = player:GetAttribute("PvP") == true
	local target = if type(wanted) == "boolean" then wanted else not on
	if on and not target and now - (ps.pvpLock or 0) < Combat.PVP.lockSeconds then
		GameService.notify(player, "⚔️ No puedes quitar el PvP en mitad de una pelea")
		return
	end
	ps.lastToggle = now
	player:SetAttribute("PvP", target)
	GameService.notify(player, target and "⚔️ PvP ACTIVADO: otros jugadores con PvP pueden atacarte en los campos" or "🕊️ PvP desactivado")
end

function CombatService.setPvp(player: Player, on: boolean)
	player:SetAttribute("PvP", on)
end

------------------------------------------------------------------ ATAQUE DEL JUGADOR
local function findTarget(player: Player, root: BasePart)
	local origin = flat(root.Position)
	local facing = unitOr(flat(root.CFrame.LookVector), Vector3.new(0, 0, -1))
	local best, bestDistance = nil, math.huge
	for _, enemy in enemies do
		if enemy.state ~= "Dying" and enemy.state ~= "Rising" and enemy.state ~= "Clash" then
			local offset = enemy.pos - origin
			local distance = offset.Magnitude - enemy.size / 2
			local height = math.abs(root.Position.Y - enemy.groundY)
			if distance <= Combat.ATTACK_RANGE_PLAYER and height < enemy.size * 2 + 6 then
				-- Muy cerca vale cualquier ángulo; si no, tiene que estar delante.
				if (distance < 2.5 or unitOr(offset, facing):Dot(facing) > 0.15) and distance < bestDistance then
					best, bestDistance = enemy, distance
				end
			end
		end
	end
	return best
end

local function onAttack(player: Player)
	local data = DataService.get(player)
	local root = rootOf(player)
	local ps = stateOf(player)
	local now = os.clock()
	if not data or not root or not isAlive(player) or ps.clash or not combatEnabled(player) then
		return
	end
	if now - ps.lastAttack < Combat.ATTACK_COOLDOWN * 0.85 or not equippedDrill(player) then
		return
	end
	-- Combo: el tercer golpe seguido es un golpe fuerte.
	local step = 1
	if now - ps.lastAttack <= Combat.COMBO_RESET then
		step = (ps.combo or 0) % 3 + 1
	end
	ps.combo = step
	ps.lastAttack = now
	ps.lastActive = now
	remotes.Swing:FireAllClients(player, step)

	local enemy = findTarget(player, root)
	local rival, rivalDistance = findPvpTarget(player, root, now)
	if rival and (not enemy or rivalDistance < (enemy.pos - flat(root.Position)).Magnitude - enemy.size / 2) then
		pvpAttack(player, rival, now)
		return
	end
	if not enemy then
		return
	end

	-- ¿Atacan a la vez? -> choque de taladros.
	if enemy.target == player then
		local windupClash = enemy.state == "Windup" and enemy.stateUntil - now <= Combat.CLASH_WINDOW
		local strikeClash = enemy.state == "Strike" and not enemy.hasHit and now - enemy.stateStart <= Combat.CLASH_WINDOW
		if windupClash or strikeClash then
			startClash(player, enemy)
			return
		end
	end

	local damage = Formulas.power(data) * Combat.ATTACK_DAMAGE_MULT
	if step == 3 then
		damage *= Combat.COMBO_FINISHER_MULT
		-- El golpe fuerte empuja y aturde, salvo que el enemigo ya esté atacando.
		if enemy.state == "Chase" or enemy.state == "Recover" or enemy.state == "Stagger" then
			local push = unitOr(enemy.pos - flat(root.Position), -enemy.look)
			enemy.pos = clampToField(enemy.fieldId, enemy.pos + push * Combat.COMBO_KNOCKBACK)
			setState(enemy, "Stagger", Combat.COMBO_STAGGER)
		end
	end
	enemy.hp -= damage
	enemy.model:SetAttribute("HP", math.max(enemy.hp, 0))
	if not enemy.target then
		enemy.target = player
	end
	if enemy.hp <= 0 then
		killEnemy(enemy, player)
	else
		remotes.Hit:FireAllClients(enemy.model, damage, player, step)
	end
end

------------------------------------------------------------------ IA
local function validTarget(enemy, player: Player, now: number): boolean
	if not isAlive(player) or not combatEnabled(player) then
		return false
	end
	local root = rootOf(player) :: BasePart
	local distance = (flat(root.Position) - enemy.pos).Magnitude
	if enemy.forcedTarget == player then
		return distance <= enemy.leash
	end
	if now - stateOf(player).lastActive > Combat.ENGAGED_SECONDS then
		return false
	end
	if enemy.fieldId then
		return MapService.fieldAt(root.Position) == enemy.fieldId and distance <= Combat.AGGRO_RANGE
	end
	return distance <= math.min(Combat.AGGRO_RANGE, enemy.leash)
end

local function pickTarget(enemy, now: number)
	if enemy.forcedTarget and enemy.forcedTarget.Parent and validTarget(enemy, enemy.forcedTarget, now) then
		return enemy.forcedTarget
	end
	local best, bestDistance = nil, math.huge
	for _, player in Players:GetPlayers() do
		if validTarget(enemy, player, now) then
			local root = rootOf(player) :: BasePart
			local distance = (flat(root.Position) - enemy.pos).Magnitude
			if player == enemy.target then
				distance -= 10 -- no cambia de objetivo por poca cosa
			end
			if distance < bestDistance then
				best, bestDistance = player, distance
			end
		end
	end
	return best
end

local function strikeHit(enemy, now: number)
	local player = enemy.target
	if not player or not isAlive(player) then
		return
	end
	local ps = stateOf(player)
	if ps.clash or now < ps.invulnUntil then
		return
	end
	local root = rootOf(player) :: BasePart
	local offset = flat(root.Position) - enemy.pos
	if offset.Magnitude > enemy.size / 2 + 5.5 or unitOr(offset, enemy.look):Dot(enemy.look) < 0.25 then
		return -- esquivado
	end
	local humanoid = humanoidOf(player) :: Humanoid
	local damage = CombatFormulas.enemyDamage(enemy.level, CombatService.playerLevel(player))
	remotes.PlayerHit:FireAllClients(player, enemy.model, damage)
	if damage >= humanoid.Health then
		killPlayer(player, enemy)
	else
		humanoid:TakeDamage(damage)
	end
end

local function updateEnemy(enemy, dt: number, now: number)
	local state = enemy.state
	if state == "Dying" or state == "Clash" then
		return
	end
	if state == "Rising" then
		local alpha = math.clamp((now - enemy.stateStart) / RISE_TIME, 0, 1)
		place(enemy, -enemy.size * 1.6 * (1 - alpha) ^ 2)
		if alpha >= 1 then
			setState(enemy, "Chase")
		end
		return
	end

	if now >= enemy.nextThink then
		enemy.nextThink = now + 0.3
		enemy.target = pickTarget(enemy, now)
	end
	local target = enemy.target
	local targetRoot = target and rootOf(target)
	local toTarget = targetRoot and (flat(targetRoot.Position) - enemy.pos) or nil
	local hop = 0

	if state == "Chase" then
		if toTarget then
			local distance = toTarget.Magnitude
			local dir = unitOr(toTarget, enemy.look)
			enemy.look = unitOr(enemy.look:Lerp(dir, math.min(dt * 8, 1)), dir)
			local reach = Combat.ATTACK_RANGE + enemy.size / 2
			if distance > reach * 0.85 then
				enemy.pos = clampToField(enemy.fieldId, enemy.pos + dir * math.min(Combat.ENEMY_SPEED * dt, distance))
				hop = math.abs(math.sin(now * 9)) * 0.7
			elseif not stateOf(target).clash then
				setState(enemy, "Windup", Combat.WINDUP_TIME)
			end
		else
			-- Sin objetivo: vuelve poco a poco a su sitio.
			local back = enemy.home - enemy.pos
			if back.Magnitude > 3 then
				local dir = back.Unit
				enemy.look = unitOr(enemy.look:Lerp(dir, math.min(dt * 4, 1)), dir)
				enemy.pos += dir * Combat.ENEMY_SPEED * 0.5 * dt
				hop = math.abs(math.sin(now * 6)) * 0.4
			end
		end
	elseif state == "Windup" then
		if toTarget then
			local dir = unitOr(toTarget, enemy.look)
			enemy.look = unitOr(enemy.look:Lerp(dir, math.min(dt * 5, 1)), dir)
		end
		-- Se echa hacia atrás para coger impulso.
		local alpha = math.clamp((now - enemy.stateStart) / Combat.WINDUP_TIME, 0, 1)
		enemy.pullback = -1.5 * math.sin(alpha * math.pi / 2)
		if now >= enemy.stateUntil then
			enemy.pullback = 0
			enemy.strikeFrom = enemy.pos
			enemy.hasHit = false
			setState(enemy, "Strike", Combat.STRIKE_TIME)
		end
	elseif state == "Strike" then
		local alpha = math.clamp((now - enemy.stateStart) / Combat.STRIKE_TIME, 0, 1)
		local lunge = math.sin(alpha * math.pi) * 3.5
		enemy.pos = clampToField(enemy.fieldId, enemy.strikeFrom + enemy.look * lunge)
		if alpha >= 0.5 and not enemy.hasHit then
			enemy.hasHit = true
			strikeHit(enemy, now)
		end
		if now >= enemy.stateUntil and enemy.state == "Strike" then
			enemy.pos = enemy.strikeFrom
			setState(enemy, "Recover", Combat.RECOVER_TIME)
		end
	elseif state == "Recover" or state == "Stagger" then
		if now >= enemy.stateUntil then
			setState(enemy, "Chase")
		end
	end

	if enemy.state ~= "Clash" and enemy.state ~= "Dying" then
		local pullback = enemy.state == "Windup" and (enemy.pullback or 0) or 0
		local pos = Vector3.new(enemy.pos.X, enemy.groundY + hop, enemy.pos.Z) + enemy.look * pullback
		enemy.model:PivotTo(CFrame.lookAt(pos, pos + enemy.look))
	end
end

local function separate()
	local list = {}
	for _, enemy in enemies do
		if enemy.state == "Chase" then
			table.insert(list, enemy)
		end
	end
	for i = 1, #list do
		for j = i + 1, #list do
			local a, b = list[i], list[j]
			local offset = a.pos - b.pos
			local minimum = (a.size + b.size) / 2 + 1
			if offset.Magnitude < minimum then
				local push = unitOr(offset, Vector3.new(1, 0, 0)) * (minimum - offset.Magnitude) / 2
				a.pos += push
				b.pos -= push
			end
		end
	end
end

------------------------------------------------------------------ TEMBLOR
local function tremorEnabled(fieldId: number): boolean
	return Fields[fieldId] ~= nil and fieldCFrame(fieldId) ~= nil and not Combat.TREMOR.disabledFields[fieldId]
end

local function activePlayersIn(fieldId: number, now: number)
	local list = {}
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and isAlive(player) and combatEnabled(player) and MapService.fieldAt(root.Position) == fieldId
			and now - stateOf(player).lastActive <= Combat.ENGAGED_SECONDS then
			table.insert(list, player)
		end
	end
	return list
end

-- ¡Terremoto! Salen enemigos del suelo cerca de los jugadores del campo.
function CombatService.triggerQuake(fieldId: number): number
	if not fieldCFrame(fieldId) then
		return 0
	end
	local fs = fieldState(fieldId)
	fs.tremor = 0
	local now = os.clock()
	local players = activePlayersIn(fieldId, now)
	local wave = Combat.TREMOR.wave
	local count = math.random(wave[1], wave[2]) + math.max(#players - 1, 0)
	count = math.min(count, Combat.TREMOR.maxEnemiesPerField - fs.alive)
	local cf = fieldCFrame(fieldId) :: CFrame
	for _ = 1, count do
		local position
		local anchor = #players > 0 and rootOf(players[math.random(1, #players)])
		if anchor then
			local angle = math.random() * math.pi * 2
			local radius = math.random(14, 28)
			position = anchor.Position + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
			position = Vector3.new(position.X, cf.Position.Y, position.Z)
		end
		task.delay(math.random() * 0.8, CombatService.spawnEnemy, fieldId, position)
	end
	if count > 0 then
		remotes.Quake:FireAllClients(fieldId, count)
		quakeStarted:Fire(fieldId, count)
	end
	return count
end

function CombatService.getTremor(fieldId: number): number
	return fieldState(fieldId).tremor
end

function CombatService.addTremor(fieldId: number, amount: number)
	if not tremorEnabled(fieldId) then
		return
	end
	local fs = fieldState(fieldId)
	fs.tremor = math.clamp(fs.tremor + amount, 0, 100)
	if fs.tremor >= 100 then
		if fs.alive < Combat.TREMOR.maxEnemiesPerField then
			CombatService.triggerQuake(fieldId)
		else
			fs.tremor = 99 -- campo lleno: espera a que maten alguno
		end
	end
end

-- Taladrar rocas hace temblar el campo. Se escucha el mismo remote "Drill" del
-- juego base, así no hay que tocar GameService.
local function onDrill(player: Player, rock)
	if typeof(rock) ~= "Instance" or not rock:IsA("BasePart") or not rock:HasTag("Rock") then
		return
	end
	local ps = stateOf(player)
	local now = os.clock()
	local root = rootOf(player)
	if now - (ps.lastDrill or 0) < 0.15 or not root or (root.Position - rock.Position).Magnitude > 40 then
		return
	end
	ps.lastDrill = now
	ps.lastActive = now
	local fieldId = rock:GetAttribute("FieldId")
	-- Las minas privadas (rocas con dueño) no hacen temblar nada, y solo cuenta
	-- taladrar estando dentro de la zona.
	if type(fieldId) ~= "number" or rock:GetAttribute("OwnerId") ~= nil or MapService.fieldAt(root.Position) ~= fieldId then
		return
	end
	CombatService.addTremor(fieldId, Combat.TREMOR.perHit)
	task.defer(function()
		if not rock:HasTag("Rock") then
			CombatService.addTremor(fieldId, Combat.TREMOR.perRockBroken)
		end
	end)
end

local function slowTick(dt: number)
	local now = os.clock()
	local occupied = {}
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		local fieldId = root and MapService.fieldAt(root.Position) or 0
		player:SetAttribute("CombatField", fieldId)
		player:SetAttribute("CombatLevel", CombatService.playerLevel(player))
		if fieldId ~= 0 then
			occupied[fieldId] = true
		end
	end
	-- Robots acompañantes: atacan al enemigo que ha fijado a su dueño. Le bajan
	-- la vida pero el golpe final (atravesarlo) siempre es del jugador.
	for _, player in Players:GetPlayers() do
		local ps = stateOf(player)
		local root = rootOf(player)
		local best, bestDistance = nil, Combat.FOLLOWER_RANGE
		if root and isAlive(player) and combatEnabled(player) then
			for _, enemy in enemies do
				if enemy.target == player and enemy.state ~= "Dying" and enemy.state ~= "Rising" then
					local distance = (enemy.pos - flat(root.Position)).Magnitude
					if distance < bestDistance then
						best, bestDistance = enemy, distance
					end
				end
			end
		end
		local model = best and best.model or nil
		if ps.followerTarget ~= model then
			ps.followerTarget = model
			miners("setCombatTarget", player, model)
		end
		if best and best.state ~= "Clash" then
			local dps = miners("followerDps", player)
			local floor = best.maxHp * Combat.FOLLOWER_MIN_HP
			if type(dps) == "number" and dps > 0 and best.hp > floor then
				best.hp = math.max(best.hp - dps * Combat.FOLLOWER_DAMAGE_MULT * dt, floor)
				best.model:SetAttribute("HP", best.hp)
			end
		end
	end

	for fieldId in Fields do
		local fs = fieldState(fieldId)
		if tremorEnabled(fieldId) then
			if #activePlayersIn(fieldId, now) > 0 then
				CombatService.addTremor(fieldId, Combat.TREMOR.perSecondWithPlayers * dt)
			elseif not occupied[fieldId] then
				fs.tremor = math.max(fs.tremor - Combat.TREMOR.decayPerSecond * dt, 0)
			end
		end
		if occupied[fieldId] then
			fs.lastPlayers = now
		elseif fs.alive > 0 and now - fs.lastPlayers > Combat.TREMOR.despawnAfter then
			CombatService.clearEnemies(fieldId)
		end
		remoteFolder:SetAttribute("Tremor" .. fieldId, math.floor(fs.tremor))
	end
end

------------------------------------------------------------------ ARRANQUE
function CombatService.start()
	assert(MapService.fieldAt, "[CombatService] MapService necesita fieldAt")
	local minerModule = script.Parent:FindFirstChild("MinerService")
	if minerModule and minerModule:IsA("ModuleScript") then
		local ok, result = pcall(require, minerModule)
		if ok and type(result) == "table" then
			MinerService = result
		end
	end

	remoteFolder = Instance.new("Folder")
	remoteFolder.Name = "CombatRemotes"
	for _, name in {
		"Attack", "Mash", "TogglePvP", -- cliente -> servidor
		"Ability", "Dodge", -- los dos sentidos: el cliente pide esquivar y el servidor lo anuncia
		"Swing", "Hit", "PlayerHit", "ClashStart", "ClashProgress", "ClashEnd", "Finisher", "Shatter", "Quake", -- servidor -> cliente
	} do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = remoteFolder
		remotes[name] = remote
	end
	remoteFolder.Parent = ReplicatedStorage
	CombatService.remotes = remotes

	enemyFolder = Instance.new("Folder")
	enemyFolder.Name = "CombatEnemies"
	enemyFolder.Parent = workspace
	debrisFolder = Instance.new("Folder")
	debrisFolder.Name = "CombatDebris"
	debrisFolder.Parent = workspace

	remotes.Attack.OnServerEvent:Connect(onAttack)
	remotes.Mash.OnServerEvent:Connect(onMash)
	remotes.TogglePvP.OnServerEvent:Connect(onTogglePvp)
	remotes.Dodge.OnServerEvent:Connect(onDodge)
	remotes.Ability.OnServerEvent:Connect(onAbility)
	local baseRemotes = ReplicatedStorage:FindFirstChild("Remotes")
	local drill = baseRemotes and baseRemotes:FindFirstChild("Drill")
	if drill and drill:IsA("RemoteEvent") then
		drill.OnServerEvent:Connect(onDrill)
	else
		warn("[CombatService] no encuentro Remotes.Drill: llama a CombatService.start() después de GameService.start()")
	end

	local function onPlayerAdded(player: Player)
		stateOf(player)
		player.CharacterAdded:Connect(function(character)
			onCharacterAdded(player, character)
		end)
		if player.Character then
			task.spawn(onCharacterAdded, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in Players:GetPlayers() do
		onPlayerAdded(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		local ps = playerStates[player]
		if ps and ps.clash then
			endClash(player, "abort")
		end
		playerStates[player] = nil
		miners("setCombatTarget", player, nil)
		for _, enemy in enemies do
			if enemy.forcedTarget == player then
				enemy.forcedTarget = nil
			end
			if enemy.target == player then
				enemy.target = nil
			end
		end
	end)

	local accumulator = 0
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for player, ps in playerStates do
			if ps.clash then
				updateClash(player, ps, dt)
			end
		end
		for _, enemy in enemies do
			updateEnemy(enemy, dt, now)
		end
		separate()
		accumulator += dt
		if accumulator >= 0.5 then
			slowTick(accumulator)
			accumulator = 0
		end
	end)
end

return CombatService
