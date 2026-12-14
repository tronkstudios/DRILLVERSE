-- Modelos originales hechos con piezas básicas: estilo cartoon, colores vivos,
-- formas redondeadas. Si luego haces modelos en Blender o Studio, sustituye
-- estas funciones por clones de tus modelos (mismos nombres).
local Models = {}

local RAD = math.rad

-- Crea una pieza con valores por defecto "cartoon".
local function P(parent, props)
	local part = Instance.new("Part")
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CanCollide = false
	part.Anchored = true
	part.CastShadow = true
	for key, value in props do
		part[key] = value
	end
	part.Parent = parent
	return part
end
Models.P = P

local function ball(parent, size, cf, color, extra)
	local props = { Shape = Enum.PartType.Ball, Size = size, CFrame = cf, Color = color }
	for k, v in extra or {} do
		props[k] = v
	end
	return P(parent, props)
end

-- Cilindro cuyo eje apunta en la dirección -Z del cframe dado.
local function cylZ(parent, length, diameter, cf, color, extra)
	local props = {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(length, diameter, diameter),
		CFrame = cf * CFrame.Angles(0, RAD(90), 0),
		Color = color,
	}
	for k, v in extra or {} do
		props[k] = v
	end
	return P(parent, props)
end

-- Cilindro vertical (eje Y).
local function cylY(parent, height, diameter, cf, color, extra)
	local props = {
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(height, diameter, diameter),
		CFrame = cf * CFrame.Angles(0, 0, RAD(90)),
		Color = color,
	}
	for k, v in extra or {} do
		props[k] = v
	end
	return P(parent, props)
end
Models.cylY = cylY

local function weldAll(model, root)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") and d ~= root then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = d
			weld.Parent = d
			d.Anchored = false
			d.Massless = true
		end
	end
	root.Anchored = false
end

------------------------------------------------------------------ TALADROS
-- La empuñadura (Handle) es vertical; el cuerpo y la broca miran hacia -Z.
local C = CFrame.new
local DRILL_BUILDERS = {}

DRILL_BUILDERS[1] = function(tool, h) -- Pico de madera
	h.Size = Vector3.new(0.35, 3.2, 0.35)
	h.Color = Color3.fromRGB(160, 105, 60)
	P(tool, { Size = Vector3.new(0.5, 0.5, 2.8), CFrame = C(0, 1.5, 0), Color = Color3.fromRGB(150, 150, 160) })
	ball(tool, Vector3.new(0.6, 0.6, 0.6), C(0, 1.5, -1.4), Color3.fromRGB(120, 120, 130))
	ball(tool, Vector3.new(0.6, 0.6, 0.6), C(0, 1.5, 1.4), Color3.fromRGB(120, 120, 130))
end

local function genericDrill(tool, h, o)
	h.Size = Vector3.new(0.5, 1.3, 0.6)
	h.Color = o.grip
	local body = P(tool, { Size = o.body, CFrame = C(0, 0.75, -o.body.Z / 2 + 0.3), Color = o.color })
	ball(tool, Vector3.new(o.body.X, o.body.Y, o.body.X) * 1.05, C(0, 0.75, 0.3), o.color)
	P(tool, { Size = Vector3.new(o.body.X + 0.05, 0.25, o.body.Z * 0.6), CFrame = body.CFrame * C(0, o.body.Y / 2 - 0.05, 0), Color = o.stripe })
	local front = -o.body.Z + 0.3
	cylZ(tool, 0.4, o.body.Y * 0.8, C(0, 0.75, front - 0.2), o.stripe)
	-- Broca cónica: anillos cada vez más finos, alternando color para que parezca una espiral.
	local rings = 6
	local ringLength = o.bitLength / rings
	for i = 1, rings do
		local width = o.bitWidth * (1.9 - 1.5 * (i - 1) / (rings - 1))
		local color = i % 2 == 1 and o.bit or o.bit:Lerp(Color3.new(0, 0, 0), 0.35)
		cylZ(tool, ringLength, width, C(0, 0.75, front - 0.4 - ringLength * (i - 0.5)), color, o.bitExtra)
	end
	local tipSize = o.bitWidth * 0.4
	ball(tool, Vector3.new(tipSize, tipSize, tipSize), C(0, 0.75, front - 0.4 - o.bitLength), o.tip, o.tipExtra)
end

DRILL_BUILDERS[2] = function(tool, h) -- Taladro de mano
	genericDrill(tool, h, {
		grip = Color3.fromRGB(60, 60, 70), color = Color3.fromRGB(255, 210, 50), stripe = Color3.fromRGB(40, 40, 50),
		body = Vector3.new(0.7, 0.8, 1.6), bit = Color3.fromRGB(190, 190, 200), bitLength = 1.2, bitWidth = 0.25,
		tip = Color3.fromRGB(150, 150, 160),
	})
end

DRILL_BUILDERS[3] = function(tool, h) -- Taladro eléctrico
	genericDrill(tool, h, {
		grip = Color3.fromRGB(30, 30, 35), color = Color3.fromRGB(255, 120, 30), stripe = Color3.fromRGB(30, 30, 35),
		body = Vector3.new(0.8, 0.95, 2), bit = Color3.fromRGB(200, 200, 215), bitLength = 1.8, bitWidth = 0.3,
		tip = Color3.fromRGB(120, 220, 255), tipExtra = { Material = Enum.Material.Neon },
	})
end

DRILL_BUILDERS[4] = function(tool, h) -- Perforadora
	genericDrill(tool, h, {
		grip = Color3.fromRGB(40, 40, 40), color = Color3.fromRGB(230, 40, 50), stripe = Color3.fromRGB(255, 220, 60),
		body = Vector3.new(1.1, 1.2, 2.6), bit = Color3.fromRGB(110, 110, 120), bitLength = 2.4, bitWidth = 0.55,
		tip = Color3.fromRGB(255, 220, 60),
	})
	-- Asa superior
	P(tool, { Size = Vector3.new(0.25, 0.25, 1.4), CFrame = C(0, 1.65, -0.8), Color = Color3.fromRGB(40, 40, 40) })
end

DRILL_BUILDERS[5] = function(tool, h) -- Taladro láser
	genericDrill(tool, h, {
		grip = Color3.fromRGB(240, 240, 250), color = Color3.fromRGB(245, 245, 255), stripe = Color3.fromRGB(0, 220, 255),
		body = Vector3.new(1, 1.1, 2.4), bit = Color3.fromRGB(0, 230, 255), bitLength = 2.6, bitWidth = 0.35,
		bitExtra = { Material = Enum.Material.Neon }, tip = Color3.fromRGB(255, 255, 255), tipExtra = { Material = Enum.Material.Neon },
	})
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(0, 230, 255)
	light.Range = 10
	light.Parent = h
end

DRILL_BUILDERS[6] = function(tool, h) -- Brazo de Mecha
	genericDrill(tool, h, {
		grip = Color3.fromRGB(50, 50, 60), color = Color3.fromRGB(80, 90, 110), stripe = Color3.fromRGB(255, 80, 200),
		body = Vector3.new(1.8, 1.8, 3.2), bit = Color3.fromRGB(255, 80, 200), bitLength = 3.6, bitWidth = 0.9,
		bitExtra = { Material = Enum.Material.Neon }, tip = Color3.fromRGB(255, 255, 255), tipExtra = { Material = Enum.Material.Neon },
	})
	-- Blindaje lateral del mecha
	P(tool, { Size = Vector3.new(0.3, 1.2, 2.2), CFrame = C(1, 0.75, -1.2), Color = Color3.fromRGB(255, 200, 60) })
	P(tool, { Size = Vector3.new(0.3, 1.2, 2.2), CFrame = C(-1, 0.75, -1.2), Color = Color3.fromRGB(255, 200, 60) })
end

function Models.drillTool(drill)
	local tool = Instance.new("Tool")
	tool.Name = drill.name
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("DrillId", drill.id)

	local handle = P(tool, { Name = "Handle", CFrame = CFrame.new() })
	DRILL_BUILDERS[drill.id](tool, handle)
	weldAll(tool, handle)
	-- Empuñadura vertical en la mano, broca hacia delante (-Z). El pico se agarra más abajo.
	tool.Grip = CFrame.new(0, drill.id == 1 and -0.9 or 0, 0)
	return tool
end

------------------------------------------------------------------ MINEROS
local MINER_BUILDERS = {}

MINER_BUILDERS.Minibot = function(m, root)
	root.Size = Vector3.new(1.6, 1.3, 1.4)
	root.Color = Color3.fromRGB(70, 160, 255)
	ball(m, Vector3.new(1.5, 1.5, 1.5), C(0, 1.2, 0), Color3.fromRGB(245, 245, 255))
	ball(m, Vector3.new(0.35, 0.35, 0.2), C(-0.3, 1.3, -0.7), Color3.fromRGB(20, 20, 30))
	ball(m, Vector3.new(0.35, 0.35, 0.2), C(0.3, 1.3, -0.7), Color3.fromRGB(20, 20, 30))
	cylY(m, 0.7, 0.1, C(0, 2.2, 0), Color3.fromRGB(80, 80, 90))
	ball(m, Vector3.new(0.35, 0.35, 0.35), C(0, 2.6, 0), Color3.fromRGB(255, 60, 80), { Material = Enum.Material.Neon })
	cylZ(m, 0.9, 0.25, C(0.9, 0, -0.5), Color3.fromRGB(190, 190, 200))
	ball(m, Vector3.new(0.6, 0.6, 0.6), C(-0.55, -0.75, 0), Color3.fromRGB(40, 40, 50))
	ball(m, Vector3.new(0.6, 0.6, 0.6), C(0.55, -0.75, 0), Color3.fromRGB(40, 40, 50))
end

MINER_BUILDERS.Topo = function(m, root)
	root.Shape = Enum.PartType.Ball
	root.Size = Vector3.new(2.2, 2.2, 2.2)
	root.Color = Color3.fromRGB(140, 95, 65)
	ball(m, Vector3.new(0.6, 0.5, 0.6), C(0, -0.1, -1.05), Color3.fromRGB(255, 140, 170))
	ball(m, Vector3.new(0.3, 0.3, 0.2), C(-0.4, 0.35, -0.95), Color3.fromRGB(20, 20, 20))
	ball(m, Vector3.new(0.3, 0.3, 0.2), C(0.4, 0.35, -0.95), Color3.fromRGB(20, 20, 20))
	cylY(m, 0.35, 1.5, C(0, 0.95, 0), Color3.fromRGB(255, 210, 40)) -- casco
	ball(m, Vector3.new(1.3, 0.8, 1.3), C(0, 1.1, 0), Color3.fromRGB(255, 210, 40))
	ball(m, Vector3.new(0.35, 0.35, 0.2), C(0, 1.2, -0.65), Color3.fromRGB(255, 255, 200), { Material = Enum.Material.Neon })
	cylZ(m, 0.9, 0.3, C(-1, -0.3, -0.7), Color3.fromRGB(200, 200, 210))
	cylZ(m, 0.9, 0.3, C(1, -0.3, -0.7), Color3.fromRGB(200, 200, 210))
end

MINER_BUILDERS.Dron = function(m, root)
	root.Size = Vector3.new(1.6, 0.6, 1.6)
	root.Color = Color3.fromRGB(90, 220, 140)
	ball(m, Vector3.new(1.2, 0.9, 1.2), C(0, 0.4, 0), Color3.fromRGB(60, 60, 70))
	ball(m, Vector3.new(0.5, 0.3, 0.2), C(0, 0.45, -0.6), Color3.fromRGB(0, 255, 180), { Material = Enum.Material.Neon })
	for _, offset in { Vector3.new(1.1, 0, 1.1), Vector3.new(-1.1, 0, 1.1), Vector3.new(1.1, 0, -1.1), Vector3.new(-1.1, 0, -1.1) } do
		P(m, { Size = Vector3.new(0.2, 0.2, 1.6), CFrame = CFrame.lookAt(Vector3.zero, offset) * C(0, 0, -0.8), Color = Color3.fromRGB(60, 60, 70) })
		cylY(m, 0.1, 1.1, C(offset + Vector3.new(0, 0.2, 0)), Color3.fromRGB(255, 255, 255), { Transparency = 0.3 })
	end
	cylY(m, 0.9, 0.3, C(0, -0.7, 0), Color3.fromRGB(200, 200, 210))
	ball(m, Vector3.new(0.3, 0.3, 0.3), C(0, -1.15, 0), Color3.fromRGB(150, 150, 160))
end

MINER_BUILDERS.Excavadora = function(m, root)
	root.Size = Vector3.new(2.2, 1, 2.6)
	root.Color = Color3.fromRGB(255, 200, 30)
	P(m, { Size = Vector3.new(0.6, 0.8, 2.8), CFrame = C(-1.25, -0.5, 0), Color = Color3.fromRGB(40, 40, 45) })
	P(m, { Size = Vector3.new(0.6, 0.8, 2.8), CFrame = C(1.25, -0.5, 0), Color = Color3.fromRGB(40, 40, 45) })
	P(m, { Size = Vector3.new(1.6, 1.2, 1.3), CFrame = C(0, 1.1, 0.4), Color = Color3.fromRGB(255, 200, 30) })
	P(m, { Size = Vector3.new(1.4, 0.8, 0.1), CFrame = C(0, 1.2, -0.27), Color = Color3.fromRGB(150, 220, 255), Material = Enum.Material.Glass, Transparency = 0.2 })
	P(m, { Size = Vector3.new(0.35, 0.35, 1.8), CFrame = C(0, 0.6, -1.9) * CFrame.Angles(RAD(-20), 0, 0), Color = Color3.fromRGB(255, 200, 30) })
	cylZ(m, 1.2, 0.6, C(0, 0.2, -3.1), Color3.fromRGB(190, 190, 200))
	ball(m, Vector3.new(0.5, 0.5, 0.5), C(0, 0.2, -3.7), Color3.fromRGB(255, 80, 60))
end

MINER_BUILDERS.MechaDorado = function(m, root)
	local gold = Color3.fromRGB(255, 200, 40)
	root.Size = Vector3.new(2, 1.8, 1.4)
	root.Color = gold
	root.Material = Enum.Material.Metal
	ball(m, Vector3.new(1.3, 1.1, 1.2), C(0, 1.4, 0), gold, { Material = Enum.Material.Metal })
	P(m, { Size = Vector3.new(1, 0.25, 0.1), CFrame = C(0, 1.45, -0.6), Color = Color3.fromRGB(0, 255, 255), Material = Enum.Material.Neon })
	P(m, { Size = Vector3.new(0.6, 1.6, 0.6), CFrame = C(-0.6, -1.6, 0), Color = Color3.fromRGB(60, 60, 70) })
	P(m, { Size = Vector3.new(0.6, 1.6, 0.6), CFrame = C(0.6, -1.6, 0), Color = Color3.fromRGB(60, 60, 70) })
	ball(m, Vector3.new(0.9, 0.9, 0.9), C(-1.3, 0.5, 0), gold, { Material = Enum.Material.Metal })
	ball(m, Vector3.new(0.9, 0.9, 0.9), C(1.3, 0.5, 0), gold, { Material = Enum.Material.Metal })
	cylZ(m, 1.8, 0.5, C(1.4, 0, -1), Color3.fromRGB(255, 255, 255), { Material = Enum.Material.Neon })
	local sparkle = Instance.new("Sparkles")
	sparkle.SparkleColor = gold
	sparkle.Parent = root
end

function Models.miner(minerId)
	local m = Instance.new("Model")
	m.Name = minerId
	local root = P(m, { Name = "Root", CFrame = CFrame.new() })
	MINER_BUILDERS[minerId](m, root)
	m.PrimaryPart = root
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			d.CanQuery = false
			d.CanTouch = false
		end
	end
	return m
end

------------------------------------------------------------------ ROCAS
-- Devuelve la pieza principal (con etiqueta "Rock"); las gemas van dentro.
function Models.rock(def, fieldId, position)
	local size = 3 + fieldId * 0.6 + math.random() * 0.8
	local stone = Color3.fromRGB(150, 145, 140):Lerp(def.color, 0.25)
	local rock = ball(nil, Vector3.new(size, size * 0.8, size), CFrame.new(position + Vector3.new(0, size * 0.35, 0)) * CFrame.Angles(0, math.random() * 6.28, 0), stone)
	rock.Name = "Rock"
	rock.CanCollide = true
	rock.Material = Enum.Material.SmoothPlastic
	for i = 1, 4 do
		local angle = i * 1.57 + math.random()
		local gemSize = size * (0.25 + math.random() * 0.15)
		local offset = Vector3.new(math.cos(angle) * size * 0.38, size * (0.05 + math.random() * 0.2), math.sin(angle) * size * 0.38)
		local gem = P(rock, {
			Name = "Gem",
			Size = Vector3.new(gemSize * 0.7, gemSize, gemSize * 0.7),
			CFrame = rock.CFrame * CFrame.new(offset) * CFrame.Angles(math.random() - 0.5, math.random() * 3, math.random() - 0.5),
			Color = def.color,
			Material = fieldId >= 4 and Enum.Material.Neon or Enum.Material.SmoothPlastic,
		})
		gem.CanCollide = false
	end
	return rock
end

------------------------------------------------------------------ DECORACIÓN
function Models.tree(parent, position, leafColor)
	local height = 6 + math.random() * 4
	cylY(parent, height, 1.4, CFrame.new(position + Vector3.new(0, height / 2, 0)), Color3.fromRGB(140, 90, 50), { CanCollide = true })
	for i = 1, 3 do
		local s = 6 - i + math.random() * 2
		ball(parent, Vector3.new(s, s, s), CFrame.new(position + Vector3.new((math.random() - 0.5) * 3, height + i * 1.2, (math.random() - 0.5) * 3)), leafColor)
	end
end

function Models.flower(parent, position)
	local colors = { Color3.fromRGB(255, 90, 140), Color3.fromRGB(255, 230, 80), Color3.fromRGB(150, 120, 255), Color3.fromRGB(255, 255, 255) }
	cylY(parent, 1, 0.15, CFrame.new(position + Vector3.new(0, 0.5, 0)), Color3.fromRGB(60, 160, 60))
	ball(parent, Vector3.new(0.7, 0.4, 0.7), CFrame.new(position + Vector3.new(0, 1.05, 0)), colors[math.random(#colors)])
	ball(parent, Vector3.new(0.25, 0.25, 0.25), CFrame.new(position + Vector3.new(0, 1.2, 0)), Color3.fromRGB(255, 200, 40))
end

function Models.crystal(parent, position, color)
	local h = 4 + math.random() * 6
	local part = P(parent, {
		Size = Vector3.new(1.4, h, 1.4),
		CFrame = CFrame.new(position + Vector3.new(0, h / 2 - 0.5, 0)) * CFrame.Angles((math.random() - 0.5) * 0.6, math.random() * 3, (math.random() - 0.5) * 0.6),
		Color = color,
		Material = Enum.Material.Glass,
		Transparency = 0.15,
		CanCollide = true,
	})
	local light = Instance.new("PointLight")
	light.Color = color
	light.Range = 12
	light.Brightness = 1.5
	light.Parent = part
end

function Models.lavaPool(parent, position)
	local d = 8 + math.random() * 6
	-- El suelo de los campos está a 0.6: la charca tiene que asomar por encima.
	cylY(parent, 0.3, d + 2, CFrame.new(position + Vector3.new(0, 0.6, 0)), Color3.fromRGB(60, 40, 40))
	cylY(parent, 0.35, d, CFrame.new(position + Vector3.new(0, 0.65, 0)), Color3.fromRGB(255, 120, 20), { Material = Enum.Material.Neon })
end

function Models.volcano(parent, position)
	for i = 0, 5 do
		cylY(parent, 4, 34 - i * 5, CFrame.new(position + Vector3.new(0, 2 + i * 4, 0)), Color3.fromRGB(110 - i * 8, 70 - i * 5, 60 - i * 4), { CanCollide = true })
	end
	local top = cylY(parent, 0.5, 8, CFrame.new(position + Vector3.new(0, 24.1, 0)), Color3.fromRGB(255, 120, 20), { Material = Enum.Material.Neon })
	local smoke = Instance.new("Smoke")
	smoke.Color = Color3.fromRGB(90, 80, 80)
	smoke.Size = 6
	smoke.RiseVelocity = 8
	smoke.Parent = top
end

function Models.crater(parent, position)
	local d = 10 + math.random() * 8
	cylY(parent, 0.3, d, CFrame.new(position + Vector3.new(0, 0.6, 0)), Color3.fromRGB(170, 175, 190))
	cylY(parent, 0.35, d * 0.7, CFrame.new(position + Vector3.new(0, 0.65, 0)), Color3.fromRGB(140, 145, 165))
end

function Models.rocket(parent, position)
	cylY(parent, 14, 4, CFrame.new(position + Vector3.new(0, 9, 0)), Color3.fromRGB(245, 245, 250), { CanCollide = true })
	for i = 0, 3 do
		cylY(parent, 1, 3.6 - i * 0.9, CFrame.new(position + Vector3.new(0, 16.5 + i, 0)), Color3.fromRGB(255, 70, 70))
	end
	ball(parent, Vector3.new(1.6, 1.6, 0.4), CFrame.new(position + Vector3.new(0, 12, -2)), Color3.fromRGB(120, 200, 255), { Material = Enum.Material.Glass })
	for a = 0, 3 do
		P(parent, { Size = Vector3.new(0.4, 4, 2.5), CFrame = CFrame.new(position + Vector3.new(0, 3.5, 0)) * CFrame.Angles(0, a * RAD(90), 0) * CFrame.new(0, 0, 2.6), Color = Color3.fromRGB(255, 70, 70) })
	end
end

function Models.star(parent, position)
	local s = 1 + math.random() * 2
	local part = ball(parent, Vector3.new(s, s, s), CFrame.new(position), Color3.fromRGB(255, 240, 150), { Material = Enum.Material.Neon })
	return part
end

function Models.planet(parent, position, color)
	local s = 8 + math.random() * 6
	ball(parent, Vector3.new(s, s, s), CFrame.new(position), color)
	cylY(parent, 0.2, s * 1.8, CFrame.new(position) * CFrame.Angles(RAD(20), 0, RAD(10)), Color3.fromRGB(255, 220, 160), { Transparency = 0.3 })
end

function Models.portal(parent, position, color)
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		ball(parent, Vector3.new(2, 2, 2), CFrame.new(position + Vector3.new(math.cos(a) * 8, 9 + math.sin(a) * 8, 0)), color, { Material = Enum.Material.Neon })
	end
	cylZ(parent, 0.2, 15, CFrame.new(position + Vector3.new(0, 9, 0)), Color3.fromRGB(40, 0, 80), { Material = Enum.Material.ForceField, Transparency = 0.2 })
end

-- Puesto de tienda con toldo de rayas (estilo mercadillo).
function Models.stand(parent, cf, title, mainColor)
	local model = Instance.new("Model")
	model.Name = title
	local counter = P(model, { Name = "Counter", Size = Vector3.new(12, 3.5, 4), CFrame = cf * CFrame.new(0, 1.75, 0), Color = Color3.fromRGB(200, 140, 80), CanCollide = true })
	P(model, { Size = Vector3.new(12.4, 0.4, 4.4), CFrame = cf * CFrame.new(0, 3.7, 0), Color = Color3.fromRGB(240, 220, 190) })
	for _, x in { -5.6, 5.6 } do
		for _, z in { -1.6, 3.6 } do
			cylY(model, 9, 0.6, cf * CFrame.new(x, 4.5, z), Color3.fromRGB(240, 240, 240), { CanCollide = true })
		end
	end
	for i = 0, 5 do
		P(model, {
			Size = Vector3.new(2, 0.4, 7),
			CFrame = cf * CFrame.new(-5 + i * 2, 9.6, 1) * CFrame.Angles(RAD(-12), 0, 0),
			Color = i % 2 == 0 and mainColor or Color3.fromRGB(255, 255, 255),
		})
	end
	local signPart = P(model, { Size = Vector3.new(10, 2.6, 0.4), CFrame = cf * CFrame.new(0, 11.6, -1.6), Color = mainColor })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = signPart
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Text = title
	label.Parent = gui
	model.PrimaryPart = counter
	model.Parent = parent
	return model, counter
end

-- Cartel flotante con texto.
function Models.billboard(part, text, size, offset, color)
	local gui = Instance.new("BillboardGui")
	gui.Size = size or UDim2.fromOffset(300, 60)
	gui.StudsOffset = offset or Vector3.new(0, 4, 0)
	gui.LightInfluence = 0
	gui.MaxDistance = 400
	gui.Parent = part
	local label = Instance.new("TextLabel")
	label.Name = "Label"
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Text = text
	label.Parent = gui
	return label
end

return Models
