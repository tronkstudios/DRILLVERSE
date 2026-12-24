-- PvE en modo parcelas (20-12-2026): combate que no mata, techo de monedas de las bajas, jefes en
-- los 4 campamentos con su tabla de recompensas y Brainbots con precios de parcelas.
--   py tests/luau/qa_correr.py pve_parcelas
-- Dos montajes: CombatService REAL sobre el doble de Roblox (como qa_combate_ninos) para el combate,
-- y PveService real con un CombatService de mentira (como qa_pve) para el techo y los jefes.
local V = H.Vector3

------------------------------------------------------------------ MONTAJE 1: COMBATE REAL
local fakeModels = {
	enemy = function(look)
		local model = H.Instance.new("Model")
		model.Name = look.name
		model:SetAttribute("Size", look.size)
		return model
	end,
}

local function combatWorld()
	local W = H.server({ studio = false, extraStubs = { ["shared/EnemyModels"] = fakeModels } })
	local map = W.STUBS["server/Services/MapService"]
	map.fieldAt = function() return nil end
	W.CS = W.require("server/Services/CombatService")
	W.CS.groundAt = function() return 0 end
	W.CS.start()
	W.Combat = W.require("shared/Config/Combat")
	W.Remotes = W.G.game:GetService("ReplicatedStorage").CombatRemotes
	H.run(0)
	return W
end

local function fighter(W, userId, position)
	local player, data = W.join({ userId = userId, position = position or V.new(0, 3, 0) })
	local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
	humanoid.Health = 100
	rawset(humanoid, "TakeDamage", function(self, amount)
		self.Health -= amount
	end)
	local tool = H.Instance.new("Tool", player.Character)
	tool:SetAttribute("DrillId", 1)
	return player, data, humanoid
end

local function notes(W)
	local list = {}
	local original = W.GS.notify
	W.GS.notify = function(player, text, ...)
		table.insert(list, text)
		if original then
			return original(player, text, ...)
		end
	end
	return list
end

H.case("los bichos no matan: un golpe que te dejaría a 0 te rescata con la vida llena", function()
	local W = combatWorld()
	H.eq(W.Combat.ENEMIES_KILL, false, "interruptor apagado")
	local player, data, humanoid = fighter(W, 9601)
	local coins = data.coins
	local rescued, flags = 0, {}
	W.CS.PlayerDefeated:Connect(function(_, _, flag)
		rescued += 1
		table.insert(flags, flag)
	end)
	-- Un choque perdido seguro (bicho «demasiado poderoso») con 1 de vida: el golpe sobraría.
	local level = W.CS.playerLevel(player) + W.Combat.OVERWHELM_GAP
	local model = W.CS.spawnEnemyAt(V.new(0, 0, -6), { kind = "Grunt", level = level, elite = false, rise = false, terrain = false,
		reward = 10, look = { name = "Bruto" }, aggro = 200 })
	humanoid.Health = 1
	local lowest = humanoid.Health
	local clashed = false
	for _ = 1, 900 do
		H.run(1 / 30)
		lowest = math.min(lowest, humanoid.Health)
		if not clashed and model:GetAttribute("State") == "Windup" then
			W.Remotes.Attack.OnServerEvent:Fire(player)
		end
		if model:GetAttribute("State") == "Clash" then
			clashed = true
		end
		if rescued > 0 then
			break
		end
	end
	H.truthy(rescued >= 1, "le ha llegado un golpe de sobra")
	H.truthy(lowest > 0, "nunca baja de 0: " .. tostring(lowest))
	H.eq(humanoid.Health, humanoid.MaxHealth, "vida llena")
	H.eq(flags[1], true, "avisa de rescate (tercer argumento)")
	H.eq(data.coins, coins, "no pierde monedas")
	-- Respiro: durante RESCUE_INVULN s no le hacen nada.
	local after = humanoid.Health
	H.run(W.Combat.RESCUE_INVULN * 0.8)
	H.eq(humanoid.Health, after, "respiro sin golpes")
	W.leave(player)
end)

H.case("filtro de monedas: CombatService paga lo que diga rewardFilter y sin aviso de +0", function()
	local W = combatWorld()
	local list = notes(W)
	local player, data = fighter(W, 9602)
	local m1 = W.CS.spawnEnemyAt(V.new(0, 0, -5), { kind = "Grunt", level = 1, elite = false, rise = false, terrain = false, reward = 100, look = { name = "A" }, aggro = 0 })
	W.CS.rewardFilter = function(_, _, model, amount)
		return if model == m1 then 0 else amount / 2
	end
	local before = data.coins
	W.CS.killEnemy(m1, player)
	H.run(0)
	H.eq(data.coins, before, "0 monedas")
	for _, text in list do
		H.truthy(not text:find("+0 monedas", 1, true), "sin «+0 monedas»")
	end
	local m2 = W.CS.spawnEnemyAt(V.new(0, 0, -5), { kind = "Grunt", level = 1, elite = false, rise = false, terrain = false, reward = 100, look = { name = "B" }, aggro = 0 })
	W.CS.killEnemy(m2, player)
	H.run(0)
	H.truthy(data.coins - before >= 50 and data.coins - before < 100, "la mitad: " .. (data.coins - before))
	-- Un filtro roto no cambia nada.
	W.CS.rewardFilter = function()
		error("roto")
	end
	local m3 = W.CS.spawnEnemyAt(V.new(0, 0, -5), { kind = "Grunt", level = 1, elite = false, rise = false, terrain = false, reward = 100, look = { name = "C" }, aggro = 0 })
	local mid = data.coins
	W.CS.killEnemy(m3, player)
	H.run(0)
	H.truthy(data.coins - mid >= 100, "filtro roto: paga entero")
	W.leave(player)
end)

H.case("jefe con vida propia: bossHits manda sobre los 400 golpes del jefe de zona", function()
	local W = combatWorld()
	local Pve = W.require("shared/Config/Pve")
	local short = W.CS.spawnEnemyAt(V.new(0, 0, -20), { level = 5, rise = false, terrain = false, reward = 0, look = { name = "J", species = "boar" },
		boss = { name = "J", phases = Pve.Bosses.JabaliMayor.phases }, bossHits = Pve.Bosses.JabaliMayor.hits })
	local long = W.CS.spawnEnemyAt(V.new(30, 0, -20), { level = 5, rise = false, terrain = false, reward = 0, look = { name = "K" },
		boss = { name = "K", phases = Pve.Bosses.JabaliMayor.phases } })
	local ratio = short:GetAttribute("MaxHP") / long:GetAttribute("MaxHP")
	H.near(ratio, Pve.Bosses.JabaliMayor.hits / W.Combat.BOSS.hits, 0.02, "vida en proporción")
	for id, boss in Pve.Bosses do
		H.truthy(boss.hits and boss.hits >= 40 and boss.hits <= 100, id .. ": entre 40 y 100 golpes")
		for _, phase in boss.phases do
			for _, attack in phase do
				H.truthy(W.Combat.Attacks[attack], id .. " ataque " .. attack)
			end
		end
	end
end)

------------------------------------------------------------------ MONTAJE 2: PVE CON COMBATE DE MENTIRA
local function combatStub(W)
	local stub = { spawned = {}, level = 5 }
	local function event()
		return H.Instance.new("BindableEvent")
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
		model:Destroy()
	end
	function stub.playerLevel()
		return stub.level
	end
	return stub
end

local CAMPS = { charca = V.new(500, 0, 0), madriguera = V.new(900, 0, 0), colmena = V.new(1300, 0, 0), claro = V.new(1700, 0, 0) }

local function pveWorld()
	local W = H.server({})
	W.Pve = W.require("shared/Config/Pve")
	W.PF = W.require("shared/PveFormulas")
	W.combat = combatStub(W)
	for id, at in CAMPS do
		local part = H.Instance.new("Part", W.workspace)
		part.Position = at
		part:SetAttribute("Camp", id)
		part:AddTag("PveCamp")
	end
	local safe = H.Instance.new("Part", W.workspace)
	safe.Position = V.new(500, 0, -60)
	safe.CFrame = CFrame.new(safe.Position)
	safe:SetAttribute("Region", "bosque")
	safe:AddTag("PveSafeSpawn")
	W.safe = safe
	W.PS = W.require("server/Services/PveService")
	W.PS.start(W.GS, W.combat, W.DS, { seed = 7 })
	H.run(0)
	return W
end

local function joinAt(W, userId, position, zones)
	local player, data = W.join({ userId = userId, position = position })
	data.zones = zones or 3
	player.Character:FindFirstChildOfClass("Humanoid").Health = 100
	return player, data
end

local function firstBug(W)
	for _, s in W.combat.spawned do
		if s.model.Parent and not s.options.boss then
			return s
		end
	end
	return nil
end

H.case("techo: las bajas pagan como mucho CAP.minutes de picar por hora y avisa una vez", function()
	local W = pveWorld()
	local list = notes(W)
	local player, data = joinAt(W, 9610, V.new(505, 5, 0), 4)
	H.run(1)
	local bug = firstBug(W)
	H.truthy(bug, "sale un bicho")
	H.truthy(type(W.combat.rewardFilter) == "function", "PveService pone el filtro")
	local cap = W.PF.capTotal(data)
	H.eq(cap, math.floor(W.Pve.MINING_COINS_PER_MIN[4] * W.Pve.CAP.minutes + 0.5), "techo de la parcela 4")
	local paid, warnings = 0, 0
	for _ = 1, 2000 do
		paid += W.combat.rewardFilter(player, data, bug.model, bug.options.reward)
	end
	H.eq(paid, cap, "cobra justo el techo")
	for _, text in list do
		if text:find("muchas monedas esta hora", 1, true) then
			warnings += 1
		end
	end
	H.eq(warnings, 1, "un solo aviso")
	-- Un enemigo que no es del PvE no tiene techo.
	H.eq(W.combat.rewardFilter(player, data, H.Instance.new("Model"), 500), 500, "fuera del PvE, igual")
	-- La chatarra sigue saliendo aunque no haya monedas.
	local scrap = data.pve.scrap
	W.combat.killed:Fire(player, { model = bug.model })
	H.run(0)
	H.truthy(data.pve.scrap > scrap, "chatarra con el techo lleno")
	-- Ventana nueva (fórmula con reloj propio): vuelve a pagar.
	local again = W.PF.capCoins(data, 10, data.pve.capStart + W.Pve.CAP.window + 1)
	H.eq(again, 10, "a la hora siguiente paga")
	H.eq(data.pve.capWarned, false, "el aviso vuelve a estar listo")
	-- Reloj guardado absurdo (del futuro): ventana nueva, nada de quedarse sin pagar para siempre.
	data.pve.capStart = W.G.os.time() + 99999
	H.eq(W.PF.capCoins(data, 7, W.G.os.time()), 7, "reloj raro: paga")
	W.leave(player)
end)

H.case("jefes: uno por campamento, salen con su vida, sin monedas de CombatService y con corona", function()
	local W = pveWorld()
	for id, at in CAMPS do
		local def = W.Pve.Camps[id]
		H.truthy(def.boss and W.Pve.Bosses[def.boss], id .. " tiene jefe")
		local player = joinAt(W, 9620 + #W.combat.spawned, at + V.new(5, 5, 0))
		local campState = W.PS._camps[id]
		campState.hunts = W.Pve.HUNT.bossEvery - 1
		H.run(W.Pve.HUNT.every + 1)
		for _ = 1, 3 do
			for _, s in W.combat.spawned do
				if s.model.Parent and not s.options.boss and s.model:GetAttribute("PveCamp") == id then
					W.combat.killed:Fire(player, { model = s.model })
					s.model:Destroy()
				end
			end
			H.run(W.Pve.HUNT.waveGap + 1)
		end
		local boss
		for _, s in W.combat.spawned do
			if s.options.boss and s.model:GetAttribute("PveCamp") == id then
				boss = s
			end
		end
		H.truthy(boss, id .. ": sale su jefe")
		H.eq(boss.model:GetAttribute("PveSpecies"), def.boss, id .. ": el suyo")
		H.eq(boss.options.bossHits, W.Pve.Bosses[def.boss].hits, id .. ": vida propia")
		H.eq(boss.options.reward, 0, id .. ": las monedas las paga PveService")
		H.eq(W.combat.rewardFilter(player, nil, boss.model, 999), 0, id .. ": el filtro no paga al jefe")
		W.leave(player)
	end
end)

H.case("recompensa de jefe: la 1.ª vez firstMinutes, luego minutes, como mucho paidPerHour por hora", function()
	local W = pveWorld()
	local list = notes(W)
	local a, da = joinAt(W, 9630, V.new(505, 5, 0), 5)
	local b, db = joinAt(W, 9631, V.new(495, 5, 0), 2)
	W.PF.ensure(da)
	W.PF.ensure(db)
	local perMinA, perMinB = W.Pve.MINING_COINS_PER_MIN[5], W.Pve.MINING_COINS_PER_MIN[2]
	local R = W.Pve.BOSS_REWARD
	local campState = W.PS._camps.charca
	local function beatBoss()
		local model = H.Instance.new("Model")
		model.Parent = W.workspace
		-- Lo registra como jefe del Rey Pinzón, igual que spawnOne.
		W.PS._tracked[model] = { camp = campState, species = "ReyPinzon", tier = "boss", shiny = false }
		local ca, cb = da.coins, db.coins
		local sa, sb = da.pve.scrap, db.pve.scrap
		W.combat.bossDown:Fire(nil, { a, b }, model)
		H.run(0)
		return da.coins - ca, db.coins - cb, da.pve.scrap - sa, db.pve.scrap - sb
	end
	local ga, gb, sa = beatBoss()
	H.eq(ga, math.floor(perMinA * R.firstMinutes + 0.5), "A, primera vez")
	H.eq(gb, math.floor(perMinB * R.firstMinutes + 0.5), "B, primera vez (con su parcela)")
	H.truthy(sa >= W.Pve.Loot.boss.scrap[1], "chatarra de jefe")
	local found = false
	for _, text in list do
		found = found or text:find("Primera vez que vences", 1, true) ~= nil
	end
	H.truthy(found, "aviso de primera vez")
	for k = 1, R.paidPerHour do
		local g = beatBoss()
		H.eq(g, math.floor(perMinA * R.minutes + 0.5), "pago normal " .. k)
	end
	local g, _, s = beatBoss()
	H.eq(g, 0, "pasado el tope de la hora: sin monedas")
	H.truthy(s >= W.Pve.Loot.boss.scrap[1], "pero con chatarra")
	H.truthy(da.pve.cores >= R.paidPerHour + 2, "y núcleo cada vez")
	-- Otro jefe distinto: su primera vez paga aunque la hora esté llena (una vez en la vida).
	local first = W.PF.bossCoins(da, "SetaGorda", W.G.os.time())
	H.eq(first.coins, math.floor(perMinA * W.Pve.Bosses.SetaGorda.firstMinutes + 0.5), "primera vez de otro jefe")
	H.eq(W.PF.bossCoins(da, "SetaGorda", W.G.os.time()).coins, 0, "y luego respeta el tope")
	-- Ventana nueva: vuelve a pagar.
	H.truthy(W.PF.bossCoins(da, "SetaGorda", da.pve.bossStart + W.Pve.CAP.window + 1).coins > 0, "a la hora siguiente paga")
	W.leave(a)
	W.leave(b)
end)

H.case("rescate en el PvE: vuelve al campamento seguro al momento, sin morir y sin perder nada", function()
	local W = pveWorld()
	local player, data = joinAt(W, 9640, V.new(505, 5, 0))
	H.run(1)
	local bug = firstBug(W)
	data.coins = 4321
	data.backpackCount = 7
	W.combat.defeated:Fire(player, bug.model, true)
	H.run(0)
	local pos = player.Character.HumanoidRootPart.Position
	H.near(pos.X, W.safe.Position.X, 0.01, "al campamento seguro (X)")
	H.near(pos.Z, W.safe.Position.Z, 0.01, "al campamento seguro (Z)")
	H.eq(data.coins, 4321, "monedas")
	H.eq(data.backpackCount, 7, "mochila")
	W.leave(player)
end)

H.case("partida vieja: gana los campos del techo sin perder nada; números rotos se arreglan", function()
	local W = pveWorld()
	local data = { zones = 3, pve = { scrap = 50, capCoins = -5, bossPaid = 0 / 0 } }
	W.PF.ensure(data)
	H.eq(data.pve.scrap, 50, "conserva chatarra")
	H.eq(data.pve.capCoins, 0, "negativo arreglado")
	H.eq(data.pve.bossPaid, 0, "NaN arreglado")
	H.eq(type(data.pve.bossFirst), "table", "bossFirst")
	H.eq(data.pve.capWarned, false, "capWarned")
end)

H.finish("PvE en parcelas")
