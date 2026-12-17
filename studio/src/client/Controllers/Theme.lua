-- Sistema visual común de DRILLVERSE: UNA tabla de tipografías, tamaños, colores, márgenes y
-- radios para el HUD, los diálogos, los carteles de encargos, las recompensas y las cápsulas.
--
-- Por qué existe: cada pantalla usaba TextScaled, así que el tamaño de cada texto dependía de
-- la caja en la que caía y de cuántas letras tenía. Dos títulos iguales salían a 19 y a 31 px,
-- y un texto largo se quedaba diminuto. Aquí cada texto tiene un PAPEL y cada papel un tamaño
-- fijo; lo que se adapta a la pantalla es el UIScale del marco (Theme.scaled), no cada letra.
-- Además TextScaled obliga a medir el texto cada vez que cambia: en contadores que cambian
-- varias veces por segundo se nota.
--
-- Papeles de texto (de mayor a menor importancia):
--   display   34  cifra o palabra protagonista (premio grande, total de una venta)
--   title     24  título de ventana o de diálogo, nombre de quien habla
--   heading   19  título de tarjeta, de encargo o de sección; cifras del HUD
--   body      16  texto que se lee: descripciones, diálogo, objetivos
--   label     14  dato corto junto a un icono, texto de botón pequeño
--   caption   12  nota secundaria: rarezas, «te faltan», pistas de tecla
-- Una diferencia de tamaño siempre significa un papel distinto; no hay tamaños intermedios.
--
-- En carteles del mundo (SurfaceGui / BillboardGui) se usan los mismos papeles con Theme.WORLD,
-- que los multiplica para que se lean a distancia sin cambiar su proporción.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local RGB = Color3.fromRGB
local Theme = {}

------------------------------------------------------------------ TIPOGRAFÍA
-- Dos familias: Fredoka One (redonda, con personalidad) para títulos, cifras y botones, y
-- Gotham para lo que se lee de corrido. Las dos vienen con Roblox: no hay que subir nada.
Theme.FONT_DISPLAY = Font.new("rbxasset://fonts/families/FredokaOne.json")
Theme.FONT_TEXT = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Medium)
Theme.FONT_TEXT_BOLD = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)

Theme.TEXT = {
	display = { size = 34, font = Theme.FONT_DISPLAY, stroke = 2.5 },
	title   = { size = 24, font = Theme.FONT_DISPLAY, stroke = 2 },
	heading = { size = 19, font = Theme.FONT_DISPLAY, stroke = 1.5 },
	body    = { size = 16, font = Theme.FONT_TEXT, stroke = 0 },
	label   = { size = 14, font = Theme.FONT_TEXT_BOLD, stroke = 0 },
	caption = { size = 12, font = Theme.FONT_TEXT_BOLD, stroke = 0 },
}
Theme.WORLD = 2.5 -- los carteles del mundo se dibujan a 2,5x (lienzos de 50 px por stud)

------------------------------------------------------------------ COLORES
Theme.COLORS = {
	-- Superficies («tinta y caramelo»: fondos de tinta azulada, acentos saturados)
	ink = RGB(10, 16, 26), panel = RGB(23, 35, 51), row = RGB(36, 52, 74), well = RGB(16, 26, 40),
	-- Texto
	text = RGB(245, 247, 250), soft = RGB(196, 210, 226), muted = RGB(140, 156, 178),
	-- Un color por tipo de información: no se reutilizan para otra cosa.
	coins = RGB(255, 196, 40),     -- monedas y precios
	bag = RGB(40, 150, 235),       -- mochila y recursos
	power = RGB(155, 85, 230),     -- potencia y taladro
	nuts = RGB(255, 138, 31),      -- tuercas y acción principal
	ok = RGB(60, 185, 85),         -- lo que puedes hacer ya, progreso cumplido
	bad = RGB(225, 65, 70),        -- lleno, bloqueado, te falta
	info = RGB(52, 217, 255),      -- avisos neutros y objetivos
	grey = RGB(88, 104, 124),      -- desactivado
}

-- Rarezas: mismo orden, nombres y colores en minerales, tiradas, robots y cápsulas.
Theme.RARITY = {
	{ name = "Común",      color = RGB(170, 176, 190) },
	{ name = "Poco común", color = RGB(90, 200, 110) },
	{ name = "Raro",       color = RGB(70, 150, 255) },
	{ name = "Épico",      color = RGB(175, 95, 240) },
	{ name = "Legendario", color = RGB(255, 190, 40) },
	{ name = "Mítico",     color = RGB(255, 70, 120) },
}
-- Claves de robots y cápsulas (Config/Miners) -> posición en Theme.RARITY.
Theme.RARITY_INDEX = { C = 1, PC = 2, R = 3, E = 4, L = 5, M = 6 }

------------------------------------------------------------------ MEDIDAS
Theme.SPACE = { xs = 4, s = 8, m = 12, l = 16, xl = 24 } -- márgenes y separaciones
Theme.RADIUS = { s = 8, m = 12, l = 16 }
Theme.STROKE = { thin = 2, normal = 3 }

------------------------------------------------------------------ PIEZAS
function Theme.make(className, props, parent)
	local object = Instance.new(className)
	for key, value in props or {} do
		object[key] = value
	end
	object.Parent = parent
	return object
end
local make = Theme.make

-- Texto con un papel de la tabla. No usa TextScaled: tamaño fijo y, si no cabe, puntos suspensivos
-- (o varias líneas con wrap = true). props puede cambiar color, alineación, posición...
--   world = true: cartel del mundo (multiplica el tamaño por Theme.WORLD).
function Theme.text(parent, role, props, world)
	local style = Theme.TEXT[role] or Theme.TEXT.body
	local factor = world and Theme.WORLD or 1
	local label = make("TextLabel", {
		BackgroundTransparency = 1, BorderSizePixel = 0, FontFace = style.font, TextSize = math.floor(style.size * factor),
		TextColor3 = Theme.COLORS.text, TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd, Text = "",
	})
	local wrap = false
	for key, value in props or {} do
		if key == "wrap" then
			wrap = value
		else
			label[key] = value
		end
	end
	if wrap then
		label.TextWrapped = true
		label.TextTruncate = Enum.TextTruncate.None
		label.TextYAlignment = (props and props.TextYAlignment) or Enum.TextYAlignment.Top
	end
	if style.stroke > 0 then
		make("UIStroke", { Thickness = style.stroke * factor, Color = Theme.COLORS.ink, LineJoinMode = Enum.LineJoinMode.Round }, label)
	end
	label.Parent = parent
	return label
end

-- Caja redondeada con borde de tinta. color = fondo; accent = color del borde (por defecto tinta).
function Theme.card(parent, props, color, accent, radius)
	local frame = make("Frame", { BackgroundColor3 = color or Theme.COLORS.panel, BorderSizePixel = 0 })
	for key, value in props or {} do
		frame[key] = value
	end
	make("UICorner", { CornerRadius = UDim.new(0, radius or Theme.RADIUS.m) }, frame)
	make("UIStroke", { Name = "Borde", Thickness = Theme.STROKE.normal, Color = accent or Theme.COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
	frame.Parent = parent
	return frame
end

-- Barra de progreso: devuelve el fondo y una función set(0..1, color opcional, animada).
function Theme.bar(parent, props, color)
	local back = make("Frame", { BackgroundColor3 = Theme.COLORS.well, BorderSizePixel = 0 })
	for key, value in props or {} do
		back[key] = value
	end
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, back)
	local fill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(0, 1), BackgroundColor3 = color or Theme.COLORS.ok, BorderSizePixel = 0 }, back)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
	back.Parent = parent
	local shown = -1
	local function set(ratio, newColor, animated)
		ratio = math.clamp(ratio, 0, 1)
		if newColor and fill.BackgroundColor3 ~= newColor then
			fill.BackgroundColor3 = newColor
		end
		if math.abs(ratio - shown) < 0.002 then
			return -- sin cambio visible: ni se toca ni se anima
		end
		shown = ratio
		if animated and not Theme.reducedMotion() then
			TweenService:Create(fill, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = UDim2.fromScale(ratio, 1) }):Play()
		else
			fill.Size = UDim2.fromScale(ratio, 1)
		end
	end
	return back, set
end

-- Para los textos antiguos con TextScaled (Ui.text y UiKit.label, que usan casi todas las
-- ventanas): les pone un tope igual al papel que corresponde a la altura de su caja. Así dos
-- textos del mismo tipo salen al mismo tamaño aunque sus cajas midan 22 y 27 px, y un texto
-- largo todavía puede encogerse para caber. Solo mira la altura fija (Offset): no escucha nada.
local STEPS = { 12, 14, 16, 19, 24, 34, 48 } -- los seis papeles y uno más para cifras gigantes
function Theme.fit(label)
	if not label.TextScaled or label:FindFirstChildOfClass("UITextSizeConstraint") then
		return label
	end
	local size = label.Size
	local limit = STEPS[#STEPS]
	if size.Y.Scale == 0 and size.Y.Offset > 0 then
		limit = STEPS[1]
		for _, step in STEPS do
			if step <= size.Y.Offset * 0.9 then
				limit = step
			end
		end
	end
	make("UITextSizeConstraint", { MaxTextSize = limit, MinTextSize = math.min(9, limit) }, label)
	return label
end

function Theme.padding(parent, all, horizontal)
	return make("UIPadding", {
		PaddingTop = UDim.new(0, all), PaddingBottom = UDim.new(0, all),
		PaddingLeft = UDim.new(0, horizontal or all), PaddingRight = UDim.new(0, horizontal or all),
	}, parent)
end

function Theme.rarity(index)
	return Theme.RARITY[math.clamp(math.floor(tonumber(index) or 1), 1, #Theme.RARITY)]
end

function Theme.reducedMotion()
	local player = Players.LocalPlayer
	if player and player:GetAttribute("ReducedMotion") then
		return true
	end
	local ok, value = pcall(function()
		return game:GetService("GuiService").ReducedMotionEnabled
	end)
	return ok and value == true
end

------------------------------------------------------------------ ESCALA SEGÚN LA PANTALLA
-- Todos los marcos de interfaz comparten la misma regla: diseño pensado para 1000 x 600 y un
-- UIScale que lo encoge o agranda. min/max opcionales por si un marco necesita otro límite.
local scales = {}
local connected = false

local function factor()
	local camera = workspace.CurrentCamera
	local view = camera and camera.ViewportSize or Vector2.new(1280, 720)
	return math.min(view.X / 1000, view.Y / 600)
end

local function refresh()
	local value = factor()
	for scale, limits in scales do
		if scale.Parent then
			scale.Scale = math.clamp(value, limits[1], limits[2])
		else
			scales[scale] = nil
		end
	end
end

function Theme.scaled(frame, min, max)
	local scale = make("UIScale", { Name = "Pantalla" }, frame)
	scales[scale] = { min or 0.55, max or 1.25 }
	if not connected then
		connected = true
		local function hook()
			local camera = workspace.CurrentCamera
			if camera then
				camera:GetPropertyChangedSignal("ViewportSize"):Connect(refresh)
			end
			refresh()
		end
		workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(hook)
		hook()
	end
	scale.Scale = math.clamp(factor(), min or 0.55, max or 1.25)
	return scale
end

-- ¿Pantalla baja (móvil en horizontal)? Los marcos la usan para recolocarse.
function Theme.compact()
	local camera = workspace.CurrentCamera
	return camera ~= nil and camera.ViewportSize.Y < 500
end

return Theme
