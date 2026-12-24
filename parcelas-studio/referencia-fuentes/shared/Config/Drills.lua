-- Taladros a pie: uno nuevo por zona. Potencia ~x2,6 cada vez.
-- PRECIOS (reequilibrado del 17-12-2026): salen de tools/economia/sim_economia.py, no de multiplicar
-- los antiguos. Objetivo de tiempo ACTIVO de un jugador medio hasta cada taladro:
--   2: 30 s · 3: 4 min · 4: 12 min · 5: 28 min · 6: 53 min · 7: 1 h 31 · 8: 2 h 21 · 9: 3 h 25
--   10: 4 h 46 · 11: 6 h 24 · 12: 8 h 17 · 13: 10 h 36 · 14: 15 h 20
-- (antes: el 5 a los 5 minutos y el 14 a las 3 h 40; con suerte, el 6 a los 5 minutos). El Taladro de mano sigue a 60 porque el
-- tutorial de Bujía cuenta con ello. Si cambias un precio, vuelve a pasar el simulador.
--
-- REGIONES MÁS LARGAS (19-12-2026, josemi: «que no sea tan fácil pasar de una región a otra; alguien
-- que juegue 2 horas no se puede pasar el juego»). Medido con tools/economia/partida.py (el código
-- real): con los precios de arriba el jugador medio veía las 12 zonas en 4 h y el rápido en 2,6 h,
-- la mitad de lo que decían los objetivos. Los taladros 2 a 4 no cambian (el principio sigue igual
-- de rápido). Suben los de las regiones 2 y 3, y más los que abren región (el 5 y el 9):
--   5: 48 mil -> 100 mil   6: 180 mil -> 350 mil   7: 720 mil -> 1,4 M   8: 2,4 M -> 4,5 M
--   9: 8 M -> 24 M   10: 26 M -> 80 M   11: 80 M -> 230 M   12: 240 M -> 950 M
--   13: 750 M -> 1.700 M   14: 1.800 M -> 2.600 M
-- Jugador medio, antes -> ahora: región 2 a los 36 -> 47 min, región 3 a las 2,2 -> 4,1 h, las 12
-- zonas a las 4,0 -> 7,9 h y el último taladro a las 7,2 -> 13,7 h. A las 2 horas acaba de llegar a
-- la zona 7 de 12 (antes iba por la 8; el jugador rápido iba por la 10 y ahora por la 8).
-- style = aspecto (ver DRILL_STYLES en Models). El penúltimo desbloquea los mechas.
-- Se empieza con el Taladrito (id 1): pequeño y de poco daño. Sustituye al antiguo pico, así que las
-- partidas guardadas con el pico pasan a tenerlo sin perder nada.
return {
	{ id = 1, name = "Taladrito", power = 1, speed = 4.0, price = 0 },
	{ id = 2, name = "Taladro de mano", power = 3, speed = 4.0, price = 60 },
	{ id = 3, name = "Taladro eléctrico", power = 8, speed = 4.2, price = 1200 },
	{ id = 4, name = "Taladro marino", power = 20, speed = 4.4, price = 15000 },
	{ id = 5, name = "Perforadora", power = 50, speed = 4.6, price = 70000 },
	{ id = 6, name = "Taladro de cuarzo", power = 130, speed = 4.8, price = 325000 },
	{ id = 7, name = "Taladro de vapor", power = 330, speed = 5.0, price = 1300000 },
	{ id = 8, name = "Rompehielos", power = 850, speed = 5.2, price = 4500000 },
	{ id = 9, name = "Taladro de magma", power = 2200, speed = 5.4, price = 15000000 },
	{ id = 10, name = "Barrena del faraón", power = 5600, speed = 5.6, price = 50000000 },
	{ id = 11, name = "Taladro láser", power = 14500, speed = 5.8, price = 160000000 },
	{ id = 12, name = "Barrena Titán", power = 37000, speed = 6.0, price = 500000000 },
	{ id = 13, name = "Taladro de tormenta", power = 95000, speed = 6.2, price = 1400000000 },
	{ id = 14, name = "Barrena Infinita", power = 240000, speed = 6.4, price = 5000000000 },
}
