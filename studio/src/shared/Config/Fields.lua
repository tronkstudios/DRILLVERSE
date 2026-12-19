-- Las 12 zonas a pie, en tres regiones unidas por una gran avenida.
--   center = centro de la zona (Y = altura del suelo). entry = lado de la puerta
--   (W = -X, E = +X). tier = potencia de referencia: los minerales salen de ella.
--   mechanic = qué tiene de especial la zona (ver MechanicsService).
--   missions = tres encargos; al terminarlos (y con la potencia) se abre la siguiente.
--
-- Cada mineral tiene su forma de roca (shape), su forma de mineral (ore) y sus colores:
--   shape: mound (montón), pillar (pilar), geode (geoda abierta), slab (losas),
--          cluster (racimo de cristales), stack (torre de cubos), arch (arco)
--   ore:   nuggets (pepitas), vein (vetas), shards (cristales), blocks (bloques), rings (anillos)
--   rare = true: brilla, suelta partículas y cuenta para el álbum.
-- Vida = potencia de la zona x { 4, 8, 14, 30, 80 }. Valor = vida / 4 (algo más el raro).
-- Encargo «ore» (19-12-2026): metas x2/3 (Cobre 4 -> 3, Jade 8 -> 5...). Pedían el mineral
-- épico, que pasó de salir en el 12 % de las rocas al 8 % sin cambiar las metas: hacían falta
-- un 50 % más de rocas y era lo que más tardaba en abrir las zonas 2 a 4.
local RGB = Color3.fromRGB
local V = Vector3.new

local HP = { 4, 8, 14, 30, 80 }
-- Qué mineral sale en cada roca nueva (de 100): común, poco común, raro, épico y el legendario
-- del álbum. Antes 42/24/18/12/4: el legendario de cada zona salía en 1 de cada 25 rocas y con
-- 20 rocas por zona casi siempre había uno a la vista. Ahora es 1 de cada 50, y el épico 1 de 12.
local WEIGHT = { 48, 27, 15, 8, 2 }

local Fields = {
	-------------------------------------------------------------- Región 1: Superficie
	{
		name = "Pradera Pedrusca", region = 1, requiredPower = 1, theme = "meadow", center = V(-160, 8, -350), entry = "E",
		-- Mapa propio, lejos del campamento (19-12, Josemi: cada sitio es un mapa aparte con muchas minas).
		-- mines = sus montañas con cueva: peak = cima desde el centro, r y h = radio y altura. Ver Zonas.mines.
		area = {
			center = V(3600, 4, -100), half = V(256, 0, 256),
			mines = {
				{ name = "MINA GRANDE", kind = "grande", peak = V(10, 0, -140), r = 100, h = 130 },
				{ name = "MINA CHICA", kind = "chica", peak = V(-165, 0, 10), r = 72, h = 78 },
				{ name = "MINA HONDA", kind = "honda", peak = V(168, 0, -20), r = 82, h = 100 },
			},
		},
		ground = RGB(98, 204, 66), accent = RGB(255, 190, 40), soil = RGB(156, 104, 62), stone = RGB(150, 152, 162),
		mechanic = "streak", hint = "Rompe la roca marcada antes de 8 segundos para subir la racha",
		rocks = {
			{ id = "Piedra",  shape = "mound",  ore = "nuggets", color = RGB(225, 228, 232), stone = RGB(150, 154, 162) },
			{ id = "Arcilla", shape = "slab",   ore = "vein",    color = RGB(255, 190, 140), stone = RGB(202, 112, 74) },
			{ id = "Carbón",  shape = "stack",  ore = "blocks",  color = RGB(38, 38, 46),    stone = RGB(98, 98, 108) },
			{ id = "Cobre",   shape = "pillar", ore = "vein",    color = RGB(255, 132, 52),  stone = RGB(112, 142, 128) },
			{ id = "Oro",     shape = "geode",  ore = "nuggets", color = RGB(255, 208, 40),  stone = RGB(122, 92, 66) },
		},
		missions = { { kind = "break", goal = 12 }, { kind = "ore", ore = "Cobre", goal = 3 }, { kind = "mechanic", goal = 4, text = "Rompe rocas marcadas" } },
	},
	{
		name = "Bosque de Setas", region = 1, requiredPower = 3, theme = "mushroom", center = V(160, 2, -350), entry = "W",
		-- Mapa propio: el bosque de setas gigantes. Ver la zona 1.
		area = {
			center = V(5000, 4, -100), half = V(256, 0, 256),
			mines = {
				{ name = "MINA GRANDE", kind = "grande", peak = V(-20, 0, -140), r = 100, h = 130 },
				{ name = "MINA CHICA", kind = "chica", peak = V(165, 0, 30), r = 72, h = 78 },
				{ name = "MINA HONDA", kind = "honda", peak = V(-168, 0, 0), r = 82, h = 100 },
			},
		},
		ground = RGB(64, 168, 108), accent = RGB(240, 70, 90), soil = RGB(118, 80, 62), stone = RGB(120, 112, 128),
		mechanic = "spores", hint = "Algunas rocas sueltan esporas: brotan mini rocas muy fáciles",
		rocks = {
			{ id = "Musgorita",   shape = "mound",   ore = "nuggets", color = RGB(140, 240, 90),  stone = RGB(76, 110, 76) },
			{ id = "Corteza",     shape = "stack",   ore = "vein",    color = RGB(230, 170, 100), stone = RGB(122, 80, 52) },
			{ id = "Esporita",    shape = "slab",    ore = "nuggets", color = RGB(255, 110, 150), stone = RGB(230, 214, 196) },
			{ id = "Jade",        shape = "pillar",  ore = "blocks",  color = RGB(40, 210, 140),  stone = RGB(58, 88, 84) },
			{ id = "Seta lunar",  shape = "cluster", ore = "shards",  color = RGB(120, 235, 255), stone = RGB(70, 60, 120) },
		},
		missions = { { kind = "break", goal = 20 }, { kind = "ore", ore = "Jade", goal = 5 }, { kind = "mechanic", goal = 6, text = "Rompe mini rocas de esporas" } },
	},
	{
		name = "Playa de Coral", region = 1, requiredPower = 8, theme = "coral", center = V(-160, 2, -610), entry = "E",
		-- Mapa propio: la playa, con su laguna. tide = hasta dónde llega el agua al subir la marea.
		area = {
			center = V(6400, 4, -100), half = V(256, 0, 256),
			mines = {
				{ name = "MINA GRANDE", kind = "grande", peak = V(62, 0, -145), r = 100, h = 120 },
				{ name = "MINA CHICA", kind = "chica", peak = V(172, 0, 30), r = 72, h = 78 },
				{ name = "MINA HONDA", kind = "honda", peak = V(-150, 0, -150), r = 82, h = 104 },
			},
			tide = { center = V(6185, 4, -40), size = 236 },
		},
		ground = RGB(255, 222, 150), accent = RGB(50, 190, 215), soil = RGB(226, 180, 112), stone = RGB(214, 188, 150),
		mechanic = "tide", hint = "Cada minuto sube la marea y deja perlas que duran poco",
		rocks = {
			{ id = "Concha",       shape = "slab",    ore = "nuggets", color = RGB(255, 236, 214), stone = RGB(236, 170, 130) },
			{ id = "Coral rosa",   shape = "cluster", ore = "shards",  color = RGB(255, 120, 150), stone = RGB(196, 150, 130) },
			{ id = "Aguamarina",   shape = "geode",   ore = "shards",  color = RGB(80, 230, 220),  stone = RGB(86, 120, 140) },
			{ id = "Ámbar",        shape = "mound",   ore = "blocks",  color = RGB(255, 168, 30),  stone = RGB(150, 108, 74) },
			{ id = "Perla gigante", shape = "geode",  ore = "nuggets", color = RGB(250, 244, 255), stone = RGB(240, 150, 190) },
		},
		missions = { { kind = "break", goal = 30 }, { kind = "ore", ore = "Ámbar", goal = 7 }, { kind = "mechanic", goal = 5, text = "Recoge perlas de la marea" } },
	},
	{
		name = "Cantera Vieja", region = 1, requiredPower = 20, theme = "quarry", center = V(160, 2, -610), entry = "W",
		-- Mapa propio: la cantera de piedra cortada. Ver la zona 1.
		area = {
			center = V(7800, 4, -100), half = V(256, 0, 256),
			mines = {
				{ name = "MINA GRANDE", kind = "grande", peak = V(30, 0, -140), r = 100, h = 140 },
				{ name = "MINA CHICA", kind = "chica", peak = V(-160, 0, 40), r = 72, h = 78 },
				{ name = "MINA HONDA", kind = "honda", peak = V(172, 0, 10), r = 82, h = 104 },
			},
		},
		ground = RGB(200, 178, 142), accent = RGB(240, 120, 40), soil = RGB(160, 132, 102), stone = RGB(132, 122, 114),
		mechanic = "explosive", hint = "Las rocas con dinamita dañan a todas las de su alrededor",
		rocks = {
			{ id = "Granito",   shape = "stack",  ore = "nuggets", color = RGB(236, 200, 196), stone = RGB(172, 128, 124) },
			{ id = "Hierro",    shape = "mound",  ore = "vein",    color = RGB(226, 150, 110), stone = RGB(104, 96, 98) },
			{ id = "Plata",     shape = "pillar", ore = "blocks",  color = RGB(226, 236, 246), stone = RGB(92, 102, 122) },
			{ id = "Malaquita", shape = "slab",   ore = "rings",   color = RGB(30, 200, 130),  stone = RGB(50, 80, 72) },
			{ id = "Diamante",  shape = "geode",  ore = "shards",  color = RGB(150, 240, 255), stone = RGB(62, 60, 76) },
		},
		missions = { { kind = "break", goal = 40 }, { kind = "ore", ore = "Malaquita", goal = 8 }, { kind = "mechanic", goal = 6, text = "Explota rocas con dinamita" } },
	},
	-------------------------------------------------------------- Región 2: Subsuelo
	{
		name = "Cueva de Cristal", region = 2, requiredPower = 50, theme = "crystal", center = V(-160, -38, -1030), entry = "E",
		ground = RGB(146, 112, 214), accent = RGB(196, 110, 255), soil = RGB(104, 76, 160), stone = RGB(84, 64, 132),
		mechanic = "weakpoint", hint = "Apunta al cubo brillante de la roca: hace el triple de daño",
		rocks = {
			{ id = "Amatista", shape = "cluster", ore = "shards",  color = RGB(176, 72, 255),  stone = RGB(92, 70, 140) },
			{ id = "Fluorita", shape = "stack",   ore = "blocks",  color = RGB(110, 255, 170), stone = RGB(78, 66, 120) },
			{ id = "Cuarzo",   shape = "pillar",  ore = "shards",  color = RGB(255, 190, 232), stone = RGB(236, 232, 244) },
			{ id = "Zafiro",   shape = "geode",   ore = "shards",  color = RGB(40, 112, 255),  stone = RGB(58, 66, 104) },
			{ id = "Ópalo",    shape = "arch",    ore = "rings",   color = RGB(120, 255, 226), stone = RGB(240, 224, 255) },
		},
		missions = { { kind = "break", goal = 45 }, { kind = "ore", ore = "Zafiro", goal = 10 }, { kind = "mechanic", goal = 30, text = "Acierta en puntos débiles" } },
	},
	{
		name = "Mina Abandonada", region = 2, requiredPower = 130, theme = "mine", center = V(160, -38, -1030), entry = "W",
		ground = RGB(146, 108, 76), accent = RGB(255, 176, 50), soil = RGB(102, 74, 54), stone = RGB(82, 68, 62),
		mechanic = "cart", hint = "Una vagoneta cargada da vueltas: tócala para llevarte mineral",
		rocks = {
			{ id = "Estaño",      shape = "mound",  ore = "blocks",  color = RGB(206, 214, 220), stone = RGB(116, 92, 76) },
			{ id = "Plomo",       shape = "stack",  ore = "nuggets", color = RGB(124, 136, 176), stone = RGB(58, 58, 70) },
			{ id = "Pirita",      shape = "slab",   ore = "blocks",  color = RGB(246, 220, 100), stone = RGB(110, 88, 58) },
			{ id = "Granate",     shape = "geode",  ore = "nuggets", color = RGB(220, 30, 60),   stone = RGB(90, 66, 60) },
			{ id = "Oro antiguo", shape = "arch",   ore = "nuggets", color = RGB(255, 190, 30),  stone = RGB(86, 58, 40) },
		},
		missions = { { kind = "break", goal = 50 }, { kind = "ore", ore = "Granate", goal = 10 }, { kind = "mechanic", goal = 5, text = "Asalta la vagoneta" } },
	},
	{
		name = "Gruta Helada", region = 2, requiredPower = 330, theme = "ice", center = V(-160, -38, -1270), entry = "E",
		ground = RGB(214, 238, 250), accent = RGB(70, 170, 250), soil = RGB(150, 196, 226), stone = RGB(110, 150, 190),
		mechanic = "frozen", hint = "Primero rompe el hielo. El mineral congelado vale un 50 % más",
		rocks = {
			{ id = "Escarcha",      shape = "mound",   ore = "shards",  color = RGB(190, 240, 255), stone = RGB(150, 180, 206) },
			{ id = "Cobalto",       shape = "stack",   ore = "vein",    color = RGB(40, 90, 240),   stone = RGB(84, 100, 136) },
			{ id = "Topacio azul",  shape = "pillar",  ore = "shards",  color = RGB(60, 200, 255),  stone = RGB(228, 240, 250) },
			{ id = "Platino",       shape = "slab",    ore = "blocks",  color = RGB(236, 240, 250), stone = RGB(96, 112, 146) },
			{ id = "Corazón helado", shape = "cluster", ore = "shards", color = RGB(90, 255, 250),  stone = RGB(200, 226, 255) },
		},
		missions = { { kind = "break", goal = 55 }, { kind = "ore", ore = "Platino", goal = 11 }, { kind = "mechanic", goal = 25, text = "Descongela rocas" } },
	},
	{
		name = "Volcán Burbujeante", region = 2, requiredPower = 850, theme = "volcano", center = V(160, -38, -1270), entry = "W",
		ground = RGB(122, 78, 70), accent = RGB(255, 100, 34), soil = RGB(86, 52, 50), stone = RGB(64, 46, 50),
		mechanic = "geyser", hint = "Los géiseres lanzan mineral por los aires: cógelo antes de que se enfríe",
		rocks = {
			{ id = "Obsidiana",       shape = "stack",  ore = "vein",    color = RGB(150, 84, 255), stone = RGB(38, 30, 52) },
			{ id = "Azufre",          shape = "mound",  ore = "nuggets", color = RGB(240, 255, 60), stone = RGB(150, 140, 70) },
			{ id = "Rubí",            shape = "geode",  ore = "shards",  color = RGB(255, 30, 70),  stone = RGB(84, 58, 62) },
			{ id = "Magmita",         shape = "slab",   ore = "vein",    color = RGB(255, 140, 0),  stone = RGB(48, 34, 38), glow = true },
			{ id = "Corazón de lava", shape = "pillar", ore = "rings",   color = RGB(255, 76, 20),  stone = RGB(30, 22, 28) },
		},
		missions = { { kind = "break", goal = 60 }, { kind = "ore", ore = "Magmita", goal = 12 }, { kind = "mechanic", goal = 12, text = "Recoge mineral de los géiseres" } },
	},
	-------------------------------------------------------------- Región 3: Alturas
	{
		name = "Desierto de Ruinas", region = 3, requiredPower = 2200, theme = "ruins", center = V(-160, 42, -1690), entry = "E",
		ground = RGB(244, 206, 124), accent = RGB(226, 150, 40), soil = RGB(208, 160, 90), stone = RGB(190, 150, 96),
		mechanic = "sandstorm", hint = "Durante la tormenta de arena todo el mineral vale el doble",
		rocks = {
			{ id = "Arenisca",      shape = "slab",   ore = "vein",    color = RGB(255, 232, 170), stone = RGB(214, 160, 94) },
			{ id = "Turquesa",      shape = "mound",  ore = "nuggets", color = RGB(40, 214, 206),  stone = RGB(190, 140, 90) },
			{ id = "Lapislázuli",   shape = "stack",  ore = "blocks",  color = RGB(36, 84, 220),   stone = RGB(226, 196, 130) },
			{ id = "Cornalina",     shape = "pillar", ore = "rings",   color = RGB(255, 90, 40),   stone = RGB(236, 210, 150) },
			{ id = "Ojo del faraón", shape = "arch",  ore = "rings",   color = RGB(255, 216, 60),  stone = RGB(36, 60, 130) },
		},
		missions = { { kind = "break", goal = 65 }, { kind = "ore", ore = "Cornalina", goal = 13 }, { kind = "mechanic", goal = 10, text = "Rompe rocas en plena tormenta" } },
	},
	{
		name = "Islas Flotantes", region = 3, requiredPower = 5600, theme = "islands", center = V(160, 42, -1690), entry = "W",
		ground = RGB(120, 220, 120), accent = RGB(255, 130, 200), soil = RGB(170, 120, 90), stone = RGB(150, 140, 170),
		mechanic = "giant", hint = "En la isla del centro hay una roca gigante para todos a la vez",
		rocks = {
			{ id = "Nubita",       shape = "mound",   ore = "blocks",  color = RGB(255, 255, 255), stone = RGB(170, 206, 240) },
			{ id = "Peridoto",     shape = "pillar",  ore = "shards",  color = RGB(180, 250, 60),  stone = RGB(120, 110, 140) },
			{ id = "Cuarzo rosa",  shape = "cluster", ore = "shards",  color = RGB(255, 150, 200), stone = RGB(196, 170, 210) },
			{ id = "Celestita",    shape = "geode",   ore = "blocks",  color = RGB(110, 170, 255), stone = RGB(230, 220, 244) },
			{ id = "Pluma solar",  shape = "arch",    ore = "rings",   color = RGB(255, 236, 120), stone = RGB(255, 200, 220) },
		},
		missions = { { kind = "break", goal = 70 }, { kind = "ore", ore = "Celestita", goal = 13 }, { kind = "mechanic", goal = 1, text = "Ayuda a romper la roca gigante" } },
	},
	{
		name = "Chatarrería de Robots", region = 3, requiredPower = 14500, theme = "scrap", center = V(-160, 42, -1930), entry = "E",
		ground = RGB(150, 140, 136), accent = RGB(90, 220, 110), soil = RGB(116, 96, 88), stone = RGB(96, 100, 116),
		mechanic = "combo", hint = "Rompe tres rocas seguidas del mismo mineral: premio triple",
		rocks = {
			{ id = "Chatarra",     shape = "mound",  ore = "blocks",  color = RGB(230, 120, 70),  stone = RGB(124, 104, 98) },
			{ id = "Circuitos",    shape = "slab",   ore = "vein",    color = RGB(90, 255, 120),  stone = RGB(30, 92, 62) },
			{ id = "Acero negro",  shape = "stack",  ore = "rings",   color = RGB(170, 184, 206), stone = RGB(44, 48, 60) },
			{ id = "Titanio",      shape = "pillar", ore = "blocks",  color = RGB(216, 230, 244), stone = RGB(110, 124, 150) },
			{ id = "Chip cuántico", shape = "geode", ore = "blocks",  color = RGB(60, 255, 220),  stone = RGB(50, 54, 80) },
		},
		missions = { { kind = "break", goal = 75 }, { kind = "ore", ore = "Titanio", goal = 15 }, { kind = "mechanic", goal = 5, text = "Haz combos de tres iguales" } },
	},
	{
		name = "Cumbre de la Tormenta", region = 3, requiredPower = 37000, theme = "storm", center = V(160, 42, -1930), entry = "W",
		ground = RGB(128, 140, 184), accent = RGB(255, 232, 70), soil = RGB(84, 90, 130), stone = RGB(66, 70, 108),
		mechanic = "lightning", hint = "Cae un rayo cada poco y deja una roca cargada de energía",
		rocks = {
			{ id = "Pizarra",         shape = "slab",    ore = "vein",   color = RGB(170, 190, 236), stone = RGB(70, 78, 112) },
			{ id = "Galvanita",       shape = "stack",   ore = "rings",  color = RGB(255, 240, 90),  stone = RGB(60, 64, 100) },
			{ id = "Electrum",        shape = "mound",   ore = "blocks", color = RGB(240, 220, 130), stone = RGB(96, 104, 150), glow = true },
			{ id = "Cristal de rayo", shape = "cluster", ore = "shards", color = RGB(130, 170, 255), stone = RGB(52, 54, 92), glow = true },
			{ id = "Ojo del huracán", shape = "pillar",  ore = "rings",  color = RGB(190, 120, 255), stone = RGB(236, 240, 255) },
		},
		missions = { { kind = "break", goal = 80 }, { kind = "ore", ore = "Cristal de rayo", goal = 16 }, { kind = "mechanic", goal = 8, text = "Rompe rocas cargadas por rayos" } },
	},
}

for id, field in Fields do
	field.id = id
	field.exit = nil
	for i, rock in field.rocks do
		rock.hp = field.requiredPower * HP[i]
		rock.value = rock.hp / 4 * (i == 5 and 1.1 or 1)
		rock.weight = WEIGHT[i]
		rock.rare = i == 5 or nil
	end
end

return Fields
