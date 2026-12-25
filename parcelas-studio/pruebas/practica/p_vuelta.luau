-- @con sala_comun.luau
-- Cuándo se puede entrar y qué pasa si al volver aún no hay suelo (josemi, 25-12, 06:52): no se entra empujando el
-- carro ni viajando, por ninguna de las entradas; hasta pisar el suelo no se vuelve a entrar; y si cambias de destino, te suelta.
local V, K = Vector3.new, Enum.KeyCode
local gui = JUGADOR.PlayerGui
PON(JUGADOR, "DevTouchCameraMode", Enum.DevTouchCameraMovementMode.UserChoice)
local character, humanoid, root = PERSONAJE("Motor6D", CFrame.new(10, 3, 20))
TALADRO(3)
local Practicar = CARGA("client/Controllers/PracticaController")
Practicar.start()
CORRE(6.5)
local boton = gui.PracticaEntrada:FindFirstChild("Practicar", true)
local tecla = game:GetService("ReplicatedStorage").DrillverseControles.PracticaCombate
local ENTRADAS = {
	{ "botón", function() boton.Activated:Fire() end },
	{ "P", function() tecla.Pressed:Fire() end },
	{ "R3", function() PULSADOS[K.ButtonR3] = true TECLA(K.ButtonR3, true) CORRE(0.8) PULSADOS[K.ButtonR3] = nil TECLA(K.ButtonR3, false) end },
	{ "atributo", function() JUGADOR:SetAttribute("PracticaCombate", true) end },
	{ "puerta", function() workspace.PracticaPuerta.Accion.PracticaEntrar.Triggered:Fire(JUGADOR) end },
}
local MOTIVOS = {
	{ "empujando el carro", function(on) character:SetAttribute("Riding", on or nil) end, "Baja antes de lo que estés montando" },
	{ "en la vagoneta", function(on) character:SetAttribute("OnRails", on or nil) end, "Baja antes de lo que estés montando" },
	{ "sentado", function(on) humanoid.Sit = on end, "Baja antes de lo que estés montando" },
	{ "en el meca de mina", function(on) JUGADOR:SetAttribute("MecaMontado", if on then "Excavador" else nil) end, "Baja antes de lo que estés montando" },
	{ "en un meca", function(on) JUGADOR:SetAttribute("ConMecha", on or nil) end, "Baja antes de lo que estés montando" },
	{ "viajando", function(on) JUGADOR:SetAttribute("Viajando", if on then "Pradera" else nil) end, "Espera a llegar" },
	{ "en el aire", function(on) humanoid.FloorMaterial = if on then Enum.Material.Air else Enum.Material.Plastic end, "Primero, los pies en el suelo" },
}
for i, e in ENTRADAS do
	if i == 5 then PUERTA() CORRE(0.1) end
	for _, m in MOTIVOS do
		m[2](true)
		local antes, sitio = #DICHO, root.Position
		e[2]()
		CORRE(0.1)
		ES(e[1] .. ", " .. m[1] .. ": no se entra", not Practicar.dentro() and (root.Position - sitio).Magnitude < 0.5)
		ES(e[1] .. ", " .. m[1] .. ": y se dice por qué", #DICHO == antes + 1 and DICHO[#DICHO] == m[3], DICHO[#DICHO])
		m[2](false)
		if Practicar.dentro() then Practicar.sale() CORRE(0.3) end
	end
	e[2]()
	CORRE(0.1)
	ES(e[1] .. ": sin nada de eso, sí", Practicar.dentro(), DICHO[#DICHO])
	Practicar.sale()
	CORRE(0.3)
end

------------------------------------------------------------------ VOLVER SIN SUELO
local suelo = workspace.Tierra
MAPA_CARGADO = function() return suelo.Parent ~= nil end
local origen = root.Position
local GRAVEDAD = FISICA
FISICA = function(dt) -- sin nada debajo, te caes
	GRAVEDAD(dt)
	if not workspace:FindFirstChild("PracticaCombate") and not suelo.Parent then
		root.CFrame -= V(0, 0.6, 0)
	end
end
local function sale()
	assert(Practicar.entra(), DICHO[#DICHO])
	CORRE(0.5)
	suelo.Parent = nil
	Practicar.sale()
	CORRE(0.3)
end
sale()
ES("sin suelo, te sujeta donde estabas", (root.Position - origen).Magnitude < 1, (root.Position - origen).Magnitude)
local fuera = 0
for _ = 1, 20 do
	for _, e in { ENTRADAS[2], ENTRADAS[4], ENTRADAS[5] } do e[2]() if Practicar.dentro() then fuera += 1 end end
	CORRE(0.05)
end
ES("mientras tanto no se puede volver a entrar", fuera == 0 and (root.Position - origen).Magnitude < 1, fuera)
ES("y se dice", DICHO[#DICHO] == "Primero, los pies en el suelo", DICHO[#DICHO])
suelo.Parent = workspace
CORRE(0.1)
ES("con suelo, sí se entra y ya nada tira de ti", Practicar.entra())
CORRE(1)
ES("y sigues dentro", Practicar.dentro() and root.Position.Y > 300, root.Position.Y)
Practicar.sale()
CORRE(0.3)
-- Un viaje mientras te sujeta: gana el viaje, con el aviso del servidor o sin él.
for _, conAviso in { true, false } do
	sale()
	if conAviso then
		JUGADOR:SetAttribute("Viajando", "Setas")
		CORRE(0.05)
	end
	character:PivotTo(CFrame.new(60, 3, -80))
	local tirones = 0
	CORRE(1, nil, function() if (root.Position - origen).Magnitude < 40 then tirones += 1 end end)
	ES("si te llevan a otro sitio, te suelta (" .. (if conAviso then "viaje" else "salto") .. ")", tirones == 0, tirones)
	JUGADOR:SetAttribute("Viajando", nil)
	suelo.Parent = workspace
	character:PivotTo(CFrame.new(origen))
	CORRE(0.3)
	ES("y luego se puede entrar", Practicar.entra(), DICHO[#DICHO])
	Practicar.sale()
	CORRE(0.3)
end
-- Un tirón del móvil mientras carga el mapa (0,4 s en un fotograma, y te caes 16 studs) no es irse a otro sitio.
sale()
root.CFrame -= V(0, 16, 0)
PASO(0.4)
ES("un tirón al cargar no te suelta", (root.Position - origen).Magnitude < 1, (root.Position - origen).Magnitude)
suelo.Parent = workspace
CORRE(0.3)
-- Cuatro segundos como mucho.
sale()
CORRE(3.3)
ES("a los 3,6 s aún te sujeta", (root.Position - origen).Magnitude < 1)
CORRE(0.8)
ES("pasados cuatro, te suelta", (root.Position - origen).Magnitude > 3, (root.Position - origen).Magnitude)
suelo.Parent = workspace
character:PivotTo(CFrame.new(origen))
CORRE(0.2)

------------------------------------------------------------------ LO QUE NO ES SUELO NO TE SUELTA
-- (josemi, 25-12, 07:26) Una pieza que se puede señalar pero no choca, bajo la raíz, cortaba la sujeción. Y un suelo que
-- está más abajo del que pisabas (bajo un puente que aún no ha llegado), también.
local function suelta_con(n, props)
	sale()
	local falsa = Instance.new("Part")
	falsa.Anchored, falsa.Size = true, V(12, 0.4, 12)
	for k, v in props do falsa[k] = v end
	falsa.Parent = workspace
	CORRE(1)
	ES(n .. ": te sigue sujetando", (root.Position - origen).Magnitude < 1, (root.Position - origen).Magnitude)
	ENTRADAS[2][2]()
	ES(n .. ": y no se vuelve a entrar", not Practicar.dentro())
	suelo.Parent = workspace
	CORRE(0.1)
	falsa:Destroy()
	ES(n .. ": llega el suelo y se puede entrar", Practicar.entra(), DICHO[#DICHO])
	Practicar.sale()
	CORRE(0.3)
end
suelta_con("una pieza sin colisión bajo los pies", { CanCollide = false, CanQuery = true, Position = V(origen.X, 1.5, origen.Z) })
suelta_con("una zona invisible que te envuelve", { CanCollide = false, CanQuery = true, Transparency = 1, Size = V(20, 20, 20), Position = V(origen.X, 5, origen.Z) })
suelta_con("un suelo diez studs más abajo", { CanCollide = true, CanQuery = true, Position = V(origen.X, -10, origen.Z) })
-- Entraste subido a una roca y, mientras, la han picado: con el mapa cargado no te quedas colgado, bajas y ya está.
local roca = Instance.new("Part")
roca.Anchored, roca.Size, roca.Position, roca.Parent = true, V(6, 4, 6), V(origen.X, 2, origen.Z), workspace
character:PivotTo(CFrame.new(origen + V(0, 4, 0)))
CORRE(0.2)
assert(Practicar.entra(), DICHO[#DICHO])
CORRE(0.5)
roca:Destroy()
Practicar.sale()
CORRE(0.1)
character:PivotTo(CFrame.new(origen))
CORRE(0.2)
ES("si ya no está la roca que pisabas, no te deja colgado", (root.Position - origen).Magnitude < 0.5 and Practicar.entra(), (root.Position - origen).Magnitude)
Practicar.sale()
CORRE(0.3)
-- Un suelo que choca pero no se puede señalar sí es suelo.
sale()
suelo.CanQuery, suelo.Parent = false, workspace
CORRE(0.1)
ES("un suelo sin CanQuery también vale", Practicar.entra(), DICHO[#DICHO])
suelo.CanQuery = true
Practicar.sale()
CORRE(0.3)

------------------------------------------------------------------ EL VIAJE YA TE HA MOVIDO Y PULSAS SALIR
-- (josemi, 25-12, 07:26) Entre el traslado y el siguiente fotograma, P o SALIR devolvían al origen de la sala.
local LEJOS = V(104, 13, -192)
local function boton_salir()
	for _, o in gui.PracticaCombate:GetDescendants() do
		if o:IsA("GuiButton") and string.find(string.lower(o.Name), "salir") then return o end
	end
end
local SALIDAS = {
	{ "P", function() tecla.Pressed:Fire() end },
	{ "SALIR", function() boton_salir().Activated:Fire() end },
	{ "cruceta abajo", function() TECLA(K.DPadDown, true) TECLA(K.DPadDown, false) end },
}
local nuevo = Instance.new("Part")
nuevo.Name, nuevo.Anchored, nuevo.Size, nuevo.Position, nuevo.Parent = "TierraSetas", true, V(60, 2, 60), LEJOS - V(0, 4, 0), workspace
for _, viajando in { true, false } do
	for _, sal in SALIDAS do
		local n = sal[1] .. (if viajando then ", con el viaje en marcha" else ", ya acabado")
		-- Primero el traslado y, sin que pase un fotograma, la salida.
		assert(Practicar.entra(), DICHO[#DICHO])
		CORRE(0.6)
		if viajando then JUGADOR:SetAttribute("Viajando", "Setas") end
		character:PivotTo(CFrame.new(LEJOS))
		sal[2]()
		ES(n .. ": sales", not Practicar.dentro())
		local peor = (root.Position - LEJOS).Magnitude
		CORRE(1, nil, function() peor = math.max(peor, (root.Position - LEJOS).Magnitude) end)
		ES(n .. ": te quedas en el destino", peor < 1, peor)
		ES(n .. ": con tu cámara y tus límites", workspace.CurrentCamera.CameraType == Enum.CameraType.Custom and (workspace.CurrentCamera.Focus.Position - root.Position).Magnitude < 3, tostring(workspace.CurrentCamera.CameraType))
		JUGADOR:SetAttribute("Viajando", nil)
		character:PivotTo(CFrame.new(origen))
		CORRE(0.3)
		-- Al revés: se sale y luego llega el traslado.
		assert(Practicar.entra(), DICHO[#DICHO])
		CORRE(0.6)
		if viajando then JUGADOR:SetAttribute("Viajando", "Setas") end
		sal[2]()
		character:PivotTo(CFrame.new(LEJOS))
		CORRE(1)
		ES(n .. ": si sales antes del traslado, también", (root.Position - LEJOS).Magnitude < 1, (root.Position - LEJOS).Magnitude)
		JUGADOR:SetAttribute("Viajando", nil)
		character:PivotTo(CFrame.new(origen))
		CORRE(0.3)
	end
end

------------------------------------------------------------------ TE LLEVAN DE VIAJE ESTANDO DENTRO
Practicar.entra()
CORRE(1)
JUGADOR:SetAttribute("Viajando", "Pradera")
CORRE(0.1)
ES("un viaje te saca de la sala y te deja donde entraste", not Practicar.dentro() and (root.Position - origen).Magnitude < 1, (root.Position - origen).Magnitude)
character:PivotTo(CFrame.new(-90, 3, 40))
JUGADOR:SetAttribute("Viajando", nil)
CORRE(1)
ES("y llegas", (root.Position - V(-90, 3, 40)).Magnitude < 1)
ES("sin avisos", #AVISOS == 0, AVISOS[1])
RESUMEN()
