-- Ajustes del combate de taladros a pie. Todo lo que hay que equilibrar está aquí.
--
-- Niveles: el nivel de combate sale de la potencia del taladro (con sus mejoras).
--   nivel = 1 + floor(log(potencia) / log(LEVEL_BASE))
--   Potencia 1 -> Nv 1, 3 -> Nv 5, 8 -> Nv 10, 22 -> Nv 14, 60 -> Nv 19, 170 -> Nv 24.
-- Cada campo tiene un nivel base = nivel que da su requiredPower.
return {
	LEVEL_BASE = 1.25,

	-------------------------------------------------------------- ENEMIGOS
	-- Nivel de cada enemigo = nivel base del campo + aleatorio(LEVEL_SPREAD).
	-- ELITE_CHANCE de que salga un élite con +ELITE_BONUS niveles (suele ser
	-- un "no te acerques" para los jugadores que acaban de entrar).
	LEVEL_SPREAD = { -1, 3 },
	ELITE_CHANCE = 0.08,
	ELITE_BONUS = 3,           -- los élites se pueden pelear: son más listos (modificador), no imposibles
	ELITE_REWARD = 3,          -- x monedas de un élite

	ENEMY_HITS_TO_KILL = 5,    -- golpes normales para matar a uno de tu mismo nivel (19-12: 8 -> 5, apto para niños)
	ENEMY_BASE_DAMAGE = 11,    -- daño por golpe a un jugador de su mismo nivel (vida 100; 19-12: 14 -> 11)
	DAMAGE_GROWTH = 1.25,      -- x daño por cada nivel de diferencia
	ENEMY_SPEED = 11,          -- studs/s (el jugador anda a 28)
	AGGRO_RANGE = 70,
	MAX_STEP_UP = 6,           -- en terreno con relieve no suben escalones más altos que esto (los rodean)
	MAX_STEP_DOWN = 14,        -- ni se tiran por caídas mayores que esto
	FIELD_HALF_SIZE = 62,      -- los enemigos no salen de su zona (media anchura 70, con margen)
	ENGAGED_SECONDS = 45,      -- solo persiguen a quien ha taladrado o atacado hace poco (los AFK con mineros están a salvo)
	ATTACK_RANGE = 7.5,
	-- Fichas de ataque (nota de la bóveda «Squad AI - Attack Tokens»): como mucho estos enemigos
	-- pueden estar cargando o golpeando a la vez al mismo jugador. Los demás le rondan.
	-- Los jefes no cuentan ni gastan ficha.
	MAX_ATTACKERS = 2,         -- 19-12: 3 -> 2 (a un niño le desbordaban tres a la vez)
	WINDUP_TIME = 0.75,        -- el enemigo "carga" el taladro (se ve brillar en rojo)
	STRIKE_TIME = 0.3,
	RECOVER_TIME = 0.9,
	REWARD_ROCKS = 10,         -- recompensa = valor de la roca más común del campo * esto
	REWARD_LEVEL_GROWTH = 1.12,

	-------------------------------------------------------------- JUGADOR
	ATTACK_COOLDOWN = 0.4,
	ATTACK_RANGE_PLAYER = 11,   -- 19-12: 9 -> 11 (alcance generoso)
	-- Auto-apuntado (19-12, apto para niños): al atacar, el personaje se gira solo hacia el
	-- enemigo más cercano a menos de AIM_ASSIST_RANGE studs y da un saltito hacia él. El servidor
	-- acepta el enemigo que pide el cliente si está al alcance (más AIM_SLACK por el retardo) y,
	-- si no, el más cercano al alcance en cualquier dirección (antes tenía que estar delante).
	AIM_ASSIST_RANGE = 18,
	AIM_SLACK = 4,
	AIM_LUNGE = 30,            -- impulso del saltito hacia el enemigo (studs/s)
	ATTACK_DAMAGE_MULT = 1,     -- daño = potencia * esto (los enemigos tienen vida a escala)
	-- Combo: tres golpes seguidos (menos de COMBO_RESET s entre uno y otro);
	-- el tercero es un golpe fuerte que pega más, empuja y aturde.
	COMBO_RESET = 1.1,
	COMBO_FINISHER_MULT = 2.2,
	COMBO_KNOCKBACK = 5,
	COMBO_STAGGER = 0.6,
	-- Guardia (mantener C, gatillo izquierdo del mando o botón 🛡 en móvil).
	BLOCK_REDUCTION = 0.7,      -- parte del daño que quita la guardia (solo de frente)
	BLOCK_WALKSPEED = 7,        -- en guardia andas despacio
	BLOCK_REARM = 0.45,         -- tras soltar la guardia, tiempo hasta poder volver a parar
	PARRY_WINDOW = 0.22,        -- levantar la guardia como mucho esto antes del golpe = parada
	PARRY_STUN = 0.9,           -- segundos que el jugador parado no puede atacar ni cubrirse
	PARRY_STAGGER = 1.4,        -- segundos de aturdimiento de un enemigo parado
	COUNTER_WINDOW = 1.6,       -- tras una parada, tu siguiente golpe es fuerte
	GUARD_BREAK_TIME = 1.6,     -- con la guardia rota no puedes cubrirte
	-- Esquiva (Q, botón B del mando o botón 💨 en móvil).
	DODGE_COOLDOWN = 1.2,
	DODGE_INVULN = 0.4,         -- segundos sin poder recibir golpes
	DODGE_SPEED = 75,
	-- Racha: cada baja antes de STREAK_WINDOW s da +STREAK_BONUS de monedas
	-- (hasta STREAK_MAX veces). Morir la reinicia.
	STREAK_WINDOW = 12,
	STREAK_BONUS = 0.1,
	STREAK_MAX = 5,

	-------------------------------------------------------------- MOVIMIENTOS
	-- El combate no es un solo botón: según cómo y cuándo ataques sale un
	-- movimiento distinto.
	--   Toque, toque, toque        combo: estocada, barrido y golpe fuerte
	--   Mantener el 1.er golpe     Perforación: carga y sal disparado atravesando en línea
	--   Mantener el 2.º golpe      Sacacorchos: levanta al enemigo por los aires
	--   Atacar en el aire          Caída en barrena: golpe de área al aterrizar
	--   Atacar tras esquivar       Contraestocada (fuerte si la esquiva fue perfecta)
	--   Atacar en guardia          Barrido: aparta a todos los que te rodean
	HOLD_TIME = 0.28,           -- mantener el botón de ataque este tiempo = movimiento especial
	JUGGLE_BONUS = 1.3,         -- x daño a un enemigo que está por los aires
	Moves = {
		Pierce   = { name = "Perforación", chargeTime = 0.9, minCharge = 0.28, length = { 10, 24 }, width = 5, mult = { 1.3, 3 }, dash = { 16, 34 }, stagger = 0.7, cooldown = 0.6 },
		Launcher = { name = "Sacacorchos", mult = 1.3, launchTime = 1.2, launchHeight = 9, cooldown = 3 },
		Sweep    = { name = "Barrido", radius = 8, mult = 0.9, knockback = 6, stagger = 0.5, cooldown = 2.5 },
		Plunge   = { name = "Caída en barrena", radius = 9, mult = 1.6, launchedBonus = 2, stagger = 0.8, cooldown = 1.5 },
		Dash     = { name = "Contraestocada", window = 0.6, mult = 1.5, range = 4, cooldown = 0.4 },
	},
	-- Giro: medidor 0-100. Lleno, la siguiente Perforación es una Giga Perforación.
	SPIN = {
		perHit = 6, perHeavy = 12, perParry = 25, perPerfect = 25, perKill = 15,
		lostOnHit = 25,
		decayDelay = 4, decayPerSecond = 6,
		damageBonus = 0.5,       -- +50 % de daño con el Giro lleno (proporcional)
		overdriveMult = 2,       -- x daño (y doble de ancho) de la Giga Perforación
	},
	-- Estilos de choque de taladros (uno al azar en cada choque contra enemigos).
	--   mash: machacar. rhythm: pulsar justo cuando el anillo se cierra.
	--   rev: mantener para revolucionar y soltar en la zona verde.
	CLASH_STYLES = { "mash", "rhythm", "rev" },
	-- Contra enemigos (19-12, apto para niños): solo machacar, que se entiende a la primera.
	-- Los otros estilos siguen en el PvP.
	CLASH_STYLES_PVE = { "mash" },
	-- Perder un choque contra un enemigo ya NO te mata: te empuja y te quita lo que un golpe
	-- normal (x CLASH_LOSE_DAMAGE). true = como antes (tu taladro estalla y caes).
	CLASH_LOSE_KILLS = false,
	CLASH_LOSE_DAMAGE = 1,
	-- Combate para niños (20-12-2026): los enemigos NO matan. Si un golpe te dejaría sin vida,
	-- te quedas con la vida llena, RESCUE_INVULN s sin recibir golpes y CombatService avisa con
	-- PlayerDefeated(player, enemigo, true): el PvE te lleva al campamento seguro. Sin pantalla de
	-- muerte ni reaparición. true = como antes (Health = 0 y reapareces). El PvP no cambia.
	ENEMIES_KILL = false,
	RESCUE_INVULN = 3,
	RHYTHM = { interval = 0.6, window = 0.14, push = 5.5, miss = 2 },   -- push/miss en veces una pulsación
	REV = { time = 0.9, zone = { 0.68, 0.9 }, push = 9, miss = 3 },

	-------------------------------------------------------------- ROBOTS ACOMPAÑANTES
	-- Los robots que te siguen pegan al enemigo que te ha fijado (daño por
	-- segundo = MinerService.followerDps * mult), pero nunca lo rematan: lo
	-- dejan como mucho a FOLLOWER_MIN_HP de su vida y el golpe final es tuyo.
	-- En un choque de taladros se quedan mirando.
	FOLLOWER_DAMAGE_MULT = 1,
	FOLLOWER_MIN_HP = 0.1,
	FOLLOWER_RANGE = 60,

	-------------------------------------------------------------- CHOQUES
	-- Hay choque cuando atacáis a la vez: tú atacas en los últimos CLASH_WINDOW
	-- segundos de su carga o durante su golpe, o él golpea justo después de tu ataque.
	CLASH_WINDOW = 0.35,
	CLASH_INTRO = 1.0,          -- animación de cámara antes de empezar a machacar
	CLASH_MAX_TIME = 7,         -- si nadie gana, salís despedidos (empate)
	CLASH_DISTANCE = 7,         -- distancia entre los dos al chocar
	-- Barra 0..1 (empieza en 0.5). Ganas al llegar a 1, pierdes (y mueres) en 0.
	PUSH_PER_PRESS = 0.055,     -- cada pulsación tuya (a igualdad de nivel)
	ENEMY_PUSH_PER_SEC = 0.16,  -- lo que empuja el enemigo por segundo (a igualdad de nivel; 19-12: 0.22 -> 0.16)
	PUSH_LEVEL_GROWTH = 1.13,   -- cada nivel de ventaja multiplica tu empuje y divide el suyo
	MAX_PRESSES_PER_SEC = 18,   -- anti-autoclicker
	-- Diferencia enorme de nivel: sin cámara ni quick time.
	--   enemigo >= tú + OVERWHELM_GAP -> 2 s de choque, tu taladro estalla y mueres.
	--   tú >= enemigo + OVERWHELM_GAP -> lo atraviesas al instante.
	OVERWHELM_GAP = 8,
	OVERWHELM_TIME = 2,

	FINISHER_TIME = 2.4,        -- el servidor borra al enemigo tras la animación

	-------------------------------------------------------------- PVP
	-- Jugador contra jugador con las mismas reglas de nivel y choque.
	-- Solo en el MUNDO ABIERTO (atributo "OpenWorld" del jugador o
	-- CombatService.pvpZoneCheck) y solo entre jugadores con el PvP activado.
	-- En la plaza, las minas privadas y las zonas de farmeo no hay PvP.
	PVP = {
		enabled = true,
		inFields = false,  -- true = también en las zonas de farmeo (no recomendado)
		safeFields = {},   -- con inFields: zonas que siguen sin PvP, p. ej. { [1] = true }
		baseDamage = 18,   -- daño por golpe a un jugador de tu mismo nivel (vida 100)
		heavyMult = 1.6,   -- el golpe fuerte del combo en PvP (además rompe la guardia)
		lockSeconds = 10,  -- tras pegar o recibir, no puedes quitar el PvP en este tiempo
		-- Botín: al morir pierdes parte de tus monedas y se las lleva quien te mata.
		--   fracción = dropFraction * dropLevelGrowth ^ (nivel víctima - nivel asesino)
		-- Mismo nivel: 10 %. Un novato que mata a un veterano se lleva hasta el 30 %.
		-- Un veterano que mata a un novato solo le quita el 0,5 %.
		dropFraction = 0.10,
		dropLevelGrowth = 1.15,
		dropMinFactor = 0.05,
		dropMaxFactor = 3,
		repeatSeconds = 90, -- matar al mismo jugador otra vez en este tiempo no le quita nada
		-- Premio extra que no sale de la víctima (0 = desactivado): valor de la roca
		-- común de la mejor zona de la víctima * rewardRocks, con el mismo ajuste de nivel.
		rewardRocks = 0,
		rewardLevelGrowth = 1.2,
		rewardMinFactor = 0.05,
		rewardMaxFactor = 3,
	},


	-------------------------------------------------------------- TEMBLOR
	-- Cada campo tiene un medidor de temblor (0-100). Sube al taladrar rocas de
	-- ese campo y un poco con el tiempo si hay jugadores dentro. Al llegar a 100:
	-- ¡TERREMOTO! salen enemigos del suelo y el medidor vuelve a 0.
	-- La plaza (y la mina privada, que no es un campo) nunca tiembla.
	TREMOR = {
		perHit = 0.6,
		perRockBroken = 3,
		perSecondWithPlayers = 0.35,
		decayPerSecond = 1.5,       -- sin jugadores dentro
		wave = { 2, 4 },            -- tope de enemigos por terremoto = wave[2] (+1 por cada jugador extra); salen en grupos (Squads)
		maxEnemiesPerField = 8,
		despawnAfter = 30,          -- s sin jugadores en el campo
		-- Campos sin temblor (por id). Pon aquí la zona inicial si no quieres
		-- combate en ella: p. ej. { [1] = true }.
		disabledFields = { [1] = true, [10] = true }, -- Pradera (zona inicial, sin enemigos) e -- Islas Flotantes: el suelo no es plano; actívalo cuando se pruebe en Studio
	},

	-------------------------------------------------------------- ATAQUES DE LOS ENEMIGOS
	-- Cada ataque avisa antes de pegar ("windup"): el enemigo brilla en ROJO si se
	-- puede parar con la guardia y en NARANJA si no (hay que apartarse o esquivar),
	-- y los ataques de área o de línea pintan su zona en el suelo.
	--   range/minRange  distancia a la que lo usa      windup/strike/recover  tiempos (s)
	--   damage          en veces el golpe normal       cooldown               s entre usos
	--   clash           true = se puede chocar taladros contra él
	Attacks = {
		Thrust = { range = 7.5, windup = 0.75, strike = 0.3, recover = 0.9, damage = 1, clash = true },
		Jab    = { range = 6, windup = 0.45, strike = 0.22, recover = 0.6, damage = 0.45, clash = true },
		-- Embestida en línea recta: si falla se queda vendido un buen rato.
		Charge = { minRange = 12, range = 36, windup = 1.1, strike = 0.75, recover = 1.7, damage = 1.6, distance = 40, width = 6, cooldown = 6 },
		-- Pisotón: círculo en el suelo, no se puede parar.
		Slam   = { range = 11, windup = 1.15, strike = 0.3, recover = 1.3, damage = 1.5, radius = 9, unblockable = true, cooldown = 5 },
		-- Pisotón doble: tras el primero, una segunda onda más grande.
		Nova   = { range = 14, windup = 1.3, strike = 0.3, recover = 1.6, damage = 1.5, radius = 9, unblockable = true, cooldown = 11, afterDelay = 1.0, afterRadius = 20 },
		-- Giro de taladro alrededor.
		Spin   = { range = 9, windup = 0.8, strike = 0.7, recover = 1.1, damage = 1.1, radius = 7, cooldown = 6 },
		-- Disparo de broca: se esquiva, se bloquea... o se devuelve con una parada.
		Shot   = { minRange = 9, range = 40, windup = 0.85, strike = 0.25, recover = 1.1, damage = 0.8, speed = 60, cooldown = 2.2, count = 1 },
		Volley = { minRange = 9, range = 46, windup = 1.1, strike = 0.25, recover = 1.3, damage = 0.7, speed = 55, cooldown = 8, count = 5, spread = 14 },
		-- Se entierra y sale justo debajo de ti.
		Burrow = { minRange = 10, range = 45, windup = 1.7, dig = 0.6, strike = 0.35, recover = 1.2, damage = 1.4, radius = 5, unblockable = true, cooldown = 7 },
		-- Mecha encendida: corre hacia ti, se infla (círculo NARANJA) y explota. Si lo derribas
		-- antes, no explota y cobras la baja; si explota, desaparece sin premio.
		Fuse   = { range = 7.5, windup = 1.1, strike = 0.2, recover = 0.1, damage = 1.8, radius = 8, unblockable = true, selfDestruct = true },
	},
	REFLECT_DAMAGE = 0.3,      -- una broca devuelta con una parada quita esta parte de la vida (y aturde)
	REFLECT_DAMAGE_BOSS = 0.02,

	-------------------------------------------------------------- TIPOS DE ENEMIGO
	-- hp/speed/size/reward multiplican los valores normales. attacks: por orden de
	-- preferencia. keepAway: distancia que intenta mantener. poise: el golpe fuerte
	-- no lo empuja. frontArmor: parte del daño que quita su escudo si le pegas de
	-- frente (el golpe fuerte, una parada o rodearlo lo evitan).
	Archetypes = {
		Grunt    = { attacks = { "Thrust" } },
		Swarm    = { title = "Broquilla", hp = 0.3, speed = 1.45, size = 0.55, reward = 0.35, attacks = { "Jab" } },
		Charger  = { title = "Embestidor", hp = 0.9, speed = 1.1, reward = 1.2, attacks = { "Charge", "Thrust" } },
		Shooter  = { title = "Lanzabrocas", hp = 0.6, speed = 0.95, size = 0.85, reward = 1.1, keepAway = 22, attacks = { "Shot" } },
		Brute    = { title = "Pisón", hp = 2.4, speed = 0.7, size = 1.45, reward = 2.2, poise = true, attacks = { "Slam", "Thrust" } },
		Burrower = { title = "Topo", hp = 0.8, reward = 1.3, attacks = { "Burrow", "Thrust" } },
		Shield   = { title = "Blindado", hp = 1.3, speed = 0.9, reward = 1.6, frontArmor = 0.5, attacks = { "Spin", "Thrust" } }, -- 19-12: escudo 0.8 -> 0.5
		-- Explosivo (PvE): poca vida, corre mucho y se inmola. Pregunta: «¿sabes salir a tiempo?».
		Exploder = { title = "Petardo", hp = 0.5, speed = 1.6, size = 0.8, reward = 0.6, attacks = { "Fuse" } },
		-- Apoyo (PvE): se queda atrás y pone escudo a un aliado. Pregunta: «¿derribas primero al que ayuda?».
		Support  = { title = "Bobina", hp = 0.8, speed = 0.9, reward = 1.2, keepAway = 18, support = true, attacks = { "Jab" } },
	},
	-- Escudo que pone un Apoyo a un aliado cercano: quita `reduction` del daño durante `duration` s.
	SUPPORT = { range = 30, duration = 3, cooldown = 7, reduction = 0.4 }, -- 19-12: más flojo (antes 4 s, 6 s, 0.6)
	-- Tipos de enemigo que viven en cada zona: todas tienen varios desde el
	-- principio y cada una su mezcla propia. El primero es el más habitual.
	Rosters = {
		[1]  = { "Grunt", "Swarm", "Charger" },                       -- Pradera Pedrusca
		[2]  = { "Swarm", "Grunt", "Shooter", "Burrower" },           -- Bosque de Setas
		[3]  = { "Charger", "Shield", "Swarm", "Grunt" },             -- Playa de Coral
		[4]  = { "Brute", "Grunt", "Burrower", "Shooter" },           -- Cantera Vieja
		[5]  = { "Shooter", "Shield", "Swarm", "Charger" },           -- Cueva de Cristal
		[6]  = { "Burrower", "Brute", "Grunt", "Swarm" },             -- Mina Abandonada
		[7]  = { "Shield", "Charger", "Shooter", "Brute" },           -- Gruta Helada
		[8]  = { "Brute", "Charger", "Burrower", "Shooter", "Swarm" }, -- Volcán Burbujeante
		[9]  = { "Shield", "Burrower", "Shooter", "Swarm", "Brute" }, -- Desierto de Ruinas
		[10] = { "Charger", "Shooter", "Swarm", "Shield", "Grunt" },  -- Islas Flotantes
		[11] = { "Grunt", "Swarm", "Charger", "Shooter", "Brute", "Burrower", "Shield" }, -- Chatarrería de Robots
		[12] = { "Shield", "Brute", "Charger", "Shooter", "Burrower", "Swarm", "Grunt" }, -- Cumbre de la Tormenta
	},
	-- Grupos que salen en cada terremoto. En una zona solo salen los grupos
	-- cuyos tipos están todos en su Roster; los que llevan su tipo habitual
	-- salen más a menudo y no se repite el grupo anterior.
	Squads = {
		{ units = { "Grunt" } },
		{ units = { "Grunt", "Grunt" } },
		{ units = { "Swarm", "Swarm", "Swarm" } },
		{ units = { "Swarm", "Swarm", "Swarm", "Swarm" } },
		{ units = { "Grunt", "Swarm", "Swarm" } },
		{ units = { "Charger" } },
		{ units = { "Charger", "Grunt" } },
		{ units = { "Charger", "Swarm", "Swarm" } },
		{ units = { "Shooter" } },
		{ units = { "Shooter", "Grunt" } },
		{ units = { "Shooter", "Swarm", "Swarm" } },
		{ units = { "Shooter", "Shooter", "Swarm", "Swarm" } },
		{ units = { "Burrower" } },
		{ units = { "Burrower", "Burrower" } },
		{ units = { "Burrower", "Grunt" } },
		{ units = { "Burrower", "Shooter" } },
		{ units = { "Burrower", "Charger" } },
		{ units = { "Brute" } },
		{ units = { "Brute", "Swarm", "Swarm" } },
		{ units = { "Brute", "Shooter" } },
		{ units = { "Brute", "Grunt" } },
		{ units = { "Shield" } },
		{ units = { "Shield", "Shooter" } },
		{ units = { "Shield", "Charger" } },
		{ units = { "Shield", "Swarm", "Swarm" } },
		{ units = { "Shield", "Shield", "Swarm", "Swarm" } },
		{ units = { "Brute", "Shield", "Shooter" } },
		{ units = { "Charger", "Charger", "Burrower" } },
	},
	-- Los élites (★) llevan uno de estos modificadores.
	EliteMods = {
		Veloz   = { title = "Veloz", speed = 1.35, tempo = 0.75 },            -- corre más y avisa menos
		Titan   = { title = "Titán", hp = 1.8, size = 1.2, poise = true },    -- enorme y no se le empuja
		Furioso = { title = "Furioso", enrageAt = 0.5, enrageTempo = 0.65 },  -- a media vida se enfada y ataca mucho más rápido
	},

	-------------------------------------------------------------- JEFES DE REGIÓN
	-- Un jefe por región (zonas 4, 8 y 12). Sale cuando entre todos se derrotan
	-- killsToSummon enemigos en su zona. Se pelea en grupo, tiene 3 fases (a 2/3 y
	-- 1/3 de vida ruge, llama refuerzos y estrena ataques) y está pensado para
	-- durar 4-5 minutos. No se le puede atravesar de un choque: ganar el choque le
	-- quita clashDamage de la vida y lo deja aturdido.
	BOSS = {
		killsToSummon = 20,
		cooldown = 600,            -- s hasta que puede volver a salir tras caer
		hits = 400,                -- vida = golpes normales de un jugador de su nivel (~4-5 min a solas)
		hpPerExtraPlayer = 0.6,    -- +60 % de vida por cada jugador extra
		levelBonus = 1,
		size = 2.6,
		rewardMult = 40,           -- x recompensa de un enemigo normal, para CADA participante
		clashDamage = 0.1,
		phaseAt = { 0.66, 0.33 },
		phaseTempo = 0.88,         -- cada fase ataca un poco más rápido
		roarTime = 2.5,            -- s inmune mientras ruge al cambiar de fase
	},
	Bosses = {
		[4] = {
			name = "Gran Cantero",
			phases = { { "Slam", "Thrust" }, { "Slam", "Charge", "Volley", "Thrust" }, { "Nova", "Charge", "Volley", "Spin", "Thrust" } },
			adds = { { "Swarm", "Swarm", "Swarm" }, { "Shooter", "Shooter", "Grunt" } },
		},
		[8] = {
			name = "Rey Magma",
			phases = { { "Slam", "Shot", "Thrust" }, { "Nova", "Burrow", "Volley", "Thrust" }, { "Nova", "Burrow", "Charge", "Volley", "Spin", "Thrust" } },
			adds = { { "Charger", "Swarm", "Swarm" }, { "Brute", "Shooter" } },
		},
		[12] = {
			name = "Señor de la Tormenta",
			phases = { { "Volley", "Spin", "Thrust" }, { "Nova", "Charge", "Volley", "Spin", "Thrust" }, { "Nova", "Burrow", "Charge", "Volley", "Spin", "Thrust" } },
			adds = { { "Shield", "Shooter", "Shooter" }, { "Brute", "Burrower", "Charger" } },
		},
	},

	-------------------------------------------------------------- ASPECTO
	-- Enemigos "cubo" con cara en el cuerpo y brazo-taladro. Uno por campo.
	-- Si no se da body/accent, se usan los colores de la zona (stone y accent).
	-- name = nombre del Peón; los demás tipos se llaman "<tipo> <zone>".
	Enemies = {
		[1]  = { name = "Cubito Gruñón", zone = "de la Pradera",   size = 4.5 }, -- Pradera Pedrusca
		[2]  = { name = "Cubo Seta", zone = "de las Setas",       size = 4.6 }, -- Bosque de Setas
		[3]  = { name = "Cubo Coral", zone = "del Coral",      size = 4.7 }, -- Playa de Coral
		[4]  = { name = "Cubo Cantero", zone = "de la Cantera",    size = 4.9 }, -- Cantera Vieja
		[5]  = { name = "Cubo Amatista", zone = "de Cristal",   size = 5.0 }, -- Cueva de Cristal
		[6]  = { name = "Cubo Minero", zone = "de la Mina",     size = 5.1 }, -- Mina Abandonada
		[7]  = { name = "Cubo de Hielo", zone = "de Hielo",   size = 5.2 }, -- Gruta Helada
		[8]  = { name = "Magmacubo", zone = "de Magma",       size = 5.4 }, -- Volcán Burbujeante
		[9]  = { name = "Cubo Momia", zone = "de las Ruinas",      size = 5.5 }, -- Desierto de Ruinas
		[10] = { name = "Cubo Nube", zone = "de las Nubes",       size = 5.6 }, -- Islas Flotantes
		[11] = { name = "Chatarracubo", zone = "de Chatarra",    size = 5.8 }, -- Chatarrería de Robots
		[12] = { name = "Cubo Tormenta", zone = "de la Tormenta",   size = 6.0 }, -- Cumbre de la Tormenta
	},
	PLAYER_ENERGY = Color3.fromRGB(190, 80, 255), -- energía del jugador por defecto (morada)

	-------------------------------------------------------------- HABILIDADES
	-- Cada taladro tiene su color de energía y una habilidad especial
	-- (tecla R, botón Y del mando o el botón de la pantalla).
	-- Si un taladro no está en la lista, usa el del id anterior más cercano.
	DrillStyles = {
		[1]  = { energy = Color3.fromRGB(255, 190, 90),  ability = "Quake" },  -- Taladrito
		[2]  = { energy = Color3.fromRGB(255, 220, 60),  ability = "Charge" }, -- Taladro de mano
		[3]  = { energy = Color3.fromRGB(90, 210, 255),  ability = "Chain" },  -- Taladro eléctrico
		[4]  = { energy = Color3.fromRGB(60, 150, 255),  ability = "Whirl" },  -- Taladro marino
		[5]  = { energy = Color3.fromRGB(255, 70, 70),   ability = "Charge" }, -- Perforadora
		[6]  = { energy = Color3.fromRGB(255, 170, 240), ability = "Laser" },  -- Taladro de cuarzo
		[7]  = { energy = Color3.fromRGB(230, 235, 245), ability = "Whirl" },  -- Taladro de vapor
		[8]  = { energy = Color3.fromRGB(150, 230, 255), ability = "Quake" },  -- Rompehielos
		[9]  = { energy = Color3.fromRGB(255, 120, 30),  ability = "Quake" },  -- Taladro de magma
		[10] = { energy = Color3.fromRGB(255, 205, 60),  ability = "Charge" }, -- Barrena del faraón
		[11] = { energy = Color3.fromRGB(120, 255, 240), ability = "Laser" },  -- Taladro láser
		[12] = { energy = Color3.fromRGB(200, 210, 230), ability = "Giga" },   -- Barrena Titán
		[13] = { energy = Color3.fromRGB(255, 240, 90),  ability = "Chain" },  -- Taladro de tormenta
		[14] = { energy = Color3.fromRGB(255, 90, 220),  ability = "Giga" },   -- Barrena Infinita
	},
	-- shape: "circle" (radius), "line" (length, width) o "chain" (range, count).
	-- mult = daño en veces tu potencia. stagger = segundos de aturdimiento.
	-- ticks/interval = golpes repetidos. dash = studs que avanza el jugador.
	Abilities = {
		Quake  = { name = "Golpe Sísmico",    icon = "SISMO", cooldown = 7,  shape = "circle", radius = 11, mult = 1.6, stagger = 0.8 },
		Charge = { name = "Embestida",        icon = "CARGA", cooldown = 7,  shape = "line", length = 20, width = 6, mult = 2.2, stagger = 0.5, dash = 20 },
		Chain  = { name = "Cadena Eléctrica", icon = "RAYO", cooldown = 8,  shape = "chain", range = 24, count = 4, mult = 1.6, stagger = 1.2 },
		Whirl  = { name = "Torbellino",       icon = "GIRO", cooldown = 9,  shape = "circle", radius = 12, mult = 1.1, stagger = 0.4, ticks = 3, interval = 0.3 },
		Laser  = { name = "Rayo Perforador",  icon = "LÁSER", cooldown = 9,  shape = "line", length = 60, width = 4, mult = 3.2, stagger = 0.6 },
		Giga   = { name = "Giga Taladro",     icon = "GIGA", cooldown = 12, shape = "line", length = 34, width = 12, mult = 5, stagger = 1.2, dash = 26 },

		-- Especiales de los Brainbots (Config/Brainbots). fx = efecto del cliente que reutiliza
		-- (Combat/Abilities). shieldTime = s sin recibir daño al lanzarlo. Su daño ya lleva la
		-- potencia del Brainbot (rareza, nivel y modo) por CombatService.setModifier.
		BB_Redoble     = { name = "Redoble",          icon = "PUM",    fx = "Quake",  cooldown = 7,  shape = "circle", radius = 9,  mult = 0.9, stagger = 1.0, ticks = 3, interval = 0.35 },
		BB_Tenaza      = { name = "Tenaza",           icon = "PINZA",  fx = "Charge", cooldown = 7,  shape = "line", length = 14, width = 6, mult = 2.0, stagger = 0.8, dash = 8 },
		BB_Tostadas    = { name = "Lluvia de tostadas", icon = "TOSTA", fx = "Whirl", cooldown = 9,  shape = "circle", radius = 14, mult = 0.7, stagger = 0.3, ticks = 4, interval = 0.3 },
		BB_Siesta      = { name = "Siesta blindada",  icon = "SIESTA", fx = "Quake",  cooldown = 10, shape = "circle", radius = 8,  mult = 2.2, stagger = 1.2, shieldTime = 2 },
		BB_Barrena     = { name = "Barrena",          icon = "BROCA",  fx = "Charge", cooldown = 8,  shape = "line", length = 26, width = 6, mult = 2.6, stagger = 0.6, dash = 22 },
		BB_Jazz        = { name = "Solo de jazz",     icon = "JAZZ",   fx = "Laser",  cooldown = 9,  shape = "line", length = 30, width = 10, mult = 1.8, stagger = 1.0 },
		BB_Tobogan     = { name = "Tobogán helado",   icon = "HIELO",  fx = "Charge", cooldown = 8,  shape = "line", length = 24, width = 7, mult = 2.2, stagger = 1.0, dash = 20 },
		BB_Quiquiriqui = { name = "Quiquiriquí eléctrico", icon = "QUIQUI", fx = "Chain", cooldown = 8, shape = "chain", range = 26, count = 4, mult = 2.0, stagger = 1.2 },
		BB_Pizza       = { name = "Pizza giratoria",  icon = "PIZZA",  fx = "Whirl",  cooldown = 10, shape = "circle", radius = 13, mult = 1.6, stagger = 0.5, ticks = 3, interval = 0.3 },
	},
	ABILITY_PVP_MULT = 0.6, -- las habilidades pegan menos a otros jugadores
	ENEMY_ENERGY = Color3.fromRGB(255, 95, 45),   -- energía del enemigo si su broca no tiene color (naranja rojizo)

	-- Sonidos opcionales: pega aquí IDs de audio (rbxassetid://...) cuando los tengas.
	Sounds = {
		Hit = "rbxassetid://9118628772", -- golpe en roca (Pro Sound Effects)
		Clash = "rbxassetid://9125672726", -- choque de metal (Pro Sound Effects)
		Finisher = "rbxassetid://9118612665", -- impacto con escombro (Pro Sound Effects)
		Shatter = "rbxassetid://9114858583", -- hielo que se parte (Pro Sound Effects)
		Quake = "rbxassetid://9118614718", -- derrumbe (Pro Sound Effects)
	},
}
