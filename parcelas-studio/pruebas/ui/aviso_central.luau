-- Aviso del centro de la pantalla (AvisoCentral): mochila llena y taladro que ya se puede comprar.
-- Ejecuta el código real con el doble de interfaz de tiendas_ui. No comprueba el dibujo ni el sonido reales.
os = setmetatable({ clock = function() return clock end }, { __index = os })
local Upgrades = load("shared/Config/Upgrades")
local AvisoCentral = load("client/Controllers/AvisoCentral")
local HudLayout = load("client/Controllers/HudLayout")
local MORE = Upgrades.Backpack.perLevel

local calls = {}
local function note(name) return function() table.insert(calls, name) end end
local function state(t)
	return {
		coins = t.coins or 0, backpackCount = t.count or 0, backpackCapacity = t.cap or 25, backpack = t.bag or {}, multiplier = 1, sellBonus = 1,
		drill = t.drill or 1, nextDrillName = "Taladro de mano", nextDrillPrice = if t.price == nil then 60 else t.price,
		upgradeCosts = { Backpack = if t.cost == nil then 30 else t.cost },
	}
end
local function notice()
	local gui = playerGui:FindFirstChild("DrillverseAvisoCentral")
	local found = {}
	for _, d in gui and gui:GetDescendants() or {} do
		if d.Name == "Aviso" and d:IsA("Frame") then
			table.insert(found, d)
		end
	end
	return found[#found], #found
end
local function textIn(frame, name)
	local label = frame and frame:FindFirstChild(name, true)
	return label and label.Text
end
local function count(name)
	local n = 0
	for _, s in sounds do
		if s == name then n += 1 end
	end
	return n
end
local function click(frame, name)
	local button = frame and frame:FindFirstChild(name, true)
	if button then button.Activated:Fire() end
	return button ~= nil
end

print("Aviso de mochila llena")
check("sin arrancar no enseña nada", AvisoCentral.mochila() == false)
AvisoCentral.start({ vender = note("vender"), ampliar = note("ampliar"), taladros = note("taladros") })
check("sin estado tampoco", AvisoCentral.mochila() == false)
AvisoCentral.estado(state({ count = 25 }))
check("al entrar con la mochila llena no salta solo", notice() == nil)
check("al ir a picar sí", AvisoCentral.mochila() and notice() ~= nil)
check("suena a denegado", count("bag_full") == 1, tostring(count("bag_full")))
check("lo dice claro", textIn(notice(), "Titulo") == "¡MOCHILA LLENA!", tostring(textIn(notice(), "Titulo")))
advance(1)
AvisoCentral.mochila()
check("insistir no apila avisos y vuelve a sonar", select(2, notice()) == 1 and count("bag_full") == 2)
AvisoCentral.estado(state({ count = 0 }))
advance(1)
check("al vaciarla se va solo", notice() == nil)

AvisoCentral.estado(state({ count = 24 }))
AvisoCentral.estado(state({ count = 25 }))
check("al llenarse salta solo", notice() ~= nil)
check("sin dinero no ofrece ampliar", notice():FindFirstChild("Ampliar", true) == nil)
click(notice(), "Vender")
check("un toque que llega con el aviso recién salido no cuenta", #calls == 0 and notice() ~= nil)
advance(1)
click(notice(), "Vender")
check("VENDER lleva a vender y quita el aviso", calls[1] == "vender", table.concat(calls, ","))
advance(1)
check("(quitado)", notice() == nil)
advance(1)
AvisoCentral.mochila()
advance(6)
check("se va solo a los pocos segundos", notice() == nil)

AvisoCentral.estado(state({ count = 25, coins = 40 }))
AvisoCentral.mochila()
advance(1)
check("con dinero ofrece más sitio", notice():FindFirstChild("Ampliar", true) ~= nil)
click(notice(), "Ampliar")
check("y lleva a ampliarla", calls[2] == "ampliar", table.concat(calls, ","))
advance(1)
for _, name in { "VentanaCentro", "OpenPanel", "DialogoNpc", "DescubrimientoHUD", "Cinematic", "PanelDeJuego", "Viajando" } do
	player:SetAttribute(name, true)
	check("con " .. name .. " delante no sale: avisa el carril", AvisoCentral.mochila() == false and notice() == nil)
	player:SetAttribute(name, nil)
end
AvisoCentral.mochila()
player:SetAttribute("VentanaCentro", true)
advance(1)
check("si se abre una ventana, se aparta", notice() == nil)
player:SetAttribute("VentanaCentro", nil)

print("Lo que dice de la mochila")
local text, cost = AvisoCentral.dichoMochila(state({ coins = 40 }))
check("llega: ofrece " .. MORE .. " más", cost == 30 and text:find(tostring(MORE)) ~= nil, text)
text, cost = AvisoCentral.dichoMochila(state({ coins = 3 }))
check("no llega: dice cuánto ahorrar", cost == nil and text:find("30 monedas") ~= nil, text)
text, cost = AvisoCentral.dichoMochila(state({ cost = false }))
check("al tope: el siguiente taladro", cost == nil and text:find("taladro") ~= nil, text)
text, cost = AvisoCentral.dichoMochila(state({ cost = false, price = false }))
check("al tope del todo: solo vender", cost == nil and text:find("taladro") == nil, text)

print("Aviso de taladro nuevo")
AvisoCentral.estado(state({ coins = 0 }))
advance(6)
player:SetAttribute("BujiaHabla", true)
AvisoCentral.estado(state({ coins = 60 }))
advance(2)
check("espera a que Bujía acabe de hablar", notice() == nil)
player:SetAttribute("BujiaHabla", nil)
advance(1)
check("luego lo dice", textIn(notice(), "Titulo") == "¡YA TIENES PARA UN TALADRO!", tostring(textIn(notice(), "Titulo")))
check("con su nombre y su precio", (textIn(notice(), "Texto") or ""):find("Taladro de mano, por 60 monedas") ~= nil, tostring(textIn(notice(), "Texto")))
click(notice(), "Comprar")
check("su botón lleva a comprarlo", calls[3] == "taladros", table.concat(calls, ","))
advance(1)
AvisoCentral.estado(state({ coins = 50 }))
AvisoCentral.estado(state({ coins = 60 }))
advance(3)
check("no lo repite enseguida", notice() == nil)
AvisoCentral.estado(state({ coins = 0, drill = 2, price = 900 }))
AvisoCentral.estado(state({ coins = 950, drill = 2, price = 900 }))
advance(1)
check("con el siguiente taladro avisa otra vez", notice() ~= nil)
AvisoCentral.estado(state({ coins = 950, drill = 2, price = 900, count = 25 }))
check("si se llena la mochila, manda la mochila", textIn(notice(), "Titulo") == "¡MOCHILA LLENA!", tostring(textIn(notice(), "Titulo")))
AvisoCentral.estado(state({ coins = 5, drill = 3, price = 11000 }))
advance(2)
check("sin nada pendiente no queda ninguno", notice() == nil)

print("Taladro al alcance y mochila llena a la vez")
AvisoCentral.estado(state({ coins = 5, drill = 3, price = 11000, count = 3 }))
advance(1)
AvisoCentral.estado(state({ coins = 11000, drill = 3, price = 11000, count = 25 })) -- la misma roca trae las dos cosas
advance(1)
check("primero, la mochila", textIn(notice(), "Titulo") == "¡MOCHILA LLENA!", tostring(textIn(notice(), "Titulo")))
advance(7)
check("aunque se vaya, «Ir a comprarlo» no tapa VENDER", notice() == nil, tostring(textIn(notice(), "Titulo")))
AvisoCentral.mochila()
advance(1)
click(notice(), "Vender")
advance(1)
check("ni al tocar VENDER, mientras no se venda", notice() == nil, tostring(textIn(notice(), "Titulo")))
AvisoCentral.estado(state({ coins = 11040, drill = 3, price = 11000 }))
advance(1)
check("vendida, sale el del taladro", textIn(notice(), "Titulo") == "¡YA TIENES PARA UN TALADRO!", tostring(textIn(notice(), "Titulo")))
AvisoCentral.estado(state({ coins = 5, drill = 4, price = 90000 }))
advance(2)
table.clear(calls)
for _, name in { "vender", "ampliar", "taladros" } do table.insert(calls, name) end

print("Con mando")
-- ContextActionService como el de Roblox: gana la prioridad más alta y lo que alguien se queda (Sink) llega a
-- UserInputService.InputBegan con processed = true.
local bound, cas, uis = {}, services.ContextActionService, services.UserInputService
Enum.ContextActionPriority.High.Value = 3000
cas.BindActionAtPriority = function(_, name, fn, _, priority, ...) bound[name] = { fn = fn, priority = priority, keys = { ... } } end
cas.UnbindAction = function(_, name) bound[name] = nil end
local dodges = 0
uis.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == Enum.KeyCode.ButtonB then dodges += 1 end -- como CombatController
end)
local function press(key)
	local list = {}
	for _, b in bound do
		if table.find(b.keys, key) then table.insert(list, b) end
	end
	table.sort(list, function(a, b) return a.priority > b.priority end)
	for _, phase in { Enum.UserInputState.Begin, Enum.UserInputState.End } do
		local sunk = false
		for _, b in list do
			if not sunk and b.fn("x", phase, { KeyCode = key }) ~= Enum.ContextActionResult.Pass then sunk = true end
		end
		if phase == Enum.UserInputState.Begin then uis.InputBegan:Fire({ KeyCode = key, UserInputType = Enum.UserInputType.Gamepad1 }, sunk) end
	end
end
uis.PreferredInput = Enum.PreferredInput.Gamepad
AvisoCentral.estado(state({ count = 0, price = false }))
advance(1)
press(Enum.KeyCode.ButtonB)
check("sin aviso, B sigue siendo del juego", dodges == 1, tostring(dodges))
AvisoCentral.estado(state({ count = 25, price = false }))
check("sale al llenarse", notice() ~= nil)
check("dice con qué botón se cierra", (textIn(notice(), "Pista") or ""):find("Cerrar") ~= nil, tostring(textIn(notice(), "Pista")))
local gs = services.GuiService
local function elegido() return gs.SelectedObject and gs.SelectedObject.Name end
check("VENDER ya viene elegido: basta con A", elegido() == "Vender", tostring(elegido()))
check("y la pista lo dice", (textIn(notice(), "Pista") or ""):find("Vender") ~= nil, tostring(textIn(notice(), "Pista")))
local function stick(x) uis.InputChanged:Fire({ KeyCode = Enum.KeyCode.Thumbstick1, UserInputType = Enum.UserInputType.Gamepad1, Position = Vector3.new(x, 0, 0) }, true) end
stick(0.1)
check("un roce de la palanca no lo suelta", elegido() == "Vender")
stick(0.8)
check("al andar, el mando vuelve al personaje y el aviso sigue", elegido() == nil and notice() ~= nil, tostring(elegido()))
check("y la pista cambia", (textIn(notice(), "Pista") or ""):find("Vender") == nil, tostring(textIn(notice(), "Pista")))
press(Enum.KeyCode.ButtonB)
advance(0.5)
check("B lo cierra", notice() == nil)
check("y no esquiva detrás", dodges == 1, tostring(dodges))
press(Enum.KeyCode.ButtonB)
check("cerrado, B vuelve al juego", dodges == 2, tostring(dodges))
AvisoCentral.mochila()
check("si sale mientras andas, no te para", elegido() == nil)
stick(0)
AvisoCentral.cerrar()
advance(1)
AvisoCentral.mochila()
check("parado, sale con VENDER elegido", elegido() == "Vender", tostring(elegido()))
advance(1)
press(Enum.KeyCode.ButtonB)
check("si había un botón elegido, el mando queda libre", services.GuiService.SelectedObject == nil)
advance(1)
uis.PreferredInput = Enum.PreferredInput.KeyboardAndMouse
AvisoCentral.mochila()
check("con teclado no sale la pista del mando", notice() ~= nil and textIn(notice(), "Pista") == nil)
print("Al viajar")
local rootPart = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
if not rootPart then
	player.Character = player.Character or make("Model")
	rootPart = make("Part")
	rootPart.Name, rootPart.Position, rootPart.Parent = "HumanoidRootPart", Vector3.new(), player.Character
end
local function frames(move)
	services.RunService.Heartbeat:Fire(0.016)
	rootPart.Position += move
	services.RunService.Heartbeat:Fire(0.016)
	advance(0.6)
end
frames(Vector3.new(1.5, 0, 0))
check("andar no lo quita", notice() ~= nil)
frames(Vector3.new(30, 0, 0))
check("al llegar a otro sitio se quita: no tapa la E del puesto", notice() == nil)
AvisoCentral.mochila()
advance(1)
AvisoCentral.cerrar()
advance(0.5)
check("y se puede cerrar desde fuera", notice() == nil)
uis.PreferredInput = Enum.PreferredInput.Touch

print("Medidas")
for _, size in { { "ordenador", 1366, 768 }, { "móvil", 812, 375 }, { "móvil bajo", 568, 260 }, { "vertical", 375, 700 }, { "vertical estrecho", 320, 560 } } do
	setScreen(Vector2.new(size[2], size[3]))
	local stage = playerGui:FindFirstChild("DrillverseAvisoCentral"):FindFirstChild("Centro")
	local s = HudLayout.scale()
	stage:FindFirstChildOfClass("UIScale").Scale = s
	stage.AbsoluteSize = Vector2.new(size[2], size[3])
	stage.Size = UDim2.fromOffset(size[2] / s, size[3] / s)
	AvisoCentral.estado(state({ count = 0, coins = 5, cost = 1000, price = false }))
	AvisoCentral.estado(state({ count = 25, coins = 99999, cost = 66550, price = false }))
	advance(1)
	local frame = notice()
	check(size[1] .. ": sale", frame ~= nil)
	if frame then
		local w, h = frame.Size.X.Offset * s, frame.Size.Y.Offset * s
		check(size[1] .. ": cabe en la pantalla", w <= size[2] and h <= size[3] * 0.62, string.format("%dx%d", w, h))
		local wrong = overlapsIn(frame)
		check(size[1] .. ": nada se pisa", #wrong == 0, table.concat(wrong, " | "))
		wrong = outside(frame)
		check(size[1] .. ": nada se sale", #wrong == 0, table.concat(wrong, " | "))
		for _, button in buttonsOf(frame) do
			local _, _, bw, bh = rect(button)
			check(size[1] .. ": «" .. textOf(button) .. "» se toca bien", bh * s >= 44 - 0.5 and bw * s >= 44, string.format("%.0fx%.0f", bw * s, bh * s))
			local label = button:FindFirstChildWhichIsA("TextLabel", true)
			local need = (utf8.len(label.Text) or #label.Text) * label.TextSize * 0.52
			check(size[1] .. ": «" .. label.Text .. "» cabe en su botón", need <= bw - 30 or label.TextScaled, string.format("%.0f en %.0f", need, bw))
		end
	end
	AvisoCentral.estado(state({ count = 0, price = false }))
	advance(1)
end

print(string.format("\n%d bien, %d mal", passed, failed))
if failed > 0 then
	error("hay pruebas que fallan", 0)
end
