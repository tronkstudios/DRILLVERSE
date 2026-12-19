-- Choque de taladros (cliente).
--   "qte"     -> animación corta de cámara a una vista lateral de las dos
--                puntas (morado contra verde con destello central) y quick
--                time de machacar: teclado, mando o pantalla táctil.
--   "crushed" -> sin cambio de cámara: 2 s de choque y tu taladro revienta.
--   "instant" -> solo un destello; el remate llega enseguida.
-- Los demás jugadores ven las chispas y la energía, pero no la cámara.
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Config.Combat)
local CombatFormulas = require(Shared.CombatFormulas)
local VFX = require(script.Parent.VFX)
local Poses = require(script.Parent.Poses)

local player = Players.LocalPlayer
local Clash = {}

local remotes
local active = {} -- [Player] = choque en curso (efectos del mundo)
local localClash = nil -- datos del quick time del jugador local
Clash.cameraBusy = false -- true mientras este módulo controla la cámara
Clash.finisherTookCamera = false

-- Colores del choque: los de los taladros de verdad (el del jugador y el del
-- rival). Se fijan al empezar cada choque local; por defecto, los de Config.
local PURPLE = Combat.PLAYER_ENERGY
local GREEN = Combat.ENEMY_ENERGY
local MASH_ACTION = "DrillverseClashMash"

local function enemyTip(model: Model): Vector3?
	if model:FindFirstChildOfClass("Humanoid") then
		-- Rival en PvP: la punta de su taladro.
		local tip = VFX.drillTip(model)
		return tip and tip.Position or nil
	end
	local root = model.PrimaryPart
	local tip = root and root:FindFirstChild("Tip")
	if tip and tip:IsA("Attachment") then
		return tip.WorldPosition
	end
	return root and root.Position or nil
end

------------------------------------------------------------------ INTERFAZ
-- Medidas y color del taladro de verdad de cada luchador, para que la energía
-- del choque tenga su forma, su tamaño y su color.
local function drillInfo(model: Model): { length: number, radius: number, color: Color3, adornee: Instance? }
	if model:FindFirstChildOfClass("Humanoid") then
		-- Jugador (o rival en PvP): la herramienta con DrillId.
		for _, tool in model:GetChildren() do
			if tool:IsA("Tool") and tool:GetAttribute("DrillId") then
				local handle = tool:FindFirstChild("Handle")
				if handle and handle:IsA("BasePart") then
					local minZ, maxZ, radius = 0, 0, 0.3
					for _, part in tool:GetDescendants() do
						if part:IsA("BasePart") then
							local p = handle.CFrame:PointToObjectSpace(part.Position)
							local half = part.Size / 2
							minZ = math.min(minZ, p.Z - half.Z)
							maxZ = math.max(maxZ, p.Z + half.Z)
							radius = math.max(radius, math.min(math.abs(p.X) + half.X, math.abs(p.Y) + half.Y))
						end
					end
					return {
						length = math.clamp(maxZ - minZ, 1.5, 7),
						radius = math.clamp(radius, 0.35, 2.2),
						color = VFX.energyOf(model),
						-- Sin contorno: Highlight solo vale para Model o BasePart, no Tool.
					}
				end
			end
		end
		return { length = 4.2, radius = 1.5, color = VFX.energyOf(model) }
	end
	-- Enemigo: su broca (Bit), tramo a tramo; el color es el de su punta.
	local bit = model:FindFirstChild("Bit")
	local size = model:GetAttribute("Size") or 5
	if bit then
		local length, radius, color = 0, 0.3, nil
		for _, part in bit:GetChildren() do
			if part:IsA("BasePart") then
				length += part.Size.Z
				radius = math.max(radius, part.Size.X / 2)
				if part.Material == Enum.Material.Neon then
					color = part.Color
				end
			end
		end
		return {
			length = math.clamp(length, 1.5, 9),
			radius = math.clamp(radius, 0.35, 3),
			color = color or Combat.ENEMY_ENERGY,
			adornee = bit,
		}
	end
	return { length = 4.6, radius = math.max(size * 0.3, 1.5), color = Combat.ENEMY_ENERGY }
end

-- Contorno brillante sobre el taladro real mientras dura el choque.
local function outline(adornee: Instance?, color: Color3): Highlight?
	if not adornee then
		return nil
	end
	local highlight = Instance.new("Highlight")
	highlight.Adornee = adornee
	highlight.FillColor = color
	highlight.FillTransparency = 0.55
	highlight.OutlineColor = color:Lerp(Color3.new(1, 1, 1), 0.5)
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = VFX.folder()
	return highlight
end

local function promptText(): string
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch then
		return "¡TOCA!"
	elseif last.Name:find("Gamepad") then
		return "X"
	end
	return "E"
end

local function buildGui(playerLevel: number, enemyLevel: number)
	local gui = Instance.new("ScreenGui")
	gui.Name = "ClashGui"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 60

	-- Bandas negras de cine.
	local bars = {}
	for _, top in { true, false } do
		local bar = Instance.new("Frame")
		bar.BackgroundColor3 = Color3.new(0, 0, 0)
		bar.BorderSizePixel = 0
		bar.AnchorPoint = Vector2.new(0, top and 1 or 0)
		bar.Position = UDim2.fromScale(0, top and 0 or 1)
		bar.Size = UDim2.fromScale(1, 0.11)
		bar.Parent = gui
		VFX.tween(bar, 0.4, { AnchorPoint = Vector2.new(0, top and 0 or 1) })
		table.insert(bars, bar)
	end

	-- Toda la pantalla es botón (móvil).
	local tap = Instance.new("TextButton")
	tap.Size = UDim2.fromScale(1, 1)
	tap.BackgroundTransparency = 1
	tap.Text = ""
	tap.AutoButtonColor = false
	tap.Parent = gui

	local holder = Instance.new("Frame")
	holder.AnchorPoint = Vector2.new(0.5, 1)
	holder.Position = UDim2.new(0.5, 0, 0.86, 0)
	holder.Size = UDim2.new(0.62, 0, 0, 34)
	holder.BackgroundColor3 = GREEN
	holder.BorderSizePixel = 0
	holder.Visible = false
	holder.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = holder
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 4
	stroke.Color = Color3.fromRGB(20, 10, 30)
	stroke.Parent = holder

	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0.5, 1)
	fill.BackgroundColor3 = PURPLE
	fill.BorderSizePixel = 0
	fill.Parent = holder
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 12)
	fillCorner.Parent = fill

	-- Destello en el punto de choque de la barra.
	local spark = Instance.new("Frame")
	spark.AnchorPoint = Vector2.new(0.5, 0.5)
	spark.Position = UDim2.fromScale(1, 0.5)
	spark.Size = UDim2.fromOffset(18, 58)
	spark.BackgroundColor3 = Color3.new(1, 1, 1)
	spark.BorderSizePixel = 0
	spark.Rotation = 8
	spark.Parent = fill

	local function label(text: string, anchorX: number, color: Color3)
		local l = Instance.new("TextLabel")
		l.AnchorPoint = Vector2.new(anchorX, 1)
		l.Position = UDim2.new(anchorX, 0, 0, -6)
		l.Size = UDim2.new(0.45, 0, 0, 28)
		l.BackgroundTransparency = 1
		l.Font = Enum.Font.FredokaOne
		l.TextScaled = true
		l.TextColor3 = color
		l.TextStrokeTransparency = 0
		l.TextXAlignment = anchorX == 0 and Enum.TextXAlignment.Left or Enum.TextXAlignment.Right
		l.Text = text
		l.Parent = holder
	end
	label("TÚ · Nv. " .. playerLevel, 0, PURPLE)
	label("Nv. " .. enemyLevel .. " · RIVAL", 1, GREEN)

	local prompt = Instance.new("TextLabel")
	prompt.AnchorPoint = Vector2.new(0.5, 1)
	prompt.Position = UDim2.new(0.5, 0, 0.86, -80)
	prompt.Size = UDim2.fromOffset(150, 150)
	prompt.BackgroundColor3 = Color3.fromRGB(255, 248, 230)
	prompt.Font = Enum.Font.FredokaOne
	prompt.TextScaled = true
	prompt.TextColor3 = Color3.fromRGB(60, 40, 30)
	prompt.Text = promptText()
	prompt.Visible = false
	prompt.Parent = gui
	local promptCorner = Instance.new("UICorner")
	promptCorner.CornerRadius = UDim.new(0.5, 0)
	promptCorner.Parent = prompt
	local promptStroke = Instance.new("UIStroke")
	promptStroke.Thickness = 6
	promptStroke.Color = PURPLE
	promptStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	promptStroke.Parent = prompt
	local promptPad = Instance.new("UIPadding")
	promptPad.PaddingLeft = UDim.new(0.15, 0)
	promptPad.PaddingRight = UDim.new(0.15, 0)
	promptPad.Parent = prompt
	local promptScale = Instance.new("UIScale")
	promptScale.Parent = prompt

	-- Ritmo: anillo que se cierra sobre el botón; hay que pulsar cuando lo toca.
	local ring = Instance.new("Frame")
	ring.AnchorPoint = Vector2.new(0.5, 0.5)
	ring.Position = UDim2.fromScale(0.5, 0.5)
	ring.Size = UDim2.fromScale(1, 1)
	ring.BackgroundTransparency = 1
	ring.Visible = false
	ring.Parent = prompt
	local ringCorner = Instance.new("UICorner")
	ringCorner.CornerRadius = UDim.new(0.5, 0)
	ringCorner.Parent = ring
	local ringStroke = Instance.new("UIStroke")
	ringStroke.Thickness = 7
	ringStroke.Color = Color3.new(1, 1, 1)
	ringStroke.Parent = ring
	local ringScale = Instance.new("UIScale")
	ringScale.Parent = ring

	-- Revolucionar: medidor que sube mientras mantienes; se suelta en la zona verde.
	local rev = Instance.new("Frame")
	rev.AnchorPoint = Vector2.new(0.5, 1)
	rev.Position = UDim2.new(0.5, 0, 0.86, -250)
	rev.Size = UDim2.fromOffset(300, 26)
	rev.BackgroundColor3 = Color3.fromRGB(30, 20, 40)
	rev.BorderSizePixel = 0
	rev.Visible = false
	rev.Parent = gui
	local zone = Instance.new("Frame")
	zone.Position = UDim2.fromScale(Combat.REV.zone[1], 0)
	zone.Size = UDim2.fromScale(Combat.REV.zone[2] - Combat.REV.zone[1], 1)
	zone.BackgroundColor3 = Color3.fromRGB(90, 230, 110)
	zone.BorderSizePixel = 0
	zone.Parent = rev
	local needle = Instance.new("Frame")
	needle.AnchorPoint = Vector2.new(0.5, 0.5)
	needle.Position = UDim2.fromScale(0, 0.5)
	needle.Size = UDim2.new(0, 8, 1.7, 0)
	needle.BackgroundColor3 = Color3.new(1, 1, 1)
	needle.BorderSizePixel = 0
	needle.ZIndex = 3
	needle.Parent = rev

	gui.Parent = player:WaitForChild("PlayerGui")
	return { gui = gui, tap = tap, holder = holder, fill = fill, prompt = prompt, promptScale = promptScale, ring = ring, ringScale = ringScale, rev = rev, needle = needle }
end

-- Líneas de velocidad que cruzan la pantalla hacia fuera desde el centro.
local function speedLine(parent: Instance)
	local line = Instance.new("Frame")
	local y = math.random()
	local right = math.random() < 0.5
	line.AnchorPoint = Vector2.new(0.5, 0.5)
	line.Size = UDim2.new(0, math.random(40, 160), 0, math.random(2, 4))
	line.Position = UDim2.fromScale(0.5 + (right and 0.06 or -0.06), y)
	line.BackgroundColor3 = Color3.new(1, 1, 1)
	line.BackgroundTransparency = 0.3
	line.BorderSizePixel = 0
	line.Parent = parent
	VFX.tween(line, 0.35, { Position = UDim2.fromScale(right and 1.2 or -0.2, y), BackgroundTransparency = 0.8 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	task.delay(0.4, function()
		line:Destroy()
	end)
end

------------------------------------------------------------------ QUICK TIME
-- Efecto de un empujón del jugador (bueno) o de un fallo.
local function pushFx(clash, good: boolean, strength: number)
	local world = clash.world
	local contact = world.contact + world.dir * world.shift
	if good then
		VFX.shake(0.3 * strength, 0.12)
		VFX.ring(CFrame.lookAt(contact, contact + world.dir), PURPLE, 1, 7 * strength, 0.22)
		VFX.sparks(contact, PURPLE, math.floor(10 * strength), 48)
		VFX.streak(contact, world.dir, PURPLE, 9 * strength, 0.2)
		world.kick = strength
	else
		VFX.ring(CFrame.lookAt(contact, contact - world.dir), GREEN, 1, 8, 0.22)
		VFX.sparks(contact, GREEN, 14, 48)
		VFX.shake(0.5, 0.15)
	end
	clash.ui.promptScale.Scale = good and 0.8 or 1.2
	VFX.tween(clash.ui.promptScale, 0.1, { Scale = 1 }, Enum.EasingStyle.Back)
end

-- Tiempo hasta el golpe de ritmo más cercano (negativo = aún no ha llegado) y su número.
local function nearestBeat(clash, now: number): (number, number)
	local beat = Combat.RHYTHM.interval
	local index = math.max(math.round((now - clash.activeAt) / beat), 1)
	return now - (clash.activeAt + index * beat), index
end

-- Pulsación durante el choque. Según el estilo: machacar, clavar el ritmo o
-- empezar a revolucionar (se suelta en release()).
local function mash()
	local clash = localClash
	if not clash or clash.mode ~= "qte" or os.clock() < clash.activeAt then
		return
	end
	local now = os.clock()
	if clash.style == "rev" then
		clash.revStart = clash.revStart or now
		return
	end
	if clash.style == "rhythm" then
		local offset, index = nearestBeat(clash, now)
		if index == clash.beatDone or now - clash.lastPress < Combat.RHYTHM.interval * 0.5 then
			return -- un intento por golpe
		end
		clash.beatDone = index
		clash.lastPress = now
		local good = math.abs(offset) <= Combat.RHYTHM.window
		clash.progress = math.clamp(clash.progress + clash.perPress * (good and Combat.RHYTHM.push or -Combat.RHYTHM.miss), 0.02, 1)
		remotes.Mash:FireServer(offset)
		pushFx(clash, good, 2.2)
		VFX.slam(good and "¡CLAVADO!" or "¡A DESTIEMPO!", good and PURPLE or Color3.fromRGB(255, 90, 90), 0.4, 0.2)
		return
	end
	if now - clash.lastPress < 1 / Combat.MAX_PRESSES_PER_SEC then
		return
	end
	clash.lastPress = now
	clash.progress = math.min(clash.progress + clash.perPress, 1)
	remotes.Mash:FireServer()
	pushFx(clash, true, 1)
	clash.ui.prompt.Text = promptText()
end

-- Punto del medidor de revoluciones (0-1): sube y baja mientras mantienes.
local function revValue(clash, now: number): number
	local t = ((now - (clash.revStart or now)) / Combat.REV.time) % 2
	return t <= 1 and t or 2 - t
end

-- Soltar el botón: en el estilo "rev" descarga las revoluciones.
local function release()
	local clash = localClash
	if not clash or clash.style ~= "rev" or not clash.revStart then
		return
	end
	local now = os.clock()
	local value = revValue(clash, now)
	clash.revStart = nil
	if now - clash.lastPress < Combat.REV.time * 0.35 then
		return
	end
	clash.lastPress = now
	local good = value >= Combat.REV.zone[1] and value <= Combat.REV.zone[2]
	clash.progress = math.clamp(clash.progress + clash.perPress * (good and Combat.REV.push or -Combat.REV.miss), 0.02, 1)
	remotes.Mash:FireServer(value)
	pushFx(clash, good, 3)
	VFX.slam(good and "¡A TOPE!" or "¡SE HA CALADO!", good and PURPLE or Color3.fromRGB(255, 90, 90), 0.45, 0.2)
end

local function restoreCamera()
	local camera = workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Custom
	VFX.tween(camera, 0.3, { FieldOfView = 70 })
	Clash.cameraBusy = false
end

local function endLocal(result: string)
	local clash = localClash
	if not clash then
		return
	end
	localClash = nil
	ContextActionService:UnbindAction(MASH_ACTION)
	if clash.ui then
		clash.ui.gui:Destroy()
	end
	for _, effect in clash.effects do
		effect:Destroy()
	end
	if clash.mode == "qte" then
		if result == "win" then
			-- El remate coge la cámara tal cual está; por si no llegara, se suelta sola.
			task.delay(0.6, function()
				if Clash.cameraBusy and not Clash.finisherTookCamera then
					restoreCamera()
				end
			end)
		else
			restoreCamera()
		end
	end
	if result == "lose" and not clash.pvp and Combat.CLASH_LOSE_KILLS == false then
		-- Contra enemigos perder ya no mata (Config/Combat): sales despedido hacia atrás.
		VFX.slam("¡UF! ¡OTRA VEZ!", Color3.fromRGB(255, 200, 90), 1)
		VFX.shake(0.8, 0.3)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			task.delay(0.1, function()
				root.AssemblyLinearVelocity = -clash.dir * 50 + Vector3.new(0, 28, 0)
			end)
		end
	elseif result == "lose" then
		VFX.screenFlash(GREEN, 0.7, 0.8)
		VFX.slam("¡TALADRO ROTO!", Color3.fromRGB(255, 80, 80), 1.4)
	elseif result == "draw" then
		VFX.slam("¡EMPATE!", Color3.fromRGB(255, 240, 200), 0.8)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			task.delay(0.1, function()
				root.AssemblyLinearVelocity = -clash.dir * 45 + Vector3.new(0, 30, 0)
			end)
		end
	end
end

local function startLocal(world, mode: string, playerLevel: number, enemyLevel: number, pvp: boolean, style: string)
	local camera = workspace.CurrentCamera
	local perPress, enemyPerSec = CombatFormulas.clashRates(playerLevel, enemyLevel)
	local clash = {
		mode = mode,
		pvp = pvp == true,
		style = style,
		beatDone = 0,
		revStart = nil :: number?,
		progress = 0.5,
		shown = 0.5,
		perPress = perPress,
		enemyPerSec = pvp and 0 or enemyPerSec, -- en PvP empuja el rival, no el reloj
		activeAt = os.clock() + Combat.CLASH_INTRO,
		startedAt = os.clock(),
		lastPress = 0,
		dir = world.dir,
		world = world,
		effects = {},
		ui = nil,
		fromCFrame = camera.CFrame,
		fromFov = camera.FieldOfView,
		announced = false,
	}
	localClash = clash

	if mode == "dominate" then
		VFX.slam("¡APLASTANTE!", PURPLE, Combat.OVERWHELM_TIME - 0.3)
		VFX.shake(0.3, Combat.OVERWHELM_TIME)
		return
	end
	if mode == "crushed" then
		-- Sin cámara: solo aviso y temblor creciente.
		VFX.slam("¡DEMASIADO PODEROSO!", Color3.fromRGB(200, 80, 255), Combat.OVERWHELM_TIME - 0.3)
		VFX.shake(0.5, Combat.OVERWHELM_TIME)
		return
	end

	-- Quick time: cámara lateral y ambiente oscuro como en la referencia.
	Clash.cameraBusy = true
	Clash.finisherTookCamera = false
	camera.CameraType = Enum.CameraType.Scriptable
	table.insert(clash.effects, VFX.lighting("ColorCorrectionEffect", { Brightness = -0.28, Contrast = 0.45, Saturation = 0.25, TintColor = Color3.fromRGB(215, 200, 255) }))
	table.insert(clash.effects, VFX.lighting("DepthOfFieldEffect", { FocusDistance = 11, InFocusRadius = 7, FarIntensity = 1, NearIntensity = 0 }))
	VFX.screenFlash(Color3.new(1, 1, 1), 0.35, 0.9)
	VFX.slam("¡CHOQUE DE TALADROS!", Color3.fromRGB(255, 240, 200), Combat.CLASH_INTRO)
	VFX.sound("Clash")
	clash.ui = buildGui(playerLevel, enemyLevel)
	clash.ui.tap.MouseButton1Down:Connect(mash)
	clash.ui.tap.MouseButton1Up:Connect(release)

	ContextActionService:BindActionAtPriority(MASH_ACTION, function(_, state)
		if state == Enum.UserInputState.Begin then
			mash()
		elseif state == Enum.UserInputState.End or state == Enum.UserInputState.Cancel then
			release()
		end
		return Enum.ContextActionResult.Sink
	end, false, 3000,
		Enum.KeyCode.E, Enum.KeyCode.Space, Enum.KeyCode.F, Enum.UserInputType.MouseButton1,
		Enum.KeyCode.ButtonX, Enum.KeyCode.ButtonA, Enum.KeyCode.ButtonR2)
end

------------------------------------------------------------------ EFECTOS DEL MUNDO
local function stopWorld(who: Player)
	local world = active[who]
	if world then
		active[who] = nil
		world.purple:destroy()
		world.green:destroy()
		world.core:Destroy()
		for _, highlight in world.outlines do
			highlight:Destroy()
		end
		for _, character in world.braced do
			Poses.hold(character, "Brace", false)
		end
		world.motes:Destroy()
	end
end

local function onClashStart(who: Player, enemyModel: Model, mode: string, playerLevel: number, enemyLevel: number, rival: Player?, style: string?)
	if typeof(who) ~= "Instance" or typeof(enemyModel) ~= "Instance" then
		return
	end
	stopWorld(who)
	-- PvP visto por el rival: se intercambian los papeles para que cada uno
	-- se vea a sí mismo a la izquierda y en morado.
	local hero: Player = who
	local pvp = typeof(rival) == "Instance"
	if rival == player and who.Character then
		hero = player
		enemyModel = who.Character
		playerLevel, enemyLevel = enemyLevel, playerLevel
		mode = mode == "crushed" and "dominate" or mode == "dominate" and "crushed" or mode
	end
	local tipCFrame = VFX.drillTip(hero.Character)
	local enemyPoint = enemyTip(enemyModel)
	if not tipCFrame or not enemyPoint then
		return
	end
	local playerPoint = tipCFrame.Position
	-- De cuerpo a cuerpo y no de punta a punta: pegados, las puntas se cruzan.
	local heroRoot = hero.Character:FindFirstChild("HumanoidRootPart")
	local heroPoint = heroRoot and heroRoot.Position or playerPoint
	local enemyPivot = enemyModel:GetPivot().Position
	local dir = enemyPivot - heroPoint
	dir = Vector3.new(dir.X, 0, dir.Z)
	dir = dir.Magnitude > 0.05 and dir.Unit or tipCFrame.LookVector
	local contact = (heroPoint + enemyPivot) / 2
	contact = Vector3.new(contact.X, (playerPoint.Y + enemyPoint.Y) / 2, contact.Z)

	local heroDrill = drillInfo(hero.Character)
	local enemyDrill = drillInfo(enemyModel)
	local heroColor, enemyColor = heroDrill.color, enemyDrill.color
	local mid = heroColor:Lerp(enemyColor, 0.5):Lerp(Color3.new(1, 1, 1), 0.65)

	if mode == "instant" then
		VFX.flash(contact, heroColor, 10, 0.3)
		VFX.sparks(contact, heroColor, 40, 45)
		return
	end

	local core = VFX.part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 1.6, Position = contact, Color = Color3.new(1, 1, 1) })
	local light = Instance.new("PointLight")
	light.Range = 26
	light.Brightness = 5
	light.Color = mid
	light.Parent = core
	local world = {
		who = who,
		fighters = { hero.Character, enemyModel },
		mode = mode,
		dir = dir,
		contact = contact,
		shift = 0,
		core = core,
		-- Energía con la forma de cada taladro real, algo más grande para envolverlo.
		purple = VFX.energyDrill(heroDrill.length * 1.15, heroDrill.radius * 1.3, heroColor),
		green = VFX.energyDrill(enemyDrill.length * 1.15, enemyDrill.radius * 1.3, enemyColor),
		heroColor = heroColor,
		enemyColor = enemyColor,
		mid = mid,
		outlines = {},
		spin = 0,
		nextSpark = 0,
		nextBolt = 0,
		nextWave = 0,
		kick = 0,
		braced = {},
		groundY = contact.Y - 3.4,
		motes = VFX.motes(contact, mid, 26),
		startedAt = os.clock(),
	}
	-- Luz de cada color a su lado.
	for _, highlight in { outline(heroDrill.adornee, heroColor), outline(enemyDrill.adornee, enemyColor) } do
		table.insert(world.outlines, highlight)
	end
	for _, info in { { -1, heroColor }, { 1, enemyColor } } do
		local glow = Instance.new("PointLight")
		glow.Color = info[2]
		glow.Range = 22
		glow.Brightness = 3
		local holder = VFX.part({ Transparency = 1, Size = Vector3.one * 0.2, Position = contact + dir * info[1] * 4 })
		glow.Parent = holder
		holder.Parent = world.motes
	end
	VFX.scorch(Vector3.new(contact.X, world.groundY + 0.1, contact.Z), 14, 6)
	for i = 1, 3 do
		task.delay(i * 0.07, VFX.ring, CFrame.lookAt(contact, contact + dir), i % 2 == 0 and heroColor or enemyColor, 1, 12 + i * 6, 0.45)
	end
	-- Los dos empujan con todo el cuerpo mientras dura el choque.
	for _, character in { hero.Character, enemyModel } do
		if character and character:FindFirstChildOfClass("Humanoid") then
			Poses.hold(character, "Brace", true)
			table.insert(world.braced, character)
		end
	end
	active[who] = world
	VFX.flash(contact, Color3.new(1, 1, 1), 14, 0.4)
	VFX.star(contact, Color3.new(1, 1, 1), 26, 0.5)
	if hero == player then
		PURPLE, GREEN = heroColor, enemyColor
		startLocal(world, mode, playerLevel, enemyLevel, pvp, (not pvp and type(style) == "string") and style or "mash")
	end
end

local function onClashEnd(who: Player, _enemyModel: Model, result: string, rival: Player?)
	if rival == player then
		result = result == "win" and "lose" or result == "lose" and "win" or result
	end
	local world = active[who]
	if world then
		local color = result == "win" and world.heroColor or result == "lose" and world.enemyColor or Color3.new(1, 1, 1)
		VFX.flash(world.contact, color, 22, 0.5)
		VFX.star(world.contact, Color3.new(1, 1, 1), 40, 0.5)
		VFX.sparks(world.contact, color, 90, 60)
		VFX.pillar(world.contact + Vector3.new(0, 8, 0), color, 4, 40, 0.6)
		for _ = 1, 6 do
			VFX.lightning(world.contact, world.contact + Vector3.new(math.random(-12, 12), math.random(-2, 10), math.random(-12, 12)), color, 6, 1.6, 0.2)
		end
		task.delay(0.1, VFX.ring, CFrame.lookAt(world.contact, world.contact + Vector3.yAxis), Color3.new(1, 1, 1), 2, 34, 0.55)
		VFX.ring(CFrame.lookAt(world.contact, world.contact + world.dir), color, 2, 26, 0.5)
	end
	stopWorld(who)
	if who == player or rival == player then
		endLocal(result)
	end
end

-- Mientras dura la escena se quitan los paneles del juego.
local hiddenGuis = nil
local function hideHud(hide: boolean)
	if hide == (hiddenGuis ~= nil) then
		return
	end
	if hide then
		hiddenGuis = {}
		for _, gui in player.PlayerGui:GetChildren() do
			if gui:IsA("ScreenGui") and gui.Enabled and gui.Name:find("^Drillverse") then
				gui.Enabled = false
				table.insert(hiddenGuis, gui)
			end
		end
	else
		for _, gui in hiddenGuis do
			gui.Enabled = true
		end
		hiddenGuis = nil
	end
end

-- Lo que quede entre la cámara y el choque (rocas, otros enemigos) se hace invisible.
local faded = {}
local nextFade = 0
local function clearView(world, from: CFrame, distance: number)
	local now = os.clock()
	if now < nextFade then
		return
	end
	nextFade = now + 0.15
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = world.fighters
	local depth = distance - 1
	for _, part in workspace:GetPartBoundsInBox(from * CFrame.new(0, 1, 1.5 - depth / 2), Vector3.new(12, 8, depth + 3), params) do
		local scenery = part:FindFirstAncestor("Map") or part:FindFirstAncestor("CombatEnemies") or part:FindFirstAncestor("Miners")
		if scenery and math.max(part.Size.X, part.Size.Z) < 19 and not faded[part] then
			faded[part] = part.LocalTransparencyModifier
			part.LocalTransparencyModifier = 1
		end
	end
end
local function restoreView()
	for part, value in faded do
		part.LocalTransparencyModifier = value
	end
	table.clear(faded)
end

local function render(dt: number)
	local now = os.clock()
	hideHud(Clash.cameraBusy == true)
	for who, world in active do
		if not who.Parent then
			stopWorld(who)
			continue
		end
		world.spin += dt * 28
		local elapsed = now - world.startedAt
		local contact = world.contact + world.dir * world.shift
		local grow = math.clamp(elapsed / 0.35, 0, 1)
		world.kick = math.max(world.kick - dt * 7, 0)
		local pulse = 1 + math.sin(now * 40) * 0.08 + world.kick * 0.12
		-- Energía de cada taladro desde su dueño; las puntas se tocan.
		-- Semitransparente para que se vea el taladro de verdad dentro.
		world.purple:update(CFrame.lookAt(contact - world.dir * world.purple.length * grow, contact), grow * pulse, world.spin, 0.45)
		world.green:update(CFrame.lookAt(contact + world.dir * world.green.length * grow, contact), grow * pulse, -world.spin, 0.45)
		world.core.Position = contact
		world.core.Size = Vector3.one * (1.4 + math.sin(now * 55) * 0.5 + (world.mode == "crushed" and elapsed or 0))
		if now >= world.nextSpark then
			world.nextSpark = now + 0.07
			VFX.sparks(contact, math.random() < 0.5 and world.heroColor or world.enemyColor, 6, 40)
			if math.random() < 0.3 then
				VFX.star(contact, Color3.new(1, 1, 1), 14 + math.random() * 12, 0.25)
			end
			-- Rayas de energía que salen despedidas a cada lado, como en la referencia.
			local away = math.random() < 0.5 and -1 or 1
			local offset = Vector3.new(0, (math.random() - 0.5) * 3, 0) + Vector3.yAxis:Cross(world.dir) * (math.random() - 0.5) * 3
			VFX.streak(contact + offset, world.dir * away, away < 0 and world.heroColor or world.enemyColor, 10 + math.random() * 8, 0.28)
		end
		if now >= world.nextBolt then
			-- Rayos entre el centro y los taladros, y al suelo.
			world.nextBolt = now + 0.11 + math.random() * 0.12
			local side = math.random() < 0.5 and -1 or 1
			local target = contact + world.dir * side * (2 + math.random() * 3)
				+ Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 3
			VFX.lightning(contact, target, side < 0 and world.heroColor or world.enemyColor, 5, 0.7, 0.12)
			if math.random() < 0.35 then
				local ground = Vector3.new(contact.X + math.random(-5, 5), world.groundY, contact.Z + math.random(-5, 5))
				VFX.lightning(contact, ground, Color3.new(1, 1, 1), 6, 0.9, 0.14)
				VFX.sparks(ground, Color3.fromRGB(255, 240, 200), 6, 18)
			end
		end
		if now >= world.nextWave then
			-- Ondas por el suelo y cascotes que se levantan.
			world.nextWave = now + 0.45
			local floor = Vector3.new(contact.X, world.groundY + 0.2, contact.Z)
			VFX.ring(CFrame.lookAt(floor, floor + Vector3.yAxis), world.mid, 2, 26, 0.6)
			VFX.cubeBurst(floor, { Color3.fromRGB(120, 110, 130), world.heroColor, world.enemyColor }, 4, 20, world.groundY)
		end
		if world.mode == "crushed" then
			-- El verde se come al morado.
			world.shift = -math.min(elapsed / Combat.OVERWHELM_TIME, 1) * 2.2
		elseif world.mode == "dominate" then
			world.shift = math.min(elapsed / Combat.OVERWHELM_TIME, 1) * 2.2
		end
	end

	local clash = localClash
	if not clash or clash.mode ~= "qte" then
		if next(faded) and not Clash.cameraBusy then
			restoreView()
		end
		return
	end
	local world = clash.world
	local camera = workspace.CurrentCamera
	local elapsed = now - clash.startedAt
	local live = now >= clash.activeAt
	if live then
		if not clash.announced then
			clash.announced = true
			clash.ui.holder.Visible = true
			clash.ui.prompt.Visible = true
			local style = clash.style
			clash.ui.ring.Visible = style == "rhythm"
			clash.ui.rev.Visible = style == "rev"
			VFX.slam(style == "rhythm" and "¡PULSA AL RITMO!" or style == "rev" and "¡MANTÉN Y SUELTA EN VERDE!" or "¡MACHACA!", PURPLE, 0.9, 0.2)
		end
		if clash.style == "rhythm" then
			-- El anillo se cierra sobre el botón justo en cada golpe.
			local beat = Combat.RHYTHM.interval
			local untilBeat = beat - ((now - clash.activeAt) % beat)
			clash.ui.ringScale.Scale = 1 + untilBeat / beat * 1.6
			clash.ui.prompt.Text = promptText()
		elseif clash.style == "rev" then
			local value = clash.revStart and revValue(clash, now) or 0
			clash.ui.needle.Position = UDim2.fromScale(value, 0.5)
			clash.ui.prompt.Text = clash.revStart and "¡SUELTA!" or "MANTÉN"
			if clash.revStart then
				world.kick = math.max(world.kick, value * 0.6)
			end
		end
		clash.progress = math.max(clash.progress - clash.enemyPerSec * dt, 0)
		clash.ui.promptScale.Scale += (1 + math.sin(now * 14) * 0.06 - clash.ui.promptScale.Scale) * math.min(dt * 12, 1)
		if math.random() < dt * 30 then
			speedLine(clash.ui.gui)
		end
	end
	clash.shown += (clash.progress - clash.shown) * math.min(dt * 14, 1)
	clash.ui.fill.Size = UDim2.fromScale(math.clamp(clash.shown, 0.02, 1), 1)
	world.shift = (clash.shown - 0.5) * 3.2

	-- Cámara: de donde estaba a una vista lateral, con el jugador a la izquierda.
	local contact = world.contact + world.dir * world.shift * 0.5
	local side = Vector3.yAxis:Cross(world.dir)
	local distance = 11 - math.min(elapsed, 6) * 0.35
	local goal = CFrame.lookAt(contact - side * distance + Vector3.new(0, 0.6, 0), contact)
	clearView(world, goal, distance)
	local alpha = math.clamp(elapsed / 0.6, 0, 1)
	alpha = 1 - (1 - alpha) ^ 4
	local cframe = clash.fromCFrame:Lerp(goal, alpha)
	camera.CFrame = cframe + VFX.shakeOffset() * 0.35
	camera.FieldOfView = clash.fromFov + (48 - clash.fromFov) * alpha
end

function Clash.isLocalActive(): boolean
	return localClash ~= nil
end

function Clash.start(combatRemotes)
	remotes = combatRemotes
	remotes.ClashStart.OnClientEvent:Connect(onClashStart)
	remotes.ClashEnd.OnClientEvent:Connect(onClashEnd)
	remotes.ClashProgress.OnClientEvent:Connect(function(progress)
		if localClash and type(progress) == "number" then
			-- El servidor manda; se mezcla con la predicción local para que no dé tirones.
			localClash.progress += (progress - localClash.progress) * 0.5
		end
	end)
	RunService:BindToRenderStep("DrillverseClash", Enum.RenderPriority.Camera.Value + 5, render)
	player.CharacterAdded:Connect(function()
		-- Morir en mitad de un choque: se limpia todo.
		if localClash then
			endLocal("abort")
		end
		stopWorld(player)
	end)
end

return Clash
