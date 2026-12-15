-- Cliente del mundo abierto: cartel al entrar en cada sitio, aviso de zona segura, ambiente
-- de cada bioma y de cada capa (suelo, mar de nubes, cielo, espacio) y la corriente de
-- viento que sube a quien va a pie hasta la primera isla del cielo.
-- Dentro de un sector del espacio de los mechas manda MechaController (no se toca nada).
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local World = require(Shared.Config.World)
local Layout = require(Shared.World.WorldLayout)
local MechaConfig = require(Shared.Mecha.MechaConfig)

local player = Players.LocalPlayer
local RGB = Color3.fromRGB

local WorldController = {}

------------------------------------------------------------------ AMBIENTE
-- Ajustes de luz de cada capa; en el suelo, los del bioma.
local LAYERS = {
	clouds = { clock = 13, density = 0.78, haze = 3, color = RGB(244, 246, 250), decay = RGB(226, 232, 240), tint = RGB(255, 255, 255), brightness = 0.06, ambient = RGB(170, 170, 176) },
	sky = { clock = 12.5, density = 0.12, haze = 0, color = RGB(170, 210, 255), decay = RGB(120, 170, 240), tint = RGB(240, 248, 255), brightness = 0.04, ambient = RGB(150, 156, 170) },
	space = { clock = 0, density = 0, haze = 0, color = RGB(20, 20, 40), decay = RGB(10, 10, 30), tint = RGB(226, 230, 255), brightness = 0, ambient = RGB(120, 120, 160) },
}

local function biomeLook(region)
	return {
		clock = region.clock, density = 0.32, haze = 1.4, color = region.fog, decay = region.fog:Lerp(RGB(150, 160, 170), 0.4),
		tint = region.tint, brightness = 0, ambient = RGB(128, 128, 132),
	}
end
local CAMP_LOOK = { clock = 14.5, density = 0.3, haze = 1.2, color = RGB(204, 216, 220), decay = RGB(168, 184, 190), tint = RGB(255, 250, 240), brightness = 0, ambient = RGB(128, 128, 132) }

local currentKey
local function applyLook(key, look)
	if key == currentKey then
		return
	end
	currentKey = key
	local info = TweenInfo.new(key == "clouds" and 0.8 or 2.2, Enum.EasingStyle.Sine)
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere", Lighting)
	local grade = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect", Lighting)
	TweenService:Create(Lighting, info, { ClockTime = look.clock, OutdoorAmbient = look.ambient }):Play()
	TweenService:Create(atmosphere, info, { Density = look.density, Haze = look.haze, Color = look.color, Decay = look.decay }):Play()
	TweenService:Create(grade, info, { TintColor = look.tint, Brightness = look.brightness }):Play()
end

------------------------------------------------------------------ CARTELES
local gui, banner, sub, chip
local function buildGui()
	gui = Instance.new("ScreenGui")
	gui.Name = "MundoAbierto"
	gui.ResetOnSpawn = false
	gui.Parent = player:WaitForChild("PlayerGui")
	banner = Instance.new("TextLabel")
	banner.AnchorPoint = Vector2.new(0.5, 0)
	banner.Position = UDim2.fromScale(0.5, 0.16)
	banner.Size = UDim2.fromOffset(700, 60)
	banner.BackgroundTransparency = 1
	banner.Font = Enum.Font.FredokaOne
	banner.TextSize = 50
	banner.TextColor3 = Color3.new(1, 1, 1)
	banner.TextStrokeTransparency = 0.3
	banner.TextTransparency = 1
	banner.TextStrokeColor3 = RGB(30, 30, 50)
	banner.Parent = gui
	sub = banner:Clone()
	sub.Position = UDim2.fromScale(0.5, 0.16 + 0.065)
	sub.TextSize = 24
	sub.Parent = gui
	chip = Instance.new("TextLabel")
	chip.AnchorPoint = Vector2.new(0.5, 0)
	chip.Position = UDim2.new(0.5, 0, 0, 8)
	chip.Size = UDim2.fromOffset(300, 30)
	chip.BackgroundColor3 = RGB(40, 46, 70)
	chip.BackgroundTransparency = 0.2
	chip.Font = Enum.Font.FredokaOne
	chip.TextSize = 18
	chip.TextColor3 = Color3.new(1, 1, 1)
	chip.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = chip
end

local bannerToken = 0
local function showBanner(title, subtitle, color)
	bannerToken += 1
	local token = bannerToken
	banner.Text = string.upper(title)
	banner.TextColor3 = color or Color3.new(1, 1, 1)
	sub.Text = subtitle or ""
	for _, l in { banner, sub } do
		l.TextTransparency = 1
		l.TextStrokeTransparency = 1
		TweenService:Create(l, TweenInfo.new(0.5), { TextTransparency = 0, TextStrokeTransparency = 0.3 }):Play()
	end
	task.delay(3.2, function()
		if token == bannerToken then
			for _, l in { banner, sub } do
				TweenService:Create(l, TweenInfo.new(0.9), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
			end
		end
	end)
end

------------------------------------------------------------------ CORRIENTE DE VIENTO
local island = World.SkyIslands[1]
local updraft = Vector3.new(island.x + island.r + 10, 0, island.z)
local pushUntil, pushDir = 0, Vector3.zero

local function stepUpdraft(root)
	local p = root.Position
	if player:GetAttribute("CombatDisabled") == true then
		return -- en mecha se vuela
	end
	local now = os.clock()
	if now < pushUntil then
		root.AssemblyLinearVelocity = pushDir * 46 + Vector3.new(0, 6, 0)
		return
	end
	local flat = Vector3.new(p.X - updraft.X, 0, p.Z - updraft.Z)
	if flat.Magnitude < World.Sky.UPDRAFT.radius and p.Y < island.y + 8 then
		root.AssemblyLinearVelocity = Vector3.new(-flat.X * 2, World.Sky.UPDRAFT.speed, -flat.Z * 2)
		if p.Y > island.y + 2 then -- arriba: un empujón hacia la isla
			local toIsland = Vector3.new(island.x - p.X, 0, island.z - p.Z)
			pushDir = toIsland.Magnitude > 0 and toIsland.Unit or Vector3.xAxis
			pushUntil = now + 0.7
		end
	end
end

------------------------------------------------------------------ ARRANQUE
function WorldController.start()
	buildGui()
	local lastPlace, lastSafe
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root then
			return
		end
		stepUpdraft(root)
		elapsed += dt
		if elapsed < 0.3 then
			return
		end
		elapsed = 0
		local position = root.Position
		-- Ambiente: lo decide la cámara (se nota al atravesar las nubes).
		local eye = workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position or position
		if not MechaConfig.skyZoneAt(eye) then
			local layer = Layout.layerAt(eye.Y)
			if layer ~= "ground" then
				applyLook(layer, LAYERS[layer])
			elseif Layout.inCamp(eye) then
				applyLook("camp", CAMP_LOOK)
			else
				local region = World.Regions[Layout.regionAt(eye.X, eye.Z)]
				applyLook("region" .. region.id, biomeLook(region))
			end
		else
			currentKey = nil -- al salir del sector se vuelve a poner el ambiente
		end
		-- Cartel al cambiar de sitio.
		local name, region = Layout.placeName(position)
		if name ~= lastPlace then
			lastPlace = name
			if region then
				showBanner(name, "Nivel " .. region.levels[1] .. " - " .. region.levels[2], region.accent)
			else
				showBanner(name, nil, nil)
			end
		end
		local safe = player:GetAttribute("SafeZone") == true
		if safe ~= lastSafe then
			lastSafe = safe
			chip.Text = safe and "🛡️ Zona segura: nadie puede atacarte" or "⚔️ Fuera del campamento: PvP si lo activas"
			chip.BackgroundColor3 = safe and RGB(46, 110, 70) or RGB(120, 50, 60)
		end
	end)
end

return WorldController
