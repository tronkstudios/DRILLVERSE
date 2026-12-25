-- GEODAS CON LA MINA ASIGNADA (josemi, 25-12, 06:57). Al abrir Setas te toca una mina privada, y con ella toda geoda
-- acababa en «Algo ha fallado. No has pagado nada»: se pasaba «tiene mina» donde RobotWork.each espera un nivel.
-- PlotService, MinerService, GachaService, DataService, MissionService y RobotWork de verdad; almacén de mentira.
-- CFRAME REAL (correr.js lo cambia): cada mina mira a un lado, como en el mapa.
local V = H.Vector3
local CLAVE = "player_8421"

-- plan = { { ida, vuelta, falla, muere, pierde } }: una entrada por petición al almacén (ver qa_guardado).
local function almacen(datos, plan)
	local fake = {}
	function fake:UpdateAsync(clave, cambia)
		local paso = table.remove(plan, 1) or {}
		if paso.ida then H.task.wait(paso.ida) end
		if paso.falla then error("DataStore: fallo simulado") end
		local nuevo = cambia(H.deepCopy(datos[clave]), {})
		if nuevo == nil then return nil end
		if paso.muere then error("DataStore: fallo al escribir") end
		datos[clave] = H.deepCopy(nuevo)
		if paso.vuelta then H.task.wait(paso.vuelta) end
		if paso.pierde then error("DataStore: respuesta perdida") end
		return H.deepCopy(nuevo)
	end
	return fake
end

local function servidor(o)
	local modelos = {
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
	-- GameService pide PlotService al arrancar: entra el de verdad detrás de una puerta, como en qa_minas_privadas.
	local real
	local puerta = setmetatable({}, { __index = function(_, k) return real[k] end })
	local W = H.server({ name = o.name or "A", realMissions = true,
		extraStubs = { ["shared/Models"] = modelos, ["server/Services/PlotService"] = puerta } })
	local mapa = W.STUBS["server/Services/MapService"]
	mapa.fieldAt = function() return nil end
	mapa.fields, mapa.PLOT_FLOOR = {}, 0.6
	for i = 1, o.minas or 2 do
		local at = CFrame.new(1000 + i * 200, 4, 400) * CFrame.Angles(0, i * math.pi / 2, 0)
		local model = Instance.new("Model", W.workspace)
		model.Name = "Mina" .. i
		local sign = Instance.new("Part", model)
		sign.Name = "NameSign"
		mapa.plots[i] = { id = i, cf = at, model = model, sign = sign, prompt = Instance.new("ProximityPrompt", model) }
		local counter = Instance.new("Part", W.workspace)
		counter.Name = "Vender"
		counter.CFrame = at * CFrame.new(10, 1.5, -36) * CFrame.Angles(0, math.pi, 0)
		counter.Position = counter.CFrame.Position
		counter.Size = V.new(10, 3, 2.4)
		table.insert(mapa.sellPoints, counter)
	end
	W.STUBS["server/Services/PlotService"] = nil
	real = W.require("server/Services/PlotService")
	W.STUBS["server/Services/PlotService"] = puerta
	W.Plots = real
	W.G.RaycastParams = { new = function() return {} end }
	W.MS = W.require("server/Services/MinerService")
	W.MS.start()
	W.Missions.start(W.GS)
	return W
end

-- Partida con la mina ya repartida. o = { zonas, monedas, vales, robots, dentro, minas, datos, name }
local function sala(o)
	local datos, plan = o.datos or {}, {}
	local w = servidor(o)
	local G = w.require("server/Services/GachaService")
	G.start(w.GS)
	w.DS.useTestStore(almacen(datos, plan))
	local p = w.newPlayer({ userId = 8421, position = V.new(0, 5, 0) })
	H.run(0)
	local d = w.DS.get(p)
	assert(d, "sin partida de prueba")
	if not o.datos then
		d.zones, d.mine.Slots = o.zonas or 2, 5
		for id, n in o.robots or { Minibot = 1 } do d.miners[id] = n end
		for id, n in o.dentro or {} do d.minasPrivadas.robots[id] = n end
		w.GS.MinersChangedFire(p)
	end
	H.run(2.1) -- la ronda de cada dos segundos reparte las minas
	if not o.datos then
		d.coins, d.tickets = o.monedas or 0, o.vales or 0
	end
	H.eq(w.Plots.get(p) ~= nil, (o.minas or 2) > 0 and d.zones >= 2, "mina asignada")
	local s = { w = w, G = G, DS = w.DS, p = p, d = d, plan = plan, datos = datos,
		cfg = w.require("shared/Config/Gacha"), miners = w.require("shared/Config/Miners"), work = w.require("shared/RobotWork") }
	local remoto = w.remotes.Request.Parent:FindFirstChild("Gacha")
	function s.lanza(accion, arg)
		local r = {}
		H.task.spawn(function()
			local v = table.pack(remoto.OnServerInvoke(p, accion, arg))
			r.ok, r.texto, r.info, r.lista = v[1], v[2], v[3], true
		end)
		return r
	end
	function s.pide(accion, arg)
		local r = s.lanza(accion, arg)
		H.run(0)
		assert(r.lista, "sin respuesta de Gacha")
		return r
	end
	function s.estado()
		return s.pide("Info").info.estado
	end
	function s.arg(op, vale, coleccion)
		local e = s.estado()
		return { op = op, capsule = coleccion or 1, count = 1, tickets = vale == true, precio = e.precio, firma = e.firmas[coleccion or 1] }
	end
	function s.abre(op, vale, coleccion)
		return s.pide("Roll", s.arg(op, vale, coleccion))
	end
	-- Lo que enseña la tienda de robots para uno de ese tipo.
	function s.tienda(id)
		return math.floor(w.MS.state(p, d).robots[id].each + 0.5)
	end
	local original = G.geodeRoll
	function s.elige(tipo, robot) -- tipo menor de 1 = meca
		G.geodeRoll = function(data, draft, coleccion, luck)
			local n = 0
			return original(data, draft, coleccion, luck, {
				NextNumber = function() n += 1 return if n == 1 then tipo else robot or 0 end,
				NextInteger = function(_, a) return a end,
			})
		end
	end
	function s.alAzar(azar)
		G.geodeRoll = function(data, draft, coleccion, luck) return original(data, draft, coleccion, luck, azar) end
	end
	function s.fijo(id, rarity)
		G.geodeRoll = function(_, draft)
			draft.gacha.rolls += 1
			return { kind = "miner", id = id, rarity = rarity, chance = 1 }
		end
	end
	return s
end

local function robots(d)
	local n = 0
	for _, lista in { d.miners, d.stored } do
		for _, cuantos in lista do n += cuantos end
	end
	return n
end
local function mecas(d)
	local n = 0
	for _ in d.geodas.mecas do n += 1 end
	return n
end
local function enElMundo(s)
	local n = 0
	for _, m in s.w.workspace.Miners:GetChildren() do
		if m:GetAttribute("OwnerId") == s.p.UserId then n += 1 end
	end
	return n
end

H.case("Tal como le pasó a josemi: 1.186 monedas, geoda a 4.000, un vale, Espantabot y Topo", function()
	local s = sala({ zonas = 2, monedas = 1186, vales = 1, robots = { Espantabot = 1, Topo = 1 } })
	local r = s.abre("con monedas")
	H.eq(r.info.motivo, "monedas")
	H.eq(r.info.falta, 2814)
	local arg = s.arg("el vale", true)
	r = s.pide("Roll", arg)
	H.eq(r.ok, true, r.texto)
	H.eq(r.info.recibo.pagado, 0)
	H.eq(s.d.tickets, 0)
	H.eq(s.d.coins, 1186)
	H.eq(robots(s.d) + mecas(s.d), 3, "un premio más")
	-- La misma pulsación otra vez: el mismo premio, sin otro sorteo.
	local b = s.pide("Roll", arg)
	H.eq(b.ok, true)
	H.eq(b.info.recibo.results[1].id, r.info.recibo.results[1].id)
	H.eq(s.d.gacha.rolls, 1)
	H.eq(robots(s.d) + mecas(s.d), 3)
	H.eq(s.datos[CLAVE].tickets, 0, "y queda guardado")
	H.eq(s.datos[CLAVE].gacha.last.op, "el vale")
end)

H.case("Con sitio y sin él, con monedas y con vale, robot y meca: se cobra una vez, queda guardado y sale al mundo", function()
	for _, lleno in { false, true } do
		for _, vale in { false, true } do
			for _, tipo in { "miner", "meca" } do
				local caso = (lleno and "lleno" or "con sitio") .. ", " .. (vale and "vale" or "monedas") .. ", " .. tipo
				local s = sala({ zonas = 3, monedas = 50000, vales = 3, robots = { Minibot = 1, Topo = 1 }, dentro = { Topo = 1 } })
				s.d.geodas.plaza = true -- la plaza de la primera ya la tuvo: así «lleno» es lleno
				if lleno then
					s.d.miners.Minibot = s.w.Formulas.mineSlots(s.d) - 1
					s.w.GS.MinersChangedFire(s.p)
					H.run(0.2)
				end
				s.d.minerLevels.Minibot = 4
				s.elige(if tipo == "meca" then 0 else 50, 0)
				local antes, fuera = robots(s.d), enElMundo(s)
				local arg = s.arg("una", vale)
				s.d.coins = 50000
				local r = s.pide("Roll", arg)
				H.eq(r.ok, true, caso .. ": " .. tostring(r.texto))
				local premio = r.info.recibo.results[1]
				H.eq(premio.kind, tipo, caso)
				H.eq(s.d.coins, if vale then 50000 else 38500, caso)
				H.eq(s.d.tickets, if vale then 2 else 3, caso)
				if tipo == "miner" then
					H.eq(premio.where, if lleno then "stored" else "miners", caso)
					H.eq(robots(s.d), antes + 1, caso)
					H.truthy(premio.minuto > 0, caso)
					H.eq(premio.minuto, s.tienda(premio.id), caso .. ": lo mismo que enseña la tienda de robots")
				else
					H.eq(s.d.geodas.mecas[premio.id], true, caso)
					H.eq(robots(s.d), antes, caso)
				end
				H.eq(s.work.inside(s.d).Topo, 1, caso .. ": el que estaba en la mina sigue en ella")
				local g = s.datos[CLAVE]
				H.eq(g.coins, s.d.coins, caso)
				H.eq(g.tickets, s.d.tickets, caso)
				H.eq(robots(g) + mecas(g), robots(s.d) + mecas(s.d), caso)
				H.eq(s.pide("Roll", arg).ok, true, caso)
				H.eq(s.d.gacha.rolls, 1, caso .. ": un solo sorteo")
				H.eq(s.d.tickets, if vale then 2 else 3, caso)
				H.run(0.5)
				H.eq(enElMundo(s), fuera + (if tipo == "miner" and not lleno then 1 else 0), caso .. ": robots a la vista")
			end
		end
	end
end)

H.case("Todos los robots y mutaciones que pueden salir, con mina y con mejoras: ninguno anula la compra", function()
	local s = sala({ zonas = 12 })
	local vistos, n = {}, 0
	for coleccion = 1, 3 do
		for _, item in (s.cfg.outcomes(coleccion, 1, 0, 0)) do
			for _, mutacion in { "", "_D", "_A" } do
				local id = item.id .. mutacion
				if s.miners.byId[id] and not vistos[id] then
					vistos[id] = true
					n += 1
					s.d.tickets, s.d.minerLevels[id] = 1, n % 6
					s.fijo(id, item.rarity)
					local r = s.abre("r" .. n, true, coleccion)
					H.eq(r.ok, true, id .. ": " .. tostring(r.texto))
					H.eq(r.info.recibo.results[1].minuto, s.tienda(id), id)
					s.pide("Seen", "r" .. n)
				end
			end
		end
	end
	H.truthy(n >= 20, "robots distintos: " .. n)
	print("        robots distintos comprobados: " .. n)
end)

H.case("1.100 geodas al azar en las once zonas con mina: siempre premio, siempre un cobro", function()
	local azar = Random.new(2512)
	local s = sala({ zonas = 2 })
	s.alAzar(azar)
	local robotsN, mecasN = 0, 0
	for zona = 2, 12 do
		s.d.zones = zona
		H.run(0)
		for i = 1, 100 do
			if i % 25 == 0 then s.d.miners, s.d.stored, s.d.geodas.mecas = { Minibot = 1 }, {}, {} end
			local vale, op = i % 2 == 0, zona .. "-" .. i
			local coleccion = if zona >= 9 then i % 3 + 1 elseif zona >= 5 then i % 2 + 1 else 1
			local precio = s.cfg.PRECIOS[zona]
			s.d.coins, s.d.tickets = precio, 1
			local antes = robots(s.d) + mecas(s.d)
			local dex, vales = s.d.dexClaimed, if vale then 0 else 1
			local r = s.abre(op, vale, coleccion)
			H.eq(r.ok, true, op .. ": " .. tostring(r.texto))
			H.eq(s.d.coins, if vale then precio else 0, op)
			-- En el almacén está la compra tal cual: en la partida ya han entrado los vales de encargos y niveles.
			for paso = dex + 1, s.d.dexClaimed do vales += s.cfg.dexReward(paso).tickets or 0 end
			H.eq(s.datos[CLAVE].tickets, vales, op)
			H.eq(s.d.dexClaimed, s.w.Formulas.dexCount(s.d) // s.cfg.DEX_STEP, op)
			H.truthy(s.w.Formulas.minerCount(s.datos[CLAVE]) <= s.w.Formulas.mineSlots(s.datos[CLAVE]), op .. ": sitios en lo guardado")
			H.eq(s.datos[CLAVE].gacha.last.op, op)
			H.eq(robots(s.d) + mecas(s.d), antes + 1, op)
			if r.info.recibo.results[1].kind == "meca" then mecasN += 1 else robotsN += 1 end
			H.eq(s.pide("Seen", op).ok, true, op)
		end
	end
	H.eq(robotsN + mecasN, 1100)
	print(string.format("        %d robots y %d mecas", robotsN, mecasN))
end)

H.case("Viaje: mientras sale no se vende; si falla, vale la misma pulsación; al llegar, otra mina y el mismo premio", function()
	local s = sala({ zonas = 2, monedas = 9000, vales = 1 })
	local arg = s.arg("viaje", true)
	H.truthy(s.DS.prepareTeleport(s.p))
	local r = s.pide("Roll", arg)
	H.eq(r.info.motivo, "cerrado")
	H.eq(s.d.tickets, 1)
	H.eq(s.d.gacha.rolls, 0)
	s.DS.cancelTeleport(s.p)
	r = s.pide("Roll", arg)
	H.eq(r.ok, true, r.texto)
	H.eq(s.d.tickets, 0)
	local premio = r.info.recibo.results[1].id
	H.truthy(s.DS.prepareTeleport(s.p))
	s.w.leave(s.p)
	H.eq(s.w.Plots.get(s.p), nil, "la mina de antes queda libre")
	local b = sala({ name = "B", datos = s.datos })
	H.eq(b.estado().pending.results[1].id, premio, "el premio le espera")
	r = b.pide("Roll", arg)
	H.eq(r.ok, true)
	H.eq(r.info.recibo.results[1].id, premio)
	H.eq(b.d.gacha.rolls, 1)
	H.eq(b.pide("Seen", "viaje").ok, true)
	b.d.coins = 9000
	r = b.abre("allí")
	H.eq(r.ok, true, r.texto)
	H.eq(b.d.coins, 5000)
	H.eq(b.d.gacha.rolls, 2)
end)

H.case("Partidas de antes (sin niveles, sin minas, sin geodas nuevas o con premio antiguo): abren y no pierden nada", function()
	local viejas = {
		{ gacha = { sinceE = 12, sinceL = 300, rolls = 88 } },
		{ gacha = { sinceE = 0, sinceL = 0, rolls = 3 }, minerLevels = { Topo = 3 }, stored = { Minibot = 2 }, robotMine = { Topo = "privada" } },
		{ gacha = { sinceE = 5, sinceL = 5, rolls = 9, last = { op = "vieja", capsule = 1, seen = false, results = { { kind = "boost", id = "speed", seconds = 60, chance = 32 } } } },
			geodas = { mecas = { geo_granate = true }, sinMeca = 20, plaza = true }, minasPrivadas = { robots = { Topo = 1 }, viajes = 2, ganado = 50 } },
	}
	for n, vieja in viejas do
		vieja.coins, vieja.tickets, vieja.zones, vieja.saveId, vieja.miners = 9000, 3, 2, 40, { Espantabot = 1, Topo = 1 }
		local antes = H.deepCopy(vieja)
		local s = sala({ datos = { [CLAVE] = vieja } })
		H.eq(s.d.gacha.sinceL, antes.gacha.sinceL, "partida " .. n)
		if s.estado().pending then
			H.eq(s.pide("Seen", "vieja").ok, true)
		end
		s.elige(50, 0)
		local tiene, saldo = robots(s.d), s.d.coins
		local r = s.abre("con vale", true)
		H.eq(r.ok, true, "partida " .. n .. ": " .. tostring(r.texto))
		H.eq(s.d.coins, saldo)
		H.eq(s.d.tickets, 2)
		s.pide("Seen", "con vale")
		r = s.abre("con monedas")
		H.eq(r.ok, true, "partida " .. n .. ": " .. tostring(r.texto))
		H.eq(s.d.coins, saldo - 4000)
		H.eq(robots(s.d), tiene + 2)
		H.eq(s.d.gacha.rolls, antes.gacha.rolls + 2)
		H.eq(s.d.gacha.sinceL, antes.gacha.sinceL + 2, "la cuenta sigue donde estaba")
		H.eq(s.d.geodas.sinMeca, (antes.geodas and antes.geodas.sinMeca or 0) + 2)
		H.eq(s.d.geodas.mecas.geo_granate, antes.geodas and true or nil)
		H.eq((s.d.miners.Espantabot or 0) + (s.d.stored.Espantabot or 0) >= 1, true)
	end
end)

H.case("Compra en duda con mina: no se cobra dos veces, se resuelve sola y el robot sale a trabajar una vez", function()
	local s = sala({ zonas = 2, monedas = 9000, vales = 1 })
	s.elige(50, 0)
	local fuera = enElMundo(s)
	for _, paso in { { pierde = true }, { falla = true }, { falla = true }, { falla = true } } do table.insert(s.plan, paso) end
	local arg = s.arg("duda", true)
	local r = s.lanza("Roll", arg)
	H.run(3.5)
	H.eq(r.ok, false)
	H.eq(r.info.motivo, "incierto")
	H.eq(s.d.tickets, 0, "el vale sigue apartado")
	H.eq(s.d.gacha.rolls, 0)
	H.run(20)
	H.eq(s.d.gacha.rolls, 1)
	H.eq(s.d.tickets, 0)
	H.eq(robots(s.d), 2)
	H.eq(enElMundo(s), fuera + 1)
	r = s.pide("Roll", arg)
	H.eq(r.ok, true)
	H.eq(r.info.recibo.op, "duda")
	H.eq(s.d.gacha.rolls, 1)
end)

H.case("Sin minas libres en el servidor también se abre", function()
	local s = sala({ zonas = 4, monedas = 32000, vales = 1, minas = 0 })
	H.eq(s.abre("vale", true).ok, true)
	s.pide("Seen", "vale")
	s.d.coins = 32000
	H.eq(s.abre("monedas").ok, true)
	H.eq(s.d.coins, 0)
end)

H.finish("Geodas con mina")
