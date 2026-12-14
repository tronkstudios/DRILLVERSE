-- Mineros AFK: te siguen y taladran solos las rocas del campo en el que estás.
-- Lo que rompen va directo a monedas (no ocupan mochila), así sirven para AFK.
-- currency "coins" = se compran con monedas; "robux" = producto de desarrollador.
return {
	MAX_SLOTS = 6,
	UPGRADE_GROWTH = 1.4,  -- coste de mejora: price * 0.5 * 1.4^nivel
	UPGRADE_BONUS = 0.25,  -- +25 % de potencia por nivel
	MAX_LEVEL = 10,
	list = {
		{ id = "Minibot",     name = "Minibot",          currency = "coins", price = 40,    power = 1,   interval = 1.2 },
		{ id = "Topo",        name = "Topo Mecánico",    currency = "coins", price = 300,   power = 4,   interval = 1.0 },
		{ id = "Dron",        name = "Dron Perforador",  currency = "coins", price = 2500,  power = 15,  interval = 0.8 },
		{ id = "Excavadora",  name = "Mini Excavadora",  currency = "coins", price = 20000, power = 50,  interval = 1.0 },
		{ id = "MechaDorado", name = "Mecha Dorado",     currency = "robux", price = 0,     power = 120, interval = 0.7 },
	},
}
