-- Lección de combate (josemi, 25-12: «no se explica bien cómo luchar»). La primera vez que hay un enemigo
-- cerca sale una tarjeta encima de los mandos (BarraCombate): un solo paso a la vez, que se cumple
-- HACIÉNDOLO, y el botón que toca late en dorado justo debajo. Textos en Config/Ayuda.LUCHAR.
--   LeccionCombate.start(mandos)        LeccionCombate.mira(cerca)   en cada repaso del combate
--   LeccionCombate.hecho("golpe")       también "guardia" y "esquiva"
--   LeccionCombate.boton() -> 1|2|3|nil botón que debe brillar
-- Se guarda en la partida como ayuda vista (GuiaService, clave «luchar»). Con la X se salta. El botón
-- PRACTICAR de «Cómo se juega» (atributo PracticarCombate) la repite cuando se quiera.
-- Al vivir dentro de los mandos, crece, se mueve y se esconde con ellos en móvil, mando y ordenador.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Ayuda = require(Shared.Config.Ayuda)
local Icons = require(Shared.Icons)
local BujiaDialogue = require(script.Parent.BujiaDialogue)
local Filigrana = require(script.Parent.Filigrana)
local HudLayout = require(script.Parent.HudLayout)
local Motion = require(script.Parent.Motion)
local SoundController = require(script.Parent.SoundController)
local UiKit = require(script.Parent.UiKit)

local player = Players.LocalPlayer
local COLORS = UiKit.COLORS
local LeccionCombate = {}

local STEPS = Ayuda.LUCHAR
local AWAY = 3 -- s sin enemigos cerca hasta que la tarjeta se guarda
local GOOD, FINAL = 1, 3.2 -- s del «¡BIEN!» y de la despedida
local WIDTH, HEIGHT = 342, 80 -- unidades de BarraCombate, como «Objetivo»
local BAND, MENU = 56, 70 -- px: hasta dónde llegan la banda de recursos y el botón del menú en pantallas pequeñas
-- Con algo de esto delante espera su turno.
local BLOCKERS = { "BujiaHabla", "VentanaCentro", "OpenPanel", "DialogoNpc", "DescubrimientoHUD", "Cinematic", "PanelDeJuego", "Viajando" }

local card = nil
local index = 1
local learned = true -- hasta que llegue la partida no se enseña nada
local pauseUntil, lastNear, painted = 0, -math.huge, nil
local ending = false

local function saveSeen()
	local remote = ReplicatedStorage:FindFirstChild("GuiaBujia")
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer("visto:luchar")
	end
end

------------------------------------------------------------------ TARJETA
local function build(parent: GuiObject)
	card = {}
	card.frame = UiKit.box(parent, {
		Name = "Leccion", Size = UDim2.fromOffset(WIDTH, HEIGHT), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromOffset(6 + WIDTH / 2, -49), Visible = false, Active = false, ZIndex = 3,
	}, COLORS.panel, 16)
	Filigrana.panel(card.frame, 7, 0.42)
	card.tile = UiKit.box(card.frame, { Name = "Dibujo", Size = UDim2.fromOffset(56, 56), Position = UDim2.fromOffset(11, 12), ZIndex = 4 }, COLORS.blue, 13)
	card.pictures = {}
	for _, name in { "attack", "guard", "dodge", "check" } do
		card.pictures[name] = Icons.new(card.tile, name, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.86, 0.86), BackgroundTransparency = 1, ZIndex = 5, Visible = false,
		})
	end
	card.title = UiKit.label(card.frame, { Name = "Titulo", Size = UDim2.fromOffset(152, 28), Position = UDim2.fromOffset(77, 8), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 4 })
	card.text = UiKit.new("TextLabel", {
		Name = "Texto", BackgroundTransparency = 1, RichText = true, Font = Enum.Font.FredokaOne, TextSize = 18, TextColor3 = COLORS.soft, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, Size = UDim2.fromOffset(204, 40), Position = UDim2.fromOffset(77, 35), ZIndex = 4,
	}, card.frame)
	card.pips = {}
	for i in STEPS do
		card.pips[i] = UiKit.new("Frame", { Name = "Paso" .. i, Size = UDim2.fromOffset(11, 11), Position = UDim2.fromOffset(231 + (i - 1) * 16, 17), BorderSizePixel = 0, ZIndex = 4 }, card.frame)
		UiKit.new("UICorner", { CornerRadius = UDim.new(1, 0) }, card.pips[i])
	end
	-- 62 unidades: en móvil (escala 0,72) siguen siendo 44 px para el dedo.
	card.close = UiKit.button(card.frame, { Name = "Saltar", Size = UDim2.fromOffset(56, 62), Position = UDim2.fromOffset(WIDTH - 62, 12), ZIndex = 6, Selectable = false }, "X", COLORS.row, nil, function()
		learned, ending = true, false
		player:SetAttribute("PracticarCombate", nil)
		saveSeen()
		LeccionCombate.mira(false)
	end)
end

local function paint(key: string, title: string, text: string, icon: string, color: Color3)
	if painted == key then
		return
	end
	painted = key
	card.title.Text = title
	card.text.Text = BujiaDialogue.format(text)
	card.tile.BackgroundColor3 = color
	for name, picture in card.pictures do
		picture.Visible = name == icon
	end
	for i, pip in card.pips do
		pip.BackgroundColor3 = if i < index or ending then COLORS.green elseif i == index then COLORS.gold else COLORS.row
	end
end

local function blocked(): boolean
	for _, name in BLOCKERS do
		if player:GetAttribute(name) then
			return true
		end
	end
	return HudLayout.menuOpen() or (HudLayout.compact() and player:GetAttribute("AvisoCentro") == true)
end

-- En un móvil tumbado los mandos van junto a Salto, bajo el personaje (HudLayout.combatLeft): la tarjeta
-- se arrima al borde derecho para no taparlo.
local function place()
	local bar = card.frame.Parent
	local shift = 0
	if HudLayout.combatLeft then
		local gui = bar.Parent
		local free = gui.AbsolutePosition.X + gui.AbsoluteSize.X - 9 - bar.AbsolutePosition.X - bar.AbsoluteSize.X
		shift = math.max(0, free / (bar.AbsoluteSize.X / bar.Size.X.Offset))
	end
	local x, y = 6 + WIDTH / 2 + shift, -49 -- centro y borde de abajo, en unidades de los mandos
	local gui, unit = bar.Parent, bar.AbsoluteSize.X / bar.Size.X.Offset
	if unit > 0 then
		local size, at = gui.AbsoluteSize, bar.AbsolutePosition - gui.AbsolutePosition
		local center, head = size.X / 2, size.Y * 0.45 -- tu personaje
		local top = at.Y + (y - HEIGHT) * unit
		if top < BAND then
			-- Tumbado y muy bajo (480×244): encima no hay sitio. Va a la izquierda, entre el botón del menú y tu personaje.
			x, y = (center - 18 - at.X) / unit - WIDTH / 2, (MENU - at.Y) / unit + HEIGHT
		elseif top < head + 40 and top + HEIGHT * unit > head - 40 and at.X + (x - WIDTH / 2) * unit < center + 16 and at.X + (x + WIDTH / 2) * unit > center - 16 then
			y = (head - 43 - at.Y) / unit -- de pie y pequeño (320×480): por encima de tu cabeza
		end
		-- La X mide 44 px en cualquier pantalla.
		local w, h = math.max(56, math.ceil(39 / unit)), math.max(62, math.ceil(44 / unit))
		if card.close.frame.Size.Y.Offset ~= h then
			card.close.frame.Size, card.close.frame.Position = UDim2.fromOffset(w, h), UDim2.fromOffset(WIDTH - w - 6, math.min(12, HEIGHT - h - 5))
			card.text.Size = UDim2.fromOffset(math.min(204, WIDTH - w - 82), 40)
		end
	end
	card.frame.Position = UDim2.fromOffset(x, y)
end

local function show(on: boolean)
	if on == card.frame.Visible then
		return
	end
	card.frame.Visible = on
	if on then
		Motion.pop(card.frame, 0.08)
	end
	HudLayout.refresh() -- la columna de la derecha deja su sitio (HudLayout.jumpTop)
end

------------------------------------------------------------------ API
function LeccionCombate.boton(): number?
	if learned or ending or not card or not card.frame.Visible or os.clock() < pauseUntil then
		return nil
	end
	return STEPS[index].boton
end

function LeccionCombate.mira(near: boolean)
	if not card then
		return
	end
	local now = os.clock()
	if near then
		lastNear = now
	end
	if ending and now >= pauseUntil then
		ending, learned = false, true
	end
	if learned or now - lastNear > AWAY or blocked() then
		show(false)
		return
	end
	if ending then
		paint("fin", "¡YA SABES!", "Tu {ESPECIAL} remata a los fuertes", "check", COLORS.green)
	elseif now < pauseUntil then
		paint("bien" .. index, "¡BIEN!", "Vamos con el siguiente", "check", COLORS.green)
	else
		local step = STEPS[index]
		local device = BujiaDialogue.device()
		paint(step.id .. device, step.titulo, step.texto[device], step.icono, if step.rojo then COLORS.red elseif step.naranja then COLORS.orange else COLORS.blue)
	end
	place()
	show(true)
end

-- Cumplir un paso antes de su turno no lo salta: cada uno se enseña una vez.
function LeccionCombate.hecho(id: string)
	if LeccionCombate.boton() == nil or STEPS[index].id ~= id then
		return
	end
	SoundController.play("upgrade")
	Motion.pop(card.frame, 0.08)
	index += 1
	if index > #STEPS then
		index, ending = #STEPS, true
		pauseUntil = os.clock() + FINAL
		player:SetAttribute("PracticarCombate", nil)
		saveSeen()
	else
		pauseUntil = os.clock() + GOOD
	end
end

function LeccionCombate.practicar()
	learned, ending, index, pauseUntil, painted = false, false, 1, 0, nil
end

function LeccionCombate.start(parent: GuiObject)
	if card then
		return
	end
	build(parent)
	-- GuiaVistos llega con la partida: hasta entonces no se sabe si ya la ha visto.
	local function read()
		local seen = player:GetAttribute("GuiaVistos")
		if type(seen) == "string" and not player:GetAttribute("PracticarCombate") and not ending then
			learned = string.find("," .. seen .. ",", ",luchar,", 1, true) ~= nil
		end
	end
	player:GetAttributeChangedSignal("GuiaVistos"):Connect(read)
	player:GetAttributeChangedSignal("PracticarCombate"):Connect(function()
		if player:GetAttribute("PracticarCombate") then
			LeccionCombate.practicar()
		end
	end)
	read()
end

return LeccionCombate
