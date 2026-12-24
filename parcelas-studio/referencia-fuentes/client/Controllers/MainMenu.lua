-- Menú principal de Drillverse (ajustes en Shared/Config/Menu.lua).
-- Lo abre IntroController: MainMenu.prepare() mientras la intro tapa la pantalla (así, al abrirse
-- el negro, ya se ve el menú y no el HUD) y MainMenu.waitForPlay() cuando la intro acaba.
-- Mientras está abierto, IntroController.isRunning() sigue siendo true: el tutorial, la guía de
-- Bujía, los premios del día y la primera cámara esperan solos.
--
-- Qué se ve: el mundo de verdad con Bujía saludando a la derecha (cámara fija con un vaivén lento),
-- el título DRILLVERSE, un botón JUGAR verde enorme que late y dos botones redondos con icono para
-- la música y el sonido (con una X roja cuando están apagados). Sin temporizador.
-- Qué se esconde: el HUD (las ScreenGui del jugador), los controles táctiles y el movimiento del
-- personaje; al pulsar JUGAR vuelve todo como estaba.
-- Mando: JUGAR está seleccionado al abrir (A juega). Teclado: Intro o Espacio juegan.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"):WaitForChild("Menu"))
local Icons = require(Shared:WaitForChild("Icons"))

local MainMenu = {}

local RGB = Color3.fromRGB
local INK = RGB(30, 24, 40)
local GREEN, GREEN_DARK = RGB(70, 200, 90), RGB(30, 120, 50)
local ORANGE, YELLOW = RGB(255, 150, 40), RGB(255, 214, 70)
local ROUND = RGB(40, 120, 230)
local RED = RGB(230, 60, 70)
local WHITE = Color3.new(1, 1, 1)

local player = Players.LocalPlayer
local KEEP = { -- ScreenGui que no se esconden: la propia, la intro y las de Roblox
	DrillverseMenu = true, DrillverseIntro = true, TouchGui = true, Freecam = true, BubbleChat = true, Chat = true,
}

local state = {
	prepared = false,
	gui = nil :: ScreenGui?,
	pressed = false,
	hidden = {} :: { [ScreenGui]: boolean }, -- ScreenGui escondida -> si debe verse al volver
	connections = {} :: { RBXScriptConnection },
	touchControls = nil :: boolean?,
	controls = nil :: any,
	cameraType = nil :: Enum.CameraType?,
	fov = nil :: number?,
}

-- Módulos que se cargan tarde (el sonido arranca en su propio script).
local function controller(name: string)
	local module = script.Parent:FindFirstChild(name)
	local ok, result = pcall(require, module)
	return if ok and type(result) == "table" then result else nil
end

local function reducedMotion(): boolean
	return player:GetAttribute("ReducedMotion") == true or GuiService.ReducedMotionEnabled
end

local function make(class: string, parent: Instance?, props: { [string]: any }?)
	local object = Instance.new(class)
	for key, value in props or {} do
		(object :: any)[key] = value
	end
	object.Parent = parent
	return object
end

-- En Studio, para pruebas automáticas: el atributo SaltarMenu = true en ReplicatedStorage entra directo.
function MainMenu.enabled(): boolean
	if RunService:IsStudio() and ReplicatedStorage:GetAttribute("SaltarMenu") == true then
		return false
	end
	return Config.Enabled == true and (not RunService:IsStudio() or Config.PlayInStudio == true)
end

-- true si ya salió en esta sesión: solo sale una vez por entrada (nunca al reaparecer).
function MainMenu.used(): boolean
	return state.prepared
end

function MainMenu.isOpen(): boolean
	return state.prepared and not state.pressed
end

------------------------------------------------------------------ HUD escondido
-- Se esconde cada ScreenGui del jugador y se apunta si debía verse. Si otro script la enciende o
-- la apaga mientras el menú está abierto, se apunta su deseo y se mantiene escondida; al cerrar el
-- menú cada una queda como ese script la quería.
local hiding = false

local function hide(gui: Instance)
	if not gui:IsA("ScreenGui") or KEEP[gui.Name] or state.hidden[gui] ~= nil then
		return
	end
	state.hidden[gui] = gui.Enabled
	hiding = true
	gui.Enabled = false
	hiding = false
	table.insert(state.connections, gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if hiding or state.hidden[gui] == nil then
			return
		end
		state.hidden[gui] = gui.Enabled
		if gui.Enabled then
			hiding = true
			gui.Enabled = false
			hiding = false
		end
	end))
end

local function hideHud()
	local playerGui = player:WaitForChild("PlayerGui")
	for _, child in playerGui:GetChildren() do
		hide(child)
	end
	table.insert(state.connections, playerGui.ChildAdded:Connect(hide))
	pcall(function()
		state.touchControls = GuiService.TouchControlsEnabled
		GuiService.TouchControlsEnabled = false
	end)
	task.spawn(function()
		local scripts = player:WaitForChild("PlayerScripts", 10)
		local module = scripts and scripts:WaitForChild("PlayerModule", 10)
		local ok, controls = pcall(function()
			return (require(module) :: any):GetControls()
		end)
		if ok and controls and not state.pressed then
			state.controls = controls
			controls:Disable()
		end
	end)
end

local function showHud()
	for _, connection in state.connections do
		connection:Disconnect()
	end
	table.clear(state.connections)
	for gui, wanted in state.hidden do
		if gui.Parent then
			gui.Enabled = wanted
		end
	end
	table.clear(state.hidden)
	if state.touchControls ~= nil then
		pcall(function()
			GuiService.TouchControlsEnabled = state.touchControls
		end)
	end
	if state.controls then
		pcall(function()
			state.controls:Enable()
		end)
	end
end

------------------------------------------------------------------ Cámara
-- La Bujía más cercana al jugador (hay una en la plaza y otra en el campamento del Bosque).
local function nearestBujia(): (Model?, BasePart?)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local best, bestPart, bestDistance = nil, nil, math.huge
	for _, model in CollectionService:GetTagged("QuestNpc") do
		if model:IsA("Model") and model:GetAttribute("NpcId") == "Bujia" and model:IsDescendantOf(workspace) then
			local part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
			if part then
				local distance = if root then (part.Position - root.Position).Magnitude else 0
				if distance < bestDistance and distance <= Config.Camera.maxBujiaDistance then
					best, bestPart, bestDistance = model, part, distance
				end
			end
		end
	end
	return best, bestPart
end

-- Plano delante de Bujía: ella a la derecha, la izquierda libre para el título.
function MainMenu.bujiaShot(bujiaCFrame: CFrame): CFrame
	local C = Config.Camera
	local up = Vector3.yAxis
	local look = bujiaCFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.1 then look.Unit else Vector3.zAxis
	local right = look:Cross(up).Unit -- derecha de Bujía = izquierda de la cámara
	local head = bujiaCFrame.Position + up * 2
	local eye = head + look * C.distance + up * C.height
	return CFrame.lookAt(eye, head + right * C.lookSide)
end

-- Plano de respaldo: desde arriba y detrás del punto de aparición, hacia donde mira («Mira»).
local function fallbackShot(): CFrame?
	local map = workspace:FindFirstChild("Map")
	local spawn = map and map:FindFirstChildWhichIsA("SpawnLocation", true)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local from = if root then root.Position elseif spawn then spawn.Position else nil
	if not from then
		return nil
	end
	local target = spawn and spawn:GetAttribute("Mira")
	local toward = if typeof(target) == "Vector3" then (target - from) * Vector3.new(1, 0, 1) else Vector3.new(0, 0, -1)
	toward = if toward.Magnitude > 1 then toward.Unit else Vector3.new(0, 0, -1)
	return CFrame.lookAt(from - toward * 22 + Vector3.new(0, 12, 0), from + toward * 20)
end

local function holdCamera()
	local camera = workspace.CurrentCamera
	state.cameraType = camera.CameraType
	state.fov = camera.FieldOfView
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = Config.Camera.fov
	local base: CFrame? = nil
	local started = os.clock()
	local bujia: Model? = nil
	table.insert(state.connections, RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera -- se vuelve a pedir: puede cambiar
		if cam.CameraType ~= Enum.CameraType.Scriptable then
			cam.CameraType = Enum.CameraType.Scriptable
		end
		if not base or (not bujia and os.clock() - started < Config.Camera.findSeconds) then
			local model, part = nearestBujia()
			if model and part then
				bujia = model
				base = MainMenu.bujiaShot(part.CFrame)
			elseif not base then
				base = fallbackShot() -- mientras aparece Bujía (o si no hay), un plano del sitio
			end
		end
		if base then
			local sway = if reducedMotion() then 0 else Config.Camera.sway
			local t = os.clock()
			cam.CFrame = base * CFrame.new(math.sin(t * 0.25) * sway, math.sin(t * 0.37) * sway * 0.4, 0)
		end
	end))
	-- Bujía saluda de vez en cuando (gesto de hablar de NpcAnimator).
	task.spawn(function()
		while not state.pressed do
			local NpcAnimator = controller("NpcAnimator")
			if NpcAnimator and NpcAnimator.talk then
				NpcAnimator.talk("Bujia", 2.2)
			end
			task.wait(6)
		end
	end)
end

local function releaseCamera()
	local camera = workspace.CurrentCamera
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
	camera.FieldOfView = state.fov or 70
	camera.CameraType = if state.cameraType and state.cameraType ~= Enum.CameraType.Scriptable then state.cameraType else Enum.CameraType.Custom
	-- Detrás del personaje, mirando hacia donde mira él (FirstView afina luego el primer plano).
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if root then
		local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		if look.Magnitude > 0.1 then
			local head = root.Position + Vector3.new(0, 1.5, 0)
			camera.CFrame = CFrame.lookAt(head - look.Unit * 16 + Vector3.new(0, 6, 0), head)
		end
	end
end

------------------------------------------------------------------ Interfaz
local function corner(parent: Instance, radius: UDim?)
	make("UICorner", parent, { CornerRadius = radius or UDim.new(0, 18) })
end

local function stroke(parent: Instance, thickness: number, color: Color3?)
	make("UIStroke", parent, {
		Thickness = thickness, Color = color or INK, LineJoinMode = Enum.LineJoinMode.Round,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	})
end

-- Botón redondo de sí/no (música o sonido): icono y X roja cuando está apagado.
local function roundToggle(parent: Instance, name: string, icon: string, order: number)
	local button = make("TextButton", parent, {
		Name = name, Text = "", AutoButtonColor = true, BackgroundColor3 = ROUND, BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1), LayoutOrder = order,
	})
	make("UIAspectRatioConstraint", button, { AspectRatio = 1 })
	corner(button, UDim.new(1, 0))
	stroke(button, 4)
	Icons.new(button, icon, { Size = UDim2.fromScale(0.62, 0.62), Position = UDim2.fromScale(0.19, 0.19) })
	local cross = make("Frame", button, { Name = "Apagado", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false, ZIndex = 5 })
	for _, rotation in { 45, -45 } do
		local bar = make("Frame", cross, {
			AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(0.86, 0.13),
			Rotation = rotation, BackgroundColor3 = RED, BorderSizePixel = 0, ZIndex = 5,
		})
		corner(bar, UDim.new(1, 0))
		stroke(bar, 2, WHITE)
	end
	return button, cross
end

local function build(): ScreenGui
	local gui = make("ScreenGui", player:WaitForChild("PlayerGui"), {
		Name = "DrillverseMenu", IgnoreGuiInset = true, ResetOnSpawn = false, DisplayOrder = 900,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, ScreenInsets = Enum.ScreenInsets.None,
	}) :: ScreenGui
	-- Todo lo que se funde va dentro de un CanvasGroup.
	local root = make("CanvasGroup", gui, { Name = "Menu", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, GroupTransparency = 1 })
	-- Sombra suave a la izquierda para que el título se lea sobre cualquier fondo.
	local shade = make("Frame", root, { Name = "Sombra", Size = UDim2.fromScale(0.62, 1), BackgroundColor3 = RGB(10, 14, 30), BorderSizePixel = 0 })
	make("UIGradient", shade, { Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(0.7, 0.75), NumberSequenceKeypoint.new(1, 1),
	}) })

	-- Columna izquierda dentro de la zona segura (muescas del móvil).
	local safe = make("Frame", root, { Name = "Seguro", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Active = true }) -- Active: los toques no llegan al mundo
	local column = make("Frame", safe, {
		Name = "Columna", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromScale(0.06, 0.5), Size = UDim2.fromScale(0.5, 0.86),
	})
	make("UIListLayout", column, {
		FillDirection = Enum.FillDirection.Vertical, VerticalAlignment = Enum.VerticalAlignment.Center,
		HorizontalAlignment = Enum.HorizontalAlignment.Left, SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0.04, 0),
	})

	local title = make("TextLabel", column, {
		Name = "Titulo", LayoutOrder = 1, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0.24),
		Font = Enum.Font.FredokaOne, Text = Config.Text.title, TextScaled = true, TextColor3 = WHITE,
		TextXAlignment = Enum.TextXAlignment.Left,
	})
	make("UIGradient", title, { Rotation = 90, Color = ColorSequence.new(YELLOW, ORANGE) })
	stroke(title, 5)
	make("UITextSizeConstraint", title, { MaxTextSize = 110, MinTextSize = 28 })

	local play = make("TextButton", column, {
		Name = "Jugar", LayoutOrder = 2, Text = "", AutoButtonColor = true, BackgroundColor3 = GREEN, BorderSizePixel = 0,
		Size = UDim2.fromScale(0.82, 0.3), Selectable = true,
	})
	make("UISizeConstraint", play, { MinSize = Vector2.new(200, 80), MaxSize = Vector2.new(460, 150) })
	corner(play, UDim.new(0.28, 0))
	stroke(play, 5)
	make("UIGradient", play, { Rotation = 90, Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, RGB(255, 255, 255)), ColorSequenceKeypoint.new(0.78, RGB(225, 225, 225)),
		ColorSequenceKeypoint.new(0.8, RGB(160, 160, 160)), ColorSequenceKeypoint.new(1, RGB(160, 160, 160)),
	}) })
	local pulse = make("UIScale", play, { Name = "Latido" })
	local triangle = make("TextLabel", play, {
		Name = "Triangulo", BackgroundTransparency = 1, Size = UDim2.fromScale(0.3, 0.7), Position = UDim2.fromScale(0.05, 0.12),
		Font = Enum.Font.GothamBlack, Text = "▶", TextScaled = true, TextColor3 = WHITE,
	})
	stroke(triangle, 3, GREEN_DARK)
	local playText = make("TextLabel", play, {
		Name = "Texto", BackgroundTransparency = 1, Size = UDim2.fromScale(0.62, 0.66), Position = UDim2.fromScale(0.34, 0.12),
		Font = Enum.Font.FredokaOne, Text = Config.Text.play, TextScaled = true, TextColor3 = WHITE,
	})
	stroke(playText, 4, GREEN_DARK)
	-- Mano de «toca aquí»: sale si el niño tarda en pulsar (Config.Times.hint).
	Icons.new(play, "tap", {
		Name = "Mano", Size = UDim2.fromScale(0.42, 0.9), AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.86, 0.55),
		Visible = false, ZIndex = 6,
	})

	local row = make("Frame", column, { Name = "Sonido", LayoutOrder = 3, BackgroundTransparency = 1, Size = UDim2.fromScale(1, 0.16) })
	make("UISizeConstraint", row, { MinSize = Vector2.new(0, 56), MaxSize = Vector2.new(math.huge, 96) })
	make("UIListLayout", row, { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 18), SortOrder = Enum.SortOrder.LayoutOrder })
	local music, musicOff = roundToggle(row, "Musica", "music", 1)
	local sound, soundOff = roundToggle(row, "Efectos", "sound", 2)

	-- Bocadillo de Bujía, arriba a la derecha (ella está a la derecha del plano).
	local bubble = make("TextLabel", safe, {
		Name = "Bocadillo", AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(0.94, 0.1), Size = UDim2.fromScale(0.3, 0.11),
		BackgroundColor3 = WHITE, Font = Enum.Font.FredokaOne, Text = Config.Text.bubble, TextScaled = true, TextColor3 = INK,
	})
	make("UISizeConstraint", bubble, { MinSize = Vector2.new(150, 44), MaxSize = Vector2.new(320, 80) })
	corner(bubble, UDim.new(0.4, 0))
	stroke(bubble, 4)
	make("UIPadding", bubble, { PaddingLeft = UDim.new(0.08, 0), PaddingRight = UDim.new(0.08, 0), PaddingTop = UDim.new(0.14, 0), PaddingBottom = UDim.new(0.14, 0) })

	local versionModule = Shared:FindFirstChild("Config") and Shared.Config:FindFirstChild("Version")
	local okVersion, version = pcall(require, versionModule)
	make("TextLabel", safe, {
		Name = "Version", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -8), Size = UDim2.fromOffset(120, 18),
		BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, Text = if okVersion and type(version) == "string" then version else "",
		TextSize = 14, TextColor3 = WHITE, TextTransparency = 0.4, TextXAlignment = Enum.TextXAlignment.Right,
	})

	-- Negro para el fundido al juego (fuera del CanvasGroup, encima de todo).
	make("Frame", gui, { Name = "Negro", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0, BackgroundTransparency = 1, ZIndex = 50 })

	-- Botones de sonido: pintan su estado desde AudioSettings.
	local function paint()
		local AudioSettings = controller("AudioSettings")
		if AudioSettings and AudioSettings.isOn then
			musicOff.Visible = not AudioSettings.isOn("music")
			soundOff.Visible = not AudioSettings.isOn("sfx")
		end
	end
	local function toggle(key: string)
		local AudioSettings = controller("AudioSettings")
		if AudioSettings and AudioSettings.toggle then
			AudioSettings.toggle(key)
		end
		paint()
	end
	music.Activated:Connect(function()
		toggle("music")
	end)
	sound.Activated:Connect(function()
		toggle("sfx")
	end)
	local AudioSettings = controller("AudioSettings")
	if AudioSettings and AudioSettings.Changed then
		table.insert(state.connections, AudioSettings.Changed:Connect(paint))
	end
	paint()

	-- Latido del botón JUGAR (quieto con «reducir movimiento»).
	task.spawn(function()
		local up = true
		while gui.Parent and not state.pressed do
			if reducedMotion() then
				pulse.Scale = 1
				task.wait(0.5)
			else
				TweenService:Create(pulse, TweenInfo.new(Config.Times.pulse, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
					Scale = if up then 1.07 else 1,
				}):Play()
				up = not up
				task.wait(Config.Times.pulse)
			end
		end
	end)
	return gui
end

------------------------------------------------------------------ Uso

-- Monta el menú tapado por la intro: esconde el HUD, toma la cámara y pide la música de menú.
function MainMenu.prepare()
	if state.prepared then
		return
	end
	state.prepared = true
	state.pressed = false
	hideHud()
	state.gui = build()
	holdCamera()
	local MusicController = controller("MusicController")
	if MusicController and MusicController.setScene then
		MusicController.setScene(Config.Music)
	end
end

-- Muestra el menú y espera a JUGAR. Al volver, el jugador ya controla su personaje.
function MainMenu.waitForPlay()
	if not state.prepared then
		MainMenu.prepare()
	end
	local gui = state.gui :: ScreenGui
	local root = gui:FindFirstChild("Menu") :: CanvasGroup
	local play = root:FindFirstChild("Jugar", true) :: TextButton
	local black = gui:FindFirstChild("Negro") :: Frame
	TweenService:Create(root, TweenInfo.new(Config.Times.fadeIn, Enum.EasingStyle.Quad), { GroupTransparency = 0 }):Play()

	local pressed = Instance.new("BindableEvent")
	local function go()
		if state.pressed then
			return
		end
		state.pressed = true
		pressed:Fire()
	end
	play.Activated:Connect(go)
	local keys = UserInputService.InputBegan:Connect(function(input, processed)
		local key = input.KeyCode
		if key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter or (key == Enum.KeyCode.Space and not processed) then
			go()
		end
	end)
	-- Si tarda en pulsar, aparece una mano que toca el botón (sin texto: un niño de 5 años la entiende).
	task.delay(Config.Times.hint, task.spawn, function()
		local hand = play:FindFirstChild("Mano")
		if state.pressed or not hand then
			return
		end
		hand.Visible = true
		local down = true
		while gui.Parent and not state.pressed do
			if not reducedMotion() then
				TweenService:Create(hand, TweenInfo.new(0.35, Enum.EasingStyle.Quad), {
					Position = UDim2.fromScale(0.86, if down then 0.4 else 0.55),
				}):Play()
				down = not down
			end
			task.wait(0.4)
		end
	end)
	-- Mando: JUGAR seleccionado desde el principio.
	pcall(function()
		GuiService.SelectedObject = play
	end)

	if not state.pressed then
		pressed.Event:Wait()
	end
	keys:Disconnect()
	local SoundController = controller("SoundController")
	if SoundController and SoundController.play then
		pcall(SoundController.play, "click")
	end
	pcall(function()
		if GuiService.SelectedObject and GuiService.SelectedObject:IsDescendantOf(gui) then
			GuiService.SelectedObject = nil
		end
	end)

	-- Fundido a negro, el juego vuelve detrás y el negro se abre.
	local toBlack = TweenService:Create(black, TweenInfo.new(Config.Times.fadeToGame, Enum.EasingStyle.Quad), { BackgroundTransparency = 0 })
	toBlack:Play()
	local MusicController = controller("MusicController")
	if MusicController and MusicController.setScene then
		MusicController.setScene(nil) -- la música del sitio entra con su fundido normal
	end
	toBlack.Completed:Wait()
	local deadline = os.clock() + Config.Times.waitCharacter
	while not (player.Character and player.Character:FindFirstChild("HumanoidRootPart")) and os.clock() < deadline do
		task.wait(0.1)
	end
	showHud() -- también suelta la cámara del RenderStepped
	releaseCamera()
	root.Visible = false
	local open = TweenService:Create(black, TweenInfo.new(Config.Times.openGame, Enum.EasingStyle.Quad), { BackgroundTransparency = 1 })
	open:Play()
	open.Completed:Wait()
	gui:Destroy()
	state.gui = nil
end

-- Por si algo falla: devuelve el juego tal cual (HUD, cámara, controles, música) sin menú.
function MainMenu.abort()
	state.pressed = true
	showHud()
	releaseCamera()
	local MusicController = controller("MusicController")
	if MusicController and MusicController.setScene then
		MusicController.setScene(nil)
	end
	if state.gui then
		state.gui:Destroy()
		state.gui = nil
	end
end

return MainMenu
