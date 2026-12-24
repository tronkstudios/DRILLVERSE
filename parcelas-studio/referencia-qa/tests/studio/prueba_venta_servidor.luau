-- Venta en servidor, en Play de Studio (contexto de servidor, con un jugador dentro).
-- La ejecuta el hilo del mapa, que es quien usa Studio. Deja la partida como estaba.
-- Cubre: venta junto a un puesto, sin doble cobro, mochila vacía, lejos del puesto, personaje
-- muerto, pago que falla (mochila intacta), entradas dañadas, bindSellPoint sin duplicar.
-- Lo que no cubre (hace falta el cliente): pulsar el prompt de verdad, pisar la alfombra y el
-- botón Request "Sell". Ver la lista al final.
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local SSS = game:GetService("ServerScriptService")
local Services = SSS.Server.Services
local GameService = require(Services.GameService)
local DataService = require(Services.DataService)
local MapService = require(Services.MapService)
local Formulas = require(game.ReplicatedStorage.Shared.Formulas)

local out = {}
local function check(name, cond, extra)
	table.insert(out, (if cond then "OK    " else "FALLA ") .. name .. (if extra then "  [" .. tostring(extra) .. "]" else ""))
end

local player = Players:GetPlayers()[1]
assert(player, "hace falta un jugador en Play")
if not GameService.remotes then
	return "Este contexto tiene otra copia de GameService (sin start). Ejecútalo en el servidor del Play, donde corre el juego."
end
local data = DataService.get(player)
assert(data, "sin datos del jugador")
local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
assert(root, "sin personaje")

local saved = HttpService:JSONDecode(HttpService:JSONEncode(data))
local savedCFrame = root.CFrame
local realAddCoins = GameService.addCoins
local counter = MapService.sellPoints[1]
assert(counter, "no hay puestos de venta")

local function fill(normal, shiny, value)
	data.backpack = { ["prueba:venta"] = { normal = normal, shiny = shiny, value = value } }
	data.backpackCount = normal + shiny
end
local function expected(normal, shiny, value)
	return math.max(math.floor(value * (normal + shiny * Formulas.SHINY_MULTIPLIER) * Formulas.coinMultiplier(data)), 1)
end
local function goTo(cf)
	root.CFrame = cf
	task.wait(0.3) -- deja pasar el límite de 0,25 s entre ventas
end

local ok, err = pcall(function()
	-- 1. Junto a un puesto: cobra lo esperado y vacía.
	goTo(counter.CFrame + Vector3.new(0, 4, 4))
	fill(10, 2, 3)
	local want = expected(10, 2, 3)
	local before = data.coins
	local sold, paid = GameService.sell(player)
	check("1 vende junto al puesto", sold and paid == want, paid)
	check("1 saldo sube lo cobrado", data.coins - before == want, data.coins - before)
	check("1 mochila vacía", data.backpackCount == 0 and next(data.backpack) == nil)

	-- 2. Dos ventas en el mismo instante: solo cobra una.
	task.wait(0.3)
	fill(5, 0, 2)
	before = data.coins
	local a = GameService.sell(player)
	local b, why = GameService.sell(player)
	check("2 la primera cobra", a == true)
	check("2 la segunda no cobra", b == false, why)
	check("2 un solo abono", data.coins - before == expected(5, 0, 2), data.coins - before)

	-- 3. Mochila vacía: no cobra y responde «empty».
	task.wait(0.3)
	before = data.coins
	local c, why3 = GameService.sell(player)
	check("3 mochila vacía no cobra", c == false and why3 == "empty" and data.coins == before, why3)

	-- 4. Lejos de todo puesto: no vende y conserva la mochila.
	goTo(CFrame.new(0, 5000, 0))
	fill(4, 0, 1)
	local d, why4 = GameService.sell(player)
	check("4 lejos no vende", d == false and why4 == "far", why4)
	check("4 lejos conserva la mochila", data.backpackCount == 4)

	-- 5. Pago que falla: mochila intacta y sin monedas.
	goTo(counter.CFrame + Vector3.new(0, 4, 4))
	before = data.coins
	GameService.addCoins = function()
		error("fallo simulado")
	end
	local e, why5 = GameService.sell(player)
	GameService.addCoins = realAddCoins
	check("5 pago fallido no vende", e == false and why5 == "error", why5)
	check("5 mochila intacta", data.backpackCount == 4 and data.backpack["prueba:venta"].normal == 4)
	check("5 saldo intacto", data.coins == before)

	-- 6. Entradas dañadas: se paga solo la sana.
	task.wait(0.3)
	data.backpack = {
		["prueba:sana"] = { normal = 2, shiny = 0, value = 5 },
		["prueba:nan"] = { normal = 1, shiny = 0, value = 0 / 0 },
	}
	data.backpackCount = 3
	before = data.coins
	local f, paid6 = GameService.sell(player)
	check("6 paga la entrada sana", f and paid6 == expected(2, 0, 5), paid6)
	check("6 saldo finito", data.coins == data.coins and data.coins - before == paid6)

	-- 7. Personaje muerto junto al puesto: no vende.
	task.wait(0.3)
	fill(3, 0, 1)
	local humanoid = player.Character:FindFirstChildOfClass("Humanoid")
	local health = humanoid.Health
	humanoid.Health = 0
	local g, why7 = GameService.sell(player)
	check("7 muerto no vende", g == false and why7 == "far", why7)
	if humanoid.Parent then
		humanoid.Health = health
	end

	-- 8. bindSellPoint no duplica el mismo puesto.
	check("8 puesto ya enlazado", GameService.bindSellPoint(counter) == false)
	check("8 rechaza lo que no es pieza", GameService.bindSellPoint(Instance.new("Folder")) == false)
end)
GameService.addCoins = realAddCoins
check("sin errores en la prueba", ok, err)

-- Deja la partida como estaba.
for key in data do
	if saved[key] == nil then
		data[key] = nil
	end
end
for key, value in saved do
	data[key] = value
end
if root.Parent then
	root.CFrame = savedCFrame
end
GameService.syncNow(player)

table.insert(out, "")
table.insert(out, "A mano, en el cliente (no se puede lanzar desde el servidor):")
table.insert(out, "- Pulsar E en un mostrador VENDER con mochila llena: +N junto a las monedas, una vez.")
table.insert(out, "- Pulsar E con mochila vacía varias veces: «Tu mochila está vacía: ¡pica rocas!» como mucho cada 2 s.")
table.insert(out, "- Pisar la alfombra SellPad con mochila llena: vende una vez; quedarse encima no repite avisos.")
table.insert(out, "- Request:InvokeServer(\"Sell\") lejos de un puesto: false y «Ve a un puesto de VENDER».")
table.insert(out, "- Dos jugadores vendiendo a la vez en el mismo puesto: cada uno cobra lo suyo.")
return table.concat(out, "\n")
