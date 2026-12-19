-- Bloque de la Suerte (docs/minas-interiores/PROPUESTA.md §4 y decisión 3 de josemi, 19-12-2026:
-- «que dé por ejemplo una mejora de más materiales durante 20 minutos; mide tú los premios para que
-- sean justos pero buenos»). Números medidos con tools/economia/partida.py: ver
-- docs/minas-interiores/IMPLEMENTACION.md §3.
--
-- Un cubo arcoíris con «?» que PUEDE salir al romper una roca. Solo se gana jugando: no se vende,
-- no se venden tiradas ni suerte y ningún pase de Robux cambia su probabilidad. La tabla de abajo
-- es la única fuente: el servidor tira con LuckyBlock.odds(data) y el panel enseña esa misma lista,
-- con los porcentajes que suman 100 (nota «Paid Random Items and Odds Disclosure in Practice»).
--
-- data.lucky = { since, opened, owned = { [premio único] = true }, waiting, found = { [premio] = n } }
--   since   = rocas rotas desde el último bloque (seguro a las PITY)
--   waiting = bloques que salieron y no se rompieron (te fuiste): vuelven a salir, nunca se pierden
-- data.boosts = { [tipo] = segundos que quedan }. Solo corren mientras juegas: sin prisas falsas.
local Fields = require(script.Parent.Fields)
local Plantas = require(script.Parent.Plantas)

local LuckyBlock = {}

LuckyBlock.ENABLED = true
-- Probabilidad por roca rota: 1 de cada ONE_IN - PER_FLOOR x (planta - 1), sin bajar de MIN_ONE_IN.
-- 19-12-2026 (josemi: «salen muchísimas y dan bastantes ventajas»): antes 200 / 7 / 100, seguro a
-- las 500 y premios de tiempo que se sumaban hasta 60 minutos. La «Lluvia de minerales» estaba
-- encendida el 23-42 % del tiempo. Los premios son los mismos (+50 % durante 20 minutos, como
-- pidió josemi); lo que baja es cada cuánto sale el bloque y que ya no se acumulan.
LuckyBlock.ONE_IN = 300
LuckyBlock.PER_FLOOR = 10
LuckyBlock.MIN_ONE_IN = 190
LuckyBlock.PITY = 750 -- rocas seguidas sin bloque: la siguiente lo trae
LuckyBlock.HP_RARITY = 4 -- aguanta como el mineral épico de su planta
LuckyBlock.MAX_BOOST = 1200 -- un mismo premio de tiempo se rellena, hasta 20 minutos como mucho
LuckyBlock.COLOR = Color3.fromRGB(255, 200, 60)

-- Premios. weight = partes de 100. rarity = color de la tarjeta (Minerals.RARITY, 1 a 5).
--   coins   : monedas = potencia de la planta x power (un jugador medio gana unas 100 x potencia
--             por minuto en su planta: 150 es minuto y medio)
--   boost   : kind = ores (más minerales al picar), speed (más golpes por segundo) o robots (tus
--             robots guardan el doble en la Caja Fuerte); mult = lo que suma; seconds = duración
--   nuts    : tuercas y vales de cápsula
--   prism   : mineral prismático de la planta, a la mochila sin ocupar sitio; vale value x su legendario
--   skin    : broca de arcoíris de la región (única)       drill : Taladro Prisma (único, +10 % de potencia)
-- Los únicos que ya tienes pasan su parte al mineral prismático (la tabla que ves se actualiza).
LuckyBlock.PRIZES = {
	{ id = "Monedas", name = "Saco de monedas", rarity = 1, weight = 35, kind = "coins", power = 150, icon = "coin" },
	{ id = "Minerales", name = "Lluvia de minerales", rarity = 2, weight = 22, kind = "boost", boost = "ores", mult = 0.5, seconds = 1200, icon = "ore",
		text = "+50 % de minerales al picar durante 20 minutos" },
	{ id = "Turbo", name = "Taladro turbo", rarity = 2, weight = 15, kind = "boost", boost = "speed", mult = 0.5, seconds = 600, icon = "speed",
		text = "+50 % de golpes por segundo durante 10 minutos" },
	{ id = "Robots", name = "Robots a tope", rarity = 3, weight = 12, kind = "boost", boost = "robots", mult = 1, seconds = 1200, icon = "robot",
		text = "Tus robots guardan el doble en la Caja Fuerte durante 20 minutos" },
	{ id = "Tuercas", name = "Tuercas y vale", rarity = 3, weight = 8, kind = "nuts", tuercas = 25, tickets = 1, icon = "nut",
		text = "25 tuercas y 1 vale de cápsula" },
	{ id = "Prisma", name = "Mineral prismático", rarity = 4, weight = 6, kind = "prism", value = 10, icon = "gem",
		text = "Vale 10 veces el legendario de la planta" },
	{ id = "Broca", name = "Broca arcoíris", rarity = 5, weight = 1.5, kind = "skin", unique = true, icon = "drill",
		text = "Aspecto de broca exclusivo de esta región" },
	{ id = "TaladroPrisma", name = "Taladro Prisma", rarity = 5, weight = 0.5, kind = "drill", unique = true, power = 0.10, icon = "drill",
		text = "+10 % de potencia para siempre (también tras renacer)" },
}
LuckyBlock.byId = {}
for _, prize in LuckyBlock.PRIZES do
	LuckyBlock.byId[prize.id] = prize
end

-- Nombres de los premios de tiempo, para el HUD.
LuckyBlock.BOOSTS = {
	ores = { name = "Lluvia de minerales", short = "+50 % minerales", icon = "ore" },
	speed = { name = "Taladro turbo", short = "+50 % golpes", icon = "speed" },
	robots = { name = "Robots a tope", short = "Robots x2", icon = "robot" },
}

-- Aspecto de broca de cada región (Config/Skins los lista con lucky = true).
LuckyBlock.SKIN_OF_REGION = { "PrismaBosque", "PrismaValle", "PrismaTormenta" }

function LuckyBlock.state(data)
	local s = data.lucky
	if type(s) ~= "table" then
		s = {}
		data.lucky = s
	end
	for key, value in { since = 0, opened = 0, waiting = 0 } do
		if type(s[key]) ~= "number" or s[key] ~= s[key] or s[key] < 0 then
			s[key] = value
		end
	end
	if type(s.owned) ~= "table" then
		s.owned = {}
	end
	if type(s.found) ~= "table" then
		s.found = {}
	end
	return s
end

local function regionOf(floor)
	return math.clamp(Plantas.regionOf(floor), 1, #LuckyBlock.SKIN_OF_REGION)
end
LuckyBlock.regionOf = regionOf

-- ¿Ya tiene este premio único? (la broca es una por región)
function LuckyBlock.ownsUnique(data, prize, floor)
	local owned = type(data.lucky) == "table" and type(data.lucky.owned) == "table" and data.lucky.owned or {}
	if prize.kind == "skin" then
		return owned[LuckyBlock.SKIN_OF_REGION[regionOf(floor)]] == true
	end
	return owned[prize.id] == true
end

-- Tabla que se enseña y con la que se tira: { { prize, chance } } con chance de 0 a 1, suma 1.
-- floor = planta donde sale (cambia qué broca toca).
function LuckyBlock.odds(data, floor)
	floor = math.clamp(tonumber(floor) or 1, 1, #Fields)
	local list, total, moved = {}, 0, 0
	for _, prize in LuckyBlock.PRIZES do
		total += prize.weight
		if prize.unique and LuckyBlock.ownsUnique(data, prize, floor) then
			moved += prize.weight
		end
	end
	for _, prize in LuckyBlock.PRIZES do
		local weight = prize.weight
		if prize.unique and LuckyBlock.ownsUnique(data, prize, floor) then
			weight = 0
		elseif prize.kind == "prism" then
			weight += moved
		end
		if weight > 0 then
			table.insert(list, { prize = prize, chance = weight / total })
		end
	end
	return list
end

-- Tira un premio. roll = número de 0 a 1 que da el servidor.
function LuckyBlock.pick(odds, roll)
	local acc = 0
	for _, row in odds do
		acc += row.chance
		if roll < acc then
			return row.prize
		end
	end
	return odds[#odds].prize
end

-- 1 de cada cuántas rocas sale en esta planta, con la mejora Olfato de la suerte.
-- luckyMult = Rebirth.mult(data, "Lucky") (1 = sin mejora); se pasa para no depender de Rebirth.
function LuckyBlock.oneIn(floor, luckyMult)
	floor = math.clamp(tonumber(floor) or 1, 1, #Fields)
	local base = math.max(LuckyBlock.ONE_IN - LuckyBlock.PER_FLOOR * (floor - 1), LuckyBlock.MIN_ONE_IN)
	return base / math.max(tonumber(luckyMult) or 1, 1)
end

-- Multiplicador de un premio de tiempo activo (1 = ninguno).
function LuckyBlock.boost(data, kind)
	local boosts = type(data) == "table" and data.boosts
	local left = type(boosts) == "table" and tonumber(boosts[kind]) or 0
	if left and left > 0 then
		for _, prize in LuckyBlock.PRIZES do
			if prize.kind == "boost" and prize.boost == kind then
				return 1 + prize.mult
			end
		end
	end
	return 1
end

-- Monedas (antes del multiplicador) del saco y valor del mineral prismático en una planta.
function LuckyBlock.coins(prize, floor)
	return Fields[math.clamp(floor, 1, #Fields)].requiredPower * prize.power
end

function LuckyBlock.prismValue(floor)
	local field = Fields[math.clamp(floor, 1, #Fields)]
	return field.rocks[5].value * LuckyBlock.byId.Prisma.value
end

-- Vida del bloque en una planta.
function LuckyBlock.hp(floor)
	return Fields[math.clamp(floor, 1, #Fields)].rocks[LuckyBlock.HP_RARITY].hp
end

return LuckyBlock
