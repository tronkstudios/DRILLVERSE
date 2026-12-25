-- Con mando (Xbox y PlayStation): entrar dejando pulsado el stick derecho, todos los botones, letreros y la cámara.
-- @con sala_comun.luau
local V, K = Vector3.new, Enum.KeyCode
local Practica, Eventos = CARGA("shared/Config/Practica"), CARGA("shared/PracticaEventos")
local gui = JUGADOR.PlayerGui
UIS.PreferredInput, UIS.GamepadEnabled = Enum.PreferredInput.Gamepad, true
PANTALLA = Vector2.new(1920, 1080)
local character, humanoid, root = PERSONAJE("Motor6D", CFrame.new(10, 3, 20))
TALADRO(3)
PON(JUGADOR, "DevTouchCameraMode", Enum.DevTouchCameraMovementMode.UserChoice)
local Practicar = CARGA("client/Controllers/PracticaController")
Practicar.start()
CORRE(6.5)
local letrero = gui.PracticaEntrada:FindFirstChild("Tecla", true)
ES("sin puerta, el botón dice cómo se entra con mando", letrero.Visible and letrero.Text == "MANTÉN RS", letrero.Text)
local function boton(code, down)
	PULSADOS[code] = down
	TECLA(code, down)
end
boton(K.ButtonL3, true) CORRE(1)
ES("el stick izquierdo no entra (es el del meca)", not Practicar.dentro())
boton(K.ButtonL3, false)
boton(K.ButtonR3, true) CORRE(0.3) boton(K.ButtonR3, false) CORRE(1)
ES("un toque al derecho, tampoco", not Practicar.dentro())
boton(K.ButtonR3, true) CORRE(0.4) boton(K.ButtonR3, false) CORRE(0.1) boton(K.ButtonR3, true) CORRE(0.4)
ES("dos toques seguidos no cuentan como uno largo", not Practicar.dentro())
CORRE(0.4)
ES("dejarlo pulsado, sí", Practicar.dentro(), AVISOS[#AVISOS])
boton(K.ButtonR3, false)
CORRE(1)
CENTRO = workspace.PracticaCombate.Suelo.Position + V(0, 1, 0)
local hud = gui.PracticaCombate
ES("al entrar no se salta el primer paso", hud.Paso.Visible and hud.Paso.Titulo.Text == Practica.PASOS[1].titulo, hud.Paso.Titulo.Text)
local function letrero(name) return hud:FindFirstChild(name, true).Tecla.Text end
ES("salir lleva la flecha", letrero("salir") == "↓", letrero("salir"))
ES("el rival, la flecha", letrero("rival") == "→" and letrero("ritmo") == "↑")
local texto = hud.Paso.Texto.Text
print("Xbox:", texto, "| golpe", hud.Mandos.Acciones.Golpe.Tecla.Signo.Text, "| guardia", hud.Mandos.Acciones.Guardia.Tecla.Signo.Text, "| esquiva", hud.Mandos.Acciones.Esquiva.Tecla.Signo.Text)
ES("el paso nombra el botón", string.find(texto, "X", 1, true) ~= nil, texto)
local sucesos = {}
for _, e in { "golpe", "carga", "guardia", "esquiva", "habilidad", "recibe" } do
	Eventos.conectar(e, function(info) sucesos[e] = (sucesos[e] or 0) + 1 sucesos[e .. "_ultimo"] = info end)
end
humanoid.MoveDirection = V(0, 0, -1)
CORRE(0.5)
humanoid.MoveDirection = Vector3.zero
boton(K.ButtonR2, true) CORRE(0.05) boton(K.ButtonR2, false) CORRE(0.5)
ES("R2 pega", (sucesos.golpe or 0) == 1, sucesos.golpe)
boton(K.ButtonX, true) CORRE(1.6)
ES("mantener X carga", sucesos.carga_ultimo and sucesos.carga_ultimo.fase == "lista")
boton(K.ButtonB, true) CORRE(0.05) boton(K.ButtonB, false)
ES("esquivar corta la carga", sucesos.carga_ultimo.fase == "cancela" and sucesos.esquiva == 1, sucesos.carga_ultimo.fase)
CORRE(0.7)
ES("si sigues pulsando, vuelve a cargar", sucesos.carga_ultimo.fase == "empieza", sucesos.carga_ultimo.fase)
boton(K.ButtonX, false) CORRE(0.8)
ES("y al soltar no queda nada a medias", sucesos.carga_ultimo.fase ~= "empieza", sucesos.carga_ultimo.fase)
boton(K.ButtonL2, true) CORRE(0.1)
ES("L2 levanta la guardia", sucesos.guardia_ultimo and sucesos.guardia_ultimo.activa)
boton(K.ButtonL2, false)
ES("y al soltarlo baja", not sucesos.guardia_ultimo.activa)
CORRE(0.5)
boton(K.ButtonY, true) CORRE(0.05) boton(K.ButtonY, false) CORRE(0.5)
ES("Y lanza la habilidad", sucesos.habilidad == 1)
local function texto_de(name) local t for _, d in hud[name]:GetDescendants() do if d:IsA("TextLabel") and d.Name ~= "Tecla" and d.Text ~= "" then t = d.Text end end return t end
local antes = texto_de("rival")
boton(K.DPadRight, true) boton(K.DPadRight, false)
ES("la flecha derecha cambia el ataque del rival", texto_de("rival") ~= antes, texto_de("rival"))
antes = texto_de("ritmo")
boton(K.DPadUp, true) boton(K.DPadUp, false)
ES("la flecha arriba cambia el ritmo", texto_de("ritmo") ~= antes, texto_de("ritmo"))
boton(K.ButtonL3, true) boton(K.ButtonL3, false)
ES("L3 salta los pasos", not hud.Paso.Visible)
-- PlayStation: mismos botones, otros nombres.
PLAYSTATION = true
UIS.PreferredInput = Enum.PreferredInput.KeyboardAndMouse
CORRE(0.2)
ES("al coger el teclado cambian solos", letrero("salir") == "P" and hud.Mandos.Acciones.Guardia.Tecla.Signo.Text == "C", letrero("salir"))
UIS.PreferredInput = Enum.PreferredInput.Gamepad
CORRE(0.2)
print("PlayStation: golpe", hud.Mandos.Acciones.Golpe.Tecla.Signo.Text, "| guardia", hud.Mandos.Acciones.Guardia.Tecla.Signo.Text, "| esquiva", hud.Mandos.Acciones.Esquiva.Tecla.Signo.Text, "| habilidad", hud.Mandos.Acciones.Especial.Tecla.Signo.Text)
ES("en PlayStation, sus símbolos", hud.Mandos.Acciones.Golpe.Tecla.Signo.Text ~= "X")
-- La cámara: el rival acaba dentro de cuadro sin tocarla, y no se mueve si la mueves tú.
local function desvio()
	local rival for _, m in workspace.PracticaCombate:GetChildren() do if m:IsA("Model") then rival = m end end
	local look, to = workspace.CurrentCamera.CFrame.LookVector * V(1, 0, 1), (rival:GetPivot().Position - workspace.CurrentCamera.CFrame.Position) * V(1, 0, 1)
	return math.deg(math.acos(math.clamp(look.Unit:Dot(to.Unit), -1, 1)))
end
local mayor = 0
CORRE(20, nil, function() mayor = math.max(mayor, desvio()) end)
print(string.format("rival fuera del centro: %.0f grados como mucho en 20 s quieto", mayor))
ES("el rival no se sale de cuadro", desvio() < 40, desvio())
-- Se desconecta el mando con la guardia puesta.
boton(K.ButtonL2, true) CORRE(0.3)
UIS.GamepadDisconnected:Fire(U.Gamepad1)
ES("si se apaga el mando, se suelta la guardia", not sucesos.guardia_ultimo.activa)
boton(K.DPadDown, true)
ES("la flecha abajo sale", not Practicar.dentro())
CORRE(1)
ES("sin avisos", #AVISOS == 0, AVISOS[1])
RESUMEN()
