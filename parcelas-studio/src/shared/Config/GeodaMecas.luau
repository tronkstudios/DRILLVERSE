-- MECAS DE GEODA: los mecas de combate que, muy de vez en cuando, revientan la roca desde dentro.
-- Son ocho variantes con id propio de los mecas del hangar (Mecha/MechaConfig): la silueta de su base con otro
-- esmalte, hombros de cristal y estrella dorada. NO suben MecaNivel ni regalan ningún escalón del hangar: al
-- picar rinden como el mejor meca que tengas (o como el primero, si no tienes ninguno). Lo aplica Mecas.
-- Se guardan en data.geodas.mecas = { [id] = true }. Cada uno sale una sola vez.
--   GeodaMecas.LISTA, GeodaMecas.porId[id]
--   GeodaMecas.def(id)               -> definición para MecaModelos.construir (o MechaModels.mecha)
--   GeodaMecas.tiene(data, id)       -> ¿es suyo?
--   GeodaMecas.quedan(data, colección) -> ids que aún no tiene, cuántos hay en esa colección
--   GeodaMecas.texto(data)           -> "geo_granate,geo_rubi" (para el atributo MecasGeoda)
local GeodaMecas = {}

local RGB = Color3.fromRGB
local ORO, CIAN = RGB(245, 190, 60), RGB(90, 240, 255)

GeodaMecas.LISTA = {
	{ id = "geo_granate", nombre = "Puño Granate", base = 1, coleccion = 1, main = RGB(200, 30, 50), accent = ORO, glow = CIAN },
	{ id = "geo_cobalto", nombre = "Casco Cobalto", base = 2, coleccion = 1, main = RGB(35, 80, 205), accent = ORO, glow = CIAN },
	{ id = "geo_ambar", nombre = "Broca Ámbar", base = 3, coleccion = 1, main = RGB(245, 165, 40), accent = RGB(35, 60, 150), glow = RGB(255, 240, 150) },
	{ id = "geo_amatista", nombre = "Titán Amatista", base = 4, coleccion = 2, main = RGB(125, 60, 210), accent = ORO, glow = RGB(255, 130, 240) },
	{ id = "geo_obsidiana", nombre = "Ala Obsidiana", base = 5, coleccion = 2, main = RGB(35, 32, 60), accent = RGB(230, 50, 60), glow = RGB(255, 200, 70) },
	{ id = "geo_zafiro", nombre = "Cometa Zafiro", base = 6, coleccion = 3, main = RGB(25, 120, 255), accent = RGB(250, 250, 255), glow = CIAN },
	{ id = "geo_rubi", nombre = "Corona Rubí", base = 7, coleccion = 3, main = RGB(225, 20, 60), accent = ORO, glow = RGB(255, 225, 140) },
	{ id = "geo_diamante", nombre = "Espiral Diamante", base = 8, coleccion = 3, main = RGB(225, 245, 255), accent = RGB(40, 80, 220), glow = RGB(255, 215, 90) },
}

GeodaMecas.porId = {}
for orden, meca in GeodaMecas.LISTA do
	meca.orden = orden
	GeodaMecas.porId[meca.id] = meca
end

local function suyos(data)
	local mia = type(data) == "table" and data.geodas
	return type(mia) == "table" and type(mia.mecas) == "table" and mia.mecas or {}
end

function GeodaMecas.def(id)
	local meca = GeodaMecas.porId[id]
	if not meca then
		return nil
	end
	local def = table.clone(require(script.Parent.Parent.Mecha.MechaConfig).Mechas[meca.base])
	def.id, def.base, def.geoda = meca.id, meca.base, true
	def.name, def.nombre = meca.nombre, meca.nombre
	def.main, def.accent, def.glow = meca.main, meca.accent, meca.glow
	return def
end

function GeodaMecas.tiene(data, id)
	return suyos(data)[id] == true
end

function GeodaMecas.quedan(data, coleccion)
	local mios, lista, total = suyos(data), {}, 0
	for _, meca in GeodaMecas.LISTA do
		if meca.coleccion == coleccion then
			total += 1
			if mios[meca.id] ~= true then
				table.insert(lista, meca.id)
			end
		end
	end
	return lista, total
end

function GeodaMecas.texto(data)
	local mios, lista = suyos(data), {}
	for _, meca in GeodaMecas.LISTA do
		if mios[meca.id] == true then
			table.insert(lista, meca.id)
		end
	end
	return table.concat(lista, ",")
end

return GeodaMecas
