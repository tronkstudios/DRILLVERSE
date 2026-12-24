-- Simulador de partidas de DRILLVERSE con el código REAL de studio/src (sin Studio).
-- Lo monta tools/economia/partida.py: SOURCES + tests/luau/qa_roblox.luau (doble de Roblox) + esto.
--
-- Qué es real: DataService (partida nueva), GameService (romper, recoger, vender, comprar taladro,
-- mejoras, robots y mina por el remoto Request), MissionService (Bujía, personajes, tablones,
-- Chispa, cajas, experiencia), VeinService (vetas, vetas escondidas y tesoros con sus seguros),
-- Formulas, Config/* y Enganche.mineRate (lo que pagan los robots de la mina por segundo).
-- Qué es modelo (supuestos, ver PERFILES): el tiempo de andar, de ir a vender y de volver; qué
-- roca elige el jugador (al azar con los pesos de la zona); la mecánica de cada zona (cada roca
-- tiene MECH de probabilidad de sumar 1 a su encargo «mechanic»); MechanicsService paga x1.
-- Bloque de la Suerte (LuckyService real): sale con su probabilidad y su seguro, el jugador lo rompe
-- en cuanto sale y sus premios son los de verdad (monedas, prisma, premios de tiempo, únicos).
-- «Robots a tope» dobla aquí lo que pagan los robots (en el juego lo guardan en la Caja Fuerte con el
-- mismo valor). SIM_CFG.lucky = false lo apaga para comparar (partida.py --sin-suerte).
-- Renacer (SIM_CFG.rebirth, partida.py --renacer): en cuanto puede, renace con RebirthService.reset
-- (el reinicio real) y gasta los puntos del Taller en este orden: Buen vendedor, Taladro veloz,
-- Brazo fuerte, Mochila grande, Olfato de la suerte. Sigue jugando hasta el tiempo máximo.
local CFG = SIM_CFG or {}
local RUNS = CFG.runs or 20
local HORIZON = (CFG.hours or 8) * 3600 -- tiempo activo máximo por partida
-- Mecánica de cada zona (MechanicsService no corre en el doble): cuánto suma al encargo
-- «mechanic». perRock = probabilidad por roca rota; every = un punto cada tantos segundos de juego
-- en la zona (eventos con temporizador). Leído de MechanicsService: marcas, esporas (35 %),
-- marea (45 s), dinamita (28 %), punto débil (varios por roca), vagoneta, hielo (50 %), géiseres,
-- tormenta (30 s de cada 90), geoda gigante (500 x potencia de vida y 45 s de espera), combos y rayos.
local MECH = {
	{ every = 20 }, { perRock = 0.5 }, { every = 15 }, { perRock = 0.28 }, { perRock = 1 }, { every = 60 },
	{ perRock = 0.5 }, { every = 20 }, { perRock = 0.33 }, { every = 150 }, { perRock = 0.3 }, { perRock = 0.25 },
}

-- Perfiles. walk = s de roca a roca; trip = s de ir a vender y volver (hay puestos junto a cada
-- mina; en la plaza, el viaje medido en Play el 19-12 fue de 18 s de ida); talk = habla con los
-- personajes de zona y con Chispa; chest = parte de los cofres escondidos que encuentra;
-- smart = compra mejoras y robots solo si se amortizan (si no, compra a lo loco lo que pueda).
local PERFILES = {
	{ id = "nuevo", walk = 6.0, trip = 30, shop = 45, talk = true, chest = 0, smart = false },
	{ id = "medio", walk = 4.0, trip = 18, shop = 25, talk = true, chest = 0.5, smart = true },
	{ id = "avanzado", walk = 2.5, trip = 10, shop = 12, talk = true, chest = 1, smart = true, mine = true },
	{ id = "malasuerte", walk = 4.0, trip = 18, shop = 25, talk = true, chest = 0.5, smart = true, bad = true },
}
if CFG.only then
	local keep = {}
	for _, p in PERFILES do
		if p.id == CFG.only then
			table.insert(keep, p)
		end
	end
	PERFILES = keep
end

local function quantile(list, q)
	if #list == 0 then
		return nil
	end
	table.sort(list)
	return list[math.clamp(math.ceil(#list * q), 1, #list)]
end

local function simulate(profile, seed)
	-- Cada partida en limpio: sin esto, los Heartbeat y tareas de las partidas anteriores siguen
	-- vivos y 20 partidas largas se quedan sin memoria.
	H.reset()
	math.randomseed(seed)
	local W = H.server({ realMissions = true, name = "Sim" .. seed })
	-- VeinService real en lugar del doble (GameService ya guardó la tabla del doble: se rellena).
	local stub = W.STUBS["server/Services/VeinService"]
	W.STUBS["server/Services/VeinService"] = nil
	local Veins = W.require("shared/Config/Veins")
	local Treasures = W.require("shared/Config/Treasures")
	local Drops = W.require("shared/Config/Drops")
	if profile.bad then
		-- Mala suerte extrema: las tres tiradas siempre «Mineral x1», la veta siempre la peor que
		-- dejen sus seguros y tesoros solo por el seguro. Las rocas de zona salen igual que siempre.
		local base = Drops.byId.ore1
		Drops.roll = function()
			return { base, base, base }
		end
		local realRoll = Veins.roll
		Veins.roll = function(_, state)
			return realRoll({ NextNumber = function(_, a) return a or 0 end }, state)
		end
		local realT = Treasures.roll
		Treasures.roll = function(_, state)
			return realT({ NextNumber = function() return 1 end }, state)
		end
	end
	local VS = W.require("server/Services/VeinService")
	for k, v in VS do
		stub[k] = v
	end
	W.STUBS["server/Services/MapService"].fields = {} -- sin mapa: las vetas a la vista se ponen abajo
	VS.start(W.GS)
	local veinCoins = 0
	local realOpen = VS.open
	VS.open = function(player_, data_, ...)
		local before = data_.coins
		local prize = realOpen(player_, data_, ...)
		veinCoins += data_.coins - before
		return prize
	end
	local Formulas, Fields = W.Formulas, W.Fields
	-- Valor (ya con el multiplicador) de los tesoros que salen al picar: se cobran al vender, así
	-- que en «venta» no se distinguen. Se apunta aparte para saber cuánto pesan.
	local treasureCoins = 0
	local realTreasure = VS.giveTreasure
	VS.giveTreasure = function(player_, data_, fieldId, item, ...)
		treasureCoins += Fields[fieldId].requiredPower * item.value * Formulas.coinMultiplier(data_) * Formulas.sellBonus(data_)
		return realTreasure(player_, data_, fieldId, item, ...)
	end
	local Drills = W.require("shared/Config/Drills")
	local Upgrades = W.require("shared/Config/Upgrades")
	local Miners = W.require("shared/Config/Miners")
	local Mine = W.require("shared/Config/Mine")
	local Quests = W.require("shared/Config/Quests")
	local Enganche = W.require("shared/Config/Enganche")
	local LuckyBlock = W.require("shared/Config/LuckyBlock")
	local LuckyService = W.require("server/Services/LuckyService")
	local Rebirth = W.require("shared/Config/Rebirth")
	local RebirthService = W.require("server/Services/RebirthService")
	LuckyBlock.ENABLED = CFG.lucky ~= false
	LuckyService.rng = Random.new(seed * 131 + 3)
	local M = W.Missions
	local player, data = W.join({ userId = 9000 + seed, position = H.Vector3.new(78, 5, 8) })
	local rng = Random.new(seed * 31 + 7)

	local t = 0
	local ev = { drills = { [1] = 0 }, zones = { [1] = 0 }, renacer = {} }
	local src = { venta = 0, misiones = 0, vetas = 0, cofres = 0, robots = 0, personajes = 0, suerte = 0 }
	local boostTime = { ores = 0, speed = 0, robots = 0 }
	local boardCoins = 0
	local realBoard = Formulas.boardReward
	Formulas.boardReward = function(fieldId, level)
		local coins, tuercas = realBoard(fieldId, level)
		boardCoins += math.max(math.floor(coins * Formulas.coinMultiplier(data)), 1)
		return coins, tuercas
	end
	local spent = { taladros = 0, mejoras = 0, robots = 0, mina = 0 }
	local zoneIncome = {}
	local mineCarry = 0
	local rocks = 0
	local firstLoop -- monedas tras la primera venta y si alcanza para el taladro 2

	local function credit(kind, before)
		local gained = data.coins - before
		if gained > 0 then
			src[kind] += gained
			local z = data.zones
			zoneIncome[z] = zoneIncome[z] or { coins = 0, time = 0 }
			zoneIncome[z].coins += gained
		end
	end
	local function advance(dt)
		t += dt
		for kind in boostTime do
			if (tonumber(data.boosts[kind]) or 0) > 0 then
				boostTime[kind] += math.min(dt, data.boosts[kind])
			end
		end
		H.run(dt) -- el reloj del doble va con el de la partida (esperas entre ventas, autoguardado)
		local z = data.zones
		zoneIncome[z] = zoneIncome[z] or { coins = 0, time = 0 }
		zoneIncome[z].time += dt
		-- Robots de la mina mientras juegas (Enganche.mineRate: la fórmula que valida robots.py).
		if next(data.miners) then
			mineCarry += Enganche.mineRate(data) * LuckyBlock.boost(data, "robots") * dt
			if mineCarry >= 1 then
				local before = data.coins
				local whole = math.floor(mineCarry)
				mineCarry -= whole
				data.coins += whole -- mineRate ya lleva el multiplicador
				data.lifetimeEarned += whole
				credit("robots", before)
			end
		end
	end
	local function request(action, arg, kind, cost)
		local before = data.coins
		local ok = W.request(player, action, arg)
		if ok and kind then
			spent[kind] += before - data.coins
		end
		return ok
	end

	-- Ingreso esperado por segundo jugando en la zona z con esta partida (para decidir compras).
	local function income(d)
		local z = d.zones
		local field = Fields[z]
		local power, hps = Formulas.power(d), Formulas.hitsPerSecond(d)
		local total, value, seconds = 0, 0, 0
		for _, def in field.rocks do
			total += def.weight
			value += def.value * def.weight
			seconds += (math.ceil(def.hp / power) / hps) * def.weight
		end
		value, seconds = value / total, seconds / total + profile.walk
		local ores = Drops.expectedOres(Formulas.dropLuck(d), false)
		local shiny = 3 * Formulas.shinyChance(d) * 5
		local cap = Formulas.backpackCapacity(d)
		local cycle = seconds + profile.trip / (cap / ores)
		return value * (ores + shiny) * Formulas.coinMultiplier(d) / cycle + Enganche.mineRate(d)
	end
	local function nextPrice()
		local nxt = Drills[data.drill + 1]
		return nxt and nxt.price
	end
	local function upgradeGain(kind)
		local trial = table.clone(data)
		trial.upgrades = table.clone(data.upgrades)
		trial.upgrades[kind] += 1
		return income(trial) - income(data)
	end

	local function shopping()
		local bought = true
		while bought do
			bought = false
			local price = nextPrice()
			-- 1) Taladro siguiente si llega (es lo que abre la zona siguiente).
			if price and data.coins >= price then
				if request("Drill", nil, "taladros") then
					ev.drills[data.drill] = t
					advance(profile.shop)
					bought = true
					continue
				end
			end
			local inc = math.max(income(data), 1e-9)
			local remaining = price and math.max(price - data.coins, 0) / inc or math.huge
			-- 2) Mejoras.
			local best
			for kind in Upgrades do
				local cost = Formulas.upgradeCost(data, kind)
				if cost and cost <= data.coins then
					local gain = upgradeGain(kind)
					local payback = gain > 0 and cost / gain or math.huge
					local ok = if profile.smart then payback < remaining * 0.5 or not price else data.coins - cost >= cost
					if ok and (not best or payback < best.payback) then
						best = { kind = kind, payback = payback, cost = cost }
					end
				end
			end
			if best and request("Upgrade", best.kind, "mejoras") then
				ev.firstUpgrade = ev.firstUpgrade or t
				bought = true
				continue
			end
			-- 3) Robots de la tienda y mina (avanzado con mine; medio solo robots; nuevo a lo loco).
			if data.drill >= 2 then
				local before = Enganche.mineRate(data)
				local options = {}
				if Formulas.minerCount(data) < Formulas.mineSlots(data) then
					for _, def in Miners.list do
						if Formulas.minerForSale(data, def) then
							table.insert(options, { action = "BuyMiner", arg = def.id, cost = Formulas.minerPrice(def), kind = "robots", def = def })
						end
					end
				end
				if profile.mine then
					for kind in Mine.upgrades do
						local cost = Formulas.mineUpgradeCost(data, kind)
						if cost and kind ~= "Escort" then
							table.insert(options, { action = "UpgradeMine", arg = kind, cost = cost, kind = "mina" })
						end
					end
				end
				local pick
				for _, o in options do
					if o.cost <= data.coins then
						local trial = table.clone(data)
						if o.action == "BuyMiner" then
							trial.miners = table.clone(data.miners)
							trial.miners[o.arg] = (trial.miners[o.arg] or 0) + 1
						else
							trial.mine = table.clone(data.mine)
							trial.mine[o.arg] += 1
						end
						local gain = Enganche.mineRate(trial) - before
						local payback = gain > 0 and o.cost / gain or math.huge
						local ok = if profile.smart then payback < remaining * 0.5 or not price else data.coins - o.cost >= o.cost
						if ok and (not pick or payback < pick.payback) then
							o.payback = payback
							pick = o
						end
					end
				end
				if pick and request(pick.action, pick.arg, pick.kind) then
					ev["first_" .. pick.kind] = ev["first_" .. pick.kind] or t
					bought = true
				end
			end
		end
	end

	local function sell()
		advance(profile.trip)
		local before = data.coins
		local beforeSales = src.venta
		request("Sell")
		local gained = data.coins - before
		-- La venta y lo que paga Bujía por ella llegan juntos (la misión automática de vender).
		credit("venta", before)
		if not ev.firstSale then
			ev.firstSale = t
			firstLoop = { coins = data.coins, rocks = rocks, gained = gained, ok = data.coins >= Drills[2].price }
		end
		shopping()
		return beforeSales
	end

	local talked = {}
	local talkErrors = 0
	local function talkAll()
		if not profile.talk then
			return
		end
		for _, npc in Quests.NPCS do
			local here = npc.place == data.zones or (npc.repeatable and data.zones >= Quests.CHISPA.unlockZone)
				or (npc.id == Quests.GUIDE_NPC and data.drill >= 2)
			if here then
				local status = M.npcStatus(data, npc)
				if status == "new" or status == "ready" then
					local before = data.coins
					local ok = pcall(M.talk, player, npc.id) -- antes del arreglo, las zonas 11 y 12 fallaban aquí
					if not ok then
						talkErrors += 1
					end
					if status == "ready" then
						advance(profile.trip) -- ir a cobrar
					end
					credit("personajes", before)
					talked[npc.id] = true
				end
			end
		end
	end

	local opened = {}
	local function onZone()
		-- Una zona puede abrirse al vender, al hablar o con la mecánica, y a veces dos seguidas.
		for zone = 1, data.zones do
			if not ev.zones[zone] then
				ev.zones[zone] = t
			end
		end
		local z = data.zones
		if not opened[z] then
			opened[z] = true
			if rng:NextNumber() < profile.chest and Fields[z] then
				local before = data.coins
				data.chests[tostring(z)] = true
				data.coins += math.floor(math.max(Drills[math.min(z + 1, #Drills)].price * 0.15, 25) * Formulas.coinMultiplier(data))
				credit("cofres", before)
			end
		end
	end

	local POOL = { Piedra = 55, Arcilla = 27, ["Carbón"] = 12, Cobre = 6 } -- StarterQuarry.POOL
	local function pickRock()
		local inPlaza = data.drill < 2
		local field = Fields[inPlaza and 1 or data.zones]
		local total = 0
		for i, def in field.rocks do
			total += inPlaza and (POOL[def.id] or 0) or def.weight
		end
		local roll = rng:NextNumber() * total
		for i, def in field.rocks do
			roll -= inPlaza and (POOL[def.id] or 0) or def.weight
			if roll <= 0 then
				return field, i, def, inPlaza
			end
		end
		return field, 1, field.rocks[1], inPlaza
	end

	local mechClock, lastRockT = 0, 0
	onZone()
	local PERK_ORDER = { "Sell", "Speed", "Power", "Backpack", "Lucky" }
	while t < HORIZON and (data.drill < #Drills or CFG.rebirth) do
		local field, index, def, inPlaza = pickRock()
		local hits = math.ceil(def.hp / Formulas.power(data))
		advance(hits / Formulas.hitsPerSecond(data) + profile.walk)
		local rock = W.rock(player, { field = field.id, index = index, hp = 1, value = def.value })
		if inPlaza then
			rock:SetAttribute("Temp", true)
			rock:SetAttribute("Starter", true)
		elseif Veins.ENABLED and rng:NextNumber() < Veins.CHANCE and not profile.bad then
			rock:SetAttribute("Vein", true)
		end
		local before = data.coins
		local brokenDef, value = W.GS.damageRock(rock, 1e12, player)
		credit("misiones", before) -- veta a la vista (rockBroken); se separa al final
		before = data.coins
		local zonesBefore = data.zones
		W.GS.collect(player, data, rock, brokenDef, value)
		rock:Destroy()
		rocks += 1
		-- collect da a la vez vetas escondidas y misiones automáticas (Bujía): se reparte después.
		credit("misiones", before)
		if not inPlaza then
			local mech = MECH[field.id]
			local points = 0
			if mech.perRock then
				points = rng:NextNumber() < mech.perRock and 1 or 0
			else
				mechClock += t - lastRockT
				points = math.floor(mechClock / mech.every)
				mechClock -= points * mech.every
			end
			if points > 0 then
				before = data.coins
				M.progress(player, data, field.id, "mechanic", nil, points)
				credit("misiones", before)
			end
		end
		lastRockT = t
		-- Bloque de la Suerte: si ha salido, lo rompe (aguanta como el épico de la zona).
		local block = LuckyService.blockOf(player)
		if block then
			advance(math.ceil(block:GetAttribute("HP") / Formulas.power(data)) / Formulas.hitsPerSecond(data) + profile.walk)
			before = data.coins
			local blockDef, blockValue = W.GS.damageRock(block, 1e12, player)
			if blockDef then
				W.GS.collect(player, data, block, blockDef, blockValue)
			end
			credit("suerte", before)
		end
		talkAll()
		if data.backpackCount >= Formulas.backpackCapacity(data) then
			sell()
		elseif inPlaza and data.quests.Bujia and data.quests.Bujia.step == 2 then
			sell() -- el tutorial manda a vender en cuanto se rompen las 5 rocas
		end
		if rocks % 50 == 0 then
			shopping()
		end
		if data.zones ~= zonesBefore or not ev.zones[data.zones] then
			onZone()
		end
		if CFG.rebirth and (Rebirth.ready(data)) then
			if data.backpackCount > 0 then
				sell()
			end
			local n = RebirthService.reset(data)
			ev.renacer[n] = t
			local r = data.rebirth
			for _, id in PERK_ORDER do
				local perk = Rebirth.perkById[id]
				while r.points > 0 and (r.perks[id] or 0) < perk.max do
					r.perks[id] = (r.perks[id] or 0) + 1
					r.points -= 1
				end
			end
			onZone() -- los cofres ya abiertos no vuelven a pagar (data.chests se conserva)
		end
	end
	-- Coste y retorno de cada mejora al final de cada taladro no se guarda; sí el ingreso por zona.
	local perZone = {}
	for z, info in zoneIncome do
		perZone[z] = info.time > 0 and info.coins / info.time * 60 or 0
	end
	-- Avisos de premio que ha visto el jugador al picar (lo que el servidor manda al cliente):
	--   regalo  = roca cuyo regalo se abre (alguna tirada desde Drops.GIFT_TIER que entró de verdad)
	--   veta, tesoro, brillante, nuevo (mineral nuevo o del álbum), bloque = tarjetas grandes (Reveal)
	--   segundos = tiempo con una tarjeta grande en pantalla (HOLD + SUSPENSE de RevealController)
	local HOLD = { 1.1, 1.3, 1.9, 2.3, 3, 4.5 }
	local SUSPENSE = { 0, 0, 0.45, 0.6, 0.85, 1.3 }
	local giftTier = Drops.GIFT_TIER or 2
	local avisos = { regalo = 0, veta = 0, tesoro = 0, brillante = 0, nuevo = 0, bloque = 0, segundos = 0, minerales = 0 }
	for _, item in W.sent do
		local info = item.args[1]
		if item.remote == "Drops" and type(info) == "table" then
			local gift = false
			for _, result in info.results do
				local mineral = result.kind == "ore" or result.kind == "shiny"
				if mineral then
					avisos.minerales += result.stored
				end
				if result.tier >= giftTier and (not mineral or result.stored > 0) then
					gift = true
				end
			end
			avisos.regalo += gift and 1 or 0
		elseif item.remote == "Reveal" and type(info) == "table" then
			local kind = ({ vein = "veta", treasure = "tesoro", shiny = "brillante", ore = "nuevo", lucky = "bloque" })[info.kind]
			if kind then
				avisos[kind] += 1
				local rarity = math.clamp(info.rarity or 1, 1, #HOLD)
				avisos.segundos += HOLD[rarity] + SUSPENSE[rarity]
			end
		end
	end
	W.leave(player)
	-- «misiones» junta lo que llega dentro de collect: tablones, vetas escondidas y Bujía automática.
	src.tablones = boardCoins
	src.vetas = veinCoins
	src.misiones = math.max(src.misiones - boardCoins - veinCoins, 0)
	Formulas.boardReward = realBoard
	return {
		ev = ev, src = src, spent = spent, perZone = perZone, rocks = rocks, t = t,
		firstLoop = firstLoop, talkErrors = talkErrors, drill = data.drill, zones = data.zones, coins = data.coins,
		lifetime = data.lifetimeEarned, upgrades = table.clone(data.upgrades), miners = Formulas.minerCount(data),
		lucky = table.clone(data.lucky.found), opened = data.lucky.opened, boostTime = boostTime,
		avisos = avisos, treasureCoins = treasureCoins,
	}
end

local out = {}
for _, profile in PERFILES do
	local runs = {}
	for i = 1, RUNS do
		table.insert(runs, simulate(profile, i))
	end
	table.insert(out, { profile = profile.id, runs = runs })
end

-- Salida en líneas «clave=valor» que lee partida.py (sin JSON en Luau suelto).
for _, block in out do
	for i, r in block.runs do
		local parts = { "perfil=" .. block.profile, "run=" .. i, "t=" .. math.floor(r.t), "rocas=" .. r.rocks,
			"taladro=" .. r.drill, "errores_hablar=" .. r.talkErrors, "zonas=" .. r.zones, "ganado=" .. math.floor(r.lifetime) }
		for k, v in r.ev do
			if type(v) == "table" then
				for n, tt in v do
					table.insert(parts, string.format("%s%d=%.1f", k, n, tt))
				end
			else
				table.insert(parts, string.format("%s=%.1f", k, v))
			end
		end
		for k, v in r.src do
			table.insert(parts, "src_" .. k .. "=" .. math.floor(v))
		end
		for k, v in r.spent do
			table.insert(parts, "gasto_" .. k .. "=" .. math.floor(v))
		end
		for z, v in r.perZone do
			table.insert(parts, string.format("mpm%d=%.2f", z, v))
		end
		table.insert(parts, "bloques=" .. (r.opened or 0))
		for id, n in r.lucky or {} do
			table.insert(parts, "premio_" .. id .. "=" .. n)
		end
		for kind, v in r.boostTime or {} do
			table.insert(parts, string.format("tiempo_%s=%.0f", kind, v))
		end
		for kind, v in r.avisos or {} do
			table.insert(parts, string.format("av_%s=%.0f", kind, v))
		end
		table.insert(parts, "tesoros_valor=" .. math.floor(r.treasureCoins or 0))
		for kind, level in r.upgrades or {} do
			table.insert(parts, "mejora_" .. kind .. "=" .. level)
		end
		if r.firstLoop then
			table.insert(parts, "venta1_monedas=" .. r.firstLoop.coins)
			table.insert(parts, "venta1_cobro=" .. r.firstLoop.gained)
			table.insert(parts, "venta1_rocas=" .. r.firstLoop.rocks)
			table.insert(parts, "venta1_llega=" .. (r.firstLoop.ok and 1 or 0))
		end
		print("SIM " .. table.concat(parts, " "))
	end
end
