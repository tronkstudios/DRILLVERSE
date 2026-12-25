-- EL RELEVO DE ERA Y UNA COMPRA A LA VEZ (josemi, 25-12). Si la compra fallaba al guardarse, sus monedas volvían a la era
-- nueva (110 millones); si tardaba, su robot entraba en ella. Y con la partida cerrada para viajar el relevo decía que sí
-- y se perdía. LegacyService, GachaService y DataService de verdad; el almacén tarda, falla o pierde la respuesta.
local V = H.Vector3

-- plan = { { ida, vuelta, falla, pierde } }: una entrada por petición al almacén (como en qa_geodas).
local function almacen(datos, plan)
	local fake = {}
	function fake:UpdateAsync(clave, cambia)
		local paso = table.remove(plan, 1) or {}
		if paso.ida then H.task.wait(paso.ida) end
		if paso.falla then error("DataStore: fallo simulado") end
		local nuevo = cambia(H.deepCopy(datos[clave]), {})
		if nuevo == nil then return nil end
		datos[clave] = H.deepCopy(nuevo)
		if paso.vuelta then H.task.wait(paso.vuelta) end
		if paso.pierde then error("DataStore: respuesta perdida") end
		return H.deepCopy(nuevo)
	end
	return fake
end
local function sala(name, datos)
	local w, plan = H.server({ name = name, realMissions = true }), {}
	local legacy, geodas = w.require("server/Services/LegacyService"), w.require("server/Services/GachaService")
	legacy.start(w.GS)
	geodas.start(w.GS)
	w.require("shared/Config/Combate").PRACTICA = true
	w.require("shared/Config/Practica").esProbador = function() return true end
	w.require("server/Services/PracticaHabilidadesService").start(w.GS, w.DS)
	w.DS.useTestStore(almacen(datos, plan))
	local player, data = w.join({ userId = 8950, position = V.new(0, 5, 80) })
	rawset(player, "LoadCharacter", function() end)
	H.run(3)
	table.clear(plan)
	local folder = w.service("ReplicatedStorage").Remotes
	local s = { w = w, DS = w.DS, player = player, data = data, plan = plan, legacy = legacy }
	function s.lanza(remote, ...)
		local out, args = {}, table.pack(...)
		H.task.spawn(function()
			local back = table.pack(folder:FindFirstChild(remote).OnServerInvoke(player, table.unpack(args, 1, args.n)))
			out.ok, out.text, out.done = back[1], back[2], true
		end)
		H.run(0)
		return out
	end
	function s.relevo()
		return s.lanza("Legacy", "Pass", { heir = 1, piece = 1 })
	end
	function s.geoda(op, vale, coleccion)
		local e = geodas.estado(data)
		return s.lanza("Gacha", "Roll", { op = op, capsule = coleccion, count = 1, tickets = vale, precio = e.precio, firma = e.firmas[coleccion] })
	end
	return s
end
local function rico(data)
	data.drill, data.zones, data.coins, data.tickets = 14, 12, 2.6e9, 0
	data.miners, data.stored = {}, {}
end
local function robots(data)
	local n = 0
	for _, list in { data.miners, data.stored } do
		for _, count in list do
			n += count
		end
	end
	return n
end

for _, caso in { { "el almacén falla", { { falla = true }, { falla = true }, { falla = true } } }, { "el almacén tarda", { { vuelta = 6 } } }, { "se pierde la respuesta", { { pierde = true }, { pierde = true }, { pierde = true } } } } do
	H.case("geoda de 2.600 millones a medio guardar y relevo, y " .. caso[1] .. ": espera, y nada pasa de era", function()
		local datos = {}
		local s = sala("A", datos)
		rico(s.data)
		for _, paso in caso[2] do
			table.insert(s.plan, paso)
		end
		local geoda = s.geoda("vieja", false, 3)
		H.truthy(s.data.coins < 2.6e9, "monedas apartadas")
		local pasa = s.relevo()
		H.eq(pasa.ok, false, "se niega") H.eq(pasa.text, "Guardando tu partida. Prueba otra vez en unos segundos")
		H.eq(s.data.legacy.era, 0) H.eq(s.data.drill, 14, "sin tocar nada")
		H.run(60)
		H.eq(geoda.done, true)
		H.eq(s.DS.libre(s.player), true, "resuelta")
		H.eq(robots(s.data), if caso[2][1].falla then 0 else 1, "lo que tocaba, en su era")
		H.eq(s.relevo().ok, true, "ahora sí")
		H.eq(s.data.legacy.era, 1) H.eq(s.data.coins, 0) H.eq(robots(s.data), 0)
		H.run(60)
		H.eq(s.data.coins, 0, "no vuelve nada") H.eq(robots(s.data), 0)
		s.w.leave(s.player)
		H.run(3)
		local otra = sala("B", datos)
		H.eq(otra.data.legacy.era, 1, "al volver") H.eq(otra.data.coins, 0) H.eq(robots(otra.data), 0) H.eq(otra.data.drill, 1)
	end)
end

for _, falla in { true, false } do
	H.case("habilidad Giga (400.000) a medio guardar y relevo, y el almacén " .. (if falla then "falla tres veces" else "tarda") .. ": sus monedas no pasan de era", function()
		local datos = {}
		local s = sala("A", datos)
		rico(s.data)
		s.data.coins = 4e5
		for _ = 1, if falla then 3 else 1 do
			table.insert(s.plan, if falla then { falla = true } else { vuelta = 6 })
		end
		local compra = s.lanza("PracticaHabilidades", "Comprar", "Giga", { precio = 4e5 })
		H.eq(s.data.coins, 0, "apartadas")
		H.eq(s.relevo().ok, false, "se niega") H.eq(s.data.legacy.era, 0)
		H.run(60)
		H.eq(compra.ok, not falla)
		H.eq(s.data.coins, if falla then 4e5 else 0, "en su era")
		H.eq(s.relevo().ok, true, "ahora sí")
		H.run(60)
		H.eq(s.data.legacy.era, 1) H.eq(s.data.coins, 0, "ni una en la nueva")
		s.w.leave(s.player)
		H.run(3)
		local otra = sala("B", datos)
		H.eq(otra.data.legacy.era, 1, "al volver") H.eq(otra.data.coins, 0)
		H.eq(otra.player:GetAttribute("HabilidadPuesta"), if falla then "Quake" else "Giga", "la pagada se conserva")
	end)
end

H.case("mientras el relevo se guarda no empieza ninguna compra, ni otro relevo; después, sí", function()
	local s = sala("A", {})
	rico(s.data)
	table.insert(s.plan, { vuelta = 6 })
	local pasa = s.relevo()
	H.eq(pasa.done, nil, "guardándose") H.eq(s.data.legacy.era, 1)
	local vales = s.data.tickets
	H.eq(vales, 3, "los tres del mentor")
	local geoda = s.geoda("nueva", true, 1)
	H.eq(geoda.ok, false, "se niega") H.eq(s.data.tickets, vales, "sin gastar vale") H.eq(robots(s.data), 0)
	H.eq(s.relevo().ok, false, "ni otro relevo") H.eq(s.data.legacy.era, 1)
	H.run(10)
	H.eq(pasa.ok, true)
	H.eq(s.geoda("nueva", true, 1).ok, true, "ahora sí") H.eq(s.data.tickets, vales - 1) H.eq(robots(s.data), 1)
end)

H.case("con la partida cerrada para viajar no hay relevo ni forja; si el viaje falla, se puede", function()
	local datos = {}
	local s = sala("A", datos)
	rico(s.data)
	s.data.legacy.pieces.broca = 1
	s.data.legacy.echoes = 1e6
	local ecos = s.data.legacy.echoes
	H.truthy(s.DS.prepareTeleport(s.player))
	local pasa = s.relevo()
	H.eq(pasa.ok, false) H.eq(pasa.text, "Estás de viaje. Prueba otra vez al llegar")
	for pieza in s.data.legacy.pieces do
		H.eq(s.lanza("Legacy", "Forge", pieza).ok, false, "ni forja")
	end
	H.eq(s.data.legacy.echoes, ecos)
	H.eq(s.data.legacy.era, 0) H.eq(s.data.drill, 14)
	H.eq(s.lanza("Legacy", "Info").ok, true, "mirar sí se puede")
	s.DS.cancelTeleport(s.player)
	H.eq(s.relevo().ok, true) H.eq(s.data.legacy.era, 1)
	s.w.leave(s.player)
	H.run(3)
	H.eq(sala("B", datos).data.legacy.era, 1, "y consta")
end)

H.case("si el relevo da un error las compras no se quedan bloqueadas", function()
	local s = sala("A", {})
	rico(s.data)
	s.legacy.onPassed = function() error("fallo de prueba") end
	H.eq(s.relevo().ok, false)
	H.eq(s.DS.libre(s.player), true)
	s.data.tickets = 1
	H.eq(s.geoda("sigue", true, 1).ok, true)
end)

H.case("salir con el relevo a medio guardar: al volver está dado una vez y se puede comprar", function()
	local datos = {}
	local s = sala("A", datos)
	rico(s.data)
	table.insert(s.plan, { ida = 3, vuelta = 3 })
	s.relevo()
	s.w.leave(s.player)
	H.run(20)
	local otra = sala("B", datos)
	H.eq(otra.data.legacy.era, 1) H.eq(otra.data.coins, 0) H.eq(otra.data.tickets, 3) H.eq(#otra.data.legacy.lineage, 1)
	H.eq(otra.geoda("otra", true, 1).ok, true)
end)

H.finish("El relevo de era y una compra a la vez")
