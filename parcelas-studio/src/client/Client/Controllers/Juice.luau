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
local DE_MUNDO = 0.7 -- s que tardan en llegarte las monedas del puesto (FxVenta): las del contador salen después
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
-- Las monedas que vuelan salen de una reserva: antes se creaban y se tiraban hasta catorce en cada venta.
local libres: { GuiObject } = {}
local function toma(gui: ScreenGui): GuiObject
	while #libres > 0 do
		local coin = table.remove(libres) :: GuiObject
		if coin.Parent == gui then
			coin.Size = UDim2.fromOffset(34, 34)
			coin.Visible = true
			return coin
		end
	end
	local coin = Icons.new(gui, "coin", { Size = UDim2.fromOffset(34, 34), AnchorPoint = Vector2.new(0.5, 0.5), ZIndex = 49 })
	coin.Active = false
	return coin
end

local rest = nil -- deja la ficha como la puso Cabina (el importe solo está de paso)
function Juice.sold(box, amount, compact)
	local gui = box and box:FindFirstAncestorOfClass("ScreenGui")
	local balance = box and box:FindFirstChild("Valor")
	if not gui or not balance then
		return
	end
	-- El importe va dentro de la propia ficha, centrado con la cifra. Con rótulo («MONEDAS») ocupa su
	-- línea; sin él (pantallas pequeñas) la cifra y el importe se reparten el alto.
	local gain = box:FindFirstChild("ImporteVenta")
	if not gain then
		gain = Instance.new("TextLabel")
		gain.Name = "ImporteVenta"
		gain.BackgroundTransparency = 1
		gain.AnchorPoint = Vector2.new(0, 0.5)
		gain.TextXAlignment = Enum.TextXAlignment.Center
		gain.Font = Enum.Font.FredokaOne
		gain.TextScaled = true
		gain.TextColor3 = Color3.fromRGB(127, 245, 157)
		gain.TextStrokeTransparency = 0.2
		gain.ZIndex = 5
		gain.Parent = box
	end
	if rest then
		rest() -- otra venta seguida: primero se recoge la anterior
	end
	local turn = (gain:GetAttribute("Turno") or 0) + 1
	gain:SetAttribute("Turno", turn)
	gain.Text = "+" .. NumberFormat(amount)
	gain.Visible = true
	local title = box:FindFirstChild("Rotulo")
	if title and title.Visible then
		local outline = title.TextStrokeTransparency
		gain.Position = title.Position
		gain.Size = UDim2.new(title.Size.X, UDim.new(0, 17))
		title.TextTransparency, title.TextStrokeTransparency = 1, 1
		rest = function()
			rest = nil
			gain.Visible = false
			title.TextTransparency, title.TextStrokeTransparency = 0, outline
		end
	else
		local at, size = balance.Position, balance.Size
		local low = UDim2.new(at.X, UDim.new(0.5, 9))
		balance.Position, balance.Size = low, UDim2.new(size.X, UDim.new(0, 18))
		gain.Position = UDim2.new(at.X, UDim.new(0.5, -9))
		gain.Size = UDim2.new(size.X, UDim.new(0, 17))
		rest = function()
			rest = nil
			gain.Visible = false
			if balance.Position == low then -- si entretanto ha cambiado la pantalla, Cabina ya lo ha recolocado
				balance.Position, balance.Size = at, size
			end
		end
	end
	task.delay(1.6, function()
		if gain.Parent and gain:GetAttribute("Turno") == turn and rest then
			rest()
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
	local espera = if script.Parent:FindFirstChild("FxVenta") then DE_MUNDO else 0
	for i = 1, count do
		task.delay(espera + (i - 1) * 0.035, function()
			if not gui.Parent then
				return
			end
			local coin = toma(gui)
			local spread = Vector2.new(math.random(-70, 70), math.random(-50, 20))
			coin.Position = UDim2.fromOffset(origin.X, origin.Y)
			local out = TweenService:Create(coin, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Position = UDim2.fromOffset(origin.X + spread.X, origin.Y + spread.Y) })
			out:Play()
			out.Completed:Wait()
			local fly = TweenService:Create(coin, TweenInfo.new(flight + math.random() * 0.08, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = UDim2.fromOffset(target.X, target.Y), Size = UDim2.fromOffset(20, 20) })
			fly:Play()
			fly.Completed:Wait()
			coin.Visible = false
			table.insert(libres, coin)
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
		-- Dentro del ancho del botón: lo que sobresalía a la derecha quedaba debajo de Vender.
		badge.AnchorPoint = Vector2.new(1, 0.5)
		badge.Position = UDim2.new(1, 2, 0, 5)
		badge.Size = UDim2.fromOffset(44, 22)
		badge.BackgroundColor3 = Color3.fromRGB(70, 210, 90)
		badge.Font = Enum.Font.FredokaOne
		badge.TextScaled = true
		badge.Text = "¡YA!"
		badge.TextColor3 = Color3.new(1, 1, 1)
		badge.ZIndex = 20
		Instance.new("UICorner", badge).CornerRadius = UDim.new(1, 0)
		local rim = Instance.new("UIStroke")
		rim.Thickness, rim.Color, rim.ApplyStrokeMode = 2, Color3.fromRGB(8, 18, 33), Enum.ApplyStrokeMode.Border
		rim.Parent = badge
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
