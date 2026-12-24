-- Plantas de mina (decisión de josemi, 19-12-2026: «vamos a implementar las plantas y el
-- renacer»). Planta n = zona n de Config/Fields: mismos minerales, vidas, valores, puertas y
-- encargos, así la economía medida sigue valiendo y las partidas guardadas no cambian.
--
-- Son DATOS, no mapa. Reparto de docs/regiones/PLAN.md §0: 3 regiones de 4 minas; cada mina está
-- dentro de una montaña y por dentro es su planta. Dónde está cada montaña lo pone el hilo del mapa
-- (`sitio` = nombre de la pieza o carpeta que la representa; nil = la zona de siempre).
-- El renacer, el Bloque de la Suerte y la Caja Fuerte solo miran `field` y `region`.
--   field  = zona de Config/Fields cuyas rocas, encargos y puerta usa la planta
--   region = región del mundo (REGIONES). El renacer llega al terminar cada región.
--   mina   = nombre de la montaña por fuera; name = nombre de la planta por dentro
local Plantas = {}

Plantas.REGIONES = {
	{ id = 1, name = "Bosque Pedrusco", first = 1, last = 4 },
	{ id = 2, name = "Valle de las Setas Gigantes", first = 5, last = 8 },
	{ id = 3, name = "Tierras de la Tormenta", first = 9, last = 12 },
}

Plantas.LIST = {
	{ id = 1, field = 1, region = 1, mina = "Monte Pedrusco", name = "Galería Pedrusca" },
	{ id = 2, field = 2, region = 1, mina = "Monte Seta", name = "Cueva de Setas" },
	{ id = 3, field = 3, region = 1, mina = "Cascada del Lago", name = "Gruta del Lago" },
	{ id = 4, field = 4, region = 1, mina = "Cantera del Roble", name = "Cantera Honda" },
	{ id = 5, field = 5, region = 2, mina = "Monte Cristal", name = "Cueva de Cristal" },
	{ id = 6, field = 6, region = 2, mina = "Mina del Candil", name = "Mina Abandonada" },
	{ id = 7, field = 7, region = 2, mina = "Pico Escarcha", name = "Gruta Helada" },
	{ id = 8, field = 8, region = 2, mina = "Volcán Burbujeante", name = "Cámara de Magma" },
	{ id = 9, field = 9, region = 3, mina = "Ruinas del Faraón", name = "Tumba del Faraón" },
	{ id = 10, field = 10, region = 3, mina = "Islas Colgantes", name = "Cielo Hueco" },
	{ id = 11, field = 11, region = 3, mina = "Fábrica Enterrada", name = "Fábrica Enterrada" },
	{ id = 12, field = 12, region = 3, mina = "Cumbre de la Tormenta", name = "Núcleo de la Tormenta" },
}

Plantas.byField = {}
for _, planta in Plantas.LIST do
	Plantas.byField[planta.field] = planta
end

-- Planta de una zona (o la más cercana si la zona no tiene planta propia).
function Plantas.ofField(fieldId)
	return Plantas.byField[fieldId] or Plantas.LIST[math.clamp(tonumber(fieldId) or 1, 1, #Plantas.LIST)]
end

function Plantas.name(fieldId)
	return Plantas.ofField(fieldId).name
end

-- Región de una planta (1 a #REGIONES).
function Plantas.regionOf(fieldId)
	return Plantas.ofField(fieldId).region
end

-- Última planta de cada región: lo que pide cada renacer (4, 8, 12).
function Plantas.regionEnds()
	local ends = {}
	for _, region in Plantas.REGIONES do
		table.insert(ends, region.last)
	end
	return ends
end

return Plantas
