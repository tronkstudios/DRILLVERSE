-- Tienda de taladros con dos pestañas:
--   · "Mejorar taladro": tu taladro actual en 3D, sus estadísticas y sus 4 mejoras.
--   · "Comprar taladros": el siguiente taladro arriba, bien grande (precio, barra de monedas y un
--     botón), y debajo el escaparate con el modelo 3D de cada taladro girando.
-- Uso (desde el HUD):
--   local shop = DrillShop.create(screenGui, { request = request })   -- request(action, arg, visto, hecho) del HUD
--   shop.render(state)          -- con cada estado que llega del servidor
--   shop.frame.Visible = true   -- abrir (se anima sola); shop.open("Buy") abre una pestaña concreta
--
-- Pensada para móvil y PC (19-12-2026, hilo de interfaces):
--   * La ventana mide 660 x 440 y se ajusta para caber ENTERA en el espacio real del ScreenGui
--     (Ui.fitScale), también al girar el móvil. Los botones de comprar miden 52 de alto (unos
--     40 píxeles en un móvil de 375 de alto) y la X de cerrar, 56 x 56 en la esquina.
--   * Qué comprar siempre está a la vista: tarjeta del taladro siguiente con su barra de monedas,
--     etiqueta SIGUIENTE en la cuadrícula y, al abrir, la cuadrícula se desplaza hasta él.
--   * Si no llegan las monedas, el botón dice «Faltan N», tiembla y sale un cartel abajo con la
--     misma cuenta («Te faltan N monedas»). El servidor sigue decidiendo precios y compras.
--   * Un toque, un cobro (josemi, 25-12): se pide lo que enseña el botón y, hasta que contestan, no se pide otra
--     vez desde ninguno de los sitios donde se compra (CompraTaller).
--   * Lo que confundía a quien empieza (josemi, 25-12): las mejoras van en dos grupos, las de este taladro
--     (Potencia y Velocidad, que vuelven a cero con uno nuevo) y las que se quedan; bajo el título, el taladro
--     que pide la puerta y cuánto falta; y que no hace falta el máximo. Solo informa: no bloquea ninguna compra.
--   * Tutorial: se conservan las marcas que usa (texto «COMPRAR TALADROS» y «X», una sola
--     cuadrícula con LayoutOrder = id del taladro) y el atributo AbrirEn del marco.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Drills = require(Shared.Config.Drills)
local Fields = require(Shared.Config.Fields)
local Regiones = require(Shared.Config.Regiones)
local Tutorial = require(Shared.Config.Tutorial)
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
local Filigrana = require(script.Parent.Filigrana)
local Motion = require(script.Parent.Motion)
local SaltoBars = require(script.Parent.SaltoBars)
local CompraTaller = require(script.Parent.CompraTaller)

local DrillShop = {}

-- Medidas de la ventana (de diseño: luego se escala para que quepa).
local WIDTH, HEIGHT = 660, 440
local PAGE_Y = 118 -- las páginas empiezan bajo las pestañas
local PAGE_HEIGHT = HEIGHT - PAGE_Y - 8
local CELL = Vector2.new(196, 204) -- tarjeta de taladro
local GAP = 10
local BUTTON = 52 -- alto de los botones de comprar
-- Columnas de la cuadrícula antes de que Roblox la mida (628 de ancho, barra de 8): 3.
local COLUMNS = math.max(1, math.floor((WIDTH - 32 - 8 - 3 + GAP) / (CELL.X + GAP)))
-- Blanco táctil mínimo en píxeles REALES (Roblox recomienda 44). Si la ventana grande, encogida
-- para caber, deja los botones de comprar por debajo de esto, se usa la versión compacta.
local TOUCH = 44
local COMPACT_MARGIN = 6 -- la compacta ocupa la pantalla menos 6 por lado
local COMPACT_PAD = 8 -- relleno interior de la compacta
local COMPACT_BAR = 48 -- alto de la X y de las pestañas de la compacta

-- Misma paleta que el resto de la interfaz (HudController / Ui).
local C = {
	back = Color3.fromRGB(22, 36, 61),
	card = Color3.fromRGB(36, 54, 86),
	cardLight = Color3.fromRGB(52, 78, 108),
	well = Color3.fromRGB(16, 26, 40),
	stroke = Color3.fromRGB(10, 16, 28),
	edge = Color3.fromRGB(70, 108, 164), -- filo de acero azul de las fichas, como los diales
	orange = Color3.fromRGB(255, 138, 31),
	green = Color3.fromRGB(60, 185, 85),
	blue = Color3.fromRGB(50, 140, 255),
	red = Color3.fromRGB(239, 71, 88),
	grey = Color3.fromRGB(88, 104, 124),
	gold = Color3.fromRGB(235, 165, 30),
	text = Color3.fromRGB(255, 255, 255),
	dim = Color3.fromRGB(196, 210, 226),
	ink = Color3.fromRGB(10, 16, 28),
	soft = Color3.fromRGB(255, 222, 130), -- lo que se va con el taladro, y la meta
	kept = Color3.fromRGB(150, 230, 160), -- lo que se queda
}

-- Lo que hay que saber antes de gastar. Es verdad para los 13 cambios de taladro (pruebas/ui/taller_claro).
local SOLO = "Solo de este taladro: con uno nuevo vuelven a cero"
local SIEMPRE = "Tuyas para siempre: no se pierden al cambiar"
local ULTIMO = "Es el último taladro: estas ya no se pierden"
local MAXIMO = "No hace falta el máximo"

-- Qué se enseña de cada mejora (icono y texto del efecto por nivel).
local UPGRADE_INFO = {
	Power = { icon = "upPower", effect = bonus(Upgrades.Power.perLevel * 100) .. " % de potencia", color = Color3.fromRGB(255, 190, 50) },
	Speed = { icon = "upSpeed", effect = bonus(Upgrades.Speed.perLevel) .. " golpes/s", color = Color3.fromRGB(80, 200, 255) },
	Backpack = { icon = "upBag", effect = bonus(Upgrades.Backpack.perLevel) .. " huecos", color = Color3.fromRGB(90, 150, 255) },
	Luck = { icon = "upLuck", effect = bonus(Upgrades.Luck.perLevel * 100) .. " pp de suerte", color = Color3.fromRGB(90, 215, 95) },
	Botas = { icon = "speed", effect = bonus(Upgrades.Botas and Upgrades.Botas.perLevel or 0) .. " al correr", color = Color3.fromRGB(255, 120, 170) },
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
	new("UITextSizeConstraint", { MaxTextSize = props.MaxTextSize or 22, MinTextSize = 8 }, l)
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

-- Ficha del taller: un poco más clara arriba y con filo de acero. Devuelve el filo, para resaltarla.
local function plate(obj: GuiObject, radius: number): UIStroke
	corner(obj, radius)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(168, 180, 210)) }, obj)
	return stroke(obj, 2, C.edge)
end

-- Botón "jugoso": esmalte con remate dorado, se agranda al pasar el ratón y rebota al pulsar.
-- El dibujo y el texto van centrados juntos. Devuelve el botón, su etiqueta y su icono (si se pidió).
local function juicyButton(parent: Instance, props: { [string]: any }, iconName: string?, onClick: () -> (), textSize: number?)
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
		icon = Icons.new(b, iconName, { Size = UDim2.fromOffset(28, 28), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.new(0, 8, 0.5, 0), ZIndex = 2 })
	end
	local text = label(b, {
		Size = UDim2.new(1, if iconName then -44 else -12, 1, -8),
		Position = UDim2.fromOffset(if iconName then 38 else 6, 4),
		TextXAlignment = Enum.TextXAlignment.Center,
		MaxTextSize = textSize or 22,
		ZIndex = 2,
	})
	Filigrana.accion(b, 0.46)
	Filigrana.conjunto(b, icon, text)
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
	-- La broca (pieza «Bit» y lo que lleva soldado) gira sobre su eje en la vitrina que lo pida.
	local bits = {}
	for _, d in tool:GetDescendants() do
		local hub = if d:IsA("WeldConstraint") then d.Part0 elseif d:IsA("BasePart") then d else nil
		if hub and hub.Name == "Bit" then
			local piece = if d:IsA("WeldConstraint") then d.Part1 else d
			table.insert(bits, { part = piece, pivot = hub.CFrame, offset = hub.CFrame:ToObjectSpace(piece.CFrame), speed = hub:GetAttribute("SpinSpeed") or 1 })
		end
	end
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
	local function drillSpin(angle: number)
		for _, bit in bits do
			bit.part.CFrame = bit.pivot * CFrame.Angles(0, 0, angle * bit.speed) * bit.offset
		end
	end
	return viewport, spin, drillSpin
end

local function statLine(parent: Instance, iconName: string, y: number): TextLabel
	local row = new("Frame", { Size = UDim2.new(1, -20, 0, 28), Position = UDim2.fromOffset(10, y), BackgroundColor3 = C.well, BorderSizePixel = 0 }, parent)
	corner(row, 8)
	Icons.new(row, iconName, { Size = UDim2.fromOffset(22, 22), Position = UDim2.fromOffset(6, 3) })
	return label(row, { Size = UDim2.new(1, -40, 1, -8), Position = UDim2.fromOffset(34, 4), MaxTextSize = 17, Outline = false })
end

-- Monedas que faltan, en palabras.
local function lacking(n: number): string
	return "Te faltan " .. NumberFormat(n) .. (if n == 1 then " moneda" else " monedas")
end

-- El taladro de la puerta siguiente, en una frase. corta = en vez del nombre del sitio, «la puerta».
local function doorText(state, short: boolean): string?
	local door = Tutorial.puerta(state, Fields, Drills, Regiones, Formulas.basePower(state))
	if not door then
		return nil
	end
	local place = "Para " .. (if short then "la puerta" else door.nombre)
	if door.vale then
		return place .. ", tu taladro ya vale." .. (if door.capas > 0 then string.format(" Pica %d %s más", door.capas, if door.capas == 1 then "capa" else "capas") else "")
	end
	return place .. ": " .. Drills[door.taladro].name .. ". "
		.. (if door.faltan <= 0 then "¡Ya te llega!" elseif short then "Faltan " .. NumberFormat(door.faltan) else lacking(door.faltan))
end

-- Para qué sirve el taladro siguiente: «Para Bosque de Setas», o «Abre…» si a esa puerta ya solo le falta él.
local function purpose(state): string?
	local id = state.drill + 1
	local zone = Drills[id] and Tutorial.destino(id, Fields, Drills)
	local door = Tutorial.puerta(state, Fields, Drills, Regiones, Formulas.basePower(state))
	if zone and zone > (tonumber(state.zones) or 1) then
		return (if door and door.zona == zone and door.capas == 0 then "Abre " else "Para ") .. Fields[zone].name
	end
	return if door and door.antes > 0 then "Y luego, el de la puerta" else nil
end

function DrillShop.create(gui: ScreenGui, callbacks: { request: (action: string, arg: any?, visto: any?, hecho: any?) -> () })
	local shop = {}
	local spinners: { (number) -> () } = {}
	local state = nil
	local shownDrill = 0
	local scrolledFor = 0 -- taladro para el que ya se desplazó la cuadrícula

	---------------------------------------------------------------- marco
	local frame = new("Frame", {
		Name = "DrillShop",
		Size = UDim2.fromOffset(WIDTH, HEIGHT),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = C.back,
		BorderSizePixel = 0,
		Visible = false,
		Active = true,
	}, gui)
	corner(frame, 20)
	stroke(frame, 4)
	local cerco = Filigrana.panel(frame, 11, 0.69) -- el mismo marco que las demás ventanas
	local fit = new("UIScale", {}, frame)
	shop.frame = frame
	frame:SetAttribute("AnimaSola", true) -- entra con su propio rebote: PanelNav no la anima
	-- Dos versiones dentro del mismo marco (el HUD y el tutorial solo conocen «DrillShop»):
	--   Completa: 660 x 440 escalada para caber (PC, tableta).
	--   Compacta: a tamaño real, llena la pantalla y se desplaza (móvil), ver más abajo.
	local full = new("Frame", { Name = "Completa", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 }, frame)

	-- Cabecera: la placa azul y dorada de la cabina, con la broca en su medalla. Las monedas, en un
	-- dial como el de arriba.
	local header = new("Frame", { Name = "Cabecera", Size = UDim2.new(1, -8, 0, 52), Position = UDim2.fromOffset(4, 2), BackgroundColor3 = C.blue, BorderSizePixel = 0 }, full)
	corner(header, 14)
	stroke(header, 3)
	local headerIcon = Icons.new(header, "drill", { Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(12, 6) })
	local headerTitle = label(header, { Name = "Titulo", Size = UDim2.new(1, -290, 0, 32), Position = UDim2.fromOffset(60, 10), Text = "TIENDA DE TALADROS", MaxTextSize = 27 })
	local headerX = Filigrana.cabecera(header, headerIcon, headerTitle, 0.4)
	-- Bajo el título, la meta: el taladro que pide la puerta (en COMPRAR, qué pasa con las mejoras al cambiar).
	local headerGoal = label(header, { Name = "Meta", Size = UDim2.new(1, -290, 0, 18), Position = UDim2.new(0, headerX, 0.5, 4), TextColor3 = C.soft, MaxTextSize = 14, Outline = false, ZIndex = 3, Visible = false })
	local function setGoal(text: string?)
		headerGoal.Visible = text ~= nil
		headerGoal.Text = text or ""
		headerTitle.AnchorPoint = Vector2.new(0, 0.5)
		headerTitle.Size = UDim2.new(1, -290, 0, if text then 26 else 32)
		headerTitle.Position = UDim2.new(0, headerX, 0.5, if text then -9 else 0)
	end

	local wallet = new("Frame", { Name = "Monedas", Size = UDim2.fromOffset(150, 38), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -56, 0.5, 0), BackgroundColor3 = C.well, BorderSizePixel = 0, ZIndex = 3 }, header)
	corner(wallet, 19)
	stroke(wallet, 2.5)
	local walletIcon = Icons.new(wallet, "coin", { Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(6, 5) })
	local walletText = label(wallet, { Size = UDim2.new(1, -46, 1, -10), Position = UDim2.fromOffset(40, 5), Text = "0", TextColor3 = C.gold, MaxTextSize = 20 })
	Filigrana.dial(wallet, walletIcon, walletText, "r5", 0.27)

	-- La X va en la esquina, sobresaliendo como en los simuladores clásicos: 56 x 56 (antes 42 x 42),
	-- unos 45 píxeles en un móvil en horizontal. Sobresale 10, menos que el margen de Ui.fitScale.
	local fullClose, closeText = juicyButton(full, { Name = "Cerrar", Size = UDim2.fromOffset(56, 56), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 10, 0, -10), BackgroundColor3 = C.red, ZIndex = 5 }, nil, function()
		Motion.exit(frame) -- sale rápida, sin rebote
	end, 28)
	closeText.Text = "X"
	closeText.TextScaled = false
	closeText.TextSize = 24
	closeText.ZIndex = 6

	---------------------------------------------------------------- cartel de avisos
	-- Cartel breve abajo en el centro («Te faltan 340 monedas»). Lo mismo que dice el botón, con
	-- palabras, para que un niño sepa qué le falta sin descifrar «Faltan 340».
	local notice = new("Frame", {
		Size = UDim2.new(1, -40, 0, 40),
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -12),
		BackgroundColor3 = C.ink,
		BackgroundTransparency = 0.08,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 20,
	}, frame)
	corner(notice, 17)
	stroke(notice, 2.5, C.gold)
	new("UISizeConstraint", { MaxSize = Vector2.new(380, 40) }, notice)
	local noticeText = label(notice, { Size = UDim2.new(1, -20, 1, -10), Position = UDim2.fromOffset(10, 5), TextXAlignment = Enum.TextXAlignment.Center, MaxTextSize = 18, Outline = false, ZIndex = 21 })
	local noticeId = 0
	local function say(text: string)
		noticeId += 1
		local mine = noticeId
		noticeText.Text = text
		notice.Visible = true
		task.delay(2.4, function()
			if noticeId == mine then
				notice.Visible = false
			end
		end)
	end

	---------------------------------------------------------------- comprar
	local paint: () -> () -- repinta lo que se ve, sin más
	-- El taladro siguiente: botón superior, tarjeta y móvil.
	local function buyDrill(button: GuiObject)
		local drill = state and Drills[state.drill + 1]
		if not drill then
			return
		elseif state.coins < drill.price then
			nope(button)
			say(lacking(drill.price - state.coins) .. " para comprarlo")
			return
		end
		CompraTaller.pide(callbacks.request, "Drill", drill.id, { precio = drill.price }, function()
			nope(button)
		end)
	end
	local function upgradeSeen(kind: string, cost: number)
		return { precio = cost, nivel = state.upgrades[kind] or 0 }
	end
	local function buyUpgrade(button: GuiObject, kind: string)
		local cost = state and state.upgradeCosts[kind]
		if not cost then
			callbacks.request("Upgrade", kind) -- al tope: no compra nada, el servidor contesta por qué
			return
		elseif state.coins < cost then
			nope(button)
			say(lacking(cost - state.coins) .. " para mejorar")
			return
		end
		CompraTaller.pide(callbacks.request, "Upgrade", kind, upgradeSeen(kind, cost), function()
			nope(button)
		end)
	end

	---------------------------------------------------------------- pestañas
	local pages: { [string]: Frame } = {}
	local tabs: { [string]: TextButton } = {}
	local currentTab = "Upgrade"
	local asked: string? = nil -- pestaña pedida con shop.open al abrir (gana a la de arranque)
	local scrollToNext: () -> ()
	local compactTab: ((string) -> ())? = nil -- lo pone la versión compacta
	local function paintGoal()
		if state then
			setGoal(if currentTab == "Buy" and Drills[state.drill + 1] then "Al cambiar, Potencia y Velocidad vuelven a cero" else doorText(state, true))
		end
	end
	local function selectTab(key: string)
		currentTab = key
		if compactTab then
			compactTab(key)
		end
		for name, page in pages do
			page.Visible = name == key
			tabs[name].BackgroundColor3 = if name == key then C.blue else C.card
			tabs[name].Position = UDim2.new(tabs[name].Position.X.Scale, tabs[name].Position.X.Offset, 0, if name == key then 66 else 68)
		end
		paintGoal()
		if key == "Buy" and frame.Visible then
			task.defer(scrollToNext)
		end
	end
	local function addTab(key: string, text: string, iconName: string, x: number)
		local b, l = juicyButton(full, { Size = UDim2.new(0.5, -22, 0, 46), Position = UDim2.new(x, if x == 0 then 16 else 6, 0, 68), BackgroundColor3 = C.card }, iconName, function()
			selectTab(key)
		end, 20)
		l.Text = text
		tabs[key] = b
		pages[key] = new("Frame", { Size = UDim2.new(1, -32, 0, PAGE_HEIGHT), Position = UDim2.fromOffset(16, PAGE_Y), BackgroundTransparency = 1, Visible = false }, full)
	end
	addTab("Upgrade", "MEJORAR TALADRO", "up", 0)
	addTab("Buy", "COMPRAR TALADROS", "drill", 0.5)

	---------------------------------------------------------------- página: mejorar
	local upgradePage = pages.Upgrade
	local current = new("Frame", { Size = UDim2.new(0, 210, 1, 0), BackgroundColor3 = C.card, BorderSizePixel = 0 }, upgradePage)
	plate(current, 14)
	label(current, { Size = UDim2.new(1, -20, 0, 16), Position = UDim2.fromOffset(10, 6), Text = "TU TALADRO", TextColor3 = C.dim, MaxTextSize = 14, Outline = false, TextXAlignment = Enum.TextXAlignment.Center })
	local currentHolder = new("Frame", { Size = UDim2.new(1, -20, 0, 80), Position = UDim2.fromOffset(10, 24), BackgroundTransparency = 1 }, current)
	local currentName = label(current, { Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, 106), TextXAlignment = Enum.TextXAlignment.Center, MaxTextSize = 20 })
	local powerStat = statLine(current, "up", 133)
	local speedStat = statLine(current, "clock", 163)
	local advice = label(current, { Name = "Consejo", Size = UDim2.new(1, -16, 0, 32), Position = UDim2.fromOffset(8, 193), Text = MAXIMO .. ": el taladro nuevo ya pica más", TextColor3 = C.kept, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, MaxTextSize = 13, Outline = false })
	local currentSpin: ((number) -> ())? = nil

	-- Atajo al taladro nuevo: lleva a la pestaña de comprar (allí se ve qué cambia y se paga).
	local nextButton, nextTitle = juicyButton(current, { Size = UDim2.new(1, -20, 0, 78), Position = UDim2.new(0, 10, 1, -84), BackgroundColor3 = C.blue }, nil, function()
		selectTab("Buy")
	end, 17)
	nextTitle.Size = UDim2.new(1, -28, 0, 26)
	nextTitle.Position = UDim2.fromOffset(14, 6)
	local nextSub = label(nextButton, { Size = UDim2.new(1, -28, 0, 18), Position = UDim2.fromOffset(14, 32), TextXAlignment = Enum.TextXAlignment.Center, MaxTextSize = 14, Outline = false, ZIndex = 2 })
	local nextFor = label(nextButton, { Name = "Destino", Size = UDim2.new(1, -12, 0, 17), Position = UDim2.fromOffset(6, 52), TextColor3 = C.soft, TextXAlignment = Enum.TextXAlignment.Center, MaxTextSize = 13, Outline = false, ZIndex = 2 })

	local upgradeRows = {}
	local kinds = {}
	for kind in Upgrades do
		table.insert(kinds, kind)
	end
	-- Primero las que se van con el taladro y luego las que se quedan (Upgrades[kind].keep).
	table.sort(kinds, function(a, b)
		local ka, kb = Upgrades[a].keep == true, Upgrades[b].keep == true
		if ka ~= kb then
			return kb
		end
		return Upgrades[a].order < Upgrades[b].order
	end)
	-- Con cinco mejoras (las Botas del modo parcelas) las filas se aprietan para caber en la página.
	local tight = #kinds > 4
	local rowHeight = if tight then 50 else 62
	local tileSize, tileY = if tight then 40 else 48, if tight then 5 else 7
	local rowY, group = 0, nil
	local soloTitle
	for _, kind in kinds do
		local keeps = Upgrades[kind].keep == true
		if group ~= keeps then
			rowY += if group == nil then 0 else 2
			group = keeps
			local title = label(upgradePage, { Name = if keeps then "Siempre" else "Solo", Size = UDim2.new(1, -230, 0, 18), Position = UDim2.fromOffset(228, rowY), Text = if keeps then SIEMPRE else SOLO, TextColor3 = if keeps then C.kept else C.soft, MaxTextSize = 14, Outline = false })
			if not keeps then
				soloTitle = title
			end
			rowY += 20
		end
		local info = UPGRADE_INFO[kind] or { icon = "up", effect = "", color = C.blue }
		local row = new("Frame", { Size = UDim2.new(1, -222, 0, rowHeight), Position = UDim2.fromOffset(222, rowY), BackgroundColor3 = C.card, BorderSizePixel = 0 }, upgradePage)
		rowY += rowHeight + 4
		plate(row, 14)
		local tile = new("Frame", { Size = UDim2.fromOffset(tileSize, tileSize), Position = UDim2.fromOffset(8, tileY), BackgroundColor3 = info.color, BorderSizePixel = 0 }, row)
		corner(tile, 12)
		stroke(tile, 2)
		Icons.new(tile, info.icon, { Size = UDim2.fromOffset(tileSize - 14, tileSize - 14), Position = UDim2.fromOffset(7, 7) })
		local textWidth = UDim2.new(1, -202, 0, if tight then 20 else 22)
		local title = label(row, { Size = textWidth, Position = UDim2.fromOffset(66, if tight then 2 else 4), MaxTextSize = 18 })
		local effect = label(row, { Size = UDim2.new(1, -202, 0, if tight then 14 else 16), Position = UDim2.fromOffset(66, if tight then 22 else 26), Text = info.effect, TextColor3 = C.dim, MaxTextSize = 13, Outline = false })
		local bar = new("Frame", { Size = UDim2.new(1, -202, 0, if tight then 7 else 10), Position = UDim2.fromOffset(66, if tight then 38 else 46), BackgroundColor3 = C.well, BorderSizePixel = 0 }, row)
		corner(bar, 5)
		local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = info.color, BorderSizePixel = 0 }, bar)
		corner(fill, 5)
		local buy, buyText, buyIcon
		buy, buyText, buyIcon = juicyButton(row, { Size = UDim2.fromOffset(122, math.min(BUTTON, rowHeight - 6)), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0) }, "coin", function()
			buyUpgrade(buy, kind)
		end, 20)
		upgradeRows[kind] = { title = title, effect = effect, fill = fill, buy = buy, buyText = buyText, buyIcon = buyIcon }
	end

	---------------------------------------------------------------- página: comprar
	local buyPage = pages.Buy

	-- Tarjeta del taladro siguiente: su broca girando, cuántos golpes te ahorra en una roca de verdad,
	-- cuánto llevas y un botón.
	local banner = new("Frame", { Name = "Siguiente", Size = UDim2.new(1, 0, 0, 104), BackgroundColor3 = C.card, BorderSizePixel = 0 }, buyPage)
	local bannerStroke = plate(banner, 14)
	local bannerTag = label(banner, { Size = UDim2.new(1, -300, 0, 15), Position = UDim2.fromOffset(116, 5), Text = "SIGUIENTE TALADRO", TextColor3 = C.gold, MaxTextSize = 13, Outline = false })
	local bannerName = label(banner, { Size = UDim2.new(1, -300, 0, 26), Position = UDim2.fromOffset(116, 19), Text = "", MaxTextSize = 23 })
	local bannerStage = new("Frame", { Name = "Escenario", Size = UDim2.fromOffset(100, 92), Position = UDim2.fromOffset(6, 6), BackgroundTransparency = 1 }, banner)
	local bannerShown, bannerSpin, bannerDrill = 0, nil, nil
	local bannerBars = SaltoBars.create(banner, { Size = UDim2.new(1, -300, 0, 54), Position = UDim2.fromOffset(116, 47) })
	local barBack = new("Frame", { Size = UDim2.fromOffset(160, 26), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 70), BackgroundColor3 = C.well, BorderSizePixel = 0 }, banner)
	corner(barBack, 13)
	stroke(barBack, 2)
	local barFill = new("Frame", { Size = UDim2.new(0, 0, 1, -6), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = C.blue, BorderSizePixel = 0 }, barBack)
	corner(barFill, 10)
	local barText = label(barBack, { Size = UDim2.new(1, -16, 1, -6), Position = UDim2.fromOffset(8, 3), TextXAlignment = Enum.TextXAlignment.Center, MaxTextSize = 15, Outline = true, ZIndex = 3 })
	local bannerBuy, bannerBuyText
	bannerBuy, bannerBuyText = juicyButton(banner, { Size = UDim2.fromOffset(160, BUTTON), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 9) }, "coin", function()
		buyDrill(bannerBuy)
	end, 20)

	local list = new("ScrollingFrame", {
		Position = UDim2.fromOffset(0, 112),
		Size = UDim2.new(1, 0, 1, -112),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 8,
		VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
		ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		CanvasSize = UDim2.new(),
	}, buyPage)
	local gridLayout = new("UIGridLayout", { CellSize = UDim2.fromOffset(CELL.X, CELL.Y), CellPadding = UDim2.fromOffset(GAP, GAP), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	new("UIPadding", { PaddingTop = UDim.new(0, 3), PaddingLeft = UDim.new(0, 3), PaddingBottom = UDim.new(0, 6) }, list)

	local cards = {}
	for _, drill in Drills do
		local card = new("Frame", { BackgroundColor3 = C.card, BorderSizePixel = 0, LayoutOrder = drill.id }, list)
		local cardStroke = plate(card, 14)
		local _, spin = showcase(card, drill, { Size = UDim2.new(1, -12, 0, 96), Position = UDim2.fromOffset(6, 6) })
		table.insert(spinners, spin)
		label(card, { Size = UDim2.new(1, -12, 0, 22), Position = UDim2.fromOffset(6, 106), Text = drill.name, TextXAlignment = Enum.TextXAlignment.Center, MaxTextSize = 18 })
		local stat = new("Frame", { Size = UDim2.new(1, -12, 0, 22), Position = UDim2.fromOffset(6, 130), BackgroundColor3 = C.well, BorderSizePixel = 0 }, card)
		corner(stat, 8)
		Icons.new(stat, "up", { Size = UDim2.fromOffset(18, 18), Position = UDim2.fromOffset(6, 2) })
		label(stat, { Size = UDim2.new(1, -34, 1, -6), Position = UDim2.fromOffset(28, 3), Text = "Potencia " .. NumberFormat(drill.power, true), MaxTextSize = 14, Outline = false })
		local badge = new("Frame", { Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(10, 10), BackgroundColor3 = C.cardLight, BorderSizePixel = 0, ZIndex = 3, Visible = false }, card)
		stroke(badge, 2)
		Icons.new(badge, "lock", { Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(3, 3), ZIndex = 4 })
		-- Etiqueta del taladro que toca comprar.
		local ribbon = new("Frame", { Size = UDim2.fromOffset(98, 22), AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -10, 0, 10), BackgroundColor3 = C.gold, BorderSizePixel = 0, ZIndex = 3, Visible = false }, card)
		corner(ribbon, 8)
		stroke(ribbon, 2)
		label(ribbon, { Size = UDim2.new(1, -8, 1, -6), Position = UDim2.fromOffset(4, 3), Text = "SIGUIENTE", TextColor3 = C.ink, TextXAlignment = Enum.TextXAlignment.Center, MaxTextSize = 14, Outline = false, ZIndex = 4 })
		local buy, buyText, buyIcon
		-- El primer TextButton de la tarjeta es este: el tutorial lo busca para señalarlo.
		buy, buyText, buyIcon = juicyButton(card, { Size = UDim2.new(1, -12, 0, 44), Position = UDim2.new(0, 6, 1, -50) }, "coin", function()
			if not state then
				return
			end
			if drill.id == state.drill + 1 then
				buyDrill(buy)
			elseif drill.id > state.drill + 1 then
				nope(buy)
				say("Antes toca comprar: " .. Drills[state.drill + 1].name)
			end
		end, 20)
		cards[drill.id] = { card = card, stroke = cardStroke, badge = badge, ribbon = ribbon, buy = buy, buyText = buyText, buyIcon = buyIcon }
	end

	---------------------------------------------------------------- versión compacta (móvil)
	-- A tamaño real (sin UIScale): todo botón que se toca mide 44 o más de verdad. Llena la
	-- pantalla y cada pestaña es una lista que se desplaza. Dos colocaciones según el ancho:
	--   estrecha (vertical, ~317): cabecera con título, monedas y X, y debajo las pestañas;
	--     cada mejora en dos líneas (datos arriba, botón a todo lo ancho abajo).
	--   ancha (apaisado, 568 x 260): pestañas, monedas y X en una sola barra; cada mejora en
	--     una línea con el botón a la derecha; el taladro siguiente, en horizontal.
	-- Sin modelos 3D en las listas (móviles modestos): solo el del taladro siguiente.
	local compact = {}
	do
		local root = new("Frame", { Name = "Compacta", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false }, frame)
		new("UIPadding", { PaddingTop = UDim.new(0, COMPACT_PAD), PaddingBottom = UDim.new(0, COMPACT_PAD), PaddingLeft = UDim.new(0, COMPACT_PAD), PaddingRight = UDim.new(0, COMPACT_PAD) }, root)
		compact.root = root

		local titleBox = new("Frame", { Name = "Titulo", BackgroundTransparency = 1, Size = UDim2.fromOffset(100, COMPACT_BAR) }, root)
		local titleIcon = Icons.new(titleBox, "drill", { Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(0, 6) })
		local titleText = label(titleBox, { Name = "Texto", Size = UDim2.new(1, -67, 0, 26), Position = UDim2.fromOffset(42, 9), Text = "TALADROS", MaxTextSize = 22 })
		Filigrana.cabecera(titleBox, titleIcon, titleText, 0.29)
		local wallet2 = new("Frame", { Name = "Monedas", Size = UDim2.fromOffset(120, 40), BackgroundColor3 = C.well, BorderSizePixel = 0 }, root)
		corner(wallet2, 20)
		stroke(wallet2, 2.5)
		local wallet2Icon = Icons.new(wallet2, "coin", { Size = UDim2.fromOffset(28, 28), Position = UDim2.fromOffset(6, 6) })
		compact.wallet = label(wallet2, { Size = UDim2.new(1, -46, 1, -12), Position = UDim2.fromOffset(38, 6), TextColor3 = C.gold, MaxTextSize = 21, Text = "0" })
		Filigrana.dial(wallet2, wallet2Icon, compact.wallet, "r5", 0.28)
		local closeButton, closeLabel = juicyButton(root, { Name = "CerrarCompacta", Size = UDim2.fromOffset(COMPACT_BAR, COMPACT_BAR), BackgroundColor3 = C.red }, nil, function()
			Motion.exit(frame)
		end, 26)
		closeLabel.Text = "X"
		compact.close = closeButton

		local tabButtons: { [string]: TextButton } = {}
		local pageFrames: { [string]: Frame } = {}
		local lists: { [string]: ScrollingFrame } = {}
		local function addCompactTab(key: string, text: string, iconName: string)
			local b, l = juicyButton(root, { Size = UDim2.fromOffset(140, COMPACT_BAR), BackgroundColor3 = C.card }, iconName, function()
				selectTab(key)
			end, 20)
			l.Text = text
			tabButtons[key] = b
			-- Cada lista va dentro de su página: el tutorial mira si la página de la lista se ve.
			local page = new("Frame", { Name = "Pagina" .. key, BackgroundTransparency = 1, Visible = false }, root)
			local scroll = new("ScrollingFrame", {
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				ScrollBarThickness = 6,
				ScrollBarImageColor3 = C.dim,
				VerticalScrollBarInset = Enum.ScrollBarInset.ScrollBar,
				ElasticBehavior = Enum.ElasticBehavior.WhenScrollable,
				ScrollingDirection = Enum.ScrollingDirection.Y,
				AutomaticCanvasSize = Enum.AutomaticSize.Y,
				CanvasSize = UDim2.new(),
			}, page)
			new("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }, scroll)
			new("UIPadding", { PaddingBottom = UDim.new(0, 8) }, scroll)
			pageFrames[key] = page
			lists[key] = scroll
		end
		addCompactTab("Upgrade", "MEJORAR", "up")
		addCompactTab("Buy", "COMPRAR", "drill")
		compact.tabs = tabButtons
		compact.lists = lists
		compactTab = function(key: string)
			for name, page in pageFrames do
				page.Visible = name == key
				tabButtons[name].BackgroundColor3 = if name == key then C.blue else C.card
			end
		end

		local function box(parent: Instance, height: number, order: number): Frame
			local f = new("Frame", { Size = UDim2.new(1, 0, 0, height), BackgroundColor3 = C.card, BorderSizePixel = 0, LayoutOrder = order }, parent)
			plate(f, 12)
			return f
		end

		-- MEJORAR: tu taladro, las cuatro mejoras y el atajo al taladro nuevo.
		local upList = lists.Upgrade
		local mine = box(upList, 52, 0)
		mine.Name = "Mio"
		compact.mineName = label(mine, { Size = UDim2.new(1, -16, 0, 24), Position = UDim2.fromOffset(8, 4), MaxTextSize = 20 })
		compact.mineStats = label(mine, { Size = UDim2.new(1, -16, 0, 18), Position = UDim2.fromOffset(8, 29), TextColor3 = C.dim, MaxTextSize = 15, Outline = false })
		compact.goal = label(mine, { Name = "Meta", Size = UDim2.new(1, -16, 0, 18), Position = UDim2.fromOffset(8, 29), TextColor3 = C.soft, MaxTextSize = 15, Outline = false, TextWrapped = true, Visible = false })
		-- Un cartel encabeza cada grupo, como en la completa.
		local function heading(name: string, text: string, order: number, color: Color3): TextLabel
			return label(upList, { Name = name, Size = UDim2.new(1, -8, 0, 20), Text = text, TextColor3 = color, MaxTextSize = 14, Outline = false, TextWrapped = true, LayoutOrder = order })
		end
		compact.solo = heading("Solo", SOLO .. ". " .. MAXIMO .. ".", 1, C.soft)
		compact.rows = {}
		local order, kept = 1, false
		for _, kind in kinds do
			order += 1
			if Upgrades[kind].keep and not kept then
				kept = true
				compact.siempre = heading("Siempre", SIEMPRE, order, C.kept)
				order += 1
			end
			local info = UPGRADE_INFO[kind] or { icon = "up", effect = "", color = C.blue }
			local row = box(upList, 64, order)
			local tile = new("Frame", { Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(8, 10), BackgroundColor3 = info.color, BorderSizePixel = 0 }, row)
			corner(tile, 10)
			stroke(tile, 2)
			Icons.new(tile, info.icon, { Size = UDim2.fromOffset(32, 32), Position = UDim2.fromOffset(6, 6) })
			local title = label(row, { Size = UDim2.new(1, -68, 0, 24), Position = UDim2.fromOffset(60, 8), MaxTextSize = 20 })
			local sub = label(row, { Size = UDim2.new(1, -68, 0, 18), Position = UDim2.fromOffset(60, 34), TextColor3 = C.dim, MaxTextSize = 16, Outline = false })
			local buy, buyText, buyIcon
			buy, buyText, buyIcon = juicyButton(row, { Size = UDim2.fromOffset(116, 48), Position = UDim2.fromOffset(0, 0) }, "coin", function()
				buyUpgrade(buy, kind)
			end, 20)
			compact.rows[kind] = { row = row, title = title, sub = sub, buy = buy, buyText = buyText, buyIcon = buyIcon }
		end
		local shortcut, shortcutTitle = juicyButton(upList, { Size = UDim2.new(1, 0, 0, 60), BackgroundColor3 = C.blue, LayoutOrder = 20 }, nil, function()
			selectTab("Buy")
		end, 18)
		shortcutTitle.Size = UDim2.new(1, -28, 0, 26)
		shortcutTitle.Position = UDim2.fromOffset(14, 7)
		compact.shortcut = shortcut
		compact.shortcutTitle = shortcutTitle
		compact.shortcutSub = label(shortcut, { Size = UDim2.new(1, -28, 0, 20), Position = UDim2.fromOffset(14, 33), TextXAlignment = Enum.TextXAlignment.Center, MaxTextSize = 16, Outline = false, ZIndex = 2 })
		local upNote = label(upList, { Size = UDim2.new(1, -8, 0, 40), Text = "El taladro nuevo, sin mejoras, ya pica más que este al máximo.", TextColor3 = C.dim, MaxTextSize = 14, Outline = false, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 21 })
		upNote.Name = "Nota"
		compact.note = upNote

		-- COMPRAR: el taladro siguiente bien grande y debajo la lista de todos.
		local buyList = lists.Buy
		local card = box(buyList, 204, 1)
		card.Name = "Siguiente"
		compact.card = card
		compact.cardStroke = card:FindFirstChildOfClass("UIStroke")
		compact.stage = new("Frame", { Name = "Escenario", Size = UDim2.fromOffset(72, 72), Position = UDim2.fromOffset(8, 8), BackgroundTransparency = 1 }, card)
		compact.cardTag = label(card, { Size = UDim2.new(1, -96, 0, 16), Position = UDim2.fromOffset(88, 8), Text = "SIGUIENTE TALADRO", TextColor3 = C.gold, MaxTextSize = 14, Outline = false })
		compact.cardName = label(card, { Size = UDim2.new(1, -96, 0, 28), Position = UDim2.fromOffset(88, 26), MaxTextSize = 24 })
		compact.cardPower = label(card, { Size = UDim2.new(1, -96, 0, 18), Position = UDim2.fromOffset(88, 56), TextColor3 = C.dim, MaxTextSize = 16, Outline = false })
		local bar = new("Frame", { Name = "Barra", Size = UDim2.new(1, -16, 0, 26), Position = UDim2.fromOffset(8, 88), BackgroundColor3 = C.well, BorderSizePixel = 0 }, card)
		corner(bar, 13)
		stroke(bar, 2)
		compact.bar = bar
		compact.barFill = new("Frame", { Size = UDim2.new(0, 0, 1, -6), Position = UDim2.fromOffset(3, 3), BackgroundColor3 = C.blue, BorderSizePixel = 0 }, bar)
		corner(compact.barFill, 10)
		compact.barText = label(bar, { Size = UDim2.new(1, -16, 1, -6), Position = UDim2.fromOffset(8, 3), TextXAlignment = Enum.TextXAlignment.Center, MaxTextSize = 16, ZIndex = 3 })
		compact.bars = SaltoBars.create(card, { Size = UDim2.new(1, -16, 0, 54), Position = UDim2.fromOffset(8, 88) })
		compact.hint = label(card, { Name = "Aviso", Size = UDim2.new(1, -16, 0, 20), Position = UDim2.fromOffset(8, 118), TextXAlignment = Enum.TextXAlignment.Center, MaxTextSize = 17, Outline = false })
		local cardBuy, cardBuyText
		cardBuy, cardBuyText = juicyButton(card, { Name = "Comprar", Size = UDim2.new(1, -16, 0, BUTTON), Position = UDim2.fromOffset(8, 144) }, "coin", function()
			buyDrill(cardBuy)
		end, 22)
		compact.cardBuy = cardBuy
		compact.cardBuyText = cardBuyText
		local buyNote = label(buyList, { Size = UDim2.new(1, -8, 0, 40), Text = "Al cambiar de taladro, Potencia y Velocidad vuelven a cero. Lo demás se queda.", TextColor3 = C.dim, MaxTextSize = 14, Outline = false, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Center, LayoutOrder = 2 })
		buyNote.Name = "Nota"

		compact.drills = {}
		for _, drill in Drills do
			local row = box(buyList, 52, 10 + drill.id)
			local name = label(row, { Size = UDim2.new(1, -128, 0, 24), Position = UDim2.fromOffset(10, 4), Text = drill.name, MaxTextSize = 19 })
			label(row, { Size = UDim2.new(1, -128, 0, 18), Position = UDim2.fromOffset(10, 29), Text = "Potencia " .. NumberFormat(drill.power, true), TextColor3 = C.dim, MaxTextSize = 15, Outline = false })
			local tag = new("Frame", { Name = "Estado", Size = UDim2.fromOffset(108, 36), AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -8, 0.5, 0), BackgroundColor3 = C.grey, BorderSizePixel = 0 }, row)
			corner(tag, 10)
			stroke(tag, 2)
			Filigrana.accion(tag, 0.36)
			local tagText = label(tag, { Size = UDim2.new(1, -20, 1, -10), Position = UDim2.fromOffset(10, 5), ZIndex = 2, TextXAlignment = Enum.TextXAlignment.Center, MaxTextSize = 17 })
			compact.drills[drill.id] = { row = row, name = name, stroke = row:FindFirstChildOfClass("UIStroke"), tag = tag, tagText = tagText }
		end

		-- Tu taladro y lo que pide la puerta: en dos líneas si hay ancho; si no, una debajo de otra. También decide
		-- cuánto ocupa el primer cartel. Cambia con la pantalla y con lo que toque decir.
		local content = 0
		function compact.arrangeGoal(width: number?)
			content = width or content
			if content <= 0 or not state then
				return
			end
			local wide = content >= 420
			local text = doorText(state, wide and content < 530)
			compact.goal.Visible = text ~= nil
			compact.goal.Text = text or ""
			if wide then
				compact.mineName.Size = UDim2.new(0.5, -12, 0, 24)
				compact.mineStats.Size = UDim2.new(0.5, -12, 0, 24)
				compact.mineStats.Position = UDim2.new(0.5, 4, 0, 4)
				compact.mineStats.TextXAlignment = Enum.TextXAlignment.Right
				compact.goal.Size = UDim2.new(1, -16, 0, 18)
				compact.goal.Position = UDim2.fromOffset(8, 30)
				mine.Size = UDim2.new(1, 0, 0, if text then 52 else 32)
			else
				compact.mineName.Size = UDim2.new(1, -16, 0, 24)
				compact.mineStats.Size = UDim2.new(1, -16, 0, 18)
				compact.mineStats.Position = UDim2.fromOffset(8, 29)
				compact.mineStats.TextXAlignment = Enum.TextXAlignment.Left
				compact.goal.Size = UDim2.new(1, -16, 0, 36)
				compact.goal.Position = UDim2.fromOffset(8, 50)
				mine.Size = UDim2.new(1, 0, 0, if text then 92 else 52)
			end
			local last = Drills[state.drill + 1] == nil
			compact.solo.Text = if last then ULTIMO else SOLO .. ". " .. MAXIMO .. "."
			compact.solo.Size = UDim2.new(1, -8, 0, if last or content >= 530 then 20 else 36)
			compact.note.Visible = not last
		end

		-- Coloca la cabecera, las pestañas y las filas según el espacio libre (en píxeles reales).
		function compact.arrange(space: Vector2)
			local inner = space.X - COMPACT_MARGIN * 2 - COMPACT_PAD * 2
			local content = inner - 6 -- barra de desplazamiento
			local wideBar = inner >= 440 -- con 480 de pantalla, dos filas de cabecera dejaban la lista en 104 de alto
			local top
			if wideBar then
				-- [MEJORAR][COMPRAR][monedas] ............ [X]
				titleBox.Visible = false
				local tab = math.min(170, math.floor((inner - COMPACT_BAR - 8 - 130 - 16) / 2))
				tabButtons.Upgrade.Position = UDim2.fromOffset(0, 0)
				tabButtons.Upgrade.Size = UDim2.fromOffset(tab, COMPACT_BAR)
				tabButtons.Buy.Position = UDim2.fromOffset(tab + 8, 0)
				tabButtons.Buy.Size = UDim2.fromOffset(tab, COMPACT_BAR)
				wallet2.Position = UDim2.fromOffset(tab * 2 + 16, 4)
				wallet2.Size = UDim2.fromOffset(math.max(110, inner - COMPACT_BAR - 8 - (tab * 2 + 16)), 40)
				top = COMPACT_BAR + 8
			else
				-- [taladro TALADROS][monedas][X]
				-- [   MEJORAR   ][   COMPRAR   ]
				titleBox.Visible = true
				local purse = if inner < 325 then 100 else 120 -- en los móviles más estrechos, sitio para el título
				titleBox.Size = UDim2.fromOffset(math.max(60, inner - COMPACT_BAR - 8 - purse - 8), COMPACT_BAR)
				titleBox.Position = UDim2.fromOffset(0, 0)
				wallet2.Size = UDim2.fromOffset(purse, 40)
				wallet2.Position = UDim2.new(1, -(COMPACT_BAR + 8 + purse), 0, 4)
				local tab = math.floor((inner - 8) / 2)
				tabButtons.Upgrade.Position = UDim2.fromOffset(0, COMPACT_BAR + 8)
				tabButtons.Upgrade.Size = UDim2.fromOffset(tab, COMPACT_BAR)
				tabButtons.Buy.Position = UDim2.fromOffset(tab + 8, COMPACT_BAR + 8)
				tabButtons.Buy.Size = UDim2.fromOffset(tab, COMPACT_BAR)
				top = (COMPACT_BAR + 8) * 2
			end
			closeButton.Position = UDim2.new(1, -COMPACT_BAR, 0, 0)
			for _, page in pageFrames do
				page.Position = UDim2.fromOffset(0, top)
				page.Size = UDim2.new(1, 0, 1, -top)
			end

			compact.arrangeGoal(content)

			-- Mejoras: en una línea si cabe el botón al lado; si no, el botón debajo, a lo ancho.
			local wideRows = content >= 420
			for _, r in compact.rows do
				if wideRows then
					r.row.Size = UDim2.new(1, 0, 0, 64)
					r.title.Size = UDim2.new(1, -(68 + 116 + 8), 0, 24)
					r.sub.Size = UDim2.new(1, -(68 + 116 + 8), 0, 18)
					r.buy.AnchorPoint = Vector2.new(1, 0.5)
					r.buy.Position = UDim2.new(1, -8, 0.5, 0)
					r.buy.Size = UDim2.fromOffset(116, 48)
				else
					r.row.Size = UDim2.new(1, 0, 0, 120)
					r.title.Size = UDim2.new(1, -68, 0, 24)
					r.sub.Size = UDim2.new(1, -68, 0, 18)
					r.buy.AnchorPoint = Vector2.new(0, 0)
					r.buy.Position = UDim2.fromOffset(8, 62)
					r.buy.Size = UDim2.new(1, -16, 0, 50)
				end
			end

			-- Taladro siguiente: en horizontal si hay ancho; si no, en columna.
			if content >= 420 then
				card.Size = UDim2.new(1, 0, 0, 180)
				compact.bars.frame.Position = UDim2.fromOffset(104, 122)
				compact.bars.frame.Size = UDim2.new(1, -(104 + 12), 0, 54)
				compact.stage.Size = UDim2.fromOffset(88, 88)
				compact.stage.Position = UDim2.fromOffset(8, 18)
				local info = 104
				local right = 168 + 8
				compact.cardTag.Position = UDim2.fromOffset(info, 8)
				compact.cardTag.Size = UDim2.new(1, -(info + right), 0, 16)
				compact.cardName.Position = UDim2.fromOffset(info, 24)
				compact.cardName.Size = UDim2.new(1, -(info + right), 0, 28)
				compact.cardPower.Position = UDim2.fromOffset(info, 52)
				compact.cardPower.Size = UDim2.new(1, -(info + right), 0, 18)
				bar.Position = UDim2.fromOffset(info, 72)
				bar.Size = UDim2.new(1, -(info + right), 0, 24)
				compact.hint.Position = UDim2.fromOffset(info, 98)
				compact.hint.Size = UDim2.new(1, -(info + right), 0, 20)
				compact.hint.TextXAlignment = Enum.TextXAlignment.Left
				cardBuy.AnchorPoint = Vector2.new(1, 0.5)
				cardBuy.Position = UDim2.new(1, -8, 0.5, 0)
				cardBuy.Size = UDim2.fromOffset(168, BUTTON + 8)
			else
				-- (aire alrededor de COMPRAR: el aro del tutorial no pisa los textos de encima y debajo)
				card.Size = UDim2.new(1, 0, 0, 284)
				compact.bars.frame.Position = UDim2.fromOffset(12, 222)
				compact.bars.frame.Size = UDim2.new(1, -24, 0, 54)
				compact.stage.Size = UDim2.fromOffset(72, 72)
				compact.stage.Position = UDim2.fromOffset(8, 8)
				compact.cardTag.Position = UDim2.fromOffset(88, 8)
				compact.cardTag.Size = UDim2.new(1, -96, 0, 16)
				compact.cardName.Position = UDim2.fromOffset(88, 26)
				compact.cardName.Size = UDim2.new(1, -96, 0, 28)
				compact.cardPower.Position = UDim2.fromOffset(88, 56)
				compact.cardPower.Size = UDim2.new(1, -96, 0, 18)
				bar.Position = UDim2.fromOffset(8, 88)
				bar.Size = UDim2.new(1, -16, 0, 26)
				compact.hint.Position = UDim2.fromOffset(8, 120)
				compact.hint.Size = UDim2.new(1, -16, 0, 20)
				compact.hint.TextXAlignment = Enum.TextXAlignment.Center
				cardBuy.AnchorPoint = Vector2.new(0, 0)
				cardBuy.Position = UDim2.fromOffset(8, 153)
				cardBuy.Size = UDim2.new(1, -16, 0, BUTTON + 4)
			end
		end
	end

	-- Desplaza la cuadrícula hasta el taladro que toca (o el último, si ya los tienes todos).
	-- En la compacta el taladro siguiente va arriba del todo: basta con volver al principio.
	local compactMode = false
	-- Quien pide «Mejorar» al abrir (el puesto de la Mochila y la guía) viene por la Mochila, que en móvil queda bajo
	-- el borde: la lista baja hasta ella. Con las medidas puestas, no las del dibujo, que aún no está hecho.
	local function scrollToBag()
		local target = compact.rows.Backpack
		if not (compactMode and frame.Visible and currentTab == "Upgrade" and target) then
			return
		end
		local y = 0
		for _, item in compact.lists.Upgrade:GetChildren() do
			if item:IsA("GuiObject") and item.Visible and item.LayoutOrder < target.row.LayoutOrder then
				y += item.Size.Y.Offset + 8
			end
		end
		compact.lists.Upgrade.CanvasPosition = Vector2.new(0, math.max(y - 28, 0)) -- 28: su cartel también se ve
	end
	scrollToNext = function()
		if not state or not frame.Visible then
			return
		end
		if compactMode then
			if currentTab == "Buy" then
				scrolledFor = state.drill
				compact.lists.Buy.CanvasPosition = Vector2.zero
			end
			return
		end
		if not pages.Buy.Visible then
			return
		end
		scrolledFor = state.drill
		local id = math.min(state.drill + 1, #Drills)
		local columns = gridLayout.AbsoluteCellCount.X
		if columns < 1 then
			columns = COLUMNS
		end
		local row = math.floor((id - 1) / columns)
		list.CanvasPosition = Vector2.new(0, row * (CELL.Y + GAP))
	end

	---------------------------------------------------------------- lógica
	local function setButton(parts, text: string, color: Color3, iconName: string?)
		parts.buyText.Text = text
		parts.buy.BackgroundColor3 = color
		parts.buyIcon.Visible = iconName ~= nil -- Filigrana.conjunto vuelve a centrar lo que quede
	end

	-- Qué da la mejora. La Mochila, con su cuenta hecha («Caben 25 → 35»): josemi no veía que esta
	-- fila era la que daba más sitio.
	local function effectText(kind: string): string
		local info = UPGRADE_INFO[kind]
		if kind == "Backpack" and state.backpackCapacity then
			local now = NumberFormat(state.backpackCapacity)
			return if state.backpackNext then "Caben " .. now .. "  →  " .. NumberFormat(state.backpackNext) else "Caben " .. now
		end
		return if info then info.effect else ""
	end

	-- Lo que dice cada mejora (lo comparten las dos versiones).
	local function upgradeView(kind: string)
		local up = Upgrades[kind]
		local level = state.upgrades[kind] or 0
		local cost = state.upgradeCosts[kind]
		local cap = (state.upgradeCaps and state.upgradeCaps[kind]) or Formulas.upgradeCap(state, kind)
		local view = { level = level, cap = cap, title = string.format("%s  ·  Nv. %d/%d", up.name, level, cap) }
		view.effect = effectText(kind)
		if not cost then
			view.button, view.color, view.icon = if level < up.maxLevel then "Otro taladro" else "MÁXIMO", C.grey, nil
			view.sub = if level < up.maxLevel then "Sube más con un taladro nuevo" else "Al máximo"
		elseif CompraTaller.pidiendo("Upgrade", kind, upgradeSeen(kind, cost)) then
			view.button, view.color, view.icon = CompraTaller.ESPERA, C.grey, nil
			view.sub = view.effect
		elseif state.coins >= cost then
			-- Una sola acción verde: lo que puedes pagar ya. Si no, cuánto te falta.
			view.button, view.color, view.icon = NumberFormat(cost), C.green, "coin"
			view.sub = view.effect
		else
			-- Sin la moneda: con ella, «Faltan 403.77K» se quedaba en letra de 8.
			view.button, view.color, view.icon, view.lacks = "Faltan " .. NumberFormat(cost - state.coins), C.grey, nil, true
			view.sub = "Precio " .. NumberFormat(cost) .. (if view.effect ~= "" then "  ·  " .. view.effect else "")
		end
		return view
	end

	-- Lo que dice el taladro siguiente.
	local function nextView()
		local upcoming = Drills[state.drill + 1]
		if not upcoming then
			return nil
		end
		local missing = upcoming.price - state.coins
		local ready = missing <= 0
		local waiting = CompraTaller.pidiendo("Drill", upcoming.id, { precio = upcoming.price })
		return {
			drill = upcoming,
			missing = missing,
			ready = ready,
			waiting = waiting,
			ratio = math.clamp(state.coins / upcoming.price, 0, 1),
			bar = NumberFormat(state.coins) .. " / " .. NumberFormat(upcoming.price),
			button = if waiting then CompraTaller.ESPERA elseif ready then "COMPRAR " .. NumberFormat(upcoming.price) else "Faltan " .. NumberFormat(missing),
			color = if ready and not waiting then C.green else C.grey,
			hint = if ready then "¡Ya puedes comprarlo!" else lacking(missing),
		}
	end

	local function renderFull()
		walletText.Text = NumberFormat(state.coins)

		-- Taladro actual (se reconstruye el modelo solo cuando cambia).
		if shownDrill ~= state.drill then
			shownDrill = state.drill
			currentHolder:ClearAllChildren()
			local _, spin = showcase(currentHolder, Drills[state.drill], { Size = UDim2.fromScale(1, 1) })
			currentSpin = spin
		end
		paintGoal()
		currentName.Text = state.drillName
		powerStat.Text = "Potencia " .. NumberFormat(state.power, true)
		speedStat.Text = string.format("%.2f golpes/s", state.hitsPerSecond)

		for kind, row in upgradeRows do
			local view = upgradeView(kind)
			if row.shownLevel ~= view.level or row.shownCap ~= view.cap then
				row.shownCap = view.cap
				row.title.Text = view.title
				row.shownLevel = view.level
				TweenService:Create(row.fill, TweenInfo.new(0.25), { Size = UDim2.fromScale(math.min(view.level / view.cap, 1), 1) }):Play()
			end
			if row.effect.Text ~= view.effect then
				row.effect.Text = view.effect
				row.effect.TextColor3 = if kind == "Backpack" then C.text else C.dim
			end
			setButton(row, view.button, view.color, view.icon)
		end

		-- El taladro que toca: atajo en «Mejorar» y tarjeta grande en «Comprar».
		local nextOne = nextView()
		advice.Visible = nextOne ~= nil
		soloTitle.Text = if nextOne then SOLO else ULTIMO
		if nextOne then
			local use = purpose(state)
			nextButton.Visible = true
			nextFor.Text = use or ""
			nextButton.BackgroundColor3 = if nextOne.ready then C.green else C.blue
			nextTitle.Text = if nextOne.ready then "¡TALADRO NUEVO!" else "TALADRO NUEVO"
			nextSub.Text = if nextOne.ready then "Ya puedes comprarlo" else lacking(nextOne.missing)
			nextSub.TextColor3 = if nextOne.ready then C.text else C.dim

			bannerTag.Text = "Siguiente taladro" .. (if use then "  ·  " .. string.lower(string.sub(use, 1, 1)) .. string.sub(use, 2) else "")
			bannerName.Text = nextOne.drill.name
			bannerBars.set(state.leap)
			if bannerShown ~= nextOne.drill.id then
				bannerShown = nextOne.drill.id
				bannerStage:ClearAllChildren()
				local _, spin, drillSpin = showcase(bannerStage, nextOne.drill, { Size = UDim2.fromScale(1, 1) })
				bannerSpin, bannerDrill = spin, drillSpin
			end
			barBack.Visible = true
			bannerBuy.Visible = true
			barFill.Size = UDim2.new(nextOne.ratio, -6, 1, -6)
			barFill.BackgroundColor3 = if nextOne.ready then C.green else C.blue
			barFill.Visible = state.coins > 0
			barText.Text = nextOne.bar
			bannerStroke.Color = if nextOne.ready then C.green else C.edge
			bannerBuyText.Text = nextOne.button
			bannerBuy.BackgroundColor3 = nextOne.color
		else
			nextButton.Visible = false
			bannerTag.Text = "¡TALADRO MÁXIMO!"
			bannerName.Text = state.drillName
			bannerBars.set(nil)
			barBack.Visible = false
			bannerBuy.Visible = false
			bannerStroke.Color = C.gold
		end

		for id, parts in cards do
			local drill = Drills[id]
			local isNext = id == state.drill + 1
			parts.badge.Visible = id > state.drill + 1
			parts.ribbon.Visible = isNext
			parts.stroke.Color = if id == state.drill then C.gold elseif isNext then C.orange else C.edge
			parts.stroke.Thickness = if isNext then 3.5 else 2
			parts.card.BackgroundColor3 = if id == state.drill or isNext then C.cardLight else C.card
			if id == state.drill then
				setButton(parts, "EQUIPADO", C.blue, nil)
			elseif id < state.drill then
				setButton(parts, "SUPERADO", C.grey, nil)
			elseif isNext then
				if nextOne and nextOne.waiting then
					setButton(parts, CompraTaller.ESPERA, C.grey, nil)
				elseif state.coins >= drill.price then
					setButton(parts, NumberFormat(drill.price), C.green, "Coin")
				else
					setButton(parts, "Faltan " .. NumberFormat(drill.price - state.coins), C.grey, "Coin")
				end
			else
				setButton(parts, "BLOQUEADO", C.grey, nil)
			end
		end
	end

	local compactShown = 0 -- taladro siguiente cuyo modelo hay en la tarjeta compacta
	local compactSpin: ((number) -> ())? = nil
	local compactDrill: ((number) -> ())? = nil
	local function renderCompact()
		compact.wallet.Text = NumberFormat(state.coins)
		compact.arrangeGoal()
		compact.mineName.Text = state.drillName
		compact.mineStats.Text = "Potencia " .. NumberFormat(state.power, true) .. "  ·  " .. string.format("%.2f golpes/s", state.hitsPerSecond)
		for kind, r in compact.rows do
			local view = upgradeView(kind)
			r.title.Text = view.title
			r.sub.Text = view.sub
			r.sub.TextColor3 = if view.lacks then C.gold else C.dim
			setButton(r, view.button, view.color, view.icon)
		end

		local nextOne = nextView()
		compact.shortcut.Visible = nextOne ~= nil
		compact.bar.Visible = nextOne ~= nil
		compact.cardBuy.Visible = nextOne ~= nil
		if nextOne then
			compact.shortcut.BackgroundColor3 = if nextOne.ready then C.green else C.blue
			compact.shortcutTitle.Text = (if nextOne.ready then "¡TALADRO NUEVO!" else "TALADRO NUEVO") .. "  >"
			compact.shortcutSub.Text = if nextOne.ready then "Ya puedes comprarlo" else lacking(nextOne.missing)
			compact.cardTag.Text = purpose(state) or "SIGUIENTE TALADRO"
			compact.cardName.Text = nextOne.drill.name
			compact.cardPower.Text = "Potencia " .. NumberFormat(nextOne.drill.power, true) .. " (ahora " .. NumberFormat(Drills[state.drill].power, true) .. ")"
			compact.bars.set(state.leap)
			compact.barFill.Size = UDim2.new(nextOne.ratio, -6, 1, -6)
			compact.barFill.Visible = state.coins > 0
			compact.barFill.BackgroundColor3 = if nextOne.ready then C.green else C.blue
			compact.barText.Text = nextOne.bar
			compact.hint.Text = nextOne.hint
			compact.hint.TextColor3 = if nextOne.ready then C.green else C.gold
			compact.cardBuyText.Text = nextOne.button
			compact.cardBuy.BackgroundColor3 = nextOne.color
			compact.cardStroke.Color = if nextOne.ready then C.green else C.orange
			if compactShown ~= nextOne.drill.id then
				compactShown = nextOne.drill.id
				compact.stage:ClearAllChildren()
				local _, spin, drillSpin = showcase(compact.stage, nextOne.drill, { Size = UDim2.fromScale(1, 1) })
				compactSpin, compactDrill = spin, drillSpin
			end
		else
			compact.cardTag.Text = "¡TALADRO MÁXIMO!"
			compact.cardName.Text = state.drillName
			compact.cardPower.Text = "Potencia " .. NumberFormat(state.power, true)
			compact.bars.set(nil)
			compact.hint.Text = "Ya tienes el mejor taladro"
			compact.hint.TextColor3 = C.gold
			compact.cardStroke.Color = C.gold
		end

		for id, r in compact.drills do
			local drill = Drills[id]
			local isNext = id == state.drill + 1
			r.stroke.Color = if id == state.drill then C.gold elseif isNext then C.orange else C.edge
			r.stroke.Thickness = if isNext then 3.5 else 2
			if id == state.drill then
				r.tagText.Text, r.tag.BackgroundColor3 = "EQUIPADO", C.blue
			elseif id < state.drill then
				r.tagText.Text, r.tag.BackgroundColor3 = "SUPERADO", C.grey
			elseif isNext then
				local ready = state.coins >= drill.price
				r.tagText.Text = if ready then NumberFormat(drill.price) else "Faltan " .. NumberFormat(drill.price - state.coins)
				r.tag.BackgroundColor3 = if ready then C.green else C.grey
			else
				r.tagText.Text, r.tag.BackgroundColor3 = NumberFormat(drill.price), C.card
			end
		end
	end

	paint = function()
		-- Cerrada no se repinta: el estado llega varias veces por segundo mientras picas y
		-- aquí hay 14 tarjetas, 4 filas y sus animaciones. Se pone al día al abrirse.
		if not state or not frame.Visible then
			return
		elseif compactMode then
			renderCompact()
		else
			renderFull()
		end
	end
	CompraTaller.alCambiar(paint) -- también si la compra se ha pedido desde la mochila

	function shop.render(newState)
		-- Taladro recién comprado: la tienda se aparta sola para verlo encajar en la mano y probarlo.
		if state and newState.drill > state.drill and frame.Visible then
			task.delay(0.6, function()
				if frame.Visible then
					Motion.exit(frame)
				end
			end)
		end
		state = newState
		paint()
		if not frame.Visible then
			return
		end
		-- Al comprar un taladro, la lista salta al siguiente.
		if scrolledFor ~= state.drill and currentTab == "Buy" then
			task.defer(scrollToNext)
		end
	end

	function shop.open(tab: string?)
		if tab and pages[tab] then
			asked = if frame.Visible then nil else tab
			selectTab(tab)
		end
		frame.Visible = true
	end

	-- Marcas del tutorial (atributo Tutorial, que Spotlight busca antes que nada) solo en la
	-- versión que se ve: así señala la pestaña, el botón y la X que de verdad se pueden tocar.
	local function markTutorial()
		local targets = {
			tabBuy = { tabs.Buy, compact.tabs.Buy },
			close = { fullClose, compact.close },
			buy = { cards[2] and cards[2].buy, compact.cardBuy },
			-- Guía de Bujía (BujiaGuia): el botón de la mejora Mochila.
			mochila = { upgradeRows.Backpack and upgradeRows.Backpack.buy, compact.rows.Backpack and compact.rows.Backpack.buy },
			-- Modo parcelas: las Botas (Bujía las enseña después del taladro).
			botas = { upgradeRows.Botas and upgradeRows.Botas.buy, compact.rows.Botas and compact.rows.Botas.buy },
		}
		for key, pair in targets do
			if pair[1] then
				pair[1]:SetAttribute("Tutorial", if compactMode then nil else key)
			end
			if pair[2] then
				pair[2]:SetAttribute("Tutorial", if compactMode then key else nil)
			end
		end
	end

	-- Elige versión y tamaño para el espacio real de pantalla (móvil y PC).
	local function applyLayout()
		local space = Ui.available(gui)
		local scale = Ui.fitScale(gui, WIDTH, HEIGHT)
		-- El botón más pequeño de la completa es el de las tarjetas (44 de diseño).
		local wantCompact = scale * 44 < TOUCH
		local changedMode = wantCompact ~= compactMode
		compactMode = wantCompact
		full.Visible = not wantCompact
		compact.root.Visible = wantCompact
		if cerco then -- a pantalla completa el marco es más fino: si no, sus bordes se salen
			local over = if wantCompact then 5 else 11
			cerco.SliceScale = if wantCompact then 0.42 else 0.69
			cerco.Position = UDim2.fromOffset(-over, -over)
			cerco.Size = UDim2.new(1, over * 2, 1, over * 2)
		end
		if wantCompact then
			frame.Size = UDim2.new(1, -COMPACT_MARGIN * 2, 1, -COMPACT_MARGIN * 2)
			compact.arrange(space)
		else
			frame.Size = UDim2.fromOffset(WIDTH, HEIGHT)
		end
		if changedMode then
			markTutorial()
			selectTab(currentTab)
			if state and frame.Visible then
				shop.render(state)
			end
		end
		return if wantCompact then 1 else scale
	end

	frame:GetPropertyChangedSignal("Visible"):Connect(function()
		if frame.Visible then
			Motion.cancel(frame) -- si se estaba cerrando, manda esta apertura
			local goal = applyLayout()
			-- La pestaña de arranque: la que pide el tutorial (AbrirEn) o, si ya puedes pagar el
			-- taladro siguiente, «Comprar»; si no, la que tenías.
			local wanted = asked or frame:GetAttribute("AbrirEn")
			asked = nil
			local upcoming = state and Drills[state.drill + 1]
			compact.lists.Upgrade.CanvasPosition = Vector2.zero
			if type(wanted) == "string" and pages[wanted] then
				selectTab(wanted)
				if wanted == "Upgrade" then
					task.defer(scrollToBag)
					task.delay(0.1, scrollToBag) -- la primera vez, la lista aún no sabe lo que mide
				end
			elseif upcoming and state and state.coins >= upcoming.price then
				selectTab("Buy")
			else
				selectTab(currentTab)
			end
			if state then
				shop.render(state)
			end
			if Ui.reducedMotion() then
				fit.Scale = goal
			else
				fit.Scale = goal * 0.8
				TweenService:Create(fit, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = goal }):Play()
			end
			task.defer(scrollToNext)
		end
	end)
	-- Girar el móvil o cambiar el tamaño de la ventana con la tienda abierta.
	Ui.onResize(gui, function()
		if frame.Visible then
			fit.Scale = applyLayout()
		end
	end)

	-- Los modelos giran solo mientras la tienda está abierta.
	RunService.RenderStepped:Connect(function()
		if not frame.Visible then
			return
		end
		local still = Ui.reducedMotion()
		local angle = if still then 0.6 else os.clock() * 0.9
		local turn = if still then 0 else os.clock() * 9
		if compactMode then
			if compactSpin and currentTab == "Buy" then
				compactSpin(angle)
				if compactDrill then
					compactDrill(turn)
				end
				compact.bars.update()
			end
		elseif pages.Buy.Visible then
			if bannerSpin then
				-- La broca del siguiente se ve siempre de lado, balanceándose: la vuelta entera la escondía.
				bannerSpin(if still then 2.1 else 2.1 + math.sin(os.clock() * 0.8) * 0.35)
				bannerDrill(turn)
			end
			bannerBars.update()
			for i, spin in spinners do
				spin(angle + i * 0.7)
			end
		elseif currentSpin then
			currentSpin(angle)
		end
	end)

	markTutorial()
	selectTab("Upgrade")
	return shop
end

return DrillShop
