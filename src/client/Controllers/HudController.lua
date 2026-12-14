-- Interfaz cartoon hecha por código: contador de monedas, mochila,
-- botones laterales y paneles de tienda (Taladros y Mineros).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Upgrades = require(Shared.Config.Upgrades)
local Miners = require(Shared.Config.Miners)
local Products = require(Shared.Config.Products)
local NumberFormat = require(Shared.NumberFormat)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local HudController = {}
local ui = {}
local state = nil

local COLORS = {
	panel = Color3.fromRGB(255, 248, 230),
	dark = Color3.fromRGB(60, 40, 30),
	orange = Color3.fromRGB(255, 150, 40),
	blue = Color3.fromRGB(70, 160, 255),
	green = Color3.fromRGB(80, 210, 90),
	purple = Color3.fromRGB(170, 90, 240),
	gold = Color3.fromRGB(255, 200, 40),
	grey = Color3.fromRGB(170, 165, 160),
}

local function style(obj, radius, strokeColor)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, radius or 12)
	c.Parent = obj
	local s = Instance.new("UIStroke")
	s.Thickness = 3
	s.Color = strokeColor or COLORS.dark
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = obj
end

local function text(parent, props)
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Font = Enum.Font.FredokaOne
	l.TextColor3 = Color3.new(1, 1, 1)
	l.TextStrokeTransparency = 0
	l.TextScaled = true
	for k, v in props do
		l[k] = v
	end
	l.Parent = parent
	return l
end

local function button(parent, props, onClick)
	local b = Instance.new("TextButton")
	b.Font = Enum.Font.FredokaOne
	b.TextColor3 = Color3.new(1, 1, 1)
	b.TextStrokeTransparency = 0
	b.TextScaled = true
	b.AutoButtonColor = true
	for k, v in props do
		b[k] = v
	end
	style(b, 10)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.PaddingTop = UDim.new(0, 4)
	pad.PaddingBottom = UDim.new(0, 4)
	pad.Parent = b
	b.Parent = parent
	b.Activated:Connect(function()
		local size = b.Size
		b.Size = UDim2.new(size.X.Scale * 0.95, size.X.Offset * 0.95, size.Y.Scale * 0.95, size.Y.Offset * 0.95)
		TweenService:Create(b, TweenInfo.new(0.15, Enum.EasingStyle.Back), { Size = size }):Play()
		onClick()
	end)
	return b
end

local function request(action, arg)
	task.spawn(function()
		remotes.Request:InvokeServer(action, arg)
	end)
end

local function toast(message)
	local t = ui.toast
	t.Text = message
	t.TextTransparency = 0
	t.TextStrokeTransparency = 0
	t.Position = UDim2.fromScale(0.5, 0.87)
	TweenService:Create(t, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.84) }):Play()
	local token = {}
	ui.toastToken = token
	task.delay(2.5, function()
		if ui.toastToken == token then
			TweenService:Create(t, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		end
	end)
end

local function panel(gui, title, color)
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromOffset(460, 400)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.52)
	frame.BackgroundColor3 = COLORS.panel
	frame.Visible = false
	style(frame, 18)
	frame.Parent = gui
	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 50)
	header.BackgroundColor3 = color
	style(header, 18)
	header.Parent = frame
	text(header, { Size = UDim2.new(1, -60, 1, -8), Position = UDim2.fromOffset(14, 4), Text = title, TextXAlignment = Enum.TextXAlignment.Left })
	button(header, { Size = UDim2.fromOffset(40, 40), Position = UDim2.new(1, -46, 0, 5), BackgroundColor3 = Color3.fromRGB(240, 70, 70), Text = "X" }, function()
		frame.Visible = false
	end)
	local list = Instance.new("ScrollingFrame")
	list.Size = UDim2.new(1, -20, 1, -66)
	list.Position = UDim2.fromOffset(10, 58)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.CanvasSize = UDim2.new()
	list.Parent = frame
	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	return frame, list
end

local function row(list, order, height)
	local r = Instance.new("Frame")
	r.Size = UDim2.new(1, -8, 0, height or 60)
	r.BackgroundColor3 = Color3.fromRGB(255, 235, 200)
	r.LayoutOrder = order
	style(r, 12, Color3.fromRGB(200, 160, 120))
	r.Parent = list
	return r
end

local function openPanel(key)
	for name, p in ui.panels do
		p.Visible = name == key and not p.Visible
	end
end

local function build()
	local gui = Instance.new("ScreenGui")
	gui.Name = "DrillverseHUD"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")

	-- Monedas y mochila (arriba en el centro).
	local top = Instance.new("Frame")
	top.Size = UDim2.fromOffset(420, 56)
	top.AnchorPoint = Vector2.new(0.5, 0)
	top.Position = UDim2.new(0.5, 0, 0, 10)
	top.BackgroundTransparency = 1
	top.Parent = gui
	local coinBox = Instance.new("Frame")
	coinBox.Size = UDim2.fromOffset(220, 56)
	coinBox.BackgroundColor3 = COLORS.gold
	style(coinBox, 28)
	coinBox.Parent = top
	ui.coins = text(coinBox, { Size = UDim2.new(1, -20, 1, -10), Position = UDim2.fromOffset(10, 5), Text = "💰 0" })
	local bagBox = Instance.new("Frame")
	bagBox.Size = UDim2.fromOffset(190, 56)
	bagBox.Position = UDim2.fromOffset(230, 0)
	bagBox.BackgroundColor3 = COLORS.blue
	style(bagBox, 28)
	bagBox.Parent = top
	ui.bagFill = Instance.new("Frame")
	ui.bagFill.Size = UDim2.fromScale(0, 1)
	ui.bagFill.BackgroundColor3 = Color3.fromRGB(40, 110, 220)
	ui.bagFill.BorderSizePixel = 0
	ui.bagFill.Parent = bagBox
	Instance.new("UICorner", ui.bagFill).CornerRadius = UDim.new(0, 28)
	ui.bag = text(bagBox, { Size = UDim2.new(1, -20, 1, -14), Position = UDim2.fromOffset(10, 7), Text = "🎒 0/25", ZIndex = 2 })

	ui.power = text(gui, { Size = UDim2.fromOffset(420, 26), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 72), Text = "" })

	-- Botones laterales.
	local side = Instance.new("Frame")
	side.Size = UDim2.fromOffset(110, 260)
	side.AnchorPoint = Vector2.new(0, 0.5)
	side.Position = UDim2.new(0, 12, 0.5, 0)
	side.BackgroundTransparency = 1
	side.Parent = gui
	local sideLayout = Instance.new("UIListLayout")
	sideLayout.Padding = UDim.new(0, 10)
	sideLayout.Parent = side
	button(side, { Size = UDim2.fromOffset(110, 70), BackgroundColor3 = COLORS.orange, Text = "⛏️\nTaladros" }, function()
		openPanel("Drills")
	end)
	button(side, { Size = UDim2.fromOffset(110, 70), BackgroundColor3 = COLORS.blue, Text = "🤖\nMineros" }, function()
		openPanel("Miners")
	end)
	ui.rebirth = button(side, { Size = UDim2.fromOffset(110, 70), BackgroundColor3 = COLORS.purple, Text = "🌀\nRenacer" }, function()
		request("Rebirth")
	end)

	ui.panels = {}
	-- Panel de taladros.
	local drills, drillList = panel(gui, "⛏️ Taladros", COLORS.orange)
	ui.panels.Drills = drills
	local current = row(drillList, 1, 70)
	ui.drillName = text(current, { Size = UDim2.new(0.55, -14, 0.5, 0), Position = UDim2.fromOffset(10, 4), Text = "", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COLORS.dark, TextStrokeTransparency = 1 })
	ui.drillStats = text(current, { Size = UDim2.new(0.55, -14, 0.4, 0), Position = UDim2.new(0, 10, 0.5, 0), Text = "", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COLORS.dark, TextStrokeTransparency = 1 })
	ui.buyDrill = button(current, { Size = UDim2.new(0.42, 0, 1, -12), Position = UDim2.new(0.57, 0, 0, 6), BackgroundColor3 = COLORS.green, Text = "" }, function()
		request("Drill")
	end)
	ui.upgrades = {}
	for kind, up in Upgrades do
		local r = row(drillList, 1 + up.order, 54)
		ui.upgrades[kind] = {
			label = text(r, { Size = UDim2.new(0.55, -14, 1, -14), Position = UDim2.fromOffset(10, 7), Text = up.name, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COLORS.dark, TextStrokeTransparency = 1 }),
			button = button(r, { Size = UDim2.new(0.42, 0, 1, -12), Position = UDim2.new(0.57, 0, 0, 6), BackgroundColor3 = COLORS.blue, Text = "" }, function()
				request("Upgrade", kind)
			end),
		}
	end

	-- Panel de mineros.
	local miners, minerList = panel(gui, "🤖 Mineros AFK", COLORS.blue)
	ui.panels.Miners = miners
	ui.minerSlots = text(row(minerList, 0, 36), { Size = UDim2.new(1, -20, 1, -8), Position = UDim2.fromOffset(10, 4), Text = "", TextColor3 = COLORS.dark, TextStrokeTransparency = 1 })
	ui.miners = {}
	for i, def in Miners.list do
		local r = row(minerList, i, 70)
		local isRobux = def.currency == "robux"
		if isRobux then
			r.BackgroundColor3 = Color3.fromRGB(255, 230, 140)
		end
		ui.miners[def.id] = {
			label = text(r, { Size = UDim2.new(0.42, -12, 0.5, 0), Position = UDim2.fromOffset(10, 4), Text = def.name, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COLORS.dark, TextStrokeTransparency = 1 }),
			stats = text(r, { Size = UDim2.new(0.42, -12, 0.38, 0), Position = UDim2.new(0, 10, 0.55, 0), Text = "", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COLORS.dark, TextStrokeTransparency = 1 }),
			buy = button(r, { Size = UDim2.new(0.27, -5, 1, -12), Position = UDim2.new(0.44, 0, 0, 6), BackgroundColor3 = isRobux and Color3.fromRGB(20, 180, 90) or COLORS.green, Text = "" }, function()
				if isRobux then
					local id = Products.DevProducts[def.id]
					if id and id ~= 0 then
						MarketplaceService:PromptProductPurchase(player, id)
					else
						toast("Configura el ID del producto en Products.lua")
					end
				else
					request("BuyMiner", def.id)
				end
			end),
			upgrade = button(r, { Size = UDim2.new(0.27, -5, 1, -12), Position = UDim2.new(0.72, 0, 0, 6), BackgroundColor3 = COLORS.purple, Text = "" }, function()
				request("UpgradeMiner", def.id)
			end),
		}
	end
	local passRow = row(minerList, 99, 60)
	text(passRow, { Size = UDim2.new(0.55, -14, 1, -16), Position = UDim2.fromOffset(10, 8), Text = "💎 Pase x2 monedas", TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = COLORS.dark, TextStrokeTransparency = 1 })
	ui.pass = button(passRow, { Size = UDim2.new(0.42, 0, 1, -12), Position = UDim2.new(0.57, 0, 0, 6), BackgroundColor3 = Color3.fromRGB(20, 180, 90), Text = "Comprar (Robux)" }, function()
		local id = Products.GamePasses.DoubleCoins
		if id ~= 0 then
			MarketplaceService:PromptGamePassPurchase(player, id)
		else
			toast("Configura el ID del pase en Products.lua")
		end
	end)

	ui.toast = text(gui, { Size = UDim2.fromOffset(700, 46), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.84), ZIndex = 5, Text = "", TextTransparency = 1, TextStrokeTransparency = 1 })
end

local function affordable(cost)
	return cost and state.coins >= cost
end

local function render()
	ui.coins.Text = "💰 " .. NumberFormat(state.coins)
	ui.bag.Text = string.format("🎒 %d / %d", state.backpackCount, state.backpackCapacity)
	TweenService:Create(ui.bagFill, TweenInfo.new(0.2), { Size = UDim2.fromScale(state.backpackCount / state.backpackCapacity, 1) }):Play()
	ui.bagFill.BackgroundColor3 = state.backpackCount >= state.backpackCapacity and Color3.fromRGB(230, 60, 60) or Color3.fromRGB(40, 110, 220)
	ui.power.Text = string.format("⛏️ Potencia %s   ·   x%.1f monedas", NumberFormat(state.power), state.multiplier)

	ui.drillName.Text = state.drillName
	ui.drillStats.Text = string.format("Potencia %s · %.1f golpes/s", NumberFormat(state.power), state.hitsPerSecond)
	if state.nextDrillName then
		ui.buyDrill.Text = string.format("%s\n💰 %s", state.nextDrillName, NumberFormat(state.nextDrillPrice))
		ui.buyDrill.BackgroundColor3 = affordable(state.nextDrillPrice) and COLORS.green or COLORS.grey
	else
		ui.buyDrill.Text = "¡El mejor!"
		ui.buyDrill.BackgroundColor3 = COLORS.grey
	end
	for kind, item in ui.upgrades do
		local cost = state.upgradeCosts[kind]
		item.label.Text = string.format("%s  Nv. %d", Upgrades[kind].name, state.upgrades[kind])
		item.button.Text = cost and ("💰 " .. NumberFormat(cost)) or "MÁX"
		item.button.BackgroundColor3 = affordable(cost) and COLORS.blue or COLORS.grey
	end

	ui.minerSlots.Text = string.format("Huecos: %d / %d  ·  minan solos el campo en el que estés", state.minerCount, state.minerSlots)
	for _, def in Miners.list do
		local info = state.miners[def.id]
		local item = ui.miners[def.id]
		item.label.Text = string.format("%s  x%d", def.name, info.count)
		item.stats.Text = string.format("Potencia %s · Nv. %d", NumberFormat(info.power), info.level)
		if def.currency == "robux" then
			item.buy.Text = "Robux"
		else
			item.buy.Text = "💰 " .. NumberFormat(def.price)
			item.buy.BackgroundColor3 = affordable(def.price) and state.minerCount < state.minerSlots and COLORS.green or COLORS.grey
		end
		item.upgrade.Text = info.upgradeCost and ("⬆️ " .. NumberFormat(info.upgradeCost)) or "MÁX"
		item.upgrade.BackgroundColor3 = info.count > 0 and affordable(info.upgradeCost) and COLORS.purple or COLORS.grey
	end
	ui.pass.Text = state.doubleCoins and "✅ Activo" or "Comprar (Robux)"

	ui.rebirth.Text = state.coresOnRebirth > 0 and string.format("🌀\n+%d Núcleos", state.coresOnRebirth) or "🌀\nRenacer"
	ui.rebirth.BackgroundColor3 = state.coresOnRebirth > 0 and COLORS.purple or COLORS.grey
end

function HudController.start(onState)
	build()
	remotes.State.OnClientEvent:Connect(function(newState)
		state = newState
		render()
		onState(newState)
	end)
	remotes.Notify.OnClientEvent:Connect(toast)
	remotes.Sold.OnClientEvent:Connect(function(amount)
		toast("💰 +" .. NumberFormat(amount))
	end)
	remotes.OpenShop.OnClientEvent:Connect(function(key)
		for name, p in ui.panels do
			p.Visible = name == key
		end
	end)
end

return HudController
