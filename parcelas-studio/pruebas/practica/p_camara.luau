-- @con sala_comun.luau
-- La cámara al entrar, dentro y al volver, con el FirstView de verdad (que la recoloca a tu espalda tras cada salto):
-- se entra sin girarla, se vuelve con el encuadre de antes desde el primer fotograma y, con «reducir movimiento», no se
-- mueve sola nunca. Datos de josemi, 25-12: 150,5° al volver y 66,97° en 2,4 s con movimiento reducido.
local V, K = Vector3.new, Enum.KeyCode
local Practica = CARGA("shared/Config/Practica")
PON(JUGADOR, "DevTouchCameraMode", Enum.DevTouchCameraMovementMode.UserChoice)
JUGADOR.CameraMinZoomDistance, JUGADOR.CameraMaxZoomDistance = 0.5, 60
local character, humanoid, root = PERSONAJE("Motor6D", CFrame.new(10, 3, 20) * CFrame.Angles(0, 2, 0))
TALADRO(3)
local camera, UIS, GuiService = workspace.CurrentCamera, game:GetService("UserInputService"), game:GetService("GuiService")
CARGA("client/Controllers/FirstView").start()
local Practicar = CARGA("client/Controllers/PracticaController")
Practicar.start()
CORRE(0.3)
local function giro(a, b) return math.deg(math.acos(math.clamp(a.LookVector:Dot(b.LookVector), -1, 1))) end
local function lejos() return (camera.CFrame.Position - camera.Focus.Position).Magnitude end
local function pon(yaw, pitch, zoom)
	ZOOM = zoom
	camera.CFrame = CFrame.fromOrientation(math.rad(pitch), math.rad(yaw), 0) + camera.CFrame.Position
	CORRE(1)
end
local function rival()
	for _, m in workspace.PracticaCombate:GetChildren() do if m:IsA("Model") then return m end end
end
local function desvio()
	local d = rival():GetPivot().Position - camera.CFrame.Position
	local a, b = V(d.X, 0, d.Z).Unit, V(camera.CFrame.LookVector.X, 0, camera.CFrame.LookVector.Z).Unit
	return math.deg(math.acos(math.clamp(a:Dot(b), -1, 1)))
end
local function rumbo(cf) local l = cf.LookVector return V(l.X, 0, l.Z).Unit end

------------------------------------------------------------------ VOLVER A LO DE ANTES
for i, caso in { { 0, -15, 12.5 }, { 137, -40, 25 }, { -95, 10, 6 }, { 180, -5, 40 }, { 60, 0, 0.5 } } do
	local n = "encuadre " .. i
	pon(caso[1], caso[2], caso[3])
	local antes, distancia = camera.CFrame, lejos()
	ES(n .. ": se entra", Practicar.entra(), DICHO[#DICHO])
	CENTRO = workspace.PracticaCombate.Suelo.Position + V(0, 1, 0)
	-- Desde el primer fotograma, el rival delante y sin haber girado.
	local peor, giros = 0, 0
	CORRE(0.3, nil, function() peor = math.max(peor, desvio()) giros = math.max(giros, math.deg(math.acos(math.clamp(rumbo(camera.CFrame):Dot(rumbo(antes)), -1, 1)))) end)
	ES(n .. ": el rival, delante desde el principio", peor < 3, peor)
	ES(n .. ": sin girar la cámara", giros < 0.1, giros)
	CORRE(0.3)
	ES(n .. ": a buena distancia y mirando algo hacia abajo", lejos() >= Practica.CAMARA.zoom - 0.1 and camera.CFrame.LookVector.Y < -0.25, lejos())
	-- La mueves tú, y también gira ella siguiendo al rival.
	camera.CFrame = CFrame.fromOrientation(math.rad(-50), math.rad(caso[1] + 140), 0) + camera.CFrame.Position
	ZOOM = 33
	UIS.TouchMoved:Fire({}, false)
	CORRE(3)
	ES(n .. ": dentro había girado", giro(camera.CFrame, antes) > 5)
	Practicar.sale()
	local salto, zoom, sitio = 0, 0, 0
	CORRE(1, nil, function()
		salto, zoom = math.max(salto, giro(camera.CFrame, antes)), math.max(zoom, math.abs(lejos() - distancia))
		sitio = math.max(sitio, (camera.CFrame.Position - antes.Position).Magnitude)
	end)
	ES(n .. ": al volver, el mismo giro en cada fotograma", salto < 0.1, salto)
	ES(n .. ": y la misma distancia", zoom < 0.1, zoom)
	ES(n .. ": y el mismo sitio", sitio < 0.3, sitio)
	ES(n .. ": con tus límites de zoom", JUGADOR.CameraMinZoomDistance == 0.5 and JUGADOR.CameraMaxZoomDistance == 60)
	ES(n .. ": la cámara vuelve a ser la normal", camera.CameraType == Enum.CameraType.Custom and JUGADOR.DevTouchCameraMode == Enum.DevTouchCameraMovementMode.UserChoice)
end
-- Entrar y salir sin dar tiempo a nada.
pon(33, -12, 14)
local antes = camera.CFrame
for _ = 1, 4 do
	Practicar.entra()
	CORRE(0.02)
	Practicar.sale()
	CORRE(0.02)
end
CORRE(0.5)
ES("entrar y salir a toda prisa deja la cámara igual", giro(camera.CFrame, antes) < 0.1 and math.abs(lejos() - 14) < 0.1 and camera.CameraType == Enum.CameraType.Custom, giro(camera.CFrame, antes))
ES("y los límites", JUGADOR.CameraMinZoomDistance == 0.5 and JUGADOR.CameraMaxZoomDistance == 60, JUGADOR.CameraMinZoomDistance)

------------------------------------------------------------------ REDUCIR MOVIMIENTO
local FORMAS = {
	{ "atributo ReducedMotion", function(on) JUGADOR:SetAttribute("ReducedMotion", on or nil) end },
	{ "atributo ReducirMovimiento", function(on) JUGADOR:SetAttribute("ReducirMovimiento", on or nil) end },
	{ "ajuste de Roblox", function(on) GuiService.ReducedMotionEnabled = on end },
}
for _, f in FORMAS do
	f[2](true)
	pon(-70, 4, 9)
	antes = camera.CFrame
	Practicar.entra()
	CENTRO = workspace.PracticaCombate.Suelo.Position + V(0, 1, 0)
	local gira, zoom = 0, 0
	local function mira() gira, zoom = math.max(gira, giro(camera.CFrame, antes)), math.max(zoom, math.abs(lejos() - 9)) end
	CORRE(0.5, nil, mira)
	ES(f[1] .. ": al entrar no gira ni se acerca", gira < 0.05 and zoom < 0.05, gira .. " y " .. zoom)
	-- El rival se va a un lado: antes, la ayuda giraba 66,97° en 2,4 s.
	character:PivotTo(CFrame.new(CENTRO + V(14, 3, 14)))
	CORRE(2.4, nil, mira)
	TECLA(K.F, true) CORRE(1.6, nil, mira) TECLA(K.F, false)
	CORRE(3, nil, mira)
	ES(f[1] .. ": dentro, tampoco", gira < 0.05 and zoom < 0.05, gira .. " y " .. zoom)
	-- Se quita a mitad: vuelve la ayuda. Se pone: se para en el acto.
	f[2](false)
	character:PivotTo(CFrame.new(CENTRO + V(-12, 3, 12))) -- a menos de 40 studs: más lejos, FirstView lo toma por un viaje
	local desde = camera.CFrame
	CORRE(2.4)
	local ayudo = giro(camera.CFrame, desde)
	f[2](true)
	desde = camera.CFrame
	character:PivotTo(CFrame.new(CENTRO + V(12, 3, -12)))
	CORRE(2.4)
	ES(f[1] .. ": manda el ajuste de cada momento", ayudo > 5 and giro(camera.CFrame, desde) < 0.05, ayudo .. " y " .. giro(camera.CFrame, desde))
	Practicar.sale()
	CORRE(0.5)
	ES(f[1] .. ": y vuelves a lo de antes", giro(camera.CFrame, antes) < 0.1 and math.abs(lejos() - 9) < 0.1, giro(camera.CFrame, antes))
	f[2](false)
end

------------------------------------------------------------------ IRSE POR OTRO LADO
pon(20, -15, 14)
Practicar.entra()
CORRE(1)
character:PivotTo(CFrame.new(150, 3, 150))
CORRE(0.6)
ES("si te llevan a otro sitio, la cámara queda libre", not Practicar.dentro() and camera.CameraType == Enum.CameraType.Custom and JUGADOR.CameraMinZoomDistance == 0.5 and JUGADOR.CameraMaxZoomDistance == 60)
ES("y contigo", (camera.Focus.Position - root.Position).Magnitude < 3)
ES("sin avisos", #AVISOS == 0, AVISOS[1])
RESUMEN()
