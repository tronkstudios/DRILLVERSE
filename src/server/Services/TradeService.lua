-- Comercio entre jugadores del mismo servidor: robots, monedas y tuercas.
-- Los taladros no se cambian: son tu progreso (el taladro n pide haber tenido el n-1).
--
-- Pasos: A invita a B -> B acepta -> los dos ponen su oferta -> los dos pulsan
-- «Listo» -> cuenta atrás de CONFIRM_SECONDS -> se cambia. Cualquier cambio en una
-- oferta quita el «Listo» de los dos, para que nadie cambie nada a última hora.
-- Antes de cambiar se vuelve a comprobar que cada uno tiene lo que ofrece.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Retention = require(Shared.Config.Retention)
local Miners = require(Shared.Config.Miners)

local DataService = require(script.Parent.DataService)
local MissionService = require(script.Parent.MissionService)

local TRADE = Retention.TRADE
local TradeService = {}
local GameService
local remotes = {}
local invites = {}  -- [invitado] = { from = jugador, at = os.clock() }
local sessions = {} -- [jugador] = sesión (la misma para los dos)

------------------------------------------------------------------ INVENTARIO
local function owned(data, robotId)
	return (data.miners[robotId] or 0) + (data.stored[robotId] or 0)
end

local function tradable(robotId)
	local def = Miners.byId[robotId]
	return def ~= nil and not TRADE.UNTRADABLE[def.rarity]
end

-- Lo que se puede ofrecer: { robots = { { id, count } }, coins, tuercas }
local function inventory(data)
	local robots = {}
	for _, def in Miners.list do
		local count = owned(data, def.id)
		if count > 0 and tradable(def.id) then
			table.insert(robots, { id = def.id, count = count })
		end
	end
	return { robots = robots, coins = data.coins, tuercas = data.tuercas }
end

local function emptyOffer()
	return { robots = {}, coins = 0, tuercas = 0 }
end

-- Limpia una oferta que llega del cliente. Devuelve nil si no es válida.
local function cleanOffer(data, offer)
	if type(offer) ~= "table" then
		return nil
	end
	local clean = emptyOffer()
	local types = 0
	if type(offer.robots) == "table" then
		for robotId, count in offer.robots do
			if type(robotId) ~= "string" or type(count) ~= "number" or count ~= count then
				return nil
			end
			count = math.floor(count)
			if count > 0 then
				if not tradable(robotId) or count > owned(data, robotId) then
					return nil
				end
				types += 1
				clean.robots[robotId] = count
			end
		end
	end
	if types > TRADE.MAX_ROBOT_TYPES then
		return nil
	end
	for _, key in { "coins", "tuercas" } do
		local value = offer[key]
		if value ~= nil then
			if type(value) ~= "number" or value ~= value or value < 0 then
				return nil
			end
			value = math.floor(value)
			if value > data[key] then
				return nil
			end
			clean[key] = value
		end
	end
	return clean
end

local function stillValid(data, offer)
	for robotId, count in offer.robots do
		if count > owned(data, robotId) then
			return false
		end
	end
	return offer.coins <= data.coins and offer.tuercas <= data.tuercas
end

local function takeRobots(data, robotId, count)
	local fromStore = math.min(data.stored[robotId] or 0, count)
	data.stored[robotId] = (data.stored[robotId] or 0) - fromStore
	if data.stored[robotId] <= 0 then
		data.stored[robotId] = nil
	end
	local rest = count - fromStore
	if rest > 0 then
		data.miners[robotId] = (data.miners[robotId] or 0) - rest
		if data.miners[robotId] <= 0 then
			data.miners[robotId] = nil
		end
		-- Los que te acompañaban y ya no tienes vuelven a casa.
		local left = data.miners[robotId] or 0
		if (data.followers[robotId] or 0) > left then
			data.followers[robotId] = left > 0 and left or nil
		end
	end
end

------------------------------------------------------------------ ESTADO PARA EL CLIENTE
local function offerView(offer)
	local robots = {}
	for robotId, count in offer.robots do
		local def = Miners.byId[robotId]
		table.insert(robots, { id = robotId, name = def and def.name or robotId, rarity = def and def.rarity or "C", count = count })
	end
	return { robots = robots, coins = offer.coins, tuercas = offer.tuercas }
end

local function other(session, player)
	return session.a == player and session.b or session.a
end

local function push(session)
	for _, player in { session.a, session.b } do
		local partner = other(session, player)
		local data = DataService.get(player)
		remotes.TradeState:FireClient(player, {
			open = true,
			partner = partner.DisplayName,
			mine = offerView(session.offers[player]),
			theirs = offerView(session.offers[partner]),
			myReady = session.ready[player] == true,
			theirReady = session.ready[partner] == true,
			countdown = session.countdownEnds and math.max(math.ceil(session.countdownEnds - os.clock()), 0) or false,
			inventory = data and inventory(data) or nil,
		})
	end
end

local function close(session, message)
	for _, player in { session.a, session.b } do
		if sessions[player] == session then
			sessions[player] = nil
		end
		if player.Parent then
			remotes.TradeState:FireClient(player, { open = false })
			if message then
				GameService.notify(player, message)
			end
		end
	end
	session.closed = true
end

local function unready(session)
	session.ready = {}
	session.countdownEnds = nil
	session.token = nil
end

------------------------------------------------------------------ CAMBIO
local function execute(session)
	local a, b = session.a, session.b
	local dataA, dataB = DataService.get(a), DataService.get(b)
	if not dataA or not dataB then
		close(session, "Comercio cancelado")
		return
	end
	local offerA, offerB = session.offers[a], session.offers[b]
	if not stillValid(dataA, offerA) or not stillValid(dataB, offerB) then
		unready(session)
		push(session)
		GameService.notify(a, "Algo de la oferta ya no está: revisadla")
		GameService.notify(b, "Algo de la oferta ya no está: revisadla")
		return
	end
	-- Primero se quita todo a los dos y luego se da: nada se duplica.
	for _, pair in { { dataA, offerA }, { dataB, offerB } } do
		local data, offer = pair[1], pair[2]
		data.coins -= offer.coins
		data.tuercas -= offer.tuercas
		for robotId, count in offer.robots do
			takeRobots(data, robotId, count)
		end
	end
	for _, pair in { { b, dataB, offerA, a }, { a, dataA, offerB, b } } do
		local player, data, offer, from = pair[1], pair[2], pair[3], pair[4]
		data.coins += offer.coins
		data.tuercas += offer.tuercas
		for robotId, count in offer.robots do
			for _ = 1, count do
				MissionService.grantRobot(player, data, robotId, "trade")
			end
		end
		local robots = 0
		for _, count in offer.robots do
			robots += count
		end
		print(string.format("[Trade] %s (%d) -> %s (%d): %d monedas, %d tuercas, %d robots",
			from.Name, from.UserId, player.Name, player.UserId, offer.coins, offer.tuercas, robots))
	end
	for _, player in { a, b } do
		DataService.save(player)
		GameService.MinersChangedFire(player)
		GameService.sync(player)
		MissionService.sync(player)
	end
	close(session, "¡Comercio hecho!")
end

local function startCountdown(session)
	local token = {}
	session.token = token
	session.countdownEnds = os.clock() + TRADE.CONFIRM_SECONDS
	task.spawn(function()
		while session.token == token and not session.closed and os.clock() < session.countdownEnds do
			push(session)
			task.wait(1)
		end
		if session.token == token and not session.closed then
			execute(session)
		end
	end)
end

------------------------------------------------------------------ ACCIONES
local actions = {}

local function canTrade(player)
	local data = DataService.get(player)
	if not data then
		return false, "Aún se están cargando tus datos"
	end
	if data.zones < TRADE.MIN_ZONE then
		return false, "Abre la zona " .. TRADE.MIN_ZONE .. " para poder comerciar"
	end
	return true
end

function actions.Invite(player, targetId)
	local target = type(targetId) == "number" and Players:GetPlayerByUserId(targetId)
	if not target or target == player then
		return false
	end
	local ok, message = canTrade(player)
	if not ok then
		return false, message
	end
	if not canTrade(target) then
		return false, target.DisplayName .. " aún no puede comerciar"
	end
	if sessions[player] or sessions[target] then
		return false, "Uno de los dos ya está comerciando"
	end
	invites[target] = { from = player, at = os.clock() }
	remotes.TradeInvite:FireClient(target, player.UserId, player.DisplayName, TRADE.INVITE_SECONDS)
	return true, "Invitación enviada a " .. target.DisplayName
end

function actions.Answer(player, arg)
	local invite = invites[player]
	invites[player] = nil
	if type(arg) ~= "table" or not invite or os.clock() - invite.at > TRADE.INVITE_SECONDS then
		return false, "La invitación ha caducado"
	end
	local from = invite.from
	if not from.Parent or from.UserId ~= arg.from then
		return false
	end
	if arg.accept ~= true then
		GameService.notify(from, player.DisplayName .. " no quiere comerciar ahora")
		return true
	end
	if sessions[player] or sessions[from] then
		return false, "Uno de los dos ya está comerciando"
	end
	local session = { a = from, b = player, offers = { [from] = emptyOffer(), [player] = emptyOffer() }, ready = {} }
	sessions[from], sessions[player] = session, session
	push(session)
	return true
end

function actions.Offer(player, offer)
	local session = sessions[player]
	local data = DataService.get(player)
	if not session or not data then
		return false
	end
	local clean = cleanOffer(data, offer)
	if not clean then
		return false, "Esa oferta no vale"
	end
	session.offers[player] = clean
	unready(session)
	push(session)
	return true
end

function actions.Ready(player, value)
	local session = sessions[player]
	if not session then
		return false
	end
	session.ready[player] = value == true
	if session.ready[session.a] and session.ready[session.b] then
		startCountdown(session)
	else
		session.countdownEnds, session.token = nil, nil
	end
	push(session)
	return true
end

function actions.Cancel(player)
	local session = sessions[player]
	if session then
		close(session, player.DisplayName .. " ha cancelado el comercio")
	end
	return true
end

local function onRequest(player, action, arg)
	local handler = type(action) == "string" and actions[action]
	if not handler then
		return false
	end
	local success, message = handler(player, arg)
	if message then
		GameService.notify(player, message)
	end
	return success
end

------------------------------------------------------------------ ARRANQUE
function TradeService.start(game_)
	GameService = game_
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	for _, name in { "TradeState", "TradeInvite" } do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote
	end
	local request = Instance.new("RemoteFunction")
	request.Name = "Trade"
	request.OnServerInvoke = onRequest
	request.Parent = folder

	Players.PlayerRemoving:Connect(function(player)
		invites[player] = nil
		local session = sessions[player]
		if session then
			close(session, player.DisplayName .. " se ha ido: comercio cancelado")
		end
	end)
end

return TradeService
