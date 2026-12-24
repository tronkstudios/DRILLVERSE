-- Renacer con el código real (Config/Rebirth, RebirthService, GameService, DataService, Formulas).
-- Cubre: partidas viejas sin campos nuevos, requisito de 4, 8 y 12 plantas, qué se pierde y qué
-- se queda, guardado en el acto, doble pulsación, +50 % al vender, Taller del Renacer, «Ya conoces
-- la planta» y fuzz del remoto. Ejecutar: py tests/luau/qa_correr.py renacer
local V = H.Vector3
local NEAR = V.new(78, 5, 8) -- junto al puesto de VENDER del doble
local STORE = "DrillversePlayerData_v2"

local function setup(o)
	o = o or {}
	local W = H.server(o)
	local Rebirth = W.require("shared/Config/Rebirth")
	local RS = W.require("server/Services/RebirthService")
	W.STUBS["server/Services/MapService"].spawnCFrame = CFrame.new(0, 6, 62)
	RS.start(W.GS, W.require("server/Services/MissionService"), W.require("server/Services/PlotService"), W.STUBS["server/Services/MapService"])
	local player, data = W.join({ userId = o.userId or 5151, position = NEAR })
	return W, player, data, Rebirth, RS
end

-- Remoto creado por un servicio (RebirthService, CajaFuerteService) en ReplicatedStorage.Remotes.
local function remoteOf(W, name)
	return W.remotes.Request.Parent:FindFirstChild(name)
end

local function invoke(W, remote, player, ...)
	local result
	local args = table.pack(...)
	task.spawn(function()
		result = table.pack(remoteOf(W, remote).OnServerInvoke(player, table.unpack(args, 1, args.n)))
	end)
	H.run(0)
	return table.unpack(result or {}, 1, result and result.n or 0)
end

-- Termina las plantas 1..n (nivel 1 de sus tres encargos) y abre la n+1.
local function finish(data, n)
	for floor = 1, n do
		data.boardLevels[tostring(floor)] = { 1, 1, 1 }
	end
	data.zones = math.min(n + 1, 12)
end

H.case("partida nueva: renacer a cero, venta x1 y sin poder renacer", function()
	local W, player, data, Rebirth = setup()
	H.eq(data.rebirth.count, 0, "renaceres")
	H.eq(data.rebirth.points, 0, "puntos")
	H.eq(data.rebirth.perks.Speed, 0, "mejora Speed")
	H.eq(W.Formulas.sellBonus(data), 1, "venta sin renacer")
	H.eq((Rebirth.ready(data)), false, "no puede renacer")
	local ok = invoke(W, "Renacer", player, "Renacer")
	H.eq(ok, false, "el servidor lo rechaza")
	H.eq(data.rebirth.count, 0, "sigue sin renacer")
end)

H.case("partida vieja sin campos nuevos: se rellenan sin tocar saldos", function()
	local backend = H.newBackend()
	local W = H.server({ backend = backend })
	backend.stores[STORE]["player_6262"] = {
		coins = 12345, lifetimeEarned = 99999, drill = 7, zones = 6, level = 9, tickets = 4, tuercas = 50,
		upgrades = { Power = 3, Speed = 2, Backpack = 1, Luck = 0 }, backpack = {}, backpackCount = 0, saveId = 5,
	}
	local player = W.newPlayer({ userId = 6262, position = NEAR })
	H.run(20)
	local data = W.DS.get(player)
	H.eq(data.coins, 12345, "monedas")
	H.eq(data.drill, 7, "taladro")
	H.eq(data.zones, 6, "zonas")
	H.eq(data.rebirth.count, 0, "renaceres por defecto")
	H.eq(data.rebirth.perks.Lucky, 0, "mejora por defecto")
	H.eq(data.lucky.since, 0, "seguro del bloque por defecto")
	H.eq(data.silo.tuto, 0, "tutorial de la Caja Fuerte por defecto")
	H.eq(type(data.boosts), "table", "premios de tiempo")
end)

H.case("primer renacer: pide 4 plantas, reinicia lo que toca y conserva el resto", function()
	local W, player, data = setup()
	finish(data, 3)
	H.eq((invoke(W, "Renacer", player, "Renacer")), false, "con 3 plantas no")
	finish(data, 4)
	data.coins, data.drill, data.level, data.tickets, data.tuercas = 1e6, 6, 12, 3, 77
	data.upgrades.Power, data.upgrades.Backpack = 4, 2
	data.miners.Minibot, data.minerLevels.Minibot = 2, 5
	data.album.Oro = true
	data.lucky.owned.TaladroPrisma = true
	data.silo.ores.Piedra = { n = 10, coins = 50 }
	data.silo.count = 10
	W.fill(data, 5, 20)
	local writes = W.backend.writes
	local ok, info = invoke(W, "Renacer", player, "Renacer")
	H.eq(ok, true, "renace")
	H.eq(info.count, 1, "la respuesta trae el renacer")
	H.eq(data.rebirth.count, 1, "renaceres")
	H.eq(data.rebirth.points, 1, "el primero da 1 punto")
	H.eq(data.rebirth.best, 4, "planta más honda terminada")
	-- Se pierde
	H.eq(data.coins, 0, "monedas")
	H.eq(data.drill, 1, "taladro")
	H.eq(data.upgrades.Power, 0, "mejora Potencia")
	H.eq(data.upgrades.Backpack, 0, "mejora Mochila")
	H.eq(data.zones, 1, "plantas abiertas")
	H.eq(next(data.boardLevels), nil, "encargos")
	H.eq(data.backpackCount, 0, "mochila")
	-- Se queda
	H.eq(data.level, 12, "nivel")
	H.eq(data.tickets, 3, "vales")
	H.eq(data.tuercas, 77, "tuercas")
	H.eq(data.miners.Minibot, 2, "robots")
	H.eq(data.minerLevels.Minibot, 5, "nivel de robots")
	H.eq(data.album.Oro, true, "álbum")
	H.eq(data.silo.count, 10, "la Caja Fuerte se conserva (PLAN §9)")
	H.eq(data.lucky.owned.TaladroPrisma, true, "premio del Bloque de la Suerte")
	H.truthy(W.backend.writes > writes, "se guarda en el acto")
	local row = W.backend.stores[STORE]["player_5151"]
	H.eq(row.rebirth.count, 1, "lo guardado ya tiene el renacer")
	H.eq(#H.badNumbers(data), 0, "sin números raros")
end)

H.case("segundo renacer pide 8 plantas y el tercero la mina entera", function()
	local W, player, data = setup()
	finish(data, 4)
	H.eq((invoke(W, "Renacer", player, "Renacer")), true, "primero con 4")
	finish(data, 7)
	H.eq((invoke(W, "Renacer", player, "Renacer")), false, "segundo con 7 no")
	finish(data, 8)
	H.eq((invoke(W, "Renacer", player, "Renacer")), true, "segundo con 8")
	H.eq(data.rebirth.points, 3, "1 + 2 puntos")
	finish(data, 11)
	H.eq((invoke(W, "Renacer", player, "Renacer")), false, "tercero con 11 no")
	finish(data, 12)
	H.eq((invoke(W, "Renacer", player, "Renacer")), true, "tercero con 12")
	finish(data, 12)
	H.eq((invoke(W, "Renacer", player, "Renacer")), true, "cuarto también con 12")
	H.eq(data.rebirth.count, 4, "cuatro renaceres")
	H.eq(data.rebirth.points, 10, "1 + 2 + 3 + 4 puntos")
	H.eq(data.rebirth.best, 12, "mejor planta")
end)

H.case("dos peticiones seguidas: un solo renacer", function()
	local W, player, data, _, RS = setup()
	finish(data, 4)
	local results = {}
	for i = 1, 2 do
		task.spawn(function()
			results[i] = remoteOf(W, "Renacer").OnServerInvoke(player, "Renacer")
		end)
	end
	H.run(0)
	H.eq(data.rebirth.count, 1, "solo un renacer")
	H.eq((results[1] and 1 or 0) + (results[2] and 1 or 0), 1, "una sola petición acepta")
end)

H.case("vender tras renacer paga +50 % por renacer y +10 % por Buen vendedor", function()
	local W, player, data = setup()
	finish(data, 4)
	invoke(W, "Renacer", player, "Renacer")
	H.truthy(player.Character.HumanoidRootPart.Position.Z > 50, "renacer te lleva al campamento")
	W.moveTo(player, NEAR) -- vuelve al puesto de VENDER
	W.fill(data, 10, 10) -- 100 monedas de mochila
	local before = data.coins
	W.request(player, "Sell")
	H.eq(data.coins - before, 150, "x1,5")
	H.eq((invoke(W, "Renacer", player, "Mejorar", "Sell")), true, "compra Buen vendedor")
	W.fill(data, 10, 10)
	before = data.coins
	H.run(1)
	W.request(player, "Sell")
	H.eq(data.coins - before, 160, "x1,6")
end)

H.case("Taller del Renacer: gasta puntos, respeta topes y mejora de verdad", function()
	local W, player, data, Rebirth = setup()
	local hps = W.Formulas.hitsPerSecond(data)
	H.eq((invoke(W, "Renacer", player, "Mejorar", "Speed")), false, "sin puntos no")
	data.rebirth.points = 20
	H.eq((invoke(W, "Renacer", player, "Mejorar", "Speed")), true, "con puntos sí")
	H.near(W.Formulas.hitsPerSecond(data), hps * 1.15, 1e-9, "+15 % golpes")
	H.eq(data.rebirth.points, 19, "gasta 1")
	local cap = W.Formulas.backpackCapacity(data)
	invoke(W, "Renacer", player, "Mejorar", "Backpack")
	H.eq(W.Formulas.backpackCapacity(data), math.floor(cap * 1.25), "+25 % mochila")
	for _ = 1, 8 do
		invoke(W, "Renacer", player, "Mejorar", "Lucky")
	end
	H.eq(data.rebirth.perks.Lucky, Rebirth.perkById.Lucky.max, "tope de Olfato")
	H.eq(data.rebirth.points, 19 - 1 - 5, "lo que pasa del tope no se cobra")
	local power = W.Formulas.power(data)
	local base = W.Formulas.basePower(data)
	invoke(W, "Renacer", player, "Mejorar", "Power")
	H.near(W.Formulas.power(data), power * 1.1, 1e-9, "+10 % de daño")
	H.eq(W.Formulas.basePower(data), base, "las puertas no cambian (basePower)")
end)

H.case("Ya conoces la planta: el nivel 1 de los encargos pide la mitad", function()
	local W, player, data = setup()
	local F = W.Formulas
	local full1 = F.boardGoal(1, 1, 1, data)
	local full2 = F.boardGoal(1, 1, 2, data)
	finish(data, 4)
	invoke(W, "Renacer", player, "Renacer")
	H.eq(F.boardGoal(1, 1, 1, data), math.ceil(full1 / 2), "planta 1, nivel 1: la mitad")
	H.eq(F.boardGoal(1, 1, 2, data), full2, "nivel 2: igual")
	H.eq(F.boardGoal(5, 1, 1, data), F.boardGoal(5, 1, 1), "planta 5 (no terminada): igual")
	H.eq(F.boardGoal(1, 1, 1), full1, "sin partida: la normal")
end)

H.case("fuzz del remoto Renacer: tipos raros no rompen nada", function()
	local W, player, data = setup()
	data.rebirth.points = 3
	for _, action in { nil, 1, true, {}, "Nada", "Info", "Mejorar", "Renacer", string.rep("x", 5000) } do
		for _, arg in { nil, 0 / 0, math.huge, -1, {}, { id = "Speed" }, "Speed ", "__index", "Lucky" } do
			pcall(remoteOf(W, "Renacer").OnServerInvoke, player, action, arg)
		end
	end
	H.run(0)
	H.eq(data.rebirth.count, 0, "nadie renace sin cumplir")
	H.truthy(data.rebirth.points >= 0, "puntos no negativos")
	for id, level in data.rebirth.perks do
		H.truthy(type(level) == "number" and level >= 0 and level == math.floor(level), "mejora " .. id)
	end
	H.eq(#H.badNumbers(data), 0, "sin números raros")
end)

H.finish("Renacer")
