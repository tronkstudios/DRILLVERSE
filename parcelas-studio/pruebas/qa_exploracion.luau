-- Exploración del mundo: descubrir, cobrar una sola vez, zonas cerradas, pistas, piezas del mapa y proporción de premios.
local V = Vector3.new
local PIE = V(0, 3, 0) -- la posición del cuerpo está unos 3 studs por encima del suelo

local PROBLEMAS = {
	"te faltan", "cerrada", "ve a un puesto", "no caben", "necesitas", "no puedes", "espera a", "aterriza",
	"baja al suelo", "no es la tuya", "de otro jugador", "destrozado", "te ha roto", "aún no", "solo funciona",
	"solo puede", "solo pueden", "acércate", "no se pudo", "ha fallado", "falta poner", "compr",
}
local function sinProblemas(texto)
	for _, malo in PROBLEMAS do
		H.truthy(not texto:lower():find(malo, 1, true), "«" .. texto .. "» parece un problema por «" .. malo .. "»")
	end
end

local function monta(opts)
	local W = H.server(opts)
	local reveal = W.G.Instance.new("RemoteEvent")
	reveal.Name = "Reveal"
	reveal.Parent = W.remotes.Notify.Parent
	W.reveal = reveal
	W.Ex = W.require("shared/Config/Exploracion")
	W.ES = W.require("server/Services/ExploracionService")
	if opts and opts.antes then
		opts.antes(W)
	end
	W.ES.start(W.GS, W.DS)
	H.run(0)
	function W.ve(player, bioma, tipo, extra)
		W.moveTo(player, W.ES.lugar(tipo .. "_" .. bioma).Position + PIE + (extra or V(0, 0, 0)))
	end
	return W
end
local LEJOS = V(0, 5, 0)

H.case("Partida nueva: nada apuntado, y no se crea la tabla hasta descubrir algo", function()
	local W = monta()
	local p, d = W.join()
	H.run(1)
	H.eq(p:GetAttribute("Exploracion"), "000000000000", "texto")
	H.eq(p:GetAttribute("ExploracionTotal"), 0, "total")
	H.eq(d.exploracion, nil, "tabla")
	H.eq(p:GetAttribute("EnSitio"), nil, "sitio")
end)

H.case("Descubrir un hito paga una vez, enseña la tarjeta y luego la pista", function()
	local W = monta()
	local p, d = W.join()
	local antes, m = d.coins, H.mark()
	W.ve(p, 1, "hito")
	H.run(0.5)
	H.eq(d.coins - antes, 10, "monedas")
	H.eq(p:GetAttribute("Exploracion"), "200000000000", "texto")
	H.eq(p:GetAttribute("ExploracionTotal"), 1, "total")
	H.eq(p:GetAttribute("EnSitio"), "hito_1", "sitio")
	local cartas = H.sent("Reveal", p, m)
	H.eq(#cartas, 1, "tarjetas")
	local c = cartas[1][1]
	H.eq(c.kind, "explora", "clase")
	H.eq(c.title, "Piedras Cantarinas", "título")
	H.truthy(c.text:find("+10 monedas", 1, true), "la tarjeta dice lo que da: " .. c.text)
	H.eq(#H.sent("Notify", p, m), 0, "la pista espera a la tarjeta")
	H.run(1)
	local avisos = H.sent("Notify", p, m)
	H.eq(#avisos, 1, "pistas")
	H.truthy(avisos[1][1]:find("Pradera Pedrusca: 1 de 3. Pista: ", 1, true), avisos[1][1])
	H.run(20) -- quedarse, irse y volver no paga más
	W.moveTo(p, LEJOS)
	H.run(5)
	H.eq(p:GetAttribute("EnSitio"), nil, "fuera del sitio")
	W.ve(p, 1, "hito")
	H.run(5)
	H.eq(d.coins - antes, 10, "sin repetir")
	H.eq(#H.sent("Reveal", p, m), 1, "sin repetir tarjeta")
end)

H.case("Se guarda: al volver a entrar sigue apuntado y no se vuelve a cobrar", function()
	local backend = H.newBackend()
	local W = monta({ backend = backend })
	local p = W.join({ userId = 77 })
	W.ve(p, 1, "secreto")
	H.run(1)
	W.leave(p)
	H.run(5)
	local W2 = monta({ backend = backend, name = "otro" })
	local q, d = W2.join({ userId = 77 })
	H.run(1)
	H.eq(q:GetAttribute("Exploracion"), "400000000000", "texto guardado")
	local antes = d.coins
	W2.ve(q, 1, "secreto")
	H.run(5)
	H.eq(d.coins, antes, "sin cobrar otra vez")
end)

H.case("Al mirador hay que subir: ni desde abajo ni saltando", function()
	local W = monta()
	local p, d = W.join()
	W.ve(p, 1, "mirador", V(0, -9, 0))
	H.run(2)
	H.eq(p:GetAttribute("ExploracionTotal"), 0, "desde el suelo")
	W.ve(p, 1, "mirador", V(0, -1.8, 0)) -- lo más alto del salto
	H.run(2)
	H.eq(p:GetAttribute("ExploracionTotal"), 0, "saltando")
	W.ve(p, 1, "mirador")
	H.run(1)
	H.eq(p:GetAttribute("Exploracion"), "100000000000", "arriba")
	H.eq(d.coins, 6, "monedas")
end)

H.case("Bioma cerrado: se apunta, las monedas esperan y llegan una vez al abrirlo", function()
	local W = monta()
	local p, d = W.join()
	local antes, m = d.coins, H.mark()
	W.ve(p, 12, "hito")
	H.run(2)
	H.eq(p:GetAttribute("Exploracion"), "000000000002", "apuntado")
	H.eq(d.coins, antes, "todavía sin monedas")
	H.eq(d.exploracion.deuda["12"], 2, "deuda")
	local texto = H.sent("Reveal", p, m)[1][1].text
	H.truthy(not texto:find("+", 1, true), "no promete monedas ya: " .. texto)
	W.moveTo(p, LEJOS)
	d.zones = 12
	H.run(2)
	H.eq(d.coins - antes, 950000, "cobra al abrir")
	H.eq(d.exploracion.deuda["12"], nil, "sin deuda")
	H.run(20)
	H.eq(d.coins - antes, 950000, "una sola vez")
end)

H.case("Bioma completo: 6 + 10 + 16 + 20 veces la fuerza de la zona", function()
	local W = monta()
	local p, d = W.join()
	d.zones = 4
	H.run(1)
	local antes = d.coins
	for _, tipo in W.Ex.TIPOS do
		W.ve(p, 4, tipo)
		H.run(3)
	end
	H.eq(p:GetAttribute("Exploracion"), "000700000000", "completo")
	H.eq(d.coins - antes, 52 * 50, "monedas")
end)

H.case("Dos seguidos dejan sitio a la tarjeta: hay 2 segundos entre uno y otro", function()
	local W = monta()
	local p = W.join()
	W.ve(p, 1, "hito")
	H.run(0.5)
	W.ve(p, 1, "secreto")
	H.run(1)
	H.eq(p:GetAttribute("ExploracionTotal"), 1, "todavía uno")
	H.run(1.5)
	H.eq(p:GetAttribute("ExploracionTotal"), 2, "el segundo no se pierde")
end)

H.case("De viaje o en la vagoneta no se descubre nada", function()
	local W = monta()
	local p = W.join()
	p:SetAttribute("Viajando", "Playa de Coral")
	W.ve(p, 1, "hito")
	H.run(2)
	H.eq(p:GetAttribute("ExploracionTotal"), 0, "viajando")
	p:SetAttribute("Viajando", nil)
	p.Character:SetAttribute("OnRails", true)
	H.run(2)
	H.eq(p:GetAttribute("ExploracionTotal"), 0, "en vagoneta")
	p.Character:SetAttribute("OnRails", nil)
	H.run(1)
	H.eq(p:GetAttribute("ExploracionTotal"), 1, "a pie")
end)

H.case("Con la partida cerrada por un viaje a otro lugar no se apunta, no se paga y no se avisa: al volver sigue por descubrir", function()
	local backend = H.newBackend()
	local W = monta({ backend = backend })
	local p, d = W.join({ userId = 91 })
	H.run(1)
	local antes, m = d.coins, H.mark()
	H.truthy(W.DS.prepareTeleport(p), "la partida se guarda y se cierra")
	W.ve(p, 1, "hito")
	H.run(5)
	H.eq(#H.sent("Reveal", p, m), 0, "tarjetas")
	H.eq(#H.sent("Notify", p, m), 0, "avisos")
	H.eq(d.coins, antes, "monedas")
	H.eq(d.exploracion, nil, "nada apuntado")
	H.eq(p:GetAttribute("Exploracion"), "000000000000", "texto")
	H.eq(p:GetAttribute("EnSitio"), nil, "sitio")
	H.eq(W.ES.descubre(p, 1, "hito"), false, "tampoco si lo pide otro lote")
	W.leave(p)
	H.run(5)
	local W2 = monta({ backend = backend, name = "otro" })
	local q, e = W2.join({ userId = 91 })
	H.run(1)
	H.eq(e.coins, antes, "al volver, lo que tenía")
	H.eq(q:GetAttribute("Exploracion"), "000000000000", "y por descubrir")
	W2.ve(q, 1, "hito")
	H.run(3)
	H.eq(e.coins - antes, 10, "entonces sí, una vez")
end)

H.case("Si el viaje falla, se descubre al seguir aquí", function()
	local W = monta()
	local p, d = W.join()
	local antes, m = d.coins, H.mark()
	W.DS.prepareTeleport(p)
	W.ve(p, 1, "hito")
	H.run(3)
	H.eq(d.coins, antes, "con el viaje en marcha, nada")
	W.DS.cancelTeleport(p)
	H.run(1)
	H.eq(d.coins - antes, 10, "monedas")
	H.eq(#H.sent("Reveal", p, m), 1, "tarjetas")
end)

H.case("Ni la pista que iba a salir ni las monedas que esperaban llegan con la partida cerrada o en pleno viaje", function()
	for nombre, cierra in {
		cerrada = function(W, p) W.DS.prepareTeleport(p) end,
		viajando = function(_, p) p:SetAttribute("Viajando", "Playa de Coral") end,
	} do
		local W = monta()
		local p, d = W.join()
		W.ve(p, 5, "hito") -- zona cerrada: sus monedas esperan
		H.run(3)
		H.eq(d.exploracion.deuda["5"], 2, "deuda")
		W.ve(p, 1, "hito")
		H.run(0.5) -- descubierto; su pista sale a las seis décimas
		H.eq(p:GetAttribute("ExploracionTotal"), 2, "descubierto")
		local antes, m = d.coins, H.mark()
		cierra(W, p)
		d.zones = 5
		H.run(5)
		H.eq(#H.sent("Notify", p, m), 0, nombre .. ": avisos")
		H.eq(d.coins, antes, nombre .. ": monedas")
		H.eq(d.exploracion.deuda["5"], 2, nombre .. ": la deuda sigue en pie")
		W.DS.cancelTeleport(p)
		p:SetAttribute("Viajando", nil)
		H.run(1)
		H.eq(d.coins - antes, 1300, nombre .. ": al acabar, lo suyo")
	end
end)

H.case("Las piezas del mapa mandan sobre el sitio previsto, con su radio", function()
	local W = monta({ antes = function(W)
		local pieza = W.G.Instance.new("Part", W.workspace)
		pieza.Size = V(3, 0.4, 3)
		pieza.Position = V(-240, 8.2, -180)
		pieza:SetAttribute("Bioma", 1)
		pieza:SetAttribute("Tipo", "secreto")
		pieza:SetAttribute("Radio", 4)
		pieza:AddTag("HitoExploracion")
	end })
	local p = W.join()
	H.near(W.ES.lugar("secreto_1").Position.X, -240, 0.01, "x")
	H.near(W.ES.lugar("secreto_1").Position.Y, 8, 0.01, "a ras del suelo")
	H.near(W.ES.lugar("secreto_2").Position.X, 226, 0.01, "sin pieza, al fondo de la parcela")
	W.moveTo(p, V(-226, 11, -180))
	H.run(1)
	H.eq(p:GetAttribute("ExploracionTotal"), 0, "delante de la cascada no vale")
	W.moveTo(p, V(-237, 11, -180))
	H.run(1)
	H.eq(p:GetAttribute("Exploracion"), "400000000000", "detrás sí")
	H.truthy(W.service("ReplicatedStorage"):FindFirstChild("Exploracion"):GetAttribute("secreto_1"), "publicado para el cliente")
end)

H.case("Partidas rotas o editadas: ni fallos ni premios de más", function()
	local W = monta()
	local p, d = W.join()
	d.exploracion = "hola"
	W.ve(p, 1, "hito")
	H.run(1)
	H.eq(p:GetAttribute("ExploracionTotal"), 1, "se recupera")
	d.exploracion = { vistos = { ["1"] = "x", ["2"] = 99, ["3"] = -4, ["4"] = 0 / 0, ["5"] = math.huge, [6] = 7 }, deuda = { ["1"] = 1e9 } }
	local antes = d.coins
	W.moveTo(p, LEJOS)
	H.run(1)
	H.eq(W.ES.texto(d), "000000000000", "lo que no se entiende es un cero")
	H.eq(d.coins, antes, "deuda imposible: no se paga")
	H.eq(#H.badNumbers(d), 0, "saldos sanos")
	H.eq(#W.warnings, 0, "avisos: " .. table.concat(W.warnings, " / "))
end)

H.case("Tras el relevo (vuelve a la zona 1) lo descubierto se queda y no se cobra dos veces", function()
	local W = monta()
	local p, d = W.join()
	d.zones = 3
	W.ve(p, 3, "hito")
	H.run(1)
	H.eq(p:GetAttribute("Exploracion"), "002000000000", "apuntado")
	d.zones, d.coins = 1, 0
	W.moveTo(p, LEJOS)
	H.run(1)
	W.ve(p, 3, "hito")
	H.run(3)
	d.zones = 3
	H.run(3)
	H.eq(d.coins, 0, "sin segundo premio")
end)

H.case("La pista solo habla de una cascada si el mapa la trae", function()
	for _, conCueva in { false, true } do
		local W = monta({ antes = function(W)
			if conCueva then
				local pieza = W.G.Instance.new("Part", W.workspace)
				pieza.Size, pieza.Position = V(3, 0.4, 3), V(-240, 8.2, -180)
				pieza:SetAttribute("Bioma", 1)
				pieza:SetAttribute("Tipo", "secreto")
				pieza:AddTag("HitoExploracion")
			end
		end })
		local p, d = W.join()
		d.exploracion = { vistos = { ["1"] = 1 } } -- le queda el secreto cuando encuentre el hito
		local m = H.mark()
		W.ve(p, 1, "hito")
		H.run(2)
		local aviso = H.sent("Notify", p, m)[1][1]
		H.eq(aviso:lower():find("cascada", 1, true) ~= nil, conCueva, aviso)
		H.eq(aviso:find("al otro lado del pozo", 1, true) ~= nil, not conCueva, aviso)
	end
end)

H.case("Las pistas: primero aquí, luego la pareja de región, nunca una zona cerrada, y un final", function()
	local W = monta()
	local p, d = W.join()
	local function sigue(aqui)
		local s = W.ES.siguiente(p, aqui)
		return s and s.clave
	end
	H.eq(sigue(1), "mirador_1", "al empezar")
	d.exploracion = { vistos = { ["1"] = 7 } }
	H.eq(sigue(1), nil, "todo lo abierto visto")
	d.zones = 3
	H.eq(sigue(1), "mirador_2", "la pareja de región")
	H.eq(sigue(3), "mirador_3", "donde está")
	d.exploracion.vistos["2"], d.exploracion.vistos["3"] = 7, 3
	H.eq(sigue(2), "secreto_3", "lo que queda abierto")
	-- El último de lo abierto no manda a una zona cerrada
	local m = H.mark()
	W.ve(p, 3, "secreto")
	H.run(2)
	local avisos = H.sent("Notify", p, m)
	H.truthy(avisos[1][1]:find("al completo", 1, true) and not avisos[1][1]:find("Pista", 1, true), avisos[1][1])
	-- Los 36
	d.zones = 12
	for b = 1, 12 do d.exploracion.vistos[tostring(b)] = 7 end
	d.exploracion.vistos["12"] = 3
	m = H.mark()
	W.ve(p, 12, "secreto")
	H.run(2)
	avisos = H.sent("Notify", p, m)
	H.eq(p:GetAttribute("ExploracionTotal"), 36, "todo")
	H.truthy(avisos[1][1]:find("mundo entero", 1, true), avisos[1][1])
end)

H.case("Lo que usan otros lotes: descubierto, alDescubrir, Descubierto y Llegada", function()
	local W = monta()
	local p, d = W.join()
	local uno, dos, llega = {}, {}, {}
	W.ES.alDescubrir(function(player, data, clave) table.insert(uno, { player, data, clave }) end)
	W.ES.Descubierto:Connect(function(player, bioma, tipo) table.insert(dos, bioma .. tipo) end)
	local c = W.ES.Llegada:Connect(function(player, bioma, tipo) table.insert(llega, bioma .. tipo) end)
	H.eq(W.ES.descubierto(d, "hito_1"), false, "antes")
	W.ve(p, 1, "hito")
	H.run(3)
	H.eq(W.ES.descubierto(d, "hito_1"), true, "después")
	H.eq(W.ES.descubierto(d, "nada"), false, "clave rara")
	H.eq(W.ES.descubierto(d, "hito_99"), false, "bioma que no existe")
	H.eq(#uno, 1, "alDescubrir una vez")
	H.eq(uno[1][1], p, "jugador")
	H.eq(uno[1][2], d, "datos")
	H.eq(uno[1][3], "hito_1", "clave")
	H.eq(table.concat(dos, ","), "1hito", "Descubierto")
	W.moveTo(p, LEJOS)
	H.run(1)
	W.ve(p, 1, "hito")
	H.run(1)
	H.eq(table.concat(llega, ","), "1hito,1hito", "Llegada, también al volver")
	c:Disconnect()
	W.moveTo(p, LEJOS)
	H.run(1)
	W.ve(p, 1, "hito")
	H.run(1)
	H.eq(#llega, 2, "sin oyente")
end)

H.case("Los textos caben y ninguno se lee como un problema", function()
	local W = monta()
	local p, d = W.join()
	d.zones = 12
	local m = H.mark()
	for _, s in W.Ex.sitios() do
		W.ES.descubre(p, s.bioma, s.tipo)
		H.run(1)
	end
	local cartas, avisos = H.sent("Reveal", p, m), H.sent("Notify", p, m)
	H.eq(#cartas, 36, "tarjetas")
	H.eq(#avisos, 36, "pistas")
	for _, c in cartas do
		H.truthy(utf8.len(c[1].title) <= 22, "título largo: " .. c[1].title)
		H.truthy(utf8.len(c[1].text) <= 62, "detalle largo: " .. c[1].text)
	end
	for _, a in avisos do
		sinProblemas(a[1])
		H.truthy(utf8.len(a[1]) <= 130, "aviso largo: " .. a[1])
	end
	H.eq(p:GetAttribute("Exploracion"), "777777777777", "todo")
end)

H.case("Los premios acompañan, no sustituyen a picar", function()
	local W = monta()
	local Drills = W.require("shared/Config/Drills")
	local suma, precios, peor = 0, 0, 0
	for _, def in Drills do
		precios += type(def) == "table" and def.price or 0
	end
	for b, field in W.Fields do
		H.eq(W.ES.premio(b, 15), field.requiredPower * 52, "bioma " .. b)
		suma += W.ES.premio(b, 15)
		-- Segundos de picar con el taladro justo para entrar: cada golpe da potencia / 4 monedas
		local justo
		for _, def in Drills do
			if type(def) == "table" and def.power and def.power >= field.requiredPower and (not justo or def.power < justo.power) then
				justo = def
			end
		end
		peor = math.max(peor, W.ES.premio(b, 15) / (justo.power / 4 * justo.speed))
	end
	print(string.format("        los 36 dan el %.2f %% de lo que cuestan todos los taladros; un bioma completo, %.0f s de picar como mucho", suma / precios * 100, peor))
	H.truthy(suma / precios < 0.01, "menos del 1 % del total")
	H.truthy(peor <= 60, "un bioma completo no pasa de un minuto de picar")
end)

H.case("Ningún hito cae en una mina, en la avenida ni encima de otro, y los mojones no estorban", function()
	local W = monta()
	local todos = {}
	for b = 1, 12 do
		local s = W.Ex.sitio(b, "hito")
		for _, f in W.Fields do
			local dx, dz = math.abs(s.pos.X - f.center.X), math.abs(s.pos.Z - f.center.Z)
			H.truthy(dx > 72 or dz > 72, s.nombre .. " cae en " .. f.name)
			local puerta = f.center + V(if f.entry == "E" then 72 else -72, 0, 0)
			H.truthy((s.pos - puerta).Magnitude > 30, s.nombre .. " tapa la puerta de " .. f.name)
		end
		H.truthy(math.abs(s.pos.X) >= 46, s.nombre .. " pisa la avenida")
		H.truthy(math.abs(s.mojon.X) >= 14, "mojón en medio de la avenida: " .. b)
		for _, o in todos do
			H.truthy((s.pos - o.pos).Magnitude > 60, s.nombre .. " pegado a " .. o.nombre)
			H.truthy((s.mojon - o.mojon).Magnitude > 6, "mojones juntos: " .. b)
		end
		table.insert(todos, s)
	end
end)

H.case("Ninguna torre pisa el camino a un hito, un mojón ni un hito", function()
	local W = H.server()
	local Ex = W.require("shared/Config/Exploracion")
	for t = 1, 12 do
		local torre = Ex.sitio(t, "mirador")
		local function encima(p)
			local x, z = math.abs(p.X - torre.pos.X), (p.Z - torre.pos.Z) * torre.lado
			return (x < 7 and math.abs(z) < 7) or (x < 4 and z > 5 and z < 21)
		end
		for b = 1, 12 do
			local hito = Ex.sitio(b, "hito")
			H.truthy(not encima(hito.mojon), "torre " .. t .. " sobre el mojón " .. b)
			local d = hito.pos - torre.pos
			H.truthy(math.sqrt(d.X * d.X + d.Z * d.Z) > 24, "torre " .. t .. " junto al hito " .. b)
			local puntos = table.clone(hito.ruta)
			table.insert(puntos, hito.pos)
			for i = 2, #puntos do
				for s = 0, 1, 0.01 do
					H.truthy(not encima(puntos[i - 1] + (puntos[i] - puntos[i - 1]) * s), "torre " .. t .. " en el camino al hito " .. b)
				end
			end
		end
	end
end)

H.case("Los hitos se montan sobre el suelo real, sin sombras y dentro del presupuesto", function()
	local W = H.server()
	local map = W.G.Instance.new("Model", W.workspace)
	map.Name = "Map"
	W.G.RaycastParams = { new = function() return {} end }
	function W.workspace:Raycast(from, dir)
		return { Position = V(from.X, from.Y - 5 + 1, from.Z) } -- el suelo está 1 stud más alto de lo previsto
	end
	local Hitos = W.require("server/Services/ExploracionHitos")
	local root = Hitos.construir(map)
	H.eq(Hitos.construir(map), root, "llamarlo otra vez no duplica")
	local total, peor, solidas = 0, 0, 0
	for _, model in root:GetChildren() do
		local n = 0
		for _, part in model:GetDescendants() do
			if part:IsA("BasePart") then
				n += 1
				H.eq(part.Anchored, true, "anclada")
				H.eq(part.CastShadow, false, "sin sombra")
				H.eq(part.CanTouch, false, "sin contacto")
				solidas += if part.CanCollide then 1 else 0
			end
		end
		total += n
		peor = math.max(peor, n)
	end
	print(string.format("        %d modelos, %d piezas (la mayor, %d), %d con choque", #root:GetChildren(), total, peor, solidas))
	H.eq(#root:GetChildren(), 36, "12 hitos, 12 mojones y 12 torres")
	H.truthy(total <= 460, "piezas en total: " .. total)
	H.truthy(peor <= 40, "piezas por hito: " .. peor)
	H.eq(#W.service("CollectionService"):GetTagged("HitoExplora"), 12, "etiquetas de hito")
	H.eq(#W.service("CollectionService"):GetTagged("MojonExplora"), 12, "etiquetas de mojón")
end)

H.case("Si el mapa ya trae su mirador, no se pone otra torre", function()
	local W = H.server()
	local map = W.G.Instance.new("Model", W.workspace)
	map.Name = "Map"
	W.G.RaycastParams = { new = function() return {} end }
	function W.workspace:Raycast() return nil end
	for _, b in { 3, 7 } do
		local pieza = W.G.Instance.new("Part", W.workspace)
		pieza.Position = V(0, 0, 0)
		pieza:SetAttribute("Bioma", b)
		pieza:SetAttribute("Tipo", "mirador")
		pieza:AddTag("HitoExploracion")
	end
	local root = W.require("server/Services/ExploracionHitos").construir(map)
	H.eq(#root:GetChildren(), 34, "dos torres menos")
	H.eq(root:FindFirstChild("Mirador_3"), nil, "la 3 es del mapa")
	H.truthy(root:FindFirstChild("Mirador_4"), "la 4 se pone")
end)

H.case("Veinte jugadores moviéndose una hora: sin errores y sin gasto apreciable", function()
	local W = monta()
	local lista = {}
	for i = 1, 20 do
		lista[i] = W.join({ userId = 9000 + i })
	end
	local t = os.clock()
	for vuelta = 1, 60 do
		for i, p in lista do
			W.moveTo(p, V((i * 37 + vuelta * 91) % 500 - 250, 11, -((i * 53 + vuelta * 67) % 2000)))
		end
		H.run(4)
	end
	print(string.format("        600 vueltas del servidor con 20 jugadores: %.0f ms", (os.clock() - t) * 1000))
	H.eq(#W.warnings, 0, "avisos: " .. table.concat(W.warnings, " / "))
end)

H.finish("Exploración del mundo (servidor)")
