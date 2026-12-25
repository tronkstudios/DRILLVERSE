-- @con sala_comun.luau
-- Un LocalScript no puede escribir cualquier propiedad, y la simulación no lo notaba: en el punto 16 la sala no abría por
-- Player.DevTouchCameraMode. Los dobles dan ahora el error de Studio, y aquí se recorre la sala entera, con cada modo de
-- cámara que pueda haber elegido el jugador: ni un error, y el modo sigue siendo el suyo.
local V, K = Vector3.new, Enum.KeyCode
local function falla(fn) local ok, err = pcall(fn) return not ok and tostring(err) or nil end
local e = falla(function() JUGADOR.DevTouchCameraMode = Enum.DevTouchCameraMovementMode.Classic end)
ES("el doble prohíbe escribir DevTouchCameraMode, como Studio", e ~= nil and string.find(e, "cannot set 'DevTouchCameraMode' (lacking capability RobloxScript)", 1, true) ~= nil, e)
ES("y las heredadas: Model.Scale", falla(function() Instance.new("Model").Scale = 2 end) ~= nil)
ES("pero no las que sí se pueden", falla(function() JUGADOR.CameraMinZoomDistance = 3 JUGADOR.CameraMinZoomDistance = 0.5 Instance.new("UIScale").Scale = 2 end) == nil, falla(function() Instance.new("UIScale").Scale = 2 end))
local character, humanoid, root = PERSONAJE("Motor6D", CFrame.new(10, 3, 20))
TALADRO(3)
CARGA("client/Controllers/FirstView").start()
local Practicar = CARGA("client/Controllers/PracticaController")
Practicar.start()
PUERTA()
CORRE(0.3)
local salir = game:GetService("ReplicatedStorage").DrillverseControles.PracticaCombate
for _, modo in { "UserChoice", "Classic", "Follow", "Orbital" } do
	for _, movil in { false, true } do
		local n = modo .. (if movil then ", móvil" else ", ordenador")
		PON(JUGADOR, "DevTouchCameraMode", Enum.DevTouchCameraMovementMode[modo])
		PON(game:GetService("UserInputService"), "TouchEnabled", movil)
		local avisos = #AVISOS
		workspace.PracticaPuerta.Accion.PracticaEntrar.Triggered:Fire(JUGADOR)
		ES(n .. ": se entra", Practicar.dentro(), DICHO[#DICHO])
		CORRE(1)
		for _, key in { K.F, K.C, K.Q, K.R, K.T, K.V } do TOCA(key, 0.2) CORRE(0.3) end
		TECLA(K.F, true) CORRE(1.6) TECLA(K.F, false)
		CORRE(2)
		ES(n .. ": dentro sigue siendo tu modo", JUGADOR.DevTouchCameraMode == Enum.DevTouchCameraMovementMode[modo])
		salir.Pressed:Fire()
		CORRE(0.6)
		ES(n .. ": se sale sin un solo error", not Practicar.dentro() and #AVISOS == avisos, AVISOS[#AVISOS])
		ES(n .. ": y sigue siendo tu modo", JUGADOR.DevTouchCameraMode == Enum.DevTouchCameraMovementMode[modo])
	end
end
RESUMEN()
