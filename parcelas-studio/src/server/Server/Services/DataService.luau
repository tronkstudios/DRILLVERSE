-- Guarda y carga los datos de cada jugador con DataStoreService.
--
-- BLOQUEO DE SESIÓN. Cada partida guardada lleva session = { id, t }: quién la tiene abierta.
-- Todo se lee y se escribe con UpdateAsync, y un servidor que ya no es el dueño no puede pisar
-- lo que haya guardado otro. Al salir (o al viajar a otro place) la sesión se suelta.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")

local STORE_NAME = "DrillversePlayerData_v2"
local AUTOSAVE_SECONDS = 60

local store = nil
local ok, err = pcall(function()
	-- Un .rbxl local trabaja en memoria incluso si Studio tiene acceso a las API.
	if not (RunService:IsStudio() and game.PlaceId == 0) then
		store = DataStoreService:GetDataStore(STORE_NAME)
	end
end)
if not ok then
	warn("[DataService] Sin guardado: publica el juego para usar DataStore.", err)
end

local DataService = {}
local cache = {}
local noSave = {} -- jugadores cuyos datos no se pudieron leer en Studio: no pisar lo guardado
local teleporting = {} -- jugadores que se van a otro place: ya se guardó, no guardar encima
local sessions = {} -- [jugador] = id de su sesión en este servidor
local written = {} -- [jugador] = saveId del último guardado bueno de esta sesión
local released = setmetatable({}, { __mode = "k" }) -- ya hizo su guardado final: no reabrir la sesión
local lost = setmetatable({}, { __mode = "k" }) -- otro servidor se ha quedado con su partida
local ARRIVAL_WAIT = 12 -- segundos que espera a que el servidor anterior guarde y suelte la partida
local SESSION_EXPIRES = 180 -- una sesión sin guardar en este tiempo es de un servidor caído

local function defaultData()
	return {
		coins = 0,
		runEarned = 0,
		lifetimeEarned = 0,
		drill = 1,
		upgrades = { Power = 0, Speed = 0, Backpack = 0, Luck = 0, Botas = 0 },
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
		level = 1,           -- nivel de jugador (sin tope)
		xp = 0,              -- experiencia hacia el siguiente nivel
		gacha = { sinceE = 0, sinceL = 0, rolls = 0 }, -- tiradas sin épico / sin legendario / totales
		tickets = 0,         -- vales de cápsula (misiones, diario y tiempo jugado; nunca con Robux)
		dex = {},            -- Robodéx: [robotId o "Robot+G"] = true
		dexClaimed = 0,      -- premios del Robodéx ya cobrados
		luckUntil = 0,       -- os.time() hasta el que dura la poción de suerte
		daily = 0,           -- os.time() de la última cápsula diaria
		playSeconds = 0,     -- tiempo jugado hacia el próximo vale
		passes = {},         -- pases que tiene ahora (MonetizationService los comprueba en cada sesión)
		skin = "",           -- aspecto de broca puesto (Config/Skins); "" = el del taladro
		bought = {},         -- [producto] = veces comprado, para los topes de la tienda
		starterBought = false, -- robot del pack de inicio ya entregado
		-- La Estirpe (ver Config/Legacy)
		legacy = {
			gen = 1,          -- generación actual (1 = el primer héroe)
			era = 0,          -- Era del mundo (relevos dados)
			name = "",        -- nombre del héroe actual ("" = el del jugador)
			trait = "",       -- rasgo del heredero actual
			pieces = {},      -- piezas del taladro reliquia: [id] = nivel
			mutators = {},    -- mutadores de la Era actual
			relic = "",       -- robot reliquia que se trajo
			lineage = {},     -- antepasados: { name, trait, piece, gen, rocks, minutes }
			rainUntil = 0,    -- fin de la lluvia de meteoritos en curso
			started = 0,      -- os.time() en que empezó esta generación
			hits = 0,         -- golpes hacia la siguiente onda sísmica
			seconds = 0,      -- tiempo jugado en esta generación
			marks = {},       -- ["zona"] = segundo jugado en que se abrió (para la sombra del mentor)
			echoes = 0,       -- ecos de la Era sin gastar
			wins = 0,         -- zonas ganadas al mentor en esta generación
			lesson = { step = 1, progress = 0 }, -- lección del mentor en curso (desde la generación 2)
		},
		album = {},          -- [mineral raro] = true
		chests = {},         -- ["zona"] = true
		rocksBroken = 0,
		enemiesBeaten = 0,   -- para el combate
		doubleCoins = false,
		receipts = {},       -- compras de Robux ya entregadas
		-- Renacer (Config/Rebirth): renaceres, puntos sin gastar, mejoras del Taller y planta más
		-- honda terminada en una vida anterior. Partidas viejas: todo a cero, no cambia nada.
		rebirth = { count = 0, points = 0, best = 0, at = 0, perks = { Speed = 0, Power = 0, Backpack = 0, Sell = 0, Lucky = 0 } },
		-- Bloque de la Suerte (Config/LuckyBlock): seguro, abiertos, premios únicos y bloques pendientes.
		lucky = { since = 0, opened = 0, waiting = 0, owned = {}, found = {} },
		boosts = {},         -- premios de tiempo del Bloque de la Suerte: [tipo] = segundos que quedan
		-- Lotes de los mineros. El nombre de la clave conserva las partidas anteriores.
		silo = { bags = {}, sold = 0, rest = 0, trips = 0, autoSold = 0 },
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

local function keyOf(player)
	return "player_" .. player.UserId
end

function DataService.load(player)
	local data = defaultData()
	if store then
		local id = HttpService:GenerateGUID(false)
		sessions[player] = id
		released[player] = nil
		-- Si viene de otro place, espera a leer el guardado que hizo al salir.
		local joinData = player:GetJoinData()
		local teleportData = joinData and joinData.TeleportData
		local expected = type(teleportData) == "table" and tonumber(teleportData.saveId) or nil
		local success, saved
		local deadline = os.clock() + ARRIVAL_WAIT
		while true do
			local timedOut = os.clock() > deadline -- no quitar una sesión viva al agotar la espera
			success, saved = withRetries(function()
				return (store:UpdateAsync(keyOf(player), function(old)
					local current = type(old) == "table" and old or {}
					local session = current.session
					local busy = session and session.id ~= id and os.time() - (session.t or 0) < SESSION_EXPIRES
					local fresh = not expected or (current.saveId or 0) >= expected
					if busy or not fresh then
						return nil
					end
					current.session = { id = id, t = os.time() }
					return current, { player.UserId }
				end))
			end)
			if not success or type(saved) == "table" or timedOut or not player.Parent then
				break
			end
			task.wait(2)
		end
		if not player.Parent then -- se fue mientras cargaba: soltar la sesión si se llegó a abrir
			sessions[player] = nil
			if success and type(saved) == "table" then
				withRetries(function()
					store:UpdateAsync(keyOf(player), function(old)
						if type(old) ~= "table" or not old.session or old.session.id ~= id then
							return nil
						end
						old.session = nil
						return old, { player.UserId }
					end)
				end)
			end
			return nil
		end
		if success and type(saved) == "table" then
			-- Versiones anteriores compartían daily entre cápsulas y racha.
			if type(saved.daily) == "table" then
				saved.dailyStreak = saved.dailyStreak or saved.daily
				saved.daily = 0
			end
			data = reconcile(saved, defaultData())
			written[player] = data.saveId
		else
			if success or not RunService:IsStudio() then
				sessions[player] = nil
				player:Kick("No se pudo abrir la partida. Si acabas de salir de otro servidor, espera unos minutos y vuelve a entrar.")
				return nil
			end
			warn("[DataService] Partida de prueba sin guardado (activa API Services en Game Settings > Security).")
			noSave[player] = true
		end
	end
	cache[player] = data
	return data
end

-- final = último guardado aquí: suelta la sesión. Devuelve true solo si ha quedado guardado.
local function persist(player, final)
	local data = cache[player]
	if not data or not store or noSave[player] or teleporting[player] or lost[player] then
		return false
	end
	local id = sessions[player]
	local last = written[player] or 0
	local conflict = false
	local success, saved = withRetries(function()
		conflict = false
		return (store:UpdateAsync(keyOf(player), function(old)
			if released[player] and not final then
				return nil -- un autoguardado rezagado no reabre la sesión
			end
			local oldId = 0
			if type(old) == "table" then
				oldId = old.saveId or 0
				if old.session then
					conflict = old.session.id ~= id
				else -- nadie la tiene abierta: solo vale si lo último lo guardamos nosotros
					conflict = oldId ~= last and oldId ~= data.saveId
				end
				if conflict then
					return nil
				end
			end
			data.saveId = oldId + 1
			data.session = if final then nil else { id = id, t = os.time() }
			return data, { player.UserId }
		end))
	end)
	if conflict then
		lost[player] = true
		warn("[DataService] la partida de", player.Name, "está abierta en otro servidor: aquí ya no se guarda")
		if not final and player.Parent then
			player:Kick("Tu partida se ha abierto en otro servidor. Vuelve a entrar para seguir.")
		end
		return false
	end
	if success and saved ~= nil then
		if cache[player] == data then
			written[player] = data.saveId
		end
		return true
	end
	return false
end

function DataService.save(player)
	return persist(player, false)
end

-- Partida de prueba de Studio sin guardado: las compras de prueba se dan por buenas.
function DataService.isTestSession(player)
	return RunService:IsStudio() and (noSave[player] == true or store == nil)
end

-- Solo para pruebas en Studio: cambia el DataStore por uno de mentira.
function DataService.useTestStore(fake)
	assert(RunService:IsStudio(), "solo en Studio")
	store = fake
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
	released[player] = true
	local ok = persist(player, true) -- suelta la sesión para el place de llegada
	if not ok then
		released[player] = nil
		return nil
	end
	teleporting[player] = true
	return data.saveId
end

-- El viaje ha fallado: se vuelve a guardar con normalidad.
function DataService.cancelTeleport(player)
	teleporting[player] = nil
	released[player] = nil
end

function DataService.isTeleporting(player)
	return teleporting[player] == true
end

function DataService.get(player)
	return cache[player]
end

function DataService.release(player)
	released[player] = true
	persist(player, true) -- no hace nada si se va a otro place: ya se guardó al salir
	cache[player] = nil
	sessions[player] = nil
	written[player] = nil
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
		-- Guardado final de todos a la vez; Roblox da 30 segundos como mucho.
		local pending = 0
		for player in cache do
			pending += 1
			released[player] = true
			task.spawn(function()
				pcall(persist, player, true)
				pending -= 1
			end)
		end
		local deadline = os.clock() + (RunService:IsStudio() and 3 or 25)
		while pending > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return DataService
