-- Piezas del estilo nuevo de los menús (el de los simuladores populares de Roblox):
-- ventanas con esquinas redondeadas y pestañas, botones gorditos con brillo, tarjetas en
-- cuadrícula con el objeto en 3D y el color de su rareza, y fichas de detalle.
-- Lo usan RobotShop y los menús nuevos; así todos se ven y se manejan igual.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Icons = require(Shared.Icons)
local SoundController = require(script.Parent.SoundController)

local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)

local UiKit = {}

UiKit.COLORS = {
	panel = RGB(54, 48, 72), row = RGB(78, 70, 102), ink = RGB(30, 24, 40), well = RGB(44, 38, 60),
	orange = RGB(240, 130, 35), blue = RGB(60, 140, 240), green = RGB(60, 185, 85),
	purple = RGB(155, 85, 230), gold = RGB(235, 165, 30), grey = RGB(112, 106, 130),
	red = RGB(225, 65, 70), robux = RGB(20, 160, 110), soft = RGB(206, 200, 226),
	cantAfford = RGB(255, 120, 120),
}
local COLORS = UiKit.COLORS
local FONT = Enum.Font.FredokaOne

local scales: { UIScale } = {}

function UiKit.new(className: string, props: { [string]: any }?, parent: Instance?): any
	local object = Instance.new(className)
	for key, value in props or {} do
		(object :: any)[key] = value
	end
	object.Parent = parent
	return object
end
local new = UiKit.new

-- Todo se encoge a la vez en pantallas pequeñas (misma regla que el resto del HUD).
local function updateScale()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local view = camera.ViewportSize
	local base = math.clamp(math.min(view.X / 1000, view.Y / 600), 0.5, 1.25)
	for _, s in scales do
		-- Las ventanas pegadas a un lado no pueden pasar del 78 % del alto de la pantalla.
		local fit = s:GetAttribute("FitHeight")
		local scale = if fit then math.max(math.min(base, view.Y * 0.78 / fit), 0.35) else base
		s:SetAttribute("Base", scale)
		s.Scale = scale * (s:GetAttribute("Pop") or 1)
	end
end

function UiKit.scaled(frame: GuiObject): UIScale
	local scale = new("UIScale", nil, frame)
	table.insert(scales, scale)
	if #scales == 1 then
		workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(updateScale)
		if workspace.CurrentCamera then
			workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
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
	label.Parent = parent
	return label
end

export type Button = {
	frame: TextButton,
	label: TextLabel,
	setColor: (Color3) -> (),
	setText: (string) -> (),
	setTextColor: (Color3) -> (),
}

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
		Size = UDim2.new(1, -12, 0.36, 0), Position = UDim2.fromOffset(6, 5), BackgroundColor3 = WHITE,
		BackgroundTransparency = 0.72, BorderSizePixel = 0,
	}, button)
	new("UICorner", { CornerRadius = UDim.new(0, 8) }, shine)
	local label
	if icon then
		Icons.new(button, icon, { Size = UDim2.fromOffset(30, 30), Position = UDim2.new(0, 8, 0.5, -1), AnchorPoint = Vector2.new(0, 0.5), ZIndex = 2 })
		label = UiKit.label(button, { Size = UDim2.new(1, -52, 1, -14), Position = UDim2.fromOffset(44, 7), ZIndex = 2 })
	else
		label = UiKit.label(button, { Size = UDim2.new(1, -16, 1, -14), Position = UDim2.fromOffset(8, 7), ZIndex = 2 })
	end
	new("UITextSizeConstraint", { MaxTextSize = 24 }, label)
	label.Text = text
	local scale = new("UIScale", nil, button)
	button.MouseButton1Down:Connect(function()
		TweenService:Create(scale, TweenInfo.new(0.06), { Scale = 0.94 }):Play()
	end)
	local function up()
		TweenService:Create(scale, TweenInfo.new(0.18, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	button.MouseButton1Up:Connect(up)
	button.MouseLeave:Connect(up)
	button.Activated:Connect(function()
		SoundController.play("click")
		onClick()
	end)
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
	}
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
}

-- Ancho de las ventanas: caben pegadas a un lado sin tapar al personaje ni el centro.
UiKit.PANEL_WIDTH = 470

-- Pega una ventana al lado derecho de la pantalla (lejos del personaje y del centro) y
-- añade una capa invisible detrás: tocar fuera de la ventana la cierra.
-- close() se llama al tocar fuera. Devuelve la capa por si hace falta.
function UiKit.dock(frame: GuiObject, close: () -> ()): TextButton
	frame.AnchorPoint = Vector2.new(1, 0.5)
	frame.Position = UDim2.new(1, -18, 0.52, 0)
	local scale = frame:FindFirstChildOfClass("UIScale")
	if scale then
		scale:SetAttribute("FitHeight", frame.Size.Y.Offset)
		updateScale()
	end
	local backdrop = new("TextButton", {
		Name = frame.Name .. "Fuera", Text = "", AutoButtonColor = false, BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1), Position = UDim2.fromScale(0, 0), ZIndex = math.max(frame.ZIndex - 1, 0),
		Visible = frame.Visible, Selectable = false,
	}, frame.Parent)
	backdrop.Activated:Connect(close)
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		backdrop.Visible = frame.Visible
	end)
	-- La capa va antes que la ventana entre sus hermanos, para quedar debajo.
	frame.Parent = nil
	frame.Parent = backdrop.Parent
	return backdrop
end

-- Ventana con cabecera de color, icono grande, X roja y pestañas. Cada pestaña tiene su página.
-- Se abre pegada al lado derecho (UiKit.dock) y se cierra con la X o tocando fuera.
function UiKit.window(gui: Instance, name: string, title: string, icon: string, color: Color3, size: Vector2, tabs: { string }): Window
	local frame = UiKit.box(gui, {
		Name = name, Size = UDim2.fromOffset(size.X, size.Y), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.54),
		Visible = false, Active = true,
	}, COLORS.panel, 18, true)
	local pop = UiKit.scaled(frame)
	local header = UiKit.box(frame, { Size = UDim2.new(1, 0, 0, 54) }, color, 18)
	Icons.new(header, icon, { Size = UDim2.fromOffset(62, 62), Position = UDim2.fromOffset(6, -12), ZIndex = 3 })
	UiKit.label(header, { Size = UDim2.new(0.5, -80, 1, -16), Position = UDim2.fromOffset(76, 8), Text = title, TextXAlignment = Enum.TextXAlignment.Left })

	local window: Window
	local buttons: { Button } = {}
	local pages: { Frame } = {}
	local function setTab(index: number)
		window.tab = index
		for i, page in pages do
			page.Visible = i == index
			buttons[i].setColor(if i == index then color else COLORS.row)
			buttons[i].setTextColor(if i == index then WHITE else COLORS.soft)
		end
		if window.onTab then
			window.onTab(index)
		end
	end
	local function close()
		frame.Visible = false
	end
	local function open(index: number?)
		frame.Visible = true
		-- Aparece con un pequeño rebote.
		pop:SetAttribute("Pop", 0.86)
		pop.Scale = (pop:GetAttribute("Base") or 1) * 0.86
		TweenService:Create(pop, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = pop:GetAttribute("Base") or 1 }):Play()
		pop:SetAttribute("Pop", 1)
		setTab(index or window.tab)
	end
	-- X grande, fácil de tocar con el dedo.
	UiKit.button(header, { Size = UDim2.fromOffset(52, 52), Position = UDim2.new(1, -56, 0, -4), ZIndex = 4 }, "X", COLORS.red, nil, close)
	UiKit.dock(frame, close)

	local width = (size.X - 28 - (#tabs - 1) * 8) / #tabs
	for i, text in tabs do
		buttons[i] = UiKit.button(frame, { Size = UDim2.fromOffset(width, 46), Position = UDim2.fromOffset(14 + (i - 1) * (width + 8), 64) }, text, COLORS.row, nil, function()
			setTab(i)
		end)
		pages[i] = new("Frame", { Size = UDim2.new(1, -28, 1, -132), Position = UDim2.fromOffset(14, 120), BackgroundTransparency = 1, Visible = false }, frame)
	end
	window = { frame = frame, header = header, pages = pages, tab = 1, setTab = setTab, open = open, close = close, onTab = nil }
	return window
end

-- Pestañas grandes con icono, pegadas al lado izquierdo de una ventana.
-- items = { { icon, nombre, color } }. Devuelve select(i) y dots (puntos de aviso por pestaña).
function UiKit.rail(window: Frame, items: { { any } }, onPick: (number) -> ()): ((number) -> (), { TextLabel })
	local tabs, dots = {}, {}
	local function select(index: number)
		for i, tab in tabs do
			local on = i == index
			tab.frame.BackgroundColor3 = if on then items[i][3] else COLORS.row
			tab.stroke.Color = if on then WHITE else COLORS.ink
			tab.frame.Position = UDim2.fromOffset(if on then -88 else -80, 64 + (i - 1) * 86)
			tab.label.TextColor3 = if on then WHITE else COLORS.soft
		end
	end
	for i, item in items do
		local frame = new("TextButton", {
			Text = "", AutoButtonColor = false, Size = UDim2.fromOffset(84, 78), BackgroundColor3 = COLORS.row, BorderSizePixel = 0,
		}, window)
		new("UICorner", { CornerRadius = UDim.new(0, 16) }, frame)
		local stroke = new("UIStroke", { Thickness = 3, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, frame)
		new("UIGradient", { Rotation = 90, Color = ColorSequence.new(WHITE, RGB(200, 200, 212)) }, frame)
		Icons.new(frame, item[1], { Size = UDim2.fromOffset(50, 50), Position = UDim2.new(0.5, 0, 0, 2), AnchorPoint = Vector2.new(0.5, 0) })
		local label = UiKit.label(frame, { Size = UDim2.new(1, -8, 0, 20), Position = UDim2.new(0, 4, 1, -25), Text = item[2] })
		dots[i] = UiKit.dot(frame, { Position = UDim2.new(1, 6, 0, -6), AnchorPoint = Vector2.new(1, 0), Visible = false, ZIndex = 4 }, "!")
		tabs[i] = { frame = frame, stroke = stroke, label = label }
		frame.Activated:Connect(function()
			SoundController.play("click")
			onPick(i)
		end)
	end
	select(1)
	return select, dots
end

-- Fila de filtros redondos. Devuelve select(i).
function UiKit.chips(parent: Instance?, props: { [string]: any }, names: { string }, onPick: (number) -> ()): (number) -> ()
	local row = new("Frame", { BackgroundTransparency = 1 })
	for key, value in props do
		(row :: any)[key] = value
	end
	new("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, row)
	local chips = {}
	local function select(index: number)
		for i, chip in chips do
			chip.BackgroundColor3 = if i == index then COLORS.orange else COLORS.row
			chip.TextColor3 = if i == index then WHITE else COLORS.soft
		end
	end
	for i, name in names do
		local chip = new("TextButton", {
			Text = name, Font = FONT, TextSize = 15, AutoButtonColor = false, BorderSizePixel = 0, LayoutOrder = i,
			AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.new(0, 0, 1, 0),
		}, row)
		new("UICorner", { CornerRadius = UDim.new(1, 0) }, chip)
		new("UIStroke", { Thickness = 2.5, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, chip)
		new("UIPadding", { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12) }, chip)
		chips[i] = chip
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
		BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 8, ScrollBarImageColor3 = COLORS.soft,
		AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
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
