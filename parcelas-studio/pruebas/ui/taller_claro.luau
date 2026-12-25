-- El taller lo dice claro (josemi, 25-12, 06:50): «Aclarad en taller que Potencia y Velocidad son del taladro actual y se
-- reinician al cambiar, cuánto le falta para el siguiente taladro de la puerta, y que no necesita maximizar. Sin bloquear
-- compras», «Mantener seis capas, precios y acceso».
-- Código real de DrillShop, Tutorial.puerta, Regiones, Upgrades, Drills y Fields sobre el doble de interfaz.
-- Qué NO comprueba: el dibujo ni el ancho real de la letra (se calcula a 0,52 de la talla por carácter; 0,62 en mayúsculas).
os = setmetatable({ clock = function() return clock end }, { __index = os })
local Drills = load("shared/Config/Drills")
local Fields = load("shared/Config/Fields")
local Upgrades = load("shared/Config/Upgrades")
local Regiones = load("shared/Config/Regiones")
local Formulas = load("shared/Formulas")
local Tutorial = load("shared/Config/Tutorial")
local NumberFormat = load("shared/NumberFormat")

-- Estado como el que manda GameService.snapshot: precios y topes de verdad.
local function estado(o)
	local s = {
		coins = o.coins or 0, drill = o.drill or 1, zones = o.zones or 1, capas = o.capas or {}, multiplier = 1, sellBonus = 1, hitsPerSecond = 4,
		backpackCount = 3, backpackCapacity = 25, backpackNext = 35, miners = {}, mine = { Level = 0 }, mineCosts = {}, tuercas = 0, tickets = 0, boosts = {}, leap = false, backpack = {},
		upgrades = { Power = o.power or 0, Speed = o.speed or 0, Backpack = o.bag or 0, Luck = 0, Botas = 0 }, upgradeCosts = {}, upgradeCaps = {},
	}
	for kind in Upgrades do
		s.upgradeCosts[kind] = Formulas.upgradeCost(s, kind) or nil
		s.upgradeCaps[kind] = Formulas.upgradeCap(s, kind)
	end
	s.drillName = Drills[s.drill].name
	s.power = Drills[s.drill].power * (1 + Upgrades.Power.perLevel * s.upgrades.Power)
	local nextOne = Drills[s.drill + 1]
	s.nextDrillPrice, s.nextDrillName = nextOne and nextOne.price or false, nextOne and nextOne.name or false
	return s
end
local function puerta(s)
	return Tutorial.puerta(s, Fields, Drills, Regiones, Formulas.basePower(s))
end

------------------------------------------------------------------ LO QUE SE AFIRMA ES VERDAD
print("Las cuentas")
do
	local reinicia, queda = {}, {}
	for kind, up in Upgrades do table.insert(if up.keep then queda else reinicia, kind) end
	table.sort(reinicia)
	check("solo Potencia y Velocidad se reinician al cambiar de taladro", table.concat(reinicia, ",") == "Power,Speed", table.concat(reinicia, ","))
	local mal, peor = {}, {}
	for zona = 2, #Fields do
		local pide
		for id, drill in ipairs(Drills) do if drill.power >= Fields[zona].requiredPower then pide = id break end end
		local antes = { drill = pide - 1, upgrades = { Power = Upgrades.Power.maxLevel, Speed = 0 } }
		if Formulas.basePower(antes) >= Fields[zona].requiredPower then table.insert(mal, zona) end
		local p = puerta(estado({ zones = zona - 1, drill = pide - 1, coins = 0 }))
		if not p or p.zona ~= zona or p.taladro ~= pide or p.vale or p.antes ~= 0 or p.faltan ~= Drills[pide].price then table.insert(peor, zona) end
	end
	check("el taladro anterior con 20 de Potencia no abre ninguna de las 11 puertas", #mal == 0, table.concat(mal, ","))
	check("en las 11, el taladro de la puerta y las monedas que faltan", #peor == 0, table.concat(peor, ","))
	local lentos = {}
	for id = 1, #Drills - 1 do
		local tope = { drill = id, upgrades = { Power = Upgrades.Power.maxLevel, Speed = Upgrades.Speed.maxLevel } }
		local nuevo = { drill = id + 1, upgrades = { Power = 0, Speed = 0 } }
		local function ritmo(d) return Formulas.basePower(d) * (Drills[d.drill].speed + Upgrades.Speed.perLevel * d.upgrades.Speed) end
		if ritmo(nuevo) <= ritmo(tope) then table.insert(lentos, id) end
	end
	check("el taladro nuevo, sin mejoras, pica más que el anterior al máximo (los 13)", #lentos == 0, table.concat(lentos, ","))
end
do
	local p = puerta(estado({ drill = 1, coins = 19 }))
	check("con el Taladrito: hasta el de la puerta hay otro antes, y suma los dos", p.taladro == 3 and p.antes == 1 and p.faltan == 60 + 900 - 19 and p.nombre == "Bosque de Setas", tostring(p.faltan))
	p = puerta(estado({ drill = 2, coins = 1000 }))
	check("con dinero de sobra faltan 0, nunca menos", p.faltan == 0 and not p.vale)
	p = puerta(estado({ drill = 3, coins = 5, capas = { ["1"] = 2.4 } }))
	check("con el taladro ya puesto: vale, y dice las capas que quedan", p.vale and p.faltan == 0 and p.capas == 4, tostring(p.capas))
	p = puerta(estado({ drill = 3, coins = 5, capas = { ["1"] = 6 } }))
	check("con las seis capas no queda ninguna", p.vale and p.capas == 0)
	check("sin más puertas, nada", puerta(estado({ drill = 13, zones = #Fields })) == nil)
	p = puerta({ drill = 1, coins = 0, upgrades = { Power = 0, Speed = 0 } })
	check("un estado sin zonas ni capas (partida vieja) no falla", p ~= nil and p.zona == 2 and p.capas == Regiones.CAPAS)
end

------------------------------------------------------------------ LA VENTANA
local pedidos = {}
local shop = load("client/Controllers/DrillShop").create(newGui(), { request = function(accion, que) table.insert(pedidos, accion .. ":" .. tostring(que)) end })
local frame = shop.frame
local completa, compacta = frame:FindFirstChild("Completa"), frame:FindFirstChild("Compacta")
local function raiz() return if completa.Visible then completa else compacta end
local function letreros(root)
	local out = {}
	for _, d in (root or raiz()):GetDescendants() do
		if d.__props.ClassName == "TextLabel" and shown(d) and d.Text ~= "" then table.insert(out, d) end
	end
	return out
end
local function con(texto, root)
	for _, d in letreros(root) do if string.find(d.Text, texto, 1, true) then return d end end
	return nil
end
local function todo()
	local out = {}
	for _, d in letreros() do table.insert(out, d.Text) end
	return table.concat(out, " | ")
end
-- Talla que deja TextScaled: una línea, o las que quepan si puede partir (por palabras).
local function talla(d)
	local _, _, w, h = rect(d)
	local limite = d:FindFirstChildOfClass("UITextSizeConstraint")
	local max = if limite then limite.MaxTextSize else 100
	local em = if d.Text == string.upper(d.Text) and string.find(d.Text, "%u%u") then 0.62 else 0.52
	local function largo(t) return (utf8.len(t) or #t) * em end
	if not d.TextWrapped then return math.min(max, h, w / math.max(largo(d.Text), 0.1)) end
	for s = max, 6, -0.5 do
		local lineas, x = 1, 0
		local cabe = true
		for palabra in string.gmatch(d.Text, "%S+") do
			local p = largo(palabra) * s
			if p > w then cabe = false end
			if x > 0 and x + em * s + p > w then lineas += 1 x = p else x += (if x > 0 then em * s else 0) + p end
		end
		if cabe and lineas * s * 1.15 <= h then return s end
	end
	return 6
end
local function abre(pestana, s)
	frame.Visible = false
	advance(0.5)
	frame:SetAttribute("AbrirEn", pestana)
	shop.render(s)
	shop.open(pestana)
	flush()
	advance(1)
	frame:SetAttribute("AbrirEn", nil)
end
local function roces(root)
	local out = {}
	local function mira(c)
		for _, o in overlapsIn(c) do table.insert(out, o) end
		for _, o in outside(c) do table.insert(out, "fuera: " .. o) end
	end
	for _, d in root:GetDescendants() do
		local clase = d.__props.ClassName
		if (clase == "Frame" or clase == "TextButton") and shown(d) and not d:FindFirstChildOfClass("UIListLayout") and not (d.Parent and d.Parent:IsA("ScrollingFrame") and raiz() == completa) then mira(d) end
	end
	return out
end
local SETAS = "Bosque de Setas"
local SOLO, SIEMPRE = "Solo de este taladro: con uno nuevo vuelven a cero", "Tuyas para siempre: no se pierden al cambiar"
local MAXIMO = "No hace falta el máximo"

local PANTALLAS = {
	{ "PC 1920x1080", 1920, 1080 }, { "PC 1366x768", 1366, 768 }, { "PC 1280x720", 1280, 720 }, { "tableta 1024x768", 1024, 768 }, { "tableta de pie 768x1024", 768, 1024 },
	{ "móvil 812x375", 812, 375 }, { "móvil 844x390", 844, 390 }, { "móvil 667x331", 667, 331 }, { "móvil 568x260", 568, 260 }, { "móvil 480x270", 480, 270 }, { "móvil 480x244", 480, 244 },
	{ "de pie 375x700", 375, 700 }, { "de pie 390x780", 390, 780 }, { "de pie 320x480", 320, 480 }, { "de pie 317x560", 317, 560 },
}
-- Estados de verdad y los más largos: nombre de sitio, de taladro y cifras.
local CASOS = {
	{ "al empezar", estado({ drill = 1, coins = 19 }), "Taladro eléctrico", "941" },
	{ "le falta el de la puerta", estado({ drill = 2, coins = 560, power = 3 }), "Taladro eléctrico", "340" },
	{ "ya le llega", estado({ drill = 2, coins = 900, power = 3 }), "Taladro eléctrico", nil },
	{ "el suyo ya vale", estado({ drill = 3, coins = 120, capas = { ["1"] = 2 } }), "4 capas", nil },
	{ "lo más largo", estado({ drill = 12, zones = 11, coins = 1234, power = 20 }), "Taladro de tormenta", NumberFormat(790000000 - 1234) },
	{ "Chatarrería", estado({ drill = 11, zones = 10, coins = 1, power = 7 }), "Barrena Titán", NumberFormat(270000000 - 1) },
}

for _, pantalla in PANTALLAS do
	local nombre = pantalla[1]
	print("Taller · " .. nombre)
	setScreen(Vector2.new(pantalla[2], pantalla[3]))
	local chica, menor = nil, 99
	local pisa, faltaTexto = {}, {}
	for _, caso in CASOS do
		for _, pestana in { "Upgrade", "Buy" } do
			abre(pestana, caso[2])
			for _, d in letreros() do
				local t = talla(d)
				-- «Texto» es el título de la ventana, junto a su dibujo: es de antes.
				if t < menor and d.Name ~= "Texto" then menor, chica = t, d.Text end
			end
			for _, r in roces(raiz()) do pisa[caso[1] .. " " .. pestana .. ": " .. r] = true end
			if pestana == "Upgrade" then
				for _, frase in { SOLO, SIEMPRE, MAXIMO, caso[3], caso[4] } do
					if not con(frase) then table.insert(faltaTexto, caso[1] .. ": «" .. frase .. "»") end
				end
			elseif not con("vuelven a cero") then
				table.insert(faltaTexto, caso[1] .. " (comprar): que vuelven a cero")
			end
		end
	end
	check(nombre .. ": dice las tres cosas en los seis casos", #faltaTexto == 0, table.concat(faltaTexto, "; "))
	local lista = {}
	for r in pisa do table.insert(lista, r) end
	check(nombre .. ": nada se pisa ni se sale", #lista == 0, table.concat(lista, "; "):sub(1, 700))
	check(nombre .. ": ningún texto baja de 12 de talla", menor >= 12, string.format("«%s» %.1f", tostring(chica), menor))

	-- Cada cartel, encima de las suyas y debajo de lo anterior.
	abre("Upgrade", CASOS[2][2])
	local function alto(texto) local d = con(texto) if not d then return nil end local _, y = rect(d) return y end
	local a, p, v, b, m, su = alto(SOLO), alto("Potencia  ·"), alto("Velocidad  ·"), alto(SIEMPRE), alto("Mochila  ·"), alto("Suerte  ·")
	check(nombre .. ": cada cartel encabeza las suyas", a and p and v and b and m and su and a < p and p < v and v < b and b < m and m < su)
	-- «Sin bloquear compras»: con monedas se puede subir Potencia aunque falte el taladro de la puerta.
	pedidos = {}
	local boton
	for _, d in raiz():GetDescendants() do
		if d:IsA("GuiButton") and shown(d) and con(NumberFormat(CASOS[2][2].upgradeCosts.Power), d) and d.Parent and con("Potencia  ·", d.Parent) then boton = d end
	end
	check(nombre .. ": Potencia, con su precio de siempre", boton ~= nil, todo():sub(1, 500))
	if boton then
		local _, _, w, h = rect(boton)
		local escala = if raiz() == completa then scaleOf(frame) else 1
		check(nombre .. ": su botón mide 44 o más", math.min(w, h) * escala >= 44 - 0.01, string.format("%.0fx%.0f x%.2f", w, h, escala))
		boton.Activated:Fire()
		advance(0.3)
	end
	check(nombre .. ": comprarla no se bloquea ni pregunta", table.concat(pedidos, " ") == "Upgrade:Power", table.concat(pedidos, " "))
	if raiz() == compacta then
		local scroll = compacta:FindFirstChild("PaginaUpgrade"):FindFirstChildWhichIsA("ScrollingFrame")
		local _, sy, _, sh = rect(scroll)
		local _, by, _, bh = rect(boton)
		check(nombre .. ": la primera mejora se compra sin desplazar", by + bh <= sy + sh + 1, string.format("acaba en %d de %d", by + bh - sy, sh))
	end
end

------------------------------------------------------------------ CASO A CASO
print("Caso a caso")
setScreen(Vector2.new(1366, 768))
abre("Upgrade", CASOS[1][2])
check("al empezar: avisa de que el de la puerta va después", con("Y luego, el de la puerta") ~= nil, todo():sub(1, 500))
abre("Upgrade", CASOS[2][2])
check("falta el de la puerta: el atajo dice para qué sitio es", con("Para " .. SETAS) ~= nil, todo():sub(1, 500))
abre("Upgrade", estado({ drill = 2, coins = 560, capas = { ["1"] = 6 } }))
check("con las seis capas hechas, ese taladro ya abre", con("Abre " .. SETAS) ~= nil, todo():sub(1, 500))
abre("Upgrade", CASOS[4][2])
check("el suyo ya vale: no manda comprar otro para la puerta", con("tu taladro ya vale") ~= nil and con("Para la puerta: Taladro") == nil, todo():sub(1, 500))
abre("Upgrade", estado({ drill = 14, zones = 12, coins = 10 }))
check("con el último taladro no habla de uno nuevo", con(SOLO) == nil and con(MAXIMO) == nil and con("puerta") == nil, todo():sub(1, 500))
check("y dice que ahí se quedan", con("Es el último taladro") ~= nil, todo():sub(1, 500))
abre("Upgrade", estado({ drill = 13, zones = 12, coins = 10 }))
check("todo abierto y queda un taladro: sin puerta, pero sigue avisando", con("puerta") == nil and con(SOLO) ~= nil and con(MAXIMO) ~= nil, todo():sub(1, 500))
abre("Upgrade", estado({ drill = 1, coins = 60 }))
check("si ya llega para el siguiente, lo sigue celebrando", con("¡TALADRO NUEVO!") ~= nil and con("Ya puedes comprarlo") ~= nil)

-- En móvil la guía abre la tienda por la Mochila: tiene que verse, no quedar bajo el borde.
for _, pantalla in { { "móvil 568x260", 568, 260 }, { "móvil 812x375", 812, 375 }, { "de pie 320x480", 320, 480 } } do
	setScreen(Vector2.new(pantalla[2], pantalla[3]))
	frame.Visible = false
	advance(0.5)
	shop.render(CASOS[2][2])
	frame:SetAttribute("AbrirEn", "Upgrade") -- lo ponen BujiaGuia y HudController.ampliarMochila
	frame.Visible = true
	flush()
	advance(1)
	local scroll = compacta:FindFirstChild("PaginaUpgrade"):FindFirstChildWhichIsA("ScrollingFrame")
	local destino
	for _, d in compacta:GetDescendants() do if d:IsA("GuiObject") and d:GetAttribute("Tutorial") == "mochila" then destino = d end end
	local _, sy, _, sh = rect(scroll)
	local _, by, _, bh = rect(destino)
	local y = by - scroll.CanvasPosition.Y
	check(pantalla[1] .. ": al abrirla por la Mochila, su botón se ve entero", y >= sy - 1 and y + bh <= sy + sh + 1, string.format("de %d a %d en %d..%d", y, y + bh, sy, sy + sh))
	frame:SetAttribute("AbrirEn", nil)
	frame.Visible = false
	advance(0.5)
	frame.Visible = true
	flush()
	advance(1)
	check(pantalla[1] .. ": abierta por el jugador, empieza arriba", scroll.CanvasPosition.Y == 0, tostring(scroll.CanvasPosition.Y))
end

print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan", 0)
end
