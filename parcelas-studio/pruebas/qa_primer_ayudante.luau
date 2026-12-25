-- Primer ayudante (25-12, fallos de Play de josemi): lo que cuesta y cuánto falta, la primera venta, que
-- abrir otra parcela no baje lo que gana quien se queda, ventas con la mochila llena y entregar un robot.
local V = H.Vector3
CF.Lerp = function(_, b)
	return b
end

local function setup(o)
	o = o or {}
	local modelStub = {
		drillTool = function(def)
			local tool = Instance.new("Tool")
			tool.Name = def.name
			tool:SetAttribute("DrillId", def.id)
			return tool
		end,
		applySkin = function() end,
		miner = function(id)
			local model = Instance.new("Model")
			model.Name = id
			local root = Instance.new("Part", model)
			root.Name = "Root"
			root.CFrame = CFrame.new(0, 0, 0)
			model.PrimaryPart = root
			return model
		end,
		MINER_HEIGHT = setmetatable({}, { __index = function() return 1.5 end }),
		isFlyer = function() return false end,
		rewrite = function() end,
	}
	local W = H.server({
		backend = o.backend, name = o.name, realMissions = o.realMissions,
		extraStubs = {
			["shared/Models"] = modelStub,
			["server/Services/PlotService"] = {
				assign = function() end, rockBroken = function() end, release = function() end,
				ownerOf = function() return nil end, refresh = function() end, get = function() return nil end,
			},
		},
	})
	local map = W.STUBS["server/Services/MapService"]
	map.fieldAt = function() return nil end
	map.fields = {}
	map.PLOT_FLOOR = 0.6
	W.MS = W.require("server/Services/MinerService")
	W.MS.start()
	H.run(0)
	W.RobotWork = W.require("shared/RobotWork")
	W.Miners = W.require("shared/Config/Miners")
	W.buy = function(who, id) -- con el precio que enseña el botón (Shared.Compra)
		return W.request(who, "BuyMiner", id, { precio = W.Formulas.minerPrice(W.Miners.byId[id], W.DS.get(who)) })
	end
	W.Packs = W.require("shared/Config/MochilasRobots")
	W.Sales = W.require("server/Services/VentaRobotsService")
	if o.empty then
		return W
	end
	local player, data = W.join({ userId = o.userId or 9500, position = V.new(0, 5, 0) })
	return W, player, data
end
local function ask(W, player, action, arg)
	local remote = W.remotes.Request.Parent:FindFirstChild("RobotWork")
	local result
	task.spawn(function()
		result = remote.OnServerInvoke(player, action, arg, seen)
	end)
	H.run(0.2)
	return result
end
local function give(W, player, data, id, n)
	data.miners[id] = (data.miners[id] or 0) + n
	W.GS.MinersChangedFire(player)
	H.run(0)
end
local function sales(player, mark)
	local out = {}
	for _, call in H.sent("RobotVenta", player, mark) do
		table.insert(out, call)
	end
	return out
end

H.case("sin robots, el estado dice cuál es el primero, lo que cuesta de verdad y cuánto falta", function()
	local W, player, data = setup({ userId = 9501 })
	data.coins = 19
	local s = ask(W, player, "State")
	local p = s.primero
	H.truthy(type(p) == "table", "hay primero")
	H.eq(p.id, "Minibot") H.eq(p.nombre, "Minibot")
	H.eq(p.precio, W.Formulas.minerPrice(W.Miners.byId.Minibot, data), "el precio que cobra la tienda")
	H.eq(p.precio, s.robots.Minibot.price, "y el que enseña la ventana")
	H.eq(p.falta, p.precio - 19, "cuánto falta")
	H.eq(p.porMinuto, math.floor(s.robots.Minibot.buyGain), "lo que sumaría")
	data.coins = 1000
	H.eq(ask(W, player, "State").primero.falta, 0, "con monedas no falta nada")
	-- Comprar con ese precio funciona a la primera y el aviso desaparece.
	data.coins = p.precio
	W.buy(player, "Minibot")
	H.run(0.5)
	H.eq(data.miners.Minibot, 1, "comprado") H.eq(data.coins, 0, "por ese precio exacto")
	H.eq(ask(W, player, "State").primero, nil, "ya no hay primero")
	data.miners.Minibot, data.stored.Minibot = 0, 1
	H.eq(ask(W, player, "State").primero, nil, "tampoco si lo tiene guardado")
end)

H.case("al cambiar el saldo se vuelve a mandar cuánto falta, sin repetir si no cambia", function()
	local W, player, data = setup({ userId = 9502 })
	data.coins = 5
	H.run(5)
	local mark = H.mark()
	H.run(6)
	H.eq(#H.sent("RobotState", player, mark), 0, "quieto si nada cambia")
	data.coins = 19
	H.run(3)
	local sent = H.sent("RobotState", player, mark)
	H.eq(#sent, 1, "uno al cambiar")
	local packet = sent[1][1] or sent[1].args and sent[1].args[1]
	H.eq(packet.primero.falta, packet.primero.precio - 19)
	data.coins = 1e6
	H.run(3)
	mark = H.mark()
	data.coins = 2e6
	H.run(3)
	H.eq(#H.sent("RobotState", player, mark), 0, "ya llega: más monedas no cambian nada")
end)

H.case("la primera venta del ayudante llega pronto, avisa una sola vez y queda guardada", function()
	local W, player, data = setup({ userId = 9503 })
	H.run(1)
	H.eq(player:GetAttribute("RobotVendido"), 0, "todavía ninguna")
	local mark = H.mark()
	give(W, player, data, "Minibot", 1)
	H.run(25)
	local list = sales(player, mark)
	H.eq(#list, 1, "ha vendido en menos de 25 s")
	local first = list[1][1] or list[1].args and list[1].args[1]
	H.eq(first.primera, true, "y es la primera")
	H.eq(player:GetAttribute("RobotVendido"), data.silo.autoSold, "el atributo dice cuánto")
	H.truthy(data.silo.autoSold >= 1)
	mark = H.mark()
	H.run(200)
	list = sales(player, mark)
	H.truthy(#list >= 2, "sigue vendiendo")
	for _, call in list do
		local info = call[1] or call.args and call.args[1]
		H.eq(info.primera, nil, "las demás no son la primera")
	end
end)

H.case("quien ya vendía antes no vuelve a ver «la primera venta»", function()
	local W, player, data = setup({ userId = 9504 })
	W.Packs.state(data).sold = 500 -- partida de antes de contar aparte las ventas solas
	local mark = H.mark()
	give(W, player, data, "Minibot", 1)
	H.run(90)
	for _, call in sales(player, mark) do
		local info = call[1] or call.args and call.args[1]
		H.eq(info.primera, nil)
	end
end)

H.case("con la mochila llena se va a vender: ventas grandes, no un goteo", function()
	local W, player, data = setup({ userId = 9505 })
	give(W, player, data, "Minibot", 1)
	H.run(40) -- la primera, corta, para que se vea el ciclo
	local mark = H.mark()
	local before = data.silo.autoSold
	H.run(600)
	local list = sales(player, mark)
	local sold = data.silo.autoSold - before
	local each = sold / #list
	local rate = ask(W, player, "State").total
	print(string.format("        %d ventas en 10 min, de %.1f monedas de media; %.1f por minuto (dice %d)", #list, each, sold / 10, rate))
	H.truthy(#list <= 13, "más o menos una por minuto")
	H.truthy(math.abs(each / rate - 1) < 0.25, "cada venta trae lo que la ventana dice que gana por minuto")
	H.truthy(math.abs(sold / 10 / rate - 1) < 0.15, "y se cobra lo anunciado")
end)

H.case("lo que llevaba en la mochila se vende nada más volver a entrar", function()
	local backend = H.newBackend()
	local a, b = setup({ backend = backend, name = "A", empty = true }), setup({ backend = backend, name = "B", empty = true })
	local far = V.new(-220, 5, -210)
	local p = a.newPlayer({ userId = 9506, position = far })
	H.run(20)
	local d = a.DS.get(p)
	a.Packs.state(d).trips = 7
	a.Sales.deposit(p, d, a.Fields[1].rocks[1], 5, 4, "Minibot:1")
	H.run(1)
	a.leave(p)
	local back = b.newPlayer({ userId = 9506, position = far })
	H.run(30)
	H.eq(b.Packs.total(b.DS.get(back)), 0, "vendido en menos de 30 s")
end)

H.case("abrir otra parcela nunca baja lo que gana un robot, se quede o se mueva", function()
	local W, player, data = setup({ userId = 9507 })
	for _, id in { "Minibot", "Topo", "Espantabot" } do
		data.miners[id] = 1
		data.zones = 1
		data.robotMine = {}
		local first = W.RobotWork.each(data, id)
		H.truthy(first > 0)
		data.robotMine = { [id] = 1 }
		H.near(W.RobotWork.each(data, id), first, 1e-9, id .. " en Pradera con una parcela")
		for zone = 2, 12 do
			data.zones = zone
			H.near(W.RobotWork.each(data, id), first, 1e-9, id .. " fijo en Pradera con " .. zone)
		end
		data.robotMine = {}
		local last = first
		for zone = 2, 12 do
			data.zones = zone
			local now = W.RobotWork.each(data, id)
			H.truthy(now > last, id .. " gana más al pasar a la " .. zone)
			last = now
		end
		data.miners[id] = nil
	end
	-- Lo mismo, visto desde la ventana.
	data.zones, data.miners.Minibot, data.robotMine = 1, 1, { Minibot = 1 }
	local before = ask(W, player, "State").robots.Minibot.perMinute
	data.zones = 2
	H.eq(ask(W, player, "State").robots.Minibot.perMinute, before, "la ventana dice lo mismo al abrir Setas")
	print("        Minibot fijo en Pradera: " .. before .. " por minuto antes y después de abrir Setas")
end)

H.case("entregar un robot: con sitio trabaja, sin sitio al almacén, repetidos incluidos", function()
	local W, player, data = setup({ userId = 9508 })
	local give2 = W.RobotWork.entregar
	local slots = W.Formulas.mineSlots(data)
	local a = give2(data, "Topo")
	H.eq(a.id, "Topo") H.eq(a.donde, "trabaja") H.eq(a.nuevo, true) H.eq(a.cuantos, 1) H.eq(data.miners.Topo, 1)
	local got = 1
	while W.Formulas.minerCount(data) < slots do
		got += 1
		local r = give2(data, "Topo")
		H.eq(r.donde, "trabaja") H.eq(r.nuevo, false) H.eq(r.cuantos, got)
	end
	local full = give2(data, "Topo")
	H.eq(full.donde, "almacen") H.eq(full.cuantos, got + 1) H.eq(data.stored.Topo, 1) H.eq(W.Formulas.minerCount(data), slots)
	H.eq(full.releva, nil, "no gana más que sus iguales")
	local better = give2(data, "Pulpotron")
	H.eq(better.donde, "almacen") H.eq(better.releva, "Topo", "dice a quién relevaría")
	H.eq(better.nuevo, true) H.truthy(data.dex.Pulpotron, "queda apuntado en la colección")
	H.eq(give2(data, "NoExiste"), nil, "uno inventado no se entrega")
	H.eq(give2(data, nil), nil)
	W.MS.cambiado(player)
	H.run(0.2)
	local seen = 0
	for _, model in W.workspace:FindFirstChild("Miners"):GetChildren() do
		if model:GetAttribute("OwnerId") == player.UserId then seen += 1 end
	end
	H.eq(seen, slots, "y están en el mundo")
end)
H.finish("Primer ayudante")
