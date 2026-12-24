-- Reconexión y guardado con el DataService real sobre un DataStore en memoria (UpdateAsync
-- copia los datos al leer y al escribir, como la red). Dos «servidores» comparten el almacén.
-- Cubre: salir y volver, mochila conservada, partidas viejas, sesión viva en otro servidor,
-- servidor caído, sesión robada, viaje entre places, fallos del DataStore, cierre y autoguardado.
-- Ejecutar: py tests/luau/qa_correr.py reconexion
local V = H.Vector3
local NEAR = V.new(78, 5, 8)
local KEY = "player_4242"
local STORE = "DrillversePlayerData_v2"

local function servers(o)
	o = o or {}
	local backend = H.newBackend()
	local A = H.server({ backend = backend, name = "A", studio = o.studio })
	local B = H.server({ backend = backend, name = "B", studio = o.studio })
	return backend, A, B
end

local function saved(backend)
	return (backend.stores[STORE] or {})[KEY]
end

-- Partida ya guardada (el almacén existe desde que DataService se carga).
local function seed(backend, row)
	backend.stores[STORE][KEY] = row
end

local function join(W, extra)
	local p = { userId = 4242, name = "Rita", position = NEAR }
	for k, v in extra or {} do
		p[k] = v
	end
	local player = W.newPlayer(p)
	H.run(20) -- deja terminar la espera de llegada si la hay
	return player, W.DS.get(player)
end

H.case("partida nueva: valores por defecto y sesión abierta en el almacén", function()
	local backend, A = servers()
	local player, data = join(A)
	H.truthy(data, "datos cargados")
	H.eq(data.coins, 0, "monedas")
	H.eq(data.drill, 1, "taladro")
	H.eq(data.backpackCount, 0, "mochila")
	local row = saved(backend)
	H.truthy(row and row.session and row.session.id, "sesión escrita")
	H.eq(#A.kicked, 0, "nadie expulsado")
end)

H.case("salir y volver (mismo y otro servidor): monedas, mochila, taladro y mejoras siguen", function()
	local backend, A, B = servers()
	local player, data = join(A)
	data.coins = 777
	data.drill = 2
	data.upgrades.Backpack = 3
	A.fill(data, 9, 4)
	A.fill(data, 1, 4, true)
	data.tutorial = { status = "active", begun = true, played = 42 }
	A.leave(player)
	local row = saved(backend)
	H.eq(row.session, nil, "sesión suelta al salir")
	local firstSave = row.saveId
	for _, W in { A, B } do
		local again, back = join(W)
		H.eq(back.coins, 777, "monedas")
		H.eq(back.drill, 2, "taladro")
		H.eq(back.upgrades.Backpack, 3, "mejora")
		H.eq(back.backpackCount, 10, "contador de mochila")
		local n, s = 0, 0
		for _, bag in back.backpack do
			n += bag.normal
			s += bag.shiny
		end
		H.eq(n, 9, "minerales normales")
		H.eq(s, 1, "brillantes")
		H.eq(back.tutorial.played, 42, "tutorial")
		W.leave(again)
	end
	H.truthy(saved(backend).saveId > firstSave, "saveId sube en cada guardado")
end)

H.case("lo que tenía en la mochila al salir se puede vender al volver", function()
	local backend, A, B = servers()
	local player, data = join(A)
	A.fill(data, 5, 10)
	A.leave(player)
	local again, back = join(B)
	B.sellPoint:FindFirstChildOfClass("ProximityPrompt").Triggered:Fire(again)
	H.run(0)
	H.eq(back.coins, 50, "venta tras volver")
end)

H.case("partida antigua sin campos nuevos: se completa sin perder lo que había", function()
	local backend, A = servers()
	seed(backend, {
			coins = 321, drill = 3, zones = 2, upgrades = { Power = 4 }, backpack = {}, backpackCount = 0,
			legacy = { gen = 2, era = 1 }, daily = { day = 5, last = 100 }, saveId = 7,
	})
	local _, data = join(A)
	H.eq(data.coins, 321, "monedas")
	H.eq(data.drill, 3, "taladro")
	H.eq(data.upgrades.Power, 4, "potencia")
	H.eq(data.upgrades.Speed, 0, "velocidad añadida")
	H.eq(data.legacy.gen, 2, "generación")
	H.eq(type(data.legacy.lesson), "table", "lección añadida")
	H.eq(data.tuercas, 0, "tuercas añadidas")
	H.eq(type(data.dailyStreak), "table", "racha migrada")
	H.eq(data.dailyStreak.day, 5, "racha conservada")
	H.eq(data.daily, 0, "daily reiniciado a número")
	local bad = H.badNumbers(data)
	H.eq(#bad, 0, "números dañados: " .. table.concat(bad, ", "))
end)

H.case("sesión viva en otro servidor: el segundo espera, expulsa y no pisa nada", function()
	local backend, A, B = servers()
	local pa, da = join(A)
	da.coins = 500
	A.DS.save(pa)
	local writes = backend.writes
	local pb, db = join(B)
	H.eq(db, nil, "el segundo servidor no carga")
	H.eq(#B.kicked, 1, "expulsado del segundo")
	H.truthy(B.kicked[1].message:find("otro servidor"), "mensaje de espera")
	H.eq(backend.writes, writes, "el segundo no escribe")
	H.eq(saved(backend).coins, 500, "datos del primero")
	-- El primero sigue guardando con normalidad.
	da.coins = 650
	H.truthy(A.DS.save(pa), "el primero guarda")
	H.eq(saved(backend).coins, 650, "guardado del primero")
end)

H.case("servidor caído (sesión sin renovar hace 200 s): se puede volver a entrar", function()
	local backend, A = servers()
	seed(backend, { coins = 90, saveId = 3, session = { id = "muerto", t = H.time() - 200 } })
	local _, data = join(A)
	H.truthy(data, "carga")
	H.eq(data.coins, 90, "monedas")
	H.truthy(saved(backend).session.id ~= "muerto", "sesión nueva")
end)

H.case("salir de un servidor y entrar enseguida en otro: ni duplica ni pierde", function()
	local backend, A, B = servers()
	local pa, da = join(A)
	da.coins = 100
	A.leave(pa)
	local pb, db = join(B)
	H.eq(db.coins, 100, "monedas al llegar")
	db.coins = 40 -- gasta en el segundo
	B.leave(pb)
	H.eq(saved(backend).coins, 40, "lo gastado se queda gastado")
end)

H.case("sesión robada por otro servidor: el primero deja de guardar y no pisa al nuevo", function()
	local backend, A = servers()
	local pa, da = join(A)
	-- Otro servidor se queda la partida (p. ej. la sesión del primero caducó por un atasco).
	local row = saved(backend)
	row.session = { id = "intruso", t = H.time() }
	row.coins = 999
	da.coins = 5
	H.eq(A.DS.save(pa), false, "guardado rechazado")
	H.eq(#A.kicked, 1, "expulsado del primero")
	A.leave(pa)
	H.eq(saved(backend).coins, 999, "datos del nuevo dueño intactos")
end)

H.case("viaje entre places: guarda, suelta y el de llegada espera ese guardado", function()
	local backend, A, B = servers()
	local pa, da = join(A)
	da.coins = 210
	local saveId = A.DS.prepareTeleport(pa)
	H.truthy(saveId, "prepareTeleport devuelve saveId")
	H.eq(saved(backend).session, nil, "sesión suelta para el destino")
	local writes = backend.writes
	da.coins = 1 -- lo que pase aquí después ya no cuenta
	A.leave(pa)
	H.eq(backend.writes, writes, "al salir del origen no se vuelve a escribir")
	local pb, db = join(B, { teleportData = { saveId = saveId } })
	H.eq(db and db.coins, 210, "llega con lo guardado")
end)

H.case("llegada antes que el guardado del origen: espera y expulsa sin escribir", function()
	local backend, A, B = servers()
	seed(backend, { coins = 10, saveId = 3 })
	local writes = backend.writes
	local pb, db = join(B, { teleportData = { saveId = 9 } })
	H.eq(db, nil, "no carga una partida vieja")
	H.eq(#B.kicked, 1, "expulsado")
	H.eq(backend.writes, writes, "sin escrituras")
end)

H.case("DataStore falla dos veces seguidas: al tercer intento carga", function()
	local backend, A = servers()
	seed(backend, { coins = 33, saveId = 1 })
	backend.failNext = 2
	local _, data = join(A)
	H.eq(data and data.coins, 33, "carga tras reintentos")
end)

H.case("DataStore caído al entrar en un servidor publicado: expulsa sin pisar la partida", function()
	local backend, A = servers({ studio = false })
	seed(backend, { coins = 999, saveId = 4 })
	backend.failNext = 3
	local player, data = join(A)
	H.eq(data, nil, "no carga")
	H.eq(#A.kicked, 1, "expulsado")
	A.leave(player)
	H.eq(saved(backend).coins, 999, "partida intacta")
end)

H.case("DataStore caído en Studio: partida de prueba que nunca guarda encima", function()
	local backend, A = servers()
	seed(backend, { coins = 999, saveId = 4 })
	backend.failNext = 3
	local player, data = join(A)
	H.truthy(data, "partida de prueba")
	H.eq(data.coins, 0, "vacía")
	H.truthy(A.DS.isTestSession(player), "marcada como prueba")
	data.coins = 1
	A.leave(player)
	H.eq(saved(backend).coins, 999, "la partida real no se pisa")
end)

H.case("autoguardado cada 60 s y cierre del servidor: todo queda guardado y suelto", function()
	local backend, A = servers()
	A.DS.start()
	local player, data = join(A)
	data.coins = 61
	H.run(61)
	H.eq(saved(backend).coins, 61, "autoguardado")
	H.truthy(saved(backend).session, "la sesión sigue abierta tras autoguardar")
	data.coins = 62
	A.close()
	H.eq(saved(backend).coins, 62, "guardado al cerrar")
	H.eq(saved(backend).session, nil, "sesión suelta al cerrar")
	-- Un autoguardado rezagado tras el cierre no reabre la sesión.
	H.run(61)
	H.eq(saved(backend).session, nil, "sigue suelta")
end)

H.finish("Reconexión")
