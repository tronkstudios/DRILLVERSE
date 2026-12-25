-- «No se explica bien cómo mejorar el espacio de la mochila»: la fila de la tienda dice cuánto cabe y
-- cuánto cabrá, y la pestaña Mochila del inventario tiene su botón «MÁS SITIO».
os = setmetatable({ clock = function() return clock end }, { __index = os })
local Drills = load("shared/Config/Drills")
local function gameState(o)
	local upgrades, costs, caps = {}, {}, {}
	for kind in load("shared/Config/Upgrades") do
		upgrades[kind], costs[kind], caps[kind] = 0, 50, 2
	end
	costs.Backpack = if o.cost == nil then 30 else o.cost
	return {
		coins = o.coins, drill = 2, drillName = Drills[2].name, power = 3, hitsPerSecond = 2, multiplier = 1, sellBonus = 1, upgrades = upgrades, upgradeCosts = costs, upgradeCaps = caps,
		nextDrillPrice = Drills[3].price, nextDrillName = Drills[3].name, backpackCount = 10, backpackCapacity = 25, backpackNext = costs.Backpack and 35 or false, zones = 1, miners = {},
		mine = { Level = 0 }, mineCosts = {}, tuercas = 0, tickets = 0, boosts = {}, leap = false,
		backpack = { ["Carbón@2"] = { normal = 10, shiny = 0, value = 2 } },
	}
end
local function texts(root)
	local out = {}
	for _, d in root:GetDescendants() do
		if d.__props.ClassName == "TextLabel" and shown(d) and d.Text ~= "" then table.insert(out, d.Text) end
	end
	return out
end
local function has(root, text)
	return table.find(texts(root), text) ~= nil
end

print("Tienda")
local shop = load("client/Controllers/DrillShop").create(newGui(), { request = function() end })
for _, size in { { "ordenador", 1366, 768 }, { "móvil", 812, 375 }, { "vertical", 375, 700 } } do
	setScreen(Vector2.new(size[2], size[3]))
	shop.render(gameState({ coins = 100 }))
	shop.frame:SetAttribute("AbrirEn", "Upgrade")
	shop.open()
	advance(1)
	check(size[1] .. ": «Caben 25 → 35»", has(shop.frame, "Caben 25  →  35"), table.concat(texts(shop.frame), " | "):sub(1, 400))
	shop.render(gameState({ coins = 100, cost = false }))
	advance(0.5)
	if size[2] > 1000 then check("al tope: solo lo que cabe", has(shop.frame, "Caben 25")) end
	shop.frame.Visible = false
	advance(0.5)
end

print("Inventario")
local asked, went = 0, 0
local inventory = load("client/Controllers/Inventory").create(newGui(), { request = function() asked += 1 end, ampliar = function() went += 1 end })
local function grow()
	return inventory.frame:FindFirstChild("Ampliar", true)
end
for _, size in { { "ordenador", 1366, 768 }, { "móvil", 812, 375 }, { "móvil bajo", 568, 320 }, { "vertical", 375, 700 } } do
	setScreen(Vector2.new(size[2], size[3]))
	inventory.render(gameState({ coins = 100 }))
	inventory.open(3)
	advance(1)
	local button = grow()
	check(size[1] .. ": se ve «MÁS SITIO 30»", shown(button) and textOf(button):find("MÁS SITIO 30", 1, true) ~= nil, textOf(button))
	local bad = {}
	for _, wrong in overlapsIn(button.Parent) do
		if wrong:find("Ampliar") or wrong:find("MÁS SITIO") then table.insert(bad, wrong) end
	end
	for _, other in button.Parent.__children do
		if other ~= button and other:IsA("GuiObject") and shown(other) and other.Name ~= "Lista" and overlap(button, other) then
			local _, _, w, h = rect(other)
			if w > 2 and h > 2 and (other.BackgroundTransparency or 0) < 1 or other.__props.ClassName == "TextLabel" then table.insert(bad, other.Name) end
		end
	end
	local close = inventory.frame:FindFirstChild("Cerrar")
	if close and overlap(button, close) then table.insert(bad, "la X") end
	local _, _, w, h = rect(button)
	check(size[1] .. ": sin pisar nada y de 44 de alto", #bad == 0 and h >= 44 and w >= 90, table.concat(bad, ", ") .. string.format(" %dx%d", w, h))
	inventory.render(gameState({ coins = 12 }))
	check(size[1] .. ": sin monedas, cuánto falta", textOf(button):find("Faltan 18", 1, true) ~= nil, textOf(button))
	inventory.render(gameState({ coins = 12, cost = false }))
	check(size[1] .. ": al tope, sin botón", not button.Visible)
	inventory.open(1)
	inventory.render(gameState({ coins = 100 }))
	advance(0.3)
	check(size[1] .. ": solo en la pestaña Mochila", not shown(button))
	inventory.frame.Visible = false
	advance(0.5)
end
setScreen(Vector2.new(1366, 768))
inventory.render(gameState({ coins = 12 }))
inventory.open(3)
inventory.render(gameState({ coins = 12 }))
grow().Activated:Fire()
advance(1)
check("sin monedas no viaja", went == 0 and inventory.frame.Visible)
inventory.render(gameState({ coins = 100 }))
grow().Activated:Fire()
advance(1)
check("con monedas viaja, cierra y no compra solo", went == 1 and asked == 0 and not inventory.frame.Visible)

print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan", 0)
end
