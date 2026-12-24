-- Geodas de las tres regiones. Se conservan las claves internas de los datos anteriores.
local Miners = require(script.Parent.Miners)

local Gacha = {}

-- % de cada rareza con suerte x1. Suman 100.
Gacha.ODDS = { C = 50, PC = 30, R = 14, E = 4.9, L = 1, M = 0.1 }
Gacha.ORDER = { "C", "PC", "R", "E", "L", "M" }
-- La suerte multiplica estas rarezas (y las mutaciones); lo que suben se quita de las comunes.
Gacha.LUCKY = { E = true, L = true, M = true }

-- Garantías: épico o mejor cada 50 tiradas sin ninguno; legendario a las 400 sin ninguno.
Gacha.PITY = { E = 50, L = 400 }

-- Precio = precio del taladro de tu zona más alta dentro de la región x PRICE + PRICE_BASE.
-- Reequilibrado del 17-12-2026: una tirada cuesta más o menos lo que ganas en 2 o 3 minutos
-- en esa zona (antes 30 monedas en la primera: se podían encadenar tiradas sin parar).
-- Las probabilidades (ODDS, PITY) NO se han tocado.
Gacha.PRICE = 0.35
Gacha.PRICE_BASE = 150
Gacha.MULTI = { 1 } -- tiradas de golpe

Gacha.CAPSULES = {
	{ id = 1, name = "Geoda · Superficie", firstZone = 1, lastZone = 4, color = Color3.fromRGB(110, 200, 90) },
	{ id = 2, name = "Geoda · Subsuelo", firstZone = 5, lastZone = 8, color = Color3.fromRGB(170, 110, 255) },
	{ id = 3, name = "Geoda · Alturas", firstZone = 9, lastZone = 12, color = Color3.fromRGB(90, 190, 255) },
}

-- Suerte: se multiplican entre sí. La máquina enseña el desglose.
Gacha.LUCK = {
	dexStep = 0.01,    -- +1 % por cada 10 entradas del Robodéx
}
Gacha.LUCK_CAP = 8 -- por si se juntan todas

Gacha.XP_PER_ROLL = 4
Gacha.DAILY_HOURS = 20 -- cápsula gratis cada 20 horas
Gacha.PLAYTIME_MINUTES = 15 -- y un vale por cada 15 minutos jugados

-- Robodéx: cada DEX_STEP entradas nuevas hay premio.
Gacha.DEX_STEP = 10
function Gacha.dexReward(milestone)
	if milestone % 4 == 0 then
		return { slot = 1, tuercas = 50 * milestone }
	end
	return { tuercas = 40 * milestone, tickets = milestone % 2 == 0 and 2 or 1 }
end

-- Tabla de % reales con una suerte dada. Siempre suma 100.
function Gacha.odds(luck)
	luck = math.clamp(luck or 1, 1, Gacha.LUCK_CAP)
	local odds, lucky = {}, 0
	for key, base in Gacha.ODDS do
		if Gacha.LUCKY[key] then
			odds[key] = base * luck
			lucky += odds[key]
		end
	end
	if lucky > 90 then -- no dejar nunca a cero las normales
		for key in Gacha.LUCKY do
			odds[key] = odds[key] * 90 / lucky
		end
		lucky = 90
	end
	local normal = 0
	for key, base in Gacha.ODDS do
		if not Gacha.LUCKY[key] then
			normal += base
		end
	end
	for key, base in Gacha.ODDS do
		if not Gacha.LUCKY[key] then
			odds[key] = base * (100 - lucky) / normal
		end
	end
	return odds
end

------------------------------------------------------------------ LA TIRADA, EN UNA SOLA CUENTA
-- Estas tres funciones son la ÚNICA definición de lo que puede salir: con ellas sortea el servidor
-- (GachaService.roll), con ellas enseña los % la máquina antes de pagar y con ellas se dibuja la
-- apertura. sinceE / sinceL = tiradas seguidas sin épico / sin legendario ANTES de esta.

-- % de cada rareza en la próxima tirada, garantías incluidas. Segundo valor: garantía que actúa.
-- La garantía sube a lo prometido todo lo que saldría por debajo; lo mejor conserva su %.
function Gacha.finalOdds(luck, sinceE, sinceL)
	local odds, forced = Gacha.odds(luck), nil
	if (sinceL or 0) + 1 >= Gacha.PITY.L then
		forced = "L"
	elseif (sinceE or 0) + 1 >= Gacha.PITY.E then
		forced = "E"
	end
	if forced then
		local below = 0
		for _, key in Gacha.ORDER do
			if key == forced then
				break
			end
			below += odds[key]
			odds[key] = 0
		end
		odds[forced] += below
	end
	return odds, forced
end

-- % de cada mutación (la suerte también las sube): normal, Dorado y Arcoíris suman 100.
function Gacha.mutationOdds(luck)
	luck = math.clamp(luck or 1, 1, Gacha.LUCK_CAP)
	local rainbow = math.min(Miners.MUTATIONS.A.chance * luck, 1)
	local gold = math.min(Miners.MUTATIONS.G.chance * luck, 1 - rainbow)
	return { [""] = (1 - rainbow - gold) * 100, G = gold * 100, A = rainbow * 100 }
end

-- Todo lo que puede salir en la próxima tirada: { id (con mutación), base, rarity, mutation, chance }.
-- Suma 100. Solo entra lo que de verdad puede tocar. Segundo valor: garantía que actúa.
function Gacha.outcomes(capsuleId, luck, sinceE, sinceL)
	local odds, forced = Gacha.finalOdds(luck, sinceE, sinceL)
	local mutations = Gacha.mutationOdds(luck)
	local list = {}
	for _, rarity in Gacha.ORDER do
		local pool = Miners.capsulePool[capsuleId][rarity]
		if pool and odds[rarity] > 0 then
			for _, id in pool do
				for _, mutation in { "", "G", "A" } do
					local chance = odds[rarity] / #pool * mutations[mutation] / 100
					if chance > 0 then
						table.insert(list, {
							id = if mutation == "" then id else Miners.withMutation(id, mutation), base = id, rarity = rarity,
							mutation = if mutation == "" then nil else mutation, chance = chance,
						})
					end
				end
			end
		end
	end
	return list, forced
end

-- Elige uno de la lista con un número de 0 a 100.
function Gacha.pick(list, roll)
	for _, item in list do
		roll -= item.chance
		if roll < 0 then
			return item
		end
	end
	return list[#list]
end

-- % en texto. Nunca pone 0 a algo que puede salir: usa los decimales que haga falta.
function Gacha.percent(value)
	if value <= 0 then
		return "0 %"
	end
	local decimals = 3
	if value < 0.01 then
		decimals = math.min(math.ceil(-math.log10(value)) + 1, 9)
	end
	local text = string.format("%." .. decimals .. "f", value)
	text = text:gsub("0+$", ""):gsub("%.$", "")
	return (text:gsub("%.", ",")) .. " %"
end

function Gacha.capsule(id)
	return Gacha.CAPSULES[id]
end

-- Los dos bonos suman 62 %. El 1 % de combate pasa al minero si no hay candidato.
-- Las garantías originales prevalecen frente a cualquier otro resultado.
local Brainbots = require(script.Parent.Brainbots)
function Gacha.geode(data, region)
	local _, forced = Gacha.finalOdds(1, data.gacha.sinceE, data.gacha.sinceL)
	local pool = {}
	local cap = Gacha.CAPSULES[region]
	if not forced then
		local owned = data.brainbots and data.brainbots.owned or {}
		for _, bot in Brainbots.List do
			if bot.zone >= cap.firstZone and bot.zone <= math.min(data.zones or 1, cap.lastZone) and not owned[bot.id] then
				table.insert(pool, bot.id)
			end
		end
	end
	local battle = #pool > 0 and 1 or 0
	return { speed = forced and 0 or 32, ores = forced and 0 or 30, combat = battle,
		miner = forced and 100 or 38 - battle, pool = pool }
end

return Gacha
