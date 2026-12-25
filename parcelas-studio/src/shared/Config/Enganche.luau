-- Motivos para volver y para jugar juntos (informe "DRILLVERSE: sistemas de enganche"):
--   * Premios del día: calendario de 7 casillas que NO se pierde por faltar y 3 misiones diarias.
--   * Depósito de la mina: los robots siguen trabajando mientras no juegas, con tope.
--   * Megaveta: roca gigante de todo el servidor, cada EVERY segundos de reloj.
-- Reglas (bóveda, "Retention and Return Hooks" y "Ethical Design"): nada de esto se vende, ningún
-- contador es falso, faltar un día no quita nada y todo lo calcula el servidor con os.time().
-- Las monedas son una parte del precio del siguiente taladro: así el premio sirve en cualquier zona.
local Shared = script.Parent.Parent
local Combate = require(Shared.Config.Combate)
local Drills = require(Shared.Config.Drills)
local Fields = require(Shared.Config.Fields)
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
-- tickets = vales de cápsula; crate = caja de robot de tu región.
Enganche.CALENDAR = {
	{ coins = 0.05 },
	{ tuercas = 15 },
	{ tickets = 1 },
	{ coins = 0.08 },
	{ tuercas = 30 },
	{ coins = 0.05, tickets = 1 },
	{ tickets = 2, crate = true },
}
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

-- Premio concreto para este jugador: { coins, tuercas, tickets, crate, xp }.
function Enganche.resolve(data, def)
	return {
		coins = def.coins and math.floor(math.max(Enganche.nextDrillPrice(data) * def.coins, 600 * def.coins * power(data))) or nil,
		tuercas = def.tuercas and math.floor(def.tuercas * (1 + 0.25 * (data.zones - 1))) or nil,
		tickets = def.tickets,
		crate = def.crate and Quests.REGION_CRATE[Fields[math.clamp(data.zones, 1, #Fields)].region] or nil,
		xp = def.xp,
	}
end

function Enganche.rewardText(reward)
	local parts = {}
	if reward.coins then
		table.insert(parts, "+" .. NumberFormat(reward.coins) .. " monedas")
	end
	if reward.tuercas then
		table.insert(parts, "+" .. reward.tuercas .. " tuercas")
	end
	if reward.tickets then
		table.insert(parts, "+" .. reward.tickets .. (reward.tickets == 1 and " vale" or " vales"))
	end
	if reward.crate then
		table.insert(parts, Quests.CRATES[reward.crate].name)
	end
	return table.concat(parts, "  ")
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
	-- Brillante: 3 tiradas x 0,4 % = 1 de cada 84 rocas sin Suerte. La meta crece con tu probabilidad
	-- de brillante, así dura lo mismo que «Rompe 35/80/160 rocas» (unos 3, 7 y 13 min) con o sin
	-- Suerte. Antes (2/4/8 fijos) la difícil pedía 53 min sin Suerte y 8 min con Suerte alta.
	{ kind = "shiny", goals = { 0.5, 1, 2 },
		scale = function(data) -- redondeado a centésimas: 0,024 / 0,004 da 6 y no 5,999...
			return math.max(math.floor(Formulas.shinyChance(data) / Formulas.BASE_SHINY_CHANCE * 100 + 0.5) / 100, 1)
		end,
		text = function(goal) return goal == 1 and "Consigue un mineral brillante" or "Consigue " .. goal .. " minerales brillantes" end },
	{ kind = "mechanic", goals = { 1, 2, 4 },
		scale = function(data) return Fields[math.clamp(data.zones, 1, #Fields)].missions[3].goal end,
		text = function(goal, data) return Fields[math.clamp(data.zones, 1, #Fields)].missions[3].text .. " (" .. goal .. ")" end },
	{ kind = "enemies", goals = { 3, 8, 15 }, eligible = function(data) return Combate.ON and (data.enemiesBeaten or 0) > 0 end, -- en pausa no se podría hacer
		text = function(goal) return "Derrota " .. goal .. " enemigos" end },
	{ kind = "megaveta", goals = { 1, 2, false }, text = function(goal) return goal == 1 and "Ayuda a romper una Megaveta" or "Ayuda a romper " .. goal .. " Megavetas" end },
}

local function goalOf(def, tier, data)
	return math.max(math.floor(def.goals[tier] * (def.scale and def.scale(data) or 1)), 1)
end

-- Una misión sin acabar cuando empieza otra era (relevo de La Estirpe): sus monedas eran una parte del taladro de entonces
-- (208 millones con el taladro 1; josemi, 25-12) y pasan a ser las de ahora, nunca más. La meta que va con tu zona o tu
-- suerte baja si ahora sería menor, con la misma parte hecha: «Gana 400 millones vendiendo» ya no se podía acabar.
function Enganche.missionNewEra(data, mission, tier)
	local reward = mission.reward
	if Enganche.MISSION_REWARDS[tier] and type(reward) == "table" and type(reward.coins) == "number" then
		reward.coins = math.min(reward.coins, Enganche.resolve(data, Enganche.MISSION_REWARDS[tier]).coins)
	end
	for _, def in Enganche.MISSIONS do
		if def.kind == mission.kind and def.scale and def.goals[tier] and (tonumber(mission.goal) or 0) > 0 then
			local goal = math.min(goalOf(def, tier, data), mission.goal)
			local progress = math.floor((tonumber(mission.progress) or 0) / mission.goal * goal + 1e-6)
			mission.goal, mission.progress, mission.text = goal, math.min(progress, goal - 1), def.text(goal, data)
		end
	end
end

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
				local goal = goalOf(def, tier, data)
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
	-- El depósito lleno = un cuarto del taladro siguiente. Con 0,5 el tope solo se alcanzaba hasta
	-- el taladro 6 (los primeros días daban el 50 % y los últimos el 27 %); con 0,25 se llena en
	-- 3 a 8 h en todos los perfiles de tools/economia/robots.py y vale lo mismo en todo el juego.
	TANK = 0.25,
	TANK_ANTES = 0.5,    -- tope con el que se guardaron los depósitos anteriores: se respeta
}
-- Lo que pagan los robots: RobotWork.rate (4 minerales por roca y 2 s de paseo entre rocas, como
-- antes aquí). El jugador saca 3,586 de media (Config/Drops).

-- Monedas por segundo, de media, de los robots que se quedan en la mina.
function Enganche.mineRate(data)
	-- Desde el 19-12-2026 los robots trabajan en las minas de cada zona (Shared.RobotWork): la cuenta
	-- es la misma de antes, pero por mina. Se pide aquí dentro para no hacer un ciclo de require.
	local RobotWork = require(script.Parent.Parent.RobotWork)
	return (RobotWork.total(data)) * Formulas.coinMultiplier(data)
end

-- Tope en monedas. promised = parte del taladro que ya se prometió a lo guardado (premios.tope):
-- si el tope baja, lo que ya había se cobra con el tope de entonces. Se calcula siempre sobre el
-- taladro siguiente de AHORA, así que tras un relevo vuelve a ser pequeño.
function Enganche.tank(data, promised)
	local share = math.max(Enganche.OFFLINE.TANK, tonumber(promised) or 0)
	return math.floor(Enganche.nextDrillPrice(data) * share)
end

-- Suma coins a un depósito con stored monedas guardadas bajo el tope promised.
-- Devuelve las monedas guardadas y el tope que les corresponde. Nunca quita lo que ya había
-- (salvo el exceso tras un relevo), y lo nuevo solo llena hasta el tope actual.
function Enganche.fillTank(data, stored, promised, coins)
	local kept = math.min(stored, Enganche.tank(data, promised))
	local now = Enganche.tank(data)
	local total = math.max(kept, math.min(kept + coins, now))
	if total > now then
		return total, promised
	end
	return total, Enganche.OFFLINE.TANK
end

-- Monedas y segundos que cuentan por una ausencia (sin sumar lo que ya hubiera).
function Enganche.offline(data, away)
	if away < Enganche.OFFLINE.MIN_SECONDS or not Enganche.ready(data) then
		return 0, 0
	end
	local seconds = math.min(away, Enganche.OFFLINE.MAX_SECONDS)
	-- El ayudante de la geoda solo produce en la partida abierta. La capacidad
	-- de la caja sí cuenta toda la producción real. El perfil original queda intacto.
	local base=data
	if data.brainbots then
		base=table.clone(data)
		base.brainbots=nil
	end
	return math.floor(Enganche.mineRate(base) * Enganche.OFFLINE.SHARE * seconds), seconds
end

------------------------------------------------------------------ MEGAVETA
Enganche.MEGAVETA = {
	ENABLED = true,
	EVERY = 600,      -- sale a las horas en punto y cada 10 minutos, igual en todos los servidores
	WARN = 45,        -- segundos de aviso
	LIMIT = 150,      -- segundos para romperla
	POSITION = Vector3.new(0, 2, -30), -- en la avenida de la plaza
	SCALE = 3.5,
	-- Se aporta tiempo picando, no fuerza ni cadencia (cuentas en server/Services/EventoCoop).
	SOLO = 50,        -- segundos de pico que pide a una persona sola
	GRUPO = 40,       -- lo mínimo que dura, haya la gente que haya: da tiempo a llegar
	TOQUE = 1,        -- lo más que vale un golpe, en segundos: tocar una vez por segundo ya es picar
	RAIZ = 6,         -- segundos que vale romper una raíz en tu mina
	RAICES = 3,       -- raíces a la vez en una mina, como mucho (una por jugador)
	RAIZ_ESPERA = 4,  -- segundos hasta que brota otra
	MIN_SEGUNDOS = 4, -- menos que esto no es participar
	PREMIO_ENTERO = 30, -- desde aquí se cobra entero
	MIN_SHARE = 0.4,  -- lo mínimo para quien participa
	FAILED_SHARE = 0.5, -- si se acaba el tiempo se cobra la mitad
	COINS = 150,      -- x potencia de tu zona más alta
	TUERCAS = 8, TUERCAS_ZONE = 2,
	ROCK = { -- la roca, con el formato de Config/Fields
		id = "Megaveta", shape = "pillar", ore = "shards", rare = true, hp = 1, value = 0,
		color = Color3.fromRGB(52, 217, 255), stone = Color3.fromRGB(104, 124, 168),
	},
}

return Enganche
