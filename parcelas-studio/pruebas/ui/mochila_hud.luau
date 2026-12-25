-- La ficha de la mochila de la banda: chapa «+» cuando te llega para más sitio y qué hace al tocarla.
os = setmetatable({ clock = function() return clock end }, { __index = os })
local travels, said = {}, {}
I.InvokeServer = function(self, kind)
	if self.__props.Name == "Viajar" then table.insert(travels, kind) end
	return nil
end
make("RemoteFunction").Name = "x"
boot(false, Vector2.new(1366, 768))
remotesFolder:WaitForChild("Viajar")
local Toasts = load("client/Controllers/Toasts")
local show = Toasts.show
Toasts.show = function(text, ...) table.insert(said, text) return show(text, ...) end
local hud = playerGui:FindFirstChild("DrillverseHUD")
local band = hud:FindFirstChild("Recursos")
local plus = band:FindFirstChild("Ampliar", true)
local tap = band:FindFirstChild("TocarVender", true)
local function put(coins, bag, cost)
	local s = gameState({ coins = coins, bag = bag })
	s.upgradeCosts.Backpack, s.backpackNext = cost, cost and 35 or false
	fire("State", s)
	advance(1)
end
local function touch()
	table.clear(travels) table.clear(said)
	tap.Activated:Fire()
	advance(3)
end
put(10, 5, 30)
check("sin monedas no hay «+»", not plus.Visible)
touch()
check("y tocarla dice cuánto cuesta", #travels == 0 and said[1] == "Caben 25. Con 30 monedas, 35.", tostring(said[1]))
put(40, 5, 30)
check("con monedas sale el «+»", plus.Visible)
touch()
check("y tocarla lleva a la tienda de Mejoras", travels[1] == "Drills", table.concat(travels, ","))
check("la tienda se abrirá en Mejoras", hud:FindFirstChild("DrillShop") == nil or hud:FindFirstChild("DrillShop"):GetAttribute("AbrirEn") == "Upgrade")
put(40, 25, 30)
check("llena no hay «+»: manda VENDER", not plus.Visible)
touch()
check("y tocarla lleva a vender", travels[1] == "Sell", table.concat(travels, ","))
put(40, 5, false)
check("al tope del taladro no hay «+»", not plus.Visible)
touch()
check("y dice que falta otro taladro", said[1] == "Caben 25. Más, con otro taladro.", tostring(said[1]))
for _, size in { { 1366, 768 }, { 1024, 600 }, { 812, 375 }, { 568, 320 }, { 375, 700 } } do
	setInput(size[1] < 900)
	setScreen(Vector2.new(size[1], size[2]))
	placeTouch(size[1] < 900)
	put(40, 5, 30)
	local px, py, pw, ph = real(plus)
	local bad = {}
	for _, name in { "Valor", "Vale", "Barra" } do
		local other = plus.Parent:FindFirstChild(name)
		if other and shownReal(other) then
			local x, y, w, h = real(other)
			if px < x + w - 1 and x < px + pw - 1 and py < y + h - 1 and y < py + ph - 1 then table.insert(bad, name .. string.format(" (%d,%d %dx%d) con (%d,%d %dx%d)", x, y, w, h, px, py, pw, ph)) end
		end
	end
	check(size[1] .. "x" .. size[2] .. ": el «+» no pisa la cifra ni la barra", #bad == 0, table.concat(bad, ", "))
end
for _, e in ERRORS do print("AVISO", e:sub(1, 300)) end
print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan", 0)
end
