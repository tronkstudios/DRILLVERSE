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

------------------------------------------------------------------ NUBES Y ESPACIO
-- Tres capas bien separadas: el suelo, un mar de nubes que hay que atravesar y, encima,
-- el espacio: negro, con estrellas, una estación orbital y planetas que se taladran
-- bloque a bloque hasta su núcleo. Si rompes el núcleo, el planeta estalla.
-- Se sube con los haces de lanzamiento del suelo (WorldLayout.UPDRAFTS).
World.Sky = {
	CLOUD_BOTTOM = 620, CLOUD_TOP = 700, -- capa de nubes: dentro, niebla blanca
	SPACE_START = 1100,                  -- por encima: cielo negro, estrellas y poca gravedad
	-- Haces: te suben y luego te llevan planeando hasta su destino.
	CURRENT_RADIUS = 9, CURRENT_UP = 170, CURRENT_GLIDE = 110,
}

World.Space = {
	FLOOR = 1600,        -- suelo de la estación
	GRAVITY = 55,        -- en el espacio se salta mucho (en el suelo, 196,2)
	BLOCK = 6,           -- tamaño de cada bloque de planeta
	REWARD_MULT = 3,     -- lo del espacio vale el doble que el suelo
	CORE_MULT = 40,      -- el núcleo vale como 40 bloques
	REGEN = 150,         -- segundos hasta que un planeta destruido vuelve a formarse
	STATION = { x = 0, z = 0, r = 72, name = "Estación Orbital" }, -- cabe un servidor lleno (60)
	-- r: radio en bloques. fields: de qué zonas son sus minerales (el primero, la corteza).
	PLANETS = {
		{ name = "Planeta Rubí", x = -300, z = -160, y = 1640, r = 5, fields = { 9, 10 }, color = RGB(214, 84, 72), ring = false },
		{ name = "Planeta Hielo", x = 280, z = -260, y = 1700, r = 6, fields = { 7, 8 }, color = RGB(150, 210, 240), ring = true },
		{ name = "Luna Gris", x = 120, z = 300, y = 1660, r = 3, fields = { 5, 6 }, color = RGB(170, 170, 180), ring = false },
		{ name = "Planeta Jungla", x = -340, z = 260, y = 1720, r = 6, fields = { 3, 4 }, color = RGB(96, 176, 92), ring = false },
		{ name = "Gigante Dorado", x = 40, z = -520, y = 1780, r = 8, fields = { 11, 12 }, color = RGB(236, 186, 76), ring = true },
		{ name = "Planeta Violeta", x = 520, z = 120, y = 1740, r = 5, fields = { 11, 12 }, color = RGB(170, 110, 230), ring = false },
		{ name = "Luna de Lava", x = -560, z = -60, y = 1680, r = 4, fields = { 9, 10 }, color = RGB(255, 120, 50), ring = false },
		{ name = "Planeta Océano", x = -80, z = 560, y = 1760, r = 7, fields = { 1, 2 }, color = RGB(70, 130, 220), ring = true },
	},
}
-- Para servidores de hasta 60 jugadores: además de los 8 de arriba, otros 16 planetas
-- repartidos alrededor, hasta unos 1500 studs de la estación, sin pisarse.
do
	local names = { "Planeta Esmeralda", "Luna Blanca", "Planeta Ámbar", "Planeta Coral", "Luna Turquesa", "Planeta Ceniza",
		"Planeta Cobalto", "Luna Rosada", "Planeta Musgo", "Planeta Granate", "Luna de Cristal", "Planeta Bronce",
		"Planeta Niebla", "Luna Dorada", "Planeta Tormenta", "Planeta Aurora" }
	local colors = { RGB(60, 200, 130), RGB(236, 236, 244), RGB(250, 170, 40), RGB(255, 130, 150), RGB(70, 220, 210), RGB(120, 116, 124),
		RGB(50, 90, 220), RGB(255, 180, 220), RGB(110, 150, 70), RGB(170, 40, 70), RGB(190, 230, 255), RGB(196, 130, 70),
		RGB(200, 210, 220), RGB(255, 220, 90), RGB(90, 100, 160), RGB(140, 255, 200) }
	local fieldPairs = { { 1, 2 }, { 3, 4 }, { 5, 6 }, { 7, 8 }, { 9, 10 }, { 11, 12 } }
	local rng = Random.new(2026)
	local list = World.Space.PLANETS
	local tries = 0
	while #list < 24 and tries < 4000 do
		tries += 1
		local n = #list - 7
		local r = rng:NextInteger(3, 7)
		local angle = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(520, 1450)
		local x, z = math.round(math.cos(angle) * d), math.round(math.sin(angle) * d)
		local y = rng:NextInteger(1600, 1960)
		local ok = true
		for _, other in list do
			local gap = (r + other.r) * 6 + 90
			if (x - other.x) ^ 2 + (z - other.z) ^ 2 + (y - other.y) ^ 2 < gap * gap then
				ok = false
				break
			end
		end
		if ok then
			table.insert(list, { name = names[n], x = x, z = z, y = y, r = r, fields = fieldPairs[(n - 1) % #fieldPairs + 1],
				color = colors[n], ring = r >= 6 and n % 2 == 0 })
		end
	end
end

-- Al entrar en el espacio, una lanzadera de vuelta: la propia estación es zona de extracción.

------------------------------------------------------------------ RECOMPENSAS Y ROCAS
World.REWARD_MULT = 1.5   -- el mundo da más que las zonas: hay riesgo
World.ROCK_RESPAWN = 20
World.VEIN_ROCKS = 6      -- rocas por veta
-- Rocas: no hay sitios fijos. Salen al azar alrededor de cada jugador y se quitan al alejarse.
World.ROCKS_AROUND = 18   -- rocas que se mantienen cerca de cada jugador
-- Servidor lleno (hasta 60): topes para todo el servidor. Con mucha gente cerca, se
-- reparten las mismas rocas y enemigos entre todos en vez de multiplicarse.
World.MAX_PLAYERS = 60
World.MAX_WILD_ROCKS = 650
World.MAX_ENEMIES = 170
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
