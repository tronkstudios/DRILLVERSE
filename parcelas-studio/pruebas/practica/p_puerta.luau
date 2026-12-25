-- @con sala_comun.luau
-- La entrada en el mapa: una pieza con la etiqueta «PracticaEntrada» y nada más. Con ratón, táctil y mando se entra por
-- la misma acción, y se vuelve al mismo sitio. La pieza puede llegar tarde, irse (mapa a trozos) y volver.
local V, K = Vector3.new, Enum.KeyCode
local Practica = CARGA("shared/Config/Practica")
local gui = JUGADOR.PlayerGui
PON(JUGADOR, "DevTouchCameraMode", Enum.DevTouchCameraMovementMode.UserChoice)
local character, humanoid, root = PERSONAJE("Motor6D", CFrame.new(10, 3, 20))
-- El avatar es el del jugador: ni se cambia ni se le quita nada.
local ropa = Instance.new("Shirt")
ropa.Parent = character
local gorro = Instance.new("Accessory")
gorro.Parent = character
TALADRO(3)
local function avatar()
	local t = {}
	for _, o in character:GetDescendants() do t[o] = o.Parent end
	return t
end
local function puertas()
	local n, una = 0, nil
	for _, o in workspace:GetChildren() do if o.Name == "PracticaPuerta" then n += 1 una = o end end
	return n, una
end
local Practicar = CARGA("client/Controllers/PracticaController")
Practicar.start()
CORRE(6.5)
ES("sin pieza en el mapa, ninguna puerta y el botón de reserva", puertas() == 0 and gui:FindFirstChild("PracticaEntrada") ~= nil)

------------------------------------------------------------------ LA PIEZA
local pieza = PUERTA()
CORRE(0.1)
local n, puerta = puertas()
ES("al llegar la pieza sale la puerta", n == 1, n)
ES("y se va el botón de la pantalla", gui:FindFirstChild("PracticaEntrada") == nil)
local accion = puerta.Accion.PracticaEntrar
ES("la acción se lee", accion.ActionText == "Entrar" and accion.ObjectText == "Sala de práctica", accion.ActionText)
ES("con teclado, E", accion.KeyboardKeyCode == K.E)
ES("con mando, X o cuadrado", accion.GamepadKeyCode == K.ButtonX)
ES("con ratón y táctil, en el propio aviso", accion.ClickablePrompt == true)
ES("sin mantener ni línea de visión", accion.HoldDuration == 0 and accion.RequiresLineOfSight == false)
local piezas, rotulos, choca = 0, 0, 0
for _, o in puerta:GetDescendants() do
	if o:IsA("BasePart") then
		piezas += 1
		if o.CanCollide then choca += 1 end
		ES("anclada, sin sombra y sin estorbar al picar: " .. o.Name, o.Anchored and not o.CastShadow and not o.CanQuery and not o.CanTouch)
	elseif o:IsA("TextLabel") and o.Text == "SALA DE PRÁCTICA" then
		rotulos += 1
	end
end
ES("doce piezas como mucho", piezas <= 12, piezas)
ES("solo chocan las dos columnas", choca == 2, choca)
ES("se lee por las dos caras", rotulos == 2, rotulos)
-- De pie en el suelo, mirando hacia quien llega, y se pasa por debajo.
local bajo, cartel = math.huge, puerta.Cartel
for _, o in puerta:GetChildren() do if o.Name == "Columna" then bajo = math.min(bajo, o.Position.Y - o.Size.X / 2) end end
ES("las columnas salen del suelo", bajo >= 0 and bajo < 1, bajo)
ES("el cartel mira hacia quien llega", cartel.CFrame.LookVector:Dot(pieza.CFrame.LookVector) > 0.99)
ES("cabes por debajo", cartel.Position.Y - 1.5 > 6.5, cartel.Position.Y)
ES("a la distancia de la acción estás delante", (root.Position - puerta.Accion.Position).Magnitude < accion.MaxActivationDistance, (root.Position - puerta.Accion.Position).Magnitude)

------------------------------------------------------------------ ENTRAR Y SALIR, CON CADA APARATO
local antes = avatar()
for _, modo in { { "raton y teclado", Enum.PreferredInput.KeyboardAndMouse, "P" }, { "tactil", Enum.PreferredInput.Touch, nil }, { "mando", Enum.PreferredInput.Gamepad, "↓" } } do
	local nombre = modo[1]
	UIS.PreferredInput = modo[2]
	local sitio = root.Position
	accion.Triggered:Fire({ Name = "Otro" })
	ES(nombre .. ": si la pulsa otro, tú no entras", not Practicar.dentro())
	accion.Triggered:Fire(JUGADOR)
	ES(nombre .. ": se entra", Practicar.dentro(), DICHO[#DICHO])
	CORRE(0.8)
	local salir = gui.PracticaCombate.salir
	ES(nombre .. ": SALIR está a la vista", salir.Visible and salir.Position.X.Offset <= 12 and salir.Position.Y.Offset <= 12 and salir.Size.Y.Offset >= 44)
	ES(nombre .. ": y dice su tecla", if modo[3] then salir.Tecla.Visible and salir.Tecla.Text == modo[3] else not salir.Tecla.Visible, salir.Tecla.Text)
	ES(nombre .. ": con tu avatar", JUGADOR.Character == character and character.Parent == workspace)
	if modo[3] == "↓" then TECLA(K.DPadDown, true) else salir.Activated:Fire() end
	ES(nombre .. ": se sale", not Practicar.dentro())
	CORRE(0.6)
	ES(nombre .. ": y vuelves a la puerta", (root.Position - sitio).Magnitude < 1, (root.Position - sitio).Magnitude)
	ES(nombre .. ": la puerta sigue ahí", puertas() == 1)
end
local distinto = 0
for o, padre in antes do if o.Parent ~= padre then distinto += 1 end end
for o in avatar() do if not antes[o] then distinto += 1 end end
ES("tu avatar, tal como estaba", distinto == 0, distinto)
-- Desde un meca, se explica en vez de no hacer nada.
JUGADOR:SetAttribute("ConMecha", true)
accion.Triggered:Fire(JUGADOR)
ES("subido a un meca no se entra y se dice por qué", not Practicar.dentro() and DICHO[#DICHO] == "Baja antes de lo que estés montando", DICHO[#DICHO])
JUGADOR:SetAttribute("ConMecha", nil)

------------------------------------------------------------------ EL MAPA LLEGA A TROZOS
local cables = CONEXIONES
for i = 1, 5 do
	pieza:Destroy()
	ES("se va con el trozo de mapa " .. i, puertas() == 0)
	CORRE(0.1)
	pieza = PUERTA()
	ES("y vuelve " .. i, puertas() == 1)
	CORRE(0.1)
end
ES("sin acumular conexiones", CONEXIONES <= cables + 1, CONEXIONES - cables)
ES("ni vuelve el botón", gui:FindFirstChild("PracticaEntrada") == nil)
pieza:Destroy()
-- Una pieza que ya se ve: solo cartel y acción, sin pórtico encima.
local arco = Instance.new("Model")
arco.Name, arco.Parent = "Arco", workspace
arco:AddTag("PracticaEntrada")
CORRE(0.2)
ES("un modelo que aún no ha llegado espera", puertas() == 0)
for i, x in { -5, 5 } do
	local p = Instance.new("Part")
	p.Anchored, p.Size, p.CFrame, p.Parent = true, V(2, 12, 2), CFrame.new(10 + x, 6, 60), arco
end
CORRE(0.7)
n, puerta = puertas()
ES("y sale cuando llega", n == 1, n)
ES("sin pórtico sobre lo que ya hay", puerta:FindFirstChild("Columna") == nil and puerta.Accion:FindFirstChild("Cartel") ~= nil)
ES("en medio y en el suelo", (puerta.Accion.Position - V(10, 3.2, 60)).Magnitude < 0.1, tostring(puerta.Accion.Position))
ES("con alcance para lo ancha que es", puerta.Accion.PracticaEntrar.MaxActivationDistance >= 11)
arco:Destroy()
-- Un punto (Attachment) y una pieza tumbada también valen.
local base = Instance.new("Part")
base.Anchored, base.Transparency, base.Size, base.CFrame, base.Parent = true, 1, V(6, 1, 1), CFrame.new(0, 3, -40) * CFrame.Angles(0, 0, math.pi / 2), workspace
base:AddTag("PracticaEntrada")
n, puerta = puertas()
ES("una pieza tumbada: el suelo es su punto más bajo", n == 1 and math.abs(puerta.Accion.Position.Y - 3.2) < 0.05, puerta and puerta.Accion.Position.Y)
ES("y la puerta sale de pie", puerta.Cartel.CFrame.UpVector.Y > 0.99)
-- La pieza que pone Mapa en la plaza: 11 × 10 × 11, invisible, con la base en el suelo (y = 2), en (74, 54) y mirando
-- hacia (0, 60). También si la giran apuntando a un punto del suelo, que la deja 4° inclinada.
for _, y in { 7, 2 } do
	local pieza = Instance.new("Part")
	pieza.Name, pieza.Anchored, pieza.CanCollide, pieza.Transparency, pieza.Size = "PracticaEntrada", true, false, 1, V(11, 10, 11)
	pieza.CFrame = CFrame.lookAt(V(74, 7, 54), V(0, y, 60))
	pieza.Parent = workspace
	pieza:AddTag("PracticaEntrada")
	CORRE(0.1)
	local suya
	for _, c in workspace:GetChildren() do
		if c.Name == "PracticaPuerta" and (c.Accion.Position - V(74, 5.2, 54)).Magnitude < 1 then suya = c end
	end
	local n = "plaza, " .. (if y == 7 then "recta" else "inclinada")
	ES(n .. ": sale el pórtico entero", suya ~= nil and #suya:GetChildren() == 11, suya and #suya:GetChildren())
	local llega = V(-74, 0, 6).Unit
	local dentro, bajo, alto = true, math.huge, -math.huge
	for _, o in suya:GetChildren() do
		local r, s = o.CFrame, o.Size / 2
		local function medio(eje) return math.abs(r.RightVector:Dot(eje)) * s.X + math.abs(r.UpVector:Dot(eje)) * s.Y + math.abs(r.LookVector:Dot(eje)) * s.Z end
		local d = o.Position - V(74, 2, 54)
		local lado = llega:Cross(V(0, 1, 0))
		if o.Name ~= "Peana" then
			dentro = dentro and math.abs(d:Dot(lado)) + medio(lado) <= 5.51 and math.abs(d:Dot(llega)) + medio(llega) <= 5.51
			bajo = math.min(bajo, d.Y - medio(V(0, 1, 0)))
		end
		alto = math.max(alto, d.Y + medio(V(0, 1, 0)))
	end
	ES(n .. ": cabe en los 11 × 11 y en los 10 de alto", dentro and alto <= 10.02, alto)
	ES(n .. ": apoya en el suelo", bajo > -0.05 and bajo < 0.3, bajo)
	ES(n .. ": el cartel mira a quien llega y está recto", suya.Cartel.CFrame.LookVector:Dot(llega) > 0.999 and suya.Cartel.CFrame.UpVector.Y > 0.9999)
	ES(n .. ": el botón, en medio y a su alcance", (suya.Accion.Position - V(74, 5.2, 54)).Magnitude < 0.05 and suya.Accion.PracticaEntrar.MaxActivationDistance == 11.5, suya.Accion.PracticaEntrar.MaxActivationDistance)
	pieza:Destroy()
	CORRE(0.1)
	ES(n .. ": si se va la pieza, se va la puerta", not suya.Parent)
end
base:Destroy()
ES("sin avisos", #AVISOS == 0, AVISOS[1])
RESUMEN()
