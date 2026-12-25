-- Sonidos y música de Drillverse. Todo con licencia para usarse en Roblox: Pro Sound Effects y
-- APM Music (biblioteca oficial), sonidos de interfaz de Roblox y sonidos incorporados del motor.
-- Los volúmenes salen de medir cada toma en Play (PlaybackLoudness), no a ojo.
local Assets = {}

local LAND = "rbxasset://sounds/action_jump_land.mp3"

-- Tomas: { id, segundo en el que empieza el ataque, ganancia }
local PICK = { { 9103759039, 0.09, 1.1 }, { 9103759121, 0.02, 1.1 }, { 9118628772, 0, 0.8 } } -- pico en roca
local CRUNCH = { { 9125869504, 0, 1.5 }, { 9125869495, 0, 1.5 }, { 9125869138, 0.12, 2 } } -- roca que cruje
local CLINK = { { 9114596112, 0.15, 1 }, { 9114595903, 0.09, 1.9 }, { 9114597147, 0.07, 1 }, { 9114596664, 0.26, 0.9 } } -- cristal
local CLANG = { { 9125672726, 0, 1 }, { 9119072660, 0, 0.34 }, { 9116673678, 0, 0.28 } } -- metal
local ICE = { { 9114858583, 0.5, 0.6 } } -- bloque de hielo que cruje
local CUBES = { { 9114863539, 0.12, 1.5 } } -- trozos de hielo que caen
local FIRE = { { 9117983605, 0.42, 0.55 }, { 9117985933, 0.3, 0.8 } } -- llamarada
local SPARK = { { 9116279339, 0, 2.5 }, { 9114237705, 0.82, 3.5 } } -- chispazo
local RUBBLE = { { 9118612665, 0.11, 0.55 }, { 9118614718, 0.18, 0.5 } } -- escombro que cae
local SLAM = { { 9118617342, 0.1, 0.4 } } -- golpe grande de roca
local GLASS = { { 9118763010, 0.87, 1 }, { 9118763011, 1.03, 1 }, { 9119913393, 1, 0.55 } } -- cristal que estalla
local SHIMMER = { { 9126073011, 0.3, 2.5 } } -- destello
local POP = { { 15675055424, 0, 1 } }
local DING = { { 17208361335, 0.01, 1 } }
local STINGER = { { 15675043410, 0.01, 1 } }
local COINS = { { 9113849583, 0.02, 0.8 } }
local WEIGHT = { { LAND, 0, 1 } } -- cuerpo grave
-- Las mismas tomas para Shared/Firmas, que compone con ellas el sonido propio de cada hallazgo.
Assets.Takes = { CLINK = CLINK, CLANG = CLANG, FIRE = FIRE, SPARK = SPARK, SLAM = SLAM, GLASS = GLASS, SHIMMER = SHIMMER, POP = POP, DING = DING, COINS = COINS }

-- Sounds[nombre] = { layers = { capa... }, gap = s mínimos entre repeticiones, duck = s que baja la música }
-- capa = { takes, volume, speed, vary = variación de tono, cut = s antes de fundir la cola, delay = s }
Assets.Sounds = {
	-- Golpes: ataque del material + cuerpo grave corto
	hit_stone = { layers = { { takes = PICK, volume = 0.95, vary = 0.06 }, { takes = WEIGHT, volume = 0.3, speed = 0.8, vary = 0.08, cut = 0.15 } } },
	hit_crystal = { layers = { { takes = CLINK, volume = 1, speed = 1.25, vary = 0.08, cut = 0.5 }, { takes = PICK, volume = 0.4, speed = 1.2 } } },
	hit_ice = { layers = { { takes = CLINK, volume = 0.6, speed = 0.85, vary = 0.06, cut = 0.35 }, { takes = ICE, volume = 0.45, speed = 1.3, vary = 0.1, cut = 0.22 } } },
	hit_metal = { layers = { { takes = CLANG, volume = 0.55, vary = 0.06, cut = 0.45 }, { takes = PICK, volume = 0.45 } } },
	hit_lava = { layers = { { takes = PICK, volume = 0.9, speed = 0.75, vary = 0.06 }, { takes = FIRE, volume = 0.22, speed = 1.3, vary = 0.1, cut = 0.25 }, { takes = WEIGHT, volume = 0.35, speed = 0.6, cut = 0.2 } } },
	hit_cosmic = { layers = { { takes = CLINK, volume = 0.7, speed = 1.6, vary = 0.12, cut = 0.35 }, { takes = SPARK, volume = 0.3, speed = 1.2, vary = 0.12, cut = 0.2 }, { takes = PICK, volume = 0.4, speed = 0.9 } } },
	-- Crujido que crece según cede la roca
	crack_stone = { layers = { { takes = CRUNCH, volume = 1.3, vary = 0.08, cut = 0.4 } } },
	crack_crystal = { layers = { { takes = ICE, volume = 0.5, speed = 1.5, vary = 0.1, cut = 0.25 } } },
	crack_ice = { layers = { { takes = ICE, volume = 0.6, speed = 1.1, vary = 0.1, cut = 0.3 } } },
	crack_metal = { layers = { { takes = CRUNCH, volume = 1.1, speed = 1.2, vary = 0.08, cut = 0.35 } } },
	crack_lava = { layers = { { takes = CRUNCH, volume = 1.3, speed = 0.75, vary = 0.08, cut = 0.45 } } },
	crack_cosmic = { layers = { { takes = SPARK, volume = 0.35, speed = 0.9, vary = 0.1, cut = 0.3 } } },
	-- Cambio de etapa de fractura: cuerpo grave bajo el crujido
	stage = { layers = { { takes = SLAM, volume = 0.45, vary = 0.04, cut = 0.35 }, { takes = WEIGHT, volume = 0.4, speed = 0.6, cut = 0.25 } } },
	-- Rotura: golpe seco + material + escombro que cae
	break_stone = { layers = { { takes = SLAM, volume = 0.95 }, { takes = RUBBLE, volume = 0.75, cut = 1.1 }, { takes = WEIGHT, volume = 0.7, speed = 0.5, cut = 0.3 } } },
	break_crystal = { layers = { { takes = GLASS, volume = 0.7, speed = 1.15, cut = 1.2 }, { takes = SLAM, volume = 0.5, speed = 1.2 }, { takes = CLINK, volume = 0.6, speed = 1.5, delay = 0.12, vary = 0.1 }, { takes = CLINK, volume = 0.45, speed = 1.9, delay = 0.22, vary = 0.1 } } },
	break_ice = { layers = { { takes = ICE, volume = 1, cut = 0.9 }, { takes = GLASS, volume = 0.5, speed = 0.9, cut = 0.9 }, { takes = SLAM, volume = 0.5 }, { takes = CUBES, volume = 0.6, delay = 0.15, cut = 0.8 } } },
	break_metal = { layers = { { takes = CLANG, volume = 1, speed = 0.8 }, { takes = SLAM, volume = 0.7 }, { takes = RUBBLE, volume = 0.45, speed = 1.15, cut = 0.9 } } },
	break_lava = { layers = { { takes = SLAM, volume = 0.95, speed = 0.8 }, { takes = FIRE, volume = 0.8, cut = 0.9 }, { takes = RUBBLE, volume = 0.6, speed = 0.85, cut = 1.1 } } },
	break_cosmic = { layers = { { takes = SPARK, volume = 0.8, speed = 0.8, cut = 0.8 }, { takes = SLAM, volume = 0.6 }, { takes = CLINK, volume = 0.7, speed = 1.8, delay = 0.1, vary = 0.1 } } },
	-- MATERIALES NUEVOS (19-12, Josemi: «todo suena igual»). Se usan solo para el sonido (Assets.RockSound):
	-- lo que se ve al picar sigue con RockMaterial. Mismas tomas de siempre, mezcladas de otra forma.
	-- Blando (arcilla, musgo, esporas): golpe sordo, sin brillo.
	hit_soft = { layers = { { takes = PICK, volume = 0.7, speed = 0.72, vary = 0.06, cut = 0.18 }, { takes = WEIGHT, volume = 0.45, speed = 0.9, vary = 0.08, cut = 0.15 } } },
	crack_soft = { layers = { { takes = CRUNCH, volume = 0.9, speed = 0.8, vary = 0.08, cut = 0.3 } } },
	break_soft = { layers = { { takes = RUBBLE, volume = 0.8, speed = 0.8, cut = 1 }, { takes = WEIGHT, volume = 0.8, speed = 0.6, cut = 0.3 }, { takes = POP, volume = 0.5, speed = 0.6, vary = 0.04, cut = 0.2 } } },
	-- Madera (corteza): toc hueco.
	hit_wood = { layers = { { takes = POP, volume = 0.7, speed = 0.55, vary = 0.08, cut = 0.2 }, { takes = PICK, volume = 0.45, speed = 0.85 } } },
	crack_wood = { layers = { { takes = CRUNCH, volume = 1, speed = 1.25, vary = 0.08, cut = 0.3 } } },
	break_wood = { layers = { { takes = SLAM, volume = 0.8, speed = 1.25 }, { takes = POP, volume = 0.6, speed = 0.5, cut = 0.25 }, { takes = RUBBLE, volume = 0.5, speed = 1.2, cut = 0.8 } } },
	-- Concha y perla: tintineo corto y quebradizo.
	hit_shell = { layers = { { takes = CLINK, volume = 0.55, speed = 0.8, vary = 0.06, cut = 0.3 }, { takes = PICK, volume = 0.5, speed = 1.25 } } },
	crack_shell = { layers = { { takes = ICE, volume = 0.4, speed = 1.7, vary = 0.1, cut = 0.2 } } },
	break_shell = { layers = { { takes = GLASS, volume = 0.55, speed = 1.4, cut = 0.9 }, { takes = SLAM, volume = 0.45, speed = 1.35 }, { takes = CLINK, volume = 0.5, speed = 1.2, delay = 0.1, vary = 0.08 } } },
	-- Carbón: crujiente, se desmigaja.
	hit_coal = { layers = { { takes = PICK, volume = 0.85, speed = 0.9, vary = 0.06 }, { takes = CRUNCH, volume = 0.6, speed = 1.3, vary = 0.08, cut = 0.15 } } },
	crack_coal = { layers = { { takes = CRUNCH, volume = 1.2, speed = 1.15, vary = 0.08, cut = 0.35 } } },
	break_coal = { layers = { { takes = SLAM, volume = 0.8, speed = 1.1 }, { takes = RUBBLE, volume = 0.8, speed = 1.25, cut = 1 }, { takes = CRUNCH, volume = 0.7, cut = 0.4 } } },
	-- Brillo de rareza: un «tin» flojito encima de cada golpe a una roca rara, épica o legendaria. Así se
	-- oye que esa roca es especial mientras la picas. Es adorno (importancia 1): nunca tapa lo demás.
	shine_3 = { gap = 0.09, priority = 1, layers = { { takes = CLINK, volume = 0.16, speed = 2, vary = 0.02, cut = 0.25 } } },
	shine_4 = { gap = 0.09, priority = 1, layers = { { takes = CLINK, volume = 0.18, speed = 2.4, vary = 0.02, cut = 0.25 }, { takes = DING, volume = 0.12, speed = 1.5, vary = 0, cut = 0.3 } } },
	shine_5 = { gap = 0.3, priority = 1, layers = { { takes = DING, volume = 0.18, speed = 2, vary = 0, cut = 0.35 }, { takes = SHIMMER, volume = 0.12, vary = 0, cut = 0.5 } } },
	-- Remate de la racha y recogida
	streak = { layers = { { takes = DING, volume = 0.34, vary = 0, cut = 0.6 } } },
	-- Cada 10 rocas seguidas: una escalera de cristales que sube y un golpe grave (antes era el mismo
	-- «tarán» que los premios y la zona nueva).
	streak_big = { gap = 1, priority = 3, layers = {
		{ takes = SLAM, volume = 0.5, speed = 0.8, vary = 0 },
		{ takes = CLINK, volume = 0.45, speed = 1, vary = 0, cut = 0.3 },
		{ takes = CLINK, volume = 0.45, speed = 1.12, vary = 0, delay = 0.05, cut = 0.3 },
		{ takes = CLINK, volume = 0.45, speed = 1.26, vary = 0, delay = 0.1, cut = 0.3 },
		{ takes = CLINK, volume = 0.5, speed = 1.5, vary = 0, delay = 0.15, cut = 0.3 },
		{ takes = CLINK, volume = 0.55, speed = 2, vary = 0, delay = 0.2, cut = 0.5 },
	} },
	pickup = { layers = { { takes = POP, volume = 0.32, vary = 0.01, cut = 0.12 } } },
	-- Economía
	sell = { layers = { { takes = { { 9113728049, 0.42, 1.6 } }, volume = 0.9, vary = 0.01 }, { takes = COINS, volume = 0.8, vary = 0.03, delay = 0.08 } } },
	-- Venta según lo que ganas (SoundController.sold): encima de «sell», una cascada de monedas si es buena
	-- y, si es de las mejores, además un «ka-ching» que sube y un destello. Lo normal sigue siendo corto.
	sell_more = { gap = 0.3, priority = 3, layers = { { takes = COINS, volume = 0.6, speed = 1.1, vary = 0.02, delay = 0.2, cut = 0.6 }, { takes = COINS, volume = 0.5, speed = 1.25, vary = 0.02, delay = 0.34, cut = 0.6 } } },
	sell_big = { gap = 1, priority = 3, duck = 2, layers = {
		{ takes = COINS, volume = 0.6, speed = 0.9, vary = 0, delay = 0.2, cut = 0.8 },
		{ takes = COINS, volume = 0.55, speed = 1.1, vary = 0, delay = 0.32, cut = 0.8 },
		{ takes = COINS, volume = 0.5, speed = 1.3, vary = 0, delay = 0.44, cut = 0.8 },
		{ takes = DING, volume = 0.45, speed = 1.5, vary = 0, delay = 0.5 },
		{ takes = DING, volume = 0.5, speed = 2, vary = 0, delay = 0.6, cut = 0.9 },
		{ takes = SHIMMER, volume = 0.45, vary = 0, delay = 0.55, cut = 1.2 },
	} },
	buy = { family = "compra", rank = 1, layers = { { takes = DING, volume = 0.45, vary = 0.01 }, { takes = COINS, volume = 0.35, cut = 0.5 } } },
	-- Mejora o taladro nuevo: dos notas que suben y monedas. Si suena a la vez que "buy" (misma familia), manda este.
	upgrade = { family = "compra", rank = 2, gap = 0.25, layers = { { takes = DING, volume = 0.5, speed = 1.12, vary = 0 }, { takes = DING, volume = 0.4, speed = 1.5, vary = 0, delay = 0.1 }, { takes = COINS, volume = 0.4, delay = 0.05, cut = 0.5 } } },
	-- Zona o puerta que se abre: más solemne que una compra, baja un poco la música.
	unlock = { gap = 0.8, duck = 1.6, layers = { { takes = STINGER, volume = 0.6, vary = 0 }, { takes = DING, volume = 0.4, speed = 1.33, vary = 0, delay = 0.12 }, { takes = SHIMMER, volume = 0.35, vary = 0, delay = 0.1, cut = 1.2 } } },
	-- Aviso suave (no es un error): una nota grave y corta.
	notice = { gap = 0.5, layers = { { takes = POP, volume = 0.45, speed = 0.8, vary = 0.01, cut = 0.25 } } },
	-- Interfaz
	click = { layers = { { takes = { { 15675059323, 0.01, 1 } }, volume = 0.45, vary = 0.03 } } },
	error = { gap = 0.6, layers = { { takes = { { 15675075163, 0, 1.6 } }, volume = 0.9, speed = 0.85, vary = 0 } } },
	-- Mochila llena / no se puede picar. gap 1 s: suena al momento en cada pulsación nueva
	-- (DrillController) y el aviso del servidor que llega justo después no lo repite.
	-- «No, no»: dos golpes graves que bajan (josemi, 25-12: «el sonido más como de denegación»).
	bag_full = { gap = 0.4, priority = 3, layers = { { takes = { { 15675075163, 0, 1.6 } }, volume = 0.9, speed = 0.66, vary = 0, cut = 0.13 }, { takes = { { 15675075163, 0, 1.6 } }, volume = 1, speed = 0.5, vary = 0, delay = 0.15, cut = 0.3 } } },
	-- Premios. reveal_1 ... reveal_5 = común, poco común, raro, épico, legendario (o mejor)
	-- Misión hecha o premio: redoble de madera, monedas y una nota alta (antes era el mismo «tarán» que
	-- la racha grande, la zona nueva y subir de nivel).
	reward = { gap = 0.5, layers = {
		{ takes = POP, volume = 0.45, speed = 0.7, vary = 0, cut = 0.15 },
		{ takes = POP, volume = 0.45, speed = 0.75, vary = 0, delay = 0.07, cut = 0.15 },
		{ takes = POP, volume = 0.5, speed = 0.8, vary = 0, delay = 0.14, cut = 0.15 },
		{ takes = DING, volume = 0.5, speed = 1.33, vary = 0, delay = 0.22 },
		{ takes = COINS, volume = 0.45, vary = 0.02, delay = 0.22, cut = 0.6 },
	} },
	-- Misión nueva: dos notas que preguntan «¿vamos?».
	quest_new = { gap = 0.8, layers = { { takes = POP, volume = 0.4, speed = 1.1, vary = 0, cut = 0.15 }, { takes = DING, volume = 0.35, speed = 1, vary = 0, delay = 0.08, cut = 0.4 }, { takes = DING, volume = 0.38, speed = 1.33, vary = 0, delay = 0.2, cut = 0.5 } } },
	-- Mochila casi llena (80 %): dos notas que bajan, suaves. Avisa antes del «no» de mochila llena.
	bag_almost = { gap = 3, priority = 3, layers = { { takes = POP, volume = 0.45, speed = 0.9, vary = 0, cut = 0.2 }, { takes = POP, volume = 0.45, speed = 0.72, vary = 0, delay = 0.13, cut = 0.25 } } },
	-- Viajar (botones Viajar, Minas y Vender, y entradas del campamento): destello rápido y un «pop».
	-- gap 3: el botón y la llegada al otro mapa no lo repiten.
	travel = { gap = 3, priority = 3, layers = { { takes = SHIMMER, volume = 0.45, speed = 1.5, vary = 0, cut = 0.7 }, { takes = POP, volume = 0.4, speed = 0.6, vary = 0, cut = 0.2 }, { takes = DING, volume = 0.3, speed = 0.75, vary = 0, delay = 0.15, cut = 0.5 } } },
	-- Entrar en la mina (golpe grave con eco) y bajar de planta (una nota más grave en cada planta: el
	-- tono lo pone MusicController).
	mine_enter = { gap = 2, priority = 3, layers = { { takes = SLAM, volume = 0.5, speed = 0.6, vary = 0 }, { takes = CLINK, volume = 0.25, speed = 0.7, vary = 0, delay = 0.2, cut = 0.6 }, { takes = CLINK, volume = 0.15, speed = 0.7, vary = 0, delay = 0.45, cut = 0.6 } } },
	planta_down = { gap = 1.5, priority = 3, layers = { { takes = SLAM, volume = 0.45, speed = 0.7, vary = 0 }, { takes = DING, volume = 0.35, speed = 0.75, vary = 0, delay = 0.1, cut = 0.8 } } },
	reveal_1 = { layers = { { takes = POP, volume = 0.5, vary = 0.01 } } },
	reveal_2 = { layers = { { takes = POP, volume = 0.5, speed = 1.12, vary = 0.01 }, { takes = DING, volume = 0.35, vary = 0, delay = 0.07 } } },
	reveal_3 = { duck = 2, layers = { { takes = STINGER, volume = 0.7, vary = 0 }, { takes = SHIMMER, volume = 0.7, vary = 0, delay = 0.1 } } },
	reveal_4 = { duck = 4.5, gap = 1, layers = { { takes = { { 1844584698, 0.34, 1 } }, volume = 0.7, vary = 0 }, { takes = SLAM, volume = 0.5, speed = 0.7, vary = 0 } } },
	reveal_5 = { duck = 7, gap = 2, layers = { { takes = { { 1840078221, 0, 1 } }, volume = 0.6, vary = 0, cut = 7 }, { takes = SLAM, volume = 0.8, speed = 0.55, vary = 0 }, { takes = SHIMMER, volume = 0.8, vary = 0, delay = 0.25 } } },
	-- Subir de nivel: golpe grave, cuatro notas rápidas que suben (do, mi, sol, do) y destello al final.
	-- Distinto del renacer (tres notas lentas) y de los premios.
	level_up = { duck = 2.5, gap = 1, layers = {
		{ takes = SLAM, volume = 0.5, speed = 0.75, vary = 0 },
		{ takes = DING, volume = 0.45, speed = 1, vary = 0, cut = 0.3 },
		{ takes = DING, volume = 0.45, speed = 1.26, vary = 0, delay = 0.07, cut = 0.3 },
		{ takes = DING, volume = 0.5, speed = 1.5, vary = 0, delay = 0.14, cut = 0.3 },
		{ takes = DING, volume = 0.55, speed = 2, vary = 0, delay = 0.21 },
		{ takes = SHIMMER, volume = 0.5, vary = 0, delay = 0.21, cut = 1.2 },
	} },
	-- Renacer: tres notas que suben (do, mi, sol: +0, +4 y +7 semitonos) cada 110 ms y un destello largo.
	-- Distinto de subir de nivel (que es rápido): suena a transformación. Lo lanza Audio.client con Renacido.
	rebirth = { duck = 3, gap = 2, layers = {
		{ takes = DING, volume = 0.45, speed = 1, vary = 0 },
		{ takes = DING, volume = 0.45, speed = 1.26, vary = 0, delay = 0.11 },
		{ takes = DING, volume = 0.5, speed = 1.5, vary = 0, delay = 0.22 },
		{ takes = SHIMMER, volume = 0.6, vary = 0, delay = 0.22, cut = 1.6 },
		{ takes = WEIGHT, volume = 0.5, speed = 0.5, vary = 0, delay = 0.22, cut = 0.4 },
	} },
}

Assets.STREAK_SECONDS = 9 -- segundos entre roturas para que la racha siga subiendo de nota

-- Motor del taladro: tramo estable que se repite mientras perforas.
Assets.DrillLoop = { id = 9114243723, from = 1.2, to = 2.8, volume = 0.16, speed = 0.8 }

-- MÚSICA. contexto -> pistas { id, ganancia que las iguala }. El contexto es el tema de la zona (Config/Fields).
Assets.Music = {
	hub = { { 9047876673, 0.23 }, { 1841134066, 0.67 } }, -- Happy Adventure, Playful Twist
	meadow = { { 1839595507, 0.19 }, { 9039848948, 0.37 }, { 1846818766, 0.29 } }, -- Sunny Fields Acoustic, Sunny Countryside, Happy Whistling
	mushroom = { { 9048681794, 0.54 }, { 1837778016, 0.2 }, { 1837134419, 0.57 } }, -- Mysterious Forest, Illusions, The Magical Forest
	coral = { { 1837465295, 0.56 }, { 9047134822, 0.22 } }, -- Marimba Paradise, Tropical Breeze
	quarry = { { 1840347412, 0.32 }, { 1836352521, 0.76 } }, -- Way Out West, Sunny Sights
	crystal = { { 1838820202, 0.6 }, { 1836269460, 0.17 } }, -- Vaporescence, Starbright
	mine = { { 1842219778, 0.8 }, { 1840842202, 0.18 } }, -- The Robot, The Urban Machine (C)
	ice = { { 9046757549, 0.26 }, { 9041824482, 0.7 } }, -- Winter Bells (dos versiones)
	volcano = { { 9040110824, 0.57 }, { 1837865598, 0.27 } }, -- Industrial Percussion, Iron Gatekeeper (percusión)
	ruins = { { 9040296745, 0.19 }, { 1837253820, 0.29 } }, -- Desert Trails, The Endless Desert
	islands = { { 1837879082, 0.15 }, { 1838926651, 0.14 } }, -- Paradise Falls, Natural Planet
	scrap = { { 1846492153, 0.23 }, { 1840841624, 0.23 } }, -- Rusty Robot, The Urban Machine (A)
	storm = { { 1836321188, 0.45 }, { 1837134720, 0.95 } }, -- Systematization, The Magical Forest 2
	boss = { { 1837839596, 0.5 } }, -- Fate of the Guardians (percusión)
	-- Menú principal (escena): una pista alegre que no es la de la plaza. Sin silencio entre vueltas.
	-- Cuando exista el tema propio de DRILLVERSE (docs/musica/INVESTIGACION.md, prompt 1), su ID va aquí.
	menu = { { 1846818766, 0.29 } }, -- Happy Whistling (la misma ganancia medida que en la pradera)
	-- El Bosque Salvaje (región 1, PvE). En el campamento suena la de la plaza (hub).
	bosque = { { 9039848948, 0.37 }, { 1837134419, 0.57 } }, -- Sunny Countryside, The Magical Forest
	-- Dentro de la mina grande de cada zona (Zonas.inMine): música de cueva, misteriosa y con brillo.
	-- Al salir vuelve la de la zona por donde iba.
	cueva = { { 1838820202, 0.6 }, { 1836269460, 0.17 } }, -- Vaporescence, Starbright
}
-- Regiones con música propia, como cajas: { contexto, centro, mitad del lado, alto }. Una zona de
-- Config/Fields o un jefe mandan sobre la región. El centro es el de Config/Mapas.
Assets.MusicRegions = {
	{ context = "bosque", center = Vector3.new(9200, 4, -100), half = 288, height = 400 },
}
-- NAVIDAD. Villancicos instrumentales por zona; suenan mientras NavidadActiva esté encendida.
-- Si una zona no está aquí, sigue con la música normal.
Assets.MusicNavidad = {
	hub = { { 1839945406, 0.25 }, { 1838667168, 0.28 }, { 1839945368, 0.21 }, { 9038470423, 0.21 }, { 9046954810, 0.18 } }, -- Jingle Bells (piano jazz), We Wish You a Merry Christmas, Deck the Halls (swing), Santa's Sleigh, Joy to the World
	meadow = { { 1843278650, 0.23 }, { 1838667061, 0.24 }, { 9046954234, 0.17 } }, -- Christmas Ukulele, Jingle Bells (instrumental), We Wish You a Merry Christmas
	mushroom = { { 9044548880, 0.16 }, { 1846627694, 0.41 } }, -- Carol of the Bells (electrónica), Cascanueces: Hada de Azúcar
	coral = { { 1842987985, 0.18 }, { 1838667244, 0.35 } }, -- O Christmas Tree (jazz), O Christmas Tree (instrumental)
	quarry = { { 1846293728, 0.5 }, { 9046744547, 0.28 } }, -- Jingle Barn (country), Elf on the Shelf
	crystal = { { 1845333618, 0.31 }, { 1838667447, 0.45 } }, -- Hada de Azúcar, Carol of the Bells (solo campanas)
	mine = { { 9044511064, 0.23 }, { 1840800486, 0.54 } }, -- God Rest Ye Merry Gentlemen (órgano y guitarra), God Rest Ye, Merry Gentlemen
	ice = { { 9046743045, 0.24 }, { 1840810235, 0.53 }, { 9046757549, 0.25 } }, -- Dancing Snowflakes, Winter Sleigh Bells, Winter Bells
	volcano = { { 1842987695, 0.14 }, { 1842987829, 0.15 } }, -- God Rest Ye (rock), Jingle Bells (rock)
	ruins = { { 1847755539, 0.2 }, { 1836281829, 0.48 } }, -- We Three Kings, Cascanueces: Danza árabe
	islands = { { 9046750365, 0.28 }, { 1846627790, 0.31 } }, -- Mistletoe Magic, Cascanueces: Vals de las flores
	scrap = { { 9046738456, 0.15 }, { 1842988053, 0.17 } }, -- Santa's Workshop, We Wish You a Merry Christmas (EDM)
	storm = { { 1848059091, 0.49 }, { 1842987938, 0.14 } }, -- Cascanueces: Danza rusa, Joy to the World (EDM)
	boss = { { 1842669520, 0.22 } }, -- Rock Out Christmas (instrumental)
	menu = { { 9038470423, 0.21 } }, -- Santa's Sleigh
	bosque = { { 1843278650, 0.23 }, { 1838667061, 0.24 } }, -- Christmas Ukulele, Jingle Bells (instrumental)
	cueva = { { 1838667447, 0.45 }, { 1845333618, 0.31 } }, -- Carol of the Bells (solo campanas), Hada de Azúcar
}
-- Mezcla navideña (19-12, Josemi: «siento que todo es igual»). Con la Navidad encendida, cada sitio
-- alterna dos villancicos y una pista suya de siempre, así el bosque no suena igual que la playa.
-- El menú y el jefe siguen como estaban. NAVIDAD_MEZCLA = false deja solo villancicos.
Assets.NAVIDAD_MEZCLA = true
Assets.NAVIDAD_SIN_MEZCLA = { menu = true, boss = true }
if Assets.NAVIDAD_MEZCLA then
	for name, festive in Assets.MusicNavidad do
		local own = Assets.Music[name]
		if own and not Assets.NAVIDAD_SIN_MEZCLA[name] then
			local mixed, nextOwn = {}, 1
			for i, track in festive do
				table.insert(mixed, track)
				if i % 2 == 0 and own[nextOwn] then
					table.insert(mixed, own[nextOwn])
					nextOwn += 1
				end
			end
			if nextOwn == 1 and own[1] then -- con un solo villancico: uno y uno
				table.insert(mixed, own[1])
			end
			Assets.MusicNavidad[name] = mixed
		end
	end
end

-- AMBIENTE de fondo de cada zona: { id, volumen, velocidad }. Va muy por debajo de la música y los golpes.
Assets.Ambience = {
	hub = { 9114057128, 3.6, 1 }, -- viento suave
	meadow = { 9112835068, 4.8, 1 }, -- pájaros
	mushroom = { 9112809527, 1.29, 1 }, -- ranas e insectos
	coral = { 9126201834, 0.26, 1 }, -- olas
	quarry = { 9114057104, 1.67, 1 }, -- viento
	crystal = { 9120505297, 5, 1 }, -- goteo de cueva
	mine = { 9120505297, 5, 0.8 }, -- goteo de cueva
	ice = { 9113203785, 1.5, 1 }, -- viento frío
	volcano = { 9112823199, 0.12, 1 }, -- lava
	ruins = { 9114057128, 4.4, 0.9 }, -- viento del desierto
	islands = { 9112832297, 2.0, 1 }, -- pájaros de montaña
	scrap = { 9112839511, 0.1, 1 }, -- maquinaria
	storm = { 9112852458, 5, 1 }, -- lluvia
	bosque = { 9112835068, 4.8, 1 }, -- pájaros (el mismo de la pradera)
	cueva = { 9120505297, 5, 0.9 }, -- goteo de cueva, algo más grave
}

-- Capa festiva que se suma a estos sonidos en Navidad.
local SLEIGH = { { 9113422204, 1.02, 2.24 }, { 9113422416, 0.79, 1.04 }, { 9113422418, 0.26, 1.16 }, { 9114826444, 0.47, 3.42 }, { 9114826593, 0.66, 2.24 }, { 9114826043, 1.18, 1.55 } } -- cascabeles
Assets.SoundsNavidad = {
	sell = { { takes = SLEIGH, volume = 0.7, cut = 0.9 } },
	level_up = { { takes = SLEIGH, volume = 1, delay = 0.1, cut = 1.4 } },
	reveal_3 = { { takes = SLEIGH, volume = 0.8, cut = 1 } },
	reveal_4 = { { takes = SLEIGH, volume = 1, cut = 1.6 } },
	reveal_5 = { { takes = SLEIGH, volume = 1.1, cut = 2.2 } },
	streak_big = { { takes = SLEIGH, volume = 0.9, cut = 1 } },
	rebirth = { { takes = SLEIGH, volume = 1, delay = 0.22, cut = 1.6 } },
	unlock = { { takes = SLEIGH, volume = 0.6, delay = 0.1, cut = 0.8 } }, -- tintineo al abrir una mina o zona
}
Assets.Sounds.flake = { gap = 0.25, layers = { { takes = SLEIGH, volume = 0.6, speed = 1.2, cut = 0.5 }, { takes = DING, volume = 0.22, speed = 1.5, vary = 0.02, cut = 0.5 } } } -- copo de la misión
-- SONIDOS Y MÚSICA PROPIOS (huecos para el dueño). Deja 0 mientras no haya audio subido: suena lo de
-- arriba. Con un ID, ese sonido pasa a ser solo ese audio (volumen en la segunda casilla) y la música
-- del menú lo pone primero. Búsquedas y prompts sugeridos en docs/musica/MENU_Y_NAVIDAD.md.
Assets.Propios = {
	sounds = {
		rebirth = { 0, 0.6 }, -- renacer (transformación, 2 s)
		reveal_5 = { 0, 0.6 }, -- legendario (descubrimiento, 2 s)
		sell = { 0, 0.7 }, -- venta (monedas en cascada, 1,5 s)
		unlock = { 0, 0.6 }, -- mina o zona nueva (3 s)
		level_up = { 0, 0.6 }, -- jingle corto de victoria (1,2 s)
		sell_big = { 0, 0.6 }, -- venta enorme (cascada de monedas y ka-ching, 1,5 s)
		reward = { 0, 0.6 }, -- misión cumplida (1 s)
		streak_big = { 0, 0.6 }, -- racha de 10 rocas (1 s)
		travel = { 0, 0.5 }, -- viajar (fuuu y pop, 0,8 s)
		mine_enter = { 0, 0.5 }, -- entrar en la mina (golpe con eco, 1 s)
	},
	-- Instrumentos de las firmas (Shared/Firmas). Con subir uno lo usan a la vez todos los minerales,
	-- tesoros, premios y robots. Archivos listos en assets/audio/instrumentos; pon aquí su ID.
	instrumentos = {
		campana = 0, madera = 0, metal = 0, cristal = 0, hielo = 0, tambor = 0, destello = 0, coro = 0,
		chispa = 0, fuego = 0, estallido = 0, monedas = 0, fanfarria = 0, fanfarriaMayor = 0,
	},
	music = {
		menu = { 0, 0.25 }, -- tema propio de DRILLVERSE para el menú
		menuNavidad = { 0, 0.25 }, -- el mismo tema en versión navideña
	},
}
for name, own in Assets.Propios.sounds do
	if own[1] ~= 0 and Assets.Sounds[name] then
		Assets.Sounds[name].layers = { { takes = { { own[1], 0, 1 } }, volume = own[2], vary = 0 } }
	end
end
if Assets.Propios.music.menu[1] ~= 0 then
	table.insert(Assets.Music.menu, 1, Assets.Propios.music.menu)
end
if Assets.Propios.music.menuNavidad[1] ~= 0 then
	table.insert(Assets.MusicNavidad.menu, 1, Assets.Propios.music.menuNavidad)
end

Assets.MUSIC_SILENCE = 5 -- segundos de descanso entre pistas de la misma zona

-- Qué material suena con cada mineral: stone, crystal, ice, metal, lava o cosmic.
-- Se decide en este orden: por nombre del mineral, por tema de la zona y por forma del mineral.
Assets.RockMaterial = {
	["Oro"] = "metal",
	["Cobre"] = "metal",
	["Carbón"] = "stone",
}
Assets.ThemeMaterial = { crystal = "crystal", ice = "ice", volcano = "lava", storm = "cosmic", scrap = "metal" }

-- SONIDO DE CADA MINERAL (19-12). Solo para el oído: material (incluye soft, wood, shell y coal) y tono.
-- Dos minerales de la misma zona nunca suenan igual. Los que no estén aquí usan RockMaterial y el tono
-- sale de su rareza (los raros, algo más agudos).
Assets.RockSound = {
	-- Pradera Pedrusca
	["Piedra"] = { "stone", 0.95 }, ["Arcilla"] = { "soft", 1 }, ["Carbón"] = { "coal", 0.95 },
	["Cobre"] = { "metal", 0.95 }, ["Oro"] = { "metal", 1.18 },
	-- Bosque de Setas
	["Musgorita"] = { "soft", 1.08 }, ["Corteza"] = { "wood", 1 }, ["Esporita"] = { "soft", 1.25 },
	["Jade"] = { "crystal", 0.82 }, ["Seta lunar"] = { "cosmic", 1 },
	-- Playa de Coral
	["Concha"] = { "shell", 1 }, ["Coral rosa"] = { "crystal", 1.1 }, ["Aguamarina"] = { "ice", 1.15 },
	["Ámbar"] = { "crystal", 0.78 }, ["Perla gigante"] = { "shell", 1.22 },
	-- Cantera Vieja
	["Granito"] = { "stone", 0.85 }, ["Hierro"] = { "metal", 0.85 }, ["Plata"] = { "metal", 1.2 },
	["Malaquita"] = { "crystal", 0.9 }, ["Diamante"] = { "crystal", 1.3 },
}
Assets.RARITY_PITCH = { 0.94, 0.98, 1.02, 1.06, 1.1 } -- tono por rareza si el mineral no tiene el suyo
Assets.OreMaterial = { nuggets = "stone", vein = "metal", shards = "crystal", blocks = "stone", rings = "metal" }

return Assets
