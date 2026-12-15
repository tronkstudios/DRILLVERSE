-- Guarda y carga los datos de cada jugador con DataStoreService.
-- Antes de publicar en serio, conviene migrar a ProfileStore (bloqueo de sesión).
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local STORE_NAME = "DrillversePlayerData_v2"
local AUTOSAVE_SECONDS = 60

local store = nil
local ok, err = pcall(function()
	store = DataStoreService:GetDataStore(STORE_NAME)
end)
if not ok then
	warn("[DataService] Sin guardado: publica el juego para usar DataStore.", err)
end

local DataService = {}
local cache = {}
local noSave = {} -- jugadores cuyos datos no se pudieron leer en Studio: no pisar lo guardado
local teleporting = {} -- jugadores que se van a otro place: ya se guardó, no guardar encima
local ARRIVAL_WAIT = 12 -- segundos que espera el place de llegada al guardado del de salida

local function defaultData()
	return {
		coins = 0,
		runEarned = 0,
		lifetimeEarned = 0,
		drill = 1,
		upgrades = { Power = 0, Speed = 0, Backpack = 0, Luck = 0 },
		backpack = {},       -- [clave] = { id, normal = n, shiny = n, value = v }
		backpackCount = 0,
		miners = {},         -- [minerId] = cantidad
		minerLevels = {},    -- [minerId] = nivel
		followers = {},      -- [minerId] = cuántos te acompañan (el resto está en la mina)
		mine = { Level = 0, Slots = 0, Respawn = 0, ExtraSlots = 0, Escort = 0 }, -- mina privada
		zones = 1,           -- última zona abierta
		missions = {},       -- ["zona"] = { progreso del nivel actual de cada encargo }
		boardLevels = {},    -- ["zona"] = { niveles hechos de cada encargo }
		tuercas = 0,         -- para subir de nivel a los robots
		stored = {},         -- [robotId] = cuántos hay en el almacén (no caben en la mina)
		questSlots = 0,      -- huecos ganados con misiones
		quests = {},         -- [personaje] = { step = misión actual, progress = n }
		chispa = { done = 0 }, -- misión sin fin actual: { kind, goal, zone, ore, progress }
		mythics = {},        -- [robotId] = true cuando ya se ha dado
		album = {},          -- [mineral raro] = true
		chests = {},         -- ["zona"] = true
		rocksBroken = 0,
		enemiesBeaten = 0,   -- para el combate
		doubleCoins = false,
		receipts = {},       -- compras de Robux ya entregadas
		saveId = 0,          -- sube en cada guardado: el place de llegada espera al último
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
		-- Si viene de otro place, espera a leer el guardado que hizo al salir.
		local joinData = player:GetJoinData()
		local teleportData = joinData and joinData.TeleportData
		local expected = type(teleportData) == "table" and tonumber(teleportData.saveId) or nil
		local options = Instance.new("DataStoreGetOptions")
		options.UseCache = false
		local success, saved
		local deadline = os.clock() + ARRIVAL_WAIT
		repeat
			success, saved = withRetries(function()
				return store:GetAsync("player_" .. player.UserId, options)
			end)
			local fresh = not expected or (type(saved) == "table" and (saved.saveId or 0) >= expected)
			if not success or fresh then
				break
			end
			task.wait(1)
		until os.clock() > deadline or not player.Parent
		if success and type(saved) == "table" then
			data = reconcile(saved, defaultData())
		elseif not success then
			if not RunService:IsStudio() then
				player:Kick("No se pudieron cargar tus datos. Vuelve a entrar en un momento.")
				return nil
			end
			warn("[DataService] Partida de prueba sin guardado (activa API Services en Game Settings > Security).")
			noSave[player] = true
		end
	end
	cache[player] = data
	return data
end

function DataService.save(player)
	local data = cache[player]
	if data and store and not noSave[player] and not teleporting[player] then
		data.saveId = (data.saveId or 0) + 1
		return withRetries(function()
			store:SetAsync("player_" .. player.UserId, data)
		end)
	end
	return false
end

-- Antes de viajar a otro place: guarda y deja de guardar a este jugador aquí.
-- Devuelve el saveId que tiene que esperar el place de llegada (o nil si falla).
function DataService.prepareTeleport(player)
	local data = cache[player]
	if not data or teleporting[player] then
		return nil
	end
	if not store or noSave[player] then
		return nil
	end
	local ok = DataService.save(player)
	if not ok then
		return nil
	end
	teleporting[player] = true
	return data.saveId
end

-- El viaje ha fallado: se vuelve a guardar con normalidad.
function DataService.cancelTeleport(player)
	teleporting[player] = nil
end

function DataService.isTeleporting(player)
	return teleporting[player] == true
end

function DataService.get(player)
	return cache[player]
end

function DataService.release(player)
	DataService.save(player) -- no hace nada si se va a otro place: ya se guardó al salir
	cache[player] = nil
	noSave[player] = nil
	teleporting[player] = nil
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
		task.wait(RunService:IsStudio() and 1 or 3)
	end)
end

return DataService
