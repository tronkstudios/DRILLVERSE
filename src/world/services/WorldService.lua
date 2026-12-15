-- Vida del mundo abierto: zona segura (marca OpenWorld para el PvP y el vuelo), enemigos
-- que rondan cada bioma al estilo Cube World, campamentos, jefes en sus guaridas, bichos
-- del cielo, lava que quema y el portal de vuelta.
-- Los enemigos solo existen cerca de algún jugador: se crean al acercarse y se quitan
-- cuando no queda nadie cerca un rato.
local Players = game:GetService("Players")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local World = require(Shared.Config.World)
local CombatFormulas = require(Shared.CombatFormulas)
local Layout = require(Shared.World.WorldLayout)

local MapService = require(script.Parent.MapService)
local GameService = require(script.Parent.GameService)
local WorldBuilder = require(script.Parent.WorldBuilder)

local WorldService = {}

local CombatService -- se carga en start (opcional)
local ACTIVE_RANGE = 320   -- un jugador a esta distancia despierta los enemigos de un sitio
local SLEEP_AFTER = 30     -- segundos sin nadie cerca para quitarlos
local LAVA_DAMAGE = 14     -- por cada 0,25 s de pie en la lava

-- Tipos de enemigo de cada bioma (ver docs/COMBATE.md): mezclas de 2-3 y manadas.
local KINDS = {
	meadow = { "Grunt", "Grunt", "Swarm" },
	forest = { "Grunt", "Charger", "Swarm" },
	swamp = { "Burrower", "Shooter", "Grunt" },
	beach = { "Shield", "Swarm", "Grunt" },
	mushroom = { "Shooter", "Swarm", "Brute" },
	desert = { "Burrower", "Charger", "Brute" },
	snow = { "Brute", "Shield", "Charger" },
	volcano = { "Brute", "Shooter", "Charger" },
	crystal = { "Shield", "Shooter", "Burrower" },
	sky = { "Swarm", "Shooter", "Charger" },
}

------------------------------------------------------------------ AYUDAS
local function rootOf(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if root and humanoid and humanoid.Health > 0 then
		return root, humanoid
	end
	return nil
end

local function anyoneNear(position, range)
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		if root and (root.Position - position).Magnitude < range then
			return true
		end
	end
	return false
end

local function pick(list)
	return list[math.random(1, #list)]
end

------------------------------------------------------------------ ENEMIGOS
-- Cada sitio (marcador del mapa) tiene sus huecos; cada hueco se rellena al rato de morir.
local sites = {}

local function regionOf(site)
	return World.Regions[site.region]
end

local function rewardFor(fieldId, level, mult)
	return math.ceil(CombatFormulas.enemyReward(fieldId, level) * mult)
end

-- Opciones de spawnEnemyAt para cada hueco de un sitio.
local function makeOptions(site, slot)
	if site.kind == "SkyRoam" then
		local looks = World.Enemies.sky
		local level = math.random(World.SKY_LEVELS[1], World.SKY_LEVELS[2])
		return {
			level = level, look = pick(looks), kind = pick(KINDS.sky), roam = 30, aggro = 45, leash = 60, rise = false,
			reward = rewardFor(World.Sky.ISLAND_FIELDS[1], level, World.Sky.REWARD_MULT),
		}
	end
	local region = regionOf(site)
	local looks = World.Enemies[region.id]
	local lo, hi = region.levels[1], region.levels[2]
	local fieldId = region.fields[#region.fields]
	if site.kind == "Lair" then
		local level = hi + World.BOSS_LEVEL_BONUS
		return {
			level = level, look = looks.boss, elite = true, mod = "Titan", kind = "Brute", roam = 8, aggro = 34, leash = 50, rise = true,
			reward = rewardFor(fieldId, level, World.REWARD_MULT * 6),
		}
	end
	local level = math.random(lo, hi)
	local kinds = KINDS[region.key]
	local kind = site.kind == "Camp" and kinds[(slot - 1) % #kinds + 1] or pick(kinds)
	local elite = math.random() < 0.08
	return {
		level = level, look = looks[(slot % 2) + 1], kind = kind, elite = elite,
		mod = elite and pick({ "Veloz", "Titan", "Furioso" }) or nil,
		roam = site.kind == "Camp" and 22 or 80, aggro = site.kind == "Camp" and 38 or 30, leash = site.kind == "Camp" and 70 or 140,
		rise = true, reward = rewardFor(fieldId, level, World.REWARD_MULT),
	}
end

local function slotsOf(kind)
	if kind == "Camp" then
		return World.CAMP_ENEMIES
	elseif kind == "Lair" then
		return 1
	elseif kind == "SkyRoam" then
		return 3
	end
	return math.random() < 0.35 and 3 or 2 -- manadas sueltas
end

local function spawnSlot(site, slot)
	local options = makeOptions(site, slot)
	if options.kind == "Swarm" and site.kind ~= "Lair" then
		options.level = math.max(1, options.level - 2) -- las broquillas van de pocos en pocos
	end
	local angle = slot * 2.1
	local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * (site.kind == "Lair" and 0 or 8)
	local position = site.position + offset
	local y = MapService.groundAt(position.X, position.Z, position.Y)
	local ok, model = pcall(CombatService.spawnEnemyAt, Vector3.new(position.X, y, position.Z), options)
	if ok and model then
		site.models[slot] = model
		model:SetAttribute("WorldSite", site.kind)
	else
		warn("[WorldService] no sale el enemigo:", model)
	end
end

local function wake(site)
	site.awake = true
	for slot = 1, site.slots do
		if not site.models[slot] and os.clock() >= (site.nextSpawn[slot] or 0) then
			spawnSlot(site, slot)
		end
	end
end

local function sleep(site)
	site.awake = false
	for slot, model in site.models do
		if model.Parent then
			pcall(CombatService.killEnemy, model, nil)
			if model.Parent then
				model:Destroy()
			end
		end
		site.models[slot] = nil
	end
end

local function stepSites()
	local now = os.clock()
	for _, site in sites do
		-- Huecos vacíos: el enemigo ha muerto; vuelve a salir al rato.
		for slot, model in site.models do
			if not model.Parent then
				site.models[slot] = nil
				site.nextSpawn[slot] = now + (site.kind == "Lair" and World.BOSS_RESPAWN or World.ENEMY_RESPAWN)
			end
		end
		if anyoneNear(site.position, ACTIVE_RANGE) then
			site.lastSeen = now
			wake(site)
		elseif site.awake and now - site.lastSeen > SLEEP_AFTER then
			sleep(site)
		end
	end
end

------------------------------------------------------------------ ZONA SEGURA Y LAVA
local burnt = {}

local function stepPlayers()
	for _, player in Players:GetPlayers() do
		local root, humanoid = rootOf(player)
		if root then
			local safe = Layout.inCamp(root.Position)
			if player:GetAttribute("OpenWorld") ~= not safe then
				player:SetAttribute("OpenWorld", not safe)
			end
			player:SetAttribute("SafeZone", safe)
			-- La lava quema a quien va a pie (en mecha no se nota).
			local p = root.Position
			if p.Y < World.Sky.CLOUD_BOTTOM and player:GetAttribute("CombatDisabled") ~= true
				and p.X >= World.X0 and p.X < World.X1 and p.Z >= World.Z0 and p.Z < World.Z1 then
				local h, kind = WorldBuilder.grid():at(p.X, p.Z)
				if kind == "lavabed" and p.Y < h + 7 then
					humanoid:TakeDamage(LAVA_DAMAGE)
					if not burnt[player] or os.clock() - burnt[player] > 4 then
						burnt[player] = os.clock()
						GameService.notify(player, "🔥 ¡La lava quema! Sal de ahí")
					end
				end
			end
		end
	end
end

------------------------------------------------------------------ ARRANQUE
function WorldService.start()
	local module = script.Parent:FindFirstChild("CombatService")
	if module then
		local ok, result = pcall(require, module)
		CombatService = ok and result or nil
	end
	if CombatService then
		CombatService.groundAt = function(x, z, y)
			return MapService.groundAt(x, z, y)
		end
	else
		warn("[WorldService] sin CombatService: no habrá enemigos ni PvP")
	end

	-- Portal de vuelta a las minas.
	local portalModule = script.Parent:FindFirstChild("PortalService")
	if portalModule then
		local PortalService = require(portalModule) :: any
		for _, d in workspace.Map:GetDescendants() do
			if d:IsA("BasePart") and d.Name == "WorldPortal" then
				PortalService.addPortal(d, "main")
			end
		end
	end

	if CombatService then
		for _, s in workspace.Map.Spots:GetChildren() do
			if s.Name == "Camp" or s.Name == "Roam" or s.Name == "Lair" or s.Name == "SkyRoam" then
				local region = s:GetAttribute("Region")
				table.insert(sites, {
					kind = s.Name,
					region = region,
					position = s.Position,
					slots = slotsOf(s.Name),
					models = {},
					nextSpawn = {},
					lastSeen = 0,
					awake = false,
				})
			end
		end
	end

	Players.PlayerAdded:Connect(function(player)
		player:SetAttribute("OpenWorld", true)
	end)
	for _, player in Players:GetPlayers() do
		player:SetAttribute("OpenWorld", true)
	end
	Players.PlayerRemoving:Connect(function(player)
		burnt[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(0.25)
			local ok, err = pcall(stepPlayers)
			if not ok then
				warn("[WorldService] jugadores:", err)
			end
		end
	end)
	if CombatService then
		task.spawn(function()
			while true do
				task.wait(1)
				local ok, err = pcall(stepSites)
				if not ok then
					warn("[WorldService] enemigos:", err)
				end
			end
		end)
	end
	print(string.format("[Drillverse] mundo abierto listo: %d sitios con enemigos, %d vetas", #sites, #MapService.veins))
end

-- Para probar en Studio: cuántos enemigos hay despiertos.
function WorldService.awakeCount()
	local n = 0
	for _, site in sites do
		for _ in site.models do
			n += 1
		end
	end
	return n
end

return WorldService
