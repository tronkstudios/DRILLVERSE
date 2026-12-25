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
local Combate = require(Shared.Config.Combate) -- en pausa con ON = false: nada nace, nadie pega ni recibe
local Fields = require(Shared.Config.Fields)
local Formulas = require(Shared.Formulas)
local CombatFormulas = require(Shared.CombatFormulas)
local Zonas = require(Shared.Zonas)
local EnemyModels = require(Shared.EnemyModels)
local NumberFormat = require(Shared.NumberFormat)

local DataService = require(script.Parent.DataService)
local MapService = require(script.Parent.MapService)
local GameService = require(script.Parent.GameService)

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
CombatService.PlayerDefeated = playerDefeated.Event -- (player, enemyModel?, rescued?)  sin vida por un enemigo (rescued = true: no ha muerto, Combat.ENEMIES_KILL)
CombatService.QuakeStarted = quakeStarted.Event   -- (fieldId, cantidadDeEnemigos)
local bossStarted = Instance.new("BindableEvent")
local bossDefeated = Instance.new("BindableEvent")
CombatService.BossStarted = bossStarted.Event     -- (fieldId, modelo)
CombatService.BossDefeated = bossDefeated.Event   -- (fieldId, { jugadores que participaron }, modelo)
local bossPhase = Instance.new("BindableEvent")
CombatService.BossPhase = bossPhase.Event         -- (modelo, fase) en el servidor, p. ej. para refuerzos del PvE

------------------------------------------------------------------ MODIFICADORES (Brainbots, trofeos)
-- Otro sistema (BrainbotService) puede cambiar cuánto pega y cuánto recibe un jugador:
--   CombatService.setModifier(function(player, enemyModel?) return { dealt, taken, reach } end)
-- dealt = x daño que hace, taken = x daño que recibe de los enemigos, reach = studs de alcance
-- extra del golpe. Sin modificador (o si falla) todo queda como siempre.
local modifier = nil
function CombatService.setModifier(fn)
	modifier = fn
end
local function modOf(player: Player, model: Model?)
	if not modifier then
		return nil
	end
	local ok, result = pcall(modifier, player, model)
	if ok and type(result) == "table" then
		return result
	end
	if not ok then
		warn("[CombatService] modificador:", result)
	end
	return nil
end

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
-- MissionService es opcional (misiones y progresión): si existe y tiene la
-- función, se llama; si no, no pasa nada.
local MissionService = nil
local function missions(name: string, ...): any
	local fn = MissionService and MissionService[name]
	if type(fn) == "function" then
		local ok, result = pcall(fn, ...)
		if ok then
			return result
		end
		warn("[CombatService] MissionService." .. name .. ": " .. tostring(result))
	end
	return nil
end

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

-- Quien va en vagoneta (atributo OnRails en el personaje) ni pega ni recibe: el ForceField del
-- viaje solo frena TakeDamage, y un golpe mortal pone Health = 0 directamente.
local function combatEnabled(player: Player): boolean
	if not Combate.ON then
		return false
	end
	local character = player.Character
	if character and character:GetAttribute("OnRails") then
		return false
	end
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

-- Filtro de los raycast al suelo (se rehace cada 2 s: ignora enemigos,
-- escombros, rocas y personajes).
local groundParams: RaycastParams? = nil
local groundParamsAt = 0

local function groundFilter(): RaycastParams
	local now = os.clock()
	if groundParams and now - groundParamsAt < 2 then
		return groundParams
	end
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
	groundParams, groundParamsAt = params, now
	return params
end

local function groundY(position: Vector3): number
	-- Dentro de la mina por plantas, el suelo es el de su planta: desde arriba daría con la montaña.
	local zone = Zonas.at(position)
	local high = if zone and Zonas.planta(zone, position) then 8 else 60
	local result = workspace:Raycast(position + Vector3.new(0, high, 0), Vector3.new(0, -300, 0), groundFilter())
	return result and result.Position.Y or position.Y
end

local function fieldCFrame(fieldId: number?): CFrame?
	if not fieldId then
		return nil
	end
	local field = Fields[fieldId]
	-- Zona de paisaje abierto (Pradera y Bosque de Setas, 19-12): su centro ya no es la parcela
	-- antigua (Fields[n].center), sino el de su área (Fields[n].area, ver shared/Zonas).
	if field and field.area and typeof(field.area.center) == "Vector3" then
		return CFrame.new(field.area.center)
	end
	if field and typeof(field.center) == "Vector3" then
		return CFrame.new(field.center)
	end
	return MapService.fieldCFrames and MapService.fieldCFrames[fieldId] or nil
end

-- ¿Zona de paisaje abierto? (rectángulo grande con relieve en vez del cuadrado de 140 studs)
local function openArea(fieldId: number?)
	local field = fieldId and Fields[fieldId]
	return field and field.area or nil
end

local function clampToField(fieldId: number?, position: Vector3): Vector3
	local area = openArea(fieldId)
	if area then
		-- En el paisaje abierto no salen de su rectángulo (con 6 studs de margen). Antes se les
		-- recortaba al cuadrado de la parcela antigua, a 2000 studs del jugador: nunca llegaban.
		local d = position - area.center
		local hx, hz = math.max(area.half.X - 6, 1), math.max(area.half.Z - 6, 1)
		return Vector3.new(area.center.X + math.clamp(d.X, -hx, hx), position.Y, area.center.Z + math.clamp(d.Z, -hz, hz))
	end
	local cf = fieldCFrame(fieldId)
	if not cf then
		return position
	end
	local half = Combat.FIELD_HALF_SIZE
	local p = cf:PointToObjectSpace(position)
	local clamped = cf:PointToWorldSpace(Vector3.new(math.clamp(p.X, -half, half), p.Y, math.clamp(p.Z, -half, half)))
	return Vector3.new(clamped.X, position.Y, clamped.Z)
end

-- Relieve: quien tenga un mapa con desniveles puede registrar aquí una función
-- barata (x, z, yActual) -> altura del suelo (o nil para no cambiarla). Si no hay, se usa un raycast cada 0,15 s.
CombatService.groundAt = nil :: ((number, number, number) -> number?)?

-- Altura del suelo bajo un punto para un enemigo que anda por terreno con relieve.
local function terrainY(enemy, position: Vector3): number
	local custom = CombatService.groundAt
	if custom then
		-- Tercer argumento: su altura actual (para mapas con islas encima del suelo).
		local ok, y = pcall(custom, position.X, position.Z, enemy.groundY)
		return ok and type(y) == "number" and y or enemy.groundY -- nil = se queda a su altura
	end
	-- Raycast desde un poco por encima de donde está, para no dar con techos ni copas.
	local from = Vector3.new(position.X, enemy.groundY + Combat.MAX_STEP_UP + 4, position.Z)
	local result = workspace:Raycast(from, Vector3.new(0, -80, 0), groundFilter())
	return result and result.Position.Y or enemy.groundY
end

-- Mueve a un enemigo hacia un punto. En su zona (suelo plano) va directo; en
-- terreno con relieve sigue el suelo y no sube escalones de más de MAX_STEP_UP:
-- si se topa con uno, prueba a rodearlo. Devuelve false si no ha podido avanzar.
local function moveEnemy(enemy, dir: Vector3, distance: number, now: number): boolean
	if not enemy.terrain then
		enemy.pos = clampToField(enemy.fieldId, enemy.pos + dir * distance)
		return true
	end
	local sideways = dir:Cross(UP)
	local turn = enemy.detour or 1
	for _, attempt in { dir, (dir + sideways * turn).Unit, (dir - sideways * turn).Unit, sideways * turn } do
		local ahead = enemy.pos + attempt * distance
		-- Con función de relieve se mira cada paso; con raycast, cada 0,15 s (y siempre al rodear).
		local probe = enemy.pos + attempt * math.max(distance, enemy.size * 0.6)
		local y
		if CombatService.groundAt or attempt ~= dir or now >= (enemy.nextGround or 0) then
			y = terrainY(enemy, probe)
			enemy.nextGround = now + 0.15
			enemy.aheadY = y
		else
			y = enemy.aheadY or enemy.groundY
		end
		if y - enemy.groundY <= Combat.MAX_STEP_UP and enemy.groundY - y <= Combat.MAX_STEP_DOWN then
			enemy.pos = clampToField(enemy.fieldId, ahead) -- sin zona no recorta; en el paisaje abierto, a su área
			-- La altura se acerca a la del suelo de delante poco a poco (sin teletransportes).
			enemy.groundY += math.clamp(y - enemy.groundY, -40 * distance / math.max(Combat.ENEMY_SPEED, 1), 40 * distance / math.max(Combat.ENEMY_SPEED, 1))
			if attempt ~= dir then
				enemy.detour = turn
			end
			return true
		end
	end
	enemy.detour = -turn -- la próxima vez prueba por el otro lado
	return false
end

-- Centro de una zona como CFrame (Y = altura del suelo). Vale para el mapa
-- nuevo (Fields[id].center) y para el antiguo (MapService.fieldCFrames).
------------------------------------------------------------------ ENEMIGOS
local function setState(enemy, state: string, duration: number?)
	enemy.state = state
	enemy.stateStart = os.clock()
	enemy.stateUntil = os.clock() + (duration or 0)
	enemy.model:SetAttribute("State", state)
end

local function place(enemy, yOffset: number?)
	local pos = Vector3.new(enemy.pos.X, enemy.groundY + (yOffset or enemy.yOffset or 0), enemy.pos.Z)
	enemy.model:PivotTo(CFrame.lookAt(pos, pos + enemy.look))
end

local function removeEnemy(enemy)
	if enemies[enemy.model] then
		enemies[enemy.model] = nil
		if enemy.fieldId then
			local fs = fieldState(enemy.fieldId)
			fs.alive = math.max(fs.alive - 1, 0)
			if fs.boss == enemy.model then
				fs.boss = nil
				if enemy.state ~= "Dying" then
					remotes.Boss:FireAllClients("end", enemy.fieldId, enemy.model, false)
				end
			end
		end
	end
	enemy.model:Destroy()
end

-- Crea un enemigo en una posición cualquiera del mundo.
-- options (todo opcional):
--   fieldId   campo al que pertenece (no sale de él; usa su aspecto y sus minerales)
--   level     nivel (por defecto, el del campo con su variación)
--   elite     true para forzar un élite
--   look      { name, body, accent, size, theme } para un aspecto propio (theme = nº de zona para el tocado)
--   reward    monedas que da (por defecto, según campo y nivel)
--   target    Player al que persigue siempre (p. ej. el piloto eyectado de un mecha)
--   leash     distancia máxima de persecución si no tiene campo (por defecto 150)
--   rise      false para que aparezca ya en pie en vez de salir del suelo
--   aggro     distancia a la que detecta jugadores (por defecto Combat.AGGRO_RANGE)
--   roam      radio de paseo: sin objetivo, deambula alrededor de donde nació
--             (a media velocidad y con pausas) en vez de quedarse quieto
--   terrain   true = sigue el relieve del suelo (por defecto, si no tiene campo)
--   kind      tipo de enemigo (Combat.Archetypes): "Grunt", "Swarm", "Charger",
--             "Shooter", "Brute", "Burrower" o "Shield"
--   mod       modificador de élite (Combat.EliteMods); por defecto, uno al azar
function CombatService.spawnEnemyAt(position: Vector3, options)
	if not Combate.ON then
		return nil
	end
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
	local boss = options.boss -- definición de Combat.Bosses (solo desde spawnBoss)
	local kind = boss and "Boss" or (Combat.Archetypes[options.kind] and options.kind) or "Grunt"
	local arch = boss and { poise = true, speed = 0.8, attacks = boss.phases[1] } or Combat.Archetypes[kind]
	if boss then
		elite = false
		level = (fieldId and CombatFormulas.fieldBaseLevel(fieldId) or level) + Combat.BOSS.levelBonus
	end
	local mod = nil
	if elite then
		mod = Combat.EliteMods[options.mod]
		if not mod then
			local names = {}
			for name in Combat.EliteMods do
				table.insert(names, name)
			end
			table.sort(names)
			mod = Combat.EliteMods[names[math.random(1, #names)]]
		end
	end
	level = math.max(1, math.floor(level))
	local look = options.look or Combat.Enemies[fieldId or 1] or Combat.Enemies[1]
	local lookField = Fields[fieldId or 1]
	-- En las zonas, cada tipo lleva su nombre: "Embestidor de la Pradera".
	local zoned = not boss and look.zone ~= nil and arch.title ~= nil
	local plain = look.plain == true -- nombre propio tal cual (bichos del PvE), sin el del tipo
	look = {
		name = boss and boss.name or (zoned and (arch.title .. " " .. look.zone)) or look.name,
		kind = kind,
		theme = look.theme or fieldId, -- tocado de la zona
		size = (look.size or 5) * (arch.size or 1) * (mod and mod.size or 1) * (boss and Combat.BOSS.size or 1),
		body = look.body or (lookField and (lookField.stone or lookField.ground)) or Color3.fromRGB(120, 120, 140),
		accent = look.accent or (lookField and lookField.accent) or Color3.fromRGB(255, 220, 90),
		species = look.species, -- piezas propias de un bicho del PvE (EnemyModels)
		king = boss ~= nil, -- los jefes con piezas propias llevan corona
	}

	local model = EnemyModels.enemy(look, elite == true)
	local enemy = {
		model = model,
		fieldId = fieldId,
		level = level,
		elite = elite == true,
		maxHp = math.ceil(CombatFormulas.enemyMaxHp(level) * (arch.hp or 1) * (mod and mod.hp or 1)),
		hp = 0,
		reward = options.reward or math.ceil(CombatFormulas.enemyReward(fieldId or 1, level) * (arch.reward or 1)
			* (elite and Combat.ELITE_REWARD or 1) * (boss and Combat.BOSS.rewardMult or 1)),
		kind = kind,
		attacks = arch.attacks,
		attackCd = {},
		attack = Combat.Attacks.Thrust,
		attackName = "Thrust",
		speed = Combat.ENEMY_SPEED * (arch.speed or 1) * (mod and mod.speed or 1),
		tempo = mod and mod.tempo or 1,
		poise = arch.poise == true or (mod ~= nil and mod.poise == true),
		frontArmor = arch.frontArmor,
		keepAway = arch.keepAway,
		support = arch.support == true,
		nextSupport = 0,
		shieldUntil = 0,
		strafe = math.random() < 0.5 and -1 or 1,
		enrageAt = mod and mod.enrageAt,
		enrageTempo = mod and mod.enrageTempo or 1,
		enraged = false,
		yOffset = 0,
		immuneUntil = 0,
		hitSet = {},
		boss = boss,
		phase = 1,
		damageBy = {},
		fighters = 0,
		scaledFor = 1,
		baseHp = 0,
		size = model:GetAttribute("Size"),
		pos = flat(position),
		groundY = (fieldId and not openArea(fieldId) and Fields[fieldId] and typeof(Fields[fieldId].center) == "Vector3") and Fields[fieldId].center.Y
			or (CombatService.groundAt and tonumber((select(2, pcall(CombatService.groundAt, position.X, position.Z, position.Y)))))
			or groundY(position),
		look = Vector3.new(0, 0, -1),
		home = flat(position),
		leash = options.leash or 150,
		aggro = options.aggro or Combat.AGGRO_RANGE,
		roam = options.roam,
		-- Con relieve: fuera de las zonas y en las zonas de paisaje abierto.
		terrain = options.terrain == true or (options.terrain == nil and (fieldId == nil or openArea(fieldId) ~= nil)),
		nextRoam = 0,
		roamTarget = nil,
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
	if boss then
		-- Vida pensada para una pelea de 4-5 minutos; más con más gente.
		local fighters = math.max(options.fighters or 1, 1)
		-- options.bossHits: vida en golpes propia (los jefes del PvE, más cortos para niños).
		local hits = tonumber(options.bossHits) or Combat.BOSS.hits
		enemy.baseHp = math.ceil(hits * CombatFormulas.powerForLevel(level))
		enemy.maxHp = math.ceil(enemy.baseHp * (1 + Combat.BOSS.hpPerExtraPlayer * (fighters - 1)))
		enemy.scaledFor = fighters
	end
	enemy.hp = enemy.maxHp

	local title = boss and ("JEFE " .. look.name)
		or ((enemy.elite and "ÉLITE " or "") .. look.name .. ((arch.title and not zoned and not plain) and " " .. arch.title or "") .. (mod and " " .. mod.title or ""))
	model:SetAttribute("EnemyName", title)
	model:SetAttribute("Kind", kind)
	model:SetAttribute("Boss", boss ~= nil)
	model:SetAttribute("Phase", 1)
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

-- Quita un enemigo sin premio ni remate (p. ej. un campamento del PvE que se duerme).
function CombatService.despawnEnemy(model: Model)
	local enemy = enemies[model]
	if enemy and enemy.state ~= "Dying" then
		removeEnemy(enemy)
	end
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
		ps.spin, ps.chargeStart, ps.plungeAt = 0, nil, nil
		player:SetAttribute("Spin", 0)
		ps.blocking = false
		player:SetAttribute("Blocking", false)
		player:SetAttribute("KillStreak", 0)
		if ps.clash then
			endClash(player, "abort")
		end
	end)
end

local function killPlayer(player: Player, enemy)
	local humanoid = humanoidOf(player)
	if humanoid and humanoid.Health > 0 then
		if Combat.ENEMIES_KILL == false then
			-- Apto para niños: nadie muere. Vida llena, un respiro sin golpes y el aviso de rescate
			-- (el PvE te lleva a su campamento seguro). Los enemigos se olvidan de ti un momento.
			humanoid.Health = humanoid.MaxHealth
			stateOf(player).invulnUntil = os.clock() + (Combat.RESCUE_INVULN or 3)
			for _, other in enemies do
				if other.target == player then
					other.target = nil
				end
			end
			playerDefeated:Fire(player, enemy and enemy.model or nil, true)
			return
		end
		humanoid.Health = 0
		playerDefeated:Fire(player, enemy and enemy.model or nil)
	end
end

-- Filtro opcional de las monedas de una baja (lo pone PveService para el techo del PvE):
-- CombatService.rewardFilter(player, data, enemyModel, amount) -> monedas a pagar (0 = ninguna).
local function filteredReward(player: Player, data, enemy, amount: number): number
	local filter = CombatService.rewardFilter
	if type(filter) ~= "function" then
		return amount
	end
	local ok, result = pcall(filter, player, data, enemy.model, amount)
	if not ok or type(result) ~= "number" or result ~= result then
		return amount
	end
	return math.clamp(result, 0, amount)
end

local hurtEnemy
local bossDown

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
			local pay = filteredReward(player, data, enemy, enemy.reward * bonus)
			local gained = pay > 0 and GameService.addCoins(player, data, pay) or 0
			data.enemiesBeaten = (data.enemiesBeaten or 0) + 1 -- clasificación de enemigos derrotados
			missions("event", player, data, "enemies", { amount = 1 })
			GameService.sync(player)
			if gained > 0 then
				local text = string.format("¡%s atravesado! +%s monedas", enemy.model:GetAttribute("EnemyName"), NumberFormat(gained))
				if streak > 1 then
					text ..= string.format(" (racha x%d, +%d %%)", streak, math.floor((bonus - 1) * 100 + 0.5))
				end
				GameService.notify(player, text)
			end
		end
		if enemy.boss then
			bossDown(enemy, player)
		elseif enemy.fieldId and Combat.Bosses[enemy.fieldId] then
			-- Cada enemigo derrotado en una zona con jefe acerca su llegada.
			local fs = fieldState(enemy.fieldId)
			fs.kills = (fs.kills or 0) + 1
			if fs.kills >= Combat.BOSS.killsToSummon and not fs.boss and os.clock() >= (fs.bossReadyAt or 0) then
				fs.kills = 0
				task.delay(3, CombatService.spawnBoss, enemy.fieldId)
			end
		end
		enemyKilled:Fire(player, {
			model = enemy.model, fieldId = enemy.fieldId, level = enemy.level,
			elite = enemy.elite, reward = enemy.reward, position = enemyPos, kind = enemy.kind, boss = enemy.boss ~= nil,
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

------------------------------------------------------------------ DAÑO A ENEMIGOS, GRUPOS Y JEFES
-- Saca un grupo de enemigos (lista de tipos) alrededor de un punto de un campo.
local function spawnSquad(fieldId: number, units: { string }, center: Vector3, allowElite: boolean)
	for i, kind in units do
		local angle = (i / #units + math.random() * 0.2) * math.pi * 2
		local radius = #units > 1 and 4 + math.random() * 4 or 0
		local options = { kind = kind, elite = nil :: boolean? }
		if kind == "Swarm" or not allowElite then
			options.elite = false
		end
		task.delay(math.random() * 0.8, CombatService.spawnEnemy, fieldId, center + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius), options)
	end
end

-- Cambio de fase de un jefe: ruge (inmune un momento), llama refuerzos,
-- estrena ataques y se vuelve más rápido.
local function nextPhase(enemy, now: number)
	local boss = enemy.boss
	enemy.phase += 1
	enemy.attacks = boss.phases[enemy.phase] or enemy.attacks
	enemy.tempo *= Combat.BOSS.phaseTempo
	enemy.immuneUntil = now + Combat.BOSS.roarTime
	enemy.yOffset = 0
	enemy.after = nil
	enemy.model:SetAttribute("Phase", enemy.phase)
	if enemy.state ~= "Clash" then
		setState(enemy, "Roar", Combat.BOSS.roarTime)
	end
	remotes.Boss:FireAllClients("phase", enemy.fieldId, enemy.model, enemy.phase)
	bossPhase:Fire(enemy.model, enemy.phase)
	local adds = boss.adds and boss.adds[enemy.phase - 1]
	if adds and enemy.fieldId then
		spawnSquad(enemy.fieldId, adds, Vector3.new(enemy.pos.X, enemy.groundY, enemy.pos.Z) + enemy.look * (enemy.size + 8), false)
	end
end

-- Todo el daño de un jugador a un enemigo pasa por aquí. step = golpe del combo
-- (3 = fuerte). options: pierce (ignora el escudo), noDash (muere sin cinemática).
-- Devuelve "dead", "hit", "armored", "immune" o nil (no se le puede pegar ahora).
hurtEnemy = function(enemy, damage: number, player: Player?, step: number?, options): string?
	local now = os.clock()
	if enemy.state == "Dying" or enemy.state == "Rising" or (enemy.yOffset or 0) < -enemy.size * 0.5 then
		return nil
	end
	if now < (enemy.immuneUntil or 0) then
		remotes.Hit:FireAllClients(enemy.model, 0, player, step, "immune")
		return "immune"
	end
	local flag = nil
	if player then
		local mods = modOf(player, enemy.model)
		if mods and type(mods.dealt) == "number" and mods.dealt == mods.dealt and mods.dealt > 0 then
			damage *= mods.dealt
		end
	end
	-- Escudo de un Apoyo cercano (Gallina Bobina): quita parte del daño mientras dure.
	if now < (enemy.shieldUntil or 0) then
		damage *= 1 - Combat.SUPPORT.reduction
		flag = "armored"
	end
	-- Escudo: de frente casi no entra daño, salvo golpe fuerte o enemigo aturdido.
	if enemy.frontArmor and player and step ~= 3 and enemy.state ~= "Stagger" and not (options and options.pierce) then
		local root = rootOf(player)
		if root and unitOr(flat(root.Position) - enemy.pos, enemy.look):Dot(enemy.look) > 0.3 then
			damage *= 1 - enemy.frontArmor
			flag = "armored"
		end
	end
	if player and enemy.boss then
		if not enemy.damageBy[player] then
			enemy.damageBy[player] = 0
			enemy.fighters += 1
			if enemy.fighters > enemy.scaledFor then
				-- Se apunta alguien más a la pelea: el jefe gana vida en proporción.
				local extra = enemy.baseHp * Combat.BOSS.hpPerExtraPlayer
				enemy.hp += extra * (enemy.hp / enemy.maxHp)
				enemy.maxHp += extra
				enemy.scaledFor = enemy.fighters
				enemy.model:SetAttribute("MaxHP", enemy.maxHp)
			end
		end
		enemy.damageBy[player] += damage
	end
	enemy.hp -= damage
	enemy.model:SetAttribute("HP", math.max(enemy.hp, 0))
	if enemy.hp <= 0 then
		killEnemy(enemy, player, options and options.noDash)
		return "dead"
	end
	remotes.Hit:FireAllClients(enemy.model, damage, player, step, flag)
	local ratio = enemy.hp / enemy.maxHp
	if enemy.boss and enemy.phase <= #Combat.BOSS.phaseAt and ratio <= Combat.BOSS.phaseAt[enemy.phase] then
		nextPhase(enemy, now)
	end
	if enemy.enrageAt and not enemy.enraged and ratio <= enemy.enrageAt then
		enemy.enraged = true
		enemy.tempo *= enemy.enrageTempo
		enemy.model:SetAttribute("Enraged", true)
	end
	return flag or "hit"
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
	if mode == "instant" and enemy.boss then
		mode = "qte" -- a un jefe no se le atraviesa sin pelear
	end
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
	local tipAhead = enemy.model:GetAttribute("TipAhead") or enemy.size * 1.44
	local tipSide = enemy.model:GetAttribute("TipSide") or enemy.size * 0.71
	enemy.pos = playerPos + dir * (reach + tipAhead + 0.4) + right * (1.5 - tipSide)
	enemy.look = -dir
	enemy.target = player
	setState(enemy, "Clash")
	place(enemy)

	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
	root.CFrame = CFrame.lookAt(root.Position, root.Position + dir)

	local perPress, enemyPerSec = CombatFormulas.clashRates(playerLevel, enemy.level)
	local now = os.clock()
	-- Cada choque se gana de una forma: machacando, a ritmo o revolucionando el taladro.
	local styles = Combat.CLASH_STYLES_PVE or Combat.CLASH_STYLES
	local style = mode == "qte" and styles[math.random(1, #styles)] or "mash"
	ps.clash = {
		enemy = enemy,
		mode = mode,
		style = style,
		progress = 0.5,
		perPress = perPress,
		enemyPerSec = enemyPerSec,
		activeAt = now + Combat.CLASH_INTRO,
		endsAt = now + (mode == "crushed" and Combat.OVERWHELM_TIME or Combat.CLASH_INTRO + Combat.CLASH_MAX_TIME),
		lastSent = 0,
	}
	ps.lastActive = now
	remotes.ClashStart:FireAllClients(player, enemy.model, mode, playerLevel, enemy.level, nil, style)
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
	if result == "win" and enemy.boss then
		-- A un jefe el choque no lo mata: le quita un buen trozo de vida y lo aturde.
		hurtEnemy(enemy, enemy.maxHp * Combat.BOSS.clashDamage, player, 3, { pierce = true })
		if enemy.state == "Clash" then
			enemy.pos = clampToField(enemy.fieldId, enemy.pos - enemy.look * 6)
			setState(enemy, "Stagger", 2)
		end
		ps.invulnUntil = os.clock() + 1
	elseif result == "win" then
		killEnemy(enemy, player)
	elseif result == "lose" then
		if enemy.state == "Clash" then
			setState(enemy, "Recover", Combat.RECOVER_TIME * 2)
		end
		if Combat.CLASH_LOSE_KILLS ~= false then
			killPlayer(player, enemy)
		else
			-- Apto para niños: perder el choque te empuja (lo hace el cliente) y te quita lo que un
			-- golpe normal, sin guardia ni parada. Luego un respiro de 1,2 s sin recibir golpes.
			local humanoid = humanoidOf(player)
			if humanoid and humanoid.Health > 0 then
				local damage = CombatFormulas.enemyDamage(enemy.level, CombatService.playerLevel(player)) * (Combat.CLASH_LOSE_DAMAGE or 1)
				local mods = modOf(player, enemy.model)
				if mods and type(mods.taken) == "number" and mods.taken == mods.taken and mods.taken >= 0 then
					damage *= mods.taken
				end
				remotes.PlayerHit:FireAllClients(player, enemy.model, damage, nil)
				if damage >= humanoid.Health then
					killPlayer(player, enemy)
				else
					humanoid:TakeDamage(damage)
				end
			end
			ps.invulnUntil = os.clock() + 1.2
		end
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

-- value: en "rhythm", lo que se ha desviado del golpe de ritmo (s, lo mide el
-- cliente); en "rev", el punto del medidor (0-1) en el que ha soltado.
local function onMash(player: Player, value)
	local ps = stateOf(player)
	local clash = ps.clash
	local now = os.clock()
	if not clash or clash.mode ~= "qte" or now < clash.activeAt then
		return
	end
	local style = clash.style or "mash"
	local gap = style == "rhythm" and Combat.RHYTHM.interval * 0.5 or style == "rev" and Combat.REV.time * 0.35 or 1 / Combat.MAX_PRESSES_PER_SEC
	if now - ps.lastPress < gap then
		return
	end
	ps.lastPress = now
	if clash.pvp then
		mashPvp(clash, player)
		return
	end
	local push = clash.perPress
	if style == "rhythm" then
		-- Bien si el cliente dice que ha clavado el golpe y el reloj del servidor no lo desmiente.
		local beat = Combat.RHYTHM.interval
		local phase = (now - clash.activeAt) % beat
		local serverOff = math.min(phase, beat - phase)
		local good = type(value) == "number" and math.abs(value) <= Combat.RHYTHM.window and serverOff <= Combat.RHYTHM.window + 0.3
		push *= good and Combat.RHYTHM.push or -Combat.RHYTHM.miss
	elseif style == "rev" then
		local zone = Combat.REV.zone
		local good = type(value) == "number" and value >= zone[1] and value <= zone[2]
		push *= good and Combat.REV.push or -Combat.REV.miss
	end
	clash.progress = math.max(clash.progress + push, 0.02)
	if clash.progress >= 1 then
		endClash(player, "win")
	end
end

------------------------------------------------------------------ GUARDIA
-- Combate técnico: guardia, parada a tiempo, contraataque y rotura de guardia.
--   Guardia (mantener): reduce el daño que llega de frente.
--   Parada: si levantas la guardia justo antes del golpe, no recibes daño, el
--     atacante queda aturdido y tu siguiente golpe es un contraataque fuerte.
--   Rotura: el golpe fuerte del combo (el tercero) rompe la guardia.
-- Devuelve "parry", "break", "block" o nil (golpe limpio).
local function guardResult(victim: Player, attackerPosition: Vector3, now: number, heavy: boolean): string?
	local vs = stateOf(victim)
	local root = rootOf(victim)
	if not vs.blocking or not root or now < (vs.guardBrokenUntil or 0) then
		return nil
	end
	local toAttacker = unitOr(flat(attackerPosition - root.Position), Vector3.new(0, 0, -1))
	if flat(root.CFrame.LookVector):Dot(toAttacker) < 0.1 then
		return nil -- le han dado por la espalda
	end
	if now - (vs.blockStart or 0) <= Combat.PARRY_WINDOW then
		vs.counterUntil = now + Combat.COUNTER_WINDOW
		vs.blockStart = 0 -- una parada por cada vez que levantas la guardia
		return "parry"
	end
	if heavy then
		vs.blocking = false
		vs.guardBrokenUntil = now + Combat.GUARD_BREAK_TIME
		victim:SetAttribute("Blocking", false)
		return "break"
	end
	return "block"
end

local function onBlock(player: Player, wanted)
	local ps = stateOf(player)
	local now = os.clock()
	local on = wanted == true and isAlive(player) and combatEnabled(player) and not ps.clash
		and equippedDrill(player) ~= nil and now >= (ps.guardBrokenUntil or 0) and now >= (ps.stunnedUntil or 0)
	if on == (ps.blocking == true) then
		return
	end
	if on then
		-- No vale aporrear el botón para parar siempre: hay que soltar un momento.
		if now - (ps.lastBlockEnd or 0) < Combat.BLOCK_REARM then
			ps.blockStart = 0
		else
			ps.blockStart = now
		end
		ps.lastActive = now
	else
		ps.lastBlockEnd = now
	end
	ps.blocking = on
	player:SetAttribute("Blocking", on)
end

------------------------------------------------------------------ PVP
-- Mismas reglas que contra enemigos, pero entre jugadores. Solo cuenta si los
-- dos tienen el PvP activado y están dentro de un campo (nunca en la plaza ni
-- en la mina privada, que no son campos).
local pvpKill = Instance.new("BindableEvent")
CombatService.PvpKill = pvpKill.Event -- (asesino, víctima)

-- ¿Está el jugador en una zona con PvP? Por defecto solo en el mundo abierto:
-- lo marca quien gestione ese mapa con player:SetAttribute("OpenWorld", true)
-- o registrando su propia comprobación en CombatService.pvpZoneCheck.
-- En la plaza, las minas privadas y las zonas de farmeo no hay PvP
-- (salvo que se ponga Combat.PVP.inFields = true).
CombatService.pvpZoneCheck = nil :: ((Player) -> boolean)?

local function pvpZone(player: Player): boolean
	local check = CombatService.pvpZoneCheck
	if check then
		local ok, result = pcall(check, player)
		return ok and result == true
	end
	if player:GetAttribute("OpenWorld") == true then
		return true
	end
	if Combat.PVP.inFields then
		local root = rootOf(player)
		local fieldId = root and MapService.fieldAt(root.Position)
		return fieldId ~= nil and not Combat.PVP.safeFields[fieldId]
	end
	return false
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
local function pvpFinish(killer: Player, victim: Player, noDash: boolean?)
	local killerRoot = rootOf(killer)
	local victimRoot = rootOf(victim)
	if killerRoot and victimRoot and victim.Character and not noDash then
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
	local message = "¡Has atravesado a " .. victim.DisplayName .. "!"
	local lostMessage = ""
	if data then
		data.pvpKills = (data.pvpKills or 0) + 1
		if repeated then
			message ..= " (sin botín: acabas de matarle)"
		else
			-- Botín: la víctima pierde parte de sus monedas y se las lleva quien la mata.
			-- Cuanto más nivel tenga la víctima respecto al asesino, más se pierde;
			-- un veterano que mata a un novato no se lleva casi nada.
			local killerLevel, victimLevel = CombatService.playerLevel(killer), CombatService.playerLevel(victim)
			local victimData = DataService.get(victim)
			local stolen = 0
			if victimData then
				stolen = math.floor(victimData.coins * CombatFormulas.pvpDropFraction(killerLevel, victimLevel))
				victimData.coins -= stolen
				data.coins += stolen
				GameService.sync(victim)
				lostMessage = " y has perdido " .. NumberFormat(stolen) .. " monedas"
			end
			-- Premio extra opcional que no sale de la víctima (Combat.PVP.rewardRocks).
			local bonus = Combat.PVP.rewardRocks > 0 and GameService.addCoins(killer, data, CombatFormulas.pvpReward(killerLevel, victimLevel)) or 0
			GameService.sync(killer)
			message ..= " +" .. NumberFormat(stolen + bonus) .. " monedas"
		end
	end
	GameService.notify(killer, message)
	GameService.notify(victim, killer.DisplayName .. " te ha roto el taladro" .. lostMessage)
	playerDefeated:Fire(victim, nil)
	pvpKill:Fire(killer, victim)
end

-- Para otros sistemas (mechas, mundo abierto): comprobar si dos jugadores
-- pueden pegarse y registrar una muerte PvP con su botín. Con noDash = true
-- no se hace la cinemática de atravesar (p. ej. si el asesino va en mecha).
function CombatService.canPvp(attacker: Player, victim: Player): boolean
	return canPvp(attacker, victim, os.clock())
end

function CombatService.pvpKill(killer: Player, victim: Player, noDash: boolean?)
	pvpFinish(killer, victim, noDash)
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
local function pvpAttack(attacker: Player, victim: Player, now: number, step: number)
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
	if step == 3 then
		damage *= Combat.PVP.heavyMult
	end
	local guard = guardResult(victim, rootA.Position, now, step == 3)
	if guard == "parry" then
		-- Parada: sin daño y el atacante se queda vendido.
		as.stunnedUntil = now + Combat.PARRY_STUN
		as.combo = 0
		remotes.Guard:FireAllClients(victim, "parry", attacker.Character, attacker)
		return
	elseif guard == "block" then
		damage *= 1 - Combat.BLOCK_REDUCTION
		remotes.Guard:FireAllClients(victim, "block", attacker.Character, attacker)
	elseif guard == "break" then
		remotes.Guard:FireAllClients(victim, "break", attacker.Character, attacker)
	end
	remotes.PlayerHit:FireAllClients(victim, attacker.Character, damage, guard)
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
		local result = hurtEnemy(enemy, power * def.mult, player, 3, { pierce = true, noDash = true })
		enemy.target = enemy.target or player
		if result == "hit" and def.stagger and def.stagger > 0 and not enemy.boss and enemy.state ~= "Clash" then
			enemy.yOffset = 0
			setState(enemy, "Stagger", def.stagger)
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

local function onAbility(player: Player, hint: Instance?)
	local ps = stateOf(player)
	local tool = equippedDrill(player)
	local now = os.clock()
	if not tool or ps.clash or not combatEnabled(player) or not isAlive(player) or ps.blocking or now < (ps.stunnedUntil or 0) then
		return
	end
	local style = CombatFormulas.drillStyle(tool:GetAttribute("DrillId"))
	local abilityName = style.ability
	local def = Combat.Abilities[abilityName]
	if not def or now - (ps.lastAbility or -math.huge) < def.cooldown * 0.95 then
		return
	end
	ps.lastAbility = now
	if def.dash then
		ps.invulnUntil = math.max(ps.invulnUntil, now + 0.5) -- no te pegan mientras embistes
	end
	if def.shieldTime then
		ps.invulnUntil = math.max(ps.invulnUntil, now + def.shieldTime)
	end
	-- El cliente puede señalar a un rival. El servidor conserva posición, alcance, dirección y daño.
	local enemy=typeof(hint)=="Instance" and enemies[hint] or nil
	local root=rootOf(player)
	local aim=nil
	if root and enemy and enemy.state~="Dying" and enemy.state~="Rising" and enemy.state~="Clash" then
		local delta=flat(enemy.pos-root.Position)
		if delta.Magnitude>0.1 and delta.Magnitude<=((def.length or def.range or def.radius or 0)+enemy.size*.5) then aim=delta.Unit end
	end
	CombatService.useAbility(player, abilityName,nil,aim)
end

-- Esquiva: un paso rápido con un instante de invulnerabilidad.
local function onDodge(player: Player)
	local ps = stateOf(player)
	local now = os.clock()
	if not isAlive(player) or ps.clash or not combatEnabled(player) or now - (ps.lastDodge or 0) < Combat.DODGE_COOLDOWN * 0.9 then
		return
	end
	if ps.blocking or now < (ps.stunnedUntil or 0) then
		return
	end
	ps.lastDodge = now
	ps.lastActive = now
	ps.invulnUntil = math.max(ps.invulnUntil, now + Combat.DODGE_INVULN)
	ps.dodgeUntil = now + Combat.DODGE_INVULN
	remotes.Dodge:FireAllClients(player)
end

local function onTogglePvp(player: Player, wanted)
	local ps = stateOf(player)
	local now = os.clock()
	if not Combate.ON or not Combat.PVP.enabled or ps.clash or now - (ps.lastToggle or 0) < 1 then
		return
	end
	local on = player:GetAttribute("PvP") == true
	local target = if type(wanted) == "boolean" then wanted else not on
	if on and not target and now - (ps.pvpLock or 0) < Combat.PVP.lockSeconds then
		GameService.notify(player, "No puedes quitar el PvP en mitad de una pelea")
		return
	end
	ps.lastToggle = now
	player:SetAttribute("PvP", target)
	GameService.notify(player, target and "PvP ACTIVADO: otros jugadores con PvP pueden atacarte en los campos" or "PvP desactivado")
end

function CombatService.setPvp(player: Player, on: boolean)
	player:SetAttribute("PvP", on)
end

------------------------------------------------------------------ ATAQUE DEL JUGADOR
-- Auto-apuntado (19-12, apto para niños). hint = modelo al que apunta el cliente (lo gira hacia
-- él antes de pedir el golpe): vale si está al alcance más Combat.AIM_SLACK (retardo de red).
-- Si no, el más cercano al alcance en CUALQUIER dirección, con preferencia por los de delante.
-- Antes tenía que estar delante del personaje, y en móvil (que mira hacia donde anda) casi
-- todos los golpes se perdían sin avisar.
local function findTarget(player: Player, root: BasePart, extraRange: number?, hint: Instance?)
	local origin = flat(root.Position)
	local facing = unitOr(flat(root.CFrame.LookVector), Vector3.new(0, 0, -1))
	local reach = Combat.ATTACK_RANGE_PLAYER + (extraRange or 0)
	local function reachable(enemy, slack: number): (boolean, number, Vector3)
		if enemy.state == "Dying" or enemy.state == "Rising" or enemy.state == "Clash" or (enemy.yOffset or 0) <= -enemy.size * 0.5 then
			return false, math.huge, Vector3.zero
		end
		local offset = enemy.pos - origin
		local distance = offset.Magnitude - enemy.size / 2
		local height = math.abs(root.Position.Y - enemy.groundY)
		return distance <= reach + slack and height < enemy.size * 2 + 6 + Combat.Moves.Launcher.launchHeight, distance, offset
	end
	local aimed = hint and enemies[hint]
	if aimed and reachable(aimed, Combat.AIM_SLACK or 0) then
		return aimed
	end
	local best, bestScore = nil, math.huge
	for _, enemy in enemies do
		local ok, distance, offset = reachable(enemy, 0)
		if ok then
			-- Los de delante cuentan como 3 studs más cerca; los que te persiguen a ti, 2 más.
			local score = distance - (unitOr(offset, facing):Dot(facing) > 0.15 and 3 or 0) - (enemy.target == player and 2 or 0)
			if score < bestScore then
				best, bestScore = enemy, score
			end
		end
	end
	return best
end

------------------------------------------------------------------ GIRO Y MOVIMIENTOS
-- Giro: medidor 0-100 de cada jugador. Sube al pegar, parar y esquivar justo a
-- tiempo; baja al recibir golpes y con el tiempo. Da daño extra y, lleno,
-- convierte la siguiente Perforación en una Giga Perforación.
local function addSpin(player: Player, amount: number)
	local ps = stateOf(player)
	ps.spin = math.clamp((ps.spin or 0) + amount, 0, 100)
	if amount > 0 then
		ps.spinAt = os.clock()
	end
	player:SetAttribute("Spin", math.floor(ps.spin))
end

-- Un golpe de un jugador a un enemigo, con el extra del Giro y del malabar
-- (enemigo lanzado por los aires). Devuelve lo mismo que hurtEnemy.
local function strike(player: Player, enemy, damage: number, step: number, options): string?
	local ps = stateOf(player)
	damage *= 1 + Combat.SPIN.damageBonus * (ps.spin or 0) / 100
	if enemy.state == "Launched" then
		damage *= Combat.JUGGLE_BONUS
	end
	local result = hurtEnemy(enemy, damage, player, step, options)
	if result == "hit" or result == "armored" then
		addSpin(player, step == 3 and Combat.SPIN.perHeavy or Combat.SPIN.perHit)
	elseif result == "dead" then
		addSpin(player, Combat.SPIN.perKill)
	end
	if not enemy.target then
		enemy.target = player
	end
	return result
end

-- Aturde a un enemigo si se le puede aturdir (ni jefes ni pesados, ni en mitad de un choque).
local function stagger(enemy, seconds: number)
	if not enemy.poise and not enemy.boss and enemy.state ~= "Dying" and enemy.state ~= "Clash" and enemy.state ~= "Roar" then
		enemy.yOffset = 0
		enemy.after = nil
		setState(enemy, "Stagger", seconds)
	end
end

-- Movimientos especiales (Combat.Moves). El cliente pide uno con
-- Attack:FireServer(nombre) y el servidor decide si toca y a quién alcanza.
local function special(player: Player, move: string, data, root: BasePart, ps, now: number)
	local def = Combat.Moves[move == "Land" and "Plunge" or move == "Charge" and "Pierce" or move]
	if not def then
		return
	end
	if move == "Charge" then
		-- Empieza a cargar la Perforación (se suelta con "Pierce").
		ps.chargeStart = now
		ps.lastActive = now
		remotes.Move:FireAllClients(player, "Charge")
		return
	end
	ps.moveCd = ps.moveCd or {}
	local power = Formulas.power(data) * Combat.ATTACK_DAMAGE_MULT
	local origin = flat(root.Position)
	local dir = unitOr(flat(root.CFrame.LookVector), Vector3.new(0, 0, -1))
	local function ready(name: string): boolean
		if now < (ps.moveCd[name] or 0) then
			return false
		end
		ps.moveCd[name] = now + (def.cooldown or 0) * 0.9
		ps.lastAttack = now
		ps.lastActive = now
		ps.combo = 0
		return true
	end
	-- En PvP los especiales cuentan como golpe fuerte (rompen la guardia) o normal.
	local function hitPlayers(inShape, step: number)
		for _, other in Players:GetPlayers() do
			local otherRoot = rootOf(other)
			if otherRoot and canPvp(player, other, now) and inShape(flat(otherRoot.Position), 2)
				and math.abs(otherRoot.Position.Y - root.Position.Y) < 10 then
				pvpAttack(player, other, now, step)
			end
		end
	end

	if move == "Pierce" then
		local held = now - (ps.chargeStart or now)
		ps.chargeStart = nil
		if held < def.minCharge * 0.7 or not ready("Pierce") then
			return
		end
		local charge = math.clamp(held / def.chargeTime, 0, 1)
		local overdrive = (ps.spin or 0) >= 100
		local shape = {
			shape = "line",
			length = def.length[1] + (def.length[2] - def.length[1]) * charge,
			width = def.width * (overdrive and 2 or 1),
		}
		local mult = (def.mult[1] + (def.mult[2] - def.mult[1]) * charge) * (overdrive and Combat.SPIN.overdriveMult or 1)
		remotes.Move:FireAllClients(player, "Pierce", charge, overdrive)
		if overdrive then
			addSpin(player, -100)
		end
		local targets, inShape = abilityTargets(shape, origin, dir)
		local finisherUsed = false
		for _, enemy in targets do
			-- Al primero que cae lo atraviesa con el remate; al resto los revienta al pasar.
			local result = strike(player, enemy, power * mult, 3, { pierce = true, noDash = finisherUsed })
			if result == "dead" then
				finisherUsed = true
			elseif result == "hit" then
				stagger(enemy, def.stagger)
			end
		end
		hitPlayers(inShape, 3)
	elseif move == "Launcher" then
		-- Sacacorchos: tras el segundo golpe del combo, lo levanta por los aires.
		if ps.combo ~= 2 or now - ps.lastAttack > Combat.COMBO_RESET + Combat.HOLD_TIME or not ready("Launcher") then
			return
		end
		remotes.Move:FireAllClients(player, "Launcher")
		local enemy = findTarget(player, root)
		local rival = findPvpTarget(player, root, now)
		if rival and not enemy then
			pvpAttack(player, rival, now, 3)
		elseif enemy then
			local result = strike(player, enemy, power * def.mult, 2)
			if result == "hit" and not enemy.poise and not enemy.boss and enemy.state ~= "Clash" and enemy.state ~= "Roar" then
				enemy.after = nil
				setState(enemy, "Launched", def.launchTime)
			end
		end
	elseif move == "Sweep" then
		-- Barrido: desde la guardia, un giro que aparta a todo lo que tienes encima.
		if not ps.blocking or not ready("Sweep") then
			return
		end
		remotes.Move:FireAllClients(player, "Sweep")
		local targets, inShape = abilityTargets({ shape = "circle", radius = def.radius }, origin, dir)
		for _, enemy in targets do
			local result = strike(player, enemy, power * def.mult, 2, { noDash = true })
			if result == "hit" and not enemy.poise and not enemy.boss
				and (enemy.state == "Chase" or enemy.state == "Recover" or enemy.state == "Stagger") then
				enemy.pos = clampToField(enemy.fieldId, enemy.pos + unitOr(enemy.pos - origin, dir) * def.knockback)
				setState(enemy, "Stagger", def.stagger)
			end
		end
		hitPlayers(inShape, 2)
	elseif move == "Plunge" then
		-- Caída en barrena: empieza en el aire; el golpe llega al aterrizar ("Land").
		if not ready("Plunge") then
			return
		end
		ps.plungeAt = now
		remotes.Move:FireAllClients(player, "Plunge")
	elseif move == "Land" then
		if not ps.plungeAt or now - ps.plungeAt > 3 then
			return
		end
		ps.plungeAt = nil
		ps.lastAttack = now
		remotes.Move:FireAllClients(player, "Land")
		local targets, inShape = abilityTargets({ shape = "circle", radius = def.radius }, origin, dir)
		for _, enemy in targets do
			local airborne = enemy.state == "Launched"
			local result = strike(player, enemy, power * def.mult * (airborne and def.launchedBonus or 1), 3, { pierce = true, noDash = true })
			if result == "hit" then
				stagger(enemy, def.stagger) -- al que estaba en el aire lo estampa contra el suelo
			end
		end
		hitPlayers(inShape, 3)
	elseif move == "Dash" then
		-- Contraestocada: justo después de esquivar. Si la esquiva fue perfecta, pega como un golpe fuerte.
		if now - (ps.lastDodge or -math.huge) > def.window + 0.25 or not ready("Dash") then
			return
		end
		local perfect = now < (ps.counterUntil or 0)
		ps.counterUntil = 0
		remotes.Move:FireAllClients(player, "Dash", perfect)
		local enemy = findTarget(player, root, def.range)
		local rival = findPvpTarget(player, root, now)
		if rival and not enemy then
			pvpAttack(player, rival, now, perfect and 3 or 2)
		elseif enemy then
			local result = strike(player, enemy, power * def.mult * (perfect and Combat.COMBO_FINISHER_MULT or 1), perfect and 3 or 2)
			if perfect and result == "hit" then
				stagger(enemy, Combat.COMBO_STAGGER)
			end
		end
	end
end

local function onAttack(player: Player, move, arg)
	local data = DataService.get(player)
	local root = rootOf(player)
	local ps = stateOf(player)
	local now = os.clock()
	if not data or not root or not isAlive(player) or ps.clash or not combatEnabled(player) then
		return
	end
	if not equippedDrill(player) or now < (ps.stunnedUntil or 0) then
		return -- aturdido por una parada no se ataca
	end
	if type(move) == "string" then
		-- Movimiento especial. Cargar o aterrizar no gastan el ritmo de ataque.
		if move == "Charge" or move == "Pierce" or move == "Land" or now - ps.lastAttack >= Combat.ATTACK_COOLDOWN * 0.5 then
			special(player, move, data, root, ps, now)
		end
		return
	end
	if now - ps.lastAttack < Combat.ATTACK_COOLDOWN * 0.85 or ps.blocking then
		return -- en guardia no hay golpes normales
	end
	-- Combo: el tercer golpe seguido es un golpe fuerte.
	local step = 1
	if now - ps.lastAttack <= Combat.COMBO_RESET then
		step = (ps.combo or 0) % 3 + 1
	end
	-- Contraataque: tras una parada, el siguiente golpe ya es el fuerte.
	if now < (ps.counterUntil or 0) then
		step = 3
		ps.counterUntil = 0
	end
	ps.combo = step
	ps.lastAttack = now
	ps.lastActive = now
	remotes.Swing:FireAllClients(player, step)

	local mods = modOf(player, nil)
	local hint = typeof(arg) == "Instance" and arg or nil -- enemigo al que apunta el cliente
	local enemy = findTarget(player, root, mods and tonumber(mods.reach) or nil, hint)
	local rival, rivalDistance = findPvpTarget(player, root, now)
	if rival and (not enemy or rivalDistance < (enemy.pos - flat(root.Position)).Magnitude - enemy.size / 2) then
		pvpAttack(player, rival, now, step)
		return
	end
	if not enemy then
		return
	end

	-- ¿Atacan a la vez? -> choque de taladros.
	if enemy.target == player and enemy.attack.clash then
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
	end
	local result = strike(player, enemy, damage, step)
	-- El golpe fuerte empuja y aturde, salvo a los enemigos pesados o que ya están atacando.
	if step == 3 and result == "hit" and not enemy.poise
		and (enemy.state == "Chase" or enemy.state == "Recover" or enemy.state == "Stagger") then
		local push = unitOr(enemy.pos - flat(root.Position), -enemy.look)
		enemy.pos = clampToField(enemy.fieldId, enemy.pos + push * Combat.COMBO_KNOCKBACK)
		setState(enemy, "Stagger", Combat.COMBO_STAGGER)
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
	-- En las zonas de farmeo solo persiguen a quien está activo (los AFK con robots
	-- están a salvo); los enemigos del mundo abierto atacan a cualquiera que se acerque.
	if enemy.fieldId and now - stateOf(player).lastActive > Combat.ENGAGED_SECONDS then
		return false
	end
	if enemy.fieldId then
		return MapService.fieldAt(root.Position) == enemy.fieldId and distance <= enemy.aggro
	end
	return distance <= math.min(enemy.aggro, enemy.leash) and (flat(root.Position) - enemy.home).Magnitude <= enemy.leash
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

-- ¿Puede este jugador recibir un golpe ahora? (vivo, sin choque ni esquiva; en
-- las zonas de farmeo, además, dentro de la zona y activo: los AFK están a salvo).
-- Llamar solo para golpes que de verdad le alcanzarían: si lo evita por estar
-- esquivando, cuenta como esquiva perfecta (Giro y contraataque fuerte).
local function canHit(fieldId: number?, player: Player, now: number): boolean
	if not isAlive(player) or not combatEnabled(player) then
		return false
	end
	local ps = stateOf(player)
	if not ps.clash and now < (ps.dodgeUntil or 0) and now - (ps.perfectAt or 0) > 0.5 then
		ps.perfectAt = now
		ps.counterUntil = now + Combat.COUNTER_WINDOW
		addSpin(player, Combat.SPIN.perPerfect)
		remotes.Move:FireAllClients(player, "Perfect")
	end
	if ps.clash or now < ps.invulnUntil then
		return false
	end
	if fieldId then
		local root = rootOf(player)
		if not root or MapService.fieldAt(root.Position) ~= fieldId or now - ps.lastActive > Combat.ENGAGED_SECONDS then
			return false
		end
	end
	return true
end

-- Aplica un golpe de enemigo a un jugador. source = { level, model } (un enemigo
-- o un proyectil), from = desde dónde llega (para saber si la guardia lo cubre).
-- Devuelve "parry", "block" o "hit".
local function hitPlayer(source, from: Vector3, player: Player, mult: number, unblockable: boolean?, now: number): string
	local root = rootOf(player) :: BasePart
	local humanoid = humanoidOf(player) :: Humanoid
	local damage = CombatFormulas.enemyDamage(source.level, CombatService.playerLevel(player)) * mult
	local mods = modOf(player, source.model)
	if mods and type(mods.taken) == "number" and mods.taken == mods.taken and mods.taken >= 0 then
		damage *= mods.taken
	end
	local guard = nil
	if not unblockable then
		guard = guardResult(player, Vector3.new(from.X, root.Position.Y, from.Z), now, false)
	end
	if guard == "parry" then
		remotes.Guard:FireAllClients(player, "parry", source.model, nil)
		addSpin(player, Combat.SPIN.perParry)
		return "parry"
	elseif guard == "block" then
		damage *= 1 - Combat.BLOCK_REDUCTION
		remotes.Guard:FireAllClients(player, "block", source.model, nil)
	end
	remotes.PlayerHit:FireAllClients(player, source.model, damage, guard)
	if not guard then
		addSpin(player, -Combat.SPIN.lostOnHit)
	end
	if damage >= humanoid.Health then
		killPlayer(player, source)
	else
		humanoid:TakeDamage(damage)
	end
	return guard or "hit"
end

local function parried(enemy)
	enemy.yOffset = 0
	setState(enemy, "Stagger", Combat.PARRY_STAGGER * (enemy.boss and 0.6 or 1))
end

-- Golpe de área alrededor de un punto. Devuelve true si alguien lo ha parado.
local function areaHit(enemy, center: Vector3, radius: number, mult: number, unblockable: boolean?, now: number): boolean
	local anyParry = false
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and (flat(root.Position) - center).Magnitude <= radius and math.abs(root.Position.Y - enemy.groundY) < enemy.size * 2 + 8
			and canHit(enemy.fieldId, player, now) then
			if hitPlayer(enemy, enemy.pos, player, mult, unblockable, now) == "parry" then
				anyParry = true
			end
		end
	end
	return anyParry
end

-- Estocada normal: solo a su objetivo y solo si sigue delante y cerca.
local function thrustHit(enemy, now: number)
	local player = enemy.target
	local root = player and rootOf(player)
	if not player or not root then
		return
	end
	local offset = flat(root.Position) - enemy.pos
	if offset.Magnitude > enemy.size / 2 + 5.5 or unitOr(offset, enemy.look):Dot(enemy.look) < 0.25 then
		return -- se ha apartado
	end
	if not canHit(nil, player, now) then
		return -- esquivado
	end
	if hitPlayer(enemy, enemy.pos, player, enemy.attack.damage, false, now) == "parry" then
		parried(enemy)
	end
end

------------------------------------------------------------------ PROYECTILES
-- Brocas disparadas. Las simula el servidor (posición y golpes) y los clientes
-- solo las dibujan. Una parada a tiempo la devuelve contra quien la disparó.
local projectiles = {}
local projectileId = 0

local function announceProjectile(p, now: number)
	projectileId += 1
	p.id = projectileId
	remotes.Projectile:FireAllClients("spawn", p.id, p.pos, p.dir, p.speed, p.dieAt - now, p.reflectedBy ~= nil)
end

local function fireShots(enemy, def, now: number)
	local origin = Vector3.new(enemy.pos.X, enemy.groundY + enemy.size * 0.75, enemy.pos.Z) + enemy.look * (enemy.size * 0.8)
	local aim = enemy.look
	local targetRoot = enemy.target and rootOf(enemy.target)
	if targetRoot then
		-- Mantiene la dirección ya fijada en el aviso y solo ajusta la altura.
		local to = targetRoot.Position - origin
		aim = unitOr(enemy.look * math.max(flat(to).Magnitude, 1) + Vector3.new(0, to.Y, 0), enemy.look)
	end
	local count = def.count or 1
	for i = 1, count do
		local angle = math.rad((i - (count + 1) / 2) * (def.spread or 0))
		local p = {
			id = 0, pos = origin, origin = origin,
			dir = CFrame.Angles(0, angle, 0):VectorToWorldSpace(aim),
			speed = def.speed, dieAt = now + def.range * 1.3 / def.speed,
			level = enemy.level, model = enemy.model, enemy = enemy,
			mult = def.damage, fieldId = enemy.fieldId, reflectedBy = nil :: Player?,
		}
		table.insert(projectiles, p)
		announceProjectile(p, now)
	end
end

local function updateProjectiles(dt: number, now: number)
	for i = #projectiles, 1, -1 do
		local p = projectiles[i]
		p.pos += p.dir * p.speed * dt
		local done = now >= p.dieAt
		local owner = p.enemy
		if p.reflectedBy then
			if enemies[owner.model] and owner.state ~= "Dying" then
				local center = Vector3.new(owner.pos.X, owner.groundY + owner.size * 0.7, owner.pos.Z)
				if (center - p.pos).Magnitude <= owner.size / 2 + 3 then
					local part = owner.boss and Combat.REFLECT_DAMAGE_BOSS or Combat.REFLECT_DAMAGE
					hurtEnemy(owner, owner.maxHp * part, p.reflectedBy, 3, { pierce = true, noDash = true })
					if owner.state ~= "Dying" and owner.state ~= "Clash" and owner.state ~= "Roar" then
						parried(owner)
					end
					done = true
				end
			else
				done = true
			end
		elseif not done then
			for _, player in Players:GetPlayers() do
				local root = rootOf(player)
				if root and (root.Position - p.pos).Magnitude <= 3.5 and canHit(p.fieldId, player, now) then
					if hitPlayer(p, p.origin, player, p.mult, false, now) == "parry" and enemies[owner.model] then
						-- ¡Devuelta! Vuelve más rápida hacia quien la disparó.
						remotes.Projectile:FireAllClients("end", p.id, p.pos)
						local center = Vector3.new(owner.pos.X, owner.groundY + owner.size * 0.7, owner.pos.Z)
						p.reflectedBy = player
						p.dir = unitOr(center - p.pos, -p.dir)
						p.speed *= 1.6
						p.dieAt = now + 2.5
						announceProjectile(p, now)
					else
						done = true
					end
					break
				end
			end
		end
		if done then
			remotes.Projectile:FireAllClients("end", p.id, p.pos)
			table.remove(projectiles, i)
		end
	end
end

------------------------------------------------------------------ IA: ATAQUES
-- Elige un ataque de su lista que esté listo y a distancia. Los enemigos
-- normales usan el primero que puedan (el especial va antes que la estocada);
-- los jefes eligen al azar entre los especiales disponibles.
local function chooseAttack(enemy, distance: number, now: number): string?
	local options = {}
	for _, name in enemy.attacks do
		local def = Combat.Attacks[name]
		if def and now >= (enemy.attackCd[name] or 0) and distance >= (def.minRange or 0) then
			local maxRange = def.range + enemy.size / 2
			if not def.minRange then
				maxRange *= 0.85
			end
			if distance <= maxRange then
				if not enemy.boss then
					return name
				end
				table.insert(options, name)
			end
		end
	end
	if #options > 1 then
		return options[math.random(1, #options - 1)] -- el último (la estocada) solo si no hay otra cosa
	end
	return options[1]
end

local function beginAttack(enemy, name: string, now: number)
	local def = Combat.Attacks[name]
	enemy.attackName, enemy.attack = name, def
	enemy.attackCd[name] = now + (def.cooldown or 0) * (0.8 + math.random() * 0.4)
	local windup = def.windup * enemy.tempo
	enemy.dug = false
	enemy.model:SetAttribute("Attack", name)
	enemy.model:SetAttribute("WindupTime", windup)
	setState(enemy, "Windup", windup)
	-- Aviso en el suelo: (modelo, forma, duración, a, b, posición fija?, ¿imparable?)
	if name == "Charge" then
		remotes.Telegraph:FireAllClients(enemy.model, "line", windup, def.distance + enemy.size / 2, def.width + enemy.size * 0.5, nil, false)
	elseif name == "Shot" then
		remotes.Telegraph:FireAllClients(enemy.model, "line", windup, def.range, 1.6, nil, false)
	elseif def.radius and name ~= "Burrow" then
		remotes.Telegraph:FireAllClients(enemy.model, "circle", windup + def.strike * 0.5, def.radius + enemy.size / 2, 0, nil, def.unblockable == true)
	end
end

-- Fichas de ataque: ¿cuántos enemigos (sin contar jefes) están cargando o golpeando ya a este jugador?
local function attackersOn(target: Player, except): number
	local count = 0
	for _, other in enemies do
		if other ~= except and not other.boss and other.target == target and (other.state == "Windup" or other.state == "Strike") then
			count += 1
		end
	end
	return count
end

-- Apoyo: pone escudo al aliado más cercano que no lo tenga.
local function supportAlly(enemy, now: number)
	local def = Combat.SUPPORT
	enemy.nextSupport = now + def.cooldown
	local best, bestDistance = nil, def.range
	for _, other in enemies do
		if other ~= enemy and not other.support and other.state ~= "Dying" and other.state ~= "Rising" and now >= (other.shieldUntil or 0) then
			local distance = (other.pos - enemy.pos).Magnitude
			if distance <= bestDistance then
				best, bestDistance = other, distance
			end
		end
	end
	if best then
		best.shieldUntil = now + def.duration
		best.model:SetAttribute("Shielded", true)
		enemy.model:SetAttribute("SupportLink", best.model.Name)
		enemy.model:SetAttribute("SupportAt", now)
	end
end

local function updateEnemy(enemy, dt: number, now: number)
	local state = enemy.state
	if enemy.shieldUntil > 0 and now >= enemy.shieldUntil then
		enemy.shieldUntil = 0
		enemy.model:SetAttribute("Shielded", false)
	end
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
	-- Segunda onda de un pisotón doble.
	local after = enemy.after
	if after and now >= after.at then
		enemy.after = nil
		areaHit(enemy, after.center, after.radius, after.mult, true, now)
	end

	if now >= enemy.nextThink then
		enemy.nextThink = now + 0.3
		enemy.target = pickTarget(enemy, now)
	end
	local target = enemy.target
	local targetRoot = target and rootOf(target)
	local toTarget = targetRoot and (flat(targetRoot.Position) - enemy.pos) or nil
	local hop = 0
	local size = enemy.size

	if state == "Chase" then
		if toTarget then
			local distance = toTarget.Magnitude
			local dir = unitOr(toTarget, enemy.look)
			enemy.look = unitOr(enemy.look:Lerp(dir, math.min(dt * 8, 1)), dir)
			if enemy.support and now >= enemy.nextSupport then
				supportAlly(enemy, now)
			end
			-- Sin ficha libre (ya le atacan MAX_ATTACKERS), ronda en vez de atacar.
			local hasToken = enemy.boss ~= nil or attackersOn(target, enemy) < Combat.MAX_ATTACKERS
			local attackName = hasToken and not stateOf(target).clash and chooseAttack(enemy, distance, now) or nil
			if attackName then
				beginAttack(enemy, attackName, now)
			elseif not hasToken and distance <= (Combat.ATTACK_RANGE + size / 2) * 1.6 then
				moveEnemy(enemy, dir:Cross(UP) * enemy.strafe, enemy.speed * dt * 0.4, now)
			else
				local step = enemy.speed * dt
				local keep = enemy.keepAway
				-- El bote de los pasos lo anima el cliente (EnemyView); el servidor
				-- no hace saltar el modelo, que en los pequeños se veía a tirones.
				if keep then
					-- A distancia: se aleja si te acercas, se acerca si te vas y, si no, te rodea.
					if distance < keep * 0.55 then
						moveEnemy(enemy, -dir, step, now)
					elseif distance > keep then
						moveEnemy(enemy, dir, step, now)
					else
						moveEnemy(enemy, dir:Cross(UP) * enemy.strafe, step * 0.45, now)
					end
				elseif distance > (Combat.ATTACK_RANGE + size / 2) * 0.85 then
					moveEnemy(enemy, dir, math.min(step, distance), now)
				end
			end
		else
			-- Sin objetivo: pasea (si tiene radio de paseo) o vuelve poco a poco a su sitio.
			local goal = enemy.home
			if enemy.roam then
				if now >= enemy.nextRoam then
					-- Nuevo destino cada 3-6 s; a veces se queda parado un rato.
					enemy.nextRoam = now + 3 + math.random() * 3
					if math.random() < 0.3 then
						enemy.roamTarget = nil
					else
						local angle = math.random() * math.pi * 2
						enemy.roamTarget = enemy.home + Vector3.new(math.cos(angle), 0, math.sin(angle)) * enemy.roam * math.sqrt(math.random())
					end
				end
				goal = enemy.roamTarget or enemy.pos
			end
			local back = goal - enemy.pos
			if back.Magnitude > (enemy.roam and 1.5 or 3) then
				local dir = back.Unit
				enemy.look = unitOr(enemy.look:Lerp(dir, math.min(dt * 4, 1)), dir)
				-- (El bote de los pasos lo anima el cliente; aquí solo se mueve.)
				if not moveEnemy(enemy, dir, math.min(enemy.speed * 0.5 * dt, back.Magnitude), now) and enemy.roam then
					enemy.nextRoam = 0 -- no puede pasar: elige otro destino
				end
			end
		end
	elseif state == "Windup" then
		local def = enemy.attack
		local name = enemy.attackName
		local elapsed = now - enemy.stateStart
		local total = math.max(enemy.stateUntil - enemy.stateStart, 0.01)
		-- Gira hacia su objetivo; los ataques a distancia fijan la puntería al final.
		local melee = name == "Thrust" or name == "Jab"
		if toTarget and (melee or enemy.stateUntil - now > 0.3) and not enemy.dug then
			local dir = unitOr(toTarget, enemy.look)
			enemy.look = unitOr(enemy.look:Lerp(dir, math.min(dt * 5, 1)), dir)
		end
		if name == "Burrow" then
			-- Se hunde y aparece bajo su objetivo, que tiene un momento para apartarse.
			enemy.yOffset = -size * 1.7 * math.clamp(elapsed / def.dig, 0, 1)
			if not enemy.dug and elapsed >= def.dig then
				enemy.dug = true
				if targetRoot then
					local under = clampToField(enemy.fieldId, flat(targetRoot.Position))
					if enemy.terrain then
						enemy.groundY = terrainY(enemy, under)
					end
					enemy.pos = under
				end
				remotes.Telegraph:FireAllClients(enemy.model, "circle", enemy.stateUntil - now + def.strike * 0.3, def.radius + size / 2, 0,
					Vector3.new(enemy.pos.X, enemy.groundY, enemy.pos.Z), true)
			end
		elseif melee or name == "Charge" then
			-- Se echa hacia atrás para coger impulso.
			enemy.pullback = -1.5 * math.sin(math.clamp(elapsed / total, 0, 1) * math.pi / 2)
		end
		if now >= enemy.stateUntil then
			enemy.pullback = 0
			enemy.strikeFrom = enemy.pos
			enemy.hasHit = false
			enemy.hitSet = {}
			setState(enemy, "Strike", def.strike)
		end
	elseif state == "Strike" then
		local def = enemy.attack
		local name = enemy.attackName
		local alpha = math.clamp((now - enemy.stateStart) / def.strike, 0, 1)
		local finished = now >= enemy.stateUntil
		if name == "Thrust" or name == "Jab" then
			local lunge = math.sin(alpha * math.pi) * (name == "Jab" and 2.5 or 3.5)
			enemy.pos = clampToField(enemy.fieldId, enemy.strikeFrom + enemy.look * lunge)
			if alpha >= 0.5 and not enemy.hasHit then
				enemy.hasHit = true
				thrustHit(enemy, now)
			end
			if finished and enemy.state == "Strike" then
				enemy.pos = enemy.strikeFrom
			end
		elseif name == "Charge" then
			local step = def.distance / def.strike * dt
			local before = enemy.pos
			local moved = moveEnemy(enemy, enemy.look, step, now)
			for _, player in Players:GetPlayers() do
				local root = rootOf(player)
				if root and not enemy.hitSet[player] and (flat(root.Position) - enemy.pos).Magnitude <= def.width / 2 + size / 2
					and math.abs(root.Position.Y - enemy.groundY) < size * 2 + 8 then
					enemy.hitSet[player] = true -- un intento por embestida: si la esquiva, ya ha pasado
					if canHit(enemy.fieldId, player, now) then
						if hitPlayer(enemy, before, player, def.damage, false, now) == "parry" then
							parried(enemy) -- parar una embestida la frena en seco
							break
						end
					end
				end
			end
			-- Si choca contra el borde o un escalón, se acaba la carrera.
			if not moved or (enemy.pos - before).Magnitude < step * 0.3 then
				finished = true
			end
		elseif name == "Shot" or name == "Volley" then
			if alpha >= 0.3 and not enemy.hasHit then
				enemy.hasHit = true
				fireShots(enemy, def, now)
			end
		else
			-- Ataques de área: pisotón, pisotón doble, giro y salida del suelo.
			if name == "Burrow" then
				enemy.yOffset = -size * 1.7 * (1 - alpha) ^ 2
			end
			if alpha >= (name == "Burrow" and 0.3 or 0.5) and not enemy.hasHit then
				enemy.hasHit = true
				local radius = def.radius + size / 2
				if areaHit(enemy, enemy.pos, radius, def.damage, def.unblockable, now) then
					parried(enemy)
				elseif def.selfDestruct then
					-- Se inmola: desaparece sin premio (nadie lo ha derribado).
					enemy.model:SetAttribute("Exploded", true)
					killEnemy(enemy, nil)
				elseif def.afterRadius then
					local wide = def.afterRadius + size / 2
					enemy.after = { at = now + def.afterDelay, center = enemy.pos, radius = wide, mult = def.damage }
					remotes.Telegraph:FireAllClients(enemy.model, "circle", def.afterDelay, wide, 0, Vector3.new(enemy.pos.X, enemy.groundY, enemy.pos.Z), true)
				end
			end
		end
		if finished and enemy.state == "Strike" then
			enemy.yOffset = 0
			setState(enemy, "Recover", def.recover)
		end
	elseif state == "Launched" then
		-- Por los aires tras un Sacacorchos: indefenso hasta que cae.
		local alpha = math.clamp((now - enemy.stateStart) / math.max(enemy.stateUntil - enemy.stateStart, 0.01), 0, 1)
		enemy.yOffset = Combat.Moves.Launcher.launchHeight * 4 * alpha * (1 - alpha)
		if now >= enemy.stateUntil then
			enemy.yOffset = 0
			setState(enemy, "Stagger", 0.4)
		end
	elseif state == "Recover" or state == "Stagger" or state == "Roar" then
		enemy.yOffset = 0
		if now >= enemy.stateUntil then
			setState(enemy, "Chase")
		end
	end

	if enemy.state ~= "Clash" and enemy.state ~= "Dying" then
		local pullback = enemy.state == "Windup" and (enemy.pullback or 0) or 0
		local pos = Vector3.new(enemy.pos.X, enemy.groundY + hop + (enemy.yOffset or 0), enemy.pos.Z) + enemy.look * pullback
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
	return Combate.ON and Fields[fieldId] ~= nil and fieldCFrame(fieldId) ~= nil and not Combat.TREMOR.disabledFields[fieldId]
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
	if not Combate.ON or not fieldCFrame(fieldId) then
		return 0
	end
	local fs = fieldState(fieldId)
	fs.tremor = 0
	local now = os.clock()
	local players = activePlayersIn(fieldId, now)
	-- Sale uno o varios grupos (Squads) formados por los tipos de esta zona
	-- (Rosters); los de su tipo habitual salen más y no se repite el grupo anterior.
	local cap = math.min(Combat.TREMOR.wave[2] + math.max(#players - 1, 0), Combat.TREMOR.maxEnemiesPerField - fs.alive)
	local cf = fieldCFrame(fieldId) :: CFrame
	local count = 0
	local roster = Combat.Rosters[fieldId] or Combat.Rosters[1]
	local allowed = {}
	for _, unit in roster do
		allowed[unit] = true
	end
	for _ = 1, 1 + math.floor(math.max(#players - 1, 0) / 2) do
		local pool, total = {}, 0
		for index, squad in Combat.Squads do
			local fits = #squad.units <= cap - count and index ~= fs.lastSquad
			local weight = 1
			for _, unit in squad.units do
				if not allowed[unit] then
					fits = false
					break
				elseif unit == roster[1] then
					weight = 3
				end
			end
			if fits then
				table.insert(pool, { index = index, squad = squad, weight = weight })
				total += weight
			end
		end
		if #pool == 0 then
			break
		end
		local roll, chosen = math.random() * total, pool[#pool]
		for _, entry in pool do
			roll -= entry.weight
			if roll <= 0 then
				chosen = entry
				break
			end
		end
		fs.lastSquad = chosen.index
		local half = Combat.FIELD_HALF_SIZE - 10
		local center = cf:PointToWorldSpace(Vector3.new(math.random(-half, half), 0, math.random(-half, half)))
		local anchor = #players > 0 and rootOf(players[math.random(1, #players)])
		local open = openArea(fieldId)
		if open and not anchor then
			break -- paisaje abierto: los grupos solo salen junto a alguien (el rectángulo es enorme)
		end
		if anchor then
			local angle = math.random() * math.pi * 2
			local radius = math.random(16, 28)
			center = Vector3.new(anchor.Position.X + math.cos(angle) * radius, cf.Position.Y, anchor.Position.Z + math.sin(angle) * radius)
			if open then
				-- Junto al jugador, a su altura (hay relieve) y dentro de la zona: si el punto cae
				-- fuera (en otra zona o en un hueco del área), prueba otros ángulos; si no, a su lado.
				local y = anchor.Position.Y
				center = Vector3.new(center.X, y, center.Z)
				for _ = 1, 6 do
					if Zonas.inside(Fields[fieldId], center) and MapService.fieldAt(center) == fieldId then
						break
					end
					angle = math.random() * math.pi * 2
					center = Vector3.new(anchor.Position.X + math.cos(angle) * radius, y, anchor.Position.Z + math.sin(angle) * radius)
				end
				if MapService.fieldAt(center) ~= fieldId then
					center = Vector3.new(anchor.Position.X + 8, y, anchor.Position.Z)
				end
			end
		end
		spawnSquad(fieldId, chosen.squad.units, center, true)
		count += #chosen.squad.units
	end
	if count > 0 then
		remotes.Quake:FireAllClients(fieldId, count)
		quakeStarted:Fire(fieldId, count)
	end
	return count
end

-- Jefe de región. Sale solo al derrotar suficientes enemigos en su zona, o
-- llamando a esta función (p. ej. desde una misión o un evento de servidor).
function CombatService.spawnBoss(fieldId: number): Model?
	local def = Combat.Bosses[fieldId]
	local cf = fieldCFrame(fieldId)
	local fs = fieldState(fieldId)
	if not Combate.ON or not def or not cf or fs.boss then
		return nil
	end
	local fighters = activePlayersIn(fieldId, os.clock())
	local at = cf.Position
	if openArea(fieldId) then
		-- Paisaje abierto (la Cantera Vieja desde el 19-12): el centro del área puede caer en la
		-- mina o en un monte. Sale a 24 studs de uno de los que pelean, dentro de la zona.
		local anchor = #fighters > 0 and rootOf(fighters[math.random(1, #fighters)])
		if anchor then
			at = anchor.Position + Vector3.new(24, 0, 0)
			for _ = 1, 8 do
				if MapService.fieldAt(at) == fieldId then
					break
				end
				local angle = math.random() * math.pi * 2
				at = anchor.Position + Vector3.new(math.cos(angle) * 24, 0, math.sin(angle) * 24)
			end
		end
	end
	local model = CombatService.spawnEnemyAt(at, {
		fieldId = fieldId, boss = def, fighters = #fighters,
	})
	fs.boss = model
	fs.kills = 0
	remotes.Boss:FireAllClients("start", fieldId, model, 1)
	bossStarted:Fire(fieldId, model)
	return model
end

-- Cae un jefe: todos los que le han pegado cobran y cuentan para las misiones.
bossDown = function(enemy, killer: Player?)
	local fieldId = enemy.fieldId
	if fieldId then
		local fs = fieldState(fieldId)
		fs.kills = 0
		fs.bossReadyAt = os.clock() + Combat.BOSS.cooldown
	end
	if killer and not enemy.damageBy[killer] then
		enemy.damageBy[killer] = 0
	end
	local participants = {}
	for player in enemy.damageBy do
		local data = player.Parent and DataService.get(player)
		if data then
			table.insert(participants, player)
			if player ~= killer then
				local pay = filteredReward(player, data, enemy, enemy.reward)
				if pay > 0 then
					local gained = GameService.addCoins(player, data, pay)
					GameService.sync(player)
					GameService.notify(player, string.format("¡%s derrotado! +%s monedas", enemy.boss.name, NumberFormat(gained)))
				end
			end
			-- Misiones (opcional): MissionService.event(player, data, "boss", { zone = id }).
			missions("event", player, data, "boss", { zone = fieldId })
		end
	end
	remotes.Boss:FireAllClients("end", fieldId, enemy.model, true)
	bossDefeated:Fire(fieldId, participants, enemy.model)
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
		-- En pausa, 0: para la pantalla no estás en ningún campo de combate y su interfaz ni aparece.
		local fieldId = Combate.ON and root and MapService.fieldAt(root.Position) or 0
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
		-- El Giro se enfría si llevas un rato sin pegar.
		if (ps.spin or 0) > 0 and now - (ps.spinAt or 0) > Combat.SPIN.decayDelay then
			ps.spin = math.max(ps.spin - Combat.SPIN.decayPerSecond * dt, 0)
			player:SetAttribute("Spin", math.floor(ps.spin))
		end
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
		if Combat.Bosses[fieldId] then
			-- Progreso hacia el jefe (0-1); 2 mientras está vivo; -1 mientras descansa.
			local progress = fs.boss and 2 or (now < (fs.bossReadyAt or 0) and -1 or math.min((fs.kills or 0) / Combat.BOSS.killsToSummon, 1))
			remoteFolder:SetAttribute("Boss" .. fieldId, progress)
		end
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

	local missionModule = script.Parent:FindFirstChild("MissionService")
	if missionModule and missionModule:IsA("ModuleScript") then
		local ok, result = pcall(require, missionModule)
		if ok and type(result) == "table" then
			MissionService = result
		end
	end

	remoteFolder = Instance.new("Folder")
	remoteFolder.Name = "CombatRemotes"
	for _, name in {
		"Attack", "Mash", "TogglePvP", -- cliente -> servidor
		"Block", -- cliente -> servidor (true/false)
		"Guard", -- servidor -> cliente: (víctima, "parry" | "block" | "break", modelo atacante, jugador atacante?)
		"Ability", "Dodge", -- los dos sentidos: el cliente pide esquivar y el servidor lo anuncia
		"Swing", "Hit", "PlayerHit", "ClashStart", "ClashProgress", "ClashEnd", "Finisher", "Shatter", "Quake", -- servidor -> cliente
		"Move",       -- (jugador, "Charge" | "Pierce" | "Launcher" | "Sweep" | "Plunge" | "Land" | "Dash" | "Perfect", ...)
		"Telegraph",  -- aviso en el suelo: (modelo, "circle" | "line", duración, radio o largo, ancho, posición fija?, imparable)
		"Projectile", -- ("spawn", id, posición, dirección, velocidad, vida, devuelta) | ("end", id, posición)
		"Boss",       -- ("start" | "phase" | "end", fieldId, modelo, fase o derrotado)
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
	remotes.Block.OnServerEvent:Connect(onBlock)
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
		updateProjectiles(dt, now)
		separate()
		accumulator += dt
		if accumulator >= 0.5 then
			slowTick(accumulator)
			accumulator = 0
		end
	end)

	-- Solo en Studio, para probar: poner en ReplicatedStorage.CombatRemotes el
	-- atributo DebugQuake = nº de zona saca un terremoto allí, DebugBoss = nº de
	-- zona saca a su jefe, y DebugSpawn = "Tipo" o "Tipo,zona" saca un enemigo
	-- de ese tipo junto al primer jugador (en su campo si está dentro de uno;
	-- si no, uno libre como los del mundo abierto, con el tocado de esa zona).
	if RunService:IsStudio() then
		local function watch(name: string, run: (any) -> ())
			remoteFolder:GetAttributeChangedSignal(name):Connect(function()
				local value = remoteFolder:GetAttribute(name)
				if value ~= nil then
					remoteFolder:SetAttribute(name, nil)
					task.spawn(run, value)
				end
			end)
		end
		watch("DebugQuake", function(value)
			CombatService.triggerQuake(tonumber(value) or 4)
		end)
		watch("DebugBoss", function(value)
			CombatService.spawnBoss(tonumber(value) or 4)
		end)
		watch("DebugSpawn", function(value)
			local kind, field = string.match(tostring(value), "^(%a+),?(%d*)$")
			local player = Players:GetPlayers()[1]
			local root = player and rootOf(player)
			if kind and root then
				local position = root.Position + root.CFrame.LookVector * 18
				local fieldId = tonumber(field) or player:GetAttribute("CombatField") or 0
				if fieldId ~= 0 and MapService.fieldAt(root.Position) == fieldId then
					CombatService.spawnEnemy(fieldId, position, { kind = kind })
				else
					-- Fuera de un campo (mundo abierto): enemigo libre que sigue el
					-- relieve, pasea y persigue; no lo borra la limpieza de campos.
					CombatService.spawnEnemyAt(position, { kind = kind, roam = 20, level = player:GetAttribute("CombatLevel") or 1,
						look = { theme = tonumber(field) or 4, name = "Prueba" } })
				end
			end
		end)
	end
end

return CombatService
