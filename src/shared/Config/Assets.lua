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
	-- Remate de la racha y recogida
	streak = { layers = { { takes = DING, volume = 0.34, vary = 0, cut = 0.6 } } },
	streak_big = { layers = { { takes = STINGER, volume = 0.7, vary = 0 } } },
	pickup = { layers = { { takes = POP, volume = 0.32, vary = 0.01, cut = 0.12 } } },
	-- Economía
	sell = { layers = { { takes = { { 9113728049, 0.42, 1.6 } }, volume = 0.9, vary = 0.01 }, { takes = COINS, volume = 0.8, vary = 0.03, delay = 0.08 } } },
	buy = { layers = { { takes = DING, volume = 0.45, vary = 0.01 }, { takes = COINS, volume = 0.35, cut = 0.5 } } },
	-- Interfaz
	click = { layers = { { takes = { { 15675059323, 0.01, 1 } }, volume = 0.45, vary = 0.03 } } },
	error = { gap = 0.6, layers = { { takes = { { 15675075163, 0, 1.6 } }, volume = 0.9, speed = 0.85, vary = 0 } } },
	bag_full = { gap = 2.5, layers = { { takes = { { 9113259885, 0.24, 2.5 } }, volume = 1, vary = 0.02, cut = 0.7 }, { takes = { { 15675075163, 0, 1.6 } }, volume = 0.8, speed = 0.7, vary = 0, delay = 0.18 } } },
	-- Premios. reveal_1 ... reveal_5 = común, poco común, raro, épico, legendario (o mejor)
	reward = { gap = 0.5, layers = { { takes = STINGER, volume = 0.5, vary = 0 } } },
	reveal_1 = { layers = { { takes = POP, volume = 0.5, vary = 0.01 } } },
	reveal_2 = { layers = { { takes = POP, volume = 0.5, speed = 1.12, vary = 0.01 }, { takes = DING, volume = 0.35, vary = 0, delay = 0.07 } } },
	reveal_3 = { duck = 2, layers = { { takes = STINGER, volume = 0.7, vary = 0 }, { takes = SHIMMER, volume = 0.7, vary = 0, delay = 0.1 } } },
	reveal_4 = { duck = 4.5, gap = 1, layers = { { takes = { { 1844584698, 0.34, 1 } }, volume = 0.7, vary = 0 }, { takes = SLAM, volume = 0.5, speed = 0.7, vary = 0 } } },
	reveal_5 = { duck = 7, gap = 2, layers = { { takes = { { 1840078221, 0, 1 } }, volume = 0.6, vary = 0, cut = 7 }, { takes = SLAM, volume = 0.8, speed = 0.55, vary = 0 }, { takes = SHIMMER, volume = 0.8, vary = 0, delay = 0.25 } } },
	level_up = { duck = 2.5, gap = 1, layers = { { takes = STINGER, volume = 0.75, vary = 0 }, { takes = DING, volume = 0.45, speed = 1.5, vary = 0, delay = 0.14 } } },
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
	crystal = { { 1838820202, 1 }, { 1836269460, 0.17 } }, -- Vaporescence, Starbright
	mine = { { 1840842202, 0.18 }, { 1842219778, 0.8 } }, -- The Urban Machine (C), The Robot
	ice = { { 9046757549, 0.26 }, { 9041824482, 0.7 } }, -- Winter Bells (dos versiones)
	volcano = { { 9040110824, 0.57 }, { 1837865598, 0.27 } }, -- Industrial Percussion, Iron Gatekeeper (percusión)
	ruins = { { 9040296745, 0.19 }, { 1837253820, 0.29 } }, -- Desert Trails, The Endless Desert
	islands = { { 1837879082, 0.15 }, { 1838926651, 0.14 } }, -- Paradise Falls, Natural Planet
	scrap = { { 1846492153, 0.23 }, { 1840841624, 0.23 } }, -- Rusty Robot, The Urban Machine (A)
	storm = { { 1836321188, 0.45 }, { 1837134720, 0.95 } }, -- Systematization, The Magical Forest 2
	boss = { { 1837839596, 0.5 } }, -- Fate of the Guardians (percusión)
}
Assets.MUSIC_SILENCE = 12 -- segundos de descanso entre pistas de la misma zona

-- Qué material suena con cada mineral: stone, crystal, ice, metal, lava o cosmic.
-- Se decide en este orden: por nombre del mineral, por tema de la zona y por forma del mineral.
Assets.RockMaterial = {
	["Oro"] = "metal",
	["Cobre"] = "metal",
	["Carbón"] = "stone",
}
Assets.ThemeMaterial = { crystal = "crystal", ice = "ice", volcano = "lava", storm = "cosmic", scrap = "metal" }
Assets.OreMaterial = { nuggets = "stone", vein = "metal", shards = "crystal", blocks = "stone", rings = "metal" }

return Assets
