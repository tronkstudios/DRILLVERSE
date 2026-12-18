-- Lo que hace que la gente vuelva:
--   * Premio diario con racha (Config/Retention.DAILY).
--   * Tres misiones del día, iguales todo el día, y un premio por hacer las tres.
--   * Panel de clasificación: servidor, semana (todos los servidores) y de siempre.
--   * Códigos promocionales (Server/Codes) y premio por unirse al grupo.
-- Todo se decide aquí; el cliente (RetentionController) solo pide y enseña.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Retention = require(Shared.Config.Retention)
local Fields = require(Shared.Config.Fields)
local Quests = require(Shared.Config.Quests)
local NumberFormat = require(Shared.NumberFormat)

local DataService = require(script.Parent.DataService)
local MissionService = require(script.Parent.MissionService)
local Codes = require(script.Parent.Parent.Codes)

local RetentionService = {}
local GameService -- se enlaza en start
local remotes = {}
local lastRedeem = {}
local boards = { server = {}, week = {}, ever = {}, weekNumber = 0 }
local names = {}

------------------------------------------------------------------ FECHAS
local function today()
	return math.floor(os.time() / 86400)
end

-- Semanas de lunes a domingo (el 1-1-1970 fue jueves: el día 4 fue lunes).
local function thisWeek()
	return math.floor((today() - 4) / 7)
end

local function secondsToNextDay()
	return 86400 - os.time() % 86400
end

------------------------------------------------------------------ PREMIOS
local function topField(data)
	return Fields[math.clamp(data.zones or 1, 1, #Fields)]
end

-- Copia el premio con la caja de la región puesta.
local function resolve(data, reward)
	local copy = table.clone(reward)
	if copy.crate == "region" then
		copy.crate = Quests.REGION_CRATE[topField(data).region] or Quests.REGION_CRATE[1]
	end
	return copy
end

local function describe(data, reward, coinMult)
	local r = resolve(data, reward)
	local parts = {}
	if r.coins then
		table.insert(parts, NumberFormat(math.floor(r.coins * (coinMult or 1) * topField(data).requiredPower)) .. " monedas")
	end
	if r.tuercas then
		table.insert(parts, r.tuercas .. " tuercas")
	end
	if r.crate and Quests.CRATES[r.crate] then
		table.insert(parts, Quests.CRATES[r.crate].name)
	end
	return table.concat(parts, ", ")
end

local function give(player, data, reward, coinMult)
	local r = resolve(data, reward)
	if r.coins and coinMult then
		r.coins *= coinMult
	end
	MissionService.giveReward(player, data, r, topField(data).requiredPower)
end

------------------------------------------------------------------ PREMIO DIARIO
local function dailyIndex(streak)
	return (streak - 1) % #Retention.DAILY + 1
end

-- Racha que tendrías si cobras hoy.
local function nextStreak(data)
	local daily = data.dailyStreak
	if daily.lastDay == today() - 1 then
		return daily.streak + 1
	end
	return 1
end

local function streakBonus(streak)
	return 1 + math.min(math.floor((streak - 1) / #Retention.DAILY) * Retention.STREAK_BONUS, Retention.STREAK_BONUS_MAX)
end

------------------------------------------------------------------ MISIONES DEL DÍA
local function questText(template, quest)
	local field = quest.zone and Fields[quest.zone]
	local goal = quest.kind == "sell" and NumberFormat(quest.goal) or tostring(quest.goal)
	return (template.text:gsub("{n}", goal):gsub("{zone}", field and field.name or ""):gsub("{ore}", quest.ore or ""))
end

local function templateOf(id)
	for _, template in Retention.QUEST_POOL do
		if template.id == id then
			return template
		end
	end
	return nil
end

local function rollQuests(player, data)
	local day = today()
	local rng = Random.new(player.UserId * 31 + day)
	local field = topField(data)
	local scale = Retention.GOAL_SCALE[field.region] or 1
	local pool = {}
	for _, template in Retention.QUEST_POOL do
		if not template.minZone or data.zones >= template.minZone then
			table.insert(pool, template)
		end
	end
	local list = {}
	while #list < Retention.QUESTS_PER_DAY and #pool > 0 do
		local template = table.remove(pool, rng:NextInteger(1, #pool))
		local quest = { id = template.id, kind = template.kind, progress = 0, claimed = false }
		quest.goal = math.max(math.floor(template.goal * scale), 1)
		if template.kind == "sell" then
			quest.goal = math.floor(quest.goal * field.requiredPower)
		end
		if template.zone == "top" then
			quest.zone = field.id
		end
		if template.rare then
			for _, rock in field.rocks do
				if rock.rare then
					quest.ore = rock.id
				end
			end
		end
		table.insert(list, quest)
	end
	data.dailyQuests = { day = day, list = list, bonus = false }
end

local function questsOf(player, data)
	if data.dailyQuests.day ~= today() then
		rollQuests(player, data)
	end
	return data.dailyQuests
end

local function matches(quest, kind, info)
	if quest.kind ~= kind then
		return false
	end
	if quest.zone and info.zone ~= quest.zone then
		return false
	end
	if quest.ore and info.ore ~= quest.ore then
		return false
	end
	return true
end

------------------------------------------------------------------ ESTADO PARA EL CLIENTE
function RetentionService.snapshot(player, data)
	local streak = nextStreak(data)
	local canClaim = data.dailyStreak.lastDay ~= today()
	local days = {}
	local shownStreak = canClaim and streak or data.dailyStreak.streak
	local weekStart = shownStreak - dailyIndex(shownStreak) + 1
	for i, reward in Retention.DAILY do
		days[i] = { text = describe(data, reward, streakBonus(weekStart + i - 1)), crate = reward.crate ~= nil }
	end
	local daily = questsOf(player, data)
	local quests = {}
	local allDone = #daily.list > 0
	for i, quest in daily.list do
		local template = templateOf(quest.id)
		quests[i] = {
			text = template and questText(template, quest) or quest.id,
			progress = quest.progress, goal = quest.goal, claimed = quest.claimed,
			reward = describe(data, Retention.QUEST_REWARD),
		}
		allDone = allDone and quest.claimed
	end
	return {
		daily = {
			canClaim = canClaim,
			streak = canClaim and (streak > 1 and streak - 1 or 0) or data.dailyStreak.streak, -- racha que llevas ahora
			today = dailyIndex(shownStreak), -- casilla de la semana que toca (o que cobraste hoy)
			days = days,
			nextIn = secondsToNextDay(),
			broken = canClaim and streak == 1 and data.dailyStreak.streak > 1,
		},
		quests = quests,
		bonus = { ready = allDone and not daily.bonus, claimed = daily.bonus, reward = describe(data, Retention.ALL_QUESTS_REWARD) },
		group = {
			configured = Retention.GROUP_ID ~= 0, claimed = data.groupReward, name = Retention.GROUP_NAME,
			reward = describe(data, Retention.GROUP_REWARD), bonus = math.floor(Retention.GROUP_COIN_BONUS * 100),
		},
		weekly = data.weekly.week == thisWeek() and data.weekly.coins or 0,
	}
end

function RetentionService.sync(player)
	local data = DataService.get(player)
	if data and remotes.RetentionState then
		remotes.RetentionState:FireClient(player, RetentionService.snapshot(player, data))
	end
end

------------------------------------------------------------------ PROGRESO
-- Escucha los mismos avisos que las misiones (break, ore, mechanic, shiny, sell, mine, enemies).
local function onMissionEvent(player, data, kind, info)
	if not data.dailyQuests then
		return
	end
	local daily = questsOf(player, data)
	local changed = false
	for _, quest in daily.list do
		if not quest.claimed and quest.progress < quest.goal and matches(quest, kind, info) then
			quest.progress = math.min(quest.progress + (info.amount or 1), quest.goal)
			changed = true
			if quest.progress >= quest.goal then
				GameService.notify(player, "¡Misión del día cumplida! Cóbrala en «Diario»")
			end
		end
	end
	if changed then
		RetentionService.sync(player)
	end
end

local function onCoins(player, data, amount)
	local weekly = data.weekly
	if weekly.week ~= thisWeek() then
		weekly.week, weekly.coins, weekly.rocks = thisWeek(), 0, 0
	end
	weekly.coins += amount
end

------------------------------------------------------------------ ACCIONES
local actions = {}

function actions.ClaimDaily(player, data)
	if data.dailyStreak.lastDay == today() then
		return false, "Ya has cobrado el premio de hoy"
	end
	local streak = nextStreak(data)
	data.dailyStreak.lastDay = today()
	data.dailyStreak.streak = streak
	give(player, data, Retention.DAILY[dailyIndex(streak)], streakBonus(streak))
	return true, string.format("¡Racha de %d %s!", streak, streak == 1 and "día" or "días")
end

function actions.ClaimQuest(player, data, index)
	local daily = questsOf(player, data)
	local quest = type(index) == "number" and daily.list[index]
	if not quest or quest.claimed then
		return false
	end
	if quest.progress < quest.goal then
		return false, "Aún no has terminado esta misión"
	end
	quest.claimed = true
	give(player, data, Retention.QUEST_REWARD)
	return true
end

function actions.ClaimBonus(player, data)
	local daily = questsOf(player, data)
	if daily.bonus or #daily.list == 0 then
		return false
	end
	for _, quest in daily.list do
		if not quest.claimed then
			return false, "Cobra antes las tres misiones del día"
		end
	end
	daily.bonus = true
	give(player, data, Retention.ALL_QUESTS_REWARD)
	return true, "¡Las tres misiones del día hechas!"
end

local function parseDate(text)
	local y, m, d = string.match(text or "", "^(%d+)-(%d+)-(%d+)$")
	if not y then
		return nil
	end
	return os.time({ year = tonumber(y), month = tonumber(m), day = tonumber(d), hour = 0 })
end

function actions.Redeem(player, data, code)
	if type(code) ~= "string" or #code > 40 then
		return false
	end
	local now = os.clock()
	if lastRedeem[player] and now - lastRedeem[player] < 2 then
		return false, "Espera un momento antes de probar otro código"
	end
	lastRedeem[player] = now
	code = string.upper((code:gsub("%s", "")))
	local def = Codes[code]
	if not def then
		return false, "Ese código no existe"
	end
	local expires = parseDate(def.expires)
	if expires and os.time() >= expires then
		return false, "Ese código ya ha caducado"
	end
	if data.codesUsed[code] then
		return false, "Ya has usado ese código"
	end
	if def.minZone and data.zones < def.minZone then
		return false, "Abre más zonas para usar ese código"
	end
	data.codesUsed[code] = true
	give(player, data, def.reward)
	DataService.save(player)
	return true, "¡Código " .. code .. " canjeado!"
end

local function checkGroup(player)
	if Retention.GROUP_ID == 0 then
		return false
	end
	local ok, inGroup = pcall(player.IsInGroup, player, Retention.GROUP_ID)
	inGroup = ok and inGroup or false
	player:SetAttribute("InGroup", inGroup)
	return inGroup
end

function actions.ClaimGroup(player, data)
	if Retention.GROUP_ID == 0 then
		return false, "Falta poner el ID del grupo en Config/Retention.lua"
	end
	if data.groupReward then
		return false, "Ya cobraste el premio del grupo"
	end
	if not checkGroup(player) then
		return false, "Únete al grupo " .. Retention.GROUP_NAME .. " en Roblox y vuelve a pulsar"
	end
	data.groupReward = true
	give(player, data, Retention.GROUP_REWARD)
	DataService.save(player)
	return true, "¡Gracias por unirte a " .. Retention.GROUP_NAME .. "!"
end

function actions.Boards()
	return true, nil, boards
end

local function onRequest(player, action, arg)
	local data = DataService.get(player)
	local handler = type(action) == "string" and actions[action]
	if not data or not handler then
		return false
	end
	local success, message, extra = handler(player, data, arg)
	if message then
		GameService.notify(player, message)
	end
	if action ~= "Boards" then
		GameService.sync(player)
		MissionService.sync(player)
		RetentionService.sync(player)
	end
	return success, extra
end

------------------------------------------------------------------ CLASIFICACIÓN
local function nameOf(userId)
	if not names[userId] then
		local player = Players:GetPlayerByUserId(userId)
		if player then
			names[userId] = player.DisplayName
		else
			local ok, name = pcall(Players.GetNameFromUserIdAsync, Players, userId)
			names[userId] = ok and name or "Jugador"
		end
	end
	return names[userId]
end

local function readTop(store)
	local entries = {}
	local ok, pages = pcall(store.GetSortedAsync, store, false, Retention.BOARD_ROWS)
	if ok then
		for _, item in pages:GetCurrentPage() do
			table.insert(entries, { name = nameOf(tonumber(item.key)), value = item.value })
		end
	end
	return entries
end

local function refreshBoards()
	local week = thisWeek()
	local server = {}
	for _, player in Players:GetPlayers() do
		local data = DataService.get(player)
		if data then
			local weekly = data.weekly.week == week and data.weekly.coins or 0
			table.insert(server, { name = player.DisplayName, value = data.lifetimeEarned, week = weekly, userId = player.UserId })
		end
	end
	table.sort(server, function(a, b)
		return a.week > b.week
	end)
	boards.server = server
	boards.weekNumber = week

	local okWeek, weekStore = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, Retention.WEEKLY_STORE .. week)
	if okWeek and weekStore then
		for _, entry in server do
			if entry.week > 0 then
				pcall(weekStore.SetAsync, weekStore, tostring(entry.userId), math.floor(math.min(entry.week, 2 ^ 53)))
			end
		end
		boards.week = readTop(weekStore)
	end
	-- "De siempre" lo escribe LeaderboardService (tablones de la plaza); aquí solo se lee.
	local okEver, everStore = pcall(DataStoreService.GetOrderedDataStore, DataStoreService, "TopMonedas_v1")
	if okEver and everStore then
		boards.ever = readTop(everStore)
	end
	if remotes.RetentionBoards then
		remotes.RetentionBoards:FireAllClients(boards)
	end
end

------------------------------------------------------------------ ARRANQUE
function RetentionService.playerLoaded(player, data)
	questsOf(player, data)
	task.spawn(checkGroup, player)
	RetentionService.sync(player)
end

function RetentionService.start(game_)
	GameService = game_
	local folder = ReplicatedStorage:WaitForChild("Remotes")
	for _, name in { "RetentionState", "RetentionBoards" } do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		remote.Parent = folder
		remotes[name] = remote
	end
	local request = Instance.new("RemoteFunction")
	request.Name = "Retention"
	request.OnServerInvoke = onRequest
	request.Parent = folder

	table.insert(MissionService.listeners, onMissionEvent)
	table.insert(GameService.coinListeners, onCoins)
	table.insert(GameService.coinBoosts, function(player)
		return player:GetAttribute("InGroup") and 1 + Retention.GROUP_COIN_BONUS or 1
	end)

	local function onPlayer(player)
		-- GameService carga los datos; esperamos a que estén.
		for _ = 1, 60 do
			local data = DataService.get(player)
			if data then
				RetentionService.playerLoaded(player, data)
				return
			end
			if not player.Parent then
				return
			end
			task.wait(0.5)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		task.spawn(onPlayer, player)
	end
	Players.PlayerRemoving:Connect(function(player)
		lastRedeem[player] = nil
	end)

	-- A medianoche (UTC) cambian el premio diario y las misiones.
	task.spawn(function()
		while true do
			task.wait(secondsToNextDay() + 2)
			for _, player in Players:GetPlayers() do
				RetentionService.sync(player)
			end
		end
	end)
	task.spawn(function()
		task.wait(6)
		while true do
			local ok, err = pcall(refreshBoards)
			if not ok then
				warn("[RetentionService] clasificación:", err)
			end
			task.wait(Retention.BOARD_REFRESH)
		end
	end)
end

return RetentionService
