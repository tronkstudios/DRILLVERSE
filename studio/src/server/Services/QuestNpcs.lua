-- Personajes que dan misiones (ver Config/Quests).
--   QuestNpcs.build(padre, cf, npcId) -> modelo. cf: pies en el suelo, mirando a quien llega (-Z).
--     Lo llama MapBuilder al construir el mapa (plaza y una por zona, junto al tablón).
--   QuestNpcs.start() conecta los ProximityPrompt de todos los personajes del mapa
--     (etiqueta "QuestNpc", atributo NpcId). Llamar después de MapService.start y
--     de GameService.start.
-- Encima de cada uno hay un cartel con su nombre y una marca que pinta el cliente
-- según tu misión: "!" nueva, "?" lista para cobrar, "..." en curso.
--
-- Cada personaje se hace con muchos bloques (unos 150-250): botas con suela y cordones,
-- pantalón con rodilleras y bolsillos, ropa por capas (peto, chaleco, delantal, abrigo,
-- chaqueta), cinturón con hebilla y bolsas, manos con dedos, cara con ojos, cejas, nariz,
-- orejas y pelo, su sombrero, su herramienta en la mano y a veces algo a sus pies.
local CollectionService = game:GetService("CollectionService")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Models = require(Shared.Models)
local Quests = require(Shared.Config.Quests)
local Tidy = require(Shared.Tidy)
local MissionService = require(script.Parent.MissionService)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, RGB, RAD = CFrame.new, CFrame.Angles, Color3.fromRGB, math.rad

local SKIN = { RGB(255, 214, 170), RGB(226, 170, 120), RGB(160, 110, 74), RGB(255, 226, 196) }
local WHITE, INK = RGB(250, 250, 255), RGB(28, 28, 36)
local GOLD, STEEL, IRON = RGB(255, 200, 50), RGB(170, 176, 188), RGB(90, 94, 106)
local WOOD, LEATHER = RGB(150, 100, 58), RGB(120, 74, 44)
local NEON = { Material = Enum.Material.Neon, CastShadow = false }
local METAL = { Material = Enum.Material.Metal }
local FABRIC = { Material = Enum.Material.Fabric }
local WOODM = { Material = Enum.Material.Wood }
local SOLID = { CanCollide = true }

local function lamp(m, cf, color, range)
	local holder = box(m, 0.2, 0.2, 0.2, cf, WHITE, { Transparency = 1, CastShadow = false })
	local l = Instance.new("PointLight")
	l.Color = color
	l.Range = range or 10
	l.Brightness = 1.4
	l.Parent = holder
end

------------------------------------------------------------------ SOMBREROS
-- hat(m, h, color, look): h es el centro de la cabeza (cabeza 2,2 x 2,1 x 2,1).
local HATS = {}
function HATS.helmet(m, h, color)
	box(m, 2.7, 0.35, 2.8, h * C(0, 1.1, -0.05), color, METAL) -- ala
	box(m, 2.3, 0.6, 2.3, h * C(0, 1.5, 0), color, METAL)
	box(m, 1.9, 0.35, 1.9, h * C(0, 1.95, 0), light(color, 0.15), METAL)
	box(m, 0.35, 0.3, 2.35, h * C(0, 2.1, 0), dark(color, 0.2), METAL) -- cresta
	box(m, 0.9, 0.7, 0.3, h * C(0, 1.5, -1.25), IRON, METAL) -- foco
	box(m, 0.6, 0.45, 0.1, h * C(0, 1.5, -1.42), RGB(255, 248, 190), NEON)
	for _, s in { -1, 1 } do
		box(m, 0.15, 0.15, 0.1, h * C(s * 0.55, 1.5, -1.42), IRON) -- tornillos
		box(m, 0.15, 1.1, 0.15, h * C(s * 1.12, 0.45, -0.2), LEATHER) -- barboquejo
	end
end
function HATS.straw(m, h, color)
	local straw = RGB(236, 204, 120)
	box(m, 3.8, 0.2, 3.8, h * C(0, 1.1, 0), straw, FABRIC)
	box(m, 3.4, 0.15, 3.4, h * C(0, 1.24, 0), dark(straw, 0.08), FABRIC)
	box(m, 2.2, 0.9, 2.2, h * C(0, 1.7, 0), straw, FABRIC)
	box(m, 2.3, 0.3, 2.3, h * C(0, 1.4, 0), color, FABRIC) -- cinta
	box(m, 0.5, 0.45, 0.12, h * C(0.8, 1.4, -1.16), RGB(240, 80, 80)) -- flor
	box(m, 0.2, 0.2, 0.08, h * C(0.8, 1.4, -1.23), GOLD)
	for i = -1, 1 do -- pajas sueltas
		box(m, 0.1, 0.1, 0.6, h * C(i * 1.1, 1.08, -2.05) * A(0, RAD(i * 15), 0), dark(straw, 0.1))
	end
end
function HATS.mushroom(m, h, color)
	box(m, 3.9, 0.8, 3.9, h * C(0, 1.35, 0), color)
	box(m, 3.1, 0.7, 3.1, h * C(0, 1.95, 0), color)
	box(m, 1.9, 0.5, 1.9, h * C(0, 2.45, 0), color)
	box(m, 3.5, 0.2, 3.5, h * C(0, 0.92, 0), RGB(250, 236, 214)) -- láminas
	-- motas blancas: delante, a los lados y arriba
	box(m, 0.6, 0.5, 0.1, h * C(-1.2, 1.4, -1.96), WHITE)
	box(m, 0.6, 0.5, 0.1, h * C(0.9, 1.45, -1.96), WHITE)
	box(m, 0.6, 0.4, 0.1, h * C(0, 2.0, -1.56), WHITE)
	box(m, 0.1, 0.5, 0.6, h * C(1.96, 1.4, 0.4), WHITE)
	box(m, 0.1, 0.5, 0.6, h * C(-1.96, 1.4, -0.3), WHITE)
	box(m, 0.6, 0.1, 0.6, h * C(-0.4, 2.71, 0.3), WHITE)
end
function HATS.captain(m, h)
	local navy = RGB(30, 40, 70)
	box(m, 2.5, 0.45, 2.5, h * C(0, 1.15, 0), navy, FABRIC)
	box(m, 2.9, 0.7, 2.7, h * C(0, 1.7, 0.1), WHITE, FABRIC)
	box(m, 2.6, 0.15, 2.4, h * C(0, 2.1, 0.1), light(WHITE, 0.5))
	box(m, 2.0, 0.2, 0.9, h * C(0, 1.05, -1.5), INK) -- visera
	box(m, 2.6, 0.12, 0.1, h * C(0, 1.4, -1.28), GOLD) -- cordón
	box(m, 0.8, 0.6, 0.1, h * C(0, 1.75, -1.26), GOLD)
	box(m, 0.4, 0.3, 0.1, h * C(0, 1.75, -1.32), navy) -- ancla
	box(m, 0.12, 0.5, 0.1, h * C(0, 1.78, -1.34), GOLD)
end
function HATS.goggles(m, h, color, look)
	-- subidas a la frente, por encima de las cejas
	box(m, 2.35, 0.35, 2.35, h * C(0, 1.0, 0), dark(color, 0.45), FABRIC) -- tira
	for _, s in { -1, 1 } do
		box(m, 0.85, 0.7, 0.25, h * C(s * 0.52, 1.05, -1.2), IRON, METAL)
		box(m, 0.6, 0.45, 0.1, h * C(s * 0.52, 1.05, -1.33), color, NEON)
		box(m, 0.18, 0.18, 0.06, h * C(s * 0.62, 1.15, -1.38), WHITE, NEON)
	end
	box(m, 0.3, 0.2, 0.2, h * C(0, 1.05, -1.22), IRON)
	if not look.hair then
		box(m, 2.2, 0.5, 2.2, h * C(0, 1.25, 0), RGB(90, 60, 40))
	end
end
function HATS.beanie(m, h, color)
	box(m, 2.35, 0.9, 2.35, h * C(0, 1.4, 0), color, FABRIC)
	box(m, 1.9, 0.4, 1.9, h * C(0, 2.0, 0), color, FABRIC)
	box(m, 2.45, 0.4, 2.45, h * C(0, 0.95, 0), WHITE, FABRIC) -- vuelta
	for i = -2, 2 do -- rayas
		box(m, 0.18, 0.86, 0.1, h * C(i * 0.45, 1.4, -1.18), light(color, 0.35), FABRIC)
	end
	box(m, 0.8, 0.8, 0.8, h * C(0, 2.55, 0), WHITE, FABRIC) -- pompón
	box(m, 0.5, 0.5, 0.5, h * C(0.25, 2.8, 0.2), light(WHITE, 0.5), FABRIC)
end
function HATS.explorer(m, h, color)
	local khaki = RGB(214, 186, 130)
	box(m, 3.4, 0.2, 3.4, h * C(0, 1.1, 0), khaki, FABRIC)
	box(m, 2.3, 0.9, 2.3, h * C(0, 1.65, 0), light(khaki, 0.1), FABRIC)
	box(m, 1.8, 0.3, 2.3, h * C(0, 2.2, 0), khaki, FABRIC)
	box(m, 0.3, 0.25, 2.3, h * C(0, 2.2, 0), dark(khaki, 0.2), FABRIC) -- hendidura
	box(m, 2.4, 0.3, 2.4, h * C(0, 1.3, 0), color, FABRIC)
	box(m, 0.15, 0.7, 0.5, h * C(1.22, 1.6, 0.3) * A(0, 0, RAD(-15)), RGB(240, 120, 60)) -- pluma
	box(m, 3.2, 0.15, 0.6, h * C(0, 1.03, 1.9) * A(RAD(20), 0, 0), dark(khaki, 0.1)) -- cubrenuca
end
function HATS.pilot(m, h)
	local brown = RGB(130, 80, 50)
	box(m, 2.4, 1.0, 2.4, h * C(0, 1.05, 0.05), brown, FABRIC)
	box(m, 2.0, 0.3, 2.0, h * C(0, 1.65, 0.05), dark(brown, 0.15), FABRIC)
	box(m, 0.2, 0.3, 2.4, h * C(0, 1.65, 0.05), light(brown, 0.2)) -- costura
	for _, s in { -1, 1 } do
		box(m, 0.4, 1.4, 1.1, h * C(s * 1.22, 0.2, 0.15), brown, FABRIC) -- orejeras
		box(m, 0.42, 1.2, 0.2, h * C(s * 1.24, 0.2, 0.75), WHITE, FABRIC) -- borrego
		box(m, 0.8, 0.65, 0.22, h * C(s * 0.5, 1.25, -1.25), IRON, METAL)
		box(m, 0.55, 0.42, 0.1, h * C(s * 0.5, 1.25, -1.37), RGB(140, 220, 255), NEON)
	end
	box(m, 2.4, 0.2, 0.2, h * C(0, 1.25, -1.2), dark(brown, 0.3))
end
function HATS.antenna(m, h, color)
	box(m, 0.9, 0.3, 0.9, h * C(0, 1.15, 0), IRON, METAL)
	box(m, 0.25, 1.4, 0.25, h * C(0, 1.95, 0), STEEL, METAL)
	box(m, 0.6, 0.15, 0.6, h * C(0, 2.2, 0), IRON, METAL)
	box(m, 0.7, 0.7, 0.7, h * C(0, 2.85, 0), color, NEON)
	for _, s in { -1, 1 } do -- antenitas
		box(m, 0.15, 0.8, 0.15, h * C(s * 0.8, 1.4, 0.4) * A(0, 0, RAD(-s * 25)), STEEL, METAL)
		box(m, 0.3, 0.3, 0.3, h * C(s * 1.0, 1.8, 0.4), color, NEON)
	end
end
function HATS.spark(m, h, color)
	box(m, 2.3, 0.5, 2.3, h * C(0, 1.2, 0), dark(color, 0.3))
	local tufts = { { -0.8, 0.2, 1.7, 20 }, { 0, 0.1, 2.0, 0 }, { 0.8, 0.2, 1.7, -20 }, { -0.4, 0.7, 1.6, 10 }, { 0.4, 0.7, 1.6, -10 } }
	for _, t in tufts do
		box(m, 0.55, 1.2, 0.55, h * C(t[1], t[3], t[2] - 0.2) * A(0, 0, RAD(t[4])), color, NEON)
		box(m, 0.3, 0.5, 0.3, h * C(t[1] * 1.15, t[3] + 0.7, t[2] - 0.2) * A(0, 0, RAD(t[4] * 2)), WHITE, NEON)
	end
end
function HATS.crown(m, h)
	box(m, 2.4, 0.5, 2.4, h * C(0, 1.05, 0), GOLD, METAL)
	for _, x in { -0.9, 0, 0.9 } do
		box(m, 0.5, 0.6, 0.5, h * C(x, 1.55, -0.95), GOLD, METAL)
	end
end

------------------------------------------------------------------ HERRAMIENTAS
-- prop(m, g, look): g es el punto de agarre de la mano derecha, derecho y mirando a -Z.
local PROPS = {}
function PROPS.shovel(m, g)
	box(m, 0.25, 4.0, 0.25, g * C(0, 0.2, 0), WOOD, WOODM)
	box(m, 0.9, 0.22, 0.3, g * C(0, 2.25, 0), WOOD, WOODM) -- empuñadura en T
	box(m, 0.35, 0.5, 0.35, g * C(0, -1.85, 0), IRON, METAL)
	box(m, 1.1, 1.3, 0.12, g * C(0, -2.6, 0), STEEL, METAL)
	box(m, 0.8, 0.25, 0.12, g * C(0, -3.35, 0), light(STEEL, 0.3), METAL)
end
function PROPS.pickaxe(m, g)
	box(m, 0.28, 4.2, 0.28, g * C(0, 0.7, 0), WOOD, WOODM)
	box(m, 0.35, 0.5, 0.35, g * C(0, -1.2, 0), LEATHER) -- puño
	box(m, 0.5, 0.5, 0.5, g * C(0, 2.7, 0), IRON, METAL)
	for _, s in { -1, 1 } do
		box(m, 1.2, 0.4, 0.38, g * C(s * 0.8, 2.65, 0) * A(0, 0, RAD(s * -10)), STEEL, METAL)
		box(m, 0.6, 0.28, 0.28, g * C(s * 1.6, 2.45, 0) * A(0, 0, RAD(s * -25)), light(STEEL, 0.3), METAL)
	end
end
function PROPS.icepick(m, g)
	box(m, 0.22, 3.0, 0.22, g * C(0, 0.4, 0), RGB(70, 130, 200), METAL)
	for i = 0, 3 do
		box(m, 0.28, 0.12, 0.28, g * C(0, -0.6 + i * 0.25, 0), INK) -- cinta del mango
	end
	box(m, 0.4, 0.4, 0.4, g * C(0, 2.0, 0), IRON, METAL)
	box(m, 1.4, 0.25, 0.25, g * C(0.6, 2.0, 0) * A(0, 0, RAD(-12)), STEEL, METAL)
	box(m, 0.6, 0.35, 0.3, g * C(-0.45, 2.05, 0), STEEL, METAL)
	box(m, 0.4, 0.4, 0.4, g * C(0, -1.3, 0), RGB(150, 220, 255), NEON)
end
function PROPS.hammer(m, g)
	box(m, 0.3, 3.6, 0.3, g * C(0, 0.7, 0), WOOD, WOODM)
	box(m, 0.38, 0.6, 0.38, g * C(0, -0.4, 0), LEATHER)
	box(m, 1.8, 1.0, 1.0, g * C(0, 2.8, 0), IRON, METAL)
	for _, s in { -1, 1 } do
		box(m, 0.2, 1.1, 1.1, g * C(s * 0.95, 2.8, 0), STEEL, METAL)
	end
	box(m, 0.6, 0.15, 1.02, g * C(0, 2.8, 0), RGB(255, 120, 40), NEON) -- metal al rojo
end
function PROPS.wrench(m, g)
	box(m, 0.3, 2.6, 0.2, g * C(0, 0.5, 0), STEEL, METAL)
	box(m, 0.4, 0.8, 0.26, g * C(0, -0.6, 0), RGB(220, 60, 50)) -- mango rojo
	box(m, 0.9, 0.5, 0.22, g * C(0, 1.95, 0), STEEL, METAL)
	for _, s in { -1, 1 } do
		box(m, 0.25, 0.6, 0.22, g * C(s * 0.35, 2.45, 0), STEEL, METAL) -- boca
	end
	box(m, 0.15, 0.15, 0.24, g * C(0, 1.95, 0), IRON)
end
function PROPS.lantern(m, g, look)
	local c = look.glow or RGB(255, 200, 90)
	box(m, 0.15, 0.6, 0.15, g * C(0, -0.4, 0), IRON, METAL) -- asa
	box(m, 0.9, 0.2, 0.9, g * C(0, -0.8, 0), IRON, METAL)
	box(m, 0.6, 0.2, 0.6, g * C(0, -0.6, 0), IRON, METAL)
	box(m, 0.75, 0.9, 0.75, g * C(0, -1.4, 0), c, NEON)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			box(m, 0.12, 1.0, 0.12, g * C(x * 0.4, -1.4, z * 0.4), IRON, METAL) -- barrotes
		end
	end
	box(m, 0.95, 0.22, 0.95, g * C(0, -1.95, 0), IRON, METAL)
	lamp(m, g * C(0, -1.4, 0), c, 12)
end
function PROPS.basket(m, g, look)
	box(m, 0.15, 0.8, 0.15, g * C(0, -0.3, 0), WOOD, WOODM) -- asa
	box(m, 1.6, 0.15, 0.15, g * C(0, 0.05, 0), WOOD, WOODM)
	for _, s in { -1, 1 } do
		box(m, 0.15, 0.8, 0.15, g * C(s * 0.75, -0.35, 0), WOOD, WOODM)
	end
	box(m, 1.7, 0.9, 1.2, g * C(0, -1.2, 0), RGB(196, 150, 90), FABRIC)
	for i = 0, 2 do -- mimbre
		box(m, 1.74, 0.1, 1.24, g * C(0, -1.5 + i * 0.3, 0), RGB(160, 116, 66))
	end
	local caps = { RGB(230, 80, 100), RGB(255, 180, 60), RGB(160, 110, 230) }
	for i, x in { -0.45, 0.1, 0.5 } do
		box(m, 0.2, 0.4, 0.2, g * C(x, -0.6, (i - 2) * 0.25), RGB(250, 236, 214))
		box(m, 0.55, 0.25, 0.55, g * C(x, -0.35, (i - 2) * 0.25), caps[i])
	end
end
function PROPS.spyglass(m, g)
	local brass = RGB(214, 168, 70)
	box(m, 0.42, 0.42, 1.2, g * C(0, 0.1, -0.3), LEATHER)
	box(m, 0.36, 0.36, 1.0, g * C(0, 0.1, -1.3), brass, METAL)
	box(m, 0.3, 0.3, 0.9, g * C(0, 0.1, -2.1), brass, METAL)
	box(m, 0.5, 0.5, 0.2, g * C(0, 0.1, -2.6), brass, METAL)
	box(m, 0.3, 0.3, 0.06, g * C(0, 0.1, -2.72), RGB(160, 220, 255), NEON)
	box(m, 0.48, 0.48, 0.12, g * C(0, 0.1, 0.35), brass, METAL)
end
function PROPS.crystal(m, g, look)
	local c = look.glow or RGB(190, 110, 255)
	box(m, 0.7, 1.6, 0.7, g * C(0, 1.1, 0) * A(0, RAD(45), 0), c, NEON)
	box(m, 0.45, 0.6, 0.45, g * C(0, 2.1, 0) * A(0, RAD(45), 0), light(c, 0.4), NEON)
	box(m, 0.4, 1.0, 0.4, g * C(0.45, 0.8, 0.1) * A(0, 0, RAD(-25)), c, NEON)
	box(m, 0.35, 0.8, 0.35, g * C(-0.4, 0.75, -0.1) * A(0, 0, RAD(30)), dark(c, 0.15), NEON)
	box(m, 0.9, 0.35, 0.9, g * C(0, 0.25, 0), RGB(120, 110, 130)) -- roca base
	lamp(m, g * C(0, 1.2, 0), c, 10)
end
function PROPS.map(m, g)
	local paper = RGB(246, 230, 190)
	box(m, 0.35, 0.35, 1.8, g * C(0.1, 0.1, -0.3), paper) -- rollo
	box(m, 0.45, 0.45, 0.15, g * C(0.1, 0.1, -1.2), RGB(170, 60, 50))
	box(m, 0.45, 0.45, 0.15, g * C(0.1, 0.1, 0.6), RGB(170, 60, 50))
	box(m, 0.38, 0.1, 1.0, g * C(0.1, 0.3, -0.3), dark(paper, 0.2))
end
function PROPS.pinwheel(m, g, look)
	box(m, 0.18, 4.2, 0.18, g * C(0, 1.2, 0), WOOD, WOODM)
	local hub = g * C(0, 3.4, -0.2)
	box(m, 0.3, 0.3, 0.3, hub, GOLD)
	local colors = { look.shirt, WHITE, RGB(120, 200, 255), RGB(255, 220, 80) }
	for i = 0, 3 do
		box(m, 0.5, 1.3, 0.08, hub * A(0, 0, RAD(i * 90 + 15)) * C(0.15, 0.65, 0), colors[i + 1])
	end
	box(m, 0.8, 0.5, 0.08, g * C(0, 2.0, 0) * A(0, 0, RAD(10)), RGB(255, 120, 120)) -- cinta
end
function PROPS.coil(m, g, look)
	local c = look.glow or RGB(120, 220, 255)
	box(m, 0.3, 3.0, 0.3, g * C(0, 0.6, 0), IRON, METAL)
	box(m, 0.45, 0.5, 0.45, g * C(0, -0.4, 0), INK)
	for i = 0, 4 do
		box(m, 0.65, 0.12, 0.65, g * C(0, 1.0 + i * 0.3, 0) * A(0, RAD(i * 20), 0), RGB(214, 140, 60), METAL)
	end
	box(m, 0.75, 0.75, 0.75, g * C(0, 2.7, 0), c, NEON)
	for i = 0, 2 do -- chispas
		box(m, 0.1, 0.6, 0.1, g * C(0, 2.7, 0) * A(0, RAD(i * 60), RAD(50)) * C(0, 0.6, 0), WHITE, NEON)
	end
	lamp(m, g * C(0, 2.7, 0), c, 10)
end
function PROPS.orb(m, g, look)
	local c = look.glow or RGB(90, 230, 255)
	box(m, 0.9, 0.9, 0.9, g * C(0, 0.6, 0) * A(RAD(45), RAD(45), 0), c, NEON)
	box(m, 0.5, 0.5, 0.5, g * C(0, 0.6, 0), WHITE, NEON)
	for i = 0, 3 do
		box(m, 0.12, 0.7, 0.12, g * C(0, 0.6, 0) * A(0, RAD(i * 45), RAD(70)) * C(0, 0.75, 0), c, NEON)
	end
	lamp(m, g * C(0, 0.6, 0), c, 8)
end
function PROPS.clipboard(m, g)
	box(m, 1.1, 1.4, 0.12, g * C(0, 0.4, -0.15), WOOD, WOODM)
	box(m, 0.95, 1.15, 0.05, g * C(0, 0.3, -0.23), WHITE)
	box(m, 0.5, 0.2, 0.15, g * C(0, 1.1, -0.2), STEEL, METAL)
	for i = 0, 3 do
		box(m, 0.7, 0.07, 0.03, g * C(-0.05, 0.65 - i * 0.22, -0.26), INK)
	end
end

------------------------------------------------------------------ COSAS A SUS PIES
local SIDE = {}
function SIDE.toolbox(m, cf)
	local red = RGB(210, 60, 50)
	box(m, 1.8, 0.9, 1.0, cf * C(0, 0.45, 0), red, METAL)
	box(m, 1.9, 0.15, 1.05, cf * C(0, 0.95, 0), dark(red, 0.2), METAL)
	box(m, 0.9, 0.15, 0.2, cf * C(0, 1.25, 0), INK)
	for _, s in { -1, 1 } do
		box(m, 0.15, 0.3, 0.2, cf * C(s * 0.4, 1.1, 0), INK)
		box(m, 0.25, 0.25, 0.06, cf * C(s * 0.6, 0.7, -0.53), STEEL, METAL) -- cierres
	end
	box(m, 0.2, 0.9, 0.2, cf * C(0.5, 1.4, 0.2) * A(0, 0, RAD(20)), STEEL, METAL) -- destornillador
	box(m, 0.25, 0.4, 0.25, cf * C(0.65, 1.95, 0.2) * A(0, 0, RAD(20)), GOLD)
end
function SIDE.anvil(m, cf)
	box(m, 1.4, 0.4, 1.0, cf * C(0, 0.2, 0), IRON, METAL)
	box(m, 0.8, 0.6, 0.6, cf * C(0, 0.7, 0), IRON, METAL)
	box(m, 2.0, 0.5, 0.9, cf * C(0.1, 1.25, 0), dark(IRON, 0.1), METAL)
	box(m, 0.7, 0.35, 0.5, cf * C(1.35, 1.32, 0), dark(IRON, 0.1), METAL) -- cuerno
	box(m, 0.8, 0.1, 0.4, cf * C(0, 1.55, 0), RGB(255, 120, 40), NEON) -- pieza al rojo
end
function SIDE.crate(m, cf)
	box(m, 1.6, 1.4, 1.4, cf * C(0, 0.7, 0), WOOD, WOODM)
	for _, y in { 0.15, 1.25 } do
		box(m, 1.66, 0.2, 1.46, cf * C(0, y, 0), dark(WOOD, 0.25), WOODM)
	end
	box(m, 0.2, 1.4, 1.46, cf * C(0, 0.7, 0), dark(WOOD, 0.25), WOODM)
	box(m, 0.5, 0.4, 0.5, cf * C(-0.3, 1.6, 0), RGB(255, 190, 60), NEON) -- mena
	box(m, 0.4, 0.3, 0.4, cf * C(0.35, 1.55, 0.2), RGB(120, 220, 255), NEON)
end
function SIDE.cactus(m, cf)
	local g = RGB(90, 160, 80)
	box(m, 0.7, 2.0, 0.7, cf * C(0, 1.0, 0), g)
	box(m, 0.5, 0.4, 0.5, cf * C(0.5, 1.1, 0), g)
	box(m, 0.45, 0.8, 0.45, cf * C(0.75, 1.5, 0), g)
	box(m, 0.35, 0.35, 0.35, cf * C(0, 2.1, 0), RGB(255, 120, 160))
	box(m, 1.0, 0.5, 1.0, cf * C(0, 0.25, 0), RGB(190, 100, 60)) -- maceta
end

------------------------------------------------------------------ ASPECTO DE CADA UNO
-- outfit: overalls (peto), vest (chaleco), apron (delantal), coat (abrigo), jacket (plumas)
-- pose de los brazos: rest (normal), wave (saluda con la izquierda), hip (mano en la cadera)
local LOOK = {
	Bujia = { hat = "helmet", skin = 1, hair = RGB(120, 70, 40), shirt = RGB(255, 140, 40), pants = RGB(60, 70, 110),
		outfit = "overalls", pose = "wave", prop = "wrench", side = "toolbox", glasses = true },
	Azadon = { hat = "straw", skin = 4, hair = RGB(230, 230, 230), shirt = RGB(200, 70, 60), pants = RGB(80, 110, 170),
		outfit = "overalls", pose = "rest", prop = "shovel", beard = "full", plaid = true },
	Trufa = { hat = "mushroom", skin = 2, hair = RGB(70, 40, 30), shirt = RGB(250, 236, 214), pants = RGB(110, 70, 60),
		outfit = "apron", apron = RGB(230, 80, 100), pose = "hip", prop = "basket", braids = true },
	Percebe = { hat = "captain", skin = 1, hair = RGB(220, 220, 225), shirt = WHITE, pants = RGB(30, 40, 70),
		outfit = "coat", coat = RGB(30, 40, 70), pose = "hip", prop = "spyglass", beard = "full", stripes = RGB(60, 90, 170) },
	Barreno = { hat = "helmet", skin = 3, hair = INK, shirt = RGB(240, 120, 40), pants = RGB(80, 80, 90),
		outfit = "vest", vest = RGB(255, 200, 40), hiviz = true, pose = "rest", prop = "pickaxe", side = "crate", mustache = true },
	Lumi = { hat = "goggles", skin = 4, hair = RGB(190, 110, 255), shirt = RGB(70, 50, 110), pants = RGB(70, 50, 110),
		outfit = "coat", coat = WHITE, pose = "wave", prop = "crystal", glow = RGB(200, 120, 255), long = true },
	Candil = { hat = "helmet", skin = 2, hair = RGB(150, 150, 150), shirt = RGB(150, 110, 70), pants = RGB(70, 60, 50),
		outfit = "vest", vest = RGB(110, 80, 50), pose = "rest", prop = "lantern", beard = "full", backpack = true },
	Nilo = { hat = "beanie", skin = 4, hair = RGB(240, 200, 120), shirt = RGB(80, 170, 250), pants = RGB(240, 245, 255),
		outfit = "jacket", pose = "hip", prop = "icepick", scarf = RGB(240, 80, 80), gloves = RGB(240, 80, 80) },
	Fragua = { hat = "goggles", skin = 3, hair = RGB(200, 70, 30), shirt = RGB(120, 60, 40), pants = RGB(50, 40, 40),
		outfit = "apron", apron = LEATHER, pose = "rest", prop = "hammer", side = "anvil", mustache = true, bare = true,
		gloves = RGB(90, 60, 40) },
	Duna = { hat = "explorer", skin = 2, hair = RGB(90, 50, 30), shirt = RGB(226, 190, 120), pants = RGB(150, 110, 70),
		outfit = "vest", vest = RGB(170, 130, 80), pose = "hip", prop = "map", side = "cactus", scarf = RGB(70, 170, 160), backpack = true },
	Brisa = { hat = "pilot", skin = 1, hair = RGB(255, 200, 80), shirt = RGB(255, 130, 200), pants = RGB(120, 90, 60),
		outfit = "jacket", pose = "wave", prop = "pinwheel", scarf = WHITE, long = true },
	Chatarron = { robot = true, hat = "antenna", shirt = RGB(90, 220, 110), pants = RGB(110, 116, 130),
		pose = "rest", prop = "wrench", side = "toolbox", big = true },
	Voltio = { hat = "spark", skin = 4, hair = RGB(120, 220, 255), shirt = RGB(80, 84, 130), pants = RGB(50, 52, 80),
		outfit = "coat", coat = RGB(40, 42, 70), pose = "rest", prop = "coil", glow = RGB(120, 220, 255), glasses = true },
	Chispa = { robot = true, hat = "antenna", shirt = RGB(90, 230, 255), pants = RGB(70, 76, 110),
		pose = "wave", prop = "orb", glow = RGB(90, 230, 255) },
	-- Don Bellota, el vendedor del Bosque Pedrusco (PLAN de regiones §1.2): gorro marrón de
	-- bellota, delantal verde de tendero, bigote y su cesta. No da misiones: vende en su puesto.
	Bellota = { hat = "beanie", skin = 3, hair = RGB(110, 70, 40), shirt = RGB(236, 214, 170), pants = RGB(96, 70, 50),
		outfit = "apron", apron = RGB(90, 140, 70), pose = "wave", prop = "basket", mustache = true },
}

------------------------------------------------------------------ CUERPO HUMANO
local function boot(m, cf, s, color)
	local b = cf * C(s * 0.6, 0, 0)
	box(m, 1.2, 0.25, 1.65, b * C(0, 0.125, -0.15), dark(color, 0.55)) -- suela
	box(m, 1.1, 0.6, 1.45, b * C(0, 0.55, -0.1), color, SOLID)
	box(m, 1.0, 0.35, 0.3, b * C(0, 0.42, -0.85), light(color, 0.15)) -- puntera
	box(m, 1.2, 0.25, 1.2, b * C(0, 0.95, 0), dark(color, 0.2)) -- caña
	for i = 0, 1 do
		box(m, 0.55, 0.07, 0.05, b * C(0, 0.6 + i * 0.16, -0.84), WHITE) -- cordones
	end
end

local function leg(m, cf, s, look)
	local l = cf * C(s * 0.6, 0, 0)
	box(m, 1.02, 1.4, 1.06, l * C(0, 1.75, 0), look.pants, { CanCollide = true, Material = Enum.Material.Fabric })
	box(m, 0.72, 0.5, 0.06, l * C(0, 1.65, -0.55), dark(look.pants, 0.18), FABRIC) -- rodillera
	for _, y in { 1.42, 1.88 } do
		box(m, 0.08, 0.06, 0.06, l * C(-0.25, y, -0.59), light(look.pants, 0.4)) -- puntadas
		box(m, 0.08, 0.06, 0.06, l * C(0.25, y, -0.59), light(look.pants, 0.4))
	end
	box(m, 0.07, 0.6, 0.55, l * C(s * 0.54, 2.0, 0.05), dark(look.pants, 0.12), FABRIC) -- bolsillo
	box(m, 0.08, 0.12, 0.58, l * C(s * 0.55, 2.28, 0.05), dark(look.pants, 0.3))
end

-- Brazo con hombro y codo. rx > 0 lo echa hacia delante, rz lo abre; ex dobla el codo
-- hacia delante y ez hacia dentro (hacia el cuerpo).
-- Devuelve el CFrame del agarre de la mano (derecho, mirando a -Z).
local function arm(m, cf, s, pose, look, skin)
	local rx, rz, ex, ez = pose[1], pose[2], pose[3] or 0, pose[4] or 0
	local pivot = cf * C(s * 1.72, 4.55, 0) * A(RAD(rx), 0, RAD(s * rz))
	local sleeve = look.outfit == "coat" and look.coat or look.shirt
	if look.bare then
		sleeve = skin
	end
	box(m, 1.12, 0.5, 1.15, pivot * C(0, 0.05, 0), light(sleeve, 0.08), FABRIC) -- hombro
	box(m, 0.95, 1.4, 1.0, pivot * C(0, -0.7, 0), sleeve, FABRIC)
	if look.outfit == "jacket" then
		box(m, 1.02, 0.22, 1.07, pivot * C(0, -0.7, 0), dark(sleeve, 0.15), FABRIC) -- costura de plumas
	end
	if look.plaid then
		box(m, 0.98, 0.12, 1.03, pivot * C(0, -0.4, 0), dark(sleeve, 0.35))
	end
	if look.stripes then
		box(m, 0.98, 0.12, 1.03, pivot * C(0, -1.0, 0), GOLD) -- galón
	end
	local elbow = pivot * C(0, -1.4, 0) * A(RAD(ex), 0, RAD(-s * ez))
	box(m, 0.97, 0.5, 1.02, elbow * C(0, -0.05, 0), sleeve, FABRIC) -- codo
	box(m, 1.05, 0.3, 1.1, elbow * C(0, -0.4, 0), dark(sleeve, 0.12), FABRIC) -- puño
	local glove = look.gloves or skin
	box(m, 0.82, 0.6, 0.86, elbow * C(0, -0.8, 0), skin) -- muñeca
	box(m, 0.95, 0.65, 0.95, elbow * C(0, -1.35, 0), glove) -- mano
	for i = 0, 3 do
		box(m, 0.2, 0.38, 0.2, elbow * C(s * 0.22, -1.81, -0.33 + i * 0.22), glove) -- dedos
	end
	box(m, 0.22, 0.45, 0.22, elbow * C(-s * 0.15, -1.33, -0.55), glove) -- pulgar
	return CFrame.new((elbow * C(0, -1.48, 0)).Position) * cf.Rotation
end

local function face(m, h, look, skin)
	box(m, 2.2, 2.1, 2.1, h, skin, { Name = "Head" })
	local hair = look.hair or INK
	for _, s in { -1, 1 } do
		box(m, 0.3, 0.65, 0.5, h * C(s * 1.2, -0.05, 0.1), skin) -- orejas
		box(m, 0.06, 0.38, 0.28, h * C(s * 1.36, -0.05, 0.1), dark(skin, 0.18))
		box(m, 0.52, 0.58, 0.06, h * C(s * 0.5, 0.22, -1.06), WHITE) -- ojos
		box(m, 0.3, 0.38, 0.06, h * C(s * 0.45, 0.18, -1.09), INK)
		box(m, 0.12, 0.12, 0.05, h * C(s * 0.39, 0.3, -1.12), WHITE)
		box(m, 0.56, 0.62, 0.06, h * C(s * 0.5, 0.22, -1.14), dark(skin, 0.08), { Name = "Lid", Transparency = 1 }) -- párpado
		box(m, 0.36, 0.2, 0.05, h * C(s * 0.78, -0.28, -1.06), light(RGB(255, 120, 130), 0.3)) -- mofletes
		box(m, 0.62, 0.15, 0.08, h * C(s * 0.5, 0.68, -1.08) * A(0, 0, RAD(s * -8)), dark(hair, 0.1)) -- cejas
	end
	box(m, 0.42, 0.45, 0.32, h * C(0, -0.12, -1.18), dark(skin, 0.1)) -- nariz
	box(m, 0.2, 0.12, 0.06, h * C(0, -0.3, -1.35), dark(skin, 0.25))
	if not look.beard then
		box(m, 0.75, 0.15, 0.06, h * C(0, -0.62, -1.06), RGB(150, 60, 60)) -- boca sonriente
		for _, s in { -1, 1 } do
			box(m, 0.16, 0.16, 0.06, h * C(s * 0.42, -0.54, -1.06), RGB(150, 60, 60))
		end
	end
	if look.glasses then
		for _, s in { -1, 1 } do
			box(m, 0.68, 0.1, 0.06, h * C(s * 0.5, 0.56, -1.12), INK)
			box(m, 0.68, 0.1, 0.06, h * C(s * 0.5, -0.12, -1.12), INK)
			box(m, 0.1, 0.68, 0.06, h * C(s * 0.84, 0.22, -1.12), INK)
			box(m, 0.1, 0.68, 0.06, h * C(s * 0.16, 0.22, -1.12), INK)
			box(m, 0.08, 0.08, 1.0, h * C(s * 1.08, 0.3, -0.6), INK) -- patillas
		end
		box(m, 0.3, 0.08, 0.06, h * C(0, 0.3, -1.12), INK)
	end
	-- pelo
	box(m, 2.32, 1.6, 0.32, h * C(0, 0.25, 1.12), hair)
	for _, s in { -1, 1 } do
		box(m, 0.24, 1.0, 1.7, h * C(s * 1.14, 0.55, 0.25), hair)
	end
	box(m, 2.3, 0.3, 2.2, h * C(0, 1.12, 0.05), hair)
	for i = -1, 1 do
		box(m, 0.72, 0.35, 0.26, h * C(i * 0.72, 0.95, -1.0) * A(0, 0, RAD(i * 6)), hair) -- flequillo
	end
	if look.long then
		box(m, 2.2, 1.9, 0.3, h * C(0, -1.3, 1.1), hair) -- melena
		for _, s in { -1, 1 } do
			box(m, 0.3, 1.4, 0.8, h * C(s * 1.12, -0.9, 0.6), hair)
		end
	end
	if look.braids then
		for _, s in { -1, 1 } do
			for i = 0, 3 do
				box(m, 0.45, 0.45, 0.45, h * C(s * 1.2, -0.7 - i * 0.42, 0.55), i % 2 == 0 and hair or dark(hair, 0.2))
			end
			box(m, 0.5, 0.2, 0.5, h * C(s * 1.2, -2.35, 0.55), look.apron or RGB(230, 80, 100)) -- lazo
		end
	end
	if look.beard == "full" then
		box(m, 2.2, 0.95, 0.35, h * C(0, -0.72, -1.02), hair)
		box(m, 1.4, 0.6, 0.32, h * C(0, -1.32, -0.95), hair)
		box(m, 0.7, 0.4, 0.3, h * C(0, -1.72, -0.9), dark(hair, 0.06))
		for _, s in { -1, 1 } do
			box(m, 0.3, 1.2, 1.1, h * C(s * 1.06, -0.4, -0.45), hair)
		end
		box(m, 1.3, 0.28, 0.16, h * C(0, -0.4, -1.22), dark(hair, 0.08)) -- bigote
	elseif look.mustache then
		box(m, 1.4, 0.3, 0.16, h * C(0, -0.42, -1.15), hair)
		for _, s in { -1, 1 } do
			box(m, 0.3, 0.45, 0.16, h * C(s * 0.75, -0.55, -1.15) * A(0, 0, RAD(s * 20)), hair)
		end
	end
end

local function torso(m, cf, look, skin)
	local shirt = look.bare and skin or look.shirt
	local body = box(m, 2.4, 2.2, 1.3, cf * C(0, 3.8, 0), shirt, { CanCollide = true, Name = "Body", Material = Enum.Material.Fabric })
	box(m, 2.3, 0.5, 1.18, cf * C(0, 2.45, 0), look.pants, FABRIC) -- cadera
	box(m, 0.9, 0.35, 0.9, cf * C(0, 5.08, 0), skin) -- cuello
	if not look.bare then
		box(m, 1.7, 0.28, 1.36, cf * C(0, 4.95, 0), light(shirt, 0.15), FABRIC) -- cuello de la camisa
		for _, s in { -1, 1 } do
			box(m, 0.5, 0.35, 0.08, cf * C(s * 0.35, 4.78, -0.68) * A(0, 0, RAD(s * 25)), light(shirt, 0.2))
		end
	end
	if look.plaid then
		for _, y in { 3.2, 3.8, 4.4 } do
			box(m, 2.44, 0.12, 1.34, cf * C(0, y, 0), dark(shirt, 0.35))
		end
		for _, x in { -0.6, 0.6 } do
			box(m, 0.12, 2.2, 1.34, cf * C(x, 3.8, 0), dark(shirt, 0.35))
		end
	end
	if look.stripes then
		for _, y in { 3.0, 3.5, 4.0, 4.5 } do
			box(m, 2.44, 0.18, 1.34, cf * C(0, y, 0), look.stripes) -- camiseta marinera
		end
	end

	local o = look.outfit
	if o == "overalls" then
		local p = look.pants
		box(m, 1.6, 1.4, 0.08, cf * C(0, 3.35, -0.69), p, FABRIC) -- peto
		box(m, 0.8, 0.5, 0.06, cf * C(0, 3.5, -0.74), dark(p, 0.15), FABRIC) -- bolsillo
		box(m, 0.14, 0.4, 0.07, cf * C(0.15, 3.85, -0.79), GOLD) -- lápiz
		for _, s in { -1, 1 } do
			box(m, 0.35, 1.2, 0.08, cf * C(s * 0.6, 4.4, -0.69), p, FABRIC) -- tirantes
			box(m, 0.35, 2.0, 0.08, cf * C(s * 0.6, 4.0, 0.69), p, FABRIC)
			box(m, 0.25, 0.25, 0.08, cf * C(s * 0.6, 4.05, -0.75), GOLD, METAL) -- botones
		end
	elseif o == "vest" then
		local v = look.vest
		for _, s in { -1, 1 } do
			box(m, 0.85, 2.1, 0.08, cf * C(s * 0.75, 3.8, -0.69), v, FABRIC)
			box(m, 0.08, 2.1, 1.3, cf * C(s * 1.22, 3.8, 0), v, FABRIC)
			box(m, 0.55, 0.45, 0.06, cf * C(s * 0.75, 3.3, -0.75), dark(v, 0.15), FABRIC) -- bolsillos
			box(m, 0.6, 0.12, 0.07, cf * C(s * 0.75, 3.55, -0.77), dark(v, 0.3))
			if look.hiviz then
				box(m, 0.87, 0.2, 0.1, cf * C(s * 0.75, 4.1, -0.71), RGB(230, 230, 230), NEON) -- bandas reflectantes
				box(m, 0.87, 0.2, 0.1, cf * C(s * 0.75, 3.0, -0.71), RGB(230, 230, 230), NEON)
			end
		end
		box(m, 2.42, 2.1, 0.08, cf * C(0, 3.8, 0.69), v, FABRIC)
		if look.hiviz then
			box(m, 2.44, 0.2, 0.1, cf * C(0, 4.1, 0.71), RGB(230, 230, 230), NEON)
			box(m, 2.44, 0.2, 0.1, cf * C(0, 3.0, 0.71), RGB(230, 230, 230), NEON)
		end
	elseif o == "apron" then
		local a = look.apron
		box(m, 1.9, 2.6, 0.08, cf * C(0, 3.35, -0.7), a, FABRIC)
		box(m, 1.9, 0.1, 0.1, cf * C(0, 2.06, -0.7), dark(a, 0.25)) -- dobladillo
		box(m, 1.0, 0.55, 0.06, cf * C(0, 3.0, -0.76), dark(a, 0.15), FABRIC) -- bolsillo
		box(m, 0.08, 0.55, 0.07, cf * C(0, 3.0, -0.8), dark(a, 0.35))
		for _, s in { -1, 1 } do
			box(m, 0.18, 1.2, 0.08, cf * C(s * 0.5, 4.95, -0.3) * A(RAD(-30), 0, 0), dark(a, 0.2)) -- tira al cuello
		end
	elseif o == "coat" then
		local c = look.coat
		for _, s in { -1, 1 } do
			box(m, 0.75, 3.1, 0.1, cf * C(s * 0.88, 3.25, -0.7), c, FABRIC) -- delanteros largos
			box(m, 0.1, 3.1, 1.35, cf * C(s * 1.24, 3.25, 0), c, FABRIC)
			box(m, 0.5, 0.9, 0.12, cf * C(s * 0.75, 4.5, -0.75) * A(0, 0, RAD(s * -15)), light(c, 0.1), FABRIC) -- solapas
			box(m, 0.6, 0.45, 0.06, cf * C(s * 0.85, 2.55, -0.78), dark(c, 0.15), FABRIC) -- bolsillos
		end
		box(m, 2.5, 3.1, 0.12, cf * C(0, 3.25, 0.72), c, FABRIC)
		box(m, 0.2, 0.6, 0.06, cf * C(0, 2.0, 0.8), dark(c, 0.3)) -- abertura
		for i = 0, 2 do
			box(m, 0.18, 0.18, 0.06, cf * C(-0.5, 4.0 - i * 0.55, -0.78), GOLD, METAL) -- botones
		end
	elseif o == "jacket" then
		local j = look.shirt
		box(m, 2.6, 2.3, 1.45, cf * C(0, 3.8, 0), j, FABRIC)
		for _, y in { 3.2, 3.9, 4.6 } do
			box(m, 2.64, 0.12, 1.49, cf * C(0, y, 0), dark(j, 0.18)) -- costuras de plumas
		end
		box(m, 0.12, 2.3, 0.06, cf * C(0, 3.8, -0.76), IRON, METAL) -- cremallera
		box(m, 0.2, 0.3, 0.08, cf * C(0, 4.6, -0.79), STEEL, METAL)
		box(m, 2.1, 0.45, 1.6, cf * C(0, 4.95, 0), dark(j, 0.1), FABRIC) -- cuello alto
	end

	-- cinturón con hebilla y bolsas
	box(m, 2.52, 0.35, 1.36, cf * C(0, 2.68, 0), dark(look.pants, 0.45), FABRIC)
	box(m, 0.55, 0.42, 0.08, cf * C(0, 2.68, -0.72), GOLD, METAL)
	box(m, 0.3, 0.2, 0.09, cf * C(0, 2.68, -0.75), dark(look.pants, 0.45))
	box(m, 0.55, 0.65, 0.5, cf * C(1.0, 2.45, -0.5), LEATHER, FABRIC) -- bolsa
	box(m, 0.58, 0.2, 0.53, cf * C(1.0, 2.75, -0.5), dark(LEATHER, 0.2))
	box(m, 0.4, 0.55, 0.45, cf * C(-1.0, 2.45, 0.35), LEATHER, FABRIC)

	if look.scarf then
		box(m, 2.0, 0.45, 1.55, cf * C(0, 5.05, 0), look.scarf, FABRIC)
		box(m, 0.5, 1.4, 0.15, cf * C(0.55, 4.3, -0.8) * A(0, 0, RAD(8)), look.scarf, FABRIC)
		box(m, 0.52, 0.12, 0.17, cf * C(0.65, 3.65, -0.8), dark(look.scarf, 0.25)) -- flecos
	end
	if look.backpack then
		local b = dark(look.vest or look.shirt, 0.25)
		box(m, 1.9, 2.0, 0.9, cf * C(0, 3.75, 1.12), b, FABRIC)
		box(m, 1.95, 0.7, 0.95, cf * C(0, 4.5, 1.12), dark(b, 0.15), FABRIC) -- solapa
		box(m, 1.2, 0.8, 0.15, cf * C(0, 3.3, 1.62), dark(b, 0.1), FABRIC) -- bolsillo
		box(m, 2.4, 0.6, 0.6, cf * C(0, 5.0, 1.2), RGB(90, 130, 80), FABRIC) -- saco de dormir
		box(m, 0.6, 0.7, 0.4, cf * C(1.15, 3.6, 1.1), STEEL, METAL) -- cantimplora
		box(m, 0.2, 0.2, 0.2, cf * C(1.15, 4.05, 1.1), IRON)
		if look.outfit ~= "overalls" then
			for _, s in { -1, 1 } do
				box(m, 0.3, 2.0, 0.08, cf * C(s * 0.65, 3.9, -0.74), dark(b, 0.2), FABRIC) -- correas
			end
		end
	end
	return body
end

------------------------------------------------------------------ CUERPO DE ROBOT
local function robotBody(g, cf, look, color)
	local m
	local sc = look.big and 1.12 or 0.9
	local metal, darkm = look.pants, dark(look.pants, 0.4)
	for _, s in { -1, 1 } do -- piernas de pistón sobre orugas
		m = s < 0 and g.LegL or g.LegR
		local l = cf * C(s * 0.75 * sc, 0, 0)
		box(m, 1.2 * sc, 0.75, 2.0 * sc, l * C(0, 0.38, -0.1), INK, SOLID) -- oruga
		for i = 0, 4 do
			box(m, 1.25 * sc, 0.12, 0.2, l * C(0, 0.78, -0.1 - 0.8 * sc + i * 0.4 * sc), darkm) -- tacos
		end
		box(m, 0.4, 0.4, 0.4, l * C(s * 0.62 * sc, 0.38, -0.7 * sc), GOLD, METAL) -- ruedas
		box(m, 0.4, 0.4, 0.4, l * C(s * 0.62 * sc, 0.38, 0.5 * sc), GOLD, METAL)
		box(m, 0.55, 1.5, 0.55, l * C(0, 1.5, 0), STEEL, METAL)
		box(m, 0.75, 0.5, 0.75, l * C(0, 2.2, 0), metal, METAL)
	end
	local h0 = 2.4
	m = g.Torso
	local body = box(m, 2.8 * sc, 2.4, 1.8 * sc, cf * C(0, h0 + 1.2, 0), metal, { CanCollide = true, Name = "Body", Material = Enum.Material.Metal })
	box(m, 2.9 * sc, 0.25, 1.9 * sc, cf * C(0, h0 + 0.1, 0), darkm, METAL)
	box(m, 2.9 * sc, 0.25, 1.9 * sc, cf * C(0, h0 + 2.35, 0), darkm, METAL)
	box(m, 1.7 * sc, 1.3, 0.1, cf * C(0, h0 + 1.3, -0.91 * sc), INK) -- pantalla del pecho
	for i = 0, 3 do
		local bh = 0.2 + i * 0.22
		box(m, 0.25, bh, 0.06, cf * C(-0.5 + i * 0.33, h0 + 0.8 + bh / 2, -0.97 * sc), color, NEON) -- barras de carga
	end
	box(m, 0.25, 0.25, 0.06, cf * C(0.55 * sc, h0 + 1.75, -0.97 * sc), RGB(255, 80, 80), NEON)
	for _, x in { -1, 1 } do
		for _, y in { 0.5, 2.0 } do
			box(m, 0.18, 0.18, 0.08, cf * C(x * 1.25 * sc, h0 + y, -0.94 * sc), STEEL, METAL) -- remaches
		end
		box(m, 0.4, 1.2, 0.4, cf * C(x * 0.7 * sc, h0 + 2.6, 0.95 * sc), IRON, METAL) -- tubos de escape
		box(m, 0.5, 0.15, 0.5, cf * C(x * 0.7 * sc, h0 + 3.25, 0.95 * sc), INK)
	end
	box(m, 0.5, 0.2, 0.08, cf * C(0, h0 + 0.45, -0.94 * sc), color)
	box(m, 1.4 * sc, 1.4, 0.3, cf * C(0, h0 + 1.3, 1.0 * sc), darkm, METAL) -- batería
	box(m, 0.3, 0.3, 0.32, cf * C(0.3, h0 + 1.6, 1.02 * sc), RGB(255, 220, 60), NEON)
	box(m, 0.8, 0.4, 0.8, cf * C(0, h0 + 2.65, 0), STEEL, METAL) -- cuello
	local h = cf * C(0, h0 + 3.75, 0)
	m = g.Head
	box(m, 2.4 * sc, 1.8, 1.8, h, light(metal, 0.15), { Name = "Head", Material = Enum.Material.Metal })
	box(m, 2.0 * sc, 1.3, 0.1, h * C(0, 0, -0.91), INK) -- pantalla de la cara
	for _, s in { -1, 1 } do
		box(m, 0.45, 0.55, 0.06, h * C(s * 0.5, 0.15, -0.97), color, NEON) -- ojos
		box(m, 0.18, 0.18, 0.05, h * C(s * 0.42, 0.28, -1.0), WHITE, NEON)
		box(m, 0.3, 0.8, 0.8, h * C(s * 1.3 * sc, 0, 0), darkm, METAL) -- "orejas"
		box(m, 0.1, 0.5, 0.1, h * C(s * 1.47 * sc, 0, -0.2), color, NEON)
		box(m, 0.14, 0.14, 0.06, h * C(s * 0.5, -0.27, -0.97), color, NEON)
	end
	box(m, 0.9, 0.12, 0.06, h * C(0, -0.35, -0.97), color, NEON) -- sonrisa
	for _, s in { -1, 1 } do
		box(m, 0.5, 0.6, 0.06, h * C(s * 0.5, 0.15, -1.01), INK, { Name = "Lid", Transparency = 1 }) -- parpadeo
	end
	box(m, 2.5 * sc, 0.2, 1.9, h * C(0, 0.95, 0), darkm, METAL)
	return body, h, sc
end

local function robotArm(m, cf, s, rx, rz, look, sc)
	local pivot = cf * C(s * (1.6 * sc + 0.45), 4.55, 0) * A(RAD(rx), 0, RAD(s * rz))
	box(m, 0.9, 0.9, 0.9, pivot, IRON, METAL)
	box(m, 0.5, 1.4, 0.5, pivot * C(0, -0.9, 0), STEEL, METAL)
	box(m, 0.75, 0.6, 0.75, pivot * C(0, -1.65, 0), look.pants, METAL) -- codo
	box(m, 0.55, 0.9, 0.55, pivot * C(0, -2.2, 0), STEEL, METAL)
	box(m, 0.85, 0.35, 0.85, pivot * C(0, -2.75, 0), IRON, METAL)
	for _, z in { -1, 1 } do
		box(m, 0.25, 0.6, 0.25, pivot * C(0, -3.1, z * 0.28), look.shirt, METAL) -- pinza
	end
	return CFrame.new((pivot * C(0, -2.95, 0)).Position) * cf.Rotation
end

------------------------------------------------------------------ MONTAJE
-- { hombro adelante, hombro abierto, codo adelante, codo hacia dentro }
local POSES = {
	rest = { right = { 10, 8, 35, 0 }, left = { 0, 6, 10, 0 } },
	wave = { right = { 10, 8, 35, 0 }, left = { 0, 110, 0, -50 } },
	hip = { right = { 10, 8, 35, 0 }, left = { 0, 42, 0, 95 } },
}

local QuestNpcs = {}
QuestNpcs.LOOK = LOOK

-- Personajes que no dan misiones (solo están en su sitio): sin aviso de «Hablar».
QuestNpcs.EXTRA = {
	Bellota = { id = "Bellota", name = "Don Bellota", color = RGB(150, 100, 56) },
}

function QuestNpcs.build(parent, cf, npcId)
	local npc = Quests.byId[npcId] or QuestNpcs.EXTRA[npcId]
	local extra = Quests.byId[npcId] == nil
	local look = LOOK[npcId]
		or { hat = "helmet", skin = 1, shirt = npc.color, pants = RGB(60, 60, 80), outfit = "vest", vest = dark(npc.color, 0.3), pose = "rest", prop = "pickaxe" }
	local m = Instance.new("Model")
	m.Name = "Npc_" .. npcId
	-- Cada parte va a un grupo que el cliente anima (NpcAnimator): piernas, tronco, cabeza
	-- y brazos. Pivot = articulación del grupo, relativa a los pies del personaje.
	local g = {}
	local function group(name, pivot)
		local sub = Instance.new("Model")
		sub.Name = name
		sub:SetAttribute("Pivot", pivot)
		sub.Parent = m
		g[name] = sub
	end
	local sc = look.robot and (look.big and 1.12 or 0.9) or 1
	local shoulder = look.robot and (1.6 * sc + 0.45) or 1.72
	group("LegL", C(-0.6, 2.4, 0))
	group("LegR", C(0.6, 2.4, 0))
	group("Torso", C(0, 2.5, 0))
	group("Head", C(0, look.robot and 5.05 or 5.2, 0))
	group("ArmL", C(-shoulder, 4.55, 0))
	group("ArmR", C(shoulder, 4.55, 0))
	group("Static", C())
	local pose = POSES[look.pose or "rest"]
	local body, head, grip
	if look.robot then
		local hcf
		body, hcf = robotBody(g, cf, look, look.glow or npc.color)
		head = hcf * C(0, -0.15, 0)
		grip = robotArm(g.ArmR, cf, 1, pose.right[1], pose.right[2], look, sc)
		robotArm(g.ArmL, cf, -1, pose.left[1], pose.left[2], look, sc)
	else
		local skin = SKIN[look.skin or 1]
		for _, s in { -1, 1 } do
			local legGroup = s < 0 and g.LegL or g.LegR
			boot(legGroup, cf, s, look.boots or RGB(96, 64, 40))
			leg(legGroup, cf, s, look)
		end
		body = torso(g.Torso, cf, look, skin)
		grip = arm(g.ArmR, cf, 1, pose.right, look, skin)
		arm(g.ArmL, cf, -1, pose.left, look, skin)
		head = cf * C(0, 6.3, 0)
		face(g.Head, head, look, skin)
	end
	HATS[look.hat](g.Head, head, npc.color, look)
	if look.prop and PROPS[look.prop] then
		PROPS[look.prop](g.ArmR, grip, look)
	end
	if look.side and SIDE[look.side] then
		SIDE[look.side](g.Static, cf * C(-2.8, 0, -0.6) * A(0, RAD(20), 0), look)
	end
	-- Ninguna cara coincide con otra (no parpadean) y todo queda unido y apoyado en el suelo.
	Tidy.fix(m)
	m:SetAttribute("Root", cf)
	m:SetAttribute("Pose", look.pose or "rest")
	m:SetAttribute("Objeto", true) -- para el verificador del mapa (MapCheck)

	-- Cartel con el nombre y la marca de misión (la pinta el cliente).
	local tag = Instance.new("BillboardGui")
	tag.Name = "NpcTag"
	tag.Size = UDim2.fromOffset(220, 90)
	tag.StudsOffsetWorldSpace = Vector3.new(0, 6.2, 0)
	tag.MaxDistance = 120
	tag.AlwaysOnTop = false
	tag.Parent = body
	local mark = Instance.new("TextLabel")
	mark.Name = "Mark"
	mark.Size = UDim2.new(1, 0, 0, 52)
	mark.BackgroundTransparency = 1
	mark.Font = Enum.Font.FredokaOne
	mark.TextScaled = true
	mark.Text = "!"
	mark.TextColor3 = RGB(255, 220, 40)
	mark.TextStrokeTransparency = 0
	mark.Parent = tag
	local name = Instance.new("TextLabel")
	name.Name = "Name"
	name.Size = UDim2.new(1, 0, 0, 30)
	name.Position = UDim2.fromOffset(0, 54)
	name.BackgroundTransparency = 1
	name.Font = Enum.Font.FredokaOne
	name.TextScaled = true
	name.Text = npc.name
	name.TextColor3 = Color3.new(1, 1, 1)
	name.TextStrokeTransparency = 0.2
	name.Parent = tag

	local prompt = if extra then nil else Instance.new("ProximityPrompt")
	if extra then
		mark.Visible = false
	end
	if prompt then
		prompt.ActionText = "Hablar"
		prompt.ObjectText = npc.name
		prompt.HoldDuration = 0
		prompt.MaxActivationDistance = 12
		prompt.RequiresLineOfSight = false
		prompt.Parent = body
	end

	m.PrimaryPart = body
	m:SetAttribute("NpcId", npcId)
	CollectionService:AddTag(m, "QuestNpc")
	m.Parent = parent
	return m
end

local bound = setmetatable({}, { __mode = "k" })
local function bind(model)
	local prompt = model:FindFirstChildWhichIsA("ProximityPrompt", true)
	local npcId = model:GetAttribute("NpcId")
	if prompt and npcId and not bound[prompt] then
		bound[prompt] = true
		MissionService.bindNpc(prompt, npcId)
	end
end

function QuestNpcs.start()
	for _, model in CollectionService:GetTagged("QuestNpc") do
		bind(model)
	end
	CollectionService:GetInstanceAddedSignal("QuestNpc"):Connect(bind)
end

return QuestNpcs
