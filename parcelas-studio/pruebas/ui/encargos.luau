-- Encargos de exploración en pantalla, con el código real: la parte de arriba de Misiones (elegir, dejar, cambiar de
-- zona, tablones), lo que dice la tarjeta del objetivo en cada caso, tamaños en móvil y mando.
os = setmetatable({ clock = function() return clock end }, { __index = os })
services.ProximityPromptService = { PromptTriggered = newSignal() }
local Fields = load("shared/Config/Fields")
for _, name in { "CrateOpening", "NpcAnimator", "Babble" } do
	STUBS["client/Controllers/" .. name] = function()
		return { start = function() end, stopTalking = function() end, startTalking = function() end, find = function() end, talk = function() end, say = function() end, stop = function() end }
	end
	moduleFor("client/Controllers/" .. name)
end
STUBS["client/Controllers/GuideController"] = function() return {} end
moduleFor("client/Controllers/GuideController")
STUBS["shared/Config/Exploracion"] = function()
	return { sitio = function(bioma, tipo)
		local at = Fields[bioma].center
		return { clave = tipo .. "_" .. bioma, nombre = if tipo == "hito" then "El Gigante a Medias" else "Mirador del Prado", pista = "Pista de " .. tipo, radio = 9,
			pos = at + (if tipo == "hito" then Vector3.new(150, 0, 0) else Vector3.new(20, 9, 0)), ruta = if tipo == "hito" then { at + Vector3.new(80, 0, 0) } else nil }
	end }
end
moduleFor("shared/Config/Exploracion")
local function remote(name, class)
	local r = remotesFolder:FindFirstChild(name) or make(class or "RemoteEvent")
	r.Name = name
	r.Parent = remotesFolder
	return r
end
local questState = remote("QuestState")
remote("QuestDialog")
remote("LevelUp")
local pedidos, respuesta = {}, true
local pide = remote("Encargos", "RemoteFunction")
pide.InvokeServer = function(_, accion, id)
	table.insert(pedidos, accion .. " " .. tostring(id))
	return respuesta
end
-- Dos tablones, como los pone el servidor.
local tablones = {}
for zona = 1, 2 do
	local prompt = make("ProximityPrompt")
	prompt.Name, prompt.Enabled = "VerEncargos", true
	prompt:SetAttribute("Bioma", zona)
	prompt:AddTag("TablonEncargos")
	prompt.Parent = workspace
	tablones[zona] = prompt
end
local character = player.Character or make("Model")
player.Character = character
local root = character:FindFirstChild("HumanoidRootPart") or make("Part")
root.Name, root.Position = "HumanoidRootPart", Vector3.new(0, 2, 0)
root.Parent = character

-- Como en el juego: sin mineral que pintar devuelve false, y sale el icono.
load("shared/Icons").setArt = function(holder, key) holder:SetAttribute("Arte", key) return key ~= nil end
setScreen(Vector2.new(1366, 768))
load("client/Controllers/QuestController").start()
local E = load("client/Controllers/EncargosController")
local Encargos = load("shared/Config/Encargos")
advance(0.2)
local datos = nil
local function estado(zones, npcs)
	return { npcs = npcs or { Bujia = { status = "active", step = 5, total = 10, text = "Abre el Bosque de Setas", progress = 0, goal = 2 } },
		zones = zones, tuercas = 40, used = 1, slots = 3, level = 2, xp = 5, xpNeed = 40, missions = {}, boardLevels = {}, encargos = datos }
end
local function manda(zones, npcs)
	questState.OnClientEvent:Fire(estado(zones, npcs))
	advance(0.1)
end
local screen = player.PlayerGui:FindFirstChild("DrillverseMisiones")
local panel, lista
for _, d in screen:GetDescendants() do
	if d.ClassName == "ScrollingFrame" then lista, panel = d, d.Parent end
end
local function abre()
	player:SetAttribute("AbrirMisiones", (player:GetAttribute("AbrirMisiones") or 0) + 1)
	advance(0.5)
end
local function filas()
	local out = {}
	for _, d in lista:GetChildren() do
		if d:IsA("GuiObject") and d.Visible then table.insert(out, d) end
	end
	table.sort(out, function(a, b) return a.LayoutOrder < b.LayoutOrder end)
	return out
end
local function textos(frame)
	local out = {}
	for _, t in frame:GetDescendants() do
		if t:IsA("TextLabel") and t.Text ~= "" then table.insert(out, t.Text) end
	end
	return table.concat(out, " | ")
end
local function nombres()
	local out = {}
	for _, f in filas() do table.insert(out, f.Name) end
	return table.concat(out, " ")
end

print("Durante la guía de Bujía")
manda(1)
abre()
check("no hay encargos en la lista", #filas() == 1, nombres())
check("ni invitan los tablones", tablones[1].Enabled == false)
abre()

print("Elegir")
datos = { hechos = {}, curso = {}, hangar = Vector3.new(200, 5, 20) }
manda(1)
check("los tablones ya invitan", tablones[1].Enabled == true)
abre()
local f = filas()
check("cabecera, tres encargos y el personaje de siempre", #f == 5 and f[1].Name == "Encargos" and f[4].Name == "Encargo3", nombres())
check("firma el personaje de la zona", textos(f[1]):find("Encargos de Abuelo Azadón | Pradera Pedrusca  ·  0 de 5", 1, true) ~= nil, textos(f[1]))
check("cada tipo lleva su dibujo", f[2]:FindFirstChild("Icono") == nil and f[3]:FindFirstChild("Icono") ~= nil)
check("con una sola zona no hay flechas", f[1]:FindFirstChild("Anterior").Visible == false)
check("cada uno dice qué hacer, qué da y «Elegir»", textos(f[2]):find("Consigue 3 de Carbón", 1, true) ~= nil and textos(f[2]):find("Elegir", 1, true) ~= nil, textos(f[2]))
f[2].Activated:Fire()
advance(0.6)
check("tocar la fila lo pide al servidor", pedidos[#pedidos] == "elige pradera_mena", pedidos[#pedidos])
check("y se cierra la ventana: a por él", not panel.Visible and player:GetAttribute("OpenPanel") == nil)
respuesta = false
abre()
filas()[3].Activated:Fire()
advance(0.6)
check("si el servidor dice que no, la ventana sigue", panel.Visible)
respuesta = true
datos = { hechos = {}, curso = { pradera_oficio = { 1, 2 }, pradera_mena = { 1, 1 } }, activo = "pradera_oficio", paso = 1, cuenta = 2, hangar = Vector3.new(200, 5, 20) }
manda(1)
f = filas()
check("el elegido sale el primero, con lo que llevas y «Dejar»", textos(f[2]):find("Rompe rocas marcadas: 3", 1, true) and textos(f[2]):find("2 / 3", 1, true) and textos(f[2]):find("Dejar", 1, true) and true, textos(f[2]))
check("los otros guardan lo suyo", textos(f[3]):find("1 / 3", 1, true) ~= nil, textos(f[3]))
f[2].Activated:Fire()
advance(0.6)
check("tocarlo otra vez lo deja y la ventana sigue", pedidos[#pedidos] == "deja pradera_oficio" and panel.Visible, pedidos[#pedidos])

print("Lo que está por cobrar va antes; la pista se puede releer")
datos = { hechos = { pradera_mena = true }, curso = {}, pista = "pradera_mena", hangar = Vector3.new(200, 5, 20) }
manda(1, { Bujia = { status = "ready", step = 5, total = 10, text = "x", progress = 2, goal = 2 }, Chispa = { status = "active", step = 1, total = 3, text = "y", progress = 0, goal = 2, repeatable = true } })
f = filas()
check("primero cobrar, luego los encargos y al final lo demás", f[1].Name ~= "Encargos" and f[2].Name == "Encargos" and f[#f].Name ~= "Pista", nombres())
check("la pista está debajo", f[#f - 1].Name == "Pista" and textos(f[#f - 1]) == "Pista: " .. Encargos.byId.pradera_mena.pista, textos(f[#f - 1]))
check("y cuenta 1 de 5", textos(f[2]):find("1 de 5", 1, true) ~= nil, textos(f[2]))
abre()

print("Varias zonas")
manda(3)
abre()
f = filas()
check("sin encargo puesto, la zona más nueva", textos(f[1]):find("Playa de Coral", 1, true) ~= nil, textos(f[1]))
f[1]:FindFirstChild("Siguiente").Activated:Fire()
check("la flecha da la vuelta: Pradera", textos(filas()[1]):find("Pradera", 1, true) ~= nil, textos(filas()[1]))
f[1]:FindFirstChild("Anterior").Activated:Fire()
f[1]:FindFirstChild("Anterior").Activated:Fire()
check("y hacia atrás: Bosque de Setas", textos(filas()[1]):find("Bosque de Setas", 1, true) ~= nil, textos(filas()[1]))
abre()
services.ProximityPromptService.PromptTriggered:Fire(tablones[1], player)
advance(0.5)
check("el tablón abre los de su zona", panel.Visible and textos(filas()[1]):find("Pradera", 1, true) ~= nil and player:GetAttribute("OpenPanel") == "Misiones", textos(filas()[1]))
abre()
datos = { hechos = {}, curso = {}, activo = "setas_mena", paso = 1, cuenta = 0 }
manda(3)
abre()
check("con uno puesto, desde la plaza se abre por su zona", textos(filas()[1]):find("Bosque de Setas", 1, true) ~= nil, textos(filas()[1]))
abre()
root.Position = Fields[3].center + Vector3.new(0, 2, 0)
abre()
check("y desde otra parcela, por la que pisas: cambiar son dos toques", textos(filas()[1]):find("Playa de Coral", 1, true) ~= nil, textos(filas()[1]))
abre()
root.Position = Vector3.new(0, 2, 0)

print("Tarjeta del objetivo")
local how = { pick = "Mantén el clic sobre la roca" }
local bolsa = { backpackCount = 3, backpackCapacity = 25 }
local function pon(id, paso, cuenta, at)
	datos = { hechos = {}, curso = {}, activo = id, paso = paso, cuenta = cuenta, hangar = Vector3.new(200, 5, 20) }
	manda(12)
	root.Position = at
	return table.pack(E.objetivo(bolsa, how))
end
local plaza = Vector3.new(0, 2, 0)
local setas = Fields[2].center + Vector3.new(0, 2, 0)
local r = pon("setas_mena", 1, 0, plaza)
check("desde la plaza: viajar", r[2] == "Viaja al Bosque de Setas" and r[3] == "Toca PARCELAS" and r[5] == nil, tostring(r[2]))
r = pon("setas_mena", 1, 0, Fields[2].center + Vector3.new(-120, 0, 0))
check("en la avenida, junto al arco: entrar andando", r[2] == "Entra por el arco" and r[5] and r[5].Position == Fields[2].center + Vector3.new(-68, 0, 0), tostring(r[2]))
check("siempre la misma clave: cambiar de encargo no se celebra como un paso", r[1] == "encargo")
r = pon("setas_mena", 1, 1, setas)
check("en la zona, sin ese mineral a la vista: seguir picando", r[2] == "Consigue Esporita" and r[5] == "Roca" and r[7] == "1 / 3", tostring(r[2]) .. " " .. tostring(r[7]))
local function piedra(id, zona, at, attrs)
	local rock = make("Part")
	rock.Position = at
	rock:SetAttribute("RockId", id)
	rock:SetAttribute("FieldId", zona)
	for k, v in attrs or {} do rock:SetAttribute(k, v) end
	rock:AddTag("Rock")
	rock.Parent = workspace
	return rock
end
piedra("Musgorita", 2, setas + Vector3.new(4, 0, 0))
piedra("Esporita", 1, setas + Vector3.new(5, 0, 0))
piedra("Esporita", 2, setas + Vector3.new(6, 0, 0), { Starter = true })
local lejos, cerca = piedra("Esporita", 2, setas + Vector3.new(40, 0, 0)), piedra("Esporita", 2, setas + Vector3.new(20, 0, 0))
r = pon("setas_mena", 1, 1, setas)
check("con él a la vista: la flecha va al más cercano de esa zona", r[5] == cerca and r[3] == how.pick)
r = pon("setas_oficio", 1, 0, setas)
check("el truco sin nada que señalar: lo explica", r[5] == nil and r[3] == Fields[2].hint, tostring(r[3]))
local mini = piedra("Musgorita", 2, setas + Vector3.new(9, 0, 0), { Mini = true })
r = pon("setas_oficio", 1, 0, setas)
check("y si brota una mini roca, la señala", r[5] == mini and r[2] == "Rompe mini rocas de esporas")
r = pon("setas_mena", 1, 1, Fields[3].center + Vector3.new(0, 2, 0))
check("si entras por tu cuenta en otra parcela, no te pide volver", r[1] == nil, tostring(r[2]))
respuesta = true
if not panel.Visible then abre() end
filas()[2].Activated:Fire()
advance(0.6)
r = pon("setas_mena", 1, 1, Fields[3].center + Vector3.new(0, 2, 0))
check("pero si lo has elegido allí, dice a dónde ir", r[2] == "Viaja al Bosque de Setas", tostring(r[2]))
r = pon("setas_mena", 1, 1, Fields[4].center + Vector3.new(0, 2, 0))
check("y en una tercera, otra vez no", r[1] == nil, tostring(r[2]))
local mapa = workspace:FindFirstChild("Map") or make("Folder")
mapa.Name, mapa.Parent = "Map", workspace
local modelo = make("Model")
modelo.Name, modelo.Parent = Fields[2].name, mapa
modelo:SetAttribute("Nivel", 1)
modelo:SetAttribute("Quedan", 4)
r = pon("setas_fondo", 1, 0, setas)
check("el fondo: primero bajar, con las rocas que quedan", r[2] == "Baja a la capa 3" and r[3]:find("quedan 4", 1, true) ~= nil and r[5] == "Roca", tostring(r[2]) .. " / " .. tostring(r[3]))
modelo:SetAttribute("Nivel", 3)
r = pon("setas_fondo", 1, 2, setas)
check("y ya abajo, picar", r[2] == "Pica las rocas de aquí" and r[7] == "2 / 5", tostring(r[2]))
r = pon("setas_paseo", 1, 0, setas)
check("el paseo: primero el mirador, con flecha", r[2] == "Sube al mirador" and r[5] and r[5].Position == Fields[2].center + Vector3.new(20, 9, 0), tostring(r[2]))
r = pon("setas_paseo", 2, 0, setas)
check("luego el hito, por su camino a pie", r[2] == "Busca El Gigante a Medias" and r[5].Position == Fields[2].center + Vector3.new(80, 0, 0), tostring(r[5] and r[5].Position))
check("y la luciérnaga de Exploración, al mismo sitio", player:GetAttribute("GuiaRuta") == "hito_2", tostring(player:GetAttribute("GuiaRuta")))
r = pon("setas_mena", 1, 1, Fields[2].center + Vector3.new(0, 2, 0))
check("en otro encargo, la luciérnaga queda libre", player:GetAttribute("GuiaRuta") == nil, tostring(player:GetAttribute("GuiaRuta")))
r = pon("setas_paseo", 2, 0, Fields[2].center + Vector3.new(84, 2, 0))
check("y en el desvío, ya al sitio", r[5].Position == Fields[2].center + Vector3.new(150, 0, 0))
r = pon("cumbre_paseo", 1, 0, plaza)
check("si está lejos, viajar y sin flecha", r[2] == "Viaja a la Cumbre de la Tormenta" and r[5] == nil, tostring(r[2]))
r = pon("pradera_hangar", 1, 0, plaza)
check("el hangar: flecha desde la plaza", r[2] == "Visita el hangar" and r[5] and r[5].Position == Vector3.new(200, 5, 20), tostring(r[2]))
bolsa = { backpackCount = 25, backpackCapacity = 25 }
r = pon("setas_mena", 1, 1, setas)
check("mochila llena: antes, vender", r[1] == nil)
bolsa = { backpackCount = 3, backpackCapacity = 25 }
datos = { hechos = {}, curso = {} }
manda(12)
check("sin encargo puesto, la tarjeta de siempre", E.objetivo(bolsa, how) == nil)
check("la guía lo tiene conectado", load("client/Controllers/GuideController").encargo == E.objetivo)

print("Tamaños: nada se corta y todo se toca bien")
local function escala(o)
	local s = 1
	while o do
		local z = o:FindFirstChildOfClass("UIScale")
		if z then s *= z.Scale end
		o = o.Parent
	end
	return s
end
for _, size in { { "1920x1080", 1920, 1080 }, { "1280x720", 1280, 720 }, { "705x338", 705, 338 }, { "568x320", 568, 320 }, { "360x696", 360, 696 } } do
	setScreen(Vector2.new(size[2], size[3]))
	advance(0.3)
	local malos, chicos = {}, {}
	local s = escala(panel)
	for zona = 1, 12 do
		datos = { hechos = { [Encargos.deBioma(zona)[1].id] = true }, curso = {}, activo = Encargos.deBioma(zona)[2].id, paso = 1, cuenta = 0, pista = Encargos.deBioma(zona)[1].id, hangar = Vector3.new(200, 5, 20) }
		manda(12)
		if not panel.Visible then abre() end
		panel.Visible = false
		panel.Visible = true
		advance(0.2)
		for _, row in filas() do
			if row.Name:find("^Encargo") or row.Name == "Pista" then
				for _, t in row:GetDescendants() do
					if t:IsA("TextLabel") and t.Text ~= "" then
						local w, h = t.AbsoluteSize.X, t.AbsoluteSize.Y -- el simulador da el tamaño sin la escala de la ventana
						local limit = t:FindFirstChildOfClass("UITextSizeConstraint")
						local px = math.min(limit and limit.MaxTextSize or 100, h / 1.12)
						local n = utf8.len(t.Text)
						-- El tamaño mayor con el que cabe, con las líneas que admite la caja.
						while px > 6 and (t.TextWrapped and math.ceil(n * px * 0.54 / w) or n * px * 0.54 / w) * px * 1.12 > h do px -= 0.5 end
						if not t.TextWrapped and n * px * 0.54 > w then px = w / n / 0.54 end
						if px * s < 8.5 then table.insert(malos, string.format("«%s» a %.1f", t.Text, px * s)) end
					end
				end
				if row:IsA("GuiButton") and row.AbsoluteSize.Y * s < 43.5 then table.insert(chicos, row.Name) end
			end
		end
	end
	check(size[1] .. ": letra legible en las 12 zonas", #malos == 0, table.concat(malos, " · "))
	check(size[1] .. ": filas de 44 px o más", #chicos == 0, table.concat(chicos, ","))
end

print("Con mando")
setScreen(Vector2.new(1366, 768))
abre()
local input, guiService = services.UserInputService, services.GuiService
input.PreferredInput = Enum.PreferredInput.Gamepad
guiService.GetPropertyChangedSignal = guiService.GetPropertyChangedSignal or function() return { Connect = function() end } end
load("client/Controllers/PanelNav").start()
local function activa()
	for _, d in screen:GetDescendants() do
		if d:IsA("GuiButton") then d.Active = true end
	end
end
local function late()
	for _ = 1, 4 do services.RunService.Heartbeat:Fire(0.1) end
	advance(0.1)
end
activa()
if not panel.Visible then abre() end
late()
for _, row in filas() do
	if row:IsA("GuiButton") then
		guiService.SelectedObject = row
		late()
		if guiService.SelectedObject ~= row then check("fila " .. row.Name .. " se queda elegida", false) end
	end
end
check("todas las filas se pueden elegir", true)
local derecha = filas()[1]:FindFirstChild("Siguiente")
guiService.SelectedObject = derecha
derecha.Activated:Fire()
late()
check("al cambiar de zona, el mando sigue en la flecha", guiService.SelectedObject == derecha and derecha.Visible)

print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan", 0)
end
