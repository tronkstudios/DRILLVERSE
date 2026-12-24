-- Robots (rehechos el 19-12-2026): comprar los tres de cada zona con monedas, mejorar con monedas,
-- elegir dónde trabajan (contigo o en la mina de una zona) y que trabajen SIN parcela «Mi mina».
-- Código real: MinerService, RobotWork, Formulas, Config/Miners, CajaFuerteService, GameService y
-- DataService. Dobles: mapa sin parcelas (PlotService.get = nil), modelos de robot y misiones.
-- Ejecutar: py tests/luau/qa_correr.py robots
local V = H.Vector3

-- El doble de CFrame no gira: basta con que Lerp exista para mover las piezas.
CF.Lerp = function(_, b)
	return b
end

local function setup(o)
	o = o or {}
	local models = {}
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
			table.insert(models, model)
			return model
		end,
		MINER_HEIGHT = setmetatable({}, { __index = function() return 1.5 end }),
		isFlyer = function() return false end,
		rewrite = function() end,
	}
	local mapCalls = {}
	local W = H.server({
		realMissions = o.realMissions,
		extraStubs = {
			["shared/Models"] = modelStub,
			["server/Services/PlotService"] = {
				assign = function() end, rockBroken = function() end, release = function() end,
				ownerOf = function() return nil end, refresh = function() end, get = function() return nil end,
			},
		},
	})
	-- El MapService del doble no tiene zonas: el jugador está lejos de las rocas públicas.
	local map = W.STUBS["server/Services/MapService"]
	map.fieldAt = function() return nil end
	map.fields = {}
	map.PLOT_FLOOR = 0.6
	W.MS = W.require("server/Services/MinerService")
	W.MS.start()
	H.run(0)
	W.RobotWork = W.require("shared/RobotWork")
	W.Miners = W.require("shared/Config/Miners")
	W.models = models
	W.mapCalls = mapCalls
	local player, data = W.join({ userId = o.userId or 9100, position = V.new(0, 5, 0) })
	return W, player, data
end

local function robotWork(W, player, action, arg)
	local remote = W.remotes.Request.Parent:FindFirstChild("RobotWork")
	local result
	task.spawn(function()
		result = remote.OnServerInvoke(player, action, arg)
	end)
	H.run(0.2) -- también deja pasar el freno entre peticiones
	return result
end

local function minersOf(W, player)
	local out = {}
	for _, model in W.workspace:FindFirstChild("Miners"):GetChildren() do
		if model:GetAttribute("OwnerId") == player.UserId then
			table.insert(out, model)
		end
	end
	return out
end

local function give(W, player, data, id, n, followers)
	data.miners[id] = (data.miners[id] or 0) + n
	data.followers[id] = followers or 0
	W.GS.MinersChangedFire(player)
	H.run(0)
end

H.case("sin parcela «Mi mina» los robots aparecen y trabajan en la mina de su zona", function()
	local W, player, data = setup()
	give(W, player, data, "Minibot", 2)
	local list = minersOf(W, player)
	H.eq(#list, 2, "dos robots en el mundo (antes: ninguno sin parcela)")
	H.eq(list[1]:GetAttribute("Mina"), 1, "trabajan en la mina de la Pradera")
	H.eq(list[1]:GetAttribute("Escort"), false, "no te acompañan")
	local coins = data.coins
	H.run(240)
	H.truthy((data.silo.count or 0) > 0, "han guardado minerales en la Caja Fuerte")
	H.eq(data.coins, coins, "no pagan monedas directas")
	H.truthy((list[1]:GetAttribute("Golpes") or 0) > 10, "se les ve picar (Golpes)")
	H.eq(list[1]:GetAttribute("Estado"), "pica", "estado pica")
	H.eq(#H.badNumbers(data), 0, "sin números raros")
end)

H.case("en la mina sacan lo que dice RobotWork.rate (±25 %) y Enganche usa la misma cuenta", function()
	local W, player, data = setup({ userId = 9101 })
	data.zones = 2
	give(W, player, data, "Minibot", 3)
	local crew = W.RobotWork.crews(data, false)
	local place = 2
	H.truthy(crew[place] and crew[place].Minibot == 3, "van a la mina más honda abierta (zona 2)")
	local rocks, perSecond = W.RobotWork.rate(data, place, crew[place])
	H.truthy(rocks > 0 and perSecond > 0, "sacan algo")
	local before = data.silo.count
	local seconds = 600
	H.run(seconds)
	local got = (data.silo.count - before) / W.RobotWork.ORES_PER_ROCK
	H.near(got, rocks * seconds, rocks * seconds * 0.25 + 2, "rocas en 10 minutos")
	local Enganche = W.require("shared/Config/Enganche")
	H.near(Enganche.mineRate(data), perSecond * W.Formulas.coinMultiplier(data), 1e-6, "Enganche.mineRate = RobotWork")
end)

H.case("Caja Fuerte llena: los robots paran y no se pierde nada", function()
	local W, player, data = setup({ userId = 9102 })
	give(W, player, data, "Minibot", 3)
	local CF = W.require("server/Services/CajaFuerteService")
	local def = W.Fields[1].rocks[1]
	CF.deposit(player, data, def, CF.capacity(data), 1) -- la llena de golpe
	local count = data.silo.count
	H.run(60)
	H.eq(data.silo.count, count, "no guardan más")
	for _, model in minersOf(W, player) do
		H.eq(model:GetAttribute("Estado"), "mira", "esperan mirando")
	end
end)

H.case("se compran los tres robots de la zona con monedas (común x1, raro x4, épico x12; balance parcelas)", function()
	local W, player, data = setup({ userId = 9103 })
	local F = W.Formulas
	local topo, espanta = W.Miners.byId.Topo, W.Miners.byId.Espantabot
	H.eq(F.minerPrice(W.Miners.byId.Minibot), 100, "Minibot a 100 (100 × potencia de la parcela 1)")
	H.eq(F.minerPrice(topo), 400, "Topo (raro) 400")
	H.eq(F.minerPrice(espanta), 1200, "Espantabot (épico) 1200")
	H.truthy(F.minerForSale(data, topo) and F.minerForSale(data, espanta), "a la venta en la zona 1")
	H.truthy(not F.minerForSale(data, W.Miners.byId.Esporatron), "el raro de la zona 2, aún no")
	H.truthy(not F.minerForSale(data, W.Miners.byId.Golem), "los legendarios siguen siendo de misión")
	data.coins = 399
	H.eq(W.request(player, "BuyMiner", "Topo"), false, "sin monedas no")
	H.eq(data.miners.Topo or 0, 0, "no lo tiene")
	data.coins = 500
	H.eq(W.request(player, "BuyMiner", "Topo"), true, "con monedas sí")
	H.eq(data.coins, 100, "cobra 400")
	H.eq(data.miners.Topo, 1, "lo tiene")
	H.eq(#minersOf(W, player), 1, "y aparece")
end)

H.case("mejorar con monedas: cobra, sube el nivel y sin monedas no hace nada", function()
	local W, player, data = setup({ userId = 9104 })
	give(W, player, data, "Minibot", 1)
	local cost = W.RobotWork.upgradeCost(data, "Minibot")
	H.eq(cost, 30, "nivel 1 del Minibot: 30 monedas en la zona 1")
	data.coins = 29
	H.eq(robotWork(W, player, "Upgrade", "Minibot"), false, "sin monedas no")
	H.eq(data.minerLevels.Minibot or 0, 0, "nivel 0")
	data.coins = 100
	H.eq(robotWork(W, player, "Upgrade", "Minibot"), true, "con monedas sí")
	H.eq(data.coins, 70, "cobra 30")
	H.eq(data.minerLevels.Minibot, 1, "nivel 1")
	H.eq(W.RobotWork.upgradeCost(data, "Minibot"), 42, "el siguiente, un 40 % más")
	H.eq(robotWork(W, player, "Upgrade", "Topo"), false, "uno que no tienes, no")
	local power0 = W.Formulas.minerPower(data, "Minibot")
	data.zones = 3
	H.truthy(W.RobotWork.upgradeCost(data, "Minibot") > 42 and W.Formulas.minerPower(data, "Minibot") > power0, "precio y potencia siguen a tu zona")
end)

H.case("dónde trabaja: contigo, en otra mina abierta, y nunca en una cerrada", function()
	local W, player, data = setup({ userId = 9105 })
	data.zones = 3
	give(W, player, data, "Minibot", 2)
	H.eq(robotWork(W, player, "Work", { id = "Minibot", where = "conmigo" }), true, "conmigo")
	H.eq(data.followers.Minibot, 2, "te siguen los dos")
	local escorts = 0
	for _, model in minersOf(W, player) do
		escorts += if model:GetAttribute("Escort") then 1 else 0
	end
	H.eq(escorts, 2, "en el mundo, como acompañantes")
	H.eq(robotWork(W, player, "Work", { id = "Minibot", where = 1 }), true, "a la mina de la Pradera")
	H.eq(data.followers.Minibot, 0, "ya no te siguen")
	H.eq(data.robotMine.Minibot, 1, "se guarda la mina")
	H.eq(minersOf(W, player)[1]:GetAttribute("Mina"), 1, "y allí aparecen")
	H.eq(robotWork(W, player, "Work", { id = "Minibot", where = 4 }), false, "la zona 4 está cerrada")
	H.eq(robotWork(W, player, "Work", { id = "Minibot", where = "privada" }), false, "sin parcela no hay mina privada")
	H.eq(data.robotMine.Minibot, 1, "sigue en la Pradera")
	data.zones = 1 -- partida dañada o renacer: la mina guardada ya no vale y va a la mejor
	H.eq(W.RobotWork.placeOf(data, "Minibot", false), 1, "la mejor abierta")
end)

H.case("acompañantes: no pasan del tope", function()
	local W, player, data = setup({ userId = 9106 })
	data.mine.Slots = 2
	give(W, player, data, "Minibot", 5)
	H.eq(W.Formulas.maxEscorts(data), 3, "tope de 3")
	H.eq(robotWork(W, player, "Work", { id = "Minibot", where = "conmigo" }), true, "conmigo")
	H.eq(data.followers.Minibot, 3, "solo 3")
	data.miners.Topo = 1
	H.eq(robotWork(W, player, "Work", { id = "Topo", where = "conmigo" }), false, "no cabe otro")
end)

H.case("un robot del almacén sale a trabajar si hay sitio", function()
	local W, player, data = setup({ userId = 9107 })
	data.stored.Topo = 1
	H.eq(robotWork(W, player, "Work", { id = "Topo", where = 1 }), true, "sale")
	H.eq(data.stored.Topo, 0, "deja el almacén")
	H.eq(data.miners.Topo, 1, "trabaja")
	data.miners.Minibot = 2 -- ya hay 3 de 3
	data.stored.Champibot = 1
	H.eq(robotWork(W, player, "Work", { id = "Champibot", where = 1 }), false, "sin sitio no sale")
	H.eq(data.stored.Champibot, 1, "sigue guardado")
end)

H.case("la tienda recibe RobotState: los 3 de la zona, la siguiente con candado y las minas", function()
	local W, player, data = setup({ userId = 9108 })
	local mark = H.mark()
	give(W, player, data, "Minibot", 1)
	local sent = H.sent("RobotState", player, mark)
	H.truthy(#sent >= 1, "llega al cambiar los robots")
	local state = sent[#sent][1]
	for _, id in { "Minibot", "Topo", "Espantabot", "Champibot", "Esporatron", "Micelia" } do
		H.truthy(state.robots[id] ~= nil, "sale " .. id)
	end
	H.truthy(state.robots.Cangrebot == nil, "la zona 3 aún no sale")
	H.eq(state.robots.Topo.price, 400, "precio del raro")
	H.eq(state.robots.Champibot.forSale, false, "la zona 2, con candado")
	H.eq(state.robots.Minibot.upgrade, 30, "mejora en monedas")
	H.eq(state.robots.Topo.upgrade, false, "sin tenerlo no se mejora")
	H.eq(state.robots.Minibot.place, 1, "dónde trabaja")
	H.eq(#state.places, 1, "una mina abierta")
	H.eq(state.places[1].robots, 1, "con un robot")
	H.truthy(state.places[1].perMinute >= 0, "lo que saca por minuto")
	H.eq(state.used, 1, "huecos usados")
	H.eq(state.slots, 1, "huecos (Mine.BASE_SLOTS = 1, balance parcelas)")
	H.eq(state.slotCost, 100, "un hueco más")
	local mark2 = H.mark()
	H.run(5)
	H.eq(#H.sent("RobotState", player, mark2), 0, "si nada cambia, no se repite")
	data.zones = 2
	H.run(3)
	H.truthy(#H.sent("RobotState", player, mark2) >= 1, "al abrir zona se manda otra vez")
	-- La tienda también lo pide al abrirse (State), sin el freno entre peticiones.
	local pulled = robotWork(W, player, "State")
	H.truthy(type(pulled) == "table" and pulled.robots.Minibot ~= nil and #pulled.places == 2, "State devuelve lo mismo que RobotState")
end)

H.case("peticiones con basura no rompen nada", function()
	local W, player, data = setup({ userId = 9109 })
	give(W, player, data, "Minibot", 1)
	local junk = { nil, 1, 0 / 0, math.huge, "x", {}, { id = 5 }, { id = "Minibot", where = 0 / 0 }, { id = "Minibot", where = 1.5 },
		{ id = "Minibot", where = -1 }, { id = "Minibot", where = "PRIVADA" }, { id = "NoExiste", where = 1 }, { id = {}, where = {} } }
	for _, action in { "Upgrade", "Work", "Scrap", 7, {} } do
		for i = 1, #junk + 1 do
			robotWork(W, player, action, junk[i])
		end
	end
	H.eq(data.coins, 0, "sin cobros")
	H.eq(data.miners.Minibot, 1, "el robot sigue")
	H.eq(data.followers.Minibot or 0, 0, "sigue en la mina")
	H.eq(#H.badNumbers(data), 0, "sin números raros")
end)

H.finish("Robots")
