-- El combate está EN PAUSA (josemi, 25-12-2026): el juego va de picar, vender, equipar ayudantes y ahorrar
-- para los mecas. Con ON = false no salen enemigos ni jefes, no hay temblor, daño, avisos, lección ni PvP;
-- las lecciones de La Estirpe que pedían derrotar piden picar, y la puerta del mundo abierto espera cerrada.
-- No se ha borrado nada: para que vuelva todo, basta con ON = true.
local Combate = {}

Combate.ON = false
-- Sala de práctica para pruebas internas (lote «Combate de práctica»). No depende de ON; en el juego normal, false.
Combate.PRACTICA = true

return Combate
