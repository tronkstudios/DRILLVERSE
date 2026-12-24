-- Recompensa visible en la interfaz (guía, secciones 3 y 5; bóveda: "numbers rising every
-- few seconds", "always show the next purchase with its price"):
--   * El contador de monedas sube rodando y da un pequeño salto al ganar.
--   * Al vender, el importe comparte espacio con el saldo y vuelan monedas desde el jugador al
--     contador (también en móvil, menos monedas).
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
local Motion = require(script.Parent.Motion)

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
	rollId += 1 -- una compra también cancela el recuento de la venta anterior
	if shown == nil or value <= shown or Juice.reduced() then
		shown = value
		label.Text = NumberFormat(value)
		return
	end
	local from, to = shown, value
	shown = value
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
function Juice.sold(box, amount, compact)
	local gui = box and box:FindFirstAncestorOfClass("ScreenGui")
	local balance = box and box:FindFirstChild("Valor")
	if not gui or not balance then
		return
	end
	-- Dos líneas dentro de la propia ficha. Deja libre la barra de la siguiente compra.
	local gain = box:FindFirstChild("ImporteVenta")
	if not gain then
		gain = Instance.new("TextLabel")
		gain.Name = "ImporteVenta"
		gain.BackgroundTransparency = 1
		gain.Position = UDim2.fromOffset(36, 21)
		gain.Size = UDim2.new(1, -36, 0, 18)
		gain.Font = Enum.Font.FredokaOne
		gain.TextScaled = true
		gain.TextColor3 = Color3.fromRGB(127, 245, 157)
		gain.TextStrokeTransparency = 0.2
		gain.ZIndex = 3
		gain.Parent = box
	end
	local turn = (gain:GetAttribute("Turno") or 0) + 1
	gain:SetAttribute("Turno", turn)
	gain.Text = "+" .. NumberFormat(amount)
	gain.Visible = true
	balance.Position = UDim2.fromOffset(38, 11)
	task.delay(1.6, function()
		if gain.Parent and gain:GetAttribute("Turno") == turn then
			gain.Visible = false
			balance.Position = UDim2.new(0, 38, 0.5, 0)
		end
	end)
	if Juice.reduced() then
		-- Sin vuelo: el contador cambia de color un momento (bóveda, «reduced motion»).
		local before = balance.TextColor3
		balance.TextColor3 = Color3.fromRGB(127, 245, 157)
		task.delay(0.35, function()
			if balance.Parent then
				balance.TextColor3 = before
			end
		end)
		return
	end
	-- Lluvia de monedas desde el jugador (donde está el puesto) hasta el contador: más monedas
	-- cuanto más vendes, con tope (menos en móvil, para ir a 60 fps). El vuelo dura según la raíz
	-- de la distancia (Motion.flyTime) y nada captura toques.
	local count = math.clamp(math.floor(math.log10(math.max(amount, 1)) * 4) + 4, 4, if compact then 6 else MAX_COINS)
	local target = box.AbsolutePosition + box.AbsoluteSize * Vector2.new(0.12, 0.5) - gui.AbsolutePosition
	local origin = Vector2.new(target.X, target.Y + 90)
	local camera = workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if camera and root then
		local point, onScreen = camera:WorldToViewportPoint(root.Position + Vector3.new(0, 2, 0))
		if onScreen then
			origin = Vector2.new(point.X, point.Y) - gui.AbsolutePosition
		end
	end
	local flight = Motion.flyTime((origin - target).Magnitude)
	for i = 1, count do
		task.delay((i - 1) * 0.035, function()
			local coin = Icons.new(gui, "coin", { Size = UDim2.fromOffset(34, 34), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 49 })
			if coin:IsA("GuiObject") then
				coin.Active = false
			end
			local spread = Vector2.new(math.random(-70, 70), math.random(-50, 20))
			coin.Position = UDim2.fromOffset(origin.X, origin.Y)
			local out = TweenService:Create(coin, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(origin.X + spread.X, origin.Y + spread.Y) })
			out:Play()
			out.Completed:Wait()
			local fly = TweenService:Create(coin, TweenInfo.new(flight + math.random() * 0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromOffset(target.X, target.Y), Size = UDim2.fromOffset(20, 20) })
			fly:Play()
			fly.Completed:Wait()
			coin:Destroy()
			if i == count then
				punch(box, 0.12) -- el contador recibe la última moneda
			end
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
	-- Se destaca una vez (sonido y golpe) y queda un borde dorado fijo mientras te llegue: nada de
	-- parpadeos en bucle que compitan con el juego.
	if can then
		stroke.Color, stroke.Thickness = GOLD, math.max(baseThickness or 3, 3)
	else
		stroke.Color, stroke.Thickness = baseColor, baseThickness
	end
end

return Juice
