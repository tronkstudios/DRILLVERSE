-- Caja Fuerte con el código real (Config/CajaFuerte, CajaFuerteService, GameService, DataService).
-- Cubre: partidas viejas, lo que guardan los robots, capacidad y aviso de llena, premio «Robots a
-- tope», vender lejos / en un vendedor / en una puerta, doble petición, pago que falla, tutorial
-- de 6 pasos cerrado por el servidor, viaje «Caja» y fuzz del remoto.
-- Ejecutar: py tests/luau/qa_correr.py caja
local V = H.Vector3
local NEAR = V.new(78, 5, 8) -- junto al puesto de VENDER del doble
local FAR = V.new(-200, 5, -200)
local STORE = "DrillversePlayerData_v2"

local function setup(o)
	o = o or {}
	local W = H.server(o)
	local CF = W.require("server/Services/CajaFuerteService")
	local Config = W.require("shared/Config/CajaFuerte")
	local player, data = W.join({ userId = o.userId or 8080, position = o.position or FAR })
	local def = W.Fields[1].rocks[1]
	return W, player, data, CF, Config, def
end

local function remoteOf(W, name)
	return W.remotes.Request.Parent:FindFirstChild(name)
end

local function invoke(W, player, ...)
	local result
	local args = table.pack(...)
	task.spawn(function()
		result = table.pack(remoteOf(W, "CajaFuerte").OnServerInvoke(player, table.unpack(args, 1, args.n)))
	end)
	H.run(0)
	return table.unpack(result or {}, 1, result and result.n or 0)
end

local function said(player, mark, text)
	for _, args in H.sent("Notify", player, mark) do
		if tostring(args[1]):find(text, 1, true) then
			return true
		end
	end
	return false
end

H.case("partida vieja sin Caja Fuerte: se rellena sin tocar saldos", function()
	local backend = H.newBackend()
	local W = H.server({ backend = backend })
	backend.stores[STORE]["player_8181"] = { coins = 4321, drill = 3, zones = 2, backpack = {}, backpackCount = 0, saveId = 1 }
	local player = W.newPlayer({ userId = 8181, position = FAR })
	H.run(20)
	local data = W.DS.get(player)
	H.eq(data.coins, 4321, "monedas")
	H.eq(data.silo.count, 0, "Caja vacía")
	H.eq(data.silo.tuto, 0, "tutorial sin empezar")
	H.eq(type(data.silo.ores), "table", "minerales")
	H.eq(#H.badNumbers(data), 0, "sin números raros")
end)

H.case("los robots guardan minerales con su valor; tutorial paso 1 y 2", function()
	local W, player, data, CF, Config, def = setup()
	local mark = H.mark()
	H.eq(CF.deposit(player, data, def, 5, 3), 3, "guarda 3")
	H.eq(data.silo.ores[def.id].n, 3, "unidades")
	H.eq(data.silo.ores[def.id].coins, 15, "valor")
	H.eq(data.silo.count, 3, "contador")
	H.eq(data.coins, 0, "no paga monedas al momento")
	H.eq(data.silo.tuto, 1, "paso 1 hecho al guardar")
	local tuto = H.sent("CajaFuerteTuto", player, mark)
	H.eq(#tuto, 1, "un aviso de tutorial")
	H.eq(tuto[1][1], 2, "toca el paso 2")
	H.eq(tuto[1][2].done, "arrive", "ir a la Caja")
	H.eq(#tuto[1][3], 2, "frases del paso 1 y del 2")
	CF.deposit(player, data, def, 5, 2)
	H.eq(#H.sent("CajaFuerteTuto", player, mark), 1, "el paso 1 solo una vez")
	local info = CF.summary(data)
	H.eq(info.coins, 25, "resumen: valor")
	H.eq(info.units, 5, "resumen: unidades")
	H.eq(info.pay, math.floor(25 * W.Formulas.coinMultiplier(data)), "resumen: lo que pagaría")
end)

H.case("valores raros no entran", function()
	local W, player, data, CF, _, def = setup()
	for _, bad in { 0 / 0, math.huge, -1, "5" } do
		H.eq(CF.deposit(player, data, def, bad, 1), 0, "valor " .. tostring(bad))
	end
	H.eq(CF.deposit(player, data, def, 5, 0), 0, "cero unidades")
	H.eq(CF.deposit(player, data, def, 5, -3), 0, "unidades negativas")
	H.eq(data.silo.count, 0, "nada guardado")
end)

H.case("capacidad: llena no guarda más, no pierde nada y avisa una vez por minuto", function()
	local W, player, data, CF, Config, def = setup()
	local capacity = CF.capacity(data)
	H.truthy(capacity >= Config.MIN_COINS, "capacidad mínima")
	CF.deposit(player, data, def, capacity, 1)
	local mark = H.mark()
	H.eq(CF.deposit(player, data, def, 5, 1), 0, "llena: no entra")
	H.eq(data.silo.count, 1, "lo de antes sigue")
	H.truthy(said(player, mark, "llena"), "avisa")
	local again = H.mark()
	CF.deposit(player, data, def, 5, 1)
	H.truthy(not said(player, again, "llena"), "no repite el aviso enseguida")
	H.truthy(CF.summary(data).full, "el resumen dice llena")
	-- Más nivel de mina, más sitio.
	data.mine = data.mine or {}
	data.mine.Level = 4
	H.truthy(CF.capacity(data) >= Config.MIN_COINS * 5, "crece con el nivel de mina")
end)

H.case("premio «Robots a tope»: guardan el doble", function()
	local W, player, data, CF, _, def = setup()
	data.boosts.robots = 600
	H.eq(CF.deposit(player, data, def, 5, 3), 6, "x2")
	H.eq(data.silo.ores[def.id].coins, 30, "valor doble")
end)

H.case("vender: lejos no, en un vendedor sí, paga con multiplicador y renacer", function()
	local W, player, data, CF, _, def = setup()
	CF.deposit(player, data, def, 10, 10) -- 100 de valor
	local mark = H.mark()
	local ok = invoke(W, player, "Vender")
	H.eq(ok, false, "lejos no vende")
	H.eq(data.silo.count, 10, "sigue todo")
	H.truthy(said(player, mark, "Ve a tu Caja Fuerte"), "dice adónde ir")
	W.moveTo(player, NEAR)
	H.run(1)
	data.rebirth.count = 1 -- +50 %
	local before = data.coins
	local ok2, info = invoke(W, player, "Vender")
	H.eq(ok2, true, "en el vendedor vende")
	H.eq(data.coins - before, math.floor(100 * 1.5 * W.Formulas.coinMultiplier(data)), "x1,5 por renacer")
	H.eq(data.silo.count, 0, "Caja vacía")
	H.eq(next(data.silo.ores), nil, "sin minerales")
	H.eq(data.silo.sold, data.coins - before, "apunta lo vendido")
	H.eq(info.coins, 0, "la respuesta trae la Caja vacía")
	H.eq(#H.sent("Sold", player, mark), 1, "efecto de venta")
	H.run(1)
	H.eq((invoke(W, player, "Vender")), false, "vacía: nada que vender")
end)

H.case("dos peticiones a la vez: se cobra una sola vez", function()
	local W, player, data, CF, _, def = setup({ position = NEAR })
	CF.deposit(player, data, def, 10, 10)
	local before = data.coins
	for _ = 1, 3 do
		task.spawn(function()
			remoteOf(W, "CajaFuerte").OnServerInvoke(player, "Vender")
		end)
	end
	H.run(0)
	H.eq(data.coins - before, math.floor(100 * W.Formulas.coinMultiplier(data)), "una sola paga")
	H.eq(data.silo.count, 0, "vacía")
end)

H.case("si el pago falla, todo vuelve a la Caja", function()
	local W, player, data, CF, _, def = setup({ position = NEAR })
	CF.deposit(player, data, def, 10, 10)
	local real = W.GS.addCoins
	W.GS.addCoins = function()
		error("fallo de prueba")
	end
	local ok, reason = CF.sell(player)
	W.GS.addCoins = real
	H.eq(ok, false, "no vende")
	H.truthy(type(reason) == "string" and reason:find("intacta") ~= nil, "lo explica")
	H.eq(data.silo.count, 10, "unidades de vuelta")
	H.eq(data.silo.ores[def.id].coins, 100, "valor de vuelta")
	H.eq(data.coins, 0, "sin cobro a medias")
end)

H.case("puerta de la Caja: se vende a su lado y el tutorial avanza hasta el final", function()
	local W, player, data, CF, Config, def = setup()
	local door = Instance.new("Part", W.workspace)
	door.Name = "PuertaCaja"
	door.Position = V.new(30, 5, 30)
	H.eq(CF.bindDoor(door, 1), true, "puerta puesta")
	H.eq(CF.bindDoor(door, 1), false, "no se pone dos veces")
	H.eq(CF.accessPart(player), door, "la más cercana")
	data.regions = { tips = {} }
	local mark = H.mark()
	CF.deposit(player, data, def, 10, 10)
	H.eq(data.silo.tuto, 1, "paso 1")
	H.eq(CF.atDoor(player), false, "lejos de la puerta")
	W.moveTo(player, V.new(32, 5, 30))
	H.run(1.5) -- el servidor mira cada segundo si has llegado
	H.eq(data.silo.tuto, 3, "ha llegado: pasos 2 y 3")
	local opened = H.sent("OpenShop", player, mark)
	H.truthy(#opened >= 1 and opened[#opened][1] == "Caja", "se abre la Caja")
	local tuto = H.sent("CajaFuerteTuto", player, mark)
	H.eq(tuto[#tuto][1], 4, "ahora toca vender")
	H.eq(tuto[#tuto][2].target, "venderTodo", "señala VENDER TODO")
	H.eq((invoke(W, player, "Vender")), true, "vende en la puerta")
	H.eq(data.silo.tuto, 4, "paso 4")
	invoke(W, player, "Mapa")
	H.eq(data.silo.tuto, #Config.TUTORIAL, "tutorial terminado")
	H.eq(data.regions.tips.vault, true, "consejo de la Caja visto")
	-- Sin pulsar el mapa, a los 10 s también se cierra (otra partida).
	local W2, p2, d2, CF2, _, def2 = setup({ userId = 8282, position = NEAR })
	CF2.deposit(p2, d2, def2, 10, 1)
	CF2.advance(p2, d2, 2)
	H.run(1)
	invoke(W2, p2, "Vender")
	H.eq(d2.silo.tuto, 4, "vendido")
	H.run(11)
	H.eq(d2.silo.tuto, #Config.TUTORIAL, "se cierra solo a los 10 s")
end)

H.case("al volver a medias del tutorial se retoma el paso", function()
	local W, player, data, CF, _, def = setup()
	CF.deposit(player, data, def, 10, 1)
	local mark = H.mark()
	CF.resume(player)
	local tuto = H.sent("CajaFuerteTuto", player, mark)
	H.eq(#tuto, 1, "se reenvía")
	H.eq(tuto[1][1], 2, "el paso que toca")
end)

H.case("viaje «Caja» existe con su nombre nuevo", function()
	local W = setup()
	local Travel = W.require("server/Services/TravelService")
	H.eq(Travel.KINDS.Caja, true, "botón de viaje a la Caja")
	H.eq(Travel.KINDS.Vault, nil, "sin el nombre viejo")
end)

H.case("fuzz del remoto CajaFuerte: tipos raros no rompen nada", function()
	local W, player, data, CF, _, def = setup({ position = NEAR })
	CF.deposit(player, data, def, 10, 5)
	local remote = remoteOf(W, "CajaFuerte")
	for _, action in { nil, 1, true, {}, "Nada", "__index", string.rep("x", 5000), "Estado", "Abrir", "Mapa" } do
		for _, arg in { nil, 0 / 0, math.huge, -1, {}, "Vender" } do
			pcall(remote.OnServerInvoke, player, action, arg)
		end
	end
	H.run(0)
	H.eq(data.silo.count, 5, "nadie vende sin pedirlo")
	H.eq(#H.badNumbers(data), 0, "sin números raros")
end)

H.finish("Caja Fuerte")
