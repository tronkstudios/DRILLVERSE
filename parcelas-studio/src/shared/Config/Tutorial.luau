-- Tutorial de Bujía: pasos, frases y ajustes. Lo usan el servidor (TutorialService) y el
-- cliente (TutorialController). Para cambiar lo que dice Bujía, basta con tocar LINES.
--   {palabra}  se pinta en dorado.   [[ACCION]]  se cambia según el mando, el teclado o el dedo.
local Tutorial = {}

Tutorial.VERSION = 1 -- súbelo si cambian los pasos: quien esté a medias se recoloca solo
Tutorial.ENABLED = true

-- Orden de los pasos. El paso actual se deduce de la partida (Tutorial.stepOf), no de un
-- contador: por eso se reconoce lo ya hecho y al volver a entrar se sigue donde tocaba.
Tutorial.STEPS = { "rock", "bag", "sell", "drill", "power" }

-- Ajustes del diálogo
Tutorial.CHARS_PER_SECOND = 45 -- velocidad del texto letra a letra (0 = sale entero)
Tutorial.READ_BASE, Tutorial.READ_PER_CHAR = 1.6, 0.055 -- s que se queda cada frase ya escrita
-- Ayuda si el jugador se atasca (segundos sin avanzar en el mismo paso)
Tutorial.HINT_AFTER = { 12, 35 }

-- Pasos del embudo de Roblox (LogOnboardingFunnelStepEvent): no cambiar el orden sin subir VERSION.
Tutorial.FUNNEL = {
	tutorial_started = 1, first_rock_mined = 2, first_robot_unlocked = 3,
	first_sale = 4, first_drill_purchased = 5, tutorial_completed = 6,
}

-- En qué paso está una partida. Función pura: se prueba sin arrancar el juego.
--   facts = { rocks, quest = paso de la cadena de Bujía, drill }
--   t     = data.tutorial (power = ya ha roto una roca con el taladro nuevo)
function Tutorial.stepOf(facts, t)
	local r = t.replay
	if type(r) == "table" then -- repetición desde ajustes: sin premios y sin mirar la partida
		if r.rocks < 1 then
			return "rock"
		elseif r.rocks < 3 then
			return "bag"
		elseif r.sales < 1 then
			return "sell"
		elseif not r.shop then
			return "shop"
		end
		return "done"
	end
	if facts.drill < 2 or facts.quest <= 2 then
		if facts.rocks == 0 then
			return "rock"
		elseif facts.quest <= 1 then
			return "bag"
		elseif facts.quest == 2 then
			return "sell"
		end
		return "drill"
	end
	return if t.power then "done" else "power"
end

-- ¿A qué partidas sin tutorial apuntado se les enseña? Solo a quien aún está en el primer bucle.
function Tutorial.eligible(facts)
	return facts.drill < 2 and facts.quest <= 3 and facts.era == 0 and facts.zones <= 1
end

Tutorial.LINES = {
	welcome = {
		{ "¡Por fin, alguien con brazos! Soy {Bujía}, la jefa de esto.", "alegre" },
		{ "¿Ves esas {rocas}? Llevan toda la mañana mirándome mal. [[PICAR]].", "enfado" },
	},
	resume = { { "¡Has vuelto! Te he guardado el sitio. Seguimos donde lo dejaste.", "alegre" } },
	replay = { { "¿Otra vuelta? Me halagas. Rompe una {roca}, como el primer día.", "alegre" } },
	firstRock = { { "¡CRAC! Qué gusto. Los trocitos van a tu {mochila}.", "asombro" } },
	almost = { { "Dos rocas más y te presento a alguien.", "pensar" } },
	robot = {
		{ "Te presento a {Minibot}. Pica él solo en tu mina y no pide café.", "alegre" },
	},
	sell = { { "En {VENDER} pagan por tus piedras. Sí, en serio. Toca el botón {VENDER} y te llevo.", "pensar" } },
	sold = { { "¡{Monedas}! Huelen a taladro nuevo.", "asombro" } },
	drill = { { "Con ese Taladrito aprendí yo a los seis años. Ve a por el {Taladro de mano}.", "pensar" } },
	saving = { { "Aún no te llega. Rompe, vende y vuelve: el taladro no se mueve.", "pensar" } },
	power = { { "¡Eso ya es otra cosa! Estrénalo con una {roca}, corre.", "asombro" } },
	compare = { { "¿Lo notas? Muchos menos golpes. Yo también lloré la primera vez.", "alegre" } },
	finish = {
		{ "Pica, vende, mejora. Te has ganado el casco.", "alegre" },
		{ "Cumple los encargos de la Pradera y se abre el {Bosque de Setas}. ¡Es todo tuyo!", "alegre" },
	},
	finishReplay = { { "Igual que la primera vez, pero con más estilo. ¡A picar!", "alegre" } },
	skip = { { "Vale, vale, que ya sabes. Si me necesitas, estoy en la plaza.", "pensar" } },
	bagFull = { { "Ahí ya no cabe ni un suspiro. Toca {vender}.", "asombro" } },
	noDrill = { { "¿Y el taladro? Con los dedos no, que luego lloras. [[EQUIPAR]].", "enfado" } },
	shop = { { "La {tienda} está en la plaza. Entra a mirar, que mirar es gratis.", "alegre" } },
	tipUpgrade = { { "Te llega para una {mejora}. Yo empezaría por Potencia.", "pensar" } },
	tipZone2 = { { "¡{Bosque de Setas} abierto! Si una roca estornuda, es normal.", "asombro" } },
}

-- Pistas si el jugador se atasca: la primera y, si sigue igual, la segunda.
Tutorial.HINTS = {
	rock = { "Las flechas del suelo llevan a las {rocas}. Ponte al lado.", "[[PICAR]] y no sueltes hasta que reviente." },
	bag = { "Sigue picando: con {5 rocas} llega la sorpresa.", "[[PICAR]]. La de la flecha es buena." },
	fill = { "La mochila está vacía. Las flechas llevan a una {roca}.", "[[PICAR]] y no sueltes hasta que reviente." },
	saving = { "Faltan unas monedas: {rompe rocas} y véndelas.", "Con la mochila llena, toca {VENDER}. Cada viaje te acerca al taladro." },
	sell = { "Toca el botón {VENDER}: te lleva al puesto.", "Ponte junto al mostrador y [[USAR]]." },
	drill = { "La tienda de {Taladros} está en la plaza. Sigue las flechas.", "Dentro, abre la pestaña {Comprar taladros}." },
	power = { "Busca una {roca} y prueba el taladro nuevo.", "[[PICAR]]. Verás qué diferencia." },
	shop = { "Sigue las flechas hasta la tienda de {Taladros}.", "Ponte junto al mostrador y [[USAR]]." },
}

-- Qué se dice en cada dispositivo. Solo frases que sirvan al principio o en medio.
Tutorial.INPUT = {
	KeyboardAndMouse = { PICAR = "Mantén el {clic} sobre una roca", EQUIPAR = "Pulsa la tecla {1}", USAR = "pulsa {E}" },
	Touch = { PICAR = "Mantén el {dedo} sobre una roca", EQUIPAR = "Toca el taladro de {abajo}", USAR = "toca el {botón} que sale" },
	Gamepad = { PICAR = "Mantén {RT / R2} ante una roca", EQUIPAR = "Con {Select}, elige el taladro de abajo", USAR = "pulsa {X / cuadrado}" },
}

-- Rótulos cortos de los focos sobre la pantalla (8 palabras como mucho).
Tutorial.CALLOUTS = {
	bag = "Tu mochila: aquí va lo que picas",
	robots = "Aquí viven tus robots",
	coins = "Tus monedas",
	drills = "Mejora tu taladro aquí",
	tabBuy = "Mira los taladros en venta",
	buy = "¡Este es el tuyo!",
	close = "Sal a probarlo",
}

-- Sitios fijos para la flecha cuando el destino está lejos y aún no se ha cargado (streaming).
-- Si se mueve una tienda de la plaza, cambiar aquí su posición.
Tutorial.PLACES = {
	Sell = Vector3.new(78.6, 4.8, 8), -- VENDER de la plaza
	Drills = Vector3.new(-54, 4.8, -61),
	Miners = Vector3.new(54, 4.8, -61),
	Bujia = Vector3.new(-13, 5.8, 46),
	Rocks = Vector3.new(-38, 4, 31), -- cantera de bienvenida
	Meadow = Vector3.new(-160, 10, -350), -- centro de la Pradera Pedrusca
}

-- Avisos sueltos después del tutorial: salen una vez y solo cuando importan.
Tutorial.TIPS = { upgrade = true, zone2 = true }

------------------------------------------------------------------ GUÍA PARA PEQUES (BujiaGuia)
-- Lo que usa el juego hoy (19-12-2026): BujiaGuia comenta la cadena de misiones de Bujía con
-- frases de 2 a 6 palabras y un dibujo grande al lado. Pensado para niños de 5 años que aún no
-- leen: el dibujo, el gesto de Bujía y el aro sobre el botón dicen lo mismo que el texto.
--   { texto, gesto, dibujo }   gesto: alegre, asombro, pensar, enfado   dibujo: nombre de Shared.Icons
-- Las frases de arriba (LINES, HINTS) son del tutorial antiguo (TutorialController), que sigue
-- fuera del place.
Tutorial.GUIA = {
	hola = {
		{ "¡Hola! Soy {Bujía}.", "alegre", "talk" },
		{ "¡Vamos a la {Pradera}!", "asombro", "mine" },
		{ "Sigue la {flecha} y [[USAR]].", "alegre", "arrow" },
	},
	-- Al llegar a la Pradera por primera vez.
	llegada = {
		{ "Aquí hay {rocas} con tesoros.", "asombro", "gem" },
		{ "¡Vamos a picar! [[PICAR]].", "alegre", "drill" },
	},
	viajar = { { "Sigue la {flecha} y [[USAR]].", "alegre", "arrow" } },
	otraVez = { { "¡Hola otra vez!", "alegre", "talk" } },
	picar = { { "[[PICAR]].", "alegre", "drill" } },
	primeraRoca = {
		{ "¡Muy bien!", "asombro", "star" },
		{ "Lo que picas va a tu {mochila}.", "alegre", "bag" },
	},
	llena = {
		{ "¡Mochila llena!", "asombro", "bag" },
		{ "Toca {VENDER}.", "alegre", "sell" },
	},
	robot = {
		{ "¡Un {robot} amigo! Pica contigo.", "asombro", "robot" },
		{ "Ahora, a vender. Toca {VENDER}.", "alegre", "sell" },
	},
	vender = { { "Toca {VENDER}.", "alegre", "sell" } },
	monedas = { { "¡{Monedas}! ¡Bien hecho!", "asombro", "coins" } },
	mochila = {
		{ "¿Una {mochila} más grande?", "pensar", "bag" },
		{ "Toca {TALADROS}.", "alegre", "drill" },
	},
	mochilaTienda = { { "Toca el botón de la {mochila}.", "alegre", "bag" } },
	mochilaHecha = { { "¡Ahora caben más piedras!", "asombro", "bag" } },
	taladro = {
		{ "Junta {monedas}...", "pensar", "coins" },
		{ "...y compra un {taladro} nuevo.", "alegre", "drill" },
	},
	taladroHecho = { { "¡Ahora picas más fuerte!", "asombro", "up" } },
	volver = { { "Ahora, ¡a la {Pradera}!", "alegre", "arrow" } },
	mina = {
		{ "¿Ves las montañas? ¡Son {minas}!", "asombro", "mine" },
		{ "Dentro hay rocas y tesoros.", "alegre", "gem" },
		{ "Sigue la {flecha}.", "alegre", "arrow" },
	},
	dentro = { { "¡Estás en la mina! ¡A picar!", "alegre", "drill" } },
	fin = {
		{ "¡Ya sabes jugar!", "asombro", "star" },
		{ "Pica, vende y mejora.", "alegre", "up" },
		{ "¡Ahora te toca a ti!", "alegre", "talk" },
	},
	saltar = { { "¡Vale! Estoy en el campamento.", "alegre", "talk" } },
}

-- Modo parcelas (Config/Parcelas): una acción, un destino y una frase de 2 a 5 palabras por momento
-- (encargo de josemi, 24-12). Antes Bujía daba 11 frases y 9 focos seguidos nada más entrar.
--   guía básica:  hola → llegada → primeraRoca → vende → taladro → taladroHecho → fin
--   ayudas sueltas, una vez en la partida (GuiaService.VISTOS): mochila, robotCompra, robotPon,
--   geoda y combate. La Caja Fuerte la explica CajaFuerteService con su propia guía.
if require(script.Parent.Parcelas).ON then
	local G = Tutorial.GUIA
	G.hola = { { "¡Soy {Bujía}! Pulsa {Picar} en la piedra.", "alegre", "talk" } }
	G.llegada = { { "¡{Pica} aquí!", "asombro", "drill" } }
	G.primeraRoca = { { "¡A tu {mochila}!", "asombro", "bag" } }
	G.llena = { { "¡Mochila llena! Toca {VENDER}.", "asombro", "sell" } }
	G.vende = { { "¡{Vende} tus piedras!", "alegre", "sell" } }
	G.taladro = { { "¡Mejora tu {taladro}!", "asombro", "up" } }
	G.taladroHecho = { { "¡{Prueba} tu taladro!", "asombro", "drill" } }
	G.fin = { { "¡Ya sabes jugar!", "asombro", "star" } }
	-- Ayudas sueltas
	G.mochila = { { "¡Más {sitio}!", "alegre", "bag" } }
	G.robotCompra = { { "Elige tu {robot}.", "alegre", "robot" } }
	G.robotPon = { { "¡Ponlo a {picar}!", "alegre", "robot" } }
	G.geoda = { { "¡Taladra la {geoda}!", "asombro", "gem" } }
	G.combate = {
		{ "¿Quieres {luchar}?", "pensar", "sword" },
		{ "Con {PLAZA} sales.", "alegre", "home" },
	}
	-- Atascado: primero late el destino; si sigue igual, esta frase.
	G.viajar = { { "Pulsa {Picar} en la roca marcada.", "alegre", "drill" } }
	G.picar = { { "[[PICAR]].", "alegre", "drill" } }
	-- «Ver la guía» desde los ajustes con la partida avanzada: repaso corto con círculos, sin premios.
	G.repaso = {
		{ "[[PICAR]].", "alegre", "drill" },
		{ "Todo va a tu {mochila}.", "alegre", "bag", "bag", "Tu mochila" },
		{ "Aquí {vendes}.", "alegre", "sell", "viajeVender", "Vender" },
		{ "Aquí {mejoras}.", "alegre", "up", "drills", "Taladros" },
		{ "Aquí hay {robots}.", "alegre", "robot", "shopRobots", "Robots" },
	}
	G.saltar = { { "¡Vale! Estoy en la plaza.", "alegre", "talk" } }
end

------------------------------------------------------------------ UNA SOLA META (HUD)
-- Cuentas puras que comparten HudController y GuideController, para que las dos digan lo mismo.

-- Lo que pagaría el puesto ahora por la mochila: igual que GameService.trySell (valor x brillantes,
-- por la mejora de venta y por el multiplicador de monedas). shiny = Formulas.SHINY_MULTIPLIER.
function Tutorial.valorMochila(state, shiny)
	local total = 0
	for _, entry in if type(state.backpack) == "table" then state.backpack else {} do
		local value, normal, bright = tonumber(entry.value) or 0, tonumber(entry.normal) or 0, tonumber(entry.shiny) or 0
		total += value * (normal + bright * shiny)
	end
	if total <= 0 or total ~= total or total == math.huge then
		return 0
	end
	return math.max(math.floor(total * (tonumber(state.sellBonus) or 1) * (tonumber(state.multiplier) or 1)), 1)
end

-- Cómo va un ahorro. que = "comprar" (ya llega), "vender" (llega si vendes, o la mochila está
-- llena) o "picar". tengo = parte ya en monedas (0-1); con = contando también la mochila;
-- faltan = monedas que quedan por picar.
function Tutorial.ahorro(state, price, bag)
	local coins = state.coins or 0
	local full = (state.backpackCount or 0) >= (state.backpackCapacity or math.huge)
	local que = if coins >= price then "comprar" elseif (bag > 0 and coins + bag >= price) or full then "vender" else "picar"
	local top = math.max(price, 1)
	return {
		que = que, llega = coins + bag >= price, llena = full,
		tengo = math.clamp(coins / top, 0, 1), con = math.clamp((coins + bag) / top, 0, 1),
		faltan = math.max(price - coins - bag, 0),
	}
end

-- La meta del HUD: el taladro siguiente. nil si ya no queda ninguno.
function Tutorial.meta(state, shiny)
	local price = state and state.nextDrillPrice
	if type(price) ~= "number" then
		return nil
	end
	return Tutorial.ahorro(state, price, Tutorial.valorMochila(state, shiny))
end

-- Rótulo del aro sobre cada botón (2 o 3 palabras).
Tutorial.GUIA_ROTULOS = {
	bag = "Tu mochila",
	viajeVender = "¡Toca aquí!",
	drills = "¡Toca aquí!",
	menu = "¡Toca aquí!", -- en pantallas bajas los botones están dentro de «Menú»
	buy = "¡Compra!",
	mochila = "¡Más sitio!",
	botas = "¡Corre más!",
	shopRobots = "¡Tu robot!",
	viajeMinas = "¡A picar!",
}

-- Segundos sin avanzar antes de ayudar: la primera vez late el destino; la segunda, Bujía lo repite.
Tutorial.GUIA_RECORDAR = 18

return Tutorial
