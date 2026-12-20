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
	-- Base: dos trozos del propio mineral, sin bloque de piedra (igual que la roca, encargo 20-12).
	local pal = Looks.palette(def)
	local mineral = Looks.color(def)
	for i, at in { { -0.55, 0.3, 2.3 }, { 0.7, -0.1, 1.8 } } do
		local color = if i == 2 and pal.alt then pal.alt else pal.main
		local part = Looks.chunk(model, def, C(at[1], -0.2, at[2]) * A(0, RAD(i * 50), RAD(-10 + i * 12)), at[3], { color = color, stone = color ~= mineral })
		part.Size = Vector3.new(part.Size.X, part.Size.Y * 0.6, part.Size.Z)
		part.Name = "Base"
	end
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
