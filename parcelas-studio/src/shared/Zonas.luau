-- En qué zona está una posición. Antes esta cuenta (un cuadrado de 70 studs alrededor del centro)
-- estaba repetida en MapService y en ZoneController.
-- Las zonas 5 a 12 siguen siendo cuadradas. Las cuatro de la región 1 son mapas propios, lejos unos de
-- otros (Fields[n].area): todo su cuadrado es la zona, y dentro tienen UNA mina grande (Zonas.mines),
-- con plantas hacia abajo: cuanto más honda, mineral más valioso (Zonas.PLANTAS).
local Fields = require(script.Parent.Config.Fields)

local Zonas = {}
Zonas.HALF = 70 -- media anchura de una zona cuadrada (MapBuilder.HALF)
Zonas.PUERTA = 68 -- por el lado de la entrada, la zona acaba en su puerta: quien toca por fuera una cerrada no está dentro
Zonas.HEIGHT = 60
Zonas.FONDO = 78 -- hacia abajo llega más: la sexta capa de una mina está a 60 studs (mapa/4-cuevas.luau)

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
	if math.abs(d.X) > area.half.X or math.abs(d.Z) > area.half.Z or d.Y < -90 or d.Y > 160 then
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
	local out = if field.entry == "W" then -d.X else d.X -- hacia la puerta
	if out <= Zonas.PUERTA and out >= -Zonas.HALF and math.abs(d.Z) <= Zonas.HALF and d.Y < Zonas.HEIGHT and d.Y > -Zonas.FONDO then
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

-- La mina grande de cada zona (encargo de Josemi, 19-12: «que haya una mina, pero una mina grande […]
-- que vayas bajando de plantas y que haya materiales más valiosos»). Todas las plantas tienen el mismo
-- tamaño y van una debajo de otra; se baja andando por una rampa.
--   half = mitad del ancho; depth = fondo; z0 = studs de túnel hasta la primera planta;
--   drop = cuánto baja cada planta.
Zonas.MINA = { half = 46, depth = 92, z0 = 28, drop = 31 }
-- Qué mineral sale en cada planta (de 100): común, poco común, raro, épico y legendario. La media de
-- las tres sube poco frente a las rocas de fuera (48/27/15/8/2) y, como el valor va con la vida, se
-- gana lo mismo por golpe: abajo cada roca vale más y la mochila se llena de cosas mejores.
Zonas.PLANTAS = {
	{ 62, 29, 8, 1, 0 },
	{ 26, 34, 27, 11, 2 },
	{ 8, 18, 38, 29, 7 },
}

-- Las minas de una zona con mapa propio, ya colocadas en el mundo. La boca mira al centro del mapa.
--   { name, peak, r, h, mouth, out = hacia fuera, half, z0, z1, center, reach, floors = alturas }
local built = {}
function Zonas.mines(field)
	local area = field.area
	if not area then
		return {}
	end
	if not built[field] then
		local list = {}
		local M = Zonas.MINA
		for i, def in area.mines or {} do
			local distance = math.sqrt(def.peak.X ^ 2 + def.peak.Z ^ 2)
			local out = Vector3.new(-def.peak.X / distance, 0, -def.peak.Z / distance)
			local peak = area.center + def.peak
			local mouth = peak + out * (def.r + 5)
			local z0, z1 = M.z0, M.z0 + M.depth
			local floors = {}
			for n = 1, #Zonas.PLANTAS do
				floors[n] = area.center.Y - (n - 1) * M.drop
			end
			list[i] = {
				index = i, zone = field.id, name = def.name, peak = peak, r = def.r, h = def.h, floors = floors,
				mouth = mouth, out = out, half = M.half, z0 = z0, z1 = z1, center = mouth - out * ((z0 + z1) / 2),
				reach = math.sqrt(M.half ^ 2 + (M.depth / 2) ^ 2) + 4,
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

-- Planta de la mina en la que está una posición (1 = la de la entrada), o nil si está fuera.
function Zonas.planta(id: number, position: Vector3): number?
	local field = Fields[id]
	if not field or not field.area or not Zonas.inMine(id, position) then
		return nil
	end
	local n = 1 + math.floor((field.area.center.Y + 2 - position.Y) / Zonas.MINA.drop + 0.1)
	return math.clamp(n, 1, #Zonas.PLANTAS)
end

return Zonas
