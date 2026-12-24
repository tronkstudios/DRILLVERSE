-- Brainbots (servidor): comprar, mejorar, pilotar y cambiar de modo. Todo se decide aquí;
-- el cliente (BrainbotController) solo pide por el remoto Brainbot y pinta.
--
--   Remotes.Brainbot   RemoteFunction (acción, argumento) -> ok, mensaje, estado
--     "state"            estado para la tienda del taller
--     "buy", id          comprar (zona abierta y monedas)
--     "upgrade", id      subir un nivel (monedas + chatarra + minerales del almacén + núcleo)
--     "pilot", id | ""   subirse a un Brainbot tuyo o bajarse
--     "mode", nombre     Choque, Lejos o Escudo
--
-- Pilotar: el modelo de cubos se suelda al HumanoidRootPart, el avatar se oculta y el combate
-- a pie usa la potencia del Brainbot (CombatService.setModifier) y su especial (atributo
-- BrainbotAbility del personaje, que lee CombatService al pulsar R).
-- Guardado: data.brainbots y data.pve con valores por defecto (PveFormulas.ensure).
-- Taller: cualquier pieza con la etiqueta «BrainbotTaller» (la pone el hilo del mapa) abre la
-- tienda con su ProximityPrompt; si no trae uno, se le crea. Sin taller en el mapa no pasa nada.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Brainbots = require(Shared.Config.Brainbots)
local Fields = require(Shared.Config.Fields)
local PveFormulas = require(Shared.PveFormulas)
local BrainbotModels = require(Shared.BrainbotModels)
local NumberFormat = require(Shared.NumberFormat)

local BrainbotService = {}

local GameService, CombatService, DataService
local remote
local states = {} -- [Player] = { lastRequest, lastMode, lastPilot, mounted = { model, hidden, speed } }

local REQUEST_GAP = 0.12

local function stateOf(player: Player)
	local s = states[player]
	if not s then
		s = { lastRequest = -math.huge, lastMode = -math.huge, lastPilot = -math.huge }
		states[player] = s
	end
	return s
end

local function notify(player: Player, text: string)
	if GameService and GameService.notify then
		GameService.notify(player, text)
	end
end

------------------------------------------------------------------ ALMACÉN MAESTRO (otro hilo)
local function almacen()
	local cfg = Brainbots.ALMACEN
	local folder = script.Parent
	local module = folder and folder:FindFirstChild(cfg.module)
	if not module then
		return nil
	end
	local ok, service = pcall(require, module)
	if not ok or type(service) ~= "table" or type(service[cfg.count]) ~= "function" or type(service[cfg.take]) ~= "function" then
		return nil
	end
	return service
end

local function storedMinerals(player: Player, data, zone: number): number?
	local service = almacen()
	if not service then
		return nil
	end
	local ok, count = pcall(service[Brainbots.ALMACEN.count], player, data, zone)
	return ok and tonumber(count) or 0
end

local function takeMinerals(player: Player, data, zone: number, amount: number): boolean
	local service = almacen()
	if not service then
		return true -- sin almacén las mejoras no piden minerales
	end
	local ok, done = pcall(service[Brainbots.ALMACEN.take], player, data, zone, amount)
	return ok and done == true
end

------------------------------------------------------------------ ESTADO PARA LA TIENDA
function BrainbotService.snapshot(player: Player)
	local data = DataService.get(player)
	if not data then
		return nil
	end
	PveFormulas.ensure(data)
	local bb, pve = data.brainbots, data.pve
	local hasAlmacen = almacen() ~= nil
	local list = {}
	for _, def in Brainbots.List do
		local row = bb.owned[def.id]
		local level = row and row.level or 0
		local nextCost = row and PveFormulas.upgradeCost(def, level + 1) or nil
		if nextCost and not hasAlmacen then
			nextCost.minerals = 0
		end
		table.insert(list, {
			id = def.id,
			owned = row ~= nil,
			level = level,
			unlocked = (data.zones or 1) >= def.zone,
			zoneName = Fields[def.zone] and Fields[def.zone].name or ("Zona " .. def.zone),
			price = def.price,
			power = PveFormulas.botPower(def, level),
			nextCost = nextCost,
			stored = nextCost and nextCost.minerals > 0 and storedMinerals(player, data, def.zone) or nil,
		})
	end
	local trophies = 0
	for _ in pve.trophies do
		trophies += 1
	end
	return {
		bots = list,
		active = bb.active,
		mode = bb.active ~= "" and PveFormulas.modeOf(data, Brainbots.byId[bb.active]) or bb.mode,
		coins = data.coins,
		scrap = pve.scrap,
		cores = pve.cores,
		trophies = trophies,
		almacen = hasAlmacen,
		odds = PveFormulas.odds(),
	}
end

local function push(player: Player)
	if remote and remote.fx then
		remote.fx:FireClient(player, "state", BrainbotService.snapshot(player))
	end
end

------------------------------------------------------------------ PILOTAR
local function humanoidOf(character: Model?)
	return character and character:FindFirstChildOfClass("Humanoid")
end

local function rootOf(character: Model?)
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return root and root:IsA("BasePart") and root or nil
end

local function applySpeed(player: Player, data)
	local s = stateOf(player)
	local mounted = s.mounted
	local humanoid = humanoidOf(player.Character)
	if not mounted or not humanoid then
		return
	end
	local mods = PveFormulas.combatModifiers(data, nil, true)
	humanoid.WalkSpeed = mounted.speed * mods.speed
	player:SetAttribute("BrainbotMode", PveFormulas.modeOf(data, Brainbots.byId[data.brainbots.active]))
end

local function dismount(player: Player)
	local s = stateOf(player)
	local mounted = s.mounted
	s.mounted = nil
	player:SetAttribute("Brainbot", nil)
	player:SetAttribute("BrainbotMode", nil)
	if not mounted then
		return
	end
	if mounted.model then
		mounted.model:Destroy()
	end
	local character = mounted.character
	if character and character.Parent then
		for item, value in mounted.hidden do
			if item.Parent then
				item.Transparency = value
			end
		end
		local humanoid = humanoidOf(character)
		if humanoid then
			humanoid.WalkSpeed = mounted.speed
		end
		character:SetAttribute("BrainbotAbility", nil)
		character:SetAttribute("BrainbotId", nil)
	end
end

local function canMount(player: Player): (boolean, string?)
	local character = player.Character
	local humanoid = humanoidOf(character)
	if not character or not humanoid or humanoid.Health <= 0 or not rootOf(character) then
		return false, "Espera a estar en pie"
	end
	if player:GetAttribute("MechaSize") ~= nil then
		return false, "Bájate del mecha primero"
	end
	if character:GetAttribute("OnRails") or character:GetAttribute("Riding") then
		return false, "Bájate de la vagoneta primero"
	end
	return true
end

local function mount(player: Player, data, def)
	dismount(player)
	local character = player.Character
	local humanoid = humanoidOf(character)
	local root = rootOf(character)
	if not character or not humanoid or not root then
		return false
	end
	local model = BrainbotModels.build(def)
	local core = model.PrimaryPart
	-- Oculta el avatar (no el taladro: el Brainbot lo lleva).
	local hidden = {}
	for _, item in character:GetDescendants() do
		if (item:IsA("BasePart") or item:IsA("Decal")) and item ~= root and not item:FindFirstAncestorOfClass("Tool") then
			hidden[item] = item.Transparency
			item.Transparency = 1
		end
	end
	local drop = (humanoid.HipHeight or 2) + root.Size.Y / 2
	local offset = CFrame.new(0, -drop + (model:GetAttribute("CoreY") or 0), 0)
	model:PivotTo(root.CFrame * offset)
	local weld = Instance.new("Weld")
	weld.Name = "BrainbotWeld"
	weld.Part0 = root
	weld.Part1 = core
	weld.C0 = offset
	weld.C1 = CFrame.new()
	weld.Parent = core
	model.Parent = character
	stateOf(player).mounted = { model = model, hidden = hidden, speed = humanoid.WalkSpeed, character = character }
	character:SetAttribute("BrainbotAbility", def.ability)
	character:SetAttribute("BrainbotId", def.id)
	player:SetAttribute("Brainbot", def.id)
	applySpeed(player, data)
	return true
end

------------------------------------------------------------------ ACCIONES
local actions = {}

function actions.state(_player: Player, _data, _arg)
	return true, nil
end

function actions.buy(player: Player, data, id)
	local def = type(id) == "string" and Brainbots.byId[id]
	if not def then
		return false, "Ese Brainbot no existe"
	end
	if data.brainbots.owned[id] then
		return false, "Ya es tuyo"
	end
	if (data.zones or 1) < def.zone then
		return false, string.format("Abre %s para comprarlo", Fields[def.zone] and Fields[def.zone].name or ("la zona " .. def.zone))
	end
	if (data.coins or 0) < def.price then
		return false, string.format("Te faltan %s monedas", NumberFormat(def.price - data.coins))
	end
	data.coins -= def.price
	data.brainbots.owned[id] = { level = 0 }
	GameService.sync(player)
	return true, string.format("¡%s es tuyo! Pulsa PILOTAR para subirte", def.name)
end

function actions.upgrade(player: Player, data, id)
	local def = type(id) == "string" and Brainbots.byId[id]
	local row = def and data.brainbots.owned[id]
	if not row then
		return false, "Primero tienes que tenerlo"
	end
	local cost = PveFormulas.upgradeCost(def, row.level + 1)
	if not cost then
		return false, "Ya está al máximo"
	end
	local pve = data.pve
	if data.coins < cost.coins then
		return false, string.format("Te faltan %s monedas", NumberFormat(cost.coins - data.coins))
	end
	if pve.scrap < cost.scrap then
		return false, string.format("Te falta chatarra salvaje (%d/%d): sale de los bichos del Bosque", pve.scrap, cost.scrap)
	end
	if pve.cores < cost.cores then
		return false, "Te falta un núcleo de criatura: sale de élites ★ y jefes"
	end
	local needMinerals = almacen() ~= nil and cost.minerals > 0
	if needMinerals then
		local have = storedMinerals(player, data, cost.mineralZone) or 0
		if have < cost.minerals then
			return false, string.format("Te faltan minerales de %s en el almacén (%d/%d)",
				Fields[cost.mineralZone] and Fields[cost.mineralZone].name or "su zona", have, cost.minerals)
		end
		if not takeMinerals(player, data, cost.mineralZone, cost.minerals) then
			return false, "El almacén no ha podido darte los minerales. Prueba otra vez"
		end
	end
	data.coins -= cost.coins
	pve.scrap -= cost.scrap
	pve.cores -= cost.cores
	row.level += 1
	GameService.sync(player)
	return true, string.format("¡%s sube a nivel %d! (potencia x%.2f)", def.name, row.level, PveFormulas.botPower(def, row.level))
end

function actions.pilot(player: Player, data, id)
	local s = stateOf(player)
	local now = os.clock()
	if now - s.lastPilot < Brainbots.PILOT_COOLDOWN then
		return false, nil
	end
	if id == "" or id == nil then
		s.lastPilot = now
		data.brainbots.active = ""
		dismount(player)
		return true, "Te has bajado del Brainbot"
	end
	local def = type(id) == "string" and Brainbots.byId[id]
	if not def or not data.brainbots.owned[id] then
		return false, "Ese Brainbot no es tuyo"
	end
	local ok, why = canMount(player)
	if not ok then
		return false, why
	end
	s.lastPilot = now
	data.brainbots.active = id
	data.brainbots.mode = def.mode
	if not mount(player, data, def) then
		data.brainbots.active = ""
		return false, "No se ha podido subir"
	end
	return true, string.format("¡A pilotar %s! R = especial, T = modo", def.name)
end

function actions.mode(player: Player, data, name)
	if type(name) ~= "string" or not Brainbots.MODES[name] then
		return false, nil
	end
	local active = data.brainbots.active
	local def = active ~= "" and Brainbots.byId[active]
	if not def then
		return false, "Súbete a un Brainbot para cambiar de modo"
	end
	local s = stateOf(player)
	local now = os.clock()
	local gap = Brainbots.MODE_COOLDOWN * (def.allModes and 0.5 or 1)
	if now - s.lastMode < gap then
		return false, nil
	end
	s.lastMode = now
	data.brainbots.mode = name
	applySpeed(player, data)
	return true, string.format("Modo %s: %s", Brainbots.MODES[name].name, Brainbots.MODES[name].hint)
end

local function onRequest(player: Player, action, arg)
	if type(action) ~= "string" or not actions[action] then
		return false, nil, nil
	end
	local s = stateOf(player)
	local now = os.clock()
	if action ~= "state" and now - s.lastRequest < REQUEST_GAP then
		return false, nil, nil
	end
	s.lastRequest = now
	local data = DataService.get(player)
	if not data then
		return false, "Cargando tu partida...", nil
	end
	PveFormulas.ensure(data)
	local ok, result, message = pcall(actions[action], player, data, arg)
	if not ok then
		warn("[BrainbotService]", action, result)
		return false, nil, BrainbotService.snapshot(player)
	end
	if message then
		notify(player, message)
	end
	return result == true, message, BrainbotService.snapshot(player)
end

------------------------------------------------------------------ ARRANQUE
local function onCharacter(player: Player, character: Model)
	local s = stateOf(player)
	s.mounted = nil -- el modelo anterior se fue con el personaje viejo
	player:SetAttribute("Brainbot", nil)
	player:SetAttribute("BrainbotMode", nil)
	task.delay(1, function()
		if player.Parent and player.Character == character then
			local data = DataService.get(player)
			if data then
				PveFormulas.ensure(data)
				local def = data.brainbots.active ~= "" and Brainbots.byId[data.brainbots.active]
				if def and canMount(player) then
					mount(player, data, def)
				end
			end
		end
	end)
end

local TALLER_TAG = "BrainbotTaller"

local function bindTaller(part: Instance)
	if not part:IsA("BasePart") and not part:IsA("Model") then
		return
	end
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Taller de Brainbots"
		prompt.ObjectText = "Taller"
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Parent = part
	end
	prompt.Triggered:Connect(function(player)
		if remote then
			remote.fx:FireClient(player, "open", BrainbotService.snapshot(player))
		end
	end)
end

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		onCharacter(player, character)
	end)
	if player.Character then
		onCharacter(player, player.Character)
	end
end

-- deps = { GameService, CombatService, DataService } (las pruebas pasan dobles).
function BrainbotService.start(gameService, combatService, dataService)
	GameService = gameService
	CombatService = combatService
	DataService = dataService
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	local fn = Instance.new("RemoteFunction")
	fn.Name = "Brainbot"
	fn.Parent = folder
	local fx = Instance.new("RemoteEvent")
	fx.Name = "BrainbotFx"
	fx.Parent = folder
	remote = { fn = fn, fx = fx }
	BrainbotService.remote = remote
	fn.OnServerInvoke = onRequest
	for _, part in CollectionService:GetTagged(TALLER_TAG) do
		bindTaller(part)
	end
	CollectionService:GetInstanceAddedSignal(TALLER_TAG):Connect(bindTaller)

	-- Potencia del Brainbot y bonus de los trofeos en cada golpe (y daño recibido según el modo).
	if CombatService and CombatService.setModifier then
		CombatService.setModifier(function(player: Player, model: Model?)
			local data = DataService.get(player)
			if not data or type(data.brainbots) ~= "table" or type(data.pve) ~= "table" then
				return nil
			end
			-- Sin el modelo puesto (aún subiendo, o muerto) solo cuenta el trofeo.
			local species = model and model:GetAttribute("PveSpecies")
			return PveFormulas.combatModifiers(data, species, stateOf(player).mounted ~= nil)
		end)
	end

	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		dismount(player)
		states[player] = nil
	end)
end

BrainbotService.push = push
BrainbotService.dismount = dismount
BrainbotService._actions = actions -- para las pruebas
return BrainbotService
