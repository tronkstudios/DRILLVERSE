-- Tesoros: el factor suerte de picar. Cada roca que rompes tú en las zonas puede esconder uno.
-- Se guarda en la mochila sin ocupar sitio y se vende en los puestos de VENDER.
--   oneIn  = probabilidad real por roca: 1 de cada oneIn. Es la misma para todos y se enseña tal
--            cual en el panel de Tesoros. No se vende suerte ni tiradas.
--   value  = monedas = potencia de la zona x value (al vender se aplica tu multiplicador).
--   rarity = 2 poco común, 3 raro, 4 épico, 5 legendario, 6 mítico (Minerals.RARITY).
--   shape, ore, color, stone = su figura 3D (MineralModels).
local RGB = Color3.fromRGB
local Treasures = {}

Treasures.LIST = {
	{ id = "Engranaje antiguo", rarity = 2, oneIn = 25, value = 15, shape = "slab", ore = "rings", color = RGB(205, 140, 70), stone = RGB(96, 100, 116),
		text = "De una máquina que ya nadie recuerda." },
	{ id = "Reloj de minero", rarity = 3, oneIn = 100, value = 60, shape = "stack", ore = "blocks", color = RGB(90, 170, 255), stone = RGB(120, 92, 66),
		text = "Sigue dando la hora. La de hace cien años." },
	{ id = "Fósil de dragón", rarity = 4, oneIn = 400, value = 240, shape = "arch", ore = "shards", color = RGB(190, 110, 255), stone = RGB(226, 214, 190),
		text = "Un colmillo más grande que tu casco." },
	{ id = "Corona enterrada", rarity = 5, oneIn = 1500, value = 1200, shape = "geode", ore = "rings", color = RGB(255, 200, 40), stone = RGB(120, 40, 60), rare = true,
		text = "El rey de la mina la perdió picando." },
	{ id = "Estrella enterrada", rarity = 6, oneIn = 10000, value = 10000, shape = "cluster", ore = "shards", color = RGB(255, 90, 160), stone = RGB(40, 30, 70), rare = true,
		text = "Cayó del cielo y esperaba a que la encontraras tú." },
}

-- Seguro contra la mala suerte: rocas seguidas sin un tesoro de esa rareza o mejor. Al llegar,
-- la siguiente roca lo trae. Los contadores se guardan con la partida.
Treasures.PITY = {
	{ key = "rare", rarity = 3, rocks = 150 },
	{ key = "legend", rarity = 5, rocks = 2500 },
}
Treasures.ANNOUNCE = 5 -- desde esta rareza se entera todo el servidor

Treasures.byId = {}
for _, item in Treasures.LIST do
	Treasures.byId[item.id] = item
end

-- Una roca. state = { rare, legend }: se actualiza aquí. Devuelve el tesoro o nil.
-- Los tramos no se solapan: cada tesoro sale exactamente 1 de cada oneIn rocas (más el seguro).
function Treasures.roll(rng, state)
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
