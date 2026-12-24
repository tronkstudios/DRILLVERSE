-- Sonido de la Geoda Mecánica. Lo llama quien la dibuja, en el momento en que se ve cada cosa:
--   GeodaSound.start()                      empieza a taladrar (motor y primer mordisco)
--   GeodaSound.crack(n)                     grieta número n (1, 2, 3...)
--   GeodaSound.open("mejora")               se abre con una mejora
--   GeodaSound.open("trabajo", robotId)     se abre con un minirrobot: su firma de siempre, según función y rareza
--   GeodaSound.combat(paso)                 robot de combate: "ojos", "golpe" (desde dentro, los que haga falta),
--                                           "estallido" (esquirlas y onda) y "pose" (su música)
--   GeodaSound.stop()                       se salta, se cierra o te vas
-- Todas aceptan al final una posición; sin ella suena en 2D.
-- Sin falsos casi premios: start y crack no saben qué hay dentro ni lo aceptan. La grieta 3 suena igual en todas las
-- geodas; lo único que se intuye es que sigue aguantando. No sube de nota ni redobla, y nada se queda «a punto»:
-- el premio solo suena al verse. Quien la dibuja debe parar en la grieta que toque, sin añadir ninguna de adorno.
-- Solo tomas de Config/Assets; si no se pueden bajar, SoundController pone su reserva.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Assets = require(Shared.Config.Assets)
local Firmas = require(Shared.Firmas)
local SoundController = require(script.Parent.SoundController)

local GeodaSound = {}
SoundController.geode = true -- Audio.client deja de cantar el resultado al llegar del servidor

local MAX_SILENCE = 12 -- s sin una grieta nueva: el motor se para solo aunque nadie llame a stop
local HEAVIEST = 6 -- a partir de esta grieta ya no pesan más
local UPGRADES = 3 -- variantes de la mejora, para que lo frecuente no canse
local QUIET = 0.15 -- hasta dónde baja la música con el robot de combate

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
for i = 1, UPGRADES do -- dos notas que suben y un brillo de monedas; medio segundo y sin bajar la música
	local key = ({ 0, 2, -3 })[i]
	S["geoda_mejora_" .. i] = { gap = 0.1, priority = 3, layers = score({ { "madera", key, 0, 0.9 }, { "campana", key + 7, 0.09, 0.8 }, { "campana", key + 12, 0.18, 0.9 }, { "monedas", 0, 0.18, 0.5 } }) }
end

S.geoda_ojos = { gap = 0.5, priority = 3, layers = score({ { "metal", 12, 0, 0.9 }, { "metal", 19, 0.16, 1 }, { "coro", 0, 0.1, 0.6 } }) }
S.geoda_golpe = { gap = 0.12, priority = 3, layers = {
	{ takes = T.SLAM, volume = 0.7, speed = 0.55, vary = 0.03, cut = 0.35 }, { takes = WEIGHT, volume = 0.9, speed = 0.45, cut = 0.3 }, { takes = CRUNCH, volume = 0.5, speed = 0.8, cut = 0.25 },
} }
S.geoda_estallido = { gap = 1, priority = 3, layers = {
	{ takes = T.SLAM, volume = 0.9, speed = 0.7, vary = 0 }, { takes = T.GLASS, volume = 0.7, speed = 1, vary = 0, cut = 1.2 }, { takes = RUBBLE, volume = 0.7, cut = 1.1 },
	{ takes = T.FIRE, volume = 0.5, speed = 0.7, vary = 0, cut = 0.9 }, -- la onda
	{ takes = T.CLINK, volume = 0.45, speed = 1.9, delay = 0.18, cut = 0.4 }, { takes = T.CLINK, volume = 0.4, speed = 1.5, delay = 0.3, cut = 0.4 },
	{ takes = T.CLINK, volume = 0.3, speed = 2.2, delay = 0.44, cut = 0.4 }, -- esquirlas que caen
} }
-- Su música: el motivo de DRILLVERSE (las cinco notas de abrir una parcela) hecho marcha, con tambor y fanfarria.
do
	local march = {
		{ "tambor", 0, 0, 0.8 }, { "tambor", 0, 0.36, 0.7 }, { "tambor", 0, 0.62, 0.8 }, { "tambor", -4, 0.95, 1 },
		{ "fanfarriaMayor", 0, 0.95, 0.8 }, { "destello", 0, 0.95, 0.7 }, { "campana", 7, 1.2, 0.4 }, { "campana", 12, 1.35, 0.4 },
	}
	for i, step in { { 0, 0 }, { 7, 0.18 }, { 4, 0.36 }, { 9, 0.62 }, { 12, 0.95 } } do
		table.insert(march, { "metal", step[1], step[2], 0.7 + i * 0.06 })
		table.insert(march, { "campana", step[1], step[2], 0.5 + i * 0.06 })
	end
	S.geoda_pose = { gap = 2, priority = 3, layers = score(march) }
end
local COMBAT = { ojos = 2, golpe = 2, estallido = 2.5, pose = 7 } -- s que baja la música en cada paso

------------------------------------------------------------------ LO QUE SE LLAMA
local session = 0
local upgrade = 0

local function motor(on: boolean)
	session += 1
	SoundController.setDrilling(on, 4, "geode")
	if on then
		local mine = session
		task.delay(MAX_SILENCE, function()
			if session == mine then
				GeodaSound.stop()
			end
		end)
	end
end

function GeodaSound.start(position: Vector3?)
	motor(true)
	SoundController.play("geoda_muerde", position)
end

-- Cada grieta pesa algo más que la anterior, siempre igual para el mismo número.
function GeodaSound.crack(index: number, position: Vector3?)
	local weight = math.clamp(index, 1, HEAVIEST) - 1
	motor(true)
	SoundController.play("geoda_grieta", position, 1.05 - weight * 0.03, 0.7 + weight * 0.06)
end

function GeodaSound.open(kind: string, robotId: string?, position: Vector3?)
	motor(false)
	SoundController.play("geoda_abre", position)
	local name = if kind == "trabajo" and robotId then Firmas.forRobot(robotId) else nil
	if not name then
		upgrade = upgrade % UPGRADES + 1
		name = "geoda_mejora_" .. upgrade
	end
	task.delay(0.12, SoundController.play, name) -- primero se rompe y luego canta
end

function GeodaSound.combat(step: string, position: Vector3?)
	local seconds = COMBAT[step]
	if not seconds then
		return
	end
	motor(false)
	if SoundController.play("geoda_" .. step, if step == "pose" then nil else position) then
		SoundController.duck(seconds, QUIET)
	end
end

function GeodaSound.stop()
	motor(false)
end

return GeodaSound
