-- Taladros a pie: uno nuevo por zona. Potencia ~x2,6 cada vez.
-- PRECIOS (reequilibrado del 17-12-2026): salen de tools/economia/sim_economia.py, no de multiplicar
-- los antiguos. Objetivo de tiempo ACTIVO de un jugador medio hasta cada taladro:
--   2: 30 s · 3: 3,5 min · 4: 11 min · 5: 26 min · 6: 48 min · 7: 1 h 23 · 8: 2 h 08 · 9: 3 h 07
--   10: 4 h 21 · 11: 5 h 50 · 12: 7 h 33 · 13: 9 h 40 · 14: 14 h 40
-- (antes: el 5 a los 6 minutos y el 14 a las 4 h 30). El Taladro de mano sigue a 60 porque el
-- tutorial de Bujía cuenta con ello. Si cambias un precio, vuelve a pasar el simulador.
-- style = aspecto (ver DRILL_STYLES en Models). El penúltimo desbloquea los mechas.
-- Se empieza con el Taladrito (id 1): pequeño y de poco daño. Sustituye al antiguo pico, así que las
-- partidas guardadas con el pico pasan a tenerlo sin perder nada.
return {
	{ id = 1,  name = "Taladrito",           power = 1,      price = 0 },
	{ id = 2,  name = "Taladro de mano",     power = 3,      price = 60 },
	{ id = 3,  name = "Taladro eléctrico",   power = 8,      price = 1500 },
	{ id = 4,  name = "Taladro marino",      power = 20,     price = 10000 },
	{ id = 5,  name = "Perforadora",         power = 50,     price = 48000 },
	{ id = 6,  name = "Taladro de cuarzo",   power = 130,    price = 180000 },
	{ id = 7,  name = "Taladro de vapor",    power = 330,    price = 720000 },
	{ id = 8,  name = "Rompehielos",         power = 850,    price = 2400000 },
	{ id = 9,  name = "Taladro de magma",    power = 2200,   price = 8000000 },
	{ id = 10, name = "Barrena del faraón",  power = 5600,   price = 26000000 },
	{ id = 11, name = "Taladro láser",       power = 14500,  price = 80000000 },
	{ id = 12, name = "Barrena Titán",       power = 37000,  price = 240000000 },
	{ id = 13, name = "Taladro de tormenta", power = 95000,  price = 750000000 },
	{ id = 14, name = "Barrena Infinita",    power = 240000, price = 2200000000 },
}
