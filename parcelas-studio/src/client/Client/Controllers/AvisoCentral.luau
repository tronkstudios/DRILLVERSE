-- Avisos en el centro de la pantalla (encargo de josemi, 25-12): solo los dos que piden hacer algo ya.
--   * «¡MOCHILA LLENA!»: el «no» al picar con la mochila llena. Tiembla, suena a denegado y ofrece los dos
--     sitios a los que ir: vender o hacer más sitio. Así se aprende dónde se amplía la mochila justo cuando
--     hace falta. Sale al llenarse y otra vez en cada intento de picar.
--   * «¡YA TIENES PARA UN TALADRO!»: una vez por taladro, cuando las monedas llegan. Espera su turno: ni en
--     mitad de un combate ni mientras habla Bujía.
-- Lo demás sigue arriba a la derecha (Toasts). Aquí nunca hay dos avisos a la vez y manda la mochila.
-- No bloquea nada: el marco deja pasar los toques y sus botones no cuentan hasta GUARD s después de salir,
-- para que un clic que iba a la piedra no compre ni viaje.
--   AvisoCentral.start({ vender = fn, ampliar = fn, taladros = fn })   AvisoCentral.estado(state)
--   AvisoCentral.mochila() -> true si lo enseña (o ya se ve); false si hay algo delante: que avise el carril.
--   AvisoCentral.cerrar()  -> lo quita si se ve
-- Con mando, B / círculo lo cierra y se queda la pulsación (josemi en Play, 25-12: B esquivaba detrás y el
-- aviso seguía). Al viajar también se quita: tapaba la E del puesto recién alcanzado.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Formulas = require(Shared.Formulas)
local Icons = require(Shared.Icons)
local NumberFormat = require(Shared.NumberFormat)
local Tutorial = require(Shared.Config.Tutorial)
local Upgrades = require(Shared.Config.Upgrades)
local Controles = require(script.Parent.Controles)
local Filigrana = require(script.Parent.Filigrana)
local HudLayout = require(script.Parent.HudLayout)
local Motion = require(script.Parent.Motion)
local SoundController = require(script.Parent.SoundController)
local UiKit = require(script.Parent.UiKit)

local player = Players.LocalPlayer
local COLORS = UiKit.COLORS
local AvisoCentral = {}

local BAG_SECONDS, DRILL_SECONDS = 4.5, 8
local GUARD = 0.35 -- s que los botones no hacen caso al salir el aviso
local AGAIN = 45 -- s mínimos entre dos avisos del mismo taladro
local CLOSE_ACTION = "DrillverseCerrarAviso"
local TRIP = 12 -- studs en un fotograma: eso es un viaje, no andar
local WALK = 0.35 -- palanca empujada: quiere andar
local stick = 0
local PISTA = { Vender = "Vender", Ampliar = "Más sitio", Comprar = "Ir" } -- lo que hace A con cada botón elegido
-- Con algo de esto delante no sale nada en el centro.
local BLOCKERS = { "VentanaCentro", "OpenPanel", "DialogoNpc", "DescubrimientoHUD", "Cinematic", "PanelDeJuego", "Viajando" }

local gui, scale = nil, nil
local actions = {}
local state = nil
local shown = nil -- { kind, frame, tile, since, turn }
local wasFull, wasAble = false, false
local waiting = nil -- taladro que espera su aviso
local told = {} -- [id del taladro] = cuándo se avisó

------------------------------------------------------------------ LO QUE DICE (sin pantalla: se prueba)
-- Texto del aviso de la mochila y, si ya llega el dinero, el precio de ampliarla.
function AvisoCentral.dichoMochila(s): (string, number?)
	local cost = s.upgradeCosts and s.upgradeCosts.Backpack
	local more = (s.backpackNext or (s.backpackCapacity or 0) + Upgrades.Backpack.perLevel) - (s.backpackCapacity or 0)
	local coins = s.coins or 0
	if type(cost) ~= "number" then
		return if s.nextDrillPrice then "Vende tus piedras. Con un taladro mejor cabrán más." else "Vende tus piedras para seguir picando.", nil
	elseif coins >= cost then
		return "Vende tus piedras o haz sitio para " .. more .. " más.", cost
	elseif coins + Tutorial.valorMochila(s, Formulas.SHINY_MULTIPLIER) >= cost then
		return string.format("Vende: por %s monedas te caben %d más.", NumberFormat(cost), more), nil
	end
	return string.format("Vende y ahorra %s monedas: te cabrán %d más.", NumberFormat(cost), more), nil
end

local function full(s): boolean
	return (s.backpackCount or 0) >= (s.backpackCapacity or math.huge)
end

local function able(s): boolean
	return type(s.nextDrillPrice) == "number" and (s.coins or 0) >= s.nextDrillPrice
end

------------------------------------------------------------------ PANTALLA
local function blocked(): boolean
	for _, name in BLOCKERS do
		if player:GetAttribute(name) then
			return true
		end
	end
	return HudLayout.menuOpen()
end

-- AvisoCentro en el jugador: lo que comparte el centro en móvil (LeccionCombate) espera.
local function hide()
	local old = shown
	shown = nil
	player:SetAttribute("AvisoCentro", nil)
	ContextActionService:UnbindAction(CLOSE_ACTION)
	if old then
		local chosen = GuiService.SelectedObject
		if chosen and chosen:IsDescendantOf(old.frame) then
			GuiService.SelectedObject = nil -- el mando vuelve al personaje
		end
		Motion.exit(old.frame, function()
			old.frame:Destroy()
		end)
	end
end

function AvisoCentral.cerrar(): boolean
	if not shown then
		return false
	end
	hide()
	return true
end

-- Mientras se ve, B es suyo: por encima de las ventanas y del combate.
local function onClose(_, phase)
	if not shown or GuiService.MenuIsOpen then
		return Enum.ContextActionResult.Pass
	end
	if phase == Enum.UserInputState.Begin then
		hide()
	end
	return Enum.ContextActionResult.Sink
end

-- La pista del mando dice lo que hace cada botón ahora mismo.
local function pista()
	local item = shown
	if item and item.hint then
		local chosen = GuiService.SelectedObject
		local what = if chosen and chosen:IsDescendantOf(item.frame) then PISTA[chosen.Name] else nil
		local close = Controles.label(Enum.KeyCode.ButtonB) .. "  Cerrar"
		item.hint.Text = if what then Controles.label(Enum.KeyCode.ButtonA) .. "  " .. what .. "   ·   " .. close else close .. "   ·   Cruceta abajo: elegir"
	end
end

local function build(kind: string, icon: string, color: Color3, title: string, text: string, buttons)
	local compact = HudLayout.compact()
	local width = math.min(if compact then 330 else 400, (gui.AbsoluteSize.X - 24) / scale.Scale)
	local tileSize = if compact then 54 else 64
	local frame = UiKit.box(nil, {
		Name = "Aviso", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(width, tileSize + 86), Active = false,
	}, COLORS.panel, 18)
	Filigrana.panel(frame, 7, 0.5)
	local tile = UiKit.box(frame, { Name = "Dibujo", Size = UDim2.fromOffset(tileSize, tileSize), Position = UDim2.fromOffset(16, 14), ZIndex = 2 }, color, 14)
	Icons.new(tile, icon, {
		Size = UDim2.fromScale(0.82, 0.82), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundTransparency = 1, ZIndex = 3,
	})
	local x = 16 + tileSize + 12
	UiKit.label(frame, {
		Name = "Titulo", Size = UDim2.new(1, -x - 16, 0, if compact then 27 else 30), Position = UDim2.fromOffset(x, 12), Text = title,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 2,
	})
	UiKit.new("TextLabel", {
		Name = "Texto", BackgroundTransparency = 1, Size = UDim2.new(1, -x - 16, 0, tileSize - 24), Position = UDim2.fromOffset(x, if compact then 40 else 44),
		Font = Enum.Font.FredokaOne, TextSize = if compact then 14 else 16, TextWrapped = true, TextColor3 = COLORS.soft, Text = text,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 2,
	}, frame)
	local gap = 10
	local each = (width - 32 - gap * (#buttons - 1)) / #buttons
	local mine
	local hintText = nil
	for i, b in buttons do
		UiKit.button(frame, {
			Name = b.name, Size = UDim2.fromOffset(each, 48), Position = UDim2.new(0, 16 + (i - 1) * (each + gap), 1, -62), ZIndex = 2, Selectable = true,
		}, b.text, b.color, b.icon, function()
			if shown == mine and os.clock() - mine.since >= GUARD then
				hide()
				b.run()
			end
		end)
	end
	if Controles.pad() then
		local hint = UiKit.box(frame, {
			Name = "Pistas", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 6), Size = UDim2.fromOffset(math.min(width, 300), 28), Active = false,
		}, COLORS.panel, 14)
		hintText = UiKit.new("TextLabel", {
			Name = "Pista", BackgroundTransparency = 1, Size = UDim2.new(1, -20, 1, 0), Position = UDim2.fromOffset(10, 0), Font = Enum.Font.FredokaOne, TextSize = 15,
			TextColor3 = Color3.new(1, 1, 1), Text = Controles.label(Enum.KeyCode.ButtonB) .. "  Cerrar   ·   Cruceta abajo: elegir", ZIndex = 2,
		}, hint)
	end
	frame.Parent = gui
	player:SetAttribute("AvisoCentro", true)
	ContextActionService:BindActionAtPriority(CLOSE_ACTION, onClose, false, Enum.ContextActionPriority.High.Value + 10, Enum.KeyCode.ButtonB)
	mine = { kind = kind, frame = frame, tile = tile, since = os.clock(), turn = 0, hint = hintText }
	return mine
end

-- Deja el aviso a la vista `seconds` más desde ahora.
local function hold(item, seconds: number)
	item.turn += 1
	local turn = item.turn
	task.delay(seconds, function()
		if shown == item and item.turn == turn then
			hide()
		end
	end)
end

-- «No, no»: el aviso niega con la cabeza. Quieto con «reducir movimiento».
local function shake(frame: GuiObject)
	if Motion.reduced() then
		return
	end
	task.spawn(function()
		local home = UDim2.fromScale(0.5, 0.42)
		for _, dx in { -13, 11, -8, 6, -3, 0 } do
			if not frame.Parent then
				return
			end
			frame.Position = home + UDim2.fromOffset(dx, 0)
			task.wait(0.04)
		end
	end)
end

------------------------------------------------------------------ MOCHILA LLENA
function AvisoCentral.mochila(): boolean
	if not gui or not state or not full(state) or blocked() then
		return false
	end
	SoundController.play("bag_full")
	local now = shown
	if now and now.kind == "mochila" then
		if os.clock() - now.since > GUARD then
			shake(now.frame)
		end
		hold(now, BAG_SECONDS)
		return true
	end
	hide()
	local text, cost = AvisoCentral.dichoMochila(state)
	local buttons = { { name = "Vender", text = "VENDER", color = COLORS.green, icon = "sell", run = actions.vender } }
	if cost then
		table.insert(buttons, { name = "Ampliar", text = "MÁS SITIO " .. NumberFormat(cost, true), color = COLORS.blue, icon = "upBag", run = actions.ampliar })
	end
	local item = build("mochila", "noticeBag", COLORS.red, "¡MOCHILA LLENA!", text, buttons)
	shown = item
	Motion.enter(item.frame)
	shake(item.frame)
	hold(item, BAG_SECONDS)
	-- Con mando, VENDER ya elegido (suelta lo que estuviera apretado: PanelNav). Si está andando, no se le para.
	if Controles.pad() and stick < WALK and not GuiService.SelectedObject then
		GuiService.SelectedObject = item.frame:FindFirstChild("Vender")
	end
	pista()
	return true
end

------------------------------------------------------------------ YA TIENES PARA UN TALADRO
local function tryDrill()
	if not waiting or not gui or not state then
		return
	elseif not able(state) or state.drill + 1 ~= waiting then
		waiting = nil -- ya lo ha comprado, o ha gastado las monedas en otra cosa
		return
	elseif shown or full(state) or blocked() or player:GetAttribute("BujiaHabla") or player:GetAttribute("EnCombate") then
		return -- con la mochila llena, primero se vende: este aviso taparía VENDER
	end
	local id = waiting
	waiting = nil
	told[id] = os.clock()
	local icon = string.format("drill%02d", id)
	local item = build("taladro", if Icons.has(icon) then icon else "drill", COLORS.orange, "¡YA TIENES PARA UN TALADRO!",
		string.format("%s, por %s monedas. Romperás las piedras más rápido.", state.nextDrillName, NumberFormat(state.nextDrillPrice)),
		{ { name = "Comprar", text = "IR A COMPRARLO", color = COLORS.green, icon = "drill", run = actions.taladros } })
	shown = item
	Motion.enter(item.frame)
	SoundController.play("buy", nil, 1.25)
	hold(item, DRILL_SECONDS)
end

------------------------------------------------------------------ ESTADO
function AvisoCentral.estado(new)
	local first = state == nil -- al entrar no se riñe: con la mochila ya llena, sale al ir a picar
	state = new
	local isFull, isAble = full(new), able(new)
	if isFull and not wasFull and not first then
		AvisoCentral.mochila()
	elseif not isFull and shown and shown.kind == "mochila" then
		hide()
	end
	if not isAble and shown and shown.kind == "taladro" then
		hide()
	end
	if isAble and not wasAble and os.clock() - (told[new.drill + 1] or -math.huge) >= AGAIN then
		waiting = new.drill + 1
	end
	wasFull, wasAble = isFull, isAble
end

function AvisoCentral.start(callbacks)
	if gui then
		return
	end
	actions = callbacks
	gui = UiKit.new("ScreenGui", {
		Name = "DrillverseAvisoCentral", ResetOnSpawn = false, DisplayOrder = 8, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets,
	})
	-- La escala va en un marco del tamaño de la pantalla: el aviso tiene la suya para entrar y salir.
	local stage = UiKit.new("Frame", { Name = "Centro", BackgroundTransparency = 1, Active = false }, gui)
	scale = UiKit.new("UIScale", nil, stage)
	gui.Parent = player:WaitForChild("PlayerGui")
	local screen = gui
	gui = stage
	local function resize()
		scale.Scale = HudLayout.scale()
		stage.Size = UDim2.fromScale(1 / scale.Scale, 1 / scale.Scale)
		if shown then
			hide() -- ha cambiado la pantalla: el siguiente ya sale con su medida
		end
	end
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	resize()
	for _, name in BLOCKERS do
		player:GetAttributeChangedSignal(name):Connect(function()
			if shown and blocked() then
				hide()
			end
		end)
	end
	player:GetAttributeChangedSignal("MenuAbierto"):Connect(function()
		if shown and blocked() then
			hide()
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.KeyCode ~= Enum.KeyCode.Thumbstick1 then
			return
		end
		stick = input.Position.Magnitude
		local chosen = if shown and stick >= WALK then GuiService.SelectedObject else nil
		if chosen and chosen:IsDescendantOf(shown.frame) then
			GuiService.SelectedObject = nil -- quiere andar: el mando vuelve al personaje
			pista()
		end
	end)
	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(pista)
	local lastRoot, lastAt = nil, nil
	RunService.Heartbeat:Connect(function()
		local character = shown and player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root == lastRoot and (root.Position - lastAt).Magnitude > TRIP then
			hide()
		end
		lastRoot, lastAt = root, root and root.Position
	end)
	task.spawn(function()
		local ok, Intro = pcall(require, script.Parent:FindFirstChild("IntroController"))
		while ok and type(Intro) == "table" and Intro.isRunning and Intro.isRunning() do
			task.wait(0.5)
		end
		task.wait(4) -- recién llegado: primero, el mundo
		while true do
			task.wait(0.5)
			if waiting then
				tryDrill()
			end
		end
	end)
end

return AvisoCentral
