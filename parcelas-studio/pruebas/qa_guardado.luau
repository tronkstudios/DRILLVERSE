-- COMPRAS QUE SOBREVIVEN A TODO: DataService.confirmar con el DataService de producción.
-- El almacén de mentira tarda, falla antes de escribir o escribe y pierde la respuesta, como el de verdad.
-- Perfiles simulados: aquí no entra ningún dato real.
local PRECIO, VENTA = 100, 7

-- plan = lista de pasos, uno por petición: { ida = s, vuelta = s, falla = true (ni la recibe), muere = true (la recibe y
-- falla antes de escribir), pierde = true (escribe y no contesta) }. alEscribir(partida) se llama en cada escritura.
local function almacen(datos, plan, alEscribir)
	local fake = { escrituras = 0, peticiones = 0 }
	function fake:UpdateAsync(clave, cambia)
		fake.peticiones += 1
		local paso = table.remove(plan, 1) or {}
		if paso.ida then
			H.task.wait(paso.ida)
		end
		if paso.falla then
			error("DataStore: fallo simulado")
		end
		local nuevo = cambia(H.deepCopy(datos[clave]), {})
		if nuevo == nil then
			return nil
		end
		if paso.muere then
			error("DataStore: fallo al escribir")
		end
		datos[clave] = H.deepCopy(nuevo)
		fake.escrituras += 1
		if alEscribir then
			alEscribir(datos[clave])
		end
		if paso.vuelta then
			H.task.wait(paso.vuelta)
		end
		if paso.pierde then
			error("DataStore: respuesta perdida")
		end
		return H.deepCopy(nuevo)
	end
	return fake
end

-- La compra de ejemplo, con las mismas cuatro cosas que una geoda: cobro, premio, garantía y recibo.
local function comprar(op)
	return function(data)
		if data.coins < PRECIO then
			return false, "monedas", { falta = PRECIO - data.coins }
		end
		data.coins -= PRECIO
		data.stored.Minibot = (data.stored.Minibot or 0) + 1
		data.gacha.rolls += 1
		data.gacha.sinceE = 0
		data.gacha.last = { op = op, seen = false, results = { { kind = "miner", id = "Minibot" } } }
		return data.gacha.last
	end
end

-- Lo que tiene que cumplir SIEMPRE una partida, esté donde esté: o la compra entera o nada.
local function cuadra(d, inicial, donde)
	local compras, ventas = d.gacha.rolls, d.silo.sold
	H.eq(d.coins, inicial + VENTA * ventas - PRECIO * compras, (donde or "partida") .. ": monedas")
	H.eq(d.stored.Minibot or 0, compras, (donde or "partida") .. ": premios")
	H.eq(d.gacha.last ~= nil, compras > 0, (donde or "partida") .. ": recibo")
end

local USUARIO, CLAVE = 8420, "player_8420"
local function sala(o)
	o = o or {}
	local datos, plan, lista = o.datos or {}, {}, false
	local w = H.server({ name = o.name or "A", placeId = o.placeId })
	local fake = almacen(datos, plan, function(d)
		if lista and o.alEscribir then -- al abrir la sesión aún no hay nada que comprobar
			o.alEscribir(d)
		end
	end)
	w.G.game:GetService("RunService").IsStudio = function() return true end
	if not o.sinAlmacen then
		w.DS.useTestStore(fake)
	end
	if o.autoguardado then
		w.DS.start()
	end
	local p = w.newPlayer({ userId = USUARIO, position = H.Vector3.new(0, 5, 0) })
	H.run(0)
	local d = w.DS.get(p)
	assert(d, "sin partida de prueba")
	if o.monedas then
		d.coins = o.monedas
		d.gacha.sinceE = 30
	end
	lista = true
	local s = { w = w, DS = w.DS, p = p, d = d, plan = plan, datos = datos, fake = fake }
	function s.vende(n)
		d.coins += VENTA * (n or 1)
		d.silo.sold += n or 1
	end
	-- Lanza la compra y devuelve una ficha que se rellena cuando conteste.
	-- r.luego = lo que llega por alGuardar si quedó en duda; r.veces = cuántas veces ha llegado.
	function s.compra(op, cambio, asentar)
		local r = { veces = 0 }
		H.task.spawn(function()
			r.ok, r.motivo, r.extra = w.DS.confirmar(p, cambio or comprar(op), function(extra)
				r.luego = extra
				r.veces += 1
			end, asentar)
			r.lista = true
		end)
		return r
	end
	function s.guardada()
		return datos[CLAVE]
	end
	return s
end

H.case("La compra está en el almacén antes de darse por buena, y una caída justo después no la pierde", function()
	local s = sala({ monedas = 250 })
	H.eq(s.DS.save(s.p), true)
	local antes = s.fake.escrituras
	local r = s.compra("uno")
	H.eq(r.ok, true)
	H.eq(r.extra.op, "uno", "recibo")
	H.eq(s.fake.escrituras, antes + 1, "una sola escritura")
	cuadra(s.d, 250, "viva")
	H.eq(s.d.gacha.sinceE, 0)
	-- Caída: se tira el servidor sin guardar nada más. Pasada la sesión, entra en otro.
	local copia = H.deepCopy(s.datos)
	H.CLOCK.now += 181
	local b = sala({ name = "B", datos = copia })
	cuadra(b.d, 250, "tras la caída")
	H.eq(b.d.gacha.rolls, 1)
	H.eq(b.d.gacha.last.op, "uno")
	H.eq(b.d.gacha.sinceE, 0, "garantía")
end)

H.case("Si la compra se niega, falla o intenta esperar, no se toca ni se escribe nada", function()
	local s = sala({ monedas = 99 })
	local antes = H.deepCopy(s.d)
	local escritas = s.fake.escrituras
	local r = s.compra("pobre")
	H.eq(r.ok, false)
	H.eq(r.motivo, "monedas")
	H.eq(r.extra.falta, 1)
	r = s.compra("rota", function(data)
		data.coins = 0
		error("fallo a medias")
	end)
	H.eq(r.ok, false)
	H.eq(r.motivo, "error")
	r = s.compra("lenta", function(data)
		data.coins = 0
		H.task.wait(1)
		return true
	end)
	H.eq(r.ok, false)
	H.eq(r.motivo, "error")
	H.run(2)
	H.eq(s.d.coins, antes.coins)
	H.eq(s.d.gacha.rolls, 0)
	H.eq(s.d.gacha.sinceE, 30)
	H.eq(s.fake.escrituras, escritas, "sin escrituras")
	s.d.coins = 100
	H.eq(s.compra("ya").ok, true, "y después se puede comprar")
end)

H.case("Tres fallos seguidos: se devuelve solo lo cobrado y se conserva la venta que entró mientras", function()
	local s = sala({ monedas = 250 })
	table.insert(s.plan, { ida = .5, falla = true })
	table.insert(s.plan, { ida = .5, falla = true })
	table.insert(s.plan, { ida = .5, falla = true })
	local r = s.compra("cae")
	H.eq(r.lista, nil, "aún guardando")
	H.eq(s.d.coins, 150, "el dinero queda apartado mientras se guarda")
	H.eq(s.d.gacha.rolls, 0, "el premio no entra hasta estar guardado")
	s.vende(3)
	s.d.backpackCount += 5
	H.run(6)
	H.eq(r.lista, true)
	H.eq(r.ok, false)
	H.eq(r.motivo, "guardado")
	H.eq(s.d.coins, 250 + 3 * VENTA)
	H.eq(s.d.backpackCount, 5, "la mochila no se revierte")
	H.eq(s.d.gacha.sinceE, 30, "la garantía vuelve a su sitio")
	cuadra(s.d, 250)
	-- La misma operación otra vez, con el almacén ya bien.
	r = s.compra("cae")
	H.eq(r.ok, true)
	H.eq(s.d.gacha.rolls, 1)
	cuadra(s.d, 250)
	cuadra(s.guardada(), 250, "almacén")
end)

H.case("Escrita pero sin respuesta: el reintento no cobra dos veces ni da otro premio", function()
	local s = sala({ monedas = 500 })
	table.insert(s.plan, { pierde = true })
	local r = s.compra("perdida")
	H.run(2)
	H.eq(r.ok, true)
	H.eq(s.d.gacha.rolls, 1)
	cuadra(s.d, 500)
	cuadra(s.guardada(), 500, "almacén")
	H.eq(s.guardada().coins, 400)
end)

-- Los tres casos de Codex (25-12, 05:50), con sus mismas cuentas: 1 compra de 100.
H.case("Resultado incierto: escrita sin respuesta y dos reintentos fallidos. Ni se da por hecha ni se deshace", function()
	for _, cae in { true, false } do
		local mayor = 0
		local s = sala({ monedas = 500, alEscribir = function(d)
			cuadra(d, 500, "almacén")
			H.truthy(d.gacha.rolls >= mayor, "lo que ya estaba escrito no se pisa")
			mayor = d.gacha.rolls
		end })
		for _, paso in { { pierde = true }, { falla = true }, { falla = true } } do
			table.insert(s.plan, paso)
		end
		local r = s.compra("duda")
		H.run(3.5)
		H.eq(r.ok, false)
		H.eq(r.motivo, "incierto")
		H.eq(r.extra.op, "duda", "dice cuál es")
		H.eq(s.d.coins, 400, "el dinero sigue apartado")
		H.eq(s.d.gacha.rolls, 0, "el premio aún no se da por hecho")
		H.eq(r.veces, 0)
		if cae then -- caída antes de cualquier otro guardado: vuelve entera
			local copia = H.deepCopy(s.datos)
			H.CLOCK.now += 181
			local b = sala({ name = "B", datos = copia })
			H.eq(b.d.coins, 400)
			H.eq(b.d.stored.Minibot, 1)
			H.eq(b.d.gacha.last.op, "duda")
		else -- sigue: se resuelve sola, una vez, y repetir la op no cobra
			H.run(6)
			H.eq(r.veces, 1)
			H.eq(r.luego.op, "duda")
			H.eq(s.d.gacha.rolls, 1)
			cuadra(s.d, 500)
			H.run(120)
			H.eq(r.veces, 1, "una sola vez")
			H.eq(s.d.gacha.rolls, 1)
		end
	end
end)

H.case("Resultado incierto que en realidad no se escribió: la caída no cobra, y si sigue se completa", function()
	for _, cae in { true, false } do
		local s = sala({ monedas = 500 })
		s.DS.save(s.p)
		for _ = 1, 3 do
			table.insert(s.plan, { muere = true })
		end
		local r = s.compra("nada")
		H.run(3.5)
		H.eq(r.motivo, "incierto")
		if cae then
			local copia = H.deepCopy(s.datos)
			H.CLOCK.now += 181
			local b = sala({ name = "B", datos = copia })
			H.eq(b.d.coins, 500)
			H.eq(b.d.gacha.rolls, 0)
		else
			-- Otra compra resuelve primero la que estaba en duda.
			local otra = s.compra("otra")
			H.run(1)
			H.eq(r.veces, 1)
			H.eq(otra.ok, true)
			H.eq(s.d.gacha.rolls, 2)
			cuadra(s.d, 500)
			cuadra(s.guardada(), 500, "almacén")
		end
	end
end)

H.case("Quien compra puede cambiar el recibo que recibe: ni lo guardado ni el aviso posterior se enteran", function()
	for _, duda in { true, false } do
		local s = sala({ monedas = 500 })
		if duda then
			for _ = 1, 3 do table.insert(s.plan, { muere = true }) end
		end
		local dentro
		local r = s.compra("buena", function(data)
			local extra = comprar("buena")(data)
			dentro = data.gacha.last -- el mismo papel que se va a guardar
			return extra
		end)
		H.run(3.5)
		H.eq(r.motivo, if duda then "incierto" else nil)
		r.extra.op = "cambiada"
		dentro.op = "cambiada"
		H.run(10)
		H.eq(s.d.gacha.last.op, "buena", "la partida")
		H.eq(s.DS.save(s.p) and s.guardada().gacha.last.op, "buena", "el almacén")
		if duda then H.eq(r.luego.op, "buena", "el aviso") end
	end
end)

H.case("En duda y el jugador se va: la salida se la lleva entera", function()
	local s = sala({ monedas = 500, alEscribir = function(d) cuadra(d, 500, "almacén") end })
	for _, paso in { { pierde = true }, { falla = true }, { muere = true } } do
		table.insert(s.plan, paso)
	end
	s.compra("me voy")
	H.run(3.5)
	table.insert(s.plan, { falla = true })
	H.task.spawn(function() s.w.removePlayer(s.p) end)
	H.run(5)
	H.eq(s.guardada().session, nil)
	H.eq(s.guardada().gacha.rolls, 1)
	cuadra(s.guardada(), 500, "almacén")
end)

H.case("Mientras se guarda no se adelanta ni el premio ni la garantía", function()
	local s = sala({ monedas = 500 })
	s.d.geodas.sinMeca = 4
	table.insert(s.plan, { ida = 2, vuelta = 2 })
	local r = s.compra("mira", function(data)
		data.geodas.sinMeca = 0
		data.tickets = 3
		return comprar("mira")(data)
	end)
	for _ = 1, 3 do
		H.eq(s.d.gacha.sinceE, 30, "épico")
		H.eq(s.d.geodas.sinMeca, 4, "meca")
		H.eq(s.d.tickets, 0)
		H.eq(s.d.gacha.rolls, 0)
		H.eq(s.d.coins, 400, "solo se aparta lo que se gasta")
		H.run(1)
	end
	H.run(3)
	H.eq(r.ok, true)
	H.eq(s.d.gacha.sinceE, 0)
	H.eq(s.d.geodas.sinMeca, 0)
	H.eq(s.d.tickets, 3)
end)

H.case("Fuera de Studio, sin almacén no se abre la partida ni se vende nada", function()
	local w = H.server({ name = "Sin", studio = false, noDataStore = true })
	local p = w.newPlayer({ userId = USUARIO })
	H.run(0)
	H.eq(w.DS.get(p), nil, "no juega sin guardado")
	H.eq(#w.kicked, 1)
	local ok, motivo = w.DS.confirmar(p, comprar("x"))
	H.eq(ok, false)
	H.eq(motivo, "cerrado")
end)

H.case("Algo nuevo que entra por dos sitios a la vez cuenta las dos veces (mineral, robot repetido)", function()
	for _, existia in { false, true } do
		local s = sala({ monedas = 0 })
		if existia then
			s.d.backpack["Oro@1"] = { id = "Oro", normal = 1, shiny = 0, value = 1 }
			s.d.backpackCount = 1
			s.d.stored.Topo = 1
		end
		local antes = s.d.backpackCount
		local function mete(data)
			local ficha = data.backpack["Oro@1"] or { id = "Oro", normal = 0, shiny = 0, value = 1 }
			data.backpack["Oro@1"] = ficha
			ficha.normal += 1
			data.backpackCount += 1
			data.stored.Topo = (data.stored.Topo or 0) + 1
		end
		table.insert(s.plan, { ida = 1, vuelta = 1 })
		local r = s.compra("dos", function(data)
			mete(data)
			return true
		end)
		H.run(.5)
		mete(s.d)
		H.run(3)
		H.eq(r.ok, true)
		for donde, d in { viva = s.d, almacen = s.DS.save(s.p) and s.guardada() } do
			H.eq(d.backpackCount, antes + 2, donde)
			H.eq(d.backpack["Oro@1"].normal, antes + 2, donde .. ": la ficha y la cuenta coinciden")
			H.eq(d.backpack["Oro@1"].value, 1, donde .. ": lo que vale no se suma")
			H.eq(d.stored.Topo, antes + 2, donde)
		end
	end
end)

H.case("Escritura lenta: una segunda compra espera su turno fuera, y no se gasta dos veces lo mismo", function()
	local s = sala({ monedas = 150, alEscribir = function(d) cuadra(d, 150, "almacén") end })
	table.insert(s.plan, { ida = 4, vuelta = 4 })
	local a = s.compra("a")
	H.run(1)
	local b = s.compra("b")
	H.eq(b.ok, false)
	H.eq(b.motivo, "ocupado")
	H.eq(s.d.coins, 50, "apartado")
	H.run(8)
	H.eq(a.ok, true)
	H.eq(s.d.gacha.rolls, 1)
	local c = s.compra("c")
	H.eq(c.motivo, "monedas")
	cuadra(s.d, 150)
end)

H.case("Una compra que llega con un autoguardado a medias va detrás y no se pierde", function()
	local s = sala({ monedas = 250, alEscribir = function(d) cuadra(d, 250, "almacén") end })
	-- El autoguardado ya ha mandado la partida SIN la compra y tarda en contestar.
	table.insert(s.plan, { vuelta = 5 })
	local guardado
	H.task.spawn(function() guardado = s.DS.save(s.p) end)
	local r = s.compra("detras")
	H.eq(r.lista, nil)
	H.eq(s.guardada().gacha.rolls, 0)
	H.run(6)
	H.eq(guardado, true)
	H.eq(r.ok, true)
	H.eq(s.guardada().gacha.rolls, 1, "la compra se escribe después")
	cuadra(s.d, 250)
end)

H.case("Si el autoguardado que iba delante ya se la lleva, no hace falta escribir otra vez", function()
	local s = sala({ monedas = 250, alEscribir = function(d) cuadra(d, 250, "almacén") end })
	table.insert(s.plan, { ida = 3 })
	H.task.spawn(function() s.DS.save(s.p) end)
	local antes = s.fake.escrituras
	local r = s.compra("dentro")
	H.run(4)
	H.eq(r.ok, true)
	H.eq(s.fake.escrituras, antes + 1, "una sola escritura para los dos")
	H.eq(s.guardada().gacha.rolls, 1)
	cuadra(s.d, 250)
end)

H.case("Irse en plena compra: se guarda la compra, luego la salida, y se suelta la sesión", function()
	local s = sala({ monedas = 250, alEscribir = function(d) cuadra(d, 250, "almacén") end })
	table.insert(s.plan, { ida = 2, vuelta = 2 })
	local r = s.compra("saliendo")
	H.run(1)
	H.task.spawn(function() s.w.removePlayer(s.p) end)
	H.eq(s.compra("tarde").motivo, "cerrado", "ya no se puede comprar")
	H.run(8)
	H.eq(r.ok, true)
	H.eq(s.guardada().gacha.rolls, 1)
	H.eq(s.guardada().session, nil, "sesión suelta")
	H.eq(s.DS.get(s.p), nil)
	local b = sala({ name = "B", datos = s.datos })
	cuadra(b.d, 250, "al volver")
	H.eq(b.d.gacha.last.op, "saliendo")
end)

H.case("Con el viaje ya guardado no se compra; si el viaje falla, se vuelve a poder", function()
	local s = sala({ monedas = 250 })
	local id = s.DS.prepareTeleport(s.p)
	H.truthy(id)
	local r = s.compra("viaje")
	H.eq(r.ok, false)
	H.eq(r.motivo, "cerrado")
	H.eq(s.d.coins, 250)
	H.eq(s.guardada().saveId, id)
	s.DS.cancelTeleport(s.p)
	H.eq(s.compra("vuelve").ok, true)
	cuadra(s.d, 250)
	-- Y al revés: el viaje que llega con una compra a medias espera a que esté guardada.
	table.insert(s.plan, { ida = 2 })
	r = s.compra("a medias")
	local viaje
	H.task.spawn(function() viaje = s.DS.prepareTeleport(s.p) end)
	H.eq(s.compra("otra").motivo, "cerrado")
	H.run(4)
	H.eq(r.ok, true)
	H.eq(s.guardada().saveId, viaje, "el destino espera al guardado que ya lleva la compra")
	H.eq(s.guardada().gacha.rolls, 2)
	cuadra(s.guardada(), 250, "almacén")
end)

H.case("Un viaje que falla con la respuesta perdida no echa al jugador de su propia partida", function()
	local s = sala({ monedas = 500 })
	table.insert(s.plan, { pierde = true }) -- la salida se escribió, nadie contestó y los otros cuatro intentos fallan
	for _ = 1, 4 do
		table.insert(s.plan, { muere = true })
	end
	local id
	H.task.spawn(function() id = s.DS.prepareTeleport(s.p) end)
	H.run(12)
	H.eq(id, nil, "el viaje no sale")
	s.DS.cancelTeleport(s.p)
	H.eq(s.guardada().session, nil)
	H.eq(s.compra("sigue").ok, true)
	H.eq(#s.w.kicked, 0)
	cuadra(s.guardada(), 500, "almacén")
end)

H.case("Si otro servidor tiene la partida, aquí no se vende nada", function()
	local s = sala({ monedas = 250 })
	s.DS.save(s.p)
	s.datos[CLAVE].session = { id = "otro", t = H.time() }
	local r = s.compra("robada")
	H.run(1)
	H.eq(r.ok, false)
	H.eq(r.motivo, "cerrado")
	cuadra(s.d, 250)
	H.eq(s.datos[CLAVE].gacha.rolls, 0)
	H.eq(s.compra("otra").motivo, "cerrado")
end)

H.case("Asentar: en cada copia que se escribe y en la partida viva; si falla, la compra vale igual", function()
	-- Un premio por llegar a dos robots: no se puede decidir en la compra, porque el otro llega mientras se guarda.
	local veces = 0
	local function asentar(d)
		veces += 1
		if (d.stored.Minibot or 0) + (d.miners.Minibot or 0) >= 2 and d.tuercas == 0 then d.tuercas = 50 end
	end
	for _, salida in { "sale", "viaja", "sigue" } do
		local s = sala({ monedas = 1000 })
		s.d.miners, s.d.tuercas = {}, 0
		for _, paso in { { pierde = true }, { falla = true }, { falla = true } } do table.insert(s.plan, paso) end
		s.compra("duda", nil, asentar)
		H.run(.5)
		s.d.miners.Minibot = 1
		H.run(3)
		H.eq(s.d.tuercas, 0, "en duda, en la partida no ha entrado nada")
		H.eq(s.guardada().tuercas, 0, "cuando se escribió solo había uno")
		if salida == "sale" then
			s.w.leave(s.p)
			H.run(1)
		elseif salida == "viaja" then
			H.truthy(s.DS.prepareTeleport(s.p))
		else
			H.run(9)
			H.eq(s.d.tuercas, 50)
		end
		H.eq(s.guardada().tuercas, 50, salida .. ": en lo escrito ya está")
		H.eq(s.guardada().stored.Minibot, 1, salida)
	end
	local s = sala({ monedas = 1000 })
	veces = 0
	H.eq(s.compra("falla", nil, function() veces += 1 error("fallo simulado") end).ok, true)
	H.eq(veces, 2, "la copia y la viva")
	cuadra(s.d, 1000)
	cuadra(s.guardada(), 1000, "almacén")
	-- Lo que no se compra no se asienta.
	veces = 0
	s.d.coins, s.d.silo.sold = 5, 0
	H.eq(s.compra("pobre", nil, asentar).motivo, "monedas")
	H.eq(veces, 0)
	s = sala({ monedas = 1000 })
	for _ = 1, 3 do table.insert(s.plan, { falla = true }) end
	local r = s.compra("no llega", nil, asentar)
	H.run(5)
	H.eq(r.motivo, "guardado")
	H.eq(veces, 0)
	cuadra(s.d, 1000)
end)

H.case("Libre y apartada (el relevo): con algo a medias no se aparta, y apartada no se vende nada", function()
	local s = sala({ monedas = 1000 })
	local DS, p = s.DS, s.p
	local function no(donde)
		H.eq(DS.libre(p), false, donde)
		H.eq(DS.apartar(p), false, donde)
	end
	H.eq(DS.libre(p), true)
	table.insert(s.plan, { ida = 1, vuelta = 1 })
	s.compra("lenta")
	H.run(.5)
	no("compra guardándose")
	H.run(3)
	for _, paso in { { pierde = true }, { falla = true }, { falla = true } } do table.insert(s.plan, paso) end
	local r = s.compra("duda")
	H.run(3.5)
	H.eq(r.motivo, "incierto")
	no("compra en duda")
	DS.save(p)
	H.eq(DS.apartar(p), true, "resuelta")
	no("ya apartada")
	-- Apartada: ninguna compra empieza y no se toca nada; guardar, sí.
	H.eq(s.compra("no").motivo, "ocupado")
	cuadra(s.d, 1000)
	H.eq(DS.save(p), true)
	DS.soltar(p)
	H.eq(s.compra("si").ok, true)
	-- Si se aparta mientras una compra en duda se resuelve, la que esperaba detrás tampoco entra.
	for _, paso in { { pierde = true }, { falla = true }, { falla = true }, { vuelta = 1 } } do table.insert(s.plan, paso) end
	s.compra("otra duda")
	H.run(3.5)
	r = s.compra("detras")
	H.run(.5)
	no("resolviendo")
	H.run(1)
	H.eq(r.ok, true, "y resuelta la duda, entra")
	cuadra(s.d, 1000)
	H.truthy(DS.prepareTeleport(p))
	no("de viaje")
	DS.cancelTeleport(p)
	H.eq(DS.apartar(p), true)
	s.w.leave(p)
	H.run(1)
	no("ha salido")
	cuadra(s.guardada(), 1000, "almacén")
	local b = sala({ name = "B", datos = s.datos })
	H.eq(b.DS.libre(b.p), true, "al volver, libre")
	b.datos[CLAVE].session = { id = "otro", t = H.time() }
	b.DS.save(b.p)
	H.eq(b.DS.apartar(b.p), false, "la tiene otro servidor")
end)

H.case("Cierre del servidor con una compra a medias: entra la compra y se suelta la sesión", function()
	local s = sala({ monedas = 250, autoguardado = true, alEscribir = function(d) cuadra(d, 250, "almacén") end })
	table.insert(s.plan, { ida = 1, vuelta = 1 })
	local r = s.compra("cierre")
	H.task.spawn(s.w.close)
	H.run(6)
	H.eq(r.ok, true)
	H.eq(s.guardada().gacha.rolls, 1)
	H.eq(s.guardada().session, nil)
end)

H.case("Partida local sin almacén: se compra en memoria y no se escribe", function()
	local s = sala({ monedas = 250, placeId = 0, sinAlmacen = true })
	H.truthy(s.DS.isTestSession(s.p))
	H.eq(s.compra("local").ok, true)
	cuadra(s.d, 250)
	H.eq(s.fake.escrituras, 0)
end)

H.case("Los robots que esta versión no conoce se apartan enteros y vuelven solos", function()
	local s = sala({ monedas = 0 })
	s.d.miners.MineroRetirado = 1
	s.d.stored.MineroRetirado = 2
	s.d.stored.Minibot = 1
	s.d.brainbots = { owned = { EspecialRetirado = { level = 4 } }, active = "EspecialRetirado" }
	s.w.leave(s.p)
	local b = sala({ name = "B", datos = s.datos })
	H.eq(b.d.apartado.robots.MineroRetirado, 3)
	H.eq(b.d.apartado.especiales.EspecialRetirado.level, 4)
	H.eq(b.d.stored.Minibot, 1, "los conocidos no se mueven")
	H.eq(b.d.miners.MineroRetirado, nil)
	b.w.leave(b.p)
	-- Otra reconexión no los duplica.
	local c = sala({ name = "C", datos = s.datos })
	H.eq(c.d.apartado.robots.MineroRetirado, 3)
	-- Una versión posterior los recupera: aquí se finge apartando dos que sí existen.
	c.d.apartado.robots.Minibot = 2
	c.w.leave(c.p)
	local e = sala({ name = "E", datos = s.datos })
	H.eq(e.d.stored.Minibot, 3)
	H.eq(e.d.apartado.robots.Minibot, nil)
	H.eq(e.d.apartado.robots.MineroRetirado, 3)
end)

H.case("Una partida anterior recibe las tablas nuevas y no pierde nada de lo suyo", function()
	local datos = { [CLAVE] = { coins = 1234, tickets = 7, zones = 5, saveId = 40, miners = { Minibot = 2 },
		gacha = { sinceE = 12, sinceL = 300, rolls = 88 }, daily = { day = 3, stamp = 5 } } }
	local s = sala({ datos = datos })
	H.eq(s.d.coins, 1234)
	H.eq(s.d.tickets, 7, "los vales ganados se conservan")
	H.eq(s.d.miners.Minibot, 2)
	H.eq(s.d.gacha.sinceE, 12)
	H.eq(s.d.gacha.sinceL, 300)
	H.eq(s.d.geodas.sinMeca, 0)
	H.eq(s.d.geodas.plaza, false)
	H.eq(type(s.d.geodas.mecas), "table")
	H.eq(s.d.eventos.ultimo, 0)
	H.eq(s.d.minasPrivadas.viajes, 0)
	H.eq(type(s.d.coleccion), "table")
end)

-- 400 partidas al azar: compras, ventas, autoguardados, viajes fallidos y salidas con un almacén que tarda, falla y
-- pierde respuestas. En CADA escritura y al final, la partida cuadra y nunca falta una compra ya confirmada.
H.case("400 recorridos al azar: nunca un cobro sin premio, un premio sin cobro ni una compra confirmada perdida", function()
	local azar = Random.new(251226)
	local buenas, falladas, ocupadas, perdidas, dudas = 0, 0, 0, 0, 0
	for vuelta = 1, 400 do
		H.reset()
		local inicial = azar:NextInteger(0, 6) * 60
		local confirmadas = 0
		local s
		local malo, escritas = nil, 0
		s = sala({ monedas = inicial, alEscribir = function(d)
			local ok, err = pcall(cuadra, d, inicial, "vuelta " .. vuelta .. ", almacén")
			malo = malo or (not ok and err) or (d.gacha.rolls < confirmadas and "vuelta " .. vuelta .. ": falta una compra confirmada")
				or (d.gacha.rolls < escritas and "vuelta " .. vuelta .. ": se ha pisado una compra que ya estaba escrita") or nil
			escritas = d.gacha.rolls
		end })
		for _ = 1, azar:NextInteger(0, 14) do
			local paso = { ida = azar:NextNumber(0, 2), vuelta = azar:NextNumber(0, 2) }
			local q = azar:NextNumber()
			if q < .35 then
				paso.falla = true
			elseif q < .45 then
				paso.muere = true
			elseif q < .65 then
				paso.pierde = true
				perdidas += 1
			end
			table.insert(s.plan, paso)
		end
		local viajando = false
		for n = 1, 12 do
			local q = azar:NextNumber()
			if q < .5 then
				H.task.spawn(function()
					local ok, motivo = s.DS.confirmar(s.p, comprar(vuelta .. "-" .. n), function()
						confirmadas += 1
					end)
					if ok then
						confirmadas += 1
						buenas += 1
						local g = s.guardada()
						if g.gacha.rolls < confirmadas then
							malo = malo or "vuelta " .. vuelta .. ": confirmada sin estar en el almacén"
						end
					elseif motivo == "guardado" then
						falladas += 1
					elseif motivo == "incierto" then
						dudas += 1
					elseif motivo == "ocupado" then
						ocupadas += 1
					end
				end)
			elseif q < .7 then
				s.vende(azar:NextInteger(1, 9))
			elseif q < .85 then
				H.task.spawn(s.DS.save, s.p)
			elseif not viajando then
				viajando = true
				H.task.spawn(function()
					s.DS.prepareTeleport(s.p)
					H.task.wait(.5)
					s.DS.cancelTeleport(s.p)
					viajando = false
				end)
			end
			H.run(azar:NextNumber(0, 1.5))
		end
		H.run(120)
		H.eq(malo, nil, "vuelta " .. vuelta)
		cuadra(s.d, inicial, "vuelta " .. vuelta .. ", viva")
		H.eq(s.d.gacha.rolls, confirmadas, "vuelta " .. vuelta .. ": confirmadas")
		H.eq(#s.w.kicked, 0, "vuelta " .. vuelta .. ": nadie le echa")
		table.clear(s.plan)
		s.w.leave(s.p)
		H.run(12)
		H.eq(malo, nil, "vuelta " .. vuelta)
		cuadra(s.guardada(), inicial, "vuelta " .. vuelta .. ", al salir")
		H.eq(s.guardada().gacha.rolls, confirmadas, "vuelta " .. vuelta .. ": al salir")
		H.eq(s.guardada().session, nil)
	end
	print(string.format("        %d compras buenas a la primera, %d en duda y resueltas después, %d que el almacén no recibió, %d negadas por ir de dos en dos, %d respuestas perdidas",
		buenas, dudas, falladas, ocupadas, perdidas))
	H.truthy(buenas > 300 and dudas > 20 and falladas > 3 and ocupadas > 20, "que el azar haya probado de todo")
end)

H.finish("Compras y guardado")
