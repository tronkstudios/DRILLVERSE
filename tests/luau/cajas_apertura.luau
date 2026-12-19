-- Pruebas de la apertura de cajas (Controllers/CrateOpening).
-- tests/luau/cajas_apertura.py le pone delante el doble de interfaz de tiendas_ui.luau.

------------------------------------------------------------------ DOBLES QUE FALTAN
warn = function() end -- los fallos provocados no ensucian la salida
NumberSequence = { new = function(points) return { Keypoints = points } end }
NumberSequenceKeypoint = { new = function(t, v) return { Time = t, Value = v } end }
-- task.wait() sin número es "un fotograma": aquí dura un paso del reloj de prueba (0,1 s).
local rawWait = task.wait
task.wait = function(t)
	rawWait(t or 0.1)
	return t or 0.1
end
function I:ScaleTo(scale)
	assert(scale > 0 and scale < math.huge, "escala imposible")
	self.__props.Escala = scale
end
local remoteNames = { "CrateOpened", "RobotGot" }
for _, name in remoteNames do
	local remote = make("RemoteEvent")
	remote.Name = name
	remote.Parent = remotesFolder
end
local crateOpened, robotGot = remotesFolder:FindFirstChild("CrateOpened"), remotesFolder:FindFirstChild("RobotGot")

local played, haptics, flashesOn, breakModel = {}, {}, true, nil
STUBS["client/Controllers/SoundController"] = function()
	return { play = function(name) table.insert(played, { name = name, at = clock }) return true end }
end
STUBS["client/Controllers/RockFeel"] = function()
	return {
		haptic = function(kind) table.insert(haptics, kind) end,
		count = function(n) return math.max(math.floor(n + 0.5), 1) end,
		tryFlash = function() return flashesOn end,
	}
end
STUBS["shared/Models"] = function()
	return { miner = function(id)
		assert(id ~= breakModel, "modelo roto a propósito")
		local m = make("Model")
		make("Part").Parent = m
		return m
	end }
end
for _, path in { "client/Controllers/SoundController", "client/Controllers/RockFeel", "shared/Models" } do
	moduleFor(path)
end

local Opening = load("client/Controllers/CrateOpening")
local Miners = load("shared/Config/Miners")
local Assets = load("shared/Config/Assets")
local Quests = load("shared/Config/Quests")
local Formulas = load("shared/Formulas")
Opening.start()
local gui = playerGui:FindFirstChild("DrillverseCajas")
gui.AbsoluteSize = SCREEN

local function card()
	local root = gui:FindFirstChild("Apertura")
	return root and root:FindFirstChild("Tarjeta", true), root
end
local function text(name)
	local c = card()
	return c and c:FindFirstChild(name).Text
end
local function revealsIn(list)
	local out = {}
	for _, s in list do
		if string.find(s.name, "^robot_") then
			table.insert(out, s)
		end
	end
	return out
end
local function count(root, name)
	local n = 0
	for _, d in root:GetDescendants() do
		if d.Name == name then
			n += 1
		end
	end
	return n
end
local function reset()
	advance(60)
	played, haptics = {}, {}
end
-- Avanza de 0,1 en 0,1 s hasta que se cumpla; devuelve los segundos (o nil).
local function untilTrue(limit, fn)
	local start = clock
	while clock - start < limit do
		if fn() then
			return clock - start
		end
		advance(0.1)
	end
	return nil
end
local function robotOf(rarity)
	for _, def in Miners.list do
		if def.rarity == rarity and def.currency ~= "gacha" then
			return def.id
		end
	end
	error("sin robot de rareza " .. rarity)
end

------------------------------------------------------------------ 1. PROMESAS CIERTAS
print("Promesas")
for id, crate in Quests.CRATES do
	for key in crate.odds do
		local rungs = Opening.rungs(id, key)
		local ok = rungs[#rungs] == key
		for i, rung in rungs do
			ok = ok and crate.odds[rung] ~= nil and (i == 1 or Miners.RARITY[rung].order > Miners.RARITY[rungs[i - 1]].order)
		end
		check(id .. " " .. key .. ": la luz solo pasa por rarezas de esa caja y acaba en la de verdad", ok, table.concat(rungs, " "))
	end
end
local data = { zones = 5, minerLevels = {}, legacy = {}, rebirths = 0 }
local okPower, worst = pcall(function()
	local ref = Formulas.minerPower(data, "Minibot") / Miners.byId.Minibot.interval
	for _, def in Miners.list do
		local real = Formulas.minerPower(data, def.id) / def.interval / ref
		assert(math.abs(real - Opening.minibots(def.id)) < 1e-6, def.id .. " " .. real .. " / " .. Opening.minibots(def.id))
	end
end)
check("«Pica como N Minibots» es la potencia por segundo de Formulas en todos los robots", okPower, tostring(worst))

------------------------------------------------------------------ 2. CADA RAREZA
print("Cada rareza")
local opens, totals = {}, {}
for _, case in { { "Chatarra", "C" }, { "Chatarra", "R" }, { "Chatarra", "E" }, { "Estelar", "L" }, { "Estelar", "M" } } do
	reset()
	local crateId, key = case[1], case[2]
	local id = robotOf(key)
	local def, rarity = Miners.byId[id], Miners.RARITY[key]
	crateOpened.OnClientEvent:Fire(crateId, id, "ya trabaja en tu mina", true)
	local label = crateId .. " " .. rarity.name .. ": "
	local spoiled, wrongLight = false, nil
	local allowed = {}
	for _, rung in Opening.rungs(crateId, key) do
		allowed[Miners.RARITY[rung].color] = true
	end
	local peak = 0
	local opened = untilTrue(10, function()
		if #revealsIn(played) > 0 then
			return true
		end
		spoiled = spoiled or text("Robot") ~= "" or text("Rareza") ~= "" or text("Vale") ~= "" or text("Titulo") ~= Quests.CRATES[crateId].name
		local color = card():FindFirstChild("Brillo").BackgroundColor3
		local known = color == Color3.new(1, 1, 1)
		for c in allowed do
			known = known or c == color
		end
		wrongLight = wrongLight or not known
		return false
	end)
	check(label .. "se abre y no se destripa antes", opened ~= nil and not spoiled)
	check(label .. "la luz no enseña rarezas que no tocan", not wrongLight)
	opens[key] = opened
	local _, root = card()
	peak = count(root, "Confeti")
	opens[key .. "n"] = peak
	check(label .. "suena una sola vez la rareza, al abrirse", #revealsIn(played) == 1 and string.find(revealsIn(played)[1].name, "_" .. rarity.order, 1, true) ~= nil and Assets.Sounds[revealsIn(played)[1].name] ~= nil)
	check(label .. "vibra al abrirse", haptics[#haptics] == "break")
	check(label .. "oscurece la pantalla solo si es legendario o mítico", (count(root, "Oscuro") > 0) == (rarity.order >= 5))
	advance(1.5)
	check(label .. "dice qué robot es, su rareza con estrellas, lo que vale, lo que hace y dónde está",
		text("Robot") == def.name and text("Rareza") == string.rep("★", rarity.order) .. "  " .. rarity.name and text("Vale") ~= "" and text("Hace") ~= "" and text("Donde") == "Ya trabaja en tu mina",
		text("Rareza") .. " | " .. text("Vale") .. " | " .. text("Hace") .. " | " .. text("Donde"))
	check(label .. "avisa de que es nuevo", text("Titulo") == "¡ROBOT NUEVO!")
	local closed = untilTrue(12, function() return card() == nil end)
	check(label .. "se cierra sola y no deja nada", closed ~= nil and #gui:GetChildren() == 0)
	totals[key] = opened + 1.5 + (closed or 99)
	print(string.format("      se abre a los %.1f s, dura %.1f s en total, %d confetis", opened, totals[key], peak))
end
check("cuanto más rara, más suspense y más confeti", opens.C < opens.R and opens.R < opens.E and opens.E <= opens.L and opens.L < opens.M and opens.Cn < opens.Rn and opens.Rn < opens.En and opens.En < opens.Ln and opens.Ln < opens.Mn)
check("una común no pasa de 5 s y ninguna de 12", totals.C <= 5 and totals.M <= 12)

------------------------------------------------------------------ 3. TOCAR
print("Tocar")
reset()
crateOpened.OnClientEvent:Fire("Estelar", robotOf("M"), nil, nil)
advance(0.3)
local tap = card():FindFirstChild("Tocar")
tap.Activated:Fire()
advance(0.2)
check("un toque salta el suspense", #revealsIn(played) == 1 and text("Robot") ~= "")
tap.Activated:Fire()
check("otro toque muy seguido no cierra sin querer", card() ~= nil)
advance(0.6)
check("enseguida sale ¡GENIAL!", card():FindFirstChild("Seguir").Visible == true)
check("sin datos nuevos del servidor (servidor antiguo) también funciona", text("Titulo") == "¡TE HA TOCADO!" and text("Donde") == "")
tap.Activated:Fire()
advance(0.5)
check("tocar después cierra", card() == nil)

------------------------------------------------------------------ 4. COLA Y FALLOS
print("Cola y fallos")
reset()
breakModel = robotOf("R")
for _, key in { "C", "R", "E", "C" } do
	crateOpened.OnClientEvent:Fire("Chatarra", robotOf(key), "ya trabaja en tu mina", false)
end
local most = 0
untilTrue(60, function()
	most = math.max(most, #gui:GetChildren())
	return #gui:GetChildren() == 0
end)
check("una caja a la vez", most == 1, tostring(most))
check("si una falla al dibujarse, las demás se abren igual", #revealsIn(played) == 4 and #gui:GetChildren() == 0, tostring(#revealsIn(played)))
breakModel = nil
reset()
crateOpened.OnClientEvent:Fire("Chatarra", "NoExiste")
crateOpened.OnClientEvent:Fire("Chatarra", "Minibot")
untilTrue(20, function() return #revealsIn(played) > 0 end)
check("un robot desconocido se salta", text("Robot") == "Minibot")
reset()
robotGot.OnClientEvent:Fire("Minibot", "Chatarra")
advance(0.2)
check("el aviso RobotGot de una caja no abre otra", card() == nil)
robotGot.OnClientEvent:Fire("Topo", "quest", "ya trabaja en tu mina", true)
advance(0.2)
check("el robot de un personaje sale como regalo", text("Titulo") == "¡Un regalo!")

------------------------------------------------------------------ 5. GUÍA Y MOVIMIENTO REDUCIDO
print("Guía y movimiento reducido")
reset()
player:SetAttribute("GuiaNino", true)
crateOpened.OnClientEvent:Fire("Chatarra", "Minibot", "ya trabaja en tu mina", true)
advance(0.2)
local holder = card().Parent
check("con la guía sale a un lado, pequeña y sin captar toques", holder.AnchorPoint == Vector2.new(1, 0.5) and scaleOf(holder) <= 0.45 and card():FindFirstChild("Tocar") == nil, tostring(scaleOf(holder)))
local brief = untilTrue(10, function() return card() == nil end)
check("con la guía dura menos de 3,5 s", brief ~= nil and brief < 3.3, tostring(brief))
player:SetAttribute("GuiaNino", nil)
reset()
player:SetAttribute("ReducedMotion", true)
flashesOn = false
crateOpened.OnClientEvent:Fire("Estelar", robotOf("M"), "ya trabaja en tu mina", true)
local opened = untilTrue(5, function() return #revealsIn(played) > 0 end)
local _, root = card()
check("movimiento reducido: se abre ya, sin confeti, destello ni fondo oscuro", opened ~= nil and opened < 1.2 and count(root, "Confeti") == 0 and count(root, "Destello") == 0 and count(root, "Oscuro") == 0)
check("movimiento reducido: se lee todo", text("Vale") ~= "" and string.find(text("Rareza"), "Mítico") ~= nil)
player:SetAttribute("ReducedMotion", nil)
flashesOn = true

------------------------------------------------------------------ 6. CABE EN PANTALLA
print("Tamaño")
for _, screen in { { "móvil pequeño", 667, 331 }, { "móvil", 812, 375 }, { "tableta", 1024, 768 }, { "PC", 1920, 1080 } } do
	reset()
	setScreen(Vector2.new(screen[2], screen[3]))
	crateOpened.OnClientEvent:Fire("Chatarra", robotOf("E"), "está en tu almacén (no caben más en la mina)", true)
	advance(3.5)
	local scale = scaleOf(card().Parent)
	check(screen[1] .. ": la tarjeta cabe entera", 360 * scale <= screen[2] and 454 * scale <= screen[3], string.format("%.0f de alto", 454 * scale))
	if screen[1] == "móvil" then
		local texts = {}
		for _, name in { "Titulo", "Vista", "Robot", "Rareza", "Vale", "Hace", "Donde", "Seguir" } do
			table.insert(texts, card():FindFirstChild(name))
		end
		local hits = {}
		for i = 1, #texts do
			for j = i + 1, #texts do
				if overlap(texts[i], texts[j]) then
					table.insert(hits, texts[i].Name .. "/" .. texts[j].Name)
				end
			end
		end
		check("los textos no se pisan", #hits == 0, table.concat(hits, ", "))
		local out = outside(card())
		check("nada se sale de la tarjeta", #out == 0, table.concat(out, ", "))
	end
end

print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay fallos")
end
