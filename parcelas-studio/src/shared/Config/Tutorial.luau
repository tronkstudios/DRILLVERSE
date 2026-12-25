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
	KeyboardAndMouse = { PICAR = "Mantén el {clic} sobre una roca", EQUIPAR = "Pulsa la tecla {1}", USAR = "pulsa {E}", TOCA = "Pulsa", ELIGE = "Pulsa", PIEDRA = "Haz {clic} en la piedra", SUBIR = "Pulsa {H}" },
	Touch = { PICAR = "Mantén el {dedo} sobre una roca", EQUIPAR = "Toca el taladro de {abajo}", USAR = "toca el {botón} que sale", TOCA = "Toca", ELIGE = "Toca", PIEDRA = "Toca la {piedra}", SUBIR = "Toca {MI MECA}" },
	Gamepad = { PICAR = "Mantén {RT / R2} ante una roca", EQUIPAR = "Con {Select}, elige el taladro de abajo", USAR = "pulsa {X / cuadrado}", TOCA = "Cruceta abajo:", ELIGE = "Elige", PIEDRA = "Mantén {RT / R2} ante la piedra", SUBIR = "Pulsa {LS / L3}" },
}
-- [[TOCA]] VENDER = un botón de la pantalla de juego (con mando se llega con la cruceta: PanelNav);
-- [[ELIGE]] COMPRAR = un botón de una ventana ya abierta. Fuera de los diálogos, con Controles.texto(frase).
function Tutorial.para(text, device)
	local names = Tutorial.INPUT[device] or Tutorial.INPUT.KeyboardAndMouse
	text = string.gsub(text, "%[%[(%u+)%]%]", function(key)
		return names[key] or key
	end)
	return (string.gsub(text, "{(.-)}", "%1"))
end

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
	Meadow = Vector3.new(-160, 10, -180), -- centro de la Pradera Pedrusca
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
		{ "Aquí hay {rocas} con minerales.", "asombro", "gem" },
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
		{ "[[TOCA]] {VENDER}.", "alegre", "sell" },
	},
	robot = {
		{ "¡Un {robot} amigo! Pica contigo.", "asombro", "robot" },
		{ "Ahora, a vender. [[TOCA]] {VENDER}.", "alegre", "sell" },
	},
	vender = { { "[[TOCA]] {VENDER}.", "alegre", "sell" } },
	monedas = { { "¡{Monedas}! ¡Bien hecho!", "asombro", "coins" } },
	mochila = {
		{ "¿Una {mochila} más grande?", "pensar", "bag" },
		{ "[[TOCA]] {TALADROS}.", "alegre", "drill" },
	},
	mochilaTienda = { { "[[ELIGE]] la {mochila}.", "alegre", "bag" } },
	mochilaHecha = { { "¡Ahora caben más piedras!", "asombro", "bag" } },
	taladro = {
		{ "Junta {monedas}...", "pensar", "coins" },
		{ "...y compra un {taladro} nuevo.", "alegre", "drill" },
	},
	taladroHecho = { { "¡Ahora picas más fuerte!", "asombro", "up" } },
	volver = { { "Ahora, ¡a la {Pradera}!", "alegre", "arrow" } },
	mina = {
		{ "¿Ves las montañas? ¡Son {minas}!", "asombro", "mine" },
		{ "Dentro hay rocas y minerales.", "alegre", "gem" },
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
--   guía básica:  hola → llegada → primeraRoca → vende → taladro → taladroHecho → ayudanteAhorra →
--   robotCompra → ayudanteMira → ayudanteVende → fin (Bujía se queda hasta la primera venta del robot)
--   ayudas sueltas, una vez en la partida (GuiaService.VISTOS): mochila, robotCompra, robotPon,
--   geoda y combate. La Caja Fuerte la explica CajaFuerteService con su propia guía.
if require(script.Parent.Parcelas).ON then
	local G = Tutorial.GUIA
	G.hola = { { "¡Soy {Bujía}! [[PIEDRA]].", "alegre", "talk" } }
	G.llegada = { { "¡{Pica} aquí!", "asombro", "drill" } }
	G.primeraRoca = { { "¡A tu {mochila}!", "asombro", "bag" } }
	G.llena = { { "¡Mochila llena! [[TOCA]] {VENDER}.", "asombro", "sell" } }
	G.vende = { { "¡{Vende} tus piedras!", "alegre", "sell" } }
	G.taladro = { { "¡Mejora tu {taladro}!", "asombro", "up" } }
	G.taladroHecho = { { "¡{Prueba} tu taladro!", "asombro", "drill" } }
	-- El primer ayudante: ahorrar, comprarlo y verlo vender. Hasta ahí Bujía no se despide.
	G.ayudanteAhorra = {
		{ "¡Un {robot} te ayudará!", "asombro", "robot" },
		{ "{Pica} y vende para comprarlo.", "alegre", "coins" },
	}
	G.ayudanteMira = { { "¡Mira! Pica y {vende} solo.", "asombro", "robot" } }
	G.ayudanteVende = { { "¡Tu robot ha {vendido}!", "asombro", "coins" } }
	-- Si va de acompañante o tarda en cobrar: qué hacer, sin despedirse ni inventar una venta (Codex, 25-12).
	G.ayudanteContigo = { { "Va {contigo}. ¡Ponlo a picar!", "pensar", "robot" } }
	G.ayudanteTarda = { { "Tu robot {tarda} un poco. ¡Pica tú también!", "alegre", "drill" } }
	G.fin = {
		{ "¡Ya sabes jugar!", "asombro", "star" },
		{ "Ahorra para tu primer {meca}.", "alegre", "robot" },
		{ "¿Dudas? [[TOCA]] {AYUDA}.", "alegre", "info" },
	}
	-- Ayudas sueltas
	G.mochila = { { "¡Más {sitio}!", "alegre", "bag" } }
	G.robotCompra = { { "¡Ya te llega! [[TOCA]] {ROBOTS}.", "asombro", "robot" } }
	G.robotPon = { { "¡Ponlo a {picar}!", "alegre", "robot" } }
	G.geoda = { { "¡Taladra la {geoda}!", "asombro", "gem" } }
	G.combate = {
		{ "¿Quieres {luchar}?", "pensar", "sword" },
		{ "Con {PLAZA} sales.", "alegre", "home" },
	}
	-- Atascado: primero late el destino; si sigue igual, esta frase.
	G.viajar = { { "[[PIEDRA]].", "alegre", "drill" } }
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
	-- Capítulos (Config/GuiaCapitulos): una frase al empezar cada paso que lo pide y otra al acabar.
	G.cuevas = { { "¡Vacía la {capa} y baja!", "asombro", "mine" } }
	G.cuevasHondo = { { "¡Más {hondo}, más valor!", "asombro", "gem" } }
	G.viaje = { { "¡A la {parcela} nueva!", "asombro", "map" } }
	G.ayudantes = { { "¡Tus {ayudantes} trabajan!", "alegre", "robot" } }
	G.minas = { { "¡Una {mina} solo tuya!", "asombro", "mine" } }
	G.minasRecoge = { { "Vuelve luego a por el {botín}.", "alegre", "ore" } }
	G.mecas = { { "¡Mira qué {meca}!", "asombro", "robot" } }
	G.tuMeca = { { "¡Te llega para un {meca}!", "asombro", "coins" } }
	G.tuMecaSube = { { "¡{Súbete}!", "asombro", "robot" } }
	G.capPicar = { { "¡Así se {pica}!", "alegre", "drill" } }
	G.capVender = { { "¡Buena {venta}!", "alegre", "coins" } }
	G.capMejorar = { { "¡Taladro mejor, rocas antes!", "alegre", "up" } }
	G.capAyudantes = { { "¡Cuantos más, más {monedas}!", "alegre", "coins" } }
	G.capCuevas = { { "¡Seis {capas} por mina!", "asombro", "mine" } }
	G.capViaje = { { "¡{Rocas} nuevas!", "asombro", "gem" } }
	G.capMinas = { { "¡Tu {botín}!", "asombro", "coins" } }
	G.capMecas = { { "¡Pica y {ahorra}!", "alegre", "coins" } }
	G.capTuMeca = { { "¡Menudo {meca}!", "asombro", "star" } }
end

------------------------------------------------------------------ LA PARCELA SIGUIENTE
-- «la Playa de Coral», «el Bosque de Setas», «las Islas Flotantes».
local MASCULINO = { Bosque = true, ["Volcán"] = true, Desierto = true }
function Tutorial.conArticulo(name)
	local first = string.match(name, "^%S+") or ""
	return (if MASCULINO[first] then "el " elseif string.sub(first, -2) == "as" then "las " else "la ") .. name
end

-- Qué parcela toca abrir ahora y qué falta. «Abre la parcela 3» con la 2 cerrada no ayuda a nadie (josemi en
-- Play, 25-12): siempre la siguiente a la última abierta. fields = Config/Fields; drills = Config/Drills.
-- regiones = Config/Regiones, si está: también hacen falta capas superadas en la mina anterior, y la frase es suya; si
-- además falta el taladro, se dicen las dos cosas.
-- { zona, nombre, texto, corto, con }: `corto` = lo mismo en el ancho de un móvil; `con` = parte de las capas, o del precio
-- contando la mochila, que ya tiene. nil si no quedan.
function Tutorial.parcela(state, fields, drills, shiny, regiones)
	local zona = (state.zones or 1) + 1
	local field = fields[zona]
	if not field then
		return nil
	end
	local plan = { zona = zona, nombre = Tutorial.conArticulo(field.name), texto = "[[TOCA]] PARCELAS", con = nil }
	local taladro, sin = nil, nil -- el que pide la puerta, si aún no lo tiene; con artículo y sin él
	for id, drill in ipairs(drills) do
		if drill.power >= field.requiredPower then
			if id > (state.drill or 1) then
				sin = drill.name
				taladro = (if string.sub(string.match(sin, "^%S+") or "", -1) == "a" then "la " else "el ") .. sin
				plan.texto, plan.corto = "Con " .. taladro, sin
				if id == (state.drill or 1) + 1 and type(state.nextDrillPrice) == "number" then
					local ahorro = Tutorial.ahorro(state, state.nextDrillPrice, Tutorial.valorMochila(state, shiny or 1))
					plan.con = ahorro.con
					plan.texto ..= if ahorro.que == "comprar" then ". [[TOCA]] TALADROS" elseif ahorro.llega then ". ¡Vende y te llega!" else string.format(". Faltan %d monedas", ahorro.faltan)
				end
			end
			break
		end
	end
	if regiones and type(regiones.falta) == "function" and type(regiones.texto) == "function" then
		local ok, frase, corto, llevo = pcall(function()
			if regiones.falta(state, zona) ~= "capas" then
				return nil
			end
			local hechas = if type(regiones.capas) == "function" then regiones.capas(state, zona - 1) else nil
			if not hechas then
				return regiones.texto(state, zona)
			end
			local n = math.ceil(regiones.CAPAS - hechas)
			local capas, llevo = n .. (if n == 1 then " capa" else " capas"), hechas / regiones.CAPAS
			if taladro then -- en corto, como el cartel de la puerta (Regiones.cartel)
				return (if n == 1 then "Falta " else "Faltan ") .. capas .. " y " .. taladro, capas .. " y " .. sin, llevo
			end
			return regiones.texto(state, zona), "Pica " .. capas .. " más", llevo
		end)
		if ok and type(frase) == "string" and frase ~= "" then
			plan.texto, plan.corto, plan.con = frase, corto, llevo
		end
	end
	plan.corto = plan.corto or plan.texto
	return plan
end

-- El taladro que pide la puerta siguiente, para el taller (josemi, 25-12: «cuánto le falta para el siguiente taladro de la
-- puerta»). Cuenta solo las monedas en mano, como los botones de la tienda; potencia = Formulas.basePower(state), la que
-- mira la puerta. nil = ya no quedan puertas.
-- { zona, nombre, taladro, vale, antes, faltan, capas }: vale = el que lleva ya abre; antes = taladros que hay que comprar
-- antes que ese; faltan = monedas hasta tenerlo, contando los de antes; capas = las que le quedan por picar.
function Tutorial.puerta(state, fields, drills, regiones, potencia: number)
	local zona = (tonumber(state.zones) or 1) + 1
	local field = fields[zona]
	if not field then
		return nil
	end
	local lleva = tonumber(state.drill) or 1
	local plan = {
		zona = zona, nombre = field.name, taladro = lleva, vale = potencia >= field.requiredPower, antes = 0, faltan = 0,
		capas = math.max(math.ceil(regiones.CAPAS - regiones.capas(state, zona - 1)), 0),
	}
	if plan.vale then
		return plan
	end
	local cuesta = 0
	for id = lleva + 1, #drills do
		cuesta += drills[id].price
		plan.taladro = id
		if drills[id].power >= field.requiredPower then
			break
		end
	end
	plan.antes = math.max(plan.taladro - lleva - 1, 0)
	plan.faltan = math.max(cuesta - (tonumber(state.coins) or 0), 0)
	return plan
end

-- Parcela que se abre con ese taladro (el primero que llega a su potencia), o nil: el de mano no abre ninguna.
function Tutorial.destino(id: number, fields, drills): number?
	local antes = drills[id - 1]
	for zona, field in ipairs(fields) do
		if drills[id].power >= field.requiredPower and antes and antes.power < field.requiredPower then
			return zona
		end
	end
	return nil
end

------------------------------------------------------------------ EL PRIMER AYUDANTE
-- Cuentas puras del paso «hazte un robot» (josemi en Play, 25-12: con 19 monedas la guía mandaba a la tienda
-- por un robot de 44). Las usan GuideController y BujiaGuia, para que la tarjeta y Bujía digan lo mismo.

-- Precio del robot más barato que ya se puede comprar. El servidor lo manda siempre en robotPrice, con lo que
-- cobra la tienda (GameService.snapshot; false = ninguno). `miners` solo llega cuando cambia: vale para un
-- servidor anterior. Sin ninguno de los dos, el último que se vio. nil = no se sabe.
function Tutorial.robotPrecio(state, ultimo)
	if type(state.robotPrice) == "number" then
		return state.robotPrice
	elseif state.robotPrice == false then
		return nil
	end
	local best = nil
	for _, miner in if type(state.miners) == "table" then state.miners else {} do
		if miner.forSale and type(miner.price) == "number" and (not best or miner.price < best) then
			best = miner.price
		end
	end
	return best or ultimo
end

-- Qué toca para tener el primer ayudante y verlo ganar. Nunca manda a comprar sin dinero.
--   que = "picar", "vender" o "comprar": como Tutorial.ahorro, con `precio` (nil si no se sabe)
--         "pon"      tiene uno guardado: ponerlo a trabajar      (guardados = robots en el almacén)
--         "mira"     ya trabaja: verlo picar, cargar y vender
--         "vendido"  ya ha cobrado una venta (`ganado` monedas): la guía ha cumplido
-- vendidoAntes = lo que ya habían vendido sus robots en otras partidas (atributo RobotVendido), si se sabe.
function Tutorial.ayudante(state, shiny, guardados, ultimo, vendidoAntes)
	local carga = if type(state.cargaRobots) == "table" then state.cargaRobots else {}
	if (tonumber(state.minerCount) or 0) > 0 then
		local ganado = math.max(tonumber(carga.sold) or 0, tonumber(vendidoAntes) or 0)
		return { que = if ganado >= 1 then "vendido" else "mira", ganado = ganado } -- el primer viaje puede valer 0,8: aún no es un cobro
	elseif (guardados or 0) > 0 then
		return { que = "pon" }
	end
	local price = Tutorial.robotPrecio(state, ultimo)
	local plan = Tutorial.ahorro(state, price or math.huge, Tutorial.valorMochila(state, shiny))
	plan.precio = price
	if not price then
		plan.faltan = nil
	end
	return plan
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
	viajeVender = "¡Aquí!",
	drills = "¡Aquí!",
	menu = "¡Aquí!", -- en pantallas bajas los botones están dentro de «Menú»
	buy = "¡Compra!",
	mochila = "¡Más sitio!",
	botas = "¡Corre más!",
	shopRobots = "¡Tu robot!",
	robotComprar = "¡Compra!",
	robotTrabajar = "¡A picar!",
	robotCerrar = "¡Míralo!",
	viajeMinas = "¡A picar!",
	-- Capítulos
	mina = "¡Aquí!", -- la fila de una parcela en la ventana PARCELAS (mina1, mina2…)
	mecas = "¡Mecas!",
	mecaPrecio = "¡Ahorra!",
	mecaComprar = "¡Compra!",
	mecaEquipar = "¡Equípalo!",
	miMeca = "¡Súbete!",
	minaPestana = "¡Tu mina!",
	minaEnviar = "¡Envíalo!",
	minaRecoger = "¡Recoge!",
}

-- Segundos sin avanzar antes de ayudar: la primera vez late el destino; la segunda, Bujía lo repite.
Tutorial.GUIA_RECORDAR = 18

return Tutorial
