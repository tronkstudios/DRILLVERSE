-- Geodas: sorteo, garantías, compra segura y recuperación, con el GachaService y el DataService de producción y
-- MissionService real. El almacén de mentira puede tardar, fallar o perder la respuesta. Ningún dato real.
local CLAVE = "player_8420"

-- plan = { { ida, vuelta, falla, muere, pierde } }: una entrada por petición al almacén (ver qa_guardado).
local function almacen(datos, plan)
	local fake = { escrituras = 0 }
	function fake:UpdateAsync(clave, cambia)
		local paso = table.remove(plan, 1) or {}
		if paso.ida then H.task.wait(paso.ida) end
		if paso.falla then error("DataStore: fallo simulado") end
		local nuevo = cambia(H.deepCopy(datos[clave]), {})
		if nuevo == nil then return nil end
		if paso.muere then error("DataStore: fallo al escribir") end
		datos[clave] = H.deepCopy(nuevo)
		fake.escrituras += 1
		if paso.vuelta then H.task.wait(paso.vuelta) end
		if paso.pierde then error("DataStore: respuesta perdida") end
		return H.deepCopy(nuevo)
	end
	return fake
end

local function sala(o)
	o = o or {}
	local datos, plan = o.datos or {}, {}
	local w = H.server({ name = o.name or "A", realMissions = true })
	w.Missions.start(w.GS)
	local G = w.require("server/Services/GachaService")
	G.start(w.GS)
	local fake = almacen(datos, plan)
	w.DS.useTestStore(fake)
	local p = w.newPlayer({ userId = 8420, position = H.Vector3.new(-9, 5, 39) })
	H.run(0)
	local d = w.DS.get(p)
	assert(d, "sin partida de prueba")
	if not o.datos then
		d.zones, d.coins, d.tickets = o.zona or 1, o.monedas or 0, o.vales or 0
	end
	local s = { w = w, G = G, DS = w.DS, p = p, d = d, plan = plan, datos = datos, fake = fake,
		cfg = w.require("shared/Config/Gacha"), mecas = w.require("shared/Config/GeodaMecas"), miners = w.require("shared/Config/Miners") }
	local remoto = w.remotes.Request.Parent:FindFirstChild("Gacha")
	-- Lanza la petición como el cliente; la ficha se rellena cuando conteste.
	function s.lanza(accion, arg)
		local r = {}
		H.task.spawn(function()
			local v = table.pack(remoto.OnServerInvoke(p, accion, arg))
			r.ok, r.texto, r.info, r.lista = v[1], v[2], v[3], true
		end)
		return r
	end
	function s.pide(accion, arg)
		local r = s.lanza(accion, arg)
		H.run(0)
		assert(r.lista, "sin respuesta de Gacha")
		return r
	end
	function s.estado()
		return s.pide("Info").info.estado
	end
	function s.arg(op, vale, coleccion)
		local e = s.estado()
		coleccion = coleccion or 1
		return { op = op, capsule = coleccion, count = 1, tickets = vale == true, precio = e.precio, firma = e.firmas[coleccion] }
	end
	function s.abre(op, vale, coleccion)
		return s.pide("Roll", s.arg(op, vale, coleccion))
	end
	local original = G.geodeRoll
	-- tipo = número que decide robot o meca (menos de 1 = meca); robot = el que elige el robot.
	function s.elige(tipo, robot)
		G.geodeRoll = function(data, draft, coleccion, luck)
			local n = 0
			return original(data, draft, coleccion, luck, {
				NextNumber = function(_, a, b)
					assert(a == 0 and b == 100)
					n += 1
					return if n == 1 then tipo else robot or 0
				end,
				NextInteger = function(_, a, b) assert(a == 1 and b >= a) return a end,
			})
		end
	end
	return s
end

local function robots(d)
	local n = 0
	for _, lista in { d.miners, d.stored } do
		for _, cuantos in lista do n += cuantos end
	end
	return n
end

------------------------------------------------------------------ PROBABILIDADES
H.case("Las 10.000 centésimas: 100 mecas y 9.900 robots, y dentro de los robots la tabla exacta de rarezas", function()
	local s = sala({ zona = 2 })
	local function tira(a, b)
		local n = 0
		return s.G.geodeRoll(s.d, { gacha = table.clone(s.d.gacha), geodas = H.deepCopy(s.d.geodas) }, 1, 1, {
			NextNumber = function() n += 1 return if n == 1 then a else b end, NextInteger = function(_, x) return x end })
	end
	local tipos, rarezas = { meca = 0, miner = 0 }, { C = 0, PC = 0, R = 0, E = 0, L = 0, M = 0 }
	for i = 0, 9999 do
		tipos[tira(i / 100, 0).kind] += 1
		rarezas[tira(50, i / 100 + 1e-9).rarity] += 1
	end
	H.eq(tipos.meca, 100)
	H.eq(tipos.miner, 9900)
	for clave, cuantos in { C = 5000, PC = 3000, R = 1400, E = 490, L = 100, M = 10 } do
		H.near(rarezas[clave], cuantos, 1, clave)
	end
	H.eq(s.d.gacha.rolls, 0, "sortear sobre una copia no toca la partida")
end)

H.case("Lo que enseña la ventana suma 100 en cualquier situación, garantías incluidas", function()
	local s = sala({ zona = 12 })
	for _, luck in { 1, 1.3, 8 } do
		for _, E in { 0, 48, 49, 200 } do
			for _, L in { 0, 398, 399 } do
				for _, M in { 0, 48, 49, 80 } do
					for coleccion = 1, 3 do
						s.d.gacha.sinceE, s.d.gacha.sinceL, s.d.geodas.sinMeca = E, L, M
						local g = s.cfg.geode(s.d, coleccion, luck)
						local suma = 0
						for _, n in g.odds do suma += n end
						H.near(g.miner + g.meca, 100, 1e-9)
						H.near(suma, g.miner, 1e-6, "rarezas")
						if g.forced then H.eq(g.miner, 100, "garantía de robot") end
						if g.seguro then H.eq(g.meca, 100, "meca seguro") end
						H.truthy(g.faltan >= 1 and g.faltan <= 50)
					end
				end
			end
		end
	end
end)

H.case("El meca es seguro a la geoda 50, uno distinto cada vez, y con la colección completa deja de contar", function()
	local s = sala({ zona = 1 })
	s.elige(99.99, 0)
	for vuelta = 1, 3 do
		s.d.geodas.sinMeca = 48
		H.eq(s.estado().geodes[1].seguro, false)
		s.d.tickets = 2
		local r = s.abre("casi" .. vuelta, true)
		H.eq(r.info.recibo.results[1].kind, "miner", "a la 49 aún no")
		s.pide("Seen", "casi" .. vuelta)
		H.eq(s.estado().geodes[1].seguro, true)
		H.eq(s.estado().geodes[1].meca, 100)
		r = s.abre("seguro" .. vuelta, true)
		H.eq(r.info.recibo.results[1].kind, "meca")
		H.eq(r.info.recibo.results[1].seguro, true)
		H.eq(s.d.geodas.sinMeca, 0)
		s.pide("Seen", "seguro" .. vuelta)
	end
	local e = s.estado()
	H.eq(e.geodes[1].propios, 3)
	H.eq(#e.geodes[1].mecas, 0)
	H.eq(e.geodes[1].meca, 0, "ya los tiene todos: siempre robot")
	H.eq(e.geodes[1].miner, 100)
	H.eq(#s.mecas.quedan(s.d, 2), 2, "las otras colecciones siguen")
	s.elige(0, 0)
	s.d.tickets = 1
	H.eq(s.abre("sin meca", true).info.recibo.results[1].kind, "miner")
	H.eq(s.d.geodas.sinMeca, 0, "el contador no avanza si no puede salir")
end)

H.case("Dos garantías a la vez: sale el robot prometido y el meca seguro espera a la siguiente", function()
	for _, caso in { { "E", 49, 0 }, { "L", 10, 399 }, { "L", 49, 399 } } do
		local s = sala({ zona = 1, vales = 3 })
		s.d.gacha.sinceE, s.d.gacha.sinceL, s.d.geodas.sinMeca = caso[2], caso[3], 49
		s.elige(0, 0)
		local e = s.estado()
		H.eq(e.geodes[1].forced, caso[1])
		H.eq(e.geodes[1].seguro, false)
		H.eq(e.geodes[1].miner, 100)
		local r = s.abre("robot", true).info.recibo.results[1]
		H.eq(r.kind, "miner")
		H.eq(r.forced, caso[1])
		H.truthy(s.miners.RARITY[r.rarity].order >= s.miners.RARITY[caso[1]].order, "rareza prometida")
		H.eq(s.d.geodas.sinMeca, 49, "el contador del meca no se pierde")
		H.eq(s.d.gacha.sinceE, 0)
		s.pide("Seen", "robot")
		local antesE, antesL = s.d.gacha.sinceE, s.d.gacha.sinceL
		H.eq(s.estado().geodes[1].seguro, true)
		H.eq(s.abre("meca", true).info.recibo.results[1].kind, "meca")
		H.eq(s.d.gacha.sinceE, antesE, "un meca no mueve los contadores de los robots")
		H.eq(s.d.gacha.sinceL, antesL)
	end
end)

H.case("Épico, legendario y meca a punto a la vez: uno por geoda, en ese orden, y el meca no se da por seguro antes", function()
	local s = sala({ zona = 1, vales = 3 })
	s.d.gacha.sinceE, s.d.gacha.sinceL, s.d.geodas.sinMeca = 49, 398, 49
	s.elige(0, 0)
	for i, caso in { { "E", "miner" }, { "L", "miner" }, { nil, "meca" } } do
		caso = if i == 3 then { false, "meca" } else caso
		local g = s.estado().geodes[1]
		H.eq(g.forced or false, caso[1], "reserva de la geoda " .. i)
		H.eq(g.seguro, i == 3, "meca seguro solo en la tercera")
		H.eq(g.meca, if i == 3 then 100 else 0)
		H.eq(g.faltan, 1, "sigue faltando un intento")
		local r = s.abre("orden" .. i, true).info.recibo.results[1]
		H.eq(r.kind, caso[2])
		H.eq(r.forced or false, caso[1])
		H.eq(s.d.geodas.sinMeca, if i == 3 then 0 else 49)
		s.pide("Seen", "orden" .. i)
	end
end)

H.case("A la 400 toca legendario o mejor: 99,9 % y 0,1 % de mítico, y cualquiera de los dos pone las dos cuentas a cero", function()
	for _, caso in { { 0, "L" }, { 99.95, "M" } } do
		local s = sala({ zona = 1, vales = 1 })
		s.d.gacha.sinceE, s.d.gacha.sinceL = 20, 399
		s.elige(50, caso[1])
		local g = s.estado().geodes[1]
		H.eq(g.forced, "L")
		H.near(g.odds.L, 99.9, 1e-6)
		H.near(g.odds.M, 0.1, 1e-6)
		H.eq(s.abre("cuatrocientas", true).info.recibo.results[1].rarity, caso[2])
		H.eq(s.d.gacha.sinceE, 0)
		H.eq(s.d.gacha.sinceL, 0)
	end
end)

H.case("60.000 geodas de verdad: siempre hay premio, ninguna garantía se pasa y cada meca sale una vez", function()
	local s = sala({ zona = 12 })
	local azar = Random.new(2512)
	local d, sinE, sinL, sinM, total, vistos = s.d, 0, 0, 0, 0, {}
	local rarezas = { C = 0, PC = 0, R = 0, E = 0, L = 0, M = 0 }
	local peorE, peorL, peorM = 0, 0, 0
	for i = 1, 60000 do
		if i % 3000 == 0 then -- otra partida: vuelve a poder salir todo
			d.geodas.mecas, vistos, d.miners, d.stored = {}, {}, {}, {}
		end
		local coleccion = i % 3 + 1
		local puede = #s.mecas.quedan(d, coleccion) > 0
		local r = s.G.geodeRoll(d, d, coleccion, 1, azar)
		total += 1
		if r.kind == "meca" then
			H.eq(vistos[r.id], nil, "repetido")
			H.eq(s.mecas.porId[r.id].coleccion, coleccion)
			vistos[r.id], d.geodas.mecas[r.id], sinM = true, true, 0
		else
			H.truthy(s.miners.byId[r.id], "robot real")
			rarezas[r.rarity] += 1
			local orden = s.miners.RARITY[r.rarity].order
			sinE = if orden >= s.miners.RARITY.E.order then 0 else sinE + 1
			sinL = if orden >= s.miners.RARITY.L.order then 0 else sinL + 1
			if puede and not r.forced then sinM += 1 end
			peorE, peorL, peorM = math.max(peorE, sinE), math.max(peorL, sinL), math.max(peorM, sinM)
		end
	end
	H.eq(d.gacha.rolls, total)
	H.truthy(peorE <= 49 and peorL <= 399 and peorM <= 49, "garantías: " .. peorE .. ", " .. peorL .. ", " .. peorM)
	print(string.format("        peor racha: %d sin épico, %d sin legendario, %d sin meca. C %d, PC %d, R %d, E %d, L %d, M %d",
		peorE, peorL, peorM, rarezas.C, rarezas.PC, rarezas.R, rarezas.E, rarezas.L, rarezas.M))
end)

------------------------------------------------------------------ PRECIO
H.case("El precio es el de la zona, igual para todos: no mira el saldo ni las horas", function()
	local s = sala({ zona = 1 })
	for zona, precio in { 420, 4000, 11500, 32000, 90000, 255000, 700000, 1800000, 5000000, 14000000, 40000000, 110000000 } do
		s.d.zones = zona
		for _, saldo in { 0, 1e9 } do
			s.d.coins, s.d.lifetimeEarned = saldo, saldo
			local e = s.estado()
			H.eq(e.precio, precio)
			H.eq(e.precioNormal, precio)
			H.eq(e.etapa, zona)
			H.eq(e.precioSiguiente, s.cfg.PRECIOS[zona + 1])
		end
	end
end)

H.case("Con el dinero justo se compra; con una moneda menos, no, y dice cuánto falta", function()
	local s = sala({ zona = 1, monedas = 419 })
	local r = s.abre("pobre")
	H.eq(r.ok, false)
	H.eq(r.info.motivo, "monedas")
	H.eq(r.info.falta, 1)
	H.eq(s.d.coins, 419)
	H.eq(s.d.gacha.rolls, 0)
	s.d.coins = 420
	r = s.abre("justo")
	H.eq(r.ok, true)
	H.eq(s.d.coins, 0)
	H.eq(r.info.recibo.pagado, 420)
	H.eq(r.info.estado.coins, 0)
	H.eq(robots(s.d) + #s.mecas.quedan(s.d, 1), 4, "un premio: robot o meca")
end)

H.case("Una petición vieja o mal hecha no cobra nada", function()
	local s = sala({ zona = 1, monedas = 5000, vales = 2 })
	local buena = s.arg("buena")
	for nombre, cambio in {
		precio = { precio = 419 }, sinPrecio = { precio = false }, texto = { precio = "420" }, firma = { firma = "otra" }, sinFirma = { firma = false },
		diez = { count = 10 }, cero = { count = 0 }, coleccion = { capsule = 99 }, media = { capsule = 1.5 }, coleccionTexto = { capsule = "1" },
		opVacia = { op = "" }, opLarga = { op = string.rep("x", 49) }, opNumero = { op = 7 },
		valeTexto = { tickets = "false" }, valeNumero = { tickets = 0 },
	} do
		local a = table.clone(buena)
		for k, v in cambio do a[k] = v end
		local r = s.pide("Roll", a)
		H.eq(r.ok, false, nombre)
		H.truthy(type(r.texto) == "string" and #r.texto > 0 and r.info.motivo and r.info.estado, nombre .. ": explica por qué")
	end
	H.eq(s.pide("Roll", nil).ok, false)
	H.eq(s.pide("Roll", "hola").ok, false)
	H.eq(s.pide("NoExiste").ok, false)
	local r = s.abre("cerrada", false, 2)
	H.eq(r.info.motivo, "region")
	H.eq(s.d.coins, 5000)
	H.eq(s.d.tickets, 2)
	H.eq(s.d.gacha.rolls, 0)
	-- Cambia de zona entre que mira y pulsa: precio nuevo y nada cobrado.
	s.d.zones, s.d.coins = 2, 9000
	r = s.pide("Roll", buena)
	H.eq(r.info.motivo, "precio")
	H.eq(r.info.precio, 4000)
	H.eq(r.info.estado.precio, 4000)
	H.eq(s.d.coins, 9000)
	-- Cambian las probabilidades (entra una garantía): se vuelven a enseñar.
	local antes = s.arg("oferta")
	s.d.gacha.sinceE = 49
	r = s.pide("Roll", antes)
	H.eq(r.info.motivo, "oferta")
	H.eq(s.d.coins, 9000)
	H.eq(s.abre("bien").ok, true)
end)

------------------------------------------------------------------ ENTREGA
H.case("La primera pagada con monedas trae una plaza para siempre, y el robot entra a trabajar; con vale no", function()
	local s = sala({ zona = 1, monedas = 2000, vales = 1 })
	local huecos = s.w.Formulas.mineSlots(s.d)
	s.d.miners.Minibot = huecos -- equipo lleno
	s.elige(50, 0)
	H.eq(s.estado().plaza, true)
	local r = s.abre("vale", true).info.recibo
	H.eq(r.plaza, false)
	H.eq(r.results[1].where, "stored")
	H.eq(s.w.Formulas.mineSlots(s.d), huecos)
	s.pide("Seen", "vale")
	r = s.abre("monedas").info.recibo
	H.eq(r.plaza, true)
	H.eq(r.results[1].where, "miners", "cabe en la plaza nueva")
	H.eq(s.w.Formulas.mineSlots(s.d), huecos + 1)
	H.eq(s.estado().plaza, false)
	s.pide("Seen", "monedas")
	r = s.abre("otra").info.recibo
	H.eq(r.plaza, false, "solo la primera")
	H.eq(s.w.Formulas.mineSlots(s.d), huecos + 1)
	H.eq(r.results[1].where, "stored")
end)

H.case("Con el equipo lleno el repetido es otro robot de verdad y espera en el almacén", function()
	local s = sala({ zona = 1, vales = 3 })
	s.d.miners.Minibot = s.w.Formulas.mineSlots(s.d)
	s.elige(50, 0)
	local antes = robots(s.d)
	local a = s.abre("a", true).info.recibo.results[1]
	s.pide("Seen", "a")
	local b = s.abre("b", true).info.recibo.results[1]
	H.eq(a.id, b.id)
	H.eq(robots(s.d), antes + 2)
	H.eq(b.where, "stored")
	H.eq(b.new, false)
	H.eq(b.cuantos, a.cuantos + 1)
	H.truthy(b.minuto > 0, "monedas por minuto")
end)

H.case("Un meca de geoda no sube ningún nivel ni toca los mecas del hangar", function()
	local s = sala({ zona = 1, monedas = 420 })
	s.elige(0)
	local antes = H.deepCopy(s.d)
	local r = s.abre("meca").info
	H.eq(r.recibo.results[1].kind, "meca")
	H.near(r.recibo.results[1].chance, 1 / 3, 1e-9)
	H.eq(s.d.geodas.mecas[r.recibo.results[1].id], true)
	H.eq(robots(s.d), robots(antes))
	local distintos = {}
	local function igual(a, b)
		if type(a) ~= "table" or type(b) ~= "table" then return a == b end
		for k, v in a do if not igual(v, b[k]) then return false end end
		for k in b do if a[k] == nil then return false end end
		return true
	end
	for clave, valor in s.d do
		if not igual(valor, antes[clave]) then distintos[clave] = true end
	end
	for _, clave in { "coins", "gacha", "geodas", "mine", "xp", "saveId", "session", "quests", "level" } do distintos[clave] = nil end
	distintos.pve, distintos.brainbots = nil, nil -- PveFormulas.ensure les pone sus valores de fábrica al mirar
	H.eq(next(distintos), nil, "solo cambia lo de la geoda")
	H.eq(s.p:GetAttribute("MecasGeoda"), r.recibo.results[1].id)
	H.eq(#H.sent("GachaAnnounce"), 1, "se anuncia a todos")
end)

H.case("La décima especie paga su premio del Robodéx en la misma compra, una vez", function()
	local s = sala({ zona = 1, vales = 1 })
	s.elige(50, 0)
	for i = 1, 9 do s.d.dex["Relleno" .. i] = true end
	local tuercas = s.d.tuercas
	local r = s.abre("decima", true)
	H.eq(r.info.recibo.results[1].new, true)
	H.eq(s.d.dexClaimed, 1)
	H.eq(s.d.tuercas, tuercas + 40)
	H.eq(s.d.tickets, 1, "gasta uno y gana uno")
	H.eq(s.datos[CLAVE].dexClaimed, 1, "y ya está guardado")
	H.eq(#s.cfg.cobrarDex(s.d), 0, "repetir no da nada")
end)

------------------------------------------------------------------ COMPRA SEGURA
H.case("La misma pulsación repetida devuelve el mismo premio y cobra una vez, antes y después de verlo", function()
	local s = sala({ zona = 1, monedas = 2000 })
	local arg = s.arg("uno")
	local a = s.pide("Roll", arg)
	H.eq(a.ok, true)
	local b = s.pide("Roll", arg)
	H.eq(b.ok, true)
	H.eq(b.info.recibo.results[1].id, a.info.recibo.results[1].id)
	H.eq(s.d.coins, 1580)
	H.eq(s.d.gacha.rolls, 1)
	H.eq(s.abre("dos").info.motivo, "pendiente", "primero hay que ver el premio")
	H.eq(s.pide("Seen", "otra").ok, false)
	H.eq(s.pide("Seen", "uno").ok, true)
	H.eq(s.pide("Seen", "uno").ok, false)
	H.eq(s.pide("Roll", arg).ok, true)
	H.eq(s.d.gacha.rolls, 1)
	H.eq(s.estado().pending, nil)
	H.eq(s.abre("dos").ok, true)
	s.pide("Seen", "dos")
	-- La primera petición, que llega tardísimo, después de otra compra: ni cobra ni da nada.
	H.eq(s.pide("Roll", arg).ok, false)
	H.eq(s.d.coins, 1160)
	H.eq(s.d.gacha.rolls, 2)
end)

H.case("Dos ventanas a la vez con el almacén lento: la misma op espera y comparte premio; otra op se niega", function()
	local s = sala({ zona = 1, monedas = 2000 })
	local arg, otra = s.arg("a la vez"), s.arg("distinta")
	table.insert(s.plan, { ida = 2, vuelta = 2 })
	local a, b, c = s.lanza("Roll", arg), s.lanza("Roll", arg), s.lanza("Roll", otra)
	H.run(1)
	H.eq(a.lista, nil)
	H.eq(b.lista, nil)
	H.eq(c.ok, false)
	H.eq(c.info.motivo, "ocupado")
	H.eq(s.pide("Info").ok, true, "la ventana sigue pudiendo mirar")
	H.run(4)
	H.eq(a.ok, true)
	H.eq(b.ok, true)
	H.eq(b.info.recibo.op, "a la vez")
	H.eq(a.info.recibo.results[1].id, b.info.recibo.results[1].id)
	H.eq(s.d.coins, 1580)
	H.eq(s.d.gacha.rolls, 1)
end)

local function premios(s, d) -- robots más mecas de la colección 1
	return robots(d) + 3 - #s.mecas.quedan(d, 1)
end

H.case("Si el almacén no llega a recibirla no se cobra nada, y la misma pulsación se puede repetir", function()
	local s = sala({ zona = 1, monedas = 420 })
	s.d.gacha.sinceE, s.d.geodas.sinMeca = 20, 30
	local arg = s.arg("cae")
	for _ = 1, 3 do table.insert(s.plan, { falla = true }) end
	local r = s.lanza("Roll", arg)
	H.run(4)
	H.eq(r.ok, false)
	H.eq(r.info.motivo, "guardado")
	H.eq(r.info.estado.guardando, nil)
	H.eq(s.d.coins, 420)
	H.eq(s.d.gacha.rolls, 0)
	H.eq(s.d.gacha.sinceE, 20)
	H.eq(s.d.geodas.sinMeca, 30)
	H.eq(premios(s, s.d), 0)
	H.eq(s.d.geodas.plaza, false)
	r = s.pide("Roll", arg)
	H.eq(r.ok, true)
	H.eq(s.d.coins, 0)
	H.eq(s.d.gacha.rolls, 1)
	H.eq(premios(s, s.d), 1, "un solo premio")
	H.eq(s.d.mine.ExtraSlots, 1, "una sola plaza")
end)

H.case("En duda: se avisa, no se cobra otra vez, se resuelve sola y sale como premio sin abrir", function()
	local s = sala({ zona = 1, monedas = 2000 })
	local arg = s.arg("duda")
	for _, paso in { { pierde = true }, { falla = true }, { falla = true }, { falla = true }, { falla = true }, { falla = true } } do
		table.insert(s.plan, paso)
	end
	local r = s.lanza("Roll", arg)
	H.run(3.5)
	H.eq(r.ok, false)
	H.eq(r.info.motivo, "incierto")
	H.eq(r.info.estado.guardando.op, "duda")
	H.eq(r.info.estado.coins, 1580, "lo pagado sigue apartado")
	H.eq(s.d.gacha.rolls, 0)
	H.eq(#H.sent("GachaAnnounce") + #H.sent("GachaResult"), 0, "nada de premios antes de tiempo")
	-- Con el almacén aún mal, ni la misma pulsación ni otra cobran nada.
	local otra = s.lanza("Roll", s.arg("otra"))
	H.run(4)
	H.eq(otra.ok, false)
	H.eq(otra.info.motivo, "incierto")
	H.eq(s.d.coins, 1580)
	-- Vuelve el almacén.
	H.run(20)
	H.eq(s.d.gacha.rolls, 1)
	H.eq(s.d.coins, 1580)
	H.eq(premios(s, s.d), 1)
	local e = s.estado()
	H.eq(e.guardando, nil)
	H.eq(e.pending.op, "duda")
	H.eq(s.p:GetAttribute("GeodasAbiertas"), 1, "el cliente se entera")
	local xp = s.d.xp
	r = s.pide("Roll", arg)
	H.eq(r.ok, true)
	H.eq(r.info.recibo.op, "duda")
	H.eq(s.d.coins, 1580)
	H.eq(s.d.xp, xp, "la experiencia, una vez")
	H.eq(s.abre("nueva").info.motivo, "pendiente")
	H.eq(s.pide("Seen", "duda").ok, true)
	H.eq(s.abre("nueva").ok, true)
	H.eq(s.d.coins, 1160)
end)

H.case("En duda y repite la misma pulsación con el almacén ya bien: recibe ese premio en el acto", function()
	local s = sala({ zona = 1, monedas = 2000 })
	local arg = s.arg("repite")
	for _ = 1, 3 do table.insert(s.plan, { muere = true }) end
	local r = s.lanza("Roll", arg)
	H.run(3.5)
	H.eq(r.info.motivo, "incierto")
	r = s.pide("Roll", arg)
	H.eq(r.ok, true)
	H.eq(r.info.recibo.op, "repite")
	H.eq(r.info.estado.guardando, nil)
	H.eq(s.d.coins, 1580)
	H.eq(s.d.gacha.rolls, 1)
	H.eq(premios(s, s.d), 1)
	H.eq(s.d.xp > 0 or s.d.level > 1, true, "con su experiencia")
	H.run(60)
	H.eq(s.d.gacha.rolls, 1)
	H.eq(s.d.coins, 1580)
end)

H.case("En duda y cae el servidor: vuelve con el premio o con las monedas, nunca sin nada", function()
	for _, escrita in { true, false } do
		local s = sala({ zona = 1, monedas = 1000 })
		s.DS.save(s.p)
		for _, paso in { if escrita then { pierde = true } else { muere = true }, { falla = true }, { muere = true } } do
			table.insert(s.plan, paso)
		end
		local r = s.lanza("Roll", s.arg("apagon"))
		H.run(3.5)
		H.eq(r.info.motivo, "incierto")
		local copia = H.deepCopy(s.datos)
		H.CLOCK.now += 181
		local b = sala({ name = "B", datos = copia })
		H.eq(b.d.coins, if escrita then 580 else 1000)
		H.eq(premios(b, b.d), if escrita then 1 else 0)
		H.eq(b.estado().pending ~= nil, escrita)
	end
end)

H.case("Si el equipo se llena mientras se guarda, el robot nuevo espera en el almacén y el recibo lo dice", function()
	local s = sala({ zona = 1, vales = 1 })
	s.elige(50, 0)
	table.insert(s.plan, { ida = 1, vuelta = 1 })
	local r = s.lanza("Roll", s.arg("lleno", true))
	H.run(.5)
	s.d.miners.Minibot = s.w.Formulas.mineSlots(s.d)
	H.run(3)
	H.eq(r.ok, true)
	H.eq(r.info.recibo.results[1].where, "stored")
	H.eq(s.d.gacha.last.results[1].where, "stored")
	H.eq(s.w.Formulas.minerCount(s.d), s.w.Formulas.mineSlots(s.d))
	H.eq(s.d.stored[r.info.recibo.results[1].id], 1)
end)

H.case("Caída del servidor justo al comprar: al volver está el mismo premio, sin ver, y no se cobra otra vez", function()
	local s = sala({ zona = 1, monedas = 1000 })
	local arg = s.arg("caida")
	local premio = s.pide("Roll", arg).info.recibo
	local copia = H.deepCopy(s.datos)
	H.CLOCK.now += 181
	local b = sala({ name = "B", datos = copia })
	H.eq(b.d.coins, 580)
	H.eq(b.d.gacha.rolls, 1)
	local e = b.estado()
	H.eq(e.pending.op, "caida")
	H.eq(e.pending.results[1].id, premio.results[1].id)
	H.eq(b.pide("Roll", arg).ok, true, "repetir la misma op tras la caída")
	H.eq(b.d.coins, 580)
	H.eq(robots(b.d) + (3 - #b.mecas.quedan(b.d, 1)), 1)
	H.eq(b.pide("Seen", "caida").ok, true)
	H.eq(b.estado().pending, nil)
	b.w.leave(b.p)
	local c = sala({ name = "C", datos = copia })
	H.eq(c.estado().pending, nil, "ya se había visto")
	H.eq(c.d.coins, 580)
end)

H.case("Desconectarse a mitad de la apertura no pierde ni repite nada", function()
	local s = sala({ zona = 1, monedas = 1000 })
	table.insert(s.plan, { ida = 2, vuelta = 2 })
	local r = s.lanza("Roll", s.arg("corte"))
	H.run(1)
	H.task.spawn(function() s.w.removePlayer(s.p) end)
	H.run(10)
	H.eq(r.ok, true)
	H.eq(s.datos[CLAVE].session, nil)
	local b = sala({ name = "B", datos = s.datos })
	H.eq(b.d.coins, 580)
	H.eq(b.d.gacha.rolls, 1)
	H.eq(b.estado().pending.op, "corte")
	H.eq(robots(b.d) + (3 - #b.mecas.quedan(b.d, 1)), 1)
end)

H.case("Viajando no se vende: se niega sin cobrar", function()
	local s = sala({ zona = 1, monedas = 1000 })
	local arg = s.arg("viaje")
	H.truthy(s.DS.prepareTeleport(s.p))
	local r = s.pide("Roll", arg)
	H.eq(r.ok, false)
	H.eq(r.info.motivo, "cerrado")
	H.eq(s.d.coins, 1000)
	H.eq(s.d.gacha.rolls, 0)
end)

------------------------------------------------------------------ VALES
H.case("Dos horas conectado sin hacer nada: ningún vale. Los ya ganados siguen valiendo", function()
	local s = sala({ zona = 1, vales = 7 })
	H.eq(s.pide("Daily").ok, false)
	H.run(7200)
	H.eq(s.d.tickets, 7)
	H.eq(s.d.playSeconds, 0)
	local r = s.abre("vale", true)
	H.eq(r.ok, true)
	H.eq(r.info.recibo.vale, true)
	H.eq(r.info.recibo.pagado, 0)
	H.eq(s.d.tickets, 6)
	H.eq(s.d.coins, 0)
	s.d.tickets = 0
	s.pide("Seen", "vale")
	H.eq(s.abre("sin", true).info.motivo, "vales")
end)

H.case("Con el interruptor encendido vuelven los vales de antes: uno cada 15 minutos y uno al día", function()
	local s = sala({ zona = 1, vales = 7 })
	s.cfg.VALE_CADA_MINUTOS, s.cfg.VALE_DIARIO_HORAS = 15, 20
	H.run(7200 + 4)
	local vales, hechos = s.d.tickets, s.d.playSeconds
	s.cfg.VALE_CADA_MINUTOS, s.cfg.VALE_DIARIO_HORAS = 0, 0
	H.eq(vales, 7 + 8 + 1, "ocho en dos horas y el del día")
	H.truthy(hechos >= 0 and hechos < 900, "no se pierde lo que va corriendo")
	H.run(3600)
	H.eq(s.d.tickets, vales, "apagado, no cae ninguno")
end)

------------------------------------------------------------------ PARTIDAS ANTERIORES
H.case("Un premio antiguo sin ver (60 segundos, ayudante o id retirado) se puede recuperar y luego comprar", function()
	for _, premio in { { kind = "boost", id = "speed", seconds = 60, chance = 32 }, { kind = "combat", id = "Pumpum", chance = 1, new = true },
		{ kind = "miner", id = "RobotRetirado", rarity = "R", chance = 2 } } do
		local s = sala({ zona = 1, monedas = 420 })
		s.d.gacha.last = { op = "vieja", capsule = 1, results = { premio }, seen = false }
		H.eq(s.estado().pending.results[1].id, premio.id)
		H.eq(s.abre("nueva").info.motivo, "pendiente")
		H.eq(s.d.coins, 420)
		H.eq(s.pide("Seen", "vieja").ok, true)
		H.eq(s.abre("nueva").ok, true)
	end
end)

H.case("Los atributos del jugador siguen al precio, los vales y las geodas", function()
	local s = sala({ zona = 1, monedas = 420, vales = 2 })
	H.run(2.1)
	H.eq(s.p:GetAttribute("GeodaPrecio"), 420)
	H.eq(s.p:GetAttribute("GeodaVales"), 2)
	H.eq(s.p:GetAttribute("MecasGeoda"), "")
	s.elige(50, 0)
	s.abre("a", true)
	H.eq(s.p:GetAttribute("GeodaVales"), 1)
	H.eq(s.p:GetAttribute("GeodasAbiertas"), 1)
	s.d.zones = 3
	H.run(2.1)
	H.eq(s.p:GetAttribute("GeodaPrecio"), 11500)
end)

H.finish("Geodas")
