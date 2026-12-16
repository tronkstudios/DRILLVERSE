-- Modelo 3D de cada mineral para los iconos (mochila, números flotantes...).
-- Estilo cartoon con bloques: colores vivos, formas gorditas y un brillo blanco.
-- Cada mineral combina su forma de roca (shape) con su forma de mineral (ore) de
-- Config/Fields.lua, así que cada uno tiene su silueta además de su color.
--   MineralModels.build(def) -> Model anclado, centrado cerca del origen (mide unos 4 studs)
--   MineralModels.find(rockId) -> def del mineral, su zona y su nivel de rareza (1 a 5)
local Fields = require(script.Parent.Config.Fields)

local MineralModels = {}

local C = CFrame.new
local A = CFrame.Angles
local RAD = math.rad
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)

local function b(model: Instance, sx: number, sy: number, sz: number, cf: CFrame, color: Color3, neon: boolean?): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
	part.Size = Vector3.new(sx, sy, sz)
	part.CFrame = cf
	part.Color = color
	part.Parent = model
	return part
end

-- Brillo cartoon: cubito blanco en la esquina de arriba.
local function shine(model: Instance, cf: CFrame, size: number)
	b(model, size, size, size * 0.3, cf, WHITE, true)
end

------------------------------------------------------------------ BASES (forma de roca)
local BASES: { [string]: (Instance, Color3, Color3) -> () } = {}

-- Bases bajitas: el protagonista del icono es el mineral, la roca solo lo acompaña.
BASES.mound = function(m, stone, dark)
	b(m, 3.2, 0.5, 2.6, C(0, -0.25, 0), stone)
	b(m, 3.7, 0.35, 3.1, C(0, -0.62, 0), dark)
end
BASES.pillar = function(m, stone, dark)
	b(m, 3.2, 0.5, 2.6, C(0, -0.25, 0), stone)
	b(m, 1, 1.3, 1, C(-1.15, 0.6, -0.8), dark)
end
BASES.geode = function(m, stone, dark)
	b(m, 3.4, 0.5, 2.8, C(0, -0.25, 0), dark)
	b(m, 3.4, 1, 0.6, C(0, 0.45, -1.1), stone)
	b(m, 0.6, 0.7, 1.6, C(-1.4, 0.3, 0), stone)
end
BASES.slab = function(m, stone, dark)
	b(m, 3.4, 0.4, 2.6, C(0, -0.2, 0), stone)
	b(m, 3, 0.35, 2.4, C(0.2, -0.55, 0.2) * A(0, RAD(24), 0), dark)
end
BASES.cluster = function(m, stone, dark)
	b(m, 2.4, 0.45, 2.4, C(0, -0.22, 0) * A(0, RAD(45), 0), stone)
	b(m, 3, 0.35, 3, C(0, -0.6, 0), dark)
end
BASES.stack = function(m, stone, dark)
	b(m, 3.2, 0.5, 2.6, C(0, -0.25, 0), stone)
	b(m, 1, 0.9, 1, C(1.15, 0.4, -0.8) * A(0, RAD(20), 0), dark)
end
BASES.arch = function(m, stone, dark)
	b(m, 3.6, 0.5, 2.4, C(0, -0.25, 0), dark)
	b(m, 0.8, 1.1, 0.9, C(-1.4, 0.5, -0.7), stone)
	b(m, 0.8, 0.7, 0.9, C(1.4, 0.3, -0.7), stone)
end

------------------------------------------------------------------ MINERAL (forma del mineral)
local ORES: { [string]: (Instance, Color3, Color3, Color3, boolean) -> () } = {}

ORES.nuggets = function(m, color, light, dark, neon)
	b(m, 1.5, 1.5, 1.5, C(-0.1, 0.75, -0.1) * A(0, RAD(20), 0), color, neon)
	b(m, 1, 1, 1, C(1.05, 0.5, 0.35) * A(0, RAD(40), 0), light, neon)
	b(m, 0.8, 0.8, 0.8, C(-0.95, 0.4, 0.6) * A(0, RAD(-15), 0), dark, neon)
	b(m, 0.55, 0.55, 0.55, C(0.25, 0.28, 1) * A(0, RAD(30), 0), color, neon)
	shine(m, C(-0.45, 1.25, 0.72) * A(0, RAD(20), 0), 0.34)
end
ORES.vein = function(m, color, light, dark, neon)
	local tilt = C(0, 0.95, 0) * A(0, RAD(-18), RAD(12))
	b(m, 2.3, 1.7, 1.7, tilt, dark:Lerp(WHITE, 0.15))
	for i = -1, 1 do
		b(m, 0.34, 1.78, 1.78, tilt * C(i * 0.68, 0, 0) * A(0, 0, RAD(0)), if i == 0 then light else color, neon)
	end
	b(m, 2.36, 0.3, 1.76, tilt * C(0, 0.2, 0), color, neon)
	shine(m, tilt * C(-0.75, 0.55, 0.9), 0.32)
end
ORES.shards = function(m, color, light, dark, neon)
	local function prism(w: number, h: number, cf: CFrame, tone: Color3)
		b(m, w, h, w, cf * C(0, h / 2, 0), tone, neon)
		b(m, w * 0.62, w * 0.62, w * 0.62, cf * C(0, h + w * 0.1, 0) * A(RAD(45), 0, RAD(45)), tone:Lerp(WHITE, 0.45), true)
	end
	prism(0.8, 2.5, C(0, 0, -0.1) * A(0, RAD(45), 0), color)
	prism(0.62, 1.8, C(0.55, 0, 0.1) * A(0, 0, RAD(-27)), light)
	prism(0.56, 1.5, C(-0.55, 0, 0.15) * A(0, 0, RAD(30)), dark)
	prism(0.45, 1.1, C(0.1, 0, 0.6) * A(RAD(28), 0, 0), light)
	shine(m, C(-0.2, 2, 0.5), 0.3)
end
ORES.blocks = function(m, color, light, dark, neon)
	b(m, 1.15, 0.8, 1.7, C(-0.62, 0.4, 0) * A(0, RAD(8), 0), color, neon)
	b(m, 1.15, 0.8, 1.7, C(0.62, 0.4, 0.1) * A(0, RAD(-6), 0), dark, neon)
	b(m, 1.15, 0.8, 1.7, C(0, 1.2, 0.05) * A(0, RAD(14), 0), light, neon)
	b(m, 0.8, 0.12, 1.3, C(0, 1.62, 0.05) * A(0, RAD(14), 0), color, neon)
	shine(m, C(-0.3, 1.45, 0.92) * A(0, RAD(14), 0), 0.3)
end
ORES.rings = function(m, color, light, dark, neon)
	local hub = C(0, 1.45, 0) * A(0, RAD(-20), 0)
	for i = 0, 7 do
		b(m, 0.6, 0.6, 0.6, hub * A(0, 0, RAD(i * 45)) * C(1.1, 0, 0), if i % 2 == 0 then color else dark, neon)
	end
	b(m, 0.85, 0.85, 0.85, hub * A(0, 0, RAD(45)), light, true)
	b(m, 0.5, 0.5, 0.5, C(0, 0.25, 0), dark, neon)
	shine(m, hub * C(-0.75, 0.85, 0.35), 0.3)
end

local index: { [string]: { def: any, field: any, tier: number } } = {}
for _, field in Fields do
	for tier, def in field.rocks do
		index[def.id] = { def = def, field = field, tier = tier }
	end
end

-- Devuelve def, zona y nivel (1 = común ... 5 = legendario) de un mineral por su nombre.
function MineralModels.find(rockId: string)
	local entry = index[rockId]
	if entry then
		return entry.def, entry.field, entry.tier
	end
	return nil
end

function MineralModels.build(def: any): Model
	local model = Instance.new("Model")
	model.Name = def.id
	local stone = def.stone or Color3.fromRGB(150, 152, 160)
	local color = def.color
	local glow = def.rare == true or def.glow == true;
	(BASES[def.shape] or BASES.mound)(model, stone, stone:Lerp(BLACK, 0.3));
	(ORES[def.ore] or ORES.nuggets)(model, color, color:Lerp(WHITE, 0.35), color:Lerp(BLACK, 0.22), glow)
	if def.rare then
		-- Destellos de los minerales legendarios.
		for i, at in { Vector3.new(-1.7, 2.6, 0.6), Vector3.new(1.8, 2.1, 0.8), Vector3.new(1.2, 3.3, -0.2) } do
			local s = 0.42 - i * 0.07
			b(model, s, s, s, C(at) * A(RAD(45), RAD(45), 0), WHITE, true)
		end
	end
	return model
end

return MineralModels
