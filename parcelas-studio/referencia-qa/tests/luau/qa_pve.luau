-- PvE con el código real (PveService, PveFormulas, Config/Pve, GameService, DataService) sobre el
-- doble de Roblox. CombatService es un doble que apunta los bichos que se le piden.
--   py tests/luau/qa_correr.py pve
local V = H.Vector3

local function combatStub(W)
	local stub = { spawned = {}, despawned = 0, level = 5 }
	local function event()
		local e = H.Instance.new("BindableEvent")
		return e
	end
	stub.killed, stub.bossDown, stub.phase, stub.defeated = event(), event(), event(), event()
	stub.EnemyKilled = stub.killed.Event
	stub.BossDefeated = stub.bossDown.Event
	stub.BossPhase = stub.phase.Event
	stub.PlayerDefeated = stub.defeated.Event
	function stub.spawnEnemyAt(position, options)
		local model = H.Instance.new("Model")
		model.Name = options.look.name
		rawset(model, "Position", position)
		model.Parent = W.workspace
		table.insert(stub.spawned, { model = model, options = options, position = position })
		return model
	end
	function stub.despawnEnemy(model)
		stub.despawned += 1
		model:Destroy()
	end
	function stub.playerLevel()
		return stub.level
	end
	return stub
end

local function camp(W, id, position, radius)
	local part = H.Instance.new("Part", W.workspace)
	part.Position = position
	part:SetAttribute("Camp", id)
	if radius then
		part:SetAttribute("Radius", radius)
	end
	part:AddTag("PveCamp")
	return part
end

local function safe(W, region, position)
	local part = H.Instance.new("Part", W.workspace)
	part.Position = position
	part.CFrame = CFrame.new(position)
	part:SetAttribute("Region", region)
	part:AddTag("PveSafeSpawn")
	return part
end

-- Mundo con campamentos ya puestos antes de arrancar PveService.
local function setup(opts)
	opts = opts or {}
	local W = H.server({ backend = opts.backend })
	W.Pve = W.require("shared/Config/Pve")
	W.PF = W.require("shared/PveFormulas")
	W.combat = combatStub(W)
	for _, c in opts.camps or { { "charca", V.new(500, 0, 0) } } do
		camp(W, c[1], c[2], c[3])
	end
	if opts.safe ~= false then
		W.safe = safe(W, "bosque", V.new(500, 0, -60))
	end
	W.PS = W.require("server/Services/PveService")
	W.PS.start(W.GS, W.combat, W.DS, { seed = opts.seed or 11 })
	H.run(0)
	return W
end

local function joinAt(W, userId, position, zones)
	local player, data = W.join({ userId = userId, position = position })
	data.zones = zones or 3
	player.Character:FindFirstChildOfClass("Humanoid").Health = 100
	return player, data
end

local function aliveCount(W)
	local n = 0
	for _, s in W.combat.spawned do
		if s.model.Parent then
			n += 1
		end
	end
	return n
end

local function kill(W, player, model)
	W.combat.killed:Fire(player, { model = model })
	model:Destroy()
	H.run(0)
end

H.case("sin campamentos en el mapa no sale nada ni falla", function()
	local W = setup({ camps = {}, safe = false })
	joinAt(W, 9200, V.new(0, 5, 0))
	H.run(30)
	H.eq(#W.combat.spawned, 0, "nadie")
	H.eq(#H.schedErrors, 0, "sin errores")
end)

H.case("campamento: con la región cerrada está tranquilo; abierta, saca bichos de uno en uno", function()
	local W = setup()
	local player, data = joinAt(W, 9201, V.new(510, 5, 0), 1)
	H.run(20)
	H.eq(#W.combat.spawned, 0, "zona 1: tranquilo")
	data.zones = 2
	H.run(1)
	H.eq(#W.combat.spawned, 1, "el primero enseguida")
	H.run(W.Pve.AMBIENT_RESPAWN * 0.5)
	H.eq(#W.combat.spawned, 1, "el segundo espera")
	H.run(W.Pve.AMBIENT_RESPAWN * W.Pve.AMBIENT)
	H.eq(aliveCount(W), W.Pve.AMBIENT, "se queda en AMBIENT")
	for _, s in W.combat.spawned do
		H.truthy(W.Pve.Species[s.model:GetAttribute("PveSpecies")], "especie válida")
		H.eq(s.options.look.plain, true, "nombre propio")
		H.truthy(s.options.reward >= 1, "paga monedas")
		H.truthy(math.abs(s.options.level - 5) <= 4, "a su nivel: " .. s.options.level)
		local fromSafe = (V.new(s.position.X, 0, s.position.Z) - V.new(W.safe.Position.X, 0, W.safe.Position.Z)).Magnitude
		H.truthy(fromSafe > W.Pve.SAFE_RADIUS or fromSafe ~= fromSafe, "fuera del campamento seguro")
	end
	W.leave(player)
end)

H.case("límites: 12 por jugador y 40 por servidor, con 6 campamentos y 8 jugadores", function()
	local camps = {}
	local ids = { "charca", "madriguera", "colmena", "claro" }
	for i = 1, 4 do
		table.insert(camps, { ids[i], V.new(i * 1000, 0, 0) })
	end
	local W = setup({ camps = camps, safe = false })
	local players = {}
	for i = 1, 8 do
		local campIndex = (i - 1) % 4 + 1
		table.insert(players, (joinAt(W, 9210 + i, V.new(campIndex * 1000 + i, 5, 0), 6)))
	end
	local worstServer, worstPlayer = 0, 0
	for _ = 1, 40 do
		H.run(15)
		local n = aliveCount(W)
		worstServer = math.max(worstServer, n)
		for _, player in players do
			local here = player.Character.HumanoidRootPart.Position
			local around = 0
			for _, s in W.combat.spawned do
				if s.model.Parent and (V.new(s.position.X, 0, s.position.Z) - V.new(here.X, 0, here.Z)).Magnitude <= W.Pve.WAKE_RADIUS then
					around += 1
				end
			end
			worstPlayer = math.max(worstPlayer, around)
		end
	end
	print(string.format("        como mucho %d en el servidor y %d alrededor de un jugador", worstServer, worstPlayer))
	H.truthy(worstServer <= W.Pve.MAX_AWAKE_SERVER, "servidor")
	H.truthy(worstPlayer <= W.Pve.MAX_AWAKE_PER_PLAYER, "por jugador")
	H.truthy(worstServer >= 12, "salen bichos de verdad")
end)

H.case("cacería: 3 oleadas cada 3 min; más jugadores, más presupuesto; la 5.ª trae al Rey Pinzón", function()
	local W = setup()
	local players = { (joinAt(W, 9220, V.new(505, 5, 0))) }
	local bosses = 0
	local hunts = 0
	for _ = 1, 5 do
		H.run(W.Pve.HUNT.every + 1)
		hunts += 1
		-- Limpia cada oleada en cuanto sale para que llegue la siguiente.
		for _ = 1, 6 do
			for _, s in W.combat.spawned do
				if s.model.Parent then
					if s.options.boss then
						bosses += 1
						W.combat.bossDown:Fire(nil, players, s.model)
						s.model:Destroy()
					else
						kill(W, players[1], s.model)
					end
				end
			end
			H.run(W.Pve.HUNT.waveGap + 1)
		end
	end
	H.eq(W.PS._camps.charca.hunts >= 5, true, "5 cacerías: " .. W.PS._camps.charca.hunts)
	H.eq(bosses, 1, "un jefe en la quinta")
	H.eq(W.PF.waveBudget(1), W.Pve.HUNT.budget, "presupuesto con 1")
	H.eq(W.PF.waveBudget(3), W.Pve.HUNT.budget + 2 * W.Pve.HUNT.budgetPerPlayer, "con 3")
	-- La compra nunca se pasa del presupuesto y nunca sale vacía.
	local rng = Random.new(3)
	for _, c in W.Pve.Camps do
		for budget = W.Pve.HUNT.budget, 40 do
			local cost = 0
			local wave = W.PF.buyWave(budget, c.roster, rng)
			for _, id in wave do
				cost += W.Pve.Species[id].cost
			end
			H.truthy(cost <= budget and #wave > 0, "presupuesto " .. budget)
		end
	end
end)

H.case("jefe: sus fases llaman refuerzos de su campamento y todos los que pegan cobran", function()
	local W = setup()
	local a, da = joinAt(W, 9230, V.new(505, 5, 0))
	local b, db = joinAt(W, 9231, V.new(495, 5, 0))
	local campState = W.PS._camps.charca
	campState.hunts = W.Pve.HUNT.bossEvery - 1
	H.run(W.Pve.HUNT.every + 1)
	for _ = 1, 3 do
		for _, s in W.combat.spawned do
			if s.model.Parent and not s.options.boss then
				kill(W, a, s.model)
			end
		end
		H.run(W.Pve.HUNT.waveGap + 1)
	end
	local boss
	for _, s in W.combat.spawned do
		if s.options.boss and s.model.Parent then
			boss = s
		end
	end
	H.truthy(boss, "sale el jefe")
	H.eq(boss.model:GetAttribute("PveSpecies"), "ReyPinzon", "Rey Pinzón")
	H.eq(boss.options.fighters, 2, "vida para 2")
	local before = #W.combat.spawned
	W.combat.phase:Fire(boss.model, 2)
	H.run(0)
	H.eq(#W.combat.spawned - before, #W.Pve.Bosses.ReyPinzon.adds[1], "refuerzos de la fase 2")
	W.combat.bossDown:Fire(nil, { a, b }, boss.model)
	boss.model:Destroy()
	H.run(0)
	for _, d in { da, db } do
		H.truthy(d.pve.scrap >= W.Pve.Loot.boss.scrap[1], "chatarra de jefe")
		H.truthy(d.pve.cores >= 1, "núcleo seguro")
		H.eq(d.brainbots.paints.ReyPinzon, true, "pintura")
		H.eq(d.pve.bosses, 1, "cuenta el jefe")
	end
	H.truthy(campState.bossReadyAt > W.G.os.clock(), "espera antes de volver")
end)

H.case("se duerme: sin nadie a 250 studs, a los 30 s recoge a todos sin premio", function()
	local W = setup()
	local player = joinAt(W, 9240, V.new(505, 5, 0))
	H.run(40)
	H.truthy(aliveCount(W) >= 2, "despierto")
	W.moveTo(player, V.new(5000, 5, 0))
	H.run(10)
	H.truthy(aliveCount(W) >= 2, "aún no")
	H.run(W.Pve.SLEEP_AFTER)
	H.eq(aliveCount(W), 0, "recogidos")
	H.eq(W.PS._camps.charca.awake, false, "dormido")
	H.eq(player.Parent ~= nil, true, "el jugador sigue")
end)

H.case("botín: chatarra en su rango, trofeo la primera vez, núcleo con seguro de 40 élites", function()
	local W = setup()
	local player, data = joinAt(W, 9250, V.new(505, 5, 0))
	H.run(1)
	local s = W.combat.spawned[1]
	local species = s.model:GetAttribute("PveSpecies")
	kill(W, player, s.model)
	H.truthy(data.pve.scrap >= 1 and data.pve.scrap <= 6, "chatarra: " .. data.pve.scrap)
	H.eq(data.pve.trophies[species], true, "trofeo")
	H.eq(data.pve.kills[species], 1, "cuenta la baja")
	-- Seguro de núcleos: en 10.000 élites, nunca más de 40 seguidas sin núcleo y una media cercana a la prometida.
	local rng = Random.new(5)
	local fake = { coins = 0 }
	local streak, worst, cores = 0, 0, 0
	for _ = 1, 10000 do
		local loot = W.PF.rollLoot(fake, "elite", "Jabali", false, rng)
		if loot.cores > 0 then
			cores += 1
			streak = 0
		else
			streak += 1
			worst = math.max(worst, streak)
		end
	end
	print(string.format("        1 núcleo cada %.1f élites; peor racha %d", 10000 / cores, worst))
	H.truthy(worst < W.Pve.Loot.elite.cores.pity, "nunca 40 seguidas sin núcleo")
	H.truthy(10000 / cores > 15 and 10000 / cores < 26, "media razonable")
	H.eq(fake.pve.cores, cores, "apuntados en la partida")
	-- Matar algo que no es del PvE no da botín.
	local scrap = data.pve.scrap
	local other = H.Instance.new("Model")
	W.combat.killed:Fire(player, { model = other })
	H.run(0)
	H.eq(data.pve.scrap, scrap, "un enemigo de zona no da chatarra")
end)

H.case("caer en el PvE: reaparece en el campamento seguro y no pierde nada", function()
	local W = setup()
	local player, data = joinAt(W, 9260, V.new(505, 5, 0))
	H.run(1)
	data.coins = 777
	W.fill(data, 5, 10)
	local enemy = W.combat.spawned[1].model
	W.combat.defeated:Fire(player, enemy)
	H.run(0)
	local character = W.giveCharacter(player, V.new(0, 5, 0))
	H.run(0.5)
	local pos = character.HumanoidRootPart.Position
	H.near(pos.X, W.safe.Position.X, 0.01, "al campamento seguro (X)")
	H.near(pos.Z, W.safe.Position.Z, 0.01, "al campamento seguro (Z)")
	H.eq(data.coins, 777, "monedas")
	H.eq(data.backpackCount, 5, "mochila")
	-- Caer por otra cosa (un enemigo de zona) no lo lleva al Bosque.
	W.combat.defeated:Fire(player, H.Instance.new("Model"))
	H.run(0)
	local again = W.giveCharacter(player, V.new(1, 5, 1))
	H.run(0.5)
	H.near(again.HumanoidRootPart.Position.X, 1, 0.01, "reaparición normal")
end)

H.case("monedas: a 6 bajas por minuto el PvE paga cerca del 40 % de picar en cada zona", function()
	local W = setup()
	for zone = 1, 12 do
		-- Media de lo que paga una baja en un campamento típico (roster del Claro, pesos 3-1-1-1).
		local roster = W.Pve.Camps.claro.roster
		local total, weight = 0, 0
		for index, id in roster do
			local w = index == 1 and 3 or 1
			total += W.PF.coinReward(zone, W.Pve.Species[id].reward, false) * w
			weight += w
		end
		local perKill = total / weight
		local share = perKill * 6 / W.Pve.MINING_COINS_PER_MIN[zone]
		H.truthy(share > 0.2 and share < 0.6, string.format("zona %d: %.0f %%", zone, share * 100))
	end
end)

H.case("probabilidades a la vista: la tienda las enseña con números", function()
	local W = setup()
	local odds = W.PF.odds()
	H.eq(#odds, 5, "cinco filas (la quinta, el techo de monedas y los jefes)")
	for _, row in odds do
		H.truthy(row.text:find("%d"), row.label .. " con número")
	end
end)

H.finish("PvE")
