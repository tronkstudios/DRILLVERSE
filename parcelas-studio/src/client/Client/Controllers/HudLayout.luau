-- Reparto del HUD por zonas (bóveda: "HUD Design", "Safe Areas and Insets", "Phone and Tablet UI").
-- Un solo sitio decide dónde va cada pieza y cuándo se aparta, para que los módulos no se pisen:
--   * Arriba al centro: la banda de recursos (HudController).
--   * Arriba a la derecha, en columna y sin solaparse: la tarjeta del objetivo (GuideController,
--     orden 1), los avisos de evento (copos, Megaveta; orden 2), los encargos de la zona
--     (ZoneController, orden 3, solo en PC; enseña tantas líneas como quepan) y el carril de
--     avisos (Toasts, uno a la vez; orden 4). Nada baja hasta el botón de saltar ni hasta el de
--     la habilidad (AbilityHud, abajo a la derecha).
--   * Izquierda: los accesos (HudController). En pantallas bajas se pliegan en un botón «Menú».
--   * Abajo a la izquierda: el nivel (QuestController). En móvil va dentro del menú.
--   * El centro queda libre para jugar.
-- Estados: con una ventana centrada abierta (atributo VentanaCentro) se apartan accesos, tarjeta
-- y eventos; al taladrar sin parar (atributo Taladrando) se pliega lo secundario tras 0,5 s y
-- vuelve 0,8 s después de soltar. Los avisos nunca se ocultan (una compra siempre se confirma).
-- Pantallas (bóveda: "Responsive UI for Phone Tablet Console and PC"; 19-12): en móvil y tableta
-- táctiles el HUD es compacto y el Menú va arriba a la izquierda, por encima de la zona del
-- joystick. Se oculta lo secundario en vez de encoger: nada baja de escala 1, así los textos
-- quedan en 12 px o más y los botones en 44 px o más. La banda se coloca en el hueco libre entre
-- el Menú y la tarjeta; si no cabe (móvil en vertical), la columna derecha baja bajo la banda.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local HudLayout = {}

local MARGIN, GAP = 14, 8
local MENU = 60 -- botón Menú (HudController)
local BAND_H, GOAL_H = { wide = 52, small = 46 }, 26 -- banda de recursos y fila de la meta (HudController)
local gui, scale, right, events, lane, band
local rowHeight = 0 -- alto de la fila de la mina (MinaNivel), que va bajo la meta mientras estás dentro de una
local changed = Instance.new("BindableEvent")
HudLayout.Changed = changed.Event -- se dispara al cambiar el tamaño de pantalla o el estado
HudLayout.folded = false
-- ¿Cabe la fila de la meta (HudController)? Si se ve, es LA meta: la tarjeta del objetivo se queda breve.
HudLayout.metaFits = true

local function viewport()
	return workspace.CurrentCamera.ViewportSize
end

local function touchFirst()
	return UserInputService.PreferredInput == Enum.PreferredInput.Touch
end

-- Escala del HUD: crece en pantallas grandes y nunca baja de 1 (en pantallas pequeñas se oculta
-- lo secundario en lugar de encoger: textos de 12 px o más y botones de 44 px o más).
function HudLayout.scale()
	local view = viewport()
	return math.clamp(math.min(view.X / 1000, view.Y / 600), 1, 1.25)
end

-- HUD compacto: pantallas táctiles (móvil y tableta, con el joystick abajo a la izquierda) y
-- ventanas bajas o estrechas.
function HudLayout.compact()
	local view = viewport()
	return touchFirst() or view.Y < 500 or view.X < 700
end

-- Qué pantalla es: móvil (lado corto < 520), tableta, vertical y si se juega con el dedo.
function HudLayout.profile()
	local view = viewport()
	local touch = touchFirst()
	local short = math.min(view.X, view.Y)
	return {
		touch = touch,
		phone = touch and short < 520,
		tablet = touch and short >= 520,
		gamepad = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad,
		portrait = view.Y > view.X,
		width = view.X,
		height = view.Y,
	}
end

-- Anchos de base (antes de la escala) de la banda de recursos y de la tarjeta del objetivo.
-- La banda se estrecha hasta BAND_MIN para caber en el hueco libre (móvil de 568 o de 320 px);
-- HudController reparte ese ancho entre sus cifras.
local BAND_MIN = 220
local BAND_WIDE = 474 -- con el valor de la mochila («≈ 45») al lado de 19/25
local bandWidth = nil
function HudLayout.bandWidth()
	return bandWidth or (if HudLayout.compact() then 290 else BAND_WIDE)
end
function HudLayout.cardWidth()
	return if HudLayout.compact() then 240 else 300
end

-- La bandeja del menú está abierta (en compacto tapa la zona de la tarjeta en vertical).
function HudLayout.menuOpen()
	return HudLayout.compact() and player:GetAttribute("MenuAbierto") == true
end

-- Centro X de la banda y si la columna derecha va debajo (vertical). Lo calcula place().
HudLayout.bandX = nil
HudLayout.stacked = false

function HudLayout.windowOpen()
	return player:GetAttribute("VentanaCentro") == true
end

local function make(class, parent, props)
	local object = Instance.new(class)
	for key, value in props or {} do
		object[key] = value
	end
	object.Parent = parent
	return object
end

-- Zona de la interfaz (bajo la barra de Roblox, dentro de la zona segura de CoreUISafeInsets).
local function area()
	return gui and gui.AbsoluteSize or viewport()
end

-- Lo más alto de lo que hay abajo a la derecha y la columna derecha no debe tocar: el botón de
-- saltar táctil de Roblox, los botones de habilidad (AbilityHud, «Golpe Sísmico») y los de
-- combate o del Brainbot, si caen bajo la columna.
local function jumpTop()
	local top = math.huge
	local touchGui = player.PlayerGui:FindFirstChild("TouchGui")
	local frame = touchGui and touchGui.Enabled and touchGui:FindFirstChild("TouchControlFrame")
	local jump = frame and frame:FindFirstChild("JumpButton")
	if jump and jump.Visible and jump.AbsoluteSize.Y > 0 then
		top = jump.AbsolutePosition.Y
	end
	-- Reservar los mandos de ataque y su pista.
	if right then
		local left = right.AbsolutePosition.X
		local edge = left + right.AbsoluteSize.X
		for _, name in { "CombatHud" } do
			local hud = player.PlayerGui:FindFirstChild(name)
			if hud and hud.Enabled ~= false then
				for _, d in hud:GetChildren() do
					if (d:IsA("GuiButton") or d.Name=="Mandos") and d.Visible and d.AbsoluteSize.Y > 0 then
						local x0, x1 = d.AbsolutePosition.X, d.AbsolutePosition.X + d.AbsoluteSize.X
						if x1 > left and x0 < edge then
							local lock=d:FindFirstChild("Objetivo")
							local lesson=d:FindFirstChild("Leccion") -- la tarjeta de «cómo luchar» va aún más arriba
							top = math.min(top, if lesson and lesson.Visible then lesson.AbsolutePosition.Y elseif lock and lock.Visible then lock.AbsolutePosition.Y else d.AbsolutePosition.Y-4)
						end
					end
				end
			end
		end
	end
	return top
end

-- Zona del joystick táctil de Roblox (abajo a la izquierda; en vertical, todo el ancho de abajo):
-- arriba a la izquierda no debe bajar nada hasta ella.
function HudLayout.joystickTop()
	local touchGui = player.PlayerGui:FindFirstChild("TouchGui")
	local frame = touchGui and touchGui.Enabled and touchGui:FindFirstChild("TouchControlFrame")
	if frame then
		for _, name in { "DynamicThumbstickFrame", "ThumbstickFrame" } do
			local stick = frame:FindFirstChild(name)
			if stick and stick.Visible and stick.AbsoluteSize.Y > 0 then
				return stick.AbsolutePosition.Y
			end
		end
	end
	return math.huge
end

-- En vertical, ¿cabe la fila de la meta entre la banda y el joystick? (la misma cuenta que HudController, showGoal)
local goalRoom = nil -- lo que decidió place() la última vez
local function goalFits()
	local small = HudLayout.compact()
	return 8 + ((if small then BAND_H.small else BAND_H.wide) + 5 + GOAL_H) * HudLayout.scale() <= HudLayout.joystickTop()
end
local place -- más abajo

-- Alto libre (en píxeles de pantalla) para la tarjeta del objetivo: desde la columna hasta los mandos táctiles de
-- Roblox que le quedan debajo, saltar o el joystick, menos el hueco. Sin nada debajo, math.huge.
-- Roblox pone sus mandos después que nosotros y los mueve al girar el móvil: si eso cambia el hueco, recoloca.
function HudLayout.cardRoom()
	if HudLayout.stacked and goalRoom ~= goalFits() then
		place()
	end
	local touchGui = player.PlayerGui:FindFirstChild("TouchGui")
	local frame = touchGui and touchGui.Enabled and touchGui:FindFirstChild("TouchControlFrame")
	if not right or not frame then
		return math.huge
	end
	local edge = right.AbsolutePosition.X + right.AbsoluteSize.X
	local left = edge - HudLayout.cardWidth() * scale.Scale
	local top = math.huge
	for _, name in { "JumpButton", "DynamicThumbstickFrame", "ThumbstickFrame" } do
		local mando = frame:FindFirstChild(name)
		if mando and mando.Visible and mando.AbsoluteSize.Y > 0
			and mando.AbsolutePosition.X < edge and mando.AbsolutePosition.X + mando.AbsoluteSize.X > left then
			top = math.min(top, mando.AbsolutePosition.Y)
		end
	end
	return top - GAP - right.AbsolutePosition.Y
end

-- Los eventos (copos, Megaveta) se apartan si la columna los llevaría hasta el botón de saltar.
local eventsHeight = 54
local toastActive, toastHeight = false, 0
-- Si la barra de mandos ocupa el espacio de la misión, el selector de rival tiene prioridad.
function HudLayout.coveredByCombat()
 if not right or not HudLayout.compact() then return false end
 local c=player.PlayerGui:FindFirstChild("CombatHud")
 local m=c and c:FindFirstChild("Mandos")
 if not m or not m.Visible then return false end
 local card=right:FindFirstChild("Objetivo")
 local top=jumpTop()
 local height=if card and card.AbsoluteSize.Y>10 then card.AbsoluteSize.Y else 110
 return right.AbsolutePosition.Y+height+GAP>top
end

local function eventsFit()
	local card = right:FindFirstChild("Objetivo")
	local bottom = if card and card.Visible then card.AbsolutePosition.Y + card.AbsoluteSize.Y else right.AbsolutePosition.Y
	return bottom + GAP + eventsHeight <= jumpTop() - GAP
end

local function updateEvents()
	if not events then
		return
	end
	if events.Visible and events.AbsoluteSize.Y > 0 then
		eventsHeight = events.AbsoluteSize.Y
	end
	-- En compacto, mientras se ve un aviso, el aviso ocupa el sitio de los eventos.
	local toastHere = toastActive and HudLayout.compact()
	local show = not HudLayout.windowOpen() and not HudLayout.folded and not HudLayout.menuOpen() and not toastHere and not HudLayout.coveredByCombat() and eventsFit()
	if events.Visible ~= show then
		events.Visible = show
	end
end

function place()
	if not gui then
		return
	end
	local s = HudLayout.scale()
	scale.Scale = s
	local size = area()
	local compact = HudLayout.compact()
	-- Bajo la barra de Roblox si ésta ocupa la esquina derecha; si no, pegado arriba.
	local inset = GuiService.TopbarInset
	local top = if inset.Max.X > 0 and inset.Max.X < viewport().X - 40 then inset.Max.Y + 6 else 8
	local barTop = top
	-- Banda de recursos en el hueco entre el Menú (compacto) y la tarjeta; centrada si cabe y,
	-- si no, más estrecha (hasta BAND_MIN). Si ni así cabe al lado de la tarjeta (móvil en
	-- vertical), la tarjeta baja bajo la banda y la banda usa todo el ancho que queda.
	local base = if compact then 290 else BAND_WIDE
	local left = MARGIN + (if compact then (MENU + GAP) * s else 0)
	local rightEdge = size.X - MARGIN - HudLayout.cardWidth() * s - GAP
	local free = (rightEdge - left) / s
	HudLayout.stacked = free < BAND_MIN
	local limit = if HudLayout.stacked then size.X - MARGIN else rightEdge
	bandWidth = math.floor(math.clamp((limit - left) / s, BAND_MIN, base))
	local bandW = bandWidth * s
	HudLayout.bandX = math.floor(math.clamp(size.X / 2, left + bandW / 2, math.max(left + bandW / 2, limit - bandW / 2)))
	if band then
		band.Position = UDim2.fromOffset(HudLayout.bandX, 8)
	end
	-- En vertical la columna (tarjeta, eventos, avisos) baja bajo la banda y la meta.
	if HudLayout.stacked then
		top = math.max(top, math.ceil(8 + ((if compact then BAND_H.small else BAND_H.wide) + 5 + GOAL_H + rowHeight) * s + GAP))
	end
	-- Si la fila de la meta no cabe, no sale: su hueco es para la tarjeta.
	goalRoom = goalFits()
	if HudLayout.stacked and not goalRoom then
		top = math.max(barTop, top - math.floor((5 + GOAL_H) * s))
	end
	right.Position = UDim2.new(1, -MARGIN, 0, top)
	-- Al lado de la banda, los eventos (RENACER, copos) no son más anchos que la tarjeta: con la
	-- tarjeta breve suben hasta la altura de la meta y la pisarían. Lo que no quepa baja de fila.
	-- De pie tampoco llegan a la columna de herramientas de la izquierda (HotbarController).
	if events then
		local free = if HudLayout.stacked then size.X - 2 * MARGIN - MENU - GAP else HudLayout.cardWidth() * s
		events.Size = UDim2.fromOffset(if compact then math.min(300, math.floor(free / s)) else 300, 0)
	end
	changed:Fire()
end

-- En compacto el aviso ocupa temporalmente el hueco de la tarjeta del objetivo (GuideController
-- la oculta mientras tanto): así no baja hasta la cabeza del personaje ni al centro.
function HudLayout.toastCovers()
	return toastActive and HudLayout.compact()
end

-- Ancho del aviso: el de la tarjeta en compacto (cabe junto a la banda y a las herramientas).
function HudLayout.toastWidth()
	return if HudLayout.compact() then HudLayout.cardWidth() else 300
end

-- Toasts avisa de que hay un aviso a la vista (y su alto en píxeles de pantalla).
function HudLayout.setToast(active, height)
	if toastActive == active and toastHeight == height then
		return
	end
	local covered = HudLayout.toastCovers()
	toastActive, toastHeight = active, height or 0
	updateEvents()
	-- La tarjeta del objetivo cede (o recupera) su sitio en compacto; en PC el panel de la zona se
	-- encoge para dejar sitio al aviso, que va debajo (antes el aviso bajaba hasta la habilidad).
	if HudLayout.toastCovers() ~= covered or not HudLayout.compact() then
		changed:Fire()
	end
end

-- Alto (en píxeles de pantalla) que necesita el aviso bajo el panel de la zona, con su hueco.
function HudLayout.toastSpace()
	if not toastActive or HudLayout.toastCovers() then
		return 0
	end
	return toastHeight + GAP * HudLayout.scale()
end

-- Hasta dónde puede bajar la columna derecha sin llegar al botón de saltar (para los avisos).
function HudLayout.columnLimit()
	return jumpTop() - GAP
end

-- MinaNivel avisa de lo que ocupa su ficha bajo la meta: de pie, la columna baja también eso.
function HudLayout.setRow(height)
	if rowHeight ~= height then
		rowHeight = height
		if HudLayout.stacked then
			place()
		end
	end
end

-- HudController registra su banda de recursos: la posición la decide place().
function HudLayout.setBand(frame)
	band = frame
	place()
end

local function build()
	gui = make("ScreenGui", nil, {
		Name = "DrillverseHudDerecha", ResetOnSpawn = false, DisplayOrder = 6, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets, -- zona segura explícita (muesca y botones de Roblox)
	})
	right = make("Frame", gui, {
		Name = "ColumnaDerecha", AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
	})
	scale = make("UIScale", right)
	make("UIListLayout", right, {
		Padding = UDim.new(0, GAP), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Right,
	})
	events = make("Frame", right, {
		Name = "Eventos", LayoutOrder = 2, Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
	})
	make("UIListLayout", events, {
		Padding = UDim.new(0, GAP), FillDirection = Enum.FillDirection.Horizontal, SortOrder = Enum.SortOrder.LayoutOrder,
		HorizontalAlignment = Enum.HorizontalAlignment.Right, Wraps = true,
	})
	lane = make("Frame", right, { Name = "Avisos", LayoutOrder = 4, Size = UDim2.fromOffset(300, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 })
	gui.Parent = player:WaitForChild("PlayerGui")
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(place)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(place)
	right:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateEvents)
	right:GetPropertyChangedSignal("AbsolutePosition"):Connect(updateEvents)
	place()
end

local function ensure()
	if not gui then
		build()
	end
end

-- Contenedores de la columna derecha (para la tarjeta, los eventos y los avisos).
function HudLayout.rightColumn()
	ensure()
	return right
end
function HudLayout.eventRow()
	ensure()
	return events
end
function HudLayout.toastLane()
	ensure()
	return lane
end

-- Mete en una zona una pieza creada por otro módulo. La escala la pone la zona y la posición
-- deja de importar (la coloca la lista).
function HudLayout.adopt(frame, parent, order)
	-- Su escala propia se queda en 1 (no se borra: algún módulo la consulta por nombre).
	for _, child in frame:GetChildren() do
		if child:IsA("UIScale") then
			child.Scale = 1
			child:GetPropertyChangedSignal("Scale"):Connect(function()
				if child.Scale ~= 1 then
					child.Scale = 1
				end
			end)
		end
	end
	frame.AnchorPoint = Vector2.new(0, 0)
	frame.LayoutOrder = order or 0
	frame.Parent = parent
end

-- Para que un módulo pida recolocar tras cambiar algo suyo (por ejemplo el atributo Oculta).
function HudLayout.refresh()
	changed:Fire()
end

-- Plegado al taladrar: 0,5 s después de empezar se pliega; 0,8 s después de soltar vuelve.
local foldToken = 0
local function onDrilling()
	foldToken += 1
	local token = foldToken
	local drilling = player:GetAttribute("Taladrando") == true
	task.delay(drilling and 0.5 or 0.8, function()
		if token == foldToken and HudLayout.folded ~= drilling then
			HudLayout.folded = drilling
			changed:Fire()
		end
	end)
end

function HudLayout.start()
	ensure()
	player:GetAttributeChangedSignal("Taladrando"):Connect(onDrilling)
	player:GetAttributeChangedSignal("VentanaCentro"):Connect(function()
		changed:Fire()
	end)
	player:GetAttributeChangedSignal("MenuAbierto"):Connect(function()
		changed:Fire()
	end)
	-- Con una ventana centrada abierta, al taladrar o con la bandeja del menú abierta, los eventos
	-- se apartan; también si llegarían al botón de saltar. La tarjeta se aparta sola y los avisos
	-- nunca: una compra siempre se confirma.
	HudLayout.Changed:Connect(updateEvents)
	task.defer(place) -- el TouchGui de Roblox aparece después
end

return HudLayout
