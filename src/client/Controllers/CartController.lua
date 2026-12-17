-- Carretillas en pantalla: postura de empujar (las manos en las varas), carretilla que se
-- inclina con la cuesta para que la rueda pise el suelo, rueda que gira y saltar para bajarse.
-- Quién la lleva lo decide el servidor (CartService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer
local LEAN = math.rad(-7) -- inclinación del tronco
local ELBOW = math.rad(12) -- codos un poco doblados
local WHEEL_RADIUS = 1
local WHEEL_AHEAD = 6.8 -- studs del agarre a la rueda
local MAX_PITCH = math.rad(32)
local PITCH_SPEED = 10 -- rapidez con la que sigue la cuesta (se suaviza: no tiembla)
local GRIPS = { Right = Vector3.new(1.25, 0.5, 4.2), Left = Vector3.new(-1.25, 0.5, 4.2) } -- empuñaduras, desde la base

local CartController = {}
local turns = setmetatable({}, { __mode = "k" }) -- [eje] = ángulo de la rueda
local pitches = setmetatable({}, { __mode = "k" }) -- [agarre] = inclinación actual
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function jointOf(character, partName, jointName)
	local part = character:FindFirstChild(partName)
	local joint = part and part:FindFirstChild(jointName)
	if joint and (joint:IsA("AnimationConstraint") or joint:IsA("Motor6D")) then
		return joint
	end
end

local function push(character, partName, jointName, rotation)
	local joint = jointOf(character, partName, jointName)
	if joint then
		joint.Transform = rotation
	end
end

-- C0 y C1 de la articulación (Motor6D o AnimationConstraint con sus dos Attachment).
local function frames(joint)
	if joint:IsA("Motor6D") then
		return joint.Part0, joint.C0, joint.C1
	end
	local a0, a1 = joint.Attachment0, joint.Attachment1
	if a0 and a1 then
		return a0.Parent, a0.CFrame, a1.CFrame
	end
end

-- Brazo apuntando a la empuñadura: el brazo cuelga hacia -Y de su pieza.
local function reach(character, side, target)
	local joint = jointOf(character, side .. "UpperArm", side .. "Shoulder")
	if not joint then
		return
	end
	local part0, c0, c1 = frames(joint)
	if not part0 then
		return
	end
	local from = part0.CFrame * c0
	local toward = target - from.Position
	if toward.Magnitude < 0.2 then
		return
	end
	local up = if math.abs(toward.Unit.Y) > 0.98 then part0.CFrame.LookVector else Vector3.yAxis
	local rotation = CFrame.lookAt(Vector3.zero, toward.Unit, up) * CFrame.Angles(math.pi / 2, 0, 0)
	joint.Transform = from.Rotation:Inverse() * rotation * c1.Rotation
	push(character, side .. "LowerArm", side .. "Elbow", CFrame.Angles(ELBOW, 0, 0))
end

-- Inclina la carretilla para que la rueda toque el suelo (en llano queda derecha).
local function tilt(character, cart, root, dt)
	local base = cart.PrimaryPart
	local weld = base and base:FindFirstChild("Agarre")
	local grip, ground = cart:GetAttribute("Grip"), cart:GetAttribute("Ground")
	if not weld or not weld:IsA("Weld") or typeof(grip) ~= "CFrame" or type(ground) ~= "number" then
		return
	end
	local origin = root.CFrame * CFrame.new(0, -ground, -0.9)
	local wheel = origin * Vector3.new(0, 0, -WHEEL_AHEAD)
	params.FilterDescendantsInstances = { character, cart }
	local hit = workspace:Raycast(wheel + Vector3.new(0, 4, 0), Vector3.new(0, -9, 0), params)
	local wanted = 0
	if hit then
		wanted = math.clamp(math.atan2(hit.Position.Y - origin.Y, WHEEL_AHEAD), -MAX_PITCH, MAX_PITCH)
	end
	local pitch = pitches[weld] or 0
	pitch += (wanted - pitch) * math.min(dt * PITCH_SPEED, 1)
	pitches[weld] = pitch
	weld.C0 = CFrame.new(0, -ground, -0.9) * CFrame.Angles(pitch, 0, 0) * grip
end

local function update(dt)
	for _, other in Players:GetPlayers() do
		local character = other.Character
		if character and character:GetAttribute("Riding") then
			push(character, "UpperTorso", "Waist", CFrame.Angles(LEAN, 0, 0))
			local pointer = character:FindFirstChild("Cart")
			local cart = pointer and pointer.Value
			local base = cart and cart.PrimaryPart
			local body = character:FindFirstChild("HumanoidRootPart")
			if base and body then
				tilt(character, cart, body, dt)
				-- Después de inclinarla: las manos van a donde quedan ahora las varas.
				local weld = base:FindFirstChild("Agarre")
				local held = if weld and weld:IsA("Weld") then body.CFrame * weld.C0 else base.CFrame
				for side, offset in GRIPS do
					reach(character, side, (held * CFrame.new(offset)).Position)
				end
			end
			local hub = cart and cart:FindFirstChild("Rueda")
			local axle = hub and hub:FindFirstChild("Eje")
			local root = character:FindFirstChild("HumanoidRootPart")
			if axle and root then
				local speed = root.AssemblyLinearVelocity:Dot(root.CFrame.LookVector)
				turns[axle] = ((turns[axle] or 0) - speed * dt / WHEEL_RADIUS) % (math.pi * 2)
				axle.C0 = CFrame.new(axle.C0.Position) * CFrame.Angles(turns[axle], 0, 0)
			end
		end
	end
end

-- Aviso abajo mientras llevas la carretilla: cómo bajarse y un botón para hacerlo
-- (en móvil no hay tecla de saltar a mano si el joystick tapa el botón).
local hint
local function leave()
	ReplicatedStorage.Remotes.Request:InvokeServer("LeaveCart")
end

local function buildHint()
	local gui = Ui.make("ScreenGui", player:WaitForChild("PlayerGui"), { Name = "Carretilla", ResetOnSpawn = false, Enabled = false, DisplayOrder = 4 })
	local bar = Ui.frame(gui, {
		Size = UDim2.fromOffset(330, 52), Position = UDim2.new(0.5, 0, 1, -150), AnchorPoint = Vector2.new(0.5, 1),
		BackgroundColor3 = Ui.COLORS.panel,
	})
	Ui.text(bar, { Size = UDim2.new(1, -124, 1, -14), Position = UDim2.fromOffset(10, 7), Text = "Carretilla: corres más. Salta para bajarte" })
	local _, label = Ui.button(bar, { Size = UDim2.new(0, 100, 1, -12), Position = UDim2.new(1, -106, 0, 6), BackgroundColor3 = Ui.COLORS.orange }, nil, leave)
	label.Text = "Bajar"
	Ui.scaled(bar)
	return gui
end

local function watch(character)
	local function refresh()
		if hint then
			hint.Enabled = character:GetAttribute("Riding") == true
		end
	end
	character:GetAttributeChangedSignal("Riding"):Connect(refresh)
	refresh()
end

function CartController.start()
	RunService.PreSimulation:Connect(update)
	hint = buildHint()
	UserInputService.JumpRequest:Connect(function()
		local character = player.Character
		if character and character:GetAttribute("Riding") then
			leave()
		end
	end)
	if player.Character then
		watch(player.Character)
	end
	player.CharacterAdded:Connect(watch)
end

return CartController
