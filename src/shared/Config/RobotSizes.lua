-- Robots grandes por tallas (mundo abierto). Se compran en el TALLER DE ROBOTS, junto a la
-- zona de llegada, y se construyen en tu parcela durante un rato (también sin estar conectado:
-- la obra va con la hora real). Cuando están listos se ponen a trabajar solos:
--   * XS, S, M y L farmean por el suelo, alrededor de la base, picando las vetas de robot.
--   * XL y XXL despegan desde su parcela y se van a taladrar planetas al espacio.
-- Lo que sacan va directo a tus monedas (con tus multiplicadores) mientras estés en el mundo.
--
-- scale  = tamaño del modelo (1 = unos 5 studs de alto)
-- build  = segundos de obra
-- price  = monedas
-- income = monedas por segundo de trabajo (cobra al acabar cada tanda de `cycle` segundos)
-- speed  = studs por segundo andando o volando
-- space  = true si va al espacio
-- style  = forma del modelo (ver BigRobotModels): "rover", "walker", "flyer"
local RGB = Color3.fromRGB

local RobotSizes = {}

RobotSizes.MAX_ROBOTS = 8  -- robots grandes por jugador (sin contar el que está en obra)
-- Parcelas de obra: una por jugador; el mundo abierto admite hasta 60 por servidor.
-- Van en 4 columnas (dos pasillos) de ROWS filas: 4 x 15 = 60.
RobotSizes.PARCEL_ROWS = 15
RobotSizes.PARCELS = 4 * RobotSizes.PARCEL_ROWS

RobotSizes.SIZES = {
	XS  = { order = 1, name = "XS",  scale = 1,   build = 45,    price = 4000,       income = 6,      cycle = 5,  speed = 9,  space = false, color = RGB(150, 200, 120) },
	S   = { order = 2, name = "S",   scale = 1.6, build = 150,   price = 45000,      income = 45,     cycle = 6,  speed = 11, space = false, color = RGB(90, 190, 220) },
	M   = { order = 3, name = "M",   scale = 2.5, build = 480,   price = 500000,     income = 380,    cycle = 7,  speed = 13, space = false, color = RGB(110, 130, 255) },
	L   = { order = 4, name = "L",   scale = 3.8, build = 1500,  price = 6000000,    income = 3600,   cycle = 8,  speed = 15, space = false, color = RGB(190, 100, 255) },
	XL  = { order = 5, name = "XL",  scale = 5.6, build = 3600,  price = 80000000,   income = 40000,  cycle = 9,  speed = 70, space = true,  color = RGB(255, 170, 40) },
	XXL = { order = 6, name = "XXL", scale = 8,   build = 7200,  price = 1000000000, income = 420000, cycle = 10, speed = 90, space = true,  color = RGB(255, 70, 110) },
}
RobotSizes.ORDER = { "XS", "S", "M", "L", "XL", "XXL" }

-- Catálogo: un robot por talla. body/accent/glow = colores del modelo.
local list = {
	{ id = "Chispa",   name = "Chispa",          size = "XS",  style = "rover",  body = RGB(240, 190, 60),  accent = RGB(70, 76, 90),   glow = RGB(120, 230, 255),
		text = "Rover de bolsillo. Corretea por la base picando vetas pequeñas." },
	{ id = "Picatron", name = "Picatrón",        size = "S",   style = "rover",  body = RGB(90, 170, 220),  accent = RGB(56, 62, 78),   glow = RGB(255, 220, 90),
		text = "Oruga minera con brazo taladro. No se cansa nunca." },
	{ id = "Excavon",  name = "Excavón",         size = "M",   style = "walker", body = RGB(230, 120, 50),  accent = RGB(64, 66, 76),   glow = RGB(130, 255, 170),
		text = "Andador de obra. Abre vetas grandes a taladrazos." },
	{ id = "Tritura",  name = "Tritura",         size = "L",   style = "walker", body = RGB(150, 90, 220),  accent = RGB(50, 48, 64),   glow = RGB(255, 120, 220),
		text = "Gigante de la base. Cada paso hace temblar el suelo." },
	{ id = "Orbitron", name = "Orbitrón",        size = "XL",  style = "flyer",  body = RGB(235, 238, 245), accent = RGB(240, 140, 40), glow = RGB(110, 200, 255),
		text = "Despega al espacio y taladra planetas desde la órbita." },
	{ id = "Coloso",   name = "Coloso Estelar",  size = "XXL", style = "flyer",  body = RGB(44, 46, 64),    accent = RGB(255, 200, 60), glow = RGB(255, 80, 120),
		text = "El más grande. Perfora planetas enteros con su láser." },
}

RobotSizes.list = list
RobotSizes.byId = {}
for i, def in list do
	def.order = i
	def.sizeDef = RobotSizes.SIZES[def.size]
	RobotSizes.byId[def.id] = def
end

------------------------------------------------------------------ SITIOS
-- Taller: plataforma de obra al este de la zona de llegada (centro x, z; la altura la saca
-- el servidor del suelo). Se monta al arrancar, sin tocar el mapa guardado. A lo largo
-- (norte-sur) para que quepan las 60 parcelas: x de 75 a 255 y z de 690 a 1170.
-- WorldBuilder no pone plantas ni piedras dentro de este rectángulo (más un margen).
RobotSizes.YARD = { x = 165, z = 930, width = 180, depth = 480 }
-- Campo de los robots de tierra: franja alrededor del taller (de `inner` a `outer` studs del
-- borde de la plataforma) con vetas que solo pican ellos.
RobotSizes.FIELD = { inner = 10, outer = 130, veins = 70, respawn = 25 }
-- Espacio: suben hasta World.Space.FLOOR y van a los planetas de World.Space.PLANETS,
-- apuntando el láser a sus bloques (etiqueta "PlanetBlock"). Sin espacio en el mundo, van a
-- un cinturón de asteroides propio a esta altura sobre el taller.
RobotSizes.SPACE = { height = 1800, belt = 10, beltRadius = 260 }

return RobotSizes
