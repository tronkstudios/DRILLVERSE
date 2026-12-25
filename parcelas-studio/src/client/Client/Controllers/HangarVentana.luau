-- VENTANA DEL HANGAR DE MECAS. «CATÁLOGO»: los ocho en orden, para qué sirve cada uno, lo que cuesta y lo que falta.
-- «MIS MECAS»: equipar y pintar los tuyos. Solo pinta y avisa: qué pone el botón lo dice HangarEstado y lo que pasa al
-- pulsarlo lo hace HangarController (acciones), que le pregunta al servidor.
-- Hay dos versiones con las MISMAS piezas: la grande, escalada, y la de móvil, a pantalla completa y tamaño real
-- (UiKit.window con ownCompact). Colocar() da sitio a cada pieza y pintar() la rellena: no se crea nada dos veces.
local GuiService = game:GetService("GuiService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local player = game:GetService("Players").LocalPlayer
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Catalogo = require(Shared.Mecha.MecaCatalogo)
local Config = require(Shared.Mecha.MechaConfig)
local Icons = require(Shared.Icons)
local NumberFormat = require(Shared.NumberFormat)
local Controles = require(script.Parent.Controles)
local Estado = require(script.Parent.HangarEstado)
local Filigrana = require(script.Parent.Filigrana)
local Mini = require(script.Parent.HangarMini)
local Modelo = require(script.Parent.HangarModelo)
local Motion = require(script.Parent.Motion)
local SoundController = require(script.Parent.SoundController)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local UiKit = require(script.Parent.UiKit)

local COLORS, WHITE = UiKit.COLORS, Color3.new(1, 1, 1)
local SIZE, PAGE = Vector2.new(900, 486), Vector2.new(872, 362) -- PAGE = SIZE - (28, 124), lo que deja UiKit.window
local TABS = { "CATÁLOGO", "MIS MECAS" }
local BOTON = 48 -- el más bajo de la ventana: si al encoger no llega a 44 píxeles de verdad, sale la de móvil
local GIRO, PAUSA = 0.55, 1.5 -- vueltas solas (radianes por segundo) y lo que tardan en volver tras arrastrar
local CENTRO, DERECHA = Enum.TextXAlignment.Center, Enum.TextXAlignment.Right
local ETIQUETA = { -- la del rincón de la ficha, según el caso de Estado.boton
	obra = { "MONTANDO", COLORS.orange }, puesto = { "PUESTO", COLORS.blue }, tuyo = { "TUYO", COLORS.green }, orden = { "BLOQUEADO", COLORS.grey },
}
local SIGUIENTE, DE_GEODA = { "SIGUIENTE", COLORS.gold }, { "DE GEODA", COLORS.purple }

local Ventana = {}

local function at(o: any, x: number, y: number, w: number, h: number)
	o.Position, o.Size = UDim2.fromOffset(math.floor(x), math.floor(y)), UDim2.fromOffset(math.floor(w), math.floor(h))
end
local function redondo(o: Instance, radio: number)
	UiKit.new("UICorner", { CornerRadius = UDim.new(0, radio) }, o)
end

-- acciones = { leer() -> estado, tramite, elegir(id), principal(id), pintar(n), abierta(), cerrada() }
function Ventana.crear(acciones: any): any
	local gui = UiKit.new("ScreenGui", { Name = "HangarDeMecas", ResetOnSpawn = false, DisplayOrder = 5, ZIndexBehavior = Enum.ZIndexBehavior.Sibling }, player:WaitForChild("PlayerGui"))
	local window = UiKit.window(gui, "Mecas", "MIS MECAS", if Icons.has("meca") then "meca" else "robot", COLORS.purple, SIZE, TABS)
	window.ownCompact = true
	Controles.window(window.frame, window.close) -- fondo oscuro, foco del mando y B para cerrar
	window.frame.Cerrar.SelectionOrder = 40 -- lo último: si no, el mando empezaría en la X
	local v: any = { window = window, elegido = {} :: { [number]: any } }
	local compacta, room = false, PAGE

	------------------------------------------------------------------ MARCO
	local function dial(padre: Instance, props: { [string]: any }, escala: number): TextLabel
		local caja = UiKit.box(padre, props, COLORS.well, 18, true)
		local icono = Icons.new(caja, "coin", { Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(6, 5), ZIndex = 3 })
		local cifra = UiKit.label(caja, { Size = UDim2.new(1, -44, 0, 26), Position = UDim2.fromOffset(38, 6), TextXAlignment = Enum.TextXAlignment.Left })
		Filigrana.dial(caja, icono, cifra, "r5", escala)
		return cifra
	end
	local titulo = window.header:FindFirstChildWhichIsA("TextLabel")
	if titulo then
		titulo.Size = UDim2.fromOffset(330, 38) -- hueco para las monedas
	end
	local monedasGrande = dial(window.header, { Name = "Monedas", Size = UDim2.fromOffset(124, 36), Position = UDim2.new(1, -180, 0, 9) }, 0.26)
	local raiz = UiKit.new("Frame", { Name = "Compacta", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, window.frame)
	Theme.padding(raiz, 8)
	UiKit.button(raiz, { Name = "CerrarCompacta", Size = UDim2.fromOffset(48, 48), AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), SelectionOrder = 40 }, "X", COLORS.red, nil, window.close)
	local monedasMovil = dial(raiz, { Name = "Monedas", Size = UDim2.fromOffset(120, 40) }, 0.28)
	local bolsa = raiz:FindFirstChild("Monedas") :: Frame
	local pestanas = {}
	for i, texto in TABS do
		pestanas[i] = UiKit.button(raiz, { Name = "Pestana" .. i, Size = UDim2.fromOffset(130, BOTON) }, texto, COLORS.row, nil, function()
			window.setTab(i)
		end)
	end
	-- La página del móvil solo se desplaza si la pantalla es tan baja que no cabe todo.
	local pagina = UiKit.new("ScrollingFrame", {
		Name = "Pagina", BackgroundTransparency = 1, BorderSizePixel = 0, CanvasSize = UDim2.new(), ScrollBarThickness = 5,
		ScrollBarImageColor3 = COLORS.soft, ScrollingDirection = Enum.ScrollingDirection.Y,
	}, raiz)

	------------------------------------------------------------------ PIEZAS
	local cuerpo = UiKit.new("Frame", { Name = "Cuerpo", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
	local foto = UiKit.box(cuerpo, { Name = "Foto" }, COLORS.well, 14, true)
	local visor = Modelo.visor(foto, { Size = UDim2.fromScale(1, 1) })
	local tirador = UiKit.new("TextButton", {
		Name = "Girar", Text = "", AutoButtonColor = false, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Selectable = false, ZIndex = 2,
	}, foto)
	local ficha = UiKit.box(cuerpo, { Name = "Ficha" }, COLORS.row, 14, true)
	local nombre = Theme.text(ficha, "title", { Name = "Nombre" })
	local etiqueta = UiKit.tag(ficha, { Name = "Estado", AnchorPoint = Vector2.new(1, 0) }, "TUYO", COLORS.green)
	local lema = Theme.text(ficha, "body", { Name = "Lema", TextColor3 = COLORS.soft })
	local ventajas = {}
	for i, dato in Estado.ventajas(1, { nivel = 0 }) do
		local fila = UiKit.box(ficha, { Name = "Ventaja" .. i }, COLORS.well, 10, true)
		ventajas[i] = {
			fila = fila,
			icono = Icons.new(fila, dato.icono, { AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0) }),
			texto = Theme.text(fila, "body", { Name = "Texto" }),
			antes = Theme.text(fila, "caption", { Name = "Antes", TextColor3 = COLORS.soft }),
		}
	end
	local moneda = Icons.new(ficha, "coin", {})
	local precio = Theme.text(ficha, "title", { Name = "Precio", TextColor3 = Theme.COLORS.coins })
	precio:SetAttribute("Tutorial", "mecaPrecio")
	local saldo = Theme.text(ficha, "body", { Name = "Saldo", TextColor3 = COLORS.soft, TextXAlignment = DERECHA })
	local barra, ponBarra = Theme.bar(ficha, { Name = "Ahorro" }, COLORS.gold)
	local ayuda = Theme.text(ficha, "label", { Name = "Ayuda", wrap = true })
	-- Dos botones en el mismo sitio y uno a la vista: el dibujo de UiKit.button y la marca de la guía son fijos. El orden
	-- -1 hace que el mando empiece en el que se ve.
	local function principal()
		acciones.principal(v.elegido[window.tab])
	end
	local botones = {
		comprar = UiKit.button(ficha, { Name = "Comprar", Size = UDim2.fromOffset(200, 56), SelectionOrder = -1 }, "COMPRAR", COLORS.green, "coin", principal),
		equipar = UiKit.button(ficha, { Name = "Equipar", Size = UDim2.fromOffset(200, 56), SelectionOrder = -1, Visible = false }, "EQUIPAR", COLORS.blue, nil, principal),
	}
	botones.comprar.frame:SetAttribute("Tutorial", "mecaComprar")
	botones.equipar.frame:SetAttribute("Tutorial", "mecaEquipar")
	local dibujoMoneda = botones.comprar.frame:FindFirstChild("Icon")

	-- Pinturas: una muestra por bote, con sus tres colores. La primera son los de fábrica del meca que se ve.
	local rotulo = Theme.text(ficha, "label", { Name = "Pintura" })
	local botes = {}
	for i in Config.Paints do
		local b = UiKit.new("TextButton", { Name = "Bote" .. i, Text = "", AutoButtonColor = false, BorderSizePixel = 0 }, ficha)
		redondo(b, 12)
		local borde = UiKit.new("UIStroke", { Thickness = 3, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, b)
		local franja = UiKit.new("Frame", { Name = "Franja", BorderSizePixel = 0, Size = UDim2.new(1, -12, 0.26, 0), Position = UDim2.new(0, 6, 0.62, 0) }, b)
		redondo(franja, 5)
		local luz = UiKit.new("Frame", { Name = "Luz", BorderSizePixel = 0, Size = UDim2.fromOffset(12, 12), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.34) }, b)
		redondo(luz, 6)
		Motion.press(b)
		b.Activated:Connect(function()
			SoundController.play("click")
			acciones.pintar(i)
		end)
		botes[i] = { boton = b, borde = borde, franja = franja, luz = luz }
	end

	-- Tira de mecas. Las casillas se crean cuando hacen falta y se reaprovechan entre pestañas.
	local tira = UiKit.new("ScrollingFrame", {
		Name = "Tira", BackgroundTransparency = 1, BorderSizePixel = 0, CanvasSize = UDim2.new(), ScrollBarThickness = 4, ScrollBarImageColor3 = COLORS.soft,
		ScrollingDirection = Enum.ScrollingDirection.X,
	}, cuerpo)
	tira:SetAttribute("Tutorial", "mecaCatalogo")
	local casillas = {}
	local function casilla(i: number): any
		if casillas[i] then
			return casillas[i]
		end
		local c: any = { boton = UiKit.new("TextButton", { Name = "Meca" .. i, Text = "", AutoButtonColor = false, BackgroundColor3 = COLORS.row, BorderSizePixel = 0 }, tira) }
		redondo(c.boton, 12)
		c.borde = UiKit.new("UIStroke", { Thickness = 3, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, c.boton)
		c.mini = Mini.nuevo(c.boton)
		c.pie = Theme.text(c.boton, "caption", { Name = "Pie", TextXAlignment = CENTRO })
		c.candado = Icons.new(c.boton, "lock", { Size = UDim2.fromOffset(20, 20), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -4, 0, 4), ZIndex = 3 })
		Motion.press(c.boton)
		c.boton.Activated:Connect(function()
			SoundController.play("click")
			v.elegir(c.id, true)
		end)
		casillas[i] = c
		return c
	end
	local nota = UiKit.box(tira, { Name = "Nota", Visible = false }, COLORS.well, 12, true)
	local dibujoNota = Icons.new(nota, "capsule", { Size = UDim2.fromOffset(28, 28), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0) })
	local textoNota = Theme.text(nota, "caption", {
		Name = "Texto", wrap = true, TextYAlignment = Enum.TextYAlignment.Center, TextColor3 = COLORS.soft, Text = "Algunos mecas solo salen de las geodas",
		Position = UDim2.fromOffset(42, 0), Size = UDim2.new(1, -48, 1, 0),
	})

	------------------------------------------------------------------ COLOCAR
	local function lista(s): { any }
		return if window.tab == 2 then s.mios else Catalogo.LISTA
	end
	local function colocar(cuantos: number, conNota: boolean)
		local W, H = room.X, room.Y
		local mios = window.tab == 2
		local dePie = compacta and W < H
		-- Móviles tumbados con muy poco alto (la barra de Roblox se queda con su parte): la tira va de pie, a la izquierda.
		local estrecha = compacta and not dePie and W < 500 -- (480×270): además, el botón a lo ancho y a la vista; lo que no cabe, debajo
		local baja = compacta and not dePie and (H < 231 or estrecha)
		local justa = compacta and not dePie and (baja or W < 600) -- los móviles más pequeños, tumbados
		-- La tira: ocho a lo ancho, o dos filas de cuatro con el móvil de pie. Si hay más, se desplaza.
		local hueco = if compacta then 6 else 8
		local columnas, filas = if dePie then 4 elseif not baja then 8 elseif W >= 620 then 2 else 1, if dePie then 2 else 1
		local ancho = if baja then 54 else math.floor((W - hueco * (columnas - 1)) / columnas)
		local alto = if not compacta then 84 elseif dePie then 50 elseif baja then math.clamp((H - 3 * hueco) // 4, 44, 50) elseif H >= 250 then 52 elseif H >= 236 then BOTON else 45
		local m = if not compacta then 12 elseif dePie then 10 else 8 -- margen de dentro de la ficha
		local fichaAlto = if not dePie then 0 elseif mios then 300 else 250
		if dePie and H - fichaAlto - 2 * alto - hueco - 16 < 110 then
			filas = 1
		end
		local tiraAlto = alto * filas + hueco * (filas - 1)
		-- De pie y sin sitio para todo: la tira pasa abajo del todo y el botón se queda a la vista.
		local corto = dePie and H < 110 + fichaAlto + tiraAlto + 16
		local vistaCorta = math.max(110, H - 8 - (if mios then 170 else fichaAlto))
		local total = if corto then vistaCorta + fichaAlto + tiraAlto + 16 elseif dePie then H elseif estrecha then H + (if mios then 122 else 56) elseif baja then math.max(H, 178) else math.max(H, 178 + 8 + tiraAlto)
		-- La página del móvil sobresale 4 px por cada lado: ahí van los bordes de las piezas, que si no saldrían cortados.
		cuerpo.Position = if compacta then UDim2.fromOffset(4, 4) else UDim2.new()
		cuerpo.Size = if compacta then UDim2.new(1, -8, 0, total) else UDim2.fromScale(1, 1)
		pagina.CanvasSize = UDim2.fromOffset(0, if total > H then total + 8 else 0)
		tira.ScrollingDirection = if baja then Enum.ScrollingDirection.Y else Enum.ScrollingDirection.X
		local fw, fh
		if corto then
			at(foto, 0, 0, W, vistaCorta)
			at(ficha, 0, vistaCorta + 8, W, fichaAlto)
			at(tira, -4, vistaCorta + fichaAlto + 12, W + 8, tiraAlto + 8)
			fw, fh = W - 2 * m, fichaAlto - 2 * m
		elseif dePie then
			local vista = total - fichaAlto - tiraAlto - 16
			at(foto, 0, 0, W, vista)
			at(tira, -4, vista + 4, W + 8, tiraAlto + 8)
			at(ficha, 0, vista + tiraAlto + 16, W, fichaAlto)
			fw, fh = W - 2 * m, fichaAlto - 2 * m
		elseif baja then
			local x = columnas * ancho + (columnas - 1) * hueco + 10
			local vista, visto = if columnas == 2 then 176 else 128, if estrecha then H else total
			at(tira, -4, -4, x - 2, visto + 8)
			at(foto, x, 0, vista, visto)
			at(ficha, x + vista + 8, 0, W - x - vista - 8, total)
			fw, fh = W - x - vista - 8 - 2 * m, visto - 2 * m
		else
			local arriba = total - tiraAlto - 8
			local vista = if compacta then math.floor(W * (if justa then 0.325 else 0.315)) else 330
			local sep = if compacta then 8 else 12
			at(foto, 0, 0, vista, arriba)
			at(ficha, vista + sep, 0, W - vista - sep, arriba)
			at(tira, -4, arriba + 4, W + 8, tiraAlto + 8)
			fw, fh = W - vista - sep - 2 * m, arriba - 2 * m
		end
		local porFila = if baja then columnas else math.max(columnas, math.ceil(cuantos / filas))
		for i = 1, cuantos do
			local c = casilla(i)
			at(c.boton, 4 + (i - 1) % porFila * (ancho + hueco), 4 + (i - 1) // porFila * (alto + hueco), ancho, alto)
			local lado = alto - 20
			c.mini.marco.Position, c.mini.marco.Size = UDim2.new(0.5, 0, 0, 3), UDim2.fromOffset(lado, lado)
			at(c.pie, 2, alto - 17, ancho - 4, 15)
		end
		local fin = if cuantos <= porFila then cuantos else porFila
		dibujoNota.Visible = not baja
		textoNota.Position, textoNota.Size = UDim2.fromOffset(if baja then 5 else 42, 0), UDim2.new(1, if baja then -8 else -48, 1, 0)
		if baja then
			local y = 4 + math.ceil(cuantos / columnas) * (alto + hueco)
			local largo = if columnas == 2 then 58 else 104
			at(nota, 4, y, columnas * ancho + (columnas - 1) * hueco, largo)
			tira.CanvasSize = UDim2.fromOffset(0, if conNota then y + largo + 4 else y - hueco + 4)
		elseif conNota then -- detrás del último
			local largo = math.max(ancho * 2 + hueco, 170)
			at(nota, 4 + fin * (ancho + hueco), 4, largo, alto)
			tira.CanvasSize = UDim2.fromOffset(math.max(8 + fin * (ancho + hueco) + largo, 0), 0)
		else
			tira.CanvasSize = UDim2.fromOffset(8 + fin * (ancho + hueco) - hueco, 0)
		end

		-- La ficha, de arriba abajo.
		local function en(o: any, x: number, y: number, w: number, h: number)
			at(o, m + x, m + y, w, h)
		end
		local grande = not compacta
		nombre.TextSize = if grande then Theme.TEXT.title.size else Theme.TEXT.heading.size
		local alza = if grande then 28 elseif dePie then 24 else 21
		en(nombre, 0, 0, fw, alza)
		v.anchoNombre, v.sinEtiqueta = fw, estrecha -- pintar() le quita lo que ocupa la etiqueta, si está
		etiqueta.Position = UDim2.new(1, -m, 0, m)
		lema.Visible = grande
		en(lema, 0, 31, fw, 20)
		local bw, bh = if dePie or estrecha then fw elseif grande then 200 elseif justa then 176 else 190, if grande then 56 elseif dePie then 50 else BOTON
		if justa and mios and not estrecha then
			bw = fw - 200
		end
		for _, b in botones do
			en(b.frame, fw - bw, fh - bh, bw, bh)
		end
		local libre = if dePie or estrecha then fw else fw - bw - (if grande then 14 else 10) -- lo que queda a la izquierda del botón
		ayuda.TextSize = if libre < 230 or estrecha then Theme.TEXT.caption.size else Theme.TEXT.label.size
		if mios then
			local y = if grande then 56 else alza + 4
			lema.Visible = grande
			v.resumen.TextSize = if justa then Theme.TEXT.caption.size else Theme.TEXT.label.size
			en(v.resumen, 0, y, fw, if dePie then 36 elseif estrecha then 30 else 18)
			y += if dePie then 40 elseif estrecha then 33 elseif grande then 24 else 21
			if dePie or estrecha then -- el botón antes que las pinturas: así se ve siempre
				local tope = if estrecha then fh - bh else y + 38
				en(ayuda, 0, y, fw, tope - y - 4)
				for _, b in botones do
					en(b.frame, 0, tope, bw, bh)
				end
				y = tope + bh + 8
				en(rotulo, 0, y, fw, 18)
				local w = math.floor((fw - 18) / 4)
				for i, bote in botes do
					en(bote.boton, (i - 1) % 4 * (w + 6), y + 20 + (i - 1) // 4 * 50, w, 44)
				end
			elseif justa then -- cuatro y cuatro a la izquierda; a la derecha, la ayuda y el botón
				en(rotulo, 0, y, 190, 16)
				for i, bote in botes do
					en(bote.boton, (i - 1) % 4 * 48, y + 18 + (i - 1) // 4 * 48, 44, 44)
				end
				en(ayuda, 200, y, fw - 200, fh - bh - y - 6)
			else
				en(rotulo, 0, y, fw, 18)
				local g = math.min(8, math.floor((fw - 8 * BOTON) / 7))
				local w = math.min(math.floor((fw - g * 7) / 8), 72)
				for i, bote in botes do
					en(bote.boton, (i - 1) * (w + g), y + 20, w, BOTON)
				end
				y += 20 + BOTON + 6
				local desde = if grande then fh - bh else y + 2
				en(ayuda, 0, desde, libre, fh - desde)
			end
			return
		end
		local y = if grande then 58 else alza + 4
		local filaAlto = if grande then 40 elseif dePie then 26 elseif fh >= 230 then 32 elseif fh >= 176 then 25 else 22
		local gx, gy = if grande then 8 else 6, if grande then 6 else 4
		local filaAncho = math.floor((fw - gx) / 2)
		local desde = if estrecha then fh + 8 else y
		for i, q in ventajas do
			en(q.fila, (i - 1) % 2 * (filaAncho + gx), desde + (i - 1) // 2 * (filaAlto + gy), filaAncho, filaAlto)
			local d = if grande then 30 else math.min(filaAlto - 4, 22)
			q.icono.Size = UDim2.fromOffset(d, d)
			q.texto.TextSize = if grande then Theme.TEXT.body.size elseif filaAncho < 145 then Theme.TEXT.caption.size else Theme.TEXT.label.size
			at(q.texto, d + 12, if grande then 2 else 0, filaAncho - d - 16, if grande then 21 else filaAlto)
			at(q.antes, d + 12, 22, filaAncho - d - 16, 15)
			q.antes.Visible = grande
		end
		if not estrecha then
			y += 2 * filaAlto + gy + (if grande then 12 else 6)
		end
		local cifra = if grande then 28 else 22
		precio.TextSize = if grande then Theme.TEXT.title.size else Theme.TEXT.heading.size
		en(moneda, 0, y, cifra, cifra)
		local largo = if justa and not estrecha then libre - cifra - 6 elseif grande then 96 else 66 -- lo que mide la cifra del precio
		v.precioEn = { moneda = m + cifra + 6, solo = m, y = m + y, largo = largo, todo = libre, alto = cifra }
		saldo.TextSize = if grande then Theme.TEXT.body.size elseif dePie then Theme.TEXT.label.size else Theme.TEXT.caption.size
		en(saldo, cifra + 6 + largo + 4, y, libre - cifra - 10 - largo, cifra)
		v.conSaldo = estrecha or not justa -- si no hay sitio, ya lo dice el botón
		y += cifra + 5
		en(barra, 0, y, libre, if grande then 12 else 10)
		y += if grande then 17 else 14
		v.precioEn.ayuda, v.precioEn.fin = m + y, m + (if dePie or estrecha then fh - bh - 6 else fh) -- ahí va la ayuda: la pone pintar()
	end

	------------------------------------------------------------------ PINTAR
	v.resumen = Theme.text(ficha, "label", { Name = "Resumen", wrap = true })
	local aviso: { texto: string, hasta: number }? = nil
	local puesto = "" -- con qué se colocó la última vez
	local function ver(id: any, s)
		local enObra = s.obra ~= nil and s.obra == id
		visor.poner(id, Estado.tono(id, s), enObra)
		if visor.obra then
			visor.obra.poner(Estado.hecho(s))
		end
	end
	local function pintarTira(s, elegido: any)
		local ids = lista(s)
		for i, quien in ids do
			local id = if window.tab == 2 then quien else i
			local c = casilla(i)
			local suyo = Estado.tuyo(id, s)
			c.id = id
			c.boton.Visible = true
			c.mini.poner(id, Estado.tono(id, s), not suyo and id ~= s.siguiente and id ~= s.obra)
			c.candado.Visible = not suyo and id ~= s.siguiente and id ~= s.obra
			local texto, color
			if s.obra == id then
				texto, color = Estado.reloj(Estado.quedan(s)), COLORS.orange
			elseif s.puesto == id then
				texto, color = "PUESTO", Theme.COLORS.info
			elseif suyo then
				texto, color = if Estado.deGeoda(id) then "GEODA" else "TUYO", if Estado.deGeoda(id) then Color3.fromRGB(214, 170, 255) else Color3.fromRGB(130, 235, 150)
			else
				texto, color = NumberFormat(Estado.precio(id)), if id == s.siguiente then Theme.COLORS.coins else COLORS.soft
			end
			c.pie.Text, c.pie.TextColor3 = texto, color
			local este = id == elegido
			c.borde.Color, c.borde.Thickness = if este then COLORS.gold else COLORS.ink, if este then 4 else 3
			c.boton.BackgroundColor3 = if este then UiKit.tint(COLORS.blue, 0.45) else COLORS.row
		end
		for i = #ids + 1, #casillas do
			casillas[i].boton.Visible = false
		end
	end
	function v.pintar()
		if not window.frame.Visible then
			return -- cerrada no se repinta
		end
		local s, tab = acciones.leer(), window.tab
		local mios, ninguno = tab == 2, tab == 2 and #s.mios == 0
		local id = v.elegido[tab]
		if mios and not Estado.tuyo(id, s) then
			id = if Estado.tuyo(s.puesto, s) then s.puesto else s.mios[#s.mios]
		end
		id = id or (if mios then nil else s.obra) or s.siguiente or s.puesto or 1
		v.elegido[tab] = id
		local conNota = mios and Estado.HAY_GEODA
		local reparto = table.concat({ tab, room.X, room.Y, tostring(compacta), #lista(s), tostring(conNota) }, " ")
		if reparto ~= puesto then
			puesto = reparto
			colocar(#lista(s), conNota)
		end
		nota.Visible = conNota

		local b = if ninguno
			then { caso = "vacio", cual = "equipar", texto = "VER CATÁLOGO", color = "blue", ayuda = "Ahorra " .. NumberFormat(Estado.precio(id)) .. " para el primero: " .. Estado.nombre(id) .. "." }
			else Estado.boton(id, s, acciones.tramite)
		v.boton = b
		local cifra = NumberFormat(s.monedas)
		monedasGrande.Text, monedasMovil.Text = cifra, cifra
		ver(id, s)
		pintarTira(s, id)

		nombre.Text = if ninguno then "Aún no tienes mecas" else Estado.nombre(id)
		local marca = if Estado.deGeoda(id) and b.caso ~= "puesto" then DE_GEODA else ETIQUETA[if b.caso == "espera" and b.cual == "equipar" then "tuyo" else b.caso] or SIGUIENTE
		etiqueta.Text, etiqueta.BackgroundColor3, etiqueta.Visible = marca[1], marca[2], not ninguno and not v.sinEtiqueta
		nombre.Size = UDim2.new(0, v.anchoNombre - (if etiqueta.Visible then 112 else 0), nombre.Size.Y.Scale, nombre.Size.Y.Offset)
		lema.Text = Estado.lema(id)
		v.resumen.Visible = mios
		v.resumen.Text = Estado.resumen(id, s)
		for i, dato in Estado.ventajas(id, s) do
			local q = ventajas[i]
			q.fila.Visible = not mios
			q.texto.Text = if compacta then dato.corto else dato.largo
			q.antes.Text = dato.antes
		end

		-- Precio, saldo y barra: solo mientras no sea tuyo. En obra, la barra es la de la obra.
		local suyo, obra = Estado.tuyo(id, s) and s.obra ~= id, s.obra == id
		local duda = b.caso == "duda" -- las monedas de ahora no dicen nada: en su sitio va la explicación
		local cuesta = not mios and not suyo and not obra and not duda
		precio.Visible, moneda.Visible, saldo.Visible = not mios and not duda, cuesta, cuesta and v.conSaldo == true
		precio.Text = if cuesta then NumberFormat(Estado.precio(id)) elseif obra then "En obra" else "Ya es tuyo"
		precio.TextColor3 = if cuesta then Theme.COLORS.coins elseif obra then COLORS.orange else Color3.fromRGB(130, 235, 150)
		local sitio = v.precioEn
		if sitio and not mios then
			at(precio, if cuesta then sitio.moneda else sitio.solo, sitio.y, if cuesta then sitio.largo else sitio.todo, sitio.alto)
			local arriba = if duda then sitio.y else sitio.ayuda
			at(ayuda, sitio.solo, arriba, sitio.todo, sitio.fin - arriba)
		end
		local falta = if cuesta then math.ceil(Estado.precio(id) - s.monedas) else 0
		saldo.Text = if falta > 0 then "Te faltan " .. NumberFormat(falta) else "Tienes " .. cifra
		barra.Visible = not mios and (obra or b.falta ~= nil)
		if obra then
			ponBarra(Estado.hecho(s), COLORS.orange)
		elseif b.falta then
			ponBarra(math.clamp(s.monedas / math.max(b.precio, 1), 0, 1), if b.falta > 0 then COLORS.gold else COLORS.green, true)
		end
		if aviso and os.clock() >= aviso.hasta then
			aviso = nil
		end
		ayuda.Text = if aviso then aviso.texto else b.ayuda
		ayuda.TextColor3 = if aviso then COLORS.cantAfford else WHITE

		-- El botón. Al cambiar uno por otro, el foco del mando se va con él.
		local nuevo, viejo = botones[b.cual], botones[if b.cual == "comprar" then "equipar" else "comprar"]
		nuevo.frame.Visible = true
		if viejo.frame.Visible then
			if GuiService.SelectedObject == viejo.frame then
				GuiService.SelectedObject = nuevo.frame
			end
			viejo.frame.Visible = false
		end
		nuevo.setColor(COLORS[b.color])
		if dibujoMoneda and b.cual == "comprar" then
			dibujoMoneda.Visible = b.precio ~= nil and b.caso ~= "seguro" and b.caso ~= "espera"
		end
		nuevo.setText(b.texto)

		rotulo.Visible = mios and not ninguno
		local pintado = Estado.pintura(id, s)
		rotulo.Text = "Pintura: " .. (Config.Paints[pintado] or Config.Paints[1]).name
		for i, bote in botes do
			bote.boton.Visible = mios and not ninguno
			if mios and not ninguno then
				local main, accent, glow = Estado.colores(id, i)
				bote.boton.BackgroundColor3, bote.franja.BackgroundColor3, bote.luz.BackgroundColor3 = main, accent, glow
				bote.borde.Color, bote.borde.Thickness = if i == pintado then COLORS.gold else COLORS.ink, if i == pintado then 5 else 3
			end
		end
	end

	------------------------------------------------------------------ ACCIONES
	function v.elegir(id: any, porMano: boolean?)
		local cambia = v.elegido[window.tab] ~= id
		v.elegido[window.tab] = id
		aviso = nil
		if porMano and cambia then
			acciones.elegir(id)
		end
		v.pintar()
	end
	function v.negar() -- «no se puede»: el botón tiembla
		botones[v.boton and v.boton.cual or "comprar"].shake()
	end
	function v.decir(texto: string?, segundos: number?) -- en la línea de ayuda, un rato; nil = quita lo que hubiera
		aviso = if texto then { texto = texto, hasta = os.clock() + (segundos or 4) } else nil
		v.pintar()
		task.delay((segundos or 4) + 0.05, v.pintar)
	end
	function v.visible(): boolean
		return window.frame.Visible
	end

	------------------------------------------------------------------ PANTALLA
	local function barraMovil(espacio: Vector2) -- X, monedas y pestañas del móvil; deja en room lo que queda
		local dentro, arriba = espacio.X - 12 - 16, 56
		if dentro >= 440 then -- [pestañas][monedas] ...... [X]
			local ancho = math.min(170, math.floor((dentro - 48 - 120 - 32) / #TABS))
			for i, b in pestanas do
				at(b.frame, (i - 1) * (ancho + 8), 0, ancho, BOTON)
			end
			bolsa.Position = UDim2.fromOffset(#TABS * (ancho + 8) + 2, 4)
			UiKit.even(pestanas, 24) -- la misma letra en las dos
		else -- [monedas] ...... [X] y debajo las pestañas
			local x = 0
			for i, ancho in UiKit.even(pestanas, 20, dentro, 8) do
				at(pestanas[i].frame, x, 56, ancho, BOTON)
				x += ancho + 8
			end
			bolsa.Position, arriba = UDim2.fromOffset(0, 4), 112
		end
		pagina.Position, pagina.Size = UDim2.fromOffset(-4, arriba - 4), UDim2.new(1, 8, 1, 8 - arriba)
		room = Vector2.new(dentro, espacio.Y - 28 - arriba)
	end
	local colocada = Vector2.zero
	local function ajustar()
		local quiere, espacio = window.needsCompact(BOTON), Ui.available(gui)
		if quiere ~= compacta or espacio ~= colocada then
			compacta, colocada = quiere, espacio
			window.setFill(quiere) -- también en grande: es lo que la centra
			raiz.Visible = quiere
			if quiere then
				barraMovil(espacio)
			else
				room = PAGE
			end
			local cerco = window.frame:FindFirstChild("Cerco")
			if cerco then -- a pantalla completa, un marco más fino: el otro se sale (como en DrillShop)
				local filo = if quiere then 5 else 11
				cerco.SliceScale = if quiere then 0.42 else 0.69
				cerco.Position, cerco.Size = UDim2.fromOffset(-filo, -filo), UDim2.new(1, filo * 2, 1, filo * 2)
			end
		end
		window.setTab(window.tab) -- acaba en onTab, que repinta
	end
	window.onTab = function(index: number)
		cuerpo.Parent = if compacta then pagina else window.pages[index]
		for i, b in pestanas do
			b.setColor(if i == index then COLORS.blue else COLORS.row)
			b.setTextColor(if i == index then WHITE else COLORS.soft)
		end
		aviso = nil
		v.pintar()
	end

	------------------------------------------------------------------ GIRO
	local angulo, pausa, palanca = -0.5, 0, 0
	local arrastre: any = nil
	tirador.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			arrastre = { input = input, x = input.Position.X }
		end
	end)
	local vivas: { RBXScriptConnection } = {} -- solo con la ventana abierta
	local function mover(input)
		if input.KeyCode == Enum.KeyCode.Thumbstick2 then -- con mando, la palanca derecha
			palanca = if math.abs(input.Position.X) > 0.15 then input.Position.X else 0
		elseif arrastre and (input == arrastre.input or (arrastre.input.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)) then
			angulo -= (input.Position.X - arrastre.x) * 0.011
			arrastre.x = input.Position.X
		end
	end
	local function soltar(input)
		if arrastre and (input == arrastre.input or input.UserInputType == arrastre.input.UserInputType) then
			arrastre, pausa = nil, PAUSA
		end
	end
	window.frame:GetPropertyChangedSignal("Visible"):Connect(function()
		for _, c in vivas do
			c:Disconnect()
		end
		vivas, arrastre, palanca = {}, nil, 0
		if not window.frame.Visible then
			acciones.cerrada()
			return
		end
		local quieto, tic = Theme.reducedMotion(), 0
		table.insert(vivas, UserInputService.InputChanged:Connect(mover))
		table.insert(vivas, UserInputService.InputEnded:Connect(soltar))
		table.insert(vivas, RunService.PreRender:Connect(function(dt: number)
			if palanca ~= 0 then
				angulo -= palanca * dt * 2.6
				pausa = PAUSA
			elseif not arrastre then
				pausa -= dt
				if pausa <= 0 and not quieto then
					angulo += dt * GIRO
				end
			end
			visor.mirar(angulo)
			tic += dt
			if tic > 0.25 then
				tic = 0
				if acciones.leer().obra then
					v.pintar() -- la cuenta atrás
				end
			end
		end))
		ajustar()
		acciones.abierta()
	end)
	Ui.onResize(gui, function() -- la llama ya una vez: de ahí la pregunta
		if window.frame.Visible then
			ajustar()
		end
	end)
	return v
end

return Ventana
