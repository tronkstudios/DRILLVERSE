-- Construye el mapa: isla de césped, plaza central con tiendas y 5 campos de
-- minería alrededor, cada uno con su temática, valla y puerta con candado.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Models = require(Shared.Models)
local NumberFormat = require(Shared.NumberFormat)

local P = Models.P
local FIELD_DISTANCE = 170
local FIELD_SIZE = 110
local ROCKS_PER_FIELD = 16
local RESPAWN_SECONDS = 4
local ROCK_SPACING = 11

local MapService = {}
MapService.fieldCFrames = {} -- [fieldId] = CFrame del centro (LookVector hacia la plaza)
MapService.spawnCFrame = CFrame.new(0, 4, 20)
MapService.shops = {}        -- [nombre] = Part del mostrador
MapService.sellPad = nil

local mapFolder

local function pickRock(field)
	local total = 0
	for _, rock in field.rocks do
		total += rock.weight
	end
	local roll = math.random() * total
	for _, rock in field.rocks do
		roll -= rock.weight
		if roll <= 0 then
			return rock
		end
	end
	return field.rocks[1]
end

function MapService.updateRockLabel(rock)
	local gui = rock:FindFirstChild("Health")
	if not gui then
		return
	end
	local hp, maxHp = rock:GetAttribute("HP"), rock:GetAttribute("MaxHP")
	gui.Bar.Fill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
	gui.Bar.Text.Text = string.format("%s  %s", rock:GetAttribute("RockId"), NumberFormat(hp))
end

local function healthBar(rock)
	local gui = Instance.new("BillboardGui")
	gui.Name = "Health"
	gui.Size = UDim2.fromOffset(140, 26)
	gui.StudsOffset = Vector3.new(0, rock.Size.Y / 2 + 1.8, 0)
	gui.MaxDistance = 40
	gui.Parent = rock
	local bar = Instance.new("Frame")
	bar.Name = "Bar"
	bar.Size = UDim2.fromScale(1, 1)
	bar.BackgroundColor3 = Color3.fromRGB(30, 30, 40)
	bar.Parent = gui
	Instance.new("UICorner", bar).CornerRadius = UDim.new(1, 0)
	local stroke = Instance.new("UIStroke", bar)
	stroke.Thickness = 2
	stroke.Color = Color3.new(1, 1, 1)
	local fill = Instance.new("Frame")
	fill.Name = "Fill"
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(90, 230, 110)
	fill.Parent = bar
	Instance.new("UICorner", fill).CornerRadius = UDim.new(1, 0)
	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.Size = UDim2.fromScale(1, 1)
	text.BackgroundTransparency = 1
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.TextStrokeTransparency = 0.2
	text.ZIndex = 2
	text.Parent = bar
end

function MapService.spawnRock(field, position, folder)
	local def = pickRock(field)
	local rock = Models.rock(def, field.id, position)
	rock:SetAttribute("FieldId", field.id)
	rock:SetAttribute("RockId", def.id)
	rock:SetAttribute("MaxHP", def.hp)
	rock:SetAttribute("HP", def.hp)
	rock:SetAttribute("SpawnPos", position)
	healthBar(rock)
	MapService.updateRockLabel(rock)
	rock.Parent = folder
	CollectionService:AddTag(rock, "Rock")
	return rock
end

function MapService.respawnLater(rock)
	local field = Fields[rock:GetAttribute("FieldId")]
	local position = rock:GetAttribute("SpawnPos")
	local folder = rock.Parent
	rock:Destroy()
	task.delay(RESPAWN_SECONDS, function()
		if folder and folder.Parent then
			MapService.spawnRock(field, position, folder)
		end
	end)
end

-- Devuelve el id del campo en el que está una posición (o nil).
function MapService.fieldAt(position)
	for id, cf in MapService.fieldCFrames do
		local localPos = cf:PointToObjectSpace(position)
		if math.abs(localPos.X) <= FIELD_SIZE / 2 and math.abs(localPos.Z) <= FIELD_SIZE / 2 then
			return id
		end
	end
	return nil
end

local function decorate(field, model, cf)
	-- margin: separación de la valla para que los adornos anchos no se salgan.
	local function rand(margin)
		local limit = 50 - (margin or 0)
		local x, z
		repeat
			x, z = math.random(-limit, limit), math.random(-limit, limit)
			local atGate = math.abs(x) < 14 and z < 0 -- la puerta (lado -Z) queda despejada
		until (math.abs(x) > 30 or math.abs(z) > 30) and not atGate -- en los bordes, el centro es para las rocas
		return cf * Vector3.new(x, 0, z)
	end
	if field.theme == "meadow" then
		for _ = 1, 6 do Models.tree(model, rand(), Color3.fromRGB(90, 200, 90)) end
		for _ = 1, 30 do Models.flower(model, rand()) end
	elseif field.theme == "crystal" then
		local colors = { Color3.fromRGB(200, 120, 255), Color3.fromRGB(120, 200, 255), Color3.fromRGB(255, 150, 230) }
		for _ = 1, 22 do Models.crystal(model, rand(), colors[math.random(#colors)]) end
	elseif field.theme == "volcano" then
		Models.volcano(model, cf * Vector3.new(0, 0, 70))
		for _ = 1, 6 do Models.lavaPool(model, rand(4)) end
	elseif field.theme == "moon" then
		for _ = 1, 10 do Models.crater(model, rand(5)) end
		Models.rocket(model, cf * Vector3.new(40, 0, 40))
	elseif field.theme == "cosmic" then
		Models.portal(model, cf * Vector3.new(0, 0, 50), field.accent)
		for _ = 1, 25 do
			Models.star(model, cf * Vector3.new(math.random(-55, 55), math.random(12, 40), math.random(-55, 55)))
		end
		Models.planet(model, cf * Vector3.new(-40, 30, 30), Color3.fromRGB(120, 200, 255))
		Models.planet(model, cf * Vector3.new(45, 38, 10), Color3.fromRGB(255, 140, 90))
	end
end

local function fence(model, cf, color)
	local half = FIELD_SIZE / 2
	for side = 0, 3 do
		local sideCf = cf * CFrame.Angles(0, side * math.pi / 2, 0)
		for i = -half, half, 10 do
			local isGate = side == 0 and math.abs(i) <= 8
			if not isGate then
				Models.cylY(model, 3.5, 0.8, sideCf * CFrame.new(i, 1.75, -half), Color3.fromRGB(250, 250, 245), { CanCollide = true })
			end
		end
		-- Barandillas (dos tramos en el lado de la puerta)
		local segments = side == 0 and { { -half, -8 }, { 8, half } } or { { -half, half } }
		for _, seg in segments do
			local length = seg[2] - seg[1]
			local mid = (seg[1] + seg[2]) / 2
			for _, y in { 1.2, 2.6 } do
				P(model, { Size = Vector3.new(length, 0.5, 0.4), CFrame = sideCf * CFrame.new(mid, y, -half), Color = color, CanCollide = true })
			end
		end
	end
end

local function buildField(field)
	local angle = math.rad(field.angle)
	local center = Vector3.new(math.cos(angle) * FIELD_DISTANCE, 0, math.sin(angle) * FIELD_DISTANCE)
	local cf = CFrame.lookAt(center, Vector3.new(0, 0, 0))
	MapService.fieldCFrames[field.id] = cf

	local model = Instance.new("Model")
	model.Name = field.name
	P(model, { Name = "Ground", Size = Vector3.new(FIELD_SIZE, 1, FIELD_SIZE), CFrame = cf * CFrame.new(0, 0.1, 0), Color = field.ground, CanCollide = true, Material = Enum.Material.SmoothPlastic })
	fence(model, cf, field.accent)

	-- Camino desde la plaza hasta la puerta.
	local gate = cf * CFrame.new(0, 0, -FIELD_SIZE / 2)
	local fromHub = Vector3.new(0, 0, 0) + (gate.Position).Unit * 48
	local length = (gate.Position - fromHub).Magnitude
	P(model, { Name = "Path", Size = Vector3.new(12, 0.3, length), CFrame = CFrame.lookAt((gate.Position + fromHub) / 2, gate.Position) + Vector3.new(0, 0.05, 0), Color = Color3.fromRGB(240, 210, 150), CanCollide = true })

	-- Puerta con candado: el cliente la abre localmente si tienes potencia.
	local barrier = P(model, {
		Name = "Barrier",
		Size = Vector3.new(16, 10, 1),
		CFrame = gate * CFrame.new(0, 5, 0),
		Color = field.accent,
		Material = Enum.Material.ForceField,
		CanCollide = true,
	})
	barrier:SetAttribute("FieldId", field.id)
	barrier:SetAttribute("RequiredPower", field.requiredPower)
	CollectionService:AddTag(barrier, "FieldBarrier")

	-- Arco de entrada con el nombre.
	for _, x in { -8, 8 } do
		Models.cylY(model, 12, 1.4, gate * CFrame.new(x, 6, 0), field.accent, { CanCollide = true })
	end
	local arch = P(model, { Size = Vector3.new(20, 3, 1.2), CFrame = gate * CFrame.new(0, 13, 0), Color = field.accent })
	local title = field.requiredPower > 1 and string.format("%s\n🔒 Potencia %s", field.name, NumberFormat(field.requiredPower)) or field.name
	-- Tamaño en studs (Scale) para que de lejos no tape a los demás carteles.
	Models.billboard(arch, title, UDim2.fromScale(26, 7.5), Vector3.new(0, 6, 0))

	local rocks = Instance.new("Folder")
	rocks.Name = "Rocks"
	rocks.Parent = model
	local placed = {}
	local function isFree(pos)
		for _, other in placed do
			if (other - pos).Magnitude < ROCK_SPACING then
				return false
			end
		end
		return true
	end
	for _ = 1, ROCKS_PER_FIELD do
		local pos
		for _ = 1, 30 do -- busca un hueco para que las rocas no se monten
			pos = cf * Vector3.new(math.random(-38, 38), 0.6, math.random(-30, 38))
			if isFree(pos) then
				break
			end
		end
		table.insert(placed, pos)
		MapService.spawnRock(field, pos, rocks)
	end

	decorate(field, model, cf)
	model.Parent = mapFolder
end

local function buildHub()
	local hub = Instance.new("Model")
	hub.Name = "Plaza"
	Models.cylY(hub, 1, 96, CFrame.new(0, 0.1, 0), Color3.fromRGB(205, 170, 120), { CanCollide = true })
	Models.cylY(hub, 1.1, 80, CFrame.new(0, 0.12, 0), Color3.fromRGB(230, 200, 150), { CanCollide = true })

	-- Fuente-taladro gigante en el centro (el icono del juego).
	Models.cylY(hub, 2, 16, CFrame.new(0, 1, 0), Color3.fromRGB(120, 200, 255), { CanCollide = true })
	Models.cylY(hub, 2.2, 14, CFrame.new(0, 1.1, 0), Color3.fromRGB(80, 170, 255), { Material = Enum.Material.Glass, Transparency = 0.3 })
	local statue = Instance.new("Model")
	local big = Models.drillTool({ id = 6, name = "Estatua" })
	for _, part in big:GetChildren() do
		if part:IsA("BasePart") and part.Name ~= "Handle" then -- sin la empuñadura
			local weld = part:FindFirstChildOfClass("WeldConstraint")
			if weld then
				weld:Destroy()
			end
			part.Anchored = true
			part.CanCollide = true
			part.Parent = statue
		end
	end
	big:Destroy()
	-- Pivote en el eje del taladro: escalar x4 y girar la broca (-Z) hacia el cielo.
	statue.WorldPivot = CFrame.new(0, 0.75, 0)
	statue:ScaleTo(4)
	statue:PivotTo(CFrame.new(0, 5, 0) * CFrame.Angles(math.rad(90), 0, 0))
	statue.Name = "EstatuaTaladro"
	statue.Parent = hub

	local shopDefs = {
		{ key = "Drills", title = "⛏️ TALADROS", color = Color3.fromRGB(255, 140, 40), angle = 54 },
		{ key = "Miners", title = "🤖 MINEROS", color = Color3.fromRGB(70, 160, 255), angle = 126 },
		{ key = "Sell",   title = "💰 VENDER",  color = Color3.fromRGB(60, 200, 90), angle = 270 },
	}
	for _, def in shopDefs do
		local a = math.rad(def.angle)
		local pos = Vector3.new(math.cos(a) * 32, 0.6, math.sin(a) * 32)
		local cf = CFrame.lookAt(pos, Vector3.new(0, 0.6, 0))
		local _, counter = Models.stand(hub, cf, def.title, def.color)
		local prompt = Instance.new("ProximityPrompt")
		prompt.ActionText = def.key == "Sell" and "Vender mochila" or "Abrir tienda"
		prompt.ObjectText = def.title
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Parent = counter
		counter:SetAttribute("Shop", def.key)
		MapService.shops[def.key] = counter
		if def.key == "Sell" then
			local pad = P(hub, { Name = "SellPad", Size = Vector3.new(12, 0.4, 8), CFrame = cf * CFrame.new(0, 0.1, -7), Color = Color3.fromRGB(60, 220, 90), Material = Enum.Material.Neon, CanCollide = true })
			Models.billboard(pad, "Písame para vender", UDim2.fromScale(11, 2), Vector3.new(0, 2.5, 0))
			MapService.sellPad = pad
		end
	end

	-- Árboles alrededor de la plaza.
	for i = 0, 11 do
		local a = i / 12 * math.pi * 2 + 0.26
		Models.tree(hub, Vector3.new(math.cos(a) * 55, 0, math.sin(a) * 55), Color3.fromRGB(100, 210, 100))
	end
	hub.Parent = mapFolder
end

local function setupLighting()
	Lighting.ClockTime = 14
	Lighting.Brightness = 2 -- con más, los suelos claros salen quemados en blanco
	Lighting.Ambient = Color3.fromRGB(90, 90, 105)
	Lighting.OutdoorAmbient = Color3.fromRGB(115, 115, 130)
	Lighting.GlobalShadows = true
	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Density = 0.25
	atmosphere.Color = Color3.fromRGB(200, 230, 255)
	atmosphere.Haze = 0.5
	atmosphere.Parent = Lighting
	local cc = Lighting:FindFirstChildOfClass("ColorCorrectionEffect") or Instance.new("ColorCorrectionEffect")
	cc.Saturation = 0.25
	cc.Contrast = 0.05
	cc.Parent = Lighting
end

function MapService.start()
	-- Fuera lo que trae la plantilla Baseplate (su SpawnLocation competiría con el nuestro).
	for _, name in { "Baseplate", "SpawnLocation" } do
		local old = workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	mapFolder = Instance.new("Folder")
	mapFolder.Name = "Map"
	mapFolder.Parent = workspace

	P(mapFolder, { Name = "Grass", Size = Vector3.new(700, 2, 700), CFrame = CFrame.new(0, -1, 0), Color = Color3.fromRGB(110, 205, 90), Material = Enum.Material.Grass, CanCollide = true })
	buildHub()
	for _, field in Fields do
		buildField(field)
	end

	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 0.4, 10)
	spawn.CFrame = CFrame.new(0, 0.85, 20)
	spawn.Transparency = 1
	spawn.CanCollide = false
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = mapFolder
	setupLighting()
end

return MapService
