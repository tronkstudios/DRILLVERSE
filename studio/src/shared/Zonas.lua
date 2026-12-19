-- En qué zona está una posición. Antes esta cuenta (un cuadrado de 70 studs alrededor del centro)
-- estaba repetida en MapService y en ZoneController.
-- Las zonas 3 a 12 siguen siendo cuadradas. La Pradera Pedrusca (1) y el Bosque de Setas (2) son
-- paisaje abierto de la región 1 (Fields[n].area): un rectángulo con huecos. El Bosque de Setas está
-- dentro del rectángulo de la Pradera y gana: por eso se mira de la última zona a la primera.
local Fields = require(script.Parent.Config.Fields)

local Zonas = {}
Zonas.HALF = 70 -- media anchura de una zona cuadrada (MapBuilder.HALF)
Zonas.HEIGHT = 60

local function flat(a, b): number
	local x, z = a.X - b.X, a.Z - b.Z
	return math.sqrt(x * x + z * z)
end

function Zonas.inArea(field, position: Vector3): boolean
	local area = field.area
	if not area then
		return false
	end
	local d = position - area.center
	if math.abs(d.X) > area.half.X or math.abs(d.Z) > area.half.Z or d.Y < -60 or d.Y > 160 then
		return false
	end
	for _, hole in area.holes or {} do
		if flat(position, hole.center) < hole.r then
			return false
		end
	end
	return true
end

function Zonas.inside(field, position: Vector3): boolean
	local d = position - field.center
	if math.abs(d.X) <= Zonas.HALF and math.abs(d.Z) <= Zonas.HALF and math.abs(d.Y) < Zonas.HEIGHT then
		return true
	end
	return Zonas.inArea(field, position)
end

-- Id de la zona, o nil.
function Zonas.at(position: Vector3): number?
	for id = #Fields, 1, -1 do
		if Zonas.inside(Fields[id], position) then
			return id
		end
	end
	return nil
end

-- ¿Está en la mina de esa zona? En las cuadradas es la zona entera; en las abiertas, solo su cueva
-- (pasear por el prado entre mina y mina no cuenta como «estar en la mina 1»).
function Zonas.inMine(id: number, position: Vector3): boolean
	local field = Fields[id]
	if field.area and Zonas.inArea(field, position) then
		return flat(position, field.area.mine.center) < field.area.mine.r
	end
	return Zonas.inside(field, position)
end

return Zonas
