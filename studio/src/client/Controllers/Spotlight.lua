-- Foco sobre un elemento del HUD: un aro que late, una flecha y un rótulo corto.
--   Spotlight.show("bag", "Tu mochila", { seconds = 5, dim = true })   Spotlight.clear()
-- Nunca captura clics. Los elementos se buscan por el atributo Tutorial (Tutorial = "bag" en el
-- marco o botón); si nadie lo ha puesto, por su nombre o su texto de siempre. Si no aparece, no
-- se enseña nada y el tutorial sigue igual.
-- Spotlight.celebrate(título, detalle) es el cartel de los momentos grandes.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local SoundController = require(script.Parent.SoundController)
local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer
local RGB = Color3.fromRGB
local GOLD, INK, BACK = RGB(255, 214, 90), RGB(10, 16, 26), RGB(23, 35, 51)

local Spotlight = {}
local gui, root, ring, ringCorner, ringStroke, callout, calloutText, arrow
local shades = {}
local active = nil -- { key, target, untilTime, dim, born }
local cache = {}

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

local FINDERS = {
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
	buy = function()
		local list = shop() and shop():FindFirstChildWhichIsA("ScrollingFrame", true)
		for _, card in list and list:GetChildren() or {} do
			if card:IsA("Frame") and card.LayoutOrder == 2 then
				return card:FindFirstChildWhichIsA("TextButton")
			end
		end
	end,
}

function Spotlight.find(key)
	local found = cache[key]
	if found and playerGui() and found:IsDescendantOf(playerGui()) then
		return found
	end
	found = nil
	for _, d in playerGui() and playerGui():GetDescendants() or {} do
		if d:IsA("GuiObject") and d:GetAttribute("Tutorial") == key then
			found = d
			break
		end
	end
	if not found and FINDERS[key] then
		local ok, result = pcall(FINDERS[key])
		found = ok and result or nil
	end
	cache[key] = found
	return found
end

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

------------------------------------------------------------------ DIBUJO
local function update()
	local target = active and active.target
	if not target or os.clock() > active.untilTime or not target.Parent then
		Spotlight.clear()
		return
	end
	local seen = onScreen(target)
	root.Visible = seen
	if not seen then
		return
	end
	local now, reduced = os.clock(), Ui.reducedMotion()
	local pulse = if reduced then 0 else (math.sin((now - active.born) * 5) + 1) / 2
	local pad = 6 + pulse * 5
	local at, size = target.AbsolutePosition - root.AbsolutePosition, target.AbsoluteSize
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
	-- Rótulo en el lado con más sitio, siempre dentro de la pantalla.
	if not callout.Visible then
		return
	end
	local cs, center = callout.AbsoluteSize, at + size / 2
	local nudge = if reduced then 0 else math.sin(now * 6) * 4
	local pos, glyph, arrowAt
	if at.X > screen.X * 0.6 and at.X - cs.X - 44 > 0 then
		pos = Vector2.new(at.X - cs.X - 40 + nudge, center.Y - cs.Y / 2)
		glyph, arrowAt = "▶", Vector2.new(pos.X + cs.X + 2, center.Y)
	elseif center.X < screen.X * 0.3 and at.X + size.X + cs.X + 44 < screen.X then
		pos = Vector2.new(at.X + size.X + 40 + nudge, center.Y - cs.Y / 2)
		glyph, arrowAt = "◀", Vector2.new(pos.X - 26, center.Y)
	elseif center.Y < screen.Y / 2 then
		pos = Vector2.new(center.X - cs.X / 2, at.Y + size.Y + 38 + nudge)
		glyph, arrowAt = "▲", Vector2.new(center.X - 12, pos.Y - 14)
	else
		pos = Vector2.new(center.X - cs.X / 2, at.Y - cs.Y - 38 + nudge)
		glyph, arrowAt = "▼", Vector2.new(center.X - 12, pos.Y + cs.Y + 14)
	end
	callout.Position = UDim2.fromOffset(math.clamp(pos.X, 8, math.max(screen.X - cs.X - 8, 8)), math.clamp(pos.Y, 4, math.max(screen.Y - cs.Y - 4, 4)))
	arrow.Text = glyph
	arrow.Position = UDim2.fromOffset(arrowAt.X, arrowAt.Y)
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
		return true
	end
	active = { key = key, target = target, untilTime = os.clock() + (options.seconds or 6), dim = options.dim, circle = options.circle, born = os.clock() }
	calloutText.Text = text or ""
	callout.Visible = text ~= nil
	arrow.Visible = text ~= nil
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
	callout = Ui.make("Frame", root, { Name = "Rotulo", AutomaticSize = Enum.AutomaticSize.XY, BackgroundColor3 = GOLD, BorderSizePixel = 0, ZIndex = 3, Active = false })
	Ui.make("UICorner", callout, { CornerRadius = UDim.new(0, 10) })
	Ui.make("UIStroke", callout, { Thickness = 3, Color = INK })
	Ui.make("UIPadding", callout, { PaddingLeft = UDim.new(0, 12), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7) })
	calloutText = Ui.make("TextLabel", callout, {
		AutomaticSize = Enum.AutomaticSize.XY, BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextSize = 18, TextColor3 = INK, Text = "", ZIndex = 4,
	})
	arrow = Ui.make("TextLabel", root, {
		Name = "Flecha", Size = UDim2.fromOffset(24, 24), AnchorPoint = Vector2.new(0, 0.5), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextSize = 26,
		TextColor3 = GOLD, TextStrokeColor3 = INK, TextStrokeTransparency = 0, Text = "▲", ZIndex = 4,
	})
	gui.Parent = player:WaitForChild("PlayerGui")
end

return Spotlight
