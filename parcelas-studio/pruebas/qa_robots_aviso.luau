-- Aviso de la tienda de robots: cuánto suma de verdad cada compra. Mismo montaje que qa_robots:
-- elegir dónde trabajan (contigo o en la mina de una zona) y que trabajen SIN parcela «Mi mina».
-- Código real: MinerService, RobotWork, Formulas, Config/Miners, VentaRobotsService, GameService y
-- DataService. Dobles: mapa sin parcelas (PlotService.get = nil), modelos de robot y misiones.
-- Ejecutar: py parcelas-studio/tests/probar.py robots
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
	W.buy = function(who, id) -- con el precio que enseña el botón (Shared.Compra)
		return W.request(who, "BuyMiner", id, { precio = W.Formulas.minerPrice(W.Miners.byId[id], W.DS.get(who)) })
	end
	W.models = models
	W.mapCalls = mapCalls
	local player, data = W.join({ userId = o.userId or 9100, position = V.new(0, 5, 0) })
	return W, player, data
end

local function robotWork(W, player, action, arg, seen)
	local remote = W.remotes.Request.Parent:FindFirstChild("RobotWork")
	local result
	task.spawn(function()
		result = remote.OnServerInvoke(player, action, arg, seen)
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
-- Lo que sacan de verdad todas las minas, en monedas por minuto (la cuenta que cobra el servidor).
local function perMinute(W, data)
	return W.RobotWork.total(data, false) * 60 * W.Formulas.coinMultiplier(data)
end
local function near(a, b, msg)
	H.truthy(math.abs(a - b) <= math.max(1, math.abs(b) * 0.001), string.format("%s: %s y %s", msg, tostring(a), tostring(b)))
end

H.case("lo que anuncia COMPRAR es lo que suben las minas al comprarlo", function()
	local W, player, data = setup({ userId = 9301 })
	data.zones, data.mine.Slots = 3, 5
	give(W, player, data, "Minibot", 2)
	local said = robotWork(W, player, "State").robots.Topo.buyGain
	local before = perMinute(W, data)
	give(W, player, data, "Topo", 1)
	H.truthy(said > 0, "suma algo")
	near(said, perMinute(W, data) - before, "anunciado y real")
end)

H.case("lo que anuncia MEJORAR es lo que suben las minas al mejorarlo", function()
	local W, player, data = setup({ userId = 9302 })
	data.zones, data.mine.Slots, data.coins = 3, 5, 1e9
	give(W, player, data, "Topo", 2)
	local said = robotWork(W, player, "State").robots.Topo.upGain
	local before = perMinute(W, data)
	H.eq(robotWork(W, player, "Upgrade", "Topo", { precio = W.RobotWork.upgradeCost(data, "Topo") }), true, "mejora")
	H.truthy(said > 0, "suma algo")
	near(said, perMinute(W, data) - before, "anunciado y real")
end)

H.case("mirar lo que sumaría no cambia la partida", function()
	local W, player, data = setup({ userId = 9303 })
	data.zones, data.mine.Slots = 3, 5
	give(W, player, data, "Minibot", 1)
	robotWork(W, player, "State")
	H.eq(data.miners.Minibot, 1, "robots")
	H.eq(data.miners.Topo, nil, "sin robots de regalo")
	H.eq(data.minerLevels.Minibot or 0, 0, "nivel")
end)

H.case("el primer robot no lleva aviso", function()
	local W, player = setup({ userId = 9304 })
	local r = robotWork(W, player, "State").robots.Minibot
	H.truthy(r.buyGain > 0, "suma")
	H.eq(r.buyWeak, false, "sin aviso")
end)

-- 25-12-2026: sin techo escondido. Otro robot suma lo mismo que el primero, tengas los que tengas.
H.case("con muchos robots, otro más suma lo mismo que el primero", function()
	local W, player, data = setup({ userId = 9305 })
	data.zones, data.mine.Slots = 6, 12
	local first = robotWork(W, player, "State").robots.TopoJefe
	give(W, player, data, "TopoJefe", 10)
	local state = robotWork(W, player, "State")
	near(state.robots.TopoJefe.buyGain, first.buyGain, "el undécimo y el primero")
	near(state.robots.TopoJefe.perMinute, first.buyGain * 10, "diez ganan diez veces")
	H.eq(state.robots.TopoJefe.buyWeak, false, "sin aviso")
end)

H.case("sin sitio, lo que anuncia es lo que suma relevar a otro; el sitio se mide aparte", function()
	local W, player, data = setup({ userId = 9306 })
	data.zones, data.mine.Slots, data.coins = 2, 0, 1e9
	give(W, player, data, "Minibot", 1)
	W.RobotWork.slotCost = function() return 1e12 end
	local full = robotWork(W, player, "State")
	local r = full.robots.Topo
	H.eq(r.swap, "Minibot", "releva al Minibot")
	H.truthy(r.roomGain > r.buyGain, "con un sitio más sumaría más")
	H.eq(full.robots.Champibot.swap, "Minibot", "el común de la parcela nueva es un poco mejor")
	H.eq(full.slotWeak, true, "un sitio carísimo avisa")
	H.truthy(full.slotGain > 0, "dice cuánto sumaría")
	local before = perMinute(W, data)
	W.buy(player, "Topo")
	H.run(0.3)
	near(r.buyGain, perMinute(W, data) - before, "anunciado y real")
end)

H.case("si te acompañan todos los de ese tipo, mejorar no avisa: ayuda contigo", function()
	local W, player, data = setup({ userId = 9307 })
	data.zones = 2
	give(W, player, data, "Minibot", 1, 1)
	local r = robotWork(W, player, "State").robots.Minibot
	H.eq(r.upGain, 0, "la mina no gana")
	H.eq(r.upWeak, false, "sin aviso")
end)

H.case("a nivel máximo no hay cuenta de mejora", function()
	local W, player, data = setup({ userId = 9308 })
	give(W, player, data, "Minibot", 1)
	data.minerLevels.Minibot = W.Miners.MAX_LEVEL
	local r = robotWork(W, player, "State").robots.Minibot
	H.eq(r.upGain, nil, "nada que anunciar")
	H.eq(r.upWeak, false, "sin aviso")
end)

H.case("al crecer tu multiplicador (álbum) se manda la cuenta nueva a la tienda", function()
	local W, player, data = setup({ userId = 9309 })
	H.run(3)
	local mark = H.mark()
	H.run(5)
	H.eq(#H.sent("RobotState", player, mark), 0, "si nada cambia, no se repite")
	local before = robotWork(W, player, "State").robots.Minibot.buyGain
	for i = 1, 10 do data.album["Prueba" .. i] = true end
	H.run(3)
	local sent = H.sent("RobotState", player, mark)
	H.truthy(#sent >= 1, "se manda")
	H.truthy(sent[#sent][1].robots.Minibot.buyGain > before, "y suma más")
end)

H.finish("Aviso de robots")
