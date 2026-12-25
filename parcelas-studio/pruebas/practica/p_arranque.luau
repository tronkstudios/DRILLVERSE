-- La línea de init.client con el interruptor puesto: sale el botón y se puede entrar y salir. Y el segundo cerrojo.
-- @con sala_comun.luau
PERSONAJE("AnimationConstraint", CFrame.new(10, 3, 20))
TALADRO(3)
PON(JUGADOR, "DevTouchCameraMode", Enum.DevTouchCameraMovementMode.UserChoice)
local gui = JUGADOR.PlayerGui
local Controllers = MODULES["client/Controllers/PracticaController"].Parent
local arranca = assert(loadstring("local Controllers = ... ; " .. ARRANQUES.cliente))
local pieza = PUERTA()
STUDIO = false
arranca(Controllers)
CORRE(7)
ES("fuera de Studio, a quien no es probador no le sale nada", gui:FindFirstChild("PracticaEntrada") == nil and #AVISOS == 0, AVISOS[#AVISOS])
ES("ni la puerta", workspace:FindFirstChild("PracticaPuerta") == nil)
pieza:Destroy()
CARGA("shared/Config/Practica").PROBADORES[JUGADOR.UserId] = true
arranca(Controllers)
CORRE(6.5)
ES("a un probador, sí", gui:FindFirstChild("PracticaEntrada") ~= nil, AVISOS[#AVISOS])
local Practicar = CARGA("client/Controllers/PracticaController")
arranca(Controllers)
CORRE(6.5)
local botones = 0
for _, g in gui:GetChildren() do if g.Name == "PracticaEntrada" then botones += 1 end end
ES("arrancar dos veces no duplica el botón", botones == 1, botones)
ES("se entra", Practicar.entra() and Practicar.dentro(), DICHO[#DICHO])
CORRE(1)
Practicar.sale()
CORRE(1)
ES("y se sale sin avisos", not Practicar.dentro() and #AVISOS == 0, AVISOS[#AVISOS])
RESUMEN()
