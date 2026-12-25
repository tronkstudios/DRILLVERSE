-- Habilidades de la sala de práctica: comprar y equipar con el PracticaHabilidadesService y el DataService de producción.
-- El almacén de mentira puede tardar, fallar o perder la respuesta. Ningún dato real.
local CLAVE = "player_8420"

-- plan = { { ida, vuelta, falla, pierde } }: una entrada por petición al almacén (como en qa_geodas).
local function almacen(datos, plan)
	local fake = { escrituras = 0 }
	function fake:UpdateAsync(clave, cambia)
		local paso = table.remove(plan, 1) or {}
		if paso.ida then H.task.wait(paso.ida) end
		if paso.falla then error("DataStore: fallo simulado") end
		local nuevo = cambia(H.deepCopy(datos[clave]), {})
		if nuevo == nil then return nil end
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
	local w = H.server({ name = o.name or "A" })
	w.require("shared/Config/Combate").PRACTICA = o.practica ~= false
	local cfg = w.require("shared/Config/Practica")
	cfg.esProbador = function() return o.probador ~= false end
	local S = w.require("server/Services/PracticaHabilidadesService")
	S.start(w.GS, w.DS)
	local fake = almacen(datos, plan)
	w.DS.useTestStore(if o.sinAlmacen then nil else fake)
	local p = w.newPlayer({ userId = 8420, position = H.Vector3.new(-9, 5, 39) })
	H.run(1)
	local d = w.DS.get(p)
	assert(d, "sin partida de prueba")
	if o.monedas then d.coins = o.monedas end
	fake.escrituras = 0 -- la de abrir la partida no cuenta
	local s = { w = w, S = S, DS = w.DS, p = p, d = d, plan = plan, datos = datos, fake = fake, lista = w.require("shared/Config/PracticaHabilidades") }
	s.remoto = w.remotes.Request.Parent:FindFirstChild("PracticaHabilidades")
	function s.lanza(...)
		local r, args = {}, table.pack(...)
		H.task.spawn(function()
			local v = table.pack(s.remoto.OnServerInvoke(p, table.unpack(args, 1, args.n)))
			r.ok, r.texto, r.info, r.lista = v[1], v[2], v[3], true
		end)
		return r
	end
	function s.pide(...)
		local r = s.lanza(...)
		H.run(0)
		assert(r.lista, "sin respuesta")
		return r
	end
	function s.mias() return p:GetAttribute("HabilidadesMias"), p:GetAttribute("HabilidadPuesta") end
	function s.dice(mias, puesta, por)
		local a, b = s.mias()
		H.eq(a, mias, (por or "") .. " mías")
		H.eq(b, puesta, (por or "") .. " puesta")
	end
	return s
end

H.case("Una partida de antes tiene la gratis, la lleva puesta y no se le escribe nada", function()
	local s = sala()
	H.eq(s.d.habilidades, nil)
	s.dice("Quake", "Quake")
	H.eq(s.S.equipada(s.p), "Quake")
	H.truthy(s.S.tiene(s.p, "Quake") and not s.S.tiene(s.p, "Charge") and not s.S.tiene(s.p, "Inventada"))
	H.eq(s.pide("Equipar", "Quake").ok, true)
	H.eq(s.d.habilidades, nil, "llevar la que ya llevas no escribe")
end)

H.case("Comprar cobra su precio, queda guardada con el cobro y se lleva puesta. Las cinco, una tras otra", function()
	local s = sala({ monedas = 600000 })
	local queda, mias = 600000, { "Quake" }
	for _, def in s.lista.LISTA do
		if def.precio > 0 then
			local r = s.pide("Comprar", def.id, { precio = def.precio })
			queda -= def.precio
			table.insert(mias, def.id)
			H.eq(r.ok, true, def.id)
			H.eq(r.texto, nil)
			H.eq(s.d.coins, queda, def.id)
			s.dice(table.concat(mias, ","), def.id, def.id)
			local g = s.datos[CLAVE]
			H.truthy(g.coins == queda and g.habilidades.propias[def.id] == true and g.habilidades.puesta == def.id, "guardado junto: " .. def.id)
		end
	end
	H.eq(s.pide("Comprar", "Charge", { precio = 450 }).ok, false, "otra vez, no")
	H.eq(s.d.coins, queda)
end)

H.case("Dos, tres o cuatro toques seguidos cobran una vez, tarde lo que tarde el guardado", function()
	for _, tarda in { 0, 0.18, 1.5 } do
		for cuantas = 2, 4 do
			local s = sala({ monedas = 100000 })
			table.insert(s.plan, { ida = tarda, vuelta = tarda })
			local r = {}
			for i = 1, cuantas do
				r[i] = s.lanza("Comprar", "Whirl", { precio = 5500 })
				H.run(0.05)
			end
			H.run(5)
			H.eq(r[1].ok, true)
			for i = 2, cuantas do
				H.eq(r[i].ok, false)
				H.truthy(r[i].texto == nil or string.find(r[i].texto, "No la pagues otra vez", 1, true), "el toque de más no asusta")
			end
			H.eq(s.d.coins, 94500, cuantas .. " toques, " .. tarda .. " s")
			H.eq(s.fake.escrituras, 1)
			s.dice("Quake,Whirl", "Whirl")
		end
	end
end)

H.case("Sin precio, con otro precio o con cosas raras no se cobra", function()
	local s = sala({ monedas = 100000 })
	for _, visto in { false, 5500, "5500", true, { 5500 }, {}, { precio = "5500" }, { precio = 0 }, { precio = -5500 }, { precio = 0 / 0 }, { precio = 5499 }, { precio = math.huge } } do
		H.eq(s.pide("Comprar", "Whirl", visto).ok, false)
	end
	H.eq(s.pide("Comprar", "Whirl").ok, false)
	local r = s.pide("Comprar", "Whirl", { precio = 5000 })
	H.eq(r.info.motivo, "precio")
	H.eq(r.info.precio, 5500)
	H.truthy(string.find(r.texto, "El precio ha cambiado", 1, true))
	for _, id in { "Nada", "", "propias", "BB_Jazz", 3, {}, false } do
		H.eq(s.pide("Comprar", id, { precio = 0 }).ok, false)
		H.eq(s.pide("Equipar", id).ok, false)
	end
	for _, accion in { "comprar", "Regalar", 1, {}, false } do
		H.eq(s.pide(accion, "Whirl", { precio = 5500 }).ok, false)
	end
	H.eq(s.d.coins, 100000)
	H.eq(s.d.habilidades, nil)
	H.eq(s.fake.escrituras, 0)
	H.eq(s.pide("Equipar", "Whirl").ok, false, "no se equipa lo que no es tuyo")
	s.dice("Quake", "Quake")
end)

H.case("Sin monedas dice cuántas faltan; con las justas, compra", function()
	local s = sala({ monedas = 430 })
	local r = s.pide("Comprar", "Charge", { precio = 450 })
	H.eq(r.ok, false)
	H.eq(r.texto, "Te faltan 20 monedas")
	H.eq(r.info.falta, 20)
	H.eq(s.d.coins, 430)
	s.d.coins = 450
	H.eq(s.pide("Comprar", "Charge", { precio = 450 }).ok, true)
	H.eq(s.d.coins, 0)
end)

H.case("Si no se puede guardar, no se cobra ni se da, y se puede repetir", function()
	local s = sala({ monedas = 1000 })
	for _ = 1, 3 do table.insert(s.plan, { falla = true }) end
	local r = s.lanza("Comprar", "Charge", { precio = 450 })
	H.run(30)
	H.eq(r.ok, false)
	H.eq(r.texto, "No se ha podido guardar. No has pagado nada: prueba otra vez")
	H.eq(s.d.coins, 1000)
	s.dice("Quake", "Quake")
	r = s.lanza("Comprar", "Charge", { precio = 450 })
	H.run(5)
	H.eq(r.ok, true)
	H.eq(s.d.coins, 550)
end)

H.case("Con la partida ocupada (un relevo a medio escribir) no se cobra, y se puede repetir", function()
	local s = sala({ monedas = 1000 })
	local confirmar = s.DS.confirmar
	s.DS.confirmar = function() return false, "ocupado" end
	local r = s.pide("Comprar", "Charge", { precio = 450 })
	s.DS.confirmar = confirmar
	H.eq(r.ok, false)
	H.eq(r.texto, "Se está guardando tu partida. No has pagado nada: prueba otra vez")
	H.eq(r.info.motivo, "ocupado")
	H.eq(s.d.coins, 1000)
	s.dice("Quake", "Quake")
	r = s.lanza("Comprar", "Charge", { precio = 450 })
	H.run(5)
	H.eq(r.ok, true)
	H.eq(s.d.coins, 550)
	s.dice("Quake,Charge", "Charge")
end)

H.case("Si se pierde la respuesta, insistir no cobra otra vez y la habilidad entra al confirmarse", function()
	local s = sala({ monedas = 100000 })
	for _ = 1, 3 do table.insert(s.plan, { pierde = true }) end
	local r = s.lanza("Comprar", "Charge", { precio = 450 })
	local vueltas = 0
	while not r.lista and vueltas < 200 do H.run(0.1) vueltas += 1 end
	H.eq(r.ok, false)
	H.eq(r.info.motivo, "incierto")
	H.truthy(string.find(r.texto, "No la pagues otra vez", 1, true))
	H.eq(s.d.coins, 99550, "lo cobrado queda apartado")
	s.dice("Quake", "Quake", "aún no")
	for _, id in { "Charge", "Whirl" } do
		local otra = s.pide("Comprar", id, { precio = s.lista.porId[id].precio })
		H.eq(otra.ok, false)
		H.truthy(string.find(otra.texto, "No la pagues otra vez", 1, true), id)
	end
	H.eq(s.d.coins, 99550)
	H.run(60)
	s.dice("Quake,Charge", "Charge", "al confirmarse")
	H.eq(s.d.coins, 99550, "una sola vez")
	H.eq(s.datos[CLAVE].coins, 99550)
	H.eq(s.pide("Comprar", "Whirl", { precio = 5500 }).ok, true, "y se puede comprar otra")
	H.eq(s.d.coins, 94050)
end)

H.case("Dos habilidades a la vez: una se compra, la otra espera. Lo que ganas mientras tanto se queda", function()
	local s = sala({ monedas = 40000 })
	table.insert(s.plan, { ida = 1, vuelta = 1 })
	local a = s.lanza("Comprar", "Chain", { precio = 27000 })
	H.run(0.2)
	local b = s.pide("Comprar", "Whirl", { precio = 5500 })
	H.eq(b.ok, false)
	H.eq(b.texto, "Espera: se está guardando otra compra")
	s.d.coins += 777 -- venden los robots
	H.eq(s.pide("Equipar", "Quake").ok, true, "equipar mientras tanto no estorba")
	H.run(5)
	H.eq(a.ok, true)
	H.eq(s.d.coins, 40000 - 27000 + 777)
	s.dice("Quake,Chain", "Chain")
end)

H.case("Al volver a entrar sigue todo, y lo que esta versión no conoce no se pierde", function()
	local datos = {}
	local s = sala({ monedas = 100000, datos = datos })
	H.eq(s.pide("Comprar", "Charge", { precio = 450 }).ok, true)
	H.eq(s.pide("Comprar", "Whirl", { precio = 5500 }).ok, true)
	H.eq(s.pide("Equipar", "Charge").ok, true)
	H.eq(s.d.coins, 94050, "equipar es gratis")
	H.eq(s.DS.save(s.p), true)
	local g = datos[CLAVE]
	g.session = nil
	g.habilidades.propias.DelFuturo = true
	s = sala({ name = "B", datos = datos })
	s.dice("Quake,Charge,Whirl", "Charge", "otro servidor")
	H.eq(s.d.coins, 94050)
	H.eq(s.pide("Comprar", "Chain", { precio = 27000 }).ok, true)
	H.eq(datos[CLAVE].habilidades.propias.DelFuturo, true)
	-- Fichas estropeadas o a medias: se juega igual y se puede comprar.
	for _, rara in { "x", 7, {}, { propias = "x" }, { puesta = "Giga" }, { propias = { Giga = "sí" }, puesta = "Giga" }, { propias = {}, puesta = 4 } } do
		datos[CLAVE].session, datos[CLAVE].coins, datos[CLAVE].habilidades = nil, 1000, H.deepCopy(rara)
		s = sala({ name = "C", datos = datos })
		s.dice("Quake", "Quake", "ficha rara")
		H.eq(s.pide("Comprar", "Charge", { precio = 450 }).ok, true)
		s.dice("Quake,Charge", "Charge", "ficha rara, después")
		H.eq(s.d.coins, 550)
	end
end)

H.case("Solo para quien prueba, y con la práctica apagada no existe", function()
	local s = sala({ probador = false, monedas = 100000 })
	H.eq(s.pide("Comprar", "Charge", { precio = 450 }).ok, false)
	H.eq(s.pide("Equipar", "Quake").ok, false)
	H.eq(s.d.coins, 100000)
	H.eq(s.mias(), nil)
	s = sala({ practica = false })
	H.eq(s.remoto, nil)
	H.eq(s.mias(), nil)
	H.eq(s.S.equipada(s.p), "Quake")
	H.eq(s.S.tiene(s.p, "Quake"), false)
end)

H.case("En Play, sin guardado, se compra y se equipa igual: dura lo que la prueba", function()
	local s = sala({ sinAlmacen = true, monedas = 6000 })
	H.eq(s.DS.isTestSession(s.p), true)
	local a, b = s.lanza("Comprar", "Whirl", { precio = 5500 }), s.lanza("Comprar", "Whirl", { precio = 5500 })
	H.run(1)
	H.eq(a.ok, true)
	H.eq(b.ok, false)
	H.eq(s.d.coins, 500)
	s.dice("Quake,Whirl", "Whirl")
	H.eq(s.pide("Equipar", "Quake").ok, true)
	s.dice("Quake,Whirl", "Quake")
	H.eq(s.fake.escrituras, 0)
end)

H.case("De viaje ni se compra ni se cambia", function()
	local s = sala({ monedas = 100000 })
	H.eq(s.pide("Comprar", "Charge", { precio = 450 }).ok, true)
	H.truthy(s.DS.prepareTeleport(s.p))
	local r = s.pide("Comprar", "Whirl", { precio = 5500 })
	H.eq(r.ok, false)
	H.eq(r.texto, "Ahora no se puede: espera a llegar")
	H.eq(s.pide("Equipar", "Quake").ok, false)
	H.eq(s.d.coins, 99550)
	s.dice("Quake,Charge", "Charge")
end)

H.finish("Habilidades de práctica")
