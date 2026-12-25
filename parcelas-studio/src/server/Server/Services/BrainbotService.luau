-- Los nueve ayudantes especiales conservan la propiedad y los niveles de
-- brainbots. Al elegir uno, MinerService lo pone a producir en la mejor mina.
-- El taller solo acepta consultar, comprar, mejorar y asignar. El personaje
-- nunca cambia de aspecto, herramienta, velocidad ni habilidad.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Brainbots = require(Shared.Config.Brainbots)
local Fields = require(Shared.Config.Fields)
local PveFormulas = require(Shared.PveFormulas)
local RobotWork = require(Shared.RobotWork)
local NumberFormat = require(Shared.NumberFormat)
local Compra = require(Shared.Compra)

local BrainbotService = {}

local GameService, CombatService, DataService
local remote
local states = {}

local REQUEST_GAP = 0.12

local function stateOf(player: Player)
	local s = states[player]
	if not s then
		s = { lastRequest = -math.huge, lastChange = -math.huge }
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
			gain = RobotWork.extraPerMinute(data,def.id),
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
		mine = Fields[math.clamp(tonumber(data.zones) or 1,1,#Fields)].name,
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

local function changed(player)
	if GameService.MinersChangedFire then GameService.MinersChangedFire(player) end
end

local actions = {}

function actions.state(_player: Player, _data, _arg)
	return true, nil
end

-- Un toque, un cobro, como en el taller de taladros: la petición lleva lo que enseñaba el botón.
--   buy      visto = { precio }            upgrade      visto = { precio, nivel }   (el que tienes, no el siguiente)
-- Si falta algo o ya está hecho (el segundo toque), ni cobra ni riñe: la respuesta lleva el estado de ahora.
function actions.buy(player: Player, data, id, visto)
	local def = type(id) == "string" and Brainbots.byId[id]
	if not def then
		return false, "Ese Brainbot no existe"
	end
	if type(visto) ~= "table" or data.brainbots.owned[id] then
		return false, nil
	end
	if (data.zones or 1) < def.zone then
		return false, string.format("Abre %s para comprarlo", Fields[def.zone] and Fields[def.zone].name or ("la zona " .. def.zone))
	end
	local wrong = Compra.revisar(visto, def.price, data.coins or 0)
	if wrong then
		return false, wrong
	end
	data.coins -= def.price
	data.brainbots.owned[id] = { level = 0 }
	local first=data.brainbots.active==""
	if first then data.brainbots.active=id end
	GameService.sync(player)
	if first then changed(player) end
	return true, if first then "¡"..def.name.." ya está extrayendo mineral!" else def.name.." está en el taller. Pulsa Trabajar para hacer el relevo."
end

function actions.upgrade(player: Player, data, id, visto)
	local def = type(id) == "string" and Brainbots.byId[id]
	local row = def and data.brainbots.owned[id]
	if not row then
		return false, "Primero tienes que tenerlo"
	end
	if type(visto) ~= "table" or visto.nivel ~= row.level then
		return false, nil
	end
	local cost = PveFormulas.upgradeCost(def, row.level + 1)
	if not cost then
		return false, "Ya está al máximo"
	end
	local pve = data.pve
	local wrong = Compra.revisar(visto, cost.coins, data.coins)
	if wrong then
		return false, wrong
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
	if data.brainbots.active==id then changed(player) end
	return true, string.format("¡%s sube a nivel %d! (potencia x%.2f)", def.name, row.level, PveFormulas.botPower(def, row.level))
end

function actions.work(player: Player, data, id)
	local bb=data.brainbots
	if type(id)~="string" or (id~="" and (not Brainbots.byId[id] or not bb.owned[id])) then
		return false,"Elige un ayudante que ya tengas"
	end
	if id==bb.active then return true,nil end
	local now=os.clock()
	local s=stateOf(player)
	if now-s.lastChange<.85 then return false,"Espera un instante al relevo" end
	s.lastChange=now
	bb.active=id
	changed(player)
	GameService.sync(player)
	if id=="" then return true,"Tu ayudante descansa en el taller" end
	return true,Brainbots.byId[id].name.." trabaja en "..Fields[math.clamp(tonumber(data.zones) or 1,1,#Fields)].name
end

local function onRequest(player: Player, action, arg, visto)
	if type(action) ~= "string" or not actions[action] then
		return false, nil, nil
	end
	local s = stateOf(player)
	local now = os.clock()
	if action ~= "state" and now - s.lastRequest < REQUEST_GAP then
		return false, nil, nil
	end
	if action~="state" then s.lastRequest=now end
	local data = DataService.get(player)
	if not data then
		return false, "Cargando tu partida...", nil
	end
	PveFormulas.ensure(data)
	local ok, result, message = pcall(actions[action], player, data, arg, visto)
	if not ok then
		warn("[BrainbotService]", action, result)
		return false, nil, BrainbotService.snapshot(player)
	end
	if message then
		notify(player, message)
	end
	return result == true, message, BrainbotService.snapshot(player)
end

local TALLER_TAG="BrainbotTaller"
local function bindTaller(part: Instance)
	if not part:IsA("BasePart") and not part:IsA("Model") then
		return
	end
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = "Ver ayudantes"
		prompt.ObjectText = "Taller"
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Parent = part
	end
	prompt.ActionText="Ver ayudantes"
	prompt.ObjectText="Taller especial"
	prompt.Triggered:Connect(function(player)
		if remote then
			remote.fx:FireClient(player, "open", BrainbotService.snapshot(player))
		end
	end)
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

	-- El daño personal solo recibe los bonus de los trofeos ganados.
	if CombatService and CombatService.setModifier then
		CombatService.setModifier(function(player: Player, model: Model?)
			local data = DataService.get(player)
			if not data or type(data.brainbots) ~= "table" or type(data.pve) ~= "table" then
				return nil
			end
			local species = model and model:GetAttribute("PveSpecies")
			return PveFormulas.combatModifiers(data, species, false)
		end)
	end

	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
	end)
end

BrainbotService.push = push
BrainbotService._actions = actions -- para las pruebas
return BrainbotService
