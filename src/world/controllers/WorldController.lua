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
	clouds = { clock = 12.5, density = 0.2, haze = 1, color = RGB(200, 220, 255), decay = RGB(150, 180, 230), tint = RGB(250, 252, 255), brightness = 0.02, ambient = RGB(150, 156, 170) }, -- ya no hay capa de niebla
	-- Por encima de las nubes: tarde dorada, aire limpio y un poco de brillo junto al sol.
	sky = { clock = 16.6, density = 0.26, haze = 1.6, glare = 0.7, offset = 0.2, color = RGB(255, 228, 200), decay = RGB(130, 166, 232), tint = RGB(255, 246, 234), brightness = 0.03, ambient = RGB(176, 164, 176) },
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
	TweenService:Create(atmosphere, info, { Density = look.density, Haze = look.haze, Glare = look.glare or 0, Offset = look.offset or 0, Color = look.color, Decay = look.decay }):Play()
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

------------------------------------------------------------------ HACES DE LANZAMIENTO
-- Pisas una plataforma de luz: subes hasta la altura del destino (estación o planeta) y el
-- haz te lleva planeando hasta el destino (con un margen de tiempo según la distancia).
local riding -- { target, phase, untilT }
local DEFAULT_GRAVITY = 196.2

local function baseOf(current)
	return Vector3.new(current.x, current.y or 0, current.z)
end

local function stepUpdraft(root)
	local p = root.Position
	if player:GetAttribute("CombatDisabled") == true and not (riding and riding.mecha) then
		riding = nil
		return -- en mecha se vuela (salvo el despegue al espacio)
	end
	local sky = World.Sky
	if riding then
		local t = riding.target
		local goal = Vector3.new(t.x, t.y + 12, t.z)
		local flat = Vector3.new(goal.X - p.X, 0, goal.Z - p.Z)
		if riding.phase == "up" then
			root.AssemblyLinearVelocity = Vector3.new(0, sky.CURRENT_UP, 0)
			if p.Y >= goal.Y then
				riding.phase = "glide"
				riding.untilT = os.clock() + Vector3.new(goal.X - p.X, 0, goal.Z - p.Z).Magnitude / sky.CURRENT_GLIDE + 4
			end
		else
			if flat.Magnitude < t.r * 0.6 or os.clock() > riding.untilT then
				riding = nil
				return
			end
			local lift = (goal.Y - p.Y) * 2
			root.AssemblyLinearVelocity = flat.Unit * sky.CURRENT_GLIDE + Vector3.new(0, math.clamp(lift, -10, 20), 0)
		end
		return
	end
	for _, current in Layout.UPDRAFTS do
		local b = baseOf(current)
		local dy = current.ground and 0 or (p.Y - b.Y)
		local flat = Vector3.new(p.X - b.X, 0, p.Z - b.Z)
		if flat.Magnitude < sky.CURRENT_RADIUS and (current.ground and p.Y < sky.CLOUD_BOTTOM or (dy > -2 and dy < 10)) then
			riding = { target = current.target, phase = "up" }
			root.AssemblyLinearVelocity = Vector3.new(0, sky.CURRENT_UP, 0)
			return
		end
	end
end

------------------------------------------------------------------ SUBIR AL ESPACIO
-- Al espacio solo se sube en un mecha XL o XXL: entonces sale el botón. Lo pide al
-- servidor (MechaService.launchToSpace, con su animación); si el servidor no sabe, aquí se
-- sube el mecha entero hasta la estación con el mismo viaje que las plataformas.
local BIG = { XL = true, XXL = true }
local launchButton
local function bigMecha()
	local size = player:GetAttribute("MechaSize") -- "XS".."XXL" mientras vas montado
	if not size then
		return false
	end
	if MechaConfig.FLY_SIZES then -- canFlySize espera el número del mecha, no la talla
		return MechaConfig.FLY_SIZES[size] == true
	end
	return BIG[size] == true
end

local function canLaunch(root)
	-- MechaSize solo está puesto mientras vas montado (a pie es nil)
	return root and bigMecha()
		and root.Position.Y < World.Sky.SPACE_START and not riding
end

local function launch()
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not canLaunch(root) then
		return
	end
	local remote = game:GetService("ReplicatedStorage"):FindFirstChild("SpaceLaunch")
	if remote then
		remote:FireServer() -- MechaService hace el despegue con su animación
	else
		riding = { target = Layout.STATION_TARGET, phase = "up", mecha = true }
	end
end

local function buildLaunchButton()
	launchButton = Instance.new("TextButton")
	launchButton.Name = "SubirAlEspacio"
	launchButton.AnchorPoint = Vector2.new(1, 1)
	launchButton.Position = UDim2.new(1, -140, 1, -170) -- a la izquierda del botón "Mis robots" (borde derecho)
	launchButton.Size = UDim2.fromOffset(230, 56)
	launchButton.BackgroundColor3 = RGB(40, 120, 200)
	launchButton.Font = Enum.Font.FredokaOne
	launchButton.TextSize = 24
	launchButton.TextColor3 = Color3.new(1, 1, 1)
	launchButton.Text = "SUBIR AL ESPACIO"
	launchButton.Visible = false
	launchButton.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = launchButton
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = RGB(20, 40, 80)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = launchButton
	launchButton.Activated:Connect(launch)
	task.spawn(function()
		local remote = game:GetService("ReplicatedStorage"):WaitForChild("SpaceLaunch", 30)
		if remote then
			remote.OnClientEvent:Connect(function() -- el servidor no sabe despegar: sube aquí
				riding = { target = Layout.STATION_TARGET, phase = "up", mecha = true }
			end)
		end
	end)
end

------------------------------------------------------------------ SOLO EN EL ESPACIO
-- Nebulosas y planetas de fondo: enormes y lejanos. Desde el suelo se verían como cubos
-- flotando en el cielo, así que solo aparecen cuando la cámara está en el espacio.
local CollectionService = game:GetService("CollectionService")
local spaceShown
local function showSpace(on)
	if on == spaceShown then
		return
	end
	spaceShown = on
	for _, part in CollectionService:GetTagged("SpaceOnly") do
		part.LocalTransparencyModifier = on and 0 or 1
	end
end
CollectionService:GetInstanceAddedSignal("SpaceOnly"):Connect(function(part)
	part.LocalTransparencyModifier = spaceShown and 0 or 1
end)

------------------------------------------------------------------ ARRANQUE
function WorldController.start()
	DEFAULT_GRAVITY = workspace.Gravity
	buildGui()
	buildLaunchButton()
	local lastPlace, lastSafe
	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if not root then
			return
		end
		stepUpdraft(root)
		-- En el espacio hay poca gravedad: se salta muchísimo y se cae despacio.
		local gravity = root.Position.Y > World.Sky.SPACE_START and World.Space.GRAVITY or DEFAULT_GRAVITY
		if workspace.Gravity ~= gravity then
			workspace.Gravity = gravity
		end
		elapsed += dt
		if elapsed < 0.3 then
			return
		end
		elapsed = 0
		local position = root.Position
		-- Ambiente: lo decide la cámara (se nota al atravesar las nubes).
		local eye = workspace.CurrentCamera and workspace.CurrentCamera.CFrame.Position or position
		showSpace(eye.Y > World.Sky.SPACE_START)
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
		launchButton.Visible = canLaunch(root)
		local safe = player:GetAttribute("SafeZone") == true
		if safe ~= lastSafe then
			lastSafe = safe
			chip.Text = safe and "Zona de extracción: aquí estás a salvo" or "Zona abierta: si mueres pierdes la mochila"
			chip.BackgroundColor3 = safe and RGB(46, 110, 70) or RGB(120, 50, 60)
		end
	end)
end

return WorldController
