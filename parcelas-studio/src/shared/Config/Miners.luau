-- Robots mineros. Hay dos familias:
--   * Robots de zona: tres por zona (común, raro y épico). Desde el 19-12-2026 los tres se compran
--     con monedas cuando abres su zona (antes solo el común; josemi: «no salen robots para comprar»).
--     Las misiones y las cajas los siguen regalando.
--   * Robotillos de cápsula (currency = "gacha"): salen de las máquinas de cápsulas
--     (ver Config/Gacha). 15 por cápsula: 4 comunes, 4 poco comunes, 3 raros, 2 épicos,
--     1 legendario y 1 mítico.
-- Su potencia sigue a tu zona más alta, así nunca se quedan viejos:
--   potencia = potencia de tu zona más alta x rareza x función x mutación x (1 + 0,1 x nivel)
-- Hasta el nivel 10 (MAX_LEVEL). En la tienda de robots se suben con MONEDAS (RobotWork.upgradeCost); en el
-- inventario siguen pudiéndose subir con tuercas (Formulas.minerUpgradeCost). Quien ya pasaba de 10 lo conserva.
--
-- zone   = zona de la que es el robot (paleta, tienda y especialidad)
-- rarity = C común, PC poco común, R raro, E épico, L legendario, M mítico
-- role   = picador, acarreador, buscador, mecanico, especialista, guardian
-- currency: "coins" = la tienda lo vende cuando abres su zona (precio según su rareza);
--           "quest" = solo misiones y cajas (legendarios y míticos); "gacha" = cápsulas;
--           "robux" = producto de desarrollador.
-- interval = segundos entre golpes. El modelo está en RobotModels.
--
-- Mutaciones: cualquier robot puede salir Dorado o Arcoíris. Se guardan como un robot
-- aparte con el id "Robot+G" o "Robot+A"; Miners.byId los entiende solo.
local Miners = {}

Miners.MAX_LEVEL = 10 -- con monedas y con tuercas
Miners.LEVEL_BONUS = 0.1     -- +10 % de potencia por nivel
Miners.GRADE = 0.03          -- los de cada parcela ganan (y cuestan) un 3 % más que los de la anterior
Miners.UPGRADE_BASE = 20     -- tuercas del nivel 1; el nivel n cuesta 20 x n^1,6
Miners.UPGRADE_POWER = 1.6
-- 25-12-2026 (josemi: «el sistema de los robotitos habrá que verlo y mejorarlo»): el común tardaba de 20 a 40
-- min en pagarse, el raro más de una hora y el épico de dos a tres; en la simulación de partidas enteras,
-- quien solo compra lo que compensa no compraba ninguno. Ahora cada uno gana siempre lo suyo (RARITY.mine,
-- RobotWork) y se paga en 11 a 20 min; en la primera parcela, en 4 a 8. Medido con pruebas/economia/recorrido.mjs:
-- el jugador medio pasa de 8,5 a 7,6 h hasta el taladro 14 y sus robots, del 14 al 30 % de lo que gana.
Miners.SHOP_POWER = 22 -- monedas por punto de potencia de tu parcela más alta
Miners.SHOP_FIRST = 2 -- en la primera parcela, el doble (allí ganan RobotWork.PRIMERA veces más)
Miners.SHOP_PRICE = 0.5      -- precio en tienda = precio del taladro de su zona x 0,5 + SHOP_BASE
Miners.SHOP_BASE = 40        -- el Minibot (zona 1) sigue a 40: es la primera compra de robots
-- Mejorar con monedas en la tienda (RobotWork.upgradeCost): un 15 % de lo que vale un robot de esa
-- rareza en tu zona más alta (y da siempre un 10 % más), y un 40 % más caro cada nivel.
Miners.UPGRADE_COINS = 0.15
Miners.UPGRADE_COINS_GROWTH = 1.4

Miners.RARITY_ORDER = { "C", "PC", "R", "E", "L", "M" }
-- price = cuántas veces el precio del común de su zona cuesta (tienda y mejoras con monedas).
-- mine  = monedas por minuto que gana en la mina por cada punto de potencia de esa parcela (RobotWork).
Miners.RARITY = {
	C  = { name = "Común",      mult = 0.04,  color = Color3.fromRGB(190, 196, 206), order = 1, scrap = 10, price = 1, mine = 1.8 },
	PC = { name = "Poco común", mult = 0.056, color = Color3.fromRGB(110, 210, 120), order = 2, scrap = 15, price = 1.4, mine = 2.1 },
	R  = { name = "Raro",       mult = 0.08,  color = Color3.fromRGB(70, 160, 255),  order = 3, scrap = 20, price = 2, mine = 2.6 },
	E  = { name = "Épico",      mult = 0.12,  color = Color3.fromRGB(190, 90, 255),  order = 4, scrap = 35, price = 3, mine = 3.3 },
	L  = { name = "Legendario", mult = 0.20,  color = Color3.fromRGB(255, 180, 40),  order = 5, scrap = 80, price = 6, mine = 3.8 },
	M  = { name = "Mítico",     mult = 0.40,  color = Color3.fromRGB(255, 70, 120),  order = 6, scrap = 200, price = 10, mine = 4.6 },
}

-- Precio de la tienda sin decimales raros: dos cifras y ceros (187 -> 190, 23.412 -> 23.000).
function Miners.round(n: number): number
	local unit = 10 ^ math.max(math.floor(math.log10(math.max(n, 1))) - 1, 0)
	return math.max(math.floor(n / unit + 0.5) * unit, 1)
end

-- Cuánto mejor es un robot por ser de una parcela más avanzada (1 = la primera).
function Miners.grade(def): number
	return 1 + Miners.GRADE * ((def.zone or 1) - 1)
end

Miners.MUTATIONS = {
	G = { name = "Dorado",   mult = 2, chance = 1 / 50,  color = Color3.fromRGB(255, 200, 50), scrap = 3 },
	A = { name = "Arcoíris", mult = 5, chance = 1 / 500, color = Color3.fromRGB(255, 120, 220), scrap = 10 },
}

-- bonus = lo que hace aparte, de común a mítico.
Miners.ROLES = {
	picador      = { name = "Picador",      power = 1.0, text = "Pica más que nadie" },
	acarreador   = { name = "Acarreador",   power = 0.7, text = "+%d %% de valor en la mina donde trabaja", bonus = { C = 2, PC = 3, R = 4, E = 6, L = 10, M = 15 } },
	buscador     = { name = "Buscador",     power = 0.7, text = "+%.2f puntos de suerte en cada tirada si te acompaña", bonus = { C = 0.02, PC = 0.03, R = 0.04, E = 0.07, L = 0.10, M = 0.15 } },
	mecanico     = { name = "Mecánico",     power = 0.6, text = "+%d %% a tu taladro si te acompaña", bonus = { C = 3, PC = 4, R = 5, E = 8, L = 12, M = 18 } },
	especialista = { name = "Especialista", power = 0.8, text = "Triple daño en la mecánica de su zona" },
	guardian     = { name = "Guardián",     power = 0.7, text = "Doble daño en combate" },
}

local list = {
	-- Pradera
	{ id = "Minibot",      name = "Minibot",          zone = 1,  rarity = "C", role = "picador",      currency = "coins", interval = 1.2 },
	{ id = "Topo",         name = "Topo Mecánico",    zone = 1,  rarity = "R", role = "picador",      currency = "coins", interval = 1.0 },
	{ id = "Espantabot",   name = "Espantabot",       zone = 1,  rarity = "E", role = "especialista", currency = "coins", interval = 1.0 },
	-- Bosque de Setas
	{ id = "Champibot",    name = "Champibot",        zone = 2,  rarity = "C", role = "picador",      currency = "coins", interval = 1.1 },
	{ id = "Esporatron",   name = "Esporatrón",       zone = 2,  rarity = "R", role = "buscador",     currency = "coins", interval = 1.0 },
	{ id = "Micelia",      name = "Micelia",          zone = 2,  rarity = "E", role = "mecanico",     currency = "coins", interval = 1.0 },
	-- Playa de Coral
	{ id = "Cangrebot",    name = "Cangrebot",        zone = 3,  rarity = "C", role = "acarreador",   currency = "coins", interval = 1.1 },
	{ id = "Buzo",         name = "Buzo de Latón",    zone = 3,  rarity = "R", role = "acarreador",   currency = "coins", interval = 1.0 },
	{ id = "Pulpotron",    name = "Pulpotrón",        zone = 3,  rarity = "E", role = "picador",      currency = "coins", interval = 0.8 },
	-- Cantera Vieja
	{ id = "Dron",         name = "Dron Perforador",  zone = 4,  rarity = "C", role = "picador",      currency = "coins", interval = 0.8 },
	{ id = "Excavadora",   name = "Mini Excavadora",  zone = 4,  rarity = "R", role = "picador",      currency = "coins", interval = 1.0 },
	{ id = "Dinamitero",   name = "Dinamitero",       zone = 4,  rarity = "E", role = "especialista", currency = "coins", interval = 1.0 },
	-- Cueva de Cristal
	{ id = "Prismabot",    name = "Prismabot",        zone = 5,  rarity = "C", role = "buscador",     currency = "coins", interval = 1.0 },
	{ id = "Geodron",      name = "Geodrón",          zone = 5,  rarity = "R", role = "buscador",     currency = "coins", interval = 0.9 },
	{ id = "LaserAmatista", name = "Láser Amatista",  zone = 5,  rarity = "E", role = "especialista", currency = "coins", interval = 0.9 },
	-- Mina Abandonada
	{ id = "Vagonetin",    name = "Vagonetín",        zone = 6,  rarity = "C", role = "acarreador",   currency = "coins", interval = 1.1 },
	{ id = "Farolillo",    name = "Farolillo",        zone = 6,  rarity = "R", role = "mecanico",     currency = "coins", interval = 1.0 },
	{ id = "TopoJefe",     name = "Topo Jefe",        zone = 6,  rarity = "E", role = "picador",      currency = "coins", interval = 0.9 },
	-- Gruta Helada
	{ id = "Pinguibot",    name = "Pingüibot",        zone = 7,  rarity = "C", role = "picador",      currency = "coins", interval = 1.0 },
	{ id = "Quitanieves",  name = "Quitanieves",      zone = 7,  rarity = "R", role = "especialista", currency = "coins", interval = 1.0 },
	{ id = "Yeti",         name = "Yeti Mecánico",    zone = 7,  rarity = "E", role = "guardian",     currency = "coins", interval = 1.1 },
	-- Volcán Burbujeante
	{ id = "Salamandron",  name = "Salamandrón",      zone = 8,  rarity = "C", role = "picador",      currency = "coins", interval = 0.9 },
	{ id = "Termobot",     name = "Termobot",         zone = 8,  rarity = "R", role = "acarreador",   currency = "coins", interval = 1.0 },
	{ id = "Forjador",     name = "Forjador",         zone = 8,  rarity = "E", role = "mecanico",     currency = "coins", interval = 1.0 },
	-- Desierto de Ruinas
	{ id = "Escarabot",    name = "Escarabot",        zone = 9,  rarity = "C", role = "buscador",     currency = "coins", interval = 1.0 },
	{ id = "Momitron",     name = "Momitrón",         zone = 9,  rarity = "R", role = "guardian",     currency = "coins", interval = 1.1 },
	{ id = "Esfinge",      name = "Esfinge de Cobre", zone = 9,  rarity = "E", role = "buscador",     currency = "coins", interval = 1.0 },
	-- Islas Flotantes
	{ id = "Globot",       name = "Globot",           zone = 10, rarity = "C", role = "acarreador",   currency = "coins", interval = 1.1 },
	{ id = "Colibri",      name = "Colibrí-dron",     zone = 10, rarity = "R", role = "buscador",     currency = "coins", interval = 0.7 },
	{ id = "Ballena",      name = "Ballena Celeste",  zone = 10, rarity = "E", role = "acarreador",   currency = "coins", interval = 1.2 },
	-- Chatarrería de Robots
	{ id = "Chatarrin",    name = "Chatarrín",        zone = 11, rarity = "C", role = "picador",      currency = "coins", interval = 1.0 },
	{ id = "Recicladora",  name = "Recicladora",      zone = 11, rarity = "R", role = "acarreador",   currency = "coins", interval = 1.0 },
	{ id = "MechaChatarra", name = "Mecha Chatarrero", zone = 11, rarity = "E", role = "picador",     currency = "coins", interval = 0.9 },
	-- Cumbre de la Tormenta
	{ id = "Pararrayos",   name = "Pararrayos",       zone = 12, rarity = "C", role = "especialista", currency = "coins", interval = 1.0 },
	{ id = "Nubetron",     name = "Nubetrón",         zone = 12, rarity = "R", role = "mecanico",     currency = "coins", interval = 1.0 },
	{ id = "Titan",        name = "Titán de Tormenta", zone = 12, rarity = "E", role = "guardian",    currency = "coins", interval = 1.1 },
	-- Legendarios (cadenas completas de las zonas 4, 8 y 12)
	{ id = "Golem",        name = "Gólem de Cantera", zone = 4,  rarity = "L", role = "picador",      currency = "quest", interval = 1.2 },
	{ id = "Dragon",       name = "Dragón de Magma",  zone = 8,  rarity = "L", role = "guardian",     currency = "quest", interval = 1.0 },
	{ id = "Coloso",       name = "Coloso Eléctrico", zone = 12, rarity = "L", role = "mecanico",     currency = "quest", interval = 1.0 },
	-- Míticos
	{ id = "Nucleo",       name = "Núcleo Infinito",  zone = 12, rarity = "M", role = "picador",      currency = "quest", interval = 0.8 },
	{ id = "Viviente",     name = "Taladro Viviente", zone = 12, rarity = "M", role = "mecanico",     currency = "quest", interval = 0.9 },
	-- Cápsula Superficie
	{ id = "Tornillin", name = "Tornillín", zone = 1, rarity = "C", role = "picador", currency = "gacha", capsule = 1, interval = 1.2 },
	{ id = "Latabot", name = "Latabot", zone = 1, rarity = "C", role = "acarreador", currency = "gacha", capsule = 1, interval = 1.2 },
	{ id = "Abejorro", name = "Abejorro", zone = 2, rarity = "C", role = "buscador", currency = "gacha", capsule = 1, interval = 1.1 },
	{ id = "Cubito", name = "Cubito", zone = 3, rarity = "C", role = "picador", currency = "gacha", capsule = 1, interval = 1.2 },
	{ id = "Regadera", name = "Regadera", zone = 1, rarity = "PC", role = "mecanico", currency = "gacha", capsule = 1, interval = 1.1 },
	{ id = "Caracolix", name = "Caracolix", zone = 3, rarity = "PC", role = "acarreador", currency = "gacha", capsule = 1, interval = 1.2 },
	{ id = "Girasolar", name = "Girasolar", zone = 1, rarity = "PC", role = "buscador", currency = "gacha", capsule = 1, interval = 1.1 },
	{ id = "Ardillon", name = "Ardillón", zone = 2, rarity = "PC", role = "picador", currency = "gacha", capsule = 1, interval = 1.0 },
	{ id = "Segadora", name = "Segadora", zone = 1, rarity = "R", role = "picador", currency = "gacha", capsule = 1, interval = 0.9 },
	{ id = "Almejatron", name = "Almejatrón", zone = 3, rarity = "R", role = "acarreador", currency = "gacha", capsule = 1, interval = 1.0 },
	{ id = "Setabomba", name = "Setabomba", zone = 2, rarity = "R", role = "especialista", currency = "gacha", capsule = 1, interval = 1.0 },
	{ id = "Tractoron", name = "Tractorón", zone = 4, rarity = "E", role = "picador", currency = "gacha", capsule = 1, interval = 0.9 },
	{ id = "Mareabot", name = "Mareabot", zone = 3, rarity = "E", role = "mecanico", currency = "gacha", capsule = 1, interval = 1.0 },
	{ id = "ReyTopo", name = "Rey Topo", zone = 4, rarity = "L", role = "picador", currency = "gacha", capsule = 1, interval = 0.8 },
	{ id = "Semilla", name = "Semilla Primigenia", zone = 1, rarity = "M", role = "mecanico", currency = "gacha", capsule = 1, interval = 0.8 },
	-- Cápsula Subsuelo
	{ id = "Pedrusco", name = "Pedrusco", zone = 5, rarity = "C", role = "picador", currency = "gacha", capsule = 2, interval = 1.2 },
	{ id = "Linternin", name = "Linternín", zone = 6, rarity = "C", role = "buscador", currency = "gacha", capsule = 2, interval = 1.1 },
	{ id = "Copito", name = "Copito", zone = 7, rarity = "C", role = "acarreador", currency = "gacha", capsule = 2, interval = 1.2 },
	{ id = "Brasita", name = "Brasita", zone = 8, rarity = "C", role = "picador", currency = "gacha", capsule = 2, interval = 1.1 },
	{ id = "Estalactin", name = "Estalactín", zone = 5, rarity = "PC", role = "buscador", currency = "gacha", capsule = 2, interval = 1.1 },
	{ id = "Railbot", name = "Railbot", zone = 6, rarity = "PC", role = "acarreador", currency = "gacha", capsule = 2, interval = 1.1 },
	{ id = "Morsabot", name = "Morsabot", zone = 7, rarity = "PC", role = "guardian", currency = "gacha", capsule = 2, interval = 1.2 },
	{ id = "Fuelle", name = "Fuelle", zone = 8, rarity = "PC", role = "mecanico", currency = "gacha", capsule = 2, interval = 1.1 },
	{ id = "Geoda", name = "Geoda Andante", zone = 5, rarity = "R", role = "especialista", currency = "gacha", capsule = 2, interval = 1.0 },
	{ id = "Barrenador", name = "Barrenador", zone = 6, rarity = "R", role = "picador", currency = "gacha", capsule = 2, interval = 0.9 },
	{ id = "Glaciar", name = "Glaciar", zone = 7, rarity = "R", role = "acarreador", currency = "gacha", capsule = 2, interval = 1.0 },
	{ id = "Obsidiana", name = "Obsidiana", zone = 8, rarity = "E", role = "guardian", currency = "gacha", capsule = 2, interval = 1.0 },
	{ id = "Luciernaga", name = "Luciérnaga Prisma", zone = 5, rarity = "E", role = "buscador", currency = "gacha", capsule = 2, interval = 0.8 },
	{ id = "Magmadon", name = "Magmadón", zone = 8, rarity = "L", role = "picador", currency = "gacha", capsule = 2, interval = 0.8 },
	{ id = "Corazon", name = "Corazón de la Tierra", zone = 6, rarity = "M", role = "picador", currency = "gacha", capsule = 2, interval = 0.7 },
	-- Cápsula Alturas
	{ id = "Arenito", name = "Arenito", zone = 9, rarity = "C", role = "picador", currency = "gacha", capsule = 3, interval = 1.2 },
	{ id = "Cometin", name = "Cometín", zone = 10, rarity = "C", role = "buscador", currency = "gacha", capsule = 3, interval = 1.0 },
	{ id = "Tuerquita", name = "Tuerquita", zone = 11, rarity = "C", role = "mecanico", currency = "gacha", capsule = 3, interval = 1.2 },
	{ id = "Chispin", name = "Chispín", zone = 12, rarity = "C", role = "picador", currency = "gacha", capsule = 3, interval = 1.0 },
	{ id = "Anubot", name = "Anubot", zone = 9, rarity = "PC", role = "guardian", currency = "gacha", capsule = 3, interval = 1.1 },
	{ id = "Veleta", name = "Veleta", zone = 10, rarity = "PC", role = "buscador", currency = "gacha", capsule = 3, interval = 1.0 },
	{ id = "Prensa", name = "Prensa", zone = 11, rarity = "PC", role = "acarreador", currency = "gacha", capsule = 3, interval = 1.2 },
	{ id = "Trueno", name = "Truenito", zone = 12, rarity = "PC", role = "picador", currency = "gacha", capsule = 3, interval = 1.0 },
	{ id = "Obelisco", name = "Obelisco", zone = 9, rarity = "R", role = "especialista", currency = "gacha", capsule = 3, interval = 1.0 },
	{ id = "Zepelin", name = "Zepelín", zone = 10, rarity = "R", role = "acarreador", currency = "gacha", capsule = 3, interval = 1.1 },
	{ id = "Iman", name = "Imán Mayor", zone = 11, rarity = "R", role = "mecanico", currency = "gacha", capsule = 3, interval = 1.0 },
	{ id = "Faraon", name = "Faraón de Latón", zone = 9, rarity = "E", role = "buscador", currency = "gacha", capsule = 3, interval = 0.9 },
	{ id = "Ciclon", name = "Ciclón", zone = 12, rarity = "E", role = "picador", currency = "gacha", capsule = 3, interval = 0.8 },
	{ id = "Leviatan", name = "Leviatán del Cielo", zone = 10, rarity = "L", role = "acarreador", currency = "gacha", capsule = 3, interval = 0.9 },
	{ id = "Estrella", name = "Estrella Taladro", zone = 12, rarity = "M", role = "picador", currency = "gacha", capsule = 3, interval = 0.6 },
	-- Robux
	{ id = "MechaDorado",  name = "Robot Dorado",     zone = 1,  rarity = "E", role = "picador",      currency = "robux", interval = 0.7 },
}

Miners.list = list

-- Parte "Robot+G" en "Robot", "G". Sin mutación devuelve el id tal cual y nil.
function Miners.split(id)
	local base, mutation = string.match(id, "^(.-)%+([GA])$")
	if base then
		return base, mutation
	end
	return id, nil
end

function Miners.withMutation(id, mutation)
	local base = Miners.split(id)
	return mutation and (base .. "+" .. mutation) or base
end

-- byId["Robot+A"] crea (una vez) la ficha del robot mutado a partir de la normal.
Miners.byId = setmetatable({}, {
	__index = function(self, id)
		if type(id) ~= "string" then
			return nil
		end
		local base, mutation = Miners.split(id)
		local def = mutation and rawget(self, base)
		if not def then
			return nil
		end
		local variant = table.clone(def)
		variant.id = id
		variant.base = base
		variant.mutation = mutation
		variant.name = def.name .. " " .. Miners.MUTATIONS[mutation].name
		variant.currency = "mutation"
		rawset(self, id, variant)
		return variant
	end,
})
for i, def in list do
	def.order = i
	rawset(Miners.byId, def.id, def)
end

-- Robotillos de cada cápsula por rareza: Miners.capsulePool[cápsula][rareza] = { ids }
Miners.capsulePool = {}
for _, def in list do
	if def.capsule then
		local pool = Miners.capsulePool[def.capsule] or {}
		Miners.capsulePool[def.capsule] = pool
		pool[def.rarity] = pool[def.rarity] or {}
		table.insert(pool[def.rarity], def.id)
	end
end

return Miners
