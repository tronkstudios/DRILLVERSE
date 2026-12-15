-- Sitio y medidas del TALLER DE MECHAS del mundo abierto (world/services/RobotYardService).
-- Las tallas de los mechas (XS a XXL), sus precios y sus tiempos de obra están en
-- Shared.Mecha.MechaConfig (campo size y Config.BUILD_SECONDS).
local RobotSizes = {}

-- Parcelas: una por jugador; el mundo abierto admite hasta 60 por servidor.
-- Van en 4 columnas (dos pasillos) de PARCEL_ROWS filas: 4 x 15 = 60. En cada una se ve la obra
-- del mecha que compras y, sin obra, el mecha que llevas equipado.
RobotSizes.PARCEL_ROWS = 15
RobotSizes.PARCELS = 4 * RobotSizes.PARCEL_ROWS

-- Plataforma al este de la zona de llegada (centro x, z; la altura la saca el servidor del
-- suelo). Se monta al arrancar, sin tocar el mapa guardado: x de 75 a 255 y z de 690 a 1170.
-- WorldLayout.inYard lee este rectángulo: ahí no salen plantas, rocas sueltas ni enemigos.
RobotSizes.YARD = { x = 165, z = 930, width = 180, depth = 480 }

return RobotSizes
