-- node pruebas/correr_ui.js mio inventario_robots
-- La ficha de robots del inventario (CODEX-QA-P3, 25-12): manda el precio que enseña, un toque cada vez, y salen
-- también los dorados y arcoíris, con lo que de verdad dan al desguazar.
os = setmetatable({ clock = function() return clock end }, { __index = os })
local sent, answer, held = {}, nil, nil
function robotsRemote:InvokeServer(...) -- el del doble de tiendas_ui
	table.insert(sent, table.pack(...))
	if held then
		coroutine.yield() -- el servidor aún no ha contestado
	end
	if answer then return table.unpack(answer) end
	return true
end
local toasts = {}
STUBS["client/Controllers/Toasts"] = function() return { show = function(text) table.insert(toasts, text) end } end
moduleFor("client/Controllers/Toasts")
local requests = {}
local inventory = load("client/Controllers/Inventory").create(newGui(), { request = function(...) table.insert(requests, table.pack(...)) end, ampliar = function() end })
local function quest(o)
	local robots = {}
	for id, r in o.robots do
		robots[id] = { active = r.active or 0, stored = r.stored or 0, followers = r.followers or 0, level = r.level or 0, power = 2, upgradeCost = r.cost }
	end
	return { tuercas = o.tuercas, robots = robots, slots = 5, used = 1, zones = 1, dex = {}, npcs = {}, missions = {} }
end
local function boton(text)
	for _, d in inventory.frame:GetDescendants() do
		if d:IsA("GuiButton") and shown(d) and textOf(d):find(text, 1, true) then return d end
	end
end
local function textos()
	local out = {}
	for _, d in inventory.frame:GetDescendants() do
		if d.__props.ClassName == "TextLabel" and shown(d) and d.Text ~= "" then table.insert(out, d.Text) end
	end
	return table.concat(out, " | ")
end
setScreen(Vector2.new(1366, 768))
inventory.renderQuest(quest({ tuercas = 200, robots = { Minibot = { active = 1, cost = 20 } } }))
inventory.open(2)
inventory.renderQuest(quest({ tuercas = 200, robots = { Minibot = { active = 1, cost = 20 } } }))
advance(1)

print("Mejorar")
local b = boton("MEJORAR")
check("la ficha enseña el precio", b ~= nil and textOf(b):find("20", 1, true) ~= nil, b and textOf(b))
held = true -- el servidor aún no ha contestado
b.Activated:Fire()
b.Activated:Fire()
b.Activated:Fire()
check("tres toques seguidos: una sola petición", #sent == 1, #sent)
check("lleva el precio que se veía", sent[1] and sent[1][1] == "Upgrade" and sent[1][2] == "Minibot" and type(sent[1][3]) == "table" and sent[1][3].precio == 20, sent[1] and tostring(sent[1][3]))
held = nil
inventory.renderQuest(quest({ tuercas = 180, robots = { Minibot = { active = 1, cost = 60, level = 1 } } }))
advance(3)
boton("MEJORAR").Activated:Fire()
check("con el nivel nuevo a la vista se puede otra vez, con su precio", #sent == 2 and sent[2][3].precio == 60, #sent)
advance(3)
answer = { false, "El precio ha cambiado: ahora son 126. Pulsa otra vez si lo quieres", { motivo = "precio", precio = 126 } }
boton("MEJORAR").Activated:Fire()
advance(1)
check("si el servidor dice que no, se lee por qué", toasts[#toasts] ~= nil and toasts[#toasts]:find("126", 1, true) ~= nil, toasts[#toasts])
answer = nil
advance(3)
local n = #sent
inventory.renderQuest(quest({ tuercas = 9999, robots = { Minibot = { active = 1, cost = false, level = 10 } } }))
advance(1)
check("al máximo lo dice", boton("NIVEL MÁXIMO") ~= nil, textos():sub(1, 300))
boton("NIVEL MÁXIMO").Activated:Fire()
check("y no pide nada", #sent == n, #sent - n)
inventory.renderQuest(quest({ tuercas = 5, robots = { Minibot = { active = 1, cost = 20 } } }))
advance(1)
boton("MEJORAR").Activated:Fire()
advance(0.5)
check("sin tuercas no pide y dice cuántas faltan", #sent == n and toasts[#toasts]:find("15", 1, true) ~= nil, toasts[#toasts])

print("Dorados y arcoíris")
inventory.renderQuest(quest({ tuercas = 200, robots = { Minibot = { stored = 1, cost = 20 }, ["Minibot+G"] = { stored = 1, cost = 20 }, ["Minibot+A"] = { stored = 2, cost = 20 } } }))
advance(1)
local todo = textos()
check("sale el dorado", todo:find("orado", 1, true) ~= nil, todo:sub(1, 400))
check("sale el arcoíris", todo:lower():find("arco", 1, true) ~= nil, todo:sub(1, 400))
local Formulas = load("shared/Formulas")
local vistos = {}
local cards = {}
for _, label in inventory.frame:GetDescendants() do
	if label.__props.ClassName == "TextLabel" and label.Text == "GUARDADO" and shown(label) then
		table.insert(cards, label:FindFirstAncestorWhichIsA("GuiButton") or label.Parent)
	end
end
check("una tarjeta por robot guardado", #cards == 3, #cards)
for _, card in cards do
	do
		local press = if card:IsA("GuiButton") then card else card:FindFirstChildWhichIsA("GuiButton", true)
		press.Activated:Fire()
		advance(0.5)
		local s = boton("DESGUAZAR")
		if s then table.insert(vistos, tonumber(textOf(s):match("%+(%d+)"))) end
	end
end
table.sort(vistos)
check("desguazar enseña lo que da cada uno", #vistos == 3 and vistos[1] == Formulas.minerScrap("Minibot") and vistos[2] == Formulas.minerScrap("Minibot+G") and vistos[3] == Formulas.minerScrap("Minibot+A"), table.concat(vistos, ","))
print(string.format("\n%d bien, %d mal", passed, failed))
