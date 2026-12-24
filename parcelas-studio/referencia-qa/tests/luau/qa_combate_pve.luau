-- Cambios del combate para el PvE con el CombatService REAL (IA, daño y remotos) sobre el doble
-- de Roblox: explosivo, apoyo, fichas de ataque y el modificador de los Brainbots.
--   py tests/luau/qa_correr.py combate_pve
-- EnemyModels es un doble (sin piezas) y el suelo es plano (CombatService.groundAt = 0).
-- No mide animaciones, avisos en pantalla ni rendimiento: eso es de Studio.
local V = H.Vector3

local fakeModels = {
	enemy = function(look)
		local model = H.Instance.new("Model")
		model.Name = look.name
		model:SetAttribute("Size", look.size)
		return model
	end,
}

local function setup()
	local W = H.server({ studio = false, extraStubs = { ["shared/EnemyModels"] = fakeModels } })
	local map = W.STUBS["server/Services/MapService"]
	map.fieldAt = function() return nil end
	W.CS = W.require("server/Services/CombatService")
	W.CS.groundAt = function() return 0 end
	W.CS.start()
	W.Combat = W.require("shared/Config/Combat")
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

local function spawn(W, kind, position, extra)
	local options = { kind = kind, level = 1, elite = false, rise = false, terrain = false, reward = 10, look = { name = kind } }
	for key, value in extra or {} do
		options[key] = value
	end
	return W.CS.spawnEnemyAt(position, options)
end

H.case("explosivo: corre, se infla, explota en área y desaparece SIN premio", function()
	local W = setup()
	local player, _, humanoid = fighter(W, 9300)
	local kills = 0
	W.CS.EnemyKilled:Connect(function()
		kills += 1
	end)
	local model = spawn(W, "Exploder", V.new(12, 0, 0))
	H.run(4)
	H.truthy(humanoid.Health < 100, "le ha dado: " .. humanoid.Health)
	H.truthy(humanoid.Health > 50, "pensado para un niño: no te deja a menos de la mitad")
	H.eq(model:GetAttribute("Exploded"), true, "ha explotado")
	H.run(3)
	H.eq(model.Parent, nil, "ya no está")
	H.eq(kills, 0, "sin premio")
	W.leave(player)
end)

H.case("explosivo derribado a tiempo: no explota y paga la baja", function()
	local W = setup()
	local player, data = fighter(W, 9301)
	local got
	W.CS.EnemyKilled:Connect(function(who, info)
		got = { who = who, info = info }
	end)
	local coins = data.coins
	local model = spawn(W, "Exploder", V.new(30, 0, 0))
	W.CS.killEnemy(model, player)
	H.run(3)
	H.truthy(got and got.who == player, "cuenta la baja")
	H.truthy(data.coins > coins, "cobra")
	H.eq(model:GetAttribute("Exploded"), nil, "no explotó")
	W.leave(player)
end)

H.case("fichas de ataque: con 7 enemigos alrededor, como mucho 3 te atacan a la vez", function()
	local W = setup()
	local player, _, humanoid = fighter(W, 9302)
	local models = {}
	for i = 1, 7 do
		local angle = i / 7 * math.pi * 2
		table.insert(models, spawn(W, "Grunt", V.new(math.cos(angle) * 6, 0, math.sin(angle) * 6)))
	end
	local worst = 0
	for _ = 1, 300 do
		H.run(1 / 30)
		humanoid.Health = 100 -- que no muera: solo contamos atacantes
		local attacking = 0
		for _, model in models do
			local state = model:GetAttribute("State")
			if state == "Windup" or state == "Strike" then
				attacking += 1
			end
		end
		worst = math.max(worst, attacking)
	end
	print("        como mucho " .. worst .. " atacando a la vez")
	H.truthy(worst >= 1, "atacan")
	H.truthy(worst <= W.Combat.MAX_ATTACKERS, "fichas")
	W.leave(player)
end)

H.case("apoyo: pone escudo a un aliado cercano y ese aliado recibe menos daño", function()
	local W = setup()
	local player, _, humanoid = fighter(W, 9303, V.new(0, 3, 60))
	local grunt = spawn(W, "Grunt", V.new(0, 0, 0), { aggro = 200, level = 30 })
	spawn(W, "Support", V.new(10, 0, 0), { aggro = 200 })
	local shielded = false
	for _ = 1, 120 do
		H.run(1 / 30)
		humanoid.Health = 100
		if grunt:GetAttribute("Shielded") then
			shielded = true
			break
		end
	end
	H.truthy(shielded, "el aliado tiene escudo")
	local function quake()
		local before = grunt:GetAttribute("HP")
		W.CS.useAbility(player, "Quake", grunt:GetPivot().Position, V.new(0, 0, -1), 10)
		return before - grunt:GetAttribute("HP")
	end
	local shieldedHit = quake()
	H.run(W.Combat.SUPPORT.duration + 0.5)
	H.eq(grunt:GetAttribute("Shielded"), false, "el escudo se acaba")
	local plainHit = quake()
	H.truthy(shieldedHit > 0 and plainHit > 0, string.format("le pega: %.1f con escudo, %.1f sin", shieldedHit, plainHit))
	H.near(shieldedHit / plainHit, 1 - W.Combat.SUPPORT.reduction, 0.01, "con escudo quita el 60 %")
	W.leave(player)
end)

H.case("modificador de Brainbot: dealt multiplica tu daño y taken el que recibes; si falla, todo normal", function()
	local W = setup()
	local player, _, humanoid = fighter(W, 9304, V.new(0, 3, 60))
	local mods = { dealt = 1, taken = 1 }
	W.CS.setModifier(function()
		return mods
	end)
	local function hit()
		-- Un blanco nuevo cada vez: así ningún golpe se queda corto porque el bicho ya está casi muerto.
		local target = spawn(W, "Brute", V.new(0, 0, 0), { aggro = 1, level = 30 })
		local before = target:GetAttribute("HP")
		W.CS.useAbility(player, "Quake", target:GetPivot().Position, V.new(0, 0, -1), 10)
		local done = before - target:GetAttribute("HP")
		W.CS.despawnEnemy(target)
		return done
	end
	local base = hit()
	mods.dealt = 2.5
	H.near(hit() / base, 2.5, 0.01, "x2,5")
	W.CS.setModifier(function()
		error("roto")
	end)
	H.near(hit() / base, 1, 0.01, "si el modificador falla, daño normal")
	-- Daño recibido: un bicho pega a un jugador quieto.
	W.CS.setModifier(function()
		return { taken = 0.4 }
	end)
	local biter = spawn(W, "Grunt", V.new(0, 0, 66.5), { aggro = 200 })
	local lowest = 100
	for _ = 1, 150 do
		H.run(1 / 30)
		lowest = math.min(lowest, humanoid.Health)
	end
	local taken = 100 - lowest
	H.truthy(taken > 0, "le pegan")
	local full = W.require("shared/CombatFormulas").enemyDamage(1, W.CS.playerLevel(player)) * W.Combat.Attacks.Thrust.damage
	H.truthy(taken <= full * 0.4 * 3 + 0.01, string.format("recibe un 40 %%: %.1f (golpe entero %.1f)", taken, full))
	biter:Destroy()
	W.leave(player)
end)

H.case("habilidad del Brainbot: con BrainbotAbility en el personaje, R lanza su especial", function()
	local W = setup()
	local player = fighter(W, 9305)
	local fired = {}
	local real = W.CS.useAbility
	W.CS.useAbility = function(p, name, ...)
		table.insert(fired, name)
		return real(p, name, ...)
	end
	-- onAbility llama a CombatService.useAbility por la tabla del módulo.
	player.Character:SetAttribute("BrainbotAbility", "BB_Siesta")
	W.G.game:GetService("ReplicatedStorage").CombatRemotes.Ability.OnServerEvent:Fire(player)
	H.run(0.1)
	H.eq(fired[1], "BB_Siesta", "especial del Brainbot")
	player.Character:SetAttribute("BrainbotAbility", "NoExiste")
	H.run(20)
	W.G.game:GetService("ReplicatedStorage").CombatRemotes.Ability.OnServerEvent:Fire(player)
	H.run(0.1)
	H.eq(fired[2], "Quake", "un nombre inventado vuelve a la del taladro")
	W.CS.useAbility = real
	W.leave(player)
end)

H.finish("Combate del PvE")
