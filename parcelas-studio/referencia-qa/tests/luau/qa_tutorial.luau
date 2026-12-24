-- Tutorial de Bujía: Config/Tutorial (pasos) y TutorialService real (estado, embudo, peticiones
-- del cliente, reconexión a mitad, saltar, repetir y veteranos).
-- Los hitos llegan por Onboarding.listener; aquí se llaman a mano igual que los manda el place.
-- Ejecutar: py tests/luau/qa_correr.py tutorial
local V = H.Vector3
local NEAR = V.new(-38, 5, 31)

local function setup(o)
	o = o or {}
	local W = H.server({ tutorial = true, backend = o.backend, name = o.name })
	local player, data = W.join({ userId = 5151, name = "Tina", position = NEAR })
	return W, player, data
end

local function ask(W, player, action, arg)
	local remote = W.service("ReplicatedStorage"):FindFirstChild("TutorialPeticion")
	local result
	task.spawn(function()
		result = remote.OnServerInvoke(player, action, arg)
	end)
	H.run(0)
	return result
end

local function emit(W, player, data, key, isNew)
	W.Onboarding.listener(player, data, key, isNew)
	H.run(0) -- refresh va en task.defer
end

local function bujia(data, step)
	data.quests.Bujia = data.quests.Bujia or { step = 1, progress = 0 }
	data.quests.Bujia.step = step
end

local function funnel(W)
	local list = {}
	for _, row in W.analytics do
		if row.kind == "funnel" then
			table.insert(list, row.step .. ":" .. row.name)
		end
	end
	return table.concat(list, " ")
end

H.case("Config/Tutorial.stepOf: cada momento del primer bucle da su paso", function()
	local Tutorial = H.world().require("shared/Config/Tutorial")
	local cases = {
		{ { rocks = 0, quest = 1, drill = 1 }, {}, "rock" },
		{ { rocks = 2, quest = 1, drill = 1 }, {}, "bag" },
		{ { rocks = 5, quest = 2, drill = 1 }, {}, "sell" },
		{ { rocks = 5, quest = 3, drill = 1 }, {}, "drill" },
		{ { rocks = 5, quest = 2, drill = 2 }, {}, "sell" },
		{ { rocks = 5, quest = 3, drill = 2 }, { power = false }, "power" },
		{ { rocks = 5, quest = 3, drill = 2 }, { power = true }, "done" },
		{ { rocks = 9, quest = 9, drill = 5 }, { replay = { rocks = 0, sales = 0, shop = false } }, "rock" },
		{ { rocks = 9, quest = 9, drill = 5 }, { replay = { rocks = 2, sales = 0, shop = false } }, "bag" },
		{ { rocks = 9, quest = 9, drill = 5 }, { replay = { rocks = 3, sales = 0, shop = false } }, "sell" },
		{ { rocks = 9, quest = 9, drill = 5 }, { replay = { rocks = 3, sales = 1, shop = false } }, "shop" },
		{ { rocks = 9, quest = 9, drill = 5 }, { replay = { rocks = 3, sales = 1, shop = true } }, "done" },
	}
	for i, c in cases do
		H.eq(Tutorial.stepOf(c[1], c[2]), c[3], "caso " .. i)
	end
	H.eq(Tutorial.eligible({ drill = 1, quest = 1, era = 0, zones = 1 }), true, "cuenta nueva")
	H.eq(Tutorial.eligible({ drill = 2, quest = 1, era = 0, zones = 1 }), false, "ya compró taladro")
	H.eq(Tutorial.eligible({ drill = 1, quest = 1, era = 1, zones = 1 }), false, "Era 1")
	H.eq(Tutorial.eligible({ drill = 1, quest = 1, era = 0, zones = 2 }), false, "zona 2 abierta")
end)

H.case("instalación: Onboarding avisa al tutorial (carga e hitos)", function()
	-- TutorialService solo se entera de rocas, ventas y taladros por Onboarding.listener.
	-- La exportación del place del 17-12 (commit 5a7c5dc) quitó esas llamadas porque el tutorial
	-- de Bujía no está instalado. Mientras falle, el tutorial se quedaría parado en «rock»: hay
	-- que devolver las 5 líneas a Onboarding al instalarlo (están en DRILLVERSE/studio/src).
	local W = H.server()
	local seen = {}
	W.Onboarding.listener = function(_, _, key)
		table.insert(seen, key)
	end
	local player = W.newPlayer({ userId = 9 })
	H.run(0)
	local data = W.DS.get(player)
	W.Onboarding.playerLoaded(player, data, true)
	W.Onboarding.log(player, data, "first_rock")
	H.truthy(table.find(seen, "loaded"), "playerLoaded no avisa con «loaded»")
	H.truthy(table.find(seen, "first_rock"), "log no avisa del hito")
end)

H.case("primer bucle completo: rock → bag → sell → drill → power → done, embudo 1..6 una vez", function()
	local W, player, data = setup()
	emit(W, player, data, "loaded", true)
	H.eq(data.tutorial.status, "active", "estado")
	H.eq(ask(W, player, "get").step, "rock", "paso al entrar")
	ask(W, player, "begin", "Touch")
	H.run(5)
	data.rocksBroken = 1
	emit(W, player, data, "first_rock")
	H.eq(ask(W, player, "get").step, "bag", "tras la primera roca")
	bujia(data, 2)
	emit(W, player, data, "first_robot")
	H.eq(ask(W, player, "get").step, "sell", "tras el robot")
	bujia(data, 3)
	emit(W, player, data, "first_sale")
	H.eq(ask(W, player, "get").step, "drill", "tras vender")
	data.drill = 2
	emit(W, player, data, "first_drill")
	H.eq(ask(W, player, "get").step, "power", "tras comprar taladro")
	emit(W, player, data, "first_rock")
	local final = ask(W, player, "get")
	H.eq(final.step, "done", "tras estrenar el taladro")
	H.eq(data.tutorial.status, "done", "estado final")
	for _ = 1, 3 do -- más rocas y ventas no repiten el embudo
		emit(W, player, data, "first_rock")
		emit(W, player, data, "first_sale")
	end
	H.eq(funnel(W), "1:tutorial_started 2:first_rock_mined 3:first_robot_unlocked 4:first_sale 5:first_drill_purchased 6:tutorial_completed", "embudo")
	local states = H.sent("TutorialEstado", player)
	H.truthy(#states >= 5, "el cliente recibe los cambios de paso")
	H.eq(states[#states][1].step, "done", "último estado enviado")
end)

H.case("el cliente no puede adelantar pasos ni romper el servicio con basura", function()
	local W, player, data = setup()
	emit(W, player, data, "loaded", true)
	for _, action in { "done", "power", "sell", "complete", "refresh", "__index", 1, {}, true, string.rep("x", 9000) } do
		for _, arg in { nil, 0 / 0, math.huge, {}, "Gamepad", player } do
			local ok = pcall(ask, W, player, action, arg)
			H.truthy(ok, "petición " .. tostring(action) .. " lanza error")
			H.run(0.3)
		end
	end
	H.eq(ask(W, player, "get").step, "rock", "paso sin cambios")
	H.eq(data.tutorial.status, "active", "estado sin cambios")
	ask(W, player, "tip", "inventado")
	H.eq(data.tutorial.tips.inventado, nil, "aviso inventado")
	H.run(1)
	local first = ask(W, player, "stuck")
	local second = ask(W, player, "stuck") -- mismo instante
	H.truthy(first ~= nil and second == nil, "límite de 0,25 s entre peticiones iguales")
	H.eq(ask(W, player, "begin", "Mando99") and data.tutorial.begun, true, "begin con aparato raro")
	H.eq(#H.schedErrors, 0, "errores en tareas")
end)

H.case("reconexión a mitad: sigue en el mismo paso, sin repetir embudo y con «resumed»", function()
	local backend = H.newBackend()
	local W, player, data = setup({ backend = backend, name = "A" })
	emit(W, player, data, "loaded", true)
	ask(W, player, "begin", "KeyboardAndMouse")
	H.run(10)
	data.rocksBroken = 4
	bujia(data, 2)
	emit(W, player, data, "first_rock")
	H.eq(ask(W, player, "get").step, "sell", "antes de salir")
	W.leave(player)
	local abandoned = 0
	for _, row in W.analytics do
		if row.name == "tutorial_abandoned" then
			abandoned += 1
		end
	end
	H.eq(abandoned, 1, "evento de abandono al salir")
	H.run(3600) -- una hora desconectado
	local W2, again, back = setup({ backend = backend, name = "B" })
	emit(W2, again, back, "loaded", false)
	local state = ask(W2, again, "get")
	H.eq(state.step, "sell", "mismo paso al volver")
	H.eq(state.resumed, true, "resumed")
	H.truthy(back.tutorial.played < 60, "el tiempo desconectado no cuenta (jugado = " .. tostring(back.tutorial.played) .. " s)")
	ask(W2, again, "begin", "KeyboardAndMouse")
	H.eq(funnel(W2), "", "no repite tutorial_started ni hitos ya medidos")
end)

H.case("saltar: queda saltado, conserva lo ganado y no vuelve al reconectar", function()
	local backend = H.newBackend()
	local W, player, data = setup({ backend = backend, name = "A" })
	emit(W, player, data, "loaded", true)
	data.coins = 30
	local state = ask(W, player, "skip")
	H.eq(state.step, "done", "paso tras saltar")
	H.eq(data.tutorial.status, "skipped", "estado")
	H.eq(data.coins, 30, "monedas")
	W.leave(player)
	local W2, again, back = setup({ backend = backend, name = "B" })
	emit(W2, again, back, "loaded", false)
	H.eq(ask(W2, again, "get").status, "skipped", "sigue saltado")
end)

H.case("veterano (taladro 4) no ve el tutorial; repetir no da premios y no se arrastra", function()
	local backend = H.newBackend()
	local W, player, data = setup({ backend = backend, name = "A" })
	data.drill = 4
	data.zones = 3
	emit(W, player, data, "loaded", false)
	H.eq(data.tutorial.status, "veteran", "veterano")
	H.eq(ask(W, player, "get").step, "done", "sin pasos")
	local coins = data.coins
	H.eq(ask(W, player, "replay").step, "rock", "repetir empieza en rock")
	data.rocksBroken += 1
	emit(W, player, data, "first_rock")
	H.eq(data.coins, coins, "la repetición no paga")
	W.leave(player)
	local W2, again, back = setup({ backend = backend, name = "B" })
	emit(W2, again, back, "loaded", false)
	H.eq(back.tutorial.replay, nil, "la repetición no pasa a otra sesión")
	H.eq(ask(W2, again, "get").step, "done", "veterano al volver")
end)

H.finish("Tutorial")
