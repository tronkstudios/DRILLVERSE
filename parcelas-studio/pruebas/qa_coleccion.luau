-- Colección y vitrina (josemi, 25-12): «Colección duradera aunque se venda el inventario».
-- GameService, DataService, VeinService y MissionService son los reales; el mapa, de mentira.
local V = H.Vector3
local COL, CONF = "server/Services/ColeccionService", "shared/Config/Coleccion"

-- Servidor con VeinService y MissionService de verdad dentro de las tablas que ya tiene GameService.
local function mundo(o)
	o = o or {}
	local w = H.server({ backend = o.backend, name = o.name, realMissions = true })
	local path = "server/Services/VeinService"
	local shell = w.STUBS[path]
	w.STUBS[path] = nil
	local real = w.require(path)
	for key, value in real do
		shell[key] = value
	end
	w.LOADED[path] = nil
	w.STUBS[path] = shell
	w.STUBS["server/Services/MapService"].fields = {}
	real.start(w.GS) -- crea el remoto Reveal, como en init.server
	w.C = w.require(CONF)
	if not o.sin then
		w.CS = w.require(COL)
		w.CS.start()
		w.remote = w.service("ReplicatedStorage").Remotes:FindFirstChild("Coleccion")
	end
	function w.entra(p)
		local player, data = w.join(p or { userId = 4001, position = V.new(0, 5, 0) })
		H.run(1)
		data.upgrades.Backpack = 20
		return player, data
	end
	function w.pide(player, ...)
		w.remote.OnServerEvent:Fire(player, ...)
		H.run(0)
	end
	-- Rompe una roca de verdad (golpe, recogida y descubrimiento).
	function w.pica(player, data, zona, indice, fila)
		local rock = w.rock(player, { field = zona, index = indice })
		rock:SetAttribute("Fila", fila)
		local def, value = w.GS.damageRock(rock, 1e9, player)
		H.truthy(def, "la roca se rompe")
		w.GS.collect(player, data, rock, def, value)
		return def
	end
	return w
end

------------------------------------------------------------------ DATOS
H.case("Son 192 piezas: cinco minerales en tres variantes y una muestra única por zona", function()
	local w = mundo({ sin = true })
	local C, Fields = w.C, w.Fields
	local ids, n = {}, 0
	H.eq(#C.MUESTRAS, #Fields, "una muestra por zona")
	for zona, field in Fields do
		H.eq(#field.rocks, 5, "minerales de la zona " .. zona)
		for _, rock in field.rocks do
			H.truthy(not ids[rock.id], rock.id .. " repetido")
			ids[rock.id] = true
			n += #C.VARIANTES
		end
		local muestra = C.MUESTRAS[zona]
		H.truthy(not ids[muestra.id], muestra.id .. " repetida")
		ids[muestra.id] = true
		H.truthy(muestra.meta >= 1 and muestra.meta % 1 == 0, "meta de " .. muestra.id)
		H.truthy(#muestra.texto > 0 and #muestra.haz > 0, "textos de " .. muestra.id)
		n += 1
	end
	for _, item in w.require("shared/Config/Treasures").LIST do
		H.truthy(not ids[item.id], item.id .. " choca con un tesoro")
	end
	H.eq(n, 192)
	H.eq(C.TOTAL, 192)
	H.eq(C.PEANAS[#C.PEANAS].desde, C.TOTAL, "la última peana pide todo")
end)

H.case("Las pistas salen de las tablas con las que se reparte de verdad", function()
	local w = mundo({ sin = true })
	local C, Niveles = w.C, w.require("shared/Config/Niveles")
	for indice = 1, 5 do
		for _, variante in { "normal", "honda" } do
			local nivel, cien = C.mejorNivel(indice, variante)
			H.eq(cien, Niveles.LISTA[nivel].pesos[indice], "peso del mineral " .. indice)
			H.truthy(variante == "normal" or nivel >= C.HONDA, "la honda, desde el nivel " .. C.HONDA)
			for n = if variante == "honda" then C.HONDA else 1, Niveles.MAX do
				H.truthy(Niveles.LISTA[n].pesos[indice] <= cien, "no hay otro nivel mejor")
			end
		end
	end
end)

H.case("Lo que conviene buscar: lo que antes sale, donde estás, siempre abierto, y nada cuando ya está todo", function()
	local w = mundo({ sin = true })
	local C, Fields = w.C, w.require("shared/Config/Fields")
	local c = { muestras = {}, retos = {} }
	local primero = C.siguiente(c, 1, 1)
	H.eq(primero.id, Fields[1].rocks[1].id, "de cero, el más común")
	H.eq(primero.variante, "normal")
	H.eq(C.siguiente(c, 3, 2).zona, 2, "en la zona donde estás")
	-- Siguiendo siempre el consejo se completa todo: sin repetir, sin salir de lo abierto y sin quedarse a medias.
	for _, zonas in { 1, 12 } do
		c = { muestras = {}, retos = {} }
		local pasos = 0
		while true do
			local que = C.siguiente(c, zonas, nil)
			if not que then break end
			pasos += 1
			H.truthy(que.zona <= zonas, "zona abierta")
			H.truthy(not C.tiene(c, que.id, que.variante), "no la tiene")
			H.truthy(pasos <= 192, "termina")
			c.muestras[que.id] = bit32.bor(c.muestras[que.id] or 0, C.bit[que.variante])
		end
		H.eq(pasos, zonas * C.POR_ZONA, "piezas con " .. zonas .. " zonas")
	end
	-- Una muestra única a punto de salir pasa por delante.
	c = { muestras = {}, retos = { ["1"] = C.MUESTRAS[1].meta - 1 } }
	for _, rock in Fields[1].rocks do c.muestras[rock.id] = 1 end
	H.eq(C.siguiente(c, 1, 1).id, C.MUESTRAS[1].id, "la única, si le falta una vez")
end)

------------------------------------------------------------------ APUNTAR LO QUE SE PICA
H.case("Romper una roca apunta la muestra normal, y otra vez no repite aviso", function()
	local w = mundo()
	local player, data = w.entra()
	local from = H.mark()
	w.pica(player, data, 1, 5)
	H.truthy(w.CS.tiene(data, "Oro", "normal"), "Oro normal")
	H.truthy(not w.CS.tiene(data, "Oro", "honda"), "todavía no la honda")
	local function nuevas()
		local n = 0
		for _, args in H.sent("Coleccion", player, from) do
			n += (args[1] == "nueva" and args[2] == "Oro" and bit32.band(args[4], 1) == 1) and 1 or 0
		end
		return n
	end
	H.eq(nuevas(), 1, "avisa una vez")
	for _ = 1, 5 do
		w.pica(player, data, 1, 5)
	end
	H.eq(nuevas(), 1, "y no repite")
	H.truthy(player:GetAttribute("ColeccionPiezas") >= 1, "cuenta pública")
end)

H.case("Desde el nivel 4 de la mina el mineral cuenta como honda", function()
	local w = mundo()
	local player, data = w.entra()
	w.pica(player, data, 1, 1, 3)
	H.truthy(not w.CS.tiene(data, "Piedra", "honda"), "en el nivel 3 no")
	w.pica(player, data, 1, 1, 4)
	H.truthy(w.CS.tiene(data, "Piedra", "honda"), "en el nivel 4 sí")
end)

H.case("El brillante se apunta cuando toca, y solo entonces", function()
	local w = mundo()
	local player, data = w.entra()
	local rock, def = w.rock(player, { field = 1, index = 2 })
	local Vein = w.STUBS["server/Services/VeinService"]
	Vein.discovered(player, data, rock, def, false, 0)
	H.truthy(not w.CS.tiene(data, "Arcilla", "brillante"))
	Vein.discovered(player, data, rock, def, false, 1)
	H.truthy(w.CS.tiene(data, "Arcilla", "brillante"))
	H.truthy(w.CS.tiene(data, "Arcilla", "normal"))
end)

H.case("Con la mochila llena no entra nada en la colección", function()
	local w = mundo()
	local player, data = w.entra()
	data.backpackCount = w.Formulas.backpackCapacity(data)
	w.pica(player, data, 1, 3)
	H.truthy(not w.CS.tiene(data, "Carbón", "normal"), "no lo has cogido")
end)

------------------------------------------------------------------ MUESTRA ÚNICA DE LA ZONA
H.case("La muestra única sale al llegar a la meta, una sola vez y con su tarjeta", function()
	local w = mundo()
	local player, data = w.entra()
	local Missions, muestra = w.Missions, w.C.MUESTRAS[1]
	local from = H.mark()
	for _ = 1, muestra.meta - 1 do
		Missions.progress(player, data, 1, "mechanic", nil, nil)
	end
	H.truthy(not w.CS.tiene(data, muestra.id), "aún no")
	for _ = 1, 5 do
		Missions.progress(player, data, 1, "mechanic", nil, 1)
	end
	H.truthy(w.CS.tiene(data, muestra.id), "conseguida")
	local cards = 0
	for _, args in H.sent("Reveal", player, from) do
		cards += args[1].kind == "muestra" and 1 or 0
	end
	H.eq(cards, 1, "una tarjeta")
	H.eq(data.coleccion.retos["1"], muestra.meta, "la cuenta para en la meta")
end)

H.case("Romper rocas normales y lo hecho en zonas cerradas no cuenta para la muestra única", function()
	local w = mundo()
	local player, data = w.entra()
	w.Missions.progress(player, data, 1, "break")
	w.Missions.progress(player, data, 1, "ore", "Cobre")
	w.Missions.progress(player, data, 12, "mechanic", nil, 500)
	H.eq(data.coleccion.retos["1"], nil)
	H.eq(data.coleccion.retos["12"], nil)
	H.truthy(not w.CS.tiene(data, w.C.MUESTRAS[12].id))
end)

H.case("Una zona completa saca su tarjeta una sola vez", function()
	local w = mundo()
	local player, data = w.entra()
	local from = H.mark()
	for _, rock in w.Fields[1].rocks do
		data.coleccion.muestras[rock.id] = 7
	end
	local def = w.Fields[1].rocks[1]
	data.coleccion.muestras[def.id] = 5
	w.CS.avanza(player, data, 1, 99)
	local function cards()
		local n = 0
		for _, args in H.sent("Reveal", player, from) do
			n += args[1].kind == "zona" and 1 or 0
		end
		return n
	end
	H.eq(cards(), 0, "falta la honda de Piedra")
	w.pica(player, data, 1, 1, 6)
	H.eq(cards(), 1, "completa")
	w.pica(player, data, 1, 1, 6)
	w.CS.avanza(player, data, 1, 99)
	H.eq(cards(), 1, "no se repite")
	local tiene, total = w.CS.piezas(data, 1)
	H.eq(tiene, 16)
	H.eq(total, 16)
end)

------------------------------------------------------------------ DURA PARA SIEMPRE
H.case("Vender la mochila y dar el relevo no borran la colección", function()
	local w = mundo()
	local player, data = w.entra()
	w.pica(player, data, 1, 5, 6)
	w.CS.avanza(player, data, 1, 99)
	w.pide(player, "lucir", "Oro", "honda")
	local antes = w.CS.piezas(data)
	data.backpack, data.backpackCount = {}, 0 -- lo que hace VENDER
	w.STUBS["server/Services/PlotService"].refresh = function() end
	local ok = pcall(function()
		w.require("server/Services/LegacyService").reset(data, nil)
	end)
	H.truthy(ok, "el relevo de verdad se ejecuta")
	H.eq(data.coins, 0, "y ha vaciado lo suyo")
	H.eq(w.CS.piezas(data), antes, "piezas")
	H.truthy(w.CS.tiene(data, "Oro", "honda"))
	H.eq(player:GetAttribute("VitrinaPieza"), "Oro")
end)

H.case("Se guarda al salir y vuelve en otro servidor, con lo que luce", function()
	local backend = H.newBackend()
	local a = mundo({ backend = backend, name = "a" })
	local player, data = a.entra()
	a.pica(player, data, 1, 5, 5)
	a.CS.avanza(player, data, 1, 3)
	a.pide(player, "lucir", "Oro", "honda")
	local n = a.CS.piezas(data)
	a.leave(player)
	H.run(2)
	local b = mundo({ backend = backend, name = "b" })
	local other, again = b.entra()
	H.truthy(again ~= data, "es otra carga")
	H.eq(b.CS.piezas(again), n, "piezas")
	H.eq(again.coleccion.retos["1"], 3, "cuenta de la muestra única")
	H.eq(other:GetAttribute("VitrinaPieza"), "Oro")
	H.eq(other:GetAttribute("VitrinaVariante"), "honda")
	H.eq(other:GetAttribute("ColeccionPiezas"), n)
end)

H.case("Una partida antigua trae lo que ya constaba y nada más", function()
	local w = mundo()
	local data = {
		zones = 3, album = { ["Oro"] = true }, veins = { seen = { ["Piedra"] = true, ["Cobre"] = true } },
		backpack = { ["Jade@120.5"] = { normal = 0, shiny = 2, value = 120.5 }, ["Reloj de minero@100"] = { normal = 1, shiny = 0, value = 100 }, ["basura"] = 7 },
	}
	H.truthy(w.CS.tiene(data, "Oro", "normal"))
	H.truthy(w.CS.tiene(data, "Piedra", "normal"))
	H.truthy(w.CS.tiene(data, "Jade", "brillante"))
	H.truthy(not w.CS.tiene(data, "Piedra", "honda"), "no se regala la honda")
	H.truthy(not w.CS.tiene(data, "Ámbar", "normal"))
	H.eq(w.CS.piezas(data), 5) -- Oro, Piedra, Cobre y Jade en normal y brillante
	H.eq(data.album["Oro"], true, "el álbum sigue igual")
end)

H.case("Datos estropeados no rompen nada ni cuentan de más", function()
	local w = mundo()
	for _, malo in { "texto", 5, { v = 1 }, { v = 1, muestras = "x", retos = 3 },
		{ v = 1, muestras = { Oro = 99, Piedra = -1, Cobre = "a", Inventado = 7, [3] = 1, ["Carbón"] = 0 / 0 }, retos = { ["1"] = -5, ["2"] = 1e308, z = 3 }, luce = 7, variante = {} } } do
		local data = { zones = 1, album = {}, backpack = {}, coleccion = malo }
		local n = w.CS.piezas(data)
		H.truthy(n >= 0 and n <= 3, "piezas " .. tostring(n))
		H.truthy(not w.CS.tiene(data, "Inventado", "normal"))
	end
end)

------------------------------------------------------------------ LUCIR
H.case("Solo se luce lo que se tiene", function()
	local w = mundo()
	local player, data = w.entra()
	w.pica(player, data, 1, 5)
	for _, malo in { { "Oro", "honda" }, { "Diamante", "normal" }, { "Oro", "gigante" }, { "Oro" }, { 5, "normal" }, { {}, {} }, { 0 / 0, 0 / 0 }, { string.rep("a", 5000), "normal" }, {} } do
		H.run(2)
		w.pide(player, "lucir", malo[1], malo[2])
		H.eq(player:GetAttribute("VitrinaPieza"), nil, "no se luce " .. tostring(malo[1]))
	end
	H.run(2)
	w.pide(player, "lucir", "Oro", "normal")
	H.eq(player:GetAttribute("VitrinaPieza"), "Oro")
	H.eq(player:GetAttribute("VitrinaVariante"), "normal")
	H.eq(player:GetAttribute("VitrinaPeana"), 1)
	H.run(2)
	w.pide(player, "guardar")
	H.eq(player:GetAttribute("VitrinaPieza"), nil, "guardada")
	for _, accion in { 7, "robar", {}, "" } do
		H.run(2)
		w.pide(player, accion, "Oro")
	end
end)

H.case("Un tesoro ya encontrado se puede lucir, aunque no suma piezas", function()
	local w = mundo()
	local player, data = w.entra()
	local antes = w.CS.piezas(data)
	w.pide(player, "lucir", "Corona enterrada", "normal")
	H.eq(player:GetAttribute("VitrinaPieza"), nil, "sin encontrarla, no")
	data.luck = { rare = 0, legend = 0, rocks = 9, found = { ["Corona enterrada"] = 1 } }
	H.run(2)
	w.pide(player, "lucir", "Corona enterrada", "normal")
	H.eq(player:GetAttribute("VitrinaPieza"), "Corona enterrada")
	H.eq(w.CS.piezas(data), antes)
end)

H.case("Las peticiones tienen ritmo", function()
	local w = mundo()
	local player, data = w.entra()
	w.pica(player, data, 1, 5)
	H.run(5)
	local from = H.mark()
	for _ = 1, 200 do
		w.remote.OnServerEvent:Fire(player, "lista")
	end
	H.run(0)
	H.truthy(#H.sent("Coleccion", player, from) <= 1, "una foto, no doscientas")
	H.run(5)
	from = H.mark()
	for i = 1, 200 do
		w.remote.OnServerEvent:Fire(player, if i % 2 == 0 then "guardar" else "lucir", "Oro", "normal")
	end
	H.run(0)
	H.truthy(#H.sent("Coleccion", player, from) <= 2, "respuestas " .. #H.sent("Coleccion", player, from))
end)

------------------------------------------------------------------ TESOROS, RETIRADOS
-- josemi, 25-12: «quiere fuera esa recompensa y su aviso, conservando objetos y valor ganado».
-- Con el seguro a una roca de saltar, antes salían seguro el Reloj de minero y la Corona enterrada.
local function aPunto(w)
	local player, data = w.entra()
	local otro = w.entra({ userId = 4002, position = V.new(0, 5, 20) })
	data.luck = { rare = 599, legend = 11999, rocks = 40000, found = { ["Reloj de minero"] = 2 } }
	return player, data, otro
end
local function loDeTesoros(w, player, otro, from)
	local cards, avisos = 0, 0
	for _, args in H.sent("Reveal", player, from) do
		cards += args[1].kind == "treasure" and 1 or 0
	end
	for _, args in H.sent("Notify", otro, from) do
		avisos += string.find(tostring(args[1]), "ha encontrado", 1, true) and 1 or 0
	end
	return cards, avisos
end

H.case("Tesoros está retirado: ni sorteo, ni tarjeta, ni aviso, aunque el seguro estuviera a punto", function()
	local w = mundo()
	local Treasures = w.require("shared/Config/Treasures")
	H.eq(Treasures.ON, false, "apagado")
	local player, data, otro = aPunto(w)
	local from = H.mark()
	for _ = 1, 30 do
		w.pica(player, data, 1, 1)
	end
	local cards, avisos = loDeTesoros(w, player, otro, from)
	H.eq(cards, 0, "tarjetas")
	H.eq(avisos, 0, "avisos a los demás")
	H.eq(data.luck.found["Reloj de minero"], 2, "lo encontrado se queda como estaba")
	H.eq(data.luck.found["Corona enterrada"], nil, "nada nuevo")
	H.eq(data.luck.rare, 599, "el seguro no se mueve")
	for key in data.backpack do
		H.truthy(not Treasures.byId[string.match(key, "^[^@]+")], key .. " en la mochila")
	end
end)

H.case("Los tesoros ya ganados se venden por lo mismo y se pueden lucir", function()
	local w = mundo()
	local player, data = w.entra()
	data.luck = { rare = 0, legend = 0, rocks = 9, found = { ["Reloj de minero"] = 2 } }
	data.backpack, data.backpackCount = { ["Reloj de minero@1000"] = { normal = 2, shiny = 0, value = 1000 } }, 0
	w.pide(player, "lucir", "Reloj de minero", "normal")
	H.eq(player:GetAttribute("VitrinaPieza"), "Reloj de minero", "se luce")
	local antes = data.coins
	player.Character.HumanoidRootPart.Position = w.sellPoint.Position
	H.truthy(w.GS.sell(player), "vende")
	H.near(data.coins - antes, math.floor(2000 * w.Formulas.coinMultiplier(data)), 1, "monedas")
	H.eq(next(data.backpack), nil, "mochila vendida")
	H.eq(player:GetAttribute("VitrinaPieza"), "Reloj de minero", "y sigue en la vitrina")
	H.eq(data.luck.found["Reloj de minero"], 2, "y en lo encontrado")
end)

H.case("El interruptor de Tesoros lo devuelve todo tal cual, por si se quisiera", function()
	local w = mundo()
	w.require("shared/Config/Treasures").ON = true
	local player, data, otro = aPunto(w)
	local from = H.mark()
	w.pica(player, data, 1, 1)
	local cards, avisos = loDeTesoros(w, player, otro, from)
	H.eq(cards, 1, "tarjeta")
	H.eq(avisos, 1, "aviso")
	H.eq(data.luck.found["Corona enterrada"], 1, "el seguro la trae")
end)

------------------------------------------------------------------ NO ESTORBA
H.case("Con y sin colección, el mismo picar da exactamente lo mismo", function()
	local function partida(sin)
		H.reset()
		local w = mundo({ sin = sin })
		local player, data = w.join({ userId = 4001, position = V.new(0, 5, 0) })
		H.run(1)
		data.upgrades.Backpack = 20
		for i = 1, 120 do
			w.pica(player, data, 1, i % 5 + 1, i % 6 + 1)
			w.Missions.progress(player, data, 1, "mechanic", nil, 1)
		end
		local bag = {}
		for key, entry in data.backpack do
			table.insert(bag, key .. "=" .. entry.normal .. "/" .. entry.shiny)
		end
		table.sort(bag)
		return table.concat({ data.coins, data.tuercas, data.tickets, data.backpackCount, data.rocksBroken, data.xp or 0, table.concat(bag, ";") }, "|")
	end
	H.eq(partida(false), partida(true), "economía")
end)

H.case("Un fallo de la colección no se nota al picar", function()
	local w = mundo()
	local player, data = w.entra()
	setmetatable(data.coleccion, { __newindex = function() error("roto") end })
	data.coleccion.muestras = nil
	rawset(data.coleccion, "muestras", setmetatable({}, { __newindex = function() error("roto") end }))
	local antes = data.backpackCount
	w.pica(player, data, 1, 1)
	H.truthy(data.backpackCount > antes, "el mineral entra igual")
	H.truthy(#w.warnings > 0, "y queda apuntado en el registro")
end)

H.case("Cada jugador recibe solo lo suyo", function()
	local w = mundo()
	local a, da = w.entra({ userId = 1, position = V.new(0, 5, 0) })
	local b = w.entra({ userId = 2, position = V.new(9, 5, 0) })
	local from = H.mark()
	w.pica(a, da, 1, 4)
	H.truthy(#H.sent("Coleccion", a, from) > 0)
	H.eq(#H.sent("Coleccion", b, from), 0)
	H.eq(b:GetAttribute("ColeccionPiezas"), 0)
end)

H.finish("Colección")
