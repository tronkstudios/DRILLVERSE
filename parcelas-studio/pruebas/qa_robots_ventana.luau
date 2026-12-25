-- Ventana de robots (25-12): lo que gana cada robot, el total, ir a la mejor mina, el sitio nuevo que se
-- llena solo y el siguiente paso (shared/RobotGuia). Código real del servidor, mismo montaje que qa_robots_aviso.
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

H.case("lo que gana cada robot suma el total, y es lo que cobra el servidor", function()
	local W, player, data = setup({ userId = 9401 })
	data.zones, data.mine.Slots = 4, 8
	give(W, player, data, "Minibot", 2)
	give(W, player, data, "Topo", 1)
	give(W, player, data, "Dron", 1)
	data.minerLevels.Topo = 3
	data.robotMine = { Minibot = 1 } -- dos en otra mina
	local s = robotWork(W, player, "State")
	local sum = 0
	for _, r in s.robots do sum += r.perMinute end
	H.truthy(s.robots.Minibot.perMinute > 0 and s.robots.Topo.perMinute > 0, "cada uno lo suyo")
	H.truthy(math.abs(sum - s.total) <= 4, "suma " .. sum .. " y total " .. s.total)
	near(s.total, perMinute(W, data) * W.Formulas.sellBonus(data), "el total es lo que se cobra")
	H.eq(s.robots.Espantabot.perMinute, 0, "uno que no tienes no gana")
end)

H.case("los que van contigo no cuentan en monedas por minuto", function()
	local W, player, data = setup({ userId = 9402 })
	give(W, player, data, "Minibot", 1, 1)
	local s = robotWork(W, player, "State")
	H.eq(s.robots.Minibot.perMinute, 0, "va contigo")
	H.eq(s.total, 0, "total")
end)

H.case("«A PICAR» lo manda a la mejor mina, y a la siguiente en cuanto se abre", function()
	local W, player, data = setup({ userId = 9403 })
	data.zones = 2
	give(W, player, data, "Minibot", 1, 1)
	data.robotMine = { Minibot = 1 }
	H.eq(robotWork(W, player, "Work", { id = "Minibot", where = "mejor" }), true, "va")
	H.eq(data.followers.Minibot, 0, "ya no te acompaña")
	H.eq(robotWork(W, player, "State").robots.Minibot.place, 2, "a la 2")
	data.zones = 3
	H.eq(robotWork(W, player, "State").robots.Minibot.place, 3, "y sola a la 3")
	H.eq(robotWork(W, player, "Work", { id = "Minibot", where = "otra cosa" }), false, "un sitio inventado no vale")
end)

H.case("con un robot parado, el sitio nuevo se llena solo con el más fuerte", function()
	local W, player, data = setup({ userId = 9404 })
	data.zones, data.coins = 2, 1e9
	give(W, player, data, "Minibot", 1)
	data.stored.Minibot, data.stored.Topo = 1, 1
	local slots = W.Formulas.mineSlots(data)
	local cost = W.RobotWork.slotCost(data)
	local coins = data.coins
	W.request(player, "UpgradeMine", "Slots", { precio = W.RobotWork.slotCost(data) })
	H.run(0.5)
	H.eq(W.Formulas.mineSlots(data), slots + 1, "un sitio más")
	H.eq(data.coins, coins - cost, "se cobra una vez")
	H.eq(data.miners.Topo, 1, "sale el Topo, que es más fuerte")
	H.eq(data.stored.Topo, 0, "ya no está en el almacén")
	H.eq(data.stored.Minibot, 1, "el otro sigue guardado")
end)

H.case("vender no manda la tienda entera otra vez", function()
	local W, player, data = setup({ userId = 9405 })
	give(W, player, data, "Minibot", 1)
	H.run(3)
	local mark = H.mark()
	H.run(40)
	H.eq(#H.sent("RobotState", player, mark), 0, "la cuenta de ventas llega por RobotVenta")
end)

H.case("siguiente paso: siempre lo que antes se paga, y algo que se pueda pulsar", function()
	local W, player, data = setup({ userId = 9406 })
	local Guia = W.require("shared/RobotGuia")
	local s = robotWork(W, player, "State")
	local p = Guia.paso(s, 0)
	H.eq(p.que, "comprar", "sin robots: comprar") H.eq(p.primero, true, "el primero")
	H.eq(p.id, "Minibot", "el más barato") H.eq(p.falta, p.cost, "falta todo")
	H.eq(Guia.paso(s, 1e9).falta, 0, "con dinero no falta nada")
	-- Uno parado y sitio libre: sacarlo.
	data.zones, data.mine.Slots = 3, 4
	give(W, player, data, "Minibot", 1)
	data.stored.Topo = 1
	p = Guia.paso(robotWork(W, player, "State"), 1e9)
	H.eq(p.que, "sacar", "primero el que está parado") H.eq(p.id, "Topo", "ese")
	data.stored.Topo = nil
	-- En una mina peor.
	data.robotMine = { Minibot = 1 }
	p = Guia.paso(robotWork(W, player, "State"), 1e9)
	H.eq(p.que, "mover", "a la mejor mina") H.eq(p.id, "Minibot", "ese")
	data.robotMine = {}
	-- A tu mina privada, que es gratis y gana más; con los sitios llenos, lo que cuesta monedas.
	s = robotWork(W, player, "State")
	p = Guia.paso(s, 0)
	H.eq(p.que, "enviar", "a tu mina") H.eq(p.id, "Minibot", "ese") H.eq(p.falta, 0, "gratis")
	near(p.gain, s.robots.Minibot.mineGain, "lo que suma")
	H.eq(robotWork(W, player, "Enviar", { id = "Minibot" }), true, "va")
	-- Lo que elige es lo mejor de verdad: nada disponible se paga antes.
	s = robotWork(W, player, "State")
	p = Guia.paso(s, 1e12)
	local best = math.huge
	for id, r in s.robots do
		if r.price and r.forSale and not r.buyWeak and r.buyGain > 0 then best = math.min(best, r.price / r.buyGain) end
		if r.upgrade and r.count > r.followers and not r.upWeak and r.upGain > 0 then best = math.min(best, r.upgrade / r.upGain) end
	end
	H.truthy(math.abs(p.cost / p.gain - best) < 1e-6, "el que antes se paga: " .. p.que .. " " .. tostring(p.id))
	-- Sin dinero para el mejor pero sí para uno casi igual: ese.
	local cheap = math.huge
	for id, r in s.robots do if r.price and r.forSale and not r.buyWeak and r.price / r.buyGain <= best * Guia.CASI then cheap = math.min(cheap, r.price) end end
	p = Guia.paso(s, cheap)
	H.truthy(p.falta == 0 or p.cost / p.gain == best, "algo que pulsar o el mejor de todos")
	-- Todo lleno: el sitio.
	data.mine.Slots = 0
	s = robotWork(W, player, "State")
	H.eq(s.used, s.slots, "lleno")
	local seen = false
	for _, coins in { 0, 1e3, 1e5, 1e9 } do
		local q = Guia.paso(s, coins)
		if q.que == "comprar" then
			H.truthy(q.releva and W.Miners.byId[q.releva], "lleno: solo se compra si releva a otro")
			H.truthy(q.gain > 0, "y suma")
		end
		seen = seen or q.que == "sitio" or q.que == "mejorar" or q.que == "comprar"
	end
	H.truthy(seen, "sitio o mejorar")
end)

H.case("siguiente paso: cuando nada compensa, lo dice y nombra la parcela que toca abrir", function()
	local W, player, data = setup({ userId = 9407 })
	local Guia = W.require("shared/RobotGuia")
	data.zones, data.mine.Slots = 6, 39
	-- Con 40 Topos Jefe aún compensa meter un acarreador (su bono es para todos): el tope de verdad es con el bono lleno.
	give(W, player, data, "TopoJefe", 30)
	give(W, player, data, "Leviatan", 10)
	data.minerLevels.TopoJefe, data.minerLevels.Leviatan = W.Miners.MAX_LEVEL, W.Miners.MAX_LEVEL
	robotWork(W, player, "Mejores")
	local p = Guia.paso(robotWork(W, player, "State"), 1e15)
	H.eq(p.que, "tope", "tope") H.eq(p.zona, 7, "la siguiente parcela")
	data.zones = 12
	local s = robotWork(W, player, "State")
	for _, r in s.robots do r.buyWeak, r.upWeak = true, true end
	s.slotWeak = true
	H.eq(Guia.paso(s, 1e15).zona, nil, "con todas abiertas no hay siguiente")
end)

H.case("se pagan pronto: el primero en 5 min, el común de cada parcela en 13 y el épico en 21", function()
	local W, player, data = setup({ userId = 9408 })
	for zone = 1, 12 do
		data.zones, data.mine.Slots, data.miners, data.robotMine = zone, 7, {}, {}
		local s = robotWork(W, player, "State")
		for id, r in s.robots do
			local def = W.Miners.byId[id]
			if def.zone == zone and r.price then
				local limit = if zone == 1 then ({ C = 5, R = 7, E = 10 })[def.rarity] else ({ C = 13, R = 18, E = 21 })[def.rarity]
				H.truthy(r.price / r.buyGain <= limit, string.format("%s en la %d: %.1f min", id, zone, r.price / r.buyGain))
			end
		end
	end
end)

H.case("con el equipo lleno, el nuevo releva a otro: hereda su nivel y el otro descansa", function()
	local W, player, data = setup({ userId = 9410 })
	data.zones, data.mine.Slots, data.coins = 3, 1, 1e9
	give(W, player, data, "Minibot", 1)
	give(W, player, data, "Topo", 1)
	data.minerLevels.Minibot, data.minerLevels.Topo = 4, 1
	local s = robotWork(W, player, "State")
	H.eq(s.used, s.slots, "lleno")
	local r = s.robots.Pulpotron
	H.eq(r.swap, "Minibot", "el que más se gana relevando")
	local before, coins = perMinute(W, data), data.coins
	W.buy(player, "Pulpotron")
	H.run(0.3)
	H.eq(data.miners.Pulpotron, 1, "entra") H.eq(data.miners.Minibot, 0, "sale") H.eq(data.stored.Minibot, 1, "descansa, no se pierde")
	H.eq(data.minerLevels.Pulpotron, 4, "con su nivel")
	H.eq(data.coins, coins - r.price, "se cobra una vez")
	H.eq(W.Formulas.minerCount(data), 2, "los mismos trabajando")
	near(r.buyGain, perMinute(W, data) - before, "anunciado y real")
	-- Uno que no gana más que los tuyos no se vende: haría falta otro sitio.
	coins = data.coins
	data.minerLevels.Minibot = 0
	H.eq(robotWork(W, player, "State").robots.Minibot.swap, nil, "el Minibot no releva a nadie")
	W.buy(player, "Minibot")
	H.run(0.3)
	H.eq(data.coins, coins, "sin cobrar") H.eq(data.miners.Minibot, 0, "sin meterlo")
end)

H.case("los que van contigo no se relevan", function()
	local W, player, data = setup({ userId = 9411 })
	data.zones, data.mine.Slots, data.coins = 3, 0, 1e9
	give(W, player, data, "Minibot", 1, 1)
	H.eq(robotWork(W, player, "State").robots.Pulpotron.swap, nil, "a nadie")
	W.buy(player, "Pulpotron")
	H.run(0.3)
	H.eq(data.coins, 1e9, "no se cobra") H.eq(data.miners.Minibot, 1, "sigue contigo")
end)

H.case("«A TRABAJAR» con el equipo lleno: solo si gana más que alguno, y hace el mismo relevo", function()
	local W, player, data = setup({ userId = 9412 })
	data.zones, data.mine.Slots = 3, 0
	give(W, player, data, "Minibot", 1)
	data.minerLevels.Minibot = 2
	data.stored.Pulpotron, data.stored.Cangrebot = 1, 0
	H.eq(robotWork(W, player, "State").robots.Pulpotron.swap, "Minibot", "puede")
	H.eq(robotWork(W, player, "Relevo", "Pulpotron"), true, "sale")
	H.eq(data.miners.Pulpotron, 1, "trabaja") H.eq(data.stored.Pulpotron, 0, "ya no está guardado") H.eq(data.stored.Minibot, 1, "el otro descansa")
	H.eq(data.minerLevels.Pulpotron, 2, "con su nivel")
	H.eq(robotWork(W, player, "Relevo", "Minibot"), false, "al revés no")
	H.eq(data.miners.Pulpotron, 1, "nada cambia")
end)

-- Lo que se anuncia es lo que entra: MinerService y VentaRobotsService de verdad, con el mostrador lo más lejos
-- que puede estar (9 s de ida y 9 de vuelta).
for _, o in { { 2, 1, "Minibot", 0 }, { 6, 5, "TopoJefe", 5 }, { 12, 8, "MechaChatarra", 10 }, { 12, 3, "Coloso", 10 } } do
	H.case(string.format("media hora de verdad en la parcela %d con %d de %s a nivel %d: entra lo anunciado", o[1], o[2], o[3], o[4]), function()
		local W, player, data = setup({ userId = 9420 + o[1] * 10 + o[2] })
		local Sales, Packs = W.require("server/Services/VentaRobotsService"), W.require("shared/Config/MochilasRobots")
		data.zones, data.mine.Slots = o[1], o[2]
		give(W, player, data, o[3], o[2])
		data.minerLevels[o[3]] = o[4]
		H.run(5)
		local far = 0
		Sales.route = function() far += 1 return 9 end
		local said = robotWork(W, player, "State").total
		local mult = W.Formulas.coinMultiplier(data) * W.Formulas.sellBonus(data)
		local function all() return data.coins + (Packs.total(data)) * mult end
		local before, rocks = all(), data.rocksBroken
		for _ = 1, 1800 do H.run(1) end
		rocks = data.rocksBroken - rocks
		local wanted = 0
		for place, crew in W.RobotWork.crews(data, false) do wanted += (W.RobotWork.rate(data, place, crew)) * 1800 end
		local real = (all() - before) / 30
		print(string.format("        anunciado %.0f, de verdad %.0f monedas por minuto; rocas %d de %.0f; %d viajes", said, real, rocks, wanted, far))
		H.truthy(far > 0, "van a vender lejos")
		H.truthy(math.abs(rocks - wanted) <= 2 + o[2] + wanted * 0.01, "salen las rocas que tocan")
		H.truthy(math.abs(real / said - 1) < 0.1 + 1.5 / math.sqrt(rocks), "anunciado y real") -- el oro es raro: con pocas rocas, más azar
	end)
end

H.case("siguiendo la tarjeta en cada parcela: siempre algo que compense, y acaba avisando de que van a tope", function()
	local W, player, data = setup({ userId = 9409 })
	local Guia = W.require("shared/RobotGuia")
	local seen = {}
	for zone = 1, 12 do
		data.zones = zone
		local steps, worst = 0, 0
		while steps < 200 do
			data.coins = 1e15
			local p = Guia.paso(robotWork(W, player, "State"), data.coins)
			if p.que == "tope" then
				H.eq(p.zona, if zone < 12 then zone + 1 else nil, "nombra la siguiente")
				break
			end
			seen[p.que] = true
			H.eq(p.falta, 0, "con dinero no falta nada")
			H.truthy(p.gain and p.gain > 0, p.que .. " suma algo")
			worst = math.max(worst, (p.cost or 0) / p.gain)
			local before = W.RobotWork.total(data, false)
			if p.que == "enviar" then
				H.eq(robotWork(W, player, "Enviar", { id = p.id }), true, "a tu mina")
			elseif p.que == "comprar" then
				W.buy(player, p.id)
			elseif p.que == "sitio" then
				W.request(player, "UpgradeMine", "Slots", { precio = W.RobotWork.slotCost(data) })
			else
				H.eq(robotWork(W, player, "Upgrade", p.id, { precio = W.RobotWork.upgradeCost(data, p.id) }), true, "mejora")
			end
			H.run(0.3)
			H.truthy(p.que == "sitio" or W.RobotWork.total(data, false) > before, p.que .. " sube lo que ganan")
			steps += 1
		end
		H.truthy(steps < 200, "termina en la parcela " .. zone)
		H.truthy(worst <= 120.5, "nada tarda más de dos horas en pagarse: " .. worst)
		print(string.format("        parcela %d: %d pasos, %d robots, el más lento se paga en %.0f min", zone, steps, W.Formulas.minerCount(data), worst))
	end
	H.truthy(seen.comprar and seen.mejorar and seen.sitio and seen.enviar, "salen los cuatro tipos de paso")
end)

-- PARA QUÉ AHORRAN (pestaña MI MINA): las mismas cuentas que la puerta y que el hangar.
H.case("los tiempos cuentan el x2 de «Robots a tope» solo mientras dura", function()
	local W = setup()
	local Guia = W.require("shared/RobotGuia")
	local rng = Random.new(12)
	-- Minuto a minuto, a mano: lo que se junta con el premio y sin él.
	local function saved(minutes, perMinute, extra)
		local with = if extra then math.min(minutes, extra.segundos / 60) else 0
		return perMinute * ((if extra then extra.mult else 1) * with + (minutes - with))
	end
	local quick, slow = 0, 0
	for _ = 1, 400 do
		local perMinute, extra = rng:NextNumber() * 500 + 1, if rng:NextNumber() < 0.8 then { mult = 2, segundos = rng:NextInteger(1, 1200) } else nil
		local state = { zones = 1, drill = 1, coins = 0, upgrades = { Power = 0 } }
		local land = Guia.terreno(state, perMinute, extra)
		H.near(saved(land.minutos, perMinute, extra), land.falta, land.falta * 1e-9 + 1e-6, "en ese rato se junta justo lo que falta")
		local meca = Guia.meca(rng:NextInteger(0, 5000), 0, perMinute, extra)
		if meca.falta > 0 then
			H.near(saved(meca.minutos, perMinute, extra), meca.falta, meca.falta * 1e-9 + 1e-6, "y para el meca")
		end
		if extra then
			H.truthy(land.minutos <= Guia.terreno(state, perMinute).minutos, "con premio, nunca tarda más")
			H.truthy(land.minutos >= Guia.terreno(state, perMinute * 2).minutos - 1e-9, "ni menos que si durase siempre")
			if land.minutos * 60 <= extra.segundos then quick += 1 else slow += 1 end
		end
	end
	H.truthy(quick > 10 and slow > 10, "casos de los dos: " .. quick .. " y " .. slow)
	H.eq(Guia.terreno({ zones = 1, drill = 1, coins = 0, upgrades = { Power = 0 } }, 0, { mult = 2, segundos = 60 }).minutos, nil, "sin robots, ni con premio")
end)

H.case("el siguiente terreno: con lo que dice que falta se abre de verdad, y con menos no", function()
	local W = setup()
	local Guia, Fields, Drills = W.require("shared/RobotGuia"), W.require("shared/Config/Fields"), W.require("shared/Config/Drills")
	local Regiones, Formulas = W.require("shared/Config/Regiones"), W.require("shared/Formulas")
	local seen = {}
	for zones = 1, #Fields - 1 do
		for drill = 1, #Drills do
			for _, layers in { 0, 2.5, 6 } do
				for _, coins in { 0, 777, 1e13 } do
					local data = { zones = zones, drill = drill, coins = coins, upgrades = { Power = 0 }, capas = { [tostring(zones)] = layers } }
					local plan = Guia.terreno(data, 100)
					H.eq(plan.zona, zones + 1, "la que sigue")
					H.eq(plan.nombre, Fields[zones + 1].name, "por su nombre")
					H.eq(plan.capas, math.ceil(6 - layers), "capas que quedan")
					-- Se compran los taladros en orden, hasta el que dice.
					local bought, spent = { zones = zones, drill = drill, upgrades = data.upgrades, capas = data.capas }, 0
					while plan.taladro and Drills[bought.drill].name ~= plan.taladro do
						bought.drill += 1
						spent += Drills[bought.drill].price
					end
					H.eq(plan.falta, math.max(spent - coins, 0), "lo que falta es lo que cuestan")
					H.truthy(Regiones.falta(bought, zones + 1) ~= "taladro", "con ese taladro la puerta ya no pide otro")
					H.eq(Regiones.falta(bought, zones + 1) == nil, plan.capas == 0, "y solo quedan las capas")
					if plan.taladro then
						bought.drill -= 1
						H.eq(Formulas.basePower(bought) >= Fields[zones + 1].requiredPower, false, "con el de antes no se abre")
						seen.taladro = true
					else
						H.eq(plan.falta, 0, "sin taladro que comprar no falta nada")
						seen.vale = true
					end
					H.near(plan.minutos, plan.falta / 100, 1e-6, "lo que tardan ellos solos")
					H.truthy(plan.parte >= 0 and plan.parte <= 1, "barra")
				end
			end
		end
	end
	H.truthy(seen.taladro and seen.vale, "salen los dos casos")
	H.eq(Guia.terreno({ zones = #Fields, drill = 1, coins = 0, upgrades = { Power = 0 } }, 5), nil, "con todas abiertas, nada")
	H.eq(Guia.terreno({ zones = 1, drill = 1, coins = 0, upgrades = { Power = 0 } }, 0).minutos, nil, "sin robots no se promete un tiempo")
	H.eq(Guia.terreno({ coins = 0 }, 0).zona, 2, "una partida a medias no lo rompe")
end)

H.case("el próximo meca: su precio, lo que falta y cuánto tardan", function()
	local W = setup()
	local Guia, Catalogo = W.require("shared/RobotGuia"), W.require("shared/Mecha/MecaCatalogo")
	for level = 0, Catalogo.MAX - 1 do
		local plan = Guia.meca(1000, level, 50)
		H.eq(plan.id, level + 1, "de uno en uno")
		H.eq(plan.precio, Catalogo.precio(level + 1), "el precio del hangar")
		H.eq(plan.falta, plan.precio - 1000, "lo que falta")
		H.near(plan.minutos, plan.falta / 50, 1e-6, "lo que tardan ellos solos")
		H.eq(plan.nombre, Catalogo.nombre(level + 1), "su nombre")
	end
	H.eq(Guia.meca(1e15, 0, 50).falta, 0, "con de sobra no falta nada")
	H.eq(Guia.meca(0, Catalogo.MAX, 50), nil, "con todos, nada")
end)

H.case("el tiempo se lee de un vistazo", function()
	local W = setup()
	local Guia = W.require("shared/RobotGuia")
	for _, c in {
		{ 0.2, "1 min" }, { 1, "1 min" }, { 1.2, "unos 2 min" }, { 28, "unos 28 min" }, { 59, "unos 59 min" }, { 59.5, "1 h" }, { 89, "1 h" }, { 91, "unas 2 h" },
		{ 180, "unas 3 h" }, { 35 * 60, "unas 35 h" }, { 36 * 60, "unos 2 días" }, { 60 * 1440, "unos 60 días" },
	} do
		H.eq(Guia.tiempo(c[1]), c[2], tostring(c[1]) .. " minutos")
	end
	H.eq(Guia.tiempo(nil), nil, "sin dato")
	H.eq(Guia.tiempo(0 / 0), nil, "ni un número raro")
	H.eq(Guia.tiempo(math.huge), nil, "ni infinito")
	H.eq(Guia.tiempo(61 * 1440), nil, "más de dos meses no anima a nadie")
end)

H.finish("Ventana de robots")
