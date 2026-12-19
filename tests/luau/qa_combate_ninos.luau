-- Combate apto para niños (19-12-2026): auto-apuntado, golpes que se notan, choques que no matan
-- y enemigos del temblor junto al jugador en las zonas de paisaje abierto.
--   py tests/luau/qa_correr.py combate_ninos
-- Mismo montaje que qa_combate_pve: CombatService REAL sobre el doble de Roblox, suelo plano.
local V = H.Vector3

local fakeModels = {
	enemy = function(look)
		local model = H.Instance.new("Model")
		model.Name = look.name
		model:SetAttribute("Size", look.size)
		return model
	end,
}

local function setup(fieldAt)
	local W = H.server({ studio = false, extraStubs = { ["shared/EnemyModels"] = fakeModels } })
	local map = W.STUBS["server/Services/MapService"]
	map.fieldAt = fieldAt or function() return nil end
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

local function spawn(W, kind, position, extra)
	local options = { kind = kind, level = 1, elite = false, rise = false, terrain = false, reward = 10, look = { name = kind }, aggro = 0 }
	for key, value in extra or {} do
		options[key] = value
	end
	return W.CS.spawnEnemyAt(position, options)
end

local function attack(W, player, aimed)
	W.Remotes.Attack.OnServerEvent:Fire(player, nil, aimed)
	H.run(0.45)
end

H.case("auto-apuntado: el golpe normal acierta a un enemigo que está DETRÁS", function()
	local W = setup()
	local player = fighter(W, 9400)
	-- El personaje mira hacia -Z; el enemigo está a 6 studs por detrás (+Z).
	local model = spawn(W, "Grunt", V.new(0, 0, 6))
	local before = model:GetAttribute("HP")
	attack(W, player)
	H.truthy(model:GetAttribute("HP") < before, "le ha quitado vida: " .. before .. " -> " .. model:GetAttribute("HP"))
	W.leave(player)
end)

H.case("auto-apuntado: si el cliente apunta a uno al alcance, pega a ese y no al más cercano", function()
	local W = setup()
	local player = fighter(W, 9401)
	local near = spawn(W, "Grunt", V.new(0, 0, -5))
	local aimed = spawn(W, "Grunt", V.new(9, 0, 0))
	local nearHp, aimedHp = near:GetAttribute("HP"), aimed:GetAttribute("HP")
	attack(W, player, aimed)
	H.eq(near:GetAttribute("HP"), nearHp, "el cercano no recibe")
	H.truthy(aimed:GetAttribute("HP") < aimedHp, "el apuntado sí")
	W.leave(player)
end)

H.case("auto-apuntado: un objetivo trucado lejos no vale; pega al que está al alcance", function()
	local W = setup()
	local player = fighter(W, 9402)
	local near = spawn(W, "Grunt", V.new(0, 0, -5))
	local far = spawn(W, "Grunt", V.new(0, 0, -60))
	local nearHp, farHp = near:GetAttribute("HP"), far:GetAttribute("HP")
	attack(W, player, far)
	H.eq(far:GetAttribute("HP"), farHp, "el lejano no recibe")
	H.truthy(near:GetAttribute("HP") < nearHp, "el cercano sí")
	-- Basura en vez de un modelo: no rompe nada.
	W.Remotes.Attack.OnServerEvent:Fire(player, nil, "basura")
	W.Remotes.Attack.OnServerEvent:Fire(player, 42, {})
	H.run(0.5)
	W.leave(player)
end)

H.case("un bicho de tu nivel cae en 5 golpes o menos (antes 8)", function()
	local W = setup()
	local player = fighter(W, 9403)
	local level = W.CS.playerLevel(player)
	local worst = 0
	for _, kind in { "Grunt", "Charger", "Exploder", "Swarm" } do
		local model = spawn(W, kind, V.new(0, 0, -5), { level = level })
		local hits = 0
		while model:GetAttribute("HP") > 0 and hits < 30 do
			attack(W, player)
			hits += 1
		end
		print(string.format("        %s (nivel %d): %d golpes", kind, level, hits))
		worst = math.max(worst, hits)
		H.run(3)
	end
	H.truthy(worst <= 5, "como mucho 5 golpes: " .. worst)
	W.leave(player)
end)

H.case("blindado: de frente pierde la mitad del daño, no el 80 %", function()
	local W = setup()
	local player = fighter(W, 9404)
	-- El enemigo mira hacia -Z: puesto en +Z, el jugador (en el origen) le queda de frente.
	local model = spawn(W, "Shield", V.new(0, 0, 5), { level = 20 })
	local before = model:GetAttribute("HP")
	attack(W, player)
	local frontal = before - model:GetAttribute("HP")
	local plain = W.require("shared/Formulas").power(W.DS.get(player)) * W.Combat.ATTACK_DAMAGE_MULT
	print(string.format("        de frente %.2f de %.2f", frontal, plain))
	H.truthy(frontal < plain - 0.01, "el escudo sigue quitando algo")
	H.truthy(frontal >= plain * 0.5 - 0.01, "al menos la mitad")
	W.leave(player)
end)

H.case("perder un choque contra un enemigo ya no te mata", function()
	local W = setup()
	local player, _, humanoid = fighter(W, 9405)
	local defeated = 0
	W.CS.PlayerDefeated:Connect(function()
		defeated += 1
	end)
	local ended
	W.Remotes.ClashEnd.OnClientEvent = nil
	local level = W.CS.playerLevel(player) + W.Combat.OVERWHELM_GAP -- "demasiado poderoso": el choque se pierde seguro
	local model = spawn(W, "Grunt", V.new(0, 0, -6), { level = level, aggro = 200 })
	local clashed = false
	for _ = 1, 600 do
		H.run(1 / 30)
		if not clashed and model:GetAttribute("State") == "Windup" then
			W.Remotes.Attack.OnServerEvent:Fire(player)
		end
		if model:GetAttribute("State") == "Clash" then
			clashed = true
		end
		if clashed and model:GetAttribute("State") ~= "Clash" then
			ended = humanoid.Health
			break
		end
	end
	H.truthy(clashed, "ha habido choque")
	H.truthy(ended and ended > 0, "sigue vivo tras perder: vida " .. tostring(ended))
	H.eq(defeated, 0, "no cuenta como derribado")
	W.leave(player)
end)

H.case("contra enemigos el choque es siempre de machacar", function()
	local W = setup()
	H.eq(#W.Combat.CLASH_STYLES_PVE, 1, "un estilo")
	H.eq(W.Combat.CLASH_STYLES_PVE[1], "mash", "machacar")
end)

-- Un punto de la zona id (paisaje abierto) fuera de su mina, para poner al jugador.
local function spotIn(Zonas, field, id)
	local area = field.area
	for gx = -0.6, 0.6, 0.1 do
		for gz = -0.6, 0.6, 0.1 do
			local p = area.center + H.Vector3.new(area.half.X * gx, 3, area.half.Z * gz)
			local clear = true -- fuera de las tres montañas de su mapa
			for _, mine in Zonas.mines(field) do
				clear = clear and math.sqrt((p.X - mine.peak.X) ^ 2 + (p.Z - mine.peak.Z) ^ 2) > mine.r + 10
			end
			if clear and Zonas.at(p) == id then
				return p
			end
		end
	end
	return nil
end

local function openWorld()
	local Zonas
	local W = setup(function(position)
		return Zonas.at(position)
	end)
	Zonas = W.require("shared/Zonas")
	return W, Zonas, W.require("shared/Config/Fields")
end

local function nearOf(W, at, fieldId)
	local seen, worst = 0, 0
	for _, model in W.workspace:FindFirstChild("CombatEnemies"):GetChildren() do
		if model:GetAttribute("FieldId") == fieldId then
			seen += 1
			local p = model:GetPivot().Position
			worst = math.max(worst, math.sqrt((p.X - at.X) ^ 2 + (p.Z - at.Z) ^ 2))
		end
	end
	return seen, worst
end

H.case("temblor en las zonas de paisaje abierto (2, 3 y 4): los enemigos salen junto al jugador", function()
	local W, Zonas, Fields = openWorld()
	local tested = 0
	for id, field in Fields do
		if field.area and not W.Combat.TREMOR.disabledFields[id] then
			local at = spotIn(Zonas, field, id)
			H.truthy(at ~= nil, "hay sitio para el jugador en la zona " .. id)
			local player = fighter(W, 9410 + id, at)
			W.Remotes.Attack.OnServerEvent:Fire(player) -- activo (los AFK no cuentan)
			H.run(0.2)
			local count = W.CS.triggerQuake(id)
			H.truthy(count > 0, "salen enemigos en la zona " .. id)
			H.run(2)
			local seen, worst = nearOf(W, at, id)
			print(string.format("        zona %d (%s): %d enemigos, el más lejano a %.0f studs", id, field.name, seen, worst))
			H.truthy(seen > 0, "están en el mundo")
			H.truthy(worst < 60, "cerca del jugador (antes salían en la parcela antigua, a ~2000 studs)")
			W.CS.clearEnemies(id)
			W.leave(player)
			H.run(0.5)
			tested += 1
		end
	end
	H.truthy(tested >= 3, "zonas abiertas probadas: " .. tested)
end)

H.case("jefe de la Cantera Vieja (zona 4, paisaje abierto): sale junto a quien pelea", function()
	local W, Zonas, Fields = openWorld()
	H.truthy(Fields[4].area ~= nil and W.Combat.Bosses[4] ~= nil, "zona 4 abierta y con jefe")
	local at = spotIn(Zonas, Fields[4], 4)
	local player = fighter(W, 9420, at)
	W.Remotes.Attack.OnServerEvent:Fire(player)
	H.run(0.2)
	local boss = W.CS.spawnBoss(4)
	H.truthy(boss ~= nil, "sale el jefe")
	H.run(2)
	local p = boss:GetPivot().Position
	local d = math.sqrt((p.X - at.X) ^ 2 + (p.Z - at.Z) ^ 2)
	print(string.format("        jefe a %.0f studs del jugador", d))
	H.truthy(d < 60, "cerca del jugador")
	H.eq(Zonas.at(p), 4, "dentro de su zona")
	W.leave(player)
end)

H.finish("Combate para niños")
