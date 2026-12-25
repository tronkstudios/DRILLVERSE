-- node pruebas/correr_ui.js mio hud:mina_capas
-- La ficha de la mina con el HUD de verdad: capa, rocas que quedan y las seis capas que abren la zona siguiente; los
-- avisos de Shared/CapaEventos al romperse el suelo, y que la ficha no pisa nada en doce pantallas.
os = setmetatable({ clock = function() return clock end }, { __index = os })
game.ReplicatedStorage = replicated
STUBS["shared/Talla"] = STUBS["shared/Talla"] or function() return { shape = function(parent) local p = make("Part"); p.Parent = parent; return p end } end
local Fields = load("shared/Config/Fields")
local map = workspace:FindFirstChild("Map") or make("Folder")
map.Name = "Map"
map.Parent = workspace
local minas = {}
for id, field in Fields do
	local model = map:FindFirstChild(field.name) or make("Model")
	model.Name = field.name
	model.Parent = map
	for name, value in { Nivel = 1, Quedan = 12, Total = 12, Fase = "pica", Destino = 1, Baja = 0, Cueva = 12 } do model:SetAttribute(name, value) end
	minas[id] = model
end
boot(false, Vector2.new(1366, 768))
player:SetAttribute("GuiaNino", nil)
player:SetAttribute("CombatField", 0)
local VFX = load("client/Combat/VFX")
VFX.dust, VFX.shake = function() end, function() end -- el polvo necesita el mundo en 3D
load("client/Controllers/SoundController").hasSample = function() return true end
local Mina = load("client/Controllers/MinaNivel")
local Capas = load("shared/CapaEventos")
local vistos = {}
for _, nombre in { "capa_agotada", "suelo_roto", "capa_llegada", "capa_lista", "capa_fondo", "capa_reinicio" } do
	Capas.conectar(nombre, function(d) table.insert(vistos, nombre .. ":" .. d.nivel .. ">" .. d.destino .. (if d.dentro then "" else "(fuera)")) end)
end
start("MinaNivel", function() Mina.start() end)
advance(1)
local hud = playerGui:FindFirstChild("DrillverseHUD")
local chip = hud:FindFirstChild("MinaNivel")
local function pon(x) rootPart.Position = x rootPart.CFrame = CFrame.new(x) advance(1) end
local function hijo(name) return chip:FindFirstChild(name, true) end
local lejos = Vector3.new(0, 6, 60)

pon(lejos)
fire("State", gameState({ coins = 40, bag = 5 }))
advance(1)
check("fuera de una mina no hay ficha", not chip.Visible)
pon(Fields[1].center + Vector3.new(20, 3, 10))
check("dentro sale", chip.Visible)
check("dice la capa", hijo("Capa").Text == "CAPA 1 de 6", hijo("Capa").Text)
check("y lo que queda", hijo("Quedan").Text == "Quedan 12", hijo("Quedan").Text)
minas[1]:SetAttribute("Quedan", 1)
check("una sola", hijo("Quedan").Text == "¡Queda 1!", hijo("Quedan").Text)

-- La zona siguiente: sin taladro, dice qué falta; con él, cuántas capas llevas.
local s = gameState({ coins = 40, bag = 5 })
fire("State", s)
advance(1)
check("dice qué taladro falta para Setas", hijo("Siguiente").Visible and string.find(hijo("Texto").Text, "Necesitas", 1, true) ~= nil or string.find(hijo("Texto").Text, "Setas", 1, true) ~= nil, hijo("Texto").Text)
s.drill, s.power = 3, 50
player:SetAttribute("MisCapas", 2.4)
fire("State", s)
advance(1)
check("con taladro, «Abre Bosque de Setas»", hijo("Texto").Text == "Abre Bosque de Setas", hijo("Texto").Text)
local llenas = 0
for i = 1, 6 do if hijo("Capa" .. i).Fill.Size.X.Scale > 0.95 then llenas += 1 end end
check("dos capas llenas de las seis", llenas == 2, llenas)
s.zones = 2
fire("State", s)
advance(1)
check("con Setas ya abierta, la fila de abajo se va", not hijo("Siguiente").Visible)
s.zones = 1
fire("State", s)

-- El suelo se rompe: el orden de los avisos es el del servidor (MinaNiveles).
table.clear(vistos)
local m = minas[1]
m:SetAttribute("Quedan", 0)
check("al acabar la fila", hijo("Quedan").Text == "¡Abajo!", hijo("Quedan").Text)
m:SetAttribute("Destino", 2) m:SetAttribute("Fase", "cruje") m:SetAttribute("Baja", 1)
advance(0.9)
m:SetAttribute("Fase", "cae")
advance(0.3)
humanoid.FloorMaterial = Enum.Material.Grass
pon(Fields[1].center + Vector3.new(20, -9, 10))
m:SetAttribute("Nivel", 2) m:SetAttribute("Total", 14) m:SetAttribute("Quedan", 14) m:SetAttribute("Fase", "pica")
advance(1)
check("los avisos salen en orden", table.concat(vistos, " ") == "capa_agotada:1>2 suelo_roto:1>2 capa_llegada:2>2 capa_lista:2>2", table.concat(vistos, " "))
check("y la ficha dice la capa nueva", hijo("Capa").Text == "CAPA 2 de 6" and hijo("Quedan").Text == "Quedan 14", hijo("Capa").Text .. " " .. hijo("Quedan").Text)
table.clear(vistos)
minas[3]:SetAttribute("Destino", 2) minas[3]:SetAttribute("Baja", 1)
check("otra mina avisa, pero como de fuera", vistos[1] == "capa_agotada:1>2(fuera)", table.concat(vistos, " "))
table.clear(vistos)
m:SetAttribute("Nivel", 1) m:SetAttribute("Destino", 1)
check("vacía un rato, vuelve arriba", vistos[1] == "capa_reinicio:1>1", table.concat(vistos, " "))

print("Pantallas")
pon(Fields[1].center + Vector3.new(20, 3, 10))
for _, size in { { 1920, 1080 }, { 1366, 768 }, { 1024, 600 }, { 1024, 768 }, { 812, 375 }, { 667, 375 }, { 568, 320 }, { 480, 270 }, { 375, 812 }, { 375, 667 }, { 360, 640 }, { 768, 1024 } } do
	local touch = size[1] < 900 or size[1] == 1024 and size[2] == 768
	setInput(touch)
	setScreen(Vector2.new(size[1], size[2]))
	placeTouch(touch)
	fire("State", s)
	advance(1.5)
	local bad = {}
	if shownReal(chip) then
		local x, y, w, h = real(chip)
		if x < 0 or y < 0 or x + w > size[1] + 1 or y + h > size[2] + 1 then table.insert(bad, "se sale") end
		for _, gui in playerGui:GetChildren() do
			if gui.Name == "CombatFxGui" then continue end -- los rótulos de un momento
			for _, o in gui:GetDescendants() do
				if (o.ClassName == "TextButton" or o.ClassName == "TextLabel" or o.ClassName == "ImageButton") and not o:IsDescendantOf(chip) and shownReal(o) and (o.ClassName ~= "TextLabel" or o.Text ~= "") then
					local a, b, c, d = real(o)
					if c * d < size[1] * size[2] * 0.5 and x < a + c - 1 and a < x + w - 1 and y < b + d - 1 and b < y + h - 1 then table.insert(bad, gui.Name .. "." .. o.Name .. string.format("(%d,%d %dx%d)", a, b, c, d)) end
				end
			end
		end
	end
	check(string.format("%dx%d: la ficha %s y no pisa nada", size[1], size[2], if shownReal(chip) then "cabe" else "se aparta"), #bad == 0, string.sub(table.concat(bad, ", "), 1, 300))
end
print(string.format("\n%d bien, %d mal", passed, failed))
