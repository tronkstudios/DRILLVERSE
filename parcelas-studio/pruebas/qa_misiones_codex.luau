-- Lo que encontró Codex en las misiones (CODEX-QA-2512.md, 25-12), con el código real del servidor.
local V = H.Vector3

local function mundo(id)
	local w = H.server({ realMissions = true })
	local player, data = w.join({ userId = id, position = V.new(0, 5, 80) })
	return w, player, data, w.require("server/Services/MissionService")
end

local function rompe(w, player, starter, index)
	local rock = w.rock(player, { field = 1, index = index or 1, hp = 1 })
	if starter then
		rock:SetAttribute("Starter", true)
	end
	local def, value = w.GS.damageRock(rock, 50, player)
	w.GS.collect(player, w.DS.get(player), rock, def, value)
end

H.case("volver con 11 de 12 en Pradera y Setas abierta: sigue en 11 de 12 y la 12 paga", function()
	local w, player, data, MS = mundo(7301)
	data.zones = 2
	data.missions["1"] = { 11, 0, 0 }
	data.boardLevels["1"] = { 0, 0, 0 }
	MS.migrate(data)
	H.eq(data.boardLevels["1"][1], 0, "sigue en la primera meta")
	H.eq(data.missions["1"][1], 11, "con sus 11 rocas")
	local tuercas, coins = data.tuercas, data.coins
	rompe(w, player, false)
	H.eq(data.boardLevels["1"][1], 1, "la 12 cumple la meta")
	H.truthy(data.tuercas - tuercas >= 5, "y da sus tuercas: " .. (data.tuercas - tuercas))
	H.truthy(data.coins - coins >= 10, "y sus monedas: " .. (data.coins - coins))
end)

H.case("cargar muchas veces con cinco zonas abiertas no da por hecha ninguna meta sin cobrarla", function()
	local _, _, data, MS = mundo(7302)
	data.zones = 5
	for _ = 1, 3 do
		MS.migrate(data)
	end
	for zone = 1, 5 do
		local levels = data.boardLevels[tostring(zone)]
		H.eq(levels and levels[1] or 0, 0, "zona " .. zone)
	end
end)

H.case("el encargo de Azadón en la Pradera no suma piedras de la plaza; el de Bujía, sí", function()
	local w, player, data = mundo(7303)
	data.quests.Azadon = { step = 1, progress = 0 }
	rompe(w, player, true)
	H.eq(data.quests.Azadon.progress, 0, "Azadón, con la de la plaza")
	H.eq(data.quests.Bujia.progress, 1, "Bujía, con la de la plaza")
	rompe(w, player, false)
	H.eq(data.quests.Azadon.progress, 1, "Azadón, con la de la Pradera")
end)

H.case("comprar el robot: el premio y la misión siguiente llegan juntos y al momento", function()
	local w, player, data, MS = mundo(7304)
	data.quests.Bujia = { step = 4, progress = 0 }
	data.coins = 1000
	local tuercas = data.tuercas
	local quest, price = w.require("shared/Config/Quests").byId.Bujia.chain[4], data.coins
	data.miners.Minibot = 1 -- lo que apunta BuyMiner justo antes de avisar a las misiones
	MS.tryUnlock(player, data)
	H.eq(data.quests.Bujia.step, 5, "pasa de paso en la misma llamada")
	H.eq(data.tuercas - tuercas, quest.reward.tuercas, "y cobra el premio una vez")
	MS.tryUnlock(player, data)
	H.eq(data.tuercas - tuercas, quest.reward.tuercas, "sin repetirlo")
	H.eq(MS.snapshot(data).npcs.Bujia.text, "Abre el Bosque de Setas", "y manda a la 2, no a la 3")
	H.eq(price, data.coins, "sin tocar las monedas")
end)

H.finish("Misiones, notas de Codex")
