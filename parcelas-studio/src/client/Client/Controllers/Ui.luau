-- Piezas de interfaz de bloques que comparten los paneles pequeños.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icons = require(ReplicatedStorage:WaitForChild("Shared").Icons)
local Theme = require(script.Parent.Theme)

local RGB = Color3.fromRGB
local Filigrana=require(script.Parent.Filigrana)
local Ui = {}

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
	Filigrana.panel(panel,9,.63)
	Ui.make("UIGradient", panel, { Name = "Lienzo", Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(175, 182, 200)) })
end

-- Cabecera de las ventanas pequeñas: la misma placa azul y dorada que las tiendas (Filigrana.cabecera),
-- con el dibujo en la medalla. Devuelve el título.
function Ui.header(header, icon, title)
	Ui.make("UICorner", header, { CornerRadius = UDim.new(0, 14) })
	local picture = icon and Icons.new(header, icon, { Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(12, 6), ZIndex = 3 })
	local label = Ui.text(header, { Name = "Titulo", Size = UDim2.new(1, -124, 0, 28), Position = UDim2.fromOffset(56, 9), Text = title or "" })
	Filigrana.cabecera(header, picture, label, 0.36)
	return label
end

-- La X de cerrar, igual en todas las ventanas: roja, en la esquina y con 44 px reales como mínimo para
-- el dedo, aunque la ventana se haya encogido para caber (en móvil se quedaba en 29).
function Ui.close(panel, onClick)
	local button, label = Ui.button(panel, {
		Name = "Cerrar", Size = UDim2.fromOffset(50, 50), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 8, 0, -8),
		BackgroundColor3 = Ui.COLORS.red, ZIndex = 5,
	}, nil, onClick)
	label.Text = "X"
	label.TextScaled = false
	label.TextSize = 24
	local zoom = panel:FindFirstChildOfClass("UIScale")
	if zoom then
		local function fit()
			local size = math.clamp(math.ceil(44 / math.max(zoom.Scale, 0.1)), 50, 120) -- 120: a 568 x 220 pedía 92 y se quedaba en 38 px
			button.Size = UDim2.fromOffset(size, size)
			label.TextSize = math.round(size * 0.48)
			local art = button:FindFirstChild("Esmalte")
			if art then
				art.SliceScale = 0.41 * size / 50
			end
		end
		zoom:GetPropertyChangedSignal("Scale"):Connect(fit)
		fit()
	end
	return button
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
	Filigrana.accion(button,.41)
	if not icon then
		-- Entre los dos remates. En un botón pequeño el margen cede para que el texto no se achique.
		local side = button:GetAttribute("Remate") or 8
		if button.Size.X.Scale == 0 then
			side = math.clamp(math.floor((button.Size.X.Offset - 24) / 2), 5, side)
		end
		Filigrana.conjunto(button, nil, label, side)
	end
	button.Parent = parent
	button.Activated:Connect(onClick)
	return button, label
end

-- Un panel se mide dentro de la zona segura real. Al destruirlo no queda en una lista global.
-- `full`: ventana centrada que en una pantalla pequeña crece hasta donde quepa (nunca por encima de su
-- tamaño) y se recoloca para verse entera.
function Ui.scaled(frame, full)
	local zoom = Ui.make("UIScale",frame)
	local home = frame.Position
	local function layout()
		local space = Ui.available(frame)
		local size = frame.Size
		local w = size.X.Scale*space.X + size.X.Offset
		local h = size.Y.Scale*space.Y + size.Y.Offset
		local normal = math.clamp(math.min(space.X/1000, space.Y/600),0.58,1.25)
		if full or (w<=420 and h<=500) then normal = math.max(normal,1) end
		zoom.Scale = math.max(0.1,math.min(normal,(space.X-18)/math.max(1,w),(space.Y-18)/math.max(1,h)))
		if full then
			local half = h*zoom.Scale/2 + 7
			local y = math.clamp(home.Y.Scale*space.Y + home.Y.Offset, half, math.max(half, space.Y - half))
			local at = UDim2.new(home.X, UDim.new(0, math.round(y)))
			frame.Position = at
			if frame:GetAttribute("PosicionBase") then
				frame:SetAttribute("PosicionBase", at) -- desde aquí entra la ventana (PanelNav)
			end
		end
	end
	local detach = Ui.onResize(frame,layout)
	frame:GetPropertyChangedSignal("Size"):Connect(layout)
	frame.Destroying:Once(detach)
	return zoom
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

-- Escala para que una ventana de width x height quepa con un margen. El tope alto es 1,3 (más grande no aporta).
function Ui.fitScale(gui, width, height, margin, maxScale)
	local space = Ui.available(gui)
	local edge = margin or 12
	return math.clamp(math.min((space.X - edge * 2) / width, (space.Y - edge * 2) / height), 0.1, maxScale or 1.3)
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
