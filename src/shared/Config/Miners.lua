-- Robots mineros. Se ganan con misiones y cajas; los comunes también se compran.
-- Su potencia sigue a tu zona más alta, así nunca se quedan viejos:
--   potencia = potencia de tu zona más alta x rareza x función x (1 + 0,2 x nivel)
-- Los niveles se suben con tuercas (ver Formulas.minerUpgradeCost).
--
-- zone   = zona de la que es el robot (paleta, tienda y especialidad)
-- rarity = C común, R raro, E épico, L legendario, M mítico
-- role   = picador, acarreador, buscador, mecanico, especialista, guardian
-- currency: "coins" = la tienda lo vende cuando abres su zona; "quest" = solo misiones y
--           cajas; "robux" = producto de desarrollador.
-- interval = segundos entre golpes. look = cómo es su modelo (ver RobotModels).
local Miners = {}

Miners.MAX_LEVEL = 10
Miners.LEVEL_BONUS = 0.2     -- +20 % de potencia por nivel
Miners.UPGRADE_BASE = 20     -- tuercas del nivel 1
Miners.UPGRADE_GROWTH = 1.35 -- cada nivel cuesta 1,35 veces más
Miners.SHOP_PRICE = 0.4      -- precio en tienda = precio del taladro de su zona x 0,4 + 40

Miners.RARITY = {
	C = { name = "Común",      mult = 0.15, color = Color3.fromRGB(190, 196, 206), order = 1, scrap = 10 },
	R = { name = "Raro",       mult = 0.25, color = Color3.fromRGB(70, 160, 255),  order = 2, scrap = 20 },
	E = { name = "Épico",      mult = 0.40, color = Color3.fromRGB(190, 90, 255),  order = 3, scrap = 30 },
	L = { name = "Legendario", mult = 0.70, color = Color3.fromRGB(255, 180, 40),  order = 4, scrap = 40 },
	M = { name = "Mítico",     mult = 1.20, color = Color3.fromRGB(255, 70, 120),  order = 5, scrap = 50 },
}

-- bonus = lo que hace aparte, de común a mítico.
Miners.ROLES = {
	picador      = { name = "Picador",      power = 1.0, text = "Pica más que nadie" },
	acarreador   = { name = "Acarreador",   power = 0.7, text = "+%d %% de valor en tu mina", bonus = { C = 2, R = 4, E = 6, L = 10, M = 15 } },
	buscador     = { name = "Buscador",     power = 0.7, text = "+%.1f de suerte de brillo si te acompaña", bonus = { C = 0.2, R = 0.4, E = 0.7, L = 1.0, M = 1.5 } },
	mecanico     = { name = "Mecánico",     power = 0.6, text = "+%d %% a tu taladro si te acompaña", bonus = { C = 3, R = 5, E = 8, L = 12, M = 18 } },
	especialista = { name = "Especialista", power = 0.8, text = "Triple daño en la mecánica de su zona" },
	guardian     = { name = "Guardián",     power = 0.7, text = "Doble daño en combate" },
}

local list = {
	-- Pradera
	{ id = "Minibot",      name = "Minibot",          zone = 1,  rarity = "C", role = "picador",      currency = "coins", interval = 1.2 },
	{ id = "Topo",         name = "Topo Mecánico",    zone = 1,  rarity = "R", role = "picador",      currency = "quest", interval = 1.0 },
	{ id = "Espantabot",   name = "Espantabot",       zone = 1,  rarity = "E", role = "especialista", currency = "quest", interval = 1.0 },
	-- Bosque de Setas
	{ id = "Champibot",    name = "Champibot",        zone = 2,  rarity = "C", role = "picador",      currency = "coins", interval = 1.1 },
	{ id = "Esporatron",   name = "Esporatrón",       zone = 2,  rarity = "R", role = "buscador",     currency = "quest", interval = 1.0 },
	{ id = "Micelia",      name = "Micelia",          zone = 2,  rarity = "E", role = "mecanico",     currency = "quest", interval = 1.0 },
	-- Playa de Coral
	{ id = "Cangrebot",    name = "Cangrebot",        zone = 3,  rarity = "C", role = "acarreador",   currency = "coins", interval = 1.1 },
	{ id = "Buzo",         name = "Buzo de Latón",    zone = 3,  rarity = "R", role = "acarreador",   currency = "quest", interval = 1.0 },
	{ id = "Pulpotron",    name = "Pulpotrón",        zone = 3,  rarity = "E", role = "picador",      currency = "quest", interval = 0.8 },
	-- Cantera Vieja
	{ id = "Dron",         name = "Dron Perforador",  zone = 4,  rarity = "C", role = "picador",      currency = "coins", interval = 0.8 },
	{ id = "Excavadora",   name = "Mini Excavadora",  zone = 4,  rarity = "R", role = "picador",      currency = "quest", interval = 1.0 },
	{ id = "Dinamitero",   name = "Dinamitero",       zone = 4,  rarity = "E", role = "especialista", currency = "quest", interval = 1.0 },
	-- Cueva de Cristal
	{ id = "Prismabot",    name = "Prismabot",        zone = 5,  rarity = "C", role = "buscador",     currency = "coins", interval = 1.0 },
	{ id = "Geodron",      name = "Geodrón",          zone = 5,  rarity = "R", role = "buscador",     currency = "quest", interval = 0.9 },
	{ id = "LaserAmatista", name = "Láser Amatista",  zone = 5,  rarity = "E", role = "especialista", currency = "quest", interval = 0.9 },
	-- Mina Abandonada
	{ id = "Vagonetin",    name = "Vagonetín",        zone = 6,  rarity = "C", role = "acarreador",   currency = "coins", interval = 1.1 },
	{ id = "Farolillo",    name = "Farolillo",        zone = 6,  rarity = "R", role = "mecanico",     currency = "quest", interval = 1.0 },
	{ id = "TopoJefe",     name = "Topo Jefe",        zone = 6,  rarity = "E", role = "picador",      currency = "quest", interval = 0.9 },
	-- Gruta Helada
	{ id = "Pinguibot",    name = "Pingüibot",        zone = 7,  rarity = "C", role = "picador",      currency = "coins", interval = 1.0 },
	{ id = "Quitanieves",  name = "Quitanieves",      zone = 7,  rarity = "R", role = "especialista", currency = "quest", interval = 1.0 },
	{ id = "Yeti",         name = "Yeti Mecánico",    zone = 7,  rarity = "E", role = "guardian",     currency = "quest", interval = 1.1 },
	-- Volcán Burbujeante
	{ id = "Salamandron",  name = "Salamandrón",      zone = 8,  rarity = "C", role = "picador",      currency = "coins", interval = 0.9 },
	{ id = "Termobot",     name = "Termobot",         zone = 8,  rarity = "R", role = "acarreador",   currency = "quest", interval = 1.0 },
	{ id = "Forjador",     name = "Forjador",         zone = 8,  rarity = "E", role = "mecanico",     currency = "quest", interval = 1.0 },
	-- Desierto de Ruinas
	{ id = "Escarabot",    name = "Escarabot",        zone = 9,  rarity = "C", role = "buscador",     currency = "coins", interval = 1.0 },
	{ id = "Momitron",     name = "Momitrón",         zone = 9,  rarity = "R", role = "guardian",     currency = "quest", interval = 1.1 },
	{ id = "Esfinge",      name = "Esfinge de Cobre", zone = 9,  rarity = "E", role = "buscador",     currency = "quest", interval = 1.0 },
	-- Islas Flotantes
	{ id = "Globot",       name = "Globot",           zone = 10, rarity = "C", role = "acarreador",   currency = "coins", interval = 1.1 },
	{ id = "Colibri",      name = "Colibrí-dron",     zone = 10, rarity = "R", role = "buscador",     currency = "quest", interval = 0.7 },
	{ id = "Ballena",      name = "Ballena Celeste",  zone = 10, rarity = "E", role = "acarreador",   currency = "quest", interval = 1.2 },
	-- Chatarrería de Robots
	{ id = "Chatarrin",    name = "Chatarrín",        zone = 11, rarity = "C", role = "picador",      currency = "coins", interval = 1.0 },
	{ id = "Recicladora",  name = "Recicladora",      zone = 11, rarity = "R", role = "acarreador",   currency = "quest", interval = 1.0 },
	{ id = "MechaChatarra", name = "Mecha Chatarrero", zone = 11, rarity = "E", role = "picador",     currency = "quest", interval = 0.9 },
	-- Cumbre de la Tormenta
	{ id = "Pararrayos",   name = "Pararrayos",       zone = 12, rarity = "C", role = "especialista", currency = "coins", interval = 1.0 },
	{ id = "Nubetron",     name = "Nubetrón",         zone = 12, rarity = "R", role = "mecanico",     currency = "quest", interval = 1.0 },
	{ id = "Titan",        name = "Titán de Tormenta", zone = 12, rarity = "E", role = "guardian",    currency = "quest", interval = 1.1 },
	-- Legendarios (cadenas completas de las zonas 4, 8 y 12)
	{ id = "Golem",        name = "Gólem de Cantera", zone = 4,  rarity = "L", role = "picador",      currency = "quest", interval = 1.2 },
	{ id = "Dragon",       name = "Dragón de Magma",  zone = 8,  rarity = "L", role = "guardian",     currency = "quest", interval = 1.0 },
	{ id = "Coloso",       name = "Coloso Eléctrico", zone = 12, rarity = "L", role = "mecanico",     currency = "quest", interval = 1.0 },
	-- Míticos
	{ id = "Nucleo",       name = "Núcleo Infinito",  zone = 12, rarity = "M", role = "picador",      currency = "quest", interval = 0.8 },
	{ id = "Viviente",     name = "Taladro Viviente", zone = 12, rarity = "M", role = "mecanico",     currency = "quest", interval = 0.9 },
	-- Robux
	{ id = "MechaDorado",  name = "Robot Dorado",     zone = 1,  rarity = "E", role = "picador",      currency = "robux", interval = 0.7 },
}

Miners.list = list
Miners.byId = {}
for i, def in list do
	def.order = i
	Miners.byId[def.id] = def
end

return Miners
