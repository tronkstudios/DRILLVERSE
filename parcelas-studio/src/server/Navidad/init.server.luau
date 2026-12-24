-- Evento de Navidad (servidor): lo enciende y lo apaga, viste rocas y robots y lleva la misión.
-- Fechas, premios y cómo apagarlo: ReplicatedStorage.Shared.Config.Navidad. Piezas: Decorado.
-- data.navidad = { edition, flakes, count, claimed, hat, trail, hatOn, trailOn } (se guarda con la partida).
local ConfigService = game:GetService("ConfigService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.Navidad)
local Fields = require(Shared.Config.Fields)
local NumberFormat = require(Shared.NumberFormat)
local Services = game:GetService("ServerScriptService"):WaitForChild("Server"):WaitForChild("Services")
local DataService = require(Services.DataService)
local GameService = require(Services.GameService)
local MapService = require(Services.MapService)
local MissionService = require(Services.MissionService)
local VeinService = require(Services.VeinService)
local Decorado = require(script.Decorado)

local active = false
local decor = nil
local rng = Random.new()
local liveMode = nil -- clave "navidad_modo" de Configs, si existe
local lastAsk = {}

local folder = Instance.new("Folder")
folder.Name = "Navidad"
local stateRemote = Instance.new("RemoteEvent")
stateRemote.Name = "Estado"
stateRemote.Parent = folder
local askRemote = Instance.new("RemoteFunction")
askRemote.Name = "Pedir"
askRemote.Parent = folder

------------------------------------------------------------------ DATOS
local function stateOf(data)
	local state = data.navidad
	if type(state) ~= "table" then
		state = { hat = false, trail = false, hatOn = false, trailOn = false }
		data.navidad = state
	end
	if state.edition ~= Config.EDITION then -- edición nueva: se cuenta de cero y se conserva lo ganado
		state.edition, state.flakes, state.count, state.claimed = Config.EDITION, 0, 0, 0
	end
	return state
end

local function send(player)
	local data = DataService.get(player)
	if data then
		stateRemote:FireClient(player, stateOf(data))
	end
end

------------------------------------------------------------------ GORRO Y ESTELA DEL JUGADOR
local function dress(player)
	local data, character = DataService.get(player), player.Character
	local head = character and character:FindFirstChild("Head")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not data or not head or not root then
		return
	end
	local state = stateOf(data)
	local hat, trail = character:FindFirstChild("GorroNavidad"), root:FindFirstChild("EstelaNavidad")
	if state.hat and state.hatOn then
		if not hat then
			Decorado.hat(character, head, CFrame.new(0, head.Size.Y * 0.36, 0), math.max(head.Size.X, head.Size.Z) * 1.1)
		end
	elseif hat then
		hat:Destroy()
	end
	if state.trail and state.trailOn then
		if not trail then
			trail = Instance.new("ParticleEmitter")
			trail.Name = "EstelaNavidad"
			trail.Color = ColorSequence.new(Config.SNOW)
			trail.Size = NumberSequence.new(0.35, 0)
			trail.Lifetime = NumberRange.new(1, 1.8)
			trail.Rate = 10
			trail.Speed = NumberRange.new(0.5, 2)
			trail.SpreadAngle = Vector2.new(180, 180)
			trail.Acceleration = Vector3.new(0, -2, 0)
			trail.Parent = root
		end
	elseif trail then
		trail:Destroy()
	end
end

------------------------------------------------------------------ MISIÓN
local function reveal(player, info)
	local remote = ReplicatedStorage.Remotes:FindFirstChild("Reveal")
	if remote then
		remote:FireClient(player, info)
	else
		GameService.notify(player, info.title .. " " .. info.text)
	end
end

local function addFlakes(player, data, amount)
	local state = stateOf(data)
	state.flakes += amount
	local dressed = false
	while Config.REWARDS[state.claimed + 1] and state.flakes >= Config.REWARDS[state.claimed + 1].flakes do
		state.claimed += 1 -- sube antes de dar el premio: nunca se cobra dos veces
		local prize = Config.REWARDS[state.claimed]
		data.tuercas += prize.tuercas or 0
		data.tickets += prize.tickets or 0
		if prize.hat then
			state.hat, state.hatOn, dressed = true, true, true
		end
		if prize.trail then
			state.trail, state.trailOn, dressed = true, true, true
		end
		reveal(player, { kind = "navidad", rarity = math.min(state.claimed + 1, 5), color = Config.RED, title = "¡Premio de Navidad!", text = prize.text })
	end
	if dressed then
		dress(player)
	end
	send(player)
	task.defer(function()
		if DataService.get(player) then
			GameService.sync(player)
			MissionService.sync(player)
		end
	end)
end

-- Cada roca que rompes tú o un robot que te acompaña. Las de tu mina privada no cuentan.
local function broken(player, rock)
	if not active or not player or rock:GetAttribute("OwnerId") then
		return
	end
	local data = DataService.get(player)
	if not data then
		return
	end
	if rock:GetAttribute("Navidad") then
		rock:SetAttribute("Navidad", nil) -- una roca, un premio
		local flakes = rock:GetAttribute("Starter") and Config.QUARRY_FLAKES or Config.ROCK_FLAKES
		local coins = GameService.addCoins(player, data, Fields[rock:GetAttribute("FieldId")].requiredPower * Config.ROCK_COINS)
		reveal(player, { kind = "navidad", rarity = 2, color = Config.RED, title = "¡Roca de Navidad!", text = string.format("+%d %s   +%s monedas", flakes, flakes == 1 and "copo" or "copos", NumberFormat(coins)) })
		addFlakes(player, data, flakes)
		return
	end
	local state = stateOf(data)
	state.count += 1
	if state.count >= Config.ROCKS_PER_FLAKE then
		state.count = 0
		addFlakes(player, data, 1)
	end
end

------------------------------------------------------------------ ROCAS Y ROBOTS
local function maybeRock(rock, chance)
	if active and rock:IsA("BasePart") and rock:GetAttribute("SpawnPos") and not rock:GetAttribute("Vein") and not rock:GetAttribute("Navidad") and rng:NextNumber() < chance then
		rock:SetAttribute("Navidad", true)
		Decorado.rock(rock)
	end
end

local function eachRock(fn)
	for _, model in MapService.fields do
		local rocks = model:FindFirstChild("Rocks")
		for _, rock in rocks and rocks:GetChildren() or {} do
			fn(rock, Config.ROCK_CHANCE)
		end
	end
	local quarry = workspace:FindFirstChild("CanteraBienvenida")
	for _, rock in quarry and quarry:GetChildren() or {} do
		fn(rock, Config.QUARRY_CHANCE)
	end
end

local function robotHat(model)
	if active and model:IsA("Model") then
		local ok, err = pcall(Decorado.robotHat, model)
		if not ok then
			warn("[Navidad] gorro:", err)
		end
	end
end

------------------------------------------------------------------ ENCENDER Y APAGAR
-- Decoración de invierno del mapa (grupo NavidadOpus): fuera de temporada se guarda en ServerStorage.
local opus = workspace:WaitForChild("Map"):FindFirstChild("NavidadOpus") or ServerStorage:FindFirstChild("NavidadOpus")
local function dressMap(on)
	if opus then
		opus.Parent = if on then workspace.Map else ServerStorage
	end
end
dressMap(false)

local function set(on)
	if on == active then
		return
	end
	active = on
	dressMap(on)
	ReplicatedStorage:SetAttribute("NavidadActiva", on)
	local miners = workspace:FindFirstChild("Miners")
	if on then
		decor = Decorado.build()
		eachRock(maybeRock)
		for _, model in miners and miners:GetChildren() or {} do
			robotHat(model)
		end
	else
		if decor then
			decor:Destroy()
			decor = nil
		end
		eachRock(function(rock)
			rock:SetAttribute("Navidad", nil)
			Decorado.clearRock(rock)
		end)
		for _, model in miners and miners:GetChildren() or {} do
			local hat = model:FindFirstChild("GorroNavidad")
			if hat then
				hat:Destroy()
			end
		end
	end
end

local function refresh()
	local mode = liveMode or script:GetAttribute("Modo")
	local now = os.time()
	set(mode == "on" or mode ~= "off" and now >= Config.START and now < Config.FINISH)
end

local function readLive(snapshot)
	local value = snapshot:GetValue("navidad_modo")
	liveMode = (value == "on" or value == "off" or value == "auto") and value or nil
end

------------------------------------------------------------------ ARRANQUE
askRemote.OnServerInvoke = function(player, what)
	for _ = 1, 60 do -- los datos tardan un poco en cargar al entrar
		if DataService.get(player) or not player.Parent then
			break
		end
		task.wait(0.5)
	end
	local data = DataService.get(player)
	if not data then
		return nil
	end
	local state = stateOf(data)
	if what == "hat" or what == "trail" then
		if state[what] and os.clock() - (lastAsk[player] or 0) > 0.3 then
			lastAsk[player] = os.clock()
			state[what .. "On"] = not state[what .. "On"]
			dress(player)
		end
	end
	return state
end

local function onPlayer(player)
	local function onCharacter(character)
		character:WaitForChild("Head", 10)
		for _ = 1, 60 do
			if DataService.get(player) or not player.Parent then
				break
			end
			task.wait(0.5)
		end
		if player.Character == character then
			dress(player)
		end
	end
	player.CharacterAppearanceLoaded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

-- El juego tiene que estar en marcha: el remoto Reveal lo crea VeinService.start, lo último que hace falta.
ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Reveal", 60)
-- Los puntos de bienvenida se conectan al aparecer, sin demorar la Navidad.

-- Enganches sin tocar los otros servicios: se envuelven sus funciones.
local rockBroken = VeinService.rockBroken
VeinService.rockBroken = function(player, rock)
	rockBroken(player, rock)
	local ok, err = pcall(broken, player, rock)
	if not ok then
		warn("[Navidad] roca:", err)
	end
end
local onRespawn = MapService.onRespawn
MapService.onRespawn = function(field, rock)
	if onRespawn then
		onRespawn(field, rock)
	end
	maybeRock(rock, Config.ROCK_CHANCE)
end
local function welcome(quarry)
	if quarry.Name ~= "CanteraBienvenida" then return end
	quarry.ChildAdded:Connect(function(rock)
		maybeRock(rock, Config.QUARRY_CHANCE)
	end)
	if active then
		for _,rock in quarry:GetChildren() do maybeRock(rock, Config.QUARRY_CHANCE) end
	end
end
workspace.ChildAdded:Connect(welcome)
local quarry = workspace:FindFirstChild("CanteraBienvenida")
if quarry then welcome(quarry) end
local miners = workspace:WaitForChild("Miners", 30)
if miners then
	miners.ChildAdded:Connect(robotHat)
end

ReplicatedStorage:SetAttribute("NavidadActiva", false)
folder.Parent = ReplicatedStorage
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
Players.PlayerRemoving:Connect(function(player)
	lastAsk[player] = nil
end)

script:GetAttributeChangedSignal("Modo"):Connect(refresh)
if not RunService:IsStudio() then
	task.spawn(function()
		local ok, snapshot = pcall(ConfigService.GetConfigAsync, ConfigService)
		if ok then
			readLive(snapshot)
			refresh()
			snapshot.UpdateAvailable:Connect(function()
				snapshot:Refresh()
				readLive(snapshot)
				refresh()
			end)
		end
	end)
end
while true do
	refresh()
	task.wait(20)
end
