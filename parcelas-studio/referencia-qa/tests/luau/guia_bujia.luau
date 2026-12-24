-- Pruebas de la guía de Bujía para peques (BujiaGuia, BujiaDialogue con dibujo, marca de la
-- mejora Mochila en DrillShop y GuiaService). tests/luau/guia_bujia.py le pone delante el doble de
-- interfaz de tiendas_ui.luau. Ejecuta el código real de studio/src sin Studio.
-- Qué NO comprueba: el dibujo real, la flecha 3D de GuideController, la red ni el guardado real.

------------------------------------------------------------------ DOBLES QUE FALTAN
os = setmetatable({ clock = function() return clock end }, { __index = os }) -- reloj de mentira (advance)
services.Players.PlayerAdded = newSignal()
EVENTS.OnServerEvent = true
local rawWarn = warn
warn = function(...) print("  [warn]", ...) end
local SAID, RINGS, CELEB = {}, {}, {}
local skipOn = nil
STUBS["client/Controllers/BujiaDialogue"] = function()
	return {
		start = function() end,
		say = function(lines, options) table.insert(SAID, { lines = lines, append = options and options.append }) end,
		allowSkip = function(on) skipOn = on end,
		talking = function() return false end,
		busy = function() return false end,
		clear = function() end,
	}
end
-- Doble de la barra de abajo: BujiaDialogue solo le pide dónde va la fila de premios.
STUBS["client/Controllers/HotbarController"] = function()
	return {
		metrics = function(_, height) return { prizes = height - 172 } end,
	}
end
STUBS["client/Controllers/Spotlight"] = function()
	return {
		start = function() end,
		show = function(key, text) table.insert(RINGS, { key = key, text = text }) return true end,
		clear = function() end,
		current = function() return nil end,
		celebrate = function(title, detail, icon) table.insert(CELEB, { title, detail, icon }) end,
	}
end
moduleFor("client/Controllers/BujiaDialogue")
moduleFor("client/Controllers/Spotlight")
moduleFor("client/Controllers/HotbarController")

local Tutorial = load("shared/Config/Tutorial")
local GUIA = Tutorial.GUIA
local KEY = {}
for key, lines in GUIA do
	KEY[lines] = key
end
local function saidKeys(from)
	local out = {}
	for i = from or 1, #SAID do
		table.insert(out, KEY[SAID[i].lines] or "?")
	end
	return out
end
local function lastSaid()
	return SAID[#SAID] and KEY[SAID[#SAID].lines]
end
local function ringKeys(from)
	local out = {}
	for i = from or 1, #RINGS do
		table.insert(out, RINGS[i].key)
	end
	return table.concat(out, ",")
end

------------------------------------------------------------------ FRASES
print("Frases de Bujía (Config/Tutorial.GUIA)")
local tooLong, noIcon, badIcon = {}, {}, {}
for key, lines in GUIA do
	for _, line in lines do
		local plain = line[1]:gsub("%[%[PICAR%]%]", "X"):gsub("[{}]", "")
		local words = select(2, plain:gsub("%S+", ""))
		if words > 7 then
			table.insert(tooLong, key .. ": " .. line[1])
		end
		if type(line[3]) ~= "string" then
			table.insert(noIcon, key)
		elseif not ICON_NAMES[line[3]] then
			table.insert(badIcon, key .. "=" .. line[3])
		end
	end
end
check("todas las frases son cortas (7 palabras como mucho)", #tooLong == 0, table.concat(tooLong, " | "))
check("todas las frases llevan dibujo", #noIcon == 0, table.concat(noIcon, ","))
check("los dibujos existen en Shared.Icons", #badIcon == 0, table.concat(badIcon, ","))
check("explica qué hay, picar, mochila, vender, mejorar la mochila y la mina",
	GUIA.hola and GUIA.picar and GUIA.primeraRoca and GUIA.vender and GUIA.mochila and GUIA.mochilaHecha and GUIA.mina and GUIA.fin and true)

------------------------------------------------------------------ MONTAJE DEL CLIENTE
local stateRemote = make("RemoteEvent")
stateRemote.Name = "State"
stateRemote.Parent = remotesFolder
local questRemote = make("RemoteEvent")
questRemote.Name = "QuestState"
questRemote.Parent = remotesFolder
local guiaRemote = make("RemoteEvent")
guiaRemote.Name = "GuiaBujia"
local FIRED = {}
rawset(guiaRemote, "FireServer", function(_, action) table.insert(FIRED, action) end)
guiaRemote.Parent = replicated

-- Menú del engranaje (ComfortButton) con su tarjeta de opciones.
local comfort = make("ScreenGui")
comfort.Name = "Comodidad"
comfort.Parent = playerGui
local options = make("Frame")
options.Name = "Opciones"
options.Size = UDim2.fromOffset(260, 200)
options.Parent = comfort

local character = make("Model")
local root = make("Part")
root.Name = "HumanoidRootPart"
root.Position = Vector3.new(2000, 7, 30) -- en el campamento (Config/Mapas)
root.Parent = character
character.Parent = workspace
player.Character = character

local function state(t)
	return {
		coins = t.coins or 0, backpackCount = t.count or 0, backpackCapacity = t.cap or 25, drill = t.drill or 1, zones = t.zones or 1,
		upgrades = { Power = 0, Speed = 0, Backpack = t.bp or 0, Luck = 0 },
		upgradeCosts = { Power = 2, Speed = 2, Backpack = if t.cost == nil then 15 else t.cost, Luck = 3 },
	}
end
local function questState(step, progress, status)
	return { npcs = { Bujia = { status = status or "active", step = step, progress = progress or 0, goal = 5, total = 12 } } }
end
local function tick(n)
	for _ = 1, n or 1 do
		advance(0.3)
		services.RunService.Heartbeat:Fire(0.3)
	end
end
local function push(s, q, n)
	stateRemote.OnClientEvent:Fire(s)
	questRemote.OnClientEvent:Fire(q)
	tick(n or 1)
end

local BujiaGuia = load("client/Controllers/BujiaGuia")
local Guide = { } -- GuideController de verdad necesita el mundo 3D: aquí basta ver que se engancha
cache["client/Controllers/GuideController"] = Guide
moduleFor("client/Controllers/GuideController")

------------------------------------------------------------------ PARTIDA NUEVA, DE PRINCIPIO A FIN
print("Partida nueva: de la primera roca a la mina")
player:SetAttribute("GuiaBujia", "nueva")
BujiaGuia.start()
stateRemote.OnClientEvent:Fire(state({})) -- el estado llega después de que todos escuchen
questRemote.OnClientEvent:Fire(questState(1, 0))
advance(2)
tick()
check("al entrar saluda: «Soy Bujía» y a la Pradera", lastSaid() == "hola", table.concat(saidKeys(), ","))
tick(3)
check("en el campamento no manda picar", lastSaid() == "hola", table.concat(saidKeys(), ","))
root.Position = load("shared/Config/Fields")[1].area.center + Vector3.new(0, 3, 190)
tick()
check("al llegar a la Pradera: hay rocas, y cómo se pica", lastSaid() == "llegada", table.concat(saidKeys(), ","))
check("se puede saltar (botón Saltar en la caja)", skipOn == true)
check("se engancha a la tarjeta de GuideController", Guide.extra == BujiaGuia.objetivo)
check("añade la fila «Saltar la guía de Bujía» al menú del engranaje", options:FindFirstChild("GuiaBujia") ~= nil
	and options.GuiaBujia.Text == "Saltar la guía de Bujía")

local mark = #SAID
push(state({ count = 3 }), questState(1, 1))
check("primera roca: «lo que picas va a tu mochila» y aro en la mochila", lastSaid() == "primeraRoca" and RINGS[#RINGS].key == "bag",
	table.concat(saidKeys(mark + 1), ",") .. " / " .. ringKeys())
push(state({ count = 6 }), questState(1, 2), 3)
check("seguir picando no repite nada", #SAID == mark + 1, table.concat(saidKeys(mark + 1), ","))

mark = #SAID
push(state({ count = 25 }), questState(1, 4))
check("mochila llena: «Toca VENDER» y aro en el botón VENDER", lastSaid() == "llena" and RINGS[#RINGS].key == "viajeVender")

push(state({ count = 25 }), questState(2, 0))
check("5 rocas: presenta al robot y manda a vender", lastSaid() == "robot" and RINGS[#RINGS].key == "viajeVender")
check("el objetivo de la tarjeta aún es el de siempre", BujiaGuia.objetivo(questState(2, 0).npcs.Bujia, state({ count = 25 })) == nil)

mark = #SAID
push(state({ coins = 30, count = 0 }), questState(3, 30))
check("primera venta: «¡Monedas!»", lastSaid() == "monedas", table.concat(saidKeys(mark + 1), ","))
local r = #RINGS
tick()
check("después pide una mochila más grande y señala TALADROS", lastSaid() == "mochila" and RINGS[#RINGS].key == "drills", ringKeys(r + 1))
local key, head, _, _, where, place = BujiaGuia.objetivo(questState(3, 30).npcs.Bujia, state({ coins = 30 }), { shop = "Acércate y pulsa E" })
check("la tarjeta: «¡Mochila más grande!» con flecha a la al puesto de la Mochila", key == "paso3m" and head == "¡Mochila más grande!" and where == "Mochila" and place == "Taller", tostring(key))

local hud = make("ScreenGui")
hud.Name = "DrillverseHUD"
hud.Parent = playerGui
local shopFrame = make("Frame")
shopFrame.Name = "DrillShop"
shopFrame.Visible = false
shopFrame.Parent = hud
tick()
check("la tienda se abrirá en MEJORAR", shopFrame:GetAttribute("AbrirEn") == "Upgrade")
shopFrame.Visible = true
r = #RINGS
tick()
check("con la tienda abierta: aro en el botón de la Mochila", RINGS[#RINGS] and RINGS[#RINGS].key == "mochila" and RINGS[#RINGS].text == "¡Más sitio!", ringKeys(r + 1))
check("y Bujía dice «toca el botón de la mochila»", lastSaid() == "mochilaTienda")

mark = #SAID
shopFrame.Visible = false
push(state({ coins = 15, bp = 1, cap = 35 }), questState(3, 30))
check("mejora comprada: «¡Ahora caben más piedras!» y cartel grande", lastSaid() == "mochilaHecha" and CELEB[#CELEB] and CELEB[#CELEB][3] == "bag",
	table.concat(saidKeys(mark + 1), ","))
check("la tienda vuelve a abrirse como siempre", shopFrame:GetAttribute("AbrirEn") == nil)
check("la tarjeta vuelve al taladro", BujiaGuia.objetivo(questState(3, 30).npcs.Bujia, state({ coins = 15, bp = 1 })) == nil)
tick()
check("después: junta monedas para el taladro nuevo", lastSaid() == "taladro")

push(state({ coins = 5, bp = 1, cap = 35, drill = 2 }), questState(4, 0))
check("taladro comprado: «¡Ahora picas más fuerte!»", lastSaid() == "taladroHecho")
local meadow = root.Position
root.Position = Vector3.new(2000, 7, -80) -- la tienda está en el campamento
tick()
check("desde el campamento: vuelve a la Pradera", lastSaid() == "volver", lastSaid())
root.Position = meadow
tick()
check("y explica qué es una mina", lastSaid() == "mina")
check("sin aviso de terminar todavía", #FIRED == 0, table.concat(FIRED, ","))

local Fields = load("shared/Config/Fields")
local Zonas = load("shared/Zonas")
local inside = Zonas.mines(Fields[1])[1].center
root.Position = inside
check("(el punto de prueba está dentro de la mina 1)", Zonas.at(inside) ~= nil and Zonas.inMine(Zonas.at(inside), inside), tostring(inside))
mark = #SAID
tick()
check("dentro de la mina: «¡A picar!» y «¡Ya sabes jugar!»", table.concat(saidKeys(mark + 1), ",") == "dentro,fin", table.concat(saidKeys(mark + 1), ","))
check("se guarda como terminada", FIRED[#FIRED] == "hecha")
check("ya no está activa ni deja saltar", not BujiaGuia.isActive() and skipOn == false)
mark = #SAID
push(state({ count = 25, drill = 2, bp = 1 }), questState(4, 2), 5)
check("después ya no habla", #SAID == mark)

------------------------------------------------------------------ SALTAR
print("Saltar y volver a verla")
root.Position = Vector3.new(0, 5, 2000)
stateRemote.OnClientEvent:Fire(state({}))
questRemote.OnClientEvent:Fire(questState(1, 0))
BujiaGuia.restart()
check("«Ver la guía de Bujía» la vuelve a empezar", BujiaGuia.isActive() and FIRED[#FIRED] == "volver" and lastSaid() == "hola")
options.GuiaBujia.Activated:Fire() -- la fila del menú del engranaje
check("saltar: frase de despedida y se guarda", lastSaid() == "saltar" and FIRED[#FIRED] == "saltada" and not BujiaGuia.isActive())
check("la fila del menú pasa a «Ver la guía de Bujía»", options.GuiaBujia.Text == "Ver la guía de Bujía")
mark = #SAID
push(state({ count = 25 }), questState(2, 0), 5)
check("saltada, no vuelve a hablar ni a señalar", #SAID == mark)
check("saltada, la tarjeta no enseña el paso de la mochila", BujiaGuia.objetivo(questState(3, 0).npcs.Bujia, state({ coins = 50 })) == nil)

------------------------------------------------------------------ VOLVER A MITAD
print("Volver a entrar a mitad y partidas avanzadas")
stateRemote.OnClientEvent:Fire(state({ coins = 40, bp = 1 }))
questRemote.OnClientEvent:Fire(questState(3, 40))
mark = #SAID
BujiaGuia.restart()
tick(2)
local keys = table.concat(saidKeys(mark + 1), ",")
check("a mitad: «¡Hola otra vez!» y sigue por el taladro, sin repetir lo hecho", keys == "otraVez,taladro", keys)
BujiaGuia.skip()
stateRemote.OnClientEvent:Fire(state({ zones = 3, drill = 4 }))
questRemote.OnClientEvent:Fire(questState(6, 0))
check("partida avanzada (zona 3): no se le explica lo básico", BujiaGuia.begin() == false and not BujiaGuia.isActive())

stateRemote.OnClientEvent:Fire(state({ coins = 5, bp = 1, drill = 2 }))
questRemote.OnClientEvent:Fire(questState(4, 0))
BujiaGuia.restart()
tick(3)
mark = #SAID
push(state({ zones = 2, drill = 2, bp = 1 }), questState(4, 3, "ready"))
check("abre la segunda zona sin entrar en la mina: se despide y se guarda como terminada", lastSaid() == "fin" and FIRED[#FIRED] == "hecha" and not BujiaGuia.isActive(),
	table.concat(saidKeys(mark + 1), ","))

------------------------------------------------------------------ REGLAS DE LA MOCHILA
print("Cuándo toca la mochila más grande")
local P = BujiaGuia.mochilaPendiente
local q3 = questState(3, 0).npcs.Bujia
check("tras vender, con 15 monedas y sin mejora: sí", P(q3, state({ coins = 15 })))
check("con la mochila llena: primero vender", not P(q3, state({ coins = 20, count = 25 })))
check("con 14 monedas (cuesta 15): todavía no", not P(q3, state({ coins = 14 })))
check("con la mejora ya comprada: no", not P(q3, state({ coins = 40, bp = 1 })))
check("antes de la primera venta (paso 2): no", not P(questState(2, 0).npcs.Bujia, state({ coins = 5 })))
check("con la mejora al tope (coste false): no", not P(q3, state({ coins = 99, cost = false })))
check("después de la mina (paso 5): no", not P(questState(5, 0).npcs.Bujia, state({ coins = 99 })))

------------------------------------------------------------------ PRIMERA VENTA CORTA
print("Si la primera venta no llega a 15 monedas, no se atasca")
root.Position = Vector3.new(0, 5, 2000)
stateRemote.OnClientEvent:Fire(state({}))
questRemote.OnClientEvent:Fire(questState(1, 0))
BujiaGuia.restart()
tick()
mark = #SAID
push(state({ coins = 8 }), questState(3, 8))
tick(2)
keys = table.concat(saidKeys(mark + 1), ",")
check("8 monedas: «¡Monedas!» y sigue con el taladro, sin hablar de la mochila", keys == "monedas,taladro", keys)
check("la tarjeta sigue con el taladro", BujiaGuia.objetivo(questState(3, 8).npcs.Bujia, state({ coins = 8 })) == nil)
r = #RINGS
push(state({ coins = 16 }), questState(3, 16))
check("al juntar 15: ahora sí, «¿Una mochila más grande?»", lastSaid() == "mochila" and RINGS[#RINGS] and RINGS[#RINGS].key == "drills", ringKeys(r + 1))
check("y la tarjeta cambia a «¡Mochila más grande!»", BujiaGuia.objetivo(questState(3, 16).npcs.Bujia, state({ coins = 16 })) == "paso3m")
BujiaGuia.skip()

------------------------------------------------------------------ CAJA DE BUJÍA CON DIBUJO
print("BujiaDialogue de verdad: dibujo junto a la frase")
local realDialogue = loadstring("local script = ... " .. SOURCES["client/Controllers/BujiaDialogue"], "=BujiaDialogue")(moduleFor("client/Controllers/BujiaDialogue"))
setScreen(Vector2.new(1280, 720))
realDialogue.start()
realDialogue.say({ { "Toca {VENDER}.", "alegre", "sell" }, { "Sin dibujo.", "alegre" } })
services.RunService.Heartbeat:Fire(0.1)
local subs = playerGui:FindFirstChild("BujiaSubtitulos")
local badge = subs and subs:FindFirstChild("Dibujo", true)
local text = subs and subs:FindFirstChild("Texto", true)
check("la caja sale con el dibujo de la frase", badge ~= nil and badge.Visible and badge:FindFirstChild("Icono_sell", true) ~= nil)
check("el texto deja sitio al dibujo", text ~= nil and text.Size.X.Offset <= -(72 + 12 + 60))
check("letra grande para peques (22 en PC)", text ~= nil and text.TextSize == 22)
advance(12)
services.RunService.Heartbeat:Fire(0.1)
advance(12)
services.RunService.Heartbeat:Fire(0.1)
check("frase sin dibujo: se quita y el texto usa el ancho", badge ~= nil and not badge.Visible and text.Size.X.Offset == -(72 + 12), tostring(text and text.Size.X.Offset))
setScreen(Vector2.new(812, 375))
check("en móvil la letra sigue siendo legible (17)", text ~= nil and text.TextSize >= 17)

------------------------------------------------------------------ TIENDA: MARCA EN LA MEJORA MOCHILA
print("DrillShop: el botón de la mejora Mochila lleva la marca de la guía")
local DrillShop = load("client/Controllers/DrillShop")
local Drills = load("shared/Config/Drills")
local Upgrades = load("shared/Config/Upgrades")
setScreen(Vector2.new(1280, 720))
local shopGui = make("ScreenGui")
shopGui.Name = "TiendaPrueba"
shopGui.AbsoluteSize = SCREEN
shopGui.Parent = playerGui
local shop = DrillShop.create(shopGui, { request = function() end })
local up, costs, caps = {}, {}, {}
for kind in Upgrades do
	up[kind], costs[kind], caps[kind] = 0, 5, 4
end
shop.render({ coins = 10, drill = 1, drillName = Drills[1].name, power = Drills[1].power, hitsPerSecond = 2, upgrades = up, upgradeCosts = costs, upgradeCaps = caps, nextDrillPrice = Drills[2].price })
shop.frame.Visible = true
flush()
local function marked()
	local found = {}
	for _, d in playerGui:GetDescendants() do
		if d:IsA("GuiObject") and d:GetAttribute("Tutorial") == "mochila" then
			table.insert(found, d)
		end
	end
	return found
end
local function rowIcon(button)
	local row = button and button.Parent
	return row and (row:FindFirstChild("Icono_bag", true) ~= nil or row:FindFirstChild("Icono_upBag", true) ~= nil)
end
local found = marked()
check("PC: un solo botón marcado, el de la fila Mochila", #found == 1 and rowIcon(found[1]), tostring(#found))
shop.frame.Visible = false
setScreen(Vector2.new(568, 260))
shop.frame.Visible = true
flush()
found = marked()
check("móvil: la marca pasa al botón de la versión compacta", #found == 1 and rowIcon(found[1]), tostring(#found))
setScreen(Vector2.new(1280, 720))

------------------------------------------------------------------ SERVIDOR: GUARDAR SI SE SALTÓ
print("GuiaService")
local G = load("server/Services/GuiaService")
local fresh = { zones = 1, quests = {} }
check("partida nueva: «nueva»", G.estado(fresh) == "nueva" and fresh.guia.estado == "nueva")
check("partida vieja ya avanzada: «hecha» (no se le enseña)", G.estado({ zones = 3, quests = { Bujia = { step = 6 } } }) == "hecha")
check("saltar se guarda", G.apply(fresh, "saltada") == "saltada" and G.estado(fresh) == "saltada")
check("volver a verla", G.apply(fresh, "volver") == "nueva")
check("peticiones raras no cambian nada", G.apply(fresh, "dame monedas") == nil and G.apply(fresh, 12) == nil and fresh.guia.estado == "nueva")
check("dato dañado: se rehace", G.estado({ zones = 1, quests = {}, guia = { estado = "???" } }) == "nueva")
local fakeData = { zones = 1, quests = {} }
local other = make("Player")
other.__props.Parent = services.Players -- Players es una tabla en el doble
G.WAIT = 1
G.start({ get = function(p) return if p == other then fakeData else nil end })
services.Players.PlayerAdded:Fire(other)
advance(0.5)
check("al cargar pone el atributo GuiaBujia", other:GetAttribute("GuiaBujia") == "nueva")
local remote = replicated:FindFirstChild("GuiaBujia")
check("crea el remoto GuiaBujia", remote ~= nil)

print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan", 0)
end
