-- Economía del primer bucle y de la progresión con el código real (GameService, MissionService,
-- DataService, Formulas, Config/*). Ejecutar: py tests/luau/qa_correr.py economia
--   * 5 rocas comunes y UNA venta pagan el Taladro de mano, también con la peor suerte posible.
--   * El premio de Bujía por vender se cobra una vez, con reconexión y con dos jugadores.
--   * Vender antes de tiempo no deja al jugador atascado.
--   * Las maestrías de las zonas 11 y 12 se pueden abrir y hablar con ellos no falla.
--   * Presupuesto de premios al picar: cada cuánto salen el regalo, las vetas, los tesoros y el
--     Bloque de la Suerte, y cuánto valen (para que nadie los vuelva a subir sin darse cuenta).
local V = H.Vector3
local NEAR = V.new(78, 5, 8)

local function newPlayer(W, userId)
	local player, data = W.join({ userId = userId, position = NEAR })
	return player, data
end

-- Rompe una roca de la Pradera con el remoto real Drill (como lo pide el cliente).
local function mine(W, player, index)
	local rock = W.rock(player, { index = index or 1 })
	rock:SetAttribute("Starter", true)
	rock:SetAttribute("Temp", true)
	W.remotes.Drill.OnServerEvent:Fire(player, rock, false)
	H.run(0.5)
	return rock
end

local function sell(W, player)
	return W.request(player, "Sell")
end

H.case("5 Piedras (la roca común más barata) y una venta: llega para el Taladro de mano en 300 cuentas nuevas", function()
	local W = H.server({ realMissions = true })
	local Drills = W.require("shared/Config/Drills")
	local worst, worstSale = math.huge, math.huge
	for i = 1, 300 do
		local player, data = newPlayer(W, 7000 + i)
		for _ = 1, 5 do
			mine(W, player, 1)
		end
		H.eq(data.rocksBroken, 5, "rocas")
		H.eq(data.quests.Bujia.step, 2, "Bujía pide vender")
		local before = data.coins
		H.truthy(sell(W, player), "venta")
		worstSale = math.min(worstSale, data.coins - before)
		worst = math.min(worst, data.coins)
		H.truthy(data.coins >= Drills[2].price, "monedas tras la primera venta: " .. data.coins)
		H.truthy(W.request(player, "Drill"), "compra el Taladro de mano sin volver a picar")
		H.eq(data.drill, 2, "taladro")
		H.eq(data.quests.Bujia.step, 4, "Bujía pasa a «Abre el Bosque»")
		W.leave(player)
	end
	print(string.format("        peor caso: %d monedas tras la venta (venta + Bujía = %d); el taladro cuesta %d", worst, worstSale, Drills[2].price))
end)

H.case("peor suerte posible (las 15 tiradas «Mineral x1»): 15 Piedras + Bujía siguen llegando", function()
	local W = H.server({ realMissions = true })
	local Drops = W.require("shared/Config/Drops")
	local Drills = W.require("shared/Config/Drills")
	local real = Drops.roll
	local base = Drops.byId.ore1
	Drops.roll = function()
		return { base, base, base }
	end
	local player, data = newPlayer(W, 7400)
	for _ = 1, 5 do
		mine(W, player, 1)
	end
	H.eq(data.backpackCount, 15, "minerales")
	sell(W, player)
	Drops.roll = real
	H.truthy(data.coins >= Drills[2].price, "monedas " .. data.coins)
	H.truthy(W.request(player, "Drill"), "compra")
	print(string.format("        peor caso absoluto: %d monedas para un taladro de %d", data.coins + Drills[2].price, Drills[2].price))
end)

H.case("vende con 3 rocas (antes de tiempo): con las otras 2 y otra venta llega, sin más rocas", function()
	local W = H.server({ realMissions = true })
	local Drills = W.require("shared/Config/Drills")
	local player, data = newPlayer(W, 7500)
	for _ = 1, 3 do
		mine(W, player, 1)
	end
	sell(W, player)
	H.eq(data.quests.Bujia.step, 1, "la venta temprana no cuenta para Bujía")
	H.run(2)
	for _ = 1, 2 do
		mine(W, player, 1)
	end
	H.eq(data.quests.Bujia.step, 2, "Bujía pide vender")
	H.truthy(sell(W, player), "segunda venta")
	H.truthy(data.coins >= Drills[2].price, "monedas " .. data.coins)
	H.truthy(W.request(player, "Drill"), "compra")
end)

H.case("el premio de vender se cobra una vez: dos ventas, reconexión entre venta y compra", function()
	local backend = H.newBackend()
	local W = H.server({ realMissions = true, backend = backend, name = "Uno" })
	local Drills = W.require("shared/Config/Drills")
	local profile = { userId = 7600, position = NEAR }
	local player, data = W.join(profile)
	for _ = 1, 5 do
		mine(W, player, 1)
	end
	local before = data.coins
	sell(W, player)
	local first = data.coins - before
	H.run(2)
	mine(W, player, 1)
	before = data.coins
	sell(W, player)
	H.truthy(data.coins - before < first, "la segunda venta no repite el premio de Bujía")
	local coins = data.coins
	W.leave(player)
	W = H.server({ realMissions = true, backend = backend, name = "Dos" })
	player, data = W.join(profile)
	H.eq(data.coins, coins, "monedas tras reconectar")
	H.eq(data.quests.Bujia.step, 3, "Bujía sigue en «Compra el Taladro de mano»")
	H.truthy(W.request(player, "Drill"), "compra tras reconectar")
	H.eq(data.coins, coins - Drills[2].price, "cobra el precio exacto")
end)

H.case("dos jugadores a la vez: cada uno cobra su venta y su premio, sin tocar al otro", function()
	local W = H.server({ realMissions = true })
	local Drills = W.require("shared/Config/Drills")
	local a, da = newPlayer(W, 7701)
	local b, db = newPlayer(W, 7702)
	for _ = 1, 5 do
		mine(W, a, 1)
		mine(W, b, 1)
	end
	local ca, cb = db.coins, da.coins
	H.eq(ca, 0, "monedas de B antes")
	sell(W, a)
	H.eq(db.coins, ca, "vender A no toca a B")
	sell(W, b)
	H.truthy(da.coins >= Drills[2].price and db.coins >= Drills[2].price, "los dos llegan")
	H.truthy(W.request(a, "Drill") and W.request(b, "Drill"), "los dos compran")
	H.eq(da.quests.Bujia.step, 4, "A")
	H.eq(db.quests.Bujia.step, 4, "B")
end)

H.case("maestría de las zonas 11 y 12: se abre con la zona 12 y hablar no da error", function()
	local W = H.server({ realMissions = true })
	local Quests = W.require("shared/Config/Quests")
	local Fields = W.require("shared/Config/Fields")
	local player, data = newPlayer(W, 7800)
	for _, id in { "Chatarron", "Voltio" } do
		local npc = Quests.byId[id]
		data.zones = npc.place
		data.quests[id] = { step = 4, progress = 0 }
		local ok = pcall(W.Missions.talk, player, id)
		H.truthy(ok, id .. ": hablar en su zona")
		if npc.place < #Fields then
			H.eq(W.Missions.npcStatus(data, npc), "locked", id .. " cerrada hasta la zona 12")
		end
		data.zones = #Fields
		H.truthy(W.Missions.npcStatus(data, npc) ~= "locked", id .. ": abierta con la última zona")
		H.truthy(pcall(W.Missions.talk, player, id), id .. ": hablar con la última zona")
	end
end)

H.case("presupuesto de premios al picar: lo especial sale poco y no manda sobre la venta", function()
	local W = H.server({ realMissions = true })
	local Drops = W.require("shared/Config/Drops")
	local Veins = W.require("shared/Config/Veins")
	local Treasures = W.require("shared/Config/Treasures")
	local LuckyBlock = W.require("shared/Config/LuckyBlock")
	local Fields = W.require("shared/Config/Fields")
	-- Regalo de la franja: alguna de las tres tiradas desde Drops.GIFT_TIER. Entre 1 de cada 8 y 1 de cada 14 rocas.
	local special = 0
	for _, row in Drops.odds(0, false) do
		if row.entry.tier >= Drops.GIFT_TIER then
			special += row.chance
		end
	end
	local gift = 1 - (1 - special) ^ Drops.ROLLS
	H.truthy(gift <= 1 / 8 and gift >= 1 / 14, string.format("regalo: 1 de cada %.1f rocas", 1 / gift))
	-- La tabla de tiradas no ha cambiado: mismos minerales por roca que midió la economía.
	H.near(Drops.expectedOres(0, false), 3.588, 0.01, "minerales por roca")
	-- Vetas: una cada 28 rocas o más, contando la veta escondida del seguro.
	local every = (1 - (1 - Veins.CHANCE) ^ Veins.DRY_LIMIT) / Veins.CHANCE
	H.truthy(every >= 28, string.format("veta: 1 de cada %.1f rocas", every))
	H.truthy(Veins.FIRST_AT <= 10, "la primera sorpresa de una cuenta nueva sigue llegando pronto")
	-- Tesoros: uno cada 70 rocas o más, y entre todos menos de 1 x potencia por roca (antes 1,675).
	local chance, value = 0, 0
	for _, item in Treasures.LIST do
		chance += 1 / item.oneIn
		value += item.value / item.oneIn
	end
	H.truthy(chance <= 1 / 70, string.format("tesoro: 1 de cada %.0f rocas", 1 / chance))
	H.truthy(value <= 1, string.format("tesoros: %.2f x potencia por roca", value))
	-- Un mineral normal da 9,1 x potencia por roca: vetas y tesoros juntos, menos del 20 % de eso.
	local veins, weight = 0, 0
	for _, prize in Veins.PRIZES do
		veins += prize.coins * prize.weight
		weight += prize.weight
	end
	local field, ore, total = Fields[1], 0, 0
	for _, def in field.rocks do
		ore += def.value * def.weight
		total += def.weight
	end
	ore = ore / total / field.requiredPower * Drops.expectedOres(0, false)
	local extra = veins / weight / every + value
	H.truthy(extra / ore < 0.2, string.format("vetas y tesoros: %.0f %% de lo que da el mineral", extra / ore * 100))
	-- Bloque de la Suerte: nunca más de 1 de cada 190 rocas y los premios de tiempo no se acumulan.
	for floor = 1, #Fields do
		H.truthy(LuckyBlock.oneIn(floor, 1) >= 190, "bloque en la planta " .. floor)
	end
	local longest = 0
	for _, prize in LuckyBlock.PRIZES do
		longest = math.max(longest, prize.seconds or 0)
	end
	H.eq(LuckyBlock.MAX_BOOST, longest, "un premio de tiempo no pasa de lo que dura el más largo")
end)

H.finish("Economía")
