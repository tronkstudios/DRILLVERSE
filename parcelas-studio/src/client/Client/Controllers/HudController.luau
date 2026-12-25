-- Interfaz de bloques hecha por código: monedas, mochila, botones laterales y
-- paneles de Taladros, Robots y Mina. Los iconos son píxel art propio (Shared.Icons).
local CollectionService = game:GetService("CollectionService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Mine = require(Shared.Config.Mine)
local Products = require(Shared.Config.Products)
local Parcelas = require(Shared.Config.Parcelas)
local Tutorial = require(Shared.Config.Tutorial)
local Formulas = require(Shared.Formulas)
local Icons = require(Shared.Icons)
local NumberFormat = require(Shared.NumberFormat)
local VERSION = require(Shared.Config.Version)
local DrillShop = require(script.Parent.DrillShop)
local RobotShop = require(script.Parent.RobotShop)
local RobuxShop = require(script.Parent.RobuxShop)
local TravelController = require(script.Parent.TravelController)
local Motion = require(script.Parent.Motion)
local Inventory = require(script.Parent.Inventory)
local SoundController = require(script.Parent.SoundController)
local Juice = require(script.Parent.Juice)
local Toasts = require(script.Parent.Toasts)
local AvisoCentral = require(script.Parent.AvisoCentral)
local AyudaPanel = require(script.Parent.AyudaPanel)
local Ayuda = require(ReplicatedStorage.Shared.Config.Ayuda)
local Spotlight = require(script.Parent.Spotlight)
local Ui = require(script.Parent.Ui)
local Theme = require(script.Parent.Theme)
local Cabina = require(script.Parent.Cabina)
local HudLayout = require(script.Parent.HudLayout)

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local HudController = {}
local ui = { scales = {}, panels = {}, openers = {} }
local state = nil
local GuiService = game:GetService("GuiService")

local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
-- Paleta del HUD (informe de diseño): base tinta #16243D, navegación #328CFF, monedas #FFCA38,
-- disponible #45CE70, potencia #9654ED, peligro #EF4758. El color siempre va con icono o palabra.
local COLORS = {
	panel = RGB(22, 36, 61), row = RGB(36, 54, 86), ink = RGB(10, 16, 28),
	orange = RGB(255, 138, 31), blue = RGB(50, 140, 255), green = RGB(69, 206, 112),
	purple = RGB(150, 84, 237), gold = RGB(255, 202, 56), grey = RGB(88, 104, 124),
	robux = RGB(20, 160, 110), red = RGB(239, 71, 88), golden = RGB(128, 96, 36),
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

-- visto = { precio } es lo que enseñaba el botón (Shared.Compra); hecho(ok, texto, info), lo que contesta el servidor.
local function request(action, arg, visto, hecho)
	task.spawn(function()
		local llego, ok, texto, info = pcall(function()
			return remotes.Request:InvokeServer(action, arg, visto)
		end)
		if not llego then
			return -- se cortó por el camino y no se sabe si se hizo: ni se repite ni se da por rechazado (CompraTaller suelta solo)
		end
		if ok then
			SoundController.purchased(action) -- mejora, taladro o robot: cada uno con su sonido
		end
		if hecho then
			hecho(ok, texto, info)
		end
	end)
end

local function toast(message)
	if string.find(message, "Mochila llena", 1, true) then
		if AvisoCentral.mochila() then
			return -- ya lo dice el aviso del centro, con su sonido
		end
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
		elseif name == key then
			p.Visible = true
		elseif p.Visible then
			Motion.exit(p) -- la que se cierra sale rápida, sin rebote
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

-- Dos escalas (19-12): las piezas del HUD usan la de HudLayout (nunca menos de 1: en móvil se
-- oculta lo secundario en vez de encoger) y las ventanas grandes, la que las hace caber enteras
-- (520 x 420 de base más margen) sin pasar de la de siempre.
local function updateScale()
	local view = workspace.CurrentCamera.ViewportSize
	local before = math.clamp(math.min(view.X / 1000, view.Y / 600), 0.5, 1.25)
	local fits = math.min((view.X - 28) / 540, (view.Y - GuiService:GetGuiInset().Y - 16) / 440)
	local panelScale = math.clamp(math.min(fits, math.max(before, 0.7)), 0.5, 1.25)
	local hudScale = HudLayout.scale()
	for _, s in ui.scales do
		s.Scale = if s.Parent and s.Parent:HasTag("PanelGrande") then panelScale else hudScale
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

-- Banda de recursos arriba al centro: una sola pieza oscura con monedas, mochila y potencia.
-- Se lee sobre nieve blanca y sobre la mina oscura. En móvil la potencia se queda en la tienda.
local function chip(parent, order, icon, width)
	local c = make("Frame", parent, { Name = icon, LayoutOrder = order, Size = UDim2.fromOffset(width, 40), BackgroundTransparency = 1 })
	Icons.new(c, icon, { Name = "Icon", Size = UDim2.fromOffset(32, 32), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 2, 0.5, 0), ZIndex = 2 })
	-- Cifra del HUD: papel «heading» del sistema común (tamaño fijo). Antes era TextScaled y
	-- la cifra cambiaba de tamaño al pasar de 999 a 1.2K; además se medía en cada cambio.
	local value = Theme.text(c, "heading", {
		Name = "Valor", Size = UDim2.new(1, -40, 0, 26), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 38, 0.5, 0), ZIndex = 2,
	})
	return c, value
end

local function buildTop(gui)
	local band = make("Frame", gui, {
		Name = "Recursos", Size = UDim2.fromOffset(474, 52), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8),
		BackgroundColor3 = COLORS.panel, BorderSizePixel = 0,
	})
	make("UICorner", band, { CornerRadius = UDim.new(0, 14) })
	make("UIStroke", band, { Thickness = 2, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	make("UIGradient", band, { Rotation = 90, Color = ColorSequence.new(RGB(255, 255, 255), RGB(200, 205, 215)) })
	make("UIPadding", band, { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 12) })
	make("UIListLayout", band, {
		FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 10),
		VerticalAlignment = Enum.VerticalAlignment.Center, HorizontalAlignment = Enum.HorizontalAlignment.Center,
	})
	scaled(band)
	ui.band = band
	-- Monedas
	local coinChip, coins = chip(band, 1, "coin", 112)
	coins.TextColor3 = COLORS.gold
	coinChip:SetAttribute("Tutorial", "coins")
	ui.coinBox, ui.coins = coinChip, coins
	-- Mochila: cifra y una barra fina que se llena; llena = rojo y la palabra LLENA.
	-- A la derecha, lo que pagarían ahora por ella: «≈ 45» en dorado, como las monedas.
	local bagChip, bag = chip(band, 3, "bag", 176)
	bag.Position = UDim2.new(0, 38, 0.5, -5)
	local worth = Theme.text(bagChip, "label", {
		Name = "Vale", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0.5, -5), Size = UDim2.fromOffset(62, 20),
		TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = COLORS.gold, ZIndex = 2,
	})
	ui.bagWorth = worth
	-- Reparte la ficha entre la cifra y el valor. Llena y en pantalla pequeña, «VENDER» usa todo el ancho.
	function ui.fitBag()
		local small = HudLayout.compact()
		local width = if small then 34 else 39
		local show = ui.worthFits == true and worth.Text ~= "" and not (small and bag.Text == "VENDER")
		worth.Visible = show
		worth.Size = UDim2.fromOffset(width, 20)
		local reserved = (ui.bagLeft or 40) + (ui.bagRight or 4) + (if show then width+3 else 0)
		bag.Size = UDim2.new(1, -reserved, 0, if small then 21 else 18)
	end
	local bagBack = make("Frame", bagChip, {
		Name = "Barra", Size = UDim2.new(1, -40, 0, 6), Position = UDim2.new(0, 38, 1, -6), BackgroundColor3 = COLORS.ink, BorderSizePixel = 0, ZIndex = 2,
	})
	make("UICorner", bagBack, { CornerRadius = UDim.new(1, 0) })
	ui.bagFill = make("Frame", bagBack, { Size = UDim2.fromScale(0, 1), BackgroundColor3 = COLORS.blue, BorderSizePixel = 0, ZIndex = 2 })
	make("UICorner", ui.bagFill, { CornerRadius = UDim.new(1, 0) })
	bagChip:SetAttribute("Tutorial", "bag")
	ui.bagBox, ui.bag = bagChip, bag
	-- Tocar la mochila siempre sirve: llena, lleva a vender (la cifra dice «VENDER»); con monedas para más
	-- sitio, a ampliarla (chapa verde «+»); si no, dice cuánto cuesta que quepan más.
	local bagTap = make("TextButton", bagChip, {
		Name = "TocarVender", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", ZIndex = 6, Selectable = false,
	})
	bagTap.Activated:Connect(function()
		if not ui.travel or not state then
			return
		end
		GuiService.SelectedObject=nil
		if state.backpackCount >= state.backpackCapacity then
			ui.travel.go("Sell")
		elseif ui.bagPlus.Visible then
			HudController.ampliarMochila()
		else
			toast(Ayuda.dato("mochila", state))
		end
	end)
	ui.bagTap = bagTap
	local plus = make("Frame", bagChip, { Name = "Ampliar", AnchorPoint = Vector2.new(1, 0.5), Size = UDim2.fromOffset(20, 20), BackgroundColor3 = COLORS.green, BorderSizePixel = 0, ZIndex = 5, Visible = false })
	make("UICorner", plus, { CornerRadius = UDim.new(1, 0) })
	make("UIStroke", plus, { Thickness = 2, Color = COLORS.ink })
	make("Frame", plus, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(12, 4), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 5 })
	make("Frame", plus, { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(4, 12), BackgroundColor3 = WHITE, BorderSizePixel = 0, ZIndex = 5 })
	ui.bagPlus = plus
	-- Potencia
	local powerChip, power = chip(band, 5, "power", 108)
	power.TextColor3 = RGB(205, 170, 255)
	powerChip:SetAttribute("Tutorial", "power")
	ui.powerChip, ui.power = powerChip, power
	-- Orden: monedas | mochila | potencia, con separadores finos.
	coinChip.LayoutOrder, bagChip.LayoutOrder, powerChip.LayoutOrder = 1, 3, 5
	local seps = {}
	for i, order in { 2, 4 } do
		seps[i] = make("Frame", band, { Name = "Separador", LayoutOrder = order, Size = UDim2.fromOffset(2, 28), BackgroundColor3 = COLORS.ink, BackgroundTransparency = 0.3, BorderSizePixel = 0 })
	end
	local dialSize
	local function fit()
		local width = HudLayout.bandWidth()
		local small = HudLayout.compact() or width < 453
		powerChip.Visible = not small
		seps[2].Visible = not small
		band.Size = UDim2.fromOffset(width, small and 46 or 52)
		-- Monedas y mochila se reparten el ancho de la banda (que se estrecha en móviles pequeños):
		-- 22 de márgenes, 10 entre piezas y el separador de 2.
		if small then
			local room = width - 44
			coinChip.Size = UDim2.fromOffset(math.floor(room * 0.42), 40)
			bagChip.Size = UDim2.fromOffset(room - math.floor(room * 0.42), 40)
		else
			coinChip.Size = UDim2.fromOffset(128, 40)
			bagChip.Size = UDim2.fromOffset(168, 40)
			powerChip.Size = UDim2.fromOffset(112, 40)
		end
		-- El valor de la mochila, si cabe al lado de la cifra (en la banda más estrecha no: allí lo
		-- dice la meta con «¡Vende ya!»).
		dialSize(small)
		ui.bagPlus.Position = UDim2.new(0, (ui.bagLeft or 40) - 6, 0.5, 11) -- al pie del medallón
		ui.worthFits = bagChip.Size.X.Offset >= 156
		bag.TextSize = if small then 16 else 19
		ui.fitBag()
	end
	-- La meta, justo debajo de la banda: una sola, el taladro siguiente. Su dibujo, cuánto llevas y qué
	-- hacer ahora («Faltan 35», «¡Vende y te llega!», «¡Cómpralo!»). La parte clara de la barra es lo
	-- que pondría la mochila si la vendes. Durante la guía de Bujía manda su tarjeta y esta fila espera.
	local goal = Theme.card(gui, {
		Name = "Meta", Size = UDim2.fromOffset(300, 26), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 64), Visible = false,
	}, COLORS.panel, COLORS.ink, 13)
	goal:SetAttribute("Tutorial", "meta")
	goal:FindFirstChild("Borde").Thickness = 2
	scaled(goal)
	ui.goalText = Theme.text(goal, "caption", { Size = UDim2.new(0.46, -10, 1, 0), Position = UDim2.fromScale(0.54, 0), TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = Theme.COLORS.coins, ZIndex = 2 })
	local goalBack, setGoal = Theme.bar(goal, { Size = UDim2.new(0.54, -42, 0, 10), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 36, 0.5, 0), ZIndex = 2 }, Theme.COLORS.coins)
	goalBack.Fill.ZIndex = 4
	ui.goalBag = make("Frame", goalBack, { Name = "ConMochila", Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.COLORS.coins, BackgroundTransparency = 0.55, BorderSizePixel = 0, ZIndex = 3 })
	make("UICorner", ui.goalBag, { CornerRadius = UDim.new(1, 0) })
	goalBack.Name = "Barra"
	ui.goal, ui.setGoal = goal, setGoal
	dialSize = Cabina.dials(ui,coinChip,bagChip,powerChip,seps)
	-- La meta va centrada bajo la banda (no bajo el centro de la pantalla: la banda puede ir
	-- desplazada para no pisar la tarjeta) y tan ancha como ella, para que el nombre quepa.
	local function placeGoal()
		local width = if HudLayout.compact() then HudLayout.bandWidth() else 330
		goal.Position = UDim2.fromOffset(band.AbsolutePosition.X + band.AbsoluteSize.X / 2, band.AbsolutePosition.Y + band.AbsoluteSize.Y + 5)
		goal.Size = UDim2.fromOffset(width, 26)
		ui.goalNarrow = width < 280 -- móvil pequeño: la pista va en su versión corta
	end
	band:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeGoal)
	band:GetPropertyChangedSignal("AbsolutePosition"):Connect(placeGoal)
	HudLayout.Changed:Connect(fit)
	fit()
	HudLayout.setBand(band)
	placeGoal()
	-- Dentro de una mina, bajo la meta: la capa, lo que queda de la fila y lo que falta para la zona siguiente.
	ui.mina = require(script.Parent.MinaNivel)
	ui.mina.ficha(gui, band, goal, scaled)
	-- La versión, discreta abajo a la derecha; en compacto se quita (ahí está el botón de saltar).
	local version = text(gui, { Name = "Version", Size = UDim2.fromOffset(90, 18), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -8, 1, -4), TextXAlignment = Enum.TextXAlignment.Right, TextTransparency = 0.35 })
	version.Text = "Drillverse " .. VERSION
	local function showVersion()
		version.Visible = not HudLayout.compact()
	end
	HudLayout.Changed:Connect(showVersion)
	showVersion()
end

-- La meta se ve si hay un taladro siguiente; se aparta con una ventana abierta y, en compacto,
-- al taladrar sin parar o con la bandeja del menú abierta.
local function showGoal()
	if not ui.goal then
		return
	end
	local price = state and state.nextDrillPrice
	local aside = HudLayout.compact() and (HudLayout.folded or HudLayout.menuOpen())
	-- En pantallas muy bajas (568 x 320) la meta llegaría a la zona del joystick: se quita.
	local band = ui.band
	local low = band and band.AbsolutePosition.Y + band.AbsoluteSize.Y + 5 + 26 * HudLayout.scale() > HudLayout.joystickTop()
	HudLayout.metaFits = not low
	-- Una sola meta: con la guía en marcha (GuiaNino) o un capítulo (GuiaCapitulo) la dice la tarjeta de Bujía.
	local guiding = player:GetAttribute("GuiaNino") == true or player:GetAttribute("GuiaCapitulo") ~= nil
	ui.goal.Visible = price ~= nil and price ~= false and not guiding and not HudLayout.windowOpen() and not aside and not low and (player:GetAttribute("CombatField") or 0)==0
end

-- Dibujo del taladro que toca (si no hay uno propio, el de siempre).
local function goalIcon(id)
	local name = string.format("drill%02d", id)
	if ui.goalDrawn then
		ui.goalDrawn:Destroy()
	end
	ui.goalDrawn = Icons.new(ui.goal, if Icons.has(name) then name else "drill", {
		Name = "Taladro", Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 6, 0.5, 0), ZIndex = 2,
	})
end

local CELL, CELL_GAP = 78, 9 -- celdas del carril de accesos (buildSide)

-- Etiqueta sobre un botón: en VENDER, «¡LLENA!» con la mochila llena y «¡TE LLEGA!» si vendiendo ya tienes
-- para la meta; en ROBOTS, «¡MEJORA!» si hay un paso fácil que dar. Sin nada que decir (nil), no está.
local BADGES = { llena = { "¡LLENA!", 66, COLORS.red, WHITE }, llega = { "¡TE LLEGA!", 80, COLORS.gold, COLORS.ink }, robots = { "¡MEJORA!", 74, COLORS.gold, COLORS.ink } }
local function sideBadge(button, what)
	button = ui.sideButtons and ui.sideButtons[button]
	if not button then
		return
	end
	local badge = button:FindFirstChild("Llena")
	if not badge then
		badge = make("TextLabel", button, {
			Name = "Llena", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 2, 0, 5), Size = UDim2.fromOffset(58, 22),
			BackgroundColor3 = COLORS.red, Font = Enum.Font.FredokaOne, TextScaled = true, Text = "", TextColor3 = WHITE, ZIndex = 20,
		})
		make("UICorner", badge, { CornerRadius = UDim.new(1, 0) })
		make("UIStroke", badge, { Thickness = 2, Color = COLORS.ink, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
		make("UIPadding", badge, { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6), PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 2) })
	end
	local look = BADGES[what]
	badge.Visible = look ~= nil
	if look then
		badge.Text = look[1]
		-- Nunca más ancha que su botón (60 en pantallas pequeñas): el vecino la cortaba.
		badge.Size = UDim2.fromOffset(math.min(look[2], (if HudLayout.compact() then 60 else CELL) + 4), 22)
		badge.BackgroundColor3, badge.TextColor3 = look[3], look[4]
	end
end

-- Accesos a la izquierda (bóveda, "HUD Design": un carril de cuadrados iguales, 2 de ancho).
-- PC: el carril centrado en la altura. Pantallas bajas: un botón «Menú» lejos del joystick que
-- abre la misma rejilla en bandeja; elegir algo la cierra. Premios y la tienda de Robux entran
-- aquí cuando aparecen (sus módulos deciden si se ven).
local function buildSide(gui)
	-- Viajes (encargo de Josemi, 19-12): TALADROS, VENDER y MINAS llevan al sitio de verdad y allí
	-- se usa el mostrador; si ya estás al lado, abre la tienda o vende (TravelController /
	-- TravelService). «Mina» (la mina privada) sigue igual, con la etiqueta «Mi mina».
	local buttons = {
		{ name = "Taladros", icon = "drill", color = COLORS.orange, click = function() ui.travel.go("Drills") end },
		{ name = "Vender", label = "Vender", icon = "sell", color = COLORS.green, tutorial = "viajeVender", click = function() ui.travel.go("Sell") end },
		{ name = "Minas", label = "Minas", icon = "mine", color = RGB(150, 104, 62), tutorial = "viajeMinas", click = function() togglePanel("Minas") end },
		{ name = "Robots", icon = "robot", color = COLORS.blue, click = function() togglePanel("Miners") end },
		{ name = "Mochila", icon = "inventory", color = COLORS.red, click = function()
			ui.inventoryTab = 3
			togglePanel("Inventory")
		end },
		{ name = "Mina", label = "Mi mina", icon = "mine", color = COLORS.green, click = function() togglePanel("Mine") end },
	}
	if Parcelas.ON then
		-- Modo parcelas: no hay mina privada; en su sitio, el botón para ir al hub a mejorar.
		buttons[3].label = "Parcelas"
		buttons[6] = { name = "Hub", label = "Plaza", icon = "home", color = COLORS.green, tutorial = "hub", click = function() ui.travel.go("Hub") end }
	end
	-- El hangar de mecas, la gran meta (lote de mecas). Cuándo se ve lo decide ui.mecas.
	table.insert(buttons, 5, { name = "Mecas", icon = "squad", color = RGB(139, 92, 214), tutorial = "mecas", click = function() HudController.abrirMecas() end })
	-- «¿Cómo se juega?», siempre a mano (josemi, 25-12: «no se explican bien las mecánicas»).
	table.insert(buttons, { name = "Ayuda", label = "Ayuda", icon = "info", color = COLORS.blue, tutorial = "ayuda", click = function() togglePanel("Ayuda") end })
	if Products.shopVisible() then -- sin nada a la venta, la tienda ni aparece
		table.insert(buttons, { name = "Tienda", icon = "gem", color = COLORS.robux, click = function() togglePanel("RobuxShop") end })
	end
	local side = make("Frame", gui, { Name = "Accesos", Size = UDim2.new(), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 14, 0.5, 0), BackgroundTransparency = 1, AutomaticSize = Enum.AutomaticSize.XY })
	scaled(side)
	local grid = make("UIGridLayout", side, {
		CellSize = UDim2.fromOffset(CELL, CELL), CellPadding = UDim2.fromOffset(CELL_GAP, CELL_GAP), SortOrder = Enum.SortOrder.LayoutOrder,
		FillDirectionMaxCells = 2,
	})
	ui.side = side
	-- Botón «Menú» para pantallas bajas.
	local menu = button(gui, { Name = "Menu", Size = UDim2.fromOffset(60, 60) , AnchorPoint = Vector2.new(0, 0), Position = UDim2.fromOffset(14, 8), BackgroundColor3 = COLORS.blue, Visible = false }, "robot", true, function()
		player:SetAttribute("MenuAbierto", not player:GetAttribute("MenuAbierto"))
	end)
	menu.label.Text = "Menú"
	Cabina.key(menu.frame,menu.label,RGB(14,167,174))
	menu.frame:SetAttribute("Tutorial", "menu") -- BujiaGuia lo señala si el botón que toca está dentro
	scaled(menu.frame)
	ui.menu = menu
	local playerGui = player:WaitForChild("PlayerGui")
	ui.menuDot = make("Frame", menu.frame, { Name = "Punto", Size = UDim2.fromOffset(16, 16), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -4, 0, 4), BackgroundColor3 = COLORS.red, Visible = false, ZIndex = 5 })
	make("UICorner", ui.menuDot, { CornerRadius = UDim.new(1, 0) })
	make("UIStroke", ui.menuDot, { Thickness = 2, Color = Color3.new(1, 1, 1) })

	-- En PC, una ventana alta (la mochila, o una tienda si la pantalla es baja) llega hasta los diales y
	-- sus cifras asomaban cortadas por detrás: mientras las tape, no se ven.
	local function fitBand()
		if HudLayout.compact() or not ui.band then
			return
		end
		local clear = true
		if HudLayout.windowOpen() then
			local edge = ui.band.AbsolutePosition.Y + ui.band.AbsoluteSize.Y
			for _, frame in CollectionService:GetTagged("PanelGrande") do
				if frame:IsDescendantOf(playerGui) and frame.Visible and frame.AbsolutePosition.Y < edge - 2 then
					clear = false
				end
			end
		end
		ui.band.Visible = clear
	end

	local function arrange()
		local small = HudLayout.compact()
		local open = player:GetAttribute("MenuAbierto") == true
		local window = HudLayout.windowOpen()
		menu.frame.Visible = small and not window
		-- En compacto, celdas de 60 (más de 48 px al tocar).
		local cell = if small then 60 else CELL
		grid.CellSize = UDim2.fromOffset(cell, cell)
		if small then
			-- Menú arriba a la izquierda, encima de la zona del joystick (abajo a la izquierda, desde
			-- un tercio de la altura). En horizontal la bandeja es una fila arriba, a la derecha del
			-- botón (tapa la banda mientras está abierta); el nivel va a su lado si cabe y, si no,
			-- debajo. En vertical el joystick queda abajo: bandeja de 3 en fondo bajo el botón.
			local scale = HudLayout.scale()
			local profile = HudLayout.profile()
			local width = side.Parent.AbsoluteSize.X
			local count = 0
			for _, child in side:GetChildren() do
				if child:IsA("GuiObject") and child.Visible then
					count += 1
				end
			end
			side.AnchorPoint = Vector2.new(0, 0)
			local x, y, columns
			if profile.portrait then
				x, y, columns = 14, 8 + math.ceil((60 + 8) * scale), 3
			else
				-- Una fila a la derecha del Menú; si no caben todos (ahora hay más botones con los
				-- de viaje), pasa a dos filas en vez de salirse por la derecha.
				x, y = 14 + math.ceil((60 + 8) * scale), 8
				local fit = math.floor((width - x - 14 + CELL_GAP * scale) / ((cell + CELL_GAP) * scale))
				columns = math.max(1, math.min(count, fit))
			end
			grid.FillDirectionMaxCells = columns
			local rows = math.ceil(math.max(count, 1) / columns)
			local trayW = (columns * cell + (columns - 1) * CELL_GAP) * scale
			local trayBottom = y + (rows * cell + (rows - 1) * CELL_GAP) * scale
			side.Position = UDim2.fromOffset(x, y)
			side.Visible = open and not window
			local levelBox = playerGui:FindFirstChild("DrillverseMisiones") and playerGui.DrillverseMisiones:FindFirstChild("Nivel")
			local levelW = if levelBox and levelBox.AbsoluteSize.X > 0 then levelBox.AbsoluteSize.X else 190
			if not profile.portrait and x + trayW + CELL_GAP + levelW <= width - 14 then
				-- QuestController lo pone en (MenuX, MenuAbajo + 8): a la derecha de la bandeja, arriba.
				player:SetAttribute("MenuX", math.ceil(x + trayW + CELL_GAP))
				player:SetAttribute("MenuAbajo", 0)
			else
				player:SetAttribute("MenuX", x)
				player:SetAttribute("MenuAbajo", math.ceil(trayBottom))
			end
			ui.band.Visible = not (open and not profile.portrait and not window)
		else
			grid.FillDirectionMaxCells = 2
			fitBand()
			if window then
				task.delay(0.3, fitBand) -- otra vez cuando la ventana acaba de entrar
			end
			side.AnchorPoint = Vector2.new(0, 0.5)
			side.Position = UDim2.new(0, 14, 0.5, 0)
			-- Al taladrar sin parar el carril se aparta; vuelve al soltar.
			side.Visible = not window and not HudLayout.folded
			if open then
				player:SetAttribute("MenuAbierto", nil)
			end
		end
	end
	HudLayout.Changed:Connect(arrange)
	player:GetAttributeChangedSignal("MenuAbierto"):Connect(arrange)
	ui.arrangeSide = arrange
	ui.sideButtons = {}
	for i, def in buttons do
		local b = button(side, { Name = def.name, Size = UDim2.fromOffset(CELL, CELL), BackgroundColor3 = def.color, LayoutOrder = i }, def.icon, true, function()
			player:SetAttribute("MenuAbierto", nil) -- elegir algo cierra la bandeja
			GuiService.SelectedObject=nil
			def.click()
		end)
		b.label.Text = def.label or def.name
		Cabina.key(b.frame,b.label,def.color)
		b.frame.SelectionOrder=i
		if def.tutorial then
			b.frame:SetAttribute("Tutorial", def.tutorial) -- TutorialController los descubre a su tiempo
		end
		ui.sideButtons[def.name] = b.frame
	end
	-- MECAS sale si su parte está en el juego (atributo MecaNivel) desde el segundo taladro, o si ya tienes uno.
	-- Con las monedas del siguiente, «¡TE LLEGA!».
	ui.sideButtons.Mecas.Visible = false
	ui.mecas = function()
		local nivel = player:GetAttribute("MecaNivel")
		local on = nivel ~= nil and (nivel > 0 or (state ~= nil and (state.drill or 1) >= 2))
		if ui.sideButtons.Mecas.Visible ~= on then
			ui.sideButtons.Mecas.Visible = on
			arrange()
		end
		sideBadge("Mecas", if on and (player:GetAttribute("MecaProgreso") or 0) >= 1 and player:GetAttribute("MecaObra") == nil then "llega" else nil)
	end
	for _, name in { "MecaNivel", "MecaProgreso", "MecaObra" } do
		player:GetAttributeChangedSignal(name):Connect(ui.mecas)
	end
	arrange()

	-- Piezas de otros módulos que entran en las zonas (se buscan por nombre; si no existen, nada).
	task.spawn(function()
		-- Premios (calendario, misiones de hoy y depósito): al carril, tras los accesos fijos.
		local premios = playerGui:WaitForChild("DrillversePremios", 30)
		local corner = premios and premios:WaitForChild("Boton", 10)
		if corner then
			HudLayout.adopt(corner, side, 10)
			corner.Size = UDim2.fromOffset(CELL, CELL)
			arrange() -- una pieza más en la bandeja
		end
	end)
	task.spawn(function()
		-- Nivel (QuestController): en compacto va en el menú, junto a la bandeja. Es una pieza del
		-- HUD y lleva su escala (nunca menos de 1), no la de las ventanas (0,5 en un móvil).
		local misiones = playerGui:WaitForChild("DrillverseMisiones", 30)
		local level = misiones and misiones:WaitForChild("Nivel", 10)
		local levelScale = level and level:FindFirstChildWhichIsA("UIScale")
		if levelScale then
			local function pin()
				local want = HudLayout.scale()
				if levelScale.Scale ~= want then
					levelScale.Scale = want
				end
			end
			levelScale:GetPropertyChangedSignal("Scale"):Connect(pin)
			HudLayout.Changed:Connect(pin)
			pin()
			arrange()
		end
	end)
	task.spawn(function()
		-- Copos de Navidad: es la marcha de un evento, va con los eventos (arriba a la derecha).
		local navidad = playerGui:WaitForChild("DrillverseNavidad", 30)
		if not navidad then
			return
		end
		for _ = 1, 40 do
			for _, frame in navidad:GetChildren() do
				if frame:IsA("Frame") and frame:FindFirstChild("Copos") then
					HudLayout.adopt(frame, HudLayout.eventRow(), 1)
					return
				end
			end
			task.wait(0.5)
		end
	end)
	task.spawn(function()
		-- Megaveta: aviso de evento, también arriba a la derecha.
		local premios = playerGui:WaitForChild("DrillversePremios", 30)
		local pill = premios and premios:WaitForChild("Megaveta", 30)
		if pill then
			HudLayout.adopt(pill, HudLayout.eventRow(), 2)
		end
	end)
end

-- Tienda de taladros con dos pestañas (mejorar y comprar) y los modelos en 3D: ver DrillShop.lua.
local function buildDrillPanel(gui)
	ui.shop = DrillShop.create(gui, { request = request })
	ui.panels.Drills = ui.shop.frame
end

-- Tienda de robots (comprar y mis robots) con el estilo nuevo: ver RobotShop.lua.
local function buildMinerPanel(gui)
	ui.robotShop = RobotShop.create(gui, { request = request, buyProduct = buyProduct, hint = function(easy)
		sideBadge("Robots", if easy then "robots" else nil)
	end, ir = function(sitio)
		GuiService.SelectedObject = nil
		ui.travel.go(sitio)
	end })
	ui.panels.Miners = ui.robotShop.frame
	ui.openers.Miners = function()
		ui.robotShop.open(1)
	end
end

-- Inventario (taladros, robots y mochila) con el estilo nuevo: ver Inventory.lua.
local function buildInventory(gui)
	ui.inventory = Inventory.create(gui, { request = request, ampliar = function() HudController.ampliarMochila() end })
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

-- Ventana «Cómo se juega»: cada tarjeta te lleva a hacerlo.
local function buildAyuda(gui)
	local go = {
		picar = function() ui.travel.go("Mine") end,
		mochila = function() HudController.ampliarMochila() end,
		taladro = function() ui.travel.go("Drills") end,
		robots = function() showPanel("Miners") end,
		luchar = function()
			player:SetAttribute("PracticarCombate", true) -- LeccionCombate empieza otra vez por el primer paso
			ui.travel.go("Salvaje")
		end,
		mina = function() showPanel("Minas") end,
		cueva = function() showPanel("Minas") end,
		viajar = function() ui.travel.go("Hub") end,
		geodas = function() ui.travel.go("Hub") end,
	}
	ui.ayuda = AyudaPanel.create(gui, {
		ir = function(id)
			GuiService.SelectedObject = nil
			go[id]()
		end,
		-- La pestaña LECCIONES: repetir, saltar o empezar cada una (BujiaGuia, que también usa este módulo).
		lecciones = function()
			return require(script.Parent.BujiaGuia).capitulos()
		end,
		leccion = function(id, boton)
			if not ui.ayuda.frame.Visible then -- SALTAR la deja abierta: con mando sigue en su botón
				GuiService.SelectedObject = nil
			end
			require(script.Parent.BujiaGuia).capitulo(id, boton)
		end,
	})
	ui.panels.Ayuda = ui.ayuda.frame
	ui.openers.Ayuda = function()
		ui.ayuda.open() -- por el principio, o por las lecciones si hay una en marcha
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
				request("UpgradeMine", kind, { precio = state and state.mineCosts[kind] }) -- lo que enseña el botón
			end),
		}
	end
end

local function affordable(cost)
	return cost and state.coins >= cost
end

local function setPrice(item, cost, color, enabled)
	item.label.Text = cost and NumberFormat(cost) or "MÁX"
	item.frame.BackgroundColor3 = affordable(cost) and enabled ~= false and color or COLORS.grey
end

local function renderMine()
	ui.mine.Level.name.Text = "Nivel de mina " .. state.mine.Level + 1
	ui.mine.Level.detail.Text = string.format("%d rocas de %s", state.mineRocks, state.mineOres)
	ui.mine.Slots.detail.Text = string.format("%d robots a la vez", state.minerSlots)
	ui.mine.Respawn.detail.Text = string.format("Vuelven en %.1f s", state.mineRespawn)
	ui.mine.Escort.detail.Text = string.format("%d robots te siguen a la vez", state.maxEscorts)
	for kind, item in ui.mine do
		setPrice(item.button, state.mineCosts[kind], COLORS.green)
	end
end

local function build()
	HudLayout.start()
	local gui = make("ScreenGui", nil, {
		Name = "DrillverseHUD", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, -- zona segura explícita (muesca y botones de Roblox)
	})
	buildTop(gui)
	buildSide(gui)
	buildDrillPanel(gui)
	buildMinerPanel(gui)
	buildMinePanel(gui)
	buildInventory(gui)
	buildRobuxShop(gui)
	buildAyuda(gui)
	-- Viajes y ventana de minas (TravelController).
	ui.travel = TravelController.create(gui, { toast = toast })
	local go = ui.travel.go
	ui.travel.go = function(...) -- al llegar, el puesto delante y sin nada que tape su E
		AvisoCentral.cerrar()
		require(script.Parent.FirstView).viaje()
		return go(...)
	end
	ui.panels.Minas = ui.travel.minesFrame
	AvisoCentral.start({
		vender = function() ui.travel.go("Sell") end,
		taladros = function() ui.travel.go("Drills") end,
		ampliar = HudController.ampliarMochila,
	})
	ui.openers.Minas = ui.travel.openMines
	-- Ventanas grandes: mientras hay una abierta, la tarjeta de la guía se aparta (centro despejado).
	for _, panel in ui.panels do
		panel:AddTag("PanelGrande")
	end
	-- Mando: la cruceta izquierda abre y cierra la tienda de taladros.
	game:GetService("ContextActionService"):BindAction("DrillverseTiendaMando", function(_, inputState)
		if inputState == Enum.UserInputState.Begin and not require(script.Parent.Controles).busy() then
			togglePanel("Drills")
			return Enum.ContextActionResult.Sink
		end
		return Enum.ContextActionResult.Pass
	end, false, Enum.KeyCode.DPadLeft)
	-- La ventana de la mina se pone al día al abrirse (cerrada no se repinta).
	ui.panels.Mine:GetPropertyChangedSignal("Visible"):Connect(function()
		if ui.panels.Mine.Visible and state then
			renderMine()
		end
	end)
	for _, name in { "VentanaCentro", "GuiaNino", "GuiaCapitulo" } do
		player:GetAttributeChangedSignal(name):Connect(function()
			if ui.goal then
				showGoal()
			end
		end)
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	updateScale()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	HudLayout.Changed:Connect(function()
		updateScale()
		showGoal()
	end)
end

-- Lo que ya está pintado: cada dato solo se vuelve a escribir (y a animar) cuando cambia.
-- El estado llega hasta 5 veces por segundo mientras picas y casi nunca cambia todo.
local shown = {}
local function changed(key, value)
	if shown[key] == value then
		return false
	end
	shown[key] = value
	return true
end

local function render()
	-- Efectos de recompensa (Juice): protegidos para que un fallo nunca deje el HUD a medias.
	if changed("coins", state.coins) then
		if not pcall(Juice.coins, ui.coins, ui.coinBox, state.coins) then -- sube rodando al ganar
			ui.coins.Text = NumberFormat(state.coins)
		end
	end
	-- En móvil el carril está plegado: el punto rojo del Menú avisa de que hay algo útil dentro.
	local worth = Tutorial.valorMochila(state, Formulas.SHINY_MULTIPLIER)
	local plan = Tutorial.meta(state, Formulas.SHINY_MULTIPLIER)
	local canBuy = state.nextDrillPrice ~= nil and state.nextDrillPrice ~= false and state.coins >= state.nextDrillPrice
	local bagFull = state.backpackCount >= state.backpackCapacity
	if changed("canBuy", canBuy) then
		ui.menuDot.Visible = canBuy or bagFull
		pcall(Juice.affordable, ui.sideButtons and ui.sideButtons.Taladros, state)
	end
	local ratio = state.backpackCount / math.max(state.backpackCapacity, 1)
	local full = ratio >= 1
	-- Mochila llena: etiqueta «¡LLENA!» en el botón VENDER y punto en el Menú (móvil), y la cifra
	-- de la banda se puede tocar para ir a vender. Sin flechas hasta el puesto: VENDER te lleva.
	local call = if full then "llena" elseif plan and plan.que == "vender" then "llega" else nil
	local moreRoom = state.upgradeCosts.Backpack
	local grow = not full and moreRoom ~= nil and moreRoom ~= false and state.coins >= moreRoom
	if changed("bagGrow", grow) then
		ui.bagPlus.Visible = grow
		if grow then
			Motion.pop(ui.bagPlus)
		end
	end
	if changed("sellCall", call or "") then
		sideBadge("Vender", call)
	end
	ui.mecas()
	ui.menuDot.Visible = canBuy or call ~= nil
	if changed("bag", state.backpackCount * 100000 + state.backpackCapacity) then
		ui.bag.Text = if full then "VENDER" else string.format("%d/%d", state.backpackCount, state.backpackCapacity)
		ui.fitBag()
		ui.bag.TextColor3 = if full then RGB(255, 150, 160) else WHITE
		TweenService:Create(ui.bagFill, TweenInfo.new(0.2), { Size = UDim2.fromScale(math.min(ratio, 1), 1) }):Play()
		ui.bagFill.BackgroundColor3 = if full then COLORS.red elseif ratio >= 0.8 then COLORS.gold else RGB(62,238,218)
		ui.indicarCarga(ratio)
	end
	if changed("bagWorth", worth) then
		ui.bagWorth.Text = if worth > 0 then "≈" .. NumberFormat(worth, true) else ""
		ui.fitBag()
	end
	-- Potencia: cifra corta en la banda; con multiplicador, «x1.5» al lado.
	if shown.power ~= state.power or shown.multiplier ~= state.multiplier then
		shown.power, shown.multiplier = state.power, state.multiplier
		ui.power.Text = NumberFormat(state.power, true) .. (if state.multiplier > 1.001 then string.format(" x%.1f", state.multiplier) else "")
	end
	-- La meta: dibujo del taladro siguiente, barra (monedas + mochila) y una sola pista.
	showGoal()
	if plan then
		if changed("goalDrill", state.drill + 1) then
			goalIcon(state.drill + 1)
		end
		local hint = if plan.que == "comprar" then "¡Cómpralo!"
			elseif plan.que == "picar" then "Faltan " .. NumberFormat(plan.faltan, true)
			elseif not plan.llega then "¡Vende ya!" -- llena, pero aún no alcanza
			elseif ui.goalNarrow then "¡Vende ya!"
			else "¡Vende y te llega!"
		if changed("goalHint", hint) then
			ui.goalText.Text = hint
			ui.goalText.TextColor3 = if plan.que == "comprar" then Theme.COLORS.ok else Theme.COLORS.coins
		end
		if changed("goalRatio", plan.tengo) or changed("goalWith", plan.con) then
			shown.goalWith = plan.con
			ui.setGoal(plan.tengo, if plan.que == "comprar" then Theme.COLORS.ok else Theme.COLORS.coins, true)
			ui.goalBag.Size = UDim2.fromScale(plan.con, 1)
		end
	end

	AvisoCentral.estado(state)

	-- Cada ventana decide si se repinta: cerradas, solo guardan el estado (ver cada módulo).
	ui.shop.render(state)
	ui.robotShop.render(state)
	ui.inventory.render(state)
	ui.robuxShop.render(state)
	ui.travel.render(state)
	ui.ayuda.render(state)
	ui.mina.estado(state)
	if ui.sideButtons.Tienda then -- no estorba en los primeros minutos: sale con el segundo taladro
		ui.sideButtons.Tienda.Visible = state.drill >= 2
	end
	if ui.panels.Mine.Visible then
		renderMine()
	end
end

-- Estado de misiones y robots (remote QuestState): lo reenvía SquadController.
-- Acceso de la tarjeta de inicio. Pasa por el mismo viaje y los mismos
-- controles de servidor que el botón grande del HUD.
function HudController.goFromGuide(place)
	if place == "Miners" or place == "Minas" then showPanel(place) return end -- desde la tarjeta de la guía
	if place == "Mecas" then HudController.abrirMecas() return end
	if not ui.travel or (place ~= "Sell" and place ~= "Drills" and place ~= "Mine") then return end
	GuiService.SelectedObject=nil
	ui.travel.go(place)
end

-- La ventana de los mecas (HangarController, lote de mecas).
function HudController.abrirMecas()
	local hangar = script.Parent:FindFirstChild("HangarController")
	if hangar then
		(require(hangar) :: any).abrir("hud")
	end
end

-- Ampliar la mochila: viaje a la tienda de taladros, que se abre en «Mejoras» con un aro sobre la fila de
-- la Mochila. La compra es la de siempre, en su mostrador.
local endBagTrip = nil
function HudController.ampliarMochila()
	if endBagTrip then
		endBagTrip()
	end
	local frame = ui.shop.frame
	local before = frame:GetAttribute("AbrirEn")
	frame:SetAttribute("AbrirEn", "Upgrade")
	local link
	local function done()
		if link then
			link:Disconnect()
			link, endBagTrip = nil, nil
			frame:SetAttribute("AbrirEn", before)
		end
	end
	endBagTrip = done
	link = frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if frame.Visible then
			task.defer(done) -- primero la tienda lee la pestaña que se le pide
			task.delay(0.3, Spotlight.show, "mochila", "¡Más sitio!", { seconds = 9, dim = false })
		end
	end)
	task.delay(45, done) -- no ha llegado a abrirla: la tienda vuelve a su pestaña de siempre
	GuiService.SelectedObject = nil
	ui.travel.go("Drills")
end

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
	local cachedMiners
	remotes.State.OnClientEvent:Connect(function(newState)
		if newState.miners then
			if not cachedMiners then
				remotes.State:FireServer("cacheMinersV1")
			end
			cachedMiners = newState.miners
		elseif cachedMiners then
			newState.miners = cachedMiners
		else
			return -- esperar la siguiente actualización completa
		end
		state = newState
		render()
		onState(newState)
	end)
	remotes.Notify.OnClientEvent:Connect(toast)
	remotes.Sold.OnClientEvent:Connect(function(amount)
		SoundController.sold(amount) -- más monedas, más fiesta: normal, buena o de las mejores
		-- Una sola ganancia visible: «+N» junto a las monedas (Juice.sold), sin aviso repetido.
		pcall(Juice.sold, ui.coinBox, amount, HudLayout.compact())
	end)
	remotes.OpenShop.OnClientEvent:Connect(function(key, tab)
		-- El puesto de la Mochila pide la pestaña de mejoras de la tienda de taladros.
		if key == "Drills" and type(tab) == "string" then
			for name, p in ui.panels do
				if name ~= key and p.Visible then
					Motion.exit(p)
				end
			end
			ui.shop.open(tab)
		else
			showPanel(key)
		end
	end)
end

return HudController
