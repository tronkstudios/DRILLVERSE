-- Brainbots con el código real (BrainbotService, PveFormulas, BrainbotModels, Config/Brainbots,
-- GameService y DataService) sobre el doble de Roblox. Ejecutar:
--   py tests/luau/qa_correr.py brainbots
-- CombatService es un doble: aquí se prueba la tienda, el guardado, pilotar y el modificador
-- que BrainbotService le da al combate. El combate en sí se prueba en Studio (tests/studio).
local V = H.Vector3

local function combatStub()
	local stub = { modifier = nil }
	function stub.setModifier(fn)
		stub.modifier = fn
	end
	return stub
end

local function setup(opts)
	opts = opts or {}
	local W = H.server({ backend = opts.backend, extraStubs = opts.extraStubs })
	W.Brainbots = W.require("shared/Config/Brainbots")
	W.PF = W.require("shared/PveFormulas")
	W.BS = W.require("server/Services/BrainbotService")
	W.combat = combatStub()
	W.BS.start(W.GS, W.combat, W.DS)
	H.run(0)
	return W
end

-- Llama al remoto Brainbot como el cliente (con un respiro para el límite de peticiones).
local function bb(W, player, action, arg)
	H.run(0.2)
	local result
	task.spawn(function()
		result = table.pack(W.BS.remote.fn.OnServerInvoke(player, action, arg))
	end)
	H.run(0)
	return table.unpack(result or {}, 1, result and result.n or 0)
end

local function rich(data, zones)
	data.coins = 1e12
	data.zones = zones or 12
	data.pve = data.pve or {}
end

H.case("partida vieja: gana brainbots y pve por defecto sin perder nada; números rotos se arreglan", function()
	local W = setup()
	local player, data = W.join({ userId = 9100 })
	data.coins = 1234
	data.brainbots = nil
	data.pve = { scrap = -5, cores = 0 / 0, kills = "basura" }
	W.PF.ensure(data)
	H.eq(data.coins, 1234, "monedas intactas")
	H.eq(data.brainbots.active, "", "sin Brainbot")
	H.eq(data.pve.scrap, 0, "chatarra negativa a 0")
	H.eq(data.pve.cores, 0, "NaN a 0")
	H.eq(type(data.pve.kills), "table", "kills rota -> tabla")
	H.eq(type(data.pve.trophies), "table", "trofeos")
	data.brainbots.owned = { Pumpum = { level = 99 }, NoExiste = { level = 1 } }
	data.brainbots.active = "NoExiste"
	W.PF.ensure(data)
	H.eq(data.brainbots.owned.Pumpum.level, W.Brainbots.MAX_LEVEL, "nivel recortado")
	H.eq(data.brainbots.owned.NoExiste, nil, "robot desconocido fuera")
	H.eq(data.brainbots.active, "", "activo inválido fuera")
	H.eq(#H.badNumbers(data), 0, "sin números rotos")
	W.leave(player)
end)

H.case("comprar: zona cerrada, sin monedas, precio exacto, doble compra y peticiones basura", function()
	local W = setup()
	local player, data = W.join({ userId = 9101 })
	local def = W.Brainbots.byId.Pumpum
	data.zones = 1
	data.coins = def.price
	local ok = bb(W, player, "buy", "Pumpum")
	H.eq(ok, false, "zona 1 no puede")
	H.eq(data.coins, def.price, "no cobra")
	data.zones = 2
	data.coins = def.price - 1
	H.eq((bb(W, player, "buy", "Pumpum")), false, "falta 1 moneda")
	data.coins = def.price
	H.eq((bb(W, player, "buy", "Pumpum")), true, "precio exacto")
	H.eq(data.coins, 0, "descuenta exacto")
	H.truthy(data.brainbots.owned.Pumpum, "es suyo")
	data.coins = 1e9
	H.eq((bb(W, player, "buy", "Pumpum")), false, "no se compra dos veces")
	H.eq(data.coins, 1e9, "ni cobra")
	for _, junk in { nil, 5, {}, "__index", "pumpum", string.rep("x", 5000) } do
		H.eq((bb(W, player, "buy", junk)), false, "basura: " .. tostring(junk))
	end
	H.eq((bb(W, player, "nada", "Pumpum")), false, "acción desconocida")
	H.eq(data.coins, 1e9, "la basura no cobra")
	W.leave(player)
end)

H.case("límite de peticiones: dos compras en el mismo instante solo hacen una", function()
	local W = setup()
	local player, data = W.join({ userId = 9102 })
	rich(data)
	local results = {}
	H.run(1)
	for i = 1, 2 do
		task.spawn(function()
			results[i] = W.BS.remote.fn.OnServerInvoke(player, "buy", i == 1 and "Pumpum" or "Cangrejillo")
		end)
	end
	H.run(0)
	H.eq(results[1], true, "primera")
	H.eq(results[2], false, "segunda en el mismo instante")
	W.leave(player)
end)

H.case("mejoras: monedas, chatarra y núcleo; costes de PveFormulas; tope en el nivel 5", function()
	local W = setup()
	local player, data = W.join({ userId = 9103 })
	rich(data)
	bb(W, player, "buy", "Pumpum")
	local def = W.Brainbots.byId.Pumpum
	data.pve.scrap = 0
	H.eq((bb(W, player, "upgrade", "Pumpum")), false, "sin chatarra no sube")
	H.eq(data.brainbots.owned.Pumpum.level, 0, "nivel 0")
	data.pve.scrap = 1000
	data.pve.cores = 0
	for n = 1, 4 do
		local cost = W.PF.upgradeCost(def, n)
		local coins, scrap = data.coins, data.pve.scrap
		H.eq((bb(W, player, "upgrade", "Pumpum")), true, "sube a " .. n)
		H.eq(coins - data.coins, cost.coins, "monedas del nivel " .. n)
		H.eq(scrap - data.pve.scrap, cost.scrap, "chatarra del nivel " .. n)
	end
	H.eq((bb(W, player, "upgrade", "Pumpum")), false, "el 5 pide núcleo")
	data.pve.cores = 1
	H.eq((bb(W, player, "upgrade", "Pumpum")), true, "con núcleo sube a 5")
	H.eq(data.pve.cores, 0, "gasta el núcleo")
	H.eq((bb(W, player, "upgrade", "Pumpum")), false, "no hay nivel 6")
	H.eq(data.brainbots.owned.Pumpum.level, 5, "nivel 5")
	H.eq((bb(W, player, "upgrade", "Capibarra")), false, "uno que no tienes")
	-- Los costes crecen y nunca superan el precio del robot.
	for _, d in W.Brainbots.List do
		local last = 0
		for n = 1, W.Brainbots.MAX_LEVEL do
			local c = W.PF.upgradeCost(d, n)
			H.truthy(c.coins > last and c.coins < d.price, d.id .. " mejora " .. n)
			last = c.coins
		end
	end
	W.leave(player)
end)

H.case("almacén maestro (doble): las mejoras piden minerales de su zona y no cobran si falla", function()
	local store = { count = 0, taken = 0, fail = false }
	local almacen = {
		countZone = function(_, _, zone)
			store.zone = zone
			return store.count
		end,
		takeZone = function(_, _, _, amount)
			if store.fail then
				return false
			end
			store.count -= amount
			store.taken += amount
			return true
		end,
	}
	local W = setup({ extraStubs = { ["server/Services/AlmacenService"] = almacen } })
	local player, data = W.join({ userId = 9104 })
	rich(data)
	data.pve.scrap = 1000
	bb(W, player, "buy", "Cangrejillo")
	local _, _, state = bb(W, player, "state")
	H.eq(state.almacen, true, "la tienda sabe que hay almacén")
	store.count = 10
	local coins = data.coins
	H.eq((bb(W, player, "upgrade", "Cangrejillo")), false, "10 de 15 minerales no llegan")
	H.eq(data.coins, coins, "no cobra")
	store.count = 15
	store.fail = true
	H.eq((bb(W, player, "upgrade", "Cangrejillo")), false, "el almacén falla al sacar")
	H.eq(data.coins, coins, "tampoco cobra")
	H.eq(data.brainbots.owned.Cangrejillo.level, 0, "no sube")
	store.fail = false
	H.eq((bb(W, player, "upgrade", "Cangrejillo")), true, "con 15 sube")
	H.eq(store.taken, 15, "saca 15")
	H.eq(store.zone, W.Brainbots.byId.Cangrejillo.zone, "de la zona del robot")
	W.leave(player)
end)

H.case("sin almacén: la mejora no pide minerales y la tienda lo dice", function()
	local W = setup()
	local player, data = W.join({ userId = 9105 })
	rich(data)
	data.pve.scrap = 100
	bb(W, player, "buy", "Pumpum")
	local _, _, state = bb(W, player, "state")
	H.eq(state.almacen, false, "sin almacén")
	H.eq(state.bots[1].nextCost.minerals, 0, "no enseña minerales")
	H.eq((bb(W, player, "upgrade", "Pumpum")), true, "sube igual")
	W.leave(player)
end)

H.case("pilotar: modelo soldado, avatar oculto, especial en R y potencia en el combate", function()
	local W = setup()
	local player, data = W.join({ userId = 9106, position = V.new(0, 5, 0) })
	rich(data)
	H.eq((bb(W, player, "pilot", "Pumpum")), false, "no es tuyo")
	bb(W, player, "buy", "Pumpum")
	local character = player.Character
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	humanoid.Health = 100
	humanoid.WalkSpeed = 28
	H.eq((bb(W, player, "pilot", "Pumpum")), true, "se sube")
	local model = character:FindFirstChild("Brainbot")
	H.truthy(model, "modelo en el personaje")
	H.truthy(model.PrimaryPart and model.PrimaryPart:FindFirstChild("BrainbotWeld"), "soldado con Weld")
	H.eq(character:GetAttribute("BrainbotAbility"), "BB_Redoble", "R lanza su especial")
	H.eq(player:GetAttribute("Brainbot"), "Pumpum", "atributo del jugador")
	H.eq(player:GetAttribute("BrainbotMode"), "Choque", "su modo estrella")
	local mods = W.combat.modifier(player, nil)
	H.near(mods.dealt, 1.0 * 1.25, 1e-9, "común nivel 0 en Choque")
	H.near(mods.taken, 1, 1e-9, "recibe normal")
	H.eq(humanoid.WalkSpeed, 28, "Choque anda igual")
	H.eq((bb(W, player, "mode", "Escudo")), true, "a Escudo")
	mods = W.combat.modifier(player, nil)
	H.near(mods.taken, 0.4, 1e-9, "Escudo recibe 40 %")
	H.near(humanoid.WalkSpeed, 28 * 0.6, 1e-6, "Escudo anda más despacio")
	H.eq((bb(W, player, "mode", "Lejos")), false, "cambio de modo demasiado seguido")
	H.run(1)
	H.eq((bb(W, player, "mode", "Lejos")), true, "Lejos tras la espera")
	H.eq(W.combat.modifier(player, nil).reach, 6, "Lejos alcanza más")
	H.eq((bb(W, player, "mode", "Volar")), false, "modo inventado")
	H.run(2)
	H.eq((bb(W, player, "pilot", "")), true, "se baja")
	H.eq(character:FindFirstChild("Brainbot"), nil, "sin modelo")
	H.eq(character:GetAttribute("BrainbotAbility"), nil, "R vuelve al taladro")
	H.eq(humanoid.WalkSpeed, 28, "velocidad de antes")
	H.near(W.combat.modifier(player, nil).dealt, 1, 1e-9, "sin Brainbot pega normal")
	W.leave(player)
end)

H.case("pilotar: no con mecha ni en vagoneta; al reaparecer se vuelve a subir", function()
	local W = setup()
	local player, data = W.join({ userId = 9107 })
	rich(data)
	bb(W, player, "buy", "Cangrejillo")
	player.Character:FindFirstChildOfClass("Humanoid").Health = 100
	player:SetAttribute("MechaSize", "S")
	H.eq((bb(W, player, "pilot", "Cangrejillo")), false, "con mecha no")
	player:SetAttribute("MechaSize", nil)
	player.Character:SetAttribute("OnRails", true)
	H.eq((bb(W, player, "pilot", "Cangrejillo")), false, "en la vagoneta no")
	player.Character:SetAttribute("OnRails", nil)
	H.eq((bb(W, player, "pilot", "Cangrejillo")), true, "ahora sí")
	-- Muere y reaparece: personaje nuevo, vuelve a montar solo.
	local fresh = W.giveCharacter(player, V.new(10, 5, 0))
	fresh:FindFirstChildOfClass("Humanoid").Health = 100
	H.run(1.5)
	H.truthy(fresh:FindFirstChild("Brainbot"), "vuelve a subirse")
	H.eq(fresh:GetAttribute("BrainbotAbility"), "BB_Tenaza", "con su especial")
	W.leave(player)
end)

H.case("trofeos: +2 % contra esa especie (x2 si es brillante), con o sin Brainbot", function()
	local W = setup()
	local player, data = W.join({ userId = 9108 })
	W.PF.ensure(data)
	data.pve.trophies.Jabali = true
	local model = H.Instance.new("Model")
	model:SetAttribute("PveSpecies", "Jabali")
	H.near(W.combat.modifier(player, model).dealt, 1.02, 1e-9, "trofeo normal")
	data.pve.shiny.Jabali = true
	H.near(W.combat.modifier(player, model).dealt, 1.04, 1e-9, "trofeo brillante")
	model:SetAttribute("PveSpecies", "Seta")
	H.near(W.combat.modifier(player, model).dealt, 1, 1e-9, "otra especie")
	W.leave(player)
end)

H.case("guardado: comprar, mejorar, pilotar, salir y volver en otro servidor", function()
	local backend = H.newBackend()
	local W = setup({ backend = backend })
	local player, data = W.join({ userId = 9109 })
	rich(data)
	data.pve.scrap = 50
	bb(W, player, "buy", "Tostavuela")
	bb(W, player, "upgrade", "Tostavuela")
	player.Character:FindFirstChildOfClass("Humanoid").Health = 100
	bb(W, player, "pilot", "Tostavuela")
	local coins = data.coins
	W.leave(player)
	H.run(5)
	local W2 = setup({ backend = backend })
	local _, data2 = W2.join({ userId = 9109 })
	H.run(1)
	H.truthy(data2, "carga")
	H.eq(data2.brainbots.owned.Tostavuela.level, 1, "conserva el nivel")
	H.eq(data2.brainbots.active, "Tostavuela", "sigue pilotando")
	H.eq(data2.pve.scrap, 50 - W2.PF.upgradeCost(W2.Brainbots.byId.Tostavuela, 1).scrap, "chatarra")
	H.eq(data2.coins, coins, "monedas")
end)

H.case("paseo aleatorio de 1.500 peticiones: saldo y contadores nunca negativos ni rotos", function()
	local W = setup()
	local player, data = W.join({ userId = 9110 })
	data.coins = 5e6
	data.zones = 8
	W.PF.ensure(data)
	data.pve.scrap = 200
	data.pve.cores = 2
	player.Character:FindFirstChildOfClass("Humanoid").Health = 100
	local rng = Random.new(7)
	local ids = { "Pumpum", "Cangrejillo", "Tostavuela", "Capibarra", "Brocodrilo", "Saxofante", "Pinguidrino", "Bobinon", "Pizzapulpo", "x", "" }
	local actions = { "buy", "upgrade", "pilot", "mode", "state", "buy", "upgrade" }
	local modes = { "Choque", "Lejos", "Escudo", "nada" }
	local lastCoins = data.coins
	for _ = 1, 1500 do
		local action = actions[rng:NextInteger(1, #actions)]
		local arg = action == "mode" and modes[rng:NextInteger(1, #modes)] or ids[rng:NextInteger(1, #ids)]
		bb(W, player, action, arg)
		H.truthy(data.coins >= 0 and data.coins <= lastCoins, "las monedas solo bajan y nunca de 0")
		lastCoins = data.coins
		H.truthy(data.pve.scrap >= 0 and data.pve.cores >= 0, "chatarra y núcleos")
	end
	H.eq(#H.badNumbers(data), 0, "sin números rotos")
	for id in data.brainbots.owned do
		H.truthy((data.zones or 1) >= W.Brainbots.byId[id].zone, "solo de zonas abiertas: " .. id)
	end
	W.leave(player)
end)

H.case("modelos: los 9 se construyen, Core es la principal y nada choca ni pesa", function()
	local W = setup()
	local Models = W.require("shared/BrainbotModels")
	for _, def in W.Brainbots.List do
		local model = Models.build(def)
		H.eq(model.PrimaryPart and model.PrimaryPart.Name, "Core", def.id .. " Core")
		local parts = model:GetAttribute("Parts")
		H.truthy(parts >= 10 and parts <= Models.MAX_PARTS, def.id .. " piezas: " .. tostring(parts))
		for _, part in model:GetChildren() do
			if part:IsA("BasePart") then
				H.eq(part.CanCollide, false, def.id .. " sin colisión")
				H.eq(part.Massless, true, def.id .. " sin masa")
			end
		end
		H.truthy(model:GetAttribute("Height") > 3.5 and model:GetAttribute("Height") < 8, def.id .. " altura")
	end
end)

H.case("precios: cada Brainbot cuesta menos que el taladro que se compra en su zona y la escalera sube", function()
	local W = setup()
	local Drills = W.require("shared/Config/Drills")
	local last = 0
	for _, def in W.Brainbots.List do
		H.truthy(def.price > last, def.id .. " más caro que el anterior")
		last = def.price
		-- En la zona z se compra el taladro z + 1 (Config/Drills). En modo parcelas la parcela z la
		-- abre el taladro z + 1, así que allí se ahorra para el z + 2 (BALANCE.md del hilo de balance).
		local step = if W.require("shared/Config/Parcelas").ON then 2 else 1
		local drill = Drills[def.zone + step]
		H.truthy(drill and def.price < drill.price, string.format("%s (%d) < taladro %d (%s)", def.id, def.price, def.zone + step, tostring(drill and drill.price)))
		H.truthy(W.require("shared/Config/Combat").Abilities[def.ability], def.id .. " con especial")
	end
end)

H.case("taller: la pieza con etiqueta BrainbotTaller abre la tienda con su estado (y crea el aviso si falta)", function()
	local W = H.server({})
	local part = H.Instance.new("Part", W.G.workspace)
	part:AddTag("BrainbotTaller")
	local BS = W.require("server/Services/BrainbotService")
	BS.start(W.GS, combatStub(), W.DS)
	H.run(0)
	local prompt = part:FindFirstChildOfClass("ProximityPrompt")
	H.truthy(prompt, "crea el ProximityPrompt")
	local player = W.join({ userId = 9410 })
	local mark = H.mark()
	prompt.Triggered:Fire(player)
	local sent = H.sent("BrainbotFx", player, mark)
	H.eq(#sent, 1, "un aviso al cliente")
	H.eq(sent[1][1], "open", "abre el taller")
	H.eq(#sent[1][2].bots, #W.require("shared/Config/Brainbots").List, "con la lista entera")
	W.leave(player)
end)

H.finish("Brainbots")
