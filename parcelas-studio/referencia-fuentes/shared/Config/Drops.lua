-- Recompensas al romper una roca: SIEMPRE tres tiradas independientes (Drops.ROLLS).
-- Cada tirada sale de la misma tabla y da algo del mineral de esa roca; lo raro es raro de verdad.
-- Todo se decide en el servidor (GameService.collect); el cliente solo enseña las tres (DropsController).
--
-- Cómo leer la tabla: weight = partes de 10.000 con suerte 0. La fila «base» se queda con lo
-- que sobre, así la tabla SIEMPRE suma el 100 % (Drops.odds lo comprueba y lo devuelve ya en %).
--   kind  ore     = minerales normales de la roca (amount unidades a la mochila)
--         shiny   = un mineral brillante (vale x5 al venderlo)
--         tuercas = tuercas para subir robots        ticket = vale de cápsula
--   tier  = rareza de la TIRADA (1 común ... 5 legendaria): color y efecto de la tarjeta
--   lucky = la mejora Suerte y los robots buscadores suben su probabilidad (ver Formulas.dropLuck)
--   zoneOnly = no sale en la mina privada (allí pican sobre todo los robots)
--
-- Frecuencias con suerte 0 (por roca = alguna de las 3 tiradas):
--   Mineral x1   85,53 % por tirada                 Doble x2      11 %   -> 1 de cada 3 rocas
--   Veta rica x4  3 %    -> 1 de cada 11 rocas      Brillante     0,40 % -> 1 de cada 84 rocas
--   Tuercas       0,06 % -> 1 de cada 556 rocas     Vale cápsula  0,01 % -> 1 de cada 3.334 rocas
-- Antes: de 3 a 5 minerales iguales por roca y un 1 % de brillante por mineral (un 4 % por
-- roca). El valor medio de una roca queda casi igual (3,6 minerales frente a 4,2): lo que
-- cambia es que lo excepcional pasa de «cada 25 rocas» a «cada 84» o mucho más.
--
-- REGALO (19-12-2026, josemi: «salen muchísimas»). La tabla no cambia (misma economía). Lo que
-- cambia es cuándo se celebra: el regalo de la franja salía con cualquier «Doble», en 1 de cada
-- 2,7 rocas. Ahora sale desde Drops.GIFT_TIER (3 = «Veta rica» x4, brillante, tuercas o vale):
-- 1 de cada 10 rocas. Las tres tarjetas se siguen viendo en cada roca; el Doble ya no hace fiesta.
local Drops = {}

Drops.ROLLS = 3
Drops.GIFT_TIER = 3 -- rareza de tirada desde la que se abre el regalo (DropsController)
Drops.TOTAL = 10000

Drops.TABLE = {
	{ id = "ore1",   kind = "ore",     amount = 1, tier = 1, name = "Mineral",          base = true },
	{ id = "ore2",   kind = "ore",     amount = 2, tier = 2, name = "Doble",            weight = 1100 },
	{ id = "ore4",   kind = "ore",     amount = 4, tier = 3, name = "Veta rica",        weight = 300 },
	{ id = "shiny",  kind = "shiny",   amount = 1, tier = 4, name = "Brillante",        weight = 40, lucky = true },
	{ id = "nuts",   kind = "tuercas", amount = 3, tier = 4, name = "Tuercas",          weight = 6,  zoneOnly = true },
	{ id = "ticket", kind = "ticket",  amount = 1, tier = 5, name = "Vale de cápsula",  weight = 1,  zoneOnly = true },
}

Drops.TIER_NAMES = { "Común", "Poco común", "Raro", "Épico", "Legendario" }

-- La suerte no puede pasar de aquí: +3 puntos de % sobre cada fila «lucky» (x8,5 en brillantes).
Drops.MAX_LUCK = 0.03

Drops.byId = {}
for _, entry in Drops.TABLE do
	Drops.byId[entry.id] = entry
end

-- Tabla efectiva: { { entry = fila, chance = probabilidad de 0 a 1 }, ... }. Suma exactamente 1.
--   luck = puntos extra (0,004 = +0,4 puntos de %) que se suman a cada fila «lucky».
--   inMine = roca de la mina privada: las filas zoneOnly no salen y su parte vuelve a la base.
function Drops.odds(luck, inMine)
	luck = math.clamp(tonumber(luck) or 0, 0, Drops.MAX_LUCK)
	local list, used, baseRow = {}, 0, nil
	for _, entry in Drops.TABLE do
		if entry.base then
			baseRow = { entry = entry, chance = 0 }
			table.insert(list, baseRow)
		elseif not (inMine and entry.zoneOnly) then
			local chance = entry.weight / Drops.TOTAL + (entry.lucky and luck or 0)
			used += chance
			table.insert(list, { entry = entry, chance = chance })
		end
	end
	assert(baseRow, "Drops.TABLE necesita una fila base")
	assert(used < 1, "Drops.TABLE: las filas raras suman más del 100 %")
	baseRow.chance = 1 - used
	return list
end

-- Una tirada. roll = número de 0 a 1 (lo da el servidor). Devuelve la fila que toca.
function Drops.pick(odds, roll)
	local acc = 0
	for _, row in odds do
		acc += row.chance
		if roll < acc then
			return row.entry
		end
	end
	return odds[1].entry -- por redondeo: la base
end

-- Las tres tiradas de una roca. random() -> número de 0 a 1. Devuelve una lista de Drops.ROLLS filas.
local common = Drops.odds(0, false)
local private = Drops.odds(0, true)
function Drops.roll(random, luck, inMine)
	local odds = if luck == 0 then (if inMine then private else common) else Drops.odds(luck, inMine)
	local results = table.create(Drops.ROLLS)
	for i = 1, Drops.ROLLS do
		results[i] = Drops.pick(odds, random())
	end
	return results
end

-- Minerales normales que da de media una roca (para el simulador y los textos).
function Drops.expectedOres(luck, inMine)
	local total = 0
	for _, row in Drops.odds(luck, inMine) do
		if row.entry.kind == "ore" then
			total += row.chance * row.entry.amount
		end
	end
	return total * Drops.ROLLS
end

-- Se reserva sitio para brillantes de esta misma roca sin cambiar el orden de las cartas.
function Drops.shinySlots(rolls, free)
	local reserved = 0
	for _, entry in rolls do
		if entry.kind == "shiny" then
			reserved += entry.amount
		end
	end
	return math.min(reserved, math.max(free, 0))
end

return Drops
