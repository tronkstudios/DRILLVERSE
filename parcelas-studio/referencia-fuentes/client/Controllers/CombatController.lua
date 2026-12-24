-- Combate de taladros a pie (cliente): entrada de ataque, estocada, medidor
-- de temblor, daño recibido y arranque del resto de módulos de combate.
--
-- Atacar: tecla F, botón X del mando, clic/toque sobre un enemigo o el botón
-- ⚔ en pantallas táctiles. Hay que llevar el taladro en la mano.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Config.Combat)
local Fields = require(Shared.Config.Fields)
local CombatFormulas = require(Shared.CombatFormulas)
local Icons = require(Shared.Icons)

local CombatFolder = script.Parent.Parent:WaitForChild("Combat")
local VFX = require(CombatFolder.VFX)
local Clash = require(CombatFolder.Clash)
local Finisher = require(CombatFolder.Finisher)
local EnemyView = require(CombatFolder.EnemyView)
local Telegraphs = require(CombatFolder.Telegraphs)
local Moves = require(CombatFolder.Moves)
local Abilities = require(CombatFolder.Abilities)
local Poses = require(CombatFolder.Poses)
local HudLayout = require(script.Parent.HudLayout)
local Hotbar = require(script.Parent.HotbarController)

local player = Players.LocalPlayer
local CombatController = {}

local remotes
local lastAttack = 0
local comboStep = 0
local lastDodge = 0
local blocking = false
local stunnedUntil = 0
local guardBrokenUntil = 0
local savedWalkSpeed = 16
local ui = {}
local PURPLE = Combat.PLAYER_ENERGY

local function equippedDrill(character: Model?): Tool?
	if character then
		for _, item in character:GetChildren() do
			if item:IsA("Tool") and item:GetAttribute("DrillId") then
				return item
			end
		end
	end
	return nil
end

-- Estocada: el taladro sale hacia delante con una punta de energía morada.
local function swing(who: Player, step: number?)
	local heavy = step == 3
	local character = who.Character
	local PURPLE = VFX.energyOf(character) -- color del taladro que lleva
	local tool = equippedDrill(character)
	local tip = VFX.drillTip(character)
	if not tool or not tip then
		return
	end
	local baseGrip = tool:GetAttribute("BaseGrip")
	if typeof(baseGrip) ~= "CFrame" then
		baseGrip = tool.Grip
		tool:SetAttribute("BaseGrip", baseGrip)
	end
	-- Mover el Grip hacia atrás empuja el taladro hacia delante en la mano.
	tool.Grip = baseGrip * CFrame.new(0, 0, 1.6)
	VFX.tween(tool, 0.22, { Grip = baseGrip }, Enum.EasingStyle.Back)

	local ghost = VFX.energyDrill(heavy and 5 or 3, heavy and 1.6 or 0.9, heavy and Color3.fromRGB(255, 200, 90) or PURPLE)
	local startedAt = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local alpha = (os.clock() - startedAt) / 0.22
		local now = VFX.drillTip(character)
		if alpha >= 1 or not now then
			connection:Disconnect()
			ghost:destroy()
			return
		end
		ghost:update(now * CFrame.new(0, 0, 1.2 - alpha * 1.5), 0.5 + alpha * 0.6, alpha * (heavy and 30 or 14), alpha)
	end)
	VFX.sparks(tip.Position, PURPLE, 8, 20)
	if heavy then
		-- Golpe fuerte: anillos dorados en cadena a lo largo de la estocada.
		for i = 1, 3 do
			local at = tip.Position + tip.LookVector * (i - 1) * 1.6
			task.delay((i - 1) * 0.04, VFX.ring, CFrame.lookAt(at, at + tip.LookVector), Color3.fromRGB(255, 200, 90), 0.6, 4 + i * 1.5, 0.3)
		end
		VFX.flash(tip.Position, Color3.fromRGB(255, 220, 140), 5, 0.25)
	end
	-- Anillo en la punta y rayas de velocidad hacia delante.
	local forward = tip.LookVector
	VFX.ring(CFrame.lookAt(tip.Position, tip.Position + forward), PURPLE, 0.4, 3.2, 0.22)
	for _ = 1, 5 do
		local offset = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2.2
		VFX.streak(tip.Position + offset - forward * 2.5, forward, math.random() < 0.5 and PURPLE or Color3.new(1, 1, 1), 5, 0.18)
	end
	-- Animación propia según el paso del combo.
	Poses.play(character, step == 3 and "Heavy" or step == 2 and "Slash" or "Thrust")
end

-- Auto-apuntado (19-12, apto para niños): enemigo más cercano a menos de AIM_ASSIST_RANGE.
local function aimTarget(root: BasePart): (Model?, number)
	local model, distance = EnemyView.nearest(root.Position)
	if model and distance <= (Combat.AIM_ASSIST_RANGE or 0) then
		return model, distance
	end
	return nil, math.huge
end

-- Sin el taladro en la mano no se puede pegar. Con un enemigo cerca, lo saca solo de la mochila
-- (antes el botón no hacía nada y no decía por qué). Devuelve true si ya lo lleva en la mano.
local equipping = false
local function ensureDrill(character: Model, humanoid: Humanoid): boolean
	if equippedDrill(character) then
		return true
	end
	local root = character:FindFirstChild("HumanoidRootPart")
	local backpack = player:FindFirstChildOfClass("Backpack")
	if equipping or not backpack or not root or not root:IsA("BasePart") or not aimTarget(root) then
		return false
	end
	for _, item in backpack:GetChildren() do
		if item:IsA("Tool") and item:GetAttribute("DrillId") then
			equipping = true
			humanoid:EquipTool(item)
			task.delay(0.25, function()
				equipping = false
			end)
			return false
		end
	end
	return false
end

local function attack(): boolean
	local now = os.clock()
	if now - lastAttack < Combat.ATTACK_COOLDOWN or Clash.isLocalActive() or Clash.cameraBusy then
		return false
	end
	if blocking or now < stunnedUntil then
		return false
	end
	if player:GetAttribute("CombatDisabled") then
		return false
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 or not equippedDrill(character) then
		return false
	end
	comboStep = (now - lastAttack <= Combat.COMBO_RESET) and comboStep % 3 + 1 or 1
	lastAttack = now
	local root = character:FindFirstChild("HumanoidRootPart")
	-- Auto-apuntado: se gira hacia el enemigo más cercano y le dice al servidor a quién apunta.
	local target, distance = nil, math.huge
	if root and root:IsA("BasePart") then
		target, distance = aimTarget(root)
		if target then
			local at = target:GetPivot().Position
			local flatAt = Vector3.new(at.X, root.Position.Y, at.Z)
			if (flatAt - root.Position).Magnitude > 0.5 then
				root.CFrame = CFrame.lookAt(root.Position, flatAt)
			end
		end
	end
	remotes.Attack:FireServer(nil, target)
	swing(player, comboStep)
	local impulse = comboStep == 3 and 38 or 22
	if target and distance > 9 then
		impulse = math.max(impulse, Combat.AIM_LUNGE or impulse) -- lejos: saltito hasta él
	elseif target and distance < 5 then
		impulse = 8 -- pegado: casi sin impulso, para no atravesarlo
	end
	-- Pequeño impulso hacia delante (hacia el enemigo, si lo hay).
	if root and root:IsA("BasePart") and humanoid.FloorMaterial ~= Enum.Material.Air then
		root.AssemblyLinearVelocity += root.CFrame.LookVector * impulse
	end
	return true
end

-- Botón de ataque: según la situación sale un movimiento distinto.
--   en guardia -> Barrido · en el aire -> Caída en barrena · recién esquivado ->
--   Contraestocada · si no, golpe del combo. Mantenerlo tras el 1.er golpe carga
--   la Perforación; tras el 2.º, lanza el Sacacorchos.
local hold = nil -- { at, step } mientras el botón de ataque sigue pulsado
local perfectUntil = 0

local function attackDown()
	local now = os.clock()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and humanoid and humanoid.Health > 0 and not ensureDrill(character, humanoid) then
		return -- lo está sacando de la mochila: el siguiente toque ya pega
	end
	if not humanoid or humanoid.Health <= 0 or not equippedDrill(character) or Clash.isLocalActive() or Clash.cameraBusy
		or now < stunnedUntil or player:GetAttribute("CombatDisabled") or Moves.isBusy() then
		return
	end
	if blocking then
		if Moves.sweep() then
			lastAttack, comboStep = now, 0
		end
		return
	end
	if now - lastAttack < Combat.ATTACK_COOLDOWN * 0.5 then
		return
	end
	if humanoid.FloorMaterial == Enum.Material.Air then
		if Moves.plunge() then
			lastAttack, comboStep = now, 0
		end
		return
	end
	if now - lastDodge <= Combat.Moves.Dash.window then
		if Moves.dash(now < perfectUntil) then
			lastAttack, comboStep = now, 0
			perfectUntil = 0
		end
		return
	end
	if attack() then
		hold = { at = now, step = comboStep }
	end
end

local function attackUp()
	hold = nil
	if Moves.isCharging() and Moves.releaseCharge() then
		lastAttack, comboStep = os.clock(), 0
	end
end

-- Se llama cada fotograma: ¿lleva el botón pulsado lo bastante?
local function updateHold()
	local state = hold
	if not state or os.clock() - state.at < Combat.HOLD_TIME then
		return
	end
	hold = nil
	if blocking or os.clock() < stunnedUntil or Clash.isLocalActive() then
		return
	end
	if state.step == 1 then
		Moves.beginCharge()
	elseif state.step == 2 and Moves.launcher() then
		lastAttack, comboStep = os.clock(), 0
	end
end

-- Imagen fantasma del personaje (estela de la esquiva).
local function afterimage(character: Model)
	for _, part in character:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 and part.Name ~= "HumanoidRootPart" then
			local ghost = VFX.part({ Size = part.Size, CFrame = part.CFrame, Color = PURPLE, Transparency = 0.45 })
			VFX.tween(ghost, 0.35, { Transparency = 1 })
			task.delay(0.4, ghost.Destroy, ghost)
		end
	end
end

local function dodgeFx(who: Player)
	local character = who.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not character or not root or not root:IsA("BasePart") then
		return
	end
	Poses.play(character, "Dodge")
	VFX.dust(root.Position - Vector3.new(0, 2.5, 0), Color3.fromRGB(200, 190, 220), 12)
	for i = 0, 3 do
		task.delay(i * 0.05, afterimage, character)
	end
end

local function dodge()
	local now = os.clock()
	if now - lastDodge < Combat.DODGE_COOLDOWN or Clash.isLocalActive() or Clash.cameraBusy or player:GetAttribute("CombatDisabled") then
		return
	end
	if blocking or now < stunnedUntil then
		return
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if not humanoid or humanoid.Health <= 0 or not root or not root:IsA("BasePart") then
		return
	end
	lastDodge = now
	remotes.Dodge:FireServer()
	-- Hacia donde te mueves; si estás quieto, hacia atrás.
	local direction = humanoid.MoveDirection
	if direction.Magnitude < 0.1 then
		direction = -root.CFrame.LookVector
	end
	direction = Vector3.new(direction.X, 0, direction.Z).Unit
	root.AssemblyLinearVelocity = direction * Combat.DODGE_SPEED + Vector3.new(0, 8, 0)
	dodgeFx(player)
	VFX.fovPunch(6, 0.3)
end

-- Guardia: se mantiene pulsada. Levantarla justo antes del golpe es una parada.
local function setBlocking(on: boolean)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local now = os.clock()
	if on and (not humanoid or humanoid.Health <= 0 or not equippedDrill(character) or Clash.isLocalActive() or Clash.cameraBusy
		or now < stunnedUntil or now < guardBrokenUntil or player:GetAttribute("CombatDisabled")) then
		on = false
	end
	if on == blocking then
		return
	end
	blocking = on
	remotes.Block:FireServer(on)
	if humanoid then
		if on then
			savedWalkSpeed = humanoid.WalkSpeed
			humanoid.WalkSpeed = Combat.BLOCK_WALKSPEED
		else
			humanoid.WalkSpeed = savedWalkSpeed
		end
	end
end

-- Escudo de energía que aparece delante de quien para o bloquea.
local function shieldFx(character: Model, color: Color3, size: number)
	local root = character:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then
		return
	end
	local front = root.CFrame * CFrame.new(0, 0.3, -2.2)
	for i = 1, 2 do
		local disc = VFX.part({
			Shape = Enum.PartType.Cylinder,
			Size = Vector3.new(0.12, size * (0.6 + i * 0.2), size * (0.6 + i * 0.2)),
			CFrame = front * CFrame.Angles(0, math.rad(90), 0),
			Color = i == 1 and Color3.new(1, 1, 1) or color,
			Transparency = 0.35,
		})
		VFX.tween(disc, 0.3, { Size = Vector3.new(0.05, size * (1 + i * 0.5), size * (1 + i * 0.5)), Transparency = 1 })
		task.delay(0.35, disc.Destroy, disc)
	end
	VFX.sparks(front.Position, color, 16, 28)
end

local function onGuard(who: Player, kind: string, _attackerModel: Model?, attacker: Player?)
	if typeof(who) ~= "Instance" or not who:IsA("Player") or not who.Character then
		return
	end
	local character = who.Character
	local root = character:FindFirstChild("HumanoidRootPart")
	local position = root and root:IsA("BasePart") and (root.CFrame * CFrame.new(0, 0.3, -2.2)).Position or character:GetPivot().Position
	local energy = VFX.energyOf(character)
	if kind == "parry" then
		Poses.play(character, "Parry")
		shieldFx(character, energy, 7)
		VFX.flash(position, Color3.new(1, 1, 1), 9, 0.3)
		VFX.star(position, Color3.new(1, 1, 1), 22, 0.35)
		VFX.ring(CFrame.lookAt(position, position + Vector3.yAxis), energy, 1, 14, 0.35)
		for _ = 1, 4 do
			VFX.lightning(position, position + Vector3.new(math.random(-6, 6), math.random(-1, 6), math.random(-6, 6)), energy, 4, 0.9, 0.14)
		end
		if typeof(attacker) == "Instance" and attacker:IsA("Player") then
			Poses.play(attacker.Character, "Stun")
		end
		if who == player then
			VFX.slam("¡PARADA!", Color3.fromRGB(255, 240, 200), 0.7, 0.36)
			VFX.fovPunch(-7, 0.3)
			VFX.shake(0.5, 0.2)
		elseif attacker == player then
			stunnedUntil = os.clock() + Combat.PARRY_STUN
			comboStep = 0
			VFX.slam("¡TE HAN PARADO!", Color3.fromRGB(255, 90, 90), 0.8, 0.36)
			VFX.shake(0.8, 0.3)
		end
	elseif kind == "block" then
		shieldFx(character, energy, 4.5)
		if who == player then
			VFX.shake(0.3, 0.12)
		end
	elseif kind == "break" then
		Poses.play(character, "Stun")
		VFX.flash(position, Color3.fromRGB(255, 80, 80), 8, 0.3)
		VFX.sparks(position, Color3.fromRGB(255, 120, 90), 40, 45)
		VFX.ring(CFrame.lookAt(position, position + Vector3.yAxis), Color3.fromRGB(255, 80, 80), 1, 16, 0.4)
		VFX.cubeBurst(position, { energy, Color3.new(1, 1, 1) }, 10, 26, position.Y - 3)
		if who == player then
			guardBrokenUntil = os.clock() + Combat.GUARD_BREAK_TIME
			setBlocking(false)
			VFX.slam("¡GUARDIA ROTA!", Color3.fromRGB(255, 90, 90), 0.9, 0.36)
			VFX.shake(1, 0.35)
		elseif attacker == player then
			VFX.slam("¡GUARDIA ROTA!", Color3.fromRGB(255, 205, 60), 0.7, 0.36)
		end
	end
end

local CLICK_RANGE = Combat.AIM_ASSIST_RANGE or 14 -- studs: más cerca que esto, el clic o toque ataca aunque no apuntes al enemigo

local function enemyUnderPointer(position: Vector3): boolean
	local folder = workspace:FindFirstChild("CombatEnemies")
	if not folder then
		return false
	end
	local camera = workspace.CurrentCamera
	local ray = camera:ViewportPointToRay(position.X, position.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { folder }
	if workspace:Raycast(ray.Origin, ray.Direction * 200, params) ~= nil then
		return true
	end
	-- Con un enemigo encima, cualquier clic ataca (no hace falta apuntarle).
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if root and root:IsA("BasePart") then
		local _, distance = EnemyView.nearest(root.Position)
		return distance <= CLICK_RANGE
	end
	return false
end

------------------------------------------------------------------ INTERFAZ
-- Botones táctiles de combate (ATQ, DEF, ESQ) en la esquina de abajo a la derecha, alrededor del
-- botón de saltar de Roblox y del de la habilidad, sin tocar la tarjeta del objetivo, los copos,
-- los avisos ni las cartas de recompensa. Antes iban fijos a 150-250 px del borde: en móviles
-- apaisados subían hasta la tarjeta y en tableta el de atacar tapaba el nombre de la habilidad
-- (prueba tests/luau/hud_solapes.py, 19-12).
--   · Móvil (lado corto <= 500, saltar de 70 px): ATQ encima de saltar; DEF y ESQ a su izquierda.
--   · Tableta (saltar de 120 px): ATQ encima de saltar, DEF encima de ATQ, ESQ encima de la habilidad.
--   · Vertical: en fila entre las cartas de recompensa (que ahí ocupan todo el ancho) y saltar.
local function layoutButtons()
	if not ui.attack then
		return
	end
	local view = workspace.CurrentCamera.ViewportSize
	local w, h = view.X, view.Y
	local m = Hotbar.metrics(w, h)
	local cardsTop = m.prizes + 54 + 8 -- alto ocupado por las cartas de recompensa, desde abajo
	local bandLeft = (w - m.prizeWidth) / 2
	local spots
	if math.min(w, h) <= 500 then
		local attack = if h < 340 then 76 else 80
		if h > w then
			-- En vertical las cartas ocupan todo el ancho: fila entre ellas y saltar/habilidad.
			local row = math.clamp(m.prizes - 98 - 6, 48, 62)
			spots = {
				{ ui.attack, 25 + (70 - row) / 2, 98, row },
				{ ui.block, 102, 98, row },
				{ ui.dodge, 102 + row + 8, 98, row },
			}
		else
			spots = {
				{ ui.attack, 25, 98, attack },
				{ ui.block, 25 + attack + 8, 98, 62 },
				{ ui.dodge, 25 + attack + 8 + 62 + 8, 98, 62 },
			}
		end
	else
		spots = {
			{ ui.attack, 62, 220, 96 },
			{ ui.block, 76, 220 + 96 + 10, 68 },
			{ ui.dodge, 217, 302, 68 },
		}
	end
	for _, spot in spots do
		local button, right, bottom, size = spot[1], spot[2], spot[3], spot[4]
		-- Si cae sobre la franja central de las cartas de recompensa, sube por encima de ellas.
		if h <= w and w - right - size < w - bandLeft then
			bottom = math.max(bottom, cardsTop)
		end
		button.Position = UDim2.new(1, -right, 1, -bottom)
		button.Size = UDim2.fromOffset(size, size)
	end
	HudLayout.refresh() -- la columna derecha vuelve a mirar hasta dónde puede bajar
end

local function buildUi()
	local gui = Instance.new("ScreenGui")
	gui.Name = "CombatHud"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 5

	-- Medidor de temblor (solo dentro de un campo que tiemble).
	local tremor = Instance.new("Frame")
	tremor.AnchorPoint = Vector2.new(0.5, 0)
	tremor.Position = UDim2.new(0.5, 0, 0, 142)
	tremor.Size = UDim2.fromOffset(300, 22)
	tremor.BackgroundColor3 = Color3.fromRGB(60, 40, 30)
	tremor.BorderSizePixel = 0
	tremor.Visible = false
	tremor.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = tremor
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(60, 40, 30)
	stroke.Parent = tremor
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 150, 40)
	fill.BorderSizePixel = 0
	fill.Parent = tremor
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 10)
	fillCorner.Parent = fill
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Text = "Temblor"
	label.ZIndex = 2
	label.Parent = tremor
	ui.tremor, ui.tremorFill, ui.tremorLabel = tremor, fill, label

	-- Botón de ataque para pantallas táctiles.
	local button = Instance.new("TextButton")
	button.AnchorPoint = Vector2.new(1, 1)
	button.Position = UDim2.new(1, -110, 1, -150)
	button.Size = UDim2.fromOffset(96, 96) -- 19-12: 84 -> 96 (dedos pequeños)
	button.BackgroundColor3 = PURPLE
	button.Font = Enum.Font.FredokaOne
	button.TextScaled = true
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Text = "ATQ"
	button.Visible = false
	button.Parent = gui
	local buttonCorner = Instance.new("UICorner")
	buttonCorner.CornerRadius = UDim.new(0.5, 0)
	buttonCorner.Parent = button
	local buttonStroke = Instance.new("UIStroke")
	buttonStroke.Thickness = 4
	buttonStroke.Color = Color3.fromRGB(60, 40, 30)
	buttonStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	buttonStroke.Parent = button
	button.MouseButton1Down:Connect(attackDown)
	button.MouseButton1Up:Connect(attackUp)
	button.MouseLeave:Connect(attackUp)
	ui.attack = button

	-- Botón de esquiva para pantallas táctiles.
	local dash = button:Clone()
	dash.Position = UDim2.new(1, -212, 1, -104)
	dash.Size = UDim2.fromOffset(68, 68)
	dash.BackgroundColor3 = Color3.fromRGB(70, 160, 255)
	dash.Text = "ESQ"
	dash.Parent = gui
	dash.MouseButton1Down:Connect(dodge)
	ui.dodge = dash

	-- Botón de guardia para pantallas táctiles (mantener).
	local shield = button:Clone()
	shield.Position = UDim2.new(1, -110, 1, -252)
	shield.Size = UDim2.fromOffset(68, 68)
	shield.BackgroundColor3 = Color3.fromRGB(90, 200, 140)
	shield.Text = "DEF"
	shield.Parent = gui
	shield.MouseButton1Down:Connect(function()
		setBlocking(true)
	end)
	shield.MouseButton1Up:Connect(function()
		setBlocking(false)
	end)
	shield.MouseLeave:Connect(function()
		setBlocking(false)
	end)
	ui.block = shield

	-- Cada botón con su dibujo; las letras solo quedan si el icono no existiera.
	for target, name in { [button] = "attack", [dash] = "dodge", [shield] = "guard" } do
		if Icons.has(name) then
			target.Text = ""
			Icons.new(target, name, { Size = UDim2.fromScale(0.74, 0.74), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5) })
		end
	end

	-- Interruptor de PvP (voluntario; solo cuenta dentro de los campos).
	local pvp = Instance.new("TextButton")
	pvp.AnchorPoint = Vector2.new(1, 0.5)
	pvp.Position = UDim2.new(1, -126, 0.5, 128)
	pvp.Size = UDim2.fromOffset(120, 44)
	pvp.Font = Enum.Font.FredokaOne
	pvp.TextScaled = true
	pvp.TextColor3 = Color3.new(1, 1, 1)
	pvp.Visible = false
	pvp.Parent = gui
	local pvpCorner = Instance.new("UICorner")
	pvpCorner.CornerRadius = UDim.new(0, 12)
	pvpCorner.Parent = pvp
	local pvpStroke = Instance.new("UIStroke")
	pvpStroke.Thickness = 3
	pvpStroke.Color = Color3.fromRGB(60, 40, 30)
	pvpStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	pvpStroke.Parent = pvp
	local pvpPad = Instance.new("UIPadding")
	pvpPad.PaddingTop = UDim.new(0.15, 0)
	pvpPad.PaddingBottom = UDim.new(0.15, 0)
	pvpPad.Parent = pvp
	pvp.MouseButton1Click:Connect(function()
		remotes.TogglePvP:FireServer()
	end)
	ui.pvp = pvp

	-- Viñeta roja al recibir daño.
	local hurt = Instance.new("Frame")
	hurt.Size = UDim2.fromScale(1, 1)
	hurt.BackgroundColor3 = Color3.fromRGB(255, 40, 40)
	hurt.BackgroundTransparency = 1
	hurt.BorderSizePixel = 0
	hurt.Parent = gui
	ui.hurt = hurt

	gui.Parent = player:WaitForChild("PlayerGui")
	layoutButtons()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(layoutButtons)
end

local function updateHud()
	local fieldId = player:GetAttribute("CombatField") or 0
	local tremorOn = Fields[fieldId] ~= nil and not Combat.TREMOR.disabledFields[fieldId]
	local cinematic = player:GetAttribute("Cinematic") == true -- escenas: sin interfaz de combate
	-- Con una ventana abierta (Minas, Tienda...) la barra se esconde: antes se pintaba encima de su título.
	ui.tremor.Visible = tremorOn and not Clash.cameraBusy and not cinematic and not HudLayout.windowOpen() and not HudLayout.menuOpen()
	if tremorOn then
		local value = remotes.Parent:GetAttribute("Tremor" .. fieldId) or 0
		VFX.tween(ui.tremorFill, 0.3, { Size = UDim2.fromScale(value / 100, 1) })
		ui.tremorFill.BackgroundColor3 = Color3.fromRGB(255, 150, 40):Lerp(Color3.fromRGB(255, 50, 50), value / 100)
		ui.tremorLabel.Text = string.format("Temblor %d%% · Nv. %d", value, player:GetAttribute("CombatLevel") or 1)
		if value >= 85 then
			VFX.shake(0.12, 0.3)
		end
	end
	local pvpOn = player:GetAttribute("PvP") == true
	-- El botón de PvP solo sale en el mundo abierto (o si lo llevas activado).
	ui.pvp.Visible = Combat.PVP.enabled and (player:GetAttribute("OpenWorld") == true or pvpOn) and not Clash.cameraBusy and not cinematic
	ui.pvp.Text = pvpOn and "PvP: SÍ" or "PvP: NO"
	ui.pvp.BackgroundColor3 = pvpOn and Color3.fromRGB(230, 60, 60) or Color3.fromRGB(170, 165, 160)
	-- Botón táctil: solo si hay un enemigo cerca.
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local near = false
	if root and root:IsA("BasePart") then
		local nearest, distance = EnemyView.nearest(root.Position)
		-- Con pelea cerca, el personaje adopta la postura de combate y mira al rival.
		local fighting = distance < 45 and equippedDrill(player.Character) ~= nil and not Clash.cameraBusy
		Poses.setCombat(player.Character, fighting, fighting and nearest and nearest:GetPivot().Position + Vector3.new(0, 3, 0) or nil)
		near = distance < 60 or (pvpOn and player:GetAttribute("OpenWorld") == true)
	end
	local touchButtons = UserInputService.TouchEnabled and near and not Clash.cameraBusy and not cinematic
	if ui.attack.Visible ~= touchButtons then
		ui.attack.Visible = touchButtons
		ui.dodge.Visible = touchButtons
		ui.block.Visible = touchButtons
		HudLayout.refresh() -- los copos y los avisos se apartan de los botones (o vuelven)
	end
end

function CombatController.start()
	remotes = ReplicatedStorage:WaitForChild("CombatRemotes")
	local map = {}
	for _, name in { "Attack", "Mash", "TogglePvP", "Dodge", "Ability", "Block", "Guard", "Swing", "Hit", "PlayerHit", "ClashStart", "ClashProgress", "ClashEnd", "Finisher", "Shatter", "Quake", "Telegraph", "Projectile", "Boss", "Move" } do
		map[name] = remotes:WaitForChild(name)
	end
	map.Parent = remotes
	remotes = map

	VFX.start()
	buildUi()
	EnemyView.start(remotes)
	Telegraphs.start(remotes)
	Moves.start(remotes)
	Clash.start(remotes)
	Finisher.start(remotes)
	Abilities.start(remotes)
	Poses.start()
	remotes.Guard.OnClientEvent:Connect(onGuard)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonX then
			attackDown()
		elseif input.KeyCode == Enum.KeyCode.Q or input.KeyCode == Enum.KeyCode.ButtonB then
			dodge()
		elseif input.KeyCode == Enum.KeyCode.R or input.KeyCode == Enum.KeyCode.ButtonY then
			Abilities.use()
		elseif input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.ButtonL2 then
			setBlocking(true)
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			if enemyUnderPointer(input.Position) then
				attackDown()
			end
		end
	end)

	UserInputService.InputEnded:Connect(function(input)
		if input.KeyCode == Enum.KeyCode.C or input.KeyCode == Enum.KeyCode.ButtonL2 then
			setBlocking(false)
		elseif input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonX
			or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			attackUp()
		end
	end)
	RunService.RenderStepped:Connect(updateHold)
	-- Esquiva perfecta: la Contraestocada siguiente sale reforzada.
	remotes.Move.OnClientEvent:Connect(function(who, move)
		if who == player and move == "Perfect" then
			perfectUntil = os.clock() + Combat.COUNTER_WINDOW
		end
	end)
	player.CharacterAdded:Connect(function()
		blocking = false
		hold = nil
	end)

	-- Estocadas de los demás jugadores.
	remotes.Swing.OnClientEvent:Connect(function(who, step)
		if typeof(who) == "Instance" and who:IsA("Player") and who ~= player then
			swing(who, step)
		end
	end)
	remotes.Dodge.OnClientEvent:Connect(function(who)
		if typeof(who) == "Instance" and who:IsA("Player") and who ~= player then
			dodgeFx(who)
		end
	end)
	-- Racha de bajas.
	player:GetAttributeChangedSignal("KillStreak"):Connect(function()
		local streak = player:GetAttribute("KillStreak") or 0
		if streak >= 2 then
			VFX.slam("RACHA x" .. streak, Color3.fromRGB(255, 150, 40), 1, 0.42)
		end
	end)

	-- Un enemigo golpea a un jugador.
	remotes.PlayerHit.OnClientEvent:Connect(function(who, _enemyModel, damage, guard)
		if typeof(who) ~= "Instance" or not who:IsA("Player") then
			return
		end
		if guard ~= "block" then
			Poses.play(who.Character, "Hit")
		end
		local root = who.Character and who.Character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			VFX.sparks(root.Position, Combat.ENEMY_ENERGY, 26, 34)
			VFX.flash(root.Position, Combat.ENEMY_ENERGY, 6, 0.25)
			VFX.star(root.Position, Combat.ENEMY_ENERGY, 9, 0.25)
			VFX.ring(CFrame.lookAt(root.Position, root.Position + Vector3.yAxis), Combat.ENEMY_ENERGY, 1, 9, 0.3)
			if type(damage) == "number" then
				VFX.damageNumber(root.Position + Vector3.new(0, 3, 0), "-" .. math.floor(damage), Color3.fromRGB(255, 90, 90))
			end
		end
		if who == player then
			VFX.shake(0.8, 0.3)
			ui.hurt.BackgroundTransparency = 0.55
			VFX.tween(ui.hurt, 0.4, { BackgroundTransparency = 1 })
		end
	end)

	-- El taladro de alguien revienta (los pedazos los crea el servidor).
	remotes.Shatter.OnClientEvent:Connect(function(who, position)
		if typeof(position) ~= "Vector3" then
			return
		end
		VFX.flash(position, Color3.new(1, 1, 1), 12, 0.4)
		VFX.star(position, Color3.new(1, 1, 1), 22, 0.45)
		VFX.sparks(position, Color3.fromRGB(255, 200, 120), 70, 50)
		VFX.pillar(position + Vector3.new(0, 10, 0), Color3.fromRGB(255, 120, 80), 3, 34, 0.6)
		VFX.cubeBurst(position, { Color3.fromRGB(200, 200, 215), Color3.fromRGB(255, 140, 80), Color3.fromRGB(90, 90, 100) }, 18, 30, position.Y - 3)
		for _ = 1, 4 do
			VFX.lightning(position, position + Vector3.new(math.random(-8, 8), math.random(2, 9), math.random(-8, 8)), Color3.fromRGB(255, 160, 90), 5, 1.4, 0.2)
		end
		task.delay(0.1, VFX.ring, CFrame.lookAt(position, position + Vector3.yAxis), Color3.new(1, 1, 1), 1, 24, 0.5)
		VFX.scorch(position - Vector3.new(0, 2.8, 0), 9, 3)
		VFX.ring(CFrame.lookAt(position, position + Vector3.yAxis), Color3.fromRGB(255, 120, 80), 1, 16, 0.45)
		VFX.sound("Shatter", position)
		if who == player then
			VFX.shake(1.4, 0.5)
			VFX.screenFlash(Color3.fromRGB(255, 60, 60), 0.6, 0.5)
		end
	end)

	-- ¡Terremoto! en el campo en el que estás.
	remotes.Quake.OnClientEvent:Connect(function(fieldId)
		if fieldId == player:GetAttribute("CombatField") then
			VFX.slam("¡TERREMOTO!", Color3.fromRGB(255, 150, 40), 1.4)
			VFX.shake(1.2, 1.3)
			VFX.sound("Quake")
		end
	end)

	-- Cartel "⚔ PvP · Nv. X" sobre los jugadores que lo llevan activado.
	local function pvpTag(other: Player)
		local head = other.Character and other.Character:FindFirstChild("Head")
		if not head then
			return
		end
		local tag = head:FindFirstChild("PvpTag")
		if other:GetAttribute("PvP") ~= true then
			if tag then
				tag:Destroy()
			end
			return
		end
		if not tag then
			local billboard = Instance.new("BillboardGui")
			billboard.Name = "PvpTag"
			billboard.Size = UDim2.fromOffset(170, 30)
			billboard.StudsOffset = Vector3.new(0, 3.4, 0)
			billboard.LightInfluence = 0
			billboard.MaxDistance = 120
			local label = Instance.new("TextLabel")
			label.Name = "Label"
			label.Size = UDim2.fromScale(1, 1)
			label.BackgroundTransparency = 1
			label.Font = Enum.Font.FredokaOne
			label.TextScaled = true
			label.TextStrokeTransparency = 0
			label.Parent = billboard
			billboard.Parent = head
			tag = billboard
		end
		local label = tag:FindFirstChild("Label")
		if label and label:IsA("TextLabel") then
			local level = other:GetAttribute("CombatLevel") or 1
			label.Text = "PvP · Nv. " .. level
			label.TextColor3 = other == player and Color3.fromRGB(255, 120, 120)
				or CombatFormulas.threatColor(player:GetAttribute("CombatLevel") or 1, level)
		end
	end

	for _, name in { "VentanaCentro", "MenuAbierto" } do -- al momento, sin esperar al repaso
		player:GetAttributeChangedSignal(name):Connect(updateHud)
	end
	task.spawn(function()
		while true do
			for _, other in Players:GetPlayers() do
				pvpTag(other)
			end
			updateHud()
			task.wait(0.25)
		end
	end)
end

return CombatController
