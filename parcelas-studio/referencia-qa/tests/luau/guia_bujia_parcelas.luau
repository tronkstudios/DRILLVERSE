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
STUBS["client/Controllers/Spotlight"] = function()
	return {
		start = function() end,
		show = function(key, text) table.insert(RINGS, { key = key, text = text }) return true end,
		clear = function() end,
		current = function() return nil end,
		celebrate = function(title, detail, icon) table.insert(CELEB, { title, detail, icon }) end,
	}
end
COMPACT = false
STUBS["client/Controllers/HudLayout"] = function()
	return { compact = function() return COMPACT end }
end
moduleFor("client/Controllers/HudLayout")
moduleFor("client/Controllers/BujiaDialogue")
moduleFor("client/Controllers/Spotlight")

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
check("modo parcelas encendido (Config/Parcelas.ON)", load("shared/Config/Parcelas").ON == true)
check("explica picar, mochila, vender, taladro, botas, robot, gachapón y parcelas",
	GUIA.hola and GUIA.picar and GUIA.primeraRoca and GUIA.vender and GUIA.mochila and GUIA.taladro and GUIA.botas
		and GUIA.robotCompra and GUIA.robotHecho and GUIA.gachapon and GUIA.parcelas and GUIA.fin and true)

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
root.Position = Vector3.new(0, 7, 30) -- en el campamento (Config/Mapas)
root.Parent = character
character.Parent = workspace
player.Character = character

local function state(t)
	return {
		coins = t.coins or 0, backpackCount = t.count or 0, backpackCapacity = t.cap or 25, drill = t.drill or 1, zones = t.zones or 1,
		upgrades = { Power = 0, Speed = 0, Backpack = t.bp or 0, Luck = 0, Botas = t.botas or 0 },
		upgradeCosts = { Power = 2, Speed = 2, Backpack = if t.cost == nil then 15 else t.cost, Luck = 3, Botas = 9 },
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
do -- paseo por la pantalla: cada frase con clave enciende su círculo
	local keys = {}
	for _, line in GUIA.hola do
		if line[4] then table.insert(keys, line[4]) end
	end
	check("el saludo recorre monedas, mochila, potencia, taladros, vender, robots, parcelas y plaza",
		table.concat(keys, ",") == "coins,bag,power,power,drills,viajeVender,shopRobots,viajeMinas,hub", table.concat(keys, ","))
end


------------------------------------------------------------------ PARTIDA NUEVA EN MODO PARCELAS
print("Modo parcelas: de la primera roca al primer robot")
local Fields = load("shared/Config/Fields")
local Zonas = load("shared/Zonas")
check("las zonas 1 a 4 ya no tienen mapa aparte (area)", Fields[1].area == nil and Fields[4].area == nil)
local Mapas = load("shared/Config/Mapas")
check("Mapas: solo el campamento y el Bosque Salvaje", Mapas.byId(1) == nil and Mapas.byId("hub") ~= nil)
player:SetAttribute("GuiaBujia", "nueva")
BujiaGuia.start()
stateRemote.OnClientEvent:Fire(state({}))
questRemote.OnClientEvent:Fire(questState(1, 0))
advance(2)
tick()
check("al entrar saluda y manda a picar", lastSaid() == "hola", table.concat(saidKeys(), ","))
local camp = root.Position
local parcel1 = Fields[1].center + Vector3.new(50, 3, 0)
root.Position = parcel1
check("(el punto de prueba está en la parcela 1)", Zonas.at(parcel1) == 1)
tick()
check("al llegar a la parcela: «Esta es tu parcela» y cómo se pica", lastSaid() == "llegada", table.concat(saidKeys(), ","))

local mark = #SAID
push(state({ count = 3 }), questState(1, 1))
check("primera roca: mochila y aro en la mochila", lastSaid() == "primeraRoca" and RINGS[#RINGS].key == "bag")
push(state({ count = 25 }), questState(1, 4))
check("mochila llena: «Toca VENDER»", lastSaid() == "llena" and RINGS[#RINGS].key == "viajeVender")
push(state({ count = 25 }), questState(2, 0))
check("5 rocas: sin robot regalado, «a vender»", lastSaid() == "robot" and GUIA.robot[2][1]:find("VENDER") ~= nil and RINGS[#RINGS].key == "viajeVender")
push(state({ coins = 30, count = 0 }), questState(3, 30))
check("primera venta: «¡Monedas!»", lastSaid() == "monedas")
tick()
check("después: mochila más grande en TALADROS", lastSaid() == "mochila" and RINGS[#RINGS].key == "drills")
mark = #SAID
push(state({ coins = 15, bp = 1, cap = 35 }), questState(3, 30))
check("mochila comprada", lastSaid() == "mochilaHecha", table.concat(saidKeys(mark + 1), ","))
tick()
check("junta monedas para el taladro", lastSaid() == "taladro")
root.Position = camp -- TALADROS lleva al taller del campamento
mark = #SAID
tick()
check("en el campamento explica el gachapón (una vez)", lastSaid() == "gachapon", table.concat(saidKeys(mark + 1), ","))
tick(3)
check("no lo repite", #SAID == mark + 1, table.concat(saidKeys(mark + 1), ","))

mark = #SAID
push(state({ coins = 5, bp = 1, cap = 35, drill = 2, zones = 2 }), questState(4, 0))
check("taladro comprado: «¡Ahora picas más fuerte!»", lastSaid() == "taladroHecho")
check("abrir la parcela 2 NO acaba la guía (falta el robot)", BujiaGuia.isActive() and #FIRED == 0, table.concat(FIRED, ","))
local r = #RINGS
tick()
check("explica las botas y señala TALADROS", lastSaid() == "botas" and RINGS[#RINGS] and RINGS[#RINGS].key == "drills", ringKeys(r + 1))
local hud = make("ScreenGui")
hud.Name = "DrillverseHUD"
hud.Parent = playerGui
local shopFrame = make("Frame")
shopFrame.Name = "DrillShop"
shopFrame.Visible = true
shopFrame.Parent = hud
r = #RINGS
tick()
check("con la tienda abierta: aro en el botón de las Botas", RINGS[#RINGS] and RINGS[#RINGS].key == "botas" and RINGS[#RINGS].text == "¡Corre más!", ringKeys(r + 1))
shopFrame.Visible = false
tick()
check("después: el robot, con aro en el botón Robots", lastSaid() == "robotCompra" and RINGS[#RINGS].key == "shopRobots", ringKeys(r + 1))
check("todas las frases nuevas se encolan (no se pisan)", SAID[#SAID].append == true)
mark = #SAID
push(state({ coins = 0, bp = 1, cap = 35, drill = 2, zones = 2 }), questState(5, 0))
check("robot comprado: «ya pica solo», parcelas y «¡Ya sabes jugar!»", table.concat(saidKeys(mark + 1), ",") == "robotHecho,parcelas,fin", table.concat(saidKeys(mark + 1), ","))
check("se guarda como terminada", FIRED[#FIRED] == "hecha" and not BujiaGuia.isActive())

------------------------------------------------------------------ REGLAS DEL MODO PARCELAS (sin pantalla)
print("Reglas del modo parcelas")
local Formulas = load("shared/Formulas")
local data = { zones = 1, drill = 1, upgrades = { Power = 0, Speed = 0, Backpack = 0, Luck = 0, Botas = 0 }, boardLevels = {}, missions = {}, legacy = {} }
local okPower, power1 = pcall(Formulas.basePower, data)
check("(potencia base calculable)", okPower, tostring(power1))
local need = Fields[2].requiredPower
check("parcela 2 cerrada sin potencia", not Formulas.fieldUnlocked(data, 2) or power1 >= need)
local Drills = load("shared/Config/Drills")
local strong
for id, drill in Drills do
	if drill.power >= need then
		strong = id
		break
	end
end
data.drill = strong
check("con potencia basta para abrir la parcela 2 (sin encargos)", Formulas.fieldUnlocked(data, 2), "taladro " .. tostring(strong))
check("pero no se salta parcelas: la 3 pide abrir antes la 2", not Formulas.fieldUnlocked(data, 3))
local Upgrades = load("shared/Config/Upgrades")
check("Botas en la tienda", Upgrades.Botas ~= nil and Upgrades.Botas.keep == true)
local base = Formulas.walkSpeed(data)
data.upgrades.Botas = 3
check("cada nivel de Botas suma velocidad", Formulas.walkSpeed(data) == base + 3 * Upgrades.Botas.perLevel, tostring(Formulas.walkSpeed(data)))
data.upgrades.Botas = nil
check("partida vieja sin Botas: no rompe", Formulas.walkSpeed(data) == base and Formulas.upgradeCost(data, "Botas") ~= nil)
local Quests = load("shared/Config/Quests")
local chain
for _, npc in Quests.NPCS do
	if npc.id == "Bujia" then
		chain = npc.chain
	end
end
check("Bujía: pica, vende, taladro y robot, y todo se cobra solo",
	chain[1].kind == "break" and chain[2].kind == "sell" and chain[3].kind == "drill" and chain[4].kind == "robots" and chain[4].goal == 1
		and chain[1].reward.robot == nil and chain[#chain].auto == true)

print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan", 0)
end
