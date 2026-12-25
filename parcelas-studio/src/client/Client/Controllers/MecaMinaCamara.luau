-- CÁMARA DEL MECA DE MINA: corta, para que quepa en las cuevas, y sin saltos al subir, bajar o picar. No cambia el
-- campo de visión ni aparta el mando del jugador: solo el zoom permitido y un desplazamiento vertical suave.
local Players = game:GetService("Players")

local RockFeel = require(script.Parent.RockFeel)

local player = Players.LocalPlayer
local CERCA, LEJOS = 9, 30 -- studs de zoom
local BAJA = -1 -- studs: el foco queda a la altura del pecho del meca y se ven las rocas de delante
local ACOMODA = 0.5 -- segundos que tarda en acercarse si venía de más lejos
local TEMBLOR = 0.12 -- studs como mucho

local Camara = {}
local guardada: { min: number, max: number }?
local activa = false
local altura, resto, ultimaY = 0, 0, nil :: number?
local vigila = 0 -- hasta cuándo se amortigua el salto de altura de subir o bajar
local desde, empezo = LEJOS, 0
local temblor = 0
local movida = false

function Camara.entrar()
	if not guardada then
		guardada = { min = player.CameraMinZoomDistance, max = player.CameraMaxZoomDistance }
	end
	local camara = workspace.CurrentCamera
	desde = math.max((camara.CFrame.Position - camara.Focus.Position).Magnitude, LEJOS)
	empezo = os.clock()
	vigila = empezo + 1.5
	activa = true
	player.CameraMinZoomDistance = CERCA
end

function Camara.salir()
	activa = false
	vigila = os.clock() + 1.5
	temblor = 0
	if guardada then
		player.CameraMaxZoomDistance = guardada.max
		player.CameraMinZoomDistance = guardada.min
		guardada = nil
	end
end

function Camara.golpe(cuanto: number)
	if not RockFeel.reducedMotion() then
		temblor = math.min(math.max(temblor, cuanto), TEMBLOR)
	end
end

-- En cada fotograma, justo antes de que Roblox coloque la cámara.
function Camara.paso(dt: number, root: BasePart?, humanoid: Humanoid?)
	if not root or not humanoid then
		ultimaY = nil
		return
	end
	local ahora = os.clock()
	local y = root.Position.Y
	-- Al subir o bajar, el servidor cambia al personaje de altura de golpe: la cámara llega poco a poco.
	if ultimaY and ahora < vigila and math.abs(y - ultimaY) > 1.2 and math.abs(y - ultimaY) < 14 then
		resto += ultimaY - y
	end
	ultimaY = y
	resto *= math.exp(-dt * 6)
	altura += ((if activa then BAJA else 0) - altura) * (1 - math.exp(-dt * 5))
	temblor *= math.exp(-dt * 12)
	if activa then
		local parte = math.clamp((ahora - empezo) / ACOMODA, 0, 1)
		player.CameraMaxZoomDistance = desde + (LEJOS - desde) * parte * (2 - parte)
	end
	if activa or math.abs(altura) + math.abs(resto) > 0.02 then
		movida = true
		local tiembla = if temblor > 0.01 then math.noise(ahora * 14, 2.3) * 2 * temblor else 0
		humanoid.CameraOffset = Vector3.new(0, altura + resto + tiembla, 0)
	elseif movida then
		movida = false -- se deja como estaba: a pie la mueven otros
		altura, resto = 0, 0
		humanoid.CameraOffset = Vector3.zero
	end
end

return Camara
