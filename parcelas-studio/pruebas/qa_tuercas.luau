-- Mejorar un robot con tuercas desde la mochila (CODEX-QA-P3, 25-12): dos peticiones iguales con una ficha de 20
-- cobraban 20 + 60 = 80 y subían dos niveles. Código real de MissionService: el precio visto manda, como en la tienda.
local V = H.Vector3

local function jugador(id, tuercas, level)
	local w = H.server({ realMissions = true })
	local player, data = w.join({ userId = id, position = V.new(0, 5, 80) })
	data.miners.Minibot = 1
	data.tuercas = tuercas
	data.minerLevels.Minibot = level
	local remote = w.remotes.Request.Parent:FindFirstChild("Robots")
	return function(...)
		local args, result = table.pack(...), nil
		task.spawn(function()
			result = table.pack(remote.OnServerInvoke(player, table.unpack(args, 1, args.n)))
		end)
		H.run(0)
		return table.unpack(result, 1, result.n)
	end, data, w
end

H.case("dos toques con la ficha de 20: se paga una vez y sube un nivel", function()
	local robots, data = jugador(7201, 200, nil)
	local ok = robots("Upgrade", "Minibot", { precio = 20 })
	local ok2, text, info = robots("Upgrade", "Minibot", { precio = 20 })
	H.eq(ok, true, "la primera")
	H.eq(ok2, false, "la segunda")
	H.eq(info and info.motivo, "precio", "dice que el precio ha cambiado")
	H.eq(info and info.precio, 60, "y cuál es")
	H.truthy(text and text:find("60"), "la frase lo dice: " .. tostring(text))
	H.eq(data.tuercas, 180, "tuercas")
	H.eq(data.minerLevels.Minibot, 1, "nivel")
end)

H.case("con el precio nuevo a la vista, sí", function()
	local robots, data = jugador(7202, 200, 1)
	H.eq(robots("Upgrade", "Minibot", { precio = 60 }), true, "compra")
	H.eq(data.tuercas, 140, "tuercas")
	H.eq(data.minerLevels.Minibot, 2, "nivel")
end)

H.case("sin precio, o con uno raro, no se cobra", function()
	local robots, data = jugador(7203, 200, nil)
	for _, visto in { false, "20", {}, { precio = "20" }, { precio = 0 }, { precio = -20 }, { precio = 0 / 0 }, 20 } do
		H.eq(robots("Upgrade", "Minibot", visto), false, "con " .. tostring(visto))
	end
	H.eq(robots("Upgrade", "Minibot"), false, "sin nada")
	H.eq(data.tuercas, 200, "tuercas")
	H.eq(data.minerLevels.Minibot, nil, "nivel")
end)

H.case("sin tuercas dice cuántas faltan y no cobra", function()
	local robots, data = jugador(7204, 5, nil)
	local ok, text, info = robots("Upgrade", "Minibot", { precio = 20 })
	H.eq(ok, false, "no")
	H.truthy(text:find("15 tuercas"), text)
	H.eq(info.falta, 15, "falta")
	H.eq(data.tuercas, 5, "tuercas")
end)

H.case("el nivel 10 es el último, y quien ya pasaba de 10 lo conserva", function()
	local robots, data, w = jugador(7205, 1e6, 9)
	local cost = w.require("shared/Formulas").minerUpgradeCost(data, "Minibot")
	H.eq(robots("Upgrade", "Minibot", { precio = cost }), true, "del 9 al 10")
	cost = w.require("shared/Formulas").minerUpgradeCost(data, "Minibot")
	local before = data.tuercas
	local ok, text = robots("Upgrade", "Minibot", { precio = cost })
	H.eq(ok, false, "del 10 no pasa")
	H.eq(text, "Nivel máximo", "lo dice")
	H.eq(data.tuercas, before, "y no cobra")
	H.eq(w.require("server/Services/MissionService").snapshot(data).robots.Minibot.upgradeCost, false, "la ficha no enseña precio")
	data.minerLevels.Minibot = 14
	H.eq(robots("Upgrade", "Minibot", { precio = 1 }), false, "del 14 tampoco")
	H.eq(data.minerLevels.Minibot, 14, "conserva su 14")
end)

H.case("sacar, guardar y desguazar siguen igual", function()
	local robots, data = jugador(7206, 0, nil)
	data.stored["Minibot+G"] = 1
	H.eq(robots("Store", "Minibot"), true, "guardar")
	H.eq(robots("Deploy", "Minibot"), true, "sacar")
	H.eq(robots("Scrap", "Minibot+G"), true, "desguazar")
	H.eq(data.tuercas, 30, "un dorado da 30")
	H.eq(robots("Scrap", "Minibot+G"), false, "ya no hay más")
end)
------------------------------------------------------------------ DE VIAJE
-- Con la partida ya guardada para irse (o mientras se escribe por última vez), las cuatro acciones de la mochila decían
-- que sí y al llegar no estaban: con Upgrade, nivel 1 y 80 tuercas aquí, y 0 y 100 allí (josemi, 25-12).
local function deViaje(id, durante)
	local robots, data, w = jugador(id, 100, nil)
	data.stored.Minibot = 1
	local player = w.service("Players"):GetPlayers()[1]
	local datos = {}
	w.DS.useTestStore({ UpdateAsync = function(_, clave, cambia)
		local nuevo = cambia(H.deepCopy(datos[clave]), {})
		if nuevo == nil then return nil end
		datos[clave] = H.deepCopy(nuevo)
		if durante then H.task.wait(6) end
		return H.deepCopy(nuevo)
	end })
	local vale
	H.task.spawn(function() vale = w.DS.prepareTeleport(player) end)
	H.run(if durante then 2 else 1)
	H.eq(vale ~= nil, not durante, "el caso que se prueba")
	return robots, data, w, player, datos
end
for i, durante in { false, true } do
	H.case(if durante then "mientras se escribe para irse, la mochila no cambia nada y lo dice" else "con el viaje preparado, la mochila no cambia nada y lo dice", function()
		local robots, data, w, player, datos = deViaje(7210 + i, durante)
		for _, accion in { "Store", "Deploy", "Scrap", "Upgrade" } do
			local ok, text = robots(accion, "Minibot", { precio = 20 })
			H.eq(ok, false, accion)
			H.eq(text, w.GS.DE_VIAJE, accion .. " lo dice")
		end
		H.eq(data.tuercas, 100) H.eq(data.minerLevels.Minibot, nil) H.eq(data.miners.Minibot, 1) H.eq(data.stored.Minibot, 1)
		H.run(10)
		local alli = datos["player_" .. player.UserId]
		H.eq(alli.tuercas, 100, "lo que llega") H.eq(alli.miners.Minibot, 1) H.eq(alli.stored.Minibot, 1)
		w.DS.cancelTeleport(player) -- el viaje no sale: todo vuelve a ir
		H.eq(robots("Upgrade", "Minibot", { precio = 20 }), true, "si el viaje falla, se puede")
		H.eq(data.tuercas, 80) H.eq(data.minerLevels.Minibot, 1)
	end)
end
H.case("de viaje, un personaje no da el premio: sigue listo para cobrarse, y se cobra al volver a hablarle", function()
	local _, data, w, player = deViaje(7213, false)
	local M = w.require("server/Services/MissionService")
	local listo = nil -- el primero con una misión que se pueda dar por hecha
	for _, npc in w.require("shared/Config/Quests").NPCS do
		if not npc.repeatable and not listo then
			local antes = data.quests[npc.id]
			data.quests[npc.id] = { step = 1, progress = 1e9 }
			if M.npcStatus(data, npc) == "ready" then
				listo = npc
			else
				data.quests[npc.id] = antes
			end
		end
	end
	H.truthy(listo, "hay una misión lista")
	local function tiene()
		return data.coins + data.tuercas + data.tickets + data.xp + data.level * 1e6
	end
	local antes = tiene()
	M.talk(player, listo.id)
	H.eq(tiene(), antes, "no da nada") H.eq(data.quests[listo.id].step, 1, "ni avanza")
	w.DS.cancelTeleport(player)
	M.talk(player, listo.id)
	H.truthy(tiene() > antes, "ahora sí") H.eq(data.quests[listo.id].step, 2)
end)

H.finish("Tuercas")
