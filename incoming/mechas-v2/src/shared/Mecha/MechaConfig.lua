-- Fase de mechas de Drillverse. Todo lo que se equilibra está aquí.
-- Hay 8 zonas: 4 de MONTAÑAS (en vez de roquitas taladras montañas) y 4 de ESPACIO
-- (subes desde la plataforma de lanzamiento y taladras el cielo). Cada zona tiene su
-- tema, sus objetivos, sus enemigos y un evento propio para que no sean repetitivas.
-- Poder del mecha = poder de tu taladro * multiplier del mecha.
local RGB = Color3.fromRGB

local Config = {}

-- Taladro (id de Config/Drills) que desbloquea los mechas y su potencia base.
-- Toda la vida y las recompensas de las zonas se calculan a partir de esta potencia,
-- así que si cambia la lista de taladros solo hay que tocar estos dos números.
Config.UNLOCK_DRILL = 13
Config.ENTRY_DRILL_POWER = 95000

-- Dónde se construye. MOUNTAIN_ORIGIN = centro del borde de entrada, a ras de suelo,
-- mirando hacia dentro. Ocupa 960 de ancho x 1120 de fondo (160 de base + 2x2 zonas de 480).
Config.MOUNTAIN_ORIGIN = CFrame.lookAt(Vector3.new(0, 40, -2140), Vector3.new(0, 40, -3140))
Config.BUILD_GROUND = false  -- false si el mapa ya trae el suelo de esta parcela
Config.HUB_DEPTH = 160
Config.GROUND_LIFT = 1      -- el suelo de mechas va 1 stud por encima de la losa de la parcela
Config.ZONE_SIZE = 480
Config.SEA_LEVEL = -8.5        -- altura del mar: de ahí arrancan los colosos de fuera de la parcela
Config.SPACE_HEIGHT = 1800   -- altura de los asteroides sobre la parcela
Config.SPACE_SIZE = 700
Config.SPACE_SPACING = 1100
Config.SPACE_GAP = 900      -- vacío entre un sector del espacio y el siguiente

-- Manejo del mecha.
Config.Ride = {
	FLY_SPEED = 90,        -- vuelo (solo en el mundo abierto); también crece con la raíz de la escala
	FLY_BOOST = 2.2,       -- multiplicador del turbo
	WALK_SPEED = 26,       -- se multiplica por la raíz de la escala: los grandes dan zancadas enormes
	JUMP_HEIGHT = 18,
	HITS_PER_SECOND = 2.5, -- golpes de taladro a montañas / cielo
	HP_FACTOR = 10,        -- vida del mecha = poder * HP_FACTOR
	REGEN_PER_SECOND = 0.02, -- fracción de vida por segundo fuera de combate
	REGEN_DELAY = 6,
	PLAYER_EJECTS = true,  -- true: al romperse tu mecha sales eyectado. false: mueres.
}

-- Reglas de combate (las mismas que a pie, pero con robots).
Config.Combat = {
	ATTACK_COOLDOWN = 0.7,   -- segundos entre ataques del jugador
	ENEMY_HP_FACTOR = 8,     -- vida del enemigo = poder * ENEMY_HP_FACTOR
	ENEMY_WINDUP = 0.7,      -- el enemigo avisa (taladro brillando) antes de golpear
	ENEMY_ATTACK_EVERY = 2.6,
	ENEMY_AGGRO = 150,
	ENEMY_LEASH = 260,       -- si se aleja tanto de su sitio, vuelve
	ENEMY_RESPAWN = 25,

	-- Choque con quick time: SOLO si los dos atacan a la vez (dentro de esta ventana).
	CLASH_WINDOW = 0.35,
	CLASH_INTRO = 1.1,       -- animación de cámara antes de que empiece el quick time
	CLASH_SECONDS = 5,       -- tiempo para ganar el quick time
	CLASH_BASE_PRESSES = 12, -- pulsaciones contra un enemigo de tu mismo poder
	CLASH_MIN_PRESSES = 4,
	CLASH_MAX_PRESSES = 45,
	CLASH_LOSE_DAMAGE = 0.5, -- fracción de vida que pierdes si fallas el quick time
	MAX_PRESS_RATE = 18,     -- pulsaciones por segundo que acepta el servidor

	-- Gran diferencia de nivel: el enemigo tiene >= 3x tu poder.
	-- La cámara no se mueve, chocan los taladros 2 s, se rompe el tuyo y pierdes el mecha.
	INSTAKILL_RATIO = 3,
	OVERPOWER_SECONDS = 2,

	-- Piloto eyectado.
	PILOT_POWER_DIVISOR = 20, -- poder del piloto a pie = poder de su mecha / 20
	PILOT_HP_FACTOR = 3,     -- vida del piloto = su poder * PILOT_HP_FACTOR
	PILOT_DAMAGE = 20,       -- daño (de 100) a un jugador a pie
	PILOT_ATTACK_EVERY = 1.3,
	PILOT_SPEED = 20,
	PILOT_LIFETIME = 75,
	PILOT_REWARD = 0.25,     -- fracción extra de la recompensa del mecha
}

-- Mechas del jugador (uno por zona). El primero es gratis al tener el taladro de entrada.
-- El precio se calcula solo: unos 10 minutos de ingresos con el mecha anterior.
Config.Mechas = {
	{ id = 1, name = "Chatarrero",      size = "XS", ability = "Embestida", multiplier = 20,     scale = 0.45,
	  design = { build = "slim", legs = "slim", head = "fin", shoulders = "block", back = "thrusters", drill = "cone" },
	  main = RGB(255, 170, 40), accent = RGB(70, 80, 100), glow = RGB(120, 230, 255) },
	{ id = 2, name = "Rompepiedras",    size = "S", ability = "Pisoton", multiplier = 60,     scale = 0.6,
	  design = { build = "normal", legs = "heavy", head = "jaw", shoulders = "block", back = "tanks", drill = "cone" },
	  main = RGB(90, 190, 90), accent = RGB(250, 240, 200), glow = RGB(255, 230, 80) },
	{ id = 3, name = "Titán Carmesí",   size = "M", ability = "Lanza", multiplier = 200,    scale = 0.8,
	  design = { build = "normal", legs = "normal", head = "horns", shoulders = "spike", back = "thrusters", drill = "lance" },
	  main = RGB(225, 45, 60), accent = RGB(250, 250, 255), glow = RGB(255, 220, 70) },
	{ id = 4, name = "Coloso Volcánico", size = "L", ability = "Erupcion", multiplier = 700,   scale = 1.1,
	  design = { build = "bulky", legs = "heavy", head = "mono", shoulders = "wide", back = "tanks", drill = "giga" },
	  main = RGB(60, 50, 55), accent = RGB(255, 120, 30), glow = RGB(255, 80, 40) },
	{ id = 5, name = "Rompecielos",     size = "XL", ability = "Salva", multiplier = 2500,   scale = 1.5,
	  design = { build = "slim", legs = "normal", head = "fin", shoulders = "cannon", back = "wings", drill = "lance" },
	  main = RGB(60, 120, 255), accent = RGB(255, 255, 255), glow = RGB(0, 255, 200) },
	{ id = 6, name = "Cometa Blanco",   size = "XL", ability = "Helice", multiplier = 9000,   scale = 2.1,
	  design = { build = "normal", legs = "slim", head = "horns", shoulders = "wide", back = "wings", drill = "twin" },
	  main = RGB(240, 245, 255), accent = RGB(60, 200, 255), glow = RGB(255, 120, 220) },
	{ id = 7, name = "Devoraestrellas", size = "XXL", ability = "AgujeroNegro", multiplier = 35000,  scale = 3.0,
	  design = { build = "bulky", legs = "heavy", head = "crown", shoulders = "spike", back = "halo", drill = "giga" },
	  main = RGB(40, 30, 70), accent = RGB(255, 80, 200), glow = RGB(255, 240, 140) },
	{ id = 8, name = "Taladro del Fin", size = "XXL", ability = "GigaFin", multiplier = 150000, scale = 4.2, aura = true,
	  design = { build = "bulky", legs = "heavy", head = "crown", shoulders = "cannon", back = "halo", drill = "twin" },
	  main = RGB(255, 215, 60), accent = RGB(30, 30, 40), glow = RGB(255, 255, 255) },
}
-- TALLAS. Solo XL y XXL salen al espacio y vuelan; el resto va por el suelo.
-- Al comprar un mecha se construye en tu parcela durante BUILD_SECONDS[talla] segundos.
Config.SIZES = { "XS", "S", "M", "L", "XL", "XXL" }
Config.FLY_SIZES = { XL = true, XXL = true }
Config.BUILD_SECONDS = { XS = 30, S = 60, M = 120, L = 240, XL = 420, XXL = 600 }

function Config.sizeOf(id)
	local def = Config.Mechas[id]
	return def and def.size or "M"
end

function Config.buildSeconds(id)
	return Config.BUILD_SECONDS[Config.sizeOf(id)] or 60
end

function Config.canFlySize(id)
	return Config.FLY_SIZES[Config.sizeOf(id)] == true
end

-- HABILIDADES: cada mecha tiene la suya (tecla R, L2 del mando o el botón de la pantalla).
-- Las medidas van en "alcances del mecha", así crecen solas con su tamaño.
--   shape: "line" (length, width), "circle" (radius), "chain" (range, count) o "vortex"
--          (agujero a "length" de distancia que atrae en "radius" y luego estalla).
--   mult = daño en veces tu poder. También rompe montañas y trozos de cielo.
--   stagger = segundos que deja aturdido al enemigo (le corta el golpe que estuviera cargando).
--   ticks/interval = golpes repetidos. dash = true: el mecha embiste hasta el final de la línea.
--   hook = habilidad equivalente del combate a pie (se lanza también, si ese sistema está).
-- Contra un enemigo con 3x tu poder solo hacen OVERPOWERED_MULT del daño y no lo aturden.
Config.Abilities = {
	Embestida    = { name = "Embestida de Chatarra", icon = "EMBESTIDA", cooldown = 8,  shape = "line", length = 2.2, width = 0.5, mult = 3, stagger = 0.8, dash = true, hook = "Charge" },
	Pisoton      = { name = "Pisotón Sísmico",       icon = "PISOTÓN", cooldown = 9,  shape = "circle", radius = 1.3, mult = 3.5, stagger = 1.5, hook = "Quake" },
	Lanza        = { name = "Lanza Espiral",         icon = "LANZA", cooldown = 9,  shape = "line", length = 4, width = 0.35, mult = 5, stagger = 0.8, hook = "Laser" },
	Erupcion     = { name = "Erupción",              icon = "ERUPCIÓN", cooldown = 11, shape = "circle", radius = 1.5, mult = 2, stagger = 0.6, ticks = 4, interval = 0.45, hook = "Whirl" },
	Salva        = { name = "Salva de Cañones",      icon = "SALVA", cooldown = 10, shape = "chain", range = 3.5, count = 6, mult = 3, stagger = 1, hook = "Chain" },
	Helice       = { name = "Doble Hélice",          icon = "HÉLICE", cooldown = 10, shape = "line", length = 3, width = 0.9, mult = 4, stagger = 1, ticks = 2, interval = 0.25, dash = true, hook = "Charge" },
	AgujeroNegro = { name = "Agujero Negro",         icon = "VÓRTICE", cooldown = 14, shape = "vortex", length = 1.6, radius = 2, mult = 8, stagger = 2, hook = "Whirl" },
	GigaFin      = { name = "Giga Taladro del Fin",  icon = "GIGA", cooldown = 15, shape = "line", length = 5, width = 1.4, mult = 12, stagger = 2, dash = true, hook = "Giga" },
}
Config.OVERPOWERED_MULT = 0.1

-- Pinturas de la cabina de pintura (gratis). La primera deja los colores de fábrica.
Config.Paints = {
	{ name = "De fábrica" },
	{ name = "Rojo fuego",   main = RGB(225, 45, 50),   accent = RGB(40, 40, 48),    glow = RGB(255, 200, 60) },
	{ name = "Azul cobalto", main = RGB(40, 100, 235),  accent = RGB(240, 244, 255), glow = RGB(120, 240, 255) },
	{ name = "Verde tóxico", main = RGB(120, 210, 50),  accent = RGB(50, 44, 70),    glow = RGB(210, 90, 255) },
	{ name = "Blanco polar", main = RGB(240, 244, 250), accent = RGB(70, 130, 220),  glow = RGB(255, 120, 90) },
	{ name = "Negro sigilo", main = RGB(34, 34, 42),    accent = RGB(90, 96, 112),   glow = RGB(255, 60, 90) },
	{ name = "Oro",          main = RGB(255, 205, 60),  accent = RGB(120, 70, 30),   glow = RGB(255, 255, 255) },
	{ name = "Rosa chicle",  main = RGB(255, 130, 200), accent = RGB(255, 250, 255), glow = RGB(120, 255, 230) },
}

-- Definición de un mecha con una pintura aplicada.
function Config.painted(def, paintIndex)
	local paint = Config.Paints[paintIndex or 1]
	if not paint or not paint.main then
		return def
	end
	local copy = table.clone(def)
	copy.main, copy.accent, copy.glow = paint.main, paint.accent, paint.glow
	return copy
end

-- FUSIÓN: dos jugadores combinan sus mechas en uno. El dueño del más fuerte lo mueve y el
-- otro lleva los ataques y la habilidad. El poder es la suma de los dos con un extra.
Config.Fusion = {
	RANGE = 70,          -- distancia máxima entre los dos mechas para pedirla
	INVITE_SECONDS = 15,
	POWER_BONUS = 1.15,
	SCALE = 1.25,        -- el mecha combinado es más grande que el mayor de los dos
	MAX_SCALE = 5.2,
}

-- MECHAS COMBINADOS. Cada pareja (cuerpo + compañero) tiene su modelo, su nombre, su
-- habilidad y su forma de fusionarse. El cuerpo lo pone el mecha más fuerte (su piloto
-- mueve); el compañero pone la mitad izquierda (colores, hombrera y taladro), el adorno de
-- la cabeza y el ataque extra (su piloto lleva los ataques). El poder es la suma de los dos.
local FUSION_NOUN = { "Chatarrero", "Rompepiedras", "Titán", "Coloso", "Rompecielos", "Cometa", "Devoraestrellas", "Taladro" }
local FUSION_EPITHET = { "de Chatarra", "de Piedra", "Carmesí", "Volcánico", "Celeste", "Blanco", "Estelar", "del Fin" }
local BACK_RANK = { thrusters = 1, tanks = 2, wings = 3, halo = 4 }

function Config.fusionName(body, partner)
	if body.id == partner.id then
		return (FUSION_NOUN[body.id] or body.name) .. " Gemelo"
	end
	return (FUSION_NOUN[body.id] or body.name) .. " " .. (FUSION_EPITHET[partner.id] or partner.name)
end

-- Cómo se juntan, según la diferencia de tamaño (partner / body):
--   "backpack": el pequeño salta a la espalda del grande y se acopla.
--   "twins":    tamaños parecidos; suben girando uno alrededor del otro y chocan.
--   "dive":     el compañero despega y cae en picado sobre el cuerpo.
function Config.fusionStyle(body, partner)
	local ratio = math.min(body.scale, partner.scale) / math.max(body.scale, partner.scale)
	if ratio < 0.5 then
		return "backpack"
	elseif ratio >= 0.72 then
		return "twins"
	end
	return "dive"
end

function Config.fusedDef(body, partner)
	local def = table.clone(body)
	def.name = Config.fusionName(body, partner)
	def.scale = math.min(math.max(body.scale, partner.scale) * Config.Fusion.SCALE, Config.Fusion.MAX_SCALE)
	local design = table.clone(body.design or {})
	local other = partner.design or {}
	design.head = other.head or design.head
	if (BACK_RANK[other.back or "thrusters"] or 1) > (BACK_RANK[design.back or "thrusters"] or 1) then
		design.back = other.back
	end
	def.design = design
	def.fusion = { main = partner.main, accent = partner.accent, glow = partner.glow, shoulders = other.shoulders or "block", drill = other.drill or "cone" }
	def.ability = Config.fusionAbility(body, partner)
	def.aura = true
	return def
end

-- Habilidad de cada combinación: el golpe del cuerpo y, medio segundo después, el del
-- compañero (combo), con nombre propio. Hay una por pareja: "F<cuerpo>_<compañero>".
local ABILITY_SHORT = {
	Embestida = "Embestida", Pisoton = "Pisotón", Lanza = "Lanza", Erupcion = "Erupción",
	Salva = "Salva", Helice = "Hélice", AgujeroNegro = "Agujero Negro", GigaFin = "Giga Taladro",
}
local ABILITY_TAIL = {
	Embestida = "de Chatarra", Pisoton = "del Seísmo", Lanza = "Espiral", Erupcion = "de Lava",
	Salva = "de Cañones", Helice = "de Doble Hélice", AgujeroNegro = "del Vacío", GigaFin = "del Fin",
}
function Config.fusionAbility(body, partner)
	return "F" .. body.id .. "_" .. partner.id
end
for _, body in Config.Mechas do
	for _, partner in Config.Mechas do
		local first, second = Config.Abilities[body.ability], Config.Abilities[partner.ability]
		local ability = table.clone(first)
		ability.name = body.id == partner.id and ABILITY_SHORT[body.ability] .. " Doble"
			or ABILITY_SHORT[body.ability] .. " " .. ABILITY_TAIL[partner.ability]
		ability.icon = "FUSIÓN"
		ability.cooldown = math.max(first.cooldown, second.cooldown) + 1
		ability.mult = first.mult * 1.2
		ability.combo = partner.ability -- segundo golpe: la habilidad del compañero
		ability.comboMult = 0.7
		ability.comboDelay = 0.5
		Config.Abilities[Config.fusionAbility(body, partner)] = ability
	end
end

-- SONIDOS de la fase de mechas. id = audio subido a Roblox (0 = usa el sonido incorporado
-- "fallback" con el tono cambiado). file = archivo original en assets/sounds/mechas (efectos
-- CC0 de Kenney, del pack Impact Sounds / Interface Sounds): súbelos en Studio con Asset
-- Manager > Bulk Import y pega aquí el número de cada uno.
local S = "rbxasset://sounds/"
Config.Sounds = {
	jaw_open    = { id = 0, file = "impactPlate_heavy_000.ogg", fallback = S .. "unsheath.wav", speed = 0.45, volume = 0.9 },
	steam       = { id = 0, fallback = S .. "swoosh.wav", speed = 0.55, volume = 0.6 },
	grip        = { id = 0, file = "impactMetal_light_002.ogg", fallback = S .. "action_jump_land.mp3", speed = 1.9, volume = 0.35, vary = 0.2 },
	step        = { id = 0, file = "footstep_concrete_001.ogg", fallback = S .. "action_jump_land.mp3", speed = 1.4, volume = 0.3, vary = 0.15 },
	vault       = { id = 0, fallback = S .. "swoosh.wav", speed = 1.25, volume = 0.6 },
	jaw_close   = { id = 0, file = "impactMetal_heavy_000.ogg", fallback = S .. "collide.wav", speed = 0.55, volume = 1 },
	sit         = { id = 0, file = "impactSoft_medium_001.ogg", fallback = S .. "action_jump_land.mp3", speed = 0.8, volume = 0.5 },
	key         = { id = 0, file = "switch_003.ogg", fallback = S .. "switch.wav", speed = 0.9, volume = 1 },
	system      = { id = 0, file = "confirmation_002.ogg", fallback = S .. "electronicpingshort.wav", speed = 1, volume = 0.5 },
	engine      = { id = 0, file = "impactMetal_heavy_003.ogg", fallback = S .. "impact_explosion_03.mp3", speed = 0.6, volume = 0.55 },
	thrusters   = { id = 0, fallback = S .. "Rocket whoosh 01.wav", speed = 0.6, volume = 0.7 },
	title       = { id = 0, fallback = S .. "bass.wav", speed = 0.7, volume = 0.9 },
	fusion_fly  = { id = 0, fallback = S .. "Rocket whoosh 01.wav", speed = 0.9, volume = 0.8 },
	fusion_lock = { id = 0, file = "impactBell_heavy_000.ogg", fallback = S .. "collide.wav", speed = 0.75, volume = 1 },
	fusion_boom = { id = 0, file = "impactPunch_heavy_001.ogg", fallback = S .. "impact_explosion_03.mp3", speed = 0.8, volume = 0.8 },
	glitch      = { id = 0, file = "glitch_001.ogg", fallback = S .. "electronicpingshort.wav", speed = 0.6, volume = 0.5 },
}

Config.PRICE_SECONDS = 1500 -- precio = poder del mecha anterior * este número

-- ZONAS. Números relativos al poder con el que se entra en la zona (se convierten abajo):
--   targets: hits = golpes para romperlo al entrar; la recompensa es 1 moneda por punto de vida.
--   enemies: px = poder respecto al tuyo al entrar (>= 3 te destroza sin poder resistirte).
--   targetScale: multiplica el tamaño de los objetivos (en el espacio los mechas son enormes).
--   shape o shapes (solo style mountain): "hill" loma, "mountain" macizo nevado, "peak" aguja partida,
--   "ridge" sierra de tres cumbres, "mesa" meseta llana, "arch" arco de roca. Con shapes = { ... } cada
--   montaña elige una al azar.
--   size (zonas de espacio): lado del mapa de ese sector; crecen con el mecha que piden
--   (960, 1280, 1600 y 2000; la parcela normal mide 960 x 1120).
--   style: forma del objetivo (mountain, scrap, spire, volcano, shard, star, planet, galaxy).
--   voidFloor / fov: en los últimos sectores el suelo es de cristal oscuro y la cámara se abre:
--   tu mecha es tan grande que lo que taladras son planetas, galaxias y universos en miniatura.
--   event: lo que hace distinta a la zona.
--     meteor = cae algo del cielo (avisa con un marco rojo, daña a quien pille) y deja un objetivo extra.
--     bonus  = aparece un objetivo especial durante un rato.
--   boss = true: jefe de zona, tarda más en volver y da mucho más.
--   enemyFusion = true: en esta zona los mechas enemigos se combinan (Config.EnemyFusion).
--   Los enemigos usan piezas que no tienen los del jugador: cabezas tusks / ears / beak, hombros
--   claw / saw, espalda spines, taladros fang / maul / needle y cola (tail = true).
Config.Zones = {
	---------------------------------------------------------------- MONTAÑAS
	{
		id = 101, kind = "Mountains", targetScale = 2.4, name = "Cordillera de Titanes", requiredMecha = 1, slot = 1,
		ground = RGB(125, 200, 95), accent = RGB(255, 170, 40),
		targets = {
			{ id = "Colina",        hits = 40,  weight = 55, size = 26, style = "mountain", shapes = { "hill", "mesa" }, color = RGB(176, 156, 128), top = RGB(110, 200, 90) },
			{ id = "Montaña",       hits = 150, weight = 32, size = 38, style = "mountain", shapes = { "mountain", "ridge", "mesa" }, color = RGB(146, 138, 140), top = RGB(245, 250, 255) },
			{ id = "Pico de Titán", hits = 600, weight = 13, size = 52, style = "mountain", shapes = { "peak", "arch", "ridge" }, color = RGB(112, 100, 128),   top = RGB(255, 200, 60) },
		},
		enemies = {
			{ id = "Bandido", name = "Mecha Bandido",   px = 0.7, count = 3, scale = 0.4,
			  design = { build = "slim", legs = "slim", head = "tusks", shoulders = "block", back = "spines", drill = "fang" },
			  main = RGB(120, 160, 70), accent = RGB(60, 60, 60), glow = RGB(255, 80, 60) },
			{ id = "Rival",   name = "Excavador Rival", px = 1.6, count = 2, scale = 0.55,
			  design = { build = "normal", legs = "normal", head = "tusks", shoulders = "claw", back = "tanks", drill = "maul" },
			  main = RGB(150, 90, 200), accent = RGB(40, 40, 60), glow = RGB(255, 220, 70) },
			{ id = "Coloso",  name = "Coloso de Cantera", px = 2.7, count = 1, scale = 1.0, boss = true,
			  design = { build = "bulky", legs = "heavy", head = "tusks", shoulders = "saw", back = "spines", drill = "maul" },
			  main = RGB(90, 90, 100), accent = RGB(255, 120, 30), glow = RGB(255, 60, 60) },
		},
		event = { kind = "bonus", every = 70, lifetime = 45, announce = "¡Ha salido una Montaña de Oro!",
			target = { id = "Montaña de Oro", hits = 120, valueMult = 6, size = 34, style = "mountain", shape = "peak", color = RGB(255, 200, 50), top = RGB(255, 245, 170) } },
	},
	{
		id = 102, kind = "Mountains", targetScale = 2.4, name = "Desguace de Gigantes", requiredMecha = 2, slot = 2,
		ground = RGB(190, 140, 90), accent = RGB(255, 110, 60),
		targets = {
			{ id = "Montón de chatarra", hits = 45,  weight = 55, size = 24, style = "scrap", color = RGB(170, 110, 70),  top = RGB(255, 210, 60) },
			{ id = "Torre oxidada",      hits = 170, weight = 32, size = 32, style = "scrap", color = RGB(140, 90, 80),   top = RGB(90, 220, 255) },
			{ id = "Titán caído",        hits = 650, weight = 13, size = 44, style = "scrap", color = RGB(100, 110, 130), top = RGB(255, 80, 80) },
		},
		enemies = {
			{ id = "Chatarrero", name = "Recolector",       px = 0.7, count = 4, scale = 0.45,
			  design = { build = "slim", legs = "heavy", head = "mono", shoulders = "claw", back = "tanks", drill = "needle" },
			  main = RGB(200, 140, 60), accent = RGB(80, 60, 50), glow = RGB(120, 255, 120) },
			{ id = "Triturador", name = "Triturador",       px = 1.7, count = 2, scale = 0.7,
			  design = { build = "bulky", legs = "normal", head = "jaw", shoulders = "saw", back = "thrusters", drill = "maul" },
			  main = RGB(180, 60, 50), accent = RGB(50, 50, 60), glow = RGB(255, 200, 60) },
			{ id = "Rey",        name = "Rey del Desguace", px = 2.8, count = 1, scale = 1.3, boss = true,
			  design = { build = "bulky", legs = "heavy", head = "crown", shoulders = "claw", back = "tanks", drill = "giga" },
			  main = RGB(70, 70, 80), accent = RGB(255, 210, 60), glow = RGB(255, 80, 200) },
		},
		-- Aquí llueve chatarra: esquiva el marco rojo y taladra lo que cae.
		event = { kind = "meteor", every = 28, lifetime = 40, radius = 34, damage = 0.25, announce = "¡Cae chatarra del cielo!",
			target = { id = "Satélite caído", hits = 90, valueMult = 4, size = 22, style = "scrap", color = RGB(220, 225, 235), top = RGB(90, 220, 255) } },
	},
	{
		id = 103, kind = "Mountains", targetScale = 2.4, name = "Agujas de Cristal", requiredMecha = 3, slot = 3,
		ground = RGB(120, 100, 190), accent = RGB(200, 120, 255),
		targets = {
			{ id = "Aguja rosa",     hits = 50,  weight = 55, size = 20, style = "spire", color = RGB(255, 140, 220), top = RGB(255, 220, 245) },
			{ id = "Aguja zafiro",   hits = 190, weight = 32, size = 26, style = "spire", color = RGB(70, 130, 255),  top = RGB(170, 220, 255) },
			{ id = "Catedral prisma", hits = 700, weight = 13, size = 36, style = "spire", color = RGB(150, 90, 255),  top = RGB(120, 255, 230) },
		},
		enemies = {
			{ id = "Prisma",   name = "Mecha Prisma",     px = 0.8, count = 3, scale = 0.6,
			  design = { build = "slim", legs = "slim", head = "beak", shoulders = "spike", back = "wings", drill = "needle" },
			  main = RGB(255, 150, 220), accent = RGB(250, 250, 255), glow = RGB(120, 255, 230) },
			{ id = "Guardian", name = "Guardián Zafiro",  px = 1.8, count = 2, scale = 0.9,
			  design = { build = "normal", legs = "normal", head = "ears", shoulders = "wide", back = "halo", drill = "fang" },
			  main = RGB(60, 110, 240), accent = RGB(230, 240, 255), glow = RGB(255, 230, 90) },
			{ id = "Reina",    name = "Reina de Cristal", px = 2.8, count = 1, scale = 1.6, boss = true,
			  design = { build = "slim", legs = "slim", head = "crown", shoulders = "claw", back = "wings", drill = "needle" },
			  main = RGB(170, 100, 255), accent = RGB(255, 255, 255), glow = RGB(255, 120, 220) },
		},
		event = { kind = "bonus", every = 55, lifetime = 30, announce = "¡Un Cristal Arcoíris! Date prisa",
			target = { id = "Cristal Arcoíris", hits = 100, valueMult = 9, size = 22, style = "spire", color = RGB(255, 90, 160), top = RGB(120, 255, 200) } },
	},
	{
		id = 104, enemyFusion = true, kind = "Mountains", targetScale = 2.4, name = "Caldera del Fin", requiredMecha = 4, slot = 4,
		ground = RGB(95, 65, 60), accent = RGB(255, 110, 30),
		targets = {
			{ id = "Cono de ceniza", hits = 55,  weight = 55, size = 28, style = "volcano", color = RGB(90, 70, 70),  top = RGB(255, 150, 40) },
			{ id = "Volcán",         hits = 200, weight = 32, size = 40, style = "volcano", color = RGB(70, 50, 55),  top = RGB(255, 90, 30) },
			{ id = "Supervolcán",    hits = 750, weight = 13, size = 56, style = "volcano", color = RGB(50, 35, 45),  top = RGB(255, 230, 80) },
		},
		enemies = {
			{ id = "Brasa",  name = "Mecha Brasa",       px = 0.8, count = 3, scale = 0.8,
			  design = { build = "normal", legs = "heavy", head = "horns", shoulders = "saw", back = "spines", drill = "fang" },
			  main = RGB(230, 90, 40), accent = RGB(50, 40, 40), glow = RGB(255, 230, 80) },
			{ id = "Forja",  name = "Forjador de Magma", px = 1.9, count = 2, scale = 1.2,
			  design = { build = "bulky", legs = "heavy", head = "horns", shoulders = "cannon", back = "tanks", drill = "maul" },
			  main = RGB(60, 50, 55), accent = RGB(255, 140, 40), glow = RGB(255, 60, 30) },
			{ id = "Señor",  name = "Señor de la Caldera", px = 2.9, count = 1, scale = 2.0, boss = true,
			  design = { build = "bulky", legs = "heavy", head = "horns", shoulders = "claw", back = "wings", drill = "twin" },
			  main = RGB(40, 30, 35), accent = RGB(255, 80, 30), glow = RGB(255, 240, 120) },
		},
		event = { kind = "meteor", every = 20, lifetime = 35, radius = 40, damage = 0.35, announce = "¡Bombas de lava!",
			target = { id = "Bomba de magma", hits = 80, valueMult = 5, size = 20, style = "volcano", color = RGB(60, 40, 45), top = RGB(255, 200, 60) } },
	},
	---------------------------------------------------------------- ESPACIO
	{
		id = 201, size = 960, kind = "Sky", name = "Cielo Perforado", requiredMecha = 5, slot = 1, gravity = 90, targetScale = 2.2,
		ground = RGB(110, 170, 240), accent = RGB(90, 220, 255), ambient = RGB(150, 170, 220),
		targets = {
			{ id = "Nube de cristal", hits = 45,  weight = 55, size = 26, style = "shard", color = RGB(190, 235, 255), top = RGB(255, 255, 255) },
			{ id = "Placa de cielo",  hits = 170, weight = 32, size = 36, style = "shard", color = RGB(70, 150, 255),  top = RGB(160, 240, 255) },
			{ id = "Trozo de aurora", hits = 650, weight = 13, size = 44, style = "shard", color = RGB(90, 255, 190),  top = RGB(255, 160, 240) },
		},
		enemies = {
			{ id = "Pirata",    name = "Pirata Orbital",    px = 0.7, count = 3, scale = 1.0,
			  design = { build = "slim", legs = "normal", head = "ears", shoulders = "claw", back = "wings", drill = "fang" },
			  main = RGB(40, 200, 180), accent = RGB(30, 30, 50), glow = RGB(255, 90, 220) },
			{ id = "Corsario",  name = "Corsario del Cielo", px = 1.6, count = 2, scale = 1.5,
			  design = { build = "normal", legs = "normal", head = "ears", shoulders = "saw", back = "wings", drill = "twin" },
			  main = RGB(230, 60, 90), accent = RGB(30, 30, 50), glow = RGB(255, 220, 70) },
			{ id = "Capitana",  name = "Capitana Tormenta", px = 2.7, count = 1, scale = 2.4, boss = true,
			  design = { build = "normal", legs = "slim", head = "ears", shoulders = "cannon", back = "wings", drill = "needle" },
			  main = RGB(50, 60, 110), accent = RGB(255, 210, 60), glow = RGB(120, 230, 255) },
		},
		event = { kind = "bonus", every = 60, lifetime = 40, announce = "¡Una grieta en el cielo! Taládrala",
			target = { id = "Grieta del cielo", hits = 130, valueMult = 6, size = 30, style = "shard", color = RGB(255, 255, 255), top = RGB(255, 120, 220) } },
	},
	{
		id = 202, size = 1280, enemyFusion = true, kind = "Sky", name = "Cinturón de Asteroides", requiredMecha = 6, slot = 2, gravity = 55, targetScale = 2.6,
		ground = RGB(130, 110, 100), accent = RGB(255, 170, 60), ambient = RGB(170, 150, 140),
		targets = {
			{ id = "Asteroide",        hits = 50,  weight = 55, size = 24, style = "planet", color = RGB(150, 130, 120), top = RGB(255, 200, 90) },
			{ id = "Asteroide de hierro", hits = 180, weight = 32, size = 32, style = "planet", color = RGB(120, 125, 145), top = RGB(120, 230, 255) },
			{ id = "Luna rota",        hits = 700, weight = 13, size = 46, style = "planet", color = RGB(215, 215, 230), top = RGB(170, 120, 255) },
		},
		enemies = {
			{ id = "Minero",   name = "Minero Clandestino", px = 0.8, count = 4, scale = 1.2,
			  design = { build = "bulky", legs = "heavy", head = "mono", shoulders = "claw", back = "spines", drill = "maul", tail = true },
			  main = RGB(230, 190, 60), accent = RGB(60, 60, 70), glow = RGB(120, 255, 120) },
			{ id = "Blindado", name = "Blindado de Hierro", px = 1.8, count = 2, scale = 1.9,
			  design = { build = "bulky", legs = "heavy", head = "jaw", shoulders = "saw", back = "tanks", drill = "fang", tail = true },
			  main = RGB(110, 120, 140), accent = RGB(255, 140, 40), glow = RGB(255, 60, 60) },
			{ id = "Barón",    name = "Barón del Cinturón", px = 2.8, count = 1, scale = 3.0, boss = true,
			  design = { build = "bulky", legs = "heavy", head = "crown", shoulders = "wide", back = "spines", drill = "giga", tail = true },
			  main = RGB(80, 60, 50), accent = RGB(255, 215, 60), glow = RGB(90, 220, 255) },
		},
		event = { kind = "meteor", every = 22, lifetime = 40, radius = 36, damage = 0.3, announce = "¡Lluvia de meteoritos!",
			target = { id = "Meteorito de platino", hits = 90, valueMult = 5, size = 22, style = "planet", color = RGB(235, 240, 250), top = RGB(120, 255, 230) } },
	},
	{
		id = 203, size = 1600, enemyFusion = true, kind = "Sky", name = "Nebulosa Arcoíris", requiredMecha = 7, slot = 3, gravity = 40, targetScale = 2.6, voidFloor = true, fov = 80,
		ground = RGB(150, 70, 190), accent = RGB(255, 110, 220), ambient = RGB(210, 140, 230),
		targets = {
			{ id = "Planeta",         hits = 55,  weight = 55, size = 22, style = "planet", color = RGB(90, 170, 230), top = RGB(255, 230, 150) },
			{ id = "Estrella",        hits = 200, weight = 32, size = 30, style = "star", color = RGB(255, 210, 90), top = RGB(255, 255, 230) },
			{ id = "Sistema solar",   hits = 750, weight = 13, size = 46, style = "galaxy", color = RGB(255, 150, 90), top = RGB(255, 240, 180) },
		},
		enemies = {
			{ id = "Fantasma", name = "Fantasma de Nebulosa", px = 0.8, count = 3, scale = 1.6,
			  design = { build = "slim", legs = "slim", head = "ears", shoulders = "spike", back = "thrusters", drill = "needle", tail = true },
			  main = RGB(230, 150, 255), accent = RGB(255, 255, 255), glow = RGB(120, 255, 230) },
			{ id = "Cazador",  name = "Cazador de Estrellas", px = 1.9, count = 2, scale = 2.4,
			  design = { build = "normal", legs = "normal", head = "ears", shoulders = "claw", back = "spines", drill = "twin", tail = true },
			  main = RGB(40, 40, 90), accent = RGB(255, 230, 120), glow = RGB(255, 120, 220) },
			{ id = "Oráculo",  name = "Oráculo Prismático",   px = 2.9, count = 1, scale = 3.6, boss = true,
			  design = { build = "slim", legs = "slim", head = "crown", shoulders = "saw", back = "halo", drill = "needle", tail = true },
			  main = RGB(250, 250, 255), accent = RGB(255, 110, 220), glow = RGB(110, 190, 255) },
		},
		event = { kind = "bonus", every = 45, lifetime = 25, announce = "¡Una Supernova! Dura muy poco",
			target = { id = "Supernova", hits = 110, valueMult = 12, size = 30, style = "star", color = RGB(255, 255, 255), top = RGB(255, 120, 220) } },
	},
	{
		id = 204, size = 2000, enemyFusion = true, kind = "Sky", name = "Borde del Universo", requiredMecha = 8, slot = 4, gravity = 30, targetScale = 3, voidFloor = true, fov = 86,
		ground = RGB(35, 30, 60), accent = RGB(255, 215, 60), ambient = RGB(120, 110, 170),
		targets = {
			{ id = "Galaxia espiral", hits = 60,  weight = 50, size = 30, style = "galaxy", color = RGB(150, 120, 255), top = RGB(255, 255, 255) },
			{ id = "Cúmulo de galaxias", hits = 220, weight = 30, size = 38, style = "galaxy", color = RGB(255, 120, 200), top = RGB(160, 240, 255) },
			{ id = "Universo burbuja", hits = 800, weight = 20, size = 46, style = "planet", color = RGB(30, 24, 60), top = RGB(255, 215, 60) },
		},
		enemies = {
			{ id = "Vacío",   name = "Soldado del Vacío",  px = 0.9, count = 3, scale = 2.2,
			  design = { build = "normal", legs = "normal", head = "horns", shoulders = "claw", back = "spines", drill = "fang", tail = true },
			  main = RGB(30, 25, 45), accent = RGB(160, 40, 255), glow = RGB(255, 60, 120) },
			{ id = "Heraldo", name = "Heraldo del Fin",    px = 2.0, count = 2, scale = 3.2,
			  design = { build = "slim", legs = "normal", head = "beak", shoulders = "saw", back = "wings", drill = "twin", tail = true },
			  main = RGB(245, 245, 255), accent = RGB(255, 215, 60), glow = RGB(255, 80, 80) },
			{ id = "Eclipse", name = "Devorador Eclipse",  px = 2.95, count = 1, scale = 5.0, boss = true,
			  design = { build = "bulky", legs = "heavy", head = "crown", shoulders = "claw", back = "halo", drill = "giga", tail = true },
			  main = RGB(15, 12, 25), accent = RGB(255, 215, 60), glow = RGB(255, 255, 255) },
		},
		event = { kind = "meteor", every = 18, lifetime = 35, radius = 42, damage = 0.4, announce = "¡Se rompe la realidad!",
			target = { id = "Núcleo de universo", hits = 100, valueMult = 10, size = 24, style = "star", color = RGB(255, 215, 60), top = RGB(255, 255, 255) } },
	},
}

Config.TARGETS_PER_ZONE = 8
Config.TARGET_RESPAWN = 10
Config.BOSS_RESPAWN = 120
Config.BOSS_REWARD_MULT = 4
Config.ENEMY_REWARD_PER_POWER = 24 -- recompensa de un enemigo = su poder * esto
Config.VALUE_PER_HP = 1            -- monedas por punto de vida de un objetivo

---------------------------------------------------------------- CÁLCULOS
-- Convierte los números relativos de arriba en vida, poder y recompensas reales.
Config.ZoneById = {}
for i, mecha in Config.Mechas do
	local previous = Config.Mechas[i - 1]
	mecha.price = previous and math.floor(Config.ENTRY_DRILL_POWER * previous.multiplier * Config.PRICE_SECONDS) or 0
end
-- PILOTOS ENEMIGOS. Los mechas enemigos los conducen bestias (diseños propios de esta fase,
-- hechos en MechaModels): cada zona tiene su especie y su jefe es el caudillo de esa especie.
-- species: boar, mole, owl, bull, bat, lizard, wolf, dragon.
Config.PilotCrews = {
	[101] = { species = "boar",   name = "Jabalí",     from = "de la Cantera" },
	[102] = { species = "mole",   name = "Topo",       from = "del Desguace" },
	[103] = { species = "owl",    name = "Búho",       from = "de Cristal" },
	[104] = { species = "bull",   name = "Toro",       from = "de la Caldera" },
	[201] = { species = "bat",    name = "Murciélago", from = "del Cielo" },
	[202] = { species = "lizard", name = "Lagarto",    from = "del Cinturón" },
	[203] = { species = "wolf",   name = "Lobo",       from = "de la Nebulosa" },
	[204] = { species = "dragon", name = "Dragón",     from = "del Vacío" },
}

-- MECHAS ENEMIGOS COMBINADOS (zonas con enemyFusion = true). Cuando a un mecha enemigo le
-- queda poca vida, llama a otro de su zona y se combinan: son invulnerables mientras dura
-- la animación y el resultado suma el poder y la recompensa de los dos.
Config.EnemyFusion = {
	HP_TRIGGER = 0.55,   -- se combinan cuando uno baja de esta fracción de vida
	RANGE = 420,         -- distancia máxima entre los dos
	COOLDOWN = 30,       -- segundos entre fusiones en una misma zona
	SECONDS = 2.6,       -- duración de la animación (invulnerables)
	POWER_BONUS = 1.1,
	SCALE = 1.25,
	MAX_SCALE = 5.6,
}
function Config.fusedEnemyDef(body, partner)
	local def = table.clone(body)
	def.id = body.id .. "+" .. partner.id
	def.name = body.id == partner.id and "Doble " .. body.name or body.name .. " Combinado"
	def.scale = math.min(math.max(body.scale, partner.scale) * Config.EnemyFusion.SCALE, Config.EnemyFusion.MAX_SCALE)
	local design = table.clone(body.design or {})
	local other = partner.design or {}
	design.head = other.head or design.head
	design.tail = design.tail or other.tail
	def.design = design
	def.fusion = { main = partner.main, accent = partner.accent, glow = partner.glow, shoulders = other.shoulders or "block", drill = other.drill or "cone" }
	def.power = math.floor((body.power + partner.power) * Config.EnemyFusion.POWER_BONUS)
	def.reward = math.floor((body.reward + partner.reward) * Config.EnemyFusion.POWER_BONUS)
	def.boss = nil
	def.fused = true
	def.partner = partner
	return def
end

local function resolveTarget(target, entry, sizeScale)
	target.size = math.floor(target.size * sizeScale / 2 + 0.5) * 2 -- los objetivos crecen con los mechas
	target.hp = math.floor(entry * target.hits)
	target.value = math.floor(target.hp * Config.VALUE_PER_HP * (target.valueMult or 1))
end
for _, zone in Config.Zones do
	Config.ZoneById[zone.id] = zone
	zone.entryPower = Config.ENTRY_DRILL_POWER * Config.Mechas[zone.requiredMecha].multiplier
	for _, target in zone.targets do
		resolveTarget(target, zone.entryPower, zone.targetScale or 1)
	end
	if zone.event then
		resolveTarget(zone.event.target, zone.entryPower, zone.targetScale or 1)
	end
	local crew = Config.PilotCrews[zone.id]
	for _, enemy in zone.enemies do
		if crew and not enemy.pilot then
			enemy.pilot = { species = crew.species }
			enemy.pilotName = (enemy.boss and "Caudillo " or "") .. crew.name .. " " .. crew.from
		end
		enemy.power = math.floor(zone.entryPower * enemy.px)
		enemy.reward = math.floor(enemy.power * Config.ENEMY_REWARD_PER_POWER * (enemy.boss and Config.BOSS_REWARD_MULT or 1))
	end
end

-- Centro (a ras de suelo) de una zona. Las de montaña van en cuadrícula 2x2 detrás de la base;
-- las de espacio son asteroides en fila, muy por encima.
function Config.zoneCFrame(zone)
	local origin = Config.MOUNTAIN_ORIGIN
	local size = Config.ZONE_SIZE
	if zone.kind == "Mountains" then
		local column = (zone.slot - 1) % 2            -- 0 = izquierda, 1 = derecha
		local row = math.floor((zone.slot - 1) / 2)   -- 0 = cerca, 1 = lejos
		return origin * CFrame.new((column - 0.5) * size, Config.GROUND_LIFT, -(Config.HUB_DEPTH + (row + 0.5) * size))
	end
	-- Sectores del espacio: en fila, cada uno más grande que el anterior, separados por vacío.
	local x = 0
	for _, other in Config.Zones do
		if other.kind == "Sky" and other.slot < zone.slot then
			x += Config.zoneSize(other) + Config.SPACE_GAP
		end
	end
	return origin * CFrame.new(x + Config.zoneSize(zone) / 2 - 2400, Config.SPACE_HEIGHT, -560)
end

function Config.zoneSize(zone)
	return zone.kind == "Mountains" and Config.ZONE_SIZE or zone.size or Config.SPACE_SIZE
end

-- Cuántas veces más objetivos y enemigos caben en una zona respecto a una de tamaño normal.
function Config.zoneDensity(zone)
	if zone.kind == "Mountains" then
		return 1
	end
	local ratio = Config.zoneSize(zone) / Config.SPACE_SIZE
	return math.clamp(ratio * ratio, 1, 4)
end

-- Zona de espacio en la que está una posición (para gravedad y luces), o nil.
-- ¿Está en el espacio (a la altura de los sectores, dentro o entre ellos)?
-- Otro place (el mundo abierto) puede fijar su altura con Config.SPACE_MIN_Y = número.
Config.SPACE_MIN_Y = nil
function Config.inSpace(position)
	return position.Y > (Config.SPACE_MIN_Y or Config.MOUNTAIN_ORIGIN.Position.Y + Config.SPACE_HEIGHT - 700)
end

function Config.skyZoneAt(position)
	for _, zone in Config.Zones do
		if zone.kind == "Sky" then
			local offset = Config.zoneCFrame(zone):PointToObjectSpace(position)
			local half = Config.zoneSize(zone) / 2 + 150
			if math.abs(offset.X) < half and math.abs(offset.Z) < half and offset.Y > -300 and offset.Y < 500 then
				return zone
			end
		end
	end
	return nil
end

function Config.mechaPower(drillPower, tier)
	local def = Config.Mechas[tier]
	return def and drillPower * def.multiplier or 0
end

-- Pulsaciones necesarias en un choque según la relación enemigo / jugador.
function Config.clashPresses(playerPower, enemyPower)
	local C = Config.Combat
	local ratio = enemyPower / math.max(playerPower, 1)
	return math.clamp(math.round(C.CLASH_BASE_PRESSES * ratio), C.CLASH_MIN_PRESSES, C.CLASH_MAX_PRESSES)
end

function Config.isOverpowered(playerPower, enemyPower)
	return enemyPower >= playerPower * Config.Combat.INSTAKILL_RATIO
end

return Config
