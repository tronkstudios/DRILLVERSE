-- En qué zona está una posición. Antes esta cuenta (un cuadrado de 70 studs alrededor del centro)
-- estaba repetida en MapService y en ZoneController.
-- Las zonas 5 a 12 siguen siendo cuadradas. Las cuatro de la región 1 son mapas propios, lejos unos de
-- otros (Fields[n].area): todo su cuadrado es la zona, y dentro tienen varias minas (Zonas.mines).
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
	if area.round and (d.X / area.half.X) ^ 4 + (d.Z / area.half.Z) ^ 4 > 1 then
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

-- Cuevas por tamaño: mitad del ancho y fondo. La cueva empieza a CAVE_IN studs de la boca.
Zonas.CAVES = {
	grande = { half = 34, depth = 68 },
	chica = { half = 22, depth = 44 },
	honda = { half = 22, depth = 92 },
}
Zonas.CAVE_IN = 28

-- Las minas de una zona con mapa propio, ya colocadas en el mundo. La boca mira al centro del mapa.
--   { name, kind, peak, r, h, mouth, out = hacia fuera, half, z0, z1, center, reach }
local built = {}
function Zonas.mines(field)
	local area = field.area
	if not area then
		return {}
	end
	if not built[field] then
		local list = {}
		for i, def in area.mines or {} do
			local cave = Zonas.CAVES[def.kind]
			local distance = math.sqrt(def.peak.X ^ 2 + def.peak.Z ^ 2)
			local out = Vector3.new(-def.peak.X / distance, 0, -def.peak.Z / distance)
			local peak = area.center + def.peak
			local mouth = peak + out * (def.r + 5)
			local z0, z1 = Zonas.CAVE_IN, Zonas.CAVE_IN + cave.depth
			list[i] = {
				index = i, zone = field.id, name = def.name, kind = def.kind, peak = peak, r = def.r, h = def.h,
				mouth = mouth, out = out, half = cave.half, z0 = z0, z1 = z1, center = mouth - out * ((z0 + z1) / 2),
				reach = math.sqrt(cave.half ^ 2 + (cave.depth / 2) ^ 2) + 4,
			}
		end
		built[field] = list
	end
	return built[field]
end

-- ¿Está en una mina de esa zona? En las cuadradas es la zona entera; en las abiertas, solo sus cuevas
-- (pasear por el prado entre mina y mina no cuenta como «estar en la mina»).
function Zonas.inMine(id: number, position: Vector3): boolean
	local field = Fields[id]
	if field.area and Zonas.inArea(field, position) then
		for _, mine in Zonas.mines(field) do
			if flat(position, mine.center) < mine.reach then
				return true
			end
		end
		return false
	end
	return Zonas.inside(field, position)
end

return Zonas
