-- Guarda y carga los datos de cada jugador con DataStoreService.
--
-- BLOQUEO DE SESIÓN. Cada partida guardada lleva session = { id, t }: quién la tiene abierta.
-- Todo se lee y se escribe con UpdateAsync, y un servidor que ya no es el dueño no puede pisar
-- lo que haya guardado otro. Al salir (o al viajar a otro place) la sesión se suelta.
--
-- COMPRAS SEGURAS: DataService.confirmar (geodas y hangar). Cobro, premio, garantía y recibo se guardan juntos
-- ANTES de dar la compra por buena. Este archivo lo edita solo el lote Geodas (REPARTO-2512, 04:12).
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = ReplicatedStorage:WaitForChild("Shared").Config
local Miners = require(Config.Miners)
local Brainbots = require(Config.Brainbots)

local STORE_NAME = "DrillversePlayerData_v2"
local AUTOSAVE_SECONDS = 60

local store = nil
local function abrirAlmacen()
	local ok, err = pcall(function()
		-- Un .rbxl local trabaja en memoria incluso si Studio tiene acceso a las API.
		if not (RunService:IsStudio() and game.PlaceId == 0) then
			store = DataStoreService:GetDataStore(STORE_NAME)
		end
	end)
	if not ok then
		warn("[DataService] Sin guardado: publica el juego para usar DataStore.", err)
	end
end
abrirAlmacen()

local DataService = {}
local cache = {}
local noSave = {} -- jugadores cuyos datos no se pudieron leer en Studio: no pisar lo guardado
local teleporting = {} -- jugadores que se van a otro place: ya se guardó, no guardar encima
local sessions = {} -- [jugador] = id de su sesión en este servidor
local written = {} -- [jugador] = saveId del último guardado bueno de esta sesión
local released = setmetatable({}, { __mode = "k" }) -- ya hizo su guardado final: no reabrir la sesión
local lost = setmetatable({}, { __mode = "k" }) -- otro servidor se ha quedado con su partida
local turnos = setmetatable({}, { __mode = "k" }) -- [jugador] = hilos que esperan para escribir su partida (nil = nadie escribe)
local compras = setmetatable({}, { __mode = "k" }) -- [jugador] = su compra a medio guardar (DataService.confirmar)
local apartadas = setmetatable({}, { __mode = "k" }) -- [jugador] = true mientras se escribe su relevo (DataService.apartar)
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
		tickets = 0,         -- vales de geoda (encargos, premios y sucesos; nunca con Robux)
		dex = {},            -- Robodéx: [robotId o "Robot+G"] = true
		dexClaimed = 0,      -- premios del Robodéx ya cobrados
		luckUntil = 0,       -- os.time() hasta el que dura la poción de suerte
		daily = 0,           -- os.time() del último vale diario (Gacha.VALE_DIARIO_HORAS)
		playSeconds = 0,     -- segundos hacia el próximo vale por tiempo (Gacha.VALE_CADA_MINUTOS)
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
		-- Geodas: mecas de combate ganados, geodas seguidas sin meca y si ya se dio la plaza de la primera.
		geodas = { mecas = {}, sinMeca = 0, plaza = false },
		apartado = { robots = {}, especiales = {} }, -- robots que esta versión no conoce: se guardan, no se borran
		coleccion = {},      -- muestras, muestras únicas y vitrina (lote Colección)
		capas = {},          -- ["zona"] = capas de esa mina que ha picado él, de 0 a 6 (Config/Regiones)
		eventos = { ultimo = 0, rotas = 0 }, -- sucesos cooperativos (lote Eventos)
		minasPrivadas = { robots = {}, viajes = 0, ganado = 0 }, -- robots enviados a la mina propia (lote Robots)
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

-- 3 intentos (a los 0, 1 y 3 segundos) si no se piden más.
local function withRetries(fn, attempts: number?)
	local top = attempts or 3
	for attempt = 1, top do
		local success, result = pcall(fn)
		if success then
			return true, result
		end
		warn("[DataService] intento", attempt, "fallido:", result)
		if attempt < top then
			task.wait(attempt)
		end
	end
	return false
end

-- Robots con un id que esta versión no conoce. Antes se borraban al cargar (MissionService.migrate y
-- PveFormulas.ensure). Aquí se apartan enteros antes de que nadie los filtre, y si algún día el id vuelve a
-- existir, vuelven solos al almacén. La partida entera se guarda de una vez: no se pueden contar dos veces.
local function apartar(data)
	local fuera = data.apartado
	for _, lista in { data.miners, data.stored } do
		for id, cuantos in lista do
			if not Miners.byId[id] then
				fuera.robots[id] = (fuera.robots[id] or 0) + math.max(tonumber(cuantos) or 0, 0)
				lista[id] = nil
			end
		end
	end
	for id, cuantos in fuera.robots do
		if Miners.byId[id] then
			data.stored[id] = (data.stored[id] or 0) + cuantos
			fuera.robots[id] = nil
		end
	end
	local suyos = type(data.brainbots) == "table" and type(data.brainbots.owned) == "table" and data.brainbots.owned
	if suyos then
		for id, ficha in suyos do
			if not Brainbots.byId[id] then
				fuera.especiales[id] = ficha
				suyos[id] = nil
			end
		end
		for id, ficha in fuera.especiales do
			if Brainbots.byId[id] then
				suyos[id] = suyos[id] or ficha
				fuera.especiales[id] = nil
			end
		end
	end
end

local function keyOf(player)
	return "player_" .. player.UserId
end

function DataService.load(player)
	local data = defaultData()
	if not store and not RunService:IsStudio() then
		-- Fuera de Studio no se juega sin guardado: se perdería todo al salir y se venderían cosas que no quedan.
		abrirAlmacen()
		if not store then
			player:Kick("No se pudo abrir la partida. Espera unos minutos y vuelve a entrar.")
			return nil
		end
	end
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
			apartar(data)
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

------------------------------------------------------------------ COMPRAS: SOLO LO SUYO
-- Copia entera. propias apunta las tablas que ha creado la copia, para saber luego cuáles puso la compra.
local function copiar(valor: any, propias: { [any]: boolean }?): any
	if type(valor) ~= "table" then
		return valor
	end
	local copia = {}
	if propias then
		propias[copia] = true
	end
	for clave, dentro in valor do
		copia[clave] = copiar(dentro, propias)
	end
	return copia
end

-- Tablas que llevan una cuenta y no se gastan. Lo que baja ahí (una garantía que vuelve a cero) no es dinero: no se
-- aparta al empezar, entra con el premio. Así nadie ve moverse su garantía antes de que la compra esté guardada.
local CUENTAS = { gacha = true, geodas = true }
-- En una ficha que nace por dos sitios a la vez (el mismo mineral en la mochila), estos números son cantidades y se
-- suman; los demás la describen y se quedan como estén.
local CANTIDADES = { normal = true, shiny = true }

-- Lo que ha cambiado una compra, y nada más: { [clave] = { dentro = {...} } | { suma = n } | { pon = valor } | { quita = true } }.
-- Los números van como suma, no como valor final: si mientras se guarda entra una venta de robot, valen las dos cosas.
-- gasta = los números que bajan son un gasto (se apartan ya).
local function diferencias(antes, despues, propias, gasta: boolean)
	local cambios = nil
	local function apunta(clave, cambio)
		cambios = cambios or {}
		cambios[clave] = cambio
	end
	for clave, nuevo in despues do
		local viejo = antes[clave]
		if type(nuevo) == "table" and type(viejo) == "table" and propias[nuevo] then
			local dentro = diferencias(viejo, nuevo, propias, gasta and not CUENTAS[clave])
			if dentro then
				apunta(clave, { dentro = dentro })
			end
		elseif nuevo ~= viejo then
			if type(nuevo) == "number" and (viejo == nil or type(viejo) == "number") then
				apunta(clave, { suma = nuevo - (viejo or 0), nace = viejo == nil, gasto = gasta and nuevo < (viejo or 0) })
			else
				apunta(clave, { pon = copiar(nuevo), nace = viejo == nil }) -- copia: nadie de fuera puede cambiar lo que se guarda
			end
		end
	end
	for clave, viejo in antes do
		if despues[clave] == nil then
			apunta(clave, if type(viejo) == "number" then { suma = -viejo, muere = true, gasto = gasta and viejo > 0 } else { quita = true })
		end
	end
	return cambios
end

-- La ficha nueva de la compra y otra con la misma clave que ha nacido mientras se guardaba: se quedan las dos sumadas.
local function fundir(viva, nueva)
	for clave, valor in nueva do
		if viva[clave] == nil then
			viva[clave] = copiar(valor)
		elseif type(valor) == "table" and type(viva[clave]) == "table" then
			fundir(viva[clave], valor)
		elseif CANTIDADES[clave] and type(valor) == "number" and type(viva[clave]) == "number" then
			viva[clave] += valor
		end
	end
end

-- parte = "gasto" (monedas, vales: lo que se gasta) o "resto" (todo lo demás: premio, garantía y recibo).
-- signo = 1 lo pone y -1 lo devuelve (solo hace falta devolver el gasto: el resto no entra hasta estar guardado).
local function aplicar(data, cambios, parte: string, signo: number)
	for clave, cambio in cambios do
		if cambio.dentro then
			if type(data[clave]) ~= "table" then
				data[clave] = {}
			end
			aplicar(data[clave], cambio.dentro, parte, signo)
		elseif cambio.suma then
			if (cambio.gasto == true) == (parte == "gasto") then
				local total = (tonumber(data[clave]) or 0) + cambio.suma * signo
				local sobra = total == 0 and (if signo > 0 then cambio.muere else cambio.nace)
				data[clave] = if sobra then nil else total
			end
		elseif parte == "resto" then
			if cambio.nace and type(cambio.pon) == "table" and type(data[clave]) == "table" then
				fundir(data[clave], cambio.pon)
			else
				data[clave] = if cambio.quita then nil else copiar(cambio.pon)
			end
		end
	end
end

-- La compra entra en una partida: la viva, o la copia que se va a escribir. Las dos pasan por aquí para que lo guardado
-- sea lo mismo que queda en juego. Si solo se ajustaba la viva y lo siguiente era salir o viajar, al volver había dos
-- robots en un hueco (josemi, 25-12, 08:35).
local function entrar(data, compra)
	aplicar(data, compra.cambios, "resto", 1)
	if compra.asentar then
		local bien, fallo = pcall(compra.asentar, data)
		if not bien then
			warn("[DataService] al asentar la compra:", fallo)
		end
	end
end

------------------------------------------------------------------ ESCRIBIR
-- UNA ESCRITURA A LA VEZ por jugador y por orden de llegada. Sin esto, un autoguardado que empezó antes podía
-- terminar después que una compra y dejar en el almacén la partida sin ella.
local function pideTurno(player)
	local cola = turnos[player]
	if cola then
		table.insert(cola, coroutine.running())
		coroutine.yield()
	else
		turnos[player] = {}
	end
end

local function dejaTurno(player)
	local cola = turnos[player]
	while cola and cola[1] do
		local siguiente = table.remove(cola, 1)
		if coroutine.status(siguiente) == "suspended" then
			task.defer(siguiente) -- hereda el turno
			return
		end
	end
	turnos[player] = nil
end

-- El almacén ha contestado que sí con la compra dentro: entra en la partida viva en este mismo paso, una sola vez.
local function completar(player, data, compra)
	if compras[player] ~= compra then
		return
	end
	compras[player] = nil
	compra.escrita = true
	entrar(data, compra)
	if compra.incierta and compra.alGuardar then
		task.spawn(compra.alGuardar, compra.valor)
	end
end

-- final = último guardado aquí: suelta la sesión. Devuelve true solo si ha quedado guardado. Con el turno pedido.
local function escribir(player, final, deCompra)
	local data = cache[player]
	if not data or not store or noSave[player] or teleporting[player] or lost[player] then
		return false
	end
	local id = sessions[player]
	local last = written[player] or 0
	local conflict = false
	local compra = nil -- la compra que iba dentro de lo que se ha escrito
	local success, saved = withRetries(function()
		conflict = false
		return (store:UpdateAsync(keyOf(player), function(old)
			if released[player] and not final and not deCompra then
				return nil -- un autoguardado rezagado no reabre la sesión
			end
			local oldId = 0
			if type(old) == "table" then
				oldId = old.saveId or 0
				if old.session then
					conflict = old.session.id ~= id
				else -- nadie la tiene abierta: solo vale si la cerramos nosotros o lo último lo guardamos nosotros
					conflict = old.cerro ~= id and oldId ~= last and oldId ~= data.saveId
				end
				if conflict then
					return nil
				end
			end
			data.saveId = oldId + 1
			data.session = if final then nil else { id = id, t = os.time() }
			-- Quién la cerró. Sin esto, un viaje fallido con la respuesta perdida parecía cosa de otro servidor y echaba
			-- al jugador de su propia partida.
			data.cerro = if final then id else nil
			-- Con una compra a medio guardar se escribe la partida con la compra ENTERA: si el servidor cae justo
			-- después, está todo (cobro, premio, garantía y recibo). Nunca se guarda el cobro sin el premio.
			compra = compras[player]
			if not compra then
				return data, { player.UserId }
			end
			local entera = copiar(data)
			entrar(entera, compra)
			compra.enviada = true -- desde aquí puede estar escrita aunque nadie conteste
			return entera, { player.UserId }
		end))
	end, if final then 5 else 3)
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
		if compra then
			completar(player, data, compra)
		end
		return true
	end
	return false
end

local function persist(player, final)
	pideTurno(player)
	local ok, saved = pcall(escribir, player, final, false)
	dejaTurno(player)
	if not ok then
		warn("[DataService] no se ha podido guardar la partida de", player.Name, saved)
	end
	return ok and saved
end

function DataService.save(player)
	return persist(player, false)
end

-- ¿Se puede comprar ahora? No mientras viaja, sale o la partida está abierta en otro servidor.
function DataService.abierta(player)
	return cache[player] ~= nil and not (released[player] or teleporting[player] or lost[player])
end

-- UNA COMPRA Y UN RELEVO NO SE CRUZAN. El relevo de la Estirpe deja la partida a cero; con una compra a medio guardar, lo
-- que esa compra devolviera o entregara después caía en la era nueva (110 millones, Codex, 25-12). En los dos sentidos:
--   libre(player)   -> true si la partida está abierta aquí, no hay ninguna compra guardándose ni en duda, ni un relevo
--                      escribiéndose. Con false no se toca nada: se dice y se puede repetir.
--   apartar(player) -> si está libre la aparta y devuelve true: hasta soltarla, confirmar contesta "ocupado".
--   soltar(player)  -> siempre después de apartar, también si lo de en medio ha dado error.
function DataService.libre(player): boolean
	return DataService.abierta(player) and compras[player] == nil and not apartadas[player]
end

function DataService.apartar(player): boolean
	if not DataService.libre(player) then
		return false
	end
	apartadas[player] = true
	return true
end

function DataService.soltar(player)
	apartadas[player] = nil
end

-- Una compra sin respuesta: se insiste, cada vez más despacio. El autoguardado y la salida también se la llevan.
local function insistir(player, compra)
	task.spawn(function()
		local pausa = 5
		while compras[player] == compra and cache[player] do
			task.wait(pausa)
			pausa = math.min(pausa * 2, 40)
			if compras[player] == compra and DataService.abierta(player) then
				DataService.save(player)
			end
		end
	end)
end

-- COMPRA QUE QUEDA GUARDADA ANTES DE DARSE POR BUENA (geodas y hangar). Cede el turno mientras se guarda.
--   local ok, motivo, extra = DataService.confirmar(player, function(data)
--       if data.coins < precio then return false, "monedas" end -- negarse: no se toca nada
--       data.coins -= precio
--       data.mecas.nivel += 1
--       data.mecas.recibo = { op = op }
--       return recibo -- (opcional) llega en extra
--   end, alGuardar, asentar)
-- cambio(data) trabaja sobre una COPIA: comprueba, cobra, da el premio, mueve la garantía y apunta el recibo, todo
-- seguido. No puede esperar a nada, ni avisar a nadie, ni usar DataService.get (esa es la partida viva).
--   true                -> guardada.
--   false, "incierto"   -> se ha mandado al almacén y no ha contestado: PUEDE estar escrita. Ni se deshace ni se da por
--                          hecha: lo cobrado sigue apartado, todo guardado posterior la lleva entera y se insiste solo.
--                          Cuando por fin conste, entra el premio y se llama a alGuardar(extra), una vez. No hay que
--                          cobrar otra vez: con la misma op, el recibo ya estará en la partida.
--   false, "cerrado"    -> aquí ya no se compra (sale, viaja o la partida está en otro servidor). Si es una repetición,
--                          al volver a entrar hay que mirar el recibo antes de cobrar: la primera pudo quedar escrita.
--   false, lo demás     -> seguro que no se ha comprado y no falta nada: "ocupado" (otra compra o un relevo a medias), "guardado"
--                          (el almacén no llegó a recibirla), "error" (fallo en cambio) o lo que haya devuelto cambio.
-- extra es siempre una copia: cambiarla no toca ni lo que se guarda ni lo que recibirá alGuardar.
-- asentar(data) (opcional): lo que depende de cómo está la partida cuando la compra entra en ella y no de la copia con la
-- que se compró (si cabe el robot, un premio por llegar a una cuenta). Se llama sobre cada copia que se escribe y sobre la
-- partida viva, con la compra ya puesta. No puede esperar ni avisar a nadie: puede repetirse.
-- Reglas:
--   * Lo que se gasta se descuenta al momento: no se puede gastar dos veces mientras se guarda.
--   * El premio, la garantía y el recibo entran en la partida viva cuando ya están en el almacén, no antes.
--   * Lo que entre mientras (ventas de robots, mineral, misiones) se queda siempre.
--   * Lo que el almacén haya podido escribir no se pisa nunca con una partida sin la compra.
function DataService.confirmar(player, cambio, alGuardar, asentar)
	if not DataService.abierta(player) then
		return false, "cerrado"
	end
	local previa = compras[player]
	if previa and previa.incierta then
		DataService.save(player) -- primero se resuelve la que estaba en duda
	end
	if compras[player] or apartadas[player] then
		return false, "ocupado"
	elseif not DataService.abierta(player) then
		return false, "cerrado"
	end
	local prueba = DataService.isTestSession(player) -- solo en Studio: se queda en memoria
	if not prueba and (not store or noSave[player]) then
		return false, "guardado"
	end
	local data = cache[player]
	local propias = {}
	local copia = copiar(data, propias)
	local hilo = coroutine.create(cambio)
	local bien, valor, motivo, extra = coroutine.resume(hilo, copia)
	if not bien or coroutine.status(hilo) ~= "dead" then
		if bien then
			pcall(task.cancel, hilo)
		end
		warn("[DataService] compra anulada:", if bien then "cambio no puede esperar a nada" else valor)
		return false, "error"
	end
	if valor == false then
		return false, motivo, extra
	end
	local cambios = diferencias(data, copia, propias, true)
	if not cambios then
		return true, nil, valor -- nada que guardar
	end
	local compra = { cambios = cambios, valor = if type(valor) == "table" then copiar(valor) else valor, alGuardar = alGuardar, asentar = asentar, enviada = false, escrita = false, incierta = false }
	compras[player] = compra
	aplicar(data, cambios, "gasto", 1)
	pideTurno(player)
	if prueba then
		completar(player, data, compra)
	elseif not compra.escrita then -- si el guardado que iba delante ya se la ha llevado, no hace falta otra escritura
		local ok, fallo = pcall(escribir, player, false, true)
		if not ok then
			warn("[DataService] compra sin guardar:", fallo)
		end
	end
	local perdida = lost[player] == true
	if not compra.escrita then
		if compra.enviada and not perdida then
			compra.incierta = true
		else
			compras[player] = nil
			aplicar(data, cambios, "gasto", -1)
		end
	end
	dejaTurno(player)
	if compra.escrita then
		return true, nil, valor
	elseif compra.incierta then
		insistir(player, compra)
		return false, "incierto", valor
	end
	return false, if perdida then "cerrado" else "guardado"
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
	-- Espera a la compra que estuviera guardándose y va detrás. No hace nada si se va a otro place: ya se guardó.
	persist(player, true)
	compras[player] = nil
	apartadas[player] = nil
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
