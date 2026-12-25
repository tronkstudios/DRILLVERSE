-- El móvil: los mandos en pantalla con dos dedos, el reparto y lo que cuestan los efectos, habilidad por habilidad.
-- @con sala_comun.luau
local V = Vector3.new
local Practica, Eventos = CARGA("shared/Config/Practica"), CARGA("shared/PracticaEventos")
local gui = JUGADOR.PlayerGui
UIS.TouchEnabled, UIS.PreferredInput = true, Enum.PreferredInput.Touch
PANTALLA = Vector2.new(705, 338)
local character, humanoid, root = PERSONAJE("AnimationConstraint", CFrame.new(10, 3, 20))
TALADRO(5)
PON(JUGADOR, "DevTouchCameraMode", Enum.DevTouchCameraMovementMode.UserChoice)
local VFX = CARGA("client/Combat/VFX")
VFX.start()
ES("el doble es un móvil", VFX.small == true)
local Practicar = CARGA("client/Controllers/PracticaController")
Practicar.start()
CORRE(5)
ES("mientras se espera a la puerta, sin botón", gui:FindFirstChild("PracticaEntrada") == nil)
CORRE(1.5)
local entrada = gui.PracticaEntrada:FindFirstChild("Practicar", true)
ES("hay botón de entrar", entrada ~= nil)
entrada.Activated:Fire()
ES("se entra tocando", Practicar.dentro(), AVISOS[#AVISOS])
CORRE(1)
CENTRO = workspace.PracticaCombate.Suelo.Position + V(0, 1, 0)
local hud = gui.PracticaCombate
for _, d in hud:GetDescendants() do
	if d.Name == "Tecla" then ES("en táctil no hay teclas escritas", d.Visible == false) end
end
local acciones = hud.Mandos.Acciones
local function dedo() return { UserInputType = U.Touch, KeyCode = Enum.KeyCode.Unknown, Position = Vector3.zero } end
local sucesos = {}
for _, e in { "aviso", "golpe", "carga", "guardia", "parada", "esquiva", "recibe", "habilidad", "rival_cae" } do
	Eventos.conectar(e, function(info) sucesos[e] = (sucesos[e] or 0) + 1 sucesos[e .. "_ultimo"] = info end)
end
-- Guardia con un dedo, golpe con otro: sin soltar la guardia sale el barrido.
local a, b = dedo(), dedo()
acciones.Guardia.InputBegan:Fire(a)
CORRE(0.2)
ES("el dedo levanta la guardia", sucesos.guardia_ultimo and sucesos.guardia_ultimo.activa)
acciones.Golpe.InputBegan:Fire(b)
CORRE(0.1)
UIS.InputEnded:Fire(b, false)
CORRE(0.2)
ES("soltar el otro dedo no baja la guardia", sucesos.guardia_ultimo.activa)
UIS.InputEnded:Fire(a, true) -- fuera del botón, aunque la interfaz se lo quede
ES("soltarlo fuera del botón la baja", not sucesos.guardia_ultimo.activa)
-- Carga con el dedo quieto; soltar fuera también suelta.
local c = dedo()
acciones.Golpe.InputBegan:Fire(c)
CORRE(1.4)
ES("mantener el dedo carga", sucesos.carga_ultimo and sucesos.carga_ultimo.fase == "lista")
UIS.InputEnded:Fire(c, false)
CORRE(0.2)
ES("y al soltar, perfora", sucesos.carga_ultimo.fase == "suelta")
-- Se pierde el foco con la guardia puesta.
acciones.Guardia.InputBegan:Fire(a)
CORRE(0.5)
ES("guardia otra vez", sucesos.guardia_ultimo.activa)
UIS.WindowFocusReleased:Fire()
ES("al perder el foco se suelta todo", not sucesos.guardia_ultimo.activa)
UIS.InputEnded:Fire(a, false)

-- Coste: cada habilidad, con golpes y esquivas encima, medio minuto.
local tu = nil
for _, quieto in { false, true } do
	JUGADOR:SetAttribute("ReducedMotion", quieto or nil)
	-- La primera vuelta, sin habilidad: el coste de luchar.
	for _, id in { "nada", "Quake", "Charge", "Whirl", "Chain", "Laser", "Giga" } do
		local antes = 0
		CORRE(3)
		local base = CONEXIONES
		local pico, cables = PICO(function()
			for i = 1, 14 do
				Practicar.habilidad(id)
				for _, name in { if id == "nada" then "Golpe" else "Especial", "Golpe", "Golpe", "Golpe", "Esquiva" } do
					local d = dedo()
					acciones[name].InputBegan:Fire(d)
					CORRE(0.06)
					UIS.InputEnded:Fire(d, false)
					CORRE(0.38)
				end
			end
		end)
		print(string.format("%s%-7s piezas %3d  conexiones +%d", if quieto then "reducido " else "", id, pico, cables - base))
		ES(id .. ": piezas en móvil", pico <= (if id == "nada" then Practica.TOPE.movil else 65), pico)
	end
end
Practicar.sale()
CORRE(1)
RESUMEN()
