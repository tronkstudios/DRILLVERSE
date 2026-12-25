-- Misiones: tablones de encargos por niveles, personajes con su cadena, Chispa y cajas.
--
-- Tipos de misión (kind) y qué cuentan:
--   break     rocas que rompes tú (zone = solo en esa zona)       ore    rocas de ese mineral
--   mechanic  acciones de la mecánica de la zona                  shiny  minerales brillantes
--   sell      monedas ganadas vendiendo                           mine   rocas que rompen tus robots en tu mina
--   enemies   enemigos derrotados
--   De estado (se miran, no se cuentan): drill (taladro n), zone (zonas abiertas),
--   robots (robots que tienes), mineLevel (nivel de mina), album (raros del álbum).
-- Premios (reward): coins = n x potencia de la zona del personaje, tuercas, robot = id,
--   crate = id de caja, slot = huecos de robot.
-- auto = true: el premio se cobra solo al cumplirla y la siguiente empieza en el acto
--   (introducción: no hay que volver a la plaza y no se pierde lo que hagas mientras).
local Fields = require(script.Parent.Fields)

local Quests = {}

-- «Abre el Bosque de Setas»: el nombre de la zona con su artículo, para dar la orden.
local ARTICULO = { "la", "el", "la", "la", "la", "la", "la", "el", "el", "las", "la", "la" }
function Quests.abreZona(id)
	return "Abre " .. (ARTICULO[id] or "la") .. " " .. Fields[id].name
end
-- «Viaja al Bosque de Setas», «Viaja a la Playa de Coral».
function Quests.viajaZona(id)
	local art = ARTICULO[id] or "la"
	return "Viaja " .. (if art == "el" then "al" else "a " .. art) .. " " .. Fields[id].name
end

------------------------------------------------------------------ CAJAS
Quests.CRATES = {
	Chatarra   = { name = "Caja de Chatarra",   region = 1, color = Color3.fromRGB(200, 120, 70),  odds = { C = 55, R = 35, E = 10 } },
	Engranajes = { name = "Caja de Engranajes", region = 2, color = Color3.fromRGB(150, 160, 190), odds = { C = 35, R = 45, E = 17, L = 3 } },
	Estelar    = { name = "Caja Estelar",       region = 3, color = Color3.fromRGB(120, 90, 255),  odds = { R = 50, E = 38, L = 11, M = 1 } },
}
Quests.REGION_CRATE = { "Chatarra", "Engranajes", "Estelar" }

------------------------------------------------------------------ TABLONES
-- Los 3 encargos de cada zona son siempre los de Fields[zona].missions. Nivel n:
--   meta   = meta base x GOAL_GROWTH^(n-1), y al menos una más que la del nivel anterior
--   premio = precio del taladro siguiente al de la zona x REWARD_PCT x REWARD_GROWTH^(n-1) monedas + TUERCAS x n
-- Cada CRATE_EVERY niveles de un mismo encargo, una caja de su región.
-- El nivel 1 de los tres abre la zona siguiente.
--
-- REEQUILIBRADO (19-12-2026, tools/economia/partida.py con el código real): con metas x1,5 y
-- premios x1,3 por nivel, los tablones daban el 55-76 % de todas las monedas (vender, el 19-24 %)
-- y en las últimas zonas un taladro llegaba antes que el anterior (de 30 a 23 min). Ahora el premio
-- de cada nivel es el mismo (nunca baja) y la meta crece x2,5: los tablones dan el 31-51 % y el
-- tiempo de un taladro al siguiente siempre crece. El nivel 1 (abre zona) paga lo mismo que antes.
-- Caja cada 2 niveles (antes 3) para que sigan llegando robots con menos niveles.
Quests.BOARD = { GOAL_GROWTH = 2.5, REWARD_PCT = 0.06, REWARD_GROWTH = 1.0, TUERCAS = 5, CRATE_EVERY = 2 }

------------------------------------------------------------------ CHISPA (sin fin)
-- Desde que abres la zona 3. Cada misión sale al azar de estas, con tu zona más alta.
Quests.CHISPA = {
	unlockZone = 3,
	crateEvery = 4,
	templates = {
		{ kind = "break", goal = 60, text = "Rompe %d rocas en %s" },
		{ kind = "ore", goal = 12, text = "Consigue %d de %s" },
		{ kind = "mine", goal = 80, text = "Que tus robots rompan %d rocas en tu mina" },
		{ kind = "shiny", goal = 6, text = "Consigue %d minerales brillantes" },
		{ kind = "sell", goal = 900, text = "Gana %s monedas vendiendo" }, -- goal x potencia de la zona
	},
	reward = { tuercas = 15, tuercasPerZone = 5, coins = 200 },
}

------------------------------------------------------------------ PERSONAJES
local function q(kind, goal, text, reward, extra)
	local quest = { kind = kind, goal = goal, text = text, reward = reward }
	for k, v in extra or {} do
		quest[k] = v
	end
	return quest
end

local NPCS = {}
Quests.GUIDE_NPC = "Bujia" -- su cadena empieza sola al entrar (no hace falta hablar con ella)

-- Jefa Bujía: la historia principal, en la plaza. Va guiando el juego de principio a fin.
table.insert(NPCS, {
	id = "Bujia", name = "Jefa Bujía", place = "plaza", color = Color3.fromRGB(255, 140, 40),
	hello = "¡Te doy la bienvenida a Drillverse! Aquí cada roca esconde algo. Ayúdame y te doy robots.",
	chain = {
		q("break", 5, "Rompe 5 rocas", { robot = "Minibot", tuercas = 10 }, { auto = true }),
		-- sell cuenta monedas. Basta una venta con valor, incluso si solo salió Piedra.
		q("sell", 1, "Vende tus minerales en el puesto verde", { coins = 60 }, { auto = true }),
		q("drill", 2, "Compra el Taladro de mano", { crate = "Chatarra" }, { auto = true }),
		q("zone", 2, "Abre el Bosque de Setas", { slot = 1 }),
		q("robots", 3, "Ten 3 robots", { tuercas = 30 }),
		q("zone", 3, "Abre la Playa de Coral", { crate = "Chatarra" }),
		q("mineLevel", 3, "Sube tu mina al nivel 3", { tuercas = 50 }),
		q("zone", 5, "Abre la Cueva de Cristal", { crate = "Engranajes" }),
		q("zone", 7, "Abre la Gruta Helada", { crate = "Engranajes", tuercas = 80 }),
		q("zone", 9, "Abre el Desierto de Ruinas", { crate = "Estelar" }),
		q("zone", 11, "Abre la Chatarrería de Robots", { crate = "Estelar", tuercas = 150 }),
		q("zone", 12, "Llega a la Cumbre de la Tormenta", { crate = "Estelar", tuercas = 250 }),
	},
})

-- Modo parcelas (Config/Parcelas, josemi 19-12): Bujía solo enseña lo básico, y todo se cobra solo.
-- Pica, vende, mejora el taladro y hazte un robot; después, abrir parcelas con potencia. Sin robot
-- regalado al principio: el robot es lo que te compras con lo que farmeas. Las recompensas son las de
-- antes (lo de la mina privada y el regalo del Minibot se quitan); las revisa el hilo de balance.
if require(script.Parent.Parcelas).ON then
	local bujia = NPCS[#NPCS]
	bujia.hello = "¡Hola! Pica, vende y mejora. ¡Y hazte un robot!"
	bujia.chain = {
		q("break", 5, "Pica 5 rocas", { tuercas = 10 }, { auto = true }),
		q("sell", 1, "Vende en el puesto verde", { coins = 60 }, { auto = true }),
		q("drill", 2, "Compra el Taladro de mano", { tuercas = 20 }, { auto = true }),
		q("robots", 1, "Hazte un robot", { tuercas = 30 }, { auto = true }),
		q("zone", 3, "Abre la Playa de Coral", { crate = "Chatarra" }, { auto = true }),
		q("zone", 5, "Abre la Cueva de Cristal", { crate = "Engranajes" }, { auto = true }),
		q("zone", 7, "Abre la Gruta Helada", { crate = "Engranajes", tuercas = 80 }, { auto = true }),
		q("zone", 9, "Abre el Desierto de Ruinas", { crate = "Estelar" }, { auto = true }),
		q("zone", 11, "Abre la Chatarrería de Robots", { crate = "Estelar", tuercas = 150 }, { auto = true }),
		q("zone", 12, "Llega a la Cumbre de la Tormenta", { crate = "Estelar", tuercas = 250 }, { auto = true }),
	}
end

-- Personaje de cada zona: nombre, color, saludo y los robots que da.
local ZONE_NPCS = {
	{ id = "Azadon",   name = "Abuelo Azadón",   color = Color3.fromRGB(120, 170, 70),  rare = "Topo",        epic = "Espantabot",    hello = "Esta pradera la he picado yo entera, piedra a piedra." },
	{ id = "Trufa",    name = "Doña Trufa",      color = Color3.fromRGB(230, 80, 100),  rare = "Esporatron",  epic = "Micelia",       hello = "Cuidado con las esporas, que donde caen brota piedra." },
	{ id = "Percebe",  name = "Capitán Percebe", color = Color3.fromRGB(50, 170, 220),  rare = "Buzo",        epic = "Pulpotron",     hello = "¡Ah del taladro! La marea trae perlas, y yo las quiero." },
	{ id = "Barreno",  name = "Barreno",         color = Color3.fromRGB(240, 120, 40),  rare = "Excavadora",  epic = "Dinamitero",    hello = "Aquí se pica con cabeza... y con un poco de dinamita.", legendary = "Golem" },
	{ id = "Lumi",     name = "Lumi",            color = Color3.fromRGB(190, 110, 255), rare = "Geodron",     epic = "LaserAmatista", hello = "Los cristales cantan si les das en el punto justo." },
	{ id = "Candil",   name = "Tío Candil",      color = Color3.fromRGB(255, 180, 60),  rare = "Farolillo",   epic = "TopoJefe",      hello = "Esa vagoneta lleva años dando vueltas sola. Ni preguntes." },
	{ id = "Nilo",     name = "Nilo",            color = Color3.fromRGB(80, 170, 250),  rare = "Quitanieves", epic = "Yeti",          hello = "Brrr. Lo bueno de esta cueva está debajo del hielo." },
	{ id = "Fragua",   name = "Fragua",          color = Color3.fromRGB(255, 90, 30),   rare = "Termobot",    epic = "Forjador",      hello = "Con este calor se forjan los mejores robots.", legendary = "Dragon" },
	{ id = "Duna",     name = "Arqueóloga Duna", color = Color3.fromRGB(226, 160, 50),  rare = "Momitron",    epic = "Esfinge",       hello = "Estas ruinas eran una mina. ¡Una mina de faraones!" },
	{ id = "Brisa",    name = "Pilota Brisa",    color = Color3.fromRGB(255, 130, 200), rare = "Colibri",     epic = "Ballena",       hello = "Desde aquí arriba se ve todo Drillverse. ¿A que sí?" },
	{ id = "Chatarron", name = "Chatarrón",      color = Color3.fromRGB(90, 220, 110),  rare = "Recicladora", epic = "MechaChatarra", hello = "Todo lo que ves aquí era un robot. Y lo volverá a ser." },
	{ id = "Voltio",   name = "Voltio",          color = Color3.fromRGB(255, 230, 70),  rare = "Nubetron",    epic = "Titan",         hello = "Cada rayo que cae deja energía para picar.", legendary = "Coloso" },
}
local EXTRA_SLOT = { [3] = true, [6] = true, [9] = true } -- +1 hueco al acabar el camino

for zoneId, info in ZONE_NPCS do
	local field = Fields[zoneId]
	local base = field.missions
	local oreQuest = base[2].ore
	local rare = field.rocks[5].id
	local region = Quests.REGION_CRATE[field.region]
	local npc = {
		id = info.id, name = info.name, place = zoneId, color = info.color, hello = info.hello,
		chain = {
			-- Camino: se hace al llegar.
			q("break", math.ceil(base[1].goal * 1.6), "Rompe %d rocas en " .. field.name, { coins = 400, tuercas = 10 }, { zone = zoneId }),
			q("ore", math.ceil(base[2].goal * 1.5), "Consigue %d " .. oreQuest, { crate = region }, { ore = oreQuest }),
			q("mechanic", math.ceil(base[3].goal * 2), base[3].text .. " (%d)", { robot = info.rare, slot = EXTRA_SLOT[zoneId] and 1 or nil }, { zone = zoneId }),
			-- Maestría: se abre cuando ya tienes dos zonas más.
			q("break", base[1].goal * 8, "Rompe %d rocas en " .. field.name, { crate = region, tuercas = 40 }, { zone = zoneId, mastery = true }),
			q("ore", 3 + math.floor(zoneId / 2), "Consigue %d " .. rare, { robot = info.epic, tuercas = 60 }, { ore = rare, mastery = true }),
		},
	}
	if info.legendary then -- la cadena de la última zona de cada región remata con un legendario
		npc.chain[5].reward.robot2 = info.legendary
	end
	table.insert(NPCS, npc)
end

-- Chispa: misiones sin fin en la plaza (ver Quests.CHISPA).
table.insert(NPCS, {
	id = "Chispa", name = "Chispa", place = "plaza", color = Color3.fromRGB(90, 230, 255), repeatable = true,
	hello = "¿Te aburres? ¡Yo nunca! Toma, siempre tengo algo que hacer.",
})

Quests.MASTERY_GAP = 2 -- las de maestría se abren al tener zona del personaje + 2
-- Zona que abre la maestría de un personaje. Sin tope, las de las zonas 11 y 12 pedían las zonas
-- 13 y 14, que no existen: no se abrían nunca (el Coloso no se podía ganar) y hablar con ellos
-- después del camino daba un error. Las dos últimas se abren con la zona 12.
function Quests.masteryZone(npc)
	return math.min(npc.place + Quests.MASTERY_GAP, #Fields)
end
Quests.NPCS = NPCS
Quests.byId = {}
for _, npc in NPCS do
	Quests.byId[npc.id] = npc
end

-- Míticos: se dan solos al cumplir esto.
Quests.MYTHICS = {
	{ robot = "Nucleo", text = "Completa el álbum de raros" },
	{ robot = "Viviente", text = "Completa los encargos de las 12 zonas" }, -- o las cadenas de sus personajes
}

return Quests
