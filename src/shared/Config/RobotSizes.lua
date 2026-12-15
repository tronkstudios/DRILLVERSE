-- Sitio y medidas del TALLER DE MECHAS del mundo abierto (world/services/RobotYardService).
-- Las tallas de los mechas (XS a XXL), sus precios y sus tiempos de obra están en
-- Shared.Mecha.MechaConfig (campo size y Config.BUILD_SECONDS).
local RobotSizes = {}

-- Parcelas: una por jugador; el mundo abierto admite hasta 60 por servidor. En cada una se ve
-- la obra del mecha que compras y, sin obra, el mecha que llevas equipado (el XXL mide unos 90
-- de alto y pisa unos 30 x 30). Van en PARCEL_COLUMNS columnas, de dos en dos a los lados de
-- cada pasillo, y PARCEL_ROWS filas: 6 x 10 = 60.
RobotSizes.PARCEL = 34
RobotSizes.AISLE = 18
RobotSizes.PARCEL_COLUMNS = 6
RobotSizes.PARCEL_ROWS = 10
RobotSizes.PARCELS = RobotSizes.PARCEL_COLUMNS * RobotSizes.PARCEL_ROWS

-- Plataforma al este de la zona de llegada (centro x, z; la altura la saca el servidor del
-- suelo). Se monta al arrancar, sin tocar el mapa guardado: x de 75 a 375 y z de 730 a 1130.
-- La franja oeste (36 de ancho) es para la tienda. WorldLayout.inYard lee este rectángulo:
-- ahí no salen plantas, rocas sueltas ni enemigos.
RobotSizes.YARD = { x = 225, z = 930, width = 300, depth = 400 }

return RobotSizes
