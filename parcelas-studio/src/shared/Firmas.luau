-- FIRMAS SONORAS: cada cosa que te toca tiene su propia melodía, para reconocerla sin mirar.
--   * Minerales: tono y timbre de su zona (madera, metal, cristal, hielo, lava, cósmico), dibujo de
--     notas propio y más notas cuanto más raros. Nunca suenan igual dos minerales distintos.
--   * El espectáculo (categoría 1 a 8) suma la rareza y lo lejos que está la zona. Así el carbón de la
--     primera pradera son tres golpecitos y uno raro de la última región lleva tambor, eco y destello.
--   * Tesoros, brillantes, vetas, Bloque de la Suerte, premios del día y robots: cada familia con la suya.
-- Aquí solo se escribe la partitura (notas en semitonos). Los instrumentos son tomas que ya estaban en
-- Config/Assets; si el dueño sube los suyos (Assets.Propios.instrumentos) los usan todas las firmas.
-- Solo sonido: no cambia probabilidades ni premios.
local Config = script.Parent.Config
local Assets = require(Config.Assets)
local Fields = require(Config.Fields)
local Treasures = require(Config.Treasures)
local LuckyBlock = require(Config.LuckyBlock)
local Miners = require(Config.Miners)
local Sonidos = require(Config.Sonidos)

local Firmas = {}
local T = Assets.Takes

------------------------------------------------------------------ INSTRUMENTOS
-- { toma, velocidad base, volumen, s antes de fundirse, true = no cambia de tono }
local INSTRUMENTS = {
	campana = { T.DING[1], 1, 0.42, 0.75 },
	madera = { T.POP[1], 0.9, 0.5, 0.25 },
	metal = { T.CLANG[1], 0.9, 0.3, 0.45 },
	cristal = { T.CLINK[1], 1.05, 0.55, 0.5 },
	hielo = { T.CLINK[4], 0.95, 0.5, 0.5 },
	tambor = { T.SLAM[1], 0.6, 0.65, 0.9 },
	destello = { T.SHIMMER[1], 1, 0.6, 1.5, true },
	coro = { T.SHIMMER[1], 0.5, 0.45, 2.2, true },
	chispa = { T.SPARK[1], 1.2, 0.32, 0.4 },
	fuego = { T.FIRE[1], 1, 0.4, 0.6 },
	estallido = { T.GLASS[1], 1.1, 0.45, 0.9 },
	monedas = { T.COINS[1], 1, 0.6, 0.9 },
	fanfarria = { { 1844584698, 0.34, 1 }, 1, 0.6, 4, true },
	fanfarriaMayor = { { 1840078221, 0, 1 }, 1, 0.6, 7, true },
}
Firmas.INSTRUMENTS = INSTRUMENTS
for name, id in Assets.Propios.instrumentos do
	if id ~= 0 and INSTRUMENTS[name] then
		INSTRUMENTS[name] = { { id, 0, 1 }, 1, INSTRUMENTS[name][3], INSTRUMENTS[name][4] }
	end
end

-- Con los sonidos propios instalados, la orquesta entera es la nuestra, afinada en do. Si llegan tarde, las partituras que
-- ya estaban escritas para la otra se vuelven a escribir la próxima vez que se pidan.
local scores, escritas = {}, {}
local function afina()
	for name in table.clone(INSTRUMENTS) do
		INSTRUMENTS[name] = Sonidos.instrumento(name) or INSTRUMENTS[name]
	end
	for name in escritas do
		scores[name] = nil
	end
end
afina()
Sonidos.alLlegar(function(tarde: boolean)
	if tarde then
		afina()
	end
end)

-- Cómo suena la melodía según de qué está hecho el mineral, y qué adorno lleva si es raro.
local TIMBRE = {
	stone = { "madera" }, metal = { "metal" }, crystal = { "cristal" },
	ice = { "hielo" }, lava = { "campana", "fuego" }, cosmic = { "campana", "chispa" },
}

------------------------------------------------------------------ MELODÍAS
-- Tono de cada zona, en semitonos. Las doce son distintas.
local KEYS = { 0, -3, 2, 3, -5, -1, 6, -4, 4, -6, -2, 1 }
-- Dibujos de notas por rareza, siempre hacia arriba al final: suena a logro.
local TUNES = {
	{ { 0 } },
	{ { 0, 7 }, { 0, 4 }, { 0, 12 }, { 4, 7 }, { 0, 9 }, { 7, 12 } },
	{ { 0, 4, 7 }, { 0, 7, 12 }, { 4, 7, 12 }, { 0, 2, 7 }, { 7, 4, 12 }, { 0, 9, 12 } },
	{ { 0, 4, 7, 12, 16 }, { 0, 7, 4, 12, 19 }, { 0, 2, 4, 7, 12 }, { 7, 12, 7, 16, 19 }, { 0, 4, 9, 12, 16 }, { 0, 12, 7, 16, 19 } },
	{ { 0, 4, 7, 12, 7, 12, 16 }, { 0, 7, 12, 16, 12, 16, 19 }, { 0, 2, 4, 7, 9, 12, 16 }, { 12, 7, 12, 16, 12, 19, 24 }, { 0, 4, 7, 4, 7, 12, 19 }, { 0, 12, 4, 16, 7, 19, 24 } },
	{ { 0, 7, 12, 7, 12, 16, 12, 16, 19, 24 }, { 0, 4, 7, 12, 4, 7, 12, 16, 19, 24 } },
}
local STEP = { 0.1, 0.11, 0.1, 0.085, 0.085, 0.08 }

local function cycle(list, index)
	return list[(index - 1) % #list + 1]
end

-- Una partitura: notas { instrumento, semitono, segundo, volumen }.
local function newScore()
	return { notes = {}, finish = 0 }
end
local function add(score, instrument, semitone, at, gain)
	table.insert(score.notes, { instrument = instrument, semitone = semitone, at = at, gain = gain or 1 })
end

-- Escribe la melodía desde `from` y le suma las capas de su categoría (grade, 1 a 8).
local function compose(score, o)
	local tune, key, step, from = o.tune, o.key, o.step, o.from or 0
	local main = o.timbre[1]
	local last = from + (#tune - 1) * step
	for i, semitone in tune do
		local final = i == #tune
		local gain = if final then 1.1 else 0.75 + 0.25 * i / #tune
		add(score, main, key + semitone, from + (i - 1) * step, gain)
		if o.rarity >= 4 and main ~= "campana" then -- los épicos y legendarios cantan con campana
			add(score, "campana", key + semitone, from + (i - 1) * step, gain * 0.8)
		end
	end
	local top = key + tune[#tune]
	local grade = o.grade
	if grade >= 3 then
		add(score, "campana", top, last, 0.8)
	end
	if grade >= 4 then
		add(score, "destello", key, last, 0.55 + grade * 0.06)
		if o.timbre[2] then
			add(score, o.timbre[2], 0, last, 1)
		end
	end
	if grade >= 5 then -- golpe al empezar y eco al acabar
		add(score, "tambor", 0, from, 0.5 + grade * 0.07)
		add(score, "campana", top - 5, last + 0.2, 0.4)
		add(score, "campana", top, last + 0.32, 0.4)
	end
	if grade >= 6 then -- coro por debajo y lluvia de cristales
		add(score, "coro", key, from, 0.5 + grade * 0.07)
		for i, semitone in { 12, 16, 19, 24 } do
			add(score, "cristal", key + semitone, last + 0.12 + i * 0.06, 0.45)
		end
	end
	if grade >= 7 then
		add(score, if grade >= 8 then "fanfarriaMayor" else "fanfarria", key, last, 1)
		add(score, "tambor", -4, last, 1)
	end
	-- Muchas capas a la vez suman: se bajan todas un poco para que el golpe grande no sature.
	local headroom = if grade >= 7 then 0.7 elseif grade >= 5 then 0.8 else 1
	for _, note in score.notes do
		note.gain *= headroom
	end
	score.grade = grade
	score.finish = last
	return score
end

------------------------------------------------------------------ REGISTRO
-- Pasa la partitura a capas de SoundController y la guarda en Assets.Sounds. Se hace la primera vez
-- que se pide cada una.
-- Una nota demasiado aguda o grave para la toma pasa a la octava de al lado: sigue afinada.
local function speedOf(instrument, semitone)
	local speed = instrument[2] * 2 ^ ((if instrument[5] then 0 else semitone) / 12)
	while speed > 5 do
		speed /= 2
	end
	while speed < 0.25 do
		speed *= 2
	end
	return speed
end
Firmas.speedOf = speedOf
local DUCK = { 0, 0, 0, 1.4, 2, 2.8, 4.5, 7 }
local function register(name, score, volume)
	local layers = {}
	for _, note in score.notes do
		local instrument = INSTRUMENTS[note.instrument]
		table.insert(layers, {
			takes = { instrument[1] }, speed = speedOf(instrument, note.semitone), volume = instrument[3] * note.gain * (volume or 1),
			cut = instrument[4], vary = 0, voices = 8, delay = if note.at > 0 then note.at else nil,
		})
	end
	local duck = DUCK[score.grade]
	Assets.Sounds[name] = { layers = layers, gap = 0.1, priority = 3, duck = if duck > 0 and not volume then duck else nil }
	if score.grade >= 4 and not volume then -- cascabeles en Navidad, los mismos de siempre
		Assets.SoundsNavidad[name] = Assets.SoundsNavidad["reveal_" .. math.clamp(score.grade - 1, 3, 5)]
	end
	return name
end

Firmas.scores = scores -- partituras ya escritas (pruebas y tools/audio)
local function once(name, write, volume)
	if not scores[name] then
		scores[name], escritas[name] = write(), true
		register(name, scores[name], volume)
	end
	return name
end

------------------------------------------------------------------ MINERALES
local ores = {}
for fieldIndex, field in Fields do
	for rarity, rock in field.rocks do
		local material = Assets.RockMaterial[rock.id] or Assets.ThemeMaterial[field.theme] or Assets.OreMaterial[rock.ore] or "stone"
		ores[rock.id] = { field = fieldIndex, rarity = math.clamp(rarity, 1, 5), region = field.region or 1, timbre = TIMBRE[material] or TIMBRE.stone }
	end
end

-- Tono de la zona de un mineral, en semitonos: lo que lleva nota al picarlo va en ese tono.
function Firmas.keyOf(id): number
	local ore = ores[id]
	return if ore then cycle(KEYS, ore.field) else 0
end

local function oreTune(ore, from, key)
	return {
		tune = cycle(TUNES[ore.rarity], ore.field), key = key or cycle(KEYS, ore.field), step = STEP[ore.rarity], from = from,
		timbre = ore.timbre, rarity = ore.rarity, grade = math.clamp(ore.rarity + ore.region - 1, 1, 7),
	}
end

-- Descubrir un mineral (o añadir el raro al álbum). nil si no se conoce.
function Firmas.forOre(id)
	local ore = ores[id]
	return ore and once("mineral_" .. id, function()
		return compose(newScore(), oreTune(ore))
	end)
end

-- Brillante: un arpegio de cristal muy rápido y luego la melodía de su mineral, más aguda.
function Firmas.forShiny(id)
	local ore = ores[id]
	return ore and once("brillante_" .. id, function()
		local score, key = newScore(), cycle(KEYS, ore.field) + 5
		for i, semitone in { 0, 4, 7, 12, 16 } do
			add(score, "cristal", key + semitone, (i - 1) * 0.045, 0.7)
		end
		local o = oreTune(ore, 0.26, key)
		o.grade = math.clamp(o.grade + 1, 4, 7)
		return compose(score, o)
	end)
end

-- Romper tú un mineral poco común o mejor: el final de su melodía, corto y flojo, cada vez que sale uno.
-- Poco común: dos notas de cristal. Raro: tres de cristal. Épico: dos de campana. Legendario: cuatro de
-- campana y destello. Cada mineral, en el tono de su zona y con su dibujo: no suenan igual dos minerales.
-- (Antes solo cantaban épicos y legendarios: Josemi notaba que todo sonaba igual.)
function Firmas.forBreak(id)
	local ore = ores[id]
	if not ore or ore.rarity < 2 then
		return nil
	end
	return once("veta_" .. id, function()
		local score, tune, key = newScore(), cycle(TUNES[ore.rarity], ore.field), cycle(KEYS, ore.field)
		local count = if ore.rarity == 5 then 4 elseif ore.rarity == 4 then 2 else #tune -- poco común y raro: su dibujo entero
		local voice = if ore.rarity >= 4 then "campana" else "cristal"
		for i = 1, count do
			add(score, voice, key + tune[#tune - count + i], 0.12 + (i - 1) * 0.08, if ore.rarity >= 4 then 0.9 else 0.7)
		end
		if ore.rarity == 5 then
			add(score, "destello", key, 0.12 + (count - 1) * 0.08, 0.8)
		end
		score.grade, score.finish = ore.rarity, 0.12 + (count - 1) * 0.08
		return score
	end, 0.7)
end

------------------------------------------------------------------ TESOROS
-- Cada uno cuenta lo que es antes de su melodía.
local TREASURE = {
	["Engranaje antiguo"] = { key = -2, timbre = { "metal" }, grade = 3, tune = { 0, 5, 12 }, step = 0.11, from = 0.24, intro = { { "metal", -7, 0 }, { "metal", -5, 0.08 }, { "metal", -3, 0.16 } } }, -- engranajes que arrancan
	["Reloj de minero"] = { key = 3, timbre = { "campana" }, grade = 4, tune = { 7, 4, 0, 7, 12 }, step = 0.13, from = 0.6, intro = { { "madera", 12, 0 }, { "madera", 7, 0.15 }, { "madera", 12, 0.3 }, { "madera", 7, 0.45 } } }, -- tic, tac
	["Fósil de dragón"] = { key = -7, timbre = { "campana", "fuego" }, grade = 6, tune = { 0, 3, 7, 10, 12, 15, 19 }, step = 0.1, from = 0.55, intro = { { "tambor", -6, 0 }, { "tambor", -3, 0.28 }, { "fuego", -3, 0.3 } } }, -- pasos y fuego
	["Corona enterrada"] = { key = 0, timbre = { "metal", "monedas" }, grade = 7, tune = { 0, 0, 0, 4, 7, 4, 7, 12 }, step = 0.11, from = 0.1, intro = { { "monedas", 0, 0 } } }, -- trompetería de rey
	["Estrella enterrada"] = { key = 0, timbre = { "cristal", "chispa" }, grade = 8, tune = { 0, 7, 12, 16, 19, 24, 28 }, step = 0.09, from = 0.5, intro = { { "cristal", 19, 0 }, { "cristal", 16, 0.07 }, { "cristal", 12, 0.14 }, { "cristal", 7, 0.21 }, { "cristal", 0, 0.28 }, { "estallido", 0, 0.42 } } }, -- cae, choca y vuelve a subir
}
function Firmas.forTreasure(id)
	local item = Treasures.byId[id]
	if not item then
		return nil
	end
	return once("tesoro_" .. id, function()
		local own = TREASURE[id] or { key = 6, timbre = { "campana" }, grade = math.clamp(item.rarity + 2, 3, 8), tune = TUNES[item.rarity][1], step = STEP[item.rarity] }
		local score = newScore()
		for _, note in own.intro or {} do
			add(score, note[1], note[2], note[3], 0.9)
		end
		return compose(score, { tune = own.tune, key = own.key, step = own.step, from = own.from, timbre = own.timbre, rarity = item.rarity, grade = own.grade })
	end)
end

------------------------------------------------------------------ VETAS, SUERTE Y PREMIOS
local function rarityOf(value)
	return math.clamp(math.floor(tonumber(value) or 1), 1, 6)
end

-- Veta misteriosa: el cristal estalla y sube una escala rara, de cuento. Más larga cuanto más trae.
function Firmas.forVein(rarity)
	rarity = math.min(rarityOf(rarity), 5)
	return once("veta_misteriosa_" .. rarity, function()
		local score, tune = newScore(), {}
		add(score, "estallido", 0, 0, 0.7)
		for i = 1, rarity + 1 do
			tune[i] = i * 2 - 2 -- tonos enteros
		end
		return compose(score, { tune = tune, key = 6, step = 0.09, from = 0.08, timbre = { "cristal", "estallido" }, rarity = rarity, grade = rarity + 1 })
	end)
end

-- Bloque de la Suerte: tres giros que aceleran y la melodía del premio, con su objeto.
local LUCKY_OBJECT = { coins = "monedas", boost = "chispa", nuts = "metal", prism = "cristal", skin = "estallido", drill = "fuego" }
function Firmas.forLucky(id)
	for index, prize in LuckyBlock.PRIZES do
		if prize.id == id then
			return once("suerte_" .. id, function()
				local score, own = newScore(), Sonidos.listos()
				local from = if own then 0.8 else 0.34 -- el estallido propio ya gira y acaba en do: el premio le contesta
				for i, at in if own then {} else { 0, 0.14, 0.24 } do
					add(score, "madera", 12 + i, at, 0.8)
				end
				add(score, LUCKY_OBJECT[prize.kind] or "monedas", 0, from, 0.9)
				local rarity = rarityOf(prize.rarity)
				return compose(score, { tune = cycle(TUNES[rarity], index), key = if own then 0 else cycle(KEYS, index + 6), step = STEP[rarity], from = from, timbre = { "campana" }, rarity = rarity, grade = math.min(rarity + 2, 7) })
			end)
		end
	end
	return nil
end

-- Premio del día, misiones de hoy y Megaveta: redoble de madera y acorde de campanas.
function Firmas.forPrize(rarity)
	rarity = rarityOf(rarity)
	return once("premio_" .. rarity, function()
		local score, tune = newScore(), { 7, 7, 7, 12, 16, 19, 24 }
		for i = 1, 3 do
			add(score, "madera", 7, (i - 1) * 0.09, 0.8)
		end
		return compose(score, { tune = table.move(tune, 1, math.min(3 + rarity, 7), 1, {}), key = 2, step = 0.09, from = 0, timbre = { "campana", "monedas" }, rarity = rarity, grade = math.min(rarity + 1, 7) })
	end)
end

------------------------------------------------------------------ ROBOTS
-- De caja, de cápsula o de regalo: pitidos de metal. La función pone el dibujo y la rareza, el largo.
-- Dorado lleva monedas y Arcoíris una escala entera. brief = de una tirada de varias: solo lo justo.
local ROLES = { "picador", "acarreador", "buscador", "mecanico", "especialista", "guardian" }
function Firmas.forRobot(id, brief)
	local def = Miners.byId[id]
	if not def then
		return nil
	end
	local order = Miners.RARITY[def.rarity].order
	local short = brief == true and order <= 2 and not def.mutation
	local name = "robot_" .. def.role .. "_" .. order .. (def.mutation or "") .. (if short then "_breve" else "")
	return once(name, function()
		local role = table.find(ROLES, def.role) or 1
		local key, tune = ({ 0, 2, 4, -3, 5, -5 })[role], cycle(TUNES[order], role)
		local score = newScore()
		if short then
			add(score, "metal", key + 12, 0, 0.8)
			add(score, "madera", key + tune[#tune], 0.05, 0.9)
			score.grade, score.finish = order, 0.05
			return score
		end
		add(score, "metal", key + 12, 0, 0.8) -- bip, bip: se enciende
		add(score, "metal", key + 19, 0.07, 0.8)
		local from = 0.14
		if def.mutation == "A" then
			for i = 0, 7 do
				add(score, "cristal", key + i * 3, from + i * 0.04, 0.7)
			end
			from += 0.32
		elseif def.mutation then
			add(score, "monedas", 0, from, 1)
		end
		local grade = math.min(order + (if order >= 5 then 2 elseif order >= 3 then 1 else 0) + (if def.mutation == "A" then 2 elseif def.mutation then 1 else 0), 8)
		return compose(score, { tune = tune, key = key, step = STEP[order], from = from, timbre = { "madera", "chispa" }, rarity = order, grade = grade })
	end)
end

------------------------------------------------------------------ AVISOS CON SONIDO PROPIO
-- Los pide Audio.client por el texto del aviso.
once("hallazgo_cofre", function() -- tapa que cruje, monedas y tres notas
	local score = newScore()
	add(score, "madera", -12, 0, 1)
	add(score, "madera", -10, 0.12, 1)
	add(score, "monedas", 0, 0.22, 1.2)
	return compose(score, { tune = { 0, 4, 9 }, key = 2, step = 0.1, from = 0.24, timbre = { "campana" }, rarity = 3, grade = 4 })
end)
once("hallazgo_mena", function() -- dos golpes de gigante y metal grave
	local score = newScore()
	add(score, "tambor", -5, 0, 1)
	add(score, "tambor", -2, 0.22, 1)
	return compose(score, { tune = { -12, -5, 0, 7 }, key = 0, step = 0.11, from = 0.3, timbre = { "metal" }, rarity = 4, grade = 5 })
end)
once("hallazgo_jefe", function() -- victoria: redoble y marcha
	local score = newScore()
	for i = 1, 4 do
		add(score, "tambor", 0, (i - 1) * 0.09, 0.4 + i * 0.12)
	end
	return compose(score, { tune = { 0, 0, 7, 5, 7, 12 }, key = -2, step = 0.12, from = 0.4, timbre = { "metal", "fuego" }, rarity = 5, grade = 6 })
end)

-- Zona nueva: un adelanto de sus cinco minerales, una nota de cada uno, en el tono de la zona.
function Firmas.forZone(text)
	for index, field in Fields do
		if string.find(text, field.name, 1, true) then
			return once("zona_" .. index, function()
				local score, key = newScore(), cycle(KEYS, index)
				for i, rock in field.rocks do
					add(score, ores[rock.id].timbre[1], key + ({ 0, 4, 7, 12, 16 })[i], (i - 1) * 0.12, 0.9)
				end
				return compose(score, { tune = { 12, 16, 19, 24 }, key = key, step = 0.12, from = 0.6, timbre = { "campana" }, rarity = 3, grade = 4 + (field.region or 1) })
			end)
		end
	end
	return nil
end

------------------------------------------------------------------ PARA QUIEN LAS USA
-- Sonido de una tarjeta de revelación (remoto Reveal). Si no hay firma, la genérica de su rareza.
function Firmas.forReveal(info)
	local name
	if info.kind == "ore" then
		name = Firmas.forOre(info.ore)
	elseif info.kind == "shiny" then
		name = Firmas.forShiny(info.ore)
	elseif info.kind == "treasure" then
		name = Firmas.forTreasure(info.ore)
	elseif info.kind == "vein" then
		name = Firmas.forVein(info.rarity)
	elseif info.kind == "lucky" then
		name = Firmas.forLucky(info.prize)
	elseif info.kind == "premio" then
		name = Firmas.forPrize(info.rarity)
	end
	return name or "reveal_" .. math.min(rarityOf(info.rarity), 5)
end

-- Tomas que usan todas las firmas, para cargarlas por adelantado.
function Firmas.takes()
	local takes = {}
	for _, instrument in INSTRUMENTS do
		table.insert(takes, instrument[1])
	end
	return takes
end

return Firmas
