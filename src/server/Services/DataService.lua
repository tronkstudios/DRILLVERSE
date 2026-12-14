-- Guarda y carga los datos de cada jugador con DataStoreService.
-- Antes de publicar en serio, conviene migrar a ProfileStore (bloqueo de sesión).
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local STORE_NAME = "DrillversePlayerData_v2"
local AUTOSAVE_SECONDS = 60

local store = nil
local ok, err = pcall(function()
	store = DataStoreService:GetDataStore(STORE_NAME)
end)
if not ok then
	warn("[DataService] DataStore no disponible (activa API Services en Studio):", err)
end

local DataService = {}
local cache = {}

local function defaultData()
	return {
		coins = 0,
		runEarned = 0,
		lifetimeEarned = 0,
		drill = 1,
		upgrades = { Power = 0, Speed = 0, Backpack = 0, Luck = 0 },
		backpack = {},       -- [rockId] = { normal = n, shiny = n, value = v }
		backpackCount = 0,
		miners = {},         -- [minerId] = cantidad
		minerLevels = {},    -- [minerId] = nivel
		cores = 0,
		rebirths = 0,
		rocksBroken = 0,
		doubleCoins = false,
		receipts = {},       -- compras de Robux ya entregadas
	}
end

local function reconcile(data, template)
	for key, value in template do
		if data[key] == nil then
			data[key] = value
		elseif type(value) == "table" and type(data[key]) == "table" and next(value) ~= nil then
			reconcile(data[key], value)
		end
	end
	return data
end

local function withRetries(fn)
	for attempt = 1, 3 do
		local success, result = pcall(fn)
		if success then
			return true, result
		end
		warn("[DataService] intento", attempt, "fallido:", result)
		task.wait(attempt)
	end
	return false
end

function DataService.load(player)
	local data = defaultData()
	if store then
		local success, saved = withRetries(function()
			return store:GetAsync("player_" .. player.UserId)
		end)
		if not success then
			player:Kick("No se pudieron cargar tus datos. Vuelve a entrar en un momento.")
			return nil
		end
		if type(saved) == "table" then
			data = reconcile(saved, defaultData())
		end
	end
	cache[player] = data
	return data
end

function DataService.save(player)
	local data = cache[player]
	if data and store then
		withRetries(function()
			store:SetAsync("player_" .. player.UserId, data)
		end)
	end
end

function DataService.get(player)
	return cache[player]
end

function DataService.release(player)
	DataService.save(player)
	cache[player] = nil
end

function DataService.start()
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_SECONDS)
			for _, player in Players:GetPlayers() do
				task.spawn(DataService.save, player)
			end
		end
	end)
	game:BindToClose(function()
		for _, player in Players:GetPlayers() do
			task.spawn(DataService.save, player)
		end
		task.wait(3)
	end)
end

return DataService
