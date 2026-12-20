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

-- Modo parcelas (Config/Parcelas, josemi 19-12): Bujía enseña a picar y a vender, y que con lo que
-- ganas te mejoras y te haces un robot. Explica también cada mejora (mochila, botas, robot y
-- gachapón) para que nadie tenga que investigar. Mismas reglas: 2 a 6 palabras y un dibujo.
if require(script.Parent.Parcelas).ON then
	local G = Tutorial.GUIA
	G.hola = {
		{ "¡Hola! Soy {Bujía}.", "alegre", "talk" },
		{ "¡Mira tu pantalla!", "asombro", "tap" },
		-- Paseo por la pantalla (josemi, 20-12): cada frase enciende un círculo que parpadea sobre esa
		-- pieza del HUD. 4.º = clave de Spotlight; 5.º = rótulo junto al círculo.
		{ "Estas son tus {monedas}.", "alegre", "coins", "coins", "Tus monedas" },
		{ "Las piedras van a tu {mochila}.", "alegre", "bag", "bag", "Tu mochila" },
		{ "Este {rayo} es tu potencia.", "asombro", "power", "power", "Tu potencia" },
		{ "Con más potencia, ¡otra {parcela}!", "asombro", "zone", "power", "¡Abre parcelas!" },
		{ "Aquí compras {taladros}.", "alegre", "drill", "drills", "Taladros" },
		{ "Aquí {vendes} tus piedras.", "alegre", "sell", "viajeVender", "Vender" },
		{ "Aquí hay {robots} que pican.", "asombro", "robot", "shopRobots", "Robots" },
		{ "Aquí vas a tu {parcela}.", "alegre", "zone", "viajeMinas", "Parcelas" },
		{ "Aquí vuelves a la {plaza}.", "alegre", "home", "hub", "La plaza" },
		{ "¡Vamos a picar piedras!", "asombro", "drill" },
		{ "Sigue la {flecha} amarilla.", "alegre", "arrow" },
	}
	G.llegada = {
		{ "Esta es tu {parcela}.", "asombro", "zone" },
		{ "¡Pica las {rocas}! [[PICAR]].", "alegre", "drill" },
	}
	G.robot = { -- paso 2: ya no hay robot de regalo; toca vender
		{ "¡Qué bien picas!", "asombro", "star" },
		{ "Ahora, a vender. Toca {VENDER}.", "alegre", "sell" },
	}
	G.taladro = {
		{ "Con tus {monedas}...", "pensar", "coins" },
		{ "...¡compra un {taladro} mejor!", "alegre", "drill" },
		{ "Toca {TALADROS}.", "alegre", "drill" },
	}
	G.taladroHecho = { { "¡Ahora picas más fuerte!", "asombro", "up" } }
	G.botas = {
		{ "¡Mira! Hay {botas}.", "asombro", "speed" },
		{ "Con botas corres más rápido.", "alegre", "speed" },
		{ "Están en {TALADROS}, en Mejorar.", "alegre", "drill" },
	}
	G.robotCompra = {
		{ "¿Y un {robot} que pique por ti?", "pensar", "robot" },
		{ "Toca {ROBOTS} y compra uno.", "alegre", "robot" },
	}
	G.robotHecho = {
		{ "¡Tu {robot} ya pica solo!", "asombro", "robot" },
		{ "Lo que pica, lo vendes en {VENDER}.", "alegre", "sell" },
	}
	G.gachapon = {
		{ "Esto es el {gachapón}.", "asombro", "capsule" },
		{ "Con monedas te sale un {robot} sorpresa.", "alegre", "robot" },
	}
	G.parcelas = {
		{ "Hay más {parcelas}, con otras piedras.", "asombro", "zone" },
		{ "Se abren con un {taladro} mejor.", "alegre", "drill" },
	}
	G.fin = {
		{ "¡Ya sabes jugar!", "asombro", "star" },
		{ "Pica, vende y mejora.", "alegre", "up" },
		{ "¡Ahora te toca a ti!", "alegre", "talk" },
	}
	G.volver = { { "¡A tu {parcela}! Toca {PARCELAS}.", "alegre", "zone" } }
	G.viajar = { { "Sigue la {flecha} amarilla.", "alegre", "arrow" } }
	G.saltar = { { "¡Vale! Estoy en la plaza.", "alegre", "talk" } }
end

-- Rótulo del aro sobre cada botón (2 o 3 palabras).
Tutorial.GUIA_ROTULOS = {
	bag = "Tu mochila",
	viajeVender = "¡Toca aquí!",
	drills = "¡Toca aquí!",
	mochila = "¡Más sitio!",
	botas = "¡Corre más!",
	shopRobots = "¡Tu robot!",
	viajeMinas = "¡A picar!",
}

-- Segundos sin avanzar antes de que Bujía repita la orden (una vez por paso).
Tutorial.GUIA_RECORDAR = 18

return Tutorial
