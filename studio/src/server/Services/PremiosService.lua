-- Premios del día (calendario y 3 misiones) y depósito de la mina. Números en Config/Enganche.
-- Todo lo decide el servidor: el cliente solo pide "Cobrar" o "Deposito" y pinta lo que recibe.
-- Siempre se apunta el cobro ANTES de dar el premio y se guarda enseguida.
--   data.premios = { cobrados, ultimo (día UTC), dia, lista, extra, visto, deposito, segundos, mega,
--                    tope (parte del taladro prometida a lo que hay en el depósito), calendarCoins }
-- Remotos: RemoteFunction "Premios" (Estado, Cobrar, Deposito) y RemoteEvent "PremiosEstado".
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Enganche = require(Shared.Config.Enganche)
local NumberFormat = require(Shared.NumberFormat)

local DataService = require(script.Parent.DataService)
local MissionService = require(script.Parent.MissionService)

local PremiosService = {}
PremiosService.now = os.time -- las pruebas lo cambian para adelantar el reloj
local GameService, stateRemote
local ready = {} -- [player] = true cuando ya se ha mirado su ausencia
local busy, dirty = {}, {}

local function stateOf(data)
	local s = data.premios
	if type(s) ~= "table" then
		s = {}
		data.premios = s
	end
	for key, value in { cobrados = 0, ultimo = 0, dia = 0, visto = 0, deposito = 0, segundos = 0, mega = 0 } do
		if type(s[key]) ~= "number" then
			s[key] = value
		end
	end
	if type(s.lista) ~= "table" then
		s.lista = {}
	end
	-- Partidas de antes de bajar el tope: lo que ya estaba guardado conserva el tope de entonces.
	if type(s.tope) ~= "number" then
		s.tope = s.deposito > 0 and Enganche.OFFLINE.TANK_ANTES or Enganche.OFFLINE.TANK
	end
	return s
end
PremiosService.stateOf = stateOf

local function log(player, name, value)
	pcall(function()
		AnalyticsService:LogCustomEvent(player, name, value)
	end)
end

local function reveal(player, rarity, title, text)
	local remote = ReplicatedStorage.Remotes:FindFirstChild("Reveal")
	if remote then
		remote:FireClient(player, { kind = "premio", rarity = rarity, title = title, text = text })
	else
		GameService.notify(player, title .. " " .. text)
	end
end
PremiosService.reveal = reveal

-- Sin multiplicador: el premio ya es una parte del siguiente taladro.
local function give(player, data, reward)
	if reward.coins then
		data.coins += reward.coins
		data.lifetimeEarned += reward.coins
	end
	if reward.tuercas then
		data.tuercas += reward.tuercas
	end
	if reward.tickets then
		data.tickets += reward.tickets
	end
	if reward.xp then
		MissionService.addXp(player, data, reward.xp)
	end
	if reward.crate then
		MissionService.openCrate(player, data, reward.crate)
	end
end

------------------------------------------------------------------ ESTADO PARA EL CLIENTE
-- Fijar solo las monedas al primer acceso elegible del día. Los demás
-- premios conservan sus reglas. Partidas antiguas se inicializan al entrar.
local function calendarReward(data, s, index, today)
	local reward = Enganche.resolve(data, Enganche.CALENDAR[index])
	if reward.coins and Enganche.ready(data) and today > s.ultimo and index == s.cobrados % #Enganche.CALENDAR + 1 then
		local quote = s.calendarCoins
		if type(quote) ~= "table" or quote.day ~= today or quote.index ~= index or type(quote.amount) ~= "number" then
			quote = { day = today, index = index, amount = reward.coins }
			s.calendarCoins = quote
		end
		reward.coins = quote.amount
	end
	return reward
end

local function refreshDay(player, data)
	local s = stateOf(data)
	local today = Enganche.today(PremiosService.now())
	if s.dia ~= today and Enganche.ready(data) then
		s.dia = today
		calendarReward(data, s, s.cobrados % #Enganche.CALENDAR + 1, today)
		s.extra = false
		s.lista = Enganche.deal(data, player.UserId % 1000003 + today * 31)
		return true
	end
	return false
end

local function snapshot(data)
	local s = stateOf(data)
	local now = PremiosService.now()
	local days = {}
	for i in Enganche.CALENDAR do
		days[i] = Enganche.rewardText(calendarReward(data, s, i, Enganche.today(now)))
	end
	local list = {}
	for i, m in s.lista do
		list[i] = { text = m.text, goal = m.goal, progress = m.progress, done = m.done, reward = Enganche.rewardText(m.reward) }
	end
	local crate = Enganche.resolve(data, { crate = true }).crate
	return {
		listo = Enganche.ready(data),
		puede = Enganche.today(now) > s.ultimo,
		casilla = s.cobrados % #Enganche.CALENDAR + 1, -- la que toca cobrar
		dias = days,
		caja = Enganche.crateOdds(crate),
		misiones = list,
		extra = s.extra == true,
		extraTexto = Enganche.rewardText(Enganche.ALL_DONE),
		reinicio = 86400 - now % 86400,
		deposito = s.deposito,
		depositoTope = Enganche.tank(data, s.tope),
		depositoSegundos = s.segundos,
		megaHoy = s.mega == Enganche.today(now),
	}
end

local function push(player)
	local data = DataService.get(player)
	if data and ready[player] then
		refreshDay(player, data)
		local open = Enganche.ready(data)
		if open and player:GetAttribute("PremiosListo") == false then -- acaba de comprar el taladro de mano
			task.delay(8, reveal, player, 3, "¡Premios del día!", "Pulsa Premios: ya tienes uno listo") -- después de la caja de Bujía
		end
		player:SetAttribute("PremiosListo", open)
		stateRemote:FireClient(player, snapshot(data))
	end
end
PremiosService.push = push

-- Varios avisos seguidos se juntan en uno.
local function later(player)
	if not dirty[player] then
		dirty[player] = true
		task.delay(0.4, function()
			dirty[player] = nil
			push(player)
		end)
	end
end

------------------------------------------------------------------ MISIONES DEL DÍA
function PremiosService.feed(player, data, kind, amount)
	if not Enganche.ready(data) then
		return
	end
	local changed = refreshDay(player, data)
	local s = stateOf(data)
	local allDone = #s.lista > 0
	for i, mission in s.lista do
		if mission.kind == kind and not mission.done then
			mission.progress = math.min(mission.progress + (amount or 1), mission.goal)
			changed = true
			if mission.progress >= mission.goal then
				mission.done = true
				give(player, data, mission.reward)
				reveal(player, i + 1, "¡Misión del día!", Enganche.rewardText(mission.reward))
				log(player, "mision_diaria", i)
				GameService.sync(player)
			end
		end
		allDone = allDone and mission.done
	end
	if allDone and not s.extra then
		s.extra = true
		give(player, data, Enganche.ALL_DONE)
		reveal(player, 4, "¡Las 3 misiones de hoy!", Enganche.rewardText(Enganche.ALL_DONE))
		log(player, "misiones_diarias_completas")
		GameService.sync(player)
		MissionService.sync(player)
	end
	if changed then
		later(player)
	end
end

------------------------------------------------------------------ COBROS
local actions = {}

function actions.Estado(player, data)
	refreshDay(player, data)
	return true
end

function actions.Cobrar(player, data)
	local s = stateOf(data)
	local today = Enganche.today(PremiosService.now())
	if not Enganche.ready(data) or today <= s.ultimo then
		return false
	end
	local index = s.cobrados % #Enganche.CALENDAR + 1
	local reward = calendarReward(data, s, index, today)
	s.ultimo = today
	s.cobrados += 1
	give(player, data, reward)
	reveal(player, index == #Enganche.CALENDAR and 5 or 3, "¡Premio del día " .. index .. "!", Enganche.rewardText(reward))
	log(player, "premio_diario", index)
	return true
end

function actions.Deposito(player, data)
	local s = stateOf(data)
	-- El tope se mira también aquí: tras un relevo, el taladro siguiente vuelve a ser barato.
	local coins = math.min(s.deposito, Enganche.tank(data, s.tope))
	if coins <= 0 then
		return false
	end
	s.deposito, s.segundos, s.tope = 0, 0, Enganche.OFFLINE.TANK
	give(player, data, { coins = coins })
	GameService.notify(player, "Tu mina te ha dado " .. NumberFormat(coins) .. " monedas")
	log(player, "deposito_mina")
	return true
end

local function onRequest(player, action)
	local data = DataService.get(player)
	local handler = type(action) == "string" and actions[action]
	if not data or not handler or not ready[player] or busy[player] then
		return false
	end
	busy[player] = true
	local ok, success = pcall(handler, player, data)
	busy[player] = nil
	if not ok then
		warn("[PremiosService]", action, success)
		return false
	end
	if success and action ~= "Estado" then
		GameService.sync(player)
		MissionService.sync(player)
		task.spawn(DataService.save, player)
	end
	push(player)
	return success
end
PremiosService.request = onRequest

------------------------------------------------------------------ AUSENCIA
-- Suma al depósito lo que ha hecho la mina desde la última vez que se le vio.
function PremiosService.arrive(player, data)
	local s = stateOf(data)
	local now = PremiosService.now()
	if s.visto > 0 then
		local coins, seconds = Enganche.offline(data, now - s.visto)
		if coins > 0 then
			s.deposito, s.tope = Enganche.fillTank(data, s.deposito, s.tope, coins)
			s.segundos = math.min(s.segundos + seconds, Enganche.OFFLINE.MAX_SECONDS)
		end
	end
	s.visto = now
end

local function onPlayer(player)
	local data
	repeat
		task.wait(0.5)
		data = DataService.get(player)
	until data or not player.Parent
	task.wait(1) -- MissionService convierte los datos viejos al cargar
	if not data or not player.Parent or DataService.get(player) ~= data then
		return
	end
	PremiosService.arrive(player, data)
	ready[player] = true
	push(player)
end

-- Primera Megaveta del día: un vale. Devuelve true si toca (y lo apunta).
function PremiosService.firstMega(data)
	local s = stateOf(data)
	local today = Enganche.today(PremiosService.now())
	if s.mega == today then
		return false
	end
	s.mega = today
	return true
end

------------------------------------------------------------------ ARRANQUE
function PremiosService.start(game_)
	GameService = game_
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	stateRemote = Instance.new("RemoteEvent")
	stateRemote.Name = "PremiosEstado"
	stateRemote.Parent = folder
	local request = Instance.new("RemoteFunction")
	request.Name = "Premios"
	request.OnServerInvoke = onRequest
	request.Parent = folder

	-- MissionService.onFeed ya lo usa LegacyService: se encadena detrás.
	local previous = MissionService.onFeed
	MissionService.onFeed = function(player, data, kind, amount)
		if previous then
			previous(player, data, kind, amount)
		end
		local ok, err = pcall(PremiosService.feed, player, data, kind, amount)
		if not ok then
			warn("[PremiosService] feed", err)
		end
	end

	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		ready[player], busy[player], dirty[player] = nil, nil, nil
	end)
	-- Marca de "visto" y cambio de día con gente dentro. Se guarda con el autoguardado.
	task.spawn(function()
		while true do
			task.wait(5)
			for player in ready do
				local data = DataService.get(player)
				if data then
					stateOf(data).visto = PremiosService.now()
					if refreshDay(player, data) or player:GetAttribute("PremiosListo") ~= Enganche.ready(data) then
						push(player)
					end
				end
			end
		end
	end)
end

return PremiosService
