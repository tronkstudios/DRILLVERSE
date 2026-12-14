-- Interfaz de bloques hecha por código: monedas, mochila, botones laterales y
-- paneles de Taladros, Robots y Mina. Los iconos son píxel art propio (Shared.Icons).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Upgrades = require(Shared.Config.Upgrades)
local Miners = require(Shared.Config.Miners)
local Mine = require(Shared.Config.Mine)
local Products = require(Shared.Config.Products)
local Icons = require(Shared.Icons)
local NumberFormat = require(Shared.NumberFormat)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local HudController = {}
local ui = { scales = {}, panels = {} }
local state = nil

local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local COLORS = {
	panel = RGB(54, 48, 72), row = RGB(78, 70, 102), ink = RGB(30, 24, 40),
	orange = RGB(240, 130, 35), blue = RGB(60, 140, 240), green = RGB(60, 185, 85),
	purple = RGB(155, 85, 230), gold = RGB(235, 165, 30), grey = RGB(112, 106, 130),
	robux = RGB(20, 160, 110), red = RGB(225, 65, 70), golden = RGB(128, 96, 36),
}

local function make(class, parent, props)
	local obj = Instance.new(class)
	for k, v in props or {} do
		obj[k] = v
	end
	obj.Parent = parent
	return obj
end

-- Borde recto y grueso, a juego con los cubos del mundo.
local function outline(obj, color, thickness)
	make("UIStroke", obj, {
		Thickness = thickness or 3, Color = color or COLORS.ink, LineJoinMode = Enum.LineJoinMode.Miter, ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

local function text(parent, props)
	local l = make("TextLabel", nil, {
		BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextColor3 = WHITE, TextStrokeTransparency = 0.4, TextScaled = true, Text = "",
	})
	for k, v in props do
		l[k] = v
	end
	l.Parent = parent
	return l
end

-- Botón de bloque con icono opcional a la izquierda (o arriba si vertical).
local function button(parent, props, icon, vertical, onClick)
	local b = make("TextButton", nil, { Text = "", AutoButtonColor = true, BorderSizePixel = 0 })
	for k, v in props do
		b[k] = v
	end
	outline(b)
	make("Frame", b, { Size = UDim2.new(1, 0, 0, 5), Position = UDim2.new(0, 0, 1, -5), BackgroundColor3 = Color3.new(), BackgroundTransparency = 0.72, BorderSizePixel = 0 })
	local label
	if vertical then
		Icons.new(b, icon, { Size = UDim2.new(1, 0, 0.56, 0), Position = UDim2.new(0.5, 0, 0.06, 0), AnchorPoint = Vector2.new(0.5, 0) })
		label = text(b, { Size = UDim2.new(1, -8, 0.28, 0), Position = UDim2.new(0, 4, 0.64, 0) })
	elseif icon then
		Icons.new(b, icon, { Size = UDim2.new(0, 24, 0, 24), Position = UDim2.new(0, 8, 0.5, -2), AnchorPoint = Vector2.new(0, 0.5) })
		label = text(b, { Size = UDim2.new(1, -44, 1, -16), Position = UDim2.fromOffset(37, 6) })
	else
		label = text(b, { Size = UDim2.new(1, -12, 1, -16), Position = UDim2.fromOffset(6, 6) })
	end
	make("UITextSizeConstraint", label, { MaxTextSize = 22 })
	b.Parent = parent
	b.Activated:Connect(onClick)
	return { frame = b, label = label }
end

local function request(action, arg)
	task.spawn(function()
		remotes.Request:InvokeServer(action, arg)
	end)
end

local function toast(message)
	local t = ui.toast
	t.Label.Text = message
	t.Visible = true
	t.Position = UDim2.new(0.5, 0, 0.82, 12)
	TweenService:Create(t, TweenInfo.new(0.2, Enum.EasingStyle.Back), { Position = UDim2.fromScale(0.5, 0.82) }):Play()
	local token = {}
	ui.toastToken = token
	task.delay(2.6, function()
		if ui.toastToken == token then
			t.Visible = false
		end
	end)
end

local function buyProduct(name)
	local id = Products.DevProducts[name]
	if id and id ~= 0 then
		MarketplaceService:PromptProductPurchase(player, id)
	else
		toast("Configura el ID del producto en Products.lua")
	end
end

local function showPanel(key)
	for name, p in ui.panels do
		p.Visible = name == key
	end
end

local function togglePanel(key)
	showPanel(not ui.panels[key].Visible and key or nil)
end

-- Todo se encoge a la vez en pantallas pequeñas.
local function scaled(frame)
	table.insert(ui.scales, make("UIScale", frame))
end

local function updateScale()
	local view = workspace.CurrentCamera.ViewportSize
	local scale = math.clamp(math.min(view.X / 1000, view.Y / 600), 0.5, 1.25)
	for _, s in ui.scales do
		s.Scale = scale
	end
end

local function panel(gui, key, title, icon, color)
	local frame = make("Frame", gui, {
		Name = key, Size = UDim2.fromOffset(520, 420), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.54),
		BackgroundColor3 = COLORS.panel, BorderSizePixel = 0, Visible = false, Active = true,
	})
	outline(frame, COLORS.ink, 4)
	scaled(frame)
	local header = make("Frame", frame, { Size = UDim2.new(1, 0, 0, 50), BackgroundColor3 = color, BorderSizePixel = 0 })
	Icons.new(header, icon, { Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(10, 7) })
	text(header, { Size = UDim2.new(1, -120, 1, -14), Position = UDim2.fromOffset(56, 7), Text = title, TextXAlignment = Enum.TextXAlignment.Left })
	local close = button(header, { Size = UDim2.fromOffset(38, 38), Position = UDim2.new(1, -44, 0, 6), BackgroundColor3 = COLORS.red }, nil, false, function()
		frame.Visible = false
	end)
	close.label.Text = "X"
	local list = make("ScrollingFrame", frame, {
		Size = UDim2.new(1, -20, 1, -66), Position = UDim2.fromOffset(10, 58), BackgroundTransparency = 1, BorderSizePixel = 0,
		ScrollBarThickness = 8, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ScrollingDirection = Enum.ScrollingDirection.Y,
	})
	make("UIListLayout", list, { Padding = UDim.new(0, 9), SortOrder = Enum.SortOrder.LayoutOrder })
	make("UIPadding", list, { PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 3), PaddingBottom = UDim.new(0, 4) })
	ui.panels[key] = frame
	return list
end

-- Fila con icono, título y detalle; a la derecha queda sitio para botones.
local function row(list, order, icon, width, color)
	local r = make("Frame", list, { Size = UDim2.new(1, -16, 0, 62), BackgroundColor3 = color or COLORS.row, BorderSizePixel = 0, LayoutOrder = order })
	outline(r, COLORS.ink, 2)
	Icons.new(r, icon, { Size = UDim2.fromOffset(36, 36), Position = UDim2.new(0, 10, 0.5, 0), AnchorPoint = Vector2.new(0, 0.5) })
	local function line(y, h, props)
		local l = text(r, { Size = UDim2.new(width, -60, 0, h), Position = UDim2.fromOffset(56, y), TextXAlignment = Enum.TextXAlignment.Left })
		for k, v in props or {} do
			l[k] = v
		end
		return l
	end
	return r, line(7, 25), line(34, 19, { TextColor3 = RGB(206, 200, 226), TextStrokeTransparency = 1 })
end

-- Botón de la derecha de una fila normal.
local function rowButton(r, icon, color, onClick)
	return button(r, { Size = UDim2.new(0.38, -10, 1, -12), Position = UDim2.new(0.62, 4, 0, 6), BackgroundColor3 = color }, icon, false, onClick)
end

local function buildTop(gui)
	local top = make("Frame", gui, { Size = UDim2.fromOffset(440, 84), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), BackgroundTransparency = 1 })
	scaled(top)
	local coinBox = make("Frame", top, { Size = UDim2.fromOffset(212, 48), BackgroundColor3 = COLORS.gold, BorderSizePixel = 0 })
	outline(coinBox)
	Icons.new(coinBox, "coin", { Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(8, 6) })
	ui.coins = text(coinBox, { Size = UDim2.new(1, -62, 1, -14), Position = UDim2.fromOffset(52, 7), Text = "0" })
	local bagBox = make("Frame", top, { Size = UDim2.fromOffset(212, 48), Position = UDim2.fromOffset(228, 0), BackgroundColor3 = COLORS.row, BorderSizePixel = 0 })
	outline(bagBox)
	ui.bagFill = make("Frame", bagBox, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = COLORS.blue, BorderSizePixel = 0 })
	Icons.new(bagBox, "bag", { Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(8, 6), ZIndex = 2 })
	ui.bag = text(bagBox, { Size = UDim2.new(1, -62, 1, -14), Position = UDim2.fromOffset(52, 7), Text = "0 / 25", ZIndex = 2 })
	ui.power = text(top, { Size = UDim2.new(1, 0, 0, 24), Position = UDim2.fromOffset(0, 56) })
end

local function buildSide(gui)
	local buttons = {
		{ name = "Taladros", icon = "drill", color = COLORS.orange, click = function() togglePanel("Drills") end },
		{ name = "Robots", icon = "robot", color = COLORS.blue, click = function() togglePanel("Miners") end },
		{ name = "Mina", icon = "mine", color = COLORS.green, click = function() togglePanel("Mine") end },
	}
	local side = make("Frame", gui, { Size = UDim2.fromOffset(92, #buttons * 86 - 10), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), BackgroundTransparency = 1 })
	scaled(side)
	make("UIListLayout", side, { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder })
	for i, def in buttons do
		local b = button(side, { Name = def.name, Size = UDim2.fromOffset(92, 76), BackgroundColor3 = def.color, LayoutOrder = i }, def.icon, true, def.click)
		b.label.Text = def.name
	end
end

local function buildDrillPanel(gui)
	local list = panel(gui, "Drills", "Taladros", "drill", COLORS.orange)
	local current
	current, ui.drillName, ui.drillStats = row(list, 1, "drill", 0.5)
	ui.buyDrill = button(current, { Size = UDim2.new(0.5, -10, 1, -12), Position = UDim2.new(0.5, 4, 0, 6), BackgroundColor3 = COLORS.green }, "coin", false, function()
		request("Drill")
	end)
	ui.upgrades = {}
	local icons = { Power = "up", Speed = "clock", Backpack = "bag", Luck = "gem" }
	for kind, up in Upgrades do
		local r, name, detail = row(list, 1 + up.order, icons[kind], 0.62)
		name.Text = up.name
		ui.upgrades[kind] = {
			detail = detail,
			button = rowButton(r, "coin", COLORS.blue, function()
				request("Upgrade", kind)
			end),
		}
	end
end

local function buildMinerPanel(gui)
	local list = panel(gui, "Miners", "Robots mineros", "robot", COLORS.blue)
	ui.minerSlots = text(list, { Size = UDim2.new(1, -16, 0, 24), LayoutOrder = 0 })
	ui.miners = {}
	for i, def in Miners.list do
		local isRobux = def.currency == "robux"
		local r, name, detail = row(list, i, "robot", 0.46, isRobux and COLORS.golden or nil)
		ui.miners[def.id] = {
			name = name,
			detail = detail,
			buy = button(r, { Size = UDim2.new(0.27, -6, 1, -12), Position = UDim2.new(0.46, 0, 0, 6), BackgroundColor3 = isRobux and COLORS.robux or COLORS.green }, isRobux and "gem" or "coin", false, function()
				if isRobux then
					buyProduct(def.id)
				else
					request("BuyMiner", def.id)
				end
			end),
			upgrade = button(r, { Size = UDim2.new(0.27, -6, 1, -12), Position = UDim2.new(0.73, 0, 0, 6), BackgroundColor3 = COLORS.purple }, "up", false, function()
				request("UpgradeMiner", def.id)
			end),
		}
	end
	local r, name, detail = row(list, 99, "gem", 0.62, COLORS.golden)
	name.Text = "Pase x2 monedas"
	detail.Text = "Para siempre"
	ui.pass = rowButton(r, nil, COLORS.robux, function()
		local id = Products.GamePasses.DoubleCoins
		if id ~= 0 then
			MarketplaceService:PromptGamePassPurchase(player, id)
		else
			toast("Configura el ID del pase en Products.lua")
		end
	end)
end

local function mineMaxed(product)
	if product == "MineLevel" then
		return state.mine.Level >= Mine.upgrades.Level.maxLevel
	end
	return state.mine.ExtraSlots >= Mine.MAX_EXTRA_SLOTS
end

local function buildMinePanel(gui)
	local list = panel(gui, "Mine", "Mejorar mina", "mine", COLORS.purple)
	ui.mine = {}
	local icons = { Level = "mine", Slots = "robot", Respawn = "clock", Escort = "robot" }
	for kind, up in Mine.upgrades do
		local r, name, detail = row(list, up.order, icons[kind], 0.62)
		name.Text = up.name
		ui.mine[kind] = {
			name = name,
			detail = detail,
			button = rowButton(r, "coin", COLORS.green, function()
				request("UpgradeMine", kind)
			end),
		}
	end
	ui.mineProducts = {}
	for i, def in { { "MineLevel", "+1 nivel de mina", "Al momento", "mine" }, { "MineSlot", "+1 hueco extra", "Para un robot más", "robot" } } do
		local r, name, detail = row(list, 10 + i, def[4], 0.62, COLORS.golden)
		name.Text, detail.Text = def[2], def[3]
		ui.mineProducts[def[1]] = rowButton(r, "gem", COLORS.robux, function()
			if mineMaxed(def[1]) then
				toast("Ya está al máximo")
			else
				buyProduct(def[1])
			end
		end)
	end
end

local function build()
	local gui = make("ScreenGui", nil, { Name = "DrillverseHUD", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	buildTop(gui)
	buildSide(gui)
	buildDrillPanel(gui)
	buildMinerPanel(gui)
	buildMinePanel(gui)
	ui.toast = make("Frame", gui, { Size = UDim2.fromOffset(560, 46), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.82), BackgroundColor3 = COLORS.ink, BackgroundTransparency = 0.15, BorderSizePixel = 0, Visible = false, ZIndex = 5 })
	scaled(ui.toast)
	text(ui.toast, { Name = "Label", Size = UDim2.new(1, -24, 1, -14), Position = UDim2.fromOffset(12, 7), ZIndex = 5 })
	gui.Parent = player:WaitForChild("PlayerGui")
	updateScale()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
end

local function affordable(cost)
	return cost and state.coins >= cost
end

local function setPrice(item, cost, color, enabled)
	item.label.Text = cost and NumberFormat(cost) or "MÁX"
	item.frame.BackgroundColor3 = affordable(cost) and enabled ~= false and color or COLORS.grey
end

local function render()
	ui.coins.Text = NumberFormat(state.coins)
	ui.bag.Text = string.format("%d / %d", state.backpackCount, state.backpackCapacity)
	TweenService:Create(ui.bagFill, TweenInfo.new(0.2), { Size = UDim2.fromScale(math.min(state.backpackCount / state.backpackCapacity, 1), 1) }):Play()
	ui.bagFill.BackgroundColor3 = state.backpackCount >= state.backpackCapacity and COLORS.red or COLORS.blue
	ui.power.Text = string.format("Potencia %s   |   x%.1f monedas", NumberFormat(state.power), state.multiplier)

	ui.drillName.Text = state.drillName
	ui.drillStats.Text = string.format("%s de potencia, %.1f golpes/s", NumberFormat(state.power), state.hitsPerSecond)
	if state.nextDrillName then
		ui.buyDrill.label.Text = string.format("%s\n%s", state.nextDrillName, NumberFormat(state.nextDrillPrice))
		ui.buyDrill.frame.BackgroundColor3 = affordable(state.nextDrillPrice) and COLORS.green or COLORS.grey
	else
		ui.buyDrill.label.Text = "¡El mejor!"
		ui.buyDrill.frame.BackgroundColor3 = COLORS.grey
	end
	for kind, item in ui.upgrades do
		item.detail.Text = string.format("Nivel %d de %d", state.upgrades[kind], Upgrades[kind].maxLevel)
		setPrice(item.button, state.upgradeCosts[kind], COLORS.blue)
	end

	local free = state.minerCount < state.minerSlots
	ui.minerSlots.Text = string.format("Huecos %d / %d. Trabajan solos en tu mina.", state.minerCount, state.minerSlots)
	for _, def in Miners.list do
		local info, item = state.miners[def.id], ui.miners[def.id]
		item.name.Text = string.format("%s x%d", def.name, info.count)
		item.detail.Text = string.format("Potencia %s, nivel %d", NumberFormat(info.power), info.level)
		if def.currency == "robux" then
			item.buy.label.Text = "Robux"
		else
			setPrice(item.buy, def.price, COLORS.green, free)
		end
		setPrice(item.upgrade, info.upgradeCost, COLORS.purple, info.count > 0)
	end
	ui.pass.label.Text = state.doubleCoins and "Activo" or "Robux"

	ui.mine.Level.name.Text = "Nivel de mina " .. state.mine.Level + 1
	ui.mine.Level.detail.Text = string.format("%d rocas de %s", state.mineRocks, state.mineOres)
	ui.mine.Slots.detail.Text = string.format("%d robots a la vez", state.minerSlots)
	ui.mine.Respawn.detail.Text = string.format("Vuelven en %.1f s", state.mineRespawn)
	ui.mine.Escort.detail.Text = string.format("%d robots te siguen a la vez", state.maxEscorts)
	for kind, item in ui.mine do
		setPrice(item.button, state.mineCosts[kind], COLORS.green)
	end
	for product, item in ui.mineProducts do
		item.label.Text = mineMaxed(product) and "MÁX" or "Robux"
	end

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
		toast("+" .. NumberFormat(amount) .. " monedas")
	end)
	remotes.OpenShop.OnClientEvent:Connect(showPanel)
end

return HudController
