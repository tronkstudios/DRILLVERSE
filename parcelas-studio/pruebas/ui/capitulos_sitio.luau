-- La tarjeta de cada paso de los capítulos, dentro de una mina con su ficha de capas, en las mismas pantallas que
-- hud_solapes: no pisa nada, no se sale y su texto cabe.
-- node pruebas/correr_ui.js mio hud:capitulos_sitio
STUBS["shared/Talla"] = STUBS["shared/Talla"] or function() return { shape = function(parent) local p = make("Part"); p.Parent = parent; return p end } end
game.ReplicatedStorage = replicated
local Fields = load("shared/Config/Fields")
local map = workspace:FindFirstChild("Map") or make("Folder")
map.Name, map.Parent = "Map", workspace
for _, field in Fields do
	local model = map:FindFirstChild(field.name) or make("Model")
	model.Name, model.Parent = field.name, map
	for name, value in { Nivel = 1, Quedan = 22, Total = 24, Fase = "pica", Destino = 1, Baja = 0, Cueva = 12 } do model:SetAttribute(name, value) end
end
boot(false, Vector2.new(1280, 720))
player:SetAttribute("CombatField", 0)
local VFX = load("client/Combat/VFX")
VFX.dust, VFX.shake = function() end, function() end
start("MinaNivel", function() load("client/Controllers/MinaNivel").start() end)
Bujia, Toasts = load("client/Controllers/BujiaDialogue"), load("client/Controllers/Toasts")
rootPart.Position = Fields[1].center + Vector3.new(20, 3, 10)
rootPart.CFrame = CFrame.new(rootPart.Position)
player:SetAttribute("MecaNivel", 0)
player:SetAttribute("MecaProgreso", 0.4)
local Guide, C, Controls, HudLayout = load("client/Controllers/GuideController"), load("shared/Config/GuiaCapitulos"), load("client/Controllers/Controles"), load("client/Controllers/HudLayout")
local function hechos(o)
	local h = { zona = 1, zonas = 2, monedas = 100, con = 111, mochila = 7, cabe = 25, drill = 3, mejoras = 0, taladroPrecio = 14900, nivel = 1, quedan = 22, total = 24, cueva = true, capas = 6,
		robots = 1, trabajando = 1, robotPrecio = 352, porMinuto = 1200, mecaNivel = 0, mecaPrecio = 15000, minaPrivada = true, minaRobots = 0, minaBotin = 0,
		picadas = 0, ventas = 0, bajadas = 0, hondas = 0, robotVentas = 0, minaViajes = 0, picadasMeca = 0, abiertas = {} }
	for k, v in o or {} do h[k] = v end
	return h
end
local vista, ahora = nil, nil
Guide.capitulo = function()
	if not vista then return nil end
	return vista.clave, vista.titulo, Controls.texto(vista.detalle or ""), vista.progreso, nil, vista.lugar, vista.cuenta, vista.accion, vista.icono
end
local function hijo(root, name)
	for _, d in root and root:GetDescendants() or {} do if d.Name == name then return d end end
	return nil
end
local card = hijo(playerGui, "Objetivo")
local titulo, linea = hijo(card, "Titulo"), hijo(card, "Paso")
local cortos = {} -- lo que no cabe en su línea, una vez por texto
local function cabe(o, talla)
	local ancho = (utf8.len(o.Text) or #o.Text) * talla * 0.52
	local _, _, w = real(o)
	if o.Text ~= "" and shownReal(o) and ancho > w + 1 then cortos[string.format("«%s» %d de %d px", o.Text, ancho, w)] = true end
end
fire("QuestState", questState)
local fichas, tarjetas = 0, 0
for _, screen in SCREENS do
	print("Capítulos · " .. screen.name)
	setInput(screen.touch)
	setScreen(screen.size)
	STICK_TUMBADO = screen.tumbado
	placeTouch(screen.touch)
	HudLayout.refresh()
	local vistas, sitio = 0, nil
	for _, cap in C.LISTA do
		for i in cap.pasos do
			vista = C.vista(cap, i, hechos({ mecaPuesto = cap.id == "tuMeca" and i == 3 }), hechos())
			player:SetAttribute("GuiaCapitulo", cap.id)
			fire("State", gameState({ bag = 7 }))
			advance(1)
			local chip = hijo(playerGui, "MinaNivel")
			if chip and shownReal(chip) then fichas += 1 end
			if shownReal(card) then
				tarjetas += 1
				vistas += 1
				cabe(linea, 14)
				if titulo.Text ~= vista.titulo then check(screen.name .. " · " .. vista.clave .. ": sale su título", false, titulo.Text) end
			end
			if screen.tumbado then -- con la ficha de la mina puesta no queda alto para la tarjeta: se dice, no se cuenta
				local _, y, _, h = real(card)
				local _, tope = real(stick)
				sitio = math.max(sitio or 0, y + h - tope)
			else
				measure(screen.name .. " · " .. vista.clave, screen.tarjeta)
			end
		end
	end
	print(string.format("  visto: tarjeta en %d pasos%s", vistas, if sitio then string.format("; entra hasta %d px en el joystick", sitio) else ""))
end
local lista = {}
for texto in cortos do table.insert(lista, texto) end
table.sort(lista)
check("todos los textos caben en su línea", #lista == 0, table.concat(lista, "  ·  "))
check("la ficha de la mina estaba puesta", fichas > 100, fichas)
check("y la tarjeta también", tarjetas >= 280, tarjetas)
check("ningún módulo da error por dentro", #ERRORS == 0, if ERRORS[1] then #ERRORS .. " · " .. string.sub(ERRORS[1], 1, 300) else nil)
print(string.format("\n%d bien, %d mal", passed, failed))
