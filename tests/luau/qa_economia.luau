-- Economía del primer bucle y de la progresión con el código real (GameService, MissionService,
-- DataService, Formulas, Config/*). Ejecutar: py tests/luau/qa_correr.py economia
--   * 5 rocas comunes y UNA venta pagan el Taladro de mano, también con la peor suerte posible.
--   * El premio de Bujía por vender se cobra una vez, con reconexión y con dos jugadores.
--   * Vender antes de tiempo no deja al jugador atascado.
--   * Las maestrías de las zonas 11 y 12 se pueden abrir y hablar con ellos no falla.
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

H.finish("Economía")
