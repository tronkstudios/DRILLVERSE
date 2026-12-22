-- Motivos para volver y para jugar juntos (informe "DRILLVERSE: sistemas de enganche"):
--   * Premios del día: calendario de 24 puertas que NO se pierde por faltar y 3 misiones diarias.
--   * Depósito de la mina: los robots siguen trabajando mientras no juegas, con tope.
--   * Megaveta: roca gigante de todo el servidor, cada EVERY segundos de reloj.
-- Reglas (bóveda, "Retention and Return Hooks" y "Ethical Design"): nada de esto se vende, ningún
-- contador es falso, faltar un día no quita nada y todo lo calcula el servidor con os.time().
-- Las monedas son una parte del precio del siguiente taladro: así el premio sirve en cualquier zona.
local Shared = script.Parent.Parent
local Drills = require(Shared.Config.Drills)
local Fields = require(Shared.Config.Fields)
local Gacha = require(Shared.Config.Gacha)
local Miners = require(Shared.Config.Miners)
local Quests = require(Shared.Config.Quests)
local Formulas = require(Shared.Formulas)
local NumberFormat = require(Shared.NumberFormat)

local Enganche = {}

function Enganche.today(now)
	return (now or os.time()) // 86400 -- día UTC: cambia para todos a la vez
end

-- Se enciende al acabar la introducción (taladro de mano), para no tapar los primeros minutos.
function Enganche.ready(data)
	return data.drill >= 2 or data.zones > 1 or (data.legacy ~= nil and (data.legacy.era or 0) > 0)
end

------------------------------------------------------------------ PREMIOS
-- coins = parte del precio del siguiente taladro; tuercas = base (crece con la zona);
-- tickets = vales de cápsula; crate = caja de robot de tu región; robot = robot fijo (sin sorteo);
-- luck = minutos de poción de suerte para las cápsulas.
--
-- CALENDARIO DE 24 PUERTAS, como el de adviento. Se abre una por día que entras, en orden; faltar no
-- cierra ninguna. Cada sexta puerta es un robot especial. Al acabar, vuelve a empezar.
-- Equilibrio (bóveda, "Economy Inflation Sinks and Faucets Math": premio = parte del próximo precio):
--   * monedas como mucho 0,45 de un taladro, y el depósito de la mina 0,5: un día nunca regala uno entero;
--   * cada robot, con su mutación, rinde entre el 1 y el 13 % de lo que ganas picando (medido).
Enganche.CALENDAR = {
	{ coins = 0.30, tickets = 2 },
	{ tuercas = 40 },
	{ tickets = 2 },
	{ coins = 0.30 },
	{ crate = true, tuercas = 20 },
	{ robot = "Segadora+G", tickets = 1 },
	{ coins = 0.35 },
	{ tickets = 3 },
	{ tuercas = 60 },
	{ tickets = 2, luck = 15 },
	{ coins = 0.35, tuercas = 20 },
	{ robot = "Tractoron+G", tickets = 2 },
	{ crate = true, coins = 0.20 },
	{ tuercas = 80 },
	{ coins = 0.40 },
	{ tickets = 3 },
	{ crate = true, tuercas = 40 },
	{ robot = "ReyTopo+G", coins = 0.30 },
	{ tuercas = 100 },
	{ tickets = 3, luck = 15 },
	{ coins = 0.45 },
	{ crate = true, tickets = 2 },
	{ tickets = 4, tuercas = 60 },
	{ robot = "Magmadon+A", tickets = 5, coins = 0.45 },
}
Enganche.BIG_EVERY = 6 -- puertas doradas
Enganche.MISSION_REWARDS = {
	{ coins = 0.03, tuercas = 5, xp = 40 },
	{ coins = 0.05, tuercas = 10, xp = 70 },
	{ coins = 0.08, tuercas = 20, xp = 120 },
}
Enganche.ALL_DONE = { tickets = 1 } -- por acabar las tres del día

local function power(data)
	return Fields[math.clamp(data.zones, 1, #Fields)].requiredPower
end

function Enganche.nextDrillPrice(data)
	return Drills[math.min(data.drill + 1, #Drills)].price
end

-- Premio concreto para este jugador: { coins, tuercas, tickets, crate, robot, luck, xp }.
function Enganche.resolve(data, def)
	return {
		coins = def.coins and math.floor(math.max(Enganche.nextDrillPrice(data) * def.coins, 600 * def.coins * power(data))) or nil,
		tuercas = def.tuercas and math.floor(def.tuercas * (1 + 0.25 * (data.zones - 1))) or nil,
		tickets = def.tickets,
		robot = def.robot,
		luck = def.luck,
		crate = def.crate and Quests.REGION_CRATE[Fields[math.clamp(data.zones, 1, #Fields)].region] or nil,
		xp = def.xp,
	}
end

-- Una línea por cosa, de la más gorda a la más pequeña.
function Enganche.rewardLines(reward)
	local lines = {}
	if reward.robot then
		local def = Miners.byId[reward.robot]
		table.insert(lines, def.name .. " (" .. Miners.RARITY[def.rarity].name:lower() .. ")")
	end
	if reward.crate then
		table.insert(lines, Quests.CRATES[reward.crate].name)
	end
	if reward.coins then
		table.insert(lines, "+" .. NumberFormat(reward.coins) .. " monedas")
	end
	if reward.tuercas then
		table.insert(lines, "+" .. reward.tuercas .. " tuercas")
	end
	if reward.tickets then
		table.insert(lines, "+" .. reward.tickets .. (reward.tickets == 1 and " vale" or " vales"))
	end
	if reward.luck then
		table.insert(lines, "Suerte x" .. Gacha.LUCK.potion .. " en cápsulas, " .. reward.luck .. " min")
	end
	return lines
end

function Enganche.rewardText(reward)
	return table.concat(Enganche.rewardLines(reward), "  ")
end

-- Dibujo de una puerta: lo más llamativo de su premio.
function Enganche.emoji(reward)
	return reward.robot and "🤖" or reward.crate and "📦" or reward.luck and "🍀" or reward.coins and "💰" or reward.tickets and "🎁" or "🔩"
end

-- Probabilidades de una caja, sacadas de la misma tabla con la que se sortea.
function Enganche.crateOdds(crateId)
	local parts, total = {}, 0
	local odds = Quests.CRATES[crateId].odds
	for _, weight in odds do
		total += weight
	end
	for _, key in Miners.RARITY_ORDER do
		if odds[key] then
			table.insert(parts, string.format("%s %g %%", Miners.RARITY[key].name, odds[key] / total * 100))
		end
	end
	return table.concat(parts, " · ")
end

------------------------------------------------------------------ MISIONES DEL DÍA
-- kind = aviso de MissionService.onFeed ("megaveta" lo manda MegavetaService). goals = fácil,
-- media y difícil; false = no sale en esa dificultad. Piden jugar, nunca "conéctate" ni "espera".
Enganche.MISSIONS = {
	{ kind = "break", goals = { 35, 80, 160 }, text = function(goal) return "Rompe " .. goal .. " rocas" end },
	{ kind = "sell", goals = { 300, 800, 1800 }, scale = power, text = function(goal) return "Gana " .. NumberFormat(goal) .. " monedas vendiendo" end },
	{ kind = "shiny", goals = { 2, 4, 8 }, text = function(goal) return "Consigue " .. goal .. " minerales brillantes" end },
	{ kind = "mechanic", goals = { 1, 2, 4 },
		scale = function(data) return Fields[math.clamp(data.zones, 1, #Fields)].missions[3].goal end,
		text = function(goal, data) return Fields[math.clamp(data.zones, 1, #Fields)].missions[3].text .. " (" .. goal .. ")" end },
	{ kind = "enemies", goals = { 3, 8, 15 }, eligible = function(data) return (data.enemiesBeaten or 0) > 0 end,
		text = function(goal) return "Derrota " .. goal .. " enemigos" end },
	{ kind = "megaveta", goals = { 1, 2, false }, text = function(goal) return goal == 1 and "Ayuda a romper una Megaveta" or "Ayuda a romper " .. goal .. " Megavetas" end },
}

-- Reparte las 3 del día: una por dificultad y todas de tipo distinto. Con la misma semilla sale lo
-- mismo. La meta y el premio quedan fijados al repartir.
function Enganche.deal(data, seed)
	local random = Random.new(seed)
	local pool = {}
	for _, def in Enganche.MISSIONS do
		if not def.eligible or def.eligible(data) then
			table.insert(pool, random:NextInteger(1, #pool + 1), def)
		end
	end
	local list = {}
	for tier = 1, 3 do
		for i, def in pool do
			if def.goals[tier] then
				local goal = math.max(math.floor(def.goals[tier] * (def.scale and def.scale(data) or 1)), 1)
				table.insert(list, {
					kind = def.kind, goal = goal, progress = 0, done = false, text = def.text(goal, data),
					reward = Enganche.resolve(data, Enganche.MISSION_REWARDS[tier]),
				})
				table.remove(pool, i)
				break
			end
		end
	end
	return list
end

------------------------------------------------------------------ DEPÓSITO DE LA MINA
Enganche.OFFLINE = {
	SHARE = 0.25,        -- parte de lo que gana la mina contigo dentro
	MAX_SECONDS = 8 * 3600,
	MIN_SECONDS = 5 * 60, -- ausencias más cortas no cuentan
	TANK = 0.5,          -- el depósito lleno = medio taladro siguiente
}
local ORES_PER_ROCK = 4 -- como en MinerService
local WALK_SECONDS = 2  -- de una roca a otra

-- Monedas por segundo, de media, de los robots que se quedan en la mina.
function Enganche.mineRate(data)
	local field = Fields[Formulas.mineTier(data)]
	local total, value = 0, 0
	local rocks = {}
	for _, def in field.rocks do
		local hp, worth = Formulas.mineRock(data, def)
		total += def.weight
		value += worth * def.weight
		table.insert(rocks, { hp = hp, weight = def.weight })
	end
	local perSecond = 0
	for id, count in data.miners do
		local def = Miners.byId[id]
		local working = def and count - math.min(data.followers[id] or 0, count) or 0
		if working > 0 then
			local damage, seconds = Formulas.minerPower(data, id), 0
			for _, rock in rocks do
				seconds += (math.ceil(rock.hp / damage) * def.interval + WALK_SECONDS) * rock.weight / total
			end
			perSecond += working / seconds
		end
	end
	-- No pueden romper más rocas de las que vuelven a salir.
	perSecond = math.min(perSecond, Formulas.mineRocks(data) / Formulas.mineRespawn(data))
	return perSecond * value / total * ORES_PER_ROCK * Formulas.coinMultiplier(data)
end

function Enganche.tank(data)
	return math.floor(Enganche.nextDrillPrice(data) * Enganche.OFFLINE.TANK)
end

-- Monedas y segundos que cuentan por una ausencia (sin sumar lo que ya hubiera).
function Enganche.offline(data, away)
	if away < Enganche.OFFLINE.MIN_SECONDS or not Enganche.ready(data) then
		return 0, 0
	end
	local seconds = math.min(away, Enganche.OFFLINE.MAX_SECONDS)
	return math.floor(Enganche.mineRate(data) * Enganche.OFFLINE.SHARE * seconds), seconds
end

------------------------------------------------------------------ MEGAVETA
Enganche.MEGAVETA = {
	ENABLED = true,
	EVERY = 600,      -- sale a las horas en punto y cada 10 minutos, igual en todos los servidores
	WARN = 45,        -- segundos de aviso
	LIMIT = 150,      -- segundos para romperla
	POSITION = Vector3.new(0, 2, -30), -- en la avenida de la plaza
	SCALE = 3.5,
	HITS = 120,       -- golpes de aguante por participante: todos los golpes valen 1
	MIN_HITS = 10,    -- menos que esto no es participar
	FULL_HITS = 70,   -- desde aquí se cobra entero
	MIN_SHARE = 0.4,  -- lo mínimo para quien participa
	FAILED_SHARE = 0.5, -- si se acaba el tiempo se cobra la mitad
	COINS = 150,      -- x potencia de tu zona más alta
	TUERCAS = 8, TUERCAS_ZONE = 2,
	ROCK = { -- la roca, con el formato de Config/Fields
		id = "Megaveta", shape = "pillar", ore = "shards", rare = true, hp = 1, value = 0,
		color = Color3.fromRGB(52, 217, 255), stone = Color3.fromRGB(104, 124, 168),
	},
}

-- Parte del premio según los golpes dados; 0 si no ha participado de verdad.
function Enganche.megaShare(hits, completed)
	local M = Enganche.MEGAVETA
	if hits < M.MIN_HITS then
		return 0
	end
	return math.clamp(hits / M.FULL_HITS, M.MIN_SHARE, 1) * (completed and 1 or M.FAILED_SHARE)
end

return Enganche
