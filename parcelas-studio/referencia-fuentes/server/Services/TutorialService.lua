-- Tutorial de Bujía (servidor): decide el paso, lo guarda y lo mide.
--   * El paso se deduce de la partida (Config/Tutorial.stepOf) cada vez que pasa algo real:
--     roca rota, venta, robot o taladro. El cliente no puede avanzarlo ni pedir premios.
--   * No da premios: los da la cadena de misiones de Bujía (MissionService), que sube el paso
--     antes de pagar y no puede cobrarse dos veces.
--   * data.tutorial = { version, status, tracked, begun, power, played, logged, tips, replay }
--       status: "active", "done", "skipped" o "veteran" (partida que ya iba avanzada).
-- Los avisos llegan por Onboarding.listener, que ya llamaban GameService y MissionService.
local AnalyticsService = game:GetService("AnalyticsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Tutorial = require(ReplicatedStorage:WaitForChild("Shared").Config.Tutorial)
local Onboarding = require(script.Parent.Onboarding)

local TutorialService = {}
local live = {} -- [Player] = { data, clock, mark, step, device }
local stateRemote, askRemote

local DEVICES = { KeyboardAndMouse = true, Touch = true, Gamepad = true }

------------------------------------------------------------------ PARTIDA
local function factsOf(data)
	local quest = data.quests.Bujia
	return {
		rocks = data.rocksBroken or 0,
		quest = quest and quest.step or 1,
		drill = data.drill,
		zones = data.zones,
		era = data.legacy and data.legacy.era or 0,
	}
end
TutorialService.factsOf = factsOf

-- Crea data.tutorial si falta. A quien ya jugaba solo se le enseña si sigue en el primer bucle.
function TutorialService.ensure(data, isNew)
	local t = data.tutorial
	if type(t) ~= "table" then
		t = {
			status = if Tutorial.eligible(factsOf(data)) then "active" else "veteran",
			tracked = isNew == true, begun = false, power = false, played = 0,
		}
		data.tutorial = t
	end
	t.version = Tutorial.VERSION -- el paso se deduce: una versión nueva no reinicia a nadie
	t.logged = t.logged or {}
	t.tips = t.tips or {}
	t.played = t.played or 0
	t.replay = nil -- una repetición a medias no se arrastra a otra sesión
	return t
end

------------------------------------------------------------------ MEDICIÓN
-- Segundos jugados desde que empezó el tutorial, sin contar el tiempo desconectado.
local function playedOf(session)
	local t = session.data.tutorial
	local now = os.clock()
	if t.begun then
		t.played += now - session.clock
	end
	session.clock = now
	return t.played
end

-- Solo cuentas nuevas. value = segundos desde el objetivo anterior.
local function emit(player, session, name, value)
	local t = session.data.tutorial
	if not t.tracked then
		return
	end
	local keys = Enum.AnalyticsCustomFieldKeys
	local fields = {
		[keys.CustomField01.Name] = "v" .. Tutorial.VERSION,
		[keys.CustomField02.Name] = session.device or "sin_dato",
		[keys.CustomField03.Name] = session.step or "sin_dato",
	}
	local ok, err = pcall(function()
		AnalyticsService:LogCustomEvent(player, name, value or 1, fields)
		local funnel = Tutorial.FUNNEL[name]
		if funnel then
			AnalyticsService:LogOnboardingFunnelStepEvent(player, funnel, name, fields)
		end
	end)
	if not ok then
		warn("[Tutorial]", name, err)
	end
end

local function once(player, session, name)
	local t = session.data.tutorial
	if t.logged[name] then
		return
	end
	local played = playedOf(session)
	t.logged[name] = math.floor(played * 10) / 10
	emit(player, session, name, math.floor((played - (t.mark or 0)) * 10) / 10)
	if Tutorial.FUNNEL[name] then
		t.mark = played
	end
end

------------------------------------------------------------------ ESTADO
local function snapshot(session)
	local t = session.data.tutorial
	return {
		status = t.status, step = session.step, replay = t.replay ~= nil, begun = t.begun,
		resumed = session.resumed, ended = session.ended, tips = t.tips, tracked = t.tracked,
	}
end

local function push(player, session)
	stateRemote:FireClient(player, snapshot(session))
end

local function refresh(player)
	local session = live[player]
	if not session then
		return
	end
	local t = session.data.tutorial
	if t.status ~= "active" and not t.replay then
		return
	end
	local step = Tutorial.stepOf(factsOf(session.data), t)
	if step == session.step then
		return
	end
	if step == "done" then
		if t.replay then
			t.replay = nil
			session.step = "done"
			session.ended = "replay"
		else
			once(player, session, "tutorial_completed")
			t.status = "done"
			session.step = "done"
			session.ended = "done"
		end
	else
		session.step = step
	end
	push(player, session)
end

local LOGS = { first_rock = "first_rock_mined", first_robot = "first_robot_unlocked", first_sale = "first_sale", first_drill = "first_drill_purchased" }

-- key: "loaded" (al cargar la partida) o un hito de Onboarding. Los hitos llegan cada vez que
-- pasan (cada roca, cada venta), no solo la primera.
local function onEvent(player, data, key, isNew)
	if key == "loaded" then
		local t = TutorialService.ensure(data, isNew)
		live[player] = { data = data, clock = os.clock(), resumed = t.begun == true }
		local session = live[player]
		session.step = if t.status == "active" then Tutorial.stepOf(factsOf(data), t) else "done"
		if t.status == "active" and session.step == "done" then
			session.step = "power" -- ya lo tiene todo hecho: refresh lo cierra enseguida
		end
		task.defer(refresh, player) -- las misiones cumplidas antes se cobran justo después
		return
	end
	local session = live[player]
	if not session or session.data ~= data then
		return
	end
	local t = data.tutorial
	if LOGS[key] and (t.status == "active" or t.status == "skipped") and not t.replay then
		once(player, session, LOGS[key])
	end
	if t.replay then
		if key == "first_rock" then
			t.replay.rocks += 1
		elseif key == "first_sale" then
			t.replay.sales += 1
		end
	elseif key == "first_rock" and data.drill >= 2 then
		t.power = true
	end
	-- La misión avanza un instante después de este aviso: se mira al final del fotograma.
	if t.status == "active" or t.replay then
		task.defer(refresh, player)
	end
end

------------------------------------------------------------------ PETICIONES DEL CLIENTE
local actions = {}

-- El jugador ya ve el juego (intro terminada): empieza a contar el tiempo.
function actions.begin(player, session, device)
	local t = session.data.tutorial
	session.device = if type(device) == "string" and DEVICES[device] then device else nil
	if t.status ~= "active" then
		return
	end
	if not t.begun then
		t.begun = true
		session.clock = os.clock()
		once(player, session, "tutorial_started")
	end
end

function actions.skip(player, session)
	local t = session.data.tutorial
	if t.replay then
		t.replay = nil
	elseif t.status == "active" then
		once(player, session, "tutorial_skipped")
		t.status = "skipped" -- lo ganado se conserva y las misiones siguen pagando igual
	else
		return
	end
	session.step = "done"
	session.ended = "skip"
	push(player, session)
end

function actions.replay(player, session)
	local t = session.data.tutorial
	if t.status == "active" or t.replay then
		return
	end
	t.replay = { rocks = 0, sales = 0, shop = false }
	session.step = "rock"
	push(player, session)
end

-- Avisos de pantalla que el servidor no puede ver. Solo sirven para medir (y para el paso de
-- mirar la tienda en una repetición): no dan nada.
function actions.inventory(player, session)
	once(player, session, "first_inventory_interaction")
end

function actions.shop(player, session)
	local replay = session.data.tutorial.replay
	if replay and session.step == "shop" then
		replay.shop = true
		refresh(player)
	end
end

function actions.stuck(player, session)
	if session.data.tutorial.status == "active" then
		once(player, session, "tutorial_stuck_" .. session.step)
	end
end

function actions.tip(_, session, name)
	if type(name) == "string" and Tutorial.TIPS[name] then
		session.data.tutorial.tips[name] = true
	end
end

local lastAsk = {}
local function onAsk(player, action, arg)
	if type(action) ~= "string" then
		return nil
	end
	if action == "get" then
		for _ = 1, 60 do -- la partida tarda un poco en cargar
			if live[player] then
				return snapshot(live[player])
			elseif not player.Parent then
				return nil
			end
			task.wait(0.5)
		end
		return nil
	end
	local session, handler = live[player], actions[action]
	local now = os.clock()
	local recent = lastAsk[player]
	if not session or not handler or (recent and recent[action] and now - recent[action] < 0.25) then
		return nil
	end
	lastAsk[player] = recent or {}
	lastAsk[player][action] = now
	handler(player, session, arg)
	return snapshot(session)
end

------------------------------------------------------------------ ARRANQUE
-- Antes de GameService.start: así oye la carga del primer jugador.
function TutorialService.start()
	if not Tutorial.ENABLED then
		return
	end
	stateRemote = Instance.new("RemoteEvent")
	stateRemote.Name = "TutorialEstado"
	stateRemote.Parent = ReplicatedStorage
	askRemote = Instance.new("RemoteFunction")
	askRemote.Name = "TutorialPeticion"
	askRemote.OnServerInvoke = onAsk
	askRemote.Parent = ReplicatedStorage
	Onboarding.listener = function(...)
		local ok, err = pcall(onEvent, ...)
		if not ok then -- un fallo del tutorial nunca puede parar una venta o una roca
			warn("[Tutorial]", err)
		end
	end
	Players.PlayerRemoving:Connect(function(player)
		local session = live[player]
		if session then
			local t = session.data.tutorial
			if t.status == "active" and t.begun then
				playedOf(session)
				emit(player, session, "tutorial_abandoned", math.floor(t.played - (t.mark or 0)))
			end
		end
		live[player], lastAsk[player] = nil, nil
	end)
end

return TutorialService
