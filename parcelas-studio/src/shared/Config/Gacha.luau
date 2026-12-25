-- Geodas de las tres colecciones. De cada geoda sale SIEMPRE un robot minero o, muy de vez en cuando, un
-- meca de combate (Config/GeodaMecas). Solo se paga con monedas ganadas jugando o con vales del juego.
-- Se conservan las claves internas de los datos anteriores.
local Miners = require(script.Parent.Miners)
local GeodaMecas = require(script.Parent.GeodaMecas)

local Gacha = {}

-- % de cada rareza con suerte x1. Suman 100.
Gacha.ODDS = { C = 50, PC = 30, R = 14, E = 4.9, L = 1, M = 0.1 }
Gacha.ORDER = { "C", "PC", "R", "E", "L", "M" }
-- La suerte multiplica estas rarezas (y las mutaciones); lo que suben se quita de las comunes.
Gacha.LUCKY = { E = true, L = true, M = true }

-- Garantías de robot: épico o mejor a los 50 ROBOTS sin ninguno; legendario a los 400. Los mecas no cuentan.
Gacha.PITY = { E = 50, L = 400 }

-- PRECIO por la zona más alta que has abierto (data.zones, 1 a 12): el mismo para las tres colecciones y para
-- todo el mundo. No mira el saldo ni las horas de nadie. Son de 4 a 6 minutos de ventas de un jugador medio en
-- esa zona (Codex, 25-12: 1.728 recorridos, 134.784 rocas y 9.414 ventas simuladas).
Gacha.PRECIOS = { 420, 4000, 11500, 32000, 90000, 255000, 700000, 1800000, 5000000, 14000000, 40000000, 110000000 }
function Gacha.precio(etapa)
	return Gacha.PRECIOS[math.clamp(math.floor(tonumber(etapa) or 1), 1, #Gacha.PRECIOS)]
end
Gacha.MULTI = { 1 } -- geodas de golpe

-- MECA DE COMBATE: % por geoda mientras quede alguno por conseguir en esa colección, y seguro como mucho al intento
-- MECA_SEGURO. Intento = geoda en la que podía salir un meca. La geoda reservada para una garantía de robot no es un
-- intento: en total pueden ser más de MECA_SEGURO geodas.
Gacha.MECA = 1
Gacha.MECA_SEGURO = 50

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
-- INTERRUPTOR DE LOS VALES SIN PICAR. 0 = no hay: los vales se ganan con actividad (encargos, premios, colección y
-- sucesos). Con 15 y 20 vuelve lo de antes: 4 geodas por hora conectado y una al día. Están a 0 por el punto 13 de
-- CODEX-CONTROL-0530 (con 15, bastaban 12 h 30 min sin picar para 50 geodas, o sea un meca seguro). Lo decide josemi.
-- Los vales que ya tenga cada uno se conservan siempre.
Gacha.VALE_CADA_MINUTOS = 0 -- un vale por cada tantos minutos conectado
Gacha.VALE_DIARIO_HORAS = 0 -- un vale de regalo cada tantas horas; llega solo, sin pedirlo

-- Robodéx: cada DEX_STEP entradas nuevas hay premio.
Gacha.DEX_STEP = 10
function Gacha.dexReward(milestone)
	if milestone % 4 == 0 then
		return { slot = 1, tuercas = 50 * milestone }
	end
	return { tuercas = 40 * milestone, tickets = milestone % 2 == 0 and 2 or 1 }
end

-- Huecos de robot que ha ganado con el Robodéx: los de los premios ya cobrados (data.dexClaimed) y ninguno más. Son para
-- siempre: el relevo de era los conserva, y a quien los perdió antes de esto se le devuelven al entrar (josemi, 25-12).
function Gacha.dexSlots(data): number
	local slots = 0
	for milestone = 1, data.dexClaimed or 0 do
		slots += Gacha.dexReward(milestone).slot or 0
	end
	return slots
end

-- Cobra en data los premios del Robodéx que le falten y devuelve los textos para contárselo. Se llama en el mismo
-- paso en que se apunta el robot nuevo, para que se guarde todo junto. Repetirla no da nada dos veces.
function Gacha.cobrarDex(data)
	local entradas, textos = 0, {}
	for _ in data.dex do
		entradas += 1
	end
	while (data.dexClaimed or 0) < math.floor(entradas / Gacha.DEX_STEP) do
		data.dexClaimed = (data.dexClaimed or 0) + 1
		local premio, partes = Gacha.dexReward(data.dexClaimed), {}
		if premio.tuercas then
			data.tuercas += premio.tuercas
			table.insert(partes, premio.tuercas .. " tuercas")
		end
		if premio.tickets then
			data.tickets += premio.tickets
			table.insert(partes, premio.tickets .. (if premio.tickets == 1 then " vale de geoda" else " vales de geoda"))
		end
		if premio.slot then
			data.questSlots += premio.slot
			table.insert(partes, "+1 hueco de robot")
		end
		table.insert(textos, string.format("Robodéx: %d robots. Premio: %s y +1 %% de suerte", data.dexClaimed * Gacha.DEX_STEP, table.concat(partes, ", ")))
	end
	return textos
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

-- Lo que puede salir en la PRÓXIMA geoda de una colección, con las garantías ya aplicadas. Con esto sortea el
-- servidor y con esto pinta los % el panel: no hay otra cuenta en ningún sitio.
--   miner + meca = 100. odds = % real de cada rareza de robot en esta geoda (suman miner).
--   Si toca una garantía de robot (épico o legendario) sale el robot, y el contador del meca espera sin
--   perderse; si toca la del meca, sale el meca y esperan los contadores de los robots.
function Gacha.geode(data, coleccion, luck)
	local odds, forced = Gacha.finalOdds(luck or 1, data.gacha.sinceE, data.gacha.sinceL)
	local mecas, total = GeodaMecas.quedan(data, coleccion)
	local seguidas = math.max(0, tonumber(type(data.geodas) == "table" and data.geodas.sinMeca) or 0)
	local elegible = not forced and #mecas > 0
	local seguro = elegible and seguidas + 1 >= Gacha.MECA_SEGURO
	local meca = if seguro then 100 elseif elegible then Gacha.MECA else 0
	local miner = 100 - meca
	for key, chance in odds do
		odds[key] = chance * miner / 100
	end
	return {
		miner = miner, meca = meca, odds = odds, forced = forced, elegible = elegible, seguro = seguro,
		mecas = mecas, total = total, propios = total - #mecas, -- los que quedan por salir, cuántos hay y cuántos tienes
		faltan = math.max(1, Gacha.MECA_SEGURO - seguidas), -- INTENTOS que faltan, como mucho, para el meca seguro
	}
end

return Gacha
