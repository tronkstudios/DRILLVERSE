-- Vetas misteriosas: algunas rocas de las zonas salen con cristales cian y un "?". Al romperlas
-- dan un premio sorpresa. Se ganan solo jugando: no se venden ni se les puede subir la suerte.
--   coins   = monedas = potencia de la zona x coins (luego se aplica tu multiplicador)
--   tuercas = para subir robots.   tickets = vales de cápsula.
-- rarity usa los nombres y colores de Minerals.RARITY (1 común ... 5 legendario).
local Veins = {}

Veins.ENABLED = true
-- 19-12-2026 (josemi: «salen muchísimas»): de una veta cada 16 rocas a una cada 31. Los premios
-- no cambian: salen la mitad de veces y cada una vale lo mismo (del 6 % de las monedas al 3 %).
Veins.CHANCE = 0.025      -- parte de las rocas que salen con veta (1 de cada 40; antes 0,05 y antes 0,08)
Veins.FIRST_AT = 8        -- cuenta nueva: la primera sorpresa llega, como tarde, en esta roca
Veins.DRY_LIMIT = 60      -- rocas seguidas sin veta: la siguiente esconde una (antes 30)
Veins.PITY_RARE = 12      -- vetas seguidas sin raro o mejor: la siguiente lo es
Veins.PITY_LEGENDARY = 150-- vetas seguidas sin legendario: la siguiente lo es
Veins.COLOR = Color3.fromRGB(52, 217, 255)

Veins.PRIZES = {
	-- Pesos sobre 100 (antes 50/27/15/6/2). Una veta legendaria pasa de 1 de cada 50 a 1 de cada
	-- 200 vetas: con una veta cada 16 rocas, una cada 3.000 rocas largas (o la garantía de 150).
	{ rarity = 1, weight = 60,  coins = 8 },
	{ rarity = 2, weight = 26,  coins = 20 },
	{ rarity = 3, weight = 10,  coins = 45, tuercas = 5 },
	{ rarity = 4, weight = 3.5, coins = 110, tuercas = 12 },
	{ rarity = 5, weight = 0.5, coins = 300, tuercas = 20, tickets = 1 },
}

-- Tira un premio. state = { sinceR, sinceL }: se actualiza aquí (los seguros contra la mala suerte).
function Veins.roll(rng, state)
	local minimum = 1
	if state.sinceL + 1 >= Veins.PITY_LEGENDARY then
		minimum = 5
	elseif state.sinceR + 1 >= Veins.PITY_RARE then
		minimum = 3
	end
	local total = 0
	for _, prize in Veins.PRIZES do
		total += prize.rarity >= minimum and prize.weight or 0
	end
	local roll, chosen = rng:NextNumber(0, total), nil
	for _, prize in Veins.PRIZES do
		if prize.rarity >= minimum then
			chosen = prize
			roll -= prize.weight
			if roll <= 0 then
				break
			end
		end
	end
	state.sinceR = chosen.rarity >= 3 and 0 or state.sinceR + 1
	state.sinceL = chosen.rarity >= 5 and 0 or state.sinceL + 1
	return chosen
end

return Veins
