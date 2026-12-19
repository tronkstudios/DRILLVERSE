-- Viajes entre places: panel para confirmar, pantalla de carga al salir y fundido al llegar.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TeleportService = game:GetService("TeleportService")
local TweenService = game:GetService("TweenService")
local Icons = require(ReplicatedStorage:WaitForChild("Shared").Icons)

local player = Players.LocalPlayer
local RGB = Color3.fromRGB

local PortalController = {}

local function corner(parent, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
end

local function label(parent, text, size, position, textSize, color)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Size = size
	l.Position = position
	l.Font = Enum.Font.FredokaOne
	l.Text = text
	l.TextSize = textSize
	l.TextWrapped = true
	l.TextColor3 = color or Color3.new(1, 1, 1)
	l.Parent = parent
	return l
end

-- Pantalla de carga (se reutiliza al llegar al otro place con SetTeleportGui).
local function loadingScreen(title)
	local gui = Instance.new("ScreenGui")
	gui.Name = "ViajeDrillverse"
	gui.IgnoreGuiInset = true
	gui.DisplayOrder = 100
	gui.ResetOnSpawn = false
	local back = Instance.new("Frame")
	back.Name = "Back"
	back.Size = UDim2.fromScale(1, 1)
	back.BackgroundColor3 = RGB(28, 34, 56)
	back.Parent = gui
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new(RGB(40, 70, 120), RGB(30, 24, 60))
	gradient.Rotation = 90
	gradient.Parent = back
	label(back, "VIAJANDO A", UDim2.fromScale(1, 0.06), UDim2.fromScale(0, 0.38), 26, RGB(170, 210, 255))
	label(back, string.upper(title), UDim2.fromScale(1, 0.1), UDim2.fromScale(0, 0.44), 54)
	local tip = label(back, "Tus monedas, tus robots y tu mecha viajan contigo", UDim2.fromScale(1, 0.05), UDim2.fromScale(0, 0.58), 20, RGB(220, 230, 255))
	tip.Name = "Tip"
	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(0.3, 0, 0, 8)
	bar.Position = UDim2.fromScale(0.35, 0.66)
	bar.BackgroundColor3 = RGB(70, 80, 120)
	bar.Parent = back
	corner(bar, 4)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(0.1, 1)
	fill.BackgroundColor3 = RGB(130, 210, 255)
	fill.Parent = bar
	corner(fill, 4)
	TweenService:Create(fill, TweenInfo.new(6, Enum.EasingStyle.Quad), { Size = UDim2.fromScale(0.95, 1) }):Play()
	return gui
end

function PortalController.start()
	local gui = Instance.new("ScreenGui")
	gui.Name = "Portal"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 20
	gui.Parent = player:WaitForChild("PlayerGui")

	local panel = Instance.new("Frame")
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.fromScale(0.5, 0.5)
	panel.Size = UDim2.fromOffset(420, 230)
	panel.BackgroundColor3 = RGB(36, 42, 66)
	panel.Visible = false
	panel.Parent = gui
	corner(panel, 16)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = RGB(130, 210, 255)
	stroke.Parent = panel
	-- Dibujo «portal» del pack a la izquierda del título (antes el emoji «🌀»).
	Icons.new(panel, "portal", { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(12, 12) })
	local title = label(panel, "", UDim2.new(1, -72, 0, 40), UDim2.fromOffset(58, 12), 30)
	local text = label(panel, "", UDim2.new(1, -40, 0, 90), UDim2.fromOffset(20, 56), 18, RGB(210, 220, 240))
	local function button(caption, color, x)
		local b = Instance.new("TextButton")
		b.Size = UDim2.fromOffset(170, 48)
		b.Position = UDim2.new(0.5, x, 1, -62)
		b.BackgroundColor3 = color
		b.Font = Enum.Font.FredokaOne
		b.Text = caption
		b.TextSize = 22
		b.TextColor3 = Color3.new(1, 1, 1)
		b.Parent = panel
		corner(b, 12)
		return b
	end
	local go = button("¡Viajar!", RGB(70, 170, 100), -180)
	local cancel = button("Ahora no", RGB(120, 90, 100), 10)

	local remotes = ReplicatedStorage:WaitForChild("PortalRemotes")
	local current, currentName = nil, nil
	remotes.Offer.OnClientEvent:Connect(function(destination, name, description)
		current, currentName = destination, name
		title.Text = name
		text.Text = description
		panel.Visible = true
	end)
	cancel.Activated:Connect(function()
		panel.Visible = false
	end)
	local screen
	go.Activated:Connect(function()
		if current then
			panel.Visible = false
			remotes.Go:FireServer(current)
		end
	end)
	remotes.Result.OnClientEvent:Connect(function(ok, name)
		if ok then
			if screen then
				screen:Destroy()
			end
			screen = loadingScreen(name or currentName or "")
			screen.Parent = player.PlayerGui
			TeleportService:SetTeleportGui(screen)
		elseif screen then
			screen:Destroy()
			screen = nil
		end
	end)

	-- Llegada: la misma pantalla se desvanece al cargar.
	local arriving = TeleportService:GetArrivingTeleportGui()
	if arriving then
		arriving.Parent = player.PlayerGui
		task.delay(2.5, function()
			local back = arriving:FindFirstChild("Back")
			if back then
				for _, d in back:GetDescendants() do
					if d:IsA("TextLabel") then
						TweenService:Create(d, TweenInfo.new(0.8), { TextTransparency = 1 }):Play()
					elseif d:IsA("Frame") then
						TweenService:Create(d, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
					end
				end
				TweenService:Create(back, TweenInfo.new(1), { BackgroundTransparency = 1 }):Play()
			end
			task.wait(1.1)
			arriving:Destroy()
		end)
	end
end

return PortalController
