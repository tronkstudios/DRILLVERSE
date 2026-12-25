-- Explicar cómo luchar: el letrero de cada golpe (Combat/AvisoAtaque) y la lección (LeccionCombate), con el código real.
os = setmetatable({ clock = function() return clock end }, { __index = os })
local V3 = getmetatable(Vector3.new())
V3.Dot = function(a, b) return a.X * b.X + a.Y * b.Y + a.Z * b.Z end
local DEVICE = "KeyboardAndMouse"
STUBS["client/Controllers/BujiaDialogue"] = function()
	return { device = function() return DEVICE end, format = function(text) return (text:gsub("[{}]", "")) end }
end
moduleFor("client/Controllers/BujiaDialogue")
services.RunService.RenderStepped = newSignal()
local COMPACT = false
STUBS["client/Controllers/HudLayout"] = function()
	return { compact = function() return COMPACT end, menuOpen = function() return false end, refresh = function() end }
end
local Combat = load("shared/Config/Combat")
local Ayuda = load("shared/Config/Ayuda")
local function look(position, dir)
	local cf = CFrame.new(position.X, position.Y, position.Z)
	rawset(cf, "LookVector", dir)
	return cf
end
local NORTH = Vector3.new(0, 0, -1)
local ZERO = Vector3.new(0, 0, 0)

print("Textos")
local missing = {}
for _, name in { "guardia", "esquiva", "aguanta", "suelta" } do
	for _, device in { "KeyboardAndMouse", "Touch", "Gamepad" } do
		local text = Ayuda.AVISO[name].texto[device]
		if type(text) ~= "string" or #text > 40 then table.insert(missing, name .. "/" .. device) end
	end
	if not ICON_NAMES[Ayuda.AVISO[name].icono] then table.insert(missing, Ayuda.AVISO[name].icono) end
end
for _, step in Ayuda.LUCHAR do
	for _, device in { "KeyboardAndMouse", "Touch", "Gamepad" } do
		local text = step.texto[device]
		if type(text) ~= "string" or select(2, text:gsub(" / ", "/"):gsub("%S+", "")) > 7 then table.insert(missing, step.id .. "/" .. device) end
	end
	if not ICON_NAMES[step.icono] then table.insert(missing, step.icono) end
end
check("textos cortos en ratón, dedo y mando, y dibujos que existen", #missing == 0 and ICON_NAMES.check == true, table.concat(missing, ", "))

print("Qué golpe va hacia ti (mismas cuentas que el servidor)")
local Aviso = load("client/Combat/AvisoAtaque")
local A = Combat.Attacks
local function hits(name, me, dir, size) return Aviso.llegada(A[name], name, 0, A[name].windup, size or 4.5, look(ZERO, dir or NORTH), me) end
check("estocada: cerca sí, lejos no", hits("Thrust", Vector3.new(0, 0, -6)) ~= nil and hits("Thrust", Vector3.new(0, 0, -20)) == nil)
check("estocada: llega al acabar de prepararse", math.abs(hits("Thrust", Vector3.new(0, 0, -6)) - (A.Thrust.windup + A.Thrust.strike / 2)) < 0.01)
check("pisotón: dentro del círculo sí, fuera no", hits("Slam", Vector3.new(8, 0, 0)) ~= nil and hits("Slam", Vector3.new(16, 0, 0)) == nil)
check("embestida: solo en su carril", hits("Charge", Vector3.new(1, 0, -25)) ~= nil and hits("Charge", Vector3.new(14, 0, -25)) == nil and hits("Charge", Vector3.new(0, 0, 25)) == nil)
check("embestida: más tarde cuanto más lejos", hits("Charge", Vector3.new(0, 0, -36)) > hits("Charge", Vector3.new(0, 0, -14)) + 0.3)
check("disparo: suma el vuelo de la broca", math.abs(hits("Shot", Vector3.new(0, 0, -30)) - (A.Shot.windup + A.Shot.strike * 0.3 + 0.5)) < 0.01, tostring(hits("Shot", Vector3.new(0, 0, -30))))
check("disparo: a un lado no avisa", hits("Shot", Vector3.new(15, 0, -30)) == nil)
check("ráfaga: el abanico avisa más ancho que un disparo", hits("Volley", Vector3.new(15, 0, -30)) ~= nil)
check("todos los ataques del juego tienen cuenta", (function()
	for name in A do
		-- El Topo se entierra y sale debajo: su círculo cuenta desde donde sale.
		if hits(name, Vector3.new(0, 0, if A[name].radius then -A[name].radius else -(A[name].minRange or 4) - 1)) == nil then return false end
	end
	return true
end)())

print("Letrero")
Aviso.start()
local folder = make("Folder")
folder.Name = "CombatEnemies"
folder.Parent = workspace
local function enemy(at, dir)
	local m = make("Model")
	m.GetPivot = function() return look(at, dir or NORTH) end
	m:SetAttribute("Size", 4.5)
	m:SetAttribute("State", "Chase")
	m.Parent = folder
	return m
end
local character = make("Model")
local head = make("Part")
head.Name = "Head"
head.Parent = character
local root = make("Part")
root.Name = "HumanoidRootPart"
root.Position = ZERO
root.Parent = character
local sign = playerGui:FindFirstChild("AvisoAtaque")
local body = sign:FindFirstChild("Cuerpo")
local plate = body:FindFirstChild("Placa")
local function see(blocking) return Aviso.mira(root, blocking or false) end
local function title() return plate:FindFirstChild("Titulo").Text end
local function key() return plate:FindFirstChild("Tecla") end
local function attack(m, name)
	m:SetAttribute("Attack", name)
	m:SetAttribute("WindupTime", A[name].windup)
	m:SetAttribute("State", "Windup")
end
local one = enemy(Vector3.new(0, 0, 6))
see()
check("sin golpe no hay letrero", sign.Enabled == false)
attack(one, "Thrust")
local threat = see()
check("estocada: ¡GUARDIA! en rojo y con su tecla", sign.Enabled and title() == "¡GUARDIA!" and key().Text == "Mantén C" and key().Visible, title() .. " · " .. key().Text)
check("sobre tu cabeza", sign.Adornee == head and threat and not threat.unblockable)
see(true)
check("ya cubierto: ¡AGUANTA!", title() == "¡AGUANTA!")
local ring = body:FindFirstChild("Aro")
services.RunService.RenderStepped:Fire(0.016)
local first = ring.Size.X.Offset
clock += 0.5
see()
services.RunService.RenderStepped:Fire(0.016)
check("el aro se cierra hasta el dibujo", first > 110 and ring.Size.X.Offset < first and ring.Size.X.Offset >= 60, first .. " -> " .. ring.Size.X.Offset)
one:SetAttribute("State", "Strike")
clock += 0.6
see()
check("pasado el golpe se va", sign.Enabled == false)
one:SetAttribute("State", "Chase")
see()
attack(one, "Slam")
see()
check("pisotón: ¡ESQUIVA! en naranja", title() == "¡ESQUIVA!" and key().Text == "Pulsa Q", title() .. " · " .. key().Text)
see(true)
check("cubierto ante un imparable: suelta y esquiva", key().Text == "Suelta C y pulsa Q", key().Text)
one:SetAttribute("State", "Stunned")
see()
check("si lo aturdes, el aviso se quita ya", sign.Enabled == false)
one:SetAttribute("State", "Chase")
see()

local two = enemy(Vector3.new(0, 0, 6))
attack(one, "Slam") -- 1,15 s
attack(two, "Jab") -- 0,45 s
see()
check("con dos a la vez, el más urgente", title() == "¡GUARDIA!")
clock += 0.62
two:SetAttribute("State", "Recover")
see()
check("y luego el otro", title() == "¡ESQUIVA!")
one:SetAttribute("State", "Chase")
two:SetAttribute("State", "Chase")
see()

root.Position = Vector3.new(0, 0, -30)
attack(one, "Shot")
see()
clock += A.Shot.windup + 0.1
one:SetAttribute("State", "Strike")
see()
one:SetAttribute("State", "Recover")
clock += 0.2
see()
check("la broca sigue volando: el aviso aguanta", sign.Enabled == true)
clock += 1
see()
check("y se quita cuando ya ha llegado", sign.Enabled == false)
one:SetAttribute("State", "Chase")
root.Position = ZERO
see()

Aviso.zona(ZERO, 20, 1)
see()
check("segunda onda del pisotón doble", sign.Enabled and title() == "¡ESQUIVA!")
clock += 1.1
see()
check("onda pasada: fuera", sign.Enabled == false)
Aviso.zona(Vector3.new(60, 0, 0), 20, 1)
see()
check("una onda lejana no avisa", sign.Enabled == false)
clock += 2

for _, device in { "Touch", "Gamepad" } do
	DEVICE = device
	attack(one, "Slam")
	see()
	check(device .. ": su propio texto", key().Text == Ayuda.AVISO.esquiva.texto[device]:gsub("[{}]", ""), key().Text)
	one:SetAttribute("State", "Chase")
	see()
end
DEVICE = "KeyboardAndMouse"
for _ = 1, 8 do Aviso.bien() end
attack(one, "Slam")
see()
check("quien ya sabe ve un letrero breve", key().Visible == false and title() == "¡ESQUIVA!")
Aviso.repasar()
see()
check("al practicar otra vez, entero", key().Visible == true)
one:SetAttribute("State", "Chase")
see()
COMPACT = true
attack(one, "Slam")
see()
check("móvil: breve y más pequeño, pegado a la cabeza", key().Visible == false and sign.StudsOffsetWorldSpace.Y == 1)
COMPACT = false
Aviso.mira(nil, false)
check("con una ventana abierta o en el menú, nada", sign.Enabled == false)
one.Parent, two.Parent = nil, nil

print("Lección")
local sent = {}
local remote = make("RemoteEvent")
remote.Name = "GuiaBujia"
remote.FireServer = function(_, action) table.insert(sent, action) end
remote.Parent = services.ReplicatedStorage
local host = newGui()
local mandos = make("Frame")
mandos.Name = "Mandos"
mandos.Size = UDim2.fromOffset(354, 132)
mandos.Parent = host
local L = load("client/Controllers/LeccionCombate")
L.start(mandos)
local card = mandos:FindFirstChild("Leccion")
local function text() return card:FindFirstChild("Titulo").Text, card:FindFirstChild("Texto").Text end
L.mira(true)
check("sin la partida cargada no sale", card.Visible == false and L.boton() == nil)
player:SetAttribute("GuiaVistos", "geoda,mochila")
clock += 4
L.mira(false)
check("sin enemigos cerca no sale", card.Visible == false)
L.mira(true)
local t, s = text()
check("primer enemigo: ¡GOLPEA!", card.Visible and t == "¡GOLPEA!" and s == "Haz clic en el enemigo" and L.boton() == 1, t .. " · " .. s)
L.hecho("esquiva")
L.hecho("guardia")
check("hacer otra cosa no salta el paso", L.boton() == 1)
L.hecho("golpe")
L.mira(true)
check("golpear: ¡BIEN! y ningún botón brilla", text() == "¡BIEN!" and L.boton() == nil)
clock += 1.05
L.mira(true)
t, s = text()
check("segundo paso: cubrirse del rojo", t == "¡CÚBRETE!" and s == "Si avisa en rojo, mantén C" and L.boton() == 2, t .. " · " .. s)
clock += 2
L.mira(false)
check("se queda un momento aunque se aleje", card.Visible == true)
clock += 1.5
L.mira(false)
check("sin enemigos se guarda", card.Visible == false and L.boton() == nil)
L.mira(true)
check("y sigue por donde iba", L.boton() == 2)
for _, name in { "BujiaHabla", "VentanaCentro", "Viajando", "DialogoNpc" } do
	player:SetAttribute(name, true)
	L.mira(true)
	check("espera si está " .. name, card.Visible == false)
	player:SetAttribute(name, nil)
end
L.mira(true)
L.hecho("guardia")
clock += 1.05
L.mira(true)
check("tercer paso: esquivar el naranja", text() == "¡ESQUIVA!" and L.boton() == 3)
L.hecho("esquiva")
L.mira(true)
check("al acabar se despide y se guarda en la partida", text() == "¡YA SABES!" and #sent == 1 and sent[1] == "visto:luchar", tostring(sent[1]))
player:SetAttribute("GuiaVistos", "geoda,luchar,mochila")
L.mira(true)
check("la despedida se ve aunque ya esté guardada", card.Visible == true)
clock += 3.3
L.mira(true)
check("y no vuelve a salir", card.Visible == false)
player:SetAttribute("PracticarCombate", true)
L.mira(true)
check("PRACTICAR la repite desde el principio", card.Visible and L.boton() == 1)
for _, d in card:GetDescendants() do
	if d.Name == "Saltar" then d.Activated:Fire() end
end
check("la X la salta y lo guarda", card.Visible == false and #sent == 2 and player:GetAttribute("PracticarCombate") == nil)
L.mira(true)
check("saltada no insiste", card.Visible == false)

print("Guardado en el servidor")
local Guia = load("server/Services/GuiaService")
local data = { quests = { Bujia = { step = 9 } }, zones = 4 }
check("quien va avanzado también ve la lección nueva", not string.find(Guia.vistos(data), "luchar") and string.find(Guia.vistos(data), "combate") ~= nil, Guia.vistos(data))
check("el servidor apunta «luchar»", Guia.marcar(data, "visto:luchar") and string.find(Guia.vistos(data), "luchar") ~= nil)

print(string.format("\n%d comprobaciones bien, %d mal", passed, failed))
if failed > 0 then error("hay fallos") end
