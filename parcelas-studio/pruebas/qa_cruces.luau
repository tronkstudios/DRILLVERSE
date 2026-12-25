-- LO QUE SE CRUZA CON UNA GEODA A MEDIO GUARDAR (josemi, 25-12, 08:10): la caja del día 7, un robot comprado y el relevo.
-- El mismo hito del Robodéx se cobraba dos veces, y 110 millones apartados volvían a la era nueva. GachaService,
-- DataService, MissionService, LegacyService, PremiosService y GameService de verdad; el almacén de mentira tarda, falla o
-- pierde la respuesta. Ningún dato real.
local V = H.Vector3
CF.Lerp = function(_, b) return b end
local CLAVE = "player_8422"
local AHORA = 20800 * 86400 + 40000

-- plan = { { ida, vuelta, falla, muere, pierde } }: una entrada por petición al almacén (ver qa_guardado).
local escrituras, deMas = 0, {} -- de toda la prueba: partidas escritas, y las que llevaban más robots que huecos
local function almacen(datos, plan, F)
	local fake = {}
	function fake:UpdateAsync(clave, cambia)
		local paso = table.remove(plan, 1) or {}
		if paso.ida then H.task.wait(paso.ida) end
		if paso.falla then error("DataStore: fallo simulado") end
		local nuevo = cambia(H.deepCopy(datos[clave]), {})
		if nuevo == nil then return nil end
		if paso.muere then error("DataStore: fallo al escribir") end
		if nuevo.saveId and nuevo.saveId > (datos[clave] and datos[clave].saveId or 0) then
			escrituras += 1
			if F.minerCount(nuevo) > F.mineSlots(nuevo) then table.insert(deMas, F.minerCount(nuevo) .. " robots en " .. F.mineSlots(nuevo)) end
		end
		datos[clave] = H.deepCopy(nuevo)
		if paso.vuelta then H.task.wait(paso.vuelta) end
		if paso.pierde then error("DataStore: respuesta perdida") end
		return H.deepCopy(nuevo)
	end
	return fake
end

local function modelo(id)
	local model = Instance.new("Model")
	model.Name = id
	local root = Instance.new("Part", model)
	root.Name = "Root"
	root.CFrame = CFrame.new(0, 0, 0)
	model.PrimaryPart = root
	return model
end

-- o = { datos, name, prep(d, s), ahora }. La casilla que toca es la del día 7: su caja da el robot s.caja.
local function sala(o)
	o = o or {}
	local datos, plan = o.datos or {}, {}
	-- Los robots no venden solos: así las monedas se pueden contar una a una.
	local ventas
	local quietos = setmetatable({ start = function() end }, { __index = function(_, k) return ventas[k] end })
	local w = H.server({ name = o.name or "A", realMissions = true, extraStubs = { ["server/Services/VentaRobotsService"] = quietos, ["shared/Models"] = {
		drillTool = function(def)
			local tool = Instance.new("Tool")
			tool.Name = def.name
			tool:SetAttribute("DrillId", def.id)
			return tool
		end,
		applySkin = function() end, miner = modelo, isFlyer = function() return false end, rewrite = function() end,
		MINER_HEIGHT = setmetatable({}, { __index = function() return 1.5 end }),
	} } })
	w.STUBS["server/Services/VentaRobotsService"] = nil
	ventas = w.require("server/Services/VentaRobotsService")
	w.STUBS["server/Services/VentaRobotsService"] = quietos
	local mapa = w.STUBS["server/Services/MapService"]
	mapa.fieldAt, mapa.fields, mapa.PLOT_FLOOR = function() return nil end, {}, 0.6
	w.STUBS["server/Services/PlotService"].get = function() return nil end
	local remotos = w.remotes.Request.Parent
	H.Instance.new("RemoteEvent", remotos).Name = "Reveal"
	-- De MinerService solo hace falta lo que hace al cambiar los robots (mover los modelos tarda y aquí no se mira).
	w.GS.MinersChanged:Connect(function(jugador)
		w.Missions.apuntar(jugador, w.DS.get(jugador))
	end)
	w.Missions.start(w.GS)
	local Legacy, Premios, G = w.require("server/Services/LegacyService"), w.require("server/Services/PremiosService"), w.require("server/Services/GachaService")
	G.start(w.GS) -- el mismo orden que init.server.luau: lo que hace Geodas al entrar va antes de contar la ausencia
	Legacy.start(w.GS)
	Premios.now = function() return o.ahora or AHORA end
	Premios.start(w.GS)
	w.DS.useTestStore(almacen(datos, plan, w.Formulas))
	local s = { w = w, DS = w.DS, plan = plan, datos = datos, F = w.Formulas, Legacy = Legacy, miners = w.require("shared/Config/Miners"), cfg = w.require("shared/Config/Gacha") }
	local p = w.newPlayer({ userId = 8422, position = V.new(0, 5, 80) })
	rawset(p, "LoadCharacter", function() end)
	H.run(0)
	local d = w.DS.get(p)
	assert(d, "sin partida de prueba")
	s.p, s.d = p, d
	-- Tres especies distintas: la de la geoda, la de la caja y una que se vende en la tienda.
	local libres = {}
	for _, def in s.miners.list do
		if def.currency ~= "robux" and not def.mutation and def.id ~= "Minibot" then
			if not s.tienda and s.F.minerForSale(d, def) then s.tienda = def.id else table.insert(libres, def.id) end
		end
	end
	s.geoda, s.caja = libres[1], libres[2]
	if not o.datos then
		d.quests.Bujia = { step = 30, progress = 0 }
		d.drill, d.miners, d.mine.Slots, d.coins, d.tickets = 2, { Minibot = 1 }, 5, 0, 1
		d.premios = { deposito = 0, cobrados = 6, ultimo = w.require("shared/Config/Enganche").today(AHORA) - 1, mega = w.require("shared/Config/Enganche").today(AHORA), visto = AHORA }
		if o.prep then o.prep(d, s) end
	end
	H.run(3)
	local function remoto(nombre)
		return function(...)
			local r, args = {}, table.pack(...)
			H.task.spawn(function()
				local v = table.pack(remotos:FindFirstChild(nombre).OnServerInvoke(p, table.unpack(args, 1, args.n)))
				r.ok, r.texto, r.info, r.lista = v[1], v[2], v[3], true
			end)
			return r
		end
	end
	s.gacha, s.premios, s.estirpe, s.pide = remoto("Gacha"), remoto("Premios"), remoto("Legacy"), remoto("Request")
	w.Missions.rollCrate = function() return s.caja end
	G.geodeRoll = function(_, draft)
		draft.gacha.rolls += 1
		return { kind = "miner", id = s.geoda, rarity = s.miners.byId[s.geoda].rarity, chance = 1 }
	end
	function s.arg(op, coleccion, monedas)
		local r = s.gacha("Info")
		H.run(0)
		local e = r.info.estado
		return { op = op, capsule = coleccion or 1, count = 1, tickets = not monedas, precio = e.precio, firma = e.firmas[coleccion or 1] }
	end
	function s.abre(op, ...) return s.gacha("Roll", s.arg(op, ...)) end
	function s.compra() return s.pide("BuyMiner", s.tienda, { precio = s.F.minerPrice(s.miners.byId[s.tienda], d) }) end
	function s.releva(reliquia) return s.estirpe("Pass", { heir = 1, piece = 1, relic = reliquia }) end
	return s
end

-- Robodéx con n especies de verdad y sus premios cobrados, sin las tres de la prueba.
local function fichas(n)
	return function(d, s)
		d.dex = { Minibot = true }
		for _, def in s.miners.list do
			if s.F.dexCount(d) >= n then break end
			if def.id ~= s.geoda and def.id ~= s.caja and def.id ~= s.tienda then d.dex[def.id] = true end
		end
		assert(s.F.dexCount(d) == n, "faltan especies")
		d.dexClaimed = n // 10
		d.coins = 1e6
	end
end
local function robots(d)
	local n = 0
	for _, lista in { d.miners, d.stored } do for _, cuantos in lista do n += cuantos end end
	return n
end
-- Lo que no puede depender del orden en que lleguen las cosas.
local function cuentas(s, d)
	return { tuercas = d.tuercas, vales = d.tickets, huecos = d.questSlots, premios = d.dexClaimed, fichas = s.F.dexCount(d), robots = robots(d), monedas = d.coins }
end
local function iguales(a, b, donde)
	for clave, valor in b do H.eq(a[clave], valor, donde .. ": " .. clave) end
end
local function sale(s)
	s.w.leave(s.p)
	H.run(9)
	H.eq(s.DS.get(s.p), nil, "ha salido")
	H.eq(s.datos[CLAVE].session, nil, "sesión suelta")
	H.truthy(s.F.minerCount(s.datos[CLAVE]) <= s.F.mineSlots(s.datos[CLAVE]), "un sitio por robot, también en lo guardado")
end
local VIAS = {
	["la caja del día 7"] = function(s) return s.premios("Cobrar") end,
	["un robot comprado"] = function(s) return s.compra() end,
	["el mismo robot en la caja"] = function(s) s.caja = s.geoda return s.premios("Cobrar") end,
}
local ALMACEN = {
	["antes de escribir"] = { { ida = 1, vuelta = 1 } }, ["escrita y sin contestar"] = { { vuelta = 6 } },
	["en duda, escrita"] = { { pierde = true }, { falla = true }, { falla = true } },
	["en duda, sin escribir"] = { { muere = true }, { falla = true }, { muere = true } },
	["un fallo y entra"] = { { falla = true } },
}

------------------------------------------------------------------ ROBODÉX
for via, hacer in VIAS do
	H.case("Hitos 10, 20 y 40 con una geoda a medio guardar y " .. via .. ": lo mismo que uno detrás de otro", function()
		for _, hito in { 10, 20, 40 } do
			local uno = sala({ prep = fichas(hito - 1) })
			local antes = cuentas(uno, uno.d)
			H.truthy((function() local r = uno.abre("a") H.run(0) return r.ok end)(), "geoda en serie")
			H.truthy((function() local r = hacer(uno) H.run(0) return r.ok end)(), "lo otro en serie")
			H.run(3)
			local serie, premio = cuentas(uno, uno.d), uno.cfg.dexReward(hito // 10)
			H.eq(serie.premios, hito // 10)
			H.eq(serie.huecos - antes.huecos, premio.slot or 0)
			for nombre, plan in ALMACEN do
				for _, salida in if hito == 40 then { "sigue", "se va", "se cae" } else { "sigue" } do
					local donde = string.format("%d, %s, %s", hito, nombre, salida)
					local s = sala({ prep = fichas(hito - 1) })
					s.DS.save(s.p)
					for _, paso in plan do table.insert(s.plan, table.clone(paso)) end
					local r = s.abre("a")
					H.run(if #plan == 3 then 4 else .5)
					local otro = hacer(s)
					H.run(0)
					H.truthy(otro.ok, donde .. ": la otra vía cobra")
					if salida == "se cae" then -- el servidor muere tal como está el almacén en este momento
						H.run(1.2)
						local copia = H.deepCopy(s.datos)
						H.CLOCK.now += 181
						local b = sala({ name = "B", datos = copia })
						H.eq(b.d.dexClaimed, b.F.dexCount(b.d) // 10, donde .. ": al volver, los hitos que tocan")
						local tuercas = antes.tuercas + (if b.d.dexClaimed == hito // 10 then premio.tuercas else 0)
						H.eq(b.d.tuercas, tuercas, donde .. ": y se han pagado una vez")
						continue
					end
					if salida == "se va" then
						sale(s)
						s = sala({ name = "B", datos = s.datos })
					else
						H.run(14)
						H.eq(r.lista, true, donde)
						H.truthy(s.F.minerCount(s.d) <= s.F.mineSlots(s.d), donde .. ": sitios")
					end
					iguales(cuentas(s, s.d), serie, donde)
					H.eq(s.d.gacha.last.op, "a", donde)
					sale(s)
					local c = sala({ name = "C", datos = s.datos })
					iguales(cuentas(c, c.d), serie, donde .. ", al volver a entrar")
					-- Y el hito siguiente se paga entero: antes se perdía.
					local t = c.d.tuercas
					for _, def in c.miners.list do
						if c.F.dexCount(c.d) >= hito + 10 then break end
						if not c.d.dex[def.id] then c.w.Missions.grantRobot(c.p, c.d, def.id, "quest", true) end
					end
					H.eq(c.d.tuercas - t, c.cfg.dexReward(hito // 10 + 1).tuercas, donde .. ": el hito siguiente")
				end
			end
		end
	end)
end

H.case("El hito trae un hueco y el equipo está lleno: el robot de la geoda entra a trabajar en él", function()
	local s = sala({ prep = function(d, x)
		fichas(39)(d, x)
		d.miners.Minibot = x.F.mineSlots(d)
	end })
	local r = s.abre("a")
	H.run(1)
	H.eq(r.info.recibo.results[1].where, "miners")
	H.eq(s.d.gacha.last.results[1].where, "miners")
	H.eq(s.d.miners[s.geoda], 1)
	H.eq(s.F.minerCount(s.d), s.F.mineSlots(s.d))
	-- Y si la caja se queda con ese hueco mientras se guarda, el de la geoda espera en el almacén.
	s = sala({ prep = function(d, x)
		fichas(39)(d, x)
		d.miners.Minibot = x.F.mineSlots(d)
	end })
	table.insert(s.plan, { ida = 1, vuelta = 1 })
	r = s.abre("a")
	H.run(.5)
	s.premios("Cobrar")
	H.run(4)
	H.eq(r.info.recibo.results[1].where, "stored")
	H.eq(s.d.stored[s.geoda], 1)
	H.eq(s.d.miners[s.caja], 1)
	H.eq(s.F.minerCount(s.d), s.F.mineSlots(s.d))
end)

H.case("Comprar el último sitio mientras se guarda la geoda: ni un robot de más, siga o se vaya", function()
	for _, seVa in { false, true } do
		local s = sala({ prep = function(d, x)
			fichas(5)(d, x)
			d.miners.Minibot = x.F.mineSlots(d) - 1
		end })
		table.insert(s.plan, { ida = 1, vuelta = 1 })
		s.abre("a")
		H.run(.5)
		H.truthy((function() local r = s.compra() H.run(0) return r.ok end)(), "la tienda vende")
		if seVa then
			sale(s)
			s = sala({ name = "B", datos = s.datos })
		else
			H.run(4)
		end
		H.eq(s.F.minerCount(s.d), s.F.mineSlots(s.d))
		H.eq(s.d.stored[s.geoda], 1)
		H.eq(s.d.miners[s.tienda], 1)
	end
end)

------------------------------------------------------------------ UN HUECO PARA DOS (josemi, 25-12, 08:35)
-- Lo último que se escribe puede ser la salida o un viaje: lo guardado tiene que estar ya en orden, sin esperar a otro
-- guardado. Si no, al volver trabajan dos robots en un hueco y la ausencia paga de más.
local FUERA = 1500 -- segundos fuera: con una hora se llena el depósito y uno o dos robots pagarían lo mismo
local function hueco(n)
	return function(d, s)
		fichas(n)(d, s)
		d.miners, d.mine.Slots = {}, 0
	end
end
local EQUIPOS = {
	["un hueco"] = { prep = hueco(5), huecos = 1, tuercas = 0 },
	["la primera con monedas trae su plaza"] = { prep = hueco(5), huecos = 2, tuercas = 0, monedas = true },
	["el hito 40 trae su hueco"] = { prep = hueco(39), huecos = 2, tuercas = 200 },
}
local function viaja(s, falla)
	local id
	H.task.spawn(function()
		id = s.DS.prepareTeleport(s.p)
		if falla then s.DS.cancelTeleport(s.p) end
	end)
	H.run(9)
	H.truthy(id, "viaje guardado")
end
local SALIDAS = {
	["espera"] = function() H.run(14) end,
	["guarda"] = function(s) H.run(4) s.DS.save(s.p) end,
	["se va en duda"] = function() H.run(4) end,
	["se va a mitad"] = function() end,
	["viaja en duda"] = function(s) H.run(4) viaja(s) end,
	["viaja a mitad"] = function(s) viaja(s) end,
	["el viaje falla y se va"] = function(s) viaja(s, true) end,
}
local function enOrden(s, donde)
	H.truthy(s.F.minerCount(s.d) <= s.F.mineSlots(s.d), donde .. ": sitios")
	local ultimo = s.d.gacha.last
	if ultimo then
		local lista = if ultimo.results[1].where == "miners" then s.d.miners else s.d.stored
		H.eq(lista[s.geoda], 1, donde .. ": el recibo dice dónde está")
	end
	local Enganche = s.w.require("shared/Config/Enganche")
	H.eq(s.d.premios.deposito, (Enganche.offline(s.d, FUERA)), donde .. ": la ausencia, con el equipo que cabe")
	return ultimo
end
for equipo, e in EQUIPOS do
	H.case("Geoda a medio guardar y otro robot para el mismo sitio, " .. equipo .. ": igual salga, viaje o espere", function()
		for _, nombre in { "antes de escribir", "en duda, escrita", "en duda, sin escribir" } do
			local depositos = {}
			for salida, hacer in SALIDAS do
				local donde = nombre .. ", " .. salida
				local s = sala({ prep = e.prep })
				local tuercas, precio, geoda = s.d.tuercas, s.F.minerPrice(s.miners.byId[s.tienda], s.d), s.F.capsulePrice(s.d, 1)
				s.DS.save(s.p)
				for _, paso in ALMACEN[nombre] do table.insert(s.plan, table.clone(paso)) end
				s.abre("a", nil, e.monedas)
				H.run(.5)
				local otro = s.compra()
				H.run(0)
				H.truthy(otro.ok, donde .. ": la tienda vende")
				hacer(s)
				sale(s)
				local b = sala({ name = "B", datos = s.datos, ahora = AHORA + FUERA })
				H.eq(enOrden(b, donde).op, "a", donde)
				H.eq(b.F.mineSlots(b.d), e.huecos, donde .. ": huecos")
				H.eq(robots(b.d), 2, donde .. ": ningún robot perdido")
				H.eq(b.F.minerCount(b.d), math.min(2, e.huecos), donde .. ": ningún hueco parado")
				H.eq(b.d.coins, 1e6 - precio - (if e.monedas then geoda else 0), donde .. ": monedas")
				H.eq(b.d.tickets, if e.monedas then 1 else 0, donde .. ": vales")
				H.eq(b.d.tuercas, tuercas + e.tuercas, donde .. ": tuercas")
				H.eq(b.d.geodas.plaza, e.monedas == true, donde .. ": plaza")
				H.truthy(b.d.premios.deposito > 0, donde .. ": produce")
				depositos[b.d.premios.deposito] = true
				local r = b.gacha("Info")
				H.run(0)
				H.eq(r.info.estado.pending.results[1].where, b.d.gacha.last.results[1].where, donde .. ": lo que enseña la ventana")
			end
			local distintos = 0
			for _ in depositos do distintos += 1 end
			H.eq(distintos, 1, nombre .. ": la misma ausencia salga como salga")
			-- Y si el servidor cae en cualquier momento, lo que hubiera escrito también está en orden.
			local s = sala({ prep = e.prep })
			s.DS.save(s.p)
			for _, paso in ALMACEN[nombre] do table.insert(s.plan, table.clone(paso)) end
			s.abre("a", nil, e.monedas)
			H.run(.5)
			s.compra()
			local copias = {}
			for _ = 1, 8 do
				H.run(1.3)
				table.insert(copias, H.deepCopy(s.datos))
			end
			H.CLOCK.now += 181
			for i, datos in copias do
				enOrden(sala({ name = "B", datos = datos, ahora = AHORA + FUERA }), nombre .. ", cae en " .. i)
			end
		end
	end)
end

H.case("Una partida ya guardada con un robot de más por esto: se coloca al entrar, antes de contar la ausencia; a las demás no se les toca nada", function()
	-- cambia(g, s) deja lo guardado como estaba con la versión anterior.
	local function vuelve(cambia, n)
		local s = sala({ prep = hueco(n or 5) })
		s.abre("a")
		H.run(1)
		sale(s)
		local g = s.datos[CLAVE]
		g.miners, g.stored = { [s.geoda] = 1, [s.tienda] = 1 }, {}
		g.gacha.last.results[1].where = "miners"
		cambia(g, s)
		return sala({ name = "B", datos = s.datos, ahora = AHORA + FUERA })
	end
	local b = vuelve(function() end)
	H.eq(enOrden(b, "sin ver").results[1].where, "stored")
	H.eq(b.d.miners[b.tienda], 1)
	H.eq(robots(b.d), 2)
	-- Ya vista, o con robots de más por otra cosa: su equipo se queda como estaba.
	b = vuelve(function(g) g.gacha.last.seen = true end)
	H.eq(b.F.minerCount(b.d), 2, "ya vista")
	b = vuelve(function(g) g.gacha.last = nil end)
	H.eq(b.F.minerCount(b.d), 2, "sin geoda")
	-- Con hueco de sobra, o con uno que se le devuelve o se le paga al entrar (Robodéx), tampoco se mueve nada.
	b = vuelve(function(g) g.mine.Slots = 1 end)
	H.eq(b.F.minerCount(b.d), 2, "cabe")
	b = vuelve(function(g) g.questSlots = 0 end, 39)
	H.eq(b.d.questSlots, 1)
	H.eq(b.F.minerCount(b.d), 2, "hueco del Robodéx devuelto")
	b = vuelve(function(g) g.questSlots, g.dexClaimed = 0, 3 end, 39)
	H.eq(b.d.dexClaimed, 4)
	H.eq(b.F.minerCount(b.d), 2, "hueco del Robodéx pagado al entrar")
end)

------------------------------------------------------------------ RELEVO
local function veterano(d) d.drill, d.zones, d.coins = 14, 12, 2.6e9 end
local function eraNueva(s, d, donde)
	H.eq(d.legacy.era, 1, donde .. ": era")
	H.eq(d.coins, 0, donde .. ": ninguna moneda de la era anterior")
	H.eq(d.drill, 1, donde .. ": taladro")
	H.eq(robots(d), 0, donde .. ": ningún robot sin reliquia")
end

H.case("Con una geoda de 110 millones a medio guardar no hay relevo; después sí, y a la era nueva no pasa nada", function()
	for nombre, plan in {
		["tres fallos"] = { { ida = 1, falla = true }, { falla = true }, { falla = true } }, ["tarda 6 s"] = { { vuelta = 6 } },
		["en duda, escrita"] = ALMACEN["en duda, escrita"], ["en duda, sin escribir"] = ALMACEN["en duda, sin escribir"],
	} do
		local s = sala({ prep = veterano })
		s.DS.save(s.p)
		for _, paso in plan do table.insert(s.plan, table.clone(paso)) end
		local r = s.abre("vieja", 3, true)
		H.run(.5)
		H.eq(s.d.coins, 2.6e9 - 110e6, nombre .. ": apartado")
		H.eq(s.DS.libre(s.p), false, nombre)
		if string.find(nombre, "duda") then
			H.run(3.5)
			H.eq(r.info.motivo, "incierto", nombre)
			H.eq(s.DS.libre(s.p), false, nombre .. ": sigue en duda")
		end
		local pasa = s.releva()
		H.run(0)
		H.eq(pasa.ok, false, nombre .. ": el relevo se niega")
		H.truthy(type(pasa.texto) == "string" and #pasa.texto > 10, nombre .. ": y dice por qué")
		H.eq(s.d.legacy.era, 0)
		H.eq(s.d.drill, 14)
		H.run(14)
		H.eq(s.DS.libre(s.p), true, nombre .. ": resuelta")
		local cobrada = nombre ~= "tres fallos"
		H.eq(s.d.coins, if cobrada then 2.6e9 - 110e6 else 2.6e9, nombre .. ": en su era")
		H.eq(s.d.gacha.last ~= nil, cobrada)
		pasa = s.releva()
		H.run(3)
		H.eq(pasa.ok, true, nombre .. ": ahora sí")
		eraNueva(s, s.d, nombre)
		H.run(14)
		eraNueva(s, s.d, nombre .. ", al rato")
		sale(s)
		local b = sala({ name = "B", datos = s.datos })
		eraNueva(b, b.d, nombre .. ", al volver")
	end
end)

H.case("Con el viaje preparado no hay relevo: se dice y no se pierde; si el viaje falla, se puede", function()
	local s = sala({ prep = veterano })
	H.truthy(s.DS.prepareTeleport(s.p))
	local pasa = s.releva("Minibot")
	H.run(0)
	H.eq(pasa.ok, false)
	H.truthy(type(pasa.texto) == "string" and #pasa.texto > 10)
	H.eq(s.d.legacy.era, 0)
	local b = sala({ name = "B", datos = H.deepCopy(s.datos) })
	H.eq(b.d.legacy.era, 0)
	H.eq(b.d.drill, 14)
	H.eq(b.d.coins, 2.6e9)
	s.DS.cancelTeleport(s.p)
	pasa = s.releva()
	H.run(3)
	H.eq(pasa.ok, true)
	eraNueva(s, s.d, "el viaje falló")
end)

H.case("Al revés: mientras el relevo se escribe no empieza ninguna compra, y no se cobra nada", function()
	local s = sala({ prep = veterano })
	table.insert(s.plan, { ida = 2, vuelta = 2 })
	local arg = s.arg("cruzada")
	local pasa = s.releva()
	H.run(.5)
	H.eq(pasa.lista, nil, "aún se está escribiendo")
	H.eq(s.DS.libre(s.p), false)
	local otra = s.releva()
	H.run(0)
	H.eq(otra.ok, false, "dos toques: un relevo")
	arg.firma = s.arg("cruzada").firma
	local vales = s.d.tickets
	local r = s.gacha("Roll", arg)
	H.run(0)
	H.eq(r.ok, false)
	H.eq(r.info.motivo, "ocupado")
	H.truthy(string.find(r.texto, "se está guardando tu partida", 1, true), r.texto)
	H.eq(s.d.tickets, vales, "el vale sigue ahí")
	local ok, motivo = s.DS.confirmar(s.p, function(d) d.coins += 1 end)
	H.eq(ok, false)
	H.eq(motivo, "ocupado", "tampoco el hangar")
	H.run(5)
	H.eq(pasa.ok, true)
	eraNueva(s, s.d, "relevo")
	H.eq(s.d.legacy.era, 1, "uno solo")
	H.eq(s.DS.libre(s.p), true)
	r = s.gacha("Roll", arg)
	H.run(0)
	H.eq(r.ok, true, "la misma pulsación, después: " .. tostring(r.texto))
	H.eq(s.d.tickets, vales - 1)
	H.eq(robots(s.d), 1, "el robot es de la era nueva")
	sale(s)
	local b = sala({ name = "B", datos = s.datos })
	H.eq(b.d.legacy.era, 1)
	H.eq(robots(b.d), 1)
end)

H.case("Si el relevo da un error o su guardado falla, las compras no se quedan bloqueadas", function()
	local s = sala({ prep = veterano })
	s.Legacy.onPassed = function() error("fallo simulado") end
	s.releva()
	H.run(1)
	H.eq(s.DS.libre(s.p), true)
	s = sala({ prep = veterano })
	for _ = 1, 3 do table.insert(s.plan, { falla = true }) end
	s.releva()
	H.run(5)
	H.eq(s.DS.libre(s.p), true)
	local r = s.abre("despues")
	H.run(1)
	H.eq(r.ok, true, r.texto)
	H.eq(s.datos[CLAVE].legacy.era, 1, "y la compra se lleva el relevo que faltaba por escribir")
	H.eq(robots(s.datos[CLAVE]), 1)
end)

H.case("Irse o viajar mientras el relevo se escribe: se guarda entero", function()
	for _, viaja in { false, true } do
		local s = sala({ prep = veterano })
		table.insert(s.plan, { ida = 1, vuelta = 1 })
		s.releva()
		H.run(.5)
		if viaja then
			local saveId
			H.task.spawn(function() saveId = s.DS.prepareTeleport(s.p) end)
			H.run(5)
			H.truthy(saveId, "el viaje sale")
		else
			sale(s)
		end
		H.eq(s.datos[CLAVE].legacy.era, 1)
		H.eq(s.datos[CLAVE].session, nil)
		local b = sala({ name = "B", datos = s.datos })
		eraNueva(b, b.d, if viaja then "viaje" else "salida")
	end
end)

------------------------------------------------------------------ TODO A LA VEZ
H.case("40 partidas al azar con geodas, cajas, tienda, relevos, viajes fallidos y almacén malo: cada hito una vez y ninguna moneda de más", function()
	local azar = Random.new(251208)
	local hitos, relevos, negados = 0, 0, 0
	for n = 1, 40 do
		local inicio = ({ 8, 9, 18, 19, 38, 39 })[azar:NextInteger(1, 6)]
		local s = sala({ prep = fichas(inicio) })
		local d, desde = s.d, H.mark()
		local especies = {}
		for _, def in s.miners.list do if def.currency ~= "robux" then table.insert(especies, def.id) end end
		local saldo, pagos, premiosHasta = d.coins, {}, d.dexClaimed
		for paso = 1, 14 do
			local que = azar:NextInteger(1, 6)
			for _ = 1, azar:NextInteger(0, 3) do
				table.insert(s.plan, ({ { falla = true }, { muere = true }, { pierde = true }, { ida = .7, vuelta = .7 }, { vuelta = 2 } })[azar:NextInteger(1, 5)])
			end
			s.geoda, s.caja = especies[azar:NextInteger(1, #especies)], especies[azar:NextInteger(1, #especies)]
			if que <= 2 then
				local r = s.gacha("Info")
				H.run(0)
				if not r.info.estado.pending then
					d.tickets += 1
					local arg = s.arg("n" .. n .. "-" .. paso)
					s.gacha("Roll", arg)
				else
					s.gacha("Seen", r.info.estado.pending.op)
				end
			elseif que == 3 then
				d.premios.cobrados, d.premios.ultimo = 6, d.premios.ultimo - 2
				s.premios("Cobrar")
			elseif que == 4 then
				local c = s.compra()
				H.run(0)
				if c.ok then saldo = d.coins end
			elseif que == 5 then
				d.drill = 14
				local libre = s.DS.libre(s.p)
				local r = s.releva()
				H.run(0)
				if d.drill == 1 then
					H.eq(libre, true, "solo con la partida libre")
					relevos += 1
					saldo = 0
				else
					H.eq(r.ok, false)
					negados += 1
					d.drill = 2
				end
			else
				H.task.spawn(function() if s.DS.prepareTeleport(s.p) then s.DS.cancelTeleport(s.p) end end)
			end
			H.run(azar:NextNumber(0, 2.5))
		end
		table.clear(s.plan)
		H.run(45)
		H.eq(s.DS.libre(s.p), true, n .. ": nada a medias")
		H.eq(d.dexClaimed, s.F.dexCount(d) // 10, n .. ": hitos")
		for _, aviso in H.sent("Notify", s.p, desde) do
			local cual = tostring(aviso[1]):match("^Robodéx: (%d+) robots")
			if cual then
				H.eq(pagos[cual], nil, n .. ": hito repetido " .. cual)
				pagos[cual] = true
				hitos += 1
			end
		end
		local contados = 0
		for _ in pagos do contados += 1 end
		H.eq(contados, d.dexClaimed - premiosHasta, n .. ": cada hito avisa una vez")
		H.eq(d.coins, saldo, n .. ": monedas")
		H.truthy(s.F.minerCount(d) <= s.F.mineSlots(d), n .. ": sitios")
		sale(s)
		local g = s.datos[CLAVE]
		H.eq(g.dexClaimed, d.dexClaimed, n .. ": lo guardado")
		H.eq(g.legacy.era, d.legacy.era)
		H.eq(g.coins, d.coins)
	end
	print(string.format("        %d hitos pagados, %d relevos y %d negados", hitos, relevos, negados))
	H.truthy(hitos >= 20 and relevos >= 20 and negados >= 5, "la prueba ejercita los cruces")
end)

H.case("En ninguna escritura de toda esta prueba hay más robots que huecos", function()
	print("        " .. escrituras .. " partidas escritas")
	H.truthy(escrituras > 500)
	H.eq(#deMas, 0, deMas[1])
end)

H.finish("Cruces con una compra")
