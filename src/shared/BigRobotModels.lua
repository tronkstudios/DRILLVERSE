-- Modelos de los robots grandes por tallas (Config/RobotSizes), hechos con piezas.
-- Se dibujan a escala 1 (unos 5 studs de alto) y se agrandan con Model:ScaleTo según su talla.
--
--   BigRobotModels.build(id)  -> Model anclado, con PrimaryPart "Root" en el suelo, en el centro.
--   BigRobotModels.rig(model) -> suelda todo a Root y deja solo Root anclado (para moverlo barato).
--   BigRobotModels.effect(model, name, on) -> enciende o apaga "Sparks" (taladro) o "Flame" (motores).
--
-- Piezas con nombre: "Drill" (punta del taladro, con chispas), "Thruster" (toberas, con fuego),
-- "Glow" (luces de color neón). El resto se llama "Plate".
local RobotSizes = require(script.Parent.Config.RobotSizes)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local RGB = Color3.fromRGB
local rad = math.rad

local BigRobotModels = {}

local METAL = Enum.Material.Metal
local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local DIAMOND = Enum.Material.DiamondPlate

local DARK = RGB(46, 48, 58)
local STEEL = RGB(150, 156, 168)

local function piece(m, size, cf, color, material, name, shape)
	local p = Instance.new("Part")
	p.Name = name or "Plate"
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or SMOOTH
	p.Anchored = true
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if shape then
		p.Shape = shape
	end
	p.Parent = m
	return p
end

local function box(m, x, y, z, cf, color, material, name)
	return piece(m, V(x, y, z), cf, color, material, name)
end

-- Cilindro con el eje a lo largo de Z (los de Roblox van por X).
local function tube(m, length, diameter, cf, color, material, name)
	return piece(m, V(length, diameter, diameter), cf * A(0, rad(90), 0), color, material, name, Enum.PartType.Cylinder)
end

local function ball(m, d, cf, color, material, name)
	return piece(m, V(d, d, d), cf, color, material, name, Enum.PartType.Ball)
end

-- Broca: tres tramos cada vez más finos hacia -Z desde `cf`, y la punta con chispas.
local function drillBit(m, cf, length, radius, color)
	local step = length / 3
	for i = 0, 2 do
		local d = radius * 2 * (1 - i * 0.3)
		tube(m, step, d, cf * C(0, 0, -step * (i + 0.5)), i % 2 == 0 and color or STEEL, METAL)
		-- Estrías de la broca.
		box(m, d * 0.18, d * 1.05, step * 0.3, cf * C(0, 0, -step * (i + 0.5)) * A(0, 0, rad(45)), STEEL, METAL)
	end
	local tip = box(m, radius * 0.6, radius * 0.6, radius * 0.6, cf * C(0, 0, -length - radius * 0.2) * A(rad(45), rad(45), 0), STEEL, METAL, "Drill")
	local at = Instance.new("Attachment")
	at.Name = "Tip"
	at.Parent = tip
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Sparks"
	sparks.Enabled = false
	sparks.Rate = 40
	sparks.Lifetime = NumberRange.new(0.2, 0.45)
	sparks.Speed = NumberRange.new(6, 12)
	sparks.SpreadAngle = Vector2.new(70, 70)
	sparks.Acceleration = V(0, -20, 0)
	sparks.Size = NumberSequence.new(0.25, 0)
	sparks.Color = ColorSequence.new(RGB(255, 230, 140), RGB(255, 120, 40))
	sparks.LightEmission = 1
	sparks.Parent = at
	return tip
end

local function eye(m, size, cf, color)
	local p = piece(m, size, cf, color, NEON, "Glow")
	p.CastShadow = false
	return p
end

-- Tobera con fuego (apunta hacia abajo).
local function thruster(m, cf, d, glow)
	tube(m, d * 1.4, d, cf * A(rad(90), 0, 0), DARK, METAL)
	local nozzle = piece(m, V(d * 0.5, d * 1.1, d * 1.1), cf * C(0, -d * 0.85, 0) * A(0, 0, rad(90)), STEEL, METAL, "Thruster", Enum.PartType.Cylinder)
	local at = Instance.new("Attachment")
	at.Name = "Exhaust"
	at.Position = V(0, 0, 0)
	at.Parent = nozzle
	local fire = Instance.new("ParticleEmitter")
	fire.Name = "Flame"
	fire.Enabled = false
	fire.EmissionDirection = Enum.NormalId.Left -- el cilindro está girado: -X local apunta abajo
	fire.Rate = 60
	fire.Lifetime = NumberRange.new(0.25, 0.5)
	fire.Speed = NumberRange.new(14, 22)
	fire.SpreadAngle = Vector2.new(8, 8)
	fire.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, d * 0.9), NumberSequenceKeypoint.new(1, 0) })
	fire.Color = ColorSequence.new(RGB(255, 255, 255), glow)
	fire.LightEmission = 1
	fire.Parent = at
	return nozzle
end

------------------------------------------------------------------ FORMAS
-- Rover de orugas (XS y S).
local function rover(m, def)
	local body, accent, glow = def.body, def.accent, def.glow
	for _, s in { -1, 1 } do
		box(m, 0.9, 1.1, 4.4, C(s * 1.75, 0.6, 0), accent, DIAMOND)
		for i = -1, 1 do
			tube(m, 0.95, 1, C(s * 1.75, 0.55, i * 1.5) * A(0, rad(90), 0), DARK, METAL)
		end
		box(m, 0.3, 0.3, 3.6, C(s * 2.25, 0.85, 0), STEEL, METAL)
	end
	box(m, 3, 1, 4, C(0, 1.4, 0), body)
	box(m, 3.2, 0.25, 4.2, C(0, 1.95, 0), accent, METAL)
	box(m, 2, 1.4, 1.8, C(0, 2.75, 0.7), body)
	box(m, 2.2, 0.25, 2, C(0, 3.55, 0.7), accent, METAL)
	eye(m, V(1.6, 0.45, 0.1), C(0, 2.9, -0.24), glow)
	-- Antena con luz.
	box(m, 0.15, 1.1, 0.15, C(0.7, 4.2, 1.2), STEEL, METAL)
	ball(m, 0.4, C(0.7, 4.8, 1.2), glow, NEON, "Glow")
	-- Brazo taladro delante.
	box(m, 0.8, 0.8, 0.8, C(0, 1.7, -2.2), accent, METAL)
	box(m, 0.55, 0.55, 1.3, C(0, 1.55, -2.9), body)
	drillBit(m, C(0, 1.5, -3.55), 1.8, 0.45, RGB(255, 210, 80))
	-- Pilotos traseros.
	for _, s in { -1, 1 } do
		eye(m, V(0.5, 0.3, 0.1), C(s * 1, 1.5, 2.05), RGB(255, 80, 60))
	end
end

-- Andador (M y L) y, con extras, volador (XL y XXL).
local function walker(m, def, flyer)
	local body, accent, glow = def.body, def.accent, def.glow
	for _, s in { -1, 1 } do
		box(m, 1.1, 0.45, 1.5, C(s * 0.75, 0.22, -0.1), accent, DIAMOND)
		box(m, 0.65, 1.1, 0.65, C(s * 0.75, 1, 0), body)
		box(m, 0.75, 0.5, 0.75, C(s * 0.75, 1.6, -0.1), accent, METAL) -- rodilla
		box(m, 0.75, 1, 0.75, C(s * 0.75, 2.2, 0), body)
	end
	box(m, 2.1, 0.6, 1.1, C(0, 2.85, 0), accent, METAL)
	box(m, 2.5, 1.7, 1.5, C(0, 3.95, 0), body)
	box(m, 1.8, 1, 0.2, C(0, 4, -0.8), accent, METAL) -- peto
	eye(m, V(0.6, 0.6, 0.12), C(0, 4, -0.92), glow)
	-- Hombros.
	for _, s in { -1, 1 } do
		box(m, 0.95, 0.95, 1.1, C(s * 1.7, 4.45, 0), accent, METAL)
	end
	-- Brazo izquierdo con pinza.
	box(m, 0.55, 1.1, 0.55, C(-1.75, 3.5, 0), body)
	box(m, 0.65, 0.65, 0.65, C(-1.75, 2.75, 0), STEEL, METAL)
	for _, s in { -1, 1 } do
		box(m, 0.2, 0.6, 0.25, C(-1.75 + s * 0.2, 2.25, -0.1), DARK, METAL)
	end
	-- Brazo derecho: taladro hacia delante.
	box(m, 0.6, 0.9, 0.6, C(1.75, 3.7, 0), body)
	box(m, 0.75, 0.75, 1.4, C(1.75, 3.2, -0.6), accent, METAL)
	drillBit(m, C(1.75, 3.2, -1.3), flyer and 2.4 or 1.9, flyer and 0.55 or 0.45, flyer and glow or RGB(255, 210, 80))
	-- Cabeza.
	box(m, 0.5, 0.3, 0.5, C(0, 4.95, 0), STEEL, METAL)
	box(m, 1.2, 0.85, 1.05, C(0, 5.5, 0), body)
	eye(m, V(0.95, 0.28, 0.1), C(0, 5.55, -0.55), glow)
	box(m, 1.3, 0.2, 1.15, C(0, 5.98, 0), accent, METAL)
	-- Mochila.
	box(m, 1.7, 1.3, 0.6, C(0, 4, 1.05), accent, METAL)
	if not flyer then
		for _, s in { -1, 1 } do
			tube(m, 0.8, 0.35, C(s * 0.5, 5, 1.1) * A(rad(-90), 0, 0), DARK, METAL) -- chimeneas
		end
		return
	end
	-- Volador: toberas a la espalda, alas y cresta.
	local big = def.size == "XXL"
	local xs = big and { -0.85, -0.3, 0.3, 0.85 } or { -0.5, 0.5 }
	for _, x in xs do
		thruster(m, C(x, 3.4, 1.45), big and 0.45 or 0.55, glow)
	end
	for _, s in { -1, 1 } do
		box(m, 2.2, 0.15, 1, C(s * 1.9, 4.6, 1.2) * A(0, 0, rad(s * 20)), accent, METAL)
		box(m, 1.6, 0.12, 0.6, C(s * 2.4, 4.2, 1.35) * A(0, 0, rad(s * 32)), body)
		eye(m, V(0.4, 0.14, 0.14), C(s * 2.95, 5, 1.2) * A(0, 0, rad(s * 20)), glow)
	end
	box(m, 0.15, 0.8, 1, C(0, 6.4, 0.2) * A(rad(-15), 0, 0), accent, METAL) -- cresta
	if big then
		-- Coloso: hombreras grandes, corona y cañón en el pecho.
		for _, s in { -1, 1 } do
			box(m, 1.3, 0.35, 1.5, C(s * 1.75, 5.05, 0), accent, METAL)
			box(m, 0.3, 0.6, 0.3, C(s * 0.45, 6.25, 0), accent, METAL)
		end
		tube(m, 0.6, 0.5, C(0, 4.6, -0.95), DARK, METAL)
		eye(m, V(0.12, 0.35, 0.35), C(0, 4.6, -1.25) * A(0, rad(90), 0), glow)
	end
end

------------------------------------------------------------------ API
function BigRobotModels.build(id: string): Model
	local def = RobotSizes.byId[id]
	assert(def, "robot grande desconocido: " .. tostring(id))
	local m = Instance.new("Model")
	m.Name = def.id
	local root = box(m, 1, 0.2, 1, C(0, 0.1, 0), STEEL, SMOOTH, "Root")
	root.Transparency = 1
	root.CastShadow = false
	m.PrimaryPart = root
	if def.style == "rover" then
		rover(m, def)
	else
		walker(m, def, def.style == "flyer")
	end
	-- Todo mira hacia -Z; el pivote queda en el suelo, en el centro.
	m.WorldPivot = root.CFrame * C(0, -0.1, 0)
	local scale = def.sizeDef.scale
	if scale ~= 1 then
		m:ScaleTo(scale)
	end
	m:SetAttribute("RobotId", def.id)
	m:SetAttribute("Size", def.size)
	return m
end

-- Altura del modelo ya escalado (para carteles y la obra).
function BigRobotModels.height(id: string): number
	local def = RobotSizes.byId[id]
	local top = def.style == "rover" and 5 or (def.style == "flyer" and 6.8 or 6.1)
	return top * def.sizeDef.scale
end

function BigRobotModels.rig(model: Model)
	local root = model.PrimaryPart
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") and p ~= root then
			local weld = Instance.new("WeldConstraint")
			weld.Part0 = root
			weld.Part1 = p
			weld.Parent = p
			p.Anchored = false
			p.Massless = true
		end
	end
	root.Anchored = true
	return model
end

function BigRobotModels.effect(model: Model, name: string, on: boolean)
	for _, d in model:GetDescendants() do
		if d:IsA("ParticleEmitter") and d.Name == name then
			d.Enabled = on
		end
	end
end

return BigRobotModels
