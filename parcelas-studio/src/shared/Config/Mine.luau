-- Mina privada de cada jugador. Se mejora en el puesto de su parcela.
-- coste(nivel) = price * growth^nivel
return {
	PLOTS = 8,           -- parcelas del mapa: pon el máximo de jugadores por servidor en 8
	BASE_ROCKS = 5,      -- rocas en el nivel 1 (+1 por nivel)
	MAX_ROCKS = 14,      -- sitios que hay en la parcela
	BASE_SLOTS = 1,      -- huecos de robots al empezar
	BASE_RESPAWN = 6,    -- segundos que tarda en volver una roca
	LEVELS_PER_TIER = 2, -- cada 2 niveles llegan los minerales del campo siguiente
	VALUE_BONUS = 0,  -- +10 % de valor por nivel de mina

	-- Los minerales son los de las zonas que ya has abierto. Tienen una cuarta parte de
	-- la vida y una quinta parte del valor (80 % por golpe) de su zona. Así cada robot
	-- mejor se nota: la mina ya no se queda sin rocas que romper.
	ROCK_HP = 0.1,
	ROCK_VALUE = 0.2,
	MAX_ROLE_BONUS = 1.0, -- tope del valor extra de los acarreadores (+100 %)
	BASE_ESCORTS = 3,   -- robots que pueden acompañarte a la vez

	upgrades = {
		-- Reequilibrado del 17-12-2026 (misma escala que los taladros nuevos):
		--   Nivel: 250, 500, 1.000... el 10 cuesta 256.000 y el último unos 1.000 millones.
		--   Huecos: cada robot más es lo que más rinde en la mina: 100, 1.500, 22.500, 337.500, 5 y 76 millones...
		--   Rocas más rápidas: de 200 a 39.700.   Acompañantes: 5.000, 40.000 y 320.000.
		Level   = { name = "Nivel de mina",     price = 250, growth = 2.0, maxLevel = 23, order = 1 },
		Slots   = { name = "Huecos de robots",  price = 100, growth = 15, maxLevel = 7,  order = 2 },
		Respawn = { name = "Rocas más rápidas", price = 200, growth = 1.8, maxLevel = 10, order = 3, perLevel = 0.45 },
		Escort  = { name = "Acompañantes",      price = 5000, growth = 8, maxLevel = 3,  order = 4 },
	},
}
