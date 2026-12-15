-- Animaciones propias del personaje, hechas por código (sin assets).
--
-- Cada animación es una lista de fotogramas clave con giros en grados por
-- articulación del cuerpo R15. Se SUMAN a la animación normal de Roblox
-- (andar, sujetar el taladro...) retocando Motor6D.Transform en cada paso de
-- físicas, así que no hay que subir nada a Roblox y se pueden pulir aquí.
--
-- Articulaciones: Root (todo el cuerpo), Waist (torso), Neck, RightShoulder,
-- LeftShoulder, RightElbow, LeftElbow, RightHip, LeftHip, RightKnee, LeftKnee.
-- Campos de cada articulación (todos opcionales):
--   x = cabeceo (+ hacia atrás / en hombro, + sube el brazo hacia delante)
--   y = giro (+ hacia la izquierda)      z = ladeo
--   s = desliza la pieza a lo largo de sí misma (− estira el brazo: estocada)
--   h = sube o baja (solo tiene sentido en Root: agacharse)
-- Los giros se aplican en el espacio del cuerpo, no en el de la pieza.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Poses = {}

local RAD = math.rad

------------------------------------------------------------------ ANIMACIONES
-- { length = segundos, keys = { { tiempo, pose }, ... } }
-- hold = true: la última pose se mantiene hasta que se suelta con Poses.hold(false).
local ANIMS = {
	-- Combo 1: estocada recta.
	Thrust = { length = 0.34, keys = {
		{ 0, {} },
		{ 0.08, { Waist = { y = -28 }, RightShoulder = { s = 0.4, x = -10 }, Root = { x = 4 }, LeftShoulder = { x = 30 } } },
		{ 0.16, { Waist = { y = 30 }, RightShoulder = { s = -0.95, x = 6 }, Root = { x = -14 }, LeftShoulder = { x = -50 }, RightHip = { x = -18 }, LeftHip = { x = 22 } } },
		{ 0.22, { Waist = { y = 24 }, RightShoulder = { s = -0.8 }, Root = { x = -10 }, LeftShoulder = { x = -40 } } },
		{ 0.34, {} },
	} },
	-- Combo 2: barrido horizontal con todo el torso.
	Slash = { length = 0.38, keys = {
		{ 0, {} },
		{ 0.09, { Waist = { y = 55 }, RightShoulder = { y = 25, s = 0.2 }, Root = { y = 20, z = 6 }, Neck = { y = -30 } } },
		{ 0.19, { Waist = { y = -60 }, RightShoulder = { y = -20, s = -0.6 }, Root = { y = -30, x = -8, z = -8 }, Neck = { y = 35 }, LeftShoulder = { x = -30, y = 30 } } },
		{ 0.26, { Waist = { y = -50 }, RightShoulder = { s = -0.4 }, Root = { y = -22, x = -6 } } },
		{ 0.38, {} },
	} },
	-- Combo 3: giro completo y estocada fuerte.
	Heavy = { length = 0.52, keys = {
		{ 0, {} },
		{ 0.1, { Root = { y = 60, h = -0.5, x = 6 }, Waist = { y = 30 }, RightShoulder = { s = 0.45, x = -15 }, RightHip = { x = 25 }, LeftHip = { x = 25 }, RightKnee = { x = -35 }, LeftKnee = { x = -35 } } },
		{ 0.27, { Root = { y = -300, h = 0.2, x = -6 }, Waist = { y = -20 }, RightShoulder = { s = -0.5, y = -20 }, LeftShoulder = { x = -60, y = 40 } } },
		{ 0.34, { Root = { y = -360, x = -22 }, Waist = { y = 25 }, RightShoulder = { s = -1.2, x = 8 }, LeftShoulder = { x = -70 }, RightHip = { x = -25 }, LeftHip = { x = 30 } } },
		{ 0.42, { Root = { y = -360, x = -16 }, Waist = { y = 20 }, RightShoulder = { s = -1.0 }, LeftShoulder = { x = -55 } } },
		{ 0.52, { Root = { y = -360 } } },
	} },
	-- Esquiva: se agacha y se lanza.
	Dodge = { length = 0.38, keys = {
		{ 0, {} },
		{ 0.08, { Root = { h = -0.9, x = -32 }, Waist = { x = -18 }, RightHip = { x = 55 }, LeftHip = { x = 30 }, RightKnee = { x = -70 }, LeftKnee = { x = -50 }, LeftShoulder = { x = -60 }, Neck = { x = 20 } } },
		{ 0.26, { Root = { h = -0.7, x = -22 }, Waist = { x = -10 }, RightHip = { x = 20 }, LeftHip = { x = 50 }, RightKnee = { x = -40 }, LeftKnee = { x = -60 }, LeftShoulder = { x = -40 } } },
		{ 0.38, {} },
	} },
	-- Guardia: el taladro cruzado delante del pecho, rodillas flexionadas.
	Block = { length = 0.12, hold = true, keys = {
		{ 0, {} },
		{ 0.12, { Root = { h = -0.35, x = -6 }, Waist = { y = -14 }, RightShoulder = { x = 22, y = 58, s = 0.25 }, RightElbow = { x = 25 }, LeftShoulder = { x = 78, y = -32 }, LeftElbow = { x = 40 }, RightHip = { x = 14 }, LeftHip = { x = 14 }, RightKnee = { x = -22 }, LeftKnee = { x = -22 }, Neck = { x = -6 } } },
	} },
	-- Parada: aparta el golpe hacia fuera.
	Parry = { length = 0.3, keys = {
		{ 0, {} },
		{ 0.07, { Waist = { y = -42 }, RightShoulder = { x = 30, y = -48, s = -0.35 }, Root = { x = -6, y = -14 }, LeftShoulder = { x = 40, y = -20 } } },
		{ 0.16, { Waist = { y = -34 }, RightShoulder = { x = 26, y = -40, s = -0.2 }, Root = { y = -10 } } },
		{ 0.3, {} },
	} },
	-- Recibir un golpe.
	Hit = { length = 0.32, keys = {
		{ 0, {} },
		{ 0.06, { Root = { x = 20, h = -0.15 }, Waist = { x = 14, y = 12 }, Neck = { x = 22 }, RightShoulder = { x = -25 }, LeftShoulder = { x = -30 } } },
		{ 0.32, {} },
	} },
	-- Guardia rota o golpe parado: te quedas vendido, tambaleándote.
	Stun = { length = 0.9, keys = {
		{ 0, {} },
		{ 0.1, { Root = { x = 22, z = 10, h = -0.2 }, Waist = { x = 12, y = -20 }, Neck = { x = 25, z = -14 }, RightShoulder = { x = -60, y = -30 }, LeftShoulder = { x = -40, y = 30 } } },
		{ 0.4, { Root = { x = 12, z = -10, h = -0.3 }, Waist = { x = 6, y = 14 }, Neck = { x = 10, z = 14 }, RightShoulder = { x = -50, y = -20 }, LeftShoulder = { x = -30, y = 20 } } },
		{ 0.7, { Root = { x = 6, z = 6, h = -0.2 }, Neck = { z = -8 }, RightShoulder = { x = -30 } } },
		{ 0.9, {} },
	} },
	-- Choque de taladros: empuja con todo el cuerpo.
	Brace = { length = 0.2, hold = true, shake = 1.6, keys = {
		{ 0, {} },
		{ 0.2, { Root = { x = -18, h = -0.4 }, Waist = { y = 14, x = -6 }, RightShoulder = { s = -0.5, x = 4 }, LeftShoulder = { x = 82, y = -28 }, LeftElbow = { x = 20 }, RightHip = { x = -30 }, LeftHip = { x = 35 }, RightKnee = { x = -12 }, LeftKnee = { x = -40 }, Neck = { x = 10 } } },
	} },
	-- Embestida / remate: cuerpo lanzado con el taladro por delante.
	Lunge = { length = 0.12, hold = true, shake = 0.5, keys = {
		{ 0, {} },
		{ 0.12, { Root = { x = -34, h = -0.2 }, Waist = { y = 22 }, RightShoulder = { s = -1.1, x = 10 }, LeftShoulder = { x = -75, y = 20 }, RightHip = { x = -40 }, LeftHip = { x = 45 }, LeftKnee = { x = -50 }, Neck = { x = 24 } } },
	} },
	-- Golpe Sísmico: taladro arriba y contra el suelo.
	Slam = { length = 0.55, keys = {
		{ 0, {} },
		{ 0.14, { Root = { x = 12, h = 0.5 }, Waist = { x = 10 }, RightShoulder = { x = 75 }, LeftShoulder = { x = 150 }, Neck = { x = 12 } } },
		{ 0.24, { Root = { x = -38, h = -1.0 }, Waist = { x = -20 }, RightShoulder = { x = -55, s = -0.5 }, LeftShoulder = { x = 30 }, RightHip = { x = 60 }, LeftHip = { x = 40 }, RightKnee = { x = -80 }, LeftKnee = { x = -70 }, Neck = { x = 25 } } },
		{ 0.4, { Root = { x = -30, h = -0.9 }, Waist = { x = -14 }, RightShoulder = { x = -50, s = -0.4 }, RightHip = { x = 55 }, LeftHip = { x = 35 }, RightKnee = { x = -70 }, LeftKnee = { x = -60 } } },
		{ 0.55, {} },
	} },
	-- Rayo / cadena: apunta y aguanta el retroceso.
	Point = { length = 0.5, keys = {
		{ 0, {} },
		{ 0.08, { Waist = { y = 26 }, RightShoulder = { s = -0.9 }, LeftShoulder = { x = 80, y = -30 }, Root = { x = -8 }, LeftHip = { x = 20 }, RightHip = { x = -15 } } },
		{ 0.14, { Waist = { y = 20, x = 8 }, RightShoulder = { s = -0.4, x = 14 }, LeftShoulder = { x = 76, y = -30 }, Root = { x = 8 } } },
		{ 0.36, { Waist = { y = 22 }, RightShoulder = { s = -0.7 }, LeftShoulder = { x = 78, y = -30 }, Root = { x = -4 } } },
		{ 0.5, {} },
	} },
	-- Torbellino: tres vueltas con los brazos abiertos.
	Whirl = { length = 1.1, keys = {
		{ 0, {} },
		{ 0.1, { Root = { y = -60, h = -0.3 }, RightShoulder = { y = -70, s = -0.6 }, LeftShoulder = { x = 90, y = 70 } } },
		{ 1.0, { Root = { y = -1080, h = -0.3 }, RightShoulder = { y = -70, s = -0.6 }, LeftShoulder = { x = 90, y = 70 } } },
		{ 1.1, { Root = { y = -1080 } } },
	} },
}

local JOINT_PARTS = {
	Root = "LowerTorso", Waist = "UpperTorso", Neck = "Head",
	RightShoulder = "RightUpperArm", LeftShoulder = "LeftUpperArm",
	RightElbow = "RightLowerArm", LeftElbow = "LeftLowerArm",
	RightHip = "RightUpperLeg", LeftHip = "LeftUpperLeg",
	RightKnee = "RightLowerLeg", LeftKnee = "LeftLowerLeg",
}
local FIELDS = { "x", "y", "z", "s", "h" }

local rigs = {} -- [Model] = { joints = { [nombre] = { motor, base, written } }, active = { ... } }

local function rigOf(character: Model)
	local rig = rigs[character]
	if rig then
		return rig
	end
	local joints = {}
	for name, partName in JOINT_PARTS do
		local part = character:FindFirstChild(partName)
		local motor = part and part:FindFirstChild(name)
		if motor and motor:IsA("Motor6D") then
			joints[name] = { motor = motor, base = motor.Transform, written = nil }
		end
	end
	if next(joints) == nil then
		return nil -- cuerpo R6 u otro: sin animaciones propias (el resto del combate funciona igual)
	end
	rig = { joints = joints, active = {} }
	rigs[character] = rig
	character.Destroying:Connect(function()
		rigs[character] = nil
	end)
	return rig
end

-- Pose de una animación en el instante t (suavizada entre fotogramas clave).
local function sample(anim, t: number, into)
	local keys = anim.keys
	local a, b = keys[1], keys[#keys]
	for i = 1, #keys - 1 do
		if t >= keys[i][1] and t <= keys[i + 1][1] then
			a, b = keys[i], keys[i + 1]
			break
		end
	end
	if t >= keys[#keys][1] then
		a = keys[#keys]
	end
	local span = b[1] - a[1]
	local alpha = span > 0 and math.clamp((t - a[1]) / span, 0, 1) or 1
	alpha = alpha * alpha * (3 - 2 * alpha)
	for name in JOINT_PARTS do
		local from, to = a[2][name], b[2][name]
		if from or to then
			local target = into[name]
			if not target then
				target = { x = 0, y = 0, z = 0, s = 0, h = 0 }
				into[name] = target
			end
			for _, field in FIELDS do
				local v0 = from and from[field] or 0
				local v1 = to and to[field] or 0
				target[field] += v0 + (v1 - v0) * alpha
			end
		end
	end
end

local function step()
	local now = os.clock()
	for character, rig in rigs do
		if not character.Parent then
			rigs[character] = nil
			continue
		end
		-- Mezcla de todas las animaciones activas.
		local pose = {}
		local shake = 0
		for i = #rig.active, 1, -1 do
			local entry = rig.active[i]
			local anim = entry.anim
			local t: number = now - entry.startedAt
			if entry.releasedAt then
				-- Soltar una pose mantenida: vuelve a cero en 0,15 s.
				local back = 1 - (now - entry.releasedAt) / 0.15
				if back <= 0 then
					table.remove(rig.active, i)
					continue
				end
				local held = {}
				sample(anim, anim.length, held)
				for name, values in held do
					local target = pose[name]
					if not target then
						target = { x = 0, y = 0, z = 0, s = 0, h = 0 }
						pose[name] = target
					end
					for _, field in FIELDS do
						target[field] += values[field] * back
					end
				end
			elseif t >= anim.length and not anim.hold then
				table.remove(rig.active, i)
			else
				sample(anim, math.min(t, anim.length), pose)
				shake = math.max(shake, anim.shake or 0)
			end
		end

		for name, joint in rig.joints do
			local motor = joint.motor
			local current = motor.Transform
			-- Si Roblox ha animado la articulación este paso, esa es la nueva base.
			if current ~= joint.written then
				joint.base = current
			end
			local values = pose[name]
			if values then
				local jitter = shake > 0 and (math.random() - 0.5) * shake or 0
				local rotation = CFrame.Angles(0, RAD(values.y), 0) * CFrame.Angles(RAD(values.x + jitter), 0, RAD(values.z + jitter))
				local result = CFrame.new(0, values.h, 0) * rotation * joint.base * CFrame.new(0, values.s, 0)
				motor.Transform = result
				joint.written = result
			elseif joint.written then
				motor.Transform = joint.base
				joint.written = nil
			end
		end
	end
end

-- Reproduce una animación de un solo uso sobre un personaje.
function Poses.play(character: Model?, name: string)
	local anim = ANIMS[name]
	local rig = character and rigOf(character)
	if not anim or not rig then
		return
	end
	-- Una animación de un solo uso sustituye a las anteriores de un solo uso.
	for i = #rig.active, 1, -1 do
		if not rig.active[i].anim.hold then
			table.remove(rig.active, i)
		end
	end
	table.insert(rig.active, { name = name, anim = anim, startedAt = os.clock() })
end

-- Mantiene (o suelta) una pose: guardia, choque, embestida.
function Poses.hold(character: Model?, name: string, on: boolean)
	local anim = ANIMS[name]
	local rig = character and rigOf(character)
	if not anim or not rig then
		return
	end
	for _, entry in rig.active do
		if entry.name == name and not entry.releasedAt then
			if not on then
				entry.releasedAt = os.clock()
			end
			return
		end
	end
	if on then
		table.insert(rig.active, { name = name, anim = anim, startedAt = os.clock() })
	end
end

-- Mantiene una pose durante un tiempo y la suelta sola.
function Poses.holdFor(character: Model?, name: string, seconds: number)
	Poses.hold(character, name, true)
	task.delay(seconds, Poses.hold, character, name, false)
end

function Poses.start()
	-- Stepped va después de las animaciones de Roblox y antes de las físicas.
	RunService.Stepped:Connect(step)
	-- La guardia de cada jugador se ve por su atributo "Blocking".
	local function watch(other: Player)
		other:GetAttributeChangedSignal("Blocking"):Connect(function()
			Poses.hold(other.Character, "Block", other:GetAttribute("Blocking") == true)
		end)
	end
	Players.PlayerAdded:Connect(watch)
	for _, other in Players:GetPlayers() do
		watch(other)
	end
end

Poses.ANIMS = ANIMS
return Poses
