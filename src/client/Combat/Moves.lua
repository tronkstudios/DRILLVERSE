-- Movimientos especiales del combate a pie y medidor de Giro.
--
--   Mantener el 1.er golpe   Perforación (carga y sal disparado en línea)
--   Mantener el 2.º golpe    Sacacorchos (levanta al enemigo por los aires)
--   Atacar en el aire        Caída en barrena (golpe de área al aterrizar)
--   Atacar tras esquivar     Contraestocada
--   Atacar en guardia        Barrido (aparta a los que te rodean)
--
-- El servidor decide a quién alcanza cada uno; aquí van los controles del
-- jugador local, las animaciones y los efectos (los de todos los jugadores).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Config.Combat)
local VFX = require(script.Parent.VFX)
local Poses = require(script.Parent.Poses)

local player = Players.LocalPlayer
local Moves = {}

local WHITE = Color3.new(1, 1, 1)
local GOLD = Color3.fromRGB(255, 205, 60)

local remotes
local cooldowns = {}      -- [movimiento] = os.clock() en que vuelve a estar listo
local charging = nil      -- { startedAt, drill } mientras se carga la Perforación
local plunging = nil      -- { startedAt } mientras cae en barrena
local chargeFx = {}       -- [Player] = taladro de energía de quien está cargando
local spinUi = nil

local function parts(who: Player)
	local character = who.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if character and root and root:IsA("BasePart") and humanoid and humanoid.Health > 0 then
		return character, root, humanoid
	end
	return nil, nil, nil
end

local function ready(move: string): boolean
	local def = Combat.Moves[move]
	local now = os.clock()
	if now < (cooldowns[move] or 0) then
		return false
	end
	cooldowns[move] = now + (def and def.cooldown or 0)
	return true
end

local function groundBelow(position: Vector3): Vector3
	return position - Vector3.new(0, 2.9, 0)
end

------------------------------------------------------------------ EFECTOS
local function stopChargeFx(who: Player)
	local fx = chargeFx[who]
	if fx then
		chargeFx[who] = nil
		fx.connection:Disconnect()
		fx.drill:destroy()
	end
end

local effects = {}

-- Cargando: el taladro de energía crece en la punta y el suelo se levanta.
function effects.Charge(who: Player)
	local character = parts(who)
	if not character then
		return
	end
	stopChargeFx(who)
	Poses.hold(character, "ChargeHold", true)
	local color = VFX.energyOf(character)
	local drill = VFX.energyDrill(4, 1, color)
	local startedAt = os.clock()
	local nextDust = 0
	local def = Combat.Moves.Pierce
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local tip = VFX.drillTip(character)
		local now = os.clock()
		if not tip or not character.Parent or now - startedAt > 6 then
			stopChargeFx(who)
			Poses.hold(character, "ChargeHold", false)
			return
		end
		local charge = math.clamp((now - startedAt) / def.chargeTime, 0, 1)
		local full = charge >= 1
		drill:update(tip * CFrame.new(0, 0, -1), 0.4 + charge * 0.9 + (full and math.sin(now * 30) * 0.08 or 0), now * (14 + charge * 40), 0.5 - charge * 0.3)
		if now >= nextDust then
			nextDust = now + 0.12 - charge * 0.07
			local root = character:FindFirstChild("HumanoidRootPart")
			if root and root:IsA("BasePart") then
				local ground = groundBelow(root.Position)
				VFX.streak(ground + Vector3.new(math.random(-4, 4), 0, math.random(-4, 4)), Vector3.yAxis, full and WHITE or color, 3 + charge * 4, 0.25)
				if full then
					VFX.sparks(tip.Position, WHITE, 4, 20)
				end
			end
		end
	end)
	chargeFx[who] = { drill = drill, connection = connection }
end

-- Perforación: sale disparado dejando un túnel de anillos.
function effects.Pierce(who: Player, charge: number?, overdrive: boolean?)
	local character, root = parts(who)
	stopChargeFx(who)
	if not character or not root then
		return
	end
	Poses.hold(character, "ChargeHold", false)
	Poses.play(character, "Pierce")
	local power = type(charge) == "number" and charge or 0
	local color = overdrive and GOLD or VFX.energyOf(character)
	local forward = root.CFrame.LookVector
	local origin = root.Position
	local def = Combat.Moves.Pierce
	local length = def.length[1] + (def.length[2] - def.length[1]) * power
	local size = (overdrive and 2 or 1) * (1 + power)
	VFX.flash(origin, color, 6 * size, 0.25)
	VFX.dust(groundBelow(origin), Color3.fromRGB(200, 190, 220), 24)
	for i = 0, 5 do
		local at = origin + forward * (length * i / 5)
		task.delay(i * 0.03, VFX.ring, CFrame.lookAt(at, at + forward), i % 2 == 0 and color or WHITE, 1, 5 * size + i, 0.3)
	end
	for _ = 1, 8 do
		local offset = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 4
		VFX.streak(origin + offset, forward, math.random() < 0.5 and color or WHITE, length * 0.6, 0.25)
	end
	local drill = VFX.energyDrill(5 * size, 1.2 * size, color)
	local startedAt = os.clock()
	local connection
	connection = RunService.RenderStepped:Connect(function()
		local alpha = (os.clock() - startedAt) / 0.32
		local tip = VFX.drillTip(character)
		if alpha >= 1 or not tip then
			connection:Disconnect()
			drill:destroy()
			return
		end
		drill:update(tip * CFrame.new(0, 0, -1.5), 1 + alpha * 0.3, alpha * 40, alpha * 0.8)
	end)
	if overdrive then
		VFX.pillar(origin + forward * length * 0.5 + Vector3.new(0, 8, 0), GOLD, 5, 30, 0.6)
		for _ = 1, 5 do
			VFX.lightning(origin, origin + forward * length + Vector3.new(math.random(-5, 5), math.random(0, 6), math.random(-5, 5)), GOLD, 7, 1.5, 0.2)
		end
		if (workspace.CurrentCamera.CFrame.Position - origin).Magnitude < 90 then
			VFX.shake(1.2, 0.5)
		end
		if who == player then
			VFX.slam("¡GIGA PERFORACIÓN!", GOLD, 1, 0.3)
			VFX.screenFlash(GOLD, 0.4, 0.4)
		end
	end
	if who == player then
		VFX.fovPunch(8 + power * 6, 0.35)
		VFX.shake(0.5 + power * 0.5, 0.3)
	end
	VFX.sound("Finisher", origin)
end

-- Sacacorchos: espiral de anillos hacia arriba.
function effects.Launcher(who: Player)
	local character, root = parts(who)
	if not character or not root then
		return
	end
	Poses.play(character, "Launcher")
	local color = VFX.energyOf(character)
	local base = root.Position + root.CFrame.LookVector * 3
	VFX.dust(groundBelow(base), Color3.fromRGB(200, 190, 220), 20)
	for i = 0, 5 do
		local at = groundBelow(base) + Vector3.new(0, 1 + i * 2.2, 0)
		task.delay(0.1 + i * 0.035, VFX.ring, CFrame.lookAt(at, at + Vector3.yAxis), i % 2 == 0 and color or WHITE, 1.5, 7 - i * 0.6, 0.3)
	end
	task.delay(0.12, function()
		VFX.pillar(base + Vector3.new(0, 6, 0), color, 2.5, 18, 0.4)
		VFX.sparks(base, color, 24, 40)
		for _ = 1, 6 do
			VFX.streak(base + Vector3.new(math.random(-2, 2), 0, math.random(-2, 2)), Vector3.yAxis, WHITE, 8, 0.22)
		end
	end)
	if who == player then
		VFX.fovPunch(-5, 0.3)
		VFX.shake(0.6, 0.25)
	end
end

-- Barrido: anillo ancho a ras de suelo.
function effects.Sweep(who: Player)
	local character, root = parts(who)
	if not character or not root then
		return
	end
	Poses.play(character, "Sweep")
	local color = VFX.energyOf(character)
	local center = root.Position - Vector3.new(0, 1.5, 0)
	local radius = Combat.Moves.Sweep.radius
	local flat = CFrame.lookAt(center, center + Vector3.yAxis)
	task.delay(0.1, function()
		VFX.ring(flat, color, 2, radius * 2.2, 0.32)
		VFX.ring(flat, WHITE, 1, radius * 1.8, 0.24)
		VFX.dust(groundBelow(root.Position), Color3.fromRGB(200, 190, 220), 30)
		for i = 1, 10 do
			local angle = i / 10 * math.pi * 2
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			VFX.streak(center + out * 2, out, i % 2 == 0 and color or WHITE, radius * 0.7, 0.2)
		end
	end)
	if who == player then
		VFX.shake(0.5, 0.25)
	end
end

-- Caída en barrena: estela mientras cae.
function effects.Plunge(who: Player)
	local character, root = parts(who)
	if not character or not root then
		return
	end
	Poses.hold(character, "PlungeHold", true)
	task.delay(3, Poses.hold, character, "PlungeHold", false)
	local color = VFX.energyOf(character)
	VFX.ring(CFrame.lookAt(root.Position, root.Position - Vector3.yAxis), color, 1, 7, 0.3)
	for i = 0, 5 do
		task.delay(i * 0.05, function()
			if root.Parent then
				VFX.streak(root.Position + Vector3.new(math.random(-2, 2), 2, math.random(-2, 2)), -Vector3.yAxis, i % 2 == 0 and color or WHITE, 9, 0.2)
			end
		end)
	end
end

-- Aterrizaje: cráter, onda y cascotes.
function effects.Land(who: Player)
	local character, root = parts(who)
	if not character or not root then
		return
	end
	Poses.hold(character, "PlungeHold", false)
	Poses.play(character, "PlungeLand")
	local color = VFX.energyOf(character)
	local ground = groundBelow(root.Position)
	local radius = Combat.Moves.Plunge.radius
	local flat = CFrame.lookAt(ground + Vector3.new(0, 0.3, 0), ground + Vector3.new(0, 5, 0))
	VFX.ring(flat, color, 2, radius * 2.3, 0.4)
	task.delay(0.06, VFX.ring, flat, WHITE, 1, radius * 1.8, 0.3)
	VFX.flash(ground, color, radius, 0.3)
	VFX.dust(ground, Color3.fromRGB(150, 120, 90), 50)
	VFX.scorch(ground + Vector3.new(0, 0.15, 0), radius * 1.1, 3)
	VFX.cubeBurst(ground + Vector3.new(0, 0.5, 0), { Color3.fromRGB(120, 95, 70), Color3.fromRGB(90, 75, 60), color }, 16, 28, ground.Y)
	VFX.pillar(ground + Vector3.new(0, 7, 0), color, 3, 16, 0.4)
	VFX.sound("Hit", ground)
	local distance = (workspace.CurrentCamera.CFrame.Position - ground).Magnitude
	if distance < 80 then
		VFX.shake(who == player and 1.3 or 0.5, 0.4)
	end
	if who == player then
		VFX.fovPunch(-8, 0.35)
	end
end

-- Contraestocada: rasante, con relámpago si la esquiva fue perfecta.
function effects.Dash(who: Player, perfect: boolean?)
	local character, root = parts(who)
	if not character or not root then
		return
	end
	Poses.play(character, "DashStrike")
	local color = perfect and GOLD or VFX.energyOf(character)
	local forward = root.CFrame.LookVector
	local tip = VFX.drillTip(character)
	local at = tip and tip.Position or root.Position
	VFX.ring(CFrame.lookAt(at, at + forward), color, 0.5, perfect and 9 or 5, 0.25)
	for _ = 1, 6 do
		local offset = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2.5
		VFX.streak(at + offset - forward * 3, forward, math.random() < 0.5 and color or WHITE, 8, 0.2)
	end
	if perfect then
		VFX.flash(at, GOLD, 8, 0.25)
		VFX.star(at, WHITE, 16, 0.3)
		VFX.lightning(at - forward * 5, at + forward * 5, GOLD, 6, 1, 0.18)
	end
	if who == player then
		VFX.fovPunch(perfect and 9 or 5, 0.25)
	end
end

-- Esquiva perfecta: el golpe te atraviesa sin tocarte.
function effects.Perfect(who: Player)
	local character, root = parts(who)
	if not character or not root then
		return
	end
	VFX.ring(CFrame.lookAt(root.Position, root.Position + Vector3.yAxis), WHITE, 1, 12, 0.35)
	VFX.star(root.Position, WHITE, 14, 0.3)
	if who == player then
		VFX.slam("¡ESQUIVA PERFECTA!", Color3.fromRGB(190, 240, 255), 0.8, 0.36)
		VFX.screenFlash(Color3.fromRGB(190, 240, 255), 0.35, 0.3)
		VFX.fovPunch(-6, 0.4)
	end
end

------------------------------------------------------------------ CONTROLES (jugador local)
local function send(move: string)
	remotes.Attack:FireServer(move)
end

-- Empieza a cargar la Perforación (al mantener el primer golpe).
function Moves.beginCharge(): boolean
	if charging or not parts(player) then
		return false
	end
	charging = { startedAt = os.clock() }
	send("Charge")
	effects.Charge(player)
	return true
end

function Moves.isCharging(): boolean
	return charging ~= nil
end

-- Suelta la carga. Devuelve true si ha salido la Perforación.
function Moves.releaseCharge(): boolean
	local state = charging
	if not state then
		return false
	end
	charging = nil
	local character, root = parts(player)
	local def = Combat.Moves.Pierce
	local held = os.clock() - state.startedAt
	if not character or not root or held < def.minCharge or not ready("Pierce") then
		stopChargeFx(player)
		Poses.hold(player.Character, "ChargeHold", false)
		return false
	end
	local charge = math.clamp(held / def.chargeTime, 0, 1)
	local overdrive = (player:GetAttribute("Spin") or 0) >= 100
	send("Pierce")
	effects.Pierce(player, charge, overdrive)
	-- Sale disparado hacia donde mira.
	local distance = def.dash[1] + (def.dash[2] - def.dash[1]) * charge
	local forward = root.CFrame.LookVector
	root.AssemblyLinearVelocity = Vector3.new(forward.X, 0, forward.Z) * (distance / 0.22) + Vector3.new(0, root.AssemblyLinearVelocity.Y, 0)
	return true
end

function Moves.cancelCharge()
	if charging then
		charging = nil
		stopChargeFx(player)
		Poses.hold(player.Character, "ChargeHold", false)
	end
end

function Moves.launcher(): boolean
	local _, root = parts(player)
	if not root or not ready("Launcher") then
		return false
	end
	send("Launcher")
	effects.Launcher(player)
	return true
end

function Moves.sweep(): boolean
	if not parts(player) or not ready("Sweep") then
		return false
	end
	send("Sweep")
	effects.Sweep(player)
	return true
end

function Moves.dash(perfect: boolean?): boolean
	local _, root, humanoid = parts(player)
	if not root or not humanoid or not ready("Dash") then
		return false
	end
	send("Dash")
	effects.Dash(player, perfect)
	if humanoid.FloorMaterial ~= Enum.Material.Air then
		root.AssemblyLinearVelocity += root.CFrame.LookVector * 45
	end
	return true
end

-- Caída en barrena: solo en el aire. Baja en picado y golpea al aterrizar.
function Moves.plunge(): boolean
	local character, root, humanoid = parts(player)
	if not character or not root or not humanoid or plunging or humanoid.FloorMaterial ~= Enum.Material.Air or not ready("Plunge") then
		return false
	end
	plunging = { startedAt = os.clock() }
	send("Plunge")
	effects.Plunge(player)
	local forward = root.CFrame.LookVector
	root.AssemblyLinearVelocity = Vector3.new(forward.X * 18, -110, forward.Z * 18)
	return true
end

function Moves.isBusy(): boolean
	return charging ~= nil or plunging ~= nil
end

------------------------------------------------------------------ MEDIDOR DE GIRO
local function buildSpinUi()
	local frame = Instance.new("Frame")
	frame.Name = "SpinMeter"
	frame.AnchorPoint = Vector2.new(0.5, 1)
	frame.Position = UDim2.new(0.5, 0, 1, -118)
	frame.Size = UDim2.fromOffset(220, 16)
	frame.BackgroundColor3 = Color3.fromRGB(30, 20, 40)
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.Parent = VFX.gui()
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = frame
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = Color3.fromRGB(20, 10, 30)
	stroke.Parent = frame
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(0, 1)
	fill.BorderSizePixel = 0
	fill.Parent = frame
	corner:Clone().Parent = fill
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.new(0.5, 0, 0, -2)
	label.Size = UDim2.new(1, 0, 0, 18)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = WHITE
	label.TextStrokeTransparency = 0.2
	label.Text = "GIRO"
	label.Parent = frame
	return { frame = frame, fill = fill, label = label, shown = 0, wasFull = false }
end

local function updateSpinUi(dt: number)
	local ui = spinUi
	local spin = player:GetAttribute("Spin") or 0
	local character = player.Character
	ui.shown += (spin - ui.shown) * math.min(dt * 10, 1)
	ui.frame.Visible = (ui.shown > 0.5 or spin > 0) and not player:GetAttribute("CombatDisabled") and not player:GetAttribute("Cinematic")
	if not ui.frame.Visible then
		ui.wasFull = false
		return
	end
	local full = spin >= 100
	local energy = VFX.energyOf(character)
	ui.fill.Size = UDim2.fromScale(math.clamp(ui.shown / 100, 0, 1), 1)
	ui.fill.BackgroundColor3 = full and GOLD:Lerp(WHITE, 0.5 + math.sin(os.clock() * 12) * 0.5) or energy
	ui.label.Text = full and "¡GIRO AL MÁXIMO! Mantén ataque" or "GIRO"
	ui.label.TextColor3 = full and GOLD or WHITE
	if full and not ui.wasFull then
		VFX.slam("¡GIRO AL MÁXIMO!", GOLD, 0.9, 0.42)
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root and root:IsA("BasePart") then
			VFX.pillar(root.Position + Vector3.new(0, 6, 0), GOLD, 3, 20, 0.5)
			VFX.ring(CFrame.lookAt(root.Position, root.Position + Vector3.yAxis), GOLD, 1, 14, 0.4)
		end
	end
	ui.wasFull = full
end

------------------------------------------------------------------ ARRANQUE
function Moves.start(combatRemotes)
	remotes = combatRemotes
	spinUi = buildSpinUi()
	-- Movimientos de los demás (los míos ya se han dibujado al pulsar).
	remotes.Move.OnClientEvent:Connect(function(who, move, a, b)
		if typeof(who) ~= "Instance" or not who:IsA("Player") or type(move) ~= "string" then
			return
		end
		local effect = effects[move]
		if effect and (who ~= player or move == "Perfect") then
			effect(who, a, b)
		end
	end)
	Players.PlayerRemoving:Connect(stopChargeFx)
	player.CharacterAdded:Connect(function()
		charging, plunging = nil, nil
		stopChargeFx(player)
	end)

	RunService.RenderStepped:Connect(function(dt)
		updateSpinUi(dt)
		-- Caída en barrena: al tocar suelo, golpe.
		local state = plunging
		if state then
			local _, root, humanoid = parts(player)
			local elapsed = os.clock() - state.startedAt
			if not root or not humanoid then
				plunging = nil
			elseif (elapsed > 0.08 and humanoid.FloorMaterial ~= Enum.Material.Air) or elapsed > 2.5 then
				plunging = nil
				send("Land")
				effects.Land(player)
			elseif root.AssemblyLinearVelocity.Y > -60 then
				-- Mantiene el picado aunque algo lo frene.
				root.AssemblyLinearVelocity = Vector3.new(root.AssemblyLinearVelocity.X, -110, root.AssemblyLinearVelocity.Z)
			end
		end
	end)
end

return Moves
