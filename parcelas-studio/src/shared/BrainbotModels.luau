-- Modelos de cubos de los Brainbots (Config/Brainbots). Diseños propios: objeto + animal, ojos
-- grandes, colores vivos y tornillería (guía de estilo de DRILLVERSE.md §5). Sin assets.
--
-- Estructura (la usan BrainbotService y BrainbotController):
--   Model "Brainbot" (atributos BrainbotId, Height)
--     Core   Part invisible en el centro del cuerpo; PrimaryPart. El servidor la suelda al
--            HumanoidRootPart con una Weld llamada "BrainbotWeld".
--     Arm    pieza del brazo de golpear (el cliente la usa para el puñetazo)
--     resto  piezas soldadas a Core con WeldConstraint; sin colisión, sin masa, sin consultas.
-- Origen del diseño: el suelo en y = 0 y el frente hacia -Z. Cada robot tiene como mucho
-- MAX_PARTS piezas (rendimiento en móvil: con 20 jugadores pilotando, 20 x 24 piezas).
local BrainbotModels = {}

BrainbotModels.MAX_PARTS = 24

local RGB = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local STEEL = RGB(200, 200, 215)
local WOOD = RGB(170, 120, 70)
local NEON = Enum.Material.Neon
local METAL = Enum.Material.Metal

local function shade(color: Color3, amount: number): Color3
	return color:Lerp(BLACK, amount)
end

-- Un constructor por robot. b.box(nombre, tamaño, centro, color, material?) crea una pieza.
local DESIGNS = {}

local function eyes(b, def, y: number, z: number, gap: number, size: number)
	for _, side in { -1, 1 } do
		b.box("Eye", Vector3.new(size, size, 0.2), Vector3.new(side * gap, y, z), WHITE)
		b.box("Pupil", Vector3.new(size * 0.45, size * 0.45, 0.12), Vector3.new(side * gap, y, z - 0.16), def.eye)
	end
end

local function legs(b, color: Color3, gap: number, height: number, width: number)
	for _, side in { -1, 1 } do
		b.box("Leg", Vector3.new(width, height, width), Vector3.new(side * gap, height / 2, 0), color)
	end
end

DESIGNS.Pumpum = function(b, def) -- pistón alto con patas de palillo y mazo de madera
	legs(b, shade(def.body, 0.4), 0.6, 1.6, 0.35)
	b.box("Body", Vector3.new(2.4, 3.4, 2.4), Vector3.new(0, 3.3, 0), def.body, Enum.Material.Wood)
	b.box("Ring", Vector3.new(2.6, 0.3, 2.6), Vector3.new(0, 2.4, 0), STEEL, METAL)
	b.box("Ring", Vector3.new(2.6, 0.3, 2.6), Vector3.new(0, 4.4, 0), STEEL, METAL)
	b.box("Piston", Vector3.new(1, 0.9, 1), Vector3.new(0, 5.45, 0), def.accent, METAL)
	eyes(b, def, 3.7, -1.25, 0.55, 0.7)
	b.box("Mouth", Vector3.new(0.9, 0.2, 0.1), Vector3.new(0, 2.9, -1.25), shade(def.body, 0.6))
	b.box("Arm", Vector3.new(0.4, 2.2, 0.4), Vector3.new(1.5, 3.4, -0.6), WOOD)
	b.box("Mallet", Vector3.new(1.3, 0.9, 0.9), Vector3.new(1.5, 4.7, -0.6), shade(WOOD, 0.2), Enum.Material.Wood)
end

DESIGNS.Cangrejillo = function(b, def) -- cangrejo cuadrado, pinzas-martillo, ojos en antenas
	for _, side in { -1, 1 } do
		b.box("Leg", Vector3.new(0.3, 1.2, 0.3), Vector3.new(side * 1.5, 0.6, 0.6), shade(def.body, 0.3))
		b.box("Leg", Vector3.new(0.3, 1.2, 0.3), Vector3.new(side * 1.5, 0.6, -0.6), shade(def.body, 0.3))
		b.box("Stalk", Vector3.new(0.25, 1.1, 0.25), Vector3.new(side * 0.6, 3.35, -0.6), shade(def.body, 0.2))
		b.box("Eye", Vector3.new(0.7, 0.7, 0.7), Vector3.new(side * 0.6, 4.25, -0.6), WHITE)
		b.box("Pupil", Vector3.new(0.32, 0.32, 0.1), Vector3.new(side * 0.6, 4.25, -0.98), def.eye)
	end
	b.box("Body", Vector3.new(3.6, 1.6, 2.6), Vector3.new(0, 2, 0), def.body)
	b.box("Shell", Vector3.new(3.2, 0.3, 2.2), Vector3.new(0, 2.95, 0), shade(def.body, 0.15))
	b.box("Arm", Vector3.new(0.5, 0.5, 1.6), Vector3.new(2.2, 2.2, -0.9), shade(def.body, 0.2))
	b.box("Hammer", Vector3.new(1.1, 1, 1), Vector3.new(2.2, 2.2, -2.1), def.accent, METAL)
	b.box("Claw", Vector3.new(0.5, 0.5, 1.6), Vector3.new(-2.2, 2.2, -0.9), shade(def.body, 0.2))
	b.box("Hammer", Vector3.new(1.1, 1, 1), Vector3.new(-2.2, 2.2, -2.1), def.accent, METAL)
end

DESIGNS.Tostavuela = function(b, def) -- tostadora con alas de gaviota y patas de pájaro
	for _, side in { -1, 1 } do
		b.box("Leg", Vector3.new(0.2, 1.4, 0.2), Vector3.new(side * 0.6, 0.7, 0), RGB(255, 180, 60))
		b.box("Foot", Vector3.new(0.6, 0.15, 0.8), Vector3.new(side * 0.6, 0.08, -0.2), RGB(255, 180, 60))
		b.box("Wing", Vector3.new(2, 0.25, 1.2), Vector3.new(side * 2.4, 3.6, 0.3), WHITE)
		b.box("WingTip", Vector3.new(0.9, 0.25, 1), Vector3.new(side * 3.85, 3.85, 0.3), RGB(160, 165, 175))
	end
	b.box("Body", Vector3.new(2.8, 2.6, 2.2), Vector3.new(0, 2.7, 0), def.body, METAL)
	for _, x in { -0.5, 0.5 } do
		b.box("Slot", Vector3.new(0.4, 0.1, 1.6), Vector3.new(x, 4.05, 0), BLACK)
		b.box("Toast", Vector3.new(0.35, 0.8, 1.3), Vector3.new(x, 4.4, 0), def.accent)
	end
	eyes(b, def, 3, -1.15, 0.6, 0.7)
	b.box("Arm", Vector3.new(0.3, 0.3, 1), Vector3.new(1.55, 2.4, -0.3), STEEL, METAL)
	b.box("Knob", Vector3.new(0.4, 0.4, 0.3), Vector3.new(1.55, 2.4, -0.95), RGB(255, 90, 60))
end

DESIGNS.Capibarra = function(b, def) -- capibara tranquila, barra al hombro y naranja en la cabeza
	for _, x in { -0.9, 0.9 } do
		for _, z in { -0.8, 0.8 } do
			b.box("Leg", Vector3.new(0.6, 1, 0.6), Vector3.new(x, 0.5, z), shade(def.body, 0.25))
		end
	end
	b.box("Body", Vector3.new(2.8, 2, 3.2), Vector3.new(0, 2, 0.2), def.body)
	b.box("Head", Vector3.new(2.2, 1.8, 1.8), Vector3.new(0, 3.6, -0.9), def.body)
	b.box("Snout", Vector3.new(1.4, 0.8, 0.5), Vector3.new(0, 3.2, -2.05), shade(def.body, 0.2))
	b.box("Nose", Vector3.new(0.6, 0.25, 0.1), Vector3.new(0, 3.45, -2.35), shade(def.body, 0.6))
	eyes(b, def, 4, -1.85, 0.6, 0.45)
	b.box("Orange", Vector3.new(0.9, 0.9, 0.9), Vector3.new(0, 4.95, -0.9), def.accent)
	b.box("Leaf", Vector3.new(0.4, 0.15, 0.25), Vector3.new(0.2, 5.45, -0.9), RGB(90, 190, 80))
	b.box("Arm", Vector3.new(4.4, 0.35, 0.35), Vector3.new(0.6, 3.2, 0.4), STEEL, METAL)
end

DESIGNS.Brocodrilo = function(b, def) -- cocodrilo con hocico de broca y casco de minero
	for _, x in { -1, 1 } do
		for _, z in { -0.9, 0.9 } do
			b.box("Leg", Vector3.new(0.7, 0.9, 0.7), Vector3.new(x, 0.45, z), shade(def.body, 0.3))
		end
	end
	b.box("Body", Vector3.new(2.6, 1.6, 3.6), Vector3.new(0, 1.7, 0.3), def.body)
	b.box("Back", Vector3.new(1.6, 0.4, 3), Vector3.new(0, 2.7, 0.3), shade(def.body, 0.2))
	b.box("Tail", Vector3.new(1, 0.8, 1.8), Vector3.new(0, 1.5, 2.9), shade(def.body, 0.1))
	b.box("Head", Vector3.new(2, 1.5, 1.6), Vector3.new(0, 2.6, -2), def.body)
	b.box("Arm", Vector3.new(1, 1, 1.6), Vector3.new(0, 2.3, -3.6), STEEL, METAL) -- hocico-broca
	b.box("Tip", Vector3.new(0.5, 0.5, 0.7), Vector3.new(0, 2.3, -4.75), def.accent, NEON)
	b.box("Helmet", Vector3.new(1.8, 0.5, 1.4), Vector3.new(0, 3.6, -2), def.accent)
	b.box("Lamp", Vector3.new(0.4, 0.3, 0.1), Vector3.new(0, 3.6, -2.75), RGB(255, 250, 200), NEON)
	eyes(b, def, 3.1, -2.85, 0.55, 0.45)
end

DESIGNS.Saxofante = function(b, def) -- elefante con trompa de saxofón
	legs(b, shade(def.body, 0.25), 0.9, 1.6, 0.9)
	b.box("Body", Vector3.new(3.2, 2.6, 3), Vector3.new(0, 2.9, 0.3), def.body)
	b.box("Head", Vector3.new(2.4, 2, 1.8), Vector3.new(0, 4.7, -0.9), def.body)
	for _, side in { -1, 1 } do
		b.box("Ear", Vector3.new(0.2, 1.8, 1.4), Vector3.new(side * 1.3, 4.7, -0.6), shade(def.body, 0.15))
	end
	eyes(b, def, 5.1, -1.85, 0.6, 0.5)
	b.box("Arm", Vector3.new(0.5, 1.6, 0.5), Vector3.new(0, 3.6, -2), def.accent, METAL) -- trompa
	b.box("Bell", Vector3.new(1.1, 0.6, 1.1), Vector3.new(0, 2.6, -2.2), def.accent, METAL)
	b.box("Key", Vector3.new(0.2, 0.2, 0.1), Vector3.new(0.3, 3.8, -2.3), STEEL, METAL)
	b.box("Turbine", Vector3.new(1.2, 1.2, 0.6), Vector3.new(0, 3.2, 2.1), STEEL, METAL)
end

DESIGNS.Pinguidrino = function(b, def) -- pingüino con taladro en el pico
	for _, side in { -1, 1 } do
		b.box("Foot", Vector3.new(0.7, 0.3, 1), Vector3.new(side * 0.6, 0.15, -0.2), RGB(255, 170, 50))
		b.box("Flipper", Vector3.new(0.3, 1.8, 0.9), Vector3.new(side * 1.55, 2.6, 0), shade(def.body, 0.2))
	end
	b.box("Body", Vector3.new(2.8, 3.6, 2.4), Vector3.new(0, 2.1, 0), def.body)
	b.box("Belly", Vector3.new(2, 2.6, 0.1), Vector3.new(0, 1.9, -1.25), WHITE)
	b.box("Head", Vector3.new(2.2, 1.6, 2), Vector3.new(0, 4.7, -0.1), def.body)
	eyes(b, def, 4.9, -1.15, 0.5, 0.45)
	b.box("Arm", Vector3.new(0.6, 0.6, 1.2), Vector3.new(0, 4.4, -1.7), RGB(255, 190, 60)) -- pico
	b.box("Drill", Vector3.new(0.35, 0.35, 0.9), Vector3.new(0, 4.4, -2.75), def.accent, NEON)
	b.box("Scarf", Vector3.new(2.3, 0.3, 2.1), Vector3.new(0, 3.95, -0.1), def.accent)
end

DESIGNS.Bobinon = function(b, def) -- gallo-bobina con casco de astronauta
	legs(b, RGB(255, 180, 60), 0.5, 1.6, 0.3)
	b.box("Body", Vector3.new(2.6, 2.6, 2.6), Vector3.new(0, 2.9, 0.2), def.body)
	b.box("Tail", Vector3.new(0.4, 1.8, 1.2), Vector3.new(0, 3.9, 1.9), def.accent, NEON)
	b.box("Head", Vector3.new(1.6, 1.6, 1.6), Vector3.new(0, 4.95, -0.4), def.body)
	b.box("Helmet", Vector3.new(2, 0.2, 2), Vector3.new(0, 5.85, -0.4), RGB(200, 230, 255), Enum.Material.Glass)
	for i = -1, 1 do
		b.box("Comb", Vector3.new(0.3, 0.5 - math.abs(i) * 0.15, 0.3), Vector3.new(0, 6.15, -0.4 + i * 0.35), RGB(255, 110, 100))
	end
	b.box("Beak", Vector3.new(0.5, 0.35, 0.5), Vector3.new(0, 4.8, -1.45), RGB(255, 200, 60))
	eyes(b, def, 5.2, -1.25, 0.45, 0.4)
	for i = 0, 2 do
		b.box(i == 1 and "Arm" or "Coil", Vector3.new(2.8, 0.25, 2.8), Vector3.new(0, 2.2 + i * 0.6, 0.2), def.accent, NEON)
	end
end

DESIGNS.Pizzapulpo = function(b, def) -- pulpo con brazos-cortapizzas y una pizza de capa
	for i = 0, 7 do
		local angle = i / 8 * math.pi * 2
		b.box(i == 0 and "Arm" or "Tentacle", Vector3.new(0.5, 1.6, 0.5), Vector3.new(math.sin(angle) * 1.5, 0.8, -math.cos(angle) * 1.5), shade(def.body, 0.2))
	end
	for _, side in { -1, 1 } do
		b.box("Cutter", Vector3.new(0.1, 0.9, 0.9), Vector3.new(side * 2.1, 1.2, -0.6), STEEL, METAL)
	end
	b.box("Body", Vector3.new(3, 2.8, 3), Vector3.new(0, 3, 0), def.body)
	b.box("Dome", Vector3.new(2.4, 1, 2.4), Vector3.new(0, 4.9, 0.1), def.body)
	eyes(b, def, 3.4, -1.55, 0.7, 0.8)
	b.box("Pizza", Vector3.new(3, 0.2, 3), Vector3.new(0, 3.4, 1.7), def.accent)
	b.box("Pepperoni", Vector3.new(0.5, 0.1, 0.5), Vector3.new(0.6, 3.55, 1.6), RGB(220, 90, 70))
	b.box("Pepperoni", Vector3.new(0.5, 0.1, 0.5), Vector3.new(-0.7, 3.55, 2.2), RGB(220, 90, 70))
end

-- Construye el Brainbot `def` (Config/Brainbots). shiny = variante dorada (solo aspecto).
function BrainbotModels.build(def, shiny: boolean?)
	local design = DESIGNS[def.id]
	assert(design, "Brainbot sin diseño: " .. tostring(def.id))
	local model = Instance.new("Model")
	model.Name = "Brainbot"
	local parts = {}
	local top = 0
	local b = {}
	function b.box(name: string, size: Vector3, center: Vector3, color: Color3, material: Enum.Material?)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = CFrame.new(center)
		part.Color = shiny and color:Lerp(RGB(255, 210, 70), 0.45) or color
		part.Material = material or Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Anchored = false
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CastShadow = false
		part.Parent = model
		table.insert(parts, part)
		top = math.max(top, center.Y + size.Y / 2)
		return part
	end
	design(b, def)
	local core = Instance.new("Part")
	core.Name = "Core"
	core.Size = Vector3.new(1, 1, 1)
	core.CFrame = CFrame.new(0, top / 2, 0)
	core.Transparency = 1
	core.Anchored = false
	core.CanCollide = false
	core.CanQuery = false
	core.CanTouch = false
	core.Massless = true
	core.Parent = model
	model.PrimaryPart = core
	for _, part in parts do
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = core
		weld.Part1 = part
		weld.Parent = part
	end
	model:SetAttribute("BrainbotId", def.id)
	model:SetAttribute("Height", top)
	model:SetAttribute("CoreY", top / 2)
	model:SetAttribute("Parts", #parts)
	return model
end

BrainbotModels.DESIGNS = DESIGNS
return BrainbotModels
