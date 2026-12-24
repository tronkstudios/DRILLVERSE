-- Piezas de interfaz de bloques que comparten los paneles pequeños.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icons = require(ReplicatedStorage:WaitForChild("Shared").Icons)
local Theme = require(script.Parent.Theme)

local RGB = Color3.fromRGB
local Ui = {}
local scales = {}

Ui.COLORS = {
	panel = RGB(22, 36, 61), row = RGB(36, 54, 86), ink = RGB(10, 16, 28),
	blue = RGB(50, 140, 255), green = RGB(60, 185, 85), orange = RGB(255, 138, 31),
	grey = RGB(88, 104, 124), red = RGB(239, 71, 88), gold = RGB(235, 165, 30),
}

function Ui.make(class, parent, props)
	local object = Instance.new(class)
	for key, value in props or {} do
		object[key] = value
	end
	object.Parent = parent
	return object
end

function Ui.frame(parent, props)
	local frame = Ui.make("Frame", parent, props)
	frame.BorderSizePixel = 0
	Ui.make("UIStroke", frame, { Thickness = 3, Color = Ui.COLORS.ink, LineJoinMode = Enum.LineJoinMode.Round })
	Ui.make("UICorner", frame, { CornerRadius = UDim.new(0, 10) })
	return frame
end

-- Fondo de ventana "lienzo al atardecer" (bóveda): un poco más claro arriba que abajo.
function Ui.canvas(panel)
	Ui.make("UIGradient", panel, { Name = "Lienzo", Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(175, 182, 200)) })
end

-- Cabecera de color con brillo y labio, redondeada como la ventana.
function Ui.header(header)
	Ui.make("UICorner", header, { CornerRadius = UDim.new(0, 10) })
	Ui.make("UIGradient", header, { Name = "Caramelo", Rotation = 90, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
		ColorSequenceKeypoint.new(0.8, Color3.fromRGB(222, 222, 222)),
		ColorSequenceKeypoint.new(0.82, Color3.fromRGB(160, 160, 160)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(160, 160, 160)),
	}) })
end

function Ui.text(parent, props)
	local label = Ui.make("TextLabel", nil, {
		BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.4,
		TextScaled = true, Text = "", TextXAlignment = Enum.TextXAlignment.Left,
	})
	for key, value in props do
		label[key] = value
	end
	Theme.fit(label) -- tamaño según el papel (Theme.TEXT), no según lo que mida la caja
	label.Parent = parent
	return label
end

-- Acabado "de caramelo" (bóveda, Ink and Candy): esquinas redondas, brillo arriba y un
-- labio más oscuro abajo. Los botones además se hunden un poco al pulsarlos.
local CANDY_SHADE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
	ColorSequenceKeypoint.new(0.45, Color3.fromRGB(240, 240, 240)),
	ColorSequenceKeypoint.new(0.83, Color3.fromRGB(214, 214, 214)),
	ColorSequenceKeypoint.new(0.85, Color3.fromRGB(150, 150, 150)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(150, 150, 150)),
})

local function reducedMotion()
	local player = game:GetService("Players").LocalPlayer
	return (player and player:GetAttribute("ReducedMotion")) or game:GetService("GuiService").ReducedMotionEnabled
end

local function pressable(button)
	local scale = Ui.make("UIScale", button, { Name = "Pulsar" })
	local tweens = game:GetService("TweenService")
	local function to(value, style)
		if reducedMotion() then
			scale.Scale = 1
			return
		end
		tweens:Create(scale, TweenInfo.new(0.09, style or Enum.EasingStyle.Quad), { Scale = value }):Play()
	end
	button.MouseButton1Down:Connect(function() to(0.96) end) -- 96 % durante ~90 ms (informe de HUD)
	button.MouseButton1Up:Connect(function() to(1, Enum.EasingStyle.Back) end)
	button.MouseLeave:Connect(function() to(1) end)
	button.SelectionGained:Connect(function() to(1.06, Enum.EasingStyle.Back) end)
	button.SelectionLost:Connect(function() to(1) end)
end

Ui.reducedMotion = reducedMotion

-- skipPress: para botones que ya traen su propia animación al pulsar.
function Ui.candy(object, radius, skipPress)
	Ui.make("UICorner", object, { CornerRadius = UDim.new(0, radius or 12) })
	for _, child in object:GetChildren() do
		if child:IsA("UIStroke") then
			child.LineJoinMode = Enum.LineJoinMode.Round
		end
	end
	if not object:FindFirstChildOfClass("UIGradient") then
		Ui.make("UIGradient", object, { Name = "Caramelo", Rotation = 90, Color = CANDY_SHADE })
	end
	if object:IsA("GuiButton") and not skipPress then
		pressable(object)
	end
end

-- Dibujo de Shared.Icons (sin texto ni emojis): para quien solo tiene Ui a mano.
function Ui.icon(parent, name, props)
	return Icons.new(parent, name, props)
end

function Ui.button(parent, props, icon, onClick)
	local button = Ui.make("TextButton", nil, { Text = "", BorderSizePixel = 0 })
	for key, value in props do
		button[key] = value
	end
	Ui.make("UIStroke", button, { Thickness = 3, Color = Ui.COLORS.ink, LineJoinMode = Enum.LineJoinMode.Miter, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local label
	if icon then
		Icons.new(button, icon, { Size = UDim2.fromScale(0.9, 0.54), Position = UDim2.fromScale(0.5, 0.07), AnchorPoint = Vector2.new(0.5, 0) })
		label = Ui.text(button, { Size = UDim2.new(1, -8, 0.28, 0), Position = UDim2.new(0, 4, 0.65, 0), TextXAlignment = Enum.TextXAlignment.Center })
	else
		label = Ui.text(button, { Size = UDim2.new(1, -12, 1, -12), Position = UDim2.fromOffset(6, 6), TextXAlignment = Enum.TextXAlignment.Center })
	end
	Ui.candy(button)
	button.Parent = parent
	button.Activated:Connect(onClick)
	return button, label
end

-- El marco se encoge en pantallas pequeñas, como el resto de la interfaz.
local function refresh()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local view = camera.ViewportSize
	local scale = math.clamp(math.min(view.X / 1000, view.Y / 600), 0.5, 1.25)
	for _, object in scales do
		object.Scale = scale
	end
end

function Ui.scaled(frame)
	if #scales == 0 and workspace.CurrentCamera then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(refresh)
	end
	table.insert(scales, Ui.make("UIScale", frame))
	refresh()
end

------------------------------------------------------------------ VENTANAS QUE CABEN ENTERAS
-- Ventanas de tamaño fijo (tiendas): en vez de escalar por una pantalla "de diseño" de 1000 x 600,
-- se calcula cuánto hay que encogerlas (o estirarlas) para que quepan en el espacio real de
-- pantalla: el ScreenGui, que ya descuenta la barra de Roblox y las zonas seguras del móvil.

-- Espacio libre en pantalla para una ventana puesta dentro de `gui`.
function Ui.available(gui)
	local screen = gui
	if screen and not screen:IsA("ScreenGui") then
		screen = screen:FindFirstAncestorWhichIsA("ScreenGui")
	end
	local size = screen and screen.AbsoluteSize
	if not size or size.X < 50 or size.Y < 50 then
		local camera = workspace.CurrentCamera
		size = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	end
	return size
end

-- Escala para que una ventana de width x height quepa con un margen. Tope bajo 0,4 (más pequeño
-- no se lee) y tope alto 1,3 (más grande no aporta).
function Ui.fitScale(gui, width, height, margin, maxScale)
	local space = Ui.available(gui)
	local edge = margin or 12
	return math.clamp(math.min((space.X - edge * 2) / width, (space.Y - edge * 2) / height), 0.4, maxScale or 1.3)
end

-- Llama a `apply` ahora y cada vez que cambia el tamaño de pantalla. Devuelve una función para
-- soltar las conexiones.
function Ui.onResize(gui, apply)
	local screen = gui:IsA("ScreenGui") and gui or gui:FindFirstAncestorWhichIsA("ScreenGui")
	local sizeChanged = screen and screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(apply)
	local viewportChanged
	local function listen()
		if viewportChanged then
			viewportChanged:Disconnect()
		end
		local camera = workspace.CurrentCamera
		viewportChanged = camera and camera:GetPropertyChangedSignal("ViewportSize"):Connect(apply)
		apply()
	end
	-- La conexión de CurrentCamera sobrevive a todos los cambios de cámara.
	local cameraChanged = workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(listen)
	listen()
	return function()
		cameraChanged:Disconnect()
		if viewportChanged then
			viewportChanged:Disconnect()
		end
		if sizeChanged then
			sizeChanged:Disconnect()
		end
	end
end

-- Tamaño mínimo cómodo para el dedo, en píxeles de pantalla (Roblox recomienda unos 44).
Ui.TOUCH_MIN = 44

-- true si lo último que usó el jugador fue una pantalla táctil (o es un móvil sin teclado).
function Ui.touching()
	local input = game:GetService("UserInputService")
	local last = input:GetLastInputType()
	return last == Enum.UserInputType.Touch or (input.TouchEnabled and not input.KeyboardEnabled)
end

return Ui
