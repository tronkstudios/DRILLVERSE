-- La colección (josemi, 25-12-2026): qué piezas hay, cómo se consigue cada una y cuánto falta.
--   * Cada mineral de las 12 zonas tiene tres muestras: normal, honda (picada desde la capa 4 de su mina)
--     y brillante. Y cada zona guarda una muestra única, ligada a lo especial de esa zona.
--   * Es solo para mirar y lucir: ni monedas, ni suerte, ni ventajas. Por eso puede durar para siempre.
--   * Los tesoros van aparte: se pueden lucir si ya se encontraron, pero no suman piezas.
-- Aquí solo hay datos y cuentas; lo usan igual el servidor (ColeccionService) y la ventana (ColeccionPanel).
-- c = lo guardado: { muestras = { [mineral o muestra] = bits }, retos = { ["zona"] = veces } }.
local Drops = require(script.Parent.Drops)
local Fields = require(script.Parent.Fields)
local Niveles = require(script.Parent.Niveles)
local Treasures = require(script.Parent.Treasures)

local RGB = Color3.fromRGB
local Coleccion = {}

-- Los bits se guardan con la partida: se pueden añadir más, nunca cambiar estos.
Coleccion.VARIANTES = {
	{ id = "normal", bit = 1, nombre = "Normal" },
	{ id = "honda", bit = 2, nombre = "Honda" },
	{ id = "brillante", bit = 4, nombre = "Brillante" },
}
Coleccion.HONDA = 4 -- capa de la mina desde la que un mineral cuenta como «honda»

-- La muestra única de cada zona. meta = veces que hay que hacer lo especial de la zona (lo mismo que ya
-- cuentan sus encargos: MissionService.progress con "mechanic"). haz = qué hay que hacer. corto = nombre de tarjeta.
Coleccion.MUESTRAS = {
	{ id = "Trébol de piedra", corto = "Trébol", meta = 8, haz = "Rompe la roca marcada", texto = "Cuatro hojas que no se marchitan nunca.", color = RGB(108, 214, 92) },
	{ id = "Seta fósil", corto = "Seta fósil", meta = 12, haz = "Rompe las mini rocas de las esporas", texto = "Lleva aquí más tiempo que el bosque.", color = RGB(255, 132, 128) },
	{ id = "Amonita", corto = "Amonita", meta = 8, haz = "Coge perlas cuando suba la marea", texto = "Un caracol de mar que se quedó dormido.", color = RGB(255, 196, 142) },
	{ id = "Huella de dinosaurio", corto = "Huella", meta = 10, haz = "Explota rocas con dinamita", texto = "Pasó por aquí y no se limpió los pies.", color = RGB(222, 186, 132) },
	{ id = "Geoda gemela", corto = "Geoda gemela", meta = 45, haz = "Dale a la gema brillante de las rocas", texto = "Por fuera, una patata. Por dentro, una fiesta.", color = RGB(190, 112, 255) },
	{ id = "Farol de minero", corto = "Farol", meta = 8, haz = "Toca la vagoneta cargada", texto = "Se apagó hace cien años. O eso parece.", color = RGB(255, 188, 72) },
	{ id = "Colmillo de mamut", corto = "Colmillo", meta = 40, haz = "Rompe el hielo de las rocas", texto = "El mamut no ha venido a reclamarlo.", color = RGB(248, 236, 206) },
	{ id = "Lágrima de volcán", corto = "Lágrima", meta = 18, haz = "Coge el mineral de los géiseres", texto = "Hasta los volcanes se emocionan.", color = RGB(255, 112, 46) },
	{ id = "Rosa del desierto", corto = "Rosa", meta = 15, haz = "Rompe rocas en plena tormenta de arena", texto = "No es una flor. Es arena con paciencia.", color = RGB(240, 184, 128) },
	{ id = "Trozo de meteorito", corto = "Meteorito", meta = 2, haz = "Ayuda a romper la roca gigante", texto = "Vino de muy lejos y aterrizó aquí.", color = RGB(255, 150, 210) },
	{ id = "Tuerca trilliza", corto = "Tuerca", meta = 8, haz = "Rompe tres rocas seguidas del mismo mineral", texto = "Tres tuercas que nadie ha podido separar.", color = RGB(126, 226, 150) },
	{ id = "Fulgurita", corto = "Fulgurita", meta = 12, haz = "Rompe las rocas cargadas por los rayos", texto = "Un rayo tocó la arena y la hizo cristal.", color = RGB(255, 232, 92) },
}

Coleccion.POR_ZONA = 5 * #Coleccion.VARIANTES + 1
Coleccion.TOTAL = #Fields * Coleccion.POR_ZONA

-- Base de la urna de la vitrina: mejora con las piezas que tienes. Solo es aspecto.
Coleccion.PEANAS = {
	{ desde = 0, nombre = "Madera", color = RGB(150, 98, 58) },
	{ desde = 16, nombre = "Cobre", color = RGB(226, 124, 70) },
	{ desde = 45, nombre = "Plata", color = RGB(206, 218, 232) },
	{ desde = 85, nombre = "Oro", color = RGB(255, 198, 48) },
	{ desde = 135, nombre = "Cristal", color = RGB(120, 226, 255) },
	{ desde = Coleccion.TOTAL, nombre = "Estrella", color = RGB(255, 116, 190) },
}

Coleccion.bit = {} -- [variante] = bit
for _, variante in Coleccion.VARIANTES do
	Coleccion.bit[variante.id] = variante.bit
end
local TODAS = 7

-- [id] = { zona, indice }: indice es su rareza en la zona (1 común ... 5 legendario); en las únicas, nil.
Coleccion.pieza = {}
for zona, field in Fields do
	for indice, rock in field.rocks do
		Coleccion.pieza[rock.id] = { zona = zona, indice = indice, def = rock }
	end
	local muestra = Coleccion.MUESTRAS[zona]
	if muestra then
		Coleccion.pieza[muestra.id] = { zona = zona, unica = muestra }
	end
end

------------------------------------------------------------------ CUENTAS
-- Bits válidos de una pieza: lo que no se entienda cuenta como «no la tiene».
local function bitsDe(c, id: string): number
	local pieza = Coleccion.pieza[id]
	local bits = type(c) == "table" and type(c.muestras) == "table" and c.muestras[id]
	if not pieza or type(bits) ~= "number" or bits ~= bits or bits < 1 or bits > TODAS then
		return 0
	end
	return bit32.band(math.floor(bits), if pieza.unica then 1 else TODAS)
end
Coleccion.bits = bitsDe

function Coleccion.tiene(c, id: string, variante: string?): boolean
	local bit = if variante then Coleccion.bit[variante] else TODAS
	return bit ~= nil and bit32.band(bitsDe(c, id), bit) ~= 0
end

-- Veces hechas para la muestra única de una zona, sin pasar de la meta.
function Coleccion.reto(c, zona: number): number
	local muestra = Coleccion.MUESTRAS[zona]
	local n = type(c) == "table" and type(c.retos) == "table" and c.retos[tostring(zona)]
	if not muestra or type(n) ~= "number" or n ~= n then
		return 0
	end
	return math.clamp(math.floor(n), 0, muestra.meta)
end

-- Piezas que tiene y piezas que hay, en una zona o en total.
function Coleccion.cuenta(c, zona: number?): (number, number)
	local n = 0
	for i = zona or 1, zona or #Fields do
		for _, rock in Fields[i].rocks do
			local bits = bitsDe(c, rock.id)
			n += bit32.band(bits, 1) + bit32.band(bit32.rshift(bits, 1), 1) + bit32.band(bit32.rshift(bits, 2), 1)
		end
		n += bitsDe(c, Coleccion.MUESTRAS[i].id)
	end
	return n, if zona then Coleccion.POR_ZONA else Coleccion.TOTAL
end

function Coleccion.peana(piezas: number): number
	local mejor = 1
	for i, peana in Coleccion.PEANAS do
		if piezas >= peana.desde then
			mejor = i
		end
	end
	return mejor
end

------------------------------------------------------------------ PISTAS
-- Capa de la mina donde más sale ese mineral y cuántas de cada 100 rocas son suyas (Config/Niveles).
function Coleccion.mejorNivel(indice: number, variante: string?): (number, number)
	local desde = if variante == "honda" then Coleccion.HONDA else 1
	local nivel, cien = desde, 0
	for n = desde, Niveles.MAX do
		local peso = Niveles.LISTA[n].pesos[indice]
		if peso > cien then
			nivel, cien = n, peso
		end
	end
	return nivel, cien
end

-- Rocas que cuesta de media, contando las filas que hay que bajar. Solo sirve para ordenar qué buscar.
local function rocas(indice: number, variante: string): number
	local mejor = math.huge
	local bajar = 0
	for n = 1, Niveles.MAX do
		if n >= (if variante == "honda" then Coleccion.HONDA else 1) then
			mejor = math.min(mejor, bajar + 100 / Niveles.LISTA[n].pesos[indice])
		end
		bajar += Niveles.LISTA[n].rocas
	end
	return if variante == "brillante" then mejor * Drops.TOTAL / (Drops.byId.shiny.weight * Drops.ROLLS) else mejor
end
local ROCAS_POR_VEZ = 6 -- a ojo: rocas que se pican entre una vez y la siguiente de lo especial de la zona

-- Qué conviene buscar ahora: lo que menos cuesta entre las zonas abiertas, y antes donde ya estás.
-- Devuelve { zona, id, variante } o nil si no falta nada.
function Coleccion.siguiente(c, zonas: number, aqui: number?)
	local mejor, coste = nil, math.huge
	local function prueba(zona, id, variante, n)
		n *= if zona == aqui then 1 else 2
		if n < coste then
			mejor, coste = { zona = zona, id = id, variante = variante }, n
		end
	end
	for zona = 1, math.clamp(zonas, 1, #Fields) do
		for indice, rock in Fields[zona].rocks do
			for _, variante in Coleccion.VARIANTES do
				if not Coleccion.tiene(c, rock.id, variante.id) then
					prueba(zona, rock.id, variante.id, rocas(indice, variante.id))
				end
			end
		end
		local muestra = Coleccion.MUESTRAS[zona]
		if not Coleccion.tiene(c, muestra.id) then
			prueba(zona, muestra.id, "normal", (muestra.meta - Coleccion.reto(c, zona)) * ROCAS_POR_VEZ)
		end
	end
	return mejor
end

------------------------------------------------------------------ LUCIR
-- Rareza de una pieza con los colores de Minerals.RARITY. Las únicas van como legendarias.
function Coleccion.rareza(id: string): number
	local pieza = Coleccion.pieza[id]
	if pieza then
		return pieza.indice or 5
	end
	local tesoro = Treasures.byId[id]
	return tesoro and tesoro.rarity or 1
end

-- ¿Puede lucir esto? found = data.luck.found (tesoros que ha encontrado).
function Coleccion.puedeLucir(c, found, id: any, variante: any): boolean
	if type(id) ~= "string" or type(variante) ~= "string" then
		return false
	end
	if Treasures.byId[id] then
		local n = type(found) == "table" and found[id]
		return variante == "normal" and type(n) == "number" and n > 0
	end
	return Coleccion.bit[variante] ~= nil and Coleccion.tiene(c, id, variante)
end

return Coleccion
