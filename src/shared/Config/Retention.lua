-- Funciones para que la gente vuelva: premio diario con racha, misiones del día,
-- clasificación, comercio, códigos y premio por unirse al grupo.
--
-- Las monedas de los premios van en "veces la potencia de tu zona más alta"
-- (igual que en las misiones): coins = 200 en la Pradera son 200 monedas y en la
-- Cumbre de la Tormenta, 200 x 37000.
-- Premios (reward): coins, tuercas, crate = id de caja o "region" (la de tu zona más alta).
local Retention = {}

------------------------------------------------------------------ PREMIO DIARIO
-- Se cobra una vez por día (día de calendario en hora UTC). Si dejas pasar un día
-- entero sin cobrar, la racha vuelve a 1. La semana se repite a partir del día 8.
Retention.DAILY = {
	{ coins = 150, tuercas = 5 },
	{ coins = 250, tuercas = 8 },
	{ coins = 400, tuercas = 12 },
	{ coins = 600, tuercas = 16 },
	{ coins = 850, tuercas = 22 },
	{ coins = 1200, tuercas = 30 },
	{ coins = 2000, tuercas = 45, crate = "region" }, -- día 7: caja de robot
}
-- Cada semana completa de racha suma este extra a las monedas (máximo STREAK_BONUS_MAX).
Retention.STREAK_BONUS = 0.25
Retention.STREAK_BONUS_MAX = 1.0

------------------------------------------------------------------ MISIONES DEL DÍA
-- Cada día salen 3 de esta lista (las mismas todo el día para cada jugador).
-- zone = "top" usa tu zona más alta. minZone = solo si has abierto esa zona.
-- goal se multiplica por GOAL_SCALE según la región de tu zona más alta.
-- Para "sell", goal va en veces la potencia de tu zona. En text: {n} meta, {zone} zona, {ore} mineral.
Retention.QUESTS_PER_DAY = 3
Retention.QUEST_POOL = {
	{ id = "rocas",     kind = "break",    goal = 60,  text = "Rompe {n} rocas" },
	{ id = "rocasZona", kind = "break",    goal = 40,  zone = "top", text = "Rompe {n} rocas en {zone}" },
	{ id = "raro",      kind = "ore",      goal = 3,   zone = "top", rare = true, text = "Consigue {n} de {ore}" },
	{ id = "brillo",    kind = "shiny",    goal = 6,   text = "Consigue {n} minerales brillantes" },
	{ id = "vender",    kind = "sell",     goal = 600, text = "Gana {n} monedas vendiendo" },
	{ id = "mecanica",  kind = "mechanic", goal = 8,   zone = "top", text = "Mecánica de {zone}: {n} veces" },
	{ id = "mina",      kind = "mine",     goal = 80,  text = "Tus robots rompen {n} rocas en tu mina" },
	{ id = "enemigos",  kind = "enemies",  goal = 12,  minZone = 2, text = "Derrota {n} enemigos" },
}
Retention.GOAL_SCALE = { 1, 1.4, 1.8 } -- región 1, 2, 3
Retention.QUEST_REWARD = { coins = 250, tuercas = 8 }
Retention.ALL_QUESTS_REWARD = { coins = 500, tuercas = 20, crate = "region" } -- por hacer las tres

------------------------------------------------------------------ CLASIFICACIÓN
-- Panel "Top": los del servidor ahora mismo, los mejores de la semana (todos los
-- servidores, la semana empieza el lunes a las 00:00 UTC) y los de siempre.
Retention.BOARD_REFRESH = 60 -- segundos
Retention.BOARD_ROWS = 10
Retention.WEEKLY_STORE = "TopSemanaMonedas_" -- + número de semana

------------------------------------------------------------------ COMERCIO
Retention.TRADE = {
	MIN_ZONE = 2,          -- hay que haber abierto la segunda zona para comerciar
	MAX_ROBOT_TYPES = 6,   -- tipos de robot distintos por oferta
	UNTRADABLE = { M = true }, -- rarezas que no se pueden dar (los míticos se ganan)
	CONFIRM_SECONDS = 3,   -- cuenta atrás tras aceptar los dos
	INVITE_SECONDS = 30,   -- lo que dura una invitación sin responder
	MAX_DISTANCE = nil,    -- nil = desde cualquier sitio del servidor
}

------------------------------------------------------------------ GRUPO
-- Pon el ID del grupo de TronkStudios (el número de su enlace en roblox.com/communities/).
-- Mientras valga 0, el botón avisa de que falta configurarlo.
Retention.GROUP_ID = 0
Retention.GROUP_NAME = "TronkStudios"
Retention.GROUP_REWARD = { coins = 1000, tuercas = 50, crate = "region" }
-- Además, los del grupo ganan un poco más de monedas mientras sigan dentro.
Retention.GROUP_COIN_BONUS = 0.1

return Retention
