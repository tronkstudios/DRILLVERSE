-- Piezas de interfaz de bloques que comparten los paneles pequeños.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Icons = require(ReplicatedStorage:WaitForChild("Shared").Icons)

local RGB = Color3.fromRGB
local Ui = {}
local scales = {}

Ui.COLORS = {
	panel = RGB(54, 48, 72), row = RGB(78, 70, 102), ink = RGB(30, 24, 40),
	blue = RGB(60, 140, 240), green = RGB(60, 185, 85), orange = RGB(240, 130, 35),
	grey = RGB(112, 106, 130), red = RGB(225, 65, 70), gold = RGB(235, 165, 30),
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
	Ui.make("UIStroke", frame, { Thickness = 3, Color = Ui.COLORS.ink, LineJoinMode = Enum.LineJoinMode.Miter })
	return frame
end

function Ui.text(parent, props)
	local label = Ui.make("TextLabel", nil, {
		BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.4,
		TextScaled = true, Text = "", TextXAlignment = Enum.TextXAlignment.Left,
	})
	for key, value in props do
		label[key] = value
	end
	label.Parent = parent
	return label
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
	button.Parent = parent
	button.Activated:Connect(onClick)
	return button, label
end

-- El marco se encoge en pantallas pequeñas, como el resto de la interfaz.
local function refresh()
	local view = workspace.CurrentCamera.ViewportSize
	local scale = math.clamp(math.min(view.X / 1000, view.Y / 600), 0.5, 1.25)
	for _, object in scales do
		object.Scale = scale
	end
end

function Ui.scaled(frame)
	if #scales == 0 then
		workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(refresh)
	end
	table.insert(scales, Ui.make("UIScale", frame))
	refresh()
end

return Ui
