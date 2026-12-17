-- Sitio y medidas del ASTILLERO DE MECHAS del mundo abierto (world/services/RobotYardService).
-- Las tallas de los mechas (XS a XXL), sus precios y sus tiempos de obra están en
-- Shared.Mecha.MechaConfig (campo size y Config.BUILD_SECONDS).
local RobotSizes = {}

-- Naves de obra: dos filas a los lados de un pasillo. Cada nave se presta al empezar una obra
-- y se libera al acabar (la obra va con la hora real, así que 12 naves dan para 60 jugadores).
-- En la nave se construye una maqueta a escala del mecha: los grandes no cabrían.
RobotSizes.BAYS_PER_ROW = 6
RobotSizes.BAY = 24   -- lado de cada nave
RobotSizes.AISLE = 20 -- ancho del pasillo

-- Plataforma al este de la zona de llegada (centro x, z; la altura la saca el servidor del
-- suelo): tienda al oeste, astillero en medio y plataforma de subida al este.
-- x de 75 a 291, z de 892 a 968. Se monta al arrancar, sin tocar el mapa guardado.
-- WorldLayout.inYard lee este rectángulo: ahí no salen plantas, rocas sueltas ni enemigos.
RobotSizes.YARD = { x = 183, z = 930, width = 216, depth = 76 }

return RobotSizes
