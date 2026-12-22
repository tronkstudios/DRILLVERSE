-- Los mapas de la región 1 (encargo de desarrollo, 19-12): el campamento es solo para ir a los sitios, y
-- cada sitio es un mapa aparte, lejos de los demás. En el campamento hay una entrada pequeña por mapa
-- con «Viajar» (E). No son places distintos de Roblox: están en el mismo mundo, a 1.400 studs, y cada
-- jugador solo carga el suyo (BosqueService.keepLoaded).
--   id = lo que lleva la pieza «Viaje» en su atributo Zona: "hub", el número de la zona o "salvaje".
--   half = mitad del lado, sin contar la sierra que lo cierra.
local Fields = require(script.Parent.Fields)

local V = Vector3.new

local Mapas = {}
Mapas.HUB = { id = "hub", name = "Campamento", center = V(2000, 4, -100), half = 160 }
Mapas.SALVAJE = { id = "salvaje", name = "Bosque Salvaje", center = V(9200, 4, -100), half = 224, minZone = 2 }
Mapas.LIST = { Mapas.HUB }
for id = 1, 4 do
	local area = Fields[id].area -- en modo parcelas (Config/Parcelas) no hay: la zona es su parcela
	if area then
		table.insert(Mapas.LIST, { id = id, zone = id, name = Fields[id].name, center = area.center, half = area.half.X })
	end
end
table.insert(Mapas.LIST, Mapas.SALVAJE)

-- Mapa en el que está una posición, o nil (el mapa de siempre).
function Mapas.at(position: Vector3)
	for _, map in Mapas.LIST do
		local d = position - map.center
		if math.abs(d.X) <= map.half + 64 and math.abs(d.Z) <= map.half + 64 then
			return map
		end
	end
	return nil
end

function Mapas.byId(id: any)
	for _, map in Mapas.LIST do
		if map.id == id then
			return map
		end
	end
	return nil
end

return Mapas
