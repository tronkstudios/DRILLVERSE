-- Caja Fuerte: la gran reserva de minerales (números y textos en Config/CajaFuerte; reglas en
-- docs/regiones/PLAN.md §4 y §5).
--   * Los robots (los de la mina y los que te acompañan) guardan aquí lo que pican, con el mismo
--     valor que antes pagaban en monedas. Si está llena, no guardan más hasta vender.
--   * Se vende junto a una puerta de tu Caja o junto a cualquier vendedor (el servidor lo mira):
--     el vendedor de cada región tiene las pestañas Mochila y Caja Fuerte.
--   * Tutorial contextual (Config/CajaFuerte.TUTORIAL) que cierra siempre el servidor.
-- Remotos (en Remotes): CajaFuerte (RemoteFunction: "Estado", "Abrir", "Vender", "Mapa") y
-- CajaFuerteTuto (RemoteEvent: paso del tutorial que toca y sus frases).
-- Las puertas las pone el mapa con bindDoor(pieza, región). Mientras no haya ninguna, sirve el
-- mostrador de mejoras de tu parcela (MapService.plots[n].prompt). Nada depende del mapa físico.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local CajaFuerte = require(Shared.Config.CajaFuerte)
local LuckyBlock = require(Shared.Config.LuckyBlock)
local Enganche = require(Shared.Config.Enganche)
local Formulas = require(Shared.Formulas)
local NumberFormat = require(Shared.NumberFormat)

local DataService = require(script.Parent.DataService)
local PlotService = require(script.Parent.PlotService)

local CajaFuerteService = {}
local GameService -- se enlaza en start
local remote, tutoRemote
local doors = {} -- [pieza] = región (puertas de la Caja en los campamentos)
local lastFull = setmetatable({}, { __mode = "k" })
local lastSell = setmetatable({}, { __mode = "k" })
local SELL_MIN_INTERVAL = 0.25
local MAP_WAIT = 10 -- s que espera el paso «abre el mapa» antes de darse por hecho

------------------------------------------------------------------ CAPACIDAD
-- Valor que cabe (sin multiplicador): CajaFuerte.MINUTES de lo que pican tus robots.
function CajaFuerteService.capacity(data)
	local ok, rate = pcall(Enganche.mineRate, data)
	local mult = Formulas.coinMultiplier(data)
	rate = if ok and type(rate) == "number" and mult > 0 then rate / mult else 0
	return CajaFuerte.capacity(rate, type(data.mine) == "table" and data.mine.Level or 0)
end

-- Lo que enseña el cliente.
function CajaFuerteService.summary(data)
	local v = CajaFuerte.state(data)
	local coins, units = CajaFuerte.total(data)
	local capacity = CajaFuerteService.capacity(data)
	local list = {}
	for id, entry in v.ores do
		if type(entry) == "table" and (entry.n or 0) > 0 then
			table.insert(list, { id = id, n = entry.n, coins = entry.coins })
		end
	end
	table.sort(list, function(a, b)
		return a.coins > b.coins
	end)
	return {
		coins = coins,
		units = units,
		capacity = capacity,
		full = coins >= capacity,
		pay = math.floor(coins * Formulas.coinMultiplier(data) * Formulas.sellBonus(data)),
		ores = list,
		tuto = v.tuto,
		sold = v.sold,
	}
end

------------------------------------------------------------------ TUTORIAL
-- Da por hechos los pasos hasta `doneUpTo`, cierra al momento los pasos «now» que vengan detrás
-- y enseña el siguiente con sus frases. Nunca retrocede.
local function advance(player, data, doneUpTo)
	local v = CajaFuerte.state(data)
	local steps = CajaFuerte.TUTORIAL
	v.tuto = math.clamp(math.max(v.tuto, doneUpTo), 0, #steps)
	local lines = {}
	while steps[v.tuto + 1] and steps[v.tuto + 1].done == "now" do
		for _, line in steps[v.tuto + 1].lines do
			table.insert(lines, line)
		end
		v.tuto += 1
	end
	local nextStep = steps[v.tuto + 1]
	if nextStep then
		for _, line in nextStep.lines do
			table.insert(lines, line)
		end
	elseif type(data.regions) == "table" and type(data.regions.tips) == "table" then
		data.regions.tips.vault = true
	end
	if tutoRemote and player then
		tutoRemote:FireClient(player, v.tuto + 1, nextStep, lines)
	end
	return v.tuto
end
CajaFuerteService.advance = advance

local function stepIs(data, done)
	local v = CajaFuerte.state(data)
	local step = CajaFuerte.TUTORIAL[v.tuto + 1]
	return step ~= nil and step.done == done, v.tuto + 1
end

------------------------------------------------------------------ GUARDAR (robots)
-- Guarda count minerales de def con valor value cada uno. Devuelve cuántos ha guardado.
function CajaFuerteService.deposit(player, data, def, value, count)
	if not CajaFuerte.ENABLED then
		GameService.addCoins(player, data, value * count)
		return count
	end
	if type(value) ~= "number" or value ~= value or value < 0 or value == math.huge or type(count) ~= "number" or count <= 0 then
		return 0
	end
	local v = CajaFuerte.state(data)
	count *= LuckyBlock.boost(data, "robots") -- premio «Robots a tope»
	if CajaFuerte.total(data) >= CajaFuerteService.capacity(data) then
		local now = os.clock()
		if player and now - (lastFull[player] or -math.huge) >= CajaFuerte.FULL_NOTICE then
			lastFull[player] = now
			GameService.notify(player, "¡Tu Caja Fuerte está llena! Ven a vender")
		end
		return 0
	end
	local id = def and def.id or "Mineral"
	local entry = v.ores[id]
	if type(entry) ~= "table" then
		entry = { n = 0, coins = 0 }
		v.ores[id] = entry
	end
	entry.n += count
	entry.coins = math.floor((entry.coins + value * count) * 100 + 0.5) / 100
	v.count += count
	if v.tuto == 0 then
		advance(player, data, 0) -- paso 1: «¡tu robot ha guardado minerales!»
	end
	return count
end

------------------------------------------------------------------ DÓNDE ESTÁ
-- El mapa pone aquí cada puerta de la Caja (una por campamento). Con ProximityPrompt, la abre.
function CajaFuerteService.bindDoor(part, region)
	if typeof(part) ~= "Instance" or not part:IsA("BasePart") or doors[part] then
		return false
	end
	doors[part] = region or 1
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	if prompt then
		prompt.Triggered:Connect(function(player)
			CajaFuerteService.open(player)
		end)
	end
	return true
end

local function rootOf(player)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid or humanoid.Health <= 0 then
		return nil
	end
	return root
end

-- Puerta más cercana (o el mostrador de tu parcela mientras el mapa no tenga puertas).
function CajaFuerteService.accessPart(player)
	local root = rootOf(player)
	local best, bestDistance = nil, math.huge
	for part in doors do
		if not part.Parent then
			doors[part] = nil
		elseif root then
			local distance = (part.Position - root.Position).Magnitude
			if distance < bestDistance then
				best, bestDistance = part, distance
			end
		else
			best = best or part
		end
	end
	if best then
		return best
	end
	local state = PlotService.get and PlotService.get(player)
	local prompt = state and state.plot and state.plot.prompt
	return prompt and prompt.Parent or nil
end

-- ¿Está junto a una puerta de su Caja?
function CajaFuerteService.atDoor(player)
	local part = CajaFuerteService.accessPart(player)
	local root = rootOf(player)
	if not part or not root then
		return false
	end
	local reach = CajaFuerte.REACH + math.max(part.Size.X, part.Size.Z) / 2
	return (root.Position - part.Position).Magnitude <= reach
end

-- ¿Puede vender la Caja aquí? Junto a una puerta o junto a cualquier vendedor.
function CajaFuerteService.near(player)
	if CajaFuerteService.atDoor(player) then
		return true
	end
	return GameService ~= nil and GameService.nearSellSpot ~= nil and GameService.nearSellSpot(player) == true
end

------------------------------------------------------------------ ABRIR Y VENDER
function CajaFuerteService.open(player)
	local data = DataService.get(player)
	if not data then
		return nil
	end
	if stepIs(data, "arrive") then
		advance(player, data, 2) -- ha llegado: la puerta se abre sola (paso 3)
	end
	local info = CajaFuerteService.summary(data)
	info.near = CajaFuerteService.near(player)
	local open = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("OpenShop")
	if open then
		open:FireClient(player, "Caja", info)
	end
	return info
end

-- Vende todo lo de la Caja. Devuelve ok y lo cobrado, o false y el texto del motivo.
function CajaFuerteService.sell(player)
	local data = DataService.get(player)
	if not data then
		return false, "Tus datos aún se están cargando"
	end
	local now = os.clock()
	if now - (lastSell[player] or -math.huge) < SELL_MIN_INTERVAL then
		return false, nil
	end
	local v = CajaFuerte.state(data)
	local coins, units = CajaFuerte.total(data)
	if units <= 0 then
		return false, "Tu Caja Fuerte está vacía: tus robots la llenarán"
	end
	if not CajaFuerteService.near(player) then
		return false, "Ve a tu Caja Fuerte o a un vendedor para vender"
	end
	lastSell[player] = now
	-- Copia y vacía primero, paga después, sin ceder el turno (como SellLogic): otra petición
	-- encuentra la Caja vacía y no cobra dos veces. Si el pago falla, vuelve todo.
	local ores, count = v.ores, v.count
	v.ores, v.count = {}, 0
	local ok, paid = pcall(GameService.addCoins, player, data, coins * Formulas.sellBonus(data))
	if not ok then
		for id, entry in v.ores do -- lo que hayan guardado entre medias se suma
			local old = ores[id]
			if old then
				old.n += entry.n
				old.coins += entry.coins
			else
				ores[id] = entry
			end
		end
		v.ores, v.count = ores, count + v.count
		warn("[Caja Fuerte] no se pudo pagar, todo vuelve a la Caja:", player.UserId, paid)
		return false, "No se pudo vender; tu Caja Fuerte sigue intacta"
	end
	v.sold += paid
	lastFull[player] = nil
	pcall(function()
		require(script.Parent.MissionService).event(player, data, "sell", { amount = paid })
	end)
	local sold = ReplicatedStorage:FindFirstChild("Remotes") and ReplicatedStorage.Remotes:FindFirstChild("Sold")
	if sold then
		sold:FireClient(player, paid)
	end
	GameService.notify(player, "¡Caja Fuerte vendida! +" .. NumberFormat(paid) .. " monedas")
	if stepIs(data, "sell") then
		advance(player, data, 4)
		task.delay(MAP_WAIT, function()
			local current = DataService.get(player)
			if current == data and stepIs(data, "map") then
				advance(player, data, 5)
			end
		end)
	end
	return true, paid
end

local actions = {}
function actions.Estado(player, data)
	local info = CajaFuerteService.summary(data)
	info.near = CajaFuerteService.near(player)
	return true, info
end
function actions.Abrir(player)
	return true, CajaFuerteService.open(player)
end
function actions.Vender(player)
	local ok, result = CajaFuerteService.sell(player)
	local data = DataService.get(player)
	local info = data and CajaFuerteService.summary(data)
	if info then
		info.near = CajaFuerteService.near(player)
	end
	if not ok and type(result) == "string" then
		GameService.notify(player, result)
	end
	return ok, info
end
-- El cliente avisa de que ha abierto el mapa (paso 5): solo adelanta un consejo, no da nada.
function actions.Mapa(player, data)
	if stepIs(data, "map") then
		advance(player, data, 5)
	end
	return true
end

local function onRequest(player, action)
	local data = DataService.get(player)
	local handler = type(action) == "string" and actions[action]
	if not data or not handler then
		return false
	end
	local ok, info = handler(player, data)
	GameService.sync(player)
	return ok, info
end
CajaFuerteService.request = onRequest

-- Quien entra a medias del tutorial lo retoma (el cliente pinta el paso que toca).
function CajaFuerteService.resume(player)
	local data = DataService.get(player)
	local v = data and CajaFuerte.state(data)
	if v and tutoRemote and v.tuto >= 1 and v.tuto < #CajaFuerte.TUTORIAL then
		local step = CajaFuerte.TUTORIAL[v.tuto + 1]
		tutoRemote:FireClient(player, v.tuto + 1, step, step.lines)
	end
end

-- Paso «llega a la Caja»: se mira una vez por segundo.
local elapsed = 0
local function step(dt)
	elapsed += dt
	if elapsed < 1 then
		return
	end
	elapsed = 0
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data and stepIs(data, "arrive") and CajaFuerteService.atDoor(player) then
			CajaFuerteService.open(player)
		end
	end
end

function CajaFuerteService.start(gameService)
	GameService = gameService
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	remote = Instance.new("RemoteFunction")
	remote.Name = "CajaFuerte"
	remote.OnServerInvoke = onRequest
	remote.Parent = folder
	tutoRemote = Instance.new("RemoteEvent")
	tutoRemote.Name = "CajaFuerteTuto"
	tutoRemote.Parent = folder
	RunService.Heartbeat:Connect(step)
	Players.PlayerRemoving:Connect(function(player)
		lastFull[player], lastSell[player] = nil, nil
	end)
end

return CajaFuerteService
