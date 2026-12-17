-- Máquinas de cápsulas (gacha de robotillos). Reglas en Config/Gacha.
--   * Tirar con monedas o con vales; x1, x3 (pase) o x10.
--   * Suerte: sube épicos, legendarios, míticos y mutaciones. Se enseña en números.
--   * Garantías: épico cada 50 sin épico, legendario a las 400 sin legendario.
--   * Mutaciones: Dorado 1/50 (x2) y Arcoíris 1/500 (x5).
--   * Legendarios, míticos y arcoíris se anuncian a todo el servidor.
--   * Gratis: cápsula diaria y un vale cada 30 minutos jugados.
--   * Países con restricción de objetos aleatorios de pago: `restricted` = true y el
--     cliente esconde las compras de vales y pociones (MonetizationService tampoco las entrega).
--
-- Remotes: RemoteFunction "Gacha" (acciones Info, Roll, Daily), RemoteEvent "GachaResult"
-- (lista de robots que han salido) y "GachaAnnounce" (nombre, robot) para todo el servidor.
--
-- GachaService.roll(data, capsuleId, luck, rng) es la tirada pura: la usan las pruebas.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gacha = require(Shared.Config.Gacha)
local Miners = require(Shared.Config.Miners)
local Formulas = require(Shared.Formulas)

local DataService = require(script.Parent.DataService)
local MissionService = require(script.Parent.MissionService)

local GachaService = {}
local GameService
local remotes = {}
local rng = Random.new()
local restricted = {} -- [player] = true si no puede comprar objetos aleatorios
local busy = {}

------------------------------------------------------------------ TIRADA
local function pickRarity(odds, random)
	local roll = random:NextNumber(0, 100)
	for _, key in Gacha.ORDER do
		roll -= odds[key]
		if roll <= 0 then
			return key
		end
	end
	return "C"
end

-- Una tirada: devuelve el id del robot (con mutación si toca) y su rareza.
-- Actualiza los contadores de garantía de data.gacha.
function GachaService.roll(data, capsuleId, luck, random)
	random = random or rng
	local state = data.gacha
	local rarity = pickRarity(Gacha.odds(luck), random)
	local order = Miners.RARITY[rarity].order
	state.sinceE += 1
	state.sinceL += 1
	state.rolls += 1
	if state.sinceL >= Gacha.PITY.L and order < Miners.RARITY.L.order then
		rarity = "L"
	elseif state.sinceE >= Gacha.PITY.E and order < Miners.RARITY.E.order then
		rarity = "E"
	end
	order = Miners.RARITY[rarity].order
	if order >= Miners.RARITY.E.order then
		state.sinceE = 0
	end
	if order >= Miners.RARITY.L.order then
		state.sinceL = 0
	end
	local pool = Miners.capsulePool[capsuleId][rarity]
	local id = pool[random:NextInteger(1, #pool)]
	-- Mutación: primero la más rara.
	local chance = random:NextNumber()
	if chance < Miners.MUTATIONS.A.chance * luck then
		id = Miners.withMutation(id, "A")
	elseif chance < (Miners.MUTATIONS.A.chance + Miners.MUTATIONS.G.chance) * luck then
		id = Miners.withMutation(id, "G")
	end
	return id, rarity
end

local function announce(player, robotId)
	local def = Miners.byId[robotId]
	if def.mutation == "A" or Miners.RARITY[def.rarity].order >= Miners.RARITY.L.order then
		remotes.GachaAnnounce:FireAllClients(player.DisplayName, robotId)
	end
end

------------------------------------------------------------------ ESTADO PARA LA MÁQUINA
local function info(player, data)
	local now = os.time()
	local luck, parts = Formulas.gachaLuck(data, now)
	local prices, unlocked = {}, {}
	for _, capsule in Gacha.CAPSULES do
		prices[capsule.id] = Formulas.capsulePrice(data, capsule.id)
		unlocked[capsule.id] = Formulas.capsuleUnlocked(data, capsule.id)
	end
	return {
		odds = Gacha.odds(luck), -- % exactos con tu suerte de ahora mismo
		baseOdds = Gacha.ODDS,
		luck = luck,
		luckParts = parts,
		mutations = {
			G = math.min(Miners.MUTATIONS.G.chance * luck, 1) * 100,
			A = math.min(Miners.MUTATIONS.A.chance * luck, 1) * 100,
		},
		pity = { E = Gacha.PITY.E - data.gacha.sinceE, L = Gacha.PITY.L - data.gacha.sinceL },
		prices = prices,
		unlocked = unlocked,
		tickets = data.tickets,
		coins = data.coins,
		dailyIn = math.max(0, data.daily + Gacha.DAILY_HOURS * 3600 - now),
		passes = data.passes,
		restricted = restricted[player] == true,
		dex = Formulas.dexCount(data),
		dexOwned = data.dex,
	}
end

------------------------------------------------------------------ ACCIONES
local actions = {}

function actions.Info(player, data)
	return true, info(player, data)
end

-- arg = { capsule = id, count = 1 | 3 | 10, tickets = true para pagar con vales }
function actions.Roll(player, data, arg)
	if type(arg) ~= "table" then
		return false, "Tirada no válida"
	end
	local capsuleId, count = arg.capsule, arg.count
	if not Gacha.CAPSULES[capsuleId] or not table.find(Gacha.MULTI, count) then
		return false, "Tirada no válida"
	end
	if not Formulas.capsuleUnlocked(data, capsuleId) then
		return false, "Aún no has llegado a esta región"
	end
	if count == 3 and not data.passes.TripleOpen then
		return false, "Necesitas el pase Abrir x3"
	end
	if arg.tickets then
		if data.tickets < count then
			return false, "No tienes vales suficientes"
		end
		data.tickets -= count
	else
		local price = Formulas.capsulePrice(data, capsuleId) * count
		if data.coins < price then
			return false, "No tienes monedas suficientes"
		end
		data.coins -= price
	end
	local luck = Formulas.gachaLuck(data, os.time())
	local results = {}
	for _ = 1, count do
		local robotId, rarity = GachaService.roll(data, capsuleId, luck)
		local isNew = not data.dex[robotId]
		MissionService.grantRobot(player, data, robotId, "gacha", true)
		table.insert(results, { id = robotId, rarity = rarity, new = isNew })
		announce(player, robotId)
	end
	MissionService.addXp(player, data, Gacha.XP_PER_ROLL * count)
	MissionService.event(player, data, "roll", { amount = count })
	remotes.GachaResult:FireClient(player, capsuleId, results)
	GameService.MinersChangedFire(player)
	return true, info(player, data)
end

function actions.Daily(player, data)
	local now = os.time()
	if now < data.daily + Gacha.DAILY_HOURS * 3600 then
		return false, "Tu cápsula diaria aún no está lista"
	end
	data.daily = now
	data.tickets += 1
	GameService.notify(player, "¡Vale de cápsula diario conseguido!")
	return true, info(player, data)
end

local function onRequest(player, action, arg)
	local data = DataService.get(player)
	local handler = actions[action]
	if not data or not handler or busy[player] then
		return false
	end
	busy[player] = true
	local ok, success, result = pcall(handler, player, data, arg)
	busy[player] = nil
	if not ok then
		warn("[GachaService]", success)
		return false
	end
	if success and action ~= "Info" then
		GameService.sync(player)
		MissionService.sync(player)
	end
	return success, result
end

------------------------------------------------------------------ COMPRAS (las entrega MonetizationService)
function GachaService.isRestricted(player)
	return restricted[player] == true
end

function GachaService.addTickets(player, data, amount)
	data.tickets += amount
	GameService.notify(player, string.format("+%d vales de cápsula", amount))
end

function GachaService.addLuck(player, data, minutes)
	local now = os.time()
	data.luckUntil = math.max(data.luckUntil, now) + minutes * 60
	GameService.notify(player, string.format("Poción de suerte: x%d en épicos, legendarios y míticos durante %d min", Gacha.LUCK.potion, math.ceil((data.luckUntil - now) / 60)))
end

------------------------------------------------------------------ ARRANQUE
local function checkPolicy(player)
	local ok, policy = pcall(function()
		return game:GetService("PolicyService"):GetPolicyInfoForPlayerAsync(player)
	end)
	-- Si no se puede saber, se trata como restringido: es lo seguro.
	restricted[player] = not ok or policy.ArePaidRandomItemsRestricted == true or nil
end

function GachaService.start(game_)
	GameService = game_
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	for _, name in { "GachaResult", "GachaAnnounce" } do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote
	end
	local fn = Instance.new("RemoteFunction")
	fn.Name = "Gacha"
	fn.OnServerInvoke = onRequest
	fn.Parent = folder

	Players.PlayerAdded:Connect(function(player)
		task.spawn(checkPolicy, player)
	end)
	for _, player in Players:GetPlayers() do
		task.spawn(checkPolicy, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		restricted[player] = nil
		busy[player] = nil
	end)

	-- Un vale por cada 30 minutos jugados.
	task.spawn(function()
		while true do
			task.wait(60)
			for _, player in Players:GetPlayers() do
				local data = DataService.get(player)
				if data then
					data.playSeconds += 60
					if data.playSeconds >= Gacha.PLAYTIME_MINUTES * 60 then
						data.playSeconds -= Gacha.PLAYTIME_MINUTES * 60
						data.tickets += 1
						GameService.notify(player, "¡Vale de cápsula por jugar! Úsalo en cualquier máquina")
						MissionService.sync(player)
					end
				end
			end
		end
	end)
end

return GachaService
