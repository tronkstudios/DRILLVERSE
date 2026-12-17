-- Recompensa visible en la interfaz (guía, secciones 3 y 5; bóveda: "numbers rising every
-- few seconds", "always show the next purchase with its price"):
--   * El contador de monedas sube rodando y da un pequeño salto al ganar.
--   * Al vender, una lluvia de monedas vuela al contador y sale el total en grande.
--   * Cuando ya te llega para el siguiente taladro, el botón de Taladros late y lo dice.
-- Con "reducir movimiento" (ajuste de Roblox o atributo ReducedMotion del jugador) no hay
-- vuelos ni saltos: solo el número y el aviso.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Icons = require(Shared.Icons)
local NumberFormat = require(Shared.NumberFormat)
local SoundController = require(script.Parent.SoundController)

local player = Players.LocalPlayer
local Juice = {}

local GOLD = Color3.fromRGB(255, 208, 60)
local ROLL_TIME = 0.6
local MAX_COINS = 14

function Juice.reduced()
	if player:GetAttribute("ReducedMotion") then
		return true
	end
	local ok, value = pcall(function()
		return GuiService.ReducedMotionEnabled
	end)
	return ok and value == true
end

local function punch(frame, amount)
	if Juice.reduced() or not frame then
		return
	end
	local scale = frame:FindFirstChild("JuiceScale") or Instance.new("UIScale")
	scale.Name = "JuiceScale"
	scale.Parent = frame
	scale.Scale = 1 + amount
	TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
end

------------------------------------------------------------------ CONTADOR DE MONEDAS
local shown, rollId = nil, 0
function Juice.coins(label, box, value)
	if shown == nil or value <= shown or Juice.reduced() then
		shown = value
		label.Text = NumberFormat(value)
		return
	end
	local from, to = shown, value
	shown = value
	rollId += 1
	local id = rollId
	punch(box, math.clamp((to - from) / math.max(to, 1), 0.06, 0.18))
	local start = os.clock()
	task.spawn(function()
		while id == rollId do
			local t = math.min((os.clock() - start) / ROLL_TIME, 1)
			local eased = 1 - (1 - t) ^ 3
			label.Text = NumberFormat(math.floor(from + (to - from) * eased + 0.5))
			if t >= 1 then
				break
			end
			task.wait()
		end
	end)
end

------------------------------------------------------------------ VENTA
function Juice.sold(box, amount)
	local gui = box and box:FindFirstAncestorOfClass("ScreenGui")
	if not gui then
		return
	end
	-- Total en grande en el centro.
	local big = Instance.new("TextLabel")
	big.BackgroundTransparency = 1
	big.AnchorPoint = Vector2.new(0.5, 0.5)
	big.Position = UDim2.fromScale(0.5, 0.42)
	big.Size = UDim2.fromOffset(420, 70)
	big.Font = Enum.Font.FredokaOne
	big.TextScaled = true
	big.Text = "+" .. NumberFormat(amount)
	big.TextColor3 = GOLD
	big.TextStrokeTransparency = 0.2
	big.ZIndex = 50
	big.Parent = gui
	local scale = Instance.new("UIScale")
	scale.Scale = Juice.reduced() and 1 or 0.4
	scale.Parent = big
	if not Juice.reduced() then
		TweenService:Create(scale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
	task.delay(0.9, function()
		TweenService:Create(big, TweenInfo.new(0.4), { TextTransparency = 1, TextStrokeTransparency = 1, Position = UDim2.fromScale(0.5, 0.36) }):Play()
		task.delay(0.45, function()
			big:Destroy()
		end)
	end)
	if Juice.reduced() then
		return
	end
	-- Lluvia de monedas hacia el contador: más monedas cuanto más vendes (con tope).
	local count = math.clamp(math.floor(math.log10(math.max(amount, 1)) * 4) + 4, 4, MAX_COINS)
	local target = box.AbsolutePosition + box.AbsoluteSize * Vector2.new(0.12, 0.5)
	local origin = gui.AbsoluteSize * Vector2.new(0.5, 0.45)
	for i = 1, count do
		task.delay((i - 1) * 0.04, function()
			local coin = Icons.new(gui, "coin", { Size = UDim2.fromOffset(34, 34), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 49 })
			local spread = Vector2.new(math.random(-140, 140), math.random(-80, 60))
			coin.Position = UDim2.fromOffset(origin.X, origin.Y)
			local out = TweenService:Create(coin, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(origin.X + spread.X, origin.Y + spread.Y) })
			out:Play()
			out.Completed:Wait()
			local fly = TweenService:Create(coin, TweenInfo.new(0.45 + math.random() * 0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromOffset(target.X, target.Y), Size = UDim2.fromOffset(20, 20) })
			fly:Play()
			fly.Completed:Wait()
			coin:Destroy()
			if i % 3 == 0 then
				SoundController.play("click", nil, 1.4 + math.random() * 0.4)
			end
		end)
	end
end

------------------------------------------------------------------ YA TE LLEGA
-- button: el botón de Taladros. Late mientras te llegue para el siguiente taladro.
local badge, stroke, pulsing = nil, nil, false
local baseColor, baseThickness
local wasAffordable = nil
function Juice.affordable(button, state)
	if not button then
		return
	end
	local price = state.nextDrillPrice
	local can = price and state.coins >= price or false
	if not badge then
		badge = Instance.new("TextLabel")
		badge.Name = "YaTeLlega"
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		badge.Position = UDim2.new(1, -4, 0, 4)
		badge.Size = UDim2.fromOffset(46, 24)
		badge.BackgroundColor3 = Color3.fromRGB(70, 210, 90)
		badge.Font = Enum.Font.FredokaOne
		badge.TextScaled = true
		badge.Text = "¡YA!"
		badge.TextColor3 = Color3.new(1, 1, 1)
		badge.ZIndex = 20
		Instance.new("UICorner", badge).CornerRadius = UDim.new(1, 0)
		badge.Parent = button
		-- El botón ya tiene su borde: se reutiliza (un GuiObject solo dibuja un UIStroke).
		stroke = button:FindFirstChildOfClass("UIStroke") or Instance.new("UIStroke", button)
		baseColor, baseThickness = stroke.Color, stroke.Thickness
	end
	badge.Visible = can
	if can and wasAffordable == false then
		SoundController.play("buy", nil, 1.25)
		punch(button, 0.2)
	end
	wasAffordable = can
	if can and not pulsing then
		pulsing = true
		task.spawn(function()
			stroke.Color = GOLD
			while pulsing do
				local reduced = Juice.reduced()
				stroke.Thickness = 3
				if not reduced then
					TweenService:Create(stroke, TweenInfo.new(0.5, Enum.EasingStyle.Sine), { Thickness = 6, Transparency = 0.5 }):Play()
				end
				task.wait(0.5)
				if not reduced then
					TweenService:Create(stroke, TweenInfo.new(0.5, Enum.EasingStyle.Sine), { Thickness = 3, Transparency = 0 }):Play()
				end
				task.wait(0.5)
			end
			stroke.Color, stroke.Thickness, stroke.Transparency = baseColor, baseThickness, 0
		end)
	elseif not can then
		pulsing = false
	end
end

return Juice
