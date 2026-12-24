-- Máquinas de geodas (gacha de robotillos). Reglas en Config/Gacha.
--   * Tirar con monedas o con vales; una por operación. Nada de esto se vende con Robux.
--   * Suerte: sube épicos, legendarios, míticos y mutaciones. Se enseña en números.
--   * Garantías: épico cada 50 sin épico, legendario a las 400 sin legendario.
--   * Mutaciones: Dorado 1/50 (x2) y Arcoíris 1/500 (x5).
--   * Legendarios, míticos y arcoíris se anuncian a todo el servidor.
--   * Gratis: geoda diaria y un vale cada 15 minutos jugados.
--
-- Compra segura: el cliente manda un número de operación (op) y el precio que ha visto. El servidor
-- sortea primero sobre una copia, y luego cobra, apunta la operación y entrega, todo sin ceder el
-- turno. Si la misma op llega otra vez (respuesta perdida, doble toque), devuelve lo ya entregado
-- y no cobra. data.gacha.last la guarda, así que también vale tras reconectar.
--
-- Remotes: RemoteFunction "Gacha" (acciones Info, Roll, Seen, Daily), RemoteEvent "GachaResult"
-- (lista de robots; sale cuando el cliente los enseña, para que el sonido no se adelante) y
-- "GachaAnnounce" (nombre, robot) para todo el servidor.
--
-- GachaService.roll(data, capsuleId, luck, rng) es la tirada pura: la usan las pruebas. Las
-- probabilidades son las de Gacha.outcomes, las mismas que enseña la máquina.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Gacha = require(Shared.Config.Gacha)
local Miners = require(Shared.Config.Miners)
local Formulas = require(Shared.Formulas)

local DataService = require(script.Parent.DataService)
local MissionService = require(script.Parent.MissionService)

local PveFormulas = require(Shared.PveFormulas)
local LuckyBlock = require(Shared.Config.LuckyBlock)
local GachaService = {}
local GameService
local remotes = {}
local rng = Random.new()
local busy = {}

------------------------------------------------------------------ TIRADA
-- Una tirada: devuelve el id del robot (con mutación si toca), su rareza, el % que tenía y la
-- garantía que actuaba. Actualiza los contadores de garantía de data.gacha.
function GachaService.roll(data, capsuleId, luck, random)
	random = random or rng
	local state = data.gacha
	local list, forced = Gacha.outcomes(capsuleId, luck, state.sinceE, state.sinceL)
	local item = Gacha.pick(list, random:NextNumber(0, 100))
	local order = Miners.RARITY[item.rarity].order
	state.sinceE = if order >= Miners.RARITY.E.order then 0 else state.sinceE + 1
	state.sinceL = if order >= Miners.RARITY.L.order then 0 else state.sinceL + 1
	state.rolls += 1
	return item.id, item.rarity, item.chance, forced
end

-- El peor de los que trabajan (sin contar los que te acompañan) si el robot id, que está guardado,
-- saca más que él; nil si no compensa. Lo usa «Poner a trabajar» (MinerService, acción "Relevo").
function GachaService.swapFor(data, id)
	if (data.stored[id] or 0) <= 0 then
		return nil
	end
	local function rate(minerId)
		return Formulas.minerPower(data, minerId) / Formulas.minerDef(minerId).interval
	end
	local worst, least = nil, rate(id) - 1e-9
	for other, count in data.miners do
		if Miners.byId[other] and other ~= id and count > math.min(data.followers[other] or 0, count) and rate(other) < least then
			worst, least = other, rate(other)
		end
	end
	return worst
end

local function announce(player, robotId)
	local def = Miners.byId[robotId]
	if def.mutation == "A" or Miners.RARITY[def.rarity].order >= Miners.RARITY.L.order then
		remotes.GachaAnnounce:FireAllClients(player.DisplayName, robotId)
	end
end

------------------------------------------------------------------ ESTADO PARA LA MÁQUINA
local function info(player, data)
	PveFormulas.ensure(data)
	local now = os.time()
	local luck, parts = Formulas.gachaLuck(data)
	local prices, unlocked, geodes = {}, {}, {}
	for _, capsule in Gacha.CAPSULES do
		geodes[capsule.id] = Gacha.geode(data, capsule.id)
		prices[capsule.id] = Formulas.capsulePrice(data, capsule.id)
		unlocked[capsule.id] = Formulas.capsuleUnlocked(data, capsule.id)
	end
	return {
		odds = Gacha.finalOdds(luck, data.gacha.sinceE, data.gacha.sinceL), -- % exactos de tu PRÓXIMA tirada
		usualOdds = Gacha.odds(luck), -- los de una tirada sin garantía
		baseOdds = Gacha.ODDS,
		luck = luck,
		luckParts = parts,
		mutations = Gacha.mutationOdds(luck),
		sinceE = data.gacha.sinceE,
		sinceL = data.gacha.sinceL,
		-- Lo último que abrió, si no llegó a verlo (se fue o se cortó a mitad): ya está entregado.
		pending = if type(data.gacha.last) == "table" and not data.gacha.last.seen then data.gacha.last else nil,
		pity = { E = Gacha.PITY.E - data.gacha.sinceE, L = Gacha.PITY.L - data.gacha.sinceL },
		serial = data.gacha.rolls, prices = prices, geodes = geodes,
		unlocked = unlocked,
		tickets = data.tickets,
		coins = data.coins,
		dailyIn = math.max(0, data.daily + Gacha.DAILY_HOURS * 3600 - now),
		dex = Formulas.dexCount(data),
		dexOwned = data.dex,
	}
end

------------------------------------------------------------------ ACCIONES
local actions = {}

function actions.Info(player, data)
	return true, info(player, data)
end

-- Entrega un robot pase lo que pase: si algo de alrededor falla y no quedó en ningún sitio, va al
-- almacén. Devuelve dónde está: "miners" o "stored".
local function deliver(player, data, robotId)
	local working, kept = data.miners[robotId] or 0, data.stored[robotId] or 0
	local ok, err = pcall(MissionService.grantRobot, player, data, robotId, "gacha", true)
	if not ok then
		warn("[GachaService] entrega:", robotId, err)
	end
	if (data.miners[robotId] or 0) > working then
		return "miners"
	end
	if (data.stored[robotId] or 0) <= kept then
		data.stored[robotId] = kept + 1
		data.dex[robotId] = data.dex[robotId] or true
	end
	return "stored"
end

-- arg = { capsule = id, count = 1 | 10, tickets = true para pagar con vales,
--         op = número de operación (texto), price = total que ha visto el jugador }
function GachaService.geodeRoll(data, draft, capsuleId, luck, random)
	random = random or rng
	local odds = Gacha.geode(data, capsuleId)
	local n = random:NextNumber(0, 100)
	local state = draft.gacha
	if n < odds.speed + odds.ores + odds.combat then
		state.sinceE += 1
		state.sinceL += 1
		state.rolls += 1
		if n < odds.speed + odds.ores then
			local key = n < odds.speed and "speed" or "ores"
			return { kind = "boost", id = key, chance = odds[key] }
		end
		local pool = odds.pool
		return { kind = "combat", id = pool[random:NextInteger(1, #pool)], chance = odds.combat / #pool }
	end
	local id, rarity, chance, forced = GachaService.roll(draft, capsuleId, luck, random)
	assert(Miners.byId[id], "robot desconocido")
	return { kind = "miner", id = id, rarity = rarity, chance = chance * odds.miner / 100, forced = forced }
end

function GachaService.applyPrize(data, result)
	if result.kind == "combat" then
		PveFormulas.ensure(data)
		local bb=data.brainbots
		result.new=not bb.owned[result.id]
		bb.owned[result.id] = bb.owned[result.id] or { level = 0 }
		if bb.active=="" then bb.active=result.id end
		result.working=bb.active==result.id
		result.where = "brainbots"
	elseif result.kind == "boost" then
		data.boosts = data.boosts or {}
		local left = math.max(0, tonumber(data.boosts[result.id]) or 0)
		if left + 60 <= LuckyBlock.MAX_BOOST then
			data.boosts[result.id] = left + 60
			result.seconds = 60
		else
			data.tuercas = (data.tuercas or 0) + 5
			result.nuts = 5
		end
	end
end

function actions.Roll(player, data, arg)
	if type(arg) ~= "table" then
		return false, "Tirada no válida"
	end
	local capsuleId, count = arg.capsule, arg.count
	if not Gacha.CAPSULES[capsuleId] or not table.find(Gacha.MULTI, count) then
		return false, "Tirada no válida"
	end
	local op = arg.op
	if (type(op) ~= "string" or #op < 1 or #op > 48) then
		return false, "Tirada no válida"
	end
	local last = data.gacha.last
	if op and type(last) == "table" and last.op == op then
		return true, info(player, data), last -- la misma operación: lo ya entregado, sin cobrar
	end
	if arg.serial ~= data.gacha.rolls then return false, "Actualiza la geoda" end
	if last and not last.seen then return false, "Mira tu premio pendiente" end
	if not Formulas.capsuleUnlocked(data, capsuleId) then
		return false, "Aún no has llegado a esta región"
	end
	local price = Formulas.capsulePrice(data, capsuleId) * count
	if arg.tickets then
		if data.tickets < count then
			return false, "No tienes vales suficientes"
		end
	else
		if arg.price ~= price then
			return false, "El precio ha cambiado: míralo y vuelve a pulsar"
		end
		if data.coins < price then
			return false, "No tienes monedas suficientes"
		end
	end
	-- 1) Sortear en una copia: si algo falla aquí, no se ha tocado nada. La suerte es la de antes de
	-- pagar en las diez; las garantías avanzan tirada a tirada.
	local luck = Formulas.gachaLuck(data)
	local odds = Gacha.geode(data, capsuleId)
	if arg.pool ~= table.concat(odds.pool, ",") or arg.luck ~= luck then
		return false, "Han cambiado tus probabilidades"
	end
	local before = data.gacha
	local draft = { gacha = { sinceE = before.sinceE, sinceL = before.sinceL, rolls = before.rolls } }
	local results = { GachaService.geodeRoll(data, draft, capsuleId, luck) }
	-- 2) Cobrar y apuntar la operación. Desde aquí hasta el final de las entregas no se cede el turno.
	if arg.tickets then
		data.tickets -= count
	else
		data.coins -= price
	end
	before.sinceE, before.sinceL, before.rolls = draft.gacha.sinceE, draft.gacha.sinceL, draft.gacha.rolls
	last = { op = op, capsule = capsuleId, results = results, seen = false }
	before.last = last
	-- 3) Entregar.
	for _, result in results do
		if result.kind == "miner" then
			result.new = not data.dex[result.id]
			result.where = deliver(player, data, result.id)
		else
			GachaService.applyPrize(data, result)
		end
	end
	-- 4) Lo de alrededor ya no puede deshacer la compra.
	for _, result in results do
		result.swap = result.where == "stored" and GachaService.swapFor(data, result.id) or nil
	end
	local ok, err = pcall(function()
		for _, result in results do
			if result.kind == "miner" then announce(player, result.id) end
		end
		MissionService.addXp(player, data, Gacha.XP_PER_ROLL * count)
		MissionService.event(player, data, "roll", { amount = count })
		GameService.MinersChangedFire(player)
	end)
	if not ok then
		warn("[GachaService] tras entregar:", err)
	end
	return true, info(player, data), last
end

-- El cliente ya enseña lo que salió en la operación op.
function actions.Seen(player, data, op)
	local last = data.gacha.last
	if type(last) ~= "table" or last.seen or last.op ~= op then
		return false
	end
	last.seen = true
	remotes.GachaResult:FireClient(player, last.capsule, last.results)
	return true
end

function actions.Daily(player, data)
	local now = os.time()
	if now < data.daily + Gacha.DAILY_HOURS * 3600 then
		return false, "Tu geoda diaria aún no está lista"
	end
	data.daily = now
	data.tickets += 1
	GameService.notify(player, "¡Vale de geoda diario conseguido!")
	return true, info(player, data)
end

local function onRequest(player, action, arg)
	local data = DataService.get(player)
	local handler = actions[action]
	if not data or not handler or busy[player] then
		return false
	end
	busy[player] = true
	local ok, success, result, extra = pcall(handler, player, data, arg)
	busy[player] = nil
	if not ok then
		warn("[GachaService]", success)
		return false
	end
	if success and action ~= "Info" and action ~= "Seen" then
		GameService.sync(player)
		MissionService.sync(player)
	end
	return success, result, extra
end

------------------------------------------------------------------ ARRANQUE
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

	Players.PlayerRemoving:Connect(function(player)
		busy[player] = nil
	end)

	-- Un vale por cada 15 minutos jugados.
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
						GameService.notify(player, "¡Vale de geoda por jugar! Úsalo en cualquier puesto")
						MissionService.sync(player)
					end
				end
			end
		end
	end)
end

return GachaService
