-- Ventana COLECCIÓN (ColeccionPanel + LuckPanel + Config/Coleccion) con el código real: qué enseña de cada pieza,
-- qué pide cada botón, y que nada se pise, se salga ni quede pequeño en ninguna pantalla.
os = setmetatable({ clock = function() return clock end }, { __index = os })
local Coleccion = load("shared/Config/Coleccion")
local Fields = load("shared/Config/Fields")
local Treasures = load("shared/Config/Treasures")
local TOUCH = 44

local function textSize(labelObject)
	local _, _, w, h = rect(labelObject)
	local limit = labelObject:FindFirstChildOfClass("UITextSizeConstraint")
	local max = if limit then limit.MaxTextSize else 100
	local chars = math.max(1, utf8.len(labelObject.Text) or #labelObject.Text)
	if labelObject.TextWrapped then
		return math.min(max, math.sqrt(h * w / (chars * 0.6 * 1.2)))
	end
	return math.min(max, h, w / (chars * 0.6))
end

------------------------------------------------------------------ REMOTOS
local pedidos, viajes, urnas, avisos = {}, {}, {}, {}
local estado = make("RemoteEvent")
estado.Name = "State"
estado.Parent = remotesFolder
local remoto = make("RemoteEvent")
remoto.Name = "Coleccion"
function remoto:FireServer(...) table.insert(pedidos, { ... }) end
remoto.Parent = remotesFolder
local viajar = make("RemoteFunction")
viajar.Name = "Viajar"
local respuesta = { true }
function viajar:InvokeServer(...) table.insert(viajes, { ... }) return table.unpack(respuesta) end
viajar.Parent = remotesFolder

local function modelo() local m = make("Model") make("Part").Parent = m return m end
STUBS["shared/VitrinaModelo"] = function()
	return { muestra = modelo, pieza = modelo, urna = function(...) table.insert(urnas, { ... }) return modelo() end }
end
STUBS["client/Controllers/Toasts"] = function() return { show = function(t) table.insert(avisos, t) end, start = function() end } end

local arrancadas = 0
STUBS["client/Controllers/VitrinaController"] = function() -- se prueba aparte, en cli_vitrina.luau
	return { start = function() arrancadas += 1 end }
end

setScreen(Vector2.new(1366, 768))
local LuckPanel = load("client/Controllers/LuckPanel")
local Panel = load("client/Controllers/ColeccionPanel")
LuckPanel.start()
flush()
advance(0.2)

local function di(...) remoto.OnClientEvent:Fire(...) flush() end
local function partida(zones, found) estado.OnClientEvent:Fire({ zones = zones, luck = { found = found or {} } }) flush() end
local function todo(muestras, retos, luce, variante) di("todo", { muestras = muestras or {}, retos = retos or {}, luce = luce, variante = variante }) end
local function pulsa(b) assert(b, "no está el botón").Activated:Fire() flush() advance(0.3) end

local window
local function pieza(nombre, dentro)
	for _, d in (dentro or window):GetDescendants() do
		if d.Name == nombre and shown(d) then return d end
	end
	return nil
end
local function texto(nombre, dentro)
	local d = pieza(nombre, dentro)
	if not d then return nil end
	return if d.__props.ClassName == "TextLabel" then d.Text else textOf(d)
end
local function nombreCarta(i) return texto("NombrePieza", pieza("Pieza_" .. i)) end
local function abre(tab, zona) Panel.open(tab, zona) flush() advance(0.4) end
local function todosLosTextos()
	local out = {}
	for _, d in window:GetDescendants() do
		if d.__props.ClassName == "TextLabel" and shown(d) and d.Text ~= "" then table.insert(out, d.Text) end
	end
	return table.concat(out, " | ")
end

------------------------------------------------------------------ EMPEZAR DE CERO
print("Recién empezado")
check("la urna a la espalda arranca con lo demás", arrancadas == 1)
partida(1)
todo()
local boton = make("TextButton")
boton.Parent = newGui()
LuckPanel.aviso(boton)
check("el botón de la mochila se ve y sin punto rojo", boton.Visible and boton:FindFirstChild("PuntoColeccion") and not boton.PuntoColeccion.Visible)
LuckPanel.open()
flush()
advance(0.4)
window = Panel.ventana().frame
check("el botón que era de Tesoros abre la colección", window.Visible and texto("Titulo") == "COLECCIÓN", tostring(texto("Titulo")))
check("sale la zona 1", texto("Zona") == "1 · Pradera Pedrusca", tostring(texto("Zona")))
check("lleva la cuenta de la zona", texto("Progreso") == "0 de 16", tostring(texto("Progreso")))
check("y la de todo", texto("Total") == "0 de 192", tostring(texto("Total")))
check("los minerales con su nombre", nombreCarta(1) == Fields[1].rocks[1].id and nombreCarta(5) == Fields[1].rocks[5].id)
check("la muestra única, en secreto", nombreCarta(6) == "???", tostring(nombreCarta(6)))
check("en silueta mientras falte", pieza("Duda", pieza("Pieza_1")) ~= nil and pieza("Duda", pieza("Pieza_6")) ~= nil)
check("dice qué buscar ahora", (texto("Busca") or ""):find("Piedra", 1, true) ~= nil, tostring(texto("Busca")))
check("y ya viene elegido", texto("Nombre") == "Piedra" and pieza("Ahora") ~= nil, tostring(texto("Nombre")))
check("con la pista de cada variante", (texto("Pista_normal") or ""):find("capa 1", 1, true) ~= nil and (texto("Pista_honda") or ""):find("capa 4", 1, true) ~= nil and (texto("Pista_brillante") or ""):find("Suerte", 1, true) ~= nil,
	tostring(texto("Pista_normal")) .. " / " .. tostring(texto("Pista_honda")) .. " / " .. tostring(texto("Pista_brillante")))
check("sin nada que lucir no hay LUCIR", pieza("Lucir") == nil)
check("y ofrece ir a la mina", pieza("Ir") ~= nil)
check("ni una probabilidad en toda la ventana", todosLosTextos():find("de cada") == nil and todosLosTextos():find("%%") == nil)
pulsa(pieza("Ir"))
check("IR lleva a esa mina y cierra", #viajes == 1 and viajes[1][1] == "Mine" and viajes[1][2] == 1 and not window.Visible)
respuesta = { false, "Espera un momento" }
abre("minerales", 1)
pulsa(pieza("Ir"))
check("si no se puede viajar, lo dice", avisos[#avisos] == "Espera un momento", tostring(avisos[#avisos]))
respuesta = { true }

------------------------------------------------------------------ ZONAS
print("Zonas")
abre("minerales", 1)
pulsa(pieza("Siguiente"))
check("la zona que toca abrir sale cerrada", texto("Zona") == "2 · Bosque de Setas" and nombreCarta(1) == "???", tostring(texto("Zona")))
-- Con Regiones (hilo del mapa) lo que falta son capas; sin él, taladro. La ventana dice lo mismo que el juego.
local regiones = SOURCES["shared/Config/Regiones"] and load("shared/Config/Regiones")
local falta = if regiones and regiones.texto
	then regiones.texto({ zones = 1, luck = { found = {} } }, 2)
	else load("shared/Config/Parcelas").lockText(Fields[2].requiredPower)
check("y dice qué hace falta", type(falta) == "string" and #falta > 8 and texto("Texto") == falta, tostring(texto("Texto")) .. " / " .. tostring(falta))
check("sin IR ni LUCIR", pieza("Ir") == nil and pieza("Lucir") == nil)
pulsa(pieza("Siguiente"))
check("más allá no se nombra nada", texto("Zona") == "2 · Bosque de Setas")
pulsa(pieza("Anterior"))
pulsa(pieza("Anterior"))
check("y hacia atrás para en la primera", texto("Zona") == "1 · Pradera Pedrusca")
partida(2)
pulsa(pieza("Siguiente"))
check("al abrirla se ve entera", nombreCarta(1) == Fields[2].rocks[1].id, tostring(nombreCarta(1)))

------------------------------------------------------------------ CONSEGUIR
print("Conseguir")
Panel.cierra()
advance(0.4)
di("nueva", "Cobre", 1, 1)
check("una pieza nueva pone el punto rojo", boton.PuntoColeccion.Visible)
abre()
check("se abre por la zona de lo nuevo, ya elegido", texto("Zona") == "1 · Pradera Pedrusca" and texto("Nombre") == "Cobre", tostring(texto("Zona")) .. " " .. tostring(texto("Nombre")))
check("y el punto se va", not boton.PuntoColeccion.Visible)
check("la suya ya no es silueta", pieza("Duda", pieza("Pieza_4")) == nil)
check("la normal, conseguida; las otras, con pista", texto("Pista_normal") == "¡La tienes!" and (texto("Pista_honda") or ""):find("capa 4", 1, true) ~= nil, tostring(texto("Pista_normal")))
check("cuenta una", texto("Progreso") == "1 de 16" and texto("Total") == "1 de 192")
di("nueva", "Cobre", 5, 4)
check("con la ventana abierta se pinta al momento", texto("Pista_brillante") == "¡La tienes!" and texto("Progreso") == "2 de 16", tostring(texto("Pista_brillante")))
pedidos = {}
pulsa(pieza("Lucir"))
check("LUCIR pide la mejor variante", #pedidos == 1 and pedidos[1][1] == "lucir" and pedidos[1][2] == "Cobre" and pedidos[1][3] == "brillante", pedidos[1] and tostring(pedidos[1][3]))
di("luce", "Cobre", "brillante")
check("y pasa a GUARDAR", texto("Lucir") == "GUARDAR", tostring(texto("Lucir")))
pedidos = {}
pulsa(pieza("Lucir"))
check("GUARDAR la guarda", #pedidos == 1 and pedidos[1][1] == "guardar")
di("luce", nil, nil)
check("y vuelve a LUCIR", texto("Lucir") == "LUCIR", tostring(texto("Lucir")))

pulsa(pieza("Pieza_6"))
check("la única dice qué hacer, sin decir qué es", texto("Nombre") == "Muestra única" and (texto("Como") or ""):find(Coleccion.MUESTRAS[1].haz, 1, true) ~= nil, tostring(texto("Como")))
check("y cuánto llevas", texto("Veces") == "0 de 8", tostring(texto("Veces")))
di("reto", 1, 3)
check("sube al momento", texto("Veces") == "3 de 8", tostring(texto("Veces")))
di("nueva", "Trébol de piedra", 1, 1)
check("al conseguirla se descubre", texto("Nombre") == "Trébol de piedra" and nombreCarta(6) == "Trébol" and pieza("Como") == nil, tostring(texto("Nombre")) .. " / " .. tostring(nombreCarta(6)))

local todas = {}
for zona, field in Fields do
	for _, rock in field.rocks do todas[rock.id] = 7 end
	todas[Coleccion.MUESTRAS[zona].id] = 1
end
partida(12)
todo(todas)
check("con todo, 192 de 192 y nada que buscar", texto("Total") == "192 de 192" and texto("Progreso") == "16 de 16" and (texto("Busca") or ""):find("completa", 1, true) ~= nil, tostring(texto("Busca")))

------------------------------------------------------------------ VITRINA
print("Vitrina")
partida(2)
todo()
abre("vitrina")
check("vacía: dice cómo empezar", pieza("Vacia") ~= nil and pieza("Luce_1") == nil and pieza("Lucir") == nil, tostring(texto("Vacia")))
todo({ Piedra = 3, Oro = 1, Cobre = 5 }, {})
partida(2, { ["Reloj de minero"] = 2 })
abre("vitrina")
check("lo más raro primero", texto("NombrePieza", pieza("Luce_1")) == "Oro", tostring(texto("NombrePieza", pieza("Luce_1"))))
local hay = false
for i = 1, 4 do hay = hay or texto("NombrePieza", pieza("Luce_" .. i)) == "Reloj de minero" end
check("los tesoros que ya ganaste se pueden lucir", hay)
check("propone la mejor", texto("Nombre") == "Oro", tostring(texto("Nombre")))
check("en su urna de madera", urnas[#urnas][1] == "Oro" and urnas[#urnas][2] == "normal" and urnas[#urnas][3] == 1, tostring(urnas[#urnas] and urnas[#urnas][3]))
check("y cuánto falta para la siguiente base", (texto("Base") or ""):find("16", 1, true) ~= nil and (texto("Base") or ""):find("Cobre", 1, true) ~= nil, tostring(texto("Base")))
pedidos = {}
pulsa(pieza("Lucir"))
check("LUCIR desde la vitrina", #pedidos == 1 and pedidos[1][2] == "Oro" and pedidos[1][3] == "normal")
di("luce", "Oro", "normal")
check("la puesta lo dice", pieza("Puesta", pieza("Luce_1")) ~= nil or (texto("Lucir") == "GUARDAR"))
todo(todas, {}, "Piedra", "honda")
partida(12)
abre("vitrina")
local cartas = 0
for _, d in window:GetDescendants() do
	if d.Name:find("^Luce_") and shown(d) then cartas += 1 end
end
check("con todo solo salen las 24 mejores", cartas == 24, tostring(cartas))
check("y la que llevas, la primera", texto("NombrePieza", pieza("Luce_1")) == "Piedra" and texto("Nombre") == "Piedra", tostring(texto("NombrePieza", pieza("Luce_1"))))

------------------------------------------------------------------ CERRAR
print("Cerrar")
local modelos = #urnas
Panel.cierra()
advance(0.5)
check("se cierra", not window.Visible)
check("sin dejar OpenPanel puesto", player:GetAttribute("OpenPanel") == nil)
di("nueva", "Jade", 1, 1)
advance(1)
check("cerrada no dibuja nada", #urnas == modelos)
abre("vitrina")
pulsa(pieza("Cerrar"))
advance(0.3)
check("la X cierra", not window.Visible)
todo()
partida(1)
abre("minerales", 1)
di("nueva", Fields[1].rocks[3].id, 1, 1)
local conPunto = 0
for i = 1, 6 do
	for _, d in pieza("Pieza_" .. i):GetDescendants() do
		if d.__props.ClassName == "TextLabel" and d.Text == "!" and shown(d) then conPunto += 1 end
	end
end
check("lo nuevo lleva su punto en la tarjeta", conPunto == 1, tostring(conPunto))
pulsa(pieza("Cerrar"))
advance(0.3)
abre("minerales", 1)
for i = 1, 6 do
	for _, d in pieza("Pieza_" .. i):GetDescendants() do
		if d.__props.ClassName == "TextLabel" and d.Text == "!" and shown(d) then conPunto += 1 end
	end
end
check("y al cerrar con la X ya se da por visto", conPunto == 1, tostring(conPunto))
Panel.cierra()
advance(0.4)

------------------------------------------------------------------ TODAS LAS PANTALLAS
local SCREENS = {
	{ "ordenador 1920x1080", 1920, 1080 }, { "ordenador 1280x720", 1280, 720 }, { "consola 1734x704", 1734, 704 }, { "tableta 1024x768", 1024, 768 },
	{ "portátil bajo 1280x560", 1280, 560 }, { "móvil 812x375", 812, 375 }, { "móvil 705x338", 705, 338 }, { "móvil bajo 568x320", 568, 320 }, { "móvil bajo 568x260", 568, 260 },
	{ "vertical 360x696", 360, 696 }, { "vertical 320x560", 320, 560 },
}
-- Las barras (relleno y letra encima) y el interior de las tarjetas (resplandor, sombra) se pisan a propósito: son
-- piezas de UiKit ya probadas. De la tarjeta se mira aparte lo que añade esta ventana.
local BARRAS = { Total = true, Progreso = true, Veces = true, Piezas = true }
local function deTarjeta(d)
	local node = d
	while node and node ~= window do
		if node.Name:find("^Pieza_") or node.Name:find("^Luce_") then return node end
		node = node.__props.Parent
	end
	return nil
end
local function scan(root)
	local out = {}
	local function look(container)
		if BARRAS[container.Name] or deTarjeta(container) then return end
		for _, o in overlapsIn(container) do table.insert(out, container.Name .. ": " .. o) end
		if container.__props.ClassName ~= "ScrollingFrame" then
			for _, o in outside(container) do table.insert(out, "fuera: " .. o) end
		end
	end
	look(root)
	for _, d in root:GetDescendants() do
		local clase = d.__props.ClassName
		if (clase == "Frame" or clase == "TextButton" or clase == "ScrollingFrame") and shown(d) and d.Name ~= "Fill" and not d:FindFirstChildOfClass("UIListLayout") then
			look(d)
		end
	end
	return out
end
local function mide(nombre, ancho, alto)
	local s = scaleOf(window)
	local bad = scan(window)
	local fx, fy, fw, fh = rect(window)
	local cx, cy = fx + fw / 2, fy + fh / 2
	if cx - fw * s / 2 < -0.5 or cy - fh * s / 2 < -0.5 or cx + fw * s / 2 > ancho + 0.5 or cy + fh * s / 2 > alto + 0.5 then
		table.insert(bad, string.format("la ventana se sale: %.0f,%.0f %.0fx%.0f a %.2f", fx, fy, fw, fh, s))
	end
	for _, d in window:GetDescendants() do
		if shown(d) then
			local _, _, w, h = rect(d)
			if d:IsA("GuiButton") and math.min(w, h) * s < TOUCH - 0.5 then
				table.insert(bad, string.format("botón pequeño %s %.0fx%.0f", textOf(d), w * s, h * s))
			elseif d.__props.ClassName == "TextLabel" and d.TextScaled and d.Text ~= "" and textSize(d) * s < 11.5 then
				table.insert(bad, string.format("letra de %.1f px «%s»", textSize(d) * s, d.Text))
			end
			if d.Name:find("^Pieza_") or d.Name:find("^Luce_") then -- ni las marcas ni el dibujo tapan el nombre
				local _, cy0, _, ch0 = rect(d)
				local nombrePieza = d:FindFirstChild("NombrePieza", true)
				local _, ny = rect(nombrePieza)
				for _, k in d:GetDescendants() do
					if shown(k) and (k.Name:find("^Icono_") or k.Name == "Cuadro") then
						local _, ky, _, kh = rect(k)
						if ky + kh > ny + 1 or ky < cy0 - 1 then table.insert(bad, d.Name .. ": " .. k.Name .. " pisa el nombre o se sale") end
					end
				end
				if ny > cy0 + ch0 then table.insert(bad, d.Name .. ": el nombre se sale") end
			end
			if d.__props.ClassName == "ScrollingFrame" then -- lo último de la lista tiene que poder alcanzarse
				local bajo = 0
				for _, k in d:GetChildren() do
					if k:IsA("GuiObject") and k.Visible and not d:FindFirstChildOfClass("UIGridLayout") then bajo = math.max(bajo, k.Position.Y.Offset + k.Size.Y.Offset) end
				end
				if bajo > math.max(d.CanvasSize and d.CanvasSize.Y.Offset or 0, h) + 1 then table.insert(bad, d.Name .. ": no se llega al final") end
			end
		end
	end
	check(nombre, #bad == 0, table.concat(bad, " | "):sub(1, 900))
end
local CASOS = {
	{ "de cero", 1, {}, {}, "minerales", 1 },
	{ "zona cerrada", 1, {}, {}, "minerales", 2 },
	{ "a medias", 3, { Piedra = 3, Cobre = 5, Oro = 1, ["Trébol de piedra"] = 1 }, { ["2"] = 7 }, "minerales", 1, "Pieza_6" },
	{ "nombres largos", 12, todas, {}, "minerales", 9, "Pieza_5" },
	{ "reto largo", 12, {}, { ["11"] = 3 }, "minerales", 11, "Pieza_6" },
	{ "vitrina vacía", 1, {}, {}, "vitrina" },
	{ "vitrina llena", 12, todas, {}, "vitrina" },
}
print("Todas las pantallas")
for _, screen in SCREENS do
	setScreen(Vector2.new(screen[2], screen[3]))
	for _, caso in CASOS do
		partida(caso[2])
		todo(caso[3], caso[4], if caso[1] == "vitrina llena" then "Huella de dinosaurio" else nil, "normal")
		abre(caso[5], caso[6])
		mide(screen[1] .. " · " .. caso[1], screen[2], screen[3])
		local carta = if caso[7] then pieza(caso[7]) else pieza(if caso[5] == "vitrina" then "Luce_1" else "Pieza_1")
		if carta then
			pulsa(carta)
			mide(screen[1] .. " · " .. caso[1] .. " · ficha", screen[2], screen[3])
			local volver = pieza("Volver")
			if volver then
				pulsa(volver)
				check(screen[1] .. " · " .. caso[1] .. " · se vuelve a la lista", pieza(if caso[5] == "vitrina" then "Luce_1" else "Pieza_1") ~= nil)
			end
		end
		Panel.cierra()
		advance(0.4)
	end
end
-- Cambiar de tamaño sin cambiar de modo también recoloca (nota de calidad de Codex).
setScreen(Vector2.new(1366, 768))
abre("minerales", 1)
setScreen(Vector2.new(1734, 704))
for _, gui in playerGui.__children do
	local s = rawget(gui, "__changed").AbsoluteSize
	if s then s:Fire() end
end
flush()
advance(0.2)
mide("1366x768 → 1734x704 con la ventana abierta", 1734, 704)
setScreen(Vector2.new(360, 696))
for _, gui in playerGui.__children do
	local s = rawget(gui, "__changed").AbsoluteSize
	if s then s:Fire() end
end
flush()
advance(0.2)
mide("girar el móvil con la ventana abierta", 360, 696)

print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan", 0)
end
