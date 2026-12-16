-- Eventos de servidor y jefes de evento.
--
-- APAGADOS PARA EL LANZAMIENTO: con ENABLED = false no sale ninguno.
-- Para probarlos en Studio sin encenderlos para todos, pon TEST_IN_STUDIO = true:
-- salen solo en Studio y cada TEST_INTERVAL segundos.
local Events = {}

Events.ENABLED = false
Events.TEST_IN_STUDIO = false
Events.TEST_INTERVAL = 45

Events.INTERVAL = 20 * 60   -- cada cuánto sale algo (segundos)
Events.MIN_PLAYERS = 2      -- con menos jugadores no sale nada
Events.BOSS_EVERY = 3       -- uno de cada 3 es un jefe; los demás, eventos
Events.WARNING = 30         -- aviso antes de empezar (segundos)

------------------------------------------------------------------ EVENTOS
-- kind:
--   meteors  caen rocas de mineral raro en cada zona (valor x valueMult, temporales)
--   coins    todas las monedas x mult mientras dura
--   shiny    probabilidad de brillo x mult mientras dura
--   tuercas  cada roca rota tiene chance de dar tuercas
Events.LIST = {
	{ id = "Meteoritos", name = "Lluvia de meteoritos", kind = "meteors", duration = 150, perZone = 3, valueMult = 8,
		text = "¡Caen meteoritos con minerales raros en todas las zonas!", color = Color3.fromRGB(255, 120, 50) },
	{ id = "FiebreOro", name = "Fiebre del oro", kind = "coins", duration = 300, mult = 2,
		text = "¡Todas las monedas valen el doble!", color = Color3.fromRGB(255, 205, 40) },
	{ id = "HoraBrillante", name = "Hora brillante", kind = "shiny", duration = 300, mult = 3,
		text = "¡El triple de minerales brillantes!", color = Color3.fromRGB(130, 220, 255) },
	{ id = "Tuercas", name = "Chaparrón de tuercas", kind = "tuercas", duration = 240, chance = 0.35, amount = 2,
		text = "¡Las rocas sueltan tuercas!", color = Color3.fromRGB(170, 175, 190) },
}

------------------------------------------------------------------ JEFES
-- Salen en la plaza y se taladran entre todos. Vida = suma de (potencia x golpes por
-- segundo) de los jugadores del servidor x hpSeconds: con todos picando caen en
-- unos hpSeconds segundos. Si no cae en timeLimit, se escapa.
-- Premio: reward x potencia de tu zona más alta, repartido según el daño que hiciste
-- (mínimo minShare del premio a cualquiera que haya dado minHits golpes). El que más
-- daño hizo se lleva además una caja.
Events.BOSSES = {
	{ id = "Gusano", name = "Gusano Gigante", hpSeconds = 75, timeLimit = 240, reward = 3000, tuercas = 60,
		body = Color3.fromRGB(196, 120, 150), belly = Color3.fromRGB(240, 190, 170), segments = 9, size = 9 },
	{ id = "Golem", name = "Gólem de Magma", hpSeconds = 90, timeLimit = 240, reward = 3600, tuercas = 70,
		body = Color3.fromRGB(70, 54, 50), belly = Color3.fromRGB(255, 110, 30), segments = 5, size = 12 },
	{ id = "Coloso", name = "Coloso de Cristal", hpSeconds = 100, timeLimit = 270, reward = 4200, tuercas = 80,
		body = Color3.fromRGB(120, 200, 255), belly = Color3.fromRGB(230, 250, 255), segments = 6, size = 11 },
	{ id = "Devorador", name = "Devorador Estelar", hpSeconds = 120, timeLimit = 300, reward = 5000, tuercas = 100,
		body = Color3.fromRGB(70, 40, 140), belly = Color3.fromRGB(255, 120, 240), segments = 11, size = 10 },
}
Events.BOSS_MIN_SHARE = 0.15
Events.BOSS_MIN_HITS = 5
Events.BOSS_POSITION = Vector3.new(0, 6, -10) -- en la plaza, delante del punto de salida

return Events
