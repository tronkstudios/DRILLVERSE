-- Cápsulas de robotillos (gacha).
-- Cada región tiene su máquina. Una tirada cuesta monedas (o un vale de cápsula) y da
-- un robotillo de esa cápsula: primero se sortea la rareza y luego uno de esa rareza.
--
-- NORMAS DE ROBLOX (objetos aleatorios de pago): los vales se pueden comprar con Robux,
-- así que la máquina SIEMPRE enseña todas las rarezas con su % exacto antes de tirar,
-- y esos % cambian en vivo con tu suerte. A los jugadores de países con restricción
-- (PolicyService.ArePaidRandomItemsRestricted) no se les venden vales ni pociones.
-- No vender nunca monedas por Robux: las tiradas con monedas pasarían a ser de pago.
local Gacha = {}

-- % de cada rareza con suerte x1. Suman 100.
Gacha.ODDS = { C = 50, PC = 30, R = 14, E = 4.9, L = 1, M = 0.1 }
Gacha.ORDER = { "C", "PC", "R", "E", "L", "M" }
-- La suerte multiplica estas rarezas (y las mutaciones); lo que suben se quita de las comunes.
Gacha.LUCKY = { E = true, L = true, M = true }

-- Garantías: épico o mejor cada 50 tiradas sin ninguno; legendario a las 400 sin ninguno.
Gacha.PITY = { E = 50, L = 400 }

-- Precio = precio del taladro de tu zona más alta dentro de la región x PRICE + PRICE_BASE.
Gacha.PRICE = 0.3
Gacha.PRICE_BASE = 30
Gacha.MULTI = { 1, 3, 10 } -- tiradas de golpe (x3 pide el pase "Abrir x3")

Gacha.CAPSULES = {
	{ id = 1, name = "Cápsula Superficie", firstZone = 1, lastZone = 4, color = Color3.fromRGB(110, 200, 90) },
	{ id = 2, name = "Cápsula Subsuelo", firstZone = 5, lastZone = 8, color = Color3.fromRGB(170, 110, 255) },
	{ id = 3, name = "Cápsula Alturas", firstZone = 9, lastZone = 12, color = Color3.fromRGB(90, 190, 255) },
}

-- Suerte: se multiplican entre sí. La máquina enseña el desglose.
Gacha.LUCK = {
	potion = 2,        -- poción de suerte activa
	pass = 1.5,        -- pase "Suerte permanente"
	club = 1.1,        -- suscripción Club del Taladro
	dexStep = 0.01,    -- +1 % por cada 10 entradas del Robodéx
}
Gacha.LUCK_CAP = 8 -- por si se juntan todas

Gacha.XP_PER_ROLL = 4
Gacha.DAILY_HOURS = 20 -- cápsula gratis cada 20 horas
Gacha.PLAYTIME_MINUTES = 30 -- y un vale por cada 30 minutos jugados

-- Robodéx: cada DEX_STEP entradas nuevas hay premio.
Gacha.DEX_STEP = 10
function Gacha.dexReward(milestone)
	if milestone % 4 == 0 then
		return { slot = 1, tuercas = 50 * milestone }
	end
	return { tuercas = 40 * milestone, tickets = milestone % 2 == 0 and 2 or 1 }
end

-- Tabla de % reales con una suerte dada. Siempre suma 100.
function Gacha.odds(luck)
	luck = math.clamp(luck or 1, 1, Gacha.LUCK_CAP)
	local odds, lucky = {}, 0
	for key, base in Gacha.ODDS do
		if Gacha.LUCKY[key] then
			odds[key] = base * luck
			lucky += odds[key]
		end
	end
	if lucky > 90 then -- no dejar nunca a cero las normales
		for key in Gacha.LUCKY do
			odds[key] = odds[key] * 90 / lucky
		end
		lucky = 90
	end
	local normal = 0
	for key, base in Gacha.ODDS do
		if not Gacha.LUCKY[key] then
			normal += base
		end
	end
	for key, base in Gacha.ODDS do
		if not Gacha.LUCKY[key] then
			odds[key] = base * (100 - lucky) / normal
		end
	end
	return odds
end

function Gacha.capsule(id)
	return Gacha.CAPSULES[id]
end

return Gacha
