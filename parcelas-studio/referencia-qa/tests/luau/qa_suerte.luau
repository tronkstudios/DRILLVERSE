-- Bloque de la Suerte con el código real (Config/LuckyBlock, LuckyService, GameService, DataService).
-- Cubre: tabla de probabilidades (suma 1, únicos que pasan su parte), tirada estadística, seguro a
-- las 750 rocas, quién puede romperlo, mochila llena, premios (monedas, minerales, turbo, prisma,
-- únicos), duración solo jugando, bloque guardado al salir, rocas que no cuentan y renacer.
-- Ejecutar: py tests/luau/qa_correr.py suerte
local V = H.Vector3
local START = V.new(0, 5, 0)
local STORE = "DrillversePlayerData_v2"

-- Tiradas fijas: rng que devuelve siempre `roll`.
local function fixed(roll)
	return { NextNumber = function() return roll end }
end

local function setup(o)
	o = o or {}
	local W = H.server(o)
	local LB = W.require("shared/Config/LuckyBlock")
	local LS = W.require("server/Services/LuckyService")
	LS.rng = fixed(0.999) -- por defecto no sale nunca (salvo el seguro)
	local player, data = W.join({ userId = o.userId or 7070, position = START })
	return W, player, data, LB, LS
end

local function drill(W, player, rock)
	W.remotes.Drill.OnServerEvent:Fire(player, rock, false)
	H.run(0.5)
end

local function breakRocks(W, player, n, o)
	for _ = 1, n do
		drill(W, player, (W.rock(player, o)))
	end
end

-- Hace salir un bloque (seguro) y lo deja con 1 de vida.
local function spawnBlock(W, player, data, LS)
	data.lucky.since = W.require("shared/Config/LuckyBlock").PITY - 1
	breakRocks(W, player, 1)
	local block = LS.blockOf(player)
	if block then
		block:SetAttribute("HP", 1)
		block.Position = player.Character.HumanoidRootPart.Position + V.new(3, 0, 0)
	end
	return block
end

local function openWith(W, player, data, LS, roll)
	local block = spawnBlock(W, player, data, LS)
	LS.rng = fixed(roll)
	drill(W, player, block)
	LS.rng = fixed(0.999)
	return block
end

H.case("tabla de probabilidades: suma 1 y los únicos que tienes pasan al prisma", function()
	local W, player, data, LB = setup()
	local sum, weights = 0, 0
	for _, prize in LB.PRIZES do
		weights += prize.weight
	end
	H.near(weights, 100, 1e-9, "pesos en partes de 100")
	local odds = LB.odds(data, 1)
	for _, row in odds do
		sum += row.chance
	end
	H.near(sum, 1, 1e-9, "suma 1")
	H.eq(#odds, #LB.PRIZES, "todos los premios a la vista")
	data.lucky.owned.TaladroPrisma = true
	data.lucky.owned.PrismaBosque = true
	local after, prism = LB.odds(data, 1), 0
	sum = 0
	for _, row in after do
		sum += row.chance
		H.truthy(row.prize.id ~= "TaladroPrisma" and row.prize.id ~= "Broca", "sin únicos que ya tienes: " .. row.prize.id)
		if row.prize.id == "Prisma" then
			prism = row.chance
		end
	end
	H.near(sum, 1, 1e-9, "sigue sumando 1")
	H.near(prism, (6 + 1.5 + 0.5) / 100, 1e-9, "el prisma se queda su parte")
	-- En otra región la broca es otra: vuelve a salir.
	local valle = LB.odds(data, 5)
	H.eq(#valle, #LB.PRIZES - 1, "en el Valle la broca vuelve a estar")
	H.eq(LB.regionOf(4), 1, "planta 4 = Bosque")
	H.eq(LB.regionOf(5), 2, "planta 5 = Valle")
end)

H.case("tirada: 20.000 premios caen cerca de su porcentaje", function()
	local W, _, data, LB = setup()
	local rng = Random.new(42)
	local seen, odds, N = {}, LB.odds(data, 1), 20000
	for _ = 1, N do
		local prize = LB.pick(odds, rng:NextNumber())
		seen[prize.id] = (seen[prize.id] or 0) + 1
	end
	for _, row in odds do
		local got = (seen[row.prize.id] or 0) / N
		local sd = math.sqrt(row.chance * (1 - row.chance) / N)
		H.truthy(math.abs(got - row.chance) <= 4 * sd + 1e-4, string.format("%s: %.4f frente a %.4f", row.prize.id, got, row.chance))
	end
end)

H.case("probabilidad por roca: 1 de 300 en la planta 1, más honda más fácil, Olfato ayuda", function()
	local W, _, data, LB, LS = setup()
	H.near(LS.chance(data, 1), 1 / 300, 1e-12, "planta 1")
	H.truthy(LS.chance(data, 12) > LS.chance(data, 1), "planta 12 más fácil")
	H.near(LB.oneIn(12, 1), 190, 1e-9, "planta 12: 1 de 190")
	H.near(LB.oneIn(99, 1), LB.oneIn(12, 1), 1e-9, "planta fuera de rango: la última")
	data.rebirth.perks.Lucky = 5
	H.near(LS.chance(data, 1), 1.25 / 300, 1e-12, "Olfato de la suerte al máximo: +25 %")
end)

H.case("seguro: a las 750 rocas sale seguro y el contador vuelve a cero", function()
	local W, player, data, LB, LS = setup()
	H.eq(LB.PITY, 750, "seguro a las 750 rocas")
	data.lucky.since = LB.PITY - 2
	breakRocks(W, player, 1)
	H.eq(data.lucky.since, LB.PITY - 1, "cuenta la roca")
	H.eq(LS.blockOf(player), nil, "aún no")
	breakRocks(W, player, 1)
	local block = LS.blockOf(player)
	H.truthy(block ~= nil, "sale el bloque")
	H.eq(data.lucky.since, 0, "seguro a cero")
	H.eq(block:GetAttribute("OwnerId"), player.UserId, "es suyo")
	H.eq(block:GetAttribute("Lucky"), true, "marcado")
	H.truthy(block:HasTag("Rock"), "se puede picar")
	-- Mientras está, no sale otro (y el contador sigue).
	data.lucky.since = LB.PITY - 1
	breakRocks(W, player, 2)
	H.eq(LS.blockOf(player), block, "uno cada vez")
	H.eq(data.lucky.since, LB.PITY + 1, "el contador sigue")
end)

H.case("tirada de suerte: con la tirada a favor sale al momento", function()
	local W, player, data, _, LS = setup()
	LS.rng = fixed(0)
	breakRocks(W, player, 1)
	H.truthy(LS.blockOf(player) ~= nil, "sale")
end)

H.case("rocas que no cuentan: de parcela (con dueño) y de arranque", function()
	local W, player, data, _, LS = setup()
	LS.rng = fixed(0)
	breakRocks(W, player, 1, { owner = player.UserId })
	H.eq(data.lucky.since, 0, "roca de la parcela no cuenta")
	local rock = W.rock(player)
	rock:SetAttribute("Starter", true)
	drill(W, player, rock)
	H.eq(data.lucky.since, 0, "roca de arranque no cuenta")
	H.eq(LS.blockOf(player), nil, "y no sale")
end)

H.case("solo lo rompe su dueño; con la mochila llena también se rompe", function()
	local W, player, data, _, LS = setup()
	local block = spawnBlock(W, player, data, LS)
	local other, otherData = W.join({ userId = 7171, position = START + V.new(1, 0, 0) })
	local mark = H.mark()
	drill(W, other, block)
	H.truthy(block.Parent ~= nil, "otro jugador no lo rompe")
	local said = false
	for _, args in H.sent("Notify", other, mark) do
		said = said or tostring(args[1]):find("otro jugador") ~= nil
	end
	H.truthy(said, "se le explica")
	H.eq(otherData.lucky.opened, 0, "el otro no abre nada")
	-- Mochila llena: el bloque se abre igual (un premio nunca se pierde por ir lleno).
	W.fill(data, W.Formulas.backpackCapacity(data), 1)
	LS.rng = fixed(0)
	drill(W, player, block)
	H.eq(block.Parent, nil, "se abre con la mochila llena")
	H.eq(data.lucky.opened, 1, "abierto")
end)

H.case("Saco de monedas: paga potencia de la planta x 150 con tu multiplicador", function()
	local W, player, data, LB, LS = setup()
	local before = data.coins
	openWith(W, player, data, LS, 0) -- el primero de la tabla
	local expected = math.floor(LB.coins(LB.byId.Monedas, 1) * W.Formulas.coinMultiplier(data))
	H.eq(data.coins - before, expected, "monedas")
	H.eq(data.lucky.found.Monedas, 1, "apuntado en el álbum del bloque")
end)

H.case("Lluvia de minerales: +50 % al picar durante 20 minutos jugados, y se avisa al acabar", function()
	local W, player, data, LB, LS = setup()
	openWith(W, player, data, LS, 0.40) -- 0,35-0,57: Minerales
	H.near(data.boosts.ores, 1200, 2, "20 minutos")
	H.eq(LB.boost(data, "ores"), 1.5, "x1,5")
	-- Más minerales de verdad: 200 rocas con el premio frente a sin él.
	local function stock()
		local total = 0
		for _, entry in data.backpack do
			total += entry.normal + entry.shiny
		end
		return total
	end
	-- Minerales que entran en n rocas (vaciando el contador para que la mochila nunca se llene).
	local function ores(n)
		local got = 0
		for _ = 1, n do
			data.backpackCount = 0
			local before = stock()
			breakRocks(W, player, 1)
			got += stock() - before
		end
		return got
	end
	data.lucky.since = 0
	local with = ores(40)
	local left = data.boosts.ores
	H.truthy(left < 1200 and left > 1100, "baja mientras juegas: " .. tostring(left))
	data.boosts.ores = nil
	local without = ores(40)
	H.truthy(with > without, string.format("más minerales con el premio (%d frente a %d)", with, without))
	-- Se acaba y lo dice.
	data.boosts.ores = 5
	local mark = H.mark()
	H.run(6)
	H.eq(data.boosts.ores, nil, "se acaba")
	local said = false
	for _, args in H.sent("Notify", player, mark) do
		said = said or tostring(args[1]):find("Se acabó") ~= nil
	end
	H.truthy(said, "aviso de fin")
end)

H.case("Taladro turbo: +50 % de golpes y se rellena hasta 20 minutos como mucho", function()
	local W, player, data, LB, LS = setup()
	local hps = W.Formulas.hitsPerSecond(data)
	openWith(W, player, data, LS, 0.60) -- 0,57-0,72: Turbo
	H.near(data.boosts.speed, 600, 2, "10 minutos")
	H.near(W.Formulas.hitsPerSecond(data), hps * 1.5, 1e-9, "x1,5 golpes")
	for _ = 1, 8 do
		openWith(W, player, data, LS, 0.60)
	end
	H.eq(LB.MAX_BOOST, 1200, "tope de 20 minutos")
	H.near(data.boosts.speed, LB.MAX_BOOST, 2, "nueve turbos seguidos no pasan de 20 minutos")
	-- Una partida guardada con más tiempo del tope (de cuando se sumaban hasta 60 minutos) no lo pierde.
	data.boosts.speed = 3000
	openWith(W, player, data, LS, 0.60)
	H.near(data.boosts.speed, 3000, 2, "lo que ya quedaba no baja")
end)

H.case("Mineral prismático: a la mochila sin ocupar sitio y se vende", function()
	local W, player, data, LB, LS = setup()
	openWith(W, player, data, LS, 0.95) -- 0,92-0,98: Prisma
	local key, entry
	for k, e in data.backpack do
		if k:find("Prisma") then
			key, entry = k, e
		end
	end
	H.truthy(key ~= nil, "en la mochila")
	H.eq(entry.value, LB.prismValue(1), "vale 10 veces el legendario")
	local others = 0
	for k, e in data.backpack do
		if k ~= key then
			others += e.normal + e.shiny
		end
	end
	H.eq(data.backpackCount, others, "no ocupa sitio")
	-- Se vende con lo demás.
	W.moveTo(player, V.new(78, 5, 8))
	local before = data.coins
	W.request(player, "Sell")
	H.truthy(data.coins - before >= math.floor(entry.value * W.Formulas.coinMultiplier(data)), "se cobra al vender")
	H.eq(data.backpack[key], nil, "sale de la mochila")
end)

H.case("premios únicos: broca de la región y Taladro Prisma, se equipan y se quedan al renacer", function()
	local W, player, data, LB, LS = setup()
	openWith(W, player, data, LS, 0.99) -- 0,98-0,995: Broca
	H.eq(data.lucky.owned.PrismaBosque, true, "broca del Bosque")
	H.eq(data.skin, "PrismaBosque", "puesta")
	local Skins = W.require("shared/Config/Skins")
	H.eq(Skins.owned(data, "PrismaBosque"), true, "Skins la da por tuya")
	H.eq(Skins.owned(data, "PrismaValle"), false, "la del Valle no")
	local power = W.Formulas.power(data)
	openWith(W, player, data, LS, 0.999) -- el último: Taladro Prisma
	H.eq(data.lucky.owned.TaladroPrisma, true, "Taladro Prisma")
	H.near(W.Formulas.power(data), power * 1.1, 1e-9, "+10 % de potencia")
	-- Renacer no los quita.
	local RS = W.require("server/Services/RebirthService")
	RS.reset(data)
	H.eq(data.lucky.owned.TaladroPrisma, true, "Taladro Prisma tras renacer")
	H.eq(data.lucky.owned.PrismaBosque, true, "broca tras renacer")
end)

H.case("salir con el bloque sin romper: se guarda y vuelve al entrar", function()
	local W, player, data, _, LS = setup()
	local block = spawnBlock(W, player, data, LS)
	H.truthy(block ~= nil, "hay bloque")
	W.leave(player)
	H.run(2)
	H.eq(block.Parent, nil, "se quita del mundo")
	local saved = W.backend.stores[STORE] and W.backend.stores[STORE]["player_7070"]
	H.truthy(saved ~= nil, "partida guardada")
	H.eq(saved and saved.lucky and saved.lucky.waiting, 1, "bloque pendiente guardado")
	local again, data2 = W.join({ userId = 7070, position = START })
	H.eq(data2.lucky.waiting, 1, "lo recupera")
	breakRocks(W, again, 1)
	H.truthy(LS.blockOf(again) ~= nil, "vuelve a salir en la primera roca")
	H.eq(data2.lucky.waiting, 0, "ya no está pendiente")
end)

H.case("partida vieja sin bloque ni premios: se rellena sin tocar saldos", function()
	local backend = H.newBackend()
	local W = H.server({ backend = backend })
	backend.stores[STORE]["player_7272"] = { coins = 999, drill = 4, zones = 3, backpack = {}, backpackCount = 0, saveId = 2 }
	local player = W.newPlayer({ userId = 7272, position = START })
	H.run(20)
	local data = W.DS.get(player)
	H.eq(data.coins, 999, "monedas")
	H.eq(data.lucky.since, 0, "contador")
	H.eq(type(data.lucky.owned), "table", "únicos")
	H.eq(type(data.boosts), "table", "premios de tiempo")
	H.eq(#H.badNumbers(data), 0, "sin números raros")
end)

H.finish("Bloque de la Suerte")
