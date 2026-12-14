-- Mina privada de cada jugador. Se mejora en el puesto de su parcela.
-- coste(nivel) = price * growth^nivel
return {
	PLOTS = 8,           -- parcelas del mapa: pon el máximo de jugadores por servidor en 8
	BASE_ROCKS = 5,      -- rocas en el nivel 1 (+1 por nivel)
	MAX_ROCKS = 14,      -- sitios que hay en la parcela
	BASE_SLOTS = 3,      -- huecos de robots al empezar
	MAX_EXTRA_SLOTS = 4, -- huecos extra que se pueden comprar con Robux
	BASE_RESPAWN = 6,    -- segundos que tarda en volver una roca
	LEVELS_PER_TIER = 2, -- cada 2 niveles llegan los minerales del campo siguiente
	VALUE_BONUS = 0.10,  -- +10 % de valor por nivel de mina

	-- Los minerales son los de las zonas que ya has abierto, pero más blandos para que
	-- los robots puedan con ellos: la vida se multiplica por esto en cada zona.
	TIER_SOFTNESS = 0.6,
	TIER_VALUE = 0.8,   -- el valor baja menos que la vida: subir la mina siempre compensa
	BASE_ESCORTS = 3,   -- robots que pueden acompañarte a la vez

	upgrades = {
		Level   = { name = "Nivel de mina",     price = 100, growth = 1.9, maxLevel = 23, order = 1 },
		Slots   = { name = "Huecos de robots",  price = 150, growth = 2.0, maxLevel = 5,  order = 2 },
		Respawn = { name = "Rocas más rápidas", price = 80,  growth = 1.6, maxLevel = 10, order = 3, perLevel = 0.45 },
		Escort  = { name = "Acompañantes",      price = 2000, growth = 6, maxLevel = 3,  order = 4 },
	},
}
