-- PvE (servidor): bichos en los campamentos de las regiones, cacerías por oleadas, jefe,
-- botín (chatarra, núcleos, trofeos) y reaparición sin perder nada. Datos en Config/Pve;
-- cuentas en shared/PveFormulas; la pelea en sí es la de CombatService (misma IA y reglas).
--
-- Dónde salen: piezas con la etiqueta "PveCamp" (atributo Camp) y "PveSafeSpawn" (atributo
-- Region) que pone el hilo del mapa. Sin ellas no sale nadie.
-- Rendimiento: como mucho Pve.MAX_AWAKE_PER_PLAYER bichos alrededor de cada jugador y
-- Pve.MAX_AWAKE_SERVER en el servidor; un campamento sin nadie a WAKE_RADIUS se duerme.
-- PvP: nada. Al caer en el PvE no se pierde nada (DRILLVERSE.md §4).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Pve = require(Shared.Config.Pve)
local Brainbots = require(Shared.Config.Brainbots)
local PveFormulas = require(Shared.PveFormulas)
local NumberFormat = require(Shared.NumberFormat)

local PveService = {}

local GameService, CombatService, DataService
local fx
local rng = Random.new()
local camps = {}      -- [id] = estado del campamento
local tracked = {}    -- [Model] = { camp, species, tier, shiny }
local safeSpawns = {} -- [región] = BasePart
local respawnAt = {}  -- [Player] = región donde reaparecer
local seenTip = {}    -- [Player] = { [especie] = true } consejos ya dados en esta sesión
local warned = false
local visited = setmetatable({}, { __mode = "k" }) -- [Player] = true tras su primer campamento
local firstVisit

local function notify(player: Player, text: string)
	if GameService and GameService.notify then
		GameService.notify(player, text)
	end
end

local function flat(v: Vector3): Vector3
	return Vector3.new(v.X, 0, v.Z)
end

local function rootOf(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root and root:IsA("BasePart") and root or nil
end

local function alive(player: Player): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	return humanoid ~= nil and humanoid.Health > 0 and rootOf(player) ~= nil
end

------------------------------------------------------------------ CAMPAMENTOS
local function addCamp(part: Instance)
	if not part:IsA("BasePart") then
		return
	end
	local id = part:GetAttribute("Camp")
	local def = type(id) == "string" and Pve.Camps[id]
	if not def then
		warn("[PveService] PveCamp sin un Camp válido:", part:GetFullName())
		return
	end
	camps[id] = {
		id = id, def = def, part = part,
		radius = tonumber(part:GetAttribute("Radius")) or Pve.CAMP_RADIUS,
		alive = {}, awake = false, lastPlayerAt = -math.huge, nextAmbient = 0,
		nextHuntAt = math.huge, hunt = nil, hunts = 0, bossReadyAt = 0, boss = nil,
	}
end

local function addSafe(part: Instance)
	local region = part:GetAttribute("Region")
	if part:IsA("BasePart") and type(region) == "string" then
		safeSpawns[region] = part
	end
end

-- Quita de las listas los bichos que ya no existen (derribados, explotados, borrados).
local function prune(camp)
	for model in camp.alive do
		if not model.Parent then
			camp.alive[model] = nil
			tracked[model] = nil
			if camp.boss == model then
				camp.boss = nil
			end
		end
	end
end

local function serverAlive(): number
	local n = 0
	for model in tracked do
		if model.Parent then
			n += 1
		end
	end
	return n
end

-- Jugadores cerca de un campamento: near = a WAKE_RADIUS (lo mantienen despierto);
-- inside = dentro del campamento y con la región abierta (lo alborotan y fijan el nivel).
local function playersAround(camp)
	local center = flat(camp.part.Position)
	local near, inside = {}, {}
	local region = Pve.Regions[camp.def.region]
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and alive(player) then
			local distance = (flat(root.Position) - center).Magnitude
			if distance <= Pve.WAKE_RADIUS then
				table.insert(near, player)
				local data = DataService.get(player)
				if distance <= camp.radius and data and (data.zones or 1) >= (region and region.minZone or 1) then
					table.insert(inside, player)
				end
			end
		end
	end
	return near, inside
end

-- ¿Cabe un bicho más? Ningún jugador cercano puede tener ya MAX_AWAKE_PER_PLAYER alrededor.
local function roomFor(near): boolean
	if serverAlive() >= Pve.MAX_AWAKE_SERVER then
		return false
	end
	for _, player in near do
		local root = rootOf(player)
		if root then
			local around = 0
			local here = flat(root.Position)
			for model in tracked do
				local pivot = model.Parent and model:GetPivot()
				if pivot and (flat(pivot.Position) - here).Magnitude <= Pve.WAKE_RADIUS then
					around += 1
				end
			end
			if around >= Pve.MAX_AWAKE_PER_PLAYER then
				return false
			end
		end
	end
	return true
end

-- Punto al azar dentro del campamento, fuera del campamento seguro de la región.
local function spawnPoint(camp): Vector3
	local center = camp.part.Position
	local safe = safeSpawns[camp.def.region]
	local point = center
	for _ = 1, 8 do
		local angle = rng:NextNumber() * math.pi * 2
		local distance = camp.radius * 0.6 * math.sqrt(rng:NextNumber())
		point = center + Vector3.new(math.cos(angle) * distance, 0, math.sin(angle) * distance)
		if not safe or (flat(point) - flat(safe.Position)).Magnitude > Pve.SAFE_RADIUS then
			break
		end
	end
	return point
end

local function bestOf(inside)
	local level, zone = 1, 1
	for _, player in inside do
		level = math.max(level, CombatService.playerLevel(player))
		local data = DataService.get(player)
		zone = math.max(zone, data and data.zones or 1)
	end
	return level, zone
end

local function giveTips(inside, speciesId: string)
	local species = Pve.Species[speciesId]
	if not species or not species.tip then
		return
	end
	for _, player in inside do
		local seen = seenTip[player] or {}
		seenTip[player] = seen
		local data = DataService.get(player)
		local known = data and data.pve and data.pve.trophies and data.pve.trophies[speciesId]
		if not seen[speciesId] and not known then
			seen[speciesId] = true
			notify(player, string.format("%s: %s", species.name, species.tip))
		end
	end
end

-- Saca un bicho (o el jefe si bossId) en el campamento. Devuelve el modelo o nil.
local function spawnOne(camp, inside, speciesId: string?, bossId: string?, at: Vector3?)
	local level, zone = bestOf(inside)
	local def = bossId and Pve.Bosses[bossId] or Pve.Species[speciesId :: string]
	if not def then
		return nil
	end
	local elite = not bossId and rng:NextNumber() < Pve.ELITE_CHANCE
	local shiny = not bossId and rng:NextNumber() < Pve.SHINY_CHANCE
	local accent = shiny and Color3.fromRGB(255, 210, 60) or def.accent
	local options = {
		level = bossId and level or PveFormulas.pickLevel(level, elite, rng),
		elite = elite,
		look = { name = (shiny and "Brillante " or "") .. def.name, body = def.body, accent = accent,
			size = 5 * (def.size or 1), species = def.decor, plain = true },
		reward = PveFormulas.coinReward(zone, def.reward, elite),
		leash = Pve.LEASH,
		roam = camp.radius * 0.5,
		terrain = true,
	}
	if bossId then
		-- Las fases y ataques del jefe; sus refuerzos los saca este servicio (BossPhase).
		options.boss = { name = def.name, phases = def.phases }
		options.fighters = math.max(#inside, 1)
		options.bossHits = def.hits
		-- Las monedas del jefe las paga este servicio con su tabla (Pve.BOSS_REWARD), no CombatService.
		options.reward = 0
	else
		options.kind = def.archetype
	end
	local ok, model = pcall(CombatService.spawnEnemyAt, at or spawnPoint(camp), options)
	if not ok or not model then
		warn("[PveService] no se pudo sacar", bossId or speciesId, model)
		return nil
	end
	model:SetAttribute("PveCamp", camp.id)
	model:SetAttribute("PveSpecies", bossId or speciesId)
	model:SetAttribute("PveBoss", bossId ~= nil)
	model:SetAttribute("Shiny", shiny)
	camp.alive[model] = true
	tracked[model] = { camp = camp, species = bossId or speciesId, tier = bossId and "boss" or (elite and "elite" or "normal"), shiny = shiny }
	if bossId then
		camp.boss = model
	else
		giveTips(inside, speciesId :: string)
	end
	return model
end

local function sleep(camp)
	for model in camp.alive do
		tracked[model] = nil
		if model.Parent then
			CombatService.despawnEnemy(model)
		end
	end
	camp.alive = {}
	camp.boss = nil
	camp.awake = false
	camp.hunt = nil
	camp.nextHuntAt = math.huge
end

local function weightedPick(roster: { string }): string
	local total = #roster + 2 -- el primero pesa 3
	local roll = rng:NextNumber() * total
	for index, id in roster do
		roll -= index == 1 and 3 or 1
		if roll <= 0 then
			return id
		end
	end
	return roster[1]
end

------------------------------------------------------------------ CACERÍAS
local function startWave(camp, inside, now: number)
	local hunt = camp.hunt
	hunt.wave += 1
	hunt.nextWaveAt = now + Pve.HUNT.waveGap
	hunt.models = {}
	local last = hunt.wave >= Pve.HUNT.waves
	local withBoss = last and camp.def.boss and hunt.boss and not camp.boss and now >= camp.bossReadyAt
	if withBoss then
		local model = spawnOne(camp, inside, nil, camp.def.boss, camp.part.Position)
		if model then
			hunt.models[model] = true
			for _, player in inside do
				notify(player, string.format("¡%s ha salido de la %s! Lucha en grupo", Pve.Bosses[camp.def.boss].name, camp.def.name))
			end
		end
	end
	local near = playersAround(camp)
	for _, speciesId in PveFormulas.buyWave(PveFormulas.waveBudget(#inside), camp.def.roster, rng) do
		if not roomFor(near) then
			break
		end
		local model = spawnOne(camp, inside, speciesId)
		if model then
			hunt.models[model] = true
		end
	end
	if not withBoss then
		for _, player in inside do
			notify(player, string.format("¡%s se alborota! Oleada %d de %d", camp.def.name, hunt.wave, Pve.HUNT.waves))
		end
	end
end

local function huntStep(camp, inside, now: number)
	local hunt = camp.hunt
	if not hunt then
		if #inside > 0 and now >= camp.nextHuntAt then
			camp.hunts += 1
			camp.hunt = { wave = 0, nextWaveAt = now, models = {}, boss = camp.hunts % Pve.HUNT.bossEvery == 0 }
			startWave(camp, inside, now)
		end
		return
	end
	local cleared = true
	for model in hunt.models do
		if model.Parent then
			cleared = false
			break
		end
	end
	if hunt.wave < Pve.HUNT.waves then
		if #inside > 0 and (cleared or now >= hunt.nextWaveAt) then
			startWave(camp, inside, now)
		end
	elseif cleared then
		camp.hunt = nil
		camp.nextHuntAt = now + Pve.HUNT.every
	end
end

------------------------------------------------------------------ DIRECTOR
local function tickCamp(camp, now: number)
	prune(camp)
	local near, inside = playersAround(camp)
	if #near == 0 then
		if camp.awake and now - camp.lastPlayerAt >= Pve.SLEEP_AFTER then
			sleep(camp)
		end
		return
	end
	camp.lastPlayerAt = now
	if #inside == 0 and not camp.awake then
		return -- nadie con la región abierta dentro: el campamento sigue tranquilo
	end
	if not camp.awake then
		camp.awake = true
		camp.nextAmbient = now
		camp.nextHuntAt = now + Pve.HUNT.every
	end
	if #inside == 0 then
		return
	end
	for _, player in inside do
		if not visited[player] then
			visited[player] = true
			firstVisit(player)
		end
	end
	-- Bichos sueltos: de uno en uno hasta AMBIENT.
	local loose = 0
	for model in camp.alive do
		if not (camp.hunt and camp.hunt.models[model]) and camp.boss ~= model then
			loose += 1
		end
	end
	if loose < Pve.AMBIENT and now >= camp.nextAmbient and roomFor(near) then
		camp.nextAmbient = now + Pve.AMBIENT_RESPAWN
		spawnOne(camp, inside, weightedPick(camp.def.roster))
	end
	huntStep(camp, inside, now)
end

local function tick()
	if next(camps) == nil then
		if not warned then
			warned = true
			print("[PveService] sin campamentos (etiqueta PveCamp): el PvE espera al mapa")
		end
		return
	end
	local now = os.clock()
	for _, camp in camps do
		tickCamp(camp, now)
	end
end

------------------------------------------------------------------ BOTÍN
local function lootText(loot, tier: string): string
	local parts = { string.format("+%d chatarra salvaje", loot.scrap) }
	if loot.cores > 0 then
		table.insert(parts, string.format("+%d núcleo de criatura", loot.cores))
	end
	return (tier == "boss" and "¡Botín del jefe! " or "") .. table.concat(parts, " · ")
end

local function giveLoot(player: Player, model: Model, info)
	local data = DataService.get(player)
	if not data then
		return
	end
	PveFormulas.ensure(data)
	local loot = PveFormulas.rollLoot(data, info.tier, info.species, info.shiny, rng)
	notify(player, lootText(loot, info.tier))
	local def = Pve.Species[info.species] or Pve.Bosses[info.species]
	if loot.trophy and def then
		notify(player, string.format("¡Trofeo nuevo: %s! +%d %% de daño contra ellos", def.name, math.floor(Brainbots.TROPHY_BONUS * 100 + 0.5)))
	end
	if loot.shiny and def then
		notify(player, string.format("¡Trofeo BRILLANTE: %s!", def.name))
	end
	if info.tier == "boss" then
		local boss = Pve.Bosses[info.species]
		if boss and boss.paint and not data.brainbots.paints[boss.paint] then
			data.brainbots.paints[boss.paint] = true
			notify(player, string.format("¡Pintura de Brainbot desbloqueada: caparazón de %s!", boss.name))
		end
	end
	if fx then
		fx:FireClient(player, "loot", { scrap = loot.scrap, cores = loot.cores, trophy = loot.trophy, shiny = loot.shiny,
			species = info.species, position = model.Parent and model:GetPivot().Position or nil })
	end
	if GameService.sync then
		GameService.sync(player)
	end
end

local function onEnemyKilled(player: Player, info)
	local model = info and info.model
	local entry = model and tracked[model]
	if not entry or entry.tier == "boss" or not player then
		return -- el jefe se reparte en onBossDefeated (a todos los que le pegaron)
	end
	giveLoot(player, model, entry)
end

-- Monedas de un jefe para un participante, con su tabla y su techo (PveFormulas.bossCoins).
local function payBoss(player: Player, entry)
	local data = DataService.get(player)
	if not data then
		return
	end
	local boss = Pve.Bosses[entry.species]
	local reward = PveFormulas.bossCoins(data, entry.species, os.time())
	local name = boss and boss.name or "el jefe"
	if reward.coins > 0 then
		local gained = GameService.addCoins(player, data, reward.coins)
		if reward.first then
			notify(player, string.format("¡Primera vez que vences a %s! +%s monedas", name, NumberFormat(gained)))
		else
			notify(player, string.format("¡%s derrotado! +%s monedas", name, NumberFormat(gained)))
		end
	elseif reward.capped then
		notify(player, string.format("¡%s derrotado! Esta hora ya has cobrado %d jefes: este te da chatarra y núcleo",
			name, Pve.BOSS_REWARD.paidPerHour))
	end
end

local function onBossDefeated(_fieldId, participants, model)
	local entry = model and tracked[model]
	if not entry or entry.tier ~= "boss" then
		return
	end
	entry.camp.bossReadyAt = os.clock() + Pve.HUNT.bossCooldown
	for _, player in participants or {} do
		payBoss(player, entry)
		giveLoot(player, model, entry)
	end
end

-- Techo de las monedas de las bajas (CombatService.rewardFilter). Solo toca a los bichos del PvE:
-- los jefes pagan con payBoss (0 aquí) y el resto de enemigos del juego no cambia.
local function rewardFilter(player: Player, data, model: Model?, amount: number): number
	local entry = model and tracked[model]
	if not entry then
		return amount
	end
	if entry.tier == "boss" then
		return 0
	end
	local paid, reached, wait = PveFormulas.capCoins(data, amount, os.time())
	if reached then
		notify(player, string.format("¡Ya has cazado muchas monedas esta hora! Los bichos siguen dando chatarra; vuelven a dar monedas en %d min",
			math.max(math.ceil(wait / 60), 1)))
	end
	return paid
end

local function onBossPhase(model: Model, phase: number)
	local entry = tracked[model]
	local boss = entry and entry.tier == "boss" and Pve.Bosses[entry.species]
	local adds = boss and boss.adds and boss.adds[phase - 1]
	if not adds then
		return
	end
	local camp = entry.camp
	local near, inside = playersAround(camp)
	for _, speciesId in adds do
		if roomFor(near) then
			local model2 = spawnOne(camp, inside, speciesId)
			if model2 and camp.hunt then
				camp.hunt.models[model2] = true
			end
		end
	end
end

------------------------------------------------------------------ CAER SIN PERDER NADA
local function onDefeated(player: Player, enemyModel: Model?, rescued: boolean?)
	local entry = enemyModel and tracked[enemyModel]
	if not entry then
		return
	end
	notify(player, Pve.RESPAWN_NOTICE)
	if rescued then
		-- Combate para niños: no ha muerto. Se le lleva ya al campamento seguro, con todo.
		local spawn = safeSpawns[entry.camp.def.region]
		local character = player.Character
		if spawn and character then
			character:PivotTo(spawn.CFrame + Vector3.new(0, 4, 0))
		end
		return
	end
	respawnAt[player] = entry.camp.def.region
end

local function onCharacter(player: Player, character: Model)
	local region = respawnAt[player]
	respawnAt[player] = nil
	local spawn = region and safeSpawns[region]
	if not spawn then
		return
	end
	task.defer(function()
		local root = character:WaitForChild("HumanoidRootPart", 5)
		if root and character.Parent then
			character:PivotTo(spawn.CFrame + Vector3.new(0, 4, 0))
		end
	end)
end

-- Primera vez que entras en un campamento: qué es el PvE y que no se pierde nada.
function firstVisit(player: Player)
	local data = DataService.get(player)
	if not data then
		return
	end
	PveFormulas.ensure(data)
	if not data.pve.tutorial then
		data.pve.tutorial = true
		notify(player, "¡Bichos del Bosque! Dan chatarra salvaje para mejorar tu Brainbot. Si te quedas sin vida, Bujía te rescata y no pierdes nada")
	end
end

------------------------------------------------------------------ ARRANQUE
function PveService.start(gameService, combatService, dataService, options)
	GameService = gameService
	CombatService = combatService
	DataService = dataService
	options = options or {}
	if options.seed then
		rng = Random.new(options.seed)
	end
	local folder = ReplicatedStorage:FindFirstChild("Remotes")
	if folder then
		fx = Instance.new("RemoteEvent")
		fx.Name = "PveFx"
		fx.Parent = folder
	end
	if not require(ReplicatedStorage.Shared.Config.Combate).ON then
		return -- combate en pausa: los campamentos del Bosque se quedan vacíos
	end
	for _, part in CollectionService:GetTagged("PveCamp") do
		addCamp(part)
	end
	for _, part in CollectionService:GetTagged("PveSafeSpawn") do
		addSafe(part)
	end
	CollectionService:GetInstanceAddedSignal("PveCamp"):Connect(addCamp)
	CollectionService:GetInstanceAddedSignal("PveSafeSpawn"):Connect(addSafe)

	CombatService.rewardFilter = rewardFilter
	CombatService.EnemyKilled:Connect(onEnemyKilled)
	CombatService.BossDefeated:Connect(onBossDefeated)
	if CombatService.BossPhase then
		CombatService.BossPhase:Connect(onBossPhase)
	end
	CombatService.PlayerDefeated:Connect(onDefeated)

	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		respawnAt[player] = nil
		seenTip[player] = nil
	end)

	local acc = 0
	RunService.Heartbeat:Connect(function(dt)
		acc += dt
		if acc < Pve.TICK then
			return
		end
		acc = 0
		local ok, err = pcall(tick)
		if not ok then
			warn("[PveService]", err)
		end
	end)
end

-- Para las pruebas.
PveService._camps = camps
PveService._tracked = tracked
PveService._tick = tick
PveService.serverAlive = serverAlive
return PveService
