-- Subtítulos de Bujía: caja pequeña abajo en el centro, con su retrato 3D y texto letra a letra.
--   * No bloquea nada: se puede andar y picar mientras habla, también tocando encima de la caja.
--     Solo el retrato es botón: muestra la frase entera y, si ya lo está, pasa a la siguiente.
--     Con mando, cruceta derecha (mantenerla un segundo salta el tutorial). Si no, pasa sola.
--   * Se aparta mientras hay una ventana, una caja de robot o un diálogo de personaje.
--   * Con «menos movimiento» el texto sale entero y la caja no se desliza.
--   * Cada frase puede llevar un dibujo grande a la derecha ({ texto, gesto, dibujo }, nombre de
--     Shared.Icons): los niños que aún no leen entienden la frase por el dibujo (BujiaGuia).
-- Uso: say(lista de { texto, gesto, dibujo? }, opciones) · clear() · onSkip = función del botón Saltar.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ContextActionService = game:GetService("ContextActionService")

local Tutorial = require(ReplicatedStorage:WaitForChild("Shared").Config.Tutorial)
local IconosTexto = require(ReplicatedStorage.Shared:WaitForChild("IconosTexto"))
local NpcAnimator = require(script.Parent.NpcAnimator)
local SoundController = require(script.Parent.SoundController)
local Ui = require(script.Parent.Ui)
local Hotbar = require(script.Parent.HotbarController)

local player = Players.LocalPlayer
local RGB = Color3.fromRGB
local BACK, INK, WHITE, ORANGE = RGB(16, 24, 36), RGB(10, 16, 26), RGB(250, 250, 252), RGB(255, 140, 40)
local GOLD = "#FFD65A"

local BujiaDialogue = {}
BujiaDialogue.onSkip = nil

local gui, box, body, skip, hint, view, camera
local badge -- dibujo grande de la frase (a la derecha del texto)
local badgeSize, portraitSize = 0, 72
local drawnFace -- cara dibujada: se ve mientras el personaje 3D no haya llegado (lejos, streaming)
local head, lids, baseView = nil, {}, CFrame.new()
local queue = {}
local current = nil -- { text, mood, typing, shown, total, doneAt, life }
local token = 0
local skipArmed = 0
local visible = false
local home = UDim2.new()
local placeTimer = 0
local skipAllowed = false

------------------------------------------------------------------ TEXTO
local function inputNames()
	local preferred = UserInputService.PreferredInput
	if preferred == Enum.PreferredInput.Touch then
		return Tutorial.INPUT.Touch, "Touch"
	elseif preferred == Enum.PreferredInput.Gamepad then
		return Tutorial.INPUT.Gamepad, "Gamepad"
	end
	return Tutorial.INPUT.KeyboardAndMouse, "KeyboardAndMouse"
end

function BujiaDialogue.device()
	local _, name = inputNames()
	return name
end

-- "{palabra}" en dorado y "[[ACCION]]" según el dispositivo. plain = sin color.
function BujiaDialogue.format(text, plain)
	local names = inputNames()
	text = text:gsub("%[%[(%u+)%]%]", function(key)
		return names[key] or key
	end)
	local out = text:gsub("{(.-)}", if plain then "%1" else '<font color="' .. GOLD .. '">%1</font>')
	return out
end

------------------------------------------------------------------ RETRATO
-- Copia la cabeza del personaje del mapa. Si aún no ha llegado (streaming), se reintenta.
local function buildPortrait()
	if head and head.Parent then
		return true
	end
	local model = NpcAnimator.find("Bujia")
	local source = model and model:FindFirstChild("Head")
	if not source or not source:FindFirstChildWhichIsA("BasePart", true) then
		return false
	end
	head = source:Clone()
	lids = {}
	for _, part in head:GetDescendants() do
		if part:IsA("BasePart") and part.Name == "Lid" then
			part.Transparency = 1
			table.insert(lids, part)
		end
	end
	head.Parent = view
	if drawnFace then
		drawnFace.Visible = false
	end
	local face = head:FindFirstChild("Head", true)
	local center, size = head:GetBoundingBox()
	local look = face and face:IsA("BasePart") and face.CFrame.LookVector or Vector3.new(0, 0, -1)
	local target = center.Position - Vector3.new(0, size.Y * 0.05, 0)
	baseView = CFrame.lookAt(target + look * (size.Magnitude * 0.95 + 1) + Vector3.new(0, size.Y * 0.1, 0), target)
	camera.CFrame = baseView
	return true
end

local nextBlink, blinkUntil = 0, 0
local function animatePortrait(now)
	if not head then
		return
	end
	if now > nextBlink then
		blinkUntil = now + 0.12
		nextBlink = now + 2 + math.random() * 3
	end
	for _, lid in lids do
		lid.Transparency = if now < blinkUntil or (current and current.mood == "enfado" and not current.typing) then 0 else 1
	end
	if Ui.reducedMotion() then
		camera.CFrame = baseView
		return
	end
	local mood = current and current.mood or "alegre"
	local talking = current and current.typing
	local bob = if talking then math.abs(math.sin(now * 13)) * 0.09 else math.sin(now * 1.6) * 0.04
	local tilt, zoom = 0, 0
	if mood == "pensar" then
		tilt = math.rad(9) + math.sin(now * 1.2) * math.rad(2)
	elseif mood == "enfado" then
		tilt = math.sin(now * 18) * math.rad(if talking then 2.5 else 0)
		zoom = 0.35
	elseif mood == "asombro" then
		zoom = 0.55
		bob *= 1.6
	else
		tilt = math.sin(now * 3) * math.rad(4)
	end
	camera.CFrame = baseView * CFrame.new(0, -bob, -zoom) * CFrame.Angles(0, 0, tilt)
end

------------------------------------------------------------------ SITIO EN PANTALLA
-- Encima de la barra de herramientas y entre el joystick y el botón de saltar.
-- Lo que la caja de Bujía no debe tapar (en coordenadas de pantalla): el botón de saltar táctil,
-- la habilidad, los botones de combate, los del Brainbot pilotado y la columna derecha (tarjeta
-- del objetivo, copos, premios, encargos de la zona y avisos).
local function obstacles()
	local list = {}
	local playerGui = player:FindFirstChild("PlayerGui")
	if not playerGui then
		return list
	end
	local function add(object)
		if object:IsA("GuiObject") and object.Visible and object.AbsoluteSize.X > 0 and object.AbsoluteSize.Y > 0 then
			local p, z = object.AbsolutePosition, object.AbsoluteSize
			table.insert(list, { p.X, p.Y, p.X + z.X, p.Y + z.Y })
		end
	end
	local touchGui = playerGui:FindFirstChild("TouchGui")
	local frame = touchGui and touchGui.Enabled and touchGui:FindFirstChild("TouchControlFrame")
	local jump = frame and frame:FindFirstChild("JumpButton")
	if jump then
		add(jump)
	end
	for _, name in { "AbilityHud", "CombatHud", "PilotoBrainbot" } do
		local hud = playerGui:FindFirstChild(name)
		if hud and hud:IsA("ScreenGui") and hud.Enabled ~= false then
			for _, child in hud:GetChildren() do
				if child:IsA("GuiButton") or (name == "AbilityHud" and child:IsA("TextLabel")) then
					add(child)
				end
			end
		end
	end
	local hud = playerGui:FindFirstChild("DrillverseHudDerecha")
	local column = hud and hud:FindFirstChild("ColumnaDerecha")
	if column and column.Visible then
		for _, child in column:GetChildren() do
			if child.Name == "Eventos" or child.Name == "Avisos" then
				if child.Visible then
					for _, item in child:GetChildren() do
						add(item)
					end
				end
			else
				add(child)
			end
		end
	end
	return list
end

-- Mejor hueco horizontal en la franja [top, bottom]: el tramo libre más cercano al centro que
-- deje al menos minWidth. Devuelve el centro y el ancho, o nil si no cabe.
local function freeSpan(list, screenW, top, bottom, width, minWidth)
	local blocked = {}
	for _, o in list do
		if o[2] < bottom + 6 and o[4] > top - 6 then
			table.insert(blocked, { o[1] - 8, o[3] + 8 })
		end
	end
	table.sort(blocked, function(a, b) return a[1] < b[1] end)
	local best, bestDistance
	local cursor = 10
	local function consider(a, b)
		if b - a >= minWidth then
			local w = math.min(width, b - a)
			local center = math.clamp(screenW / 2, a + w / 2, b - w / 2)
			local distance = math.abs(center - screenW / 2) - w * 0.01 -- a igualdad, el más ancho
			if not best or distance < bestDistance then
				best, bestDistance = { center, w }, distance
			end
		end
	end
	for _, span in blocked do
		consider(cursor, math.min(span[1], screenW - 10))
		cursor = math.max(cursor, span[2])
	end
	consider(cursor, screenW - 10)
	return best
end

-- Sitio de la caja: abajo en el centro, siempre por encima de las cartas de recompensa de la roca
-- (salen a la vez que Bujía en el tutorial) y apartada de los botones de la derecha. Si algo la
-- tapa, primero se corre a un lado o se estrecha; si no cabe, sube por encima. Antes iba fija y
-- tapaba las cartas, la habilidad, los botones de combate y los copos (tests/luau/hud_solapes.py,
-- 19-12). Se recoloca al cambiar la pantalla, en cada frase y cada medio segundo mientras se ve.
local function place()
	local size = workspace.CurrentCamera.ViewportSize
	if gui and gui.AbsoluteSize.X > 0 and gui.AbsoluteSize.Y > 0 then
		size = gui.AbsoluteSize
	end
	local hud = math.clamp(math.min(size.X / 1000, size.Y / 600), 0.5, 1.25) -- escala del resto del HUD
	local narrow = size.X < 560 -- móvil en vertical
	local small = size.Y < 500 or narrow
	local width = if narrow then size.X - 20 else math.clamp(size.X * 0.46, 320, 600)
	local bottom = (18 + 78 * 1.1 + if small then 20 else 26) * hud + (if small then 2 else 8)
	if narrow then
		bottom = math.max(bottom, 190) -- por encima de los mandos táctiles
	end
	-- Por encima de las cartas de recompensa (54 px de alto como mucho) con 8 px de aire.
	bottom = math.max(bottom, Hotbar.metrics(size.X, size.Y).prizes + 54 + 8)
	local portrait = if small then 46 else 72
	local boxHeight = math.max(if box.AbsoluteSize.Y > 0 then box.AbsoluteSize.Y else 0, portrait + 20)
	local list = obstacles()
	local minWidth = math.min(if small then 250 else 300, size.X - 20)
	local spot = freeSpan(list, size.X, size.Y - bottom - boxHeight, size.Y - bottom, width, minWidth)
	if not spot then
		-- Sube por encima de lo que la tapa (de lo más bajo a lo más alto) sin pasar de media pantalla.
		local tops = {}
		for _, o in list do
			if size.Y - o[2] + 8 > bottom then
				table.insert(tops, size.Y - o[2] + 8)
			end
		end
		table.sort(tops)
		for _, raised in tops do
			if size.Y - raised - boxHeight < size.Y * 0.3 then
				break
			end
			spot = freeSpan(list, size.X, size.Y - raised - boxHeight, size.Y - raised, width, minWidth)
			if spot then
				bottom = raised
				break
			end
		end
	end
	local center = if spot then spot[1] else size.X / 2
	width = if spot then spot[2] else width
	box.Size = UDim2.fromOffset(math.floor(width), 0)
	local newHome = UDim2.new(0, math.floor(center), 1, -math.floor(bottom))
	local moved = newHome ~= home
	home = newHome
	portraitSize = portrait
	view.Size = UDim2.fromOffset(portrait, portrait)
	-- Letra grande: la leen (o se la leen) niños de 5 años.
	body.TextSize = if small then 17 else 22
	badgeSize = if small then 42 else 60
	badge.Size = UDim2.fromOffset(badgeSize, badgeSize)
	local room = if badge.Visible then badgeSize + 8 else 0
	body.Size = UDim2.new(1, -(portrait + 12 + room), 0, 0)
	body.Position = UDim2.new(1, -room, 0, 6)
	body.Parent.UISizeConstraint.MinSize = Vector2.new(0, portrait)
	if visible and moved then
		box.Position = home
	end
end

-- ¿Hay algo delante que ya pide la atención del jugador?
local function busy()
	if player:GetAttribute("VentanaCentro") or player:GetAttribute("OpenPanel") or player:GetAttribute("DialogoNpc") then
		return true
	end
	local crates = player.PlayerGui:FindFirstChild("DrillverseCajas")
	return crates ~= nil and crates:FindFirstChildWhichIsA("Frame") ~= nil
end
BujiaDialogue.busy = busy

local function show(on)
	if visible == on then
		return
	end
	visible = on
	if on then
		box.Visible = true
		if Ui.reducedMotion() then
			box.Position = home
		else
			box.Position = home + UDim2.fromOffset(0, 46)
			TweenService:Create(box, TweenInfo.new(0.28, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = home }):Play()
		end
	elseif Ui.reducedMotion() then
		box.Visible = false
	else
		local out = TweenService:Create(box, TweenInfo.new(0.18, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = home + UDim2.fromOffset(0, 46) })
		out:Play()
		out.Completed:Once(function()
			if not visible then
				box.Visible = false
			end
		end)
	end
end

------------------------------------------------------------------ FRASES
local okBabble, Babble = pcall(function() -- voz del hilo de audio, si algún día existe
	return require(script.Parent:FindFirstChild("Babble") or error("sin Babble"))
end)
local function blip(char, index)
	if okBabble then
		pcall(Babble.char, "medio", char)
	elseif index % 3 == 1 and char:match("%w") then
		SoundController.play("pickup", nil, 0.8 + (string.byte(char) % 7) * 0.05, 0.4)
	end
end

local function finishTyping()
	if current and current.typing then
		current.typing = false
		current.doneAt = os.clock()
		body.MaxVisibleGraphemes = -1
		NpcAnimator.stopTalking("Bujia")
	end
end

-- Dibujo de la frase: se cambia en cada frase; sin dibujo, el texto usa todo el ancho.
local function setBadge(name)
	for _, child in badge:GetChildren() do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	badge.Visible = type(name) == "string"
	if badge.Visible then
		local ok = pcall(Ui.icon, badge, name, { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1 })
		badge.Visible = ok
		if ok and not Ui.reducedMotion() then
			local pop = badge:FindFirstChildOfClass("UIScale") or Ui.make("UIScale", badge)
			pop.Scale = 0.3
			TweenService:Create(pop, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end
	local room = if badge.Visible then badgeSize + 8 else 0
	body.Size = UDim2.new(1, -(portraitSize + 12 + room), 0, 0)
	body.Position = UDim2.new(1, -room, 0, 6)
end

local function nextLine()
	token += 1
	local line = table.remove(queue, 1)
	if BujiaDialogue.onLine then -- BujiaGuia enciende el círculo de la frase (o lo apaga)
		pcall(BujiaDialogue.onLine, line)
	end
	if not line then
		current = nil
		show(false)
		return
	end
	setBadge(line[3])
	local mine = token
	local plain = BujiaDialogue.format(line[1], true)
	local chars = {}
	for _, code in utf8.codes(plain) do
		table.insert(chars, utf8.char(code))
	end
	current = { mood = line[2] or "alegre", typing = true, life = Tutorial.READ_BASE + #chars * Tutorial.READ_PER_CHAR, doneAt = 0, raw = line[1] }
	body.Text = BujiaDialogue.format(line[1])
	hint.Text = if #queue > 0 then "▶" else ""
	if not buildPortrait() then
		task.delay(1.5, buildPortrait)
	end
	place() -- la frase nueva puede ser más alta, o haber salido un botón al lado
	show(true)
	if Tutorial.CHARS_PER_SECOND <= 0 or Ui.reducedMotion() then
		finishTyping()
		return
	end
	body.MaxVisibleGraphemes = 0
	NpcAnimator.talk("Bujia", #chars / Tutorial.CHARS_PER_SECOND + 0.3)
	task.spawn(function()
		for i, char in chars do
			while token == mine and busy() do -- tapada por una ventana: la voz también espera
				task.wait(0.1)
			end
			if token ~= mine or not current or not current.typing then
				return
			end
			body.MaxVisibleGraphemes = i
			blip(char, i)
			local pause = 1 / Tutorial.CHARS_PER_SECOND
			task.wait(if char:match("[%.!%?]") then pause * 5 elseif char == "," then pause * 3 else pause)
		end
		if token == mine then
			finishTyping()
		end
	end)
end

-- options.append = detrás de lo que esté diciendo; si no, lo sustituye (un paso nuevo manda).
function BujiaDialogue.say(lines, options)
	if not gui or not lines then
		return
	end
	if options and options.append then
		for _, line in lines do
			table.insert(queue, line)
		end
		return
	end
	queue = table.clone(lines)
	token += 1
	current = nil
end

function BujiaDialogue.clear()
	queue = {}
	token += 1
	current = nil
	if gui then
		show(false)
	end
end

function BujiaDialogue.talking()
	return current ~= nil or #queue > 0
end

-- Enseña u oculta el botón de saltar dentro de la caja.
function BujiaDialogue.allowSkip(on)
	skipAllowed = on
	if skip then
		skip.Visible = on
	end
end

------------------------------------------------------------------ ARRANQUE
function BujiaDialogue.start()
	if gui then
		return
	end
	-- 15: por encima de la sombra del foco (BujiaFoco, 14), que si no oscurece el texto.
	gui = Ui.make("ScreenGui", nil, { Name = "BujiaSubtitulos", ResetOnSpawn = false, DisplayOrder = 15, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	box = Ui.make("Frame", gui, {
		Name = "Caja", Active = false, AnchorPoint = Vector2.new(0.5, 1), AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundColor3 = BACK, BackgroundTransparency = 0.18, BorderSizePixel = 0, Visible = false,
	})
	Ui.make("UICorner", box, { CornerRadius = UDim.new(0, 14) })
	Ui.make("UIStroke", box, { Thickness = 3, Color = INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	local content = Ui.make("Frame", box, { Name = "Contenido", Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 })
	Ui.make("UIPadding", content, { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 12), PaddingTop = UDim.new(0, 10), PaddingBottom = UDim.new(0, 8) })
	local row = Ui.make("Frame", content, { Name = "Fila", Size = UDim2.fromScale(1, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1 })
	Ui.make("UISizeConstraint", row, {})
	view = Ui.make("ViewportFrame", row, {
		Name = "Retrato", BackgroundColor3 = ORANGE:Lerp(INK, 0.45), BorderSizePixel = 0,
		Ambient = RGB(195, 195, 205), LightColor = WHITE, LightDirection = Vector3.new(-0.5, -1, 0.6),
	})
	Ui.make("UICorner", view, { CornerRadius = UDim.new(0, 12) })
	Ui.make("UIStroke", view, { Thickness = 2.5, Color = ORANGE })
	camera = Ui.make("Camera", view, { FieldOfView = 40 })
	view.CurrentCamera = camera
	local face2d = IconosTexto.personaje("Bujia")
	if face2d then
		drawnFace = Ui.icon(view, face2d, { Name = "Cara", Size = UDim2.fromScale(0.96, 0.96), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
	end
	body = Ui.make("TextLabel", row, {
		Name = "Texto", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 6), AutomaticSize = Enum.AutomaticSize.Y, BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne, TextColor3 = WHITE, TextWrapped = true, RichText = true, Text = "", LineHeight = 1.08,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top,
	})
	badge = Ui.make("Frame", row, {
		Name = "Dibujo", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(60, 60),
		BackgroundTransparency = 1, Visible = false,
	})
	-- Nombre en una pestaña, montada sobre el borde de arriba.
	local tab = Ui.make("TextLabel", box, {
		Name = "Nombre", Size = UDim2.fromOffset(112, 24), AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(14, -2), BackgroundColor3 = ORANGE,
		Font = Enum.Font.FredokaOne, TextSize = 15, TextColor3 = INK, Text = "JEFA BUJÍA", ZIndex = 3,
	})
	Ui.make("UICorner", tab, { CornerRadius = UDim.new(0, 8) })
	Ui.make("UIStroke", tab, { Thickness = 2.5, Color = INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	hint = Ui.make("TextLabel", box, {
		Name = "Sigue", Size = UDim2.fromOffset(18, 18), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -6, 1, -3), BackgroundTransparency = 1,
		Font = Enum.Font.FredokaOne, TextSize = 14, TextColor3 = RGB(255, 214, 90), Text = "", ZIndex = 3,
	})
	-- Saltar: pide una segunda pulsación para que nadie lo pierda sin querer.
	skip = Ui.make("TextButton", box, {
		Name = "Saltar", Size = UDim2.fromOffset(104, 44), AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -6, 0, 10), BackgroundTransparency = 1,
		Text = "", ZIndex = 4, Visible = skipAllowed, Selectable = false,
	})
	local pill = Ui.make("TextLabel", skip, {
		Size = UDim2.fromOffset(104, 24), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -0), BackgroundColor3 = BACK,
		Font = Enum.Font.FredokaOne, TextSize = 14, TextColor3 = RGB(200, 210, 224), Text = "Saltar »", ZIndex = 4,
	})
	Ui.make("UICorner", pill, { CornerRadius = UDim.new(0, 8) })
	Ui.make("UIStroke", pill, { Thickness = 2, Color = INK, ApplyStrokeMode = Enum.ApplyStrokeMode.Border })
	skip.Activated:Connect(function()
		if os.clock() < skipArmed then
			skipArmed = 0
			pill.Text = "Saltar »"
			if BujiaDialogue.onSkip then
				BujiaDialogue.onSkip()
			end
			return
		end
		skipArmed = os.clock() + 3
		pill.Text = "¿Seguro? »"
		task.delay(3, function()
			if os.clock() >= skipArmed then
				pill.Text = "Saltar »"
			end
		end)
	end)
	local function advance()
		if current and current.typing then
			finishTyping()
		elseif current then
			nextLine()
		end
	end
	local face = Ui.make("TextButton", view, { Name = "Avanzar", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", Selectable = false, ZIndex = 5 })
	face.Activated:Connect(advance)
	local pressed = 0
	ContextActionService:BindAction("BujiaAvanzar", function(_, inputState)
		if not visible or not current then
			return Enum.ContextActionResult.Pass
		end
		if inputState == Enum.UserInputState.Begin then
			pressed += 1
			local mine = pressed
			task.delay(1, function()
				if pressed == mine and skipAllowed and BujiaDialogue.onSkip then
					pressed += 1
					BujiaDialogue.onSkip()
				end
			end)
			advance()
		else
			pressed += 1
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.DPadRight)

	place()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(place)
	GuiService:GetPropertyChangedSignal("PreferredTextSize"):Connect(place)
	-- Cambio de mando a mitad de frase: se reescribe con el botón correcto.
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		if current then
			body.Text = BujiaDialogue.format(current.raw)
		end
	end)
	gui.Parent = player:WaitForChild("PlayerGui")

	RunService.Heartbeat:Connect(function(dt)
		if not current and #queue == 0 then
			if visible then
				show(false)
			end
			return
		end
		local now = os.clock()
		if busy() then
			gui.Enabled = false
			if current and not current.typing then
				current.doneAt += dt -- mientras está tapada no gasta su tiempo de lectura
			end
			return
		end
		gui.Enabled = true
		-- Si mientras habla aparece algo (botones de combate, un aviso), la caja se aparta.
		placeTimer += dt
		if visible and placeTimer > 0.5 then
			placeTimer = 0
			place()
		end
		if not current then
			nextLine()
		elseif not current.typing and now - current.doneAt > current.life then
			nextLine()
		end
		animatePortrait(now)
	end)
end

return BujiaDialogue
