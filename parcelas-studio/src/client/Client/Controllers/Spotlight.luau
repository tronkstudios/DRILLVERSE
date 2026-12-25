-- Foco sobre un elemento del HUD: un aro que late y un rótulo corto con su punta. El rótulo busca solo un
-- hueco junto al botón: no se pone encima de un texto ni de otro botón (ver «SITIO DEL RÓTULO»).
--   Spotlight.show("bag", "Tu mochila", { seconds = 5, dim = true })   Spotlight.clear()
-- Nunca captura clics. Los elementos se buscan por el atributo Tutorial (Tutorial = "bag" en el
-- marco o botón); si nadie lo ha puesto, por su nombre o su texto de siempre. Si no aparece, no
-- se enseña nada y el tutorial sigue igual.
-- Spotlight.celebrate(título, detalle) es el cartel de los momentos grandes.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TextService = game:GetService("TextService")
local TweenService = game:GetService("TweenService")

local SoundController = require(script.Parent.SoundController)
local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer
local RGB = Color3.fromRGB
local GOLD, INK, BACK = RGB(255, 214, 90), RGB(10, 16, 26), RGB(23, 35, 51)

local Spotlight = {}
local gui, root, ring, ringCorner, ringStroke, callout, calloutText, tip, seam
local shades = {}
local active = nil -- { key, target, untilTime, dim, born }
local cache = {} -- clave -> { object, marcado = lo encontró su atributo, at = cuándo se buscó }

------------------------------------------------------------------ BUSCAR ELEMENTOS
local function playerGui()
	return player:FindFirstChildOfClass("PlayerGui")
end

local function byLabel(where, text, class)
	for _, d in where and where:GetDescendants() or {} do
		if d:IsA("TextLabel") and d.Text == text and d.Parent and d.Parent:IsA(class or "GuiButton") then
			return d.Parent
		end
	end
end

local function hud()
	return playerGui() and playerGui():FindFirstChild("DrillverseHUD")
end

-- El marcador de mochila es el único texto "n / m" del HUD.
local function bagBox()
	for _, d in hud() and hud():GetDescendants() or {} do
		if d:IsA("TextLabel") and d.Text:match("^%d+ / %d+$") and d.Parent:IsA("Frame") and not d.Parent:IsA("ScrollingFrame") then
			local holder = d.Parent.Parent
			if holder and holder.Parent == hud() then
				return d.Parent
			end
		end
	end
end

local function shop()
	return hud() and hud():FindFirstChild("DrillShop")
end

local function robotsWindow()
	return hud() and hud():FindFirstChild("Miners")
end

local FINDERS = {
	-- MI MECA, para subirse a él (MecaMinaController, lote de mecas).
	miMeca = function()
		local propia = playerGui() and playerGui():FindFirstChild("MecaMinaHud")
		return propia and propia:FindFirstChild("MiMeca")
	end,
	bag = bagBox,
	coins = function()
		local bag = bagBox()
		for _, d in bag and bag.Parent:GetChildren() or {} do
			if d:IsA("Frame") and d ~= bag then
				return d
			end
		end
	end,
	drills = function() return hud() and hud():FindFirstChild("Taladros", true) end,
	shopRobots = function() return hud() and hud():FindFirstChild("Robots", true) end,
	mine = function() return hud() and hud():FindFirstChild("Mina", true) end,
	inventory = function() return hud() and hud():FindFirstChild("Mochila", true) end,
	robots = function() return byLabel(playerGui(), "Mis robots") end,
	quests = function() return byLabel(playerGui(), "Misiones") end,
	tabBuy = function() return byLabel(shop(), "COMPRAR TALADROS") end,
	close = function() return byLabel(shop(), "X") end,
	-- Ventana ROBOTS: por si su módulo aún no marca los botones con el atributo Tutorial.
	robotComprar = function() return robotsWindow() and robotsWindow():FindFirstChild("Hacer_comprar", true) end,
	robotTrabajar = function() return robotsWindow() and robotsWindow():FindFirstChild("Hacer_sacar", true) end,
	robotCerrar = function() return robotsWindow() and robotsWindow():FindFirstChild("Cerrar", true) end,
	buy = function()
		local list = shop() and shop():FindFirstChildWhichIsA("ScrollingFrame", true)
		for _, card in list and list:GetChildren() or {} do
			if card:IsA("Frame") and card.LayoutOrder == 2 then
				return card:FindFirstChildWhichIsA("TextButton")
			end
		end
	end,
}

local function onScreen(target)
	local node = target
	while node and node:IsA("GuiObject") do
		if not node.Visible then
			return false
		end
		node = node.Parent
	end
	return node ~= nil and (not node:IsA("ScreenGui") or node.Enabled) and target.AbsoluteSize.X > 1
end

-- Una ventana puede tener dos piezas con la misma clave, la de PC y la de móvil, y pasarse el atributo al cambiar el
-- tamaño: gana la que se ve. Lo ya encontrado vale mientras siga siendo ella; si no, se vuelve a buscar dos veces por
-- segundo como mucho, que hay que mirar toda la interfaz.
local AGAIN = 0.5
function Spotlight.find(key)
	local saved = cache[key]
	if saved and playerGui() and saved.object:IsDescendantOf(playerGui()) then
		local same = not saved.marcado or saved.object:GetAttribute("Tutorial") == key
		if (same and onScreen(saved.object)) or os.clock() - saved.at < AGAIN then
			return saved.object
		end
	end
	local found = nil
	for _, d in playerGui() and playerGui():GetDescendants() or {} do
		if d:IsA("GuiObject") and d:GetAttribute("Tutorial") == key then
			found = found or d
			if onScreen(d) then
				found = d
				break
			end
		end
	end
	local marcado = found ~= nil
	-- mina2 = la fila de esa parcela en la ventana PARCELAS (TravelController).
	local fila = string.match(key, "^mina(%d+)$")
	if not found and fila then
		local minas = hud() and hud():FindFirstChild("Minas")
		found = minas and minas:FindFirstChild("Mina" .. fila, true)
	end
	if not found and FINDERS[key] then
		local ok, result = pcall(FINDERS[key])
		found = ok and result or nil
	end
	cache[key] = found and { object = found, marcado = marcado, at = os.clock() } or nil
	return found
end

-- Si está más arriba o más abajo en su lista, la lista va hasta él. Una vez por visita: después manda el jugador.
local function bringIntoView(target)
	local list = target.Parent
	while list and list:IsA("GuiObject") and not list:IsA("ScrollingFrame") do
		list = list.Parent
	end
	if not list or not list:IsA("ScrollingFrame") then
		return
	end
	local top = target.AbsolutePosition.Y - list.AbsolutePosition.Y
	local below = top + target.AbsoluteSize.Y - list.AbsoluteSize.Y
	local move = if top < 0 then top - 8 elseif below > 0 then math.min(below + 8, top) else 0
	if move ~= 0 then
		list.CanvasPosition = Vector2.new(list.CanvasPosition.X, math.max(list.CanvasPosition.Y + move, 0))
	end
end

------------------------------------------------------------------ SITIO DEL RÓTULO
-- Se miran los textos y botones a la vista y se prueban los cuatro lados del botón señalado, con el
-- rótulo normal, uno más pequeño y, si no hay más hueco, uno pegado al aro. Gana el que menos tapa; a
-- igualdad, el lado de siempre. Se repasa cada SCAN segundos y solo cambia si mejora de verdad.
local SCAN = 0.4
local STYLES = {
	{ text = 18, padX = 12, padY = 7, gap = 25, tip = 14, cost = 0 },
	{ text = 15, padX = 9, padY = 4, gap = 21, tip = 11, cost = 160 },
	{ text = 14, padX = 8, padY = 3, gap = 5, tip = 0, cost = 420 },
}
local SIDES = { "abajo", "arriba", "derecha", "izquierda" }

local function common(a, b) -- superficie que comparten dos rectángulos { x1, y1, x2, y2 }
	local w = math.min(a[3], b[3]) - math.max(a[1], b[1])
	local h = math.min(a[4], b[4]) - math.max(a[2], b[2])
	return if w > 0 and h > 0 then w * h else 0
end

local function cut(a, b)
	return { math.max(a[1], b[1]), math.max(a[2], b[2]), math.min(a[3], b[3]), math.min(a[4], b[4]) }
end

local function rectOf(object)
	local at, size = object.AbsolutePosition - root.AbsolutePosition, object.AbsoluteSize
	return { at.X, at.Y, at.X + size.X, at.Y + size.Y }
end

-- La parte del botón que de verdad se ve: en una lista con desplazamiento puede estar cortado.
local function shown(target)
	local rect, node = rectOf(target), target.Parent
	while node and node:IsA("GuiObject") do
		if node.ClipsDescendants then
			rect = cut(rect, rectOf(node))
		end
		node = node.Parent
	end
	return rect
end

-- Lo que no se debe tapar: { x1, y1, x2, y2, peso }. Un texto pesa el triple que un botón.
local function busy(target)
	local list = {}
	local screen = root.AbsoluteSize
	local huge = screen.X * screen.Y * 0.35 -- un botón así es un fondo, no un botón
	local function put(rect, clip, weight)
		local r = cut(rect, clip)
		if r[3] - r[1] > 1 and r[4] - r[2] > 1 then
			r[5] = weight
			table.insert(list, r)
		end
	end
	local function visit(node, clip, zoom)
		for _, d in node:GetChildren() do
			if not d:IsA("GuiObject") or not d.Visible or d == target or (d:IsA("CanvasGroup") and d.GroupTransparency > 0.95) then
				continue
			end
			local scale = d:FindFirstChildOfClass("UIScale")
			local own = if scale then zoom * scale.Scale else zoom
			local rect = rectOf(d)
			-- Los diales no son botones: se conocen por el atributo Tutorial.
			if (d:IsA("GuiButton") or d:GetAttribute("Tutorial")) and (rect[3] - rect[1]) * (rect[4] - rect[2]) < huge then
				put(rect, clip, 1)
			end
			if (d:IsA("TextLabel") or d:IsA("TextButton")) and d.Text ~= "" and d.TextTransparency < 0.9 then
				local w, h = d.TextBounds.X * own, d.TextBounds.Y * own
				local freeX, freeY = rect[3] - rect[1] - w, rect[4] - rect[2] - h
				local x = rect[1] + (if d.TextXAlignment == Enum.TextXAlignment.Left then 0 elseif d.TextXAlignment == Enum.TextXAlignment.Right then freeX else freeX / 2)
				local y = rect[2] + (if d.TextYAlignment == Enum.TextYAlignment.Top then 0 elseif d.TextYAlignment == Enum.TextYAlignment.Bottom then freeY else freeY / 2)
				put({ x, y, x + w, y + h }, clip, 3)
			end
			visit(d, if d.ClipsDescendants then cut(clip, rect) else clip, own)
		end
	end
	for _, layer in playerGui() and playerGui():GetChildren() or {} do
		if layer:IsA("ScreenGui") and layer.Enabled and layer ~= gui then
			visit(layer, { 0, 0, screen.X, screen.Y }, 1)
		end
	end
	return list
end

-- Dónde cae el rótulo de una opción { estilo, lado, desliz } junto al rectángulo r.
local function lay(option, r)
	local style, side = STYLES[option[1]], option[2]
	local screen = root.AbsoluteSize
	local text = active.sizes[option[1]]
	if not text then
		text = TextService:GetTextSize(calloutText.Text, style.text, Enum.Font.FredokaOne, Vector2.new(2000, 200))
		active.sizes[option[1]] = text
	end
	local w, h = math.ceil(text.X) + style.padX * 2 + 2, math.ceil(text.Y) + style.padY * 2
	local cx, cy = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
	local x, y
	if side == "abajo" or side == "arriba" then
		-- Junto a un botón ancho puede correrse a lo largo de él.
		x = cx - w / 2 + option[3] * math.max(0, w / 2 - 18, (r[3] - r[1] - w) / 2 - 12)
		y = if side == "abajo" then r[4] + style.gap else r[2] - style.gap - h
	else
		x = if side == "derecha" then r[3] + style.gap else r[1] - style.gap - w
		y = cy - h / 2 + option[3] * math.max(0, h / 2 - 12)
	end
	x = math.clamp(x, 8, math.max(screen.X - w - 8, 8))
	y = math.clamp(y, 4, math.max(screen.Y - h - 4, 4))
	return { x, y, x + w, y + h }
end

local function usual(r) -- el lado con más sitio, como siempre
	local screen, x, y = root.AbsoluteSize, (r[1] + r[3]) / 2, (r[2] + r[4]) / 2
	if r[1] > screen.X * 0.6 then
		return "izquierda"
	elseif x < screen.X * 0.3 then
		return "derecha"
	end
	return if y < screen.Y / 2 then "abajo" else "arriba"
end

local function choose(r)
	local list, first = busy(active.target), usual(r)
	local function price(option)
		local box = lay(option, r)
		local wide = { box[1] - 3, box[2] - 3, box[3] + 3, box[4] + 3 }
		local style, side = STYLES[option[1]], option[2]
		local cost = style.cost + math.abs(option[3]) * 40 + (if side == first then 0 else 140) + common(box, r) * 8
		-- La punta también tapa (a los lados sale siempre sobre el hueco del propio aro).
		local point = nil
		if style.tip > 0 and (side == "abajo" or side == "arriba") then
			local x, half = math.clamp((r[1] + r[3]) / 2, box[1] + style.tip / 2 + 12, box[3] - style.tip / 2 - 12), style.tip * 0.7 + 3
			point = if side == "abajo" then { x - half, box[2] - half, x + half, box[2] - 3 } else { x - half, box[4] + 3, x + half, box[4] + half }
		end
		for _, o in list do
			cost += (common(wide, o) + (if point then common(point, o) else 0)) * o[5]
		end
		return cost
	end
	local best, bestCost = nil, math.huge
	for style, look in STYLES do
		if bestCost <= look.cost then
			break -- ya hay un sitio mejor que cualquiera de los que quedan
		end
		for _, side in SIDES do
			for _, slide in { 0, -0.5, 0.5, -1, 1 } do
				local option = { style, side, slide }
				local cost = price(option)
				if cost < bestCost then
					best, bestCost = option, cost
				end
			end
		end
	end
	if not active.spot or price(active.spot) > bestCost + 200 then
		active.spot = best
	end
end

------------------------------------------------------------------ DIBUJO
local function update()
	local target = active and active.target
	if not target or os.clock() > active.untilTime or not target.Parent then
		Spotlight.clear()
		return
	end
	local covered=player:GetAttribute("PanelDeJuego")
	local node=target
	while covered and node and not node:IsA("ScreenGui") do
		if node:HasTag("PanelGrande") then covered=false end
		node=node.Parent
	end
	local seen=not covered and onScreen(target)
	if not seen then
		active.since=nil
	elseif not active.since then
		active.since=os.clock()
	elseif active.since>0 and os.clock()-active.since>.35 then -- con la ventana ya quieta
		active.since=0
		bringIntoView(target)
	end
	local view=shown(target)
	seen=seen and view[3]-view[1]>10 and view[4]-view[2]>10
	root.Visible = seen
	if not seen then
		return
	end
	local now, reduced = os.clock(), Ui.reducedMotion()
	local pulse = if reduced then 0 else (math.sin((now - active.born) * 5) + 1) / 2
	local pad = 6 + pulse * 5
	local at, size = Vector2.new(view[1], view[2]), Vector2.new(view[3] - view[1], view[4] - view[2])
	ring.Position = UDim2.fromOffset(at.X - pad, at.Y - pad)
	ring.Size = UDim2.fromOffset(size.X + pad * 2, size.Y + pad * 2)
	ringStroke.Thickness = if active.circle then 6 + pulse * 3 else 4 + pulse * 1.5
	ringCorner.CornerRadius = if active.circle then UDim.new(1, 0) else UDim.new(0, 16)
	ringStroke.Transparency = if active.circle then pulse * 0.6 else 0 -- el círculo del paseo parpadea
	-- Penumbra alrededor: entra y se va en los primeros segundos.
	local age = now - active.born
	local dark = if active.circle then math.clamp(age / 0.25, 0, 1) * 0.35 elseif active.dim then math.clamp(math.min(age / 0.25, (2.6 - age) / 0.5), 0, 1) * 0.45 else 0
	local screen = root.AbsoluteSize
	local x1, y1 = math.max(at.X - 8, 0), math.max(at.Y - 8, 0)
	local x2, y2 = math.min(at.X + size.X + 8, screen.X), math.min(at.Y + size.Y + 8, screen.Y)
	local rects = { { 0, -80, screen.X, y1 + 80 }, { 0, y2, screen.X, screen.Y - y2 + 80 }, { 0, y1, x1, y2 - y1 }, { x2, y1, screen.X - x2, y2 - y1 } }
	for i, shade in shades do
		local r = rects[i]
		shade.BackgroundTransparency = 1 - dark
		shade.Position, shade.Size = UDim2.fromOffset(r[1], r[2]), UDim2.fromOffset(math.max(r[3], 0), math.max(r[4], 0))
	end
	if not callout.Visible then
		return
	end
	if now >= active.scanAt then
		active.scanAt = now + SCAN
		choose(view)
	end
	local option = active.spot
	local style, side, box = STYLES[option[1]], option[2], lay(option, view)
	-- La punta mira al centro del botón y todo el rótulo se acerca y se aleja un poco.
	local away = Vector2.new(if side == "derecha" then 1 elseif side == "izquierda" then -1 else 0, if side == "abajo" then 1 elseif side == "arriba" then -1 else 0)
	local move = away * (if reduced or style.tip == 0 then 0 else (math.sin(now * 6) - 1) * 2)
	local w, h = box[3] - box[1], box[4] - box[2]
	callout.Size = UDim2.fromOffset(w, h)
	callout.Position = UDim2.fromOffset(box[1] + move.X, box[2] + move.Y)
	calloutText.TextSize = style.text
	tip.Visible, seam.Visible = style.tip > 0, style.tip > 0
	if style.tip > 0 then
		local center, edge = at + size / 2, style.tip / 2 + 12
		local point
		if away.X == 0 then
			point = Vector2.new(math.clamp(center.X, box[1] + edge, box[3] - edge), if away.Y > 0 then box[2] else box[4])
		else
			point = Vector2.new(if away.X > 0 then box[1] else box[3], math.clamp(center.Y, box[2] + edge - 4, math.max(box[2] + edge - 4, box[4] - edge + 4)))
		end
		point += move
		tip.Size = UDim2.fromOffset(style.tip, style.tip)
		tip.Position = UDim2.fromOffset(point.X - away.X * 2, point.Y - away.Y * 2)
		-- Remiendo dorado sobre el borde, para que punta y rótulo sean una sola pieza.
		local long = style.tip * 1.1
		seam.Size = if away.X == 0 then UDim2.fromOffset(long, 8) else UDim2.fromOffset(8, long)
		seam.Position = UDim2.fromOffset(point.X + away.X * 1.5, point.Y + away.Y * 1.5)
	end
end

local connection
function Spotlight.clear()
	active = nil
	if connection then
		connection:Disconnect()
		connection = nil
	end
	if root then
		root.Visible = false
	end
end

function Spotlight.current()
	return active and active.key
end

function Spotlight.show(key, text, options)
	options = options or {}
	local target = Spotlight.find(key)
	if not target or not gui then
		return false
	end
	if active and active.key == key and active.target == target then
		active.untilTime = os.clock() + (options.seconds or 6)
		if text and calloutText.Text ~= text then -- cambia el control (ratón, mando) con el aro puesto
			calloutText.Text = text
			active.sizes, active.scanAt = {}, 0
		end
		return true
	end
	active = { key = key, target = target, untilTime = os.clock() + (options.seconds or 6), dim = options.dim, circle = options.circle, born = os.clock(), scanAt = 0, sizes = {} }
	calloutText.Text = text or ""
	callout.Visible = text ~= nil
	tip.Visible, seam.Visible = false, false
	connection = connection or RunService.RenderStepped:Connect(update)
	update()
	return true
end

------------------------------------------------------------------ MOMENTOS GRANDES
local function confetti(center, count)
	local colors = { GOLD, RGB(255, 138, 31), RGB(52, 217, 255), RGB(120, 240, 110) }
	for i = 1, count do
		local bit = Ui.make("Frame", gui, {
			Size = UDim2.fromOffset(math.random(6, 11), math.random(6, 11)), AnchorPoint = Vector2.new(0.5, 0.5), Position = center,
			BackgroundColor3 = colors[i % #colors + 1], BorderSizePixel = 0, Rotation = math.random(0, 90), ZIndex = 9,
		})
		local angle, far = math.random() * math.pi * 2, math.random(90, 260)
		local tween = TweenService:Create(bit, TweenInfo.new(0.8 + math.random() * 0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = center + UDim2.fromOffset(math.cos(angle) * far, math.sin(angle) * far * 0.55 + 50), Rotation = math.random(180, 540), BackgroundTransparency = 1,
		})
		tween.Completed:Once(function()
			bit:Destroy()
		end)
		tween:Play()
	end
end

-- Cartel con estirar y encoger. No captura clics y se va solo.
function Spotlight.celebrate(title, detail, icon)
	if not gui then
		return
	end
	local reduced = Ui.reducedMotion()
	local center = UDim2.fromScale(0.5, 0.36)
	local card = Ui.make("Frame", gui, {
		Name = "Hito", Size = UDim2.fromOffset(400, 92), AnchorPoint = Vector2.new(0.5, 0.5), Position = center, BackgroundColor3 = BACK, BackgroundTransparency = 0.08,
		BorderSizePixel = 0, ZIndex = 10,
	})
	Ui.make("UICorner", card, { CornerRadius = UDim.new(0, 18) })
	Ui.make("UIStroke", card, { Thickness = 4, Color = GOLD })
	local view = workspace.CurrentCamera.ViewportSize
	local fit = math.clamp(math.min(view.X / 1000, view.Y / 600), 0.62, 1.25)
	local scale = Ui.make("UIScale", card, { Scale = if reduced then fit else fit * 0.3 })
	Ui.text(card, { Size = UDim2.new(1, -24, 0, 40), Position = UDim2.fromOffset(12, 10), Text = title, TextColor3 = GOLD, TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 11 })
	Ui.text(card, { Size = UDim2.new(1, -24, 0, 26), Position = UDim2.fromOffset(12, 54), Text = detail or "", TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 11 })
	if icon then -- dibujo montado sobre el borde de arriba: no quita sitio al texto
		Ui.icon(card, icon, { Name = "Dibujo", Size = UDim2.fromOffset(72, 72), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, 14), ZIndex = 12 })
	end
	SoundController.play("reveal_3")
	if not reduced then
		-- Primero se aplasta a lo ancho, luego se estira a lo alto y se asienta.
		TweenService:Create(scale, TweenInfo.new(0.32, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = fit }):Play()
		card.Size = UDim2.fromOffset(470, 66)
		TweenService:Create(card, TweenInfo.new(0.5, Enum.EasingStyle.Elastic, Enum.EasingDirection.Out), { Size = UDim2.fromOffset(400, 92) }):Play()
		if not player:GetAttribute("ReducedFlashes") then
			confetti(center, 22)
		end
	end
	task.delay(2, function()
		if reduced then
			card:Destroy()
			return
		end
		local out = TweenService:Create(scale, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.In), { Scale = 0.01 })
		out.Completed:Once(function()
			card:Destroy()
		end)
		out:Play()
	end)
end

function Spotlight.start()
	if gui then
		return
	end
	gui = Ui.make("ScreenGui", nil, { Name = "BujiaFoco", ResetOnSpawn = false, DisplayOrder = 14, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	root = Ui.make("Frame", gui, { Name = "Foco", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, Active = false })
	for i = 1, 4 do
		shades[i] = Ui.make("Frame", root, { Name = "Sombra", BackgroundColor3 = INK, BackgroundTransparency = 1, BorderSizePixel = 0, Active = false })
	end
	ring = Ui.make("Frame", root, { Name = "Aro", BackgroundTransparency = 1, ZIndex = 2, Active = false })
	ringCorner = Ui.make("UICorner", ring, { CornerRadius = UDim.new(0, 16) })
	ringStroke = Ui.make("UIStroke", ring, { Thickness = 4, Color = GOLD })
	tip = Ui.make("Frame", root, { Name = "Punta", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = GOLD, BorderSizePixel = 0, Rotation = 45, Visible = false, ZIndex = 3, Active = false })
	Ui.make("UICorner", tip, { CornerRadius = UDim.new(0, 3) })
	Ui.make("UIStroke", tip, { Thickness = 3, Color = INK })
	callout = Ui.make("Frame", root, { Name = "Rotulo", BackgroundColor3 = GOLD, BorderSizePixel = 0, ZIndex = 4, Active = false })
	Ui.make("UICorner", callout, { CornerRadius = UDim.new(0, 10) })
	Ui.make("UIStroke", callout, { Thickness = 3, Color = INK })
	calloutText = Ui.make("TextLabel", callout, {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextSize = 18, TextColor3 = INK, Text = "", ZIndex = 4,
	})
	seam = Ui.make("Frame", root, { Name = "Remiendo", AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = GOLD, BorderSizePixel = 0, Visible = false, ZIndex = 5, Active = false })
	gui.Parent = player:WaitForChild("PlayerGui")
end

return Spotlight
