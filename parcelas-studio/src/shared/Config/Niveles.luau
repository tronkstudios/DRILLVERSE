-- Las minas por niveles (josemi, 25-12-2026): «cuando piques toda una fila de minerales, bajes de profundidad
-- o se regeneren instantáneamente, y cuanto más profundo, más minerales».
--   * Cada mina enseña una FILA de rocas. Al picarla entera se baja un nivel y sale otra fila al momento.
--   * Cuanto más hondo, más rocas en la fila y más valiosas (la vida va con el valor: por golpe se gana lo
--     mismo, pero cada roca vale más y la mochila se llena de cosas mejores).
--   * En el último nivel se queda: la fila vuelve a salir entera al momento.
--   * El nivel es de la mina, no de cada jugador: quien entra ayuda a bajar. Si se queda vacía un rato, vuelve al 1.
local Niveles = {}

Niveles.METROS = 10 -- metros que baja cada nivel (solo para contarlo)
Niveles.VACIA = 180 -- s sin nadie dentro para volver al nivel 1: da tiempo a ir a la plaza y volver
Niveles.POR_JUGADOR = 4 -- rocas de más por cada jugador que haya dentro además del primero
Niveles.PAUSA = 0.9 -- s entre la última roca y la fila siguiente: lo que tarda la mina en «bajar»

-- rocas = cuántas hay en la fila; pesos = de cada 100, común, poco común, raro, épico y legendario.
-- El primero es el de siempre (Config/Fields.WEIGHT).
Niveles.LISTA = {
	{ rocas = 8, pesos = { 48, 27, 15, 8, 2 } },
	{ rocas = 10, pesos = { 40, 29, 18, 10, 3 } },
	{ rocas = 12, pesos = { 32, 29, 22, 13, 4 } },
	{ rocas = 14, pesos = { 25, 28, 25, 17, 5 } },
	{ rocas = 16, pesos = { 18, 26, 28, 21, 7 } },
	{ rocas = 18, pesos = { 12, 23, 30, 26, 9 } },
}
Niveles.MAX = #Niveles.LISTA

function Niveles.de(n: number)
	return Niveles.LISTA[math.clamp(n, 1, Niveles.MAX)]
end

function Niveles.rocas(n: number, jugadores: number): number
	return Niveles.de(n).rocas + math.max(jugadores - 1, 0) * Niveles.POR_JUGADOR
end

function Niveles.metros(n: number): number
	return n * Niveles.METROS
end

return Niveles
