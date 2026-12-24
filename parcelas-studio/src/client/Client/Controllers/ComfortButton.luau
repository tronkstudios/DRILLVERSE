-- Botón pequeño con las opciones de comodidad: menos movimiento, menos destellos y vibración.
-- Guarda cada opción en un atributo del jugador (ReducedMotion, ReducedFlashes, NoHaptics) que
-- leen RockFeel, Juice, Ui y Toasts. Se guardan solas (ServerScriptService.ComodidadAjustes);
-- el "Reducir movimiento" de los ajustes de Roblox también vale.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Icons = require(ReplicatedStorage:WaitForChild("Shared").Icons)

local player = Players.LocalPlayer
local RGB = Color3.fromRGB
local PANEL, ROW, INK = RGB(23, 35, 51), RGB(36, 52, 74), RGB(10, 16, 26)
local ON, OFF, WHITE = RGB(60, 185, 85), RGB(88, 104, 124), RGB(245, 247, 250)

-- invert = el atributo apaga la opción (NoHaptics).
local OPTIONS = {
	{ name = "Menos movimiento", attribute = "ReducedMotion" },
	{ name = "Menos destellos", attribute = "ReducedFlashes" },
	{ name = "Vibración", attribute = "NoHaptics", invert = true },
}

local ComfortButton = {}

local function make(class: string, parent: Instance?, props: { [string]: any }): any
	local obj = Instance.new(class)
	for key, value in props do
		(obj :: any)[key] = value
	end
	obj.Parent = parent
	return obj
end

local function dress(obj: GuiObject, radius: number)
	make("UICorner", obj, { CornerRadius = UDim.new(0, radius) })
	make("UIStroke", obj, { Thickness = 3, Color = INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
end

local started = false
function ComfortButton.start()
	if started then
		return
	end
	started = true
	local gui = make("ScreenGui", nil, { Name = "Comodidad", ResetOnSpawn = false, DisplayOrder = 15, ClipToDeviceSafeArea = false, ScreenInsets = Enum.ScreenInsets.TopbarSafeInsets, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local open = make("TextButton", gui, {
		Name = "Abrir", Size = UDim2.fromOffset(44, 44), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 60, 0.5, 0), BackgroundColor3 = PANEL, BackgroundTransparency = 0.1, -- a la derecha del botón de sonido
		Font = Enum.Font.FredokaOne, Text = "", TextSize = 26, TextColor3 = WHITE, AutoButtonColor = true,
	})
	-- Dibujo «comfort» del pack (antes el texto «⚙»).
	Icons.new(open, "comfort", { Size = UDim2.fromScale(0.76, 0.76), Position = UDim2.fromScale(0.12, 0.12) })
	make("UICorner", open, { CornerRadius = UDim.new(1, 0) })
	local layer = make("ScreenGui",nil,{Name="DrillverseComodidadPanel",DisplayOrder=17,ResetOnSpawn=false,ZIndexBehavior=Enum.ZIndexBehavior.Sibling})
	local card = make("Frame", layer, {
		Name = "Opciones", Size = UDim2.fromOffset(270, 48 * #OPTIONS + 62), AnchorPoint=Vector2.new(.5,.5), Position = UDim2.fromScale(.5,.5), BackgroundColor3 = PANEL, Visible = false, Active = true,
	})
	dress(card, 14)
	local function close() card.Visible=false end
	local done=make("TextButton",card,{Name="Hecho",Text="Listo",Font=Enum.Font.GothamBold,TextSize=17,TextColor3=WHITE,BackgroundColor3=Color3.fromRGB(28,110,175),Size=UDim2.new(1,-16,0,42),Position=UDim2.new(0,8,1,-50)})
	dress(done,10)
	done.Activated:Connect(close)
	require(script.Parent.Ui).scaled(card)
	require(script.Parent.Controles).window(card,close)
	local touched = false
	local function save()
		touched = true
		local remote = ReplicatedStorage:FindFirstChild("ComodidadAjustes")
		if remote then
			local values = {}
			for _, option in OPTIONS do
				values[option.attribute] = player:GetAttribute(option.attribute) == true
			end
			task.spawn(function()
				remote:InvokeServer("save", values)
			end)
		end
	end
	for i, option in OPTIONS do
		local button = make("TextButton", card, {
			Name = option.attribute, Size = UDim2.new(1, -16, 0, 44), Position = UDim2.fromOffset(8, 8 + (i - 1) * 48), BackgroundColor3 = ROW, Text = "", AutoButtonColor = true,
		})
		make("UICorner", button, { CornerRadius = UDim.new(0, 10) })
		make("TextLabel", button, {
			Size = UDim2.new(1, -76, 1, 0), Position = UDim2.fromOffset(12, 0), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, Text = option.name,
			TextSize = 18, TextColor3 = WHITE, TextXAlignment = Enum.TextXAlignment.Left,
		})
		local state = make("TextLabel", button, {
			Size = UDim2.fromOffset(48, 28), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), Font = Enum.Font.FredokaOne, TextSize = 16, TextColor3 = WHITE,
		})
		make("UICorner", state, { CornerRadius = UDim.new(1, 0) })
		local function paint()
			local active = (player:GetAttribute(option.attribute) == true) ~= (option.invert == true)
			state.Text = if active then "SÍ" else "NO"
			state.BackgroundColor3 = if active then ON else OFF
		end
		paint()
		player:GetAttributeChangedSignal(option.attribute):Connect(paint)
		button.Activated:Connect(function()
			player:SetAttribute(option.attribute, not (player:GetAttribute(option.attribute) == true))
			save()
		end)
	end
	open.Activated:Connect(function()
		card.Visible = not card.Visible
	end)
	gui.Parent = player:WaitForChild("PlayerGui")
	layer.Parent = gui.Parent
	-- Lo guardado llega del servidor; si el jugador ya ha tocado algo, manda lo suyo.
	task.spawn(function()
		local remote = ReplicatedStorage:WaitForChild("ComodidadAjustes", 30)
		local ok, saved = pcall(function()
			return remote and remote:InvokeServer("load")
		end)
		if ok and type(saved) == "table" and not touched then
			for _, option in OPTIONS do
				player:SetAttribute(option.attribute, saved[option.attribute] == true)
			end
		end
	end)
end

return ComfortButton
