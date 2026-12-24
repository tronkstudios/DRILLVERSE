-- Piezas del estilo nuevo de los menús (el de los simuladores populares de Roblox):
-- ventanas con esquinas redondeadas y pestañas, botones gorditos con brillo, tarjetas en
-- cuadrícula con el objeto en 3D y el color de su rareza, y fichas de detalle.
-- Lo usan RobotShop y los menús nuevos; así todos se ven y se manejan igual.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Icons = require(Shared.Icons)
local SoundController = require(script.Parent.SoundController)
local Theme = require(script.Parent.Theme)
local Ui = require(script.Parent.Ui)
local Motion = require(script.Parent.Motion)

local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)

local Filigrana=require(script.Parent.Filigrana)
local UiKit = {}

UiKit.COLORS = {
	panel = RGB(22, 36, 61), row = RGB(36, 54, 86), ink = RGB(10, 16, 28), well = RGB(16, 26, 44),
	orange = RGB(255, 138, 31), blue = RGB(50, 140, 255), green = RGB(60, 185, 85),
	purple = RGB(155, 85, 230), gold = RGB(235, 165, 30), grey = RGB(88, 104, 124),
	red = RGB(239, 71, 88), robux = RGB(20, 160, 110), soft = RGB(196, 210, 226),
	cantAfford = RGB(255, 120, 120),
}
local COLORS = UiKit.COLORS
local FONT = Enum.Font.FredokaOne

-- Cada UIScale se recalcula al cambiar la pantalla. Con `design` (tamaño de la ventana) se
-- ajusta para que quepa entera en el espacio real; sin él, usa la regla de siempre del HUD
-- (pantalla de diseño de 1000 x 600).
local scales: { { scale: UIScale, design: Vector2?, gui: Instance? } } = {}

function UiKit.new(className: string, props: { [string]: any }?, parent: Instance?): any
	local object = Instance.new(className)
	for key, value in props or {} do
		(object :: any)[key] = value
	end
	object.Parent = parent
	return object
end
local new = UiKit.new

local function updateScale()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local view = camera.ViewportSize
	local classic = math.clamp(math.min(view.X / 1000, view.Y / 600), 0.5, 1.25)
	for _, entry in scales do
		local base = classic
		if entry.scale:GetAttribute("Lleno") then
			base = 1 -- ventana a pantalla completa y tamaño real (versión compacta para móvil)
		elseif entry.scale:GetAttribute("Fija") then
			base = entry.scale:GetAttribute("Fija") -- ventana que se desplaza (ver UiKit.window)
		elseif entry.design and entry.gui then
			base = Ui.fitScale(entry.gui, entry.design.X, entry.design.Y)
		end
		entry.scale:SetAttribute("Base", base)
		entry.scale.Scale = base * (entry.scale:GetAttribute("Pop") or 1)
	end
end

function UiKit.scaled(frame: GuiObject, design: Vector2?): UIScale
	local scale = new("UIScale", nil, frame)
	table.insert(scales, { scale = scale, design = design, gui = frame.Parent })
	if #scales == 1 then
		workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(updateScale)
		if workspace.CurrentCamera then
			workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
		end
	end
	if design and frame.Parent then
		-- El ScreenGui avisa cuando cambia su espacio útil (girar el móvil, zonas seguras).
		local screen = frame.Parent:IsA("ScreenGui") and frame.Parent or frame.Parent:FindFirstAncestorWhichIsA("ScreenGui")
		if screen then
			screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateScale)
		end
	end
	updateScale()
	return scale
end

-- Caja redondeada con borde oscuro y un degradado suave (más clara arriba).
function UiKit.box(parent: Instance?, props: { [string]: any }, color: Color3, radius: number?, flat: boolean?): Frame
	local frame = new("Frame", { BackgroundColor3 = color, BorderSizePixel = 0 })
	for key, value in props do
		(frame :: any)[key] = value
	end
	new("UICorner", { CornerRadius = UDim.new(0, radius or 12) }, frame)
	new("UIStroke", { Thickness = 3, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
	if not flat then
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, RGB(205, 205, 215)) }, frame)
	end
	frame.Parent = parent
	return frame
end

-- Texto con el borde oscuro de los simuladores. plain = true lo deja sin borde (texto secundario).
function UiKit.label(parent: Instance?, props: { [string]: any }, plain: boolean?): TextLabel
	local label = new("TextLabel", {
		BackgroundTransparency = 1, Font = FONT, TextColor3 = WHITE, TextScaled = true, Text = "",
	})
	for key, value in props do
		(label :: any)[key] = value
	end
	if not plain then
		new("UIStroke", { Thickness = 2, Color = COLORS.ink }, label)
	end
	Theme.fit(label) -- tamaño según el papel (Theme.TEXT), no según lo que mida la caja
	label.Parent = parent
	return label
end

export type Button = {
	frame: TextButton,
	label: TextLabel,
	setColor: (Color3) -> (),
	setText: (string) -> (),
	setTextColor: (Color3) -> (),
	shake: () -> (), -- "no te llega": tiembla un momento (quieto con "reducir movimiento")
}

-- "No se puede": el botón tiembla un momento y suena un clic suave. Con "reducir movimiento"
-- solo suena. Compartido por todas las tiendas.
function UiKit.shake(object: GuiObject)
	SoundController.play("click", nil, 0.55)
	if Theme.reducedMotion() then
		return
	end
	task.spawn(function()
		for _, angle in { -7, 7, -5, 5, -2, 0 } do
			object.Rotation = angle
			task.wait(0.035)
		end
	end)
end

-- Botón gordito: brillo arriba, borde oscuro y un saltito al pulsar.
function UiKit.button(parent: Instance?, props: { [string]: any }, text: string, color: Color3, icon: string?, onClick: () -> ()): Button
	local button = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = color, BorderSizePixel = 0 })
	for key, value in props do
		(button :: any)[key] = value
	end
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, button)
	new("UIStroke", { Thickness = 3, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, RGB(200, 200, 212)) }, button)
	local shine = new("Frame", {
		Name = "Brillo",
		Size = UDim2.new(1, -12, 0.36, 0), Position = UDim2.fromOffset(6, 5), BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.72, BorderSizePixel = 0,
	}, button)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, shine)
	local label
	local picture = nil
	if icon then
		picture = Icons.new(button, icon, { Size = UDim2.fromOffset(30, 30), Position = UDim2.new(0, 8, 0.5, -1), AnchorPoint = Vector2.new(0, 0.5), ZIndex = 2 })
		label = UiKit.label(button, { Size = UDim2.new(1, -52, 1, -14), Position = UDim2.fromOffset(44, 7), ZIndex = 2 })
	else
		label = UiKit.label(button, { Size = UDim2.new(1, -16, 1, -14), Position = UDim2.fromOffset(8, 7), ZIndex = 2 })
	end
	-- Theme.fit ya puso un tope; se sube o baja a 24 (no se añade un segundo).
	local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
	if limit then
		limit.MaxTextSize = 24
	else
		new("UITextSizeConstraint", { MaxTextSize = 24 }, label)
	end
	label.Text = text
	-- Pulsar: aplasta y vuelve con rebote (Motion.press; quieto con «reducir movimiento»).
	local scale = new("UIScale", nil, button)
	Motion.press(button, scale)
	button.Activated:Connect(function()
		SoundController.play("click")
		onClick()
	end)
	Filigrana.accion(button,if button.Size.Y.Offset>0 and button.Size.Y.Offset<42 then .36 else .48)
	-- Dibujo y texto, centrados juntos entre los remates (antes el dibujo se quedaba en el borde).
	Filigrana.conjunto(button, picture, label)
	button.Parent = parent
	return {
		frame = button,
		label = label,
		setColor = function(c: Color3)
			button.BackgroundColor3 = c
		end,
		setText = function(t: string)
			label.Text = t
		end,
		setTextColor = function(c: Color3)
			label.TextColor3 = c
		end,
		shake = function()
			UiKit.shake(button)
		end,
	}
end

-- Botones vecinos con la misma letra: la mayor (hasta `max`) con la que caben todos. Con `total` reparte
-- además ese ancho según lo que ocupa cada texto y devuelve lo que le toca a cada uno.
function UiKit.even(buttons: { Button }, max: number, total: number?, gap: number?): { number }
	local wide, sum, sides = {}, 0, 0
	for i, button in buttons do
		wide[i] = TextService:GetTextSize(button.label.Text, 100, FONT, Vector2.new(9999, 400)).X / 100
		sum += wide[i]
		sides -= button.label.Size.X.Offset -- lo que se llevan los remates
	end
	local size, free = max, 0
	if total then
		free = total - (gap or 0) * (#buttons - 1) - sides - 3 * #buttons
		size = free / sum
	else
		for i, button in buttons do
			size = math.min(size, (button.frame.Size.X.Offset + button.label.Size.X.Offset) / wide[i])
		end
	end
	size = math.clamp(math.floor(size), 11, max)
	local spare = math.max(0, free - size * sum) / #buttons
	local widths = {}
	for i, button in buttons do
		local limit = button.label:FindFirstChildOfClass("UITextSizeConstraint")
		if limit then
			limit.MaxTextSize = size
		end
		widths[i] = math.floor(wide[i] * size - button.label.Size.X.Offset + 3 + spare)
	end
	return widths
end

-- Mayúsculas con acentos y eñe: string.upper solo conoce las letras inglesas y dejaba «COMúN».
local ACCENTS = { ["á"] = "Á", ["é"] = "É", ["í"] = "Í", ["ó"] = "Ó", ["ú"] = "Ú", ["ü"] = "Ü", ["ñ"] = "Ñ" }
function UiKit.upper(text: string): string
	for low, high in ACCENTS do
		text = string.gsub(text, low, high)
	end
	return string.upper(text)
end

-- Etiqueta pequeña de color (rareza, función, "TE SIGUE"...).
function UiKit.tag(parent: Instance?, props: { [string]: any }, text: string, color: Color3, darkText: boolean?): TextLabel
	local tag = new("TextLabel", {
		BackgroundColor3 = color, BorderSizePixel = 0, Font = FONT, Text = text, TextSize = 14,
		TextColor3 = if darkText then COLORS.ink else WHITE, AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 22),
	})
	for key, value in props do
		(tag :: any)[key] = value
	end
	new("UICorner", { CornerRadius = UDim.new(0, 7) }, tag)
	new("UIStroke", { Thickness = 2, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, tag)
	new("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, tag)
	if not darkText then
		new("UIStroke", { Thickness = 1.5, Color = COLORS.ink }, tag)
	end
	tag.Parent = parent
	return tag
end

-- Fila de dato: icono, nombre a la izquierda y valor a la derecha. Devuelve la etiqueta del valor.
function UiKit.stat(parent: Instance?, props: { [string]: any }, icon: string, name: string): TextLabel
	local row = UiKit.box(nil, props, COLORS.well, 10, true)
	Icons.new(row, icon, { Size = UDim2.fromOffset(26, 26), Position = UDim2.new(0, 8, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5) })
	UiKit.label(row, { Size = UDim2.new(0.6, -44, 1, -14), Position = UDim2.fromOffset(42, 7), Text = name, TextColor3 = COLORS.soft, TextXAlignment = Enum.TextXAlignment.Left }, true)
	local value = UiKit.label(row, { Size = UDim2.new(0.4, -12, 1, -12), Position = UDim2.new(0.6, 0, 0, 6), TextXAlignment = Enum.TextXAlignment.Right })
	row.Parent = parent
	return value
end

-- Dato corto para fichas estrechas: icono y valor, sin nombre. Devuelve la etiqueta del valor.
function UiKit.value(parent: Instance?, props: { [string]: any }, icon: string): TextLabel
	local row = UiKit.box(nil, props, COLORS.well, 10, true)
	Icons.new(row, icon, { Size = UDim2.fromOffset(24, 24), Position = UDim2.new(0, 6, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5) })
	local value = UiKit.label(row, { Size = UDim2.new(1, -38, 1, -8), Position = UDim2.fromOffset(34, 4), TextXAlignment = Enum.TextXAlignment.Left })
	row.Parent = parent
	return value
end

-- Mezcla el color de la rareza con el fondo de las tarjetas.
function UiKit.tint(color: Color3, amount: number?): Color3
	return COLORS.row:Lerp(color, amount or 0.55)
end

-- Modelo 3D dentro de un marco. Devuelve el marco y una función spin(ángulo) para girarlo.
-- `model` se queda dentro del marco (pásale una copia con las piezas ancladas).
function UiKit.viewport(parent: Instance?, model: Model, props: { [string]: any }, facing: number?): (ViewportFrame, (number) -> ())
	local viewport = new("ViewportFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0,
		Ambient = RGB(175, 175, 195), LightColor = RGB(255, 250, 240), LightDirection = Vector3.new(-1, -1.5, -1),
	})
	for key, value in props do
		(viewport :: any)[key] = value
	end
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.Anchored = true
		end
	end
	model.Parent = viewport
	local cf, size = model:GetBoundingBox()
	local camera = new("Camera", { FieldOfView = 30 }, viewport)
	viewport.CurrentCamera = camera
	local distance = size.Magnitude * 1.2 + 1.5
	local base = facing or 0
	local function spin(angle: number)
		local eye = cf.Position + (CFrame.Angles(0, base + angle, 0) * CFrame.Angles(math.rad(-16), 0, 0)).LookVector * -distance
		camera.CFrame = CFrame.lookAt(eye, cf.Position)
	end
	spin(0.55)
	viewport.Parent = parent
	return viewport, spin
end

-- Brillo redondo detrás de un objeto (tres círculos cada vez más claros). Cambia de color
-- con el atributo "Color".
function UiKit.glow(parent: Instance?, color: Color3, props: { [string]: any }): Frame
	local holder = new("Frame", { BackgroundTransparency = 1, ClipsDescendants = true })
	for key, value in props do
		(holder :: any)[key] = value
	end
	local rings = {}
	for i, size in { 1.05, 0.8, 0.55 } do
		local ring = new("Frame", {
			Size = UDim2.fromScale(size, size), SizeConstraint = Enum.SizeConstraint.RelativeYY, AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5), BorderSizePixel = 0, BackgroundTransparency = 0.82 - i * 0.04,
		}, holder)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, ring)
		rings[i] = ring
	end
	local function paint()
		local c = (holder:GetAttribute("Color") or color):Lerp(WHITE, 0.6)
		for _, ring in rings do
			ring.BackgroundColor3 = c
		end
	end
	holder:GetAttributeChangedSignal("Color"):Connect(paint)
	paint()
	holder.Parent = parent
	return holder
end

-- Punto rojo de aviso con un signo o un número.
function UiKit.dot(parent: Instance?, props: { [string]: any }, text: string): TextLabel
	local dot = new("TextLabel", {
		Size = UDim2.fromOffset(24, 24), BackgroundColor3 = COLORS.red, BorderSizePixel = 0, Font = FONT, Text = text,
		TextSize = 16, TextColor3 = WHITE,
	})
	for key, value in props do
		(dot :: any)[key] = value
	end
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
	new("UIStroke", { Thickness = 3, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, dot)
	dot.Parent = parent
	return dot
end

export type Card = {
	frame: TextButton,
	holder: Frame, -- aquí va el modelo 3D (UiKit.viewport)
	name: TextLabel,
	badge: TextLabel,
	count: TextLabel,
	lock: GuiObject,
	corner: TextLabel, -- etiqueta abajo a la derecha ("x12", "Nv. 3")
	dot: GuiObject, -- punto rojo de "nuevo"
	setRarity: (Color3) -> (),
	setSelected: (boolean) -> (),
	setLocked: (boolean) -> (),
}

-- Tarjeta de la cuadrícula: objeto en 3D, nombre abajo, etiqueta arriba a la izquierda y
-- cantidad arriba a la derecha. El fondo toma el color de la rareza.
function UiKit.card(parent: Instance?, props: { [string]: any }, onClick: () -> ()): Card
	local frame = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = COLORS.row, BorderSizePixel = 0 })
	for key, value in props do
		(frame :: any)[key] = value
	end
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, frame)
	local stroke = new("UIStroke", { Thickness = 3, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, RGB(190, 190, 205)) }, frame)
	local glow = UiKit.glow(frame, WHITE, { Size = UDim2.new(1, -12, 1, -40), Position = UDim2.fromOffset(6, 4) })
	local holder = new("Frame", { Size = UDim2.new(1, -12, 1, -40), Position = UDim2.fromOffset(6, 4), BackgroundTransparency = 1, ZIndex = 2 }, frame)
	local plate = new("Frame", { Size = UDim2.new(1, -10, 0, 26), Position = UDim2.new(0, 5, 1, -31), BackgroundColor3 = COLORS.ink, BorderSizePixel = 0 }, frame)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, plate)
	local name = UiKit.label(plate, { Size = UDim2.new(1, -10, 1, -6), Position = UDim2.fromOffset(5, 3) }, true)
	local badge = UiKit.tag(frame, { Position = UDim2.fromOffset(6, 6), Visible = false, ZIndex = 3, TextSize = 12, Size = UDim2.fromOffset(0, 19) }, "", COLORS.grey)
	local count = UiKit.tag(frame, { Position = UDim2.new(1, -6, 0, 6), AnchorPoint = Vector2.new(1, 0), Visible = false, ZIndex = 3, TextSize = 14 }, "", COLORS.ink)
	local lock = Icons.new(frame, "lock", { Size = UDim2.fromOffset(46, 46), Position = UDim2.new(0.5, 0, 0.42, 0), AnchorPoint = Vector2.new(0.5, 0.5), Visible = false, ZIndex = 4 })
	local corner = UiKit.tag(frame, { Position = UDim2.new(1, -6, 1, -36), AnchorPoint = Vector2.new(1, 1), Visible = false, ZIndex = 3, TextSize = 15 }, "", COLORS.ink)
	local dot = UiKit.dot(frame, { Position = UDim2.new(1, 6, 0, -6), AnchorPoint = Vector2.new(1, 0), Visible = false, ZIndex = 5 }, "!")
	local shade = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = COLORS.ink, BackgroundTransparency = 0.35, BorderSizePixel = 0, Visible = false, ZIndex = 3 }, frame)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, shade)
	frame.Activated:Connect(function()
		SoundController.play("click")
		onClick()
	end)
	frame.Parent = parent
	return {
		frame = frame, holder = holder, name = name, badge = badge, count = count, lock = lock, corner = corner, dot = dot,
		setRarity = function(color: Color3)
			frame.BackgroundColor3 = UiKit.tint(color, 0.7)
			plate.BackgroundColor3 = color:Lerp(COLORS.ink, 0.6)
			glow:SetAttribute("Color", color)
		end,
		setSelected = function(selected: boolean)
			stroke.Color = if selected then WHITE else COLORS.ink
			stroke.Thickness = if selected then 4 else 3
		end,
		setLocked = function(locked: boolean)
			lock.Visible = locked
			shade.Visible = locked
		end,
	}
end

export type Window = {
	frame: Frame,
	header: Frame,
	pages: { Frame },
	tab: number,
	setTab: (number) -> (),
	open: (number?) -> (),
	close: () -> (),
	onTab: ((number) -> ())?,
	setFill: (boolean) -> (),
	needsCompact: (number) -> boolean,
	ownCompact: boolean, -- true si la ventana trae su propia versión compacta (RobotShop)
}

-- Ventana con la cabecera de la cabina (dibujo en la medalla), X roja y pestañas. Cada pestaña tiene
-- su página. La pestaña elegida va en azul en todas las ventanas; `color` queda para lo que pinte cada una.
function UiKit.window(gui: Instance, name: string, title: string, icon: string | Model, color: Color3, size: Vector2, tabs: { string }): Window
	local frame = UiKit.box(gui, {
		Name = name, Size = UDim2.fromOffset(size.X, size.Y), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.54),
		Visible = false, Active = true,
	}, COLORS.panel, 18, true)
	-- Lienzo de la ventana: algo más claro arriba (bóveda, Ink and Candy).
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, RGB(175, 182, 200)) }, frame)
	-- Cabe entera en la pantalla real (móvil en horizontal incluido), no solo por regla de tres.
	Filigrana.panel(frame,11,.69)
	local pop = UiKit.scaled(frame, size)
	frame:SetAttribute("AnimaSola", true) -- entra con su propio rebote (open): PanelNav no la anima
	local header = UiKit.box(frame, { Name = "Cabecera", Size = UDim2.new(1, 0, 0, 54) }, color, 18)
	local iconProps = { Size = UDim2.fromOffset(38, 38), Position = UDim2.fromOffset(12, 8), ZIndex = 3 }
	local picture
	if typeof(icon) == "Instance" then -- un modelo 3D en vez de un dibujo (el Prisma de la Suerte)
		picture = UiKit.viewport(header, icon, iconProps)
	else
		picture = Icons.new(header, icon, iconProps)
	end
	local heading = UiKit.label(header, { Name = "Titulo", Size = UDim2.new(0.5, -72, 0, 30), Position = UDim2.fromOffset(60, 12), Text = title, TextXAlignment = Enum.TextXAlignment.Left })
	Filigrana.cabecera(header, picture, heading, 0.4)

	local window: Window
	local filled = false -- true con la versión compacta puesta (setFill)
	local buttons: { Button } = {}
	local pages: { Frame } = {}
	local function setTab(index: number)
		window.tab = index
		for i, page in pages do
			page.Visible = i == index and not filled
			buttons[i].setColor(if i == index then COLORS.blue else COLORS.row)
			buttons[i].setTextColor(if i == index then WHITE else COLORS.soft)
		end
		if window.onTab then
			window.onTab(index)
		end
	end
	-- Cerrar: sale más rápida que entra y sin rebote (Motion.exit); abrir anula una salida en curso.
	local function close()
		pop:SetAttribute("Entrada",(pop:GetAttribute("Entrada") or 0)+1)
		Motion.exit(frame)
	end
	local function open(index: number?)
		Motion.cancel(frame)
		frame.Visible = true
		setTab(index or window.tab)
		-- Visible activa el diseño compacto. Un tween con el Base de antes lo
		-- encogía de nuevo al terminar. Animar un factor y consultar el Base actual.
		if Motion.reduced() then return end
		local phase=Instance.new("NumberValue")
		phase.Value=.91
		local enter=TweenService:Create(phase,TweenInfo.new(.20,Enum.EasingStyle.Back,Enum.EasingDirection.Out),{Value=1})
		local serial=(pop:GetAttribute("Entrada") or 0)+1
		pop:SetAttribute("Entrada",serial)
		local function paint()
			if not frame.Visible or pop:GetAttribute("Entrada")~=serial then return end
			pop.Scale=(pop:GetAttribute("Base") or 1)*phase.Value
		end
		phase.Changed:Connect(paint)
		enter.Completed:Once(function() paint() phase:Destroy() end)
		paint()
		enter:Play()
	end
	-- La X va en la esquina, sobresaliendo de la ventana como en los simuladores clásicos, y mide
	-- 54 x 54 (antes 40 x 40): unos 42 píxeles en un móvil en horizontal, fácil de acertar.
	-- Sobresale 8, menos que el margen que deja UiKit.scaled, así que nunca se sale de la pantalla.
	local closeButton = UiKit.button(frame, { Size = UDim2.fromOffset(54, 54), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 8, 0, -8), ZIndex = 5 }, "X", COLORS.red, nil, close)
	closeButton.frame.Name = "Cerrar"
	closeButton.label.TextScaled = false
	closeButton.label.TextSize = 24

	local width = (size.X - 28 - (#tabs - 1) * 8) / #tabs
	for i, text in tabs do
		-- Pestañas de 44 de alto (antes 38-40): el mínimo táctil a escala 1.
		buttons[i] = UiKit.button(frame, { Size = UDim2.fromOffset(width, 44), Position = UDim2.fromOffset(14 + (i - 1) * (width + 8), 62) }, text, COLORS.row, nil, function()
			setTab(i)
		end)
		pages[i] = new("Frame", { Size = UDim2.new(1, -28, 1, -124), Position = UDim2.fromOffset(14, 112), BackgroundTransparency = 1, Visible = false }, frame)
	end
	-- Lo propio de la ventana grande (cabecera, X, pestañas y páginas): una versión compacta lo
	-- oculta y pone la suya encima, a pantalla completa y tamaño real, con setFill(true).
	local chrome: { GuiObject } = { header, closeButton.frame }
	for i = 1, #tabs do
		table.insert(chrome, buttons[i].frame)
		table.insert(chrome, pages[i])
	end
	-- Algo por debajo del centro, para dejar ver los diales. Si así se saldría por abajo (pantallas
	-- bajas), sube lo justo para que se vea entera.
	local function rest(): UDim2
		local space = Ui.available(gui)
		local half = size.Y * Ui.fitScale(gui, size.X, size.Y) / 2 + 15
		return UDim2.new(0.5, 0, 0, math.round(math.min(space.Y * 0.54, math.max(space.Y / 2, space.Y - half))))
	end
	local function setFill(on: boolean)
		filled = on
		pop:SetAttribute("Lleno", if on then true else nil)
		frame.Size = if on then UDim2.new(1, -12, 1, -12) else UDim2.fromOffset(size.X, size.Y)
		frame.Position = if on then UDim2.fromScale(0.5, 0.5) else rest()
		for _, piece in chrome do
			piece.Visible = not on
		end
		for i, page in pages do
			page.Visible = not on and i == window.tab
		end
		updateScale()
	end
	-- ¿Encogida para caber, el botón más pequeño (`smallest`, en diseño) bajaría de 44 px reales?
	local function needsCompact(smallest: number): boolean
		return Ui.fitScale(gui, size.X, size.Y) * smallest < 44
	end

	-- Móvil, para las ventanas sin versión compacta propia (Inventario, Premios, Tesoros, Tienda):
	-- si encogida para caber dejaría algún botón por debajo de 44 px reales, se muestra a la escala
	-- que los deja en 44 dentro de un marco que se desplaza (arrastrando con el dedo) y con una X
	-- fija arriba a la derecha que no se va con el desplazamiento.
	local holder: ScrollingFrame? = nil
	local fixedClose: Button? = nil
	local scrolled = false
	local function smallestButton(): number
		local smallest = math.huge
		for _, d in frame:GetDescendants() do
			if d:IsA("GuiButton") then
				-- Medida fija, o proporcional a un padre de medida fija (filtros de UiKit.chips).
				local parent = d.Parent
				for i, axis in { d.Size.X, d.Size.Y } do
					local parentAxis = if parent and parent:IsA("GuiObject") then (if i == 1 then parent.Size.X else parent.Size.Y) else nil
					local length = axis.Offset
					if axis.Scale > 0 then
						length = if parentAxis and parentAxis.Scale == 0 then axis.Scale * parentAxis.Offset + axis.Offset else 0
					end
					if length > 0 then
						smallest = math.min(smallest, length)
					end
				end
			end
		end
		return if smallest == math.huge then 44 else smallest
	end
	local function syncHolder()
		if holder and fixedClose then
			holder.Visible = scrolled and frame.Visible
			fixedClose.frame.Visible = holder.Visible
		end
	end
	local function adapt()
		if filled or window.ownCompact then
			return
		end
		local smallest = smallestButton()
		local fit = Ui.fitScale(gui, size.X, size.Y)
		if fit * smallest < 44 then
			local scale = math.max(fit, 44 / smallest)
			if not holder then
				holder = new("ScrollingFrame", {
					Name = "Desplazar" .. name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.new(1, -12, 1, -12), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false,
					ScrollingDirection = Enum.ScrollingDirection.XY, ScrollBarThickness = 8, ScrollBarImageColor3 = COLORS.soft,
					ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
				}, gui)
				fixedClose = UiKit.button(gui, {
					Name = "CerrarFijo" .. name, Size = UDim2.fromOffset(48, 48), AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.new(1, -10, 0, 10), ZIndex = 50, Visible = false,
				}, "X", COLORS.red, nil, close)
			end
			-- Lo que sobresale a la izquierda o arriba (pestañas laterales, icono de la cabecera).
			local minX, minY = 0, 0
			for _, c in frame:GetChildren() do
				if c:IsA("GuiObject") and c.Position.X.Scale == 0 and c.Size.X.Scale == 0 then
					minX = math.min(minX, c.Position.X.Offset - c.AnchorPoint.X * c.Size.X.Offset)
				end
				if c:IsA("GuiObject") and c.Position.Y.Scale == 0 and c.Size.Y.Scale == 0 then
					minY = math.min(minY, c.Position.Y.Offset - c.AnchorPoint.Y * c.Size.Y.Offset)
				end
			end
			pop:SetAttribute("Fija", scale)
			frame.Parent = holder
			frame.AnchorPoint = Vector2.zero
			local padX=math.max(8,math.floor((holder.AbsoluteSize.X-(size.X-minX)*scale)/2))
			frame.Position=UDim2.fromOffset(-minX*scale+padX,-minY*scale+16)
			if not scrolled then holder.CanvasPosition=Vector2.zero end
			holder.CanvasSize = UDim2.fromOffset((size.X - minX) * scale + 24, (size.Y - minY) * scale + 32)
			scrolled = true
		elseif scrolled then
			pop:SetAttribute("Fija", nil)
			frame.Parent = gui
			frame.AnchorPoint = Vector2.new(0.5, 0.5)
			scrolled = false
		end
		if not scrolled then
			frame.Position = rest()
		end
		closeButton.frame.Visible=not scrolled
		syncHolder()
		updateScale()
	end
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if frame.Visible then
			adapt()
		end
		syncHolder()
	end)
	Ui.onResize(gui, function()
		if frame.Visible then
			adapt()
		end
	end)

	window = { frame = frame, header = header, pages = pages, tab = 1, setTab = setTab, open = open, close = close, onTab = nil, setFill = setFill, needsCompact = needsCompact, ownCompact = false }
	return window
end

-- Pestañas grandes con icono, pegadas al lado izquierdo de una ventana.
-- items = { { icon, nombre, color } }. Devuelve select(i) y dots (puntos de aviso por pestaña).
function UiKit.rail(window: Frame, items: { { any } }, onPick: (number) -> ()): ((number) -> (), { TextLabel })
	local tabs, dots = {}, {}
	local function select(index: number)
		for i, tab in tabs do
			local on = i == index
			tab.frame.BackgroundColor3 = if on then COLORS.blue else COLORS.row
			tab.frame.Position = UDim2.fromOffset(if on then -88 else -80, 64 + (i - 1) * 86)
			tab.label.TextColor3 = if on then WHITE else COLORS.soft
		end
	end
	for i, item in items do
		local frame = new("TextButton", {
			Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(84, 78), BackgroundColor3 = COLORS.row, BorderSizePixel = 0,
		}, window)
		new("UICorner", { CornerRadius = UDim.new(0, 16) }, frame)
		new("UIStroke", { Thickness = 3, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, RGB(200, 200, 212)) }, frame)
		Icons.new(frame, item[1], { Size = UDim2.fromOffset(44, 44), Position = UDim2.new(0.5, 0, 0, 7), AnchorPoint = Vector2.new(0.5, 0), ZIndex = 2 })
		local label = UiKit.label(frame, { Size = UDim2.new(1, -20, 0, 18), Position = UDim2.new(0, 10, 1, -27), Text = item[2], ZIndex = 2 })
		dots[i] = UiKit.dot(frame, { Position = UDim2.new(1, 6, 0, -6), AnchorPoint = Vector2.new(1, 0), Visible = false, ZIndex = 4 }, "!")
		tabs[i] = { frame = frame, label = label }
		Filigrana.accion(frame, 0.5)
		frame.Activated:Connect(function()
			SoundController.play("click")
			onPick(i)
		end)
	end
	select(1)
	return select, dots
end

-- Fila de filtros con el mismo esmalte: azul el elegido, índigo los demás. El ancho natural de cada uno
-- queda en su atributo Ancho (InventarioAdaptable los reparte en pantallas pequeñas). Devuelve select(i).
function UiKit.chips(parent: Instance?, props: { [string]: any }, names: { string }, onPick: (number) -> ()): (number) -> ()
	local row = new("Frame", { BackgroundTransparency = 1 })
	for key, value in props do
		(row :: any)[key] = value
	end
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, row)
	local chips = {}
	local function select(index: number)
		for i, chip in chips do
			chip.frame.BackgroundColor3 = if i == index then COLORS.blue else COLORS.row
			chip.label.TextColor3 = if i == index then WHITE else COLORS.soft
		end
	end
	for i, name in names do
		local wide = TextService:GetTextSize(name, 15, FONT, Vector2.new(2000, 60)).X + 34
		local chip = new("TextButton", {
			Text = "", AutoButtonColor = false, BackgroundColor3 = COLORS.row, BorderSizePixel = 0, LayoutOrder = i, Size = UDim2.new(0, wide, 1, 0),
		}, row)
		chip:SetAttribute("Ancho", wide)
		new("UICorner", { CornerRadius = UDim.new(0, 12) }, chip)
		new("UIStroke", { Thickness = 2.5, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, chip)
		local label = UiKit.label(chip, { Name = "Texto", Size = UDim2.new(1, -20, 1, -12), Position = UDim2.fromOffset(10, 6), Text = name, ZIndex = 2 })
		local limit = label:FindFirstChildOfClass("UITextSizeConstraint")
		if limit then
			limit.MaxTextSize = 15
		end
		Filigrana.accion(chip, 0.36)
		chips[i] = { frame = chip, label = label }
		chip.Activated:Connect(function()
			SoundController.play("click")
			select(i)
			onPick(i)
		end)
	end
	select(1)
	row.Parent = parent
	return select
end

-- Barra de progreso redonda con texto encima. Devuelve set(fracción, texto, color?) y el marco.
function UiKit.bar(parent: Instance?, props: { [string]: any }, color: Color3): ((number, string?, Color3?) -> (), Frame)
	local back = UiKit.box(parent, props, COLORS.ink, 100, true)
	local fill = new("Frame", { Size = UDim2.new(0, 0, 1, -8), Position = UDim2.fromOffset(4, 4), BackgroundColor3 = color, BorderSizePixel = 0 }, back)
	new("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, RGB(190, 190, 205)) }, fill)
	local text = UiKit.label(back, { Size = UDim2.new(1, -16, 1, -6), Position = UDim2.fromOffset(8, 3), ZIndex = 2 })
	return function(fraction: number, label: string?, newColor: Color3?)
		fill.Size = UDim2.new(math.clamp(fraction, 0, 1), -8, 1, -8)
		fill.Visible = fraction > 0.02
		text.Text = label or ""
		if newColor then
			fill.BackgroundColor3 = newColor
		end
	end, back
end

-- Cuadrícula con barra de desplazamiento para las tarjetas.
function UiKit.grid(parent: Instance?, props: { [string]: any }, cell: Vector2): ScrollingFrame
	local list = new("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 10, ScrollBarImageColor3 = COLORS.soft,
		AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
		-- La barra no tapa las tarjetas, el dedo arrastra suave y no rebota si no hay nada que mover.
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar, ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		ScrollingEnabled = true,
	})
	for key, value in props do
		(list :: any)[key] = value
	end
	new("UIGridLayout", { CellSize = UDim2.fromOffset(cell.X, cell.Y), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingLeft = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6) }, list)
	list.Parent = parent
	return list
end

return UiKit
