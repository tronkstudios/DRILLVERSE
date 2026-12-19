-- Momento de revelación: enseña en grande lo que acaba de dar el servidor (remoto "Reveal" de
-- VeinService): vetas misteriosas, minerales nuevos, raros del álbum y brillantes.
--   * Cuanto más raro, más espectáculo: común = tarjeta corta; raro o mejor = la rareza sube
--     peldaño a peldaño desde Común y luego se abre con destello y confeti de su color.
--   * Una a la vez, en cola. No tapa el centro ni captura clics: se puede seguir picando.
--   * La rareza va escrita, no solo en color. Con movimiento reducido no hay temblor ni destello.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Firmas = require(Shared.Firmas)
local Minerals = require(Shared.Config.Minerals)
local MineralModels = require(Shared.MineralModels)
local IconosTexto = require(Shared.IconosTexto)
local Ui = require(script.Parent.Ui)
local UiKit = require(script.Parent.UiKit)
local Juice = require(script.Parent.Juice)
local Hotbar = require(script.Parent.HotbarController)
local SoundController = require(script.Parent.SoundController)

local player = Players.LocalPlayer
local RevealController = {}

local WIDTH, HEIGHT = 280, 64
local HOLD = { 1.1, 1.3, 1.9, 2.3, 3, 4.5 }         -- s a la vista según la rareza
local SUSPENSE = { 0, 0, 0.45, 0.6, 0.85, 1.3 }     -- s de "?" antes de abrirse
local CONFETTI = { 0, 0, 10, 16, 26, 44 }
local MAX_QUEUE = 6

local gui, queue, busy = nil, {}, false
local compact = false

-- Cada mineral, tesoro o premio suena con su propia melodía (Shared/Firmas).
local function sound(info)
	SoundController.play(Firmas.forReveal(info))
end

local function tween(object, time, goal, style, direction)
	local t = TweenService:Create(object, TweenInfo.new(time, style or Enum.EasingStyle.Quad, direction or Enum.EasingDirection.Out), goal)
	t:Play()
	return t
end

local function confetti(color, count)
	for _ = 1, count do
		local bit = Ui.make("Frame", gui, {
			Size = UDim2.fromOffset(math.random(7, 13), math.random(7, 13)), AnchorPoint = Vector2.new(0.5, 0.5),
			Position = gui.Holder.Position, BorderSizePixel = 0, ZIndex = 1,
			BackgroundColor3 = color:Lerp(Color3.new(1, 1, 1), math.random() * 0.5), Rotation = math.random(0, 90),
		})
		local angle, far = math.random() * math.pi * 2, math.random(42, 100)
		tween(bit, 0.8, { Position = bit.Position + UDim2.fromOffset(math.cos(angle) * far, math.sin(angle) * far * 0.6 + 40), Rotation = math.random(180, 540), BackgroundTransparency = 1 })
		task.delay(0.85, bit.Destroy, bit)
	end
end

-- Columna de luz donde estaba la roca (épico o mejor): se ve dónde ha salido.
local function beam(position, color, rarity)
	local high = 30 + rarity * 10
	local pillar = Ui.make("Part", nil, {
		Name = "LuzTesoro", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.Neon,
		Color = color, Transparency = 0.35, Size = Vector3.new(3, high, 3), CFrame = CFrame.new(position + Vector3.new(0, high / 2 - 2, 0)),
	})
	pillar.Parent = workspace
	local time = 0.6 + rarity * 0.3
	tween(pillar, time, { Size = Vector3.new(0.2, high, 0.2), Transparency = 1 })
	task.delay(time + 0.1, pillar.Destroy, pillar)
end

local function show(info)
	local rarity = math.clamp(math.floor(tonumber(info.rarity) or 1), 1, 6)
	local tier = Minerals.RARITY[rarity]
	local reduced = Juice.reduced()
	local holder = gui.Holder
	local card = Ui.frame(holder, { Size = UDim2.fromScale(1, 1), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = Ui.COLORS.panel, ZIndex = 2 })
	Ui.make("UICorner", card, { CornerRadius = UDim.new(0, 14) })
	local border = card:FindFirstChildOfClass("UIStroke")
	border.LineJoinMode = Enum.LineJoinMode.Round
	local scale = Ui.make("UIScale", card, { Scale = reduced and 1 or 0.5 })
	local icon = Ui.make("Frame", card, { Size = UDim2.fromOffset(48, 48), Position = UDim2.fromOffset(8, 8), BackgroundColor3 = Ui.COLORS.row, BorderSizePixel = 0, ZIndex = 3 })
	Ui.make("UICorner", icon, { CornerRadius = UDim.new(0, 12) })
	local mark = Ui.text(icon, { Size = UDim2.new(1, -8, 1, -8), Position = UDim2.fromOffset(4, 4), Text = "?", TextXAlignment = Enum.TextXAlignment.Center, ZIndex = 4 })
	local title = Ui.text(card, { Size = UDim2.new(1, -70, 0, 22), Position = UDim2.fromOffset(63, 3), ZIndex = 3 })
	local detail = Ui.text(card, { Size = UDim2.new(1, -70, 0, 18), Position = UDim2.fromOffset(63, 25), ZIndex = 3 })
	local name = Ui.text(card, { Size = UDim2.new(1, -70, 0, 16), Position = UDim2.fromOffset(63, 44), ZIndex = 3 })
	if not reduced then
		tween(scale, 0.18, { Scale = 1 }, Enum.EasingStyle.Quad)
	end

	local wait_ = if reduced or compact then 0 else SUSPENSE[rarity]
	if wait_ > 0 then
		-- Subida de rareza: la tarjeta sube peldaño a peldaño (Común, Poco común...) hasta la de
		-- verdad, con su color, sus estrellas y un golpecito y un tono más agudo en cada uno.
		-- Es el mismo rato de suspense de antes (SUSPENSE), repartido entre los peldaños.
		title.Text, detail.Text = "¿Qué será?", ""
		local step = math.max(wait_ / rarity, 0.1)
		for rung = 1, rarity - 1 do
			local level = Minerals.RARITY[rung]
			border.Color = level.color
			name.Text, name.TextColor3 = string.rep("★", rung) .. "  " .. level.name .. "...", level.color:Lerp(Color3.new(1, 1, 1), 0.2)
			scale.Scale = 1.05
			tween(scale, step * 0.8, { Scale = 1 }, Enum.EasingStyle.Back)
			SoundController.play("click", nil, 0.9 + rung * 0.15)
			task.wait(step)
		end
	end

	border.Color = tier.color
	title.Text, title.TextColor3 = tostring(info.title or ""), tier.color:Lerp(Color3.new(1, 1, 1), 0.35)
	detail.Text = tostring(info.text or "")
	name.Text, name.TextColor3 = string.rep("★", rarity) .. "  " .. tier.name, tier.color:Lerp(Color3.new(1, 1, 1), 0.2)
	icon.BackgroundColor3 = typeof(info.color) == "Color3" and info.color or tier.color
	mark.Text = "★"
	-- Premios sin mineral (monedas, tuercas, cajas, vales, Bloque de la Suerte): su dibujo.
	local drawing = IconosTexto.texto(info.title) or IconosTexto.texto(info.text)
	local def = type(info.ore) == "string" and MineralModels.find(info.ore)
	if def then -- el mineral o tesoro en 3D
		mark.Visible = false
		icon.BackgroundColor3 = UiKit.tint(tier.color, 0.6)
		UiKit.viewport(icon, MineralModels.build(def), { Size = UDim2.fromScale(1, 1), ZIndex = 4 }, math.rad(35))
	elseif drawing then
		mark.Visible = false
		icon.BackgroundColor3 = UiKit.tint(tier.color, 0.6)
		Ui.icon(icon, drawing, { Size = UDim2.fromOffset(42, 42), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 4 })
	end
	if not reduced and rarity >= 4 and typeof(info.position) == "Vector3" then
		beam(info.position, tier.color, rarity)
	end
	sound(info)
	if not compact and not reduced and rarity >= 3 then
		scale.Scale = 1.04
		tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		local glow = Ui.make("Frame", card, { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 0.25, BorderSizePixel = 0, ZIndex = 5 })
		Ui.make("UICorner", glow, { CornerRadius = UDim.new(0, 14) })
		tween(glow, 0.3, { BackgroundTransparency = 1 })
		confetti(tier.color, CONFETTI[rarity])
	end
	-- Con más en cola, cada una se ve menos rato.
	task.wait(HOLD[rarity] * (#queue > 1 and 0.6 or 1))
	if not reduced then
		-- Salida más rápida que la entrada y sin rebote hacia atrás (bóveda, «UI Motion»).
		tween(scale, 0.14, { Scale = 0 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In).Completed:Wait()
	end
	card:Destroy()
end

local function run()
	if busy then
		return
	end
	busy = true
	player:SetAttribute("DescubrimientoHUD", true)
	while #queue > 0 do
		-- La tarjeta sale en el mismo sitio que el bocadillo de Bujía: espera a que acabe de hablar.
		local since = os.clock()
		while player:GetAttribute("BujiaHabla") and os.clock() - since < 10 do
			task.wait(0.1)
		end
		local ok, err = pcall(show, table.remove(queue, 1))
		if not ok then
			warn("[Reveal]", err)
			for _, child in gui.Holder:GetChildren() do
				if child:IsA("GuiObject") then
					child:Destroy()
				end
			end
		end
	end
	busy = false
	player:SetAttribute("DescubrimientoHUD", nil)
end

-- Si se llena la cola, se cae la menos rara.
local function push(info)
	if type(info) ~= "table" then
		return
	end
	table.insert(queue, info)
	if #queue > MAX_QUEUE then
		local lowest = 1
		for i, other in queue do
			if (other.rarity or 1) < (queue[lowest].rarity or 1) then
				lowest = i
			end
		end
		table.remove(queue, lowest)
	end
	task.spawn(run)
end

function RevealController.start()
	gui = Ui.make("ScreenGui", nil, { Name = "Revelacion", ResetOnSpawn = false, DisplayOrder = 8, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	local holder = Ui.make("Frame", gui, {
		Name = "Holder", Size = UDim2.fromOffset(WIDTH, HEIGHT), AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.fromScale(0.5, 1), BackgroundTransparency = 1, Active = false,
	})
	local scale = Ui.make("UIScale", holder, {})
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.SafeAreaCompatibility = Enum.SafeAreaCompatibility.None
	local function place()
		local view = gui.AbsoluteSize
		local m = Hotbar.metrics(view.X, view.Y)
		compact = m.compact
		scale.Scale = math.min(if compact then 0.86 else 1, m.prizeWidth / (WIDTH + 16))
		holder.Position = UDim2.new(0.5, 0, 1, -m.prizes)
	end
	local function visibility()
		gui.Enabled = not player:GetAttribute("VentanaCentro")
	end
	gui.Parent = player:WaitForChild("PlayerGui")
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(place)
	player:GetAttributeChangedSignal("VentanaCentro"):Connect(visibility)
	visibility()
	place()
	ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Reveal").OnClientEvent:Connect(push)
end

return RevealController
