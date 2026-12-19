-- Modelo 3D de cada mineral para los iconos (mochila, números flotantes...).
-- Estilo cartoon con bloques: colores vivos, formas gorditas y un brillo blanco.
-- Cada mineral combina su forma de roca (shape) con su forma tallada (Shared/MineralLooks).
--   MineralModels.build(def) -> Model anclado, centrado cerca del origen (mide unos 4 studs)
--   MineralModels.find(rockId) -> def del mineral, su zona y su nivel de rareza (1 a 5)
local Fields = require(script.Parent.Config.Fields)
local Looks = require(script.Parent.MineralLooks)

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
BASES.lump = BASES.mound
BASES.heap = BASES.stack
BASES.arch = function(m, stone, dark)
	b(m, 3.6, 0.5, 2.4, C(0, -0.25, 0), dark)
	b(m, 0.8, 1.1, 0.9, C(-1.4, 0.5, -0.7), stone)
	b(m, 0.8, 0.7, 0.9, C(1.4, 0.3, -0.7), stone)
end

local index: { [string]: { def: any, field: any, tier: number } } = {}
for _, field in Fields do
	for tier, def in field.rocks do
		index[def.id] = { def = def, field = field, tier = tier }
	end
end

-- Los tesoros (Config/Treasures) se enseñan en la mochila como un mineral más.
local TREASURE_FIELD = { name = "Tesoro", requiredPower = math.huge }
for _, item in require(script.Parent.Config.Treasures).LIST do
	index[item.id] = { def = item, field = TREASURE_FIELD, tier = item.rarity }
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
	local stone = Looks.body(def) -- la base, del propio mineral (igual que la roca)
	local BASE = BASES[Looks.rockShape(def)] or BASES.mound
	BASE(model, stone, stone:Lerp(BLACK, 0.3))
	-- El mineral, con la misma forma y acabado que en la roca: uno grande y uno o dos pequeños.
	-- La misma escalera de rareza que en la roca (Looks.RUNG): el común lleva un mineral pequeño,
	-- los demás dos; raro y mejores, estrellas blancas; épico y legendario, peana brillante del
	-- color de su rareza (estrella de ocho puntas en el legendario) y el legendario, corona.
	local finish = Looks.finish(def.id)
	local rung = Looks.rung(def.id)
	local hero = Looks.grow(model, def, Vector3.new(0, 0.25, 0), Vector3.new(0, 1, 0.25), 2.1 + finish * 0.14, 0)
	Looks.grow(model, def, Vector3.new(1.15, 0, 0.75), Vector3.new(0.5, 1, 0.5), 1.05, 2)
	if rung.minerals >= 3 then
		Looks.grow(model, def, Vector3.new(-1.15, 0, 0.8), Vector3.new(-0.5, 1, 0.5), 0.9, 4)
	end
	local top = hero.Position + Vector3.new(0, hero.Size.Y * 0.5, 0)
	for k = 1, math.min(rung.crown, 2) do
		local side = if k == 1 then -1 else 1
		Looks.grow(model, def, top + Vector3.new(side * 0.55, -0.45, 0.1), Vector3.new(side * 0.9, 1.4, 0.2), 0.75, k + 6, false, true)
	end
	Looks.stars(model, def.id, top + Vector3.new(0, 0.1, 0), 3.2)
	if rung.ring > 0 then
		local box, size = model:GetBoundingBox() -- peana justo debajo de la base de cada forma
		Looks.ring(model, def.id, C(0, box.Position.Y - size.Y / 2 - 0.1, box.Position.Z), size.X + 0.5, size.Z + 0.5)
	end
	return model
end

return MineralModels
