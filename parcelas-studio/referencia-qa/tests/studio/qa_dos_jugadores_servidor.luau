-- QA · Dos jugadores en Studio (servidor). Lo ejecuta el hilo del mapa, que es quien usa Studio.
-- Cómo: Prueba > Clientes y servidores > 2 jugadores > Iniciar. En la ventana del SERVIDOR,
-- pega este archivo en la barra de comandos. Devuelve un informe; deja monedas, mochila y
-- posiciones como estaban.
-- Cubre lo que el doble de tests/luau no puede: el motor real, dos Player de verdad, réplica de
-- leaderstats, parcelas asignadas y ventas a la vez con el planificador real.
-- No cubre: lo que ve cada cliente (pantalla). Para eso, mirar las dos ventanas de cliente.
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
assert(RunService:IsStudio() and RunService:IsServer(), "Solo en el servidor de una prueba de Studio")
local Services = game:GetService("ServerScriptService").Server.Services
local GameService = require(Services.GameService)
local DataService = require(Services.DataService)
local MapService = require(Services.MapService)
local PlotService = require(Services.PlotService)

local out = {}
local function check(name, cond, extra)
	table.insert(out, (if cond then "OK    " else "FALLA ") .. name .. (if extra ~= nil then "  [" .. tostring(extra) .. "]" else ""))
end

if not GameService.remotes then
	return "Este contexto tiene otra copia de GameService. Ejecútalo en el servidor del Play."
end
local list = Players:GetPlayers()
if #list < 2 then
	return "Hacen falta 2 jugadores: Prueba > Clientes y servidores > 2 jugadores."
end
local A, B = list[1], list[2]
local dA, dB = DataService.get(A), DataService.get(B)
assert(dA and dB, "faltan datos de algún jugador")
local rootA = A.Character and A.Character:FindFirstChild("HumanoidRootPart")
local rootB = B.Character and B.Character:FindFirstChild("HumanoidRootPart")
assert(rootA and rootB, "faltan personajes")

local function copy(t)
	return HttpService:JSONDecode(HttpService:JSONEncode(t))
end
local keep = {
	[A] = { data = dA, coins = dA.coins, life = dA.lifetimeEarned, bag = copy(dA.backpack), count = dA.backpackCount, cf = rootA.CFrame },
	[B] = { data = dB, coins = dB.coins, life = dB.lifetimeEarned, bag = copy(dB.backpack), count = dB.backpackCount, cf = rootB.CFrame },
}
local remotes = GameService.remotes
local realSold = remotes.Sold
local sold = { [A] = {}, [B] = {} }
remotes.Sold = {
	FireClient = function(_, player, amount)
		if sold[player] then
			table.insert(sold[player], amount)
		end
		realSold:FireClient(player, amount)
	end,
}

local ok, err = pcall(function()
	local counter = MapService.sellPoints[1]
	assert(counter, "no hay puestos de venta")
	local function nearCounter(root, dx)
		root.CFrame = CFrame.new(counter.Position + Vector3.new(dx, 3, 6))
	end
	local function fill(data, n, value)
		data.backpack = { ["qa:dos"] = { normal = n, shiny = 0, value = value } }
		data.backpackCount = n
	end
	local function reset(player)
		local k = keep[player]
		k.data.coins, k.data.lifetimeEarned = k.coins, k.life
		sold[player] = {}
	end

	-- 1. Partidas separadas
	check("tablas de datos distintas", dA ~= dB and dA.backpack ~= dB.backpack)
	check("UserId distintos", A.UserId ~= B.UserId, A.UserId .. " / " .. B.UserId)
	local pa, pb = PlotService.get(A), PlotService.get(B)
	check("cada uno tiene su parcela de mina", pa ~= nil and pb ~= nil and pa ~= pb)

	-- 2. Vende A; B no cambia
	nearCounter(rootA, 0)
	rootB.CFrame = CFrame.new(counter.Position + Vector3.new(0, 3, 200))
	fill(dA, 10, 5)
	fill(dB, 4, 7)
	task.wait(0.5)
	local bBefore = dB.coins
	local okA = GameService.sell(A)
	task.wait(0.5)
	check("A vende junto al puesto", okA == true and dA.backpackCount == 0, dA.coins - keep[A].coins)
	check("B no cobra", dB.coins == bBefore, dB.coins - bBefore)
	check("B conserva su mochila", dB.backpackCount == 4)
	check("Sold solo a A", #sold[A] == 1 and #sold[B] == 0, #sold[A] .. "/" .. #sold[B])
	check("leaderstats de B sin cambios", B.leaderstats.Monedas.Value == dB.coins)
	reset(A)
	reset(B)

	-- 3. Los dos a la vez, dos veces cada uno
	nearCounter(rootA, -3)
	nearCounter(rootB, 3)
	fill(dA, 10, 5)
	fill(dB, 4, 7)
	task.wait(0.5)
	local a0, b0 = dA.coins, dB.coins
	for _ = 1, 2 do
		task.spawn(GameService.sell, A)
		task.spawn(GameService.sell, B)
	end
	task.wait(1)
	check("A cobra una vez lo suyo", dA.coins - a0 == math.floor(50 * require(game.ReplicatedStorage.Shared.Formulas).coinMultiplier(dA)) and #sold[A] == 1, dA.coins - a0)
	check("B cobra una vez lo suyo", #sold[B] == 1 and dB.backpackCount == 0, dB.coins - b0)
	check("leaderstats iguales a la partida", A.leaderstats.Monedas.Value == dA.coins and B.leaderstats.Monedas.Value == dB.coins)
end)

-- Dejarlo todo como estaba
remotes.Sold = realSold
for player, k in keep do
	k.data.coins, k.data.lifetimeEarned = k.coins, k.life
	k.data.backpack, k.data.backpackCount = k.bag, k.count
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if root then
		root.CFrame = k.cf
	end
	GameService.syncNow(player)
end
if not ok then
	table.insert(out, "ERROR " .. tostring(err))
end
table.insert(out, "Restaurado: monedas, mochila y posiciones de los dos jugadores.")
return table.concat(out, "\n")
