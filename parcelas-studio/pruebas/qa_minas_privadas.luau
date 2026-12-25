-- MINAS PRIVADAS: sitios según las parcelas, botín solo de lo desbloqueado, ENVIAR, RECOGER, un único pago por mochila,
-- dueño, partidas antiguas y más jugadores que minas. RobotWork, MinerService, VentaRobotsService y PlotService reales.
-- CFRAME REAL (correr.js lo cambia): las minas de la prueba miran cada una a un lado, como en el mapa.
local V = H.Vector3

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
		rewrite = function(part, text) part.Texto = text end,
	}
	-- o.taller: la primera mina ya tiene su taller cuando arranca GameService, que es quien lo escucha.
	local shop = if o.taller then { { id = 1, prompt = Instance.new("ProximityPrompt") } } else nil
	local W = H.server({ backend = o.backend, name = o.name, realMissions = o.realMissions, plots = shop, extraStubs = { ["shared/Models"] = modelStub } })
	W.STUBS["server/Services/PlotService"] = nil -- el de verdad
	local map = W.STUBS["server/Services/MapService"]
	map.fieldAt = function() return nil end
	map.fields = {}
	map.PLOT_FLOOR = 0.6
	for i = 1, o.plots or 0 do
		local at = CFrame.new(1000 + i * 200, 4, 400) * CFrame.Angles(0, i * math.pi / 2, 0)
		local model = Instance.new("Model", W.workspace)
		model.Name = "Mina" .. i
		local sign = Instance.new("Part", model)
		sign.Name = "NameSign"
		local prompt = if map.plots[i] then map.plots[i].prompt else Instance.new("ProximityPrompt", model)
		map.plots[i] = { id = i, cf = at, model = model, sign = sign, prompt = prompt }
		local counter = Instance.new("Part", W.workspace)
		counter.Name = "Vender"
		counter.CFrame = at * CFrame.new(10, 1.5, -36) * CFrame.Angles(0, math.pi, 0) -- como en el mapa, mirando a la mina
		counter.Position = counter.CFrame.Position
		counter.Size = V.new(10, 3, 2.4)
		table.insert(map.sellPoints, counter)
	end
	return W
end
-- GameService ya pide PlotService al arrancar: hay que quitar el doble antes. H.server lo monta todo, así que el
-- servicio real entra por extraStubs con una función que lo carga.
local function server(o)
	local real
	local proxy = setmetatable({}, { __index = function(_, k)
		return real[k]
	end })
	o = o or {}
	local W
	local modelRows = {}
	W = (function()
		local old = H.server
		H.server = function(opts)
			opts.extraStubs["server/Services/PlotService"] = proxy
			return old(opts)
		end
		local ok, result = pcall(setup, o)
		H.server = old
		assert(ok, result)
		return result
	end)()
	W.STUBS["server/Services/PlotService"] = nil
	real = W.require("server/Services/PlotService")
	W.STUBS["server/Services/PlotService"] = proxy
	W.Plots = real
	W.G.RaycastParams = { new = function() return {} end }
	W.MS = W.require("server/Services/MinerService")
	W.MS.start()
	H.run(0)
	W.RobotWork = W.require("shared/RobotWork")
	W.Miners = W.require("shared/Config/Miners")
	W.Packs = W.require("shared/Config/MochilasRobots")
	W.Sales = W.require("server/Services/VentaRobotsService")
	return W
end
local function ask(W, player, action, arg)
	local remote = W.remotes.Request.Parent:FindFirstChild("RobotWork")
	local result
	task.spawn(function()
		result = table.pack(remote.OnServerInvoke(player, action, arg))
	end)
	H.run(0.2)
	return table.unpack(result or {}, 1, result and result.n or 0)
end
local function start(W, o)
	local player, data = W.join({ userId = o.userId or 9700, position = V.new(0, 5, 0) })
	data.zones = o.zones or 2
	data.mine.Slots = o.slots or 5
	if o.sold then -- ya ha vendido alguna vez: la primera carga de su vida sale al puesto a los 4 segundos
		data.silo.trips, data.silo.sold, data.silo.autoSold = 1, 1, 1
	end
	for id, n in o.robots or { Minibot = 2 } do
		data.miners[id] = n
	end
	W.GS.MinersChangedFire(player)
	H.run(2.1) -- la ronda de cada dos segundos reparte la mina
	return player, data
end
local function modelOf(W, player, key)
	for _, m in W.workspace.Miners:GetChildren() do
		if m:GetAttribute("OwnerId") == player.UserId and m:GetAttribute("Reparto") == key then
			return m
		end
	end
	return nil
end
local function bagWorth(W, data, key)
	return (W.Packs.sum(data.silo.bags[key]))
end

local RW = server({ name = "reglas" })
local RobotWork, Fields, Miners = RW.RobotWork, RW.Fields, RW.Miners
local function fake(o)
	return { zones = o.zones or 1, miners = o.miners or {}, followers = o.followers or {}, stored = {}, minerLevels = {}, mine = { Slots = 10, Level = 0, Respawn = 0, Escort = 0 }, robotMine = o.robotMine, minasPrivadas = o.minas, dex = {} }
end

H.case("sitios: ninguno con una parcela, y uno, dos, tres y cuatro con 2, 5, 8 y 11", function()
	local want = { 0, 1, 1, 1, 2, 2, 2, 3, 3, 3, 4, 4 }
	for zones, n in want do
		H.eq((RobotWork.seats(fake({ zones = zones }))), n, "con " .. zones .. " parcelas")
	end
	H.eq(select(2, RobotWork.seats(fake({ zones = 1 }))), 2, "se abre con la segunda")
	H.eq(select(2, RobotWork.seats(fake({ zones = 12 }))), nil, "y al final ya no hay más")
end)

H.case("el botín sale de todas las parcelas abiertas y de ninguna cerrada", function()
	local rng = Random.new(5)
	for zones = 1, #Fields do
		local seen = {}
		for _ = 1, 1500 do
			local def, zone = RobotWork.loot(fake({ zones = zones }), rng:NextNumber(), rng:NextNumber())
			H.truthy(zone >= 1 and zone <= zones, "zona " .. zone .. " con " .. zones .. " abiertas")
			H.truthy(table.find(Fields[zone].rocks, def), "el mineral es de esa zona")
			seen[zone] = true
		end
		for zone = 1, zones do
			H.truthy(seen[zone], "con " .. zones .. " abiertas también sale lo de la " .. zone)
		end
	end
	local last = select(2, RobotWork.loot(fake({ zones = 3 }), 0.9999999, 0.9999999))
	H.eq(last, 3, "la tirada más alta no se sale")
end)

H.case("en la mina, un 20 % más que en tu mejor parcela", function()
	local data = fake({ zones = 4, miners = { Minibot = 1 }, minas = { robots = { Minibot = 1 } } })
	local out = fake({ zones = 4, miners = { Minibot = 1 } })
	H.near(RobotWork.total(data) / RobotWork.total(out), 1.2, 1e-9, "ganancia")
	H.near(RobotWork.share(data).Minibot, (RobotWork.total(data)), 1e-9, "la tienda enseña lo mismo")
end)

H.case("con cualquier partida, cada robot está en un solo sitio y nunca sobran en la mina", function()
	local rng = Random.new(11)
	local ids = { "Minibot", "Topo", "Dron", "Excavadora", "MechaDorado" }
	local junk = { -3, 0, 1, 2, 5, 99, 1.7, 0 / 0, math.huge, "2", true, {} }
	for _ = 1, 4000 do
		local data = fake({ zones = rng:NextInteger(1, 12), minas = { robots = {} } })
		for _, id in ids do
			data.miners[id] = rng:NextInteger(0, 3)
			data.followers[id] = rng:NextInteger(0, 2)
			data.minasPrivadas.robots[id] = junk[rng:NextInteger(1, #junk)]
		end
		data.minasPrivadas.robots.NoExiste = 4
		local inside, used = RobotWork.inside(data)
		H.truthy(used <= RobotWork.seats(data), "no pasan de los sitios")
		local crews = RobotWork.crews(data)
		local total, sum = 0, 0
		for place, crew in crews do
			for id, n in crew do
				total += n
				H.truthy(n == math.floor(n) and n > 0, "enteros")
				if place == RobotWork.PRIVATE then
					H.eq(n, inside[id], "los de la mina")
				end
			end
		end
		for id, n in data.miners do
			sum += n - math.min(data.followers[id], n)
			local where = { conmigo = 0, privada = 0, parcela = 0 }
			for i = 1, n do
				local site = RobotWork.siteOf(data, id, i)
				where[if type(site) == "number" then "parcela" else site] += 1
			end
			H.eq(where.conmigo, math.min(data.followers[id], n), "los que acompañan")
			H.eq(where.privada, inside[id] or 0, "los de dentro")
		end
		H.eq(total, sum, "robots trabajando")
	end
end)

H.case("el relevo pasa también el sitio de la mina", function()
	local data = fake({ zones = 2, miners = { Minibot = 1 }, minas = { robots = { Minibot = 1 } } })
	RobotWork.relieve(data, "Minibot", "Excavadora")
	H.eq(RobotWork.inside(data).Excavadora, 1, "el nuevo está en la mina")
	H.eq(RobotWork.inside(data).Minibot, nil, "y el otro no")
	local two = fake({ zones = 2, miners = { Minibot = 2 }, minas = { robots = { Minibot = 1 } } })
	RobotWork.relieve(two, "Minibot", "Excavadora")
	H.eq(RobotWork.inside(two).Minibot, 1, "si queda otro, el de la mina sigue")
end)

H.case("partidas antiguas: «privada» como parcela y sin ficha de mina, sin perder a nadie", function()
	local data = fake({ zones = 3, miners = { Minibot = 2, Topo = 1 }, robotMine = { Minibot = "privada", Topo = 2 } })
	local crews = RobotWork.crews(data)
	H.eq(crews[3].Minibot, 2, "los de la mina antigua, a la mejor parcela")
	H.eq(crews[2].Topo, 1, "el que tenía parcela sigue en ella")
	H.eq(crews.privada, nil, "nadie en la mina sin mandarlo")
	for _, broken in { 7, "x", { robots = 3 }, { robots = {}, viajes = 0 / 0, ganado = -4 } } do
		data.minasPrivadas = broken
		RobotWork.crews(data)
		local mina = RobotWork.mina(data)
		H.eq(mina.viajes, 0, "viajes arreglado")
		H.eq(mina.ganado, 0, "ganado arreglado")
	end
end)

H.case("ENVIAR comprueba todo en el servidor", function()
	local W = server({ name = "enviar", plots = 2 })
	local player, data = start(W, { zones = 1, robots = { Minibot = 1 } })
	local ok, text = ask(W, player, "Enviar", { id = "Minibot" })
	H.eq(ok, false, "con una parcela está cerrada")
	H.truthy(text and text:find("segunda"), "y dice cuándo se abre: " .. tostring(text))
	H.eq(W.Plots.get(player), nil, "sin mina en el valle todavía")
	data.zones = 2
	H.run(2.1)
	H.truthy(W.Plots.get(player), "al abrir la segunda le toca una mina")
	for _, bad in { "nil", 5, "Minibot", {}, { id = 3 }, { id = "NoExiste" }, { id = {} } } do
		H.eq((ask(W, player, "Enviar", if bad == "nil" then nil else bad)), false, "petición rara")
	end
	H.eq((ask(W, player, "Enviar", { id = "Topo" })), false, "un robot que no es suyo")
	H.eq(select(2, RobotWork.inside(data)), 0, "nadie dentro todavía")
	H.eq((ask(W, player, "Enviar", { id = "Minibot" })), true, "el suyo, sí")
	H.eq(data.minasPrivadas.robots.Minibot, 1, "apuntado")
	local model = modelOf(W, player, "Minibot:1")
	H.eq(model:GetAttribute("Privada"), true, "su modelo lo dice")
	H.eq(model:GetAttribute("Mina"), 0, "y no está en ninguna parcela")
	H.eq((ask(W, player, "Enviar", { id = "Minibot" })), false, "ya está dentro")
	data.miners.Topo = 1
	W.GS.MinersChangedFire(player)
	H.eq((ask(W, player, "Enviar", { id = "Topo" })), false, "con dos parcelas solo cabe uno")
	H.eq(select(2, RobotWork.inside(data)), 1, "sigue habiendo uno")
end)

H.case("ENVIAR saca del almacén o de tu lado, y si no cabe no mueve nada", function()
	local W = server({ name = "origen", plots = 1 })
	local player, data = start(W, { zones = 5, robots = { Minibot = 1 }, slots = 0 })
	data.stored.Topo = 1
	W.GS.MinersChangedFire(player)
	H.eq((ask(W, player, "Enviar", { id = "Topo" })), false, "sin sitio de trabajo no sale del almacén")
	H.eq(data.stored.Topo, 1, "sigue guardado")
	H.eq(data.miners.Topo, nil, "y no trabaja")
	data.mine.Slots = 4
	H.eq((ask(W, player, "Enviar", { id = "Topo" })), true, "con sitio, sí")
	H.eq(data.stored.Topo, 0, "salió del almacén")
	H.eq(data.miners.Topo, 1, "y trabaja")
	data.followers.Minibot = 1
	W.GS.MinersChangedFire(player)
	H.eq((ask(W, player, "Enviar", { id = "Minibot" })), true, "el que te acompaña también puede ir")
	H.eq(data.followers.Minibot, 0, "y deja de acompañarte")
	H.eq(RobotWork.inside(data).Minibot, 1, "está dentro")
	H.eq((ask(W, player, "Work", { id = "Minibot", where = "conmigo" })), true, "vuelve contigo")
	H.eq(RobotWork.inside(data).Minibot, nil, "y deja la mina")
	H.eq((ask(W, player, "Work", { id = "Topo", where = 1 })), true, "a una parcela")
	H.eq(select(2, RobotWork.inside(data)), 0, "la mina queda vacía")
	H.eq((ask(W, player, "Work", { id = "Topo", where = "privada" })), true, "la forma antigua también envía")
	H.eq(RobotWork.inside(data).Topo, 1, "y está dentro")
end)

H.case("pican, cargan y venden solos, y lo que sacan es de parcelas abiertas", function()
	local W = server({ name = "ciclo", plots = 1 })
	local player, data = start(W, { zones = 2, robots = { Minibot = 1 } })
	data.silo.trips, data.silo.sold, data.silo.autoSold = 1, 1, 1 -- que no sea la primera venta, que va más rápido
	ask(W, player, "Enviar", { id = "Minibot" })
	local allowed = {}
	for zone = 1, 2 do
		for _, def in Fields[zone].rocks do
			allowed[def.id] = true
		end
	end
	local before, seen, sold = data.coins, 0, H.mark()
	for _ = 1, 600 do
		H.run(0.5)
		for id in data.silo.bags["Minibot:1"] or {} do
			H.truthy(allowed[id], "mineral de una parcela cerrada: " .. id)
			seen += 1
		end
	end
	H.truthy(seen > 0, "lleva mineral")
	local coins = data.coins - before
	local perMinute = RobotWork.total(data) * 60 * W.Formulas.coinMultiplier(data) * W.Formulas.sellBonus(data)
	H.near(coins / 5, perMinute, perMinute * 0.25, "cobra lo anunciado en cinco minutos")
	H.near(data.minasPrivadas.ganado, coins, 1, "y se apunta a la mina")
	local sales = H.sent("RobotVenta", player, sold)
	H.truthy(#sales > 0, "avisa de cada venta")
	for _, args in sales do
		H.eq(args[1].privada, true, "y de que es de la mina")
	end
end)

H.case("RECOGER vende en el acto y una sola vez, vaya por donde vaya", function()
	local W = server({ name = "recoger", plots = 1 })
	local player, data = start(W, { zones = 2, robots = { Minibot = 1 } })
	H.eq((ask(W, player, "Recoger", {})), false, "vacía no hay nada que recoger")
	local rng = Random.new(3)
	local phases = {}
	for round = 1, 60 do
		H.eq((ask(W, player, "Enviar", { id = "Minibot" })), true, "enviado")
		H.run(5 + rng:NextNumber() * 80)
		local phase = W.Sales.trip(data, os.clock(), "Minibot:1")
		phases[phase or "pica"] = true
		-- la petición espera un hueco entre dos: se mira justo antes de cobrar
		local remote = W.remotes.Request.Parent:FindFirstChild("RobotWork")
		local worth = bagWorth(W, data, "Minibot:1") * W.Formulas.coinMultiplier(data) * W.Formulas.sellBonus(data) + data.silo.rest
		local coins, viajes = data.coins, data.minasPrivadas.viajes
		local ok, _, info = remote.OnServerInvoke(player, "Recoger", if round % 2 == 0 then {} else { id = "Minibot" })
		H.eq(ok, true, "recogido")
		H.eq(data.coins - coins, math.floor(worth + 1e-6), "cobra justo lo que llevaba")
		H.eq(info.cobrado, data.coins - coins, "y lo dice")
		H.eq(data.silo.bags["Minibot:1"], nil, "mochila vacía")
		H.eq(data.minasPrivadas.viajes, viajes + 1, "un viaje más")
		local again = data.coins
		H.run(0.2)
		H.eq((remote.OnServerInvoke(player, "Recoger", {})), false, "repetir no recoge nada")
		H.truthy(data.coins - again < worth + 2 and data.miners.Minibot == 1, "ni cobra ni pierde al robot")
		H.run(0.2)
	end
	H.truthy(phases.pica and (phases.va or phases.vuelve), "probado picando y de camino")
end)

H.case("ni una moneda de más ni de menos en una hora de idas y venidas", function()
	local W = server({ name = "cuentas", plots = 1 })
	local player, data = start(W, { zones = 8, robots = { Minibot = 2, Topo = 1, Dron = 1 }, slots = 6 })
	local deposited, real = 0, W.Packs.deposit
	for _, bag in data.silo.bags do
		deposited += (W.Packs.sum(bag)) -- lo que ya llevaban
	end
	W.Packs.deposit = function(v, key, id, value, n)
		local put = real(v, key, id, value, n)
		if put > 0 then
			deposited += value * put
		end
		return put
	end
	local rng, ids = Random.new(21), { "Minibot", "Topo", "Dron" }
	local start0 = data.coins
	for _ = 1, 900 do
		H.run(rng:NextNumber() * 6)
		local id, roll = ids[rng:NextInteger(1, 3)], rng:NextNumber()
		if roll < 0.35 then
			ask(W, player, "Enviar", { id = id })
		elseif roll < 0.6 then
			ask(W, player, "Recoger", if roll < 0.45 then {} else { id = id })
		elseif roll < 0.7 then
			ask(W, player, "Mejores")
		elseif roll < 0.8 then
			ask(W, player, "Work", { id = id, where = if roll < 0.75 then "conmigo" else "mejor" })
		end
		local _, used = RobotWork.inside(data)
		H.truthy(used <= 3, "nunca más de tres")
		H.eq(data.miners.Minibot + data.miners.Topo + data.miners.Dron, 4, "siempre cuatro robots")
	end
	local bags = 0
	for _, bag in data.silo.bags do
		bags += (W.Packs.sum(bag))
	end
	local mult = W.Formulas.coinMultiplier(data) * W.Formulas.sellBonus(data)
	H.near(data.coins - start0 + data.silo.rest + bags * mult, deposited * mult, 2, "lo cobrado y lo que llevan es lo que han sacado")
	H.truthy(data.coins > start0, "y han ganado algo")
	W.Packs.deposit = real
end)

local function flat(value): string -- la partida entera en un texto, siempre en el mismo orden
	if type(value) ~= "table" then
		return tostring(value)
	end
	local rows = {}
	for k, v in value do
		table.insert(rows, tostring(k) .. "=" .. flat(v))
	end
	table.sort(rows)
	return "{" .. table.concat(rows, ",") .. "}"
end

-- josemi, 25-12: recoger con la partida ya guardada para viajar contestaba «+55» y no quedaba en ningún sitio.
H.case("con la partida camino de otro mapa no se mueve ni se cobra nada, y al llegar se paga una vez", function()
	local backend = H.newBackend()
	local W = server({ name = "viaje1", plots = 1, backend = backend })
	local player, data = start(W, { zones = 5, robots = { Minibot = 1, Topo = 1 }, sold = true })
	ask(W, player, "Enviar", { id = "Minibot" })
	H.run(10)
	data.stored.Dron, data.coins = 1, 1e6
	H.truthy(W.DS.prepareTeleport(player), "guardada para viajar")
	local coins, worth = data.coins, W.Sales.worth(data, { "Minibot:1" })
	H.truthy(worth > 0, "lleva algo")
	for _, case in {
		{ "Recoger", {} }, { "Recoger", { id = "Minibot" } }, { "Enviar", { id = "Topo" } }, { "Mejores" },
		{ "Work", { id = "Topo", where = "conmigo" } }, { "Relevo", "Dron" }, { "Upgrade", "Minibot" },
	} do
		local bags = data.silo.bags
		data.silo.bags = nil -- siguen picando: lo que llevan se mira aparte
		local before = flat(data)
		data.silo.bags = bags
		local from = H.mark()
		local ok, message = ask(W, player, case[1], case[2])
		H.eq(ok, false, case[1] .. " no se da por hecho")
		H.eq(type(message), "string", case[1] .. " dice por qué")
		local said = H.sent("Notify", player, from)
		H.eq(said[1] and said[1][1], message, case[1] .. ": y el jugador lo lee")
		H.eq(data.silo.bags, bags, case[1] .. ": las mochilas, en su sitio")
		data.silo.bags = nil
		H.eq(flat(data), before, case[1] .. " no toca nada")
		data.silo.bags = bags
	end
	H.truthy(ask(W, player, "State").mina, "mirar sí se puede")
	local from = H.mark()
	H.eq((W.request(player, "BuyMiner", "Topo", { precio = 1 })), false, "comprar tampoco")
	H.eq(#H.sent("Notify", player, from), 1, "y también se le dice")
	H.eq((W.request(player, "UpgradeMine", "Slots", { precio = RobotWork.slotCost(data) })), false, "ni un sitio más")
	H.run(100)
	H.eq(data.coins, coins, "ni se vende solo")
	W.leave(player)
	local W2 = server({ name = "viaje2", plots = 1, backend = backend })
	local again, saved = W2.join({ userId = 9700, position = V.new(0, 5, 0) })
	H.run(2.1)
	H.eq(saved.coins, coins, "llega con las monedas que tenía")
	H.near(W2.Sales.worth(saved, { "Minibot:1" }), worth, 2, "y la mochila sin cobrar")
	local start1 = saved.coins
	local promised = W2.Sales.worth(saved, { "Minibot:1" })
	local ok, _, info = W2.remotes.Request.Parent:FindFirstChild("RobotWork").OnServerInvoke(again, "Recoger", {})
	H.eq(ok, true, "allí sí se recoge")
	H.eq(info.cobrado, promised, "lo prometido")
	H.eq(saved.coins - start1, promised, "una sola vez")
end)

-- El almacén copia la partida y tarda 12 s en contestar: ya está cerrada, pero aún no consta como viaje (Codex, 25-12).
H.case("mientras la partida se guarda para irse, los robots ni cobran ni producen; si el viaje falla, siguen", function()
	local saved, slow, fake = {}, false, {}
	function fake:UpdateAsync(key, change)
		local new = change(H.deepCopy(saved[key]), {})
		saved[key] = if new == nil then saved[key] else H.deepCopy(new)
		if slow then
			slow = false
			H.task.wait(12)
		end
		return H.deepCopy(new)
	end
	local W = server({ name = "guardando", plots = 1 })
	W.G.game:GetService("RunService").IsStudio = function() return true end
	W.DS.useTestStore(fake)
	local player, data = start(W, { zones = 5, robots = { Minibot = 2, Topo = 1 }, sold = true })
	ask(W, player, "Enviar", { id = "Minibot" })
	-- El Topo te acompaña y tiene una roca al lado.
	data.followers.Topo = 1
	local field = Instance.new("Model", W.workspace)
	local rock = Instance.new("Part", Instance.new("Folder", field))
	rock.Parent.Name = "Rocks"
	rock.Position = V.new(3, 1, 0)
	for name, value in { Radius = 2, Height = 3, SpawnPos = V.new(3, 0, 0), FieldId = 1 } do
		rock:SetAttribute(name, value)
	end
	rock:AddTag("Rock")
	local map = W.STUBS["server/Services/MapService"]
	map.fields[1], map.fieldAt = field, function() return 1 end
	local hits = 0
	W.GS.damageRock = function() hits += 1 return nil end
	W.GS.MinersChangedFire(player)
	H.run(30)
	H.truthy(hits > 0, "el que te acompaña pica")
	local function books()
		return flat({ data.coins, data.silo, data.rocksBroken, data.minasPrivadas, data.lifetimeEarned }) .. " golpes " .. hits
	end
	local id
	slow = true
	H.task.spawn(function() id = W.DS.prepareTeleport(player) end)
	H.run(0.1)
	H.eq(W.DS.abierta(player), false, "cerrada")
	H.eq(W.DS.isTeleporting(player), false, "y aún no consta como viaje")
	local before, coins, struck = books(), data.coins, hits
	H.run(11)
	H.eq(books(), before, "nada cambia mientras se guarda")
	H.run(60)
	H.truthy(id, "guardada")
	H.eq(books(), before, "ni ya de viaje")
	W.DS.cancelTeleport(player)
	H.run(120)
	H.truthy(data.coins > coins, "si el viaje falla, siguen y cobran")
	H.truthy(hits > struck, "y el que te acompaña vuelve a picar")
end)

-- josemi, 25-12: con un resto de 0,8 y un lote de 5,4 anunciaba 5 y pagaba 6.
H.case("lo que llevan encima es, moneda a moneda, lo que se cobra al recogerlos", function()
	local W = server({ name = "resto", plots = 1 })
	local player, data = start(W, { zones = 12, robots = { Minibot = 1, Topo = 1, Dron = 1, Buzo = 1 }, sold = true })
	local mult = W.Formulas.coinMultiplier(data) * W.Formulas.sellBonus(data)
	local mine = W.RobotWork.mina(data)
	local ids = { "Minibot", "Topo", "Dron", "Buzo" }
	local rng = Random.new(41)
	for round = 1, 3000 do
		mine.robots = { Minibot = 1, Topo = 1, Dron = 1, Buzo = 1 }
		data.silo.bags = {}
		local n = if round == 1 then 1 else rng:NextInteger(1, 4)
		data.silo.rest = if round == 1 then 0.8 else rng:NextNumber()
		data.goldenHour = nil
		for i = 1, n do
			local coins = if round == 1 then 5.4 elseif rng:NextNumber() < 0.4 then rng:NextNumber() * 0.9 else rng:NextNumber() * 10 ^ rng:NextInteger(1, 7)
			data.silo.bags[ids[i] .. ":1"] = { Piedra = { n = 1, coins = coins / mult } }
		end
		local promised, before = W.MS.state(player, data).mina.botin, data.coins
		if round == 1 then
			H.eq(promised, 6, "el caso de Codex")
		end
		local paid = W.Sales.collect(player, data, { "Buzo:1", "Dron:1", "Minibot:1", "Topo:1" })
		H.eq(paid, promised, "ronda " .. round)
		H.eq(data.coins - before, promised, "y es lo que entra")
	end
end)

H.case("salir y volver a entrar: mismos robots, misma mochila, mismos sitios", function()
	local backend = H.newBackend()
	local W = server({ name = "sesion1", plots = 1, backend = backend })
	local player, data = start(W, { zones = 5, robots = { Minibot = 1, Topo = 1 } })
	ask(W, player, "Enviar", { id = "Minibot" })
	ask(W, player, "Enviar", { id = "Topo" })
	H.run(20)
	local bag = bagWorth(W, data, "Minibot:1")
	H.truthy(bag > 0, "sale con carga")
	W.leave(player)
	H.eq(W.Plots.ownerOf(1), nil, "la mina queda libre")
	H.eq(W.STUBS["server/Services/MapService"].plots[1].sign.Texto, "MINA LIBRE", "y el cartel lo dice")
	local W2 = server({ name = "sesion2", plots = 1, backend = backend })
	local again, saved = W2.join({ userId = 9700, position = V.new(0, 5, 0) })
	H.eq(saved.miners.Minibot, 1, "el Minibot")
	H.eq(saved.miners.Topo, 1, "el Topo")
	H.eq(select(2, W2.RobotWork.inside(saved)), 2, "los dos en la mina")
	H.near(bagWorth(W2, saved, "Minibot:1"), bag, 1e-6, "con lo que llevaba")
	H.truthy(W2.Plots.get(again), "y vuelve a tener mina")
end)

H.case("más jugadores que minas: ganan lo mismo y heredan la primera que quede libre", function()
	local W = server({ name = "llenas", plots = 1 })
	local a, da = start(W, { userId = 9701, robots = { Minibot = 1 } })
	local b, db = start(W, { userId = 9702, robots = { Minibot = 1 } })
	H.truthy(W.Plots.get(a), "el primero tiene mina")
	H.eq(W.Plots.get(b), nil, "el segundo no")
	H.eq((ask(W, b, "Enviar", { id = "Minibot" })), true, "pero puede enviar")
	ask(W, a, "Enviar", { id = "Minibot" })
	H.near((RobotWork.total(db)), (RobotWork.total(da)), 1e-9, "y gana igual")
	H.eq(W.MS.state(b, db).mina.libre, false, "la ventana lo sabe")
	H.eq(W.MS.state(a, da).mina.libre, true, "y la del otro también")
	W.leave(a)
	H.run(2.1)
	H.truthy(W.Plots.get(b), "al irse el primero, le toca")
	H.eq(W.Plots.ownerOf(1), b, "a su nombre")
	H.eq(modelOf(W, b, "Minibot:1"):GetAttribute("Privada"), true, "su robot está allí")
end)

H.case("lo que recibe la ventana y los atributos del jugador", function()
	local W = server({ name = "ventana", plots = 1 })
	local player, data = start(W, { zones = 5, robots = { Minibot = 1, Topo = 1 } })
	ask(W, player, "Mejores")
	H.run(2.1)
	local mina = W.MS.state(player, data).mina
	H.eq(mina.abierta, true, "abierta")
	H.eq(mina.sitios, 2, "dos sitios")
	H.eq(mina.usados, 2, "los dos llenos")
	H.eq(mina.siguiente, 8, "el siguiente, con ocho parcelas")
	H.eq(mina.bonus, 1.2, "un 20 % más")
	H.truthy(mina.porMinuto > 0, "monedas por minuto")
	H.eq(player:GetAttribute("MinaPrivada"), true, "MinaPrivada")
	H.eq(player:GetAttribute("MinaSitios"), 2, "MinaSitios")
	H.eq(player:GetAttribute("MinaRobots"), 2, "MinaRobots")
	H.eq(W.MS.state(player, data).total, math.floor(RobotWork.total(data) * 60 * W.Formulas.coinMultiplier(data) * W.Formulas.sellBonus(data)), "el total cuenta la mina")
	H.run(30)
	H.truthy(player:GetAttribute("MinaBotin") > 0, "MinaBotin sube solo")
end)

-- Lo que promete la ventana (josemi, 25-12: que nunca recomiende empeorar): cada ENVIAR y MEJORES suma lo que dice.
H.case("ENVIAR y MEJORES suman lo que anuncian y nunca bajan lo que gana el equipo", function()
	local W = server({ name = "anuncio", plots = 1 })
	local rng = Random.new(77)
	local ids = { "Minibot", "Topo", "Dron", "Setabomba", "Buzo", "Geodron", "Recicladora", "Nubetron", "Leviatan" }
	local player, data = start(W, { zones = 12, robots = { Minibot = 1 } })
	local sends, bests = 0, 0
	for round = 1, 60 do
		data.zones = rng:NextInteger(2, 12)
		data.miners, data.stored, data.followers, data.minerLevels, data.robotMine = {}, {}, {}, {}, {}
		data.minasPrivadas = { robots = {}, viajes = 0, ganado = 0 }
		data.mine.Slots = rng:NextInteger(0, 9)
		local room = W.Formulas.mineSlots(data)
		for _ = 1, rng:NextInteger(1, 8) do
			local id = ids[rng:NextInteger(1, #ids)]
			if W.Formulas.minerCount(data) < room then
				data.miners[id] = (data.miners[id] or 0) + 1
			else
				data.stored[id] = (data.stored[id] or 0) + 1
			end
			data.minerLevels[id] = rng:NextInteger(0, 10)
			if rng:NextNumber() < 0.25 then data.robotMine[id] = rng:NextInteger(1, data.zones) end
		end
		for id, count in data.miners do
			if W.Formulas.escortCount(data) < W.Formulas.maxEscorts(data) and rng:NextNumber() < 0.4 then data.followers[id] = 1 end
			if rng:NextNumber() < 0.2 then data.minasPrivadas.robots[id] = 1 end
		end
		local mult = 60 * W.Formulas.coinMultiplier(data) * W.Formulas.sellBonus(data)
		local id = ids[rng:NextInteger(1, #ids)]
		W.GS.MinersChangedFire(player)
		H.run(0.2)
		local packet = ask(W, player, "State")
		local before = RobotWork.total(data)
		local best = round % 3 == 0
		local promised = if best then packet.mina.mejores else packet.robots[id] and packet.robots[id].mineGain or 0
		H.run(0.2)
		local ok = ask(W, player, if best then "Mejores" else "Enviar", if best then nil else { id = id })
		local gained = (RobotWork.total(data) - before) * mult
		if ok then
			H.near(gained, promised, math.max(1e-6 * math.abs(promised), 0.01), "suma lo anunciado")
			H.truthy(gained > 0, "y nunca baja")
			if best then bests += 1 else sends += 1 end
		else
			H.near(promised, 0, 0.01, "si no se puede, no lo promete")
		end
	end
	H.truthy(sends > 8 and bests > 4, "se han probado los dos: " .. sends .. " y " .. bests)
end)

H.case("«Robots a tope»: el total, MI MINA y cada robot dicen lo que se gana de verdad mientras dura", function()
	-- josemi, 25-12: con el x2 durante seis minutos se producían 41,34 por minuto y la ventana seguía marcando 20.
	local W = server({ name = "a tope", plots = 1 })
	local player, data = start(W, { zones = 2, robots = { Minibot = 1 }, sold = true })
	H.eq((ask(W, player, "Enviar", { id = "Minibot" })), true)
	H.run(0.5)
	local function last(mark)
		local list = H.sent("RobotState", player, mark)
		local call = list[#list]
		return call and (call[1] or call.args[1]), #list
	end
	local plain = ask(W, player, "State")
	local rate = RobotWork.total(data) * 60 * W.Formulas.coinMultiplier(data) * W.Formulas.sellBonus(data)
	H.eq(plain.total, math.floor(rate)) H.eq(plain.normal, plain.total) H.eq(plain.ventaja, nil, "sin premio, nada que contar")
	local function holds()
		local sum = 0
		for _, bag in data.silo.bags do
			sum += (W.Packs.sum(bag))
		end
		return data.coins + data.silo.rest + sum * W.Formulas.coinMultiplier(data) * W.Formulas.sellBonus(data)
	end
	local mark, from = H.mark(), holds()
	data.boosts = { robots = 360 } -- LuckyService descuenta el tiempo jugado
	H.run(2.5)
	local packet, sent = last(mark)
	H.eq(sent, 1, "la ventana se entera sola, una vez")
	H.eq(packet.total, math.floor(rate * 2), "el total") H.eq(packet.mina.porMinuto, math.floor(rate * 2), "MI MINA")
	H.eq(packet.robots.Minibot.perMinute, math.floor(rate * 2), "el robot") H.eq(packet.normal, math.floor(rate), "y lo de siempre, aparte")
	H.eq(packet.ventaja.mult, 2) H.near(packet.ventaja.segundos, 358, 2, "lo que queda")
	H.run(350)
	local real = (holds() - from) / (352.5 / 60)
	print(string.format("        anuncia %d por minuto (sin premio, %d) y en seis minutos saca %.2f por minuto", packet.total, packet.normal, real))
	H.near(real, rate * 2, rate * 0.2, "lo que saca de verdad")
	H.eq(last(mark).total, math.floor(rate * 2), "sigue puesto")
	H.run(12)
	packet, sent = last(mark)
	H.eq(packet.total, math.floor(rate), "se acaba solo y la ventana vuelve a lo de siempre") H.eq(packet.ventaja, nil)
	H.truthy(sent <= 8, "un aviso por minuto, no uno por segundo: " .. sent)
	from = holds()
	H.run(600)
	H.near((holds() - from) / 10, rate, rate * 0.1, "y eso es lo que saca")
	-- Lo que suma una compra es para siempre: ahí el premio no cuenta, ni para decir que algo casi no suma.
	data.boosts = { robots = 360 }
	local boosted = ask(W, player, "State")
	H.truthy(boosted.ventaja, "con premio")
	data.boosts = {}
	local normal = ask(W, player, "State")
	for id, r in normal.robots do
		local b = boosted.robots[id]
		for _, key in { "buyGain", "upGain", "mineGain", "workGain", "each" } do
			H.eq(b[key], r[key], id .. "." .. key)
		end
		H.eq(b.buyWeak, r.buyWeak, id) H.eq(b.upWeak, r.upWeak, id)
	end
	-- El ayudante especial y los de las parcelas también lo llevan.
	data.boosts = { robots = 90 }
	data.miners.Topo = 1
	W.GS.MinersChangedFire(player)
	H.run(0.5)
	packet = ask(W, player, "State")
	local sum = packet.mina.porMinuto
	for _, place in packet.places do
		sum += place.perMinute
	end
	H.truthy(math.abs(sum - packet.total) <= 2, "las minas suman el total: " .. sum .. " y " .. packet.total)
end)

H.case("mejorar o comprar no mueve ni reinicia a los demás", function()
	local W = server({ name = "quietos", plots = 1 })
	local player, data = start(W, { zones = 5, robots = { Minibot = 1, Topo = 1 } })
	ask(W, player, "Enviar", { id = "Topo" })
	H.run(4)
	local mini, topo = modelOf(W, player, "Minibot:1"), modelOf(W, player, "Topo:1")
	data.miners.Dron = 1
	W.GS.MinersChangedFire(player)
	H.run(0.1)
	H.eq(modelOf(W, player, "Minibot:1"), mini, "el de la parcela es el mismo")
	H.eq(modelOf(W, player, "Topo:1"), topo, "el de la mina también")
	H.truthy(modelOf(W, player, "Dron:1"), "y el nuevo está")
	ask(W, player, "Recoger", { id = "Topo" })
	H.eq(topo.Parent, nil, "al recogerlo se va el de la mina")
	H.truthy(modelOf(W, player, "Topo:1"), "y sale en su parcela")
	local count = 0
	for _, m in W.workspace.Miners:GetChildren() do
		if m:GetAttribute("OwnerId") == player.UserId then
			count += 1
		end
	end
	H.eq(count, 3, "tres robots, ni uno de más")
end)

H.case("al enviar a uno, los demás de la parcela ni se mueven ni se rehacen", function()
	local W = server({ name = "huecos", plots = 1 })
	rawset(W.workspace, "Raycast", function(_, from) -- hay suelo: cada robot de la parcela tiene su hueco
		return { Position = V.new(from.X, Fields[5].center.Y, from.Z) }
	end)
	local player, data = start(W, { zones = 5, robots = { Minibot = 2, Topo = 1, Dron = 1 } })
	H.run(3)
	local before = {}
	for _, key in { "Minibot:1", "Minibot:2", "Topo:1", "Dron:1" } do
		before[key] = modelOf(W, player, key)
	end
	ask(W, player, "Enviar", { id = "Dron" })
	ask(W, player, "Enviar", { id = "Topo" })
	for _, key in { "Minibot:1", "Minibot:2" } do
		H.eq(modelOf(W, player, key), before[key], key .. " sigue")
	end
	H.run(20)
	local seen = {}
	for _, m in W.workspace.Miners:GetChildren() do
		local home = m:GetAttribute("Banco").Position
		local spot = string.format("%.1f %.1f", home.X, home.Z)
		H.eq(seen[spot], nil, "dos robots en el mismo hueco")
		seen[spot] = true
	end
end)

H.case("entran andando por la puerta y pican de cara al fondo", function()
	local W = server({ name = "puerta", plots = 4 })
	for i = 1, 4 do
		local player = start(W, { userId = 9800 + i, zones = 5, robots = { Minibot = 1, Topo = 1 }, sold = true })
		local plot = W.Plots.get(player).plot
		ask(W, player, "Enviar", { id = "Minibot" })
		local model = modelOf(W, player, "Minibot:1")
		local from = plot.cf:PointToObjectSpace(model.PrimaryPart.CFrame.Position)
		H.truthy(model:GetAttribute("Llega"), "recién llegado")
		H.truthy(from.Z < -10 and math.abs(from.X) < 8, "por el hueco de la puerta")
		H.run(4)
		local at = plot.cf:PointToObjectSpace(model.PrimaryPart.CFrame.Position)
		H.near(at.Z, 6, 0.6, "a su sitio")
		H.eq(model:GetAttribute("Llega"), nil, "ya ha llegado")
		H.near(plot.cf:VectorToObjectSpace(model.PrimaryPart.CFrame.LookVector).Z, 1, 0.05, "de cara al fondo")
		H.eq(model:GetAttribute("Estado"), "pica", "y pica")
		-- El paseo a vender: por la puerta (sin cruzar la valla) y hasta el puesto.
		local minX, outside, low = 0, false, 99
		for _ = 1, 700 do
			H.run(0.2)
			model = modelOf(W, player, "Minibot:1") -- al llegar las piezas talladas se rehace una vez
			local p = plot.cf:PointToObjectSpace(model.PrimaryPart.CFrame.Position)
			if math.abs(p.Z + 24) < 1.2 then
				minX = math.max(minX, math.abs(p.X))
			end
			outside = outside or p.Z < -30
			low = math.min(low, p.Y)
		end
		H.truthy(outside, "sale a vender")
		H.truthy(minX < 9, "por el hueco de la puerta: " .. minX)
		H.truthy(low > 1.4, "sin hundirse: " .. low)
	end
end)

H.case("viajar a tu mina: dentro, mirando a tus robots; sin mina, un aviso", function()
	local W = server({ name = "viaje", plots = 1 })
	local a = start(W, { userId = 9701 })
	local b = start(W, { userId = 9702 })
	local plot = W.Plots.get(a).plot
	local at = plot.cf:ToObjectSpace(W.Plots.arrival(a))
	H.truthy(at.Position.Z < -12 and at.Position.Z > -23, "nada más pasar la puerta")
	H.near(at.LookVector.Z, 1, 1e-6, "mirando adentro")
	H.eq(W.Plots.arrival(b), nil, "sin mina no hay viaje")
	local guide = nil
	for _, d in W.workspace:GetDescendants() do
		if d:GetAttribute("Punto") == "minaPrivada" then
			H.eq(guide, nil, "una sola")
			guide = d
		end
	end
	H.eq(guide and guide:GetAttribute("Dueno"), a.UserId, "la guía sabe de quién es")
	H.eq(plot.sign.Texto, "Mina de " .. a.DisplayName, "el cartel también")
end)

-- De la integración (josemi, punto 10): GachaService usaba RobotWork con la firma de antes de las minas privadas y la
-- compra se anulaba en cuanto tenías mina. Aquí van juntos los de verdad: mina asignada, ventana y las tres geodas.
H.case("abrir geodas con mina privada asignada: sale el robot, se cobra una vez y las monedas por minuto son las de la tienda", function()
	local W = server({ plots = 2, realMissions = true })
	local G = W.require("server/Services/GachaService")
	G.start(W.GS)
	local player, data = start(W, { zones = 12, robots = { Minibot = 2 }, sold = true })
	data.coins = 1e9
	H.run(3)
	H.truthy(W.Plots.get(player) ~= nil, "tiene mina")
	local remote = W.remotes.Request.Parent:FindFirstChild("Gacha")
	local function gacha(action, arg)
		local r = {}
		H.task.spawn(function()
			r = table.pack(remote.OnServerInvoke(player, action, arg))
		end)
		H.run(0.5)
		return table.unpack(r, 1, r.n or 0)
	end
	for place = 1, 2 do -- con el equipo en la parcela y con el equipo en la mina privada
		if place == 2 then
			for id in data.miners do
				data.robotMine = data.robotMine or {}
				data.robotMine[id] = W.RobotWork.PRIVATE
			end
		end
		for capsule = 1, 3 do
			local _, _, info = gacha("Info")
			local before = data.coins
			local ok, text, reply = gacha("Roll", { op = "mina" .. place .. capsule, capsule = capsule, count = 1, tickets = false, precio = info.estado.precio, firma = info.estado.firmas[capsule] })
			H.truthy(ok, "abre la " .. capsule .. ": " .. tostring(text))
			gacha("Seen", reply.recibo.op)
			local prize = reply.recibo.results[1]
			H.eq(before - data.coins, reply.recibo.pagado, "cobra lo que dice")
			if prize.kind ~= "meca" then
				local F = W.require("shared/Formulas")
				local shop = W.RobotWork.each(data, prize.id) * 60 * F.coinMultiplier(data) * F.sellBonus(data)
				H.truthy(type(prize.minuto) == "number" and prize.minuto >= 0, "monedas por minuto")
				H.truthy(math.abs(prize.minuto - shop) <= math.max(1, shop * 0.25), "como en la tienda: " .. prize.minuto .. " y " .. shop)
			end
		end
	end
end)

H.case("el taller de tu mina abre MI MINA; el de otro, no", function()
	local W = server({ name = "taller", plots = 1, taller = true })
	local a = start(W, { userId = 9801 })
	local b = start(W, { userId = 9802 })
	local plot = W.Plots.get(a).plot
	local from = H.mark()
	plot.prompt.Triggered:Fire(a)
	H.run(0)
	local sent = H.sent("OpenShop", a, from)
	H.eq(#sent, 1, "un aviso")
	H.eq(sent[1][1], "Miners", "la ventana de ROBOTS")
	H.eq(sent[1][2], "mina", "por la pestaña de la mina")
	from = H.mark()
	plot.prompt.Triggered:Fire(b)
	H.run(0)
	H.eq(#H.sent("OpenShop", b, from), 0, "la de otro no se abre")
	H.eq(#H.sent("Notify", b, from), 1, "y se le dice")
end)

H.case("RobotWork.each y enMina: qué gana un robot en su parcela y en la mina, diga lo que diga quien llama a la antigua", function()
	local data = fake({ zones = 6, miners = { Minibot = 1, Topo = 1 } })
	data.minerLevels = { Topo = 4 }
	data.robotZone = {}
	for _, def in Miners.list do
		local each = RobotWork.each(data, def.id)
		H.eq(RobotWork.each(data, def.id, true), each, def.id .. ": con «true», igual")
		H.eq(RobotWork.each(data, def.id, false), each, def.id .. ": con «false», igual")
		if def.role ~= "acarreador" then
			H.near(RobotWork.enMina(data, def.id), (select(2, RobotWork.rate(data, RobotWork.PRIVATE, { [def.id] = 1 }))), 1e-9, def.id .. " en la mina")
		end
	end
	H.truthy(RobotWork.each(data, "Topo", 9) > RobotWork.each(data, "Topo"), "con un nivel, el de ese nivel")
end)

H.finish("minas privadas")
