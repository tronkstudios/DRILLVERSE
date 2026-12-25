-- RELEVO: con el equipo lleno, nadie paga por ganar menos (josemi, 25-12). Se compara lo que gana el EQUIPO ENTERO antes
-- y después: el bono de los acarreadores, el nivel que se hereda y la mina privada. Servidor, tienda y guía, la misma cuenta.
local V = H.Vector3
CF.Lerp = function(_, b)
	return b
end

local function server(real)
	local W = H.server({
		realMissions = real,
		extraStubs = {
			["server/Services/PlotService"] = {
				assign = function() end, rockBroken = function() end, release = function() end, ownerOf = function() return nil end,
				refresh = function() end, get = function() return nil end,
			},
			["shared/Models"] = {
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
					root.CFrame = CFrame.new(0, 0, 0)
					model.PrimaryPart = root
					return model
				end,
				MINER_HEIGHT = setmetatable({}, { __index = function() return 1.5 end }),
				isFlyer = function() return false end, rewrite = function() end,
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
	W.Guia = W.require("shared/RobotGuia")
	W.ask = function(player, action, arg, visto)
		local remote = W.remotes.Request.Parent:FindFirstChild("RobotWork")
		local out
		task.spawn(function()
			out = table.pack(remote.OnServerInvoke(player, action, arg, visto))
		end)
		H.run(0.2)
		return table.unpack(out or {}, 1, out and out.n or 0)
	end
	W.price = function(data, id)
		return W.Formulas.minerPrice(W.Miners.byId[id], data)
	end
	return W
end
local W = server()
local Work, Miners = W.RobotWork, W.Miners
local serial = 0
local function team(o)
	serial += 1
	local W = o.world or W
	local player, data = W.join({ userId = 8000 + serial, position = V.new(0, 5, 0) })
	data.zones, data.coins = o.zones, o.coins or 1e12
	data.mine.Slots = (o.slots or 1) - 1
	for id, n in o.miners or {} do
		data.miners[id] = n
	end
	for id, n in o.stored or {} do
		data.stored[id] = n
	end
	for id, n in o.levels or {} do
		data.minerLevels[id] = n
	end
	for id, n in o.followers or {} do
		data.followers[id] = n
	end
	if o.minas then
		data.minasPrivadas = { robots = o.minas }
	end
	return player, data
end
local function perMinute(data)
	return (Work.total(data)) * 60 * W.Formulas.coinMultiplier(data) * W.Formulas.sellBonus(data)
end
local function buy(player, id, more, world)
	local W = world or W
	local visto = { precio = W.price(W.DS.get(player), id) }
	for k, v in more or {} do
		visto[k] = v
	end
	return W.request(player, "BuyMiner", id, visto)
end

H.case("Cumbre: la Recicladora da su bono, así que Nubetrón no la releva ni pagando ni desde el almacén", function()
	local player, data = team({ zones = 12, miners = { Recicladora = 1 } })
	local before, coins = perMinute(data), data.coins
	print(string.format("        Recicladora sola: %.0f por minuto", before))
	local ok, _, info = buy(player, "Nubetron")
	H.eq(ok, false, "no se vende para ganar menos")
	H.eq(info.motivo, "lleno", "motivo")
	H.eq(data.coins, coins, "sin cobrar")
	H.near(perMinute(data), before, 1e-6, "gana lo mismo")
	local packet = W.ask(player, "State")
	H.eq(packet.robots.Nubetron.swap, nil, "la tienda no anuncia un relevo")
	H.eq(packet.robots.Nubetron.buyGain, 0, "ni una ganancia")
	H.truthy(W.Guia.paso(packet, coins).id ~= "Nubetron", "y la guía no lo propone")
	data.stored.Nubetron = 1
	packet = W.ask(player, "State")
	local step = W.Guia.paso(packet, coins)
	H.truthy(step.que ~= "sacar", "ya en el almacén, la guía no pide sacarlo")
	H.eq((W.ask(player, "Relevo", "Nubetron")), false, "y el servidor no lo cambia")
	H.eq(data.miners.Recicladora, 1, "sigue la Recicladora")
end)

H.case("al revés sí: la Recicladora guardada releva a Nubetrón", function()
	local player, data = team({ zones = 12, miners = { Nubetron = 1 }, stored = { Recicladora = 1 } })
	local before = perMinute(data)
	local packet = W.ask(player, "State")
	H.eq(packet.robots.Recicladora.swap, "Nubetron", "la tienda lo sabe")
	local step = W.Guia.paso(packet, data.coins)
	H.eq(step.que, "sacar", "la guía lo pide")
	H.eq(step.id, "Recicladora", "a ella")
	H.eq((W.ask(player, "Relevo", "Recicladora")), true, "relevo hecho")
	H.truthy(perMinute(data) > before, "y se gana más")
	H.near(perMinute(data) - before, step.gain, step.gain * 1e-6 + 1e-6, "justo lo anunciado")
end)

H.case("Cueva de Cristal: Buzo y Pulpotrón con Geodrón a la venta", function()
	local player, data = team({ zones = 5, slots = 2, miners = { Buzo = 1, Pulpotron = 1 } })
	local before, coins = perMinute(data), data.coins
	local packet = W.ask(player, "State")
	local r = packet.robots.Geodron
	local ok = buy(player, "Geodron")
	H.eq(ok, r.swap ~= nil, "se vende si la tienda anuncia un relevo, y si no, no")
	H.truthy(perMinute(data) >= before - 1e-9, string.format("de %.1f a %.1f por minuto", before, perMinute(data)))
	H.near(perMinute(data) - before, r.buyGain, 1e-6 * before, "lo anunciado")
	if not ok then
		H.eq(data.coins, coins, "sin cobrar")
	end
end)

H.case("para la colección: se paga sabiendo que va al almacén, y nadie deja su sitio", function()
	local real = server(true) -- con las misiones de verdad: son las que apuntan la colección
	local player, data = team({ world = real, zones = 12, miners = { Recicladora = 1 } })
	H.run(1)
	local before, coins, price = perMinute(data), data.coins, W.price(data, "Nubetron")
	local ok, text = buy(player, "Nubetron", { coleccion = true }, real)
	H.eq(ok, true, "comprado")
	H.truthy(text:find("colecci"), "lo dice: " .. text)
	H.eq(coins - data.coins, price, "a su precio")
	H.eq(data.stored.Nubetron, 1, "en el almacén")
	H.eq(data.miners.Nubetron, nil, "sin trabajar")
	H.near(perMinute(data), before, 1e-6, "se gana lo mismo")
	H.run(1)
	H.truthy(data.dex.Nubetron, "y cuenta para la colección")
	coins = data.coins
	H.eq((buy(player, "Nubetron", { coleccion = true }, real)), false, "otro igual ya no es para la colección")
	H.eq(data.coins, coins, "sin cobrar")
	-- Con sitio libre, la misma petición lo pone a trabajar como siempre.
	local other, free = team({ zones = 12, slots = 2, miners = { Recicladora = 1 } })
	H.eq((buy(other, "Nubetron", { coleccion = true })), true, "con sitio")
	H.eq(free.miners.Nubetron, 1, "trabaja")
end)

-- Equipos al azar, con niveles, acompañantes, almacén y mina privada.
local coinsIds, allIds = {}, {}
for _, def in Miners.list do
	table.insert(allIds, def.id)
	if def.currency == "coins" then
		table.insert(coinsIds, def)
	end
end
local rng = Random.new(77)
local function any()
	local zones, slots = rng:NextInteger(1, 12), rng:NextInteger(1, 6)
	local o = { zones = zones, slots = slots, miners = {}, stored = {}, levels = {}, followers = {}, minas = {} }
	for _ = 1, slots do
		local id = allIds[rng:NextInteger(1, #allIds)]
		o.miners[id] = (o.miners[id] or 0) + 1
		o.levels[id] = rng:NextInteger(0, 12)
		if rng:NextNumber() < 0.2 then o.followers[id] = 1 end
		if rng:NextNumber() < 0.4 then o.minas[id] = 1 end
	end
	for _ = 1, rng:NextInteger(0, 4) do
		local id = allIds[rng:NextInteger(1, #allIds)]
		o.stored[id] = (o.stored[id] or 0) + 1
		o.levels[id] = o.levels[id] or rng:NextInteger(0, 12)
	end
	return o
end

H.case("la cuenta es la de verdad: 400 equipos al azar, con cada relevo posible hecho a mano", function()
	local improves, blocked = 0, 0
	for _ = 1, 400 do
		local _, data = team(any())
		local id = allIds[rng:NextInteger(1, #allIds)]
		local now = Work.total(data)
		local best = 0
		for other, count in data.miners do
			if other ~= id and count > math.min(data.followers[other] or 0, count) then
				local copy = table.clone(data)
				copy.miners, copy.stored, copy.minerLevels = table.clone(data.miners), table.clone(data.stored), table.clone(data.minerLevels)
				copy.minasPrivadas = { robots = table.clone(data.minasPrivadas.robots) }
				Work.relieve(copy, other, id)
				best = math.max(best, Work.total(copy) - now)
			end
		end
		local pick, gain = Work.weakest(data, id)
		if best > now * 1e-6 then
			improves += 1
			H.truthy(pick, "hay a quién relevar")
			H.near(gain, best, now * 1e-9 + 1e-12, "y es el mejor")
		elseif not pick then
			blocked += 1
		end
		H.near(Work.gain(data, id, "swap"), gain, 1e-12, "la tienda usa la misma")
	end
	H.truthy(improves > 60 and blocked > 60, improves .. " mejoran y " .. blocked .. " no")
end)

H.case("ninguna compra ni relevo del servidor baja lo que ganas, y suma lo anunciado", function()
	local bought, refused, moved = 0, 0, 0
	for _ = 1, 160 do
		local player, data = team(any())
		local packet = W.ask(player, "State")
		local def = coinsIds[rng:NextInteger(1, #coinsIds)]
		if def.zone <= data.zones then
			local before, coins = perMinute(data), data.coins
			local ok = buy(player, def.id)
			local after = perMinute(data)
			H.truthy(after >= before * (1 - 1e-9), def.id .. ": de " .. before .. " a " .. after)
			H.near(after - before, packet.robots[def.id].buyGain, before * 1e-6 + 1e-6, def.id .. " suma lo anunciado")
			if ok then bought += 1 else
				refused += 1
				H.eq(data.coins, coins, "sin cobrar")
			end
		end
		H.run(0.2)
		for id, n in table.clone(data.stored) do
			if n > 0 then
				local before = perMinute(data)
				if W.ask(player, "Relevo", id) then moved += 1 end
				H.truthy(perMinute(data) >= before * (1 - 1e-9), "relevo de " .. id)
			end
		end
	end
	H.truthy(bought > 20 and refused > 20 and moved > 20, bought .. " compras, " .. refused .. " rechazos y " .. moved .. " relevos")
end)

H.case("sitio nuevo: sale del almacén el que anuncia la guía, y suma justo eso", function()
	-- josemi, 25-12: con la Estrella en la mina privada aconsejaba a Ballena (+472.250) y salía Pulpotrón (+398.772).
	for _, stored in { { Ballena = 1, Pulpotron = 1 }, { Ballena = 1, Pulpotron = 1, Titan = 1 }, { Ballena = 2, Titan = 1 } } do
		local player, data = team({ zones = 12, miners = { Estrella = 1 }, minas = { Estrella = 1 }, stored = stored })
		local packet = W.ask(player, "State")
		local step = W.Guia.paso(packet, data.coins)
		H.eq(step.que, "sitio", "aconseja un sitio")
		H.eq(step.extra, 0, "con uno de los que descansan")
		local before = perMinute(data)
		H.eq((W.request(player, "UpgradeMine", "Slots", { precio = step.cost, sitio = packet.slots + 1 })), true, "comprado")
		H.eq(data.miners[step.id], 1, "sale " .. step.id)
		H.near(perMinute(data) - before, step.gain, step.gain * 1e-6 + 1e-6, "y suma lo que decía")
		print(string.format("        %s: +%.0f por minuto", step.id, step.gain))
	end
	-- Y con cualquier equipo lleno que tenga a alguien descansando.
	local tried, alone = 0, 0
	for _ = 1, 250 do
		local player, data = team(any())
		if next(data.stored) and W.Formulas.mineUpgradeCost(data, "Slots") then
			local packet = W.ask(player, "State")
			local best = nil -- lo que elegía antes el servidor: el que más gana él solo
			for id, n in data.stored do
				if n > 0 and (not best or Work.each(data, id) > Work.each(data, best)) then best = id end
			end
			local before, rests = perMinute(data), data.stored[packet.slotRobot]
			H.truthy(rests and rests > 0, "el anunciado descansa")
			H.eq(packet.slotPrice, 0, "y ya es tuyo")
			H.eq((W.request(player, "UpgradeMine", "Slots", { precio = packet.slotCost, sitio = packet.slots + 1 })), true)
			H.eq(data.stored[packet.slotRobot], rests - 1, "sale " .. packet.slotRobot)
			H.near(perMinute(data) - before, packet.slotGain, before * 1e-6 + packet.slotGain * 1e-6 + 1e-6, "suma lo que decía")
			tried += 1
			if best ~= packet.slotRobot then alone += 1 end
		end
		W.leave(player)
	end
	print(string.format("        %d equipos; en %d el mejor del equipo no era el que más gana solo", tried, alone))
	H.truthy(tried > 100 and alone > 0, "casos de verdad")
end)

H.case("siguiendo la guía nunca se gana menos, y cada paso suma lo que dice", function()
	local steps, sent = 0, 0
	for _ = 1, 60 do
		local player, data = team(any())
		for _ = 1, 12 do
			local packet = W.ask(player, "State")
			local step = W.Guia.paso(packet, data.coins)
			if step.que == "tope" then break end
			local before = perMinute(data)
			local ok
			if step.que == "comprar" then
				ok = buy(player, step.id)
			elseif step.que == "mejorar" then
				ok = W.ask(player, "Upgrade", step.id, { precio = step.cost })
			elseif step.que == "sitio" then
				ok = W.request(player, "UpgradeMine", "Slots", { precio = step.cost })
				if ok and step.extra > 0 then
					H.run(0.3)
					ok = buy(player, step.id)
				end
			elseif step.que == "sacar" then
				ok = W.ask(player, "Relevo", step.id)
			elseif step.que == "mover" then
				ok = W.ask(player, "Work", { id = step.id, where = "mejor" })
			elseif step.que == "enviar" then
				ok = W.ask(player, "Enviar", { id = step.id })
				sent += 1
			end
			H.eq(ok, true, step.que .. " " .. tostring(step.id))
			H.run(0.3)
			local after = perMinute(data)
			H.truthy(after >= before * (1 - 1e-9), step.que .. " " .. tostring(step.id) .. " baja de " .. before .. " a " .. after)
			if step.gain and step.que ~= "sitio" then
				H.near(after - before, step.gain, before * 1e-6 + 1e-6, step.que .. " " .. tostring(step.id) .. " suma lo que dice")
			end
			steps += 1
		end
		-- Y en la pestaña MI MINA, lo mismo con sus consejos (RobotGuia.mina).
		for _ = 1, 8 do
			local step = W.Guia.mina(W.ask(player, "State"))
			if step.que ~= "enviar" and step.que ~= "mejores" then break end
			local before = perMinute(data)
			H.eq(W.ask(player, if step.que == "enviar" then "Enviar" else "Mejores", if step.que == "enviar" then { id = step.id } else nil), true, step.que)
			H.run(0.3)
			H.near(perMinute(data) - before, step.gain, before * 1e-6 + 1e-6, "la mina: " .. step.que .. " suma lo que dice")
			sent += 1
		end
	end
	H.truthy(steps > 200, steps .. " pasos")
	H.truthy(sent > 40, sent .. " envíos a la mina")
end)

H.case("la cuenta de la tienda no pesa", function()
	local o = any()
	o.zones, o.slots = 12, 7
	o.miners, o.stored = {}, {}
	for i = 1, 7 do o.miners[allIds[i * 5]] = 1 end
	for i = 1, 40 do o.stored[allIds[i * 2]] = 1 end
	local player = team(o)
	local t = os.clock()
	local clock = H.realClock or os.clock
	t = clock()
	for _ = 1, 10 do
		W.ask(player, "State")
	end
	print(string.format("        10 estados completos con 47 robots: %.0f ms", (clock() - t) * 1000))
end)

H.finish("Relevo")
