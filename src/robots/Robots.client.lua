-- Da vida a los robots (solo se ve, no cambia nada del juego).
-- El servidor mueve la raíz a 20 pasos por segundo; aquí se suaviza y se mueven las articulaciones
-- que crea RobotModels (Base, Body, Head, ArmL, ArmR, LegL, LegR, Bit, Wheel, Prop, Orbit).
-- Lee del modelo los atributos que pone MinerService:
--   Estado ("pica", "anda", "lucha", "mira"), Golpes y Rotas (suben de uno en uno) y Polvo (color).
-- También anima los robots de exposición (etiqueta RobotExpo).
-- Rendimiento: anima como mucho MAX robots, los más cercanos; los lejanos van a un tercio de pasos.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local GuiService = game:GetService("GuiService")
local CollectionService = game:GetService("CollectionService")

local player = Players.LocalPlayer
local folder = workspace:WaitForChild("Miners")

local NEAR, FAR = 60, 150
local MAX, MAX_SLOW = 18, 8 -- con pocos FPS se animan menos
local CHEER = 0.95 -- segundos de celebración
local sin, cos, abs, exp, pi = math.sin, math.cos, math.abs, math.exp, math.pi
local C, A = CFrame.new, CFrame.Angles
local FLAT = Vector3.new(1, 0, 1)

local rigs = {} -- [Model] = rig
local baseOf = setmetatable({}, { __mode = "k" }) -- [Weld] = C0 de fábrica
local slow = false -- el dispositivo va justo

local function emitter(parent, props)
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	for k, v in props do
		e[k] = v
	end
	e.Parent = parent
	return e
end

-- Busca articulaciones, ojos y adornos. Se repite si llegan o se van piezas (streaming, gorro).
local function collect(rig)
	rig.dirty = nil
	local model = rig.model
	rig.root = model:FindFirstChild("Root")
	rig.one, rig.bits, rig.wheels, rig.props, rig.orbits = {}, {}, {}, {}, {}
	rig.eyes, rig.happy, rig.auras = {}, {}, {}
	local hat = model:FindFirstChild("GorroNavidad") ~= nil
	for _, part in model:GetChildren() do
		if not part:IsA("BasePart") then
			continue
		end
		if part:GetAttribute("Joint") then
			local weld = part:FindFirstChild("Joint")
			if weld then
				baseOf[weld] = baseOf[weld] or weld.C0
				local item = { weld = weld, base = baseOf[weld], part = part, radius = part:GetAttribute("Radius") }
				local list = part.Name == "Bit" and rig.bits or part.Name == "Wheel" and rig.wheels or part.Name == "Prop" and rig.props or part.Name == "Orbit" and rig.orbits
				if list then
					table.insert(list, item)
				else
					rig.one[part.Name] = item
				end
			end
		elseif part.Name == "Eye" then
			table.insert(rig.eyes, part)
		elseif part.Name == "EyeHappy" then
			table.insert(rig.happy, part)
		elseif part.Name == "Tocado" then
			part.LocalTransparencyModifier = hat and 1 or 0
		end
		local aura = part:FindFirstChild("Aura") or part:FindFirstChild("Humo")
		if aura and not (hat and part.Name == "Tocado") then
			table.insert(rig.auras, aura)
		elseif aura then
			aura.Enabled = false
		end
	end
	rig.aurasOn = nil
	rig.faceNow = nil
	if not rig.dust and rig.bits[1] and not rig.expo then
		local big = model:GetAttribute("Cuerpo") == "big"
		local tip = Instance.new("Attachment")
		tip.Name = "Punta"
		tip.Position = Vector3.new(0, 0, big and -1.9 or -1.15)
		tip.Parent = rig.bits[1].part
		rig.dust = emitter(tip, {
			Texture = "rbxasset://textures/particles/smoke_main.dds", Size = NumberSequence.new(0.5, 1.7), Transparency = NumberSequence.new(0.35, 1),
			Lifetime = NumberRange.new(0.35, 0.65), Speed = NumberRange.new(3, 6), SpreadAngle = Vector2.new(180, 180), Drag = 4, LightInfluence = 1,
		})
		rig.sparks = emitter(tip, {
			Color = ColorSequence.new(Color3.fromRGB(255, 240, 180), Color3.fromRGB(255, 138, 31)), LightEmission = 1, LightInfluence = 0,
			Size = NumberSequence.new(0.28, 0), Lifetime = NumberRange.new(0.2, 0.45), Speed = NumberRange.new(9, 16), SpreadAngle = Vector2.new(70, 70),
			Acceleration = Vector3.new(0, -40, 0), EmissionDirection = Enum.NormalId.Back,
		})
		rig.coins = emitter(tip, {
			Color = ColorSequence.new(Color3.fromRGB(255, 214, 70)), LightEmission = 0.7, LightInfluence = 0,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.7, 0.5), NumberSequenceKeypoint.new(1, 0) }),
			Lifetime = NumberRange.new(0.7, 1.1), Speed = NumberRange.new(9, 14), SpreadAngle = Vector2.new(35, 35), Acceleration = Vector3.new(0, -22, 0),
			EmissionDirection = Enum.NormalId.Top, RotSpeed = NumberRange.new(-200, 200),
		})
	end
end

local function setFace(rig, mode)
	if rig.faceNow == mode then
		return
	end
	rig.faceNow = mode
	for _, part in rig.eyes do
		part.Transparency = mode == "open" and 0 or 1
	end
	local color = rig.eyes[1] and rig.eyes[1].Color
	for _, part in rig.happy do
		part.Transparency = mode == "happy" and 0 or 1
		if color then
			part.Color = color
		end
	end
end

local function adopt(model)
	if not model:IsA("Model") or rigs[model] or not model:IsDescendantOf(workspace) then
		return
	end
	local rig = {
		model = model, expo = model:HasTag("RobotExpo"), dirty = os.clock(), phase = math.random() * 10, owed = 0, hit = 0, cheer = 0, move = 0, drill = 0,
		speed = 0, stride = 0, roll = 0, spin = 0, look = 0, lookGoal = 0, nextLook = 0, nextBlink = 0, nextCheer = os.clock() + 4 + math.random() * 8,
		hits = model:GetAttribute("Golpes") or 0, broken = model:GetAttribute("Rotas") or 0, links = {},
	}
	rigs[model] = rig
	local function touched()
		rig.dirty = rig.dirty or os.clock()
	end
	table.insert(rig.links, model.ChildAdded:Connect(touched))
	table.insert(rig.links, model.ChildRemoved:Connect(touched))
end

local function drop(model)
	local rig = rigs[model]
	if rig then
		for _, link in rig.links do
			link:Disconnect()
		end
		rigs[model] = nil
	end
end

local function set(item, pose)
	if item then
		item.weld.C0 = item.base * pose
	end
end

local function rest(rig) -- lejos: todo vuelve a su sitio una vez y deja de gastar
	if rig.resting then
		return
	end
	rig.resting = true
	for _, item in rig.one do
		item.weld.C0 = item.base
	end
	for _, aura in rig.auras do
		aura.Enabled = false
	end
	rig.aurasOn = false
	rig.smooth = nil
end

local function approach(value, goal, rate, dt)
	return value + (goal - value) * (1 - exp(-rate * dt))
end

local function animate(rig, dt, now, distance, calm, flashes)
	local root, one, model = rig.root, rig.one, rig.model
	if not one.Base then
		return
	end
	rig.resting = false
	local kind = model:GetAttribute("Cuerpo")
	local flyer, walks = kind == "flyer", one.LegL ~= nil
	local t = now + rig.phase

	-- Posición suavizada (el servidor va a saltitos de 1/20 s).
	local goal = root.CFrame
	local last = rig.smooth
	if not last or (goal.Position - last.Position).Magnitude > 14 then
		last = goal
	end
	local smooth = last:Lerp(goal, 1 - exp(-15 * dt))
	rig.smooth = smooth
	local step = (smooth.Position - last.Position) * FLAT
	rig.speed = approach(rig.speed, step.Magnitude / dt, 10, dt)

	-- Qué está haciendo.
	local state = model:GetAttribute("Estado")
	local moving = math.clamp((rig.speed - 1.5) / 5, 0, 1)
	local working = (state == "pica" or state == "lucha") and rig.speed < 5
	rig.move = approach(rig.move, moving, 9, dt)
	rig.drill = approach(rig.drill, working and 1 or 0, 8, dt)
	local move, drill = rig.move, rig.drill

	local hits, broken = model:GetAttribute("Golpes") or 0, model:GetAttribute("Rotas") or 0
	if hits ~= rig.hits then
		rig.hits = hits
		rig.hit = 1
		if distance < NEAR and rig.dust then
			local color = model:GetAttribute("Polvo") or Color3.new(0.7, 0.7, 0.72)
			rig.dust.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.25))
			rig.dust:Emit(slow and 2 or 4)
			if not flashes then
				rig.sparks:Emit(slow and 3 or 7)
			end
		end
	end
	if broken ~= rig.broken then
		rig.broken = broken
		rig.cheer = CHEER
		if distance < NEAR and rig.coins then
			rig.coins:Emit(slow and 4 or 8)
		end
	elseif rig.expo and now > rig.nextCheer then -- en el escaparate saludan de vez en cuando
		rig.nextCheer = now + 6 + math.random() * 8
		rig.cheer = CHEER
	end
	rig.hit *= exp(-8 * dt)
	rig.cheer = math.max(0, rig.cheer - dt)
	local hit = rig.hit
	local p = rig.cheer > 0 and 1 - rig.cheer / CHEER or 0
	local joy = rig.cheer > 0 and sin(pi * p) or 0
	local watch = state == "mira" and 1 or 0

	-- Cara: parpadea, y sonríe con los ojos al celebrar.
	if now > rig.nextBlink + 0.12 then
		rig.nextBlink = now + 1.6 + math.random() * 3.5
	end
	setFace(rig, (rig.cheer > 0 or watch == 1 and sin(t * 0.9) > 0.2) and "happy" or now > rig.nextBlink and "shut" or "open")
	if now > rig.nextLook then
		rig.nextLook = now + 1.2 + math.random() * 2.6
		rig.lookGoal = math.random() < 0.35 and 0 or (math.random() - 0.5) * 1.1
	end
	rig.look = approach(rig.look, rig.lookGoal * (1 - drill) * (1 - move * 0.7), 6, dt)

	-- Cuerpo.
	local stride = rig.stride + step.Magnitude * (kind == "crawler" and 2.4 or kind == "big" and 1 or 1.5)
	rig.stride = stride % (pi * 200)
	local shake = calm and 0 or drill * 0.028
	local y, lean, roll = sin(t * 2.1) * 0.05 * (1 - move), -move * 0.1 - drill * 0.13 - hit * 0.08, 0
	if flyer then
		y += sin(t * 1.7) * 0.16 - hit * 0.3
		lean = -move * 0.26
		roll = sin(t * 1.3) * 0.05
	elseif walks then
		y += abs(sin(stride)) * 0.13 * move
		roll = sin(stride) * 0.05 * move
	else
		y += sin(t * 31) * 0.015 * (calm and 0 or move)
	end
	local turn = not calm and p > 0 and (1 - (1 - p) ^ 2) * pi * 2 or 0
	one.Base.weld.C0 = root.CFrame:Inverse() * smooth * C(0, joy * (calm and 0.15 or rig.expo and 0.5 or 1.3), 0) * A(0, turn, 0) * one.Base.base
	set(one.Body, C(sin(t * 61) * shake, y + cos(t * 53) * shake, flyer and 0 or -hit * 0.22 - drill * 0.05) * A(lean, 0, roll))
	set(one.Head, A(-drill * 0.06 + joy * 0.3 + sin(t * 1.4) * 0.03, rig.look, sin(t * 0.8) * 0.04 + watch * sin(t * 6) * 0.12))

	-- Brazos: el de la broca empuja como un pistón; los dos suben al celebrar.
	local pump = drill * (0.1 + 0.1 * sin(t * 17)) + hit * 0.3
	if flyer then
		set(one.ArmR, C(0, -pump, 0))
	else
		local swing = sin(stride) * 0.4 * move * (walks and 1 or 0.25)
		local up = math.max(joy * 1.5, watch * (0.5 + 0.4 * sin(t * 6)))
		set(one.ArmR, C(0, 0, -pump) * A(sin(t * 2.1 + 0.6) * 0.05 + swing + up * 0.7, 0, 0))
		set(one.ArmL, C(0, 0, kind == "mole" and -drill * (0.1 + 0.1 * cos(t * 17)) or 0) * A(sin(t * 2.1) * 0.06 - swing + up + drill * 0.25, 0, 0))
	end

	-- Patas y ruedas.
	if walks then
		for s, name in { "LegL", "LegR" } do
			local a = stride + (s - 1) * pi
			if kind == "crawler" then
				set(one[name], C(0, math.max(0, sin(a)) * 0.22 * move, cos(a) * 0.2 * move))
			else
				set(one[name], C(0, math.max(0, cos(a)) * 0.12 * move, 0) * A(sin(a) * (kind == "mole" and 0.3 or 0.6) * move + joy * 0.3, 0, 0))
			end
		end
	end
	rig.spin = (rig.spin + dt * (2 + move * 5 + drill * 24)) % (pi * 2000)
	rig.roll = (rig.roll + step:Dot(smooth.LookVector)) % (pi * 2000)
	for _, item in rig.wheels do
		set(item, A(-rig.roll / item.radius, 0, 0))
	end

	-- Broca, hélices y adornos que giran.
	for i, item in rig.bits do
		set(item, A(0, 0, i % 2 == 0 and -rig.spin or rig.spin))
	end
	for i, item in rig.props do
		set(item, A(0, (i % 2 == 0 and -1 or 1) * (t * 24 % (pi * 2)), 0))
	end
	for _, item in rig.orbits do
		set(item, A(0, t * 1.5 % (pi * 2), 0))
	end

	local auras = distance < NEAR and not slow
	if rig.aurasOn ~= auras then
		rig.aurasOn = auras
		for _, aura in rig.auras do
			aura.Enabled = auras
		end
	end
end

for _, model in folder:GetChildren() do
	adopt(model)
end
folder.ChildAdded:Connect(adopt)
folder.ChildRemoved:Connect(drop)
for _, model in CollectionService:GetTagged("RobotExpo") do
	adopt(model)
end
CollectionService:GetInstanceAddedSignal("RobotExpo"):Connect(adopt)
CollectionService:GetInstanceRemovedSignal("RobotExpo"):Connect(drop)

local frame, average = 0, 1 / 60
RunService.PreRender:Connect(function(dt)
	frame += 1
	dt = math.clamp(dt, 0.001, 0.1)
	average += (dt - average) * 0.02
	slow = if slow then average > 1 / 42 else average > 1 / 34
	local camera = workspace.CurrentCamera
	local eye, look = camera.CFrame.Position, camera.CFrame.LookVector
	local calm = player:GetAttribute("ReducedMotion") == true or GuiService.ReducedMotionEnabled
	local flashes = player:GetAttribute("ReducedFlashes") == true
	local now = os.clock()

	local order = {}
	for _, rig in rigs do
		if rig.dirty and now - rig.dirty > 0.1 then
			collect(rig)
		end
		local root = rig.root
		if root and root.Parent then
			local offset = root.Position - eye
			rig.distance = offset.Magnitude
			if rig.distance > FAR then
				rest(rig)
			elseif rig.distance < 14 or offset:Dot(look) > rig.distance * 0.25 then
				table.insert(order, rig)
			else
				rig.smooth = nil -- fuera de la pantalla: no se anima
			end
		end
	end
	if #order > 1 then
		table.sort(order, function(a, b)
			return a.distance < b.distance
		end)
	end
	local limit = slow and MAX_SLOW or MAX
	for i, rig in order do
		if i > limit then
			rest(rig)
			continue
		end
		rig.owed += dt
		if rig.distance < NEAR or (frame + i) % 3 == 0 then
			local owed = math.min(rig.owed, 0.15)
			rig.owed = 0
			animate(rig, owed, now, rig.distance, calm, flashes)
		end
	end
end)
