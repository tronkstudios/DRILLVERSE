-- Ventana de geodas: una sola decisión, «¿taladro esta geoda?». Se ve de un vistazo qué hay dentro (robot o
-- meca, con su % real), qué cuesta, qué tienes y cuánto falta. No compra nada: pinta el estado que le da
-- GachaController y le cuenta qué se ha pulsado.
--   GeodaPanel.crear(gui, { coleccion(i), taladrar(), vale(), arreglar(), cerrar() }) -> ventana
--   ventana.pintar({ estado, coleccion, comprando, mochila, aviso = { texto, malo } | nil })
--   ventana.abrir("geoda" | "todo" | "coleccion"), ventana.cerrar(), ventana.visible(), ventana.frame
-- Tres repartos de las mismas piezas: grande (PC y tableta), tumbado y de pie (móvil, a tamaño real). Los dos de móvil
-- tienen otro «apretado» para pantallas bajas: sin la roca de adorno, para que quepan el precio y los %.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Gacha = require(Shared.Config.Gacha)
local GeodaMecas = require(Shared.Config.GeodaMecas)
local Icons = require(Shared.Icons)
local Miners = require(Shared.Config.Miners)
local Models = require(Shared.Models)
local NumberFormat = require(Shared.NumberFormat)
local Controles = require(script.Parent.Controles)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local UiKit = require(script.Parent.UiKit)

local GeodaPanel = {}

local COLORS = UiKit.COLORS
local RGB = Color3.fromRGB
local ORO, CLARO, BLANCO = RGB(255, 214, 92), RGB(214, 226, 242), Color3.new(1, 1, 1)
local SILUETA = RGB(18, 26, 48)
local LEFT, CENTER = Enum.TextXAlignment.Left, Enum.TextXAlignment.Center
local TAMANO = Vector2.new(1000, 600)
local NOMBRES = { "SUPERFICIE", "SUBSUELO", "ALTURAS" }
local ORDEN = { "C", "PC", "R", "E", "L", "M" }

local function at(object: GuiObject, x: number, y: number, w: number, h: number)
	object.AnchorPoint = Vector2.zero
	object.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
	object.Size = UDim2.fromOffset(math.floor(w), math.floor(h))
end

-- Cambia el tope de letra de un texto (cada reparto tiene el suyo).
local function letra(label: TextLabel, tope: number)
	local limite = label:FindFirstChildOfClass("UITextSizeConstraint")
	if limite then
		limite.MinTextSize = math.min(9, tope)
		limite.MaxTextSize = tope
	end
end

-- 254999 -> «254.999»
local function entera(n: number): string
	local texto, cortes = string.format("%d", math.floor(n + 0.5)), 1
	while cortes > 0 do
		texto, cortes = texto:gsub("^(%d+)(%d%d%d)", "%1.%2")
	end
	return texto
end

-- 4000 -> «4.000»; desde cien mil, como en el resto del juego (1.23M).
local function cifra(n: number): string
	n = math.floor(n + 0.5)
	return if n >= 100000 then NumberFormat(n) else entera(n)
end
GeodaPanel.cifra = cifra

local function zona(i: number): string
	return Fields[Gacha.CAPSULES[i].firstZone].name
end

------------------------------------------------------------------ TEXTOS
-- GARANTÍAS. Cada una cuenta lo suyo, y así se dice:
--   * Meca: cuenta INTENTOS, las geodas en las que puede salir un meca.
--   * Épico y legendario: cuentan ROBOTS. Un meca no los mueve.
--   * Cuando toca un robot seguro, esa geoda está RESERVADA: no puede salir un meca ni cuenta como intento. El meca
--     seguro espera a la siguiente. Por eso no se promete «a las 50 geodas».
local function cuantos(n: number, uno: string, varios: string): string
	return if n == 1 then "1 " .. uno else n .. " " .. varios
end

-- Lo que se lee, sacado del estado. Puro: lo comprueba pruebas/ui/geoda_ventana.luau.
function GeodaPanel.textos(estado, i: number, mochila: number)
	local g = estado.geodes[i]
	local quedan = #g.mecas
	local t: any = { abierta = estado.unlocked[i] == true }
	t.robot, t.meca = Gacha.percent(g.miner), Gacha.percent(g.meca)

	-- La segunda es para las fichas bajas: una línea.
	if g.miner <= 0 then
		t.fraseRobot, t.fraseCorta = "En esta geoda no: toca meca seguro", "Toca meca seguro"
	elseif g.forced then
		t.fraseRobot = "Seguro: " .. Miners.RARITY[g.forced].name .. " o mejor"
		t.fraseCorta = t.fraseRobot
	elseif estado.plaza then
		t.fraseRobot, t.fraseCorta = "Tu primera geoda con monedas trae +1 plaza de robot para siempre", "1.ª con monedas: +1 plaza"
	elseif estado.equipo.dentro < estado.equipo.huecos then
		t.fraseRobot, t.fraseCorta = "Entra a trabajar en tu mina", "Va directo a tu mina"
	else
		t.fraseRobot, t.fraseCorta = "Tu equipo está lleno: te espera en el almacén", "Te espera en el almacén"
	end

	if quedan == 0 then
		t.quedan = "¡Ya tienes los " .. g.total .. "!"
		t.garantia, t.parte = "Colección completa", 1
	elseif g.seguro then
		t.quedan = if quedan == 1 then "Queda 1 de " .. g.total else "Quedan " .. quedan .. " de " .. g.total
		t.garantia, t.garantiaCorta, t.parte = "¡Sale seguro en esta geoda!", "¡Sale seguro ahora!", 1
	else
		t.quedan = if quedan == 1 then "Queda 1 de " .. g.total else "Quedan " .. quedan .. " de " .. g.total
		if g.forced then
			t.garantia, t.garantiaCorta = "Esta no cuenta: el meca, después", "Esta no cuenta"
		else
			t.garantia = "Seguro en " .. cuantos(g.faltan, "intento", "intentos o antes")
			t.garantiaCorta = "Seguro: " .. cuantos(g.faltan, "intento", "intentos")
		end
		t.parte = math.clamp((Gacha.MECA_SEGURO - g.faltan) / Gacha.MECA_SEGURO, 0, 1)
	end
	t.garantiaCorta = t.garantiaCorta or t.garantia
	-- Para «Ver todo»: lo que falta para cada garantía, en lo que cuenta cada una.
	t.faltaMeca = if quedan == 0 then nil elseif g.seguro then "en esta" else cuantos(g.faltan, "intento", "intentos")
	t.faltaE = if g.forced then "en esta" else cuantos(estado.pity.E, "robot", "robots")
	t.faltaL = if g.forced == "L" then "en esta" else cuantos(estado.pity.L, "robot", "robots")

	-- Con 254.999 de 255.000 se leía «255K» en los dos sitios. Si el redondeo esconde la diferencia, cifras enteras.
	local tengo = math.floor(estado.coins)
	local sobra = tengo - estado.precio
	local n = if sobra ~= 0 and cifra(tengo) == cifra(estado.precio) then entera else cifra
	t.falta = math.max(0, -sobra)
	t.cuesta, t.tienes = "Cuesta " .. n(estado.precio), "Tienes " .. n(tengo)
	if t.falta > 0 then
		t.saldo = (if t.falta == 1 then "Te falta " else "Te faltan ") .. n(t.falta)
		t.boton = (if t.falta == 1 then "FALTA " else "FALTAN ") .. n(t.falta)
	else
		t.saldo = (if sobra == 1 then "Te quedará " else "Te quedarán ") .. n(sobra)
		t.boton = "TALADRAR " .. n(estado.precio)
	end
	t.llega = if estado.precio > 0 then math.clamp(estado.coins / estado.precio, 0, 1) else 1
	if estado.descuento and estado.descuento > 0 then
		t.descuento = string.format("Fiebre: -%d %%", math.floor(estado.descuento * 100 + 0.5))
	end
	if estado.precioSiguiente and estado.precioSiguiente ~= estado.precio and Fields[(estado.etapa or 0) + 1] then
		t.luego = "Al abrir " .. Fields[estado.etapa + 1].name .. ": " .. cifra(estado.precioSiguiente)
	end
	t.arreglo = if mochila > 0 then "VENDER" else "IR A PICAR"

	-- La línea de siempre, cuando no hay nada más urgente que decir.
	if not t.abierta then
		t.linea = "Esta geoda se abre al llegar a " .. zona(i)
	elseif quedan == 0 then
		t.linea = "Ya tienes todos los mecas de aquí: siempre sale un robot"
	elseif g.seguro then
		t.linea = "Llevas " .. Gacha.MECA_SEGURO - 1 .. " intentos sin meca: en esta sale uno seguro"
	elseif g.forced then
		t.linea = "Reservada para un robot " .. Miners.RARITY[g.forced].name .. " o mejor. No gasta intento de meca"
	elseif estado.guarda == false then
		t.linea = "Partida de prueba: lo que salga no se guarda"
	else
		t.linea = if Gacha.VALE_CADA_MINUTOS > 0 then "Siempre sale premio. Un vale por cada " .. Gacha.VALE_CADA_MINUTOS .. " min de juego" else "Siempre sale premio. Los vales se ganan con encargos y premios"
	end
	return t
end

------------------------------------------------------------------ VENTANA
function GeodaPanel.crear(gui: ScreenGui, avisar)
	local window = UiKit.window(gui, "Geodas", "GEODAS", "capsule", COLORS.blue, TAMANO, {})
	window.ownCompact = true -- trae su versión para móvil (colocar)
	local marco = window.frame
	local datos: any = nil -- lo último que mandó pintar el controlador
	local vista = "geoda"
	local modo, ancho, alto = "", 0, 0
	local apretado = false -- pantalla baja: fichas bajas y textos cortos
	local giros: { [any]: (number) -> () } = {}
	local pintar, colocar

	local raiz = UiKit.new("Frame", { Name = "Contenido", BackgroundTransparency = 1 }, marco)
	local encoge = UiKit.new("UIScale", nil, raiz) -- 1, salvo en pantallas diminutas (colocar)
	local principal = UiKit.new("Frame", { Name = "Principal", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1) }, raiz)
	local otra = UiKit.new("Frame", { Name = "Detalle", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false }, raiz)

	local function ver(nueva: string)
		vista = nueva
		if colocar then
			colocar()
		end
	end
	local function atras()
		if vista ~= "geoda" then
			ver("geoda")
		else
			avisar.cerrar()
		end
	end

	-- 3D: cada modelo se hace una vez y se guarda; solo se ve (y gira) el que toca.
	local function visor(hueco: Frame, guardados, clave: string, hacer: () -> Model, frente: number?)
		local actual = guardados[clave]
		if actual == nil then
			local ok, modelo = pcall(hacer)
			if not ok or not modelo then
				warn("[Geodas] modelo:", clave, modelo)
				guardados[clave] = false -- no se vuelve a intentar en cada repintado
			end
			if ok and modelo then
				local marco3d, girar = UiKit.viewport(hueco, modelo, { Size = UDim2.fromScale(1, 1), ZIndex = 2 }, frente)
				actual = { marco = marco3d, girar = girar }
				guardados[clave] = actual
			end
		end
		for otro, dato in guardados do
			if dato then
				dato.marco.Visible = otro == clave
				giros[dato.marco] = if otro == clave then dato.girar else nil
			end
		end
		return if actual then actual.marco else nil
	end

	------------------------------------------------------------------ PIEZAS: PRINCIPAL
	local cerrar = UiKit.button(raiz, { Name = "CerrarCompacta", Size = UDim2.fromOffset(44, 44), ZIndex = 5, Visible = false, SelectionOrder = 40 }, "X", COLORS.red, nil, function()
		avisar.cerrar()
	end)
	local tituloCorto = UiKit.label(raiz, { Name = "TituloCorto", Size = UDim2.fromOffset(120, 28), Text = "GEODAS", TextXAlignment = LEFT, Visible = false })

	local pestanas = {}
	for i, nombre in NOMBRES do
		local boton = UiKit.button(principal, { Name = "Coleccion" .. i, Size = UDim2.fromOffset(244, 50), SelectionOrder = 10 + i }, "", COLORS.row, nil, function()
			avisar.coleccion(i)
		end)
		pestanas[i] = {
			boton = boton,
			nombre = UiKit.label(boton.frame, { Name = "Nombre", Size = UDim2.new(1, -28, 0, 22), Position = UDim2.fromOffset(14, 5), Text = nombre, ZIndex = 3 }),
			zona = UiKit.label(boton.frame, { Name = "Zona", Size = UDim2.new(1, -20, 0, 14), Position = UDim2.new(0, 10, 1, -20), TextColor3 = CLARO, ZIndex = 3 }, true),
		}
	end
	local seccion = "mecas" -- qué parte de la colección se mira
	local bColeccion = UiKit.button(principal, { Name = "AbrirColeccion", Size = UDim2.fromOffset(216, 50), SelectionOrder = 20 }, "COLECCIÓN", COLORS.purple, "trophy", function()
		seccion = "mecas"
		ver("coleccion")
	end)

	local pozo = UiKit.box(principal, { Name = "Geoda", ClipsDescendants = true }, COLORS.well, 14, true)
	local brillo = UiKit.glow(pozo, Gacha.CAPSULES[1].color, { Size = UDim2.new(1, 0, 1, -26) })
	local piedra = UiKit.new("Frame", { Name = "Piedra", BackgroundTransparency = 1, Size = UDim2.new(1, -8, 1, -30), Position = UDim2.fromOffset(4, 2), ZIndex = 2 }, pozo)
	local rotulo = UiKit.label(pozo, { Name = "Rotulo", Size = UDim2.new(1, -16, 0, 22), Position = UDim2.new(0, 8, 1, -27), ZIndex = 3 })
	local piedras = {}

	local titulo = UiKit.label(principal, { Name = "Dentro", Size = UDim2.fromOffset(588, 24), Text = "DENTRO HAY SEGURO UNO DE ESTOS DOS", TextColor3 = ORO, TextXAlignment = LEFT })

	local function ficha(nombre: string, texto: string, color: Color3)
		local caja = UiKit.box(principal, { Name = nombre }, UiKit.tint(color, 0.28), 14)
		return {
			caja = caja,
			hueco = UiKit.new("Frame", { Name = "Modelo", BackgroundTransparency = 1 }, caja),
			nombre = UiKit.label(caja, { Name = "Nombre", Size = UDim2.fromOffset(150, 24), Text = texto, TextXAlignment = LEFT }),
			cuanto = UiKit.label(caja, { Name = "Cuanto", Size = UDim2.fromOffset(150, 48), TextColor3 = ORO, TextXAlignment = LEFT }),
			modelos = {},
		}
	end
	local robot = ficha("Robot", "ROBOT MINERO", COLORS.blue)
	robot.frase = UiKit.label(robot.caja, { Name = "Frase", Size = UDim2.fromOffset(200, 48), TextColor3 = CLARO, TextWrapped = true, Font = Enum.Font.GothamBold }, true)
	local meca = ficha("Meca", "MECA DE COMBATE", COLORS.purple)
	meca.quedan = UiKit.label(meca.caja, { Name = "Quedan", Size = UDim2.fromOffset(200, 20), TextColor3 = CLARO }, true)
	local ponerBarra, barra = UiKit.bar(meca.caja, { Name = "Garantia", Size = UDim2.fromOffset(200, 28) }, COLORS.purple)
	local textoBarra = barra:FindFirstChildOfClass("TextLabel")

	local pastillas = {}
	for _, clave in ORDEN do
		local rareza = Miners.RARITY[clave]
		local caja = UiKit.box(principal, { Name = "Rareza" .. clave }, rareza.color:Lerp(COLORS.ink, 0.62), 9, true)
		UiKit.new("UICorner", { CornerRadius = UDim.new(0, 2) }, UiKit.new("Frame", { Name = "Color", Size = UDim2.new(0, 5, 1, -8), Position = UDim2.fromOffset(4, 4), BackgroundColor3 = rareza.color, BorderSizePixel = 0 }, caja))
		pastillas[clave] = {
			caja = caja,
			nombre = UiKit.label(caja, { Name = "Nombre", Size = UDim2.new(1, -61, 1, -4), Position = UDim2.fromOffset(12, 2), Text = rareza.name, TextXAlignment = LEFT, TextColor3 = rareza.color:Lerp(BLANCO, 0.55) }, true),
			cuanto = UiKit.label(caja, { Name = "Cuanto", Size = UDim2.new(0, 46, 1, -4), Position = UDim2.new(1, -49, 0, 2), TextXAlignment = Enum.TextXAlignment.Right }, true),
		}
	end
	local bTodo = UiKit.button(principal, { Name = "VerTodo", Size = UDim2.fromOffset(126, 62), SelectionOrder = 21 }, "VER TODO", COLORS.blue, nil, function()
		ver("todo")
	end)
	local linea = UiKit.label(principal, { Name = "Aviso", Size = UDim2.fromOffset(588, 24), TextColor3 = CLARO, Font = Enum.Font.GothamBold, TextWrapped = true }, true)

	local pago = UiKit.box(principal, { Name = "Pago" }, COLORS.row, 14)
	local cuesta = UiKit.label(pago, { Name = "Cuesta", Size = UDim2.fromOffset(200, 34), TextXAlignment = LEFT, TextColor3 = ORO })
	local tienes = UiKit.label(pago, { Name = "Tienes", Size = UDim2.fromOffset(200, 34), TextXAlignment = LEFT })
	local moneda = Icons.new(pago, "coin", { Name = "Moneda", Size = UDim2.fromOffset(34, 34) })
	local bolsa = Icons.new(pago, "coins", { Name = "Bolsa", Size = UDim2.fromOffset(34, 34) })
	local ponerSaldo, saldo = UiKit.bar(pago, { Name = "Saldo", Size = UDim2.fromOffset(400, 28) }, COLORS.green)
	local textoSaldo = saldo:FindFirstChildOfClass("TextLabel")
	local luego = UiKit.label(pago, { Name = "Luego", Size = UDim2.fromOffset(400, 18), TextXAlignment = LEFT, TextColor3 = CLARO }, true)

	local bTaladrar = UiKit.button(principal, { Name = "Taladrar", Size = UDim2.fromOffset(300, 92), SelectionOrder = 1 }, "TALADRAR", COLORS.green, "coin", function()
		avisar.taladrar()
	end)
	bTaladrar.frame:SetAttribute("Tutorial", "geodaTaladrar")
	local topeTaladrar = bTaladrar.label:FindFirstChildOfClass("UITextSizeConstraint")
	if topeTaladrar then
		topeTaladrar.MaxTextSize = 30
	end
	local bVale = UiKit.button(principal, { Name = "UsarVale", Size = UDim2.fromOffset(204, 44), SelectionOrder = 3 }, "USAR VALE", COLORS.blue, "ticket", function()
		avisar.vale()
	end)
	-- Lo que arregla que falte dinero: uno de los dos, según lleve algo en la mochila.
	local arreglos = {}
	for texto, dibujo in { VENDER = "sell", ["IR A PICAR"] = "mine" } do
		arreglos[texto] = UiKit.button(principal, { Name = "Arreglar", Size = UDim2.fromOffset(204, 44), SelectionOrder = 2, Visible = false }, texto, COLORS.orange, dibujo, function()
			avisar.arreglar()
		end)
	end
	local function hayArreglo(): boolean
		return arreglos.VENDER.frame.Visible or arreglos["IR A PICAR"].frame.Visible
	end
	local function ponerArreglo(x, y, w, h)
		for _, b in arreglos do
			at(b.frame, x, y, w, h)
		end
	end

	------------------------------------------------------------------ PIEZAS: VER TODO Y COLECCIÓN
	local bVolver = UiKit.button(otra, { Name = "Volver", Size = UDim2.fromOffset(130, 48), SelectionOrder = 1 }, "VOLVER", COLORS.blue, nil, function()
		ver("geoda")
	end)
	local tituloOtra = UiKit.label(otra, { Name = "TituloDetalle", Size = UDim2.fromOffset(400, 28), TextXAlignment = LEFT })
	tituloOtra.TextWrapped = true
	local lista = UiKit.new("ScrollingFrame", {
		Name = "Lista", BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 10, ScrollBarImageColor3 = COLORS.soft,
		AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar, ElasticBehavior = Enum.ElasticBehavior.WhenScrollable, Visible = false,
	}, otra)
	UiKit.new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, lista)

	local secciones = {}
	for i, dato in { { "mecas", "MECAS" }, { "robots", "ROBODÉX" } } do
		secciones[dato[1]] = UiKit.button(otra, { Name = "Seccion" .. i, Size = UDim2.fromOffset(180, 48), SelectionOrder = 1 + i, Visible = false }, dato[2], COLORS.row, nil, function()
			seccion = dato[1]
			colocar()
		end)
	end
	local rejilla = UiKit.grid(otra, { Name = "Rejilla", Visible = false }, Vector2.new(140, 150))
	-- Con mando se mueven con la palanca derecha (al final): el foco se queda en los botones.
	lista.Selectable, rejilla.Selectable = false, false
	local tarjetas: { [string]: any } = {}

	-- Una fila de «Ver todo»: nombre a la izquierda y hasta tres cifras a la derecha.
	local function fila(orden: number, color: Color3, textos: { string }, cabeza: boolean?)
		local caja = UiKit.box(lista, { Name = "Fila", Size = UDim2.new(1, -6, 0, if cabeza then 30 else 28), LayoutOrder = orden }, if cabeza then COLORS.blue:Lerp(COLORS.ink, 0.45) else COLORS.well, 8, true)
		local n = #textos - 1
		local estrecha = ancho < 330 -- en un móvil estrecho el nombre pasa a dos renglones
		local parte = if n <= 1 then 0.36 elseif estrecha then 0.23 else 0.2 -- ancho de cada cifra
		if estrecha and n > 1 and not cabeza then
			caja.Size = UDim2.new(1, -6, 0, 38)
		end
		UiKit.label(caja, { Name = "Nombre", Size = UDim2.new(if (textos[2] or "") == "" then 1 else 1 - parte * n, -10, 1, -8), Position = UDim2.fromOffset(8, 4), Text = textos[1], TextColor3 = color, TextXAlignment = LEFT, TextWrapped = estrecha and n > 1 and not cabeza }, true)
		for i = 1, n do
			UiKit.label(caja, { Name = "Cifra", Size = UDim2.new(parte, -6, 1, -8), Position = UDim2.new(1 - parte * (n - i + 1), 0, 0, 4), Text = textos[i + 1], TextColor3 = if cabeza then ORO else BLANCO, TextXAlignment = Enum.TextXAlignment.Right }, true)
		end
	end

	local escrito = "" -- lo que hay en la lista: solo se rehace si cambia
	local function escribirTodo()
		local estado, i = datos.estado, datos.coleccion
		local g = estado.geodes[i]
		local clave = table.concat({ i, estado.firmas[i], estado.serial, estado.luck, estado.sinceE, estado.sinceL, g.miner, #g.mecas, tostring(ancho < 330) }, "|")
		if clave == escrito then
			return
		end
		escrito = clave
		for _, vieja in lista:GetChildren() do
			if vieja:IsA("Frame") then
				vieja:Destroy()
			end
		end
		lista.CanvasPosition = Vector2.zero
		local orden = 0
		local function poner(color, textos, cabeza)
			orden += 1
			fila(orden, color, textos, cabeza)
		end
		poner(BLANCO, { "EN ESTA GEODA", "" }, true)
		poner(CLARO, { "Robot minero", Gacha.percent(g.miner) })
		poner(CLARO, { "Meca de combate", Gacha.percent(g.meca) })
		for _, id in g.mecas do
			poner(ORO, { "   " .. GeodaMecas.porId[id].nombre, Gacha.percent(g.meca / #g.mecas) })
		end
		poner(BLANCO, { "GARANTÍAS", "" }, true)
		local t = GeodaPanel.textos(estado, i, 0)
		if t.faltaMeca then
			poner(CLARO, { "Meca seguro, como mucho", t.faltaMeca })
		end
		poner(CLARO, { "Robot Épico o mejor", t.faltaE })
		poner(CLARO, { "Robot Legendario o mejor", t.faltaL })
		if t.faltaMeca then
			poner(COLORS.soft, { "Intento: geoda en la que puede salir meca" })
			poner(COLORS.soft, { "Con robot seguro no se gasta intento" })
		end
		poner(COLORS.soft, { "Un meca no cuenta como robot" })
		poner(BLANCO, { "TU SUERTE", "×" .. (string.format("%.2f", estado.luck):gsub("%.", ",")) }, true)
		for _, parte in estado.luckParts or {} do
			poner(CLARO, { parte.name or parte[1], "×" .. (string.format("%.2f", parte.mult or parte[2] or 1):gsub("%.", ",")) })
		end

		local filas, orden2 = {}, {}
		for _, item in Gacha.outcomes(i, estado.luck, estado.sinceE, estado.sinceL) do
			local f = filas[item.base]
			if not f then
				f = { rarity = item.rarity, total = 0 }
				filas[item.base] = f
				table.insert(orden2, item.base)
			end
			local cuanto = item.chance * g.miner / 100
			f[item.mutation or "N"] = (f[item.mutation or "N"] or 0) + cuanto
			f.total += cuanto
		end
		poner(BLANCO, { "ROBOT", "NORMAL", "DORADO", "ARCOÍRIS" }, true)
		table.sort(orden2, function(a, b)
			local ra, rb = Miners.RARITY[filas[a].rarity].order, Miners.RARITY[filas[b].rarity].order
			if ra ~= rb then
				return ra > rb
			end
			return a < b
		end)
		for _, id in orden2 do
			local f = filas[id]
			poner(Miners.RARITY[f.rarity].color:Lerp(BLANCO, 0.35), { Miners.byId[id].name, Gacha.percent(f.N or 0), Gacha.percent(f.G or 0), Gacha.percent(f.A or 0) })
		end
	end

	-- Solo las tarjetas a la vista tienen su 3D: son 53 modelos.
	local enCola = false
	local function revisarTarjetas()
		if enCola then
			return
		end
		enCola = true
		task.defer(function()
			enCola = false
			local arriba = rejilla.AbsolutePosition.Y
			local abajo = arriba + rejilla.AbsoluteSize.Y
			for _, t in tarjetas do
				local y, h = t.carta.frame.AbsolutePosition.Y, t.carta.frame.AbsoluteSize.Y
				local seVe = marco.Visible and vista == "coleccion" and t.carta.frame.Visible and y < abajo + 20 and y + h > arriba - 20
				if seVe and not t.visor then
					local ok, modelo = pcall(t.hacer)
					if ok and modelo then
						t.visor = UiKit.viewport(t.carta.holder, modelo, { Size = UDim2.fromScale(1, 1), ZIndex = 2, ImageColor3 = if t.tiene then BLANCO else SILUETA }, t.frente)
					end
				elseif not seVe and t.visor then
					t.visor:Destroy()
					t.visor = nil
				end
			end
		end)
	end
	rejilla:GetPropertyChangedSignal("CanvasPosition"):Connect(revisarTarjetas)
	rejilla:GetPropertyChangedSignal("AbsoluteSize"):Connect(revisarTarjetas)
	marco:GetPropertyChangedSignal("Visible"):Connect(revisarTarjetas)

	local function construirMeca(id: string): Model
		local def = GeodaMecas.def(id)
		local carpeta = Shared:FindFirstChild("Mecha")
		local modulo = carpeta and carpeta:FindFirstChild("MecaModelos")
		if modulo then
			local ok, modelo = pcall(function()
				return require(modulo).construir(def, { escala = 0.5 })
			end)
			if ok and modelo then
				return modelo
			end
		end
		return require(carpeta.MechaModels).mecha(def, 0.35)
	end

	local function escribirColeccion()
		local estado = datos.estado
		local tiene, total = 0, #GeodaMecas.LISTA
		for i, def in GeodaMecas.LISTA do
			local t = tarjetas[def.id]
			if not t then
				t = { hacer = function() return construirMeca(def.id) end, frente = 0, meca = true }
				t.carta = UiKit.card(rejilla, { Name = def.id, LayoutOrder = i }, function() end)
				t.carta.frame.Selectable = false
				t.carta.setRarity(def.main)
				tarjetas[def.id] = t
			end
			t.tiene = estado.mecas[def.id] == true
			tiene += if t.tiene then 1 else 0
			t.carta.name.Text = if t.tiene then def.nombre else NOMBRES[def.coleccion]
			t.carta.badge.Visible, t.carta.badge.Text, t.carta.badge.BackgroundColor3 = t.tiene, "TUYO", COLORS.green
			if t.visor then
				t.visor.ImageColor3 = if t.tiene then BLANCO else SILUETA
			end
		end
		for i, def in Miners.list do
			local t = tarjetas[def.id]
			local rareza = Miners.RARITY[def.rarity]
			if not t then
				t = { hacer = function() return Models.miner(def.id) end, frente = math.pi }
				t.carta = UiKit.card(rejilla, { Name = def.id, LayoutOrder = 100 + (10 - rareza.order) * 100 + i }, function() end)
				t.carta.frame.Selectable = false
				t.carta.setRarity(rareza.color)
				-- Tres marcas: normal, dorado y arcoíris.
				t.marcas = {}
				for k, marca in { { "", BLANCO }, { "+G", Miners.MUTATIONS.G.color }, { "+A", Miners.MUTATIONS.A.color } } do
					t.marcas[marca[1]] = UiKit.label(t.carta.frame, { Name = "Marca", Size = UDim2.fromOffset(22, 22), Position = UDim2.new(1, -76 + (k - 1) * 23, 0, 5), Text = "★", TextColor3 = marca[2], ZIndex = 4 })
				end
				tarjetas[def.id] = t
			end
			t.tiene = false
			for sufijo, marca in t.marcas do
				local si = estado.dexOwned[def.id .. sufijo] == true
				marca.TextTransparency = if si then 0 else 0.75
				t.tiene = t.tiene or si
			end
			t.carta.name.Text = if t.tiene then def.name else rareza.name
			if t.visor then
				t.visor.ImageColor3 = if t.tiene then BLANCO else SILUETA
			end
		end
		for _, t in tarjetas do
			t.carta.frame.Visible = (t.meca == true) == (seccion == "mecas")
		end
		secciones.mecas.setText("MECAS " .. tiene .. " de " .. total)
		secciones.robots.setText("ROBODÉX " .. estado.dex .. " de " .. #Miners.list * 3)
		for nombre, boton in secciones do
			boton.setColor(if nombre == seccion then COLORS.blue else COLORS.row)
		end
		local siguiente = (estado.dex // Gacha.DEX_STEP + 1) * Gacha.DEX_STEP
		tituloOtra.Text = if seccion == "mecas" then "Salen de las geodas y no se repiten" else "Premio al descubrir " .. siguiente - estado.dex .. " más"
		revisarTarjetas()
	end

	------------------------------------------------------------------ REPARTO DE PIEZAS
	local function colocarFicha(f, x, y, w, h, lado, tope)
		at(f.caja, x, y, w, h)
		at(f.hueco, 6, 6, lado, lado)
		local tx = lado + 12
		local dos = modo ~= "tumbado" -- el nombre, en dos renglones
		local alto1 = if modo == "grande" then 44 elseif dos then 32 else 18
		at(f.nombre, tx, 8, w - tx - 8, alto1)
		f.nombre.TextWrapped = dos
		letra(f.nombre, if modo == "grande" then 19 else 14)
		at(f.cuanto, tx, 8 + alto1 + 2, w - tx - 8, lado - alto1 - 8)
		letra(f.cuanto, tope)
	end

	-- La misma ficha con poca altura: el dibujo pequeño, con el nombre y el % al lado, y debajo a todo lo ancho la frase
	-- del robot o la garantía del meca. `que` = esa pieza. Vale desde 66 px de alto.
	local function fichaBaja(f, x, y, w, h, renglones: number, que: GuiObject)
		local lado = if h >= 92 then math.min(54, h - 46) else math.min(54, h - 30)
		at(f.caja, x, y, w, h)
		at(f.hueco, 5, 4, lado, lado)
		local tx, n = lado + 9, renglones * 14 + 1
		at(f.nombre, tx, 3, w - tx - 5, n)
		f.nombre.TextWrapped = renglones > 1
		letra(f.nombre, 13)
		at(f.cuanto, tx, 3 + n, w - tx - 5, lado + 1 - n)
		letra(f.cuanto, 24)
		if que == barra then
			meca.quedan.Visible = h - lado >= 46
			at(meca.quedan, 6, lado + 5, w - 12, 15)
			letra(meca.quedan, 12)
			at(barra, 4, h - 24, w - 8, 20)
		else
			at(que, 6, lado + 5, w - 12, h - lado - 9)
			letra(que :: any, 12)
		end
	end

	-- Nombre arriba y, debajo, la zona que la abre (en móvil de pie, en dos renglones).
	local function pestana(p, tope, abajo)
		letra(p.nombre, tope)
		p.nombre.Position, p.nombre.Size = UDim2.fromOffset(8, 5), UDim2.new(1, -16, 1, -abajo - 10)
		p.zona.Position, p.zona.Size = UDim2.new(0, 4, 1, -abajo - 5), UDim2.new(1, -8, 0, abajo)
		p.zona.TextWrapped = abajo > 20
		letra(p.zona, 12)
	end

	-- ¿Quedan las fichas demasiado bajas con el reparto de pie normal? Las mismas cuentas que hace él, siempre con dos
	-- filas de botones: así una pantalla no cambia de reparto al quedarse sin monedas.
	local function depieBajo(H: number): boolean
		local lineaY = H - 104 - 78 - 36
		return lineaY - (114 + math.max(184, math.floor((lineaY - 120) * 0.54)) + 6) - 6 < 118
	end

	function colocar()
		local compacto = window.needsCompact(44)
		window.setFill(compacto)
		if compacto then
			local sitio = Ui.available(gui)
			ancho, alto = sitio.X - 28, sitio.Y - 28
			modo = if ancho > alto then "tumbado" else "depie"
			-- Por debajo de estas medidas se encoge todo a la vez: ninguna pieza puede quedarse sin alto.
			local cabe = if modo == "tumbado" then math.min(ancho / 430, alto / (if ancho < 500 then 233 else 213)) else math.min(ancho / 276, alto / 440)
			encoge.Scale = math.clamp(cabe, 0.2, 1)
			ancho, alto = math.floor(ancho / encoge.Scale), math.floor(alto / encoge.Scale)
			at(raiz, 8, 8, ancho, alto)
		else
			modo, ancho, alto = "grande", TAMANO.X - 28, TAMANO.Y - 76
			encoge.Scale = 1
			at(raiz, 14, 62, ancho, alto)
		end
		local W, H = ancho, alto
		local eraApretado = apretado
		apretado = false
		pozo.Visible, meca.quedan.Visible = true, true
		cerrar.frame.Visible = compacto
		at(cerrar.frame, W - 44, 0, 44, 44)
		principal.Visible = vista == "geoda"
		otra.Visible = vista ~= "geoda"
		tituloCorto.Visible = modo == "depie" and vista == "geoda"
		local hay = datos and datos.estado
		local dosBotones = bVale.frame.Visible and hayArreglo()
		local unBoton = bVale.frame.Visible or hayArreglo()
		titulo.Visible = modo == "grande"
		moneda.Visible, bolsa.Visible = modo ~= "tumbado", modo ~= "tumbado"
		luego.Visible = modo ~= "tumbado"
		pago.BackgroundTransparency = if modo == "grande" then 0 else 1
		local borde = pago:FindFirstChildOfClass("UIStroke")
		if borde then
			borde.Enabled = modo == "grande"
		end

		if modo == "grande" then
			for i, p in pestanas do
				at(p.boton.frame, (i - 1) * 252, 0, 244, 50)
				pestana(p, 19, 14)
			end
			bColeccion.setText("COLECCIÓN")
			at(bColeccion.frame, W - 216, 0, 216, 50)
			at(pozo, 0, 60, 372, 334)
			letra(rotulo, 19)
			at(titulo, 384, 60, 588, 26)
			colocarFicha(robot, 384, 90, 288, 196, 118, 48)
			colocarFicha(meca, 684, 90, 288, 196, 118, 48)
			at(robot.frase, 12, 130, 264, 58)
			letra(robot.frase, 16)
			at(meca.quedan, 12, 130, 264, 22)
			letra(meca.quedan, 16)
			at(barra, 12, 156, 264, 30)
			for k, clave in ORDEN do
				at(pastillas[clave].caja, 384 + (k - 1) % 3 * 153, 296 + (k - 1) // 3 * 34, 146, 28)
				letra(pastillas[clave].nombre, 14)
				letra(pastillas[clave].cuanto, 14)
			end
			at(bTodo.frame, W - 124, 296, 124, 62)
			at(linea, 384, 366, 588, 28)
			letra(linea, 16)
			at(pago, 0, 404, 428, 120)
			at(moneda, 16, 12, 34, 34)
			at(cuesta, 58, 12, 150, 34)
			letra(cuesta, 24)
			at(bolsa, 222, 12, 34, 34)
			at(tienes, 264, 12, 160, 34)
			letra(tienes, 24)
			at(saldo, 16, 54, 408, 30)
			at(luego, 16, 92, 408, 18)
			letra(luego, 14)
			at(bTaladrar.frame, W - 314, 418, 300, 92)
			if dosBotones then
				ponerArreglo(440, 414, 204, 48)
				at(bVale.frame, 440, 466, 204, 48)
			else
				ponerArreglo(440, 434, 204, 60)
				at(bVale.frame, 440, 434, 204, 60)
			end
		elseif modo == "tumbado" and H < 270 then
			-- Tumbado y muy bajo (480×270, 568×244): sin roca, y las rarezas a todo lo ancho.
			apretado = true
			pozo.Visible = false
			local tab = math.floor((W - 88 - 24) / 3)
			for i, p in pestanas do
				at(p.boton.frame, (i - 1) * (tab + 6), 0, tab, 44)
				pestana(p, 14, 14)
			end
			bColeccion.setText("")
			at(bColeccion.frame, W - 94, 0, 44, 44)
			local abajo = H - 44
			local estrecho = W < 500 -- el precio y el saldo, en su propia fila: abajo no caben con tres botones
			local lineaY = abajo - (if estrecho then 20 else 0) - 17
			local rarezasY = lineaY - 36
			local ch = rarezasY - 3 - 47
			at(bTodo.frame, 0, 47, 84, ch)
			local cw = math.floor((W - 90 - 6) / 2)
			fichaBaja(robot, 90, 47, cw, ch, 1, robot.frase)
			fichaBaja(meca, 90 + cw + 6, 47, cw, ch, 1, barra)
			local pw = math.floor((W - 8) / 3)
			for k, clave in ORDEN do
				at(pastillas[clave].caja, (k - 1) % 3 * (pw + 4), rarezasY + (k - 1) // 3 * 18, pw, 17)
				letra(pastillas[clave].nombre, 12)
				letra(pastillas[clave].cuanto, 12)
			end
			at(linea, 0, lineaY, W, 15)
			letra(linea, 12)
			local x, lw = 0, 128
			if estrecho then
				local tercio = math.floor(W / 3)
				at(pago, 0, abajo - 20, W, 18)
				at(cuesta, 2, 0, tercio - 6, 17)
				at(tienes, tercio, 0, tercio - 6, 17)
				at(saldo, tercio * 2, 3, W - tercio * 2, 12)
			else
				x, lw = 142, 124
				at(pago, 0, abajo, 136, 44)
				at(cuesta, 2, 0, 132, 18)
				at(tienes, 2, 18, 132, 15)
				at(saldo, 0, 34, 134, 10)
			end
			letra(cuesta, 15)
			letra(tienes, if estrecho then 15 else 13)
			if bVale.frame.Visible then
				at(bVale.frame, x, abajo, lw, 44)
				x += lw + 6
			end
			if hayArreglo() then
				ponerArreglo(x, abajo, lw, 44)
				x += lw + 6
			end
			at(bTaladrar.frame, x, abajo, W - x, 44)
		elseif modo == "tumbado" then
			local tab = math.floor((W - 88 - 24) / 3)
			for i, p in pestanas do
				at(p.boton.frame, (i - 1) * (tab + 6), 0, tab, 44)
				pestana(p, 14, 14)
			end
			bColeccion.setText("")
			at(bColeccion.frame, W - 94, 0, 44, 44)
			local abajo = H - 48 -- la compra, siempre pegada abajo
			local medio = abajo - 22 - 50 -- alto de la franja de la geoda
			local izq = math.floor(W * 0.25)
			at(pozo, 0, 50, izq, medio - 50)
			letra(rotulo, 14)
			at(bTodo.frame, 0, 50 + medio - 44, izq, 44)
			local cx, cw = izq + 6, math.floor((W - izq - 12) / 2)
			local ch = medio - 48
			local lado = math.min(66, ch - 50)
			colocarFicha(robot, cx, 50, cw, ch, lado, 24)
			colocarFicha(meca, cx + cw + 6, 50, cw, ch, lado, 24)
			at(robot.frase, 6, lado + 6, cw - 12, ch - lado - 10)
			letra(robot.frase, 12)
			at(meca.quedan, 6, lado + 4, cw - 12, 16)
			letra(meca.quedan, 12)
			at(barra, 6, ch - 28, cw - 12, 24)
			local pw = math.floor((W - izq - 6 - 8) / 3)
			for k, clave in ORDEN do
				at(pastillas[clave].caja, cx + (k - 1) % 3 * (pw + 4), 50 + ch + 5 + (k - 1) // 3 * 22, pw, 20)
				letra(pastillas[clave].nombre, 12)
				letra(pastillas[clave].cuanto, 12)
			end
			at(linea, 0, abajo - 19, W, 17)
			letra(linea, 12)
			at(pago, 0, abajo, 136, 48)
			at(cuesta, 2, 0, 132, 20)
			letra(cuesta, 16)
			at(tienes, 2, 19, 132, 17)
			letra(tienes, 14)
			at(saldo, 0, 36, 134, 12)
			local lados = if dosBotones then 2 elseif unBoton then 1 else 0
			local lw = if lados == 2 then 116 else 132
			local x = 142
			if bVale.frame.Visible then
				at(bVale.frame, x, abajo, lw, 48)
				x += lw + 6
			end
			if hayArreglo() then
				ponerArreglo(x, abajo, lw, 48)
				x += lw + 6
			end
			at(bTaladrar.frame, x, abajo, W - x, 48)
		elseif depieBajo(H) then
			-- De pie y corto (320×480, 360×640 con dos botones): la roca solo sale si sobra sitio.
			apretado = true
			tituloCorto.Visible, luego.Visible = false, false
			local bw = math.floor((W - 44 - 12) / 2)
			bColeccion.setText("COLECCIÓN")
			at(bColeccion.frame, 0, 0, bw, 44)
			at(bTodo.frame, bw + 6, 0, bw, 44)
			local tab = math.floor((W - 8) / 3)
			for i, p in pestanas do
				at(p.boton.frame, (i - 1) * (tab + 4), 48, tab, 44)
				pestana(p, 13, 14)
			end
			local pagoY = H - (if unBoton then 104 else 56) - 48
			local lineaY = pagoY - 32
			local rarezasY = lineaY - 62
			local sitio = rarezasY - 4 - 96
			local roca = sitio - 106
			pozo.Visible = roca >= 70
			local fy = 96
			if pozo.Visible then
				at(pozo, 0, 96, W, roca)
				letra(rotulo, 14)
				fy += roca + 6
			end
			local cw, ch = math.floor((W - 6) / 2), math.min(140, rarezasY - 4 - fy)
			fichaBaja(robot, 0, fy, cw, ch, 2, robot.frase)
			fichaBaja(meca, cw + 6, fy, cw, ch, 2, barra)
			local pw = math.floor((W - 4) / 2)
			for k, clave in ORDEN do
				at(pastillas[clave].caja, (k - 1) % 2 * (pw + 4), rarezasY + (k - 1) // 2 * 20, pw, 18)
				letra(pastillas[clave].nombre, 12)
				letra(pastillas[clave].cuanto, 12)
			end
			at(linea, 0, lineaY, W, 28)
			letra(linea, 12)
			at(pago, 0, pagoY, W, 44)
			local mitad = math.floor(W / 2)
			at(moneda, 2, 1, 20, 20)
			at(cuesta, 25, 1, mitad - 29, 20)
			letra(cuesta, 16)
			at(bolsa, mitad + 2, 1, 20, 20)
			at(tienes, mitad + 25, 1, mitad - 27, 20)
			letra(tienes, 16)
			at(saldo, 0, 24, W, 20)
			at(bTaladrar.frame, 0, pagoY + 48, W, 54)
			local lw = if dosBotones then mitad - 3 else W
			ponerArreglo(0, H - 44, lw, 44)
			at(bVale.frame, if dosBotones then mitad + 3 else 0, H - 44, lw, 44)
		else
			at(tituloCorto, 4, 8, W - 44 - 160 - 16, 28)
			bColeccion.setText("COLECCIÓN")
			at(bColeccion.frame, W - 44 - 6 - 156, 0, 156, 44)
			local tab = math.floor((W - 8) / 3)
			for i, p in pestanas do
				at(p.boton.frame, (i - 1) * (tab + 4), 50, tab, 58)
				pestana(p, 14, 27)
			end
			local botones = if unBoton then 104 else 56
			local pagoY = H - botones - 78
			local lineaY = pagoY - 36
			local libre = lineaY - 114 - 6 -- geoda y fichas
			local g1 = math.max(184, math.floor(libre * 0.54))
			local dw = 140
			at(pozo, 0, 114, W - dw - 6, g1)
			letra(rotulo, 14)
			local ph = math.floor((g1 - 44 - 6 - 15) / 6)
			for k, clave in ORDEN do
				at(pastillas[clave].caja, W - dw, 114 + (k - 1) * (ph + 3), dw, ph)
				letra(pastillas[clave].nombre, 12)
				letra(pastillas[clave].cuanto, 12)
			end
			at(bTodo.frame, W - dw, 114 + g1 - 44, dw, 44)
			local fy = 114 + g1 + 6
			local fw, fh = math.floor((W - 6) / 2), lineaY - fy - 6
			local lado = math.min(62, fh - 58)
			colocarFicha(robot, 0, fy, fw, fh, lado, 24)
			colocarFicha(meca, fw + 6, fy, fw, fh, lado, 24)
			at(robot.frase, 6, lado + 8, fw - 12, fh - lado - 14)
			letra(robot.frase, 14)
			at(meca.quedan, 6, lado + 8, fw - 12, 18)
			letra(meca.quedan, 14)
			at(barra, 6, fh - 32, fw - 12, 26)
			at(linea, 0, lineaY, W, 32)
			letra(linea, 14)
			at(pago, 0, pagoY, W, 74)
			local mitad = math.floor(W / 2)
			at(moneda, 2, 1, 26, 26)
			at(cuesta, 32, 1, mitad - 36, 26)
			letra(cuesta, 19)
			at(bolsa, mitad + 2, 1, 26, 26)
			at(tienes, mitad + 32, 1, mitad - 34, 26)
			letra(tienes, 19)
			at(saldo, 0, 31, W, 22)
			at(luego, 2, 56, W - 4, 16)
			letra(luego, 12)
			at(bTaladrar.frame, 0, H - botones, W, 54)
			local lw = if dosBotones then mitad - 3 else W
			ponerArreglo(0, H - 44, lw, 44)
			at(bVale.frame, if dosBotones then mitad + 3 else 0, H - 44, lw, 44)
		end
		letra(textoBarra, if modo == "grande" then 14 else 12)
		letra(textoSaldo, if modo == "grande" then 16 else 14)
		textoSaldo.Visible = modo ~= "tumbado"
		meca.caja.ClipsDescendants, robot.caja.ClipsDescendants = apretado, apretado

		-- Las otras dos vistas: barra de arriba y lista o tarjetas en todo lo demás.
		local altoBarra = if compacto then 44 else 50
		at(bVolver.frame, 0, 0, if modo == "depie" then 96 else 130, altoBarra)
		local finBarra = if compacto then W - 50 else W
		local arriba = altoBarra + 8
		if vista == "todo" then
			at(tituloOtra, (if modo == "depie" then 96 else 130) + 12, 8, finBarra - (if modo == "depie" then 96 else 130) - 20, altoBarra - 16)
			letra(tituloOtra, if modo == "depie" then 16 else 24)
		else
			local x0 = (if modo == "depie" then 0 else 138)
			local y0 = if modo == "depie" then altoBarra + 6 else 0
			local total = (if modo == "depie" then W else finBarra) - x0
			local sw = if modo == "grande" then 230 else math.floor((total - 6) / 2)
			at(secciones.mecas.frame, x0, y0, sw, altoBarra)
			at(secciones.robots.frame, x0 + sw + 6, y0, sw, altoBarra)
			if modo == "grande" then
				at(tituloOtra, x0 + sw * 2 + 22, 10, W - x0 - sw * 2 - 22, 30)
				letra(tituloOtra, 16)
			elseif modo == "depie" then
				at(tituloOtra, 104, 6, finBarra - 108, 32)
				letra(tituloOtra, 14)
				arriba = altoBarra * 2 + 14
			end
			tituloOtra.Visible = modo ~= "tumbado"
		end
		if vista == "todo" then
			tituloOtra.Visible = true
		end
		secciones.mecas.frame.Visible, secciones.robots.frame.Visible = vista == "coleccion", vista == "coleccion"
		at(lista, 0, arriba, W, H - arriba)
		at(rejilla, 0, arriba, W, H - arriba)
		lista.Visible, rejilla.Visible = vista == "todo", vista == "coleccion"
		local celda = rejilla:FindFirstChildOfClass("UIGridLayout")
		if celda then
			local columnas = math.max(2, math.floor((W - 24) / (if modo == "grande" then 158 else 128)))
			local cw = math.floor((W - 24) / columnas) - 10
			celda.CellSize = UDim2.fromOffset(cw, math.floor(cw * 1.08))
		end
		if apretado ~= eraApretado then
			pintar() -- los textos cortos
		end
		if hay and vista == "todo" then
			tituloOtra.Text = "Lo que puede salir en " .. NOMBRES[datos.coleccion]
			escribirTodo()
		elseif hay and vista == "coleccion" then
			escribirColeccion()
		end
	end

	------------------------------------------------------------------ PINTAR
	function pintar()
		local estado = datos and datos.estado
		if not estado then
			bVale.frame.Visible = false
			for _, b in arreglos do
				b.frame.Visible = false
			end
			bTaladrar.setColor(COLORS.grey)
			bTaladrar.setText("CARGANDO")
			linea.Text = datos and datos.aviso and datos.aviso.texto or "Cargando tus geodas…"
			return
		end
		local i = datos.coleccion
		local g = estado.geodes[i]
		local t = GeodaPanel.textos(estado, i, datos.mochila or 0)
		local color = Gacha.CAPSULES[i].color
		for k, p in pestanas do
			local abierta = estado.unlocked[k]
			p.boton.setColor(if k == i then COLORS.blue elseif abierta then COLORS.row else COLORS.grey)
			p.nombre.TextColor3 = if k == i or abierta then BLANCO else COLORS.soft
			p.zona.Text = if abierta then "Zonas " .. Gacha.CAPSULES[k].firstZone .. " a " .. Gacha.CAPSULES[k].lastZone
				elseif apretado then "Desde zona " .. Gacha.CAPSULES[k].firstZone
				else "En " .. zona(k)
		end
		brillo:SetAttribute("Color", color)
		rotulo.Text = if t.abierta then "GEODA DE " .. NOMBRES[i] else "CERRADA"
		rotulo.TextColor3 = if t.abierta then color:Lerp(BLANCO, 0.45) else COLORS.soft
		if marco.Visible then
			local roca = visor(piedra, piedras, "geoda" .. i, function()
				return require(Shared.GeodaModelo).geoda(i)
			end)
			if roca then
				roca.ImageColor3 = if t.abierta then BLANCO else RGB(90, 98, 122)
			end
			local muestra = (Miners.capsulePool[i].E or Miners.capsulePool[i].R)[1]
			visor(robot.hueco, robot.modelos, muestra, function()
				return Models.miner(muestra)
			end, math.pi)
			local ultimo = nil
			for _, def in GeodaMecas.LISTA do
				if def.coleccion == i then
					ultimo = def.id
				end
			end
			local id = g.mecas[1] or ultimo
			local figura = id and visor(meca.hueco, meca.modelos, id, function()
				return construirMeca(id)
			end)
			if figura then
				figura.ImageColor3 = if estado.mecas[id] then BLANCO else SILUETA
			end
		end
		robot.cuanto.Text, meca.cuanto.Text = t.robot, t.meca
		robot.cuanto.TextColor3 = if g.miner > 0 then ORO else COLORS.soft
		meca.cuanto.TextColor3 = if g.meca > 0 then ORO else COLORS.soft
		robot.frase.Text = if apretado then t.fraseCorta else t.fraseRobot
		meca.quedan.Text = t.quedan
		ponerBarra(t.parte, if modo == "grande" then t.garantia else t.garantiaCorta, if g.seguro then COLORS.gold else COLORS.purple)
		for _, clave in ORDEN do
			pastillas[clave].cuanto.Text = Gacha.percent(g.odds[clave] or 0)
		end

		cuesta.Text, tienes.Text = t.cuesta, t.tienes
		tienes.TextColor3 = if t.falta > 0 then COLORS.cantAfford else BLANCO
		ponerSaldo(t.llega, t.saldo, if t.falta > 0 then COLORS.orange else COLORS.green)
		luego.Text = if t.descuento and t.luego then t.descuento .. " · " .. t.luego else t.descuento or t.luego or ""

		local espera = datos.guardando == true -- una compra a medio guardar: no se deja hacer otra
		local hayVale = t.abierta and estado.tickets > 0 and not espera
		local leFalta = t.abierta and t.falta > 0 and not espera
		bVale.setText((if apretado and modo == "tumbado" then "VALE (" else "USAR VALE (") .. estado.tickets .. ")")
		bVale.frame.Visible = hayVale
		for texto, b in arreglos do
			b.frame.Visible = leFalta and texto == t.arreglo
		end
		local puede = t.abierta and t.falta == 0 and not datos.comprando and not espera
		bTaladrar.setColor(if puede then COLORS.green else COLORS.grey)
		bTaladrar.setText(if espera then "GUARDANDO…"
			elseif not t.abierta then "CERRADA"
			elseif datos.comprando then "ABRIENDO"
			else t.boton)
		-- El mando empieza en lo que se puede pulsar.
		bTaladrar.frame.SelectionOrder = if puede then 1 else 4

		local dicho = datos.aviso
		linea.Text = if espera then "Guardando tu geoda… Tu premio aparecerá aquí" elseif dicho then dicho.texto elseif (modo == "tumbado" or apretado) and t.abierta and t.luego and not g.seguro and not g.forced then t.luego else t.linea
		linea.TextColor3 = if dicho and dicho.malo then RGB(255, 176, 150) elseif dicho then ORO else CLARO
	end

	------------------------------------------------------------------ ABRIR, CERRAR Y GIRAR
	local repartido = ""
	local function refrescar()
		pintar()
		-- Se recoloca solo si ha cambiado algo que mueve piezas (o la vista de detalle tiene datos nuevos).
		local clave = table.concat({ tostring(bVale.frame.Visible), tostring(hayArreglo()), vista, modo }, "|")
		if clave ~= repartido or vista ~= "geoda" then
			colocar()
			repartido = table.concat({ tostring(bVale.frame.Visible), tostring(hayArreglo()), vista, modo }, "|")
		end
	end
	marco:GetPropertyChangedSignal("Visible"):Connect(function()
		if marco.Visible then
			colocar()
			pintar()
		end
	end)
	Ui.onResize(gui, function()
		if marco.Visible then
			colocar()
			pintar()
		end
	end)
	-- MANDO. PanelNav elige el botón de menor SelectionOrder: lo que se puede hacer ahora, y la X la última.
	local equis = marco:FindFirstChild("Cerrar")
	if equis then
		equis.SelectionOrder = 40
	end
	-- En VER TODO y en la colección no hay botones más abajo: las dos palancas y la cruceta mueven la lista.
	local CRUCETA = { [Enum.KeyCode.DPadUp] = 1, [Enum.KeyCode.DPadDown] = -1 }
	local empuje = {} -- lo que está empujando cada una: 1 sube, -1 baja
	UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.Thumbstick1 or input.KeyCode == Enum.KeyCode.Thumbstick2 then
			empuje[input.KeyCode] = if math.abs(input.Position.Y) > 0.2 then input.Position.Y else nil
		end
	end)
	UserInputService.InputBegan:Connect(function(input)
		if CRUCETA[input.KeyCode] then
			empuje[input.KeyCode] = CRUCETA[input.KeyCode]
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if CRUCETA[input.KeyCode] then
			empuje[input.KeyCode] = nil
		end
	end)
	RunService.PreRender:Connect(function(dt)
		if marco.Visible and vista ~= "geoda" and next(empuje) ~= nil then
			local cuanto = 0
			for _, v in empuje do
				cuanto += v
			end
			local que = if vista == "todo" then lista else rejilla
			que.CanvasPosition = Vector2.new(0, math.max(0, que.CanvasPosition.Y - math.clamp(cuanto, -1, 1) * 900 * dt))
		end
		if marco.Visible and vista == "geoda" and not marco:GetAttribute("Revelando") and not Theme.reducedMotion() then
			local t = os.clock()
			for _, girar in giros do
				girar(0.55 + t * 0.5 % (math.pi * 2))
			end
		end
	end)
	Controles.window(marco, atras)
	colocar()

	return {
		frame = marco,
		pintar = function(nuevos)
			datos = nuevos
			refrescar()
		end,
		abrir = function(cual: string?)
			vista = cual or "geoda"
			table.clear(empuje)
			window.open()
			colocar()
		end,
		cerrar = function()
			vista = "geoda"
			window.close()
		end,
		visible = function(): boolean
			return marco.Visible
		end,
	}
end

return GeodaPanel
