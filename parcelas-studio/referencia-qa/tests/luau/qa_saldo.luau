-- Saldo con el GameService real: compras que no alcanzan, precio exacto, cobros que cuadran,
-- leaderstats y State iguales a la partida, y un paseo aleatorio de 3.000 acciones en el que
-- cada cambio de monedas tiene que salir de una venta o de un precio conocido.
-- Ejecutar: py tests/luau/qa_correr.py saldo
local V = H.Vector3
local NEAR = V.new(78, 5, 8)

local function setup()
	local W = H.server()
	local player, data = W.join({ position = NEAR })
	return W, player, data
end

H.case("taladro sin monedas suficientes: falla, avisa y no toca el saldo", function()
	local W, player, data = setup()
	data.coins = 59
	local mark = H.mark()
	H.eq(W.request(player, "Drill"), false, "compra")
	H.eq(data.coins, 59, "monedas")
	H.eq(data.drill, 1, "taladro")
	local said = H.sent("Notify", player, mark)
	H.truthy(#said == 1 and said[1][1]:find("monedas"), "aviso de que faltan monedas")
end)

H.case("taladro con el precio exacto: queda a 0, sube de taladro y lo equipa", function()
	local W, player, data = setup()
	data.coins = 60
	H.eq(W.request(player, "Drill"), true, "compra")
	H.eq(data.coins, 0, "monedas")
	H.eq(data.drill, 2, "taladro")
	H.truthy(player.Character:FindFirstChildOfClass("Tool"), "taladro equipado")
end)

H.case("mejora: cobra exactamente Formulas.upgradeCost y sube un nivel", function()
	local W, player, data = setup()
	for _, kind in { "Power", "Speed", "Backpack", "Luck" } do
		data.coins = 10000
		local cost = W.Formulas.upgradeCost(data, kind)
		H.truthy(cost and cost > 0, "coste de " .. kind)
		local level = data.upgrades[kind]
		H.eq(W.request(player, "Upgrade", kind), true, "mejora " .. kind)
		H.eq(data.coins, 10000 - cost, "monedas tras " .. kind)
		H.eq(data.upgrades[kind], level + 1, "nivel de " .. kind)
		H.run(0.3)
	end
end)

H.case("mejora sin dinero o de tipo inventado: no cobra", function()
	local W, player, data = setup()
	data.coins = 1
	H.eq(W.request(player, "Upgrade", "Power"), false, "sin dinero")
	H.eq(W.request(player, "Upgrade", "Infinito"), false, "tipo inventado")
	H.eq(data.coins, 1, "monedas")
	H.eq(data.upgrades.Power, 0, "nivel")
end)

H.case("robot de la tienda: cobra minerPrice y lo pone en la mina", function()
	local W, player, data = setup()
	local def = W.Formulas.minerDef("Minibot")
	local price = W.Formulas.minerPrice(def)
	data.coins = price
	H.eq(W.request(player, "BuyMiner", "Minibot"), true, "compra")
	H.eq(data.coins, 0, "monedas")
	H.eq(data.miners.Minibot, 1, "robots")
	H.eq(W.request(player, "BuyMiner", "Topo"), false, "robot de misión no se vende por monedas")
	H.eq(W.request(player, "BuyMiner", "Champibot"), false, "robot de zona cerrada")
end)

H.case("leaderstats y State enseñan el saldo de la partida tras cada compra", function()
	local W, player, data = setup()
	data.coins = 5000
	local mark = H.mark()
	W.request(player, "Drill")
	local states = H.sent("State", player, mark)
	H.truthy(#states >= 1, "llega State")
	H.eq(states[#states][1].coins, data.coins, "State.coins")
	H.eq(player.leaderstats.Monedas.Value, data.coins, "leaderstats")
end)

H.case("paseo aleatorio de 3.000 acciones: el saldo nunca es negativo ni NaN y cada cambio cuadra", function()
	local W, player, data = setup()
	local rng = Random.new(42)
	local actions = { "sell", "fill", "Drill", "Upgrade", "BuyMiner", "UpgradeMine", "rock" }
	local kinds = { "Power", "Speed", "Backpack", "Luck" }
	local earnedBefore = data.lifetimeEarned
	for step = 1, 3000 do
		local action = actions[rng:NextInteger(1, #actions)]
		local before, lifetime = data.coins, data.lifetimeEarned
		local mark = H.mark()
		if action == "fill" then
			W.fill(data, rng:NextInteger(1, 5), rng:NextInteger(1, 400))
		elseif action == "rock" then
			local rock = W.rock(player)
			W.remotes.Drill.OnServerEvent:Fire(player, rock, false)
		elseif action == "sell" then
			W.sellPoint:FindFirstChildOfClass("ProximityPrompt").Triggered:Fire(player)
		elseif action == "Upgrade" then
			W.request(player, "Upgrade", kinds[rng:NextInteger(1, 4)])
		elseif action == "BuyMiner" then
			W.request(player, "BuyMiner", "Minibot")
		elseif action == "UpgradeMine" then
			W.request(player, "UpgradeMine", "Slots")
		else
			W.request(player, action)
		end
		H.run(0.3)
		local delta = data.coins - before
		local bad = H.badNumbers(data)
		if #bad > 0 then
			error("paso " .. step .. " (" .. action .. "): " .. table.concat(bad, ", "))
		end
		H.truthy(data.lifetimeEarned >= lifetime, "paso " .. step .. ": lo ganado en total ha bajado")
		if delta > 0 then
			local paid = 0
			for _, args in H.sent("Sold", player, mark) do
				paid += args[1]
			end
			-- Lo único que da monedas en este paseo es vender (los dobles no dan premios).
			H.eq(delta, paid, "paso " .. step .. " (" .. action .. "): monedas sin venta que las explique")
			H.eq(data.lifetimeEarned - lifetime, paid, "paso " .. step .. ": ganado en total")
		end
	end
	H.truthy(data.lifetimeEarned > earnedBefore, "en el paseo se ha vendido algo")
	print(string.format("        paseo: %d monedas, taladro %d, %d ganadas en total", data.coins, data.drill, data.lifetimeEarned))
end)

H.finish("Saldo")
