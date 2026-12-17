-- Interfaz de bloques hecha por código: monedas, mochila, botones laterales y
-- paneles de Taladros, Robots y Mina. Los iconos son píxel art propio (Shared.Icons).
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Mine = require(Shared.Config.Mine)
local Products = require(Shared.Config.Products)
local Icons = require(Shared.Icons)
local NumberFormat = require(Shared.NumberFormat)
local VERSION = require(Shared.Config.Version)
local DrillShop = require(script.Parent.DrillShop)
local RobotShop = require(script.Parent.RobotShop)
local RobuxShop = require(script.Parent.RobuxShop)
local Inventory = require(script.Parent.Inventory)
local FloatingNumbers = require(script.Parent.FloatingNumbers)
local SoundController = require(script.Parent.SoundController)
local Juice = require(script.Parent.Juice)
local Toasts = require(script.Parent.Toasts)
local Ui = require(script.Parent.Ui)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local HudController = {}
local ui = { scales = {}, panels = {}, openers = {} }
local state = nil

local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local COLORS = {
	panel = RGB(23, 35, 51), row = RGB(36, 52, 74), ink = RGB(10, 16, 26),
	orange = RGB(255, 138, 31), blue = RGB(40, 150, 235), green = RGB(60, 185, 85),
	purple = RGB(155, 85, 230), gold = RGB(235, 165, 30), grey = RGB(88, 104, 124),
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
	Ui.candy(b)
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
	b.Activated:Connect(function()
		SoundController.play("click")
		onClick()
	end)
	return { frame = b, label = label }
end

local function request(action, arg)
	task.spawn(function()
		if remotes.Request:InvokeServer(action, arg) then
			SoundController.play("buy")
		end
	end)
end

local function toast(message)
	if string.find(message, "Mochila llena", 1, true) then
		SoundController.play("bag_full")
	end
	-- Cola de avisos arriba a la derecha (Toasts): ya no se pisan ni tapan la herramienta.
	Toasts.show(message)
end

local function buyProduct(name)
	local id = Products.DevProducts[name]
	if id and id ~= 0 then
		MarketplaceService:PromptProductPurchase(player, id)
	end
end

local function showPanel(key)
	for name, p in ui.panels do
		-- Las ventanas nuevas se abren con su propia función (eligen pestaña y se repintan).
		if name == key and ui.openers[name] then
			if not p.Visible then
				ui.openers[name]()
			end
		else
			p.Visible = name == key
		end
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
	return r, line(7, 25), line(34, 19, { TextColor3 = RGB(196, 210, 226), TextStrokeTransparency = 1 })
end

-- Botón de la derecha de una fila normal.
local function rowButton(r, icon, color, onClick)
	return button(r, { Size = UDim2.new(0.38, -10, 1, -12), Position = UDim2.new(0.62, 4, 0, 6), BackgroundColor3 = color }, icon, false, onClick)
end

local function buildTop(gui)
	local top = make("Frame", gui, { Size = UDim2.fromOffset(440, 84), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8), BackgroundTransparency = 1 })
	scaled(top)
	local coinBox = make("Frame", top, { Size = UDim2.fromOffset(212, 48), BackgroundColor3 = COLORS.gold, BorderSizePixel = 0 })
	ui.coinBox = coinBox
	Ui.candy(coinBox)
	outline(coinBox)
	Icons.new(coinBox, "coin", { Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(8, 6) })
	ui.coins = text(coinBox, { Size = UDim2.new(1, -62, 1, -14), Position = UDim2.fromOffset(52, 7), Text = "0" })
	local bagBox = make("Frame", top, { Size = UDim2.fromOffset(212, 48), Position = UDim2.fromOffset(228, 0), BackgroundColor3 = RGB(30, 62, 120), BorderSizePixel = 0 })
	outline(bagBox)
	Ui.candy(bagBox)
	ui.bagFill = make("Frame", bagBox, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = COLORS.blue, BorderSizePixel = 0 })
	make("UICorner", ui.bagFill, { CornerRadius = UDim.new(0, 12) })
	make("UIGradient", ui.bagFill, { Rotation = 90, Color = ColorSequence.new(RGB(150, 235, 255), RGB(40, 150, 235)) })
	Icons.new(bagBox, "bag", { Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(8, 6), ZIndex = 2 })
	ui.bag = text(bagBox, { Size = UDim2.new(1, -62, 1, -14), Position = UDim2.fromOffset(52, 7), Text = "0 / 25", ZIndex = 2 })
	-- Fondo oscuro para que no se mezcle con los rótulos de los NPC que quedan detrás.
	-- Potencia = energía: píldora morada de caramelo (color de acento por función).
	local powerBox = make("Frame", top, { Size = UDim2.fromOffset(260, 28), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 54), BackgroundColor3 = RGB(140, 80, 230), BorderSizePixel = 0 })
	outline(powerBox, nil, 2.5)
	make("UICorner", powerBox, { CornerRadius = UDim.new(1, 0) })
	make("UIGradient", powerBox, { Rotation = 90, Color = ColorSequence.new(RGB(255, 255, 255), RGB(185, 185, 185)) })
	Icons.new(powerBox, "power", { Size = UDim2.fromOffset(26, 26), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 4, 0.5, 0), ZIndex = 2 })
	ui.power = text(powerBox, { Size = UDim2.new(1, -40, 1, -6), Position = UDim2.fromOffset(32, 3), ZIndex = 2 })
	local version = text(gui, { Size = UDim2.fromOffset(90, 18), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -8, 1, -4), TextXAlignment = Enum.TextXAlignment.Right, TextTransparency = 0.35 })
	version.Text = "Drillverse " .. VERSION
end

local function buildSide(gui)
	local buttons = {
		{ name = "Taladros", icon = "drill", color = COLORS.orange, click = function() togglePanel("Drills") end },
		{ name = "Robots", icon = "robot", color = COLORS.blue, click = function() togglePanel("Miners") end },
		{ name = "Mina", icon = "mine", color = COLORS.green, click = function() togglePanel("Mine") end },
		{ name = "Mochila", icon = "bag", color = COLORS.red, click = function()
			ui.inventoryTab = 3
			togglePanel("Inventory")
		end },
	}
	if Products.shopVisible() then -- sin nada a la venta, la tienda ni aparece
		table.insert(buttons, { name = "Tienda", icon = "gem", color = COLORS.robux, click = function() togglePanel("RobuxShop") end })
	end
	local side = make("Frame", gui, { Size = UDim2.fromOffset(92, #buttons * 86 - 10), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), BackgroundTransparency = 1 })
	scaled(side)
	-- Con una ventana centrada abierta, la columna se aparta para no tapar sus bordes.
	player:GetAttributeChangedSignal("VentanaCentro"):Connect(function()
		side.Visible = not player:GetAttribute("VentanaCentro")
	end)
	-- Pantallas bajas (móvil en horizontal): dos columnas pegadas arriba, lejos del joystick.
	local function arrange()
		local compact = workspace.CurrentCamera.ViewportSize.Y < 500
		local list = side:FindFirstChildOfClass("UIListLayout")
		local grid = side:FindFirstChildOfClass("UIGridLayout")
		if compact and not grid then
			if list then
				list:Destroy()
			end
			make("UIGridLayout", side, { CellSize = UDim2.fromOffset(92, 76), CellPadding = UDim2.fromOffset(8, 8), SortOrder = Enum.SortOrder.LayoutOrder })
			side.Size = UDim2.fromOffset(192, math.ceil(#buttons / 2) * 84 - 8)
			side.AnchorPoint = Vector2.new(0, 0)
			side.Position = UDim2.new(0, 14, 0, 8)
		elseif not compact and not list then
			if grid then
				grid:Destroy()
			end
			make("UIListLayout", side, { Padding = UDim.new(0, 10), SortOrder = Enum.SortOrder.LayoutOrder, VerticalAlignment = Enum.VerticalAlignment.Center })
			side.Size = UDim2.fromOffset(92, #buttons * 86 - 10)
			side.AnchorPoint = Vector2.new(0, 0.5)
			side.Position = UDim2.new(0, 14, 0.5, 0)
		end
	end
	arrange()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(arrange)
	for i, def in buttons do
		local b = button(side, { Name = def.name, Size = UDim2.fromOffset(92, 76), BackgroundColor3 = def.color, LayoutOrder = i }, def.icon, true, def.click)
		b.label.Text = def.name
		ui.sideButtons = ui.sideButtons or {}
		ui.sideButtons[def.name] = b.frame
	end
end

-- Tienda de taladros con dos pestañas (mejorar y comprar) y los modelos en 3D: ver DrillShop.lua.
local function buildDrillPanel(gui)
	ui.shop = DrillShop.create(gui, { request = request })
	ui.panels.Drills = ui.shop.frame
end

-- Tienda de robots (comprar y mis robots) con el estilo nuevo: ver RobotShop.lua.
local function buildMinerPanel(gui)
	ui.robotShop = RobotShop.create(gui, { request = request, buyProduct = buyProduct })
	ui.panels.Miners = ui.robotShop.frame
	ui.openers.Miners = function()
		ui.robotShop.open(1)
	end
end

-- Inventario (taladros, robots y mochila) con el estilo nuevo: ver Inventory.lua.
local function buildInventory(gui)
	ui.inventory = Inventory.create(gui, { request = request })
	ui.panels.Inventory = ui.inventory.frame
	ui.openers.Inventory = function()
		ui.inventory.open(ui.inventoryTab or 3)
	end
end

-- Tienda de Robux: ver RobuxShop.lua.
local function buildRobuxShop(gui)
	ui.robuxShop = RobuxShop.create(gui, { request = request })
	ui.panels.RobuxShop = ui.robuxShop.frame
	ui.openers.RobuxShop = function()
		ui.robuxShop.open(1)
	end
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
end

local function build()
	local gui = make("ScreenGui", nil, { Name = "DrillverseHUD", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	buildTop(gui)
	buildSide(gui)
	buildDrillPanel(gui)
	buildMinerPanel(gui)
	buildMinePanel(gui)
	buildInventory(gui)
	buildRobuxShop(gui)
	-- Ventanas grandes: mientras hay una abierta, la tarjeta de la guía se aparta (centro despejado).
	for _, panel in ui.panels do
		panel:AddTag("PanelGrande")
	end
	-- Vida en reposo: cada pocos segundos un icono de la columna izquierda da un meneo.
	task.spawn(function()
		local rng = Random.new()
		while true do
			task.wait(rng:NextNumber(3.5, 6))
			local reduced = player:GetAttribute("ReducedMotion") or game:GetService("GuiService").ReducedMotionEnabled
			local list = {}
			for _, b in ui.sideButtons or {} do
				local icon = b:FindFirstChild("Icon")
				if icon and b.Visible then
					table.insert(list, icon)
				end
			end
			if not reduced and #list > 0 then
				local icon = list[rng:NextInteger(1, #list)]
				for _, angle in { -12, 10, -6, 3, 0 } do
					TweenService:Create(icon, TweenInfo.new(0.07, Enum.EasingStyle.Sine), { Rotation = angle }):Play()
					task.wait(0.07)
				end
			end
		end
	end)
	-- Mando: la cruceta izquierda abre y cierra la tienda de taladros.
	game:GetService("ContextActionService"):BindAction("DrillverseTiendaMando", function(_, inputState)
		if inputState == Enum.UserInputState.Begin then
			togglePanel("Drills")
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.DPadLeft)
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
	-- Efectos de recompensa (Juice): protegidos para que un fallo nunca deje el HUD a medias.
	if not pcall(Juice.coins, ui.coins, ui.coinBox, state.coins) then -- sube rodando al ganar
		ui.coins.Text = NumberFormat(state.coins)
	end
	pcall(Juice.affordable, ui.sideButtons and ui.sideButtons.Taladros, state) -- late si ya te llega
	ui.bag.Text = string.format("%d / %d", state.backpackCount, state.backpackCapacity)
	FloatingNumbers.backpack(state.backpackCount)
	TweenService:Create(ui.bagFill, TweenInfo.new(0.2), { Size = UDim2.fromScale(math.min(state.backpackCount / state.backpackCapacity, 1), 1) }):Play()
	ui.bagFill.BackgroundColor3 = state.backpackCount >= state.backpackCapacity and COLORS.red or COLORS.blue
	ui.power.Text = if state.multiplier > 1.001
		then string.format("Potencia %s  ·  x%.1f monedas", NumberFormat(state.power, true), state.multiplier)
		else "Potencia " .. NumberFormat(state.power, true)

	ui.shop.render(state)
	ui.robotShop.render(state)
	ui.inventory.render(state)

	ui.robuxShop.render(state)
	if ui.sideButtons.Tienda then -- no estorba en los primeros minutos: sale con el segundo taladro
		ui.sideButtons.Tienda.Visible = state.drill >= 2
	end

	ui.mine.Level.name.Text = "Nivel de mina " .. state.mine.Level + 1
	ui.mine.Level.detail.Text = string.format("%d rocas de %s", state.mineRocks, state.mineOres)
	ui.mine.Slots.detail.Text = string.format("%d robots a la vez", state.minerSlots)
	ui.mine.Respawn.detail.Text = string.format("Vuelven en %.1f s", state.mineRespawn)
	ui.mine.Escort.detail.Text = string.format("%d robots te siguen a la vez", state.maxEscorts)
	for kind, item in ui.mine do
		setPrice(item.button, state.mineCosts[kind], COLORS.green)
	end

end

-- Estado de misiones y robots (remote QuestState): lo reenvía SquadController.
function HudController.renderQuest(questState)
	if ui.robotShop then
		ui.robotShop.renderQuest(questState)
		ui.inventory.renderQuest(questState)
	end
end

-- Abre el inventario en una pestaña: 1 taladros, 2 robots, 3 mochila.
function HudController.openInventory(tab)
	ui.inventoryTab = tab
	showPanel("Inventory")
	ui.inventory.open(tab)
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
		SoundController.play("sell")
		toast("+" .. NumberFormat(amount) .. " monedas")
		pcall(Juice.sold, ui.coinBox, amount)
	end)
	remotes.OpenShop.OnClientEvent:Connect(showPanel)
end

return HudController
