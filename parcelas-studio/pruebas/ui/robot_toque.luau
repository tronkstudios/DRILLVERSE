-- Tocar a tu robot abre ROBOTS en su fila (josemi, 25-12: «dos clics al rostro del bot picando no abren Robots»)
-- y la roca conserva su toque. RobotToque y RobotShop de verdad; el rayo y la cámara, dobles sin giros.
os = setmetatable({ clock = function() return clock end }, { __index = os })
local Miners = load("shared/Config/Miners")

CF.__mul = function(a, b)
	if getmetatable(b) == V3 then return a.Position + b end
	local p = a.Position + b.Position
	return CFrame.new(p.X, p.Y, p.Z)
end
CF.PointToObjectSpace = function(cf, p) return p - cf.Position end
CF.VectorToObjectSpace = function(_, d) return d end
CF.ToObjectSpace = function(a, b) local p = b.Position - a.Position return CFrame.new(p.X, p.Y, p.Z) end
V3.Lerp = function(a, b, k) return a + (b - a) * k end
function I:GetPivot() return CFrame.new() end
function I:GetBoundingBox() -- los robots traen su caja apuntada
	local box = self.__props.Caja
	if box then return CFrame.new(box.X, box.Y, box.Z), Vector3.new(3, 3.4, 3) end
	return CFrame.new(), Vector3.new(2, 2, 2)
end

-- Cámara en el origen mirando a +Z: el punto de la pantalla (x, y) sale recto por (x, y) / 10 studs.
function camera:ScreenPointToRay(x, y)
	return { Origin = Vector3.new(x / 10, y / 10, 0), Direction = Vector3.new(0, 0, 1) }
end
local rockAt = nil -- distancia de la roca que hay en el rayo
function workspace:Raycast(_, direction)
	return if rockAt and rockAt <= direction.Magnitude then { Distance = rockAt } else nil
end
local miners = make("Folder")
miners.Name = "Miners"
miners.Parent = workspace
rawset(miners, "__onChild", function(child) miners.ChildAdded:Fire(child) end)
player.UserId = 7

local function robot(owner, key, x, z)
	local model = make("Model")
	model.Name = string.match(key, "^(.*):")
	model:SetAttribute("OwnerId", owner)
	model:SetAttribute("Reparto", key)
	local root = make("Part")
	root.Name = "Root"
	root.CFrame = CFrame.new(x, 5, z)
	root.Parent = model
	model.PrimaryPart = root
	model.Caja = Vector3.new(x, 5, z)
	model.Parent = miners
	return model
end

local Toque = load("client/Controllers/RobotToque")
local Input = services.UserInputService
local MOUSE, TOUCHED = Enum.UserInputType.MouseButton1, Enum.UserInputType.Touch
local opened = {}
Toque.start(function(model) table.insert(opened, model) end)
flush()
local function tap(x, y, o)
	o = o or {}
	local input = { UserInputType = o.kind or MOUSE, Position = Vector3.new(x, y, 0), KeyCode = Enum.KeyCode.Unknown }
	Input.InputBegan:Fire(input, o.processed or false)
	advance(o.hold or 0.1)
	input.Position = Vector3.new(x + (o.drag or 0), y, 0)
	Input.InputEnded:Fire(input, false)
	flush()
	local count = #opened
	opened = {}
	return count
end

print("El toque")
local mine_ = robot(7, "Minibot:1", 10, 30)
flush()
advance(1)
check("un clic en su cara lo abre", tap(100, 60) == 1)
check("con el dedo también", tap(100, 60, { kind = TOUCHED }) == 1)
check("y en el borde, que el dedo tapa", tap(121, 50) == 1 and tap(100, 72) == 1)
check("fuera no", tap(140, 50) == 0)
check("mantener pulsado no es un toque", tap(100, 60, { hold = 0.6 }) == 0)
check("arrastrar la cámara tampoco", tap(100, 60, { drag = 40 }) == 0)
check("si lo ha cogido un botón de la pantalla, no", tap(100, 60, { processed = true }) == 0)
local other = robot(8, "Minibot:1", 30, 20)
flush()
check("el robot de otro no se abre", tap(300, 50) == 0)

print("La roca conserva su toque")
rockAt = 20
check("una roca delante del robot es una roca", tap(100, 60) == 0 and Toque.bajo(Vector3.new(100, 60, 0)) == nil)
rockAt = 60
check("una roca detrás no estorba", tap(100, 60) == 1)
rockAt = nil
player:SetAttribute("Taladrando", true)
check("picando, un ayudante que se cruza no corta la racha", Toque.bajo(Vector3.new(100, 60, 0)) == nil and tap(100, 60) == 0)
player:SetAttribute("Taladrando", nil)
flush()
check("ni entre toque y toque", Toque.bajo(Vector3.new(100, 60, 0)) == nil)
advance(0.6)
check("al parar, vuelve", Toque.bajo(Vector3.new(100, 60, 0)) == mine_ and tap(100, 60) == 1)
player:SetAttribute("VentanaCentro", true)
check("con otra ventana abierta no", tap(100, 60) == 0)
player:SetAttribute("VentanaCentro", nil)
player:SetAttribute("ConMecha", true)
check("subido al meca tampoco", tap(100, 60) == 0)
player:SetAttribute("ConMecha", nil)

print("La zona")
local function zones()
	local list = {}
	for _, c in workspace.__children do if c.Name == "Toque" then table.insert(list, c) end end
	return list
end
local list = zones()
check("una caja por robot tuyo, ninguna por los demás", #list == 1, tostring(#list))
check("se reconoce por su etiqueta y dice de quién es", list[1]:HasTag("ToqueRobot") and list[1]:FindFirstChild("Robot").Value == mine_)
check("no choca ni se ve, pero los rayos la notan", not list[1].CanCollide and not list[1].CanTouch and list[1].CanQuery and list[1].Transparency == 1)
check("ni el más pequeño queda por debajo de 4,4", list[1].Size.X >= 4 and list[1].Size.Y >= 4.2)
mine_.Parent = nil
miners.ChildRemoved:Fire(mine_)
flush()
check("si el robot se va, su caja también", #zones() == 0 and tap(100, 60) == 0)
other.Parent = nil

print("De verdad: abre la ventana en su fila")
STUBS["shared/MochilaMinero"] = function() return { mount = function() return {} end, refresh = function() end } end
STUBS["shared/Talla"] = function() return { shape = function(parent, name) local p = make("Part") p.Name, p.Parent = name, parent return p end } end
STUBS["client/Controllers/EscenaRobot"] = function() return { new = function(model) return { model = model, height = 3, place = function() end, eyes = function() end } end } end
local run
cache["client/Controllers/RobotToque"] = { start = function(open) run = open end, bajo = Toque.bajo }
local RobotShop = load("client/Controllers/RobotShop")
setScreen(Vector2.new(1280, 720))
local shop = RobotShop.create(newGui(), { request = function() end, buyProduct = function() end })
local robots, used = {}, 0
for _, id in { "Minibot", "Topo", "Espantabot", "Cangrebot", "Pulpotron", "Excavadora" } do
	used += 1
	robots[id] = { count = 1, stored = 0, followers = 0, level = 1, power = 1, price = 100, forSale = true, upgrade = 50, upGain = 5, perMinute = 1000 - used, each = 10, buyGain = 1, place = 2 }
end
shop.render({ coins = 5 })
shop.renderRobots({ robots = robots, places = { { id = 2, name = "La mejor", zone = 2, robots = used, perMinute = 10 } }, zones = 2, used = used, slots = 8, slotCost = 10, slotGain = 1, escorts = 0, maxEscorts = 3, loads = {}, total = 10 })
flush()
run(robot(7, "Excavadora:2", 0, 0))
flush()
advance(0.5)
check("se abre", shop.frame.Visible)
local rowOf, scroll
for _, d in shop.frame:GetDescendants() do
	if d.Name == "Fila" and shown(d) and string.find(d:FindFirstChild("Nombre").Text, Miners.byId.Excavadora.name, 1, true) then rowOf = d end
	if d.Name == "Lista" and shown(d) then scroll = d end
end
check("con su fila marcada en oro", rowOf and rowOf:FindFirstChildOfClass("UIStroke").Thickness == 5)
check("y a la vista", scroll.CanvasPosition.Y > 0 and scroll.CanvasPosition.Y <= rowOf.Position.Y.Offset, tostring(scroll.CanvasPosition.Y))
advance(3)
check("la marca se quita sola", rowOf:FindFirstChildOfClass("UIStroke").Thickness == 3)

print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan", 0)
end
