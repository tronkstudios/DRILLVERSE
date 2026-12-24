-- Ventas con el GameService real (no una copia): las tres vías (prompt del mostrador,
-- alfombra y botón Request "Sell"), doble pulsación, fallos a mitad y remotos con basura.
-- Ejecutar: py tests/luau/qa_correr.py ventas
-- SellLogic suelto ya lo prueba tests/luau/test_sell_logic.luau; aquí se mira la integración.
local V = H.Vector3
local NEAR = V.new(78, 5, 8) -- junto al puesto de VENDER del doble de mapa
local FAR = V.new(0, 5, 300)

local function setup(o)
	local W = H.server(o)
	local player, data = W.join({ position = NEAR })
	return W, player, data
end

local function sold(W, player, from)
	local list = {}
	for _, args in H.sent("Sold", player, from) do
		table.insert(list, args[1])
	end
	return list
end

local function notices(W, player, from)
	local list = {}
	for _, args in H.sent("Notify", player, from) do
		table.insert(list, args[1])
	end
	return list
end

local function triggerPrompt(W, player)
	W.sellPoint:FindFirstChildOfClass("ProximityPrompt").Triggered:Fire(player)
	H.run(0)
end

local function touchPad(W, player)
	W.sellPad.Touched:Fire(player.Character.HumanoidRootPart)
	H.run(0)
end

H.case("prompt del mostrador: cobra valor × (normales + brillantes × 5) y vacía", function()
	local W, player, data = setup()
	W.fill(data, 10, 3)
	W.fill(data, 2, 3, true)
	local mark = H.mark()
	triggerPrompt(W, player)
	H.eq(data.coins, 3 * (10 + 2 * 5), "monedas")
	H.eq(data.lifetimeEarned, 60, "ganado en total")
	H.eq(data.backpackCount, 0, "contador de mochila")
	H.eq(next(data.backpack), nil, "mochila vacía")
	local got = sold(W, player, mark)
	H.eq(#got, 1, "avisos Sold")
	H.eq(got[1], 60, "importe del aviso Sold")
	H.run(0.3) -- la foto de estado sale en el siguiente envío agrupado
	local states = H.sent("State", player, mark)
	H.truthy(#states >= 1, "llega un State tras vender")
	H.eq(states[#states][1].coins, 60, "monedas en el último State")
	H.eq(states[#states][1].backpackCount, 0, "mochila en el último State")
	H.eq(player.leaderstats.Monedas.Value, 60, "leaderstats")
end)

H.case("alfombra de VENDER: vende al pisarla", function()
	local W, player, data = setup({})
	W.moveTo(player, V.new(60, 4, 8))
	W.fill(data, 5, 2)
	touchPad(W, player)
	H.eq(data.coins, 10, "monedas")
	H.eq(data.backpackCount, 0, "mochila")
end)

H.case("botón Request Sell: cerca vende, lejos no toca la mochila y avisa", function()
	local W, player, data = setup()
	W.fill(data, 4, 5)
	W.moveTo(player, FAR)
	local mark = H.mark()
	local ok = W.request(player, "Sell")
	H.eq(ok, false, "Request lejos")
	H.eq(data.backpackCount, 4, "mochila intacta lejos")
	H.eq(data.coins, 0, "sin cobro lejos")
	local said = notices(W, player, mark)
	H.truthy(#said >= 1 and said[#said]:find("VENDER"), "aviso de ir a VENDER (hay: " .. tostring(said[#said]) .. ")")
	W.moveTo(player, NEAR)
	H.run(1)
	H.eq(W.request(player, "Sell"), true, "Request cerca")
	H.eq(data.coins, 20, "monedas")
	H.eq(data.backpackCount, 0, "mochila")
end)

H.case("tras la venta, pisar de nuevo no confunde al jugador con un aviso de mochila vacía", function()
	local W, player, data = setup()
	W.moveTo(player, V.new(70, 4, 8))
	W.fill(data, 3, 5)
	touchPad(W, player)
	H.eq(data.coins, 15, "saldo tras la alfombra")
	local mark = H.mark()
	H.run(1)
	touchPad(W, player)
	H.eq(#notices(W, player, mark), 0, "sin aviso tras cobrar")
	H.run(4)
	triggerPrompt(W, player)
	local messages = notices(W, player, mark)
	H.truthy(#messages == 1 and messages[1]:find("vacía"), "aviso disponible al volver")
end)

H.case("doble pulsación: prompt ×2 + alfombra + Request en el mismo instante cobran una vez", function()
	local W, player, data = setup()
	W.moveTo(player, V.new(70, 4, 8)) -- a alcance del mostrador y de la alfombra
	W.fill(data, 25, 4)
	local mark = H.mark()
	local prompt = W.sellPoint:FindFirstChildOfClass("ProximityPrompt")
	prompt.Triggered:Fire(player)
	prompt.Triggered:Fire(player)
	W.sellPad.Touched:Fire(player.Character.HumanoidRootPart)
	task.spawn(W.remotes.Request.OnServerInvoke, player, "Sell")
	H.run(0)
	H.eq(data.coins, 100, "cobro único")
	H.eq(#sold(W, player, mark), 1, "un solo aviso Sold")
end)

H.case("pulsar otra vez a los 0,1 s con mineral nuevo: no se pierde y se vende después", function()
	local W, player, data = setup()
	W.fill(data, 3, 10)
	triggerPrompt(W, player)
	H.eq(data.coins, 30, "primera venta")
	W.fill(data, 2, 10)
	H.run(0.1)
	triggerPrompt(W, player)
	H.eq(data.backpackCount, 2, "el mineral nuevo sigue en la mochila si se rechaza por rapidez")
	H.eq(data.coins + data.backpackCount * 10, 50, "nada se pierde")
	H.run(0.5)
	triggerPrompt(W, player)
	H.eq(data.coins, 50, "segunda venta")
	H.eq(data.backpackCount, 0, "mochila")
end)

H.case("multiplicadores: monedas dobles y álbum se aplican y se redondea hacia abajo", function()
	local W, player, data = setup()
	data.doubleCoins = true
	data.album = { a = true, b = true } -- +10 %
	W.fill(data, 3, 1.37)
	local expected = math.max(math.floor(1.37 * 3 * W.Formulas.coinMultiplier(data)), 1)
	triggerPrompt(W, player)
	H.eq(data.coins, expected, "monedas con multiplicador")
	H.near(W.Formulas.coinMultiplier(data), 2.2, 1e-9, "multiplicador")
end)

H.case("falla la misión de venta: se cobra una vez, la mochila queda vacía y no hay doble cobro", function()
	local mission = {
		start = function() end, progress = function() end, sync = function() end, syncNow = function() end,
		tryUnlock = function() end, playerLoaded = function() end,
		event = function(_, _, kind)
			if kind == "sell" then
				error("misión rota")
			end
		end,
	}
	local W, player, data = setup({ mission = mission })
	W.fill(data, 10, 2)
	triggerPrompt(W, player)
	H.eq(data.coins, 20, "cobro")
	H.eq(data.backpackCount, 0, "mochila vacía")
	H.run(1)
	triggerPrompt(W, player)
	H.eq(data.coins, 20, "sin segundo cobro")
end)

H.case("historial dañado: no se acredita dinero si falla la segunda suma", function()
	local W, player, data = setup()
	W.fill(data, 6, 3)
	data.lifetimeEarned = {}
	local mark = H.mark()
	triggerPrompt(W, player)
	H.eq(data.coins, 0, "saldo intacto")
	H.eq(data.backpackCount, 6, "contador devuelto")
	H.eq(#sold(W, player, mark), 0, "sin aviso Sold")
end)

H.case("falla el pago (multiplicador roto): la mochila vuelve entera y no se cobra", function()
	local W, player, data = setup()
	W.fill(data, 6, 3)
	data.album = 5 -- coinMultiplier recorre el álbum: aquí revienta a mitad del pago
	local mark = H.mark()
	triggerPrompt(W, player)
	H.eq(data.coins, 0, "sin cobro")
	H.eq(data.backpackCount, 6, "contador devuelto")
	local total = 0
	for _, bag in data.backpack do
		total += bag.normal
	end
	H.eq(total, 6, "minerales devueltos")
	H.eq(#sold(W, player, mark), 0, "sin aviso Sold")
	data.album = {}
end)

H.case("mochila con valores dañados (NaN, infinito, negativo): no entran en el saldo", function()
	local W, player, data = setup()
	data.backpack.malo1 = { normal = 2, shiny = 0, value = 0 / 0 }
	data.backpack.malo2 = { normal = 1, shiny = 0, value = math.huge }
	data.backpack.malo3 = { normal = -4, shiny = 0, value = 3 }
	W.fill(data, 5, 2)
	data.backpackCount += 3
	triggerPrompt(W, player)
	local bad = H.badNumbers(data)
	H.eq(#bad, 0, "números dañados en la partida: " .. table.concat(bad, ", "))
	H.truthy(data.coins <= 10, "no paga lo dañado (monedas = " .. tostring(data.coins) .. ")")
end)

H.case("sin personaje o muerto: no vende y no pierde nada", function()
	local W, player, data = setup()
	W.fill(data, 3, 3)
	player.Character.Humanoid.Health = 0
	triggerPrompt(W, player)
	H.eq(data.backpackCount, 3, "muerto: mochila")
	H.eq(data.coins, 0, "muerto: monedas")
	rawset(player, "Character", nil)
	H.eq(W.request(player, "Sell"), false, "sin personaje")
	H.eq(data.backpackCount, 3, "sin personaje: mochila")
end)

H.case("jugador cuyos datos aún no han cargado: no hay error ni venta", function()
	local W = H.server()
	local player = H.Instance.new("Player")
	rawset(player, "UserId", 777)
	rawset(player, "Name", "SinCargar")
	player.Parent = W.Players -- sin PlayerAdded: DataService.get devuelve nil
	W.giveCharacter(player, NEAR)
	local ok = W.GS.sell(player)
	H.eq(ok, false, "venta sin datos")
	H.eq(W.request(player, "Sell"), false, "Request sin datos")
end)

H.case("GameService.sell con argumentos que no son jugadores no rompe", function()
	local W = H.server()
	for _, value in { nil, 1, "Jugador", {}, W.sellPoint, 0 / 0 } do
		local ok = pcall(W.GS.sell, value)
		H.truthy(ok, "sell(" .. tostring(value) .. ") lanza error")
	end
end)

H.case("Request con basura (tipos raros, NaN, infinito, tablas profundas): sin errores ni saldos rotos", function()
	local W, player, data = setup()
	W.fill(data, 5, 2)
	data.coins = 500
	local deep = {}
	local node = deep
	for _ = 1, 50 do
		node.x = {}
		node = node.x
	end
	local actions = { nil, 1, true, {}, "", "Sell", "sell", "Drill", "Upgrade", "BuyMiner", "SetFollower", "SetSkin", "UpgradeMine", "LeaveCart", "Noop", "__index", string.rep("A", 5000) }
	local args = { nil, 0 / 0, math.huge, -math.huge, -1, 1e308, 2 ^ 53, "", "Power", "Backpack", "Luck", "Speed", "Level", "Minibot", {}, { id = "Minibot", follow = true }, { id = 0 / 0 }, deep, V.new(1, 2, 3), player, string.rep("z", 10000) }
	local errors = 0
	for _, action in actions do
		for _, arg in args do
			local ok = pcall(W.request, player, action, arg)
			if not ok then
				errors += 1
			end
			H.run(0.3)
		end
	end
	H.eq(errors, 0, "peticiones que lanzan error")
	local bad = H.badNumbers(data)
	H.eq(#bad, 0, "números dañados: " .. table.concat(bad, ", "))
end)

H.case("remoto Drill con basura: sin errores ni cambios", function()
	local W, player, data = setup()
	local before = data.rocksBroken
	for _, arg in { nil, 1, "Rock", {}, W.sellPoint, player, V.new(0, 0, 0), 0 / 0 } do
		W.remotes.Drill.OnServerEvent:Fire(player, arg, arg)
		H.run(0.5)
	end
	H.eq(data.rocksBroken, before, "rocas rotas")
	H.eq(#H.badNumbers(data), 0, "números dañados")
end)

H.finish("Ventas")
