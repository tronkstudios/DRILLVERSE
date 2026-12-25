-- Animaciones de minar (solo visuales, en el cliente). Se mueve TODO el personaje:
--   · Taladros: el personaje se gira hacia la roca, estira el brazo hasta que la punta la toca,
--     adelanta el hombro, inclina el cuerpo, se apoya con el otro brazo y abre las piernas.
--     La broca gira (más rápido cuantos más golpes por segundo), vibra y retrocede en cada golpe.
--   · Pico: golpe completo con el cuerpo. Sube el brazo por encima de la cabeza echando el
--     tronco atrás y lo baja de golpe doblando la cintura; el impacto llega justo cuando la
--     punta toca la roca.
-- El brazo siempre apunta al punto de la roca que estás picando (el que le pasa DrillController),
-- así que nunca taladra el aire. DrillController usa DrillAnimator.reach() para acercar al
-- personaje si la roca queda fuera de su alcance.
-- Los efectos (chispas, cubos, destellos) están en Effects.lua.
--
-- Funciona con avatares R15 (animación completa) y R6 (brazo y tronco).
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Effects = require(script.Parent.Effects)
local RockFeel = require(script.Parent.RockFeel)
local RockWearController = require(script.Parent.RockWearController)
local PicarEventos = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("PicarEventos"))

local player = Players.LocalPlayer
local random = Random.new()

local DrillAnimator = {}
-- La roca que picas ha bajado de etapa: function(rock, stage, position, info). Para el sonido.
DrillAnimator.onStage = nil :: ((BasePart, number, Vector3, any) -> ())?

-- Taladros
local SPIN_IDLE = 0 -- rad/s con el taladro en reposo
local SPIN_BASE = 22 -- rad/s al perforar
local SPIN_PER_HIT = 3.5 -- rad/s extra por cada golpe/s
local RECOIL_DISTANCE = 0.4 -- studs que retrocede el taladro en cada golpe
local RECOIL_RECOVERY = 13 -- cuanto más alto, antes vuelve a su sitio
local HIT_BITE = 0.45 -- la broca se frena al morder la roca (0-1) y vuelve a coger velocidad
local HEAT_SPIN = 0.7 -- giro extra de la broca con el ritmo al máximo
-- Arranque: al pulsar, la broca sale ya lanzada y el brazo llega a la roca en unos 60 ms. Antes las chispas
-- del primer golpe saltaban con el taladro todavía abajo y la broca casi parada.
local START_TIME = 0.18
local START_SPIN = 0.65 -- parte de la velocidad de picar con la que arranca
local START_POSE = 36 -- rapidez de la postura en el arranque (POSE_IN después)
local START_TURN, START_TURN_TIME = 22, 0.35 -- y del giro hacia la roca
-- Entre golpe y golpe la broca se echa atrás y embiste justo antes del siguiente: cada golpe se ve venir y
-- entra en la roca. Con muchos golpes por segundo se queda en un martilleo corto.
local THRUST = 0.2 -- studs que se adelanta
local THRUST_FROM = 0.55 -- parte del tiempo entre golpes en la que empieza a adelantarse
-- Golpe seco: la broca y el cuerpo se paran un instante. Solo al romper una etapa o la roca, y
-- con un tope por ventana para que picar rápido no se sienta a tirones.
local STOP_STAGE = 0.05 -- segunda etapa; la primera no para, para no cortar el ritmo
local STOP_CORE = 0.066
local STOP_BREAK, STOP_PER_GRADE = 0.045, 0.012 -- romper: de 0,06 s la común a 0,11 la legendaria
local STOP_FIRST = 0.03 -- el primer contacto con cada roca
local STOP_COVER = 0.45 -- s que la parada del último golpe vale también para la rotura
local STOP_WINDOW = 0.6
local STOP_BUDGET = 0.14
local STOP_SPEED = 0.06 -- velocidad de la animación durante la pausa
local SHAKE_DECAY = 3.2 -- cuánto baja el temblor de cámara por segundo
local SHAKE_OFFSET = 1 -- studs con el temblor al máximo: se nota al romper, sin que la cámara salte
local VIBRATION = 0.035 -- studs de temblor al perforar
local DRILL_SPARK_RATE = 28 -- chispas por segundo en la punta mientras perforas
local DRILL_LEAN = 0.2 -- rad que se inclina el cuerpo hacia delante al taladrar
local DRILL_LEAN_MAX = 0.55 -- inclinación máxima cuando hay que estirarse para llegar
local DRILL_TWIST = 0.38 -- rad que gira el tronco para adelantar el hombro del taladro
local DRILL_ELBOW_KICK = 0.3 -- rad que se dobla el codo en cada golpe
local DRILL_ELBOW_AIM = 0.85 -- parte de ese giro que baja el hombro: así la punta sigue en la roca
local DRILL_STANCE = 0.24 -- rad que se abren las piernas (una delante y otra detrás)
-- Pico
local SWING_MAX_TIME = 0.5 -- duración máxima de un golpe de pico (s); se acorta si golpeas más rápido
local SWING_IMPACT = 0.46 -- en qué punto del golpe (0-1) toca la roca
local SWING_READY = 0.4 -- altura del pico entre golpe y golpe (0 = en la roca, 1 = arriba del todo)
local SWING_RAISE = 1.5 -- rad que sube el brazo por encima de la roca al coger impulso
local SWING_WRIST_UP = 0.5 -- rad que se echa atrás el pico arriba del todo
local SWING_WRIST_DOWN = -1.15 -- rad que se vuelca el pico hacia delante al golpear
local SWING_LEAN_BACK = 0.22 -- rad que se echa atrás el tronco al coger impulso
local SWING_LEAN_FORWARD = 0.42 -- rad que se dobla hacia delante en el golpe
local SWING_TWIST = 0.3 -- rad que gira el tronco acompañando el golpe
-- Comunes
local POSE_IN = 14 -- rapidez con la que el personaje adopta la postura de minar
local POSE_OUT = 6 -- rapidez con la que vuelve a su postura normal
local POSE_HOLD = 0.35 -- s que mantiene la postura después del último golpe
local TURN_SPEED = 12 -- rapidez con la que se gira hacia la roca
local ARM_YAW = math.rad(35) -- el brazo no se tuerce más que esto a los lados del pecho
local EXTRA_REACH = 0.6 -- studs de margen que se ganan inclinando el cuerpo
-- Esfuerzo al taladrar una roca (no con la broca en vacío): se nota más cuanto más dura es la
-- roca y más grande el taladro.
local EFFORT_IN = 8 -- rapidez con la que se mete en el esfuerzo
local EFFORT_OUT = 4 -- rapidez con la que lo suelta
local EFFORT_HOLD = 0.6 -- s que dura el esfuerzo después del último golpe
local EFFORT_SHAKE = 0.045 -- rad de temblor del tronco, el brazo y la cabeza
local EFFORT_CROUCH = 0.3 -- rad que se doblan las dos rodillas (piernas flexionadas)
local EFFORT_PUSH = 0.16 -- rad del empujón hacia delante después de cada golpe
local BREAK_KICK = 0.45 -- rad del tirón hacia atrás al romper la roca
local OUTLINE_GAP = 0.05 -- s tras un golpe antes de tocar el contorno: nunca en el fotograma del impacto
local LOAD_IN, LOAD_OUT = 22, 12 -- rapidez con la que el motor nota la roca y la suelta (sonido y efectos)

-- Broca nueva recién comprada: flota delante, entra y encaja (DrillAnimator.install).
local FIT_TIME, FIT_HOLD, FIT_IN = 0.95, 0.3, 0.62 -- total y fracciones: espera y encaje
local FIT_OUT = 1.5 -- studs que sale

type Rig = {
	tool: Tool,
	baseGrip: CFrame,
	pivot: CFrame?,
	welds: { { weld: Weld, base: CFrame, pivot: CFrame, speed: number, crank: boolean } },
	sparks: ParticleEmitter?,
	dirty: boolean,
	core: Color3, -- color del núcleo: el de la pieza luminosa de la broca
	length: number, -- studs desde la mano hasta la punta que golpea
}

local rig: Rig? = nil
local drilling = false
local hitsPerSecond = 3
local spinSpeed = 0
local angle = 0
local recoil = 0
local shake = 0 -- 0-1; lo que se ve es su cuadrado, así los golpes sueltos casi no mueven nada
local shaking = false
local clock = 0 -- reloj de la animación: se frena durante el golpe seco
local stopUntil = -10
local stops: { { at: number, time: number } } = {}
local recoilPower = 1
local workRock: BasePart? = nil -- roca que estás picando
local swingStart = -10
local swingTime = SWING_MAX_TIME
local raise = SWING_READY -- pico: 0 = clavado en la roca, 1 = arriba del todo
local target: Vector3? = nil -- punto de la roca al que apunta el brazo
local lastWork = -10 -- último momento en que se estaba minando
local pose = 0 -- 0 = postura normal, 1 = postura de minar
local turned = false -- true mientras este script controla hacia dónde mira el personaje
local effort = 0 -- 0 = nada, 1 = apretando el taladro contra la roca
local lastImpact = -10 -- último golpe a una roca
local hardness = 0.5 -- 0-1: lo dura que es la roca que se taladra
local fitStart = -10
local fitted = true -- la broca ya ha encajado (chispas y luz, una vez)
local hitPower = 1 -- potencia real del taladro (la manda el servidor)
local kick = 0 -- tirón hacia atrás al romper la roca (se apaga solo)
local startedAt = -10 -- cuándo se empezó a pulsar
local finishedAt = -10 -- último golpe que debería haber roto la roca
local load = 0 -- 0 en vacío, 1 apretando contra la roca
local marked: BasePart? = nil -- roca que tiene que llevar el contorno
local outlined: Instance? = nil -- lo que lo lleva ahora mismo

-- Mueve la herramienta respecto a la mano. Se hace sobre la soldadura "RightGrip" que crea
-- Roblox al equipar (así no se vuelve a equipar en cada fotograma); si no está, sobre Tool.Grip.
local function setGrip(current: Rig, grip: CFrame)
	local character = player.Character
	local hand = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
	local weld = hand and hand:FindFirstChild("RightGrip")
	if weld and weld:IsA("Weld") then
		weld.C1 = grip
	else
		current.tool.Grip = grip
	end
end

local function release()
	local current = rig
	if current then
		if current.tool.Parent then
			setGrip(current, current.baseGrip)
			for _, item in current.welds do
				item.weld.C0 = item.base
			end
		end
		if current.sparks and current.sparks.Parent then
			current.sparks.Parent:Destroy()
		end
	end
	rig = nil
end

local function adopt(tool: Tool)
	release()
	local handle = tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then
		return
	end
	local new: Rig = { tool = tool, baseGrip = tool.Grip, pivot = nil, welds = {}, sparks = nil, dirty = false, length = 1.5, core = Color3.fromRGB(255, 196, 84) }
	local topY = 0
	-- Las brocas son articulaciones "Bit" (Weld "Joint" creado por Models.weldAll): giran sobre su eje Z.
	local tipZ = 0
	for _, d in tool:GetDescendants() do
		if d:IsA("Weld") and d.Name == "Joint" and d.Part1 and (d.Part1.Name == "Bit" or d.Part1.Name == "Manivela") then
			local speed = d.Part1:GetAttribute("SpinSpeed")
			table.insert(new.welds, { weld = d, base = d.C0, pivot = CFrame.new(), crank=d.Part1.Name=="Manivela", speed = if typeof(speed) == "number" then speed else 1 })
		elseif d:IsA("BasePart") and d ~= handle then
			-- La punta es la pieza que llega más lejos hacia delante (-Z del Handle).
			local at = handle.CFrame:PointToObjectSpace(d.Position)
			tipZ = math.min(tipZ, at.Z - d.Size.Z / 2)
			topY = math.max(topY, at.Y + d.Size.Y / 2)
			if d.Material == Enum.Material.Neon then
				new.core = d.Color
			end
		end
	end
	-- Pico: llega hasta su cabeza (el mango sube desde la mano). Taladro: hasta la punta de la broca.
	new.length = math.max(topY - new.baseGrip.Y, 1) * 0.9
	if #new.welds > 0 then
		new.pivot = CFrame.new()
		local attr = tool:GetAttribute("BitTipZ")
		new.length = math.abs(if typeof(attr) == "number" then attr else tipZ)
		local first = new.welds[1].base.Position
		local tip = Instance.new("Attachment")
		tip.Name = "BitSparks"
		tip.Position = Vector3.new(first.X, first.Y, if typeof(attr) == "number" then attr else tipZ)
		tip.Parent = handle
		local emitter = Instance.new("ParticleEmitter")
		emitter.Enabled = false
		emitter.Rate = DRILL_SPARK_RATE
		emitter.LightEmission = 0.9
		emitter.Brightness = 3
		emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(1, 0) })
		emitter.Lifetime = NumberRange.new(0.2, 0.45)
		emitter.Speed = NumberRange.new(10, 24)
		emitter.SpreadAngle = Vector2.new(60, 60)
		emitter.EmissionDirection = Enum.NormalId.Back -- hacia atrás desde la punta (+Z del Handle)
		emitter.Acceleration = Vector3.new(0, -45, 0)
		emitter.Drag = 2
		emitter.Rotation = NumberRange.new(0, 360)
		emitter.Parent = tip
		new.sparks = emitter
	end
	rig = new
end

local function equippedDrill(): Tool?
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	if tool and tool:GetAttribute("DrillId") then
		return tool
	end
	return nil
end

local function rootPart(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

-- Golpe seco de `time` segundos si queda margen en la ventana.
local function hitStop(time: number)
	if RockFeel.reducedMotion() then
		return
	end
	local now, used = os.clock(), 0
	for i = #stops, 1, -1 do
		if now - stops[i].at > STOP_WINDOW then
			table.remove(stops, i)
		else
			used += stops[i].time
		end
	end
	if used + time <= STOP_BUDGET then
		table.insert(stops, { at = now, time = time })
		stopUntil = now + time
	end
end

local function addShake(amount: number)
	if not RockFeel.reducedMotion() then
		shake = math.min(shake + amount, 0.85)
	end
end

local function mineral(rock: BasePart): (Color3, boolean)
	local color = rock:GetAttribute("OreColor")
	return if typeof(color) == "Color3" then color else rock.Color, rock:FindFirstChildOfClass("PointLight") ~= nil
end

-- Altura del pico a lo largo de un golpe (t de 0 a 1): sube para coger impulso, baja de golpe
-- hasta la roca (0 en el impacto), rebota un poco y vuelve a la posición de espera.
local function swingCurve(t: number): number
	if t < 0.2 then
		local k = t / 0.2
		return SWING_READY + (1 - SWING_READY) * math.sin(k * math.pi / 2)
	elseif t < SWING_IMPACT then
		local k = (t - 0.2) / (SWING_IMPACT - 0.2)
		return 1 - k * k
	end
	local k = (t - SWING_IMPACT) / (1 - SWING_IMPACT)
	return SWING_READY * (1 - (1 - k) ^ 2.4)
end

------------------------------------------------------------------ PERSONAJE
-- Articulaciones del personaje: los avatares R15 actuales usan AnimationConstraint (sin C0 ni
-- C1: su sitio lo marcan dos Attachment); los R6 y los de antes, Motor6D.
type Joint = any

local function c0Of(joint: Joint): CFrame
	return if joint:IsA("Motor6D") then joint.C0 else joint.Attachment0.CFrame
end

local function c1Of(joint: Joint): CFrame
	return if joint:IsA("Motor6D") then joint.C1 else joint.Attachment1.CFrame
end

type Body = {
	character: Model,
	root: BasePart,
	humanoid: Humanoid,
	r15: boolean,
	shoulderBase: BasePart, -- pieza de la que cuelga el brazo derecho
	shoulder: Joint,
	armLength: number, -- del hombro a la mano
	elbow: Joint?,
	wrist: Joint?,
	waist: Joint?, -- R15: cintura. R6: articulación del tronco
	neck: Joint?,
	leftShoulder: Joint?,
	leftElbow: Joint?,
	leftHip: Joint?,
	rightHip: Joint?,
	leftKnee: Joint?,
	rightKnee: Joint?,
}

local body: Body? = nil

local function motor(parent: Instance?, name: string): Joint?
	local found = parent and parent:FindFirstChild(name)
	if found and found:IsA("Motor6D") then
		return found
	end
	return if found and found:IsA("AnimationConstraint") and found.Attachment0 and found.Attachment1 then found else nil
end

local function part(character: Model, name: string): BasePart?
	local found = character:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

local function findBody(): Body?
	local character = player.Character
	if not character then
		body = nil
		return nil
	end
	local current = body
	if current and current.character == character and current.shoulder.Parent and current.root.Parent then
		return current
	end
	body = nil
	local root = part(character, "HumanoidRootPart")
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return nil
	end
	local upperTorso = part(character, "UpperTorso")
	local upperArm = part(character, "RightUpperArm")
	local shoulder = motor(upperArm, "RightShoulder")
	if upperTorso and upperArm and shoulder then
		local lowerArm, hand = part(character, "RightLowerArm"), part(character, "RightHand")
		local elbow, wrist = motor(lowerArm, "RightElbow"), motor(hand, "RightWrist")
		-- Largo del brazo estirado: de articulación en articulación.
		local length = upperArm.Size.Y + (if lowerArm then lowerArm.Size.Y else 1) + (if hand then hand.Size.Y * 0.5 else 0.15)
		if elbow and wrist then
			length = (c1Of(shoulder).Position - c0Of(elbow).Position).Magnitude + (c1Of(elbow).Position - c0Of(wrist).Position).Magnitude + c1Of(wrist).Position.Magnitude
		end
		body = {
			character = character, root = root, humanoid = humanoid, r15 = true,
			shoulderBase = upperTorso, shoulder = shoulder, armLength = math.max(length, 1),
			elbow = elbow, wrist = wrist,
			waist = motor(upperTorso, "Waist"),
			neck = motor(part(character, "Head"), "Neck"),
			leftShoulder = motor(part(character, "LeftUpperArm"), "LeftShoulder"),
			leftElbow = motor(part(character, "LeftLowerArm"), "LeftElbow"),
			leftHip = motor(part(character, "LeftUpperLeg"), "LeftHip"),
			rightHip = motor(part(character, "RightUpperLeg"), "RightHip"),
			leftKnee = motor(part(character, "LeftLowerLeg"), "LeftKnee"),
			rightKnee = motor(part(character, "RightLowerLeg"), "RightKnee"),
		}
		return body
	end
	local torso = part(character, "Torso")
	local arm = part(character, "Right Arm")
	local r6Shoulder = motor(torso, "Right Shoulder")
	if torso and arm and r6Shoulder then
		body = {
			character = character, root = root, humanoid = humanoid, r15 = false,
			shoulderBase = torso, shoulder = r6Shoulder, armLength = arm.Size.Y * 0.75,
			waist = motor(root, "RootJoint"),
			neck = motor(torso, "Neck"),
			leftShoulder = motor(torso, "Left Shoulder"),
		}
		return body
	end
	return nil
end

-- Gira la pieza que cuelga de una articulación (Part1) sobre el punto de la articulación, con
-- el giro dado en los ejes de la propia pieza. Vale igual para R15 y para R6, que tiene las
-- articulaciones giradas.
local function turnJoint(joint: Joint?, rotation: CFrame, weight: number)
	if joint and weight > 0.001 then
		local c1 = c1Of(joint).Rotation
		joint.Transform *= CFrame.new():Lerp(c1:Inverse() * rotation * c1, weight)
	end
end

-- Lleva una articulación hacia una postura fija (en vez de sumarse a la animación que hubiera).
local function setJoint(joint: Joint?, rotation: CFrame, weight: number)
	if joint and weight > 0.001 then
		local c1 = c1Of(joint).Rotation
		joint.Transform = joint.Transform:Lerp(c1:Inverse() * rotation * c1, weight)
	end
end

-- Punto del hombro derecho en el mundo.
local function shoulderPoint(b: Body): CFrame
	return b.shoulderBase.CFrame * c0Of(b.shoulder)
end

-- Hasta dónde llega el personaje con la herramienta que lleva, medido en horizontal desde el
-- centro del personaje. DrillController lo usa para acercarlo a la roca antes de picar.
function DrillAnimator.reach(): number
	local b = findBody()
	local current = rig
	local arm = if b then b.armLength else 2
	local tool = if current then current.length else 1.5
	return arm + tool * 0.9 + EXTRA_REACH
end

-- La broca del taladro que acabas de equipar entra y encaja. Se corta sola si te pones a picar.
function DrillAnimator.install()
	fitStart, fitted = os.clock(), false
end

-- Al encajar una broca nueva: function(drillId). Para la firma de motor de cada taladro.
DrillAnimator.onInstalled = nil :: ((number?) -> ())?

function DrillAnimator.setPower(power: number)
	hitPower = power
end

-- La roca que estás picando ahora mismo, o nil.
function DrillAnimator.working(): BasePart?
	return if workRock and os.clock() - lastImpact < 0.6 then workRock else nil
end

function DrillAnimator.setDrilling(active: boolean, hps: number?)
	if active and not drilling then
		startedAt = os.clock()
	end
	drilling = active
	hitsPerSecond = hps or hitsPerSecond
	if active then
		lastWork = os.clock()
	end
end

-- Roca que lleva el contorno: la que se pica o la que tocaría picar. nil = ninguna. Se enciende en update,
-- en un fotograma sin golpe.
function DrillAnimator.marcar(rock: BasePart?)
	marked = rock
end

-- Hacia dónde apunta el brazo aunque todavía no se haya dado ningún golpe (por ejemplo,
-- mientras el personaje se acerca a la roca). nil = dejar de apuntar.
function DrillAnimator.aim(position: Vector3?)
	target = position
	if position then
		lastWork = os.clock()
	end
end

-- Llamar en cada golpe. onImpact se ejecuta en el instante del impacto visual
-- (inmediato con taladro, un poco después con el pico): úsalo para el sonido.
-- info = ficha del golpe (PicarEventos.fichaGolpe): se anuncia aquí, en ese mismo instante.
function DrillAnimator.hit(rock: BasePart, position: Vector3?, onImpact: (() -> ())?, info: any?)
	local color = mineral(rock)
	local point = position or rock.Position
	local current = rig
	local isPick = current ~= nil and current.pivot == nil
	target = point
	lastWork = os.clock()
	workRock = rock
	RockFeel.work()
	local material = RockFeel.materialOf(rock)
	local profile = RockFeel.profile(material)
	if not isPick then
		lastImpact = os.clock()
		local hp = rock:GetAttribute("MaxHP")
		hardness = if typeof(hp) == "number" and hp > 1 then math.clamp(math.log10(hp) / 4, 0.15, 1) else 0.5
	end

	local function impact()
		if not rock.Parent then
			return
		end
		local root = rootPart()
		local toPlayer = if root then (root.Position + Vector3.new(0, 2, 0) - point) else Vector3.yAxis
		local hit = info or PicarEventos.fichaGolpe(rock, point, toPlayer, { mio = true, fuente = "mano", potencia = hitPower })
		-- Se nota en la mano qué parte de la roca se lleva cada golpe: 1/30 casi nada, 1/4 mucho.
		local strength = hit.fuerza
		addShake(0.03 + 0.08 * hit.mordisco + (if hit.primero then 0.1 else 0))
		if root then
			RockWearController.jolt(rock, root.Position, profile.jolt * strength * (1 + RockFeel.heat() * 0.4) * (if hit.ultimo then 1.5 elseif hit.primero then 1.35 else 1))
		end
		RockFeel.tick(if hit.primero then 0.7 else 0.25 + 0.3 * hardness)
		marked = rock
		if outlined and outlined.Parent then
			Effects.setTarget(outlined) -- el mismo: solo se calienta su color con el ritmo
		end
		if not PicarEventos.atendido("efectos", "impacto") then
			Effects.impact(point, rock.Color, color, material, toPlayer, rock.Position.Y - rock.Size.Y / 2, strength, hit)
		end
		local now = rig
		if now and now.sparks then
			now.sparks.Color = ColorSequence.new(Color3.new(1, 1, 1), color)
			now.sparks:Emit(RockFeel.count(6))
		end
		if onImpact then
			onImpact()
		end
		PicarEventos.impacto(hit)
		if hit.ultimo then
			-- El golpe que la rompe se queda clavado un instante: tapa lo que tarda el servidor en contestar.
			finishedAt = os.clock()
			hitStop(STOP_BREAK + STOP_PER_GRADE * hit.grado)
		elseif hit.primero then
			hitStop(STOP_FIRST)
		end
	end

	if isPick then
		swingTime = math.min(SWING_MAX_TIME, 0.95 / hitsPerSecond)
		swingStart = os.clock()
		task.delay(swingTime * SWING_IMPACT, impact)
	else
		recoil = 1
		recoilPower = profile.recoil
		spinSpeed *= 1 - HIT_BITE
		impact()
	end
end

-- Un golpe que no es del taladro de la mano (el meca o un robot): chispas y, si es tuyo, temblor de cámara. La
-- sacudida de la roca la pone RockWearController con el evento.
function DrillAnimator.golpeAjeno(info: any)
	local rock = info.roca
	if not rock or not rock.Parent then
		return
	end
	if info.mio then
		addShake(0.03 + 0.08 * info.mordisco + (if info.primero then 0.1 else 0))
	end
	if not PicarEventos.atendido("efectos", "impacto") then
		Effects.impact(info.posicion, info.piedra, info.color, info.material, info.normal, info.suelo, info.fuerza, info)
	end
end

-- Llamar cuando se rompe una roca (de cualquier jugador o minero).
-- mine = true si la has roto tú: las gemas vuelan hacia tu personaje.
-- material = de qué era la roca (nil = se deduce del color). gems = soltar gemas hacia ti. onGem se llama con cada gema que llega.
-- info = ficha de la rotura (PicarEventos.fichaRotura): cuanto mejor la roca, más se nota.
function DrillAnimator.rockBroken(position: Vector3, color: Color3, mine: boolean?, material: string?, gems: boolean?, rockId: string?, onGem: ((number, Vector3) -> ())?, info: any?)
	local root = rootPart()
	local grade = if info then info.grado else 1
	if mine then
		marked, outlined = nil, nil
		Effects.setTarget(nil)
		if os.clock() - finishedAt > STOP_COVER then -- si el último golpe ya paró, no se para dos veces
			hitStop(STOP_BREAK + STOP_PER_GRADE * grade)
		end
		RockFeel.haptic("break")
	end
	if not PicarEventos.atendido("efectos", "rotura") then
		Effects.rockBreak(position, if info then info.piedra else RockFeel.stoneOfColor(color), color, material or RockFeel.materialOfColor(color), if mine then root else nil, gems ~= false, rockId, onGem, info)
	end
	if mine and lastImpact > os.clock() - 1.5 then
		kick = 1 -- tirón hacia atrás y el esfuerzo se suelta
		lastImpact = -10
	end
	if mine then
		addShake(0.34 + 0.05 * grade + RockFeel.heat() * 0.12)
	elseif root and (root.Position - position).Magnitude < 30 then
		addShake(0.12)
	end
end

-- Devuelve al personaje el control de hacia dónde mira.
local function stopTurning()
	if turned then
		turned = false
		local b = body
		if b and b.humanoid.Parent then
			b.humanoid.AutoRotate = true
		end
	end
end

local function update(dt: number)
	local tool = equippedDrill()
	if (rig and rig.tool) ~= tool then
		if tool then
			adopt(tool)
		else
			release()
		end
	end

	local now = os.clock()
	local active = drilling and tool ~= nil
	local realDt = dt
	if now < stopUntil then
		dt *= STOP_SPEED
	end
	clock += dt
	local heat = RockFeel.heat()
	local targetSpin = if active then (SPIN_BASE + hitsPerSecond * SPIN_PER_HIT) * (1 + heat * HEAT_SPIN) else SPIN_IDLE
	local fight=if tool then (tool:GetAttribute("GiroHasta") or 0)-now else 0
	if fight>0 then targetSpin=math.max(targetSpin,math.min(1,fight*8)*(if RockFeel.reducedMotion() then 21 else 61)) end
	local starting = active and now - startedAt < START_TIME
	if starting then
		spinSpeed = math.max(spinSpeed, targetSpin * START_SPIN)
	end
	spinSpeed += (targetSpin - spinSpeed) * math.min(dt * 9, 1)
	angle += spinSpeed * dt
	recoil *= math.exp(-dt * math.max(RECOIL_RECOVERY, hitsPerSecond * 3.5))
	kick *= math.exp(-dt * 5)
	local pressing = active and now - lastImpact < EFFORT_HOLD
	effort += ((if pressing then 1 else 0) - effort) * math.min(dt * (if pressing then EFFORT_IN else EFFORT_OUT), 1)
	shake = math.max(shake - realDt * SHAKE_DECAY * (0.35 + shake), 0)
	local swingT = (now - swingStart) / swingTime
	raise = if swingT < 1 then swingCurve(swingT) else SWING_READY

	-- Postura de minar: entra rápido al empezar y se suelta poco después del último golpe.
	local working = tool ~= nil and target ~= nil and (active or swingT < 1 or now - lastWork < POSE_HOLD)
	pose += ((if working then 1 else 0) - pose) * math.min(dt * (if not working then POSE_OUT elseif starting then START_POSE else POSE_IN), 1)
	if pose < 0.01 and not working then
		pose = 0
		target = nil
	end

	local current = rig
	local slide, fitting = 0, false
	if not fitted then
		local t = (now - fitStart) / FIT_TIME
		fitting = true
		if active or RockFeel.reducedMotion() then
			t = 1 -- quien ya está picando no espera
		end
		if t < FIT_HOLD then
			slide = FIT_OUT
		elseif t < FIT_IN then
			slide = FIT_OUT * (1 - ((t - FIT_HOLD) / (FIT_IN - FIT_HOLD)) ^ 3)
		else
			fitted = true
			if current and current.pivot then
				recoil, recoilPower = 1, 1
				spinSpeed = if RockFeel.reducedMotion() then spinSpeed else 34 -- arranca un instante y se para sola
				local handle = current.tool:FindFirstChild("Handle")
				if handle and handle:IsA("BasePart") then
					Effects.ignite(handle, current.welds[1].base.Position, current.core)
				end
				if current.sparks then
					current.sparks.Color = ColorSequence.new(Color3.new(1, 1, 1), current.core)
					current.sparks:Emit(RockFeel.count(18))
				end
				RockFeel.haptic("stage")
				if DrillAnimator.onInstalled then
					DrillAnimator.onInstalled(current.tool:GetAttribute("DrillId"))
				end
			end
		end
	end
	if current then
		local pivot = current.pivot
		if pivot then
			if math.abs(spinSpeed) > 0.05 or fitting then
				for _, item in current.welds do
					item.weld.C0 = if item.crank then item.base*CFrame.Angles(angle*item.speed,0,0)
						else item.base * CFrame.new(0, 0, -slide) * CFrame.Angles(0, 0, angle * item.speed)
				end
			end
			if current.sparks then
				current.sparks.Enabled = active and effort > 0.3 -- en vacío no saca chispas
				current.sparks.Rate = DRILL_SPARK_RATE * RockFeel.limits().scale * (1 + heat)
			end
		end

		local moving = if pivot then active or recoil > 0.01 else pose > 0
		if moving then
			local offset: CFrame
			if pivot then
				-- En vacío tiembla poco; contra la roca, según su dureza y el tamaño del taladro.
				local size = math.clamp(current.length / 2.5, 0.7, 1.8)
				local v = if active then VIBRATION * (0.5 + effort * (0.6 + hardness * 1.6) * size) else 0
				local beat = (now - lastImpact) * hitsPerSecond -- 0 en el golpe, 1 en el siguiente
				local k = if active and beat < 1.3 then math.clamp((beat - THRUST_FROM) / (1 - THRUST_FROM), 0, 1) else 0
				local thrust = THRUST * k * k * math.min(4 / hitsPerSecond, 1)
				offset = CFrame.new(random:NextNumber(-v, v), random:NextNumber(-v, v), recoil * recoilPower * RECOIL_DISTANCE - thrust)
			else
				-- Pico: la muñeca vuelca el pico hacia delante en el golpe y lo echa atrás al subir.
				-- Gira alrededor de la mano (el pico se agarra por debajo de su centro).
				local hand = CFrame.new(0, current.baseGrip.Y, 0)
				local wrist = SWING_WRIST_DOWN + (SWING_WRIST_UP - SWING_WRIST_DOWN) * raise
				offset = hand * CFrame.Angles(wrist * pose, 0, 0) * hand:Inverse()
			end
			setGrip(current, offset:Inverse() * current.baseGrip)
			current.dirty = true
		elseif current.dirty then
			setGrip(current, current.baseGrip)
			current.dirty = false
		end
	end

	-- El personaje se gira hacia la roca mientras mina (si no estás caminando).
	local b = findBody()
	local aimAt = target
	if b and aimAt and pose > 0.2 and b.humanoid.MoveDirection.Magnitude < 0.1 then
		local flat = Vector3.new(aimAt.X - b.root.Position.X, 0, aimAt.Z - b.root.Position.Z)
		if flat.Magnitude > 0.3 then
			if not turned then
				turned = true
				b.humanoid.AutoRotate = false
			end
			local goal = CFrame.lookAt(b.root.Position, b.root.Position + flat)
			b.root.CFrame = b.root.CFrame:Lerp(goal, math.min(dt * (if now - startedAt < START_TURN_TIME then START_TURN else TURN_SPEED), 1))
		end
	else
		stopTurning()
	end

	-- Entre golpe y golpe: el contorno y el modelo de la etapa que viene. Los dos cuestan y en el fotograma
	-- del impacto se notaba el tirón.
	if now - lastImpact > OUTLINE_GAP then
		local look = if marked and marked.Parent then RockWearController.visual(marked) else nil
		if look ~= outlined then
			outlined = look
			Effects.setTarget(look)
		elseif marked then
			RockWearController.preparar(marked, active)
		end
	end

	-- Estado del motor para Sonido y Efectos.
	load += ((if active and now - lastImpact < 0.25 then 1 else 0) - load) * math.min(realDt * (if active then LOAD_IN else LOAD_OUT), 1)
	local motor = PicarEventos.motor
	local full = (SPIN_BASE + hitsPerSecond * SPIN_PER_HIT) * (1 + heat * HEAT_SPIN)
	motor.activo, motor.carga, motor.golpes, motor.calor, motor.dureza = active, load, hitsPerSecond, heat, hardness
	motor.giro = math.clamp(spinSpeed / full, 0, 1) * (if now < stopUntil then 0.3 else 1)
	motor.taladro = tool and tool:GetAttribute("DrillId")

	-- Pequeño temblor de cámara.
	if b then
		-- Ruido suave (no saltos al azar) y solo cuando ha pasado el golpe seco.
		if shake > 0.12 and now >= stopUntil then
			shaking = true
			b.humanoid.CameraOffset = Vector3.new(math.noise(now * 11, 3.7), math.noise(now * 11, 9.2), 0) * 2 * shake * shake * SHAKE_OFFSET
		elseif shaking then
			shaking = false -- solo se toca la cámara si la ha movido este script (el combate también la usa)
			b.humanoid.CameraOffset = Vector3.zero
		end
	end
end

-- Postura del cuerpo. Se aplica después de las animaciones normales del personaje (PreSimulation),
-- mezclándose con ellas según `pose`.
local function updateBody()
	local b = findBody()
	local aimAt = target
	local current = rig
	if not b or not aimAt or not current or pose <= 0.001 then
		return
	end
	local animator = b.humanoid:FindFirstChildOfClass("Animator")
	if animator and animator.EvaluationThrottled then
		return -- la pose no se ha recalculado en este fotograma: sumar otra vez acumularía los giros
	end
	local isPick = current.pivot == nil
	local standing = b.humanoid.MoveDirection.Magnitude < 0.1
	local still = if standing then pose else pose * 0.35 -- caminando casi no se mueve el tronco

	-- Dirección del hombro a la roca. Con el pico se apunta un poco más abajo, porque la cabeza
	-- del pico queda por encima de la mano.
	local shoulder = shoulderPoint(b)
	local goal = if isPick then aimAt - Vector3.new(0, current.length * 0.3, 0) else aimAt
	local toRock = goal - shoulder.Position
	local distance = toRock.Magnitude
	if distance < 0.05 then
		return
	end
	local direction = toRock.Unit
	-- El brazo apunta siempre hacia delante: si la roca queda de lado o detrás (mientras el
	-- personaje se gira o camina), se queda en el borde del cono y no se retuerce.
	local inBody = b.root.CFrame:VectorToObjectSpace(direction)
	local yaw = math.atan2(inBody.X, -inBody.Z)
	if math.abs(yaw) > ARM_YAW then
		local across = math.sqrt(inBody.X * inBody.X + inBody.Z * inBody.Z)
		local side = math.clamp(yaw, -ARM_YAW, ARM_YAW)
		direction = b.root.CFrame:VectorToWorldSpace(Vector3.new(math.sin(side) * across, inBody.Y, -math.cos(side) * across))
	end
	local right = b.root.CFrame.RightVector
	-- Temblor del cuerpo mientras aprieta (senos rápidos: no salta de un fotograma a otro).
	local t = clock
	local size = math.clamp(current.length / 2.5, 0.7, 1.8)
	local tremble = if isPick then 0 else effort * EFFORT_SHAKE * (0.4 + hardness) * size
	local jx = (math.sin(t * 53) + math.sin(t * 37.3) * 0.6) * tremble
	local jy = (math.sin(t * 47.7 + 1.3) + math.sin(t * 29.1) * 0.5) * tremble

	local lean, twist, lift, elbowBend
	if isPick then
		-- Arriba: brazo levantado y tronco atrás. Abajo: brazo en la roca y tronco doblado.
		lift = raise * SWING_RAISE
		lean = SWING_LEAN_BACK * raise - SWING_LEAN_FORWARD * (1 - raise)
		twist = SWING_TWIST * (raise - 0.5)
		elbowBend = 0.9 * raise -- el codo se dobla arriba y se estira al golpear
	else
		-- Cuanto más lejos queda la roca, más se estira e inclina el cuerpo.
		local gap = math.max(distance - (b.armLength + current.length), 0)
		lean = -math.min(DRILL_LEAN + gap * 0.25, DRILL_LEAN_MAX) - recoil * 0.03
		-- Esfuerzo: empuja hacia delante justo después de cada golpe y se echa atrás al romper.
		local since = os.clock() - lastImpact
		local push = if since > 0.05 and since < 0.4 then math.sin((since - 0.05) / 0.35 * math.pi) else 0
		lean -= effort * (0.12 + EFFORT_PUSH * push)
		lean += kick * BREAK_KICK
		twist = DRILL_TWIST
		elbowBend = recoil * DRILL_ELBOW_KICK + effort * 0.25
		-- El codo doblado levanta el taladro: el hombro baja lo mismo para no apuntar al aire.
		lift = recoil * 0.05 + kick * 0.3 - elbowBend * DRILL_ELBOW_AIM
	end

	-- Brazo derecho: apunta a la roca (el eje "hacia abajo" del brazo mira a la roca).
	local aimed = CFrame.fromAxisAngle(right, lift + jx * 0.6) * direction
	local up = if math.abs(aimed.Y) > 0.98 then b.root.CFrame.LookVector else Vector3.yAxis
	local armRotation = CFrame.lookAt(Vector3.zero, aimed, up) * CFrame.Angles(math.pi / 2, 0, 0)
	local c1 = c1Of(b.shoulder).Rotation
	local wanted = shoulder.Rotation:Inverse() * armRotation * c1
	b.shoulder.Transform = b.shoulder.Transform:Lerp(wanted, pose)
	setJoint(b.elbow, CFrame.Angles(elbowBend, 0, 0), pose)
	setJoint(b.wrist, CFrame.new(), pose)

	-- Tronco: se inclina y gira; la cabeza lo compensa para seguir mirando a la roca.
	local torsoWeight = if b.r15 then still else still * 0.5
	turnJoint(b.waist, CFrame.Angles(lean + jx, twist + jy * 0.5, jy * 0.4), torsoWeight)
	-- La cabeza sigue la roca pero, con esfuerzo, se agacha un poco.
	turnJoint(b.neck, CFrame.Angles(-lean * 0.7 - effort * 0.18 + jy * 0.5, -twist * 0.8, 0), torsoWeight)

	-- Brazo izquierdo: con el taladro se adelanta para sujetarlo; con el pico acompaña el golpe.
	if isPick then
		turnJoint(b.leftShoulder, CFrame.Angles(0.5 + raise * 0.7, 0, 0.25), still)
	else
		turnJoint(b.leftShoulder, CFrame.Angles(0.95 + recoil * 0.08, 0, 0.4), still)
		-- Con esfuerzo, las dos manos en el taladro: el brazo izquierdo apunta a la mitad del
		-- brazo derecho estirado (donde queda el cuerpo del taladro) y dobla un poco el codo.
		local left = b.leftShoulder
		if left and effort > 0.01 then
			local from = b.shoulderBase.CFrame * c0Of(left)
			local grip = shoulder.Position + aimed * (b.armLength * 0.95)
			local toGrip = grip - from.Position
			if toGrip.Magnitude > 0.2 then
				local leftUp = if math.abs(toGrip.Unit.Y) > 0.98 then b.root.CFrame.LookVector else Vector3.yAxis
				local leftRotation = CFrame.lookAt(Vector3.zero, toGrip.Unit, leftUp) * CFrame.Angles(math.pi / 2, 0, 0)
				local leftWanted = from.Rotation:Inverse() * leftRotation * c1Of(left).Rotation
				left.Transform = left.Transform:Lerp(leftWanted * CFrame.Angles(jy * 0.5, 0, 0), effort * still)
				setJoint(b.leftElbow, CFrame.Angles(0.35, 0, 0), effort * still)
			end
		end
	end

	-- Piernas (solo parado): una delante y otra detrás, con las rodillas un poco dobladas.
	if standing then
		local stance = DRILL_STANCE * pose * (if isPick then 0.8 + (1 - raise) * 0.4 else 1 + effort * 0.5)
		-- Con esfuerzo, piernas más abiertas (también a los lados) y las dos rodillas dobladas.
		local crouch = EFFORT_CROUCH * effort * pose
		local spread = 0.14 * effort * pose
		turnJoint(b.leftHip, CFrame.Angles(stance + crouch * 0.5, 0, -spread), 1)
		turnJoint(b.leftKnee, CFrame.Angles(-stance * 1.1 - crouch, 0, 0), 1)
		turnJoint(b.rightHip, CFrame.Angles(-stance * 0.8 + crouch * 0.5, 0, spread), 1)
		turnJoint(b.rightKnee, CFrame.Angles(-stance * 0.4 - crouch, 0, 0), 1)
	end
end

function DrillAnimator.start()
	Effects.start()
	RockWearController.onStage = function(rock, stage, position, info)
		local hand = rock == workRock and os.clock() - lastWork < 0.6
		if hand or (info and info.mio) then
			if hand and stage > 1 then
				hitStop(if stage == 3 then STOP_CORE else STOP_STAGE)
			end
			addShake(0.16 + stage * 0.05)
			RockFeel.haptic("stage")
			if DrillAnimator.onStage then
				DrillAnimator.onStage(rock, stage, position, info)
			end
		end
	end
	RockWearController.start()
	RunService.RenderStepped:Connect(update)
	RunService.PreSimulation:Connect(updateBody)
end

return DrillAnimator
