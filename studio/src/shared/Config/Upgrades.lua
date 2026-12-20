-- Mejoras del taladro actual.
--   coste(n) = max(precio del taladro, COST_FLOOR) x costPct x growth^n     (n = nivel que ya tienes)
--   keep = true: se conserva al cambiar de taladro, pero cada taladro solo deja subir perDrill
--          niveles más (tope = perDrill x número de taladro). Potencia y Velocidad se reinician.
--
-- REEQUILIBRADO (17-12-2026, tools/economia/sim_economia.py):
--   * Potencia +5 % y Velocidad +0,05 golpes por nivel (antes +10 % y +0,1). Un taladro al máximo
--     rinde x2,5; el siguiente taladro, sin mejoras, x2,6: comprar taladro siempre es avanzar.
--   * El coste crece un 20 % por nivel (antes 15 %): los primeros niveles son baratos (objetivos
--     de un minuto) y los últimos cuestan medio taladro cada uno.
--   * Subir las cuatro al máximo cuesta unas 11 veces el taladro que llevas (más del doble que
--     el taladro siguiente): hay que elegir entre mejorar y ahorrar.
--   * Suerte: +0,1 puntos de % por nivel sobre la tirada de «brillante» (ver Config/Drops).
--
-- MOCHILA (19-12-2026, josemi: «que no esté tan chetado»). Antes costaba el 0,8 % del taladro
-- (1 moneda el primer nivel) y dejaba subir 4 niveles por taladro: con el Taladro de mano y unas
-- 20 monedas se pasaba de 25 a 105 huecos. Ahora cada nivel cuesta el 10 % del taladro que llevas
-- (15 monedas el primero: justo lo que sobra, como poco, tras la primera venta y el taladro) y
-- cada taladro deja subir 2 niveles: 65 huecos como mucho en la primera zona, 85 en la segunda...
-- y los 225 de siempre con el taladro 10. Cada nivel sigue dando +10 huecos, así que quien ya
-- tenga niveles comprados conserva su mochila tal cual.
local Upgrades = {
	Power    = { name = "Potencia",  costPct = 0.004,  growth = 1.25, maxLevel = 20, perLevel = 0.05,  order = 1 },
	Speed    = { name = "Velocidad", costPct = 0.0015, growth = 1.25, maxLevel = 20, perLevel = 0.05,  order = 2 },
	Backpack = { name = "Mochila",   costPct = 0.10,   growth = 1.05, maxLevel = 20, perLevel = 10,    order = 3, keep = true, perDrill = 2 },
	Luck     = { name = "Suerte",    costPct = 0.021,  growth = 1.20, maxLevel = 20, perLevel = 0.001, order = 4, keep = true, perDrill = 4 },
}

-- BOTAS (modo parcelas, josemi 19-12: «moverte más rápido, pero no con la carretilla»). Cada nivel
-- suma perLevel de velocidad al andar (Formulas.walkSpeed). No cambia lo que se gana por golpe: solo
-- acorta los paseos (de roca en roca, al puesto, a otra parcela). Se conservan al cambiar de taladro
-- y cada taladro deja subir 2 niveles, como la Mochila. Coste: lo revisa el hilo de balance.
if require(script.Parent.Parcelas).ON then
	Upgrades.Botas = { name = "Botas", costPct = 0.06, growth = 1.15, maxLevel = 6, perLevel = 2, order = 5, keep = true, perDrill = 2 }
end

return Upgrades
