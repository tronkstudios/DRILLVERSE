-- PvE: bichos de cubos que viven en los campamentos de las regiones (el primero, el Bosque).
-- Diseño: docs/combate-robots/PROPUESTA.md (sección 6) e IMPLEMENTACION.md.
--
-- Caer en el PvE NO cuesta nada: reapareces en el campamento seguro con todo.
-- El servidor decide quién sale, su nivel, el botín y las probabilidades (PveService +
-- shared/PveFormulas). El cliente solo dibuja.
--
-- DÓNDE ESTÁN LOS CAMPAMENTOS (coordinación con el hilo del mapa, sin tocar el mapa):
--   * Una Part anclada con la etiqueta "PveCamp" y el atributo Camp = "<id de Camps>" marca el
--     centro de cada campamento. Opcional: atributo Radius (studs) para cambiar CAMP_RADIUS.
--   * Una Part con la etiqueta "PveSafeSpawn" y el atributo Region = "<id de Regions>" es el
--     campamento seguro donde reapareces tras caer (sin bichos en SAFE_RADIUS).
-- Sin esas piezas el PvE no saca a nadie (avisa una vez en la salida). PvP: nada (más adelante).
local Parcelas = require(script.Parent.Parcelas)

local Pve = {}

------------------------------------------------------------------ LÍMITES (rendimiento móvil)
Pve.MAX_AWAKE_PER_PLAYER = 12   -- bichos despiertos alrededor de cada jugador
Pve.MAX_AWAKE_SERVER = 40       -- en todo el servidor
Pve.WAKE_RADIUS = 250           -- un campamento sin jugadores a esta distancia se duerme
Pve.SLEEP_AFTER = 30            -- s sin nadie cerca antes de recoger sus bichos
Pve.CAMP_RADIUS = 70            -- radio de paseo de los bichos y de "estar en el campamento"
Pve.SAFE_RADIUS = 45            -- alrededor del campamento seguro no aparece ni entra nadie
Pve.LEASH = 110                 -- un bicho deja de perseguirte a esta distancia de su campamento
Pve.TICK = 0.5                  -- s entre repasos del director (no hace falta más)

------------------------------------------------------------------ BICHOS SUELTOS
Pve.AMBIENT = 3                 -- bichos paseando en cada campamento despierto
Pve.AMBIENT_RESPAWN = 12        -- s entre reposiciones (uno cada vez)

------------------------------------------------------------------ CACERÍAS
-- Cada HUNT_EVERY s un campamento con jugadores dentro se alborota y salen 3 oleadas,
-- compradas con un presupuesto de créditos (más jugadores, más bichos). La quinta cacería
-- de un campamento con jefe trae al jefe en la última oleada.
Pve.HUNT = {
	every = 180,
	waves = 3,
	waveGap = 10,               -- s entre oleadas (o antes, si se acaba la anterior)
	budget = 10,                -- créditos de cada oleada con un jugador
	budgetPerPlayer = 4,        -- créditos extra por cada jugador más en el campamento
	bossEvery = 5,              -- cacerías hasta el jefe
	bossCooldown = 600,         -- s hasta que el jefe puede volver
}

------------------------------------------------------------------ NIVEL
-- Los bichos salen al nivel del jugador más alto del campamento (pensado para un niño:
-- a igual nivel hacen falta 8-10 golpes para derribarte). Élite: +Combat.ELITE_BONUS.
Pve.LEVEL_SPREAD = { -1, 1 }
Pve.ELITE_CHANCE = 0.06
Pve.SHINY_CHANCE = 0.02         -- variante brillante (dorada): trofeo especial

------------------------------------------------------------------ RECOMPENSAS
-- Monedas por baja = SECONDS_OF_MINING s del ingreso de picar y vender en tu zona abierta más
-- alta (tabla MINING_COINS_PER_MIN) x reward de la especie (x3 si es élite). A unas 6 bajas por
-- minuto, el PvE paga cerca del 40 % de lo que paga picar: picar sigue siendo lo que más da.
Pve.SECONDS_OF_MINING = 4
-- Medianas del perfil medio con el código real (py tools/economia/partida.py --runs 6 --hours 8
-- --perfil medio, 19-12-2026). Si se reequilibra la economía, rehazlas con tools/economia/sim_pve.py.
Pve.MINING_COINS_PER_MIN = {
	[1] = 172, [2] = 473, [3] = 1305, [4] = 4879, [5] = 11603, [6] = 30692,
	[7] = 77780, [8] = 301205, [9] = 661748, [10] = 2782069, [11] = 5175192, [12] = 11032737,
}
-- Modo parcelas (Config/Parcelas.ON, 20-12-2026): las monedas por minuto del jugador medio en cada
-- parcela, medidas por el hilo de balance con el código real (BALANCE.md, tabla del punto 2). Con
-- ellas se calculan el pago de cada baja, el de los jefes, el techo y el precio de los Brainbots.
Pve.MINING_COINS_PER_MIN_PARCELAS = {
	[1] = 150, [2] = 1200, [3] = 3200, [4] = 9700, [5] = 28000, [6] = 78000,
	[7] = 205000, [8] = 565000, [9] = 1500000, [10] = 4100000, [11] = 11000000, [12] = 30000000,
}
if Parcelas.ON then
	Pve.MINING_COINS_PER_MIN = Pve.MINING_COINS_PER_MIN_PARCELAS
end
Pve.ELITE_COINS = 3

-- TECHO de monedas del PvE (20-12-2026, para no romper la economía de parcelas): en cada hora
-- (ventana fija que empieza con la primera moneda cazada) las bajas pagan como mucho lo que darían
-- CAP_MINUTES minutos de picar en tu parcela más alta. Al llegar al techo los bichos siguen dando
-- chatarra, núcleos y trofeos, pero no monedas, y se avisa UNA vez con los minutos que faltan.
-- Medido (tests/luau/qa_pve_balance.luau): cazando sin parar se llega al techo en unos 30 min; el
-- jugador medio (15 min de caza por hora) no lo toca, y los robots siguen entre el 12 y el 25 %.
Pve.CAP = {
	minutes = 12,    -- minutos de picar que vale el techo
	window = 3600,   -- s de cada ventana
}

-- RECOMPENSAS DE LOS JEFES (tabla para todos; cada jefe puede cambiar minutes/firstMinutes).
--   minutes       monedas = estos minutos de picar en tu parcela más alta, para CADA participante
--   firstMinutes  la PRIMERA vez que derrotas a ese jefe, en vez de minutes (una vez en la vida)
--   paidPerHour   jefes que pagan monedas por ventana; los siguientes dan solo chatarra y núcleo
-- Los jefes no cuentan para el techo de las bajas (van por su cuenta: como mucho paidPerHour).
-- Chatarra y núcleo: Pve.Loot.boss. Pintura de Brainbot: la primera vez (campo paint).
Pve.BOSS_REWARD = {
	minutes = 3,
	firstMinutes = 8,
	paidPerHour = 3,
}

-- Botín (tablas de datos, nada de azar escondido en el código). scrap = { min, max } de
-- chatarra salvaje. cores: chance por baja con seguro (pity = como mucho estas bajas sin núcleo).
-- Las probabilidades se enseñan con números en la tienda del taller (PveFormulas.odds).
Pve.Loot = {
	normal = { scrap = { 1, 3 } },
	elite  = { scrap = { 3, 6 }, cores = { chance = 0.04, pity = 40 } },
	boss   = { scrap = { 25, 40 }, cores = { always = 1 } },
}

-- Trofeos: la primera baja de cada especie la mete en el álbum (+Brainbots.TROPHY_BONUS de daño
-- contra ella). La variante brillante tiene su propio trofeo.

------------------------------------------------------------------ ESPECIES
-- archetype = tipo de IA de Config/Combat (Archetypes). cost = créditos del director.
-- reward = x monedas. size = x tamaño. decor = piezas propias en shared/EnemyModels (species).
-- Colores alegres; NADA de rojo de sangre: al caer se deshacen en cubos y tornillos.
Pve.Species = {
	Cangrejito = {
		name = "Cangrejito Tuerca", archetype = "Swarm", cost = 1, reward = 0.35, size = 0.9,
		body = Color3.fromRGB(255, 140, 90), accent = Color3.fromRGB(255, 220, 120), decor = "crab",
		tip = "Vienen en grupo: usa tu especial de área",
	},
	Jabali = {
		name = "Jabalí Tostador", archetype = "Charger", cost = 3, reward = 1.2, size = 1,
		body = Color3.fromRGB(150, 110, 80), accent = Color3.fromRGB(230, 230, 240), decor = "boar",
		tip = "Embiste en línea: apártate y castígalo",
	},
	Abejorro = {
		name = "Abejorro Remache", archetype = "Shooter", cost = 3, reward = 1.1, size = 0.9,
		body = Color3.fromRGB(255, 205, 60), accent = Color3.fromRGB(60, 55, 70), decor = "bee",
		tip = "Para su tornillo con la guardia y se lo devuelves",
	},
	Tortuga = {
		name = "Tortuga Yunque", archetype = "Shield", cost = 5, reward = 1.6, size = 1.1,
		body = Color3.fromRGB(110, 180, 110), accent = Color3.fromRGB(150, 155, 170), decor = "turtle",
		tip = "Su caparazón para los golpes de frente: rodéala",
	},
	Topo = {
		name = "Topo Chispas", archetype = "Burrower", cost = 3, reward = 1.3, size = 1,
		body = Color3.fromRGB(120, 95, 140), accent = Color3.fromRGB(255, 230, 90), decor = "mole",
		tip = "Sale bajo tus pies: esquiva el círculo",
	},
	Seta = {
		name = "Seta Petardo", archetype = "Exploder", cost = 2, reward = 0.6, size = 0.8,
		body = Color3.fromRGB(240, 225, 200), accent = Color3.fromRGB(255, 120, 40), decor = "mushroom",
		tip = "Corre y explota: sal del círculo naranja",
	},
	Gallina = {
		name = "Gallina Bobina", archetype = "Support", cost = 4, reward = 1.2, size = 0.95,
		body = Color3.fromRGB(250, 250, 245), accent = Color3.fromRGB(90, 210, 255), decor = "hen",
		tip = "Protege a los demás: derríbala primero",
	},
}

-- Jefes de campamento (usan el sistema de jefes de CombatService: 3 fases y refuerzos). Uno por
-- campamento. hits = vida en golpes normales de tu nivel (pensado para niños: cerca de un minuto a
-- solas con un Brainbot; el jefe genérico de zona pide 400). Llevan corona dorada (EnemyModels).
Pve.Bosses = {
	ReyPinzon = {
		name = "Rey Pinzón", reward = 40, size = 1, hits = 60,
		body = Color3.fromRGB(255, 120, 70), accent = Color3.fromRGB(255, 210, 60), decor = "crabKing",
		phases = { { "Slam", "Thrust" }, { "Slam", "Charge", "Volley", "Thrust" }, { "Nova", "Charge", "Volley", "Spin", "Thrust" } },
		adds = { { "Cangrejito", "Cangrejito", "Cangrejito" }, { "Cangrejito", "Cangrejito", "Tortuga" } },
		paint = "ReyPinzon", -- pintura de Brainbot que da la primera vez
	},
	JabaliMayor = {
		name = "Jabalí Tostadón", reward = 40, size = 1.1, hits = 70, minutes = 3,
		body = Color3.fromRGB(130, 90, 60), accent = Color3.fromRGB(255, 200, 80), decor = "boar",
		phases = { { "Charge", "Thrust" }, { "Charge", "Slam", "Thrust" }, { "Charge", "Nova", "Slam", "Thrust" } },
		adds = { { "Jabali", "Cangrejito" }, { "Topo", "Jabali", "Cangrejito" } },
		paint = "Tostadon",
	},
	ReinaAbejorra = {
		name = "Reina Remachina", reward = 40, size = 1, hits = 65, minutes = 3,
		body = Color3.fromRGB(255, 190, 40), accent = Color3.fromRGB(60, 55, 70), decor = "bee",
		phases = { { "Volley", "Thrust" }, { "Volley", "Spin", "Thrust" }, { "Volley", "Nova", "Spin", "Thrust" } },
		adds = { { "Abejorro", "Abejorro" }, { "Gallina", "Abejorro", "Seta" } },
		paint = "Remachina",
	},
	SetaGorda = {
		name = "Gran Seta Traca", reward = 40, size = 1.2, hits = 80, minutes = 3.5, firstMinutes = 10,
		body = Color3.fromRGB(245, 230, 205), accent = Color3.fromRGB(255, 110, 40), decor = "mushroom",
		phases = { { "Slam", "Thrust" }, { "Slam", "Nova", "Thrust" }, { "Nova", "Slam", "Spin", "Thrust" } },
		adds = { { "Seta", "Seta", "Gallina" }, { "Seta", "Seta", "Jabali" } },
		paint = "Traca",
	},
}

------------------------------------------------------------------ REGIONES Y CAMPAMENTOS
-- minZone = zona que hay que tener abierta para que los bichos te ataquen y salgan cacerías
-- (antes, los campamentos están tranquilos y puedes pasear). roster: el primero es el más
-- habitual (pesa 3), el resto pesa 1.
Pve.Regions = {
	bosque = { name = "Bosque", minZone = 2 },
	-- setas = { name = "Mundo de Setas", minZone = 4 },  -- siguiente región (hilo del mapa)
}
Pve.Camps = {
	charca     = { region = "bosque", name = "Charca de los Cangrejitos", roster = { "Cangrejito", "Tortuga", "Seta" }, boss = "ReyPinzon" },
	madriguera = { region = "bosque", name = "Madriguera de Jabalíes", roster = { "Jabali", "Topo", "Cangrejito" }, boss = "JabaliMayor" },
	colmena    = { region = "bosque", name = "Colmena de Abejorros", roster = { "Abejorro", "Gallina", "Seta" }, boss = "ReinaAbejorra" },
	claro      = { region = "bosque", name = "Claro de las Setas Petardo", roster = { "Seta", "Cangrejito", "Gallina", "Jabali" }, boss = "SetaGorda" },
}

------------------------------------------------------------------ AL CAER
-- Combate para niños (20-12-2026): los bichos NO matan (Combat.ENEMIES_KILL = false). Si te dejan
-- sin vida, Bujía te rescata: vuelves al campamento seguro con la vida llena, sin pantalla de
-- muerte y sin perder nada.
Pve.RESPAWN_NOTICE = "¡Uf! Bujía te ha rescatado. No pierdes nada: vuelves al campamento."

return Pve
