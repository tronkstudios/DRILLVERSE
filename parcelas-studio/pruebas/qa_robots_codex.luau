-- Resto del apartado 3 de Codex y su control del punto 3 (25-12): el sitio vacío que anunciaba +12, el tope de
-- nivel, el alta en la colección con su premio, el precio en un solo argumento y la venta desde el fondo del pozo.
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
		result = remote.OnServerInvoke(player, action, arg)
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


local function paso(W, player, coins)
	local packet = ask(W, player, "State")
	return W.require("shared/RobotGuia").paso(packet, coins), packet
end
-- Solo el sitio: sin relevos ni mejoras que se paguen antes.
local function soloSitio(W, packet, coins)
	local only = table.clone(packet)
	only.robots = {}
	for id, r in packet.robots do
		only.robots[id] = table.clone(r)
		only.robots[id].buyWeak, only.robots[id].upWeak = true, true
	end
	return W.require("shared/RobotGuia").paso(only, coins)
end

H.case("un sitio más dice con quién se llena, lo que cuestan los dos y lo que suman juntos", function()
	local W, player, data = setup({ userId = 9601 })
	data.miners.Minibot = W.Formulas.mineSlots(data)
	data.minerLevels.Minibot = 10
	W.GS.MinersChangedFire(player) H.run(0)
	local step, packet = paso(W, player, 0)
	H.eq(packet.used, packet.slots, "equipo lleno")
	H.truthy(packet.slotGain > 0, "suma algo")
	H.truthy(type(packet.slotRobot) == "string", "dice con qué robot")
	H.eq(packet.slotPrice, packet.robots[packet.slotRobot].price, "y lo que cuesta ese robot")
	H.eq(step.que, "sitio") H.eq(step.id, packet.slotRobot) H.eq(step.cost, packet.slotCost) H.eq(step.extra, packet.slotPrice)
	H.eq(step.falta, packet.slotCost + packet.slotPrice, "falta el sitio y el robot")
	H.eq(soloSitio(W, packet, packet.slotCost).falta, packet.slotPrice, "con el sitio solo no se puede todavía")
	H.eq(soloSitio(W, packet, packet.slotCost + packet.slotPrice).falta, 0)
	-- El sitio vacío no gana nada; con el robot dentro, justo lo anunciado.
	local mult = W.Formulas.coinMultiplier(data) * W.Formulas.sellBonus(data) * 60
	local before = W.RobotWork.total(data)
	data.coins = packet.slotCost + packet.slotPrice
	local id, gain = packet.slotRobot, packet.slotGain
	H.truthy(W.request(player, "UpgradeMine", "Slots", { precio = packet.slotCost }))
	H.near(W.RobotWork.total(data), before, 1e-9, "vacío no suma")
	local after, now = paso(W, player, data.coins)
	H.eq(after.que, "comprar", "el paso siguiente es el robot") H.eq(after.id, id) H.eq(after.falta, 0)
	H.eq(now.slotRobot, nil, "ya hay sitio")
	H.truthy(W.request(player, "BuyMiner", id, { precio = now.robots[id].price }))
	H.near((W.RobotWork.total(data) - before) * mult, gain, 1e-6, "lo anunciado")
	H.eq(data.coins, 0, "y ni una moneda más")
end)

H.case("con uno descansando, el sitio lo pone a trabajar solo y no pide otro robot", function()
	local W, player, data = setup({ userId = 9602 })
	data.miners.Minibot, data.minerLevels.Minibot = W.Formulas.mineSlots(data), 10
	data.stored.Minibot = 1
	W.GS.MinersChangedFire(player) H.run(0)
	local step, packet = paso(W, player, 0)
	H.eq(packet.slotRobot, "Minibot") H.eq(packet.slotPrice, 0)
	H.eq(step.que, "sitio") H.eq(step.falta, packet.slotCost)
	local mult = W.Formulas.coinMultiplier(data) * W.Formulas.sellBonus(data) * 60
	local before = W.RobotWork.total(data)
	data.coins = packet.slotCost
	H.truthy(W.request(player, "UpgradeMine", "Slots", { precio = packet.slotCost }))
	H.eq(data.stored.Minibot, 0)
	H.near((W.RobotWork.total(data) - before) * mult, packet.slotGain, 1e-6, "al momento")
end)

H.case("el tope es el nivel 10 también con tuercas", function()
	local W, player, data = setup({ userId = 9603, realMissions = true })
	data.miners.Minibot, data.minerLevels.Minibot = 1, W.Miners.MAX_LEVEL - 1
	H.truthy(W.Formulas.minerUpgradeCost(data, "Minibot") > 0, "al 10 se llega")
	data.minerLevels.Minibot = W.Miners.MAX_LEVEL
	H.eq(W.Formulas.minerUpgradeCost(data, "Minibot"), nil, "y de ahí no pasa")
	data.minerLevels.Minibot = 40
	H.eq(W.Formulas.minerUpgradeCost(data, "Minibot"), nil, "quien ya lo tenía más alto lo conserva")
	H.eq(W.RobotWork.upgradeCost(data, "Minibot"), nil)
end)

local SPECIES = { "Topo", "Dron", "Espantabot", "Champibot", "Esporatron", "Micelia", "Cangrebot", "Buzo", "Pulpotron" }
H.case("comprar apunta al robot en la colección al momento, con el premio de la décima", function()
	local W, player, data = setup({ userId = 9604, realMissions = true })
	for _, id in SPECIES do data.dex[id] = true end
	data.dexClaimed = 0
	data.coins = 1e6
	local tuercas, vales = data.tuercas, data.tickets
	H.truthy(W.buy(player, "Minibot"))
	H.run(0.1)
	H.truthy(data.dex.Minibot, "apuntado sin salir del juego")
	H.eq(data.dexClaimed, 1, "premio cobrado")
	H.truthy(data.tuercas + data.tickets > tuercas + vales, "y es de verdad")
	local t2, v2 = data.tuercas, data.tickets
	W.buy(player, "Minibot") H.run(0.1)
	W.GS.MinersChangedFire(player) H.run(0.1)
	H.eq(data.dexClaimed, 1) H.eq(data.tuercas, t2, "una sola vez") H.eq(data.tickets, v2)
end)

H.case("9 especies y una compra antigua sin apuntar: el premio llega al entrar, una vez", function()
	local W, player, data = setup({ userId = 9605, realMissions = true })
	local MissionService = W.require("server/Services/MissionService")
	for _, id in SPECIES do data.dex[id] = true end
	data.dexClaimed, data.miners.Minibot = 0, 1
	local tuercas, vales = data.tuercas, data.tickets
	MissionService.playerLoaded(player, data) H.run(0.1)
	H.truthy(data.dex.Minibot) H.eq(data.dexClaimed, 1)
	local t2, v2 = data.tuercas, data.tickets
	H.truthy(t2 + v2 > tuercas + vales, "premio entregado")
	MissionService.playerLoaded(player, data) H.run(0.1)
	H.eq(data.dexClaimed, 1) H.eq(data.tuercas, t2) H.eq(data.tickets, v2, "reconectar no lo repite")
	-- Y quien ya se quedó con 10 y sin premio lo cobra al volver.
	data.dexClaimed = 0
	MissionService.playerLoaded(player, data) H.run(0.1)
	H.eq(data.dexClaimed, 1) H.truthy(data.tuercas + data.tickets > t2 + v2)
end)

H.case("el precio visto también vale dentro del primer argumento", function()
	local W, player, data = setup({ userId = 9606 })
	data.coins = 1e6
	local price = W.Formulas.minerPrice(W.Miners.byId.Minibot, data)
	H.eq((W.request(player, "BuyMiner", { id = "Minibot", precio = price + 1 })), false, "precio viejo")
	H.eq(data.coins, 1e6, "sin cargo") H.eq(data.miners.Minibot or 0, 0)
	H.truthy((W.request(player, "BuyMiner", { id = "Minibot", precio = price })))
	H.eq(data.coins, 1e6 - price) H.eq(data.miners.Minibot, 1)
	local cost = W.RobotWork.slotCost(data)
	H.eq((W.request(player, "UpgradeMine", { id = "Slots", precio = cost - 1 })), false)
	H.eq(data.coins, 1e6 - price)
	H.truthy((W.request(player, "UpgradeMine", { id = "Slots", precio = cost })))
	H.eq(data.coins, 1e6 - price - cost)
	local up = W.RobotWork.upgradeCost(data, "Minibot")
	H.run(1)
	H.eq(ask(W, player, "Upgrade", { id = "Minibot", precio = up + 5 }), false)
	H.run(1)
	H.eq(ask(W, player, "Upgrade", { id = "Minibot", precio = up }), true)
	H.eq(data.minerLevels.Minibot, 1) H.eq(data.coins, 1e6 - price - cost - up)
	for _, raro in { {}, { id = 3 }, { id = {}, precio = 1 }, 7, true } do
		H.eq((W.request(player, "BuyMiner", raro)), false, "petición rara")
	end
end)

H.case("un acompañante en el fondo del pozo va a vender por su túnel y se le ve en el puesto", function()
	local W, player, data = setup({ userId = 9607 })
	local map = W.STUBS["server/Services/MapService"]
	local counter = Instance.new("Part", W.workspace)
	counter.CFrame, counter.Position, counter.Size = CFrame.new(20, 48, 0), V.new(20, 48, 0), V.new(9, 3, 3) -- el doble no los enlaza
	map.sellPoints = { counter }
	data.miners.Minibot, data.followers.Minibot = 1, 1
	W.GS.MinersChangedFire(player) H.run(0.1)
	local key = W.Packs.key("Minibot", 1)
	W.Packs.deposit(W.Packs.state(data), key, "Piedra", 1, 12)
	local model
	for _, m in W.workspace:FindFirstChild("Miners"):GetChildren() do model = m end
	local start = model.PrimaryPart.CFrame.Position.Y
	local seen, top, sold, jump = {}, -math.huge, false, 0
	for _ = 1, 400 do
		H.run(0.05)
		local phase = model:GetAttribute("Venta")
		local at = model.PrimaryPart.CFrame.Position
		if phase then seen[phase] = true end
		if phase == "entrega" then top = math.max(top, at.Y) end
		if seen.vuelve and not phase then sold = true break end
	end
	H.truthy(seen.va and seen.entrega and seen.vuelve, "hace el viaje entero")
	H.truthy(top > 40, "vende arriba, junto al puesto: " .. top)
	H.truthy(sold, "y vuelve")
	H.near(model.PrimaryPart.CFrame.Position.Y, start, 2.5, "a donde estaba")
	H.truthy(data.coins > 0, "con sus monedas")
end)

-- La mochila (Inventory) vive de QuestState: lo último que le llega, robot a robot.
local function mochila(player, mark)
	local list = H.sent("QuestState", player, mark)
	local last = list[#list]
	return if last then last[1] or last else nil, #list
end
local function ficha(snap, id)
	for _, list in { snap.robots or {}, snap.miners or {} } do
		for key, r in list do
			if key == id or r.id == id then return r end
		end
	end
	return nil
end

H.case("mejorar con monedas, mandar a trabajar y relevar refrescan la mochila", function()
	local W, player, data = setup({ userId = 9608, realMissions = true })
	data.miners.Minibot, data.minerLevels.Minibot, data.coins, data.mine.Slots = 1, W.Miners.MAX_LEVEL - 1, 1e9, 5
	W.GS.MinersChangedFire(player) H.run(0.5)
	H.eq(ficha(mochila(player), "Minibot").level, 9, "empieza en 9")
	H.eq(ask(W, player, "Upgrade", { id = "Minibot", precio = W.RobotWork.upgradeCost(data, "Minibot") }), true)
	H.run(0.5)
	local r = ficha(mochila(player), "Minibot")
	H.eq(r.level, 10, "de 9 a 10") H.truthy(not r.upgradeCost, "y sin precio: es el tope")
	-- Una ficha atrasada vuelve a pedir el 10: no cobra y se le manda lo que hay.
	local before, _, mark = data.coins, H.run(0.5), H.mark()
	H.eq(ask(W, player, "Upgrade", { id = "Minibot", precio = 796 }), false)
	H.run(0.5)
	local snap, n = mochila(player, mark)
	H.truthy(n > 0, "al rechazar también refresca") H.eq(ficha(snap, "Minibot").level, 10) H.eq(data.coins, before)
	-- Poner a trabajar uno del almacén, por los dos caminos.
	data.stored.Topo = 1
	mark = H.mark()
	H.eq(ask(W, player, "Work", { id = "Topo", where = "mejor" }), true)
	H.run(0.5)
	r = ficha(mochila(player, mark), "Topo")
	H.eq(r.active, 1, "sale del almacén") H.eq(r.stored, 0)
	data.stored.Dron = 1
	mark = H.mark()
	H.eq(ask(W, player, "Relevo", "Dron"), true)
	H.run(0.5)
	H.eq(ficha(mochila(player, mark), "Dron").active, 1, "y con el relevo")
end)

H.case("«Conmigo» sin sitio a tu lado no saca al robot del almacén", function()
	local W, player, data = setup({ userId = 9609, realMissions = true })
	local max = W.Formulas.maxEscorts(data)
	data.mine.Slots = 5
	data.miners.Minibot, data.followers.Minibot, data.stored.Topo = max, max, 1
	H.truthy(W.Formulas.minerCount(data) < W.Formulas.mineSlots(data), "hay plaza libre")
	W.GS.MinersChangedFire(player) H.run(0.5)
	local mark = H.mark()
	H.eq(ask(W, player, "Work", { id = "Topo", where = "conmigo" }), false)
	H.run(0.5)
	H.eq(data.stored.Topo, 1, "sigue guardado") H.eq(data.miners.Topo or 0, 0, "y no trabaja") H.eq(data.followers.Topo or 0, 0)
	local r = ficha(mochila(player, mark), "Topo")
	H.eq(r.stored, 1, "y la ficha se pone al día") H.eq(r.active, 0)
	-- Con sitio sí: sale y te acompaña.
	data.followers.Minibot = max - 1
	H.run(0.5)
	H.eq(ask(W, player, "Work", { id = "Topo", where = "conmigo" }), true)
	H.eq(data.stored.Topo, 0) H.eq(data.miners.Topo, 1) H.eq(data.followers.Topo, 1)
	-- Sin plaza no se mueve nada, pida lo que pida.
	data.stored.Dron, data.miners.Minibot = 1, W.Formulas.mineSlots(data)
	for _, where in { "conmigo", "mejor", 1 } do
		H.run(0.5)
		H.eq(ask(W, player, "Work", { id = "Dron", where = where }), false)
		H.eq(data.stored.Dron, 1) H.eq(data.miners.Dron or 0, 0)
	end
end)
H.finish("Notas de Codex sobre robots")
