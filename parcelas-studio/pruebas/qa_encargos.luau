-- Encargos de exploración (Config/Encargos + EncargosService), con el código real de MissionService y GameService:
-- partida nueva y avanzada, elegir y cambiar, cada paso, un solo pago, sin enemigos, sin zonas bloqueadas, sitios
-- que faltan, partidas antiguas, relevo y el robot mítico.
local V = Vector3

-- El mapa con los sitios de Exploración y el hangar. sitios = false: ninguno de los dos lotes está.
-- Los dobles van antes de cargar ningún servicio, como en el juego: MissionService arranca el nuestro.
local world = H.world
function H.world(opts)
	local w = world(opts)
	if opts and opts.sitios == false then
		w.STUBS["shared/Config/Exploracion"] = {} -- como si no estuviera, aunque la copia ya lo traiga
	elseif opts and opts.sitios then
		w.STUBS["shared/Config/Exploracion"] = {
			sitio = function(bioma, tipo)
				return { clave = tipo .. "_" .. bioma, nombre = "Sitio " .. tipo .. " " .. bioma, pos = V.new(bioma * 100, 4, if tipo == "mirador" then 40 else 90), radio = 9 }
			end,
		}
	end
	return w
end
local function mundo(id, sitios)
	-- sitios = false: como si Exploración y Mecas no estuvieran puestos.
	local w = H.server({ realMissions = true, extraStubs = if sitios == false then { ["shared/Config/Exploracion"] = {} } else nil })
	if sitios ~= false then
		local consola = w.G.Instance.new("Part", w.workspace)
		consola.Position = V.new(-300, 4, 0)
		consola:AddTag("MecaCatalogo")
	end
	local player, data = w.join({ userId = id, position = V.new(0, 5, 80) })
	w.E = w.require("shared/Config/Encargos")
	w.S = w.require("server/Services/EncargosService")
	w.M = w.require("server/Services/MissionService")
	return w, player, data
end

local function listo(data, zones)
	data.quests.Bujia = { step = 5, progress = 0 }
	data.drill, data.zones = math.max(zones + 1, 2), zones
end

local function rompe(w, player, field, ore, opts)
	opts = opts or {}
	local index = 1
	for i, def in w.Fields[field].rocks do
		if def.id == ore then index = i end
	end
	local rock = w.rock(player, { field = field, index = index, hp = 1 })
	if opts.fila then rock:SetAttribute("Fila", opts.fila) end
	if opts.starter then rock:SetAttribute("Starter", true) end
	local def, value = w.GS.damageRock(rock, 1e9, player)
	w.GS.collect(player, w.DS.get(player), rock, def, value)
end

local function ponte(player, at)
	player.Character.HumanoidRootPart.Position = at + V.new(0, 3, 0)
end

-- Hace un encargo entero jugando de verdad. Devuelve cuántas acciones ha costado.
local function haz(w, player, data, def)
	local n = 0
	while not data.encargos.hechos[def.id] and n < 60 do
		local curso = data.encargos.curso[def.id]
		local paso = def.pasos[curso[1]]
		n += 1
		if paso.que == "mena" then
			rompe(w, player, def.bioma, paso.id)
		elseif paso.que == "truco" then
			w.M.progress(player, data, def.bioma, "mechanic", nil, 1)
		elseif paso.que == "hondo" then
			rompe(w, player, def.bioma, nil, { fila = paso.capa })
		else
			ponte(player, w.E.destino(def.bioma, paso.a).pos)
			w.S.vuelta()
		end
		data.backpackCount, data.backpack = 0, {}
	end
	return n
end

H.case("la tabla: 49 encargos con identificador propio, frases cortas y nada de enemigos", function()
	local w = mundo(7401)
	H.eq(#w.E.LISTA, 49, "cuántos")
	local seen = {}
	for _, def in w.E.LISTA do
		H.truthy(not seen[def.id], "repetido: " .. def.id)
		seen[def.id] = true
		H.truthy(utf8.len(def.titulo) <= 26, "título largo: " .. def.titulo)
		H.truthy(utf8.len(def.pista) <= 52, "pista larga: " .. def.pista)
		local all = (def.titulo .. def.pista .. w.E.frase(def)):lower()
		H.truthy(not all:find("enemig") and not all:find("derrota") and not all:find("racha") and not all:find("nivel"), def.id .. ": " .. all)
		local coins, tuercas = w.E.premio(def)
		H.truthy(coins == math.floor(coins) and coins > 0 and tuercas > 0, def.id .. " paga " .. coins)
	end
	for bioma = 1, 12 do
		H.truthy(#w.E.deBioma(bioma) >= 4, "bioma " .. bioma)
		H.truthy(w.require("shared/Config/Quests").byId[w.E.QUIEN[bioma]], "firma " .. bioma)
		for _, def in w.E.deBioma(bioma) do
			if def.pasos[1].que == "mena" then
				local found = false
				for _, rock in w.Fields[bioma].rocks do found = found or rock.id == def.pasos[1].id end
				H.truthy(found, "ese mineral sale en su zona: " .. def.pasos[1].id)
			end
		end
	end
end)

H.case("el premio crece con la zona y ninguno pasa del 6 % del segundo taladro que falta (Codex, 25-12)", function()
	local w = mundo(7402)
	local Drills = w.require("shared/Config/Drills")
	local before = 0
	for bioma = 1, 12 do
		local total = 0
		for _, def in w.E.deBioma(bioma) do
			local coins = w.E.premio(def)
			total += coins
			H.truthy(coins <= Drills[bioma + 2].price * w.E.TOPE, string.format("%s: %d de %d", def.id, coins, Drills[bioma + 2].price))
		end
		H.truthy(total > before, "crece: " .. total)
		before = total
	end
end)

H.case("partida nueva: con la guía de Bujía no hay encargos; al acabarla, tres para elegir", function()
	local w, player, data = mundo(7403)
	H.eq(w.M.snapshot(data).encargos, nil, "durante la guía")
	H.eq(w.S.elige(player, data, "pradera_mena"), false, "ni se puede elegir por detrás")
	listo(data, 1)
	H.truthy(w.M.snapshot(data).encargos, "al acabarla")
	H.eq(#w.E.oferta(1, data.encargos.hechos, nil), 3, "tres a la vista")
	H.eq(player:GetAttribute("EncargoId"), nil, "ninguno puesto: es opcional")
end)

H.case("un mineral: cuenta solo el suyo, en su zona y sin las piedras de la plaza; paga una vez y da la pista", function()
	local w, player, data = mundo(7404)
	listo(data, 2)
	H.eq(w.S.elige(player, data, "pradera_mena"), true, "elegir")
	rompe(w, player, 1, "Piedra")
	rompe(w, player, 1, "Carbón", { starter = true })
	rompe(w, player, 2, "Esporita")
	H.eq(data.encargos.curso.pradera_mena[2], 0, "nada de eso cuenta")
	rompe(w, player, 1, "Carbón")
	rompe(w, player, 1, "Carbón")
	H.eq(data.encargos.curso.pradera_mena[2], 2, "dos")
	local coins, tuercas, mark = data.coins, data.tuercas, H.mark()
	rompe(w, player, 1, "Carbón")
	local def = w.E.byId.pradera_mena
	local pays, bolts = w.E.premio(def)
	H.eq(data.encargos.hechos.pradera_mena, true, "hecho")
	H.truthy(data.coins - coins >= pays, "monedas: " .. data.coins - coins)
	H.truthy(data.tuercas - tuercas >= bolts, "tuercas")
	H.eq(data.encargos.activo, nil, "se queda sin encargo puesto")
	H.eq(player:GetAttribute("EncargosHechos"), 1, "atributo")
	coins = data.coins
	for _ = 1, 5 do rompe(w, player, 1, "Carbón") end
	H.eq(w.S.elige(player, data, "pradera_mena"), false, "no se repite")
	H.eq(data.coins, coins, "ni se cobra otra vez")
	H.run(4)
	local texts = {}
	for _, call in H.sent("Notify", player, mark) do table.insert(texts, tostring(call[1])) end
	local all = table.concat(texts, " | ")
	H.truthy(all:find("¡Encargo hecho! Premio: ", 1, true), "aviso del premio: " .. all)
	H.truthy(all:find("Abuelo Azadón: " .. def.pista, 1, true), "y la pista: " .. all)
end)

H.case("cambiar de encargo es gratis y lo hecho se guarda; dejarlo no lo borra", function()
	local w, player, data = mundo(7405)
	listo(data, 1)
	w.S.elige(player, data, "pradera_mena")
	rompe(w, player, 1, "Carbón")
	w.S.elige(player, data, "pradera_oficio")
	w.M.progress(player, data, 1, "mechanic", nil, 1)
	rompe(w, player, 1, "Carbón")
	H.eq(data.encargos.curso.pradera_mena[2], 1, "solo cuenta el elegido")
	w.S.elige(player, data, "pradera_mena")
	H.eq(w.M.snapshot(data).encargos.cuenta, 1, "sigue donde estaba")
	w.S.deja(player, data)
	H.eq(w.M.snapshot(data).encargos.activo, nil, "sin ninguno")
	H.eq(data.encargos.curso.pradera_oficio[2], 1, "y con lo hecho")
	H.eq(w.E.oferta(1, data.encargos.hechos, "pradera_oficio")[1].id, "pradera_oficio", "el elegido sale el primero")
end)

H.case("bajar de capa: las rocas de arriba no valen", function()
	local w, player, data = mundo(7406)
	listo(data, 1)
	w.S.elige(player, data, "pradera_fondo")
	local paso = w.E.byId.pradera_fondo.pasos[1]
	for fila = 1, paso.capa - 1 do rompe(w, player, 1, nil, { fila = fila }) end
	rompe(w, player, 1, nil)
	H.eq(data.encargos.curso.pradera_fondo[2], 0, "ninguna")
	rompe(w, player, 1, nil, { fila = paso.capa })
	rompe(w, player, 1, nil, { fila = 6 })
	H.eq(data.encargos.curso.pradera_fondo[2], 2, "las de esa capa o más abajo, sí")
end)

H.case("el paseo: mirador y luego hito, también si ya estabas allí; de lejos o viajando no cuenta", function()
	local w, player, data = mundo(7407)
	listo(data, 3)
	ponte(player, w.E.destino(3, "mirador").pos)
	w.S.elige(player, data, "playa_paseo")
	player:SetAttribute("Viajando", true)
	w.S.vuelta()
	H.eq(data.encargos.curso.playa_paseo[1], 1, "viajando no")
	player:SetAttribute("Viajando", nil)
	H.run(1.2)
	H.eq(data.encargos.curso.playa_paseo[1], 2, "ya estaba en el mirador: cuenta solo, sin moverse")
	ponte(player, w.E.destino(3, "hito").pos + V.new(40, 0, 0))
	H.run(1.2)
	H.eq(data.encargos.hechos.playa_paseo, nil, "a 40 studs no")
	ponte(player, w.E.destino(3, "hito").pos + V.new(0, 60, 0))
	H.run(1.2)
	H.eq(data.encargos.hechos.playa_paseo, nil, "60 por encima tampoco")
	ponte(player, w.E.destino(3, "hito").pos)
	H.run(1.2)
	H.eq(data.encargos.hechos.playa_paseo, true, "hecho al llegar")
end)

H.case("el hangar: lleva hasta la consola de los mecas", function()
	local w, player, data = mundo(7408)
	listo(data, 1)
	H.eq(w.S.elige(player, data, "pradera_hangar"), true, "elegir")
	ponte(player, V.new(-296, 4, 5))
	H.run(1.2)
	H.eq(data.encargos.hechos.pradera_hangar, true, "hecho")
end)

H.case("si faltan los sitios de otros lotes, esos encargos no salen y el resto sí", function()
	local w, player, data = mundo(7409, false)
	listo(data, 1)
	local ids = {}
	for _, def in w.E.oferta(1, data.encargos and data.encargos.hechos or {}, nil) do table.insert(ids, def.id) end
	H.eq(table.concat(ids, " "), "pradera_mena pradera_oficio pradera_fondo", "oferta")
	H.eq(w.S.elige(player, data, "pradera_paseo"), false, "el paseo no")
	H.eq(w.S.elige(player, data, "pradera_hangar"), false, "el hangar tampoco")
	for _, id in ids do
		w.S.elige(player, data, id)
		haz(w, player, data, w.E.byId[id])
	end
	H.eq(data.encargos.biomas["1"], true, "y la zona se completa sin ellos")
end)

H.case("con Exploración en marcha, manda dónde ha puesto el sitio y cuándo dice que has llegado", function()
	local w, player, data = mundo(7418)
	listo(data, 1)
	local ficha = w.G.Instance.new("Configuration", w.G.game:GetService("ReplicatedStorage"))
	ficha.Name = "Exploracion"
	ficha:SetAttribute("mirador_1", CFrame.new(40, 9, 12))
	H.eq(w.E.destino(1, "mirador").pos.X, 40, "la flecha va a donde está de verdad")
	H.eq(w.E.destino(1, "hito").pos.X, -84, "y sin dato, a lo previsto en Config/Exploracion")
	w.S.elige(player, data, "pradera_paseo")
	ponte(player, w.E.destino(1, "mirador").pos)
	w.S.vuelta()
	H.eq(data.encargos.curso.pradera_paseo[1], 1, "al pie todavía no")
	player:SetAttribute("EnSitio", "secreto_1")
	w.S.vuelta()
	H.eq(data.encargos.curso.pradera_paseo[1], 1, "en otro sitio, tampoco")
	player:SetAttribute("EnSitio", "mirador_1")
	w.S.vuelta()
	H.eq(data.encargos.curso.pradera_paseo[1], 2, "arriba, sí")
	player:SetAttribute("EnSitio", "hito_1")
	w.S.vuelta()
	H.eq(data.encargos.hechos.pradera_paseo, true, "y termina en el hito")
end)

H.case("no se puede elegir uno de una zona cerrada, ni hecho, ni inventado", function()
	local w, player, data = mundo(7410)
	listo(data, 1)
	local ok, why = w.S.elige(player, data, "setas_mena")
	H.eq(ok, false, "zona cerrada")
	H.truthy(why and why:find("Bosque de Setas"), "y dice cuál: " .. tostring(why))
	for _, bad in { "nada", 7, {}, false } do
		H.eq(w.S.elige(player, data, bad), false, tostring(bad))
	end
end)

H.case("ningún encargo abre zonas ni hace falta para abrirlas", function()
	local w, player, data = mundo(7411)
	listo(data, 1)
	data.drill = 1
	for _, def in w.E.deBioma(1) do
		w.S.elige(player, data, def.id)
		haz(w, player, data, def)
	end
	H.eq(data.encargos.biomas["1"], true, "los cinco hechos")
	H.eq(data.zones, 1, "y la zona 2 sigue como estaba")
	local other = w.join({ userId = 7412, position = V.new(0, 5, 80) })
	H.eq(w.DS.get(other).encargos == nil or next(w.DS.get(other).encargos.hechos) == nil, true, "y quien no hace ninguno sigue jugando igual")
end)

H.case("partida avanzada: los 49, uno detrás de otro; 12 vales y el robot mítico una sola vez", function()
	local w, player, data = mundo(7413)
	listo(data, 12)
	local tickets, total = data.tickets, 0
	for bioma = 1, 12 do
		while true do
			local def = w.E.oferta(bioma, data.encargos and data.encargos.hechos or {}, nil)[1]
			if not def then break end
			H.eq(w.S.elige(player, data, def.id), true, def.id)
			local n = haz(w, player, data, def)
			H.truthy(data.encargos.hechos[def.id], def.id .. " se termina")
			H.truthy(n <= 14, def.id .. " es corto: " .. n)
			total += 1
		end
	end
	H.eq(total, 49, "todos")
	H.eq(data.tickets - tickets, 12, "un vale por zona")
	H.eq(w.S.completos(data), 12, "zonas completas")
	H.eq(data.mythics.Viviente, true, "robot mítico")
	local robots = (data.miners.Viviente or 0) + (data.stored.Viviente or 0)
	H.eq(robots, 1, "uno")
	w.M.playerLoaded(player, data)
	H.eq((data.miners.Viviente or 0) + (data.stored.Viviente or 0), 1, "y volver a entrar no da otro")
	H.eq(data.tickets - tickets, 12, "ni más vales")
	H.eq(#H.badNumbers(data), 0, "sin números rotos")
end)

H.case("partidas antiguas o estropeadas: se arreglan solas y no se pierde lo demás", function()
	local w, player, data = mundo(7414)
	listo(data, 4)
	for _, bad in { "x", 5, { hechos = 3, curso = "a", activo = "uno_que_ya_no_existe" }, { activo = "playa_mena", curso = { playa_mena = { 99, -4 } } } } do
		data.encargos = bad
		H.truthy(w.M.snapshot(data).encargos, "no falla")
		w.M.playerLoaded(player, data)
	end
	H.eq(data.encargos.activo, "playa_mena", "el que sí existe sigue")
	H.eq(data.encargos.curso.playa_mena[1], 1, "paso dentro de lo que hay")
	H.eq(data.encargos.curso.playa_mena[2], 0, "cuenta sin negativos")
	H.eq(data.zones, 4, "lo demás, intacto")
end)

H.case("tras un relevo: lo hecho se queda, y el elegido de una zona que se ha cerrado espera sin contar", function()
	local w, player, data = mundo(7415)
	listo(data, 5)
	w.S.elige(player, data, "cristal_mena")
	rompe(w, player, 5, "Cuarzo")
	data.zones, data.drill, data.quests = 1, 1, {}
	H.eq(w.M.snapshot(data).encargos, nil, "vuelve a mandar la guía")
	listo(data, 1)
	H.eq(w.M.snapshot(data).encargos.activo, nil, "no se enseña uno de una zona cerrada")
	listo(data, 5)
	H.eq(w.M.snapshot(data).encargos.activo, "cristal_mena", "al abrirla otra vez, vuelve")
	H.eq(w.M.snapshot(data).encargos.cuenta, 1, "con lo que llevaba")
end)

H.case("dos avisos a la vez en el último golpe no pagan dos veces", function()
	local w, player, data = mundo(7416)
	listo(data, 1)
	w.S.elige(player, data, "pradera_oficio")
	local def = w.E.byId.pradera_oficio
	w.M.progress(player, data, 1, "mechanic", nil, def.pasos[1].n - 1)
	local tuercas = data.tuercas
	w.M.progress(player, data, 1, "mechanic", nil, 5)
	w.M.progress(player, data, 1, "mechanic", nil, 5)
	local _, bolts = w.E.premio(def)
	-- La meta de la parcela también paga tuercas al romper marcadas: se mira que el encargo solo esté una vez.
	H.eq(player:GetAttribute("EncargosHechos"), 1, "uno hecho")
	H.truthy(data.tuercas - tuercas >= bolts, "pagado")
	H.eq(data.encargos.activo, nil, "y cerrado")
end)

H.case("se guarda: al salir y volver a entrar, en otro servidor, sigue todo donde estaba", function()
	local w, player, data = mundo(7417)
	listo(data, 2)
	w.S.elige(player, data, "pradera_oficio")
	w.M.progress(player, data, 1, "mechanic", nil, 3)
	w.S.elige(player, data, "setas_mena")
	rompe(w, player, 2, "Esporita")
	H.run(1)
	w.leave(player)
	H.run(5)
	local otro = H.server({ realMissions = true, sitios = true, backend = w.backend })
	local again, saved = otro.join({ userId = 7417, position = V.new(0, 5, 80) })
	H.truthy(saved ~= data, "son datos leídos, no los mismos")
	H.eq(saved.encargos.hechos.pradera_oficio, true, "lo hecho")
	H.eq(saved.encargos.activo, "setas_mena", "el elegido")
	H.eq(saved.encargos.curso.setas_mena[2], 1, "lo que llevaba")
	H.eq(again:GetAttribute("EncargoId"), "setas_mena", "y el atributo sale al entrar")
end)

H.finish("Encargos de exploración")
