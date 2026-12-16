-- Avisos en cola (bóveda: "Notification and Toast Systems" y "HUD Design").
--   * Viven arriba a la derecha, lejos de la herramienta y de los botones de acción.
--   * Hasta 3 a la vez; el resto espera su turno (antes cada aviso borraba el anterior y en
--     una ráfaga solo se leía el último: el del Minibot se perdía).
--   * Duran según lo que se tarda en leerlos. Si llega uno igual, se suma (x2) en vez de repetirse.
--   * Color por tipo: premio (oro), aviso de problema (rojo), normal (cian). El color va con
--     un icono de texto para no depender solo del color.
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Ui = require(script.Parent.Ui)
local Juice = require(script.Parent.Juice)

local player = Players.LocalPlayer
local Toasts = {}

local RGB = Color3.fromRGB
local PANEL, INK, TEXT = RGB(23, 35, 51), RGB(10, 16, 26), RGB(245, 247, 250)
local KINDS = {
	reward = { color = RGB(255, 196, 40), mark = "★" },
	problem = { color = RGB(240, 80, 80), mark = "!" },
	info = { color = RGB(52, 217, 255), mark = "•" },
}
local MAX_VISIBLE, WIDTH, HEIGHT, GAP = 3, 280, 42, 6

local gui, holder
local visible, queue = {}, {}

local function kindOf(text)
	local lower = text:lower()
	if lower:find("llena") or lower:find("te faltan") or lower:find("cerrada") or lower:find("no caben") or lower:find("ve a un puesto") then
		return "problem"
	end
	if text:find("^¡") or lower:find("premio") or lower:find("hecho") or lower:find("nivel") or text:find("^%+") then
		return "reward"
	end
	return "info"
end

local function lifeOf(text)
	return math.clamp(1.8 + #text * 0.045, 2.5, 5.5)
end

local function layout()
	for i, item in visible do
		local y = (i - 1) * (HEIGHT + GAP)
		if Juice.reduced() then
			item.frame.Position = UDim2.fromOffset(0, y)
		else
			TweenService:Create(item.frame, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Position = UDim2.fromOffset(0, y) }):Play()
		end
	end
end

local function remove(item)
	local index = table.find(visible, item)
	if not index then
		return
	end
	table.remove(visible, index)
	local frame = item.frame
	if Juice.reduced() then
		frame:Destroy()
	else
		local out = TweenService:Create(frame, TweenInfo.new(0.2), { Position = frame.Position + UDim2.fromOffset(WIDTH + 30, 0) })
		out:Play()
		out.Completed:Once(function()
			frame:Destroy()
		end)
	end
	layout()
	if #queue > 0 then
		Toasts.show(table.remove(queue, 1))
	end
end

local function schedule(item)
	item.token = (item.token or 0) + 1
	local token = item.token
	task.delay(lifeOf(item.text), function()
		if item.token == token then
			remove(item)
		end
	end)
end

function Toasts.show(text)
	if type(text) ~= "string" or text == "" then
		return
	end
	if not holder then
		Toasts.start()
	end
	-- Igual que uno que ya se ve: se suma.
	for _, item in visible do
		if item.text == text then
			item.count += 1
			item.label.Text = text .. "  x" .. item.count
			schedule(item)
			return
		end
	end
	if #visible >= MAX_VISIBLE then
		if #queue < 12 then
			table.insert(queue, text)
		end
		return
	end
	local kind = KINDS[kindOf(text)]
	local frame = Ui.make("Frame", holder, {
		Size = UDim2.fromOffset(WIDTH, HEIGHT), BackgroundColor3 = PANEL, BackgroundTransparency = 0.05, BorderSizePixel = 0,
		Position = UDim2.fromOffset(Juice.reduced() and 0 or WIDTH + 30, #visible * (HEIGHT + GAP)),
	})
	Ui.make("UICorner", frame, { CornerRadius = UDim.new(0, 8) })
	Ui.make("UIStroke", frame, { Thickness = 3, Color = INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local strip = Ui.make("Frame", frame, { Size = UDim2.new(0, 34, 1, 0), BackgroundColor3 = kind.color, BorderSizePixel = 0 })
	Ui.make("UICorner", strip, { CornerRadius = UDim.new(0, 8) })
	Ui.make("TextLabel", strip, {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true,
		Text = kind.mark, TextColor3 = INK,
	})
	local label = Ui.make("TextLabel", frame, {
		Size = UDim2.new(1, -48, 1, -10), Position = UDim2.fromOffset(42, 5), BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne, TextScaled = true, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = TEXT, TextStrokeColor3 = INK, TextStrokeTransparency = 0.5, Text = text,
	})
	Ui.make("UITextSizeConstraint", label, { MaxTextSize = 20, MinTextSize = 11 })
	local item = { frame = frame, label = label, text = text, count = 1 }
	table.insert(visible, item)
	layout()
	schedule(item)
end

function Toasts.start()
	if holder then
		return
	end
	gui = Ui.make("ScreenGui", nil, { Name = "DrillverseAvisos", ResetOnSpawn = false, DisplayOrder = 20, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	holder = Ui.make("Frame", gui, {
		Size = UDim2.fromOffset(WIDTH, MAX_VISIBLE * (HEIGHT + GAP)), AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -14, 0, 10), BackgroundTransparency = 1, ClipsDescendants = false,
	})
	Ui.scaled(holder)
	-- Arriba a la derecha; si la pantalla es estrecha y chocaría con el marcador de monedas y
	-- mochila (440 de ancho, centrado), baja justo por debajo de él.
	local function place()
		local view = workspace.CurrentCamera.ViewportSize
		local scale = math.clamp(math.min(view.X / 1000, view.Y / 600), 0.5, 1.25)
		local hudRight = view.X / 2 + 220 * scale
		local toastLeft = view.X - 14 - WIDTH * scale
		holder.Position = UDim2.new(1, -14, 0, if toastLeft < hudRight + 8 then math.floor(8 + 96 * scale) else 10)
	end
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	place()
	gui.Parent = player:WaitForChild("PlayerGui")
end

return Toasts
