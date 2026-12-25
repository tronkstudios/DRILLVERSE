-- Tesoros: el factor suerte de picar. Cada roca que rompes tú en las zonas puede esconder uno.
-- Se guarda en la mochila sin ocupar sitio y se vende en los puestos de VENDER.
--   oneIn  = probabilidad real por roca: 1 de cada oneIn. Es la misma para todos y se enseña tal
--            cual en el panel de Tesoros. No se vende suerte ni tiradas.
--   value  = monedas = potencia de la zona x value (al vender se aplica tu multiplicador).
--   rarity = 2 poco común, 3 raro, 4 épico, 5 legendario, 6 mítico (Minerals.RARITY).
--   shape, ore, color, stone = su figura 3D (MineralModels).
--
-- REEQUILIBRADO (17-12-2026). Antes: 1 de cada 25, 100, 400, 1.500 y 10.000 rocas, con valores de
-- 15 a 10.000 x potencia. Una Corona en la zona 3 pagaba tres taladros y una Estrella saltaba
-- media progresión. Ahora los tesoros son más raros y su valor se mide en tiempo de juego
-- (un jugador medio gana unas 1,7 x potencia de la zona por segundo):
--   Engranaje  1/40      15  (unos 9 s)        Reloj   1/200    80  (unos 45 s)
--   Fósil      1/1.000  400  (unos 4 min)      Corona  1/5.000  1.500 (unos 15 min)
--   Estrella   1/25.000 5.000 (unos 50 min: como mucho, un taladro de golpe)
-- La suerte sigue adelantando a quien la tiene, pero ya no se salta zonas enteras.
--
-- MÁS RAROS (19-12-2026, josemi: «salen muchísimas y dan bastantes ventajas»). Salía un tesoro
-- cada 32 rocas y entre todos daban el 8-11 % de las monedas. Ahora, uno cada 79 rocas y el 4-5 %:
--   Engranaje  1/100      20  (antes 1/40 y 15)      Reloj   1/500    100  (antes 1/200 y 80)
--   Fósil      1/2.500   400  (antes 1/1.000)        Corona  1/10.000 1.500 (antes 1/5.000)
--   Estrella   1/25.000 5.000 (igual)
-- Seguros: 600 rocas sin Reloj o mejor (antes 300) y 12.000 sin Corona o mejor (antes 8.000).
-- Los tesoros que ya están en una mochila guardada conservan su valor: no se toca ningún saldo.
local RGB = Color3.fromRGB
local Treasures = {}

-- RETIRADOS (25-12-2026, josemi: «el jugador quiere fuera esa recompensa y su aviso, conservando objetos y
-- valor ganado»). Con ON = false ninguna roca trae tesoros: ni sorteo, ni tarjeta, ni aviso a los demás.
-- La tabla se queda porque los que ya se ganaron se siguen viendo en la mochila y se venden por lo mismo.
Treasures.ON = false

Treasures.LIST = {
	{ id = "Engranaje antiguo", rarity = 2, oneIn = 100, value = 20, shape = "slab", ore = "rings", color = RGB(205, 140, 70), stone = RGB(96, 100, 116),
		text = "De una máquina que ya nadie recuerda." },
	{ id = "Reloj de minero", rarity = 3, oneIn = 500, value = 100, shape = "stack", ore = "blocks", color = RGB(90, 170, 255), stone = RGB(120, 92, 66),
		text = "Sigue dando la hora. La de hace cien años." },
	{ id = "Fósil de dragón", rarity = 4, oneIn = 2500, value = 400, shape = "arch", ore = "shards", color = RGB(190, 110, 255), stone = RGB(226, 214, 190),
		text = "Un colmillo más grande que tu casco." },
	{ id = "Corona enterrada", rarity = 5, oneIn = 10000, value = 1500, shape = "geode", ore = "rings", color = RGB(255, 200, 40), stone = RGB(120, 40, 60), rare = true,
		text = "El rey de la mina la perdió picando." },
	{ id = "Estrella enterrada", rarity = 6, oneIn = 25000, value = 5000, shape = "cluster", ore = "shards", color = RGB(255, 90, 160), stone = RGB(40, 30, 70), rare = true,
		text = "Cayó del cielo y esperaba a que la encontraras tú." },
}

-- Seguro contra la mala suerte: rocas seguidas sin un tesoro de esa rareza o mejor. Al llegar,
-- la siguiente roca lo trae. Los contadores se guardan con la partida.
Treasures.PITY = {
	{ key = "rare", rarity = 3, rocks = 600 },
	{ key = "legend", rarity = 5, rocks = 12000 },
}
Treasures.ANNOUNCE = 5 -- desde esta rareza se entera todo el servidor

Treasures.byId = {}
for _, item in Treasures.LIST do
	Treasures.byId[item.id] = item
end

-- Una roca. state = { rare, legend }: se actualiza aquí. Devuelve el tesoro o nil.
-- Los tramos no se solapan: cada tesoro sale exactamente 1 de cada oneIn rocas (más el seguro).
function Treasures.roll(rng, state)
	if not Treasures.ON then
		return nil -- los contadores del seguro tampoco se tocan
	end
	local found
	local r, edge = rng:NextNumber(), 0
	for i = #Treasures.LIST, 1, -1 do
		edge += 1 / Treasures.LIST[i].oneIn
		if r < edge then
			found = Treasures.LIST[i]
			break
		end
	end
	for _, pity in Treasures.PITY do
		state[pity.key] = (state[pity.key] or 0) + 1
		if state[pity.key] >= pity.rocks and (not found or found.rarity < pity.rarity) then
			for _, item in Treasures.LIST do
				if item.rarity == pity.rarity then
					found = item
				end
			end
		end
	end
	for _, pity in Treasures.PITY do
		if found and found.rarity >= pity.rarity then
			state[pity.key] = 0
		end
	end
	return found
end

return Treasures
