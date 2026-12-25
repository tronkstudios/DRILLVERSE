-- La tarjeta de la lección de combate sobre los mandos de verdad (BarraCombate), con todo el HUD puesto:
-- no pisa nada, no se sale y la X se toca con el dedo en todas las pantallas. Se ejecuta como hud:lucha_sitio.
os = setmetatable({ clock = function() return clock end }, { __index = os })
game.ReplicatedStorage = replicated
boot(false, Vector2.new(1280, 720))
fire("QuestState", questState)
fire("State", gameState())
local old = playerGui:FindFirstChild("CombatHud")
if old then old.Parent = nil end
local hudGui = make("ScreenGui")
hudGui.Name = "CombatHud"
hudGui.Parent = playerGui
local none = function() end
local Bar = load("client/Controllers/BarraCombate")
local bar = Bar.new(hudGui, { begin = none, stop = none, guard = none, lower = none, dodge = none, special = none, cycle = none })
local Lesson = load("client/Controllers/LeccionCombate")
Lesson.start(bar.sitio)
player:SetAttribute("GuiaVistos", "")
player:SetAttribute("BujiaHabla", nil)
local enemy = make("Model")
enemy:SetAttribute("HP", 40)
enemy:SetAttribute("MaxHP", 100)
enemy:SetAttribute("EnemyName", "Embestidor")
enemy.PrimaryPart = make("Part")
local function draw(lesson)
	bar.render({ target = enemy, count = 2, inReach = false, combo = 0, tip = "Acércate · faltan 12 pasos", names = {}, lesson = lesson, left = { 0, 0, 0, 0 }, duration = { 1, 2, 1.2, 8 } })
end
local function near(name, w, h) return math.abs(w - 0) >= 0 and name end
local card = bar.sitio:FindFirstChild("Leccion")
for _, screen in SCREENS do
	setInput(screen.touch)
	setScreen(screen.size)
	hudGui.AbsoluteSize = screen.size
	placeTouch(screen.touch)
	rebuildAbility = nil
	draw(nil)
	Lesson.mira(false)
	clock += 4
	Lesson.mira(false)
	advance(1)
	local before = {}
	for _, p in pieces() do before[p.object] = p end
	Lesson.mira(true)
	draw(Lesson.boton())
	advance(1)
	Lesson.mira(true)
	draw(Lesson.boton())
	advance(0.5)
	check(screen.name .. ": la tarjeta se ve", shownReal(card))
	local x, y, w, h, s = real(card)
	check(screen.name .. ": dentro de la pantalla", x >= 0 and y >= 0 and x + w <= screen.size.X and y + h <= screen.size.Y, string.format("(%d,%d %dx%d)", x, y, w, h))
	local bad = {}
	for _, p in pieces() do
		if p.object ~= card and not p.object:IsDescendantOf(card) and hits({ x = x, y = y, w = w, h = h }, p) and p.name ~= "TouchGui/DynamicThumbstickFrame" then
			table.insert(bad, describe(p))
		end
	end
	check(screen.name .. ": no pisa nada", #bad == 0, table.concat(bad, " | "))
	local _, _, cw, ch = real(card:FindFirstChild("Saltar"))
	check(screen.name .. ": la X se toca bien", not screen.touch or (cw >= 38 and ch >= 43), string.format("%dx%d", cw, ch))
	check(screen.name .. ": texto legible", card:FindFirstChild("Texto").TextSize * s >= 11.5, tostring(card:FindFirstChild("Texto").TextSize * s))
	-- El personaje está en el centro de la pantalla: la tarjeta no le tapa la cabeza.
	local cx, cy = screen.size.X / 2, screen.size.Y * 0.45
	check(screen.name .. ": no tapa al personaje", not (x < cx + 16 and cx - 16 < x + w and y < cy + 40 and cy - 40 < y + h), string.format("(%d,%d %dx%d)", x, y, w, h))
	-- El texto cabe en sus dos líneas en todos los pasos y dispositivos.
end
local Ayuda = load("shared/Config/Ayuda")
local long = {}
for _, step in Ayuda.LUCHAR do
	for device, text in step.texto do
		local n = utf8.len((text:gsub("[{}]", "")))
		if math.ceil(n * 18 * 0.54 / 204) > 2 then table.insert(long, device .. ": " .. text) end
	end
end
check("los textos caben en dos líneas", #long == 0, table.concat(long, " | "))
for _, e in ERRORS do print("  · " .. string.sub(e, 1, 300)) end
print(string.format("\n%d comprobaciones bien, %d mal", passed, failed))
if failed > 0 then error("hay fallos") end
