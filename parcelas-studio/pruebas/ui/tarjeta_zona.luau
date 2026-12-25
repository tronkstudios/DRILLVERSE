-- Tarjeta de llegada a una parcela (ZoneController). josemi, 25-12: «la tarjeta de encargos tapa etiquetas de
-- roca en la derecha y el contador de la zona empieza en 5/12». Con el código real: sale al entrar con una sola
-- meta, se quita sola, se aparta si queda encima de la etiqueta de una roca y calla con la guía de Bujía.
-- La cámara es de mentira: cada roca dice en qué punto de la pantalla cae (atributos PX y PY).
os = setmetatable({ clock = function() return clock end }, { __index = os })
for name, stub in {
	IntroController = { isRunning = function() return false end }, MusicController = { welcome = function() end }, ZonaAmbiente = { set = function() end },
} do
	STUBS["client/Controllers/" .. name] = function() return stub end
end
local questState = make("RemoteEvent")
questState.Name = "QuestState"
questState.Parent = remotesFolder
local notify = make("RemoteEvent")
notify.Name = "Notify"
notify.Parent = remotesFolder

local HudLayout = load("client/Controllers/HudLayout")
local ZoneController = load("client/Controllers/ZoneController")
local Fields = load("shared/Config/Fields")
local column = HudLayout.rightColumn()
local card = make("TextButton") -- la del objetivo, como la pone GuideController
card.Name, card.LayoutOrder, card.Size, card.Parent = "Objetivo", 1, UDim2.fromOffset(300, 100), column
local copos = make("Frame")
copos.Name, copos.Size, copos.Parent = "Copos", UDim2.fromOffset(112, 46), HudLayout.eventRow()

local eye = Vector3.new(0, 0, 0)
camera.CFrame = { Position = eye, UpVector = Vector3.new(0, 1, 0) }
camera.WorldToScreenPoint = function(_, position)
	for rock in tagged.Rock or {} do
		if (rock.Position - position).Magnitude < 4 then
			return Vector3.new(rock:GetAttribute("PX"), rock:GetAttribute("PY"), 10), rock:GetAttribute("PX") >= 0
		end
	end
	return Vector3.new(-1, -1, 0), false
end
local rocks = 0
local function rock(x, y, distance)
	rocks += 1
	local part = make("Part")
	part.Name = "Rock"
	local d, a = distance or 20, rocks * 0.5 -- separadas entre sí, a esa distancia de la cámara
	part.Position = eye + Vector3.new(math.cos(a) * d, 0, math.sin(a) * d)
	part:SetAttribute("PX", x)
	part:SetAttribute("PY", y)
	local label = make("BillboardGui")
	label.Name, label.Enabled, label.MaxDistance = "Health", true, 34
	label.Size, label.StudsOffset = UDim2.fromOffset(126, 26), Vector3.new(0, 1.4, 0)
	label.Parent = part
	part.Parent = workspace
	part:AddTag("Rock")
	return part
end
local function remove(part)
	tagged.Rock[part] = nil
	part.Parent = nil
end

local character = make("Model")
local root = make("Part")
root.Name, root.Parent = "HumanoidRootPart", character
player.Character = character
local PLAZA = Vector3.new(0, 5, 80)
root.Position = PLAZA

local input = services.UserInputService
input.PreferredInput = Enum.PreferredInput.KeyboardAndMouse
setScreen(Vector2.new(1734, 762)) -- la pantalla de su foto
HudLayout.start()
ZoneController.start()
local panel = column:FindFirstChild("Zona")
local function state(missions, step)
	questState.OnClientEvent:Fire({ zones = 1, boardLevels = {}, missions = missions or {}, npcs = { Bujia = { step = step or 5, status = "active" } } })
end
local function goTo(id)
	root.Position = if id then Fields[id].center else PLAZA
	advance(0.5)
end
local function texts()
	local out = {}
	for _, d in panel:GetDescendants() do
		if d.__props.ClassName == "TextLabel" and shown(d) and d.Text ~= "" then
			table.insert(out, d.Text)
		end
	end
	return table.concat(out, " | ")
end

print("Al llegar")
state()
goTo(nil)
check("en la plaza no hay tarjeta", not panel.Visible)
goTo(1)
check("al entrar en la Pradera sale", panel.Visible)
local said = texts()
check("dice la parcela, su truco y la primera meta a cero", said:find(Fields[1].name, 1, true) and said:find(Fields[1].hint, 1, true) and said:find("Pica 12 rocas", 1, true) and said:find("0 / 12", 1, true), said)
check("no dice «nivel»: es la profundidad de la mina", not said:lower():find("nivel"), said)
local _, goals = said:gsub("Premio: ", "")
check("una sola meta", goals == 1, said)
local x, y, w, h = rect(panel)
local s = HudLayout.scale()
print(string.format("      mide %d x %d en su pantalla (antes 375 x 212)", w * s, h * s))
check("ocupa menos de la mitad que antes", h <= 95, tostring(h))

print("Se quita sola")
advance(4)
check("a los 4,5 segundos sigue", panel.Visible)
advance(2.2)
check("a los 6,7 ya no está", not panel.Visible)
state({ ["1"] = { 3, 0, 0 } })
advance(0.5)
check("picar no la devuelve", not panel.Visible)
goTo(nil)
goTo(1)
check("al volver a entrar sale otra vez, con lo que llevas", panel.Visible and texts():find("3 / 12", 1, true), texts())

print("La meta más cercana")
state({ ["1"] = { 5, 2, 1 } })
advance(0.1)
check("enseña la que casi está: 2 de 3 de Cobre", texts():find("Consigue 3 de Cobre", 1, true) and texts():find("2 / 3", 1, true), texts())

print("No tapa las etiquetas de las rocas")
local left, top = panel.AbsolutePosition.X, panel.AbsolutePosition.Y -- mientras se ve
print(string.format("      la tarjeta empieza en %d, %d y mide %d x %d", left, top, panel.AbsoluteSize.X, panel.AbsoluteSize.Y))
goTo(nil)
local far = rock(left + 60, top + 40, 60) -- detrás de la tarjeta, pero a 60 studs: su etiqueta no se ve
local aside = rock(left - 200, top + 40) -- cerca, a la izquierda de la tarjeta
goTo(1)
advance(1)
check("con etiquetas lejanas o a un lado se queda", panel.Visible)
local under = rock(left + 60, top + 40)
advance(0.5)
check("con una etiqueta debajo se quita", not panel.Visible)
remove(under)
advance(1)
check("y no vuelve a saltar hasta entrar de nuevo", not panel.Visible)
goTo(nil)
local edge = rock(left - 40, top + 40) -- el borde de la etiqueta (63 de medio ancho) entra 23 píxeles
goTo(1)
advance(0.5)
check("también si solo la pisa el borde, como en su foto", not panel.Visible)
remove(edge)
remove(aside)
remove(far)

print("Una sola orden a la vez")
goTo(nil)
player:SetAttribute("GuiaNino", true)
goTo(1)
check("con la guía de Bujía en pantalla no sale", not panel.Visible)
player:SetAttribute("GuiaNino", nil)
player:SetAttribute("GuiaBujia", "nueva")
state(nil, 4)
goTo(nil)
goTo(1)
check("tampoco en su paso del primer robot (el de la foto)", not panel.Visible)
state(nil, 5)
advance(0.1)
check("al acabarla, sí", panel.Visible)
player:SetAttribute("VentanaCentro", true)
advance(0.1)
check("con una ventana abierta se aparta", not panel.Visible)
player:SetAttribute("VentanaCentro", nil)
advance(0.1)
check("al cerrarla vuelve, si aún le queda tiempo", panel.Visible)

print("Pantallas")
for _, size in { { 1920, 1080 }, { 1280, 720 }, { 1096, 452 }, { 1000, 420 } } do
	setScreen(Vector2.new(size[1], size[2]))
	goTo(nil)
	goTo(1)
	local bad = {}
	for _, wrong in overlapsIn(panel) do table.insert(bad, wrong) end
	for _, wrong in outside(panel) do table.insert(bad, wrong) end
	local _, py, _, ph = rect(panel)
	local bottom = (py + ph) -- la columna ya va a su escala
	check(size[1] .. "x" .. size[2] .. ": nada se pisa ni se sale", #bad == 0 and (not panel.Visible or bottom <= size[2]), table.concat(bad, "; "))
end
input.PreferredInput = Enum.PreferredInput.Touch
setScreen(Vector2.new(812, 375))
goTo(nil)
goTo(1)
check("con el dedo no se pone", not panel.Visible)

print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan", 0)
end
