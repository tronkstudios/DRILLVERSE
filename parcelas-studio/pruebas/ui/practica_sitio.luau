-- La pantalla de la sala de práctica y el botón de entrar, en todas las pantallas: nada se pisa, nada se sale, todo
-- se toca con el dedo y los textos se leen. Se ejecuta como hud:practica_sitio.
os = setmetatable({ clock = function() return clock end }, { __index = os })
game.ReplicatedStorage = replicated
boot(false, Vector2.new(1280, 720))
fire("QuestState", questState)
fire("State", gameState())
local PANTALLAS = table.clone(SCREENS)
table.insert(PANTALLAS, { name = "tele con mando 1920x1080", size = Vector2.new(1920, 1080), touch = false, pad = true })
table.insert(PANTALLAS, { name = "móvil 705x338", size = Vector2.new(705, 338), touch = true })
table.insert(PANTALLAS, { name = "móvil vertical 360x696", size = Vector2.new(360, 696), touch = true })
local function pon(screen)
	setInput(screen.touch)
	if screen.pad then UIS_PAD() end
	setScreen(screen.size)
	placeTouch(screen.touch)
end
local uis = game:GetService("UserInputService")
function UIS_PAD() uis.PreferredInput = Enum.PreferredInput.Gamepad end
-- La letra más grande con la que un texto cabe en su caja (Roblox encoge hasta que cabe).
local function letra(label, w, h)
	local text = string.gsub(tostring(label.Text), "<[^>]+>", "")
	local n = utf8.len(text) or #text
	local tope = label:FindFirstChildOfClass("UITextSizeConstraint")
	for size = (if tope then tope.MaxTextSize else 30), 6, -1 do
		local por = math.max(1, math.floor(w / (size * 0.53)))
		if math.ceil(n / por) * size * 1.12 <= h then return size end
	end
	return 5
end
local function choques(name, solo)
	local list, bad = pieces(), {}
	for i, a in list do
		for j = i + 1, #list do
			local b = list[j]
			local ours = string.find(a.name, "^" .. solo) or string.find(b.name, "^" .. solo)
			if ours and hits(a, b) and not ((a.name == "TouchGui/DynamicThumbstickFrame" or b.name == "TouchGui/DynamicThumbstickFrame")) then
				table.insert(bad, describe(a) .. " con " .. describe(b))
			end
		end
	end
	check(name .. ": nada se pisa", #bad == 0, table.concat(bad, " | "))
end

------------------------------------------------------------------ FUERA: EL BOTÓN DE ENTRAR
local Practicar = load("client/Controllers/PracticaController")
local UiKit = load("client/Controllers/UiKit")
local entrada = make("ScreenGui")
entrada.Name, entrada.Parent = "PracticaEntrada", playerGui
local boton = UiKit.button(entrada, { Name = "Practicar", Size = UDim2.fromOffset(124, 44), AnchorPoint = Vector2.new(1, 0.5) }, "PRACTICAR", UiKit.COLORS.blue, nil, function() end)
for _, screen in PANTALLAS do
	pon(screen)
	entrada.AbsoluteSize = screen.size
	advance(1)
	local px, py, ancho = Practicar.sitioBoton(screen.size.X, screen.size.Y)
	boton.frame.Position, boton.frame.Size = UDim2.fromOffset(px, py), UDim2.fromOffset(ancho, 44)
	local x, y, w, h = real(boton.frame)
	check(screen.name .. ": el botón de entrar cabe", x >= 0 and y >= 0 and x + w <= screen.size.X and y + h <= screen.size.Y, string.format("(%d,%d %dx%d)", x, y, w, h))
	choques(screen.name .. ", fuera", "PracticaEntrada")
end

------------------------------------------------------------------ DENTRO
-- La sala apaga las demás pantallas y las vuelve a apagar si alguien las enciende (PracticaSala).
local function aparta()
	for _, gui in playerGui:GetChildren() do
		if gui.ClassName == "ScreenGui" and gui.Name ~= "TouchGui" and gui.Name ~= "PracticaCombate" then gui.Enabled = false end
	end
end
local none = function() end
local Hud = load("client/Controllers/PracticaHud")
local Practica = load("shared/Config/Practica")
local enemy = make("Model")
enemy:SetAttribute("HP", 200) enemy:SetAttribute("MaxHP", 400) enemy:SetAttribute("EnemyName", Practica.RIVAL.nombre)
for _, tienda in { false, true } do
	for _, screen in PANTALLAS do
		pon(screen)
		local hud = Hud.nuevo({ salir = none, tienda = if tienda then none else nil, rival = none, ritmo = none, saltar = none, mantener = none,
			barra = { begin = none, stop = none, guard = none, lower = none, dodge = none, special = none, cycle = none } })
		hud.gui.AbsoluteSize = screen.size
		hud:coloca()
		hud:teclas()
		local name = screen.name .. (if tienda then " con tienda" else "")
		local peor, cual = 99, ""
		for i = 1, #Practica.PASOS + 1 do
			local paso = Practica.PASOS[i] or Practica.FIN
			hud:pon({ modo = Practica.MODOS[(i - 1) % #Practica.MODOS + 1], ritmo = Practica.RITMOS[(i - 1) % 3 + 1], paso = paso, cuenta = 0, racha = 3, mejor = 12 })
			hud.barra.render({ target = if hud.enana then nil else enemy, count = 1, inReach = true, combo = 1, tip = "Golpea sin soltar: barrido", names = { "GOLPE", "GUARDIA", "ESQUIVA", "Sismo" }, lesson = paso.boton,
				left = { 0, 0, 0, 0 }, duration = { 1, 1, 1, 1 } })
			advance(0.5)
			aparta()
			choques(name .. ", paso " .. i, "PracticaCombate")
			for _, part in { "Titulo", "Texto", "Cuenta" } do
				local label = hud.tarjeta:FindFirstChild(part)
				local _, _, w, h, s = real(label)
				local size = letra(label, w, h)
				if label.Text ~= "" and size < peor then peor, cual = size, part .. " «" .. string.gsub(label.Text, "<[^>]+>", "") .. "»" end
			end
			for _, item in hud.botones do
				local _, _, w, h = real(item.boton.label)
				local size = letra(item.boton.label, w, h)
				if size < peor then peor, cual = size, item.boton.label.Text end
			end
		end
		check(name .. ": los textos se leen (12 px o más)", peor >= 12, peor .. " " .. cual)
		for _, p in pieces() do
			if string.find(p.name, "^PracticaCombate") then
				check(name .. ": dentro " .. p.name, p.x >= 0 and p.y >= -1 and p.x + p.w <= screen.size.X + 1 and p.y + p.h <= screen.size.Y + 1, describe(p))
			end
		end
		for _, item in hud.botones do
			local _, _, w, h = real(item.boton.frame)
			check(name .. ": se toca " .. item.spec[1], w >= 60 and h >= 44, string.format("%dx%d", w, h))
		end
		-- El personaje y el rival están en el centro: la tarjeta no baja hasta ahí.
		local x, y, w, h = real(hud.tarjeta)
		check(name .. ": la tarjeta no tapa el centro", y + h < screen.size.Y * 0.5 or x + w <= screen.size.X / 2 - 16, string.format("%d de %d", y + h, screen.size.Y))
		print(string.format("%-34s letra más pequeña %d (%s), tarjeta hasta %d%%", name, peor, cual, (y + h) / screen.size.Y * 100))
		hud:quita()
	end
end
for _, e in ERRORS do print("  · " .. string.sub(e, 1, 300)) end
print(string.format("\n%d comprobaciones bien, %d mal", passed, failed))
if failed > 0 then error("hay fallos") end
