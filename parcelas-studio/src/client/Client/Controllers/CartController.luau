-- Carretillas en pantalla. Quién la lleva lo decide el servidor (CartService); aquí se dibuja:
--   * agarrar: las manos cogen los mangos en reposo y los levantan (ANTICIPACIÓN);
--   * empujar: manos en los mangos, tronco que pesa (arranca echado adelante, frena echado atrás y
--     se mete en la curva), pasos y rueda que avanzan lo que avanza el personaje (CONTACTO);
--   * soltar: la carretilla baja y se apoya con un golpe seco (RECUPERACIÓN).
-- Las cuentas están en CartPose. Se dibuja igual para todos los jugadores, cada uno con sus medidas.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local CartPose = require(script.Parent.CartPose)
local Motion = require(script.Parent.Motion)
local SoundController = require(script.Parent.SoundController)
local Ui = require(script.Parent.Ui)

local player = Players.LocalPlayer
local rad = math.rad

local FAR = 170 -- studs de la cámara: más lejos no se anima
local GRAB_TIME = 0.28 -- s en levantar los mangos
local DROP_TIME = 0.16 -- s en apoyarla al soltar
local AHEAD = -0.3 -- los mangos van un poco por delante del cuerpo
local LEAN_IDLE, LEAN_PUSH = rad(-3), rad(-10) -- tronco parado y empujando
local LEAN_START, LEAN_BRAKE = rad(-9), rad(12) -- de más al arrancar y al frenar
local FULL_SPEED = 30 -- studs/s a los que ya empuja con todo el cuerpo
local CROUCH = 0.13 -- cuánto se agacha al correr (parte del largo de la pierna)
local TELEPORT = 25 -- un salto así en un fotograma es un viaje, no pasos
local FALLING = 16 -- studs/s hacia abajo o arriba: está en el aire

local CartController = {}
local rides = setmetatable({}, { __mode = "k" }) -- [personaje] = estado de quien la lleva
local settling = {} -- [carretilla] = la que se está apoyando
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude
params.RespectCanCollide = true -- la hierba y los carteles no levantan la rueda

------------------------------------------------------------------ MEDIDAS DEL AVATAR
-- R15 de ahora: AnimationConstraint con dos Attachment. R6 y los de antes: Motor6D.
local function jointOf(character, partName, jointName)
	local part = character:FindFirstChild(partName)
	local joint = part and part:FindFirstChild(jointName)
	if joint and joint:IsA("Motor6D") then
		return { joint = joint, c0 = joint.C0, c1 = joint.C1 }
	elseif joint and joint:IsA("AnimationConstraint") and joint.Attachment0 and joint.Attachment1 then
		return { joint = joint, c0 = joint.Attachment0.CFrame, c1 = joint.Attachment1.CFrame }
	end
	return nil
end

local function limbOf(character, side, names, tip)
	local top = jointOf(character, side .. names[1], side .. names[2])
	local middle = jointOf(character, side .. names[3], side .. names[4])
	local last = jointOf(character, side .. names[5], side .. names[6])
	if not (top and middle and last) then
		return nil
	end
	local bones = { c1 = top.c1, mid0 = middle.c0, mid1 = middle.c1, tip = tip(last) }
	return {
		top = top, middle = middle, last = last, bones = bones,
		length = (bones.mid0.Position - bones.c1.Position).Magnitude + (bones.tip - bones.mid1.Position).Magnitude,
	}
end

local function measure(character)
	local rig = { arms = {}, legs = {} }
	rig.hips = jointOf(character, "LowerTorso", "Root")
	rig.waist = jointOf(character, "UpperTorso", "Waist")
	rig.neck = jointOf(character, "Head", "Neck")
	if rig.hips and rig.waist then
		for _, side in { "Right", "Left" } do
			rig.arms[side] = limbOf(character, side, { "UpperArm", "Shoulder", "LowerArm", "Elbow", "Hand", "Wrist" }, function(wrist)
				return wrist.c0 * wrist.c1:Inverse() * Vector3.zero -- el centro de la mano
			end)
			rig.legs[side] = limbOf(character, side, { "UpperLeg", "Hip", "LowerLeg", "Knee", "Foot", "Ankle" }, function(ankle)
				return ankle.c0.Position
			end)
			local foot = character:FindFirstChild(side .. "Foot")
			if rig.legs[side] and foot then
				rig.legs[side].sole = rig.legs[side].last.c1.Position.Y + foot.Size.Y / 2 -- del tobillo al suelo
			end
		end
		return rig
	end
	for _, side in { "Right", "Left" } do -- R6: solo los brazos; las piernas, las de siempre
		local arm = character:FindFirstChild(side .. " Arm")
		local shoulder = jointOf(character, "Torso", side .. " Shoulder")
		if arm and shoulder then
			rig.arms[side] = { block = true, top = shoulder, tip = Vector3.new(0, -arm.Size.Y * 0.42, 0) }
			rig.arms[side].length = (rig.arms[side].tip - shoulder.c1.Position).Magnitude
		end
	end
	rig.hips = jointOf(character, "HumanoidRootPart", "RootJoint")
	return rig
end

------------------------------------------------------------------ ARTICULACIONES
-- Gira la pieza que cuelga de la articulación a `turn` (en los ejes del personaje) y la mueve
-- `offset`. Devuelve dónde queda. base = pieza de la que cuelga.
local function hang(item, base, turn, offset)
	local at = base * item.c0
	local transform = at.Rotation:Inverse() * turn * item.c1.Rotation
	if offset then
		transform = CFrame.new(at.Rotation:Inverse() * offset) * transform
	end
	return transform, at * transform * item.c1:Inverse()
end

local function write(item, transform, weight)
	if item then
		local joint = item.joint
		joint.Transform = if weight >= 1 then transform else joint.Transform:Lerp(transform, weight)
	end
end

------------------------------------------------------------------ UN FOTOGRAMA
local approach = Motion.approach

local function begin(character, cart, root)
	local weld = cart.PrimaryPart and cart.PrimaryPart:FindFirstChild("Agarre")
	local ground = cart:GetAttribute("Ground")
	local hold = cart:GetAttribute("Grip")
	if not weld or not weld:IsA("Weld") or typeof(hold) ~= "CFrame" or type(ground) ~= "number" then
		return nil -- aún está llegando del servidor
	end
	local rig = measure(character)
	local feet = CFrame.new(0, ground, 0) -- centro del personaje visto desde el suelo
	local handle = CartPose.LIFTED
	local arm = rig.arms.Right
	if arm then
		local chest = feet
		if arm.block then
			chest = rig.hips and feet * rig.hips.c0 * rig.hips.c1:Inverse() or feet
		else
			chest = feet * rig.hips.c0 * rig.hips.c1:Inverse() * rig.waist.c0 * rig.waist.c1:Inverse()
		end
		handle = CartPose.handleHeight((chest * arm.top.c0).Position.Y, arm.length)
	end
	local hub = cart:FindFirstChild("Rueda")
	return {
		cart = cart, weld = weld, hold = hold, ground = ground, feet = feet, rig = rig, handle = handle,
		axle = hub and hub:FindFirstChild("Eje"), last = root.Position, look = root.CFrame.LookVector,
		grab = 0, speed = 0, slow = 0, turn = 0, rise = 0, climb = 0, air = 0, phase = 0, roll = 0,
	}
end

local function groundUnder(state, character, root, ahead)
	params.FilterDescendantsInstances = { character, state.cart }
	local from = root.CFrame * Vector3.new(0, 6 - state.ground, ahead) -- la rueda va 6 studs por delante: en una cuesta fuerte, muy arriba
	local hit = workspace:Raycast(from, Vector3.new(0, -11, 0), params)
	return hit and hit.Position.Y - (root.Position.Y - state.ground)
end

local function drive(state, character, root, dt)
	local rig, reduced = state.rig, Motion.reduced()
	state.grab = math.min(state.grab + dt / GRAB_TIME, 1)
	local lift = state.grab * state.grab * (3 - 2 * state.grab)
	local weight = math.min(state.grab * 2, 1)

	-- Lo que ha avanzado de verdad en este fotograma: mueve la rueda y los pasos.
	local look = root.CFrame.LookVector
	local moved = root.Position - state.last
	state.last = root.Position
	local ahead = moved:Dot(look)
	if moved.Magnitude > TELEPORT then
		ahead, moved = 0, Vector3.zero
	end
	local yaw = math.asin(math.clamp(state.look:Cross(look).Y, -1, 1)) / dt
	state.look = look
	state.speed = approach(state.speed, ahead / dt, 14, dt)
	state.slow = approach(state.slow, state.speed, 4, dt) -- va por detrás: la diferencia es el tirón
	state.turn = approach(state.turn, math.clamp(yaw, -5, 5), 7, dt)
	-- Subir deprisa una cuesta no es volar: solo cuenta si sube o baja más de lo que avanza.
	local flying = math.abs(moved.Y / dt) > FALLING and math.abs(moved.Y) > math.abs(ahead) * 0.7
	state.air = approach(state.air, if flying then 1 else 0, 12, dt)
	local speed = math.abs(state.speed)
	-- La cuesta que pisa él (la de la rueda llega antes).
	local steep = if math.abs(ahead) > 0.03 then math.clamp(moved.Y / ahead, -0.45, 0.45) * (1 - state.air) else state.climb
	state.climb = approach(state.climb, steep, 10, dt)
	local push, air = math.clamp(speed / FULL_SPEED, 0, 1), state.air
	local jerk = math.clamp((state.speed - state.slow) / 40, -1, 1)
	local move = math.clamp(speed / 2, 0, 1)

	-- Pasos. La fase avanza en studs, no en segundos: parado no se mueve y hacia atrás va al revés.
	local leg = rig.legs.Right
	local crouch, stride, duty, front = 0, 8, 0.5, 0
	if leg and leg.sole then
		crouch = leg.length * (CROUCH * push + 0.03 + 0.08 * (1 - lift) + 0.05 * math.max(-jerk, 0))
		stride, duty, front = CartPose.stride(speed, leg.length, leg.length - crouch)
	end
	state.phase = (state.phase + ahead / stride) % 1
	local bounce = if reduced then 0 else math.sin(state.phase * math.pi * 4) * 0.04 * push

	-- Carretilla: mangos a la altura de las manos, rueda en el suelo.
	local rise = groundUnder(state, character, root, AHEAD - CartPose.GRIP.Z + CartPose.AXLE.Z) or 0
	state.rise = approach(state.rise, math.clamp(rise, -3.6, 3.6) * (1 - air), 18, dt)
	local handle = CartPose.GRIP.Y + (state.handle - CartPose.GRIP.Y) * lift + bounce
	local tip = if reduced then 0 else math.clamp(state.turn * push * 0.03, -0.1, 0.1)
	local cart = CartPose.cart(handle, state.rise, AHEAD) * CFrame.Angles(0, 0, tip)
	state.weld.C0 = state.feet:Inverse() * cart * state.hold
	if state.axle then
		state.roll = (state.roll - ahead / CartPose.WHEEL_RADIUS) % (math.pi * 2)
		state.axle.C0 = CFrame.new(state.axle.C0.Position) * CFrame.Angles(state.roll, 0, 0)
	end

	-- Tronco: pesa, tira al arrancar, aguanta al frenar y se apoya en la cuesta y en la curva.
	local slope = state.climb
	local lean = LEAN_IDLE + (LEAN_PUSH - LEAN_IDLE) * push - math.max(slope, 0) * 0.35 - math.min(slope, 0) * 0.25
	if not reduced then
		lean += if jerk > 0 then LEAN_START * jerk else LEAN_BRAKE * -jerk
	end
	local side = tip * 1.4
	local chest = state.feet
	if rig.waist then
		local low, hips = hang(rig.hips, state.feet, CFrame.Angles(lean * 0.3, 0, side * 0.5), Vector3.new(0, bounce - crouch, 0))
		write(rig.hips, low, weight)
		local high
		high, chest = hang(rig.waist, hips, CFrame.Angles(lean, 0, side), nil)
		write(rig.waist, high, weight)
		if rig.neck then
			write(rig.neck, (hang(rig.neck, chest, CFrame.Angles(lean * 0.2, 0, side * 0.2), nil)), weight)
		end
		for name, item in rig.legs do
			local base = hips * item.top.c0
			local phase = (state.phase + (if name == "Left" then 0.5 else 0)) % 1
			local z, up, toe = CartPose.foot(phase, duty, front)
			-- Parado, un pie algo delante del otro; en el aire, recogidos.
			z = (if name == "Left" then -0.25 else 0.2) * (1 - move) + z * move
			up, toe = up * move * (1 - air) + air * 0.5, toe * move
			local height = item.sole + up * item.length * (0.12 + 0.2 * push)
			local target = Vector3.new(base.X, height - math.clamp(z, -2, 2) * slope, z)
			local thigh, shin, shinAt = CartPose.limb(base, item.bones, target, Vector3.new(0, 0, -1), -1)
			write(item.top, thigh, weight)
			write(item.middle, shin, weight)
			write(item.last, (hang(item.last, shinAt, CFrame.Angles(toe + slope * (1 - up), 0, 0), nil)), weight)
		end
	elseif rig.hips then -- R6
		local turned
		turned, chest = hang(rig.hips, state.feet, CFrame.Angles(lean, 0, side) * (rig.hips.c0 * rig.hips.c1:Inverse()).Rotation, nil)
		write(rig.hips, turned, weight)
	end

	-- Manos en los mangos, estén donde estén ahora.
	for name, arm in rig.arms do
		local s = if name == "Left" then -1 else 1
		local grip = cart * (CartPose.GRIP * Vector3.new(s, 1, 1))
		local base = chest * arm.top.c0
		if arm.block then
			write(arm.top, CartPose.aim(base, arm.top.c1, arm.tip, grip), weight)
		else
			local upper, fore = CartPose.limb(base, arm.bones, grip, Vector3.new(s * 0.6, 0, 1), 1)
			write(arm.top, upper, weight)
			write(arm.middle, fore, weight)
			write(arm.last, CFrame.identity, weight)
		end
	end
	state.held = root.CFrame * state.weld.C0
end

------------------------------------------------------------------ SOLTARLA
-- El servidor la deja ya apoyada; aquí se ve bajar desde donde la tenías y tocar el suelo.
local function settle(dt)
	for cart, item in settling do
		local base = cart.PrimaryPart
		item.wait += dt
		if not cart.Parent or not base or item.wait > 1.5 or base:FindFirstChild("Agarre") then
			settling[cart] = nil -- se ha ido o la ha cogido otro
			continue
		end
		if not item.to then
			if not base.Anchored then
				continue -- aún no ha llegado del servidor
			end
			item.to = base.CFrame
			if (item.to.Position - item.from.Position).Magnitude > 5 then
				settling[cart] = nil -- ha vuelto a su aparcamiento
				continue
			end
		elseif (base.CFrame.Position - item.shown.Position).Magnitude > 0.5 then
			settling[cart] = nil -- el servidor la ha movido mientras tanto: manda él
			continue
		end
		item.time = math.min(item.time + dt / DROP_TIME, 1)
		item.shown = if item.time >= 1 then item.to else item.from:Lerp(item.to, item.time * item.time)
		base.CFrame = item.shown
		if item.time >= 1 then
			settling[cart] = nil
			SoundController.play("stage", item.to.Position, 1.25, 0.5, 1)
		end
	end
end

local function release(character, state)
	rides[character] = nil
	if state.held and state.cart.Parent and not Motion.reduced() then
		settling[state.cart] = { from = state.held, shown = state.held, time = 0, wait = 0 }
	end
end

local function update(dt)
	local camera = workspace.CurrentCamera
	for character, state in rides do
		if not character.Parent or not character:GetAttribute("Riding") then
			release(character, state)
		end
	end
	for _, other in Players:GetPlayers() do
		local character = other.Character
		if not character or not character:GetAttribute("Riding") then
			continue
		end
		local root = character:FindFirstChild("HumanoidRootPart")
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local pointer = character:FindFirstChild("Cart")
		local cart = pointer and pointer.Value
		if not root or not cart or not humanoid or humanoid.Health <= 0 then
			continue
		end
		if camera and (camera.CFrame.Position - root.Position).Magnitude > FAR then
			rides[character] = nil -- al volver a verse empieza de cero, ya con ella cogida
			continue
		end
		local state = rides[character]
		if not state or state.cart ~= cart or not state.weld.Parent then
			state = begin(character, cart, root)
			rides[character] = state
			settling[cart] = nil
		end
		if state then
			drive(state, character, root, math.clamp(dt, 1 / 240, 0.1))
		end
	end
	settle(dt)
end

------------------------------------------------------------------ AVISO
-- Aviso abajo mientras llevas la carretilla: cómo bajarse y un botón para hacerlo
-- (en móvil no hay tecla de saltar a mano si el joystick tapa el botón).
local hint
local leaving = false
local function leave()
	if leaving then
		return -- saltar avisa varias veces seguidas: una sola petición
	end
	leaving = true
	pcall(function()
		ReplicatedStorage.Remotes.Request:InvokeServer("LeaveCart")
	end)
	leaving = false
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
