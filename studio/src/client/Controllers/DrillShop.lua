-- Tienda de taladros con dos pestañas:
--   · "Mejorar taladro": tu taladro actual en 3D, sus estadísticas y sus 4 mejoras.
--   · "Comprar taladros": escaparate con el modelo 3D de cada taladro girando.
-- Uso (desde el HUD):
--   local shop = DrillShop.create(screenGui, { request = request })   -- request(action, arg) del HUD
--   shop.render(state)          -- con cada estado que llega del servidor
--   shop.frame.Visible = true   -- abrir (se anima sola); shop.open("Buy") abre una pestaña concreta
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Drills = require(Shared.Config.Drills)
local Upgrades = require(Shared.Config.Upgrades)
local Formulas = require(Shared.Formulas)
local function bonus(value)
	return "+" .. (string.gsub(string.format("%g", value), "%.", ","))
end
local Icons = require(Shared.Icons)
local Models = require(Shared.Models)
local NumberFormat = require(Shared.NumberFormat)
local SoundController = require(script.Parent.SoundController)
local Ui = require(script.Parent.Ui)

local DrillShop = {}

-- Misma paleta que el resto de la interfaz (HudController / Ui).
local C = {
	back = Color3.fromRGB(22, 36, 61),
	card = Color3.fromRGB(36, 54, 86),
	cardLight = Color3.fromRGB(52, 78, 108),
	well = Color3.fromRGB(16, 26, 40),
	stroke = Color3.fromRGB(10, 16, 28),
	orange = Color3.fromRGB(255, 138, 31),
	green = Color3.fromRGB(60, 185, 85),
	blue = Color3.fromRGB(50, 140, 255),
	red = Color3.fromRGB(239, 71, 88),
	grey = Color3.fromRGB(88, 104, 124),
	gold = Color3.fromRGB(235, 165, 30),
	text = Color3.fromRGB(255, 255, 255),
	dim = Color3.fromRGB(196, 210, 226),
}

-- Qué se enseña de cada mejora (icono y texto del efecto por nivel).
local UPGRADE_INFO = {
	Power = { icon = "up", effect = bonus(Upgrades.Power.perLevel * 100) .. " % de potencia", color = Color3.fromRGB(255, 190, 50) },
	Speed = { icon = "speed", effect = bonus(Upgrades.Speed.perLevel) .. " golpes/s", color = Color3.fromRGB(80, 200, 255) },
	Backpack = { icon = "bag", effect = bonus(Upgrades.Backpack.perLevel) .. " huecos", color = Color3.fromRGB(90, 150, 255) },
	Luck = { icon = "luck", effect = bonus(Upgrades.Luck.perLevel * 100) .. " pp de suerte", color = Color3.fromRGB(90, 215, 95) },
}

local function new(className: string, props: { [string]: any }, parent: Instance?): any
	local obj = Instance.new(className)
	for key, value in props do
		(obj :: any)[key] = value
	end
	obj.Parent = parent
	return obj
end

-- Estilo "Ink and Candy" de la bóveda: esquinas redondas y bordes de tinta.
local function corner(obj: Instance, radius: number)
	new("UICorner", { CornerRadius = UDim.new(0, radius) }, obj)
end

local function stroke(obj: Instance, thickness: number, color: Color3?)
	return new("UIStroke", { Thickness = thickness, Color = color or C.stroke, ApplyStrokeMode = Enum.ApplyStrokeMode.Border, LineJoinMode = Enum.LineJoinMode.Round }, obj)
end

-- "No te llega": el botón tiembla un momento (sin movimiento si está reducido).
local function nope(button: GuiObject)
	SoundController.play("click", nil, 0.55)
	if Ui.reducedMotion() then
		return
	end
	task.spawn(function()
		for _, angle in { -7, 7, -5, 5, -2, 0 } do
			button.Rotation = angle
			task.wait(0.035)
		end
	end)
end

local function label(parent: Instance, props: { [string]: any }): TextLabel
	local l = new("TextLabel", {
		BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne,
		TextColor3 = C.text,
		TextScaled = true,
		TextXAlignment = Enum.TextXAlignment.Left,
	}, nil)
	new("UITextSizeConstraint", { MaxTextSize = props.MaxTextSize or 22 }, l)
	for key, value in props do
		if key ~= "MaxTextSize" and key ~= "Outline" then
			(l :: any)[key] = value
		end
	end
	if props.Outline ~= false then
		new("UIStroke", { Thickness = 2, Color = C.stroke }, l)
	end
	l.Parent = parent
	return l
end

-- Botón "jugoso": degradado, borde, se agranda al pasar el ratón y rebota al pulsar.
-- Devuelve el botón, su etiqueta y su icono (si se pidió).
local function juicyButton(parent: Instance, props: { [string]: any }, iconName: string?, onClick: () -> ())
	local b = new("TextButton", { Text = "", AutoButtonColor = false, BackgroundColor3 = C.green }, nil)
	for key, value in props do
		(b :: any)[key] = value
	end
	b.BorderSizePixel = 0
	stroke(b, 3)
	Ui.candy(b, 12, true)
	local scale = new("UIScale", {}, b)
	local icon = nil
	if iconName then
		icon = Icons.new(b, iconName, { Size = UDim2.fromOffset(22, 22), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0) })
	end
	local text = label(b, {
		Size = UDim2.new(1, if iconName then -40 else -12, 1, -8),
		Position = UDim2.fromOffset(if iconName then 34 else 6, 4),
		TextXAlignment = Enum.TextXAlignment.Center,
		MaxTextSize = 20,
	})
	local function to(value: number, time: number, style: Enum.EasingStyle)
		TweenService:Create(scale, TweenInfo.new(time, style, Enum.EasingDirection.Out), { Scale = value }):Play()
	end
	b.MouseEnter:Connect(function()
		to(1.05, 0.12, Enum.EasingStyle.Quad)
	end)
	b.MouseLeave:Connect(function()
		to(1, 0.12, Enum.EasingStyle.Quad)
	end)
	b.Activated:Connect(function()
		scale.Scale = 0.9
		to(1, 0.25, Enum.EasingStyle.Back)
		SoundController.play("click")
		onClick()
	end)
	b.Parent = parent
	return b, text, icon
end

-- Escaparate: ViewportFrame con el modelo 3D del taladro. Devuelve el marco y una función de giro.
local function showcase(parent: Instance, drill, props: { [string]: any })
	local viewport = new("ViewportFrame", {
		BackgroundColor3 = Color3.fromRGB(38, 32, 52),
		BorderSizePixel = 0,
		Ambient = Color3.fromRGB(170, 170, 190),
		LightColor = Color3.fromRGB(255, 250, 240),
		LightDirection = Vector3.new(-1, -1.5, -1),
	}, nil)
	for key, value in props do
		(viewport :: any)[key] = value
	end
	corner(viewport, 10)

	local model = Instance.new("Model")
	local tool = Models.drillTool(drill)
	for _, child in tool:GetChildren() do
		if child:IsA("BasePart") then
			child.Anchored = true
			child.Parent = model
		end
	end
	tool:Destroy()
	model.Parent = viewport
	local cf, size = model:GetBoundingBox()
	local camera = new("Camera", { FieldOfView = 30 }, viewport)
	viewport.CurrentCamera = camera
	local distance = size.Magnitude * 1.25 + 1.5
	viewport.Parent = parent

	local function spin(angle: number)
		local center = cf.Position
		local eye = center + (CFrame.Angles(0, angle, 0) * CFrame.Angles(math.rad(-18), 0, 0)).LookVector * -distance
		camera.CFrame = CFrame.lookAt(eye, center)
	end
	spin(0.6)
	return viewport, spin
end

local function statLine(parent: Instance, iconName: string, y: number): TextLabel
	local row = new("Frame", { Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, y), BackgroundColor3 = C.well, BorderSizePixel = 0 }, parent)
	corner(row, 8)
	Icons.new(row, iconName, { Size = UDim2.fromOffset(22, 22), Position = UDim2.fromOffset(6, 4) })
	return label(row, { Size = UDim2.new(1, -40, 1, -8), Position = UDim2.fromOffset(34, 4), MaxTextSize = 17, Outline = false })
end

function DrillShop.create(gui: ScreenGui, callbacks: { request: (action: string, arg: any?) -> () })
	local shop = {}
	local spinners: { (number) -> () } = {}
	local state = nil
	local shownDrill = 0

	---------------------------------------------------------------- marco
	local frame = new("Frame", {
		Name = "DrillShop",
		Size = UDim2.fromOffset(680, 470),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		BackgroundColor3 = C.back,
		BorderSizePixel = 0,
		Visible = false,
		Active = true,
	}, gui)
	corner(frame, 20)
	stroke(frame, 4)
	local fit = new("UIScale", {}, frame)
	shop.frame = frame

	-- Cabecera incrustada del color del menú (bóveda: "inset header slab").
	local header = new("Frame", { Size = UDim2.new(1, -16, 0, 54), Position = UDim2.fromOffset(8, 7), BackgroundColor3 = C.orange, BorderSizePixel = 0 }, frame)
	stroke(header, 3)
	Ui.candy(header, 14)
	Icons.new(header, "drill", { Size = UDim2.fromOffset(42, 42), Position = UDim2.fromOffset(14, 8) })
	label(header, { Size = UDim2.new(1, -300, 1, -16), Position = UDim2.fromOffset(66, 8), Text = "TIENDA DE TALADROS", MaxTextSize = 30 })

	local wallet = new("Frame", { Size = UDim2.fromOffset(150, 38), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -64, 0.5, 0), BackgroundColor3 = C.well, BorderSizePixel = 0 }, header)
	corner(wallet, 19)
	stroke(wallet, 2.5)
	Icons.new(wallet, "coin", { Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(6, 5) })
	local walletText = label(wallet, { Size = UDim2.new(1, -46, 1, -10), Position = UDim2.fromOffset(40, 5), Text = "0", TextColor3 = C.gold, MaxTextSize = 22 })

	local _, closeText = juicyButton(header, { Size = UDim2.fromOffset(42, 42), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), BackgroundColor3 = C.red }, nil, function()
		frame.Visible = false
	end)
	closeText.Text = "X"

	---------------------------------------------------------------- pestañas
	local pages: { [string]: Frame } = {}
	local tabs: { [string]: TextButton } = {}
	local function selectTab(key: string)
		for name, page in pages do
			page.Visible = name == key
			tabs[name].BackgroundColor3 = if name == key then C.blue else C.card
			tabs[name].Position = UDim2.new(tabs[name].Position.X.Scale, tabs[name].Position.X.Offset, 0, if name == key then 66 else 70)
		end
	end
	local function addTab(key: string, text: string, iconName: string, x: number)
		local b, l = juicyButton(frame, { Size = UDim2.new(0.5, -22, 0, 44), Position = UDim2.new(x, if x == 0 then 16 else 6, 0, 70), BackgroundColor3 = C.card }, iconName, function()
			selectTab(key)
		end)
		l.Text = text
		tabs[key] = b
		pages[key] = new("Frame", { Size = UDim2.new(1, -32, 1, -138), Position = UDim2.fromOffset(16, 124), BackgroundTransparency = 1, Visible = false }, frame)
	end
	addTab("Upgrade", "MEJORAR TALADRO", "up", 0)
	addTab("Buy", "COMPRAR TALADROS", "drill", 0.5)

	---------------------------------------------------------------- página: mejorar
	local upgradePage = pages.Upgrade
	local current = new("Frame", { Size = UDim2.new(0, 220, 1, 0), BackgroundColor3 = C.card, BorderSizePixel = 0 }, upgradePage)
	corner(current, 14)
	stroke(current, 2.5)
	label(current, { Size = UDim2.new(1, -20, 0, 18), Position = UDim2.fromOffset(10, 8), Text = "TU TALADRO", TextColor3 = C.dim, MaxTextSize = 14, Outline = false, TextXAlignment = Enum.TextXAlignment.Center })
	local currentHolder = new("Frame", { Size = UDim2.new(1, -20, 0, 150), Position = UDim2.fromOffset(10, 30), BackgroundTransparency = 1 }, current)
	local currentName = label(current, { Size = UDim2.new(1, -20, 0, 28), Position = UDim2.fromOffset(10, 184), TextXAlignment = Enum.TextXAlignment.Center, MaxTextSize = 22 })
	local powerStat = statLine(current, "up", 218)
	local speedStat = statLine(current, "clock", 252)
	local currentSpin: ((number) -> ())? = nil

	local upgradeRows = {}
	local kinds = {}
	for kind in Upgrades do
		table.insert(kinds, kind)
	end
	table.sort(kinds, function(a, b)
		return Upgrades[a].order < Upgrades[b].order
	end)
	local rowHeight = 70
	for i, kind in kinds do
		local info = UPGRADE_INFO[kind] or { icon = "up", effect = "", color = C.blue }
		local row = new("Frame", { Size = UDim2.new(1, -232, 0, rowHeight), Position = UDim2.fromOffset(232, (i - 1) * (rowHeight + 8)), BackgroundColor3 = C.card, BorderSizePixel = 0 }, upgradePage)
		corner(row, 14)
		stroke(row, 2.5)
		local tile = new("Frame", { Size = UDim2.fromOffset(52, 52), Position = UDim2.fromOffset(9, 9), BackgroundColor3 = info.color, BorderSizePixel = 0 }, row)
		corner(tile, 12)
		stroke(tile, 2)
		Icons.new(tile, info.icon, { Size = UDim2.fromOffset(38, 38), Position = UDim2.fromOffset(7, 7) })
		local title = label(row, { Size = UDim2.new(1, -220, 0, 22), Position = UDim2.fromOffset(70, 6), MaxTextSize = 19 })
		label(row, { Size = UDim2.new(1, -220, 0, 16), Position = UDim2.fromOffset(70, 28), Text = info.effect, TextColor3 = C.dim, MaxTextSize = 13, Outline = false })
		local bar = new("Frame", { Size = UDim2.new(1, -220, 0, 10), Position = UDim2.fromOffset(70, 50), BackgroundColor3 = C.well, BorderSizePixel = 0 }, row)
		corner(bar, 5)
		local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = info.color, BorderSizePixel = 0 }, bar)
		corner(fill, 5)
		local buy, buyText, buyIcon
		buy, buyText, buyIcon = juicyButton(row, { Size = UDim2.fromOffset(132, 48), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0) }, "coin", function()
			local cost = state and state.upgradeCosts[kind]
			if cost and state.coins < cost then
				nope(buy)
				return
			end
			callbacks.request("Upgrade", kind)
		end)
		upgradeRows[kind] = { title = title, fill = fill, buy = buy, buyText = buyText, buyIcon = buyIcon }
	end
	label(upgradePage, { Size = UDim2.new(1, -232, 0, 16), AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 232, 1, 0), Text = "Con taladro nuevo se reinician Potencia y Velocidad. Mochila y Suerte se conservan.", TextColor3 = C.dim, MaxTextSize = 13, Outline = false, TextXAlignment = Enum.TextXAlignment.Center })

	---------------------------------------------------------------- página: comprar
	local list = new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, pages.Buy)
	new("UIGridLayout", { CellSize = UDim2.fromOffset(204, 232), CellPadding = UDim2.fromOffset(10, 10), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	new("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 3), PaddingBottom = UDim.new(0, 6) }, list)

	local cards = {}
	for _, drill in Drills do
		local card = new("Frame", { BackgroundColor3 = C.card, BorderSizePixel = 0, LayoutOrder = drill.id }, list)
		corner(card, 14)
		local cardStroke = stroke(card, 2.5)
		local _, spin = showcase(card, drill, { Size = UDim2.new(1, -16, 0, 112), Position = UDim2.fromOffset(8, 8) })
		table.insert(spinners, spin)
		label(card, { Size = UDim2.new(1, -16, 0, 24), Position = UDim2.fromOffset(8, 124), Text = drill.name, TextXAlignment = Enum.TextXAlignment.Center, MaxTextSize = 19 })
		local stat = new("Frame", { Size = UDim2.new(1, -16, 0, 24), Position = UDim2.fromOffset(8, 150), BackgroundColor3 = C.well, BorderSizePixel = 0 }, card)
		corner(stat, 8)
		Icons.new(stat, "up", { Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(6, 3) })
		label(stat, { Size = UDim2.new(1, -34, 1, -6), Position = UDim2.fromOffset(28, 3), Text = "Potencia " .. NumberFormat(drill.power, true), MaxTextSize = 15, Outline = false })
		local badge = new("Frame", { Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(12, 12), BackgroundColor3 = C.cardLight, BorderSizePixel = 0, ZIndex = 3, Visible = false }, card)
		stroke(badge, 2)
		Icons.new(badge, "lock", { Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(3, 3), ZIndex = 4 })
		local buy, buyText, buyIcon
		buy, buyText, buyIcon = juicyButton(card, { Size = UDim2.new(1, -16, 0, 44), Position = UDim2.new(0, 8, 1, -52) }, "coin", function()
			if state and drill.id == state.drill + 1 then
				if state.coins < drill.price then
					nope(buy)
					return
				end
				callbacks.request("Drill")
			end
		end)
		cards[drill.id] = { card = card, stroke = cardStroke, badge = badge, buy = buy, buyText = buyText, buyIcon = buyIcon }
	end

	---------------------------------------------------------------- lógica
	local function setButton(parts, text: string, color: Color3, iconName: string?)
		parts.buyText.Text = text
		parts.buy.BackgroundColor3 = color
		parts.buyIcon.Visible = iconName ~= nil
		parts.buyText.Position = UDim2.fromOffset(if iconName then 34 else 6, 4)
		parts.buyText.Size = UDim2.new(1, if iconName then -40 else -12, 1, -8)
	end

	function shop.render(newState)
		state = newState
		-- Cerrada no se repinta: el estado llega varias veces por segundo mientras picas y
		-- aquí hay 14 tarjetas, 4 filas y sus animaciones. Se pone al día al abrirse.
		if not frame.Visible then
			return
		end
		walletText.Text = NumberFormat(state.coins)

		-- Taladro actual (se reconstruye el modelo solo cuando cambia).
		if shownDrill ~= state.drill then
			shownDrill = state.drill
			currentHolder:ClearAllChildren()
			local _, spin = showcase(currentHolder, Drills[state.drill], { Size = UDim2.fromScale(1, 1) })
			currentSpin = spin
		end
		currentName.Text = state.drillName
		powerStat.Text = "Potencia " .. NumberFormat(state.power, true)
		speedStat.Text = string.format("%.2f golpes/s", state.hitsPerSecond)

		for kind, row in upgradeRows do
			local up = Upgrades[kind]
			local level = state.upgrades[kind] or 0
			local cost = state.upgradeCosts[kind]
			local cap = (state.upgradeCaps and state.upgradeCaps[kind]) or Formulas.upgradeCap(state, kind)
			if row.shownLevel ~= level or row.shownCap ~= cap then
				row.shownCap = cap
				row.title.Text = string.format("%s  ·  Nv. %d/%d", up.name, level, cap)
				row.shownLevel = level
				TweenService:Create(row.fill, TweenInfo.new(0.25), { Size = UDim2.fromScale(math.min(level / cap, 1), 1) }):Play()
			end
			if not cost then
				setButton(row, if level < up.maxLevel then "Otro taladro" else "MÁXIMO", C.grey, nil)
			else
				-- Una sola acción verde: lo que puedes pagar ya. Si no, cuánto te falta.
				if state.coins >= cost then
					setButton(row, NumberFormat(cost), C.green, "Coin")
				else
					setButton(row, "Faltan " .. NumberFormat(cost - state.coins), C.grey, "Coin")
				end
			end
		end

		for id, parts in cards do
			local drill = Drills[id]
			parts.badge.Visible = id > state.drill + 1
			parts.stroke.Color = if id == state.drill then C.gold else C.stroke
			parts.card.BackgroundColor3 = if id == state.drill then C.cardLight else C.card
			if id == state.drill then
				setButton(parts, "EQUIPADO", C.blue, nil)
			elseif id < state.drill then
				setButton(parts, "SUPERADO", C.grey, nil)
			elseif id == state.drill + 1 then
				if state.coins >= drill.price then
					setButton(parts, NumberFormat(drill.price), C.green, "Coin")
				else
					setButton(parts, "Faltan " .. NumberFormat(drill.price - state.coins), C.grey, "Coin")
				end
			else
				setButton(parts, "BLOQUEADO", C.grey, nil)
			end
		end
	end

	function shop.open(tab: string?)
		if tab and pages[tab] then
			selectTab(tab)
		end
		frame.Visible = true
	end

	-- Animación de apertura y ajuste a pantallas pequeñas (móvil).
	local function fitScale(): number
		local camera = workspace.CurrentCamera
		local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
		return math.clamp(math.min(view.X / 1000, view.Y / 600), 0.5, 1.25)
	end
	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if frame.Visible then
			if state then
				shop.render(state)
			end
			local goal = fitScale()
			fit.Scale = goal * 0.8
			TweenService:Create(fit, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = goal }):Play()
		end
	end)

	-- Los modelos giran solo mientras la tienda está abierta.
	RunService.RenderStepped:Connect(function()
		if not frame.Visible then
			return
		end
		local angle = os.clock() * 0.9
		if pages.Buy.Visible then
			for i, spin in spinners do
				spin(angle + i * 0.7)
			end
		elseif currentSpin then
			currentSpin(angle)
		end
	end)

	selectTab("Upgrade")
	return shop
end

return DrillShop
