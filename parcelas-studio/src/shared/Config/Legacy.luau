-- La Estirpe: el relevo del taladro (el "renacer" de Drillverse).
-- Cuando tienes el último taladro puedes pasárselo a tu heredero. No es "reinicia y +10 %":
--   * Tu héroe se queda en el mundo como mentor (estatua en la plaza con su nombre).
--   * Eliges heredero entre 3: cada uno tiene un RASGO que cambia cómo juegas.
--   * El taladro es una reliquia: en cada relevo eliges una PIEZA nueva entre 3. Cada
--     pieza es una habilidad, no un número suelto. Repetir pieza la sube de nivel.
--   * Te llevas UN robot como reliquia (con su nivel). Los robots de Robux nunca se pierden.
--   * El mundo pasa de ERA: las rocas aguantan más, las menas valen más y hay 2
--     MUTADORES que cambian las reglas de esa Era.
--   * La SOMBRA DEL MENTOR: el juego recuerda en qué minuto abrió cada zona tu antepasado.
--     Cada zona que abres antes que él da premio. Corres contra tu propia partida anterior.
--   * LECCIONES DEL MENTOR: tu antepasado te da 7 encargos por generación, con sus frases.
--   * ECOS DE LA ERA: menas que solo salen desde la Era 1; suben de nivel tus piezas.
--   * Los demás jugadores ven tu linaje en un rótulo sobre tu cabeza.
--   * No se pierden: nivel de jugador, Robodéx, vales, tuercas, pases y huecos comprados.
--   * Se reinician: monedas, taladro, mejoras, zonas, encargos, misiones, mina y robots.
-- Las Eras no se acaban.
local Legacy = {}

Legacy.REQUIRED_DRILL = 14 -- taladro que hay que tener para dar el relevo
Legacy.ERA_HARDNESS = 0.2  -- cada Era tus golpes rinden 1 / (1 + 0,2 x Era)
Legacy.ERA_VALUE = 0.15    -- y las menas valen +15 % por Era

-- Ecos de la Era: a partir de la Era 1, 1 de cada 120 rocas suelta un eco. Con ecos se
-- sube de nivel una pieza que ya tienes sin esperar al siguiente relevo.
Legacy.ECHO_CHANCE = 1 / 120
function Legacy.echoCost(level) -- ecos para pasar de `level` a `level + 1`
	return 5 * level
end

-- La sombra del mentor: cada zona que abres antes (en tiempo jugado) que tu antepasado
-- da este premio. Si llegas después no pasa nada.
function Legacy.raceReward(zone)
	return { tuercas = 25 * zone, echoes = 1 }
end

-- Piezas del taladro. value(nivel) es el número que usa el juego y el que sale en el texto.
Legacy.PIECES = {
	{ id = "GolpeDoble", name = "Broca Gemela", text = "%d %% de los golpes pegan doble",
		value = function(level) return 10 + 5 * level end },
	{ id = "Cadena", name = "Eslabón Saltarín", text = "Al romper una roca, el %d %% del golpe salta a la más cercana",
		value = function(level) return 30 + 15 * level end },
	{ id = "Onda", name = "Núcleo Sísmico", text = "Cada 12 golpes, una onda hace el %d %% de tu daño a las rocas de alrededor",
		value = function(level) return 40 + 20 * level end },
	{ id = "Iman", name = "Imán de Menas", text = "Cada roca suelta %d mena(s) más",
		value = function(level) return level end },
	{ id = "Turbo", name = "Motor Turbo", text = "+%d %% de golpes por segundo",
		value = function(level) return 10 * level end },
	{ id = "Brujula", name = "Brújula de la Suerte", text = "+%d %% de suerte en las geodas",
		value = function(level) return 10 * level end },
	{ id = "TuercaOro", name = "Tuerca de Oro", text = "+%d %% de tuercas en encargos y misiones",
		value = function(level) return 25 * level end },
	{ id = "Critico", name = "Punta de Diamante", text = "%d %% de golpes críticos (x3)",
		value = function(level) return 4 + 3 * level end },
}

-- Rasgos del heredero (uno a la vez: el del heredero actual).
Legacy.TRAITS = {
	{ id = "Fuerte", name = "Brazo de Hierro", text = "+15 % de potencia", power = 0.15 },
	{ id = "Veloz", name = "Manos Rápidas", text = "+15 % de golpes por segundo", speed = 0.15 },
	{ id = "Suertudo", name = "Nacido con Estrella", text = "+25 % de suerte en geodas y el doble de brillantes", luck = 0.25, shiny = 2 },
	{ id = "Capataz", name = "Jefe de Cuadrilla", text = "+3 huecos de robot y +1 robot que te acompaña", slots = 3, escorts = 1 },
	{ id = "Mercader", name = "Ojo de Mercader", text = "+20 % de monedas al vender", coins = 0.2 },
	{ id = "Sabio", name = "Aprendiz Aplicado", text = "+30 % de experiencia", xp = 0.3 },
	{ id = "Mochilero", name = "Espalda de Mula", text = "Mochila el doble de grande", backpack = 2 },
}

-- Mutadores de Era: salen 2 por Era.
Legacy.MUTATORS = {
	{ id = "Gigantes", name = "Menas gigantes", text = "1 de cada 25 rocas paga x12" },
	{ id = "Dorada", name = "Niebla dorada", text = "El doble de minerales brillantes" },
	{ id = "Dura", name = "Roca vieja", text = "Las rocas aguantan un 25 % más y pagan un 50 % más" },
	{ id = "Fiebre", name = "Fiebre de geodas", text = "Las geodas cuestan un 25 % menos" },
	{ id = "Eco", name = "Eco de los antepasados", text = "+50 % de experiencia" },
	{ id = "Lluvia", name = "Lluvia de meteoritos", text = "Cada 4 minutos, 30 segundos de monedas x2" },
	{ id = "Cosecha", name = "Buena cosecha", text = "+1 mena por roca" },
	{ id = "Ingravidez", name = "Gravedad baja", text = "Saltas el triple de alto y caes despacio" },
}

Legacy.HEIR_NAMES = {
	"Brasa", "Pizarra", "Cuarzo", "Tizón", "Ámbar", "Granito", "Chispa", "Veta", "Cobalto", "Ónice",
	"Jade", "Basalto", "Topacio", "Sílex", "Coral", "Níquel", "Ópalo", "Berilo", "Estaño", "Mica",
}

-- Lecciones del mentor: una cadena por generación (desde la 2), en orden. Las da tu antepasado.
-- kind = aviso que cuenta ("break", "enemies", "boss", "roll", "sell") o "zone" (llegar a esa zona).
-- goal(era) = cuánto hay que hacer. say = lo que dice el mentor al darla (%s = su nombre no hace falta).
Legacy.LESSONS = {
	{ kind = "break", goal = function(era) return 150 + 50 * era end, text = "Rompe %d rocas con el taladro reliquia",
		say = "Ese taladro pesa más de lo que parece. Caliéntalo antes de pedirle nada." },
	{ kind = "zone", goal = function() return 3 end, text = "Llega a la zona %d",
		say = "Yo tardé lo mío en salir de la pradera. Tú no tienes excusa." },
	{ kind = "roll", goal = function(era) return 10 + 2 * era end, text = "Abre %d geodas",
		say = "Nadie llega hondo solo. Búscate una buena cuadrilla." },
	{ kind = "enemies", goal = function(era) return 15 + 5 * era end, text = "Derrota %d enemigos",
		say = "Lo de ahí abajo muerde. Que no te pille mirando las menas." },
	{ kind = "zone", goal = function() return 8 end, text = "Llega a la zona %d",
		say = "A partir de aquí el mapa lo dibujé yo. Fíjate en mis marcas." },
	{ kind = "boss", goal = function() return 1 end, text = "Derrota a %d jefe de región",
		say = "A mí ese grandullón me rompió dos brocas. Devuélveselas." },
	{ kind = "zone", goal = function() return 12 end, text = "Llega a la zona %d, la cumbre",
		say = "Arriba dejé de taladrar yo. Tú empieza donde yo paré." },
}
-- Con el combate en pausa (Config/Combate) las dos de pelear piden picar: nadie se queda atascado en ellas.
if not require(script.Parent.Combate).ON then
	Legacy.LESSONS[4] = { kind = "break", goal = function(era) return 200 + 50 * era end, text = "Rompe %d rocas más",
		say = "Lo de ahí abajo pesa. Que no te pille con la mochila llena." }
	Legacy.LESSONS[6] = { kind = "break", goal = function(era) return 300 + 50 * era end, text = "Rompe %d rocas en las cuevas",
		say = "Yo guardaba las menas por cariño. Tú véndelas y llega más hondo." }
end
-- Premio de la lección n (1..7). La última da además vales.
function Legacy.lessonReward(n, era)
	return { echoes = n, tuercas = 40 * n * (1 + era), tickets = n == #Legacy.LESSONS and 3 or 0 }
end

-- Descendientes: en cada Era, los personajes de misión son los nietos de los anteriores.
-- Llevan el mismo nombre con número ("Bujía III"), saludan distinto y sus cadenas piden más
-- (los objetivos que se cuentan suben un 25 % por Era) y pagan más tuercas (+50 % por Era).
Legacy.QUEST_GOAL = 0.25
Legacy.QUEST_TUERCAS = 0.5
local ROMAN = { "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X" }
function Legacy.descendant(name, era)
	if era <= 0 then
		return name
	end
	return name .. " " .. (ROMAN[era + 1] or tostring(era + 1))
end
function Legacy.questGoal(goal, era)
	return math.floor(goal * (1 + Legacy.QUEST_GOAL * era))
end
Legacy.DESCENDANT_HELLO = {
	"Tú eres de la estirpe de %s, ¿no? Mi familia lleva una Era entera contando sus historias.",
	"¡Ese taladro lo conozco! Lo llevaba %s cuando ayudó a los míos. A ver si estás a la altura.",
	"Los míos trabajaron con %s. Ahora me toca a mí pedirte favores.",
}

Legacy.pieceById, Legacy.traitById, Legacy.mutatorById = {}, {}, {}
for _, piece in Legacy.PIECES do
	Legacy.pieceById[piece.id] = piece
end
for _, trait in Legacy.TRAITS do
	Legacy.traitById[trait.id] = trait
end
for _, mutator in Legacy.MUTATORS do
	Legacy.mutatorById[mutator.id] = mutator
end

-- Elige n distintos de una lista con una semilla (así la oferta no cambia al reabrir el menú).
local function pick(list, n, seed)
	local random = Random.new(seed)
	local pool = table.clone(list)
	local out = {}
	for _ = 1, math.min(n, #pool) do
		table.insert(out, table.remove(pool, random:NextInteger(1, #pool)))
	end
	return out
end

-- Lo que se ofrece al dar el relevo desde la generación `generation` (1 = el primer héroe).
function Legacy.offer(userId, generation)
	local seed = userId % 100000 + generation * 7919
	local heirs = {}
	local names = pick(Legacy.HEIR_NAMES, 3, seed + 1)
	for i, trait in pick(Legacy.TRAITS, 3, seed + 2) do
		heirs[i] = { name = names[i], trait = trait.id }
	end
	local pieces = {}
	for i, piece in pick(Legacy.PIECES, 3, seed + 3) do
		pieces[i] = piece.id
	end
	return { heirs = heirs, pieces = pieces, mutators = Legacy.eraMutators(userId, generation) }
end

-- Mutadores de la Era `era` (la Era 0, la primera partida, no tiene).
function Legacy.eraMutators(userId, era)
	if era <= 0 then
		return {}
	end
	local out = {}
	for i, mutator in pick(Legacy.MUTATORS, 2, userId % 100000 + era * 104729) do
		out[i] = mutator.id
	end
	return out
end

-- Suma todo lo que afecta al juego: rasgo del heredero, piezas del taladro y mutadores.
function Legacy.effects(data)
	local legacy = data.legacy
	local e = {
		era = 0, power = 1, speed = 1, coins = 1, luck = 1, shiny = 1, xp = 1, backpack = 1, tuercas = 1,
		slots = 0, escorts = 0, extraOres = 0, capsulePrice = 1, hardness = 1, value = 1,
		double = 0, chain = 0, wave = 0, crit = 0, giants = false, rain = false,
	}
	if not legacy then
		return e
	end
	e.era = legacy.era or 0
	e.hardness = 1 + Legacy.ERA_HARDNESS * e.era
	e.value = 1 + Legacy.ERA_VALUE * e.era
	local trait = legacy.trait and Legacy.traitById[legacy.trait]
	if trait then
		e.power += trait.power or 0
		e.speed += trait.speed or 0
		e.coins += trait.coins or 0
		e.luck += trait.luck or 0
		e.xp += trait.xp or 0
		e.shiny *= trait.shiny or 1
		e.backpack *= trait.backpack or 1
		e.slots += trait.slots or 0
		e.escorts += trait.escorts or 0
	end
	for id, level in legacy.pieces or {} do
		local piece = Legacy.pieceById[id]
		if piece and level > 0 then
			local v = piece.value(level)
			if id == "GolpeDoble" then
				e.double = v / 100
			elseif id == "Cadena" then
				e.chain = v / 100
			elseif id == "Onda" then
				e.wave = v / 100
			elseif id == "Iman" then
				e.extraOres += v
			elseif id == "Turbo" then
				e.speed += v / 100
			elseif id == "Brujula" then
				e.luck += v / 100
			elseif id == "TuercaOro" then
				e.tuercas += v / 100
			elseif id == "Critico" then
				e.crit = v / 100
			end
		end
	end
	for _, id in legacy.mutators or {} do
		if id == "Gigantes" then
			e.giants = true
		elseif id == "Dorada" then
			e.shiny *= 2
		elseif id == "Dura" then
			e.hardness *= 1.25
			e.value *= 1.5
		elseif id == "Fiebre" then
			e.capsulePrice *= 0.75
		elseif id == "Eco" then
			e.xp += 0.5
		elseif id == "Lluvia" then
			e.rain = true
		elseif id == "Cosecha" then
			e.extraOres += 1
		elseif id == "Ingravidez" then
			e.lowGravity = true
		end
	end
	return e
end

function Legacy.canPass(data)
	return data.drill >= Legacy.REQUIRED_DRILL
end

return Legacy
