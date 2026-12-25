-- Cliente de la fase de mechas: botón "Llamar al mecha", taladrar y atacar desde la
-- cabina, cámara y quick time del choque de taladros, y todos los efectos.
-- El cliente solo pide; el servidor (MechaService) decide.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Mecha.MechaConfig)
local MechaModels = require(Shared.Mecha.MechaModels)
local NumberFormat = require(Shared.NumberFormat)
local Icons = require(Shared.Icons)

local Controls = require(script.Parent.Controles)
local MecaMina = require(script.Parent.MecaMinaController) -- el meca de mina (tamaño pequeño, sin combate)
local Piloto = require(script.Parent.MecaMinaPiloto)
local player = Players.LocalPlayer
local Combat = Config.Combat
local Ride = Config.Ride
local RGB = Color3.fromRGB
local UP = Vector3.new(0, 1, 0)

local MechaController = {}

local actionRemote, eventRemote
local gui, padButton, hpFrame, hpFill, hpText, banner, hint, fade, hurt
local clashFrame, clashFill, clashTimer, clashCount, clashButton
local abilityButton, abilityCover, abilityIcon
local flyButton, callButton, combineButton
local hpName, hpPower, energyFill
local card, cineTop, cineBottom
local flameCube -- (definida más abajo, con las animaciones)
local inviteUntil = 0   -- hasta cuándo vale la petición de fusión que te han hecho
local allyNear = false  -- hay otro mecha de jugador cerca para combinar
local flight = nil -- vuelo en curso: { attachment, velocity, align, current, boosting, streakAt }
local abilityReadyAt = 0

local state = { mounted = false, unlocked = false, hp = 0, maxHp = 0, power = 0 }
local currentPad = nil
local holding = false
local pilotInput, drive
local pointer = Vector2.zero
local lastDrill, lastAttack = 0, 0
local shake = 0
local spinBoostUntil = 0
local clash = nil       -- quick time en curso
local parachuteUntil = 0
local skyZone = nil
local baseFov = 70
local dockStatue, dockKey = nil, nil
local boarding = false
local savedEnvironment = nil
local savedCamera = nil
local dashing = false
local shopFrame, renderShop -- tienda de mechas (más abajo)
local buildEndsAt = 0

-- Combate con mechas (enemigos, pilotos y choque): apagado mientras Config/Combate no diga lo contrario. Si el módulo no
-- está, también; Config.COMBATE_SIEMPRE lo enciende sin él.
local function hayCombate()
	local ajuste = Shared.Config:FindFirstChild("Combate")
	return (Config :: any).COMBATE_SIEMPRE == true or (ajuste ~= nil and (require(ajuste) :: any).ON ~= false)
end

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function new(class, props, parent)
	local instance = Instance.new(class)
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local function character()
	local char = player.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local root = char and char:FindFirstChild("HumanoidRootPart")
	if humanoid and root then
		return root, humanoid
	end
	return nil
end

local function myMecha()
	for _, model in CollectionService:GetTagged("Mecha") do
		if (model:GetAttribute("OwnerUserId") == player.UserId or model:GetAttribute("GunnerUserId") == player.UserId) and not model:HasTag("MechaPilot") then
			return model
		end
	end
	return nil
end

local function drillTip(model)
	local tip = model and model:FindFirstChild("DrillTip", true)
	return tip and tip.WorldPosition or nil
end

------------------------------------------------------------------ EFECTOS
local function addShake(amount, position)
	if position then
		local distance = (workspace.CurrentCamera.CFrame.Position - position).Magnitude
		amount *= math.clamp(1 - distance / 400, 0, 1)
	end
	shake = math.max(shake, amount)
end

-- Explosión de cubitos en un punto.
local function burst(position, color, count, size, speed)
	local part = new("Part", {
		Anchored = true, CanCollide = false, CanQuery = false, Transparency = 1,
		Size = Vector3.one, Position = position,
	}, workspace)
	local emitter = new("ParticleEmitter", {
		Color = ColorSequence.new(color),
		Size = NumberSequence.new(size, 0),
		Speed = NumberRange.new(speed * 0.5, speed),
		SpreadAngle = Vector2.new(180, 180),
		Lifetime = NumberRange.new(0.5, 1.1),
		Acceleration = Vector3.new(0, -60, 0),
		Shape = Enum.ParticleEmitterShape.Box,
		Rotation = NumberRange.new(0, 360),
		RotSpeed = NumberRange.new(-200, 200),
		LightEmission = 0.4,
		Rate = 0,
	}, part)
	emitter:Emit(count)
	Debris:AddItem(part, 2)
end

-- Destello en cruz hecho de bloques de neón (el del choque de taladros).
local function flash(position, color, size, seconds)
	local model = new("Model", { Name = "Destello" }, workspace)
	for i = 0, 3 do
		local beam = new("Part", {
			Anchored = true, CanCollide = false, CanQuery = false, CastShadow = false,
			Material = Enum.Material.Neon, Color = color,
			Size = Vector3.new(size * 0.12, size, size * 0.12),
			CFrame = CFrame.new(position) * CFrame.Angles(0, 0, math.rad(i * 45)),
		}, model)
		TweenService:Create(beam, TweenInfo.new(seconds), {
			Size = Vector3.new(0.05, size * 2.2, 0.05), Transparency = 1,
		}):Play()
	end
	local core = new("Part", {
		Anchored = true, CanCollide = false, CanQuery = false, CastShadow = false,
		Material = Enum.Material.Neon, Color = Color3.new(1, 1, 1),
		Size = Vector3.one * size * 0.5, Position = position,
	}, model)
	new("PointLight", { Color = color, Range = size * 4, Brightness = 4 }, core)
	TweenService:Create(core, TweenInfo.new(seconds), { Size = Vector3.one * 0.1, Transparency = 1 }):Play()
	Debris:AddItem(model, seconds + 0.1)
end

-- Onda expansiva cuadrada a ras de suelo: cuatro barras de neón que se abren.
local function shockwave(position, radius, color, seconds)
	local model = new("Model", { Name = "Onda" }, workspace)
	local thick = math.max(radius * 0.08, 1)
	for i = 0, 3 do
		local angle = i * math.pi / 2
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local bar = new("Part", {
			Anchored = true, CanCollide = false, CanQuery = false, CastShadow = false,
			Material = Enum.Material.Neon, Color = color,
			Size = Vector3.new(thick, thick, thick * 2),
			CFrame = CFrame.lookAt(position + out * 2, position + out * 3),
		}, model)
		TweenService:Create(bar, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Size = Vector3.new(radius * 2, thick * 0.4, thick),
			CFrame = CFrame.lookAt(position + out * radius, position + out * (radius + 1)),
			Transparency = 1,
		}):Play()
	end
	Debris:AddItem(model, seconds + 0.1)
end

-- Rayo recto de neón entre dos puntos que se afina hasta desaparecer.
local function beam(from, to, width, color, seconds)
	local length = (to - from).Magnitude
	if length < 0.5 then
		return
	end
	local part = new("Part", {
		Anchored = true, CanCollide = false, CanQuery = false, CastShadow = false,
		Material = Enum.Material.Neon, Color = color,
		Size = Vector3.new(width, width, length), CFrame = CFrame.lookAt((from + to) / 2, to),
	}, workspace)
	TweenService:Create(part, TweenInfo.new(seconds), { Size = Vector3.new(0.1, 0.1, length), Transparency = 1 }):Play()
	Debris:AddItem(part, seconds + 0.1)
end

-- Taladro gigante de energía: anillos cuadrados que giran y salen disparados hacia delante.
local function energyDrill(origin, direction, length, width, color, seconds)
	local model = new("Model", { Name = "TaladroDeEnergia" }, workspace)
	local rings = 7
	local start = CFrame.lookAt(origin, origin + direction)
	for i = 1, rings do
		local t = (i - 1) / (rings - 1)
		local w = width * (1 - 0.85 * t)
		local ring = new("Part", {
			Anchored = true, CanCollide = false, CanQuery = false, CastShadow = false,
			Material = Enum.Material.Neon, Color = i % 2 == 0 and color or color:Lerp(Color3.new(1, 1, 1), 0.5),
			Transparency = 0.25, Size = Vector3.new(w, w, length * 0.07),
			CFrame = start * CFrame.new(0, 0, -length * 0.25 * t) * CFrame.Angles(0, 0, i * 0.5),
		}, model)
		TweenService:Create(ring, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			CFrame = start * CFrame.new(0, 0, -length * (0.35 + 0.65 * t)) * CFrame.Angles(0, 0, i * 0.5 + 5),
			Transparency = 1,
		}):Play()
	end
	new("PointLight", { Color = color, Range = math.min(width * 4, 60), Brightness = 5 }, model:GetChildren()[1])
	Debris:AddItem(model, seconds + 0.1)
end

-- Explosión grande en tres tiempos (para mechas destruidos).
local function bigExplosion(position, color, scale)
	flash(position, RGB(255, 230, 150), 30 * scale, 0.6)
	burst(position, color, 60, 3 * scale, 110 * math.sqrt(scale))
	shockwave(position - UP * 8 * scale, 45 * scale, RGB(255, 200, 90), 0.7)
	for i = 1, 3 do
		task.delay(i * 0.12, function()
			local offset = Vector3.new(math.random(-8, 8), math.random(-6, 10), math.random(-8, 8)) * scale
			flash(position + offset, RGB(255, 170, 50), 14 * scale, 0.35)
			burst(position + offset, RGB(255, 170, 50), 25, 3 * scale, 70 * math.sqrt(scale))
		end)
	end
end

local function showBanner(text, color, seconds)
	banner.Text = text
	banner.TextColor3 = color or Color3.new(1, 1, 1)
	banner.TextTransparency = 0
	banner.UIStroke.Transparency = 0
	banner.Visible = true
	local stamp = os.clock()
	banner:SetAttribute("Stamp", stamp)
	task.delay(seconds or 1.6, function()
		if banner:GetAttribute("Stamp") == stamp then
			banner.Visible = false
		end
	end)
end

local function screenFlash(frame, transparency, seconds)
	frame.BackgroundTransparency = transparency
	TweenService:Create(frame, TweenInfo.new(seconds), { BackgroundTransparency = 1 }):Play()
end

------------------------------------------------------------------ INTERFAZ
local function buildGui()
	gui = new("ScreenGui", { Name = "MechaHud", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 5 }, player:WaitForChild("PlayerGui"))

	fade = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(1, 1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 20 }, gui)
	hurt = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = RGB(255, 40, 40), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 19 }, gui)

	-- Botón grande de la plataforma: "Llamar al mecha".
	padButton = new("TextButton", {
		AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.fromScale(0.5, 0.8), Size = UDim2.fromOffset(340, 76),
		BackgroundColor3 = RGB(255, 170, 40), Font = Enum.Font.FredokaOne, TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1), Text = "Llamar al mecha", Visible = false, AutoButtonColor = true,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 14) }, padButton)
	new("UIStroke", { Thickness = 4, Color = RGB(120, 70, 0), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, padButton)
	new("UIPadding", { PaddingTop = UDim.new(0, 12), PaddingBottom = UDim.new(0, 12), PaddingLeft = UDim.new(0, 16), PaddingRight = UDim.new(0, 16) }, padButton)
	new("TextLabel", {
		Name = "Key", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 1, 6), Size = UDim2.fromOffset(260, 22),
		BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true, TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0, Text = "[F]  ·  mando: Y",
	}, padButton)
	-- Icono propio a la izquierda del botón: robot, o candado si aún no hay mecha.
	for _, name in { "robot", "lock" } do
		local icon = Icons.new(padButton, name, { AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(0, -34, 0.5, 0), Size = UDim2.fromOffset(60, 60) })
		icon.Name = name == "robot" and "RobotIcon" or "LockIcon"
	end

	-- Panel del mecha: placa con nombre y poder, barra de vida y barra de energía (la
	-- energía es la recarga de la habilidad).
	hpFrame = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 62), Size = UDim2.fromOffset(440, 82),
		BackgroundColor3 = RGB(16, 18, 28), BackgroundTransparency = 0.12, BorderSizePixel = 0, Visible = false,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 12) }, hpFrame)
	-- Debajo de las tarjetas de dinero y mochila, y se encoge como el resto del HUD.
	local hpScale = new("UIScale", {}, hpFrame)
	local function placeHp()
		local view = workspace.CurrentCamera.ViewportSize
		local scale = math.clamp(math.min(view.X / 1000, view.Y / 600), 0.5, 1.25)
		local inset = game:GetService("GuiService"):GetGuiInset().Y
		hpScale.Scale = scale
		hpFrame.Position = UDim2.new(0.5, 0, 0, inset + 16 + math.ceil(82 * scale))
	end
	placeHp()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(placeHp)
	new("UIStroke", { Thickness = 3, Color = RGB(120, 230, 255), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, hpFrame)
	hpName = new("TextLabel", {
		Position = UDim2.fromOffset(44, 6), Size = UDim2.new(0.62, -30, 0, 24), BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0.4, Text = "",
	}, hpFrame)
	Icons.new(hpFrame, "robot", { Position = UDim2.fromOffset(14, 6), Size = UDim2.fromOffset(24, 24) })
	hpPower = new("TextLabel", {
		AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -14, 0, 6), Size = UDim2.new(0.34, 0, 0, 24), BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne, TextScaled = true, TextXAlignment = Enum.TextXAlignment.Right,
		TextColor3 = RGB(255, 220, 70), TextStrokeTransparency = 0.4, Text = "",
	}, hpFrame)
	local hpTrack = new("Frame", {
		Position = UDim2.fromOffset(14, 34), Size = UDim2.new(1, -28, 0, 22), BackgroundColor3 = RGB(44, 48, 64), BorderSizePixel = 0, ClipsDescendants = true,
	}, hpFrame)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, hpTrack)
	hpFill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = RGB(90, 220, 120), BorderSizePixel = 0 }, hpTrack)
	new("UICorner", { CornerRadius = UDim.new(0, 6) }, hpFill)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), RGB(170, 170, 170)) }, hpFill)
	for notch = 1, 9 do -- muescas: la barra se lee como blindaje por tramos
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(notch / 10, 0), Size = UDim2.new(0, 2, 1, 0),
			BackgroundColor3 = RGB(16, 18, 28), BackgroundTransparency = 0.35, BorderSizePixel = 0, ZIndex = 2,
		}, hpTrack)
	end
	hpText = new("TextLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0, Text = "", ZIndex = 3,
	}, hpTrack)
	local energyTrack = new("Frame", {
		Position = UDim2.fromOffset(14, 62), Size = UDim2.new(1, -28, 0, 10), BackgroundColor3 = RGB(44, 48, 64), BorderSizePixel = 0,
	}, hpFrame)
	new("UICorner", { CornerRadius = UDim.new(0, 5) }, energyTrack)
	energyFill = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = RGB(120, 255, 230), BorderSizePixel = 0 }, energyTrack)
	new("UICorner", { CornerRadius = UDim.new(0, 5) }, energyFill)

	-- Cartel de arranque: rótulo pequeño, nombre grande y una línea que se abre.
	card = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.16), Size = UDim2.fromScale(0.5, 0.11),
		BackgroundTransparency = 1, Visible = false, ZIndex = 16,
	}, gui)
	new("TextLabel", {
		Name = "Top", Size = UDim2.fromScale(1, 0.24), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0, Text = "", ZIndex = 16,
	}, card)
	local cardName = new("TextLabel", {
		Name = "Title", Position = UDim2.fromScale(0, 0.26), Size = UDim2.fromScale(1, 0.58), BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne, TextScaled = true, TextColor3 = RGB(255, 220, 70), Text = "", ZIndex = 16,
	}, card)
	new("UIStroke", { Thickness = 5, Color = Color3.new(0, 0, 0) }, cardName)
	new("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.new(1, 1, 1), RGB(255, 190, 90)) }, cardName)
	new("Frame", {
		Name = "Line", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.88), Size = UDim2.fromScale(0, 0.05),
		BackgroundColor3 = RGB(255, 220, 70), BorderSizePixel = 0, ZIndex = 16,
	}, card)
	-- Franjas de cine para la animación de embarque.
	cineTop = new("Frame", { Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 14 }, gui)
	cineBottom = new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, ZIndex = 14 }, gui)

	banner = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.16), Size = UDim2.fromScale(0.5, 0.06),
		BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true, Text = "", Visible = false, ZIndex = 15,
	}, gui)
	new("UIStroke", { Thickness = 4, Color = Color3.new(0, 0, 0) }, banner)

	hint = new("TextLabel", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.23), Size = UDim2.fromOffset(260, 24),
		BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true, TextColor3 = Color3.new(1, 1, 1),
		TextStrokeTransparency = 0, Text = "Acércate más", Visible = false,
	}, gui)

	-- Botón de la habilidad del mecha, con su recarga.
	abilityButton = new("TextButton", {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -150, 1, -40), Size = UDim2.fromOffset(104, 104),
		BackgroundColor3 = RGB(120, 70, 220), Text = "", Visible = false, AutoButtonColor = true, ClipsDescendants = true,
	}, gui)
	new("UICorner", { CornerRadius = UDim.new(0, 18) }, abilityButton)
	new("UIStroke", { Thickness = 4, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, abilityButton)
	abilityIcon = new("TextLabel", {
		Size = UDim2.fromScale(1, 0.7), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1), Text = "", ZIndex = 2,
	}, abilityButton)
	new("TextLabel", {
		Name = "Key", Position = UDim2.fromScale(0, 0.7), Size = UDim2.fromScale(1, 0.28), BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0,
		Text = "[R] · L2", ZIndex = 2,
	}, abilityButton)
	abilityCover = new("Frame", {
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0),
		BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 0.45, BorderSizePixel = 0, ZIndex = 3,
	}, abilityButton)

	-- Mundo abierto: volar y llamar / guardar el mecha donde estés.
	local function square(x, color, icon, keys)
		local button = new("TextButton", {
			AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, x, 1, -40), Size = UDim2.fromOffset(104, 104),
			BackgroundColor3 = color, Text = "", Visible = false, AutoButtonColor = true,
		}, gui)
		new("UICorner", { CornerRadius = UDim.new(0, 18) }, button)
		new("UIStroke", { Thickness = 4, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
		new("TextLabel", {
			Name = "Icon", Size = UDim2.fromScale(1, 0.7), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true,
			TextColor3 = Color3.new(1, 1, 1), Text = icon,
		}, button)
		new("TextLabel", {
			Name = "Key", Position = UDim2.fromScale(0, 0.7), Size = UDim2.fromScale(1, 0.28), BackgroundTransparency = 1,
			Font = Enum.Font.FredokaOne, TextScaled = true, TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0, Text = keys,
		}, button)
		return button
	end
	flyButton = square(-270, RGB(255, 120, 40), "VOLAR", "[G] · L1")
	callButton = square(-390, RGB(60, 170, 255), "MECHA", "[H]")
	combineButton = square(-150, RGB(170, 80, 255), "FUSIÓN", "[B] · R1")
	combineButton.Position = UDim2.new(1, -150, 1, -160) -- encima de la habilidad

	-- Quick time del choque de taladros.
	clashFrame = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Visible = false, ZIndex = 10 }, gui)
	-- Franjas negras de cine.
	new("Frame", { Size = UDim2.fromScale(1, 0.1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0 }, clashFrame)
	new("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0 }, clashFrame)
	local track = new("Frame", {
		Name = "Track", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.13), Size = UDim2.fromScale(0.6, 0.045),
		BackgroundColor3 = RGB(30, 30, 40), BorderSizePixel = 0,
	}, clashFrame)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, track)
	clashFill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = RGB(255, 210, 40), BorderSizePixel = 0 }, track)
	new("UICorner", { CornerRadius = UDim.new(0, 10) }, clashFill)
	clashCount = new("TextLabel", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true,
		TextColor3 = Color3.new(1, 1, 1), TextStrokeTransparency = 0, Text = "", ZIndex = 11,
	}, track)
	local timerTrack = new("Frame", {
		AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.185), Size = UDim2.fromScale(0.6, 0.012),
		BackgroundColor3 = RGB(30, 30, 40), BorderSizePixel = 0,
	}, clashFrame)
	clashTimer = new("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = RGB(255, 80, 80), BorderSizePixel = 0 }, timerTrack)
	clashButton = new("TextButton", {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -48, 1, -60), Size = UDim2.fromOffset(130, 130),
		BackgroundColor3 = RGB(255, 80, 80), Font = Enum.Font.FredokaOne, TextScaled = true, TextColor3 = Color3.new(1, 1, 1),
		Text = "¡PULSA!", ZIndex = 11, Visible = false,
	}, clashFrame)
	new("UICorner", { CornerRadius = UDim.new(0.5, 0) }, clashButton)
	new("UIStroke", { Thickness = 6, Color = Color3.new(1, 1, 1), ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, clashButton)
	new("UIPadding", { PaddingLeft = UDim.new(0, 18), PaddingRight = UDim.new(0, 18) }, clashButton)
	new("UIScale", {}, clashButton)
	new("TextLabel", {
		AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 0, -10), Size = UDim2.fromOffset(300, 20),
		BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextScaled = true, TextColor3 = Color3.new(1, 1, 1),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextStrokeTransparency = 0, Text = "[ESPACIO]  ·  mando: A  ·  toca aquí", ZIndex = 11,
	}, clashButton)
end

local function refreshHud()
	local mina = MecaMina.activo() -- en la mina, ni vida, ni volar, ni fusión, ni poder
	hpFrame.Visible = state.mounted and not mina
	local ability = state.mounted and not mina and state.ability and Config.Abilities[state.ability]
	abilityButton.Visible = ability ~= nil and ability ~= false and not (state.fused and not state.gunner)
	-- En el espacio siempre se vuela (no hay suelo): sin botón de aterrizar.
	local root = character()
	local spaceNow = root ~= nil and Config.inSpace(root.Position)
	flyButton.Visible = state.mounted and not mina and state.canFly == true and not spaceNow
	flyButton.BackgroundColor3 = flight and RGB(255, 60, 60) or RGB(255, 120, 40)
	flyButton.Icon.Text = flight and "ATERRIZAR" or "VOLAR"
	callButton.Visible = state.canFly == true and state.unlocked and not boarding and not MecaMina.manda()
	callButton.Icon.Text = state.mounted and "GUARDAR" or "MECHA"
	-- Fusión: separar si vais combinados, aceptar si te han invitado, o invitar al de al lado.
	local together = state.fused or state.gunner
	local invited = os.clock() < inviteUntil
	combineButton.Visible = state.mounted and not mina and not flight and not clash and (together or invited or allyNear) or false
	combineButton.Icon.Text = together and "SEPARAR" or invited and "ACEPTAR" or "FUSIÓN"
	combineButton.BackgroundColor3 = invited and not together and RGB(60, 200, 110) or RGB(170, 80, 255)
	if ability then
		abilityIcon.Text = ability.icon
	end
	if state.mounted and state.maxHp > 0 then
		local fraction = math.clamp(state.hp / state.maxHp, 0, 1)
		hpFill.Size = UDim2.fromScale(fraction, 1)
		hpFill.BackgroundColor3 = fraction > 0.35 and RGB(90, 220, 120) or RGB(255, 80, 80)
		hpText.Text = NumberFormat(math.max(0, math.floor(state.hp))) .. " / " .. NumberFormat(math.floor(state.maxHp))
		hpName.Text = "" .. string.upper(tostring(state.mechaName or "Mecha"))
		hpPower.Text = "PODER " .. NumberFormat(state.power)
	end
	if drive then drive.layout() end
end

local returnMode = false -- el botón grande es "Volver a tierra" (en el espacio)
local function refreshPadButton()
	returnMode = false
	if not currentPad and not clash and not dashing and not boarding and state.mounted and not state.gunner then
		local root = character()
		if root and Config.inSpace(root.Position) then
			returnMode = true
			padButton.Text = "Volver a tierra"
			padButton.BackgroundColor3 = RGB(60, 170, 255)
			padButton.RobotIcon.Visible = true
			padButton.LockIcon.Visible = false
			padButton.Visible = true
			return
		end
	end
	if not currentPad or clash or dashing or MecaMina.activo() then
		padButton.Visible = false
		return
	end
	local mode = currentPad:GetAttribute("Mode")
	local text, color = "Llamar al mecha", RGB(255, 170, 40)
	if mode == "Hangar" then
		text = "Subir a tu mecha"
	end
	if boarding then
		padButton.Visible = false
		return
	end
	if not state.unlocked then
		text, color = "Aún no tienes mecha", RGB(120, 120, 130)
	elseif state.mounted then
		text = currentPad:GetAttribute("Text") or text
		color = mode == "Hangar" and RGB(120, 130, 150) or RGB(60, 170, 255)
	end
	padButton.Text = text
	padButton.BackgroundColor3 = color
	padButton.RobotIcon.Visible = state.unlocked == true
	padButton.LockIcon.Visible = state.unlocked ~= true
	padButton.Visible = true
end

local function usePad()
	if returnMode and padButton.Visible then
		actionRemote:FireServer("Return")
	elseif currentPad and padButton.Visible then
		actionRemote:FireServer("Pad", currentPad)
	end
end

local function findPad()
	local root = character()
	local best = nil
	if root then
		for _, pad in CollectionService:GetTagged("MechaPad") do
			local owner = pad:GetAttribute("Owner")
			if owner and owner ~= player.UserId then
				continue -- la peana de la parcela de otro
			end
			local offset = root.Position - pad.Position
			if flat(offset).Magnitude < (pad:GetAttribute("Radius") or 30) and math.abs(offset.Y) < 60 then
				best = pad
				break
			end
		end
	end
	if best ~= currentPad then
		currentPad = best
	end
	refreshPadButton()
end

------------------------------------------------------------------ CÁMARA Y ENTORNO
local function applyRideCamera(mounted)
	local _, humanoid = character()
	if mounted then
		if not savedCamera then
			savedCamera = { min = player.CameraMinZoomDistance, max = player.CameraMaxZoomDistance }
		end
		-- Cuanto más grande es el mecha, más se aleja la cámara.
		local mine = myMecha()
		local height = mine and mine:GetAttribute("Height") or 25
		player.CameraMaxZoomDistance = 50 + height * 4
		player.CameraMinZoomDistance = 12 + height * 1.2
	elseif savedCamera then
		player.CameraMinZoomDistance = savedCamera.min
		player.CameraMaxZoomDistance = savedCamera.max
		savedCamera = nil
		if humanoid then
			humanoid.CameraOffset = Vector3.zero
		end
	end
end

------------------------------------------------------------------ AMBIENTE DEL ESPACIO
-- Solo en tu pantalla y solo mientras estás en un sector del espacio: brillo (bloom) y tinte
-- del sector, polvo estelar alrededor de la cámara, estrellas fugaces que cruzan el cielo,
-- balizas que parpadean y rocas que flotan meciéndose.
local spaceFx = nil

-- Desde tierra no se ve nada del espacio: los sectores (con sus planetas de fondo, que son
-- enormes) se guardan en una carpeta local hasta que subes. Así no hay cubos gigantes
-- flotando en el cielo del mapa, y además pesa menos.
local skyStore = nil
local skyHome = {}
local skyShown = nil
local function showSky(visible)
	skyShown = visible
	if not skyStore then
		skyStore = Instance.new("Folder")
		skyStore.Name = "EspacioOculto"
		skyStore.Parent = ReplicatedStorage
	end
	for _, model in CollectionService:GetTagged("SkySector") do
		if visible then
			if model.Parent == skyStore then
				model.Parent = skyHome[model] or workspace
			end
		elseif model.Parent and model.Parent ~= skyStore then
			skyHome[model] = model.Parent
			model.Parent = skyStore
		end
	end
end

local function stopSpaceFx()
	if not spaceFx then
		return
	end
	for _, item in spaceFx.items do
		item:Destroy()
	end
	for model, base in spaceFx.drift do
		if model.Parent then
			model:PivotTo(base)
		end
	end
	spaceFx = nil
end

local function startSpaceFx(zone)
	stopSpaceFx()
	local accent = zone.accent or RGB(150, 200, 255)
	local items = {}
	local bloom = new("BloomEffect", { Name = "BrilloEspacio", Intensity = 0.9, Size = 28, Threshold = 0.92 }, Lighting)
	local tint = new("ColorCorrectionEffect", {
		Name = "TinteEspacio", Contrast = 0.08, Saturation = 0.12,
		TintColor = Color3.new(1, 1, 1):Lerp(accent, 0.08),
	}, Lighting)
	table.insert(items, bloom)
	table.insert(items, tint)
	-- Polvo: una pieza invisible que sigue a la cámara con partículas lentas.
	local dust = new("Part", {
		Name = "PolvoEspacial", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		Transparency = 1, Size = Vector3.new(160, 80, 160), CastShadow = false,
	}, workspace)
	new("ParticleEmitter", {
		Texture = "rbxasset://textures/particles/sparkles_main.dds", Rate = 26, Lifetime = NumberRange.new(4, 7),
		Speed = NumberRange.new(0.5, 2), SpreadAngle = Vector2.new(180, 180), LightEmission = 1,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.35), NumberSequenceKeypoint.new(1, 0) }),
		Color = ColorSequence.new(Color3.new(1, 1, 1), accent), Transparency = NumberSequence.new(0.3),
		Shape = Enum.ParticleEmitterShape.Box, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
	}, dust)
	table.insert(items, dust)
	-- Rocas flotantes del sector en el que estás.
	local drift = {}
	local centre = Config.zoneCFrame(zone).Position
	local reach = Config.zoneSize(zone) * 0.8
	for _, model in CollectionService:GetTagged("SpaceDrift") do
		if model:IsA("Model") and (model:GetPivot().Position - centre).Magnitude < reach * 1.2 then
			drift[model] = model:GetPivot()
		end
	end
	local blink = {}
	for _, part in CollectionService:GetTagged("SpaceBlink") do
		if part:IsA("BasePart") and (part.Position - centre).Magnitude < reach * 1.2 then
			table.insert(blink, part)
		end
	end
	spaceFx = { zone = zone, items = items, dust = dust, drift = drift, blink = blink, nextStar = os.clock() + 1, accent = accent }
end

-- Estrella fugaz: una estela de luz que cruza lejos, de un lado a otro, y se apaga.
local function shootingStar(fx)
	local camera = workspace.CurrentCamera
	local look = camera.CFrame.LookVector
	local side = camera.CFrame.RightVector
	local start = camera.CFrame.Position + look * 1400 + side * math.random(-900, 900) + UP * math.random(250, 700)
	local dir = (side * (math.random() < 0.5 and -1 or 1) + UP * -0.35 + look * (math.random() - 0.5) * 0.4).Unit
	local streak = new("Part", {
		Name = "EstrellaFugaz", Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false,
		Material = Enum.Material.Neon, Color = math.random() < 0.6 and Color3.new(1, 1, 1) or fx.accent,
		Size = Vector3.new(3, 3, 90), CastShadow = false,
		CFrame = CFrame.lookAt(start, start + dir),
	}, workspace)
	local travel = math.random(500, 900)
	local seconds = math.random(8, 14) / 10
	TweenService:Create(streak, TweenInfo.new(seconds, Enum.EasingStyle.Linear), {
		CFrame = CFrame.lookAt(start + dir * travel, start + dir * (travel + 1)), Transparency = 1,
		Size = Vector3.new(1, 1, 40),
	}):Play()
	Debris:AddItem(streak, seconds + 0.1)
end

local function stepSpaceFx(now)
	local fx = spaceFx
	if not fx then
		return
	end
	local camera = workspace.CurrentCamera
	fx.dust.CFrame = CFrame.new(camera.CFrame.Position)
	if now >= fx.nextStar then
		fx.nextStar = now + math.random(15, 45) / 10
		shootingStar(fx)
	end
	for model, base in fx.drift do
		if model.Parent then
			local phase = base.Position.X * 0.01
			model:PivotTo(base * CFrame.new(0, math.sin(now * 0.6 + phase) * 6, 0) * CFrame.Angles(0, (now * 0.08 + phase) % (math.pi * 2), math.sin(now * 0.3 + phase) * 0.08))
		end
	end
	local on = math.floor(now * 1.6) % 2 == 0
	for _, part in fx.blink do
		part.Transparency = on and 0 or 0.85
	end
end

-- En el espacio: noche, sin niebla y con la gravedad y la luz de cada sector
-- (solo para este jugador). zone = zona de espacio en la que estás, o nil.
local function applyEnvironment(zone)
	if zone == skyZone then
		return
	end
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
	if zone and not savedEnvironment then
		savedEnvironment = {
			clock = Lighting.ClockTime, gravity = workspace.Gravity,
			density = atmosphere and atmosphere.Density, ambient = Lighting.OutdoorAmbient,
		}
	end
	skyZone = zone
	if zone then
		startSpaceFx(zone)
	else
		stopSpaceFx()
	end
	refreshHud() -- en el espacio no hay botón de aterrizar
	if zone then
		Lighting.ClockTime = 0
		Lighting.OutdoorAmbient = zone.ambient or RGB(150, 140, 190)
		workspace.Gravity = zone.gravity or 70
		if atmosphere then
			atmosphere.Density = 0
		end
		baseFov = zone.fov or 70
		TweenService:Create(workspace.CurrentCamera, TweenInfo.new(1.5), { FieldOfView = baseFov }):Play()
		showBanner("" .. zone.name, zone.accent, 2.5)
	elseif savedEnvironment then
		Lighting.ClockTime = savedEnvironment.clock
		Lighting.OutdoorAmbient = savedEnvironment.ambient
		workspace.Gravity = savedEnvironment.gravity
		if atmosphere and savedEnvironment.density then
			atmosphere.Density = savedEnvironment.density
		end
		savedEnvironment = nil
		baseFov = 70
		TweenService:Create(workspace.CurrentCamera, TweenInfo.new(1), { FieldOfView = 70 }):Play()
	end
end

------------------------------------------------------------------ TU MECHA EN LA PEANA
-- Delante de la tienda espera el mecha que llevas equipado. Lo dibuja cada cliente,
-- así cada jugador ve el suyo. Desaparece mientras lo pilotas.
-- Tu peana: la de tu parcela si la tienes (mundo abierto); si no, la de la base de mechas.
local function dockPad()
	local shared = nil
	for _, pad in CollectionService:GetTagged("MechaPad") do
		if pad:GetAttribute("Mode") == "Hangar" then
			local owner = pad:GetAttribute("Owner")
			if owner == player.UserId then
				return pad
			elseif owner == nil then
				shared = shared or pad
			end
		end
	end
	return shared
end

local function statueOn(pad, def)
	local statue = MechaModels.mecha(def)
	local base = statue.PrimaryPart
	base.Anchored = true -- el resto cuelga de la base: así respira y gira el taladro
	for _, d in statue:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanQuery = false
		end
	end
	statue:PivotTo(pad.CFrame * CFrame.new(0, pad.Size.Y / 2 + 0.2 * def.scale, 0))
	statue.Parent = workspace
	CollectionService:AddTag(statue, "Mecha")
	return statue
end

-- En las parcelas no se dibujan los mechas: los grandes son del tamaño de un planeta y no
-- caben. Ponlo a true para ver el equipado de cada jugador en su parcela.
local SHOW_PARCEL_MECHAS = false

-- Los mechas equipados de los demás jugadores, cada uno en su parcela.
local otherDocks = {} -- [pad] = { key, statue }
local function refreshOtherDocks()
	for pad, entry in otherDocks do
		if not pad.Parent then
			entry.statue:Destroy()
			otherDocks[pad] = nil
		end
	end
	for _, pad in CollectionService:GetTagged("MechaPad") do
		local owner = pad:GetAttribute("Owner")
		if SHOW_PARCEL_MECHAS and owner and owner ~= player.UserId and pad.Parent then
			local def = Config.Mechas[pad:GetAttribute("Equipped") or 0]
			local key = (def and not pad:GetAttribute("Hidden")) and (def.id .. ":" .. tostring(pad:GetAttribute("Paint"))) or nil
			local entry = otherDocks[pad]
			if (entry and entry.key) ~= key then
				if entry then
					entry.statue:Destroy()
					otherDocks[pad] = nil
				end
				if key and def then
					local statue = statueOn(pad, Config.painted(def, pad:GetAttribute("Paint") or 1))
					statue.Name = "MechaEnSuParcela"
					otherDocks[pad] = { key = key, statue = statue }
				end
			end
		end
	end
end

local function refreshDock()
	local pad = dockPad()
	local def = state.unlocked and state.equipped and Config.Mechas[state.equipped]
	if pad and pad:GetAttribute("Owner") and not SHOW_PARCEL_MECHAS then
		pad = nil -- la peana de tu parcela no enseña el mecha
	end
	local key = (pad and def and not state.mounted and not boarding) and (state.equipped .. ":" .. tostring(state.paint)) or nil
	if key == dockKey then
		return
	end
	dockKey = key
	if dockStatue then
		dockStatue:Destroy()
		dockStatue = nil
	end
	if not key or not pad or not def then
		return
	end
	local statue = statueOn(pad, Config.painted(def, state.paint))
	statue.Name = "MiMechaEnLaPeana"
	dockStatue = statue
end

-- Cinemática de embarque: la cámara rodea al mecha desde abajo mientras subes a la cabina.
-- Cartel de arranque del mecha.
local function titleCard(top, title, color, seconds)
	local stamp = os.clock()
	card:SetAttribute("Stamp", stamp)
	card.Top.Text = top
	card.Title.Text = title
	card.Title.TextColor3 = color
	card.Line.BackgroundColor3 = color
	card.Top.TextTransparency, card.Top.TextStrokeTransparency = 1, 1
	card.Title.TextTransparency, card.Title.UIStroke.Transparency = 1, 1
	card.Title.Position = UDim2.fromScale(0.12, 0.26)
	card.Line.Size = UDim2.fromScale(0, 0.05)
	card.Line.BackgroundTransparency = 0
	card.Visible = true
	local quick = TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(card.Title, quick, { TextTransparency = 0, Position = UDim2.fromScale(0, 0.26) }):Play()
	TweenService:Create(card.Title.UIStroke, quick, { Transparency = 0 }):Play()
	TweenService:Create(card.Top, TweenInfo.new(0.3), { TextTransparency = 0, TextStrokeTransparency = 0 }):Play()
	TweenService:Create(card.Line, TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { Size = UDim2.fromScale(0.7, 0.05) }):Play()
	task.delay(seconds, function()
		if card:GetAttribute("Stamp") ~= stamp then
			return
		end
		local out = TweenInfo.new(0.4)
		TweenService:Create(card.Title, out, { TextTransparency = 1 }):Play()
		TweenService:Create(card.Title.UIStroke, out, { Transparency = 1 }):Play()
		TweenService:Create(card.Top, out, { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
		TweenService:Create(card.Line, out, { BackgroundTransparency = 1 }):Play()
		task.wait(0.45)
		if card:GetAttribute("Stamp") == stamp then
			card.Visible = false
		end
	end)
end

-- Sonidos de la fase de mechas (Config.Sounds). Con position suena en 3D en ese punto.
local function sfx(name, position, pitch)
	local def = Config.Sounds[name]
	if not def then
		return
	end
	local sound = Instance.new("Sound")
	local own = def.id and def.id ~= 0
	sound.SoundId = own and "rbxassetid://" .. tostring(def.id) or def.fallback
	sound.Volume = def.volume or 0.5
	local vary = def.vary or 0
	sound.PlaybackSpeed = (own and 1 or def.speed or 1) * (pitch or 1) * (1 + (math.random() * 2 - 1) * vary)
	local holder = sound
	if position then
		holder = new("Part", { Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, Transparency = 1, Size = Vector3.one, Position = position }, workspace)
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = 40
		sound.RollOffMaxDistance = 600
		sound.Parent = holder
	else
		sound.Parent = SoundService
	end
	sound:Play()
	task.delay(8, function()
		holder:Destroy()
	end)
end

-- Cinemática de embarque, sin rayos ni espirales: la cámara sigue al piloto mientras trepa
-- por el mecha, se acerca a la cabina cuando entra, se sienta y gira la llave, y al
-- arrancar el motor se aleja a un plano desde abajo con el cartel del nombre.
-- climb / key: segundos de trepar y de sentarse y girar la llave (nil en la fusión).
local function boardCinematic(ground, scale, seconds, title, climb, key)
	local camera = workspace.CurrentCamera
	local size = math.max(scale, 0.6)
	local unit = math.max(scale, 1)
	local height = 25 * scale
	local chest = ground * CFrame.new(0, height * 0.55, 0)
	local ignition = climb and (climb + (key or 0)) or seconds * 0.46
	local function view(side, up, front)
		return CFrame.lookAt((ground * CFrame.new(height * side, height * up, -height * front)).Position, chest.Position)
	end
	boarding = true
	padButton.Visible = false
	holding = false
	local bars = TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(cineTop, bars, { Size = UDim2.fromScale(1, 0.1) }):Play()
	TweenService:Create(cineBottom, bars, { Size = UDim2.fromScale(1, 0.1) }):Play()
	camera.CameraType = Enum.CameraType.Scriptable
	local began = os.clock()
	if climb then
		-- Sigue al piloto: de lado y algo por debajo mientras trepa; al entrar en la cabina
		-- se acerca hasta verlo sentarse y girar la llave a través del cristal.
		local floorY = 16.2 * scale
		local cabinEye = (ground * CFrame.new(3 * unit, floorY + 3 * unit, -(2.65 * unit + 7 + 3 * unit))).Position
		local cabinLook = (ground * CFrame.new(0, floorY + 2 * unit, -2.5 * unit)).Position
		local back = math.clamp(height * 0.55, 13, 60)
		local connection
		connection = RunService.RenderStepped:Connect(function()
			local t = os.clock() - began
			local char = player.Character
			local root = char and char:FindFirstChild("HumanoidRootPart")
			if t >= ignition or not boarding or not root then
				connection:Disconnect()
				return
			end
			local turn = t / ignition
			local local_ = ground:PointToObjectSpace(root.Position)
			local eye = (ground * CFrame.new(back * (0.95 - 0.5 * turn), math.max(local_.Y - 1.5 + 4 * turn, 2.5), -(back * (0.75 + 0.2 * turn) + 3 * scale))).Position
			local follow = CFrame.lookAt(eye, root.Position + UP * 0.8)
			local close = math.clamp((t - (climb - 0.9)) / 0.9, 0, 1)
			close = close * close * (3 - 2 * close)
			if t >= climb + 0.3 then
				-- La boca ya se ha cerrado: plano dentro de la cabina, con el piloto a los mandos.
				local sway = math.sin(t * 2.2) * 0.08
				camera.CFrame = CFrame.lookAt((ground * CFrame.new(1.5 + sway, floorY + 3.5, -1.9)).Position, (ground * CFrame.new(-0.2, floorY + 2.9, 0.5)).Position)
				camera.FieldOfView = 76
				return
			end
			camera.CFrame = follow:Lerp(CFrame.lookAt(cabinEye, cabinLook), close)
			camera.FieldOfView = 62 - 12 * close
		end)
	else
		camera.CFrame = view(1, 0.1, 1.6)
		TweenService:Create(camera, TweenInfo.new(ignition, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { CFrame = view(-0.6, 0.3, 2) }):Play()
	end

	task.delay(ignition, function()
		-- Arranque del motor: polvo en el suelo, un temblor y plano desde los pies hasta la cara.
		shockwave(ground.Position + UP, 40 * size, RGB(225, 215, 195), 0.8)
		burst(ground.Position + UP * 2, RGB(210, 200, 180), 40, 1.6 * size, 50)
		addShake(2)
		sfx("title")
		camera.CFrame = view(0.4, 0.05, 0.9)
		camera.FieldOfView = 62
		TweenService:Create(camera, TweenInfo.new(math.max(seconds - ignition - 0.3, 0.3), Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { CFrame = view(0.22, 0.62, 1.15), FieldOfView = 50 }):Play()
		task.delay(0.25, function()
			titleCard(title or "MECHA ACTIVADO", string.upper(tostring(state.mechaName or "MECHA")), RGB(255, 220, 70), math.max(seconds - ignition - 0.6, 0.8))
		end)
	end)
	task.delay(seconds, function()
		boarding = false
		TweenService:Create(cineTop, bars, { Size = UDim2.fromScale(1, 0) }):Play()
		TweenService:Create(cineBottom, bars, { Size = UDim2.fromScale(1, 0) }):Play()
		camera.CameraType = Enum.CameraType.Custom
		TweenService:Create(camera, TweenInfo.new(0.5), { FieldOfView = baseFov }):Play()
		refreshPadButton()
		refreshHud()
	end)
end

------------------------------------------------------------------ CHOQUE (QUICK TIME)
-- Vista de perfil con las dos puntas en el centro, como en la referencia.
------------------------------------------------------------------ VUELO (MUNDO ABIERTO)
-- El servidor da permiso (evento Flight); el movimiento es de este cliente. Vas hacia donde
-- mira la cámara: W/S avanza y frena, A/D de lado, Espacio sube, Ctrl o C baja, Mayús turbo.
local function stopFlight()
	if not flight then
		return
	end
	flight.attachment:Destroy()
	flight.velocity:Destroy()
	flight.align:Destroy()
	flight = nil
	local _, humanoid = character()
	if humanoid then
		humanoid.PlatformStand = false
		humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	end
	TweenService:Create(workspace.CurrentCamera, TweenInfo.new(0.5), { FieldOfView = baseFov }):Play()
	refreshHud()
end

local function startFlight()
	local root, humanoid = character()
	if not root or not humanoid or flight then
		return
	end
	local attachment = new("Attachment", { Name = "MechaFlight" }, root)
	local velocity = new("LinearVelocity", {
		Attachment0 = attachment, MaxForce = math.huge, RelativeTo = Enum.ActuatorRelativeTo.World,
		VelocityConstraintMode = Enum.VelocityConstraintMode.Vector, VectorVelocity = UP * 60,
	}, root)
	local align = new("AlignOrientation", {
		Mode = Enum.OrientationAlignmentMode.OneAttachment, Attachment0 = attachment,
		MaxTorque = math.huge, Responsiveness = 16, CFrame = root.CFrame.Rotation,
	}, root)
	humanoid.PlatformStand = true
	flight = { attachment = attachment, velocity = velocity, align = align, current = UP * 60, boosting = false, streakAt = 0, streamAt = 0 }
	local mine = myMecha()
	local scale = mine and mine:GetAttribute("Scale") or 1
	local feet = mine and mine:GetPivot().Position or root.Position
	shockwave(feet + UP, 40 * math.max(scale, 0.6), RGB(255, 170, 60), 0.7)
	burst(feet, RGB(220, 210, 190), 30, 1.4 * math.max(scale, 0.6), 40)
	addShake(1.2)
	showBanner("¡A VOLAR!", RGB(255, 190, 70), 1.6)
	refreshHud()
end

local function toggleFlight()
	if state.mounted and state.canFly and flyButton.Visible and not clash and not boarding then
		actionRemote:FireServer("Fly")
	end
end

local function combine()
	if state.mounted and combineButton.Visible then
		actionRemote:FireServer("Combine")
	end
end

local function callMecha()
	if state.canFly and state.unlocked and not clash and not boarding then
		actionRemote:FireServer("Call")
	end
end

local function stepFlight(dt, now)
	if not flight then
		return
	end
	local root, humanoid = character()
	if not root or not humanoid or not state.mounted or not flight.attachment.Parent then
		stopFlight()
		return
	end
	local camera = workspace.CurrentCamera
	local look, right = camera.CFrame.LookVector, camera.CFrame.RightVector
	local ahead = flat(look)
	ahead = ahead.Magnitude > 0.05 and ahead.Unit or flat(root.CFrame.LookVector).Unit
	local move = humanoid.MoveDirection
	local forward, side = move:Dot(ahead), move:Dot(right)
	local up = (drive.rise or UserInputService:IsKeyDown(Enum.KeyCode.Space) or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonA) or humanoid.Jump) and 1 or 0
	local down = (drive.dive or UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.C) or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonB)) and 1 or 0
	local boosting = forward > 0.3 and (drive.boost or UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) or UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL3))
	if Controls.busy() or clash or boarding then
		up,down,forward,side,boosting = 0,0,0,0,false
	end
	local mine = myMecha()
	local scale = mine and mine:GetAttribute("Scale") or 1
	local cruise = Ride.FLY_SPEED * math.max(0.85, math.sqrt(scale))
	local top = cruise * (boosting and Ride.FLY_BOOST or 1)
	local wanted = (look * forward + right * side) * top + UP * (up - down) * cruise * 0.7
	flight.current = flight.current:Lerp(wanted, math.min(1, dt * 3))
	flight.velocity.VectorVelocity = flight.current
	-- Se inclina hacia delante al acelerar y alabea al ir de lado.
	local pitch = math.clamp(forward * flat(flight.current).Magnitude / cruise, -0.5, 1.4) * math.rad(42)
	flight.align.CFrame = CFrame.lookAt(Vector3.zero, ahead) * CFrame.Angles(-pitch, 0, -side * math.rad(24))

	local speed = flight.current.Magnitude
	local rush = math.clamp(speed / (cruise * Ride.FLY_BOOST), 0, 1)
	camera.FieldOfView += (baseFov + 26 * rush - camera.FieldOfView) * math.min(1, dt * 4)
	if boosting and not flight.boosting then
		-- Turbo: anillo de choque detrás y sacudida.
		local behind = root.Position - flight.current.Unit * 20 * scale
		shockwave(behind, 50 * math.max(scale, 0.6), RGB(255, 255, 255), 0.5)
		flash(behind, RGB(255, 200, 90), 14 * math.max(scale, 0.6), 0.3)
		addShake(1.4)
	end
	flight.boosting = boosting
	if boosting then
		addShake(0.25)
	end
	-- Con Streaming activado, pide por adelantado el trozo de mapa hacia el que vas.
	if workspace.StreamingEnabled and speed > 120 and now - flight.streamAt > 0.75 then
		flight.streamAt = now
		local target = root.Position + flight.current * 2.5
		task.spawn(function()
			pcall(function()
				player:RequestStreamAroundAsync(target, 2)
			end)
		end)
	end
	-- Líneas de velocidad: cubos finos que pasan junto a la cámara.
	if rush > 0.45 and now - flight.streakAt > 0.05 then
		flight.streakAt = now
		local direction = flight.current.Unit
		local across = direction:Cross(UP)
		across = across.Magnitude > 0.05 and across.Unit or right
		local spread = 30 + 40 * scale
		local start = camera.CFrame.Position + direction * (120 + speed * 0.3)
			+ across * (math.random() - 0.5) * 2 * spread + across:Cross(direction) * (math.random() - 0.5) * 2 * spread
		local streak = new("Part", {
			Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
			Material = Enum.Material.Neon, Color = Color3.new(1, 1, 1), Transparency = 0.35,
			Size = Vector3.new(0.5, 0.5, 14 + speed * 0.08), CFrame = CFrame.lookAt(start, start + direction),
		}, workspace)
		TweenService:Create(streak, TweenInfo.new(0.3, Enum.EasingStyle.Linear), { Transparency = 1, CFrame = streak.CFrame + direction * -speed * 0.3 }):Play()
		Debris:AddItem(streak, 0.35)
	end
end

local function clashView(riderModel, enemyModel)
	local a, b = drillTip(riderModel), drillTip(enemyModel)
	if not a or not b then
		return nil, nil
	end
	local middle = (a + b) / 2
	local along = flat(b - a)
	if along.Magnitude < 0.1 then
		along = flat(enemyModel:GetPivot().Position - riderModel:GetPivot().Position)
	end
	along = along.Magnitude > 0.1 and along.Unit or Vector3.new(0, 0, -1)
	local side = along:Cross(UP)
	local camera = workspace.CurrentCamera
	if (camera.CFrame.Position - middle):Dot(side) < 0 then
		side = -side -- el lado más cercano a donde ya estaba la cámara
	end
	local scale = math.max(riderModel:GetAttribute("Scale") or 1, enemyModel:GetAttribute("Scale") or 1)
	return CFrame.lookAt(middle + side * 46 * scale + UP * 1.5, middle), middle
end

local function endClash(won)
	local current = clash
	if not current then
		return
	end
	clash = nil
	clashFrame.Visible = false
	local camera = workspace.CurrentCamera
	camera.FieldOfView = current.fov
	camera.CameraType = Enum.CameraType.Custom
	if won then
		showBanner("¡TALADRO GANADOR!", RGB(255, 220, 70), 1.4)
	else
		showBanner("¡Has perdido el choque!", RGB(255, 90, 90), 1.6)
		screenFlash(hurt, 0.4, 0.6)
	end
	refreshPadButton()
end

local function startClash(riderModel, enemyModel, required, intro, seconds)
	local camera = workspace.CurrentCamera
	local view, middle = clashView(riderModel, enemyModel)
	local now = os.clock()
	clash = {
		rider = riderModel, enemy = enemyModel, required = required, presses = 0, lastPress = 0,
		opensAt = now + intro, endsAt = now + intro + seconds, seconds = seconds,
		view = view, fov = camera.FieldOfView, opened = false,
	}
	padButton.Visible = false
	holding = false
	clashFill.Size = UDim2.fromScale(0, 1)
	clashTimer.Size = UDim2.fromScale(1, 1)
	clashCount.Text = "¡CHOQUE DE TALADROS!"
	clashButton.Visible = false
	clashFrame.Visible = true
	-- Pequeña animación: la cámara se va a la vista de perfil y entonces empieza.
	if view and middle then
		camera.CameraType = Enum.CameraType.Scriptable
		TweenService:Create(camera, TweenInfo.new(intro * 0.8, Enum.EasingStyle.Quint, Enum.EasingDirection.Out), { CFrame = view, FieldOfView = 55 }):Play()
		task.delay(intro * 0.8, function()
			if clash and clash.rider == riderModel then
				flash(middle, RGB(255, 255, 255), 14, 0.5)
				addShake(1.2)
			end
		end)
	end
end

local function clashPress()
	local current = clash
	if not current or not current.opened then
		return
	end
	local now = os.clock()
	if now > current.endsAt or now - current.lastPress < 1 / Combat.MAX_PRESS_RATE then
		return
	end
	current.lastPress = now
	current.presses = math.min(current.presses + 1, current.required)
	actionRemote:FireServer("ClashPress")
	clashFill.Size = UDim2.fromScale(current.presses / current.required, 1)
	clashCount.Text = string.format("%d / %d", current.presses, current.required)
	local uiScale = clashButton:FindFirstChildOfClass("UIScale")
	if uiScale then
		uiScale.Scale = 0.85
		TweenService:Create(uiScale, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Scale = 1 }):Play()
	end
	addShake(0.5)
	local a, b = drillTip(current.rider), drillTip(current.enemy)
	if a and b then
		burst((a + b) / 2, RGB(255, 240, 160), 6, 1.2, 60)
	end
end

local function stepClash(now)
	local current = clash
	if not current then
		return
	end
	local camera = workspace.CurrentCamera
	if not current.opened and now >= current.opensAt then
		current.opened = true
		clashButton.Visible = true
		clashCount.Text = string.format("0 / %d", current.required)
	end
	if current.opened then
		clashTimer.Size = UDim2.fromScale(math.clamp((current.endsAt - now) / current.seconds, 0, 1), 1)
		if current.view then
			-- La cámara tiembla y se acerca un poco según vas ganando.
			local push = current.presses / current.required
			camera.CFrame = current.view * CFrame.new((math.random() - 0.5) * shake, (math.random() - 0.5) * shake, -8 * push)
		end
	end
	if now > current.endsAt + 1.5 then
		endClash(false) -- por si se pierde el mensaje del servidor
	end
end

------------------------------------------------------------------ TALADRAR Y ATACAR
local clickable = {} -- [Model] = "target" | "enemy" | "pilot"

local function track(tag, kind)
	for _, model in CollectionService:GetTagged(tag) do
		clickable[model] = kind
	end
	CollectionService:GetInstanceAddedSignal(tag):Connect(function(model)
		clickable[model] = kind
	end)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(function(model)
		clickable[model] = nil
	end)
end

local function underPointer()
	local camera = workspace.CurrentCamera
	-- El centro del mando va en puntos de la vista entera; ratón y dedo, en los de InputObject.Position (sin la barra de Roblox).
	local pad = pilotInput and pilotInput.KeyCode == Enum.KeyCode.ButtonR2
	local ray = if pad then camera:ViewportPointToRay(pointer.X, pointer.Y) else camera:ScreenPointToRay(pointer.X, pointer.Y)
	local list = {}
	for model in clickable do
		table.insert(list, model)
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = list
	local result = workspace:Raycast(ray.Origin, ray.Direction * 900, params)
	local hit = result and result.Instance
	while hit and hit ~= workspace do
		if clickable[hit] then
			return hit, clickable[hit], result.Position
		end
		hit = hit.Parent
	end
	return nil, nil, nil
end

local function sparkAt(position, color)
	spinBoostUntil = os.clock() + 0.5
	burst(position, color, 8, 1.4, 50)
	addShake(0.35)
end

local rigOf -- se define más abajo, con la animación

local function lungeMine()
	local mine = myMecha()
	local rig = mine and rigOf(mine)
	if rig then
		rig.lungeAt = os.clock()
	end
	-- Pequeño golpe de zoom al atacar.
	local camera = workspace.CurrentCamera
	if not clash then
		camera.FieldOfView = baseFov - 4
		TweenService:Create(camera, TweenInfo.new(0.25), { FieldOfView = baseFov }):Play()
	end
end

-- Pide al servidor la habilidad del mecha, apuntando hacia donde mira la cámara.
local function useAbility()
	local ability = state.mounted and state.ability and Config.Abilities[state.ability]
	local now = os.clock()
	if not ability or clash or dashing or now < abilityReadyAt or (state.fused and not state.gunner) then
		return
	end
	abilityReadyAt = now + ability.cooldown
	abilityCover.Size = UDim2.fromScale(1, 1)
	TweenService:Create(abilityCover, TweenInfo.new(ability.cooldown, Enum.EasingStyle.Linear), { Size = UDim2.fromScale(1, 0) }):Play()
	local look = flat(workspace.CurrentCamera.CFrame.LookVector)
	actionRemote:FireServer("Ability", look.Magnitude > 0.1 and look.Unit or nil)
end

local function stepInput(now)
	hint.Visible = false
	if MecaMina.activo() or (not state.mounted and not hayCombate()) then
		return -- el meca de mina pica por su cuenta, y a pie aquí solo se ataca
	end
	if not holding or Controls.busy() or clash or dashing or (state.fused and not state.gunner) then
		return -- en un mecha combinado el piloto solo mueve: ataca el artillero
	end
	local root = character()
	if not root then
		return
	end
	local model, kind, position = underPointer()
	if not model or not position then
		return
	end
	local center = model:GetPivot().Position
	local distance = flat(center - root.Position).Magnitude
	local mine = state.mounted and myMecha() or nil
	local reach = mine and mine:GetAttribute("Range") or 45
	if kind == "target" then
		if not state.mounted then
			return
		end
		if distance > reach + (model:GetAttribute("Radius") or 0) then
			hint.Visible = true
			return
		end
		if now - lastDrill >= 1 / Ride.HITS_PER_SECOND then
			lastDrill = now
			actionRemote:FireServer("Drill", model)
			sparkAt(position, RGB(255, 230, 140))
			lungeMine()
		end
	elseif kind == "enemy" then
		if not state.mounted then
			return
		end
		if distance > reach + (model:GetAttribute("ArmOffset") or 0) then
			hint.Visible = true
			return
		end
		if now - lastAttack >= Combat.ATTACK_COOLDOWN then
			lastAttack = now
			actionRemote:FireServer("Attack", model)
			spinBoostUntil = now + 0.6
			lungeMine()
		end
	elseif kind == "pilot" then
		local range = state.mounted and reach or 14
		if distance > range then
			hint.Visible = state.mounted
			return
		end
		if now - lastAttack >= (state.mounted and Combat.ATTACK_COOLDOWN or 0.4) then
			lastAttack = now
			actionRemote:FireServer("Attack", model)
			spinBoostUntil = now + 0.6
			lungeMine()
		end
	end
end

-- Atraviesas al enemigo: embestida en línea recta hasta el otro lado.
local function drillThrough(center, extra)
	local root = character()
	if not root or dashing then
		return
	end
	dashing = true
	local start = root.Position
	local direction = flat(center - start)
	local distance = direction.Magnitude
	direction = distance > 0.5 and direction.Unit or flat(root.CFrame.LookVector).Unit
	local goal = start + direction * (distance + extra + 18)
	local rotation = CFrame.lookAt(start, start + direction).Rotation
	local began = os.clock()
	local duration = 0.32
	spinBoostUntil = began + 1
	addShake(1.5)
	flash(Vector3.new(center.X, start.Y - 6, center.Z), RGB(255, 240, 160), 22, 0.45)
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local alpha = math.clamp((os.clock() - began) / duration, 0, 1)
		if not root.Parent or root.Anchored then
			alpha = 1
		else
			root.CFrame = CFrame.new(start:Lerp(goal, alpha * alpha * (3 - 2 * alpha))) * rotation
			root.AssemblyLinearVelocity = direction * 40
		end
		if alpha >= 1 then
			connection:Disconnect()
			dashing = false
		end
	end)
end

------------------------------------------------------------------ ANIMACIÓN DE MECHAS
local rigs = setmetatable({}, { __mode = "k" })
local animated = {}
local windups = setmetatable({}, { __mode = "k" }) -- [Model] = hasta cuándo gira rápido

function rigOf(model)
	local rig = rigs[model]
	if rig then
		return rig
	end
	local hipL = model:FindFirstChild("HipL", true)
	local hipR = model:FindFirstChild("HipR", true)
	if not hipL or not hipR or not model.PrimaryPart then
		return nil -- aún no ha llegado entero
	end
	local spins = {} -- uno o dos taladros (motores DrillSpin, DrillSpin2)
	for _, d in model:GetDescendants() do
		if d:IsA("Motor6D") and string.sub(d.Name, 1, 9) == "DrillSpin" then
			table.insert(spins, { motor = d, c0 = d.C0 })
		end
	end
	local waist = model:FindFirstChild("Waist", true)
	rig = {
		hipL = hipL, hipR = hipR, spins = spins,
		waist = waist, w0 = waist and waist.C0, lungeAt = -10, recoilAt = -10, windupFrom = -10, windupTo = -10, step = 1,
		l0 = hipL.C0, r0 = hipR.C0,
		phase = 0, angle = 0, scale = model:GetAttribute("Scale") or 0.2,
		springs = {}, spd = 0, yaw = nil, turn = 0, accel = 0, landAt = -10, steamAt = os.clock() + math.random() * 3,
		vel = Vector3.zero, lastPos = nil,
		nozzles = {}, flameAt = 0, auraAt = 0, fly = 0,
	}
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Nozzle" then
			table.insert(rig.nozzles, d)
		end
	end
	-- Articulaciones opcionales: rodillas, hombros, codos y alas.
	for _, name in { "KneeL", "KneeR", "ShoulderL", "ShoulderR", "ElbowL", "ElbowR", "WingL", "WingR", "LeverL", "LeverR", "AnkleL", "AnkleR", "Tail", "TailTip", "Jaw" } do
		local joint = model:FindFirstChild(name, true)
		-- JawBusy: la mandíbula la mueve la animación de subir al mecha.
		if joint and joint:IsA("Motor6D") and not (name == "Jaw" and model:GetAttribute("JawBusy")) then
			rig[name] = { motor = joint, c0 = joint.C0 }
		end
	end
	rig.twin = #spins > 1
	rigs[model] = rig
	return rig
end

-- Cubo de fuego que sale de un punto, se encoge y se apaga (llamas de tobera, aura).
local FLAME = { RGB(255, 255, 255), RGB(255, 220, 90), RGB(255, 130, 40), RGB(255, 70, 40) }
function flameCube(position, velocity, size, color, seconds)
	local cube = new("Part", {
		Anchored = true, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
		Material = Enum.Material.Neon, Color = color, Size = Vector3.one * size,
		CFrame = CFrame.new(position) * CFrame.Angles(0, math.random() * math.pi, 0),
	}, workspace)
	TweenService:Create(cube, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = position + velocity * seconds, Size = Vector3.one * size * 0.15, Transparency = 0.8,
	}):Play()
	Debris:AddItem(cube, seconds)
end

-- Estela de luz en cada tobera mientras vuela.
local function setTrails(rig, on)
	if on and not rig.trails then
		rig.trails = {}
		for _, nozzle in rig.nozzles do
			local half = nozzle.Size.X / 2
			local a = new("Attachment", { Position = Vector3.new(-half, 0, 0) }, nozzle)
			local b = new("Attachment", { Position = Vector3.new(half, 0, 0) }, nozzle)
			local trail = new("Trail", {
				Attachment0 = a, Attachment1 = b, Lifetime = 0.7, LightEmission = 1, FaceCamera = true,
				Color = ColorSequence.new(nozzle.Color, RGB(255, 140, 40)),
				Transparency = NumberSequence.new(0.2, 1), WidthScale = NumberSequence.new(1, 0.2),
			}, nozzle)
			table.insert(rig.trails, trail)
			table.insert(rig.trails, a)
			table.insert(rig.trails, b)
		end
	elseif not on and rig.trails then
		for _, item in rig.trails do
			item:Destroy()
		end
		rig.trails = nil
	end
end

-- Muelle amortiguado: rig.springs[key] persigue target con inercia (k rigidez, d freno).
local function spring(rig, key, target, dt, k, d)
	local state = rig.springs[key]
	if not state then
		state = { x = target, v = 0 }
		rig.springs[key] = state
	end
	local steps = math.clamp(math.ceil(dt * 120), 1, 6)
	local h = dt / steps
	for _ = 1, steps do
		state.v += (target - state.x) * k * h
		state.v *= math.exp(-d * h)
		state.x += state.v * h
	end
	return state.x
end

local function stepRigs(dt, now)
	local cameraPosition = workspace.CurrentCamera.CFrame.Position
	local mine = state.mounted and myMecha() or nil
	local frameTime = dt
	for model in animated do
		local primary = model.PrimaryPart
		local mina = MecaMina.esMina(model)
		local dt = if primary and mina then MecaMina.turno(model, primary, frameTime) else frameTime -- de lejos, uno de cada tres
		if primary and dt and (primary.Position - cameraPosition).Magnitude < 700 then
			local rig = rigOf(model)
			if rig then
				local speed = flat(primary.AssemblyLinearVelocity).Magnitude
				local flying = model:GetAttribute("Flying") == true
				rig.fly += ((flying and 1 or 0) - rig.fly) * math.min(1, dt * 5)
				setTrails(rig, flying)
				if flying then
					-- Fuego de cubos por las toberas: más largo cuanto más rápido vas.
					local total = primary.AssemblyLinearVelocity.Magnitude
					if now - rig.flameAt > 0.035 then
						rig.flameAt = now
						local push = 30 + math.min(total, 300) * 0.25
						for _, nozzle in rig.nozzles do
							local out = -nozzle.CFrame.UpVector
							local jitter = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 10 * rig.scale
							flameCube(nozzle.Position + out * rig.scale, out * push * math.max(rig.scale, 0.5) + jitter,
								(1.2 + math.random() * 1.4) * rig.scale, FLAME[math.random(#FLAME)], 0.3 + math.random() * 0.15)
						end
					end
					speed = 0 -- en el aire no hay zancadas ni pisadas
				end
				if model:GetAttribute("Aura") and not mina and now - rig.auraAt > 0.06 then
					-- Doble espiral de energía que sube alrededor del mecha definitivo.
					rig.auraAt = now
					local pivot = model:GetPivot()
					local height = 25 * rig.scale
					for strand = 0, 1 do
						local turn = now * 3 + strand * math.pi
						local rise = (now * 0.45 + strand * 0.5) % 1
						local radius = (9 - 4 * rise) * rig.scale
						local at = pivot * Vector3.new(math.cos(turn) * radius, rise * height * 1.15, math.sin(turn) * radius)
						flameCube(at, UP * 6 * rig.scale, 1.1 * rig.scale, strand == 0 and RGB(255, 255, 255) or RGB(120, 255, 200), 0.7)
					end
				end
				-- Todo va con muelles: cada articulación persigue su pose con inercia y un poco
				-- de rebote, así el mecha pesa y no se mueve a saltos. Los grandes, más lentos.
				local heavy = math.sqrt(math.max(rig.scale, 0.6))
				local stiff, damp = 140 / heavy, 15 / math.sqrt(heavy)
				local function sp(key, target, k, d)
					return spring(rig, key, target, dt, (k or 1) * stiff, (d or 1) * damp)
				end
				-- Velocidad real (también de los que mueve el servidor anclados), para las poses de vuelo.
				local pos = primary.Position
				if rig.lastPos and dt > 0 then
					local v = (pos - rig.lastPos) / dt
					if v.Magnitude < 2000 then
						rig.vel = rig.vel:Lerp(v, math.min(1, dt * 6))
					end
				end
				rig.lastPos = pos
				local flySpeed = rig.vel.Magnitude
				local rush = math.clamp(flySpeed / (90 * math.max(rig.scale, 0.6)), 0, 1) * rig.fly -- volando rápido
				local hover = rig.fly * (1 - rush)                                                 -- volando quieto
				local climb = math.clamp(rig.vel.Y / 80, -1, 1) * rig.fly
				-- Velocidad suavizada, aceleración y giro (para inclinarse en las curvas).
				local lastSpd = rig.spd
				rig.spd += (speed - rig.spd) * math.min(1, dt * 6)
				rig.accel += ((rig.spd - lastSpd) / math.max(dt, 1 / 240) - rig.accel) * math.min(1, dt * 4)
				local look = primary.CFrame.LookVector
				local yaw = math.atan2(-look.X, -look.Z)
				if rig.yaw then
					local delta = (yaw - rig.yaw + math.pi) % (math.pi * 2) - math.pi
					rig.turn += (math.clamp(delta / math.max(dt, 1 / 240), -3, 3) - rig.turn) * math.min(1, dt * 5)
				end
				rig.yaw = yaw
				-- Aterrizaje: al dejar de volar, flexiona las rodillas y amortigua.
				if rig.wasFlying and not flying then
					rig.landAt = now
				end
				rig.wasFlying = flying
				local land = math.max(0, 1 - (now - rig.landAt) / 0.6)
				land = land * land

				-- Paso sin patinar ni pedalear: la cadencia sube con la velocidad pero con tope, y a
				-- partir de ahí se alarga la zancada (pierna de unos 9 studs por unidad de tamaño).
				local legLength = 9 * rig.scale
				local cadence = math.clamp(rig.spd / (2.2 * legLength), 0.45, 1.35) / math.sqrt(math.max(rig.scale, 0.6))
				rig.phase += math.pi * 2 * cadence * dt * math.clamp(rig.spd / 3, 0, 1)
				local walk = math.clamp(rig.spd / 16, 0, 1)
				local stride = rig.spd / math.max(cadence, 0.1) -- lo que avanza en un ciclo
				local amplitude = math.clamp(stride / (2.6 * legLength), 0.18, 0.75)
				local swing = math.sin(rig.phase) * walk * amplitude
				-- Volando, las piernas se quedan atrás y tiemblan un poco.
				local trail = rush * (0.55 + math.sin(now * 9) * 0.04) + hover * (0.12 + math.sin(now * 1.7) * 0.1)
				local idle = 1 - math.max(walk, rig.fly)
				local sway = math.sin(now * 0.7 + rig.scale * 5) * idle -- cambia el peso de pierna en reposo
				local hipL = sp("hipL", swing - trail + sway * 0.03)
				local hipR = sp("hipR", -swing - trail * 0.7 - sway * 0.03)
				rig.hipL.C0 = rig.l0 * CFrame.Angles(hipL, 0, 0)
				rig.hipR.C0 = rig.r0 * CFrame.Angles(hipR, 0, 0)
				-- Pisadas: cada vez que una pierna cruza el centro, polvo y temblor según el tamaño.
				local foot = math.sin(rig.phase) >= 0 and 1 or -1
				if foot ~= rig.step then
					rig.step = foot
					if mina then
						if speed > 4 then
							MecaMina.pisada(model, foot)
						end
					elseif speed > 4 and rig.scale >= 0.8 then
						local at = primary.Position - UP * (model == mine and 0 or 11.2 * rig.scale)
						if model == mine then
							at = model:GetPivot().Position
						end
						burst(at, RGB(200, 190, 170), math.floor(4 + 4 * rig.scale), 0.8 * rig.scale, 12 * rig.scale)
						addShake(0.18 * rig.scale, at)
					end
				end
				-- Rodillas: siempre un poco dobladas (postura con peso), más al levantar la pierna,
				-- al aterrizar y recogidas en el aire.
				local lift = math.cos(rig.phase)
				local stance = 0.1 + land * 0.55
				-- Volando: una pierna recogida y la otra estirada (pose de héroe) y, parado en el aire,
				-- las dos cuelgan y se mecen.
				local kneeL = sp("kneeL", math.max(0, lift) * 0.9 * walk + rush * 0.7 + hover * (0.25 + math.sin(now * 1.7) * 0.12) + stance * (1 - rig.fly) + math.max(0, sway) * 0.06)
				local kneeR = sp("kneeR", math.max(0, -lift) * 0.9 * walk + rush * 0.08 + hover * (0.2 - math.sin(now * 1.7) * 0.12) + stance * (1 - rig.fly) + math.max(0, -sway) * 0.06)
				if rig.KneeL then
					rig.KneeL.motor.C0 = rig.KneeL.c0 * CFrame.Angles(-kneeL, 0, 0)
				end
				if rig.KneeR then
					rig.KneeR.motor.C0 = rig.KneeR.c0 * CFrame.Angles(-kneeR, 0, 0)
				end
				-- Tobillos: deshacen el giro de cadera y rodilla para que el pie pise plano; en el
				-- aire, las puntas van hacia abajo.
				if rig.AnkleL then
					rig.AnkleL.motor.C0 = rig.AnkleL.c0 * CFrame.Angles(-hipL + kneeL * (1 - rig.fly) + rig.fly * 1.1, 0, 0)
				end
				if rig.AnkleR then
					rig.AnkleR.motor.C0 = rig.AnkleR.c0 * CFrame.Angles(-hipR + kneeR * (1 - rig.fly) + rig.fly * 0.8, 0, 0)
				end
				-- Cola: ondea siempre, más al andar, y se va hacia fuera en las curvas.
				if rig.Tail then
					local wag = sp("tail", math.sin(now * 2.4 + rig.scale * 3) * (0.18 + 0.25 * walk) - rig.turn * 0.25, 0.5, 0.7)
					rig.Tail.motor.C0 = rig.Tail.c0 * CFrame.Angles(-0.15, wag, 0)
					if rig.TailTip then
						local tip = sp("tailTip", math.sin(now * 2.4 + rig.scale * 3 - 0.9) * (0.25 + 0.3 * walk) - rig.turn * 0.3, 0.4, 0.6)
						rig.TailTip.motor.C0 = rig.TailTip.c0 * CFrame.Angles(-0.1, tip, 0)
					end
				end
				-- Brazos: el del taladro se recoge al cargar y se estira al golpear; el otro
				-- bracea al andar. Volando, uno apunta al frente y el otro va hacia atrás.
				local breathe = math.sin(now * 1.6 + rig.scale * 7)
				local charge = now < rig.windupTo and math.clamp((now - rig.windupFrom) / math.max(rig.windupTo - rig.windupFrom, 0.05), 0, 1) or 0
				local strike = (now - rig.lungeAt) / 0.32
				strike = strike >= 0 and strike < 1 and math.sin(strike * math.pi) or 0
				-- Mandíbula: se abre al cargar el golpe y al golpear, como un rugido.
				if rig.Jaw then
					rig.Jaw.motor.C0 = rig.Jaw.c0 * CFrame.Angles(-sp("jaw", charge * 0.55 + strike * 0.4, 1.5), 0, 0)
				end
				local kick = (now - rig.recoilAt) / 0.4
				kick = kick >= 0 and kick < 1 and math.sin(kick * math.pi) or 0
				-- El golpe va con muelles más vivos (sale rápido y rebota al volver).
				-- Volando rápido el brazo del taladro va estirado al frente; parado en el aire, suelto.
				local drillShoulder = sp("drillShoulder", breathe * 0.05 - charge * 0.45 + strike * 0.55 - kick * 0.3 + rush * 1.25 + hover * (0.25 + breathe * 0.08) - climb * 0.2, 1.8, 0.8)
				local drillElbow = sp("drillElbow", 0.03 + charge * 0.5 - strike * 0.05 + kick * 0.3 + hover * 0.1, 1.8, 0.8)
				local armSwing = sp("armSwing", swing, 0.8, 1)
				if rig.ShoulderR then
					rig.ShoulderR.motor.C0 = rig.ShoulderR.c0 * CFrame.Angles(drillShoulder - armSwing * 0.2, 0, 0.04 + breathe * 0.03 + rig.turn * 0.03)
				end
				if rig.ElbowR then
					rig.ElbowR.motor.C0 = rig.ElbowR.c0 * CFrame.Angles(drillElbow, 0, 0)
				end
				if rig.twin then
					if rig.ShoulderL then
						rig.ShoulderL.motor.C0 = rig.ShoulderL.c0 * CFrame.Angles(drillShoulder + armSwing * 0.2, 0, -0.04 - breathe * 0.03 + rig.turn * 0.03)
					end
					if rig.ElbowL then
						rig.ElbowL.motor.C0 = rig.ElbowL.c0 * CFrame.Angles(drillElbow, 0, 0)
					end
				else
					-- Brazo libre: bracea al andar (desde el hombro), en vuelo rápido va pegado hacia
					-- atrás y parado en el aire se abre para equilibrarse.
					local shoulderL = sp("shoulderL", -swing * 0.8 + breathe * 0.04 - rush * 0.75 + hover * (0.15 - breathe * 0.1) + kick * 0.3 + climb * 0.3, 0.9, 1)
					-- El codo casi estirado; solo se dobla un poco cuando el brazo va adelante.
					local elbowL = sp("elbowL", 0.03 + math.max(0, -swing) * 0.3 * walk + charge * 0.4 + hover * 0.15, 0.6, 0.7)
					local openL = -0.06 - breathe * 0.03 + rig.turn * 0.03 - hover * 0.35 - rush * 0.12
					if rig.ShoulderL then
						rig.ShoulderL.motor.C0 = rig.ShoulderL.c0 * CFrame.Angles(shoulderL, 0, sp("openL", openL, 0.8))
					end
					if rig.ElbowL then
						rig.ElbowL.motor.C0 = rig.ElbowL.c0 * CFrame.Angles(elbowL, 0, 0)
					end
				end
				-- Palancas de la cabina: hacia delante al andar o volar, alternando con la zancada.
				local push = walk * 0.3 + rig.fly * 0.45 + strike * 0.4
				if rig.LeverL then
					rig.LeverL.motor.C0 = rig.LeverL.c0 * CFrame.Angles(-sp("leverL", push + math.sin(rig.phase) * 0.15 * walk + rig.turn * 0.1, 2), 0, 0)
				end
				if rig.LeverR then
					rig.LeverR.motor.C0 = rig.LeverR.c0 * CFrame.Angles(-sp("leverR", push - math.sin(rig.phase) * 0.15 * walk - rig.turn * 0.1, 2), 0, 0)
				end
				-- Alas: plegadas en tierra, abiertas y batiendo en el aire.
				local spread = sp("wings", breathe * 0.03 + rig.fly * (0.35 + math.sin(now * 10) * 0.06), 0.7)
				if rig.WingL then
					rig.WingL.motor.C0 = rig.WingL.c0 * CFrame.Angles(0, 0, -spread)
				end
				if rig.WingR then
					rig.WingR.motor.C0 = rig.WingR.c0 * CFrame.Angles(0, 0, spread)
				end
				-- Cuerpo: respira, carga el peso de una pierna a otra, se inclina al acelerar y en
				-- las curvas, se echa atrás al cargar, embiste al golpear y se agacha al aterrizar.
				if rig.waist and rig.w0 then
					local lean = breathe * 0.02 - walk * 0.08 - math.clamp(rig.accel / 60, -0.12, 0.12)
					local twist = math.sin(rig.phase) * walk * 0.08 - rig.turn * 0.12
					local roll = math.sin(rig.phase) * walk * 0.05 + sway * 0.025 - rig.turn * (0.06 + rig.fly * 0.25) -- alabea en las curvas al volar
					lean += -climb * 0.25 + hover * math.sin(now * 1.1 + rig.scale) * 0.05 -- mira hacia donde sube o baja
					lean += 0.28 * charge
					local lunge = (now - rig.lungeAt) / 0.32
					if lunge >= 0 and lunge < 1 then
						lean -= math.sin(lunge * math.pi) * 0.3
						twist -= math.sin(lunge * math.pi) * 0.35 -- adelanta el hombro del taladro
					end
					local recoil = (now - rig.recoilAt) / 0.4
					if recoil >= 0 and recoil < 1 then
						lean += math.sin(recoil * math.pi) * 0.22
					end
					-- Baja en cada pisada (dos veces por zancada), respira y amortigua al aterrizar.
					local bob = (-(1 - math.cos(rig.phase * 2)) * 0.25 * walk + breathe * 0.06 * idle - land * 0.9) * rig.scale
					rig.waist.C0 = rig.w0 * CFrame.new(0, sp("bob", bob, 1.2), 0)
						* CFrame.Angles(sp("lean", lean, 1.2, 0.9), sp("twist", twist), sp("roll", roll, 0.8))
				end
				-- Vapor en reposo: soplidos de humo por las toberas de la espalda.
				if idle > 0.8 and not mina and now >= rig.steamAt and #rig.nozzles > 0 then
					rig.steamAt = now + 2.5 + math.random() * 3
					for _, nozzle in rig.nozzles do
						for _ = 1, 3 do
							local jitter = Vector3.new(math.random() - 0.5, 0, math.random() - 0.5) * 4 * rig.scale
							flameCube(nozzle.Position, (UP * 10 + jitter) * math.max(rig.scale, 0.5),
								(1 + math.random()) * rig.scale, math.random() < 0.5 and RGB(235, 235, 240) or RGB(200, 205, 215), 1.1 + math.random() * 0.4)
						end
					end
				end
				if mina then
					MecaMina.animar(model, rig, dt, now)
				elseif #rig.spins > 0 then
					local fast = (model == mine and now < spinBoostUntil) or (windups[model] and now < windups[model])
						or (clash and (clash.rider == model or clash.enemy == model))
					rig.angle = (rig.angle + dt * (fast and 34 or 5)) % (math.pi * 2)
					for i, spin in rig.spins do
						spin.motor.C0 = spin.c0 * CFrame.Angles(0, 0, i == 1 and rig.angle or -rig.angle)
					end
				end
			end
		end
	end
end

-- Aviso del enemigo: su taladro se pone rojo y, justo antes de golpear, blanco.
-- Si atacas en ese destello blanco, los dos atacáis a la vez -> choque.
local function showWindup(model, seconds)
	local drill = model:FindFirstChild("Drill")
	if not drill then
		return
	end
	windups[model] = os.clock() + seconds
	local rig = rigOf(model)
	if rig then
		rig.windupFrom = os.clock()
		rig.windupTo = os.clock() + seconds
	end
	local highlight = new("Highlight", {
		FillColor = RGB(255, 60, 60), FillTransparency = 0.25, OutlineColor = RGB(255, 200, 60),
		DepthMode = Enum.HighlightDepthMode.Occluded,
	}, drill)
	task.delay(math.max(seconds - Combat.CLASH_WINDOW, 0), function()
		if highlight.Parent then
			highlight.FillColor = Color3.new(1, 1, 1)
			highlight.FillTransparency = 0
		end
	end)
	Debris:AddItem(highlight, seconds + 0.1)
end

------------------------------------------------------------------ EVENTOS DEL SERVIDOR
local events = {}

function events.State(newState)
	local wasMounted = state.mounted
	local wasTitan = state.mounted and state.modo ~= "mina"
	local wasDriving = wasTitan and not state.gunner
	state = newState
	local titan = state.mounted and state.modo ~= "mina"
	player:SetAttribute("ConMecha", state.mounted or nil)
	if wasMounted ~= state.mounted then Controls.cancel() end
	local driving = titan and not state.gunner
	if driving ~= wasDriving then
		Piloto.sentar(driving)
	end
	if wasTitan and not titan then
		applyRideCamera(false)
	end
	MecaMina.estado(state)
	if titan and not wasTitan then
		applyRideCamera(true)
	end
	if flight and not (state.mounted and state.flying) then
		stopFlight()
	end
	if clash and not state.mounted then
		endClash(false)
	end
	if state.fused or state.gunner then
		inviteUntil = 0
	end
	refreshHud()
	refreshPadButton()
	refreshDock()
	if state.build then
		buildEndsAt = os.clock() + state.build.left
	end
	if shopFrame and shopFrame.Visible then
		renderShop()
	end
end

function events.Flight(on)
	if on then
		startFlight()
	else
		stopFlight()
	end
end

function events.FusionAsk(name, seconds)
	inviteUntil = os.clock() + seconds
	showBanner("" .. tostring(name) .. " quiere combinar mechas: pulsa [B]", RGB(200, 140, 255), 3)
	refreshHud()
	task.delay(seconds + 0.1, refreshHud)
end

-- Fusión (la ven todos): rayos entre los dos mechas, espiral de fuego y estallido final.
-- style (Config.fusionStyle): "dive" picado con espiral, "backpack" el pequeño se acopla a
-- la espalda del grande, "twins" chocan en el aire. Cada uno tiene sus efectos y su final.
function events.Fusion(position, modelA, modelB, scale, color, seconds, style)
	local size = math.max(scale, 0.6)
	local began = os.clock()
	local function pivot(model)
		return typeof(model) == "Instance" and model.Parent and model:GetPivot().Position or nil
	end
	sfx("fusion_fly", position)
	task.spawn(function()
		local ring = 0
		while os.clock() - began < seconds do
			local t = os.clock() - began
			local a, b = pivot(modelA), pivot(modelB)
			if style == "backpack" then
				-- Estela de fuego tras el pequeño y anclajes que se encienden en la espalda.
				if b then
					flameCube(b + UP * 6 * size, -UP * 12 * size, 1.6 * size, color, 0.5)
					flameCube(b + UP * 4 * size, -UP * 8 * size, 1.1 * size, Color3.new(1, 1, 1), 0.4)
				end
				if a and t > seconds * 0.55 then
					burst(a + UP * 16 * size, RGB(255, 220, 110), 2, 0.6 * size, 30)
				end
			elseif style == "twins" then
				-- Anillos que se cierran entre los dos mientras se acercan.
				if a and b and math.floor(t / 0.25) > ring then
					ring = math.floor(t / 0.25)
					local middle = (a + b) / 2 + UP * 12 * size
					shockwave(middle, math.max((a - b).Magnitude * 0.5, 8 * size), ring % 2 == 0 and color or Color3.new(1, 1, 1), 0.35)
				end
				if a then
					flameCube(a + UP * 4 * size, -UP * 10 * size, 1.4 * size, RGB(255, 190, 70), 0.4)
				end
				if b then
					flameCube(b + UP * 4 * size, -UP * 10 * size, 1.4 * size, color, 0.4)
				end
			else
				if a and b then
					beam(a + UP * 12 * size, b + UP * 12 * size, 1.5 * size, color, 0.15)
				end
				for strand = 0, 2 do
					local turn = t * 7 + strand * math.pi * 2 / 3
					local radius = (26 - 20 * t / seconds) * size
					local at = position + Vector3.new(math.cos(turn) * radius, t / seconds * 30 * size, math.sin(turn) * radius)
					burst(at, strand == 0 and Color3.new(1, 1, 1) or color, 3, 1.2 * size, 10)
				end
			end
			addShake(0.4, position)
			task.wait(0.06)
		end
		local centre = pivot(modelA) or position + UP * 14 * size
		sfx("fusion_lock", centre)
		sfx("fusion_boom", centre)
		flash(centre, Color3.new(1, 1, 1), (style == "twins" and 34 or 26) * size, 0.6)
		shockwave(position + UP, 70 * size, color, 0.9)
		if style == "twins" then
			shockwave(centre, 60 * size, Color3.new(1, 1, 1), 0.7)
			shockwave(centre, 90 * size, color, 1)
		elseif style == "backpack" then
			burst(centre + UP * 10 * size, RGB(255, 220, 110), 40, 0.8 * size, 60)
		else
			shockwave(position + UP * 14 * size, 45 * size, Color3.new(1, 1, 1), 0.6)
		end
		burst(centre, color, 60, 2 * size, 70)
		addShake(3, position)
	end)
end

------------------------------------------------------------------ TREPAR AL MECHA
-- El piloto corre al pie del mecha, trepa por la pierna y el pecho mano sobre mano, se
-- cuela por el cristal de la cabina, se sienta y gira la llave. Lo ven todos los jugadores.
-- El recorrido es una curva continua y las posturas se funden unas con otras, sin saltos.
-- Las articulaciones se mueven con Motor6D.Transform en cada paso de física, así que no
-- hace falta ninguna animación subida a Roblox.
local V3 = Vector3.new
local SIT_SEAT_LIFT = 1.5 -- igual que SEAT_LIFT del servidor
local function ease(x)
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end

local function catmull(p0, p1, p2, p3, t)
	local t2, t3 = t * t, t * t * t
	return (p1 * 2 + (p2 - p0) * t + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2 + (p1 * 3 - p0 - p2 * 3 + p3) * t3) * 0.5
end

local function runPose(t)
	local p = t * 13
	local swing, lift = math.sin(p), math.cos(p)
	return {
		Root = V3(-0.3, 0, 0), Waist = V3(-0.1, 0, 0),
		RightHip = V3(0.9 * swing, 0, 0), LeftHip = V3(-0.9 * swing, 0, 0),
		RightKnee = V3(-0.7 + 0.5 * lift, 0, 0), LeftKnee = V3(-0.7 - 0.5 * lift, 0, 0),
		RightShoulder = V3(-0.8 * swing, 0, 0), LeftShoulder = V3(0.8 * swing, 0, 0),
		RightElbow = V3(0.9, 0, 0), LeftElbow = V3(0.9, 0, 0),
	}
end

-- Mano sobre mano: sube un brazo mientras empuja la pierna contraria.
local function climbPose(phase)
	local a = math.sin(phase)
	return {
		Root = V3(-0.1, 0, 0.07 * a), Waist = V3(0.05, 0.16 * a, 0), Neck = V3(0.35, 0, 0),
		RightShoulder = V3(2.35 + 0.55 * a, 0, 0), RightElbow = V3(0.55 - 0.45 * a, 0, 0),
		LeftShoulder = V3(2.35 - 0.55 * a, 0, 0), LeftElbow = V3(0.55 + 0.45 * a, 0, 0),
		RightHip = V3(0.75 - 0.55 * a, 0, 0), RightKnee = V3(-1.05 + 0.6 * a, 0, 0),
		LeftHip = V3(0.75 + 0.55 * a, 0, 0), LeftKnee = V3(-1.05 - 0.6 * a, 0, 0),
	}
end

-- Encogido, pasando las piernas por el hueco de la cabina.
local VAULT_POSE = {
	Root = V3(-0.45, 0, 0), Neck = V3(0.2, 0, 0),
	RightShoulder = V3(1.2, 0, 0), LeftShoulder = V3(1.2, 0, 0), RightElbow = V3(0.4, 0, 0), LeftElbow = V3(0.4, 0, 0),
	RightHip = V3(1.5, 0, 0), LeftHip = V3(1.5, 0, 0), RightKnee = V3(-1.7, 0, 0), LeftKnee = V3(-1.7, 0, 0),
}

-- Sentado con las manos en las palancas (la misma postura que deja el servidor al montar).
-- k (0 a 1): alarga la mano derecha a la consola, gira la llave y vuelve a la palanca.
local function sitPose(k)
	local reach = ease(k / 0.3) * (1 - ease((k - 0.74) / 0.26))
	local twist = ease((k - 0.36) / 0.14)
	return {
		RightHip = V3(math.rad(85), 0, 0), LeftHip = V3(math.rad(85), 0, 0),
		RightKnee = V3(math.rad(-80), 0, 0), LeftKnee = V3(math.rad(-80), 0, 0),
		LeftShoulder = V3(math.rad(60), 0, 0), LeftElbow = V3(math.rad(25), 0, 0),
		RightShoulder = V3(math.rad(60 - 10 * reach), 0, 0), RightElbow = V3(math.rad(25 - 20 * reach), 0, 0),
		RightWrist = V3(0, 1.3 * twist * reach, 0),
		Waist = V3(-0.32 * reach, -0.12 * reach, 0), Neck = V3(-0.18 * reach, 0, 0),
	}
end

local CLIMB_JOINTS = { "Root", "Waist", "Neck", "RightShoulder", "LeftShoulder", "RightElbow", "LeftElbow", "RightWrist", "RightHip", "LeftHip", "RightKnee", "LeftKnee" }

local function mechaOf(userId, except)
	for _, model in CollectionService:GetTagged("Mecha") do
		if model ~= except and model:GetAttribute("OwnerUserId") == userId and model:IsDescendantOf(workspace) then
			return model
		end
	end
	return nil
end

function events.Climb(userId, ground, mechaId, paint, climb, key)
	local who = Players:GetPlayerByUserId(userId)
	local char = who and who.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")
	local def = Config.Mechas[mechaId]
	if not root or not humanoid or not def or typeof(ground) ~= "CFrame" then
		return
	end
	local mine = who == player
	local s = def.scale
	local u = math.max(s, 1)
	local floorY = 16.2 * s
	if mine then
		boarding = true
		refreshDock() -- quita el de la peana: lo sustituye el de abajo, en el mismo sitio
		Piloto.sentar(true)
	end

	-- Mecha parado al que trepar (solo en pantalla). El de verdad lo pone el servidor en el
	-- mismo sitio cuando el piloto ya ha girado la llave.
	local ghost = MechaModels.mecha(Config.painted(def, paint))
	ghost.Name = "MechaEsperando"
	ghost:SetAttribute("JawBusy", true)
	ghost.PrimaryPart.Anchored = true
	for _, d in ghost:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanQuery = false
			d.CanCollide = false
		end
	end
	ghost:PivotTo(ground * CFrame.new(0, 0.2 * s, 0))
	ghost.Parent = workspace
	CollectionService:AddTag(ghost, "Mecha")
	-- Empieza apagado y con la boca cerrada: los ojos se encienden al girar la llave.
	local eyes = {}
	for _, d in ghost:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Eye" then
			table.insert(eyes, { part = d, color = d.Color })
			d.Material = Enum.Material.SmoothPlastic
			d.Color = RGB(22, 24, 32)
		end
	end
	local jawMotor = ghost:FindFirstChild("Jaw", true)
	local jawRest = jawMotor and jawMotor:IsA("Motor6D") and jawMotor.C0 or nil
	local mouth = (ground * CFrame.new(0, floorY + 1.4 * u, -(2.5 * u + 0.6))).Position
	local chestAt = (ground * CFrame.new(0, 13.6 * s, -3.6 * s)).Position

	local joints = {}
	if humanoid.RigType == Enum.HumanoidRigType.R15 then
		for _, d in char:GetDescendants() do
			if d:IsA("Motor6D") and table.find(CLIMB_JOINTS, d.Name) then
				joints[d.Name] = d
			end
		end
	end

	-- Recorrido, en coordenadas del mecha (mira hacia -Z; el piloto trepa por delante).
	local start = ground:PointToObjectSpace(root.Position)
	local stand = math.clamp(start.Y, 2, 6)
	local legX = 2.5 * s
	local front = math.max(4 * s, 2.65 * u) + 1.3
	local points = {
		V3(legX, stand, -(4.4 * s + 2.2)),            -- al pie
		V3(legX, 1.5 * s + stand * 0.6, -(3.7 * s + 1.2)), -- encima del pie
		V3(legX, 5.6 * s, -(2.3 * s + 1.3)),          -- rodilla
		V3(legX * 0.7, 9.6 * s, -(2.9 * s + 1.3)),    -- cadera
		V3(0, 13.2 * s, -front),                      -- pecho
		V3(0, floorY + 2.3, -(2.5 * u + 1.5)),        -- la boca abierta
	}
	local lift = humanoid.RigType == Enum.HumanoidRigType.R15 and SIT_SEAT_LIFT or humanoid.HipHeight + 2
	local seat = V3(0, floorY + lift + root.Size.Y / 2, 0)
	local runTime = 0.6
	local vaultTime = 0.75
	local wallTime = math.max(climb - runTime - vaultTime, 0.5)
	local cycles = math.clamp((floorY + 2.7) / 4.5, 3, 9)
	local faceMech = CFrame.Angles(0, math.pi, 0) * CFrame.Angles(-0.1, 0, 0)
	local toFoot = (points[1] - start) * V3(1, 0, 1)
	local runFace = toFoot.Magnitude > 0.5 and CFrame.lookAt(Vector3.zero, toFoot) or faceMech

	local function place(t)
		if t < runTime then
			local x = t / runTime
			return CFrame.new(start:Lerp(points[1], x * x)) * runFace:Lerp(faceMech, ease((x - 0.45) / 0.55)), 0
		end
		if t < runTime + wallTime then
			local x = (t - runTime) / wallTime
			local phase = cycles * 2 * math.pi * x
			-- Avanza a tirones suaves, uno por cada agarre.
			local along = math.clamp(x - 0.35 / (cycles * 2 * math.pi) * math.sin(2 * phase), 0, 1) * (#points - 1)
			local i = math.min(math.floor(along), #points - 2)
			local p = catmull(points[math.max(i, 1)], points[i + 1], points[i + 2], points[math.min(i + 3, #points)], along - i)
			return CFrame.new(p) * faceMech, phase
		end
		local x = math.clamp((t - runTime - wallTime) / vaultTime, 0, 1)
		local v = 1 - (1 - x) * (1 - x)
		local p = points[#points]:Lerp(seat, v) + V3(0, math.sin(v * math.pi) * 0.7, 0)
		return CFrame.new(p) * CFrame.Angles(0, math.pi * (1 - ease(x)), 0) * CFrame.Angles(-0.1 * (1 - v), 0, 0), cycles * 2 * math.pi
	end

	local vaultAt = runTime + wallTime
	local total = climb + key
	local began = os.clock()
	local turned = false
	local grips = 0
	-- Momentos de efectos y sonido, por orden. Los ve y oye todo el que esté cerca.
	local function steam(at, count)
		burst(at, RGB(235, 238, 245), count, 0.9 * u, 14 * u)
	end
	local cues = {
		{ 0, function()
			sfx("jaw_open", mouth)
			sfx("steam", mouth)
			steam(mouth + ground.RightVector * 2 * u, 10)
			steam(mouth - ground.RightVector * 2 * u, 10)
		end },
		{ 0.15, function()
			sfx("step", root.Position)
		end },
		{ 0.4, function()
			sfx("step", root.Position)
		end },
		{ vaultAt, function()
			sfx("vault", mouth)
		end },
		{ climb + 0.3, function()
			-- La mandíbula se cierra de golpe: chispas, anillo y vapor.
			sfx("jaw_close", mouth)
			burst(mouth, RGB(255, 220, 110), 18, 0.5 * u, 40 * u)
			shockwave(mouth, 7 * u, Color3.new(1, 1, 1), 0.35)
			steam(mouth, 8)
			if mine then
				addShake(0.9)
			end
		end },
		{ climb + 0.45, function()
			sfx("sit", mouth)
		end },
		{ total - 0.25, function()
			-- Arranca el motor: vapor por los hombros, polvo en el suelo y toberas.
			sfx("engine", ground.Position)
			sfx("thrusters", ground.Position)
			for _, side in { -1, 1 } do
				steam((ground * CFrame.new(side * 7 * s, 17 * s, 2 * s)).Position, 16)
				steam((ground * CFrame.new(side * 3 * s, 1.5 * s, -2 * s)).Position, 10)
			end
			shockwave(ground.Position + UP, 30 * math.max(s, 0.6), RGB(225, 215, 195), 0.7)
		end },
	}
	local nextCue = 1
	local connection
	local function finish()
		connection:Disconnect()
		for _, joint in joints do
			joint.Transform = CFrame.identity
		end
		ghost:Destroy()
		if mine and not mechaOf(userId) then
			Piloto.sentar(false) -- no llegó a montar: vuelve a andar normal
		end
	end
	connection = RunService.Stepped:Connect(function()
		local t = os.clock() - began
		if not root.Parent or t > total + 3 or (t > total - 0.2 and mechaOf(userId, ghost)) then
			finish()
			return
		end
		local cf, phase = place(math.min(t, climb))
		root.CFrame = ground * cf
		while cues[nextCue] and t >= cues[nextCue][1] do
			cues[nextCue][2]()
			nextCue += 1
		end
		if jawMotor and jawRest then
			local open = ease(t / 0.6) * (1 - ease((t - climb - 0.05) / 0.25))
			jawMotor.C0 = jawRest * CFrame.Angles(-math.rad(105) * open, 0, 0)
		end
		-- Cada agarre: golpe metálico y polvo en la mano que sube.
		if t > runTime and t < vaultAt and math.floor(phase / math.pi) > grips then
			grips = math.floor(phase / math.pi)
			local hand = (ground * cf * CFrame.new(grips % 2 == 0 and 1 or -1, 2.4, -0.9)).Position
			sfx("grip", hand)
			burst(hand, RGB(200, 200, 205), 3, 0.3, 8)
		end
		-- Mezcla de posturas: correr, trepar, encogerse y sentarse.
		local wRun = 1 - ease((t - (runTime - 0.15)) / 0.3)
		local wSit = ease((t - (climb - 0.35)) / 0.35)
		local wVault = ease((t - (vaultAt - 0.15)) / 0.3) * (1 - wSit)
		local wClimb = math.max(1 - wRun - wVault - wSit, 0)
		local k = math.clamp((t - climb) / key, 0, 1)
		local run, wall, sit = runPose(t), climbPose(phase), sitPose(k)
		for name, joint in joints do
			local angles = (run[name] or Vector3.zero) * wRun + (wall[name] or Vector3.zero) * wClimb
				+ (VAULT_POSE[name] or Vector3.zero) * wVault + (sit[name] or Vector3.zero) * wSit
			joint.Transform = CFrame.Angles(angles.X, angles.Y, angles.Z)
		end
		if not turned and k >= 0.5 then
			-- La llave gira: se enciende la consola.
			turned = true
			local console = (ground * CFrame.new(0, floorY + 1.6, -1.75)).Position
			flash(console, def.glow, 3, 0.35)
			sfx("key", console)
			if mine then
				addShake(0.6)
			end
			-- Los sistemas despiertan de arriba abajo: ojos, núcleo del pecho y rodillas.
			for _, eye in eyes do
				eye.part.Material = Enum.Material.Neon
				eye.part.Color = eye.color
				flash(eye.part.Position, eye.color, 2.5 * u, 0.4)
			end
			sfx("system", mouth)
			task.delay(0.18, function()
				flash(chestAt, def.glow, 4 * math.max(s, 0.6), 0.4)
				sfx("system", chestAt, 1.25)
			end)
			task.delay(0.36, function()
				for _, side in { -1, 1 } do
					flash((ground * CFrame.new(side * 2.5 * s, 5 * s, -2.2 * s)).Position, def.glow, 2.5 * math.max(s, 0.6), 0.4)
				end
				sfx("system", ground.Position, 1.5)
			end)
		end
	end)
end

function events.Board(ground, scale, seconds, title, climb, key)
	if dockStatue and not climb then -- fusión: el de verdad aparece en el mismo sitio
		task.delay(1.6, function()
			refreshDock()
		end)
	end
	boardCinematic(ground, scale, seconds, title or nil, climb, key)
end

function events.ClashStart(riderModel, enemyModel, required, intro, seconds)
	startClash(riderModel, enemyModel, required, intro, seconds)
end

function events.ClashEnd(won)
	endClash(won)
end

function events.ClashFx(active, riderModel, enemyModel)
	if active and riderModel and enemyModel then
		local a, b = drillTip(riderModel), drillTip(enemyModel)
		if a and b then
			addShake(0.8, a)
		end
	end
end

-- Gran diferencia de nivel: la cámara NO se mueve. Dos segundos de chispas y adiós taladro.
function events.Overpower(riderModel, enemyModel, seconds)
	local mine = riderModel and riderModel:GetAttribute("OwnerUserId") == player.UserId
	if mine then
		showBanner("¡ES DEMASIADO FUERTE!", RGB(255, 70, 70), seconds)
		holding = false
	end
	local began = os.clock()
	task.spawn(function()
		while os.clock() - began < seconds do
			local a, b = drillTip(riderModel), drillTip(enemyModel)
			if not a or not b then
				break
			end
			local middle = (a + b) / 2
			burst(middle, RGB(255, 200, 90), 10, 1.6, 70)
			addShake(mine and 1.2 or 0.8, middle)
			windups[riderModel] = os.clock() + 0.3
			windups[enemyModel] = os.clock() + 0.3
			task.wait(0.12)
		end
		local a = drillTip(riderModel)
		if a then
			flash(a, RGB(255, 90, 60), 18, 0.5)
		end
	end)
end

function events.DrillThrough(center, extra)
	drillThrough(center, extra)
end

function events.Launch(up, seconds)
	showBanner(up and "¡DESPEGUE!" or "Volviendo a tierra", RGB(120, 220, 255), 2)
	local began = os.clock()
	task.spawn(function()
		while os.clock() - began < seconds do
			addShake(1)
			task.wait(0.1)
		end
	end)
	task.delay(seconds - 0.5, function()
		TweenService:Create(fade, TweenInfo.new(0.5), { BackgroundTransparency = 0 }):Play()
		task.wait(0.9)
		TweenService:Create(fade, TweenInfo.new(0.8), { BackgroundTransparency = 1 }):Play()
	end)
end

function events.Ejected()
	local root = character()
	showBanner("¡EYECCIÓN!", RGB(255, 170, 40), 1.6)
	screenFlash(hurt, 0.3, 0.8)
	addShake(2)
	if root then
		root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, 120, root.AssemblyLinearVelocity.Z)
		parachuteUntil = os.clock() + 4.3
	end
end

function events.Hurt()
	screenFlash(hurt, 0.6, 0.4)
	addShake(1)
end

function events.Impact(position, strength)
	burst(position + UP * 2, RGB(200, 190, 170), math.floor(40 * strength), 3, 70)
	shockwave(position + UP, 40 * strength, RGB(235, 225, 200), 0.6)
	addShake(2 * strength, position)
end

function events.MechaHit(position, color, scale, attacker, victim)
	local size = math.max(scale, 0.3)
	burst(position, color, 14, 1.6 * size, 60 * math.sqrt(size))
	flash(position, color, 6 * size, 0.2)
	addShake(0.5 * size, position)
	local now = os.clock()
	-- El que pega embiste (si no eres tú, que ya lo hiciste al pulsar) y el que recibe se dobla.
	if typeof(attacker) == "Instance" and attacker:GetAttribute("OwnerUserId") ~= player.UserId then
		local rig = rigOf(attacker)
		if rig then
			rig.lungeAt = now
			rig.windupTo = now
		end
	end
	if typeof(victim) == "Instance" then
		local rig = rigOf(victim)
		if rig then
			rig.recoilAt = now
		end
	end
end

function events.MechaDestroyed(position, color, scale)
	bigExplosion(position, color, scale)
	addShake(2.5 * math.max(scale, 1), position)
end

function events.TargetBroken(position, color, size)
	burst(position, color, 70, size * 0.12, 90)
	burst(position, RGB(200, 190, 170), 30, size * 0.16, 40)
	shockwave(position - UP * size * 0.45, size * 1.2, color, 0.6)
	addShake(1.5, position)
end

-- Efectos de cada habilidad de mecha. unit = alcance del mecha que la lanza.
local abilityFx = {}

function abilityFx.line(def, origin, dir, unit, color)
	local height = UP * unit * 0.22
	energyDrill(origin + height, dir, def.length * unit, def.width * unit, color, 0.55)
	beam(origin + height, origin + height + dir * def.length * unit, def.width * unit * 0.25, Color3.new(1, 1, 1), 0.3)
	shockwave(origin, def.width * unit, color, 0.4)
end

function abilityFx.circle(def, origin, _dir, unit, color)
	local radius = def.radius * unit
	shockwave(origin + UP, radius, color, 0.6)
	shockwave(origin + UP, radius * 0.6, Color3.new(1, 1, 1), 0.4)
	for i = 1, 8 do -- columnas que salen del suelo
		local angle = i * math.pi / 4
		local at = origin + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius * 0.7
		beam(at, at + UP * radius * 0.6, radius * 0.08, color, 0.5)
		burst(at, color, 8, radius * 0.04, 50)
	end
end

function abilityFx.chain(def, origin, _dir, unit, color, points)
	local from = origin + UP * unit * 0.4
	for _, point in points do
		beam(from, point, unit * 0.06, color, 0.35)
		flash(point, color, unit * 0.3, 0.3)
	end
	if #points == 0 then
		shockwave(origin, def.range * unit * 0.3, color, 0.4)
	end
end

function abilityFx.vortex(def, origin, dir, unit, color)
	local centre = origin + dir * def.length * unit + UP * unit * 0.25
	local radius = def.radius * unit
	local core = new("Part", {
		Anchored = true, CanCollide = false, CanQuery = false, CastShadow = false,
		Material = Enum.Material.Neon, Color = Color3.new(0, 0, 0), Size = Vector3.one, Position = centre,
	}, workspace)
	TweenService:Create(core, TweenInfo.new(0.8), { Size = Vector3.one * radius * 0.35, Orientation = Vector3.new(0, 360, 180) }):Play()
	Debris:AddItem(core, 1)
	task.spawn(function()
		for _ = 1, 8 do -- rayas que caen hacia el agujero
			for _ = 1, 3 do
				local a = math.random() * math.pi * 2
				local rim = centre + Vector3.new(math.cos(a), (math.random() - 0.5) * 0.4, math.sin(a)) * radius
				beam(rim, centre, radius * 0.03, color, 0.25)
			end
			task.wait(0.1)
		end
	end)
end

function events.Ability(model, key, origin, dir, unit, points, quiet)
	local def = Config.Abilities[key]
	local fx = def and abilityFx[def.shape]
	if not def or not fx or typeof(model) ~= "Instance" then
		return
	end
	local mine = model:GetAttribute("OwnerUserId") == player.UserId
	local color = RGB(190, 80, 255)
	local core = model:FindFirstChild("Core", true)
	if core and core:IsA("BasePart") then
		color = core.Color
	end
	local rig = rigOf(model)
	if rig then
		rig.lungeAt = os.clock()
	end
	windups[model] = os.clock() + 1
	fx(def, origin, dir, unit, color, points)
	addShake(mine and 2 or 1.2, origin)
	for _, point in points do
		flash(point, color, unit * 0.25, 0.3)
		burst(point, color, 16, unit * 0.04, 60)
	end
	if mine and not quiet then
		showBanner(string.upper(def.name), color, 1.2)
		if def.dash then
			drillThrough(origin + dir * def.length * unit * 0.5, def.length * unit * 0.5 - 18)
		end
	end
end

-- Golpes posteriores de una habilidad (repeticiones, o el estallido del agujero negro).
function events.AbilityHit(key, origin, unit, points)
	local def = Config.Abilities[key]
	if not def then
		return
	end
	local radius = (def.radius or def.width or 1) * unit
	shockwave(origin + UP, radius, RGB(255, 255, 255), 0.5)
	flash(origin + UP * unit * 0.2, RGB(255, 255, 255), radius * 0.4, 0.4)
	addShake(1.5, origin)
	for _, point in points do
		flash(point, RGB(255, 220, 120), unit * 0.25, 0.3)
		burst(point, RGB(255, 220, 120), 16, unit * 0.04, 60)
	end
end

-- Aviso de que va a caer algo: marco rojo de bloques en el suelo que parpadea.
function events.MeteorWarn(position, radius, seconds, color)
	local model = new("Model", { Name = "AvisoMeteorito" }, workspace)
	local r = math.floor(radius)
	for _, side in { -1, 1 } do
		for _, size in { Vector3.new(r * 2 + 2, 1, 2), Vector3.new(2, 1, r * 2 - 2) } do
			local offset = size.X > size.Z and Vector3.new(0, 0.6, side * r) or Vector3.new(side * r, 0.6, 0)
			new("Part", {
				Anchored = true, CanCollide = false, CanQuery = false, CastShadow = false,
				Material = Enum.Material.Neon, Color = RGB(255, 50, 50), Size = size, Position = position + offset,
			}, model)
		end
	end
	local rock = new("Part", {
		Anchored = true, CanCollide = false, CanQuery = false, Material = Enum.Material.Neon, Color = color,
		Size = Vector3.one * 16, Position = position + Vector3.new(60, 500, 0),
	}, model)
	TweenService:Create(rock, TweenInfo.new(seconds, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = position + UP * 8 }):Play()
	local began = os.clock()
	task.spawn(function()
		while os.clock() - began < seconds do
			for _, part in model:GetChildren() do
				if part ~= rock and part:IsA("BasePart") then
					part.Transparency = part.Transparency > 0 and 0 or 0.6
				end
			end
			task.wait(0.15)
		end
		model:Destroy()
		flash(position + UP * 6, color, 30, 0.5)
	end)
end

function events.Eject(position)
	flash(position, RGB(255, 170, 40), 10, 0.4)
	burst(position, RGB(255, 210, 120), 20, 1.5, 50)
end

function events.SeatLand(position)
	burst(position + UP, RGB(200, 190, 170), 24, 1.6, 30)
end

function events.PilotDefeated(position, color)
	burst(position, color, 30, 1.2, 50)
end

function events.Windup(model, seconds)
	if typeof(model) == "Instance" then
		showWindup(model, seconds)
	end
end

------------------------------------------------------------------ ARRANQUE
------------------------------------------------------------------ TIENDA DE MECHAS
-- Como la tienda de taladros: un escaparate con cada mecha en 3D, su talla, su poder y su
-- precio. Comprar empieza la obra en tu parcela; al acabar, lo equipas desde aquí.
local SHOP = {
	back = RGB(54, 48, 72), card = RGB(78, 70, 102), well = RGB(38, 32, 52), stroke = RGB(30, 24, 40),
	orange = RGB(240, 130, 35), green = RGB(60, 185, 85), blue = RGB(60, 140, 240), grey = RGB(112, 106, 130),
	gold = RGB(235, 165, 30), dim = RGB(206, 200, 226),
}
local shopStatus, shopBar, shopFill, shopCoins
local shopCards = {}

local function shopText(parent, props)
	local l = new("TextLabel", {
		BackgroundTransparency = 1, Font = Enum.Font.FredokaOne, TextColor3 = RGB(255, 255, 255),
		TextScaled = true, TextXAlignment = Enum.TextXAlignment.Left,
	}, nil)
	new("UITextSizeConstraint", { MaxTextSize = props.Max or 22 }, l)
	new("UIStroke", { Thickness = 2, Color = SHOP.stroke }, l)
	for key, value in props do
		if key ~= "Max" then
			(l :: any)[key] = value
		end
	end
	l.Parent = parent
	return l
end

local function shopClock(seconds)
	seconds = math.max(0, math.ceil(seconds))
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

local function shopViewport(parent, def)
	local view = new("ViewportFrame", {
		BackgroundColor3 = SHOP.well, BorderSizePixel = 0, Size = UDim2.fromScale(1, 0.56),
		Ambient = RGB(170, 170, 190), LightColor = RGB(255, 250, 240), LightDirection = Vector3.new(-1, -1.4, -0.8),
	}, parent)
	new("UIStroke", { Thickness = 2, Color = SHOP.stroke }, view)
	local world = new("WorldModel", {}, view)
	local model = MechaModels.mecha(def)
	for _, d in model:GetDescendants() do
		if d:IsA("ParticleEmitter") or d:IsA("Light") or d:IsA("Sound") then
			d:Destroy()
		end
	end
	model:PivotTo(CFrame.new())
	model.Parent = world
	local height = model:GetAttribute("Height") or 20
	local camera = new("Camera", { FieldOfView = 40 }, view)
	camera.CFrame = CFrame.lookAt(Vector3.new(height * 0.9, height * 0.75, -height * 1.45), Vector3.new(0, height * 0.5, 0))
	view.CurrentCamera = camera
	return view, model
end

local function buildShop()
	shopFrame = new("Frame", {
		Name = "TiendaDeMechas", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -16, 0.5, 0),
		Size = UDim2.new(0.42, 0, 0.8, 0), BackgroundColor3 = SHOP.back, BorderSizePixel = 0, Visible = false, ZIndex = 20,
	}, gui)
	shopFrame:AddTag("PanelGrande")
	local function fitShop()
		local width=gui.AbsoluteSize.X
		shopFrame.Size=UDim2.new(0,math.min(470, math.max(244,width-32)),0.82,0)
		shopFrame.Position=UDim2.new(1,-16,0.54,0)
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fitShop)
	fitShop()
	new("UISizeConstraint", { MaxSize = Vector2.new(470, 620) }, shopFrame)
	new("UIStroke", { Thickness = 4, Color = SHOP.stroke }, shopFrame)
	Icons.new(shopFrame, "robot", { Position = UDim2.fromScale(0.02, 0.025), Size = UDim2.fromScale(0.05, 0.08) })
	shopText(shopFrame, { Text = "TIENDA DE MECHAS", Position = UDim2.fromScale(0.08, 0.025), Size = UDim2.fromScale(0.5, 0.08), Max = 34 })
	shopCoins = shopText(shopFrame, { Text = "", TextColor3 = SHOP.gold, TextXAlignment = Enum.TextXAlignment.Right,
		Position = UDim2.fromScale(0.55, 0.035), Size = UDim2.fromScale(0.33, 0.06), Max = 24 })
	local close = new("TextButton", {
		Text = "X", Font = Enum.Font.FredokaOne, TextScaled = true, TextColor3 = RGB(255, 255, 255),
		BackgroundColor3 = RGB(225, 65, 70), BorderSizePixel = 0, AutoButtonColor = true,
		Position = UDim2.fromScale(0.905, 0.02), Size = UDim2.fromScale(0.075, 0.1),
	}, shopFrame)
	new("UIStroke", { Thickness = 3, Color = SHOP.stroke, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, close)
	close.Activated:Connect(function()
		shopFrame.Visible = false
	end)
	-- Ventana pegada a la derecha, nunca en medio; tocar fuera la cierra.
	local kit = script.Parent:FindFirstChild("UiKit")
	if kit then
		local ok, UiKit = pcall(require, kit)
		if ok and type(UiKit) == "table" and UiKit.dock then
			pcall(UiKit.dock, shopFrame, function()
				shopFrame.Visible = false
			end)
		end
	end
	-- Estado de la obra.
	shopBar = new("Frame", { BackgroundColor3 = SHOP.well, BorderSizePixel = 0, Position = UDim2.fromScale(0.02, 0.13), Size = UDim2.fromScale(0.96, 0.075) }, shopFrame)
	new("UIStroke", { Thickness = 2, Color = SHOP.stroke }, shopBar)
	shopFill = new("Frame", { BackgroundColor3 = SHOP.orange, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1) }, shopBar)
	shopStatus = shopText(shopBar, { Text = "", TextXAlignment = Enum.TextXAlignment.Center, Position = UDim2.fromScale(0.02, 0.1), Size = UDim2.fromScale(0.96, 0.8), Max = 20, ZIndex = 2 })
	-- Escaparate.
	local list = new("ScrollingFrame", {
		BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromScale(0.02, 0.23), Size = UDim2.fromScale(0.96, 0.75),
		CanvasSize = UDim2.new(), AutomaticCanvasSize = Enum.AutomaticSize.Y, ScrollBarThickness = 8,
	}, shopFrame) :: any
	new("UIGridLayout", { CellSize = UDim2.new(0.33, -4, 0, 0), CellPadding = UDim2.fromOffset(6, 6), SortOrder = Enum.SortOrder.LayoutOrder }, list)
	local grid = list:FindFirstChildOfClass("UIGridLayout")
	local function resize()
		local w = list.AbsoluteSize.X * 0.33
		grid.CellSize = UDim2.new(0.33, -4, 0, math.floor(w * 1.45))
	end
	list:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	resize()
	for id, def in Config.Mechas do
		local cardFrame = new("Frame", { BackgroundColor3 = SHOP.card, BorderSizePixel = 0, LayoutOrder = id }, list)
		new("UIStroke", { Thickness = 2, Color = SHOP.stroke }, cardFrame)
		shopViewport(cardFrame, def)
		local size = new("TextLabel", {
			Text = def.size, Font = Enum.Font.FredokaOne, TextScaled = true, TextColor3 = RGB(255, 255, 255),
			BackgroundColor3 = Config.FLY_SIZES[def.size] and SHOP.blue or SHOP.grey, BorderSizePixel = 0,
			Position = UDim2.fromScale(0.04, 0.03), Size = UDim2.fromScale(0.28, 0.09), ZIndex = 3,
		}, cardFrame)
		new("UIStroke", { Thickness = 2, Color = SHOP.stroke, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, size)
		shopText(cardFrame, { Text = def.name, Position = UDim2.fromScale(0.05, 0.57), Size = UDim2.fromScale(0.9, 0.09), Max = 20 })
		shopText(cardFrame, { Text = "Poder x" .. NumberFormat(def.multiplier) .. (Config.FLY_SIZES[def.size] and "  ·  Vuela" or "  ·  Tierra"),
			TextColor3 = SHOP.dim, Position = UDim2.fromScale(0.05, 0.665), Size = UDim2.fromScale(0.9, 0.07), Max = 15 })
		local price = shopText(cardFrame, { Text = "", TextColor3 = SHOP.gold, Position = UDim2.fromScale(0.05, 0.74), Size = UDim2.fromScale(0.9, 0.07), Max = 15 })
		local button = new("TextButton", {
			Text = "", Font = Enum.Font.FredokaOne, TextScaled = true, TextColor3 = RGB(255, 255, 255),
			BackgroundColor3 = SHOP.green, BorderSizePixel = 0, AutoButtonColor = true,
			Position = UDim2.fromScale(0.05, 0.83), Size = UDim2.fromScale(0.9, 0.13),
		}, cardFrame)
		new("UITextSizeConstraint", { MaxTextSize = 20 }, button)
		new("UIStroke", { Thickness = 2, Color = SHOP.stroke, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, button)
		local entry = { frame = cardFrame, price = price, button = button, action = nil }
		button.Activated:Connect(function()
			if entry.action then
				actionRemote:FireServer(entry.action, id)
			end
		end)
		shopCards[id] = entry
	end
end

function renderShop()
	if not shopFrame then
		return
	end
	local tier = state.tier or 0
	local build = state.build
	shopCoins.Text = "Monedas: " .. NumberFormat(state.coins or 0)
	for id, entry in shopCards do
		local def = Config.Mechas[id]
		local text, color, action = "Comprar", SHOP.green, "Buy"
		if id <= tier then
			if state.equipped == id then
				text, color, action = "Equipado", SHOP.grey, nil
			else
				text, color, action = "Equipar", SHOP.blue, "Equip"
			end
			entry.price.Text = "Tuyo"
		else
			entry.price.Text = def.price > 0 and ("Precio " .. NumberFormat(def.price)) or "Gratis"
			if build and build.id == id then
				text, color, action = "En obra " .. shopClock(buildEndsAt - os.clock()), SHOP.orange, nil
			elseif tier < 1 then
				text, color, action = "Bloqueado", SHOP.grey, nil
			elseif id > tier + 1 or build then
				text, color, action = "Bloqueado", SHOP.grey, nil
			elseif (state.coins or 0) < def.price then
				text, color = "Comprar", RGB(150, 80, 80)
			end
		end
		entry.button.Text = text
		entry.button.BackgroundColor3 = color
		entry.action = action
	end
	if build then
		local def = Config.Mechas[build.id]
		local left = buildEndsAt - os.clock()
		shopStatus.Text = left > 0 and string.format("Construyendo tu %s en tu parcela: faltan %s", def.name, shopClock(left))
			or string.format("Terminando tu %s...", def.name)
		shopFill.Size = UDim2.fromScale(math.clamp(1 - left / math.max(build.total, 1), 0, 1), 1)
	else
		local equipped = Config.Mechas[state.equipped or 0]
		shopStatus.Text = equipped and string.format("Equipado: %s (talla %s). Solo los XL y XXL vuelan y van al espacio", equipped.name, equipped.size)
			or "Compra tu primer mecha. Solo los XL y XXL vuelan y van al espacio"
		shopFill.Size = UDim2.fromScale(0, 1)
	end
end

-- La tienda de mecas es la ventana del hangar. Se busca aquí dentro para no cerrar un círculo de módulos.
function MechaController.openShop()
	local hangar = script.Parent:FindFirstChild("HangarController")
	if hangar then
		(require(hangar) :: any).abrir("hud")
	end
end

function events.OpenShop()
	MechaController.openShop()
end

function MechaController.start()
	local remotes = ReplicatedStorage:WaitForChild("MechaRemotes")
	actionRemote = remotes:WaitForChild("Action")
	eventRemote = remotes:WaitForChild("Event")
	buildGui()
	drive = require(script.Parent.MechaInput).new(gui, {
		actions = {abilityButton, flyButton, callButton, combineButton}, pad=padButton, clash=clashButton,
	},function() return state.mounted,flight~=nil,clash~=nil end)

	MecaMina.start(actionRemote)

	track("MechaTarget", "target")
	if hayCombate() then
		track("MechaEnemy", "enemy")
		track("MechaPilot", "pilot")
	end
	for _, model in CollectionService:GetTagged("Mecha") do
		animated[model] = true
		MecaMina.llega(model)
	end
	CollectionService:GetInstanceAddedSignal("Mecha"):Connect(function(model)
		animated[model] = true
		MecaMina.llega(model)
	end)
	CollectionService:GetInstanceRemovedSignal("Mecha"):Connect(function(model)
		animated[model] = nil
		MecaMina.seVa(model)
	end)

	eventRemote.OnClientEvent:Connect(function(name, ...)
		local handler = events[name]
		if handler then
			handler(...)
		end
	end)
	actionRemote:FireServer("Sync")

	padButton.Activated:Connect(usePad)
	clashButton.Activated:Connect(clashPress)
	abilityButton.Activated:Connect(useAbility)
	flyButton.Activated:Connect(toggleFlight)
	callButton.Activated:Connect(callMecha)
	combineButton.Activated:Connect(combine)

	UserInputService.InputBegan:Connect(function(input, processed)
		local kind, key = input.UserInputType, input.KeyCode
		if clash then
			if Controls.busy() then return end
			-- Durante el quick time vale casi cualquier cosa: espacio, A del mando o tocar.
			if key == Enum.KeyCode.Space or key == Enum.KeyCode.ButtonA or key == Enum.KeyCode.ButtonX
				or ((kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) and not processed) then
				clashPress()
			end
			return
		end
		if processed or Controls.busy() or boarding then
			return
		end
		if MecaMina.tecla(input) or MecaMina.activo() then
			return -- en la mina no hay vuelo, fusión ni poder: lo demás es de MecaMinaController
		end
		if key == Enum.KeyCode.F or key == Enum.KeyCode.ButtonY then
			usePad()
		elseif key == Enum.KeyCode.R or key == Enum.KeyCode.ButtonL2 then
			useAbility()
		elseif key == Enum.KeyCode.G or key == Enum.KeyCode.ButtonL1 then
			toggleFlight()
		elseif key == Enum.KeyCode.H or (key == Enum.KeyCode.ButtonL3 and not state.mounted)
			or (key == Enum.KeyCode.ButtonX and state.mounted) then
			callMecha()
		elseif key == Enum.KeyCode.B or key == Enum.KeyCode.ButtonR1 then
			combine()
		elseif not holding and (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.Touch) then
			pilotInput = input
			holding = true
			pointer = Vector2.new(input.Position.X, input.Position.Y)
		elseif key == Enum.KeyCode.ButtonR2 and not holding then
			pilotInput = input
			holding = true
			pointer = workspace.CurrentCamera.ViewportSize / 2
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if not pilotInput then return end
		if pilotInput == input and input.UserInputType==Enum.UserInputType.Touch or
			pilotInput.UserInputType==Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement then
			pointer = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	local function releasePilot()
		holding,pilotInput = false,nil
	end
	Controls.onCancel(releasePilot)
	UserInputService.InputEnded:Connect(function(input)
		if Controls.same(pilotInput,input) then releasePilot() end
	end)

	player.CharacterAdded:Connect(function()
		parachuteUntil = 0
		flight = nil -- las piezas del vuelo se fueron con el personaje anterior
		if clash then
			endClash(false)
		end
	end)

	local padTimer = 0
	local moved = false -- la cámara la ha movido este módulo (en la mina y a pie la mueven otros)
	RunService.RenderStepped:Connect(function(dt)
		local now = os.clock()
		local root, humanoid = character()

		padTimer += dt
		if padTimer > 0.2 then
			padTimer = 0
			findPad()
			player:SetAttribute("CercaPeana",padButton.Visible or nil)
			local space = root ~= nil and Config.inSpace(root.Position)
			if space ~= skyShown or not space then
				showSky(space) -- (también recoge sectores que lleguen tarde)
			end
			-- Entre dos sectores (volando por el vacío) se mantiene el ambiente del último.
			applyEnvironment(root and (Config.skyZoneAt(root.Position) or (Config.inSpace(root.Position) and skyZone)) or nil)
			refreshDock() -- por si la peana llega después del estado
			refreshOtherDocks()
			if shopFrame and shopFrame.Visible and state.build then
				renderShop() -- cuenta atrás de la obra
			end
			-- ¿Hay cerca otro mecha de jugador con el que combinar?
			local near = false
			if root and state.mounted and not state.fused and not state.gunner then
				for model in animated do
					local owner = model:GetAttribute("OwnerUserId")
					if owner and owner ~= player.UserId and not model:GetAttribute("GunnerUserId")
						and (model:GetPivot().Position - root.Position).Magnitude < Config.Fusion.RANGE + 60 then
						near = true
						break
					end
				end
			end
			if near ~= allyNear then
				allyNear = near
				refreshHud()
			end
			if state.mounted and not MecaMina.activo() then
				applyRideCamera(true) -- el modelo puede llegar después del estado
			end
		end

		stepClash(now)
		stepInput(now)
		stepRigs(dt, now)
		stepSpaceFx(now)
		stepFlight(dt, now)
		if state.mounted then
			-- Barra de energía: la recarga de la habilidad.
			local ability = state.ability and Config.Abilities[state.ability]
			local charge = ability and 1 - math.clamp((abilityReadyAt - now) / ability.cooldown, 0, 1) or 0
			energyFill.Size = UDim2.fromScale(charge, 1)
			energyFill.BackgroundColor3 = charge >= 1 and RGB(120, 255, 230) or RGB(90, 140, 255)
		end

		-- Temblor de cámara (fuera del quick time va por CameraOffset).
		shake = math.max(shake - dt * 4, 0)
		if humanoid and not MecaMina.activo() and (state.mounted or shake > 0 or moved) then
			moved = state.mounted or shake > 0
			local base = state.mounted and Vector3.new(0, 3, 0) or Vector3.zero
			humanoid.CameraOffset = base + Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * shake
		end

		-- Paracaídas tras la eyección: frena la caída unos segundos.
		if root and now < parachuteUntil then
			local velocity = root.AssemblyLinearVelocity
			if velocity.Y < -22 then
				root.AssemblyLinearVelocity = Vector3.new(velocity.X, -22, velocity.Z)
			end
		end
	end)
end

return MechaController
