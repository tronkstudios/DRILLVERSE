-- Mundo abierto: un place aparte dentro de la misma experiencia.
-- Se entra por la puerta "MUNDO ABIERTO" del valle de las minas y se vuelve por el portal
-- del campamento. Los datos son los mismos (mismo DataStore).
--
-- ANTES DE PUBLICAR: crea el place en el Creator Dashboard (Experiencia > Places > Añadir)
-- y pon aquí los dos ids. Con 0 la puerta avisa de que falta y no viaja.
local V, RGB = Vector3.new, Color3.fromRGB

local World = {}

World.PLACE_ID = 83856779197585      -- id del place del mundo abierto
World.MAIN_PLACE_ID = 105066796348766 -- id del place principal (el de las minas)
World.IS_WORLD = false  -- lo pone a true WorldSetup.apply() en el place del mundo

------------------------------------------------------------------ PUERTA DEL JUEGO PRINCIPAL
-- Al principio del valle de las minas, junto al camino, mirando al camino (-X).
World.GATE = {
	cf = CFrame.lookAt(V(58, 0, 158), V(0, 0, 158)),
	-- Ramal de tierra hasta la puerta y explanada delante (MapMines los añade a sus caminos).
	paths = { { 6, { { 8, 158, 0 }, { 44, 158, 0 } } }, { 14, { { 44, 158, 0 }, { 76, 158, 0 } } } },
}

------------------------------------------------------------------ MAPA
-- Mundo a pie (estilo Pradera): de X0 a X1 y de Z0 a Z1. Al norte (Z0) se abre el paso a la
-- base de mechas, que ocupa 960 x 1120 hacia -Z, y el espacio va 1800 por encima.
World.VERSION = 3 -- súbela al cambiar el mapa para que se reconstruya
-- SCALE: el trazado está dibujado en unidades de diseño y se multiplica por esto. Con 2 el
-- mundo a pie mide 2304 x 2304 (cuatro veces la superficie de la primera versión).
World.SCALE = 2
local S = World.SCALE
World.X0, World.X1, World.Z0, World.Z1 = -576 * S, 576 * S, -560 * S, 592 * S
World.MECHA_FLOOR = 12 -- altura del suelo en la entrada de la base de mechas

-- Zonas de extracción: los únicos sitios hechos por alguien en todo el mapa. Son seguras
-- (sin PvP ni enemigos) y su portal te devuelve al lobby con lo que lleves en la mochila.
-- Si mueres fuera, la mochila se queda en el mundo. La primera es donde apareces.
--   x, z en unidades de diseño (se multiplican por SCALE), h = altura del suelo.
World.EXTRACT_RADIUS = 26
World.EXTRACTS = {
	{ x = 0, z = 452, h = 4, name = "Extracción del Prado" },
	{ x = -440, z = 300, h = 8, name = "Extracción del Bosque" },
	{ x = 452, z = 236, h = 2, name = "Extracción de la Playa" },
	{ x = 150, z = 60, h = 6, name = "Extracción del Lago" },
	{ x = -410, z = -240, h = 20, name = "Extracción del Cañón" },
	{ x = 240, z = -170, h = 18, name = "Extracción de la Ceniza" },
	{ x = 0, z = -420, h = 16, name = "Extracción del Cristal" },
}
for _, e in World.EXTRACTS do
	e.x *= S
	e.z *= S
	e.position = V(e.x, e.h, e.z)
end
-- La de llegada (se sigue llamando CAMP por los módulos que ya la usaban).
local first = World.EXTRACTS[1]
World.CAMP = { center = first.position, radius = World.EXTRACT_RADIUS, spawn = first.position + V(0, 0, -8), portal = first.position + V(0, 0, 16) }

-- Biomas. Cada uno con su suelo, su vegetación, sus enemigos y su ambiente.
--   fields = zonas del juego principal cuyos minerales salen aquí (hay que tenerlas abiertas
--   para picarlos). levels = nivel de combate de sus enemigos. height = altura base.
--   clock/fog/tint = ambiente que se pone al entrar (WorldController).
World.Regions = {
	{ id = 1, key = "meadow", name = "Prado Salvaje", center = V(-190 * S, 0, 330 * S), height = 4, fields = { 1, 2 }, levels = { 1, 10 },
		accent = RGB(255, 206, 90), clock = 14, fog = RGB(206, 222, 236), tint = RGB(255, 246, 228) },
	{ id = 2, key = "forest", name = "Bosque Profundo", center = V(-440 * S, 0, 250 * S), height = 8, fields = { 2, 3 }, levels = { 6, 16 },
		accent = RGB(140, 230, 160), clock = 15.2, fog = RGB(170, 196, 182), tint = RGB(232, 246, 236) },
	{ id = 3, key = "swamp", name = "Pantano Brumoso", center = V(200 * S, 0, 400 * S), height = 2, fields = { 3, 4 }, levels = { 10, 20 },
		accent = RGB(170, 220, 110), clock = 16.5, fog = RGB(150, 168, 140), tint = RGB(228, 240, 214) },
	{ id = 4, key = "beach", name = "Playa Turquesa", center = V(450 * S, 0, 300 * S), height = 2, fields = { 4, 5 }, levels = { 14, 24 },
		accent = RGB(90, 220, 230), clock = 13.5, fog = RGB(200, 230, 240), tint = RGB(255, 250, 236) },
	{ id = 5, key = "mushroom", name = "Bosque de Setas Gigantes", center = V(330 * S, 0, 70 * S), height = 8, fields = { 5, 6 }, levels = { 18, 28 },
		accent = RGB(220, 140, 255), clock = 17.4, fog = RGB(196, 170, 210), tint = RGB(246, 230, 255) },
	{ id = 6, key = "desert", name = "Cañón Ocre", center = V(-390 * S, 0, -50 * S), height = 14, fields = { 6, 7 }, levels = { 22, 32 },
		accent = RGB(255, 150, 80), clock = 16.6, fog = RGB(236, 206, 170), tint = RGB(255, 236, 214) },
	{ id = 7, key = "snow", name = "Picos Helados", center = V(-350 * S, 0, -390 * S), height = 24, fields = { 8, 9 }, levels = { 28, 40 },
		accent = RGB(150, 210, 255), clock = 12.5, fog = RGB(214, 228, 242), tint = RGB(236, 244, 255) },
	{ id = 8, key = "volcano", name = "Tierras de Lava", center = V(340 * S, 0, -330 * S), height = 18, fields = { 9, 10 }, levels = { 36, 48 },
		accent = RGB(255, 110, 50), clock = 18.2, fog = RGB(120, 84, 76), tint = RGB(255, 220, 200) },
	{ id = 9, key = "crystal", name = "Valle de Cristal", center = V(0 * S, 0, -330 * S), height = 16, fields = { 11, 12 }, levels = { 44, 58 },
		accent = RGB(200, 160, 255), clock = 11, fog = RGB(206, 196, 236), tint = RGB(244, 236, 255) },
}

------------------------------------------------------------------ CIELO Y ESPACIO
-- Tres capas bien separadas: el suelo, una capa de nubes que hay que atravesar, las islas
-- del cielo (con vetas que solo se alcanzan volando o por la corriente de viento) y, muy
-- arriba, el espacio de los mechas (MechaConfig.SPACE_HEIGHT sobre la base).
World.Sky = {
	CLOUD_BOTTOM = 620, CLOUD_TOP = 700, -- capa de nubes: dentro, niebla blanca
	ISLANDS_Y = 900,                     -- altura media de las islas
	SPACE_START = 1500,                  -- por encima: cielo negro y estrellas
	REWARD_MULT = 2.5,                   -- las vetas del cielo valen más (x2,5 en vez de x1,5)
	ISLAND_FIELDS = { 10, 11, 12 },
	ROCKS_PER_ISLAND = 5, -- rocas sueltas que se mantienen en cada isla con alguien cerca
	-- Corrientes de viento: te suben y te llevan planeando hasta la isla de destino.
	CURRENT_RADIUS = 9, CURRENT_UP = 120, CURRENT_GLIDE = 95,
}
-- Archipiélago del cielo: tres alturas de islas y, en lo más alto, la Ciudadela.
-- Corrientes de viento las unen (WorldLayout.UPDRAFTS): desde el lago sube la primera y
-- de cada isla sale una hacia la siguiente, más alta.
--   kind: "meadow" pradera, "garden" jardín con flores, "falls" con cascada, "ruins" con
--   ruinas, "crystal" de cristal, "citadel" la Ciudadela.
World.SkyIslands = {
	{ x = -40 * S, z = -40 * S, y = 880, r = 48, name = "Isla del Viento", kind = "meadow" },
	{ x = 150 * S, z = -150 * S, y = 920, r = 40, name = "Isla de los Ecos", kind = "ruins" },
	{ x = -250 * S, z = 60 * S, y = 900, r = 44, name = "Isla Colgante", kind = "falls" },
	{ x = 80 * S, z = 200 * S, y = 940, r = 38, name = "Isla del Arcoíris", kind = "garden" },
	{ x = 330 * S, z = 160 * S, y = 960, r = 46, name = "Isla del Trueno", kind = "crystal" },
	{ x = -200 * S, z = -330 * S, y = 950, r = 40, name = "Isla Perdida", kind = "ruins" },
	{ x = -420 * S, z = -120 * S, y = 1020, r = 42, name = "Jardín Flotante", kind = "garden" },
	{ x = 420 * S, z = -120 * S, y = 1040, r = 36, name = "Peñón de las Águilas", kind = "falls" },
	{ x = -120 * S, z = 330 * S, y = 1060, r = 36, name = "Isla de los Faroles", kind = "meadow" },
	{ x = 260 * S, z = -380 * S, y = 1080, r = 38, name = "Isla Espejo", kind = "crystal" },
	{ x = -360 * S, z = 280 * S, y = 1100, r = 42, name = "Cascadas Altas", kind = "falls" },
	{ x = 400 * S, z = 380 * S, y = 1110, r = 36, name = "Isla del Ocaso", kind = "garden" },
	{ x = -300 * S, z = -470 * S, y = 1180, r = 34, name = "Isla Estrella", kind = "crystal" },
	{ x = 120 * S, z = 400 * S, y = 1190, r = 34, name = "Isla Lunar", kind = "ruins" },
	{ x = 0, z = -100 * S, y = 1260, r = 86, name = "Ciudadela del Cielo", kind = "citadel" },
}

------------------------------------------------------------------ RECOMPENSAS Y ROCAS
World.REWARD_MULT = 1.5   -- el mundo da más que las zonas: hay riesgo
World.ROCK_RESPAWN = 20
World.VEIN_ROCKS = 6      -- rocas por veta
-- Rocas: no hay sitios fijos. Salen al azar alrededor de cada jugador y se quitan al alejarse.
World.ROCKS_AROUND = 18   -- rocas que se mantienen cerca de cada jugador
World.ROCKS_RANGE = 180   -- hasta esta distancia
World.ROCKS_FORGET = 420  -- más lejos de todos los jugadores, se quitan

------------------------------------------------------------------ ENEMIGOS (estilo Cube World)
-- Rondan por su región; los campamentos y los jefes vuelven a salir al rato.
World.Enemies = {
	[1] = {
		{ name = "Cubo Musgoso", body = RGB(120, 156, 84), accent = RGB(255, 214, 90), size = 4.5 },
		{ name = "Topo Rocoso", body = RGB(150, 128, 104), accent = RGB(255, 170, 90), size = 4 },
		boss = { name = "Rey del Prado", body = RGB(104, 140, 70), accent = RGB(255, 230, 120), size = 11 },
	},
	[2] = {
		{ name = "Tronco Andante", body = RGB(108, 80, 58), accent = RGB(130, 230, 140), size = 5 },
		{ name = "Lobo de Bloques", body = RGB(120, 118, 124), accent = RGB(200, 240, 200), size = 4.4 },
		boss = { name = "Guardián del Bosque", body = RGB(72, 100, 70), accent = RGB(160, 255, 170), size = 12 },
	},
	[3] = {
		{ name = "Sapo de Lodo", body = RGB(98, 112, 70), accent = RGB(200, 240, 110), size = 4.6 },
		{ name = "Raíz Podrida", body = RGB(88, 76, 62), accent = RGB(170, 220, 110), size = 5.2 },
		boss = { name = "Bruja del Pantano", body = RGB(70, 84, 60), accent = RGB(190, 255, 120), size = 11 },
	},
	[4] = {
		{ name = "Cangrejo Cubo", body = RGB(220, 120, 96), accent = RGB(255, 230, 200), size = 4.2 },
		{ name = "Concha Andante", body = RGB(236, 210, 180), accent = RGB(90, 220, 230), size = 4.8 },
		boss = { name = "Capitán Coral", body = RGB(230, 110, 120), accent = RGB(110, 240, 240), size = 12 },
	},
	[5] = {
		{ name = "Seta Gruñona", body = RGB(196, 88, 84), accent = RGB(255, 240, 220), size = 4.2 },
		{ name = "Esporín", body = RGB(160, 120, 200), accent = RGB(240, 200, 255), size = 3.8 },
		boss = { name = "Gran Hongo", body = RGB(150, 90, 170), accent = RGB(255, 170, 255), size = 13 },
	},
	[6] = {
		{ name = "Escarabajo Ocre", body = RGB(196, 132, 80), accent = RGB(255, 120, 60), size = 4.6 },
		{ name = "Golem de Arenisca", body = RGB(210, 170, 120), accent = RGB(255, 200, 110), size = 6 },
		boss = { name = "Coloso del Cañón", body = RGB(170, 100, 70), accent = RGB(255, 110, 50), size = 13 },
	},
	[7] = {
		{ name = "Cubo de Escarcha", body = RGB(200, 224, 240), accent = RGB(120, 200, 255), size = 4.8 },
		{ name = "Yeti Cuadrado", body = RGB(236, 240, 246), accent = RGB(160, 150, 255), size = 6.5 },
		boss = { name = "Señor del Hielo", body = RGB(150, 190, 230), accent = RGB(200, 240, 255), size = 14 },
	},
	[8] = {
		{ name = "Ascua Rabiosa", body = RGB(70, 58, 60), accent = RGB(255, 120, 40), size = 4.4 },
		{ name = "Golem de Magma", body = RGB(90, 60, 54), accent = RGB(255, 80, 30), size = 6.5 },
		boss = { name = "Corazón del Volcán", body = RGB(60, 40, 40), accent = RGB(255, 140, 40), size = 15 },
	},
	[9] = {
		{ name = "Centinela de Cristal", body = RGB(170, 150, 220), accent = RGB(230, 210, 255), size = 5 },
		{ name = "Prisma Errante", body = RGB(130, 190, 220), accent = RGB(255, 200, 255), size = 4.4 },
		boss = { name = "Reina Prisma", body = RGB(150, 120, 210), accent = RGB(255, 230, 255), size = 15 },
	},
	sky = {
		{ name = "Nubícola", body = RGB(236, 240, 250), accent = RGB(130, 200, 255), size = 4.6 },
		{ name = "Halcón de Bloques", body = RGB(150, 140, 170), accent = RGB(255, 230, 130), size = 4.2 },
	},
}
World.SKY_LEVELS = { 46, 60 }
-- Enemigos: tampoco tienen sitio fijo. Salen en grupos al azar alrededor de cada jugador.
World.ENEMIES_AROUND = 9        -- enemigos vivos que se mantienen cerca de cada jugador
World.ENEMY_RANGE = { 90, 190 } -- salen entre estas dos distancias del jugador
World.SMALL_SHARE = 0.45        -- parte de los grupos que son manadas de enemigos pequeños
World.SMALL_PACK = 4            -- crías por manada
World.CAMP_ENEMIES = 4       -- por campamento enemigo
World.ENEMY_RESPAWN = 35
World.BOSS_RESPAWN = 180
World.BOSS_LEVEL_BONUS = 6

------------------------------------------------------------------ MECHAS
World.Mecha = {
	FLY_SPEED = 95,        -- studs/s; se multiplica por la raíz de la escala del mecha
	FLY_BOOST = 2.2,       -- con turbo (Shift / L3)
	CLIMB_SPEED = 80,
	STRIKE_COOLDOWN = 0.8,
	STRIKE_REACH = 14,     -- + 10 por cada punto de escala
	SLAM_SPEED = 60,       -- velocidad de caída para que el aterrizaje sea un pisotón
	SLAM_RADIUS = 12,      -- + 8 por cada punto de escala
	MECH_DAMAGE = 1.2,     -- daño de mecha a mecha = poder del atacante * esto
}

return World
