-- Sonido de la Geoda Mecánica. Una ficha por apertura; la pide y la cierra GeodaEscena:
--   local s = GeodaSound.nueva(corta)       corta = versión breve: lo mismo, algo más bajo
--   s.motor(true | false)                   el taladro del jugador; se renueva mientras siga clavado
--   s.contacto(n)                           golpe de la broca con n grietas ya abiertas; true = es el primero
--   s.grieta(n)                             grieta número n (1, 2, 3...)
--   s.dentro(n)                             golpe sordo desde dentro
--   s.punta()                               asoma la broca dorada
--   s.robot(id, falta) / s.mejora(falta)    sale el robot, o algo sin melodía propia. falta = s hasta que se abra la roca
--                                           (GeodaSound.ANTES); sin él, solo el remate: se ha saltado
--   s.ojos()  s.golpe(n)  s.meca()          el meca: dos ojos, golpes que crecen, y el estallido con su música
--   s.callar()                              saltar: calla lo que suena y lo que faltaba; la ficha sigue sirviendo
--   s.parar()                               cerrar: lo mismo, y la ficha ya no suena más
-- Al callar o parar las voces se funden, las notas pendientes no llegan, el motor se apaga y la música vuelve.
-- Sin falsos casi premios: hasta la última grieta nada de aquí sabe qué hay dentro. La grieta 3 suena igual en todas.
-- Solo tomas de Config/Assets; si no se pueden bajar, SoundController pone su reserva.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared.Config.Assets)
local Miners = require(Shared.Config.Miners)
local Firmas = require(Shared.Firmas)
local SoundController = require(script.Parent.SoundController)

local GeodaSound = {}
SoundController.geode = true -- Audio.client deja de cantar el resultado al llegar del servidor

local MAX_SILENCE = 12 -- s sin renovar el motor: se para solo aunque nadie llame a parar
local HEAVIEST = 6 -- a partir de esta grieta ya no pesan más
local QUIET = 0.15 -- hasta dónde baja la música con el meca
local THEME = 0.45 -- s entre el estallido y la primera nota del tema de reserva
-- En las grabaciones del lote de Sonido el golpe fuerte no va al principio: la escena cuenta con estos tiempos.
GeodaSound.ANTES = 0.2 -- geoda_robot: s desde que suena hasta que salta fuera (ahí se abre la roca)
GeodaSound.REMATE = 0.63 -- y desde que se abre hasta la última nota (ahí aterriza)
GeodaSound.PASOS = { 0.62, 2.06 } -- geoda_meca revienta en el segundo 0 y planta los pies en estos
GeodaSound.DENTRO = 0.27 -- geoda_dentro: s entre sus dos golpes

------------------------------------------------------------------ SONIDOS
local T, S = Assets.Takes, Assets.Sounds
local PICK, CRUNCH, ICE = S.hit_stone.layers[1].takes, S.crack_stone.layers[1].takes, S.crack_ice.layers[1].takes
local RUBBLE, WEIGHT = S.break_stone.layers[2].takes, S.break_stone.layers[3].takes

S.geoda_muerde = { gap = 0.3, priority = 2, layers = { { takes = PICK, volume = 0.8, speed = 0.85 }, { takes = CRUNCH, volume = 0.7, speed = 0.9, cut = 0.3 } } }
S.geoda_grieta = { gap = 0.08, priority = 2, layers = {
	{ takes = CRUNCH, volume = 1.2, vary = 0.05, cut = 0.4 }, { takes = ICE, volume = 0.4, speed = 1.4, vary = 0.05, cut = 0.25 },
	{ takes = WEIGHT, volume = 0.5, speed = 0.6, cut = 0.25 },
} }
S.geoda_abre = { gap = 0.2, priority = 3, layers = {
	{ takes = T.SLAM, volume = 0.6, speed = 1.1, cut = 0.5 }, { takes = T.GLASS, volume = 0.4, speed = 1.3, cut = 0.8 },
	{ takes = RUBBLE, volume = 0.5, speed = 1.1, cut = 0.8 },
} }

-- Notas con los instrumentos de Shared/Firmas: { instrumento, semitono, segundo, volumen }.
local function score(notes)
	local layers = {}
	for _, note in notes do
		local def = Firmas.INSTRUMENTS[note[1]]
		table.insert(layers, {
			takes = { def[1] }, speed = Firmas.speedOf(def, note[2]), volume = def[3] * note[4], cut = def[4], vary = 0, voices = 8,
			delay = if note[3] > 0 then note[3] else nil,
		})
	end
	return layers
end
-- Recibos antiguos (mejoras y tuercas) y premios sin melodía propia: dos notas que suben y un brillo de monedas.
S.geoda_mejora_1 = { gap = 0.1, priority = 3, layers = score({ { "madera", 0, 0, 0.9 }, { "campana", 7, 0.09, 0.8 }, { "campana", 12, 0.18, 0.9 }, { "monedas", 0, 0.18, 0.5 } }) }
-- La broca dorada: un filo de cristal que sube y un brillo.
S.geoda_filo = { gap = 0.3, priority = 3, layers = score({ { "cristal", 7, 0, 0.7 }, { "cristal", 12, 0.08, 0.75 }, { "cristal", 19, 0.16, 0.8 }, { "destello", 0, 0.1, 0.55 } }) }

S.geoda_ojos = { gap = 0.5, priority = 3, layers = score({ { "metal", 12, 0, 0.9 }, { "metal", 19, 0.16, 1 }, { "coro", 0, 0.1, 0.6 } }) }
S.geoda_golpe = { gap = 0.12, priority = 3, layers = {
	{ takes = T.SLAM, volume = 0.7, speed = 0.55, vary = 0.03, cut = 0.35 }, { takes = WEIGHT, volume = 0.9, speed = 0.45, cut = 0.3 }, { takes = CRUNCH, volume = 0.5, speed = 0.8, cut = 0.25 },
} }
S.geoda_estallido = { gap = 1, priority = 3, layers = {
	{ takes = T.SLAM, volume = 0.9, speed = 0.7, vary = 0, cut = 1.2 }, { takes = T.GLASS, volume = 0.7, speed = 1, vary = 0, cut = 1.2 }, { takes = RUBBLE, volume = 0.7, cut = 1.1 },
	{ takes = T.FIRE, volume = 0.5, speed = 0.7, vary = 0, cut = 0.9 }, -- la onda
	{ takes = T.CLINK, volume = 0.45, speed = 1.9, delay = 0.18, cut = 0.4 }, { takes = T.CLINK, volume = 0.4, speed = 1.5, delay = 0.3, cut = 0.4 },
	{ takes = T.CLINK, volume = 0.3, speed = 2.2, delay = 0.44, cut = 0.4 }, -- esquirlas que caen
} }
-- La música del meca: marcha en menor con tambor, metal y campana, que acaba arriba con la fanfarria. Es nuestra.
do
	local march = { { "destello", 0, 0, 0.6 }, { "fanfarriaMayor", 0, 2.16, 0.75 }, { "destello", 0, 2.16, 0.8 }, { "coro", 0, 2.16, 0.7 } }
	for i, at in { 0, 0.27, 0.54, 1.08, 1.35, 1.62, 1.89, 2.16 } do
		table.insert(march, { "tambor", if i % 3 == 0 then -4 else 0, at, 0.65 + i * 0.045 })
	end
	for i, step in { { 0, 0 }, { 3, 0.27 }, { 7, 0.54 }, { 12, 0.81 }, { 10, 1.35 }, { 12, 1.62 }, { 15, 1.89 }, { 19, 2.16 } } do
		table.insert(march, { "metal", step[1], step[2], 0.6 + i * 0.05 })
		table.insert(march, { "campana", step[1], step[2], 0.45 + i * 0.05 })
	end
	for i, step in { 12, 15, 19, 24 } do -- y brilla al plantarse
		table.insert(march, { "cristal", step, 2.3 + i * 0.07, 0.5 })
	end
	S.geoda_pose = { gap = 2, priority = 3, layers = score(march) }
end

------------------------------------------------------------------ SESIÓN
-- SoundController.sesion() corta de golpe lo de una apertura. Donde aún no está, esta hace lo mismo desde fuera:
-- parte los sonidos con capas retrasadas en trozos sin retraso y los va lanzando ella, así puede no lanzarlos.
local TALLER = { geoda_pose = "robotTaller", geoda_estallido = "fracturaTaller" } -- grabaciones de Studio, si están
local parts = {}
local function split(name: string)
	local def = S[name]
	if not def then
		return {}
	end
	local taller = TALLER[name] and S[TALLER[name]]
	if taller then
		def = taller
	end
	local known = parts[name]
	if known and known.def == def then
		return known.list
	end
	local late, list = def.duck ~= nil, {}
	for _, layer in def.layers do
		late = late or (layer.delay or 0) > 0
	end
	if late then
		for i, layer in def.layers do
			local copy, piece = table.clone(layer), name .. "~" .. i
			copy.delay = nil
			S[piece] = { layers = { copy }, gap = 0, priority = 3 }
			table.insert(list, { at = layer.delay or 0, name = piece })
		end
	else
		list[1] = { at = 0, name = name }
	end
	parts[name] = { def = def, list = list }
	return list
end

local function ownSession()
	local session = { viva = true }
	local voices, quiet = {}, { ends = 0, level = 1, running = false }
	local output = SoundController.sfxOutput
	local function ringing()
		local now = {}
		for _, sound in if output then output:GetChildren() else {} do
			if sound:IsA("Sound") and sound.IsPlaying then
				now[sound] = true
			end
		end
		return now
	end
	local function sing(name, position, pitch, gain, priority)
		local before = ringing()
		local played = SoundController.play(name, position, pitch, gain, priority)
		for sound in ringing() do
			if not before[sound] then
				voices[sound] = true
			end
		end
		return played
	end
	function session.play(name, position, pitch, gain, priority)
		if not session.viva then
			return false
		end
		local played = false
		for _, piece in split(name) do
			if piece.at <= 0 then
				played = sing(piece.name, position, pitch, gain, priority) or played
			else
				task.delay(piece.at, function()
					if session.viva then
						sing(piece.name, position, pitch, gain, priority)
					end
				end)
			end
		end
		local def = S[name]
		if played and def and def.duck then
			session.duck(def.duck)
		end
		return played
	end
	-- Una bajada pedida a SoundController ya no se puede acortar: se piden trocitos y se deja de renovar al cortar.
	local function renew()
		if not session.viva or os.clock() >= quiet.ends then
			quiet.running = false
			return
		end
		SoundController.duck(0.4, quiet.level)
		task.delay(0.3, renew)
	end
	function session.duck(seconds, level)
		if not session.viva then
			return
		end
		local now = os.clock()
		quiet.level = if now < quiet.ends then math.min(quiet.level, level or 0.35) else level or 0.35
		quiet.ends = math.max(quiet.ends, now + seconds)
		if not quiet.running then
			quiet.running = true
			renew()
		end
	end
	function session.cortar(seconds)
		if not session.viva then
			return
		end
		session.viva = false
		seconds = seconds or 0.15
		for sound in voices do
			if sound.IsPlaying then
				TweenService:Create(sound, TweenInfo.new(seconds), { Volume = 0 }):Play()
				task.delay(seconds + 0.02, function()
					if sound.Volume < 0.01 then
						sound:Stop()
					end
				end)
			end
		end
		if quiet.running and SoundController.musicOutput then
			TweenService:Create(SoundController.musicOutput, TweenInfo.new(0.5), { Volume = 1 }):Play()
		end
	end
	return session
end

------------------------------------------------------------------ LO QUE SE LLAMA
local drillOwner = nil -- la apertura que tiene el motor en marcha

function GeodaSound.nueva(corta: boolean?)
	local s, open = {}, true
	local session = (SoundController.sesion or ownSession)()
	local level = if corta then 0.8 else 1
	local turning = 0

	-- El primero de estos nombres que exista. Los nuevos los graba el lote de Sonido.
	local function play(names, pitch: number?, gain: number?)
		for _, name in names do
			if SoundController.hasSample(name) then
				return session.play(name, nil, pitch, (gain or 1) * level, 3)
			end
		end
		return false
	end

	function s.motor(on: boolean)
		turning += 1
		if not on then
			if drillOwner == s then
				drillOwner = nil
				SoundController.setDrilling(false, 4, "geode")
			end
			return
		elseif not open then
			return
		end
		drillOwner = s
		SoundController.setDrilling(true, 4, "geode")
		local mine = turning
		task.delay(MAX_SILENCE, function()
			if turning == mine then
				s.motor(false)
			end
		end)
	end

	function s.contacto(cracks: number, first: boolean?)
		if SoundController.hasSample("geoda_contacto") then
			play({ "geoda_contacto" }, 1 + cracks * 0.08, if first then 1 else 0.6)
		elseif first then -- la de reserva pesa demasiado para repetirla
			play({ "geoda_muerde" })
		end
	end

	-- Cada grieta pesa algo más que la anterior, siempre igual para el mismo número.
	function s.grieta(index: number)
		local weight = math.clamp(index, 1, HEAVIEST) - 1
		play({ "geoda_grieta" }, 1.05 - weight * 0.03, 0.7 + weight * 0.06)
	end

	function s.dentro(index: number)
		if SoundController.hasSample("geoda_dentro") then
			if index == 1 then -- la grabación trae ya los dos golpes
				play({ "geoda_dentro" })
			end
		else
			play({ "geoda_golpe" }, 1.12 - index * 0.08, 0.5 + index * 0.12)
		end
	end

	function s.punta()
		if not play({ "geoda_punta" }) then
			-- Con el ruido de las grietas no: se oiría una más de las que hay.
			play({ "geoda_muerde" }, 1.25, 0.8)
			play({ "geoda_filo" })
		end
	end

	-- Lo que se pide para dentro de un rato va con la sesión de ahora: si se corta, ya no llega.
	local function later(seconds: number, name: string)
		local mine = session
		if seconds <= 0 then
			mine.play(name, nil, 1, level, 3)
			return
		end
		task.delay(seconds, function()
			mine.play(name, nil, 1, level, 3)
		end)
	end

	-- Lo frecuente lleva el remate grabado, si está; lo épico, lo mejor y las mutaciones, su firma entera.
	function s.robot(id: string, wait: number?)
		local def = Miners.byId[id]
		local usual = def ~= nil and not def.mutation and Miners.RARITY[def.rarity].order <= 3
		if wait then
			later(wait, "geoda_abre")
		end
		if usual and SoundController.hasSample("geoda_robot") then
			later((wait or 0) - GeodaSound.ANTES, "geoda_robot")
		else
			later(if wait then wait + 0.12 else 0, Firmas.forRobot(id) or "geoda_mejora_1")
		end
	end

	function s.mejora(wait: number?)
		if wait then
			later(wait, "geoda_abre")
		end
		later(if wait then wait + 0.12 else 0, "geoda_mejora_1")
	end

	function s.ojos()
		session.duck(2.5, QUIET)
		play({ "geoda_ojos" })
	end

	function s.golpe(index: number)
		session.duck(2, QUIET)
		play({ "geoda_golpe" }, 1.06 - index * 0.08, 0.7 + index * 0.15)
	end

	function s.meca()
		session.duck(6, QUIET)
		if not play({ "geoda_meca" }) then -- la grabación trae el estallido y el tema
			play({ "geoda_estallido" })
			local mine = session
			task.delay(THEME, function()
				mine.play("geoda_pose", nil, 1, level, 3)
			end)
		end
	end

	function s.callar()
		s.motor(false)
		session.cortar(0.12)
		if open then
			session = (SoundController.sesion or ownSession)()
		end
	end

	function s.parar()
		open = false
		s.motor(false)
		session.cortar(0.2)
	end

	return s
end

return GeodaSound
