-- Aspecto vivo de los enemigos en el cliente: cartel con nombre, nivel y vida
-- (el color depende de TU nivel), broca girando, aviso de ataque, polvo al
-- salir del suelo y reacciones a los golpes.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Combat = require(Shared.Config.Combat)
local CombatFormulas = require(Shared.CombatFormulas)
local NumberFormat = require(Shared.NumberFormat)
local VFX = require(script.Parent.VFX)

local player = Players.LocalPlayer
local EnemyView = {}

local ENEMY_TAG = "DrillEnemy"
local views = {} -- [Model] = { spin, motor, label, bar, ... }

local function myLevel(): number
	return player:GetAttribute("CombatLevel") or 1
end

-- Cartel del enemigo: chapa con el nivel, nombre y barra de vida con degradado,
-- marcas de cuartos y una estela clara que se va detrás del daño. Tamaño fijo
-- en pantalla (siempre legible, nunca gigante de cerca) y solo se ve de cerca:
-- hasta PLATE_NEAR studs, o PLATE_FAR si está herido, y como mucho los
-- PLATE_MAX más cercanos. Se dibuja por encima de los enemigos, pero si hay
-- una pared o el terreno entre la cámara y el cartel se apaga. La visibilidad
-- se recalcula 4 veces por segundo para todos a la vez, no cada fotograma.
local PLATE_NEAR, PLATE_FAR, PLATE_MAX = 45, 60, 12

local function refreshLabel(model: Model, view)
	local level = model:GetAttribute("Level") or 1
	local color = CombatFormulas.threatColor(myLevel(), level)
	local crushed = CombatFormulas.clashMode(myLevel(), level) == "crushed"
	view.level.Text = tostring(level)
	view.badge.BackgroundColor3 = color
	view.name.Text = crushed and ("PELIGRO · " .. view.baseName) or view.baseName
	local hp = model:GetAttribute("HP") or 0
	local maxHp = math.max(model:GetAttribute("MaxHP") or 1, 1)
	local ratio = math.clamp(hp / maxHp, 0, 1)
	view.fill.Size = UDim2.fromScale(ratio, 1)
	view.fill.BackgroundColor3 = color
	view.hpText.Text = NumberFormat(math.max(hp, 0)) .. " / " .. NumberFormat(maxHp)
	if ratio < view.ratio then
		-- La estela se queda un instante donde estaba la vida y luego la alcanza.
		VFX.tween(view.trail, 0.45, { Size = UDim2.fromScale(ratio, 1) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
	else
		view.trail.Size = UDim2.fromScale(ratio, 1)
	end
	view.ratio = ratio
end

local function round(parent: Instance, scale: number)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(scale, 0)
	corner.Parent = parent
end

local function outline(parent: Instance, color: Color3, thickness: number)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

local function text(parent: Instance, size: UDim2, position: UDim2, value: string)
	local label = Instance.new("TextLabel")
	label.Size = size
	label.Position = position
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.Text = value
	label.Parent = parent
	return label
end

-- Crea el cartel sobre root y devuelve sus piezas.
local function plate(model: Model, root: BasePart, size: number)
	local elite = model:GetAttribute("Elite") == true
	local boss = model:GetAttribute("Boss") == true
	local gold = Color3.fromRGB(255, 205, 60)
	local width = boss and 230 or (size < 3.5 and 150 or 175) -- píxeles

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "EnemyInfo"
	billboard.Size = UDim2.fromOffset(width, math.floor(width * 0.3))
	-- Height = altura total del modelo; el cartel va justo por encima.
	local height = model:GetAttribute("Height") or size * 1.6
	billboard.StudsOffset = Vector3.new(0, math.max(size * 0.8 + 1.6, height - size * 0.8 + 1.2), 0)
	billboard.LightInfluence = 0
	billboard.MaxDistance = boss and PLATE_FAR * 2 or PLATE_FAR
	billboard.AlwaysOnTop = true -- los cuerpos de otros enemigos no lo tapan; las paredes sí (refreshPlates)
	billboard.Enabled = false -- lo enciende refreshPlates si está cerca
	billboard.Parent = root

	local group = Instance.new("Frame")
	group.Size = UDim2.fromScale(1, 1)
	group.BackgroundTransparency = 1
	group.Parent = billboard

	-- Chapa del nivel.
	local badge = Instance.new("Frame")
	badge.Size = UDim2.fromScale(0.2, 0.74)
	badge.Position = UDim2.fromScale(0.01, 0.2)
	badge.BorderSizePixel = 0
	badge.Parent = group
	round(badge, 0.24)
	outline(badge, (elite or boss) and gold or Color3.fromRGB(20, 16, 30), 2)
	local shine = Instance.new("UIGradient")
	shine.Rotation = 90
	shine.Color = ColorSequence.new(Color3.new(1, 1, 1), Color3.fromRGB(170, 170, 185))
	shine.Parent = badge
	local level = text(badge, UDim2.fromScale(0.86, 0.86), UDim2.fromScale(0.07, 0.07), "")
	level.TextColor3 = Color3.fromRGB(24, 18, 34)
	level.TextStrokeTransparency = 1

	local name = text(group, UDim2.fromScale(0.76, 0.4), UDim2.fromScale(0.24, 0.02), "")
	name.TextXAlignment = Enum.TextXAlignment.Left
	if elite or boss then
		name.TextColor3 = gold
	end

	-- Barra de vida.
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(0.75, 0.36)
	bar.Position = UDim2.fromScale(0.24, 0.5)
	bar.BackgroundColor3 = Color3.fromRGB(24, 18, 34)
	bar.BorderSizePixel = 0
	bar.Parent = group
	round(bar, 0.35)
	outline(bar, (elite or boss) and gold or Color3.fromRGB(10, 8, 16), 2)
	local trail = Instance.new("Frame")
	trail.Size = UDim2.fromScale(1, 1)
	trail.BackgroundColor3 = Color3.fromRGB(255, 244, 210)
	trail.BorderSizePixel = 0
	trail.Parent = bar
	round(trail, 0.35)
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	fill.ZIndex = 2
	fill.Parent = bar
	round(fill, 0.35)
	local gradient = Instance.new("UIGradient")
	gradient.Rotation = 90
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.45, Color3.fromRGB(225, 225, 225)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(130, 130, 140)),
	})
	gradient.Parent = fill
	for i = 1, 3 do
		local tick = Instance.new("Frame") -- marcas de cuartos
		tick.Size = UDim2.new(0, 2, 0.5, 0)
		tick.Position = UDim2.fromScale(i * 0.25, 0.25)
		tick.BackgroundColor3 = Color3.fromRGB(10, 8, 16)
		tick.BackgroundTransparency = 0.35
		tick.BorderSizePixel = 0
		tick.ZIndex = 3
		tick.Parent = bar
	end
	local hpText = text(bar, UDim2.fromScale(0.9, 0.8), UDim2.fromScale(0.05, 0.1), "")
	hpText.ZIndex = 4
	hpText.Font = Enum.Font.GothamBold
	return { billboard = billboard, group = group, badge = badge, level = level, name = name, fill = fill, trail = trail, hpText = hpText }
end

local function attach(model: Instance)
	if not model:IsA("Model") or views[model] then
		return
	end
	local root = model:WaitForChild("Root", 5)
	local arm = model:WaitForChild("Arm", 5)
	if not root or not root:IsA("BasePart") or not arm then
		return
	end
	local size = model:GetAttribute("Size") or 5

	local info = plate(model, root, size)

	local highlight = Instance.new("Highlight")
	highlight.FillColor = Color3.fromRGB(255, 60, 60)
	highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
	highlight.FillTransparency = 1
	highlight.OutlineTransparency = 1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = model

	local function joint(name: string): Motor6D?
		local found = root:FindFirstChild(name)
		return found and found:IsA("Motor6D") and found or nil
	end
	local view = {
		model = model,
		secondary = model:FindFirstChild("AdornoJoint",true),
		stateStart = os.clock(),
		windup = .65,
		root = root,
		motor = arm:FindFirstChild("Spin"),
		body = joint("BodyJoint"),
		jaw = joint("JawJoint"),
		jawOpen = 0,
		legL = joint("LegLJoint"),
		legR = joint("LegRJoint"),
		armJoint = joint("ArmJoint"),
		fist = joint("FistJoint"),
		phase = math.random() * 6,
		kind = model:GetAttribute("Kind") or "Grunt",
		seed = math.random() * 20,
		smooth = root.CFrame,
		speed = 0,
		forward = 0,
		sideways = 0,
		vel = {},
		lean = 0,
		armZ = 0,
		armPitch = 0,
		twist = 0,
		roll = 0,
		crouch = 0,
		fistPitch = 0,
		stance = 0,
		fidgetAt = os.clock() + 1 + math.random() * 4,
		fidgetLen = 1.4,
		yaw = 0,
		attack = "Thrust",
		walk = 0,
		squash = 0,
		freezeUntil = 0,
		angle = math.random() * 6,
		level = info.level,
		badge = info.badge,
		name = info.name,
		baseName = model:GetAttribute("EnemyName") or "Enemigo",
		fill = info.fill,
		trail = info.trail,
		hpText = info.hpText,
		group = info.group,
		billboard = info.billboard,
		ratio = 1,
		highlight = highlight,
		size = size,
		state = "",
	}
	views[model] = view
	refreshLabel(model, view)

	model:GetAttributeChangedSignal("HP"):Connect(function()
		refreshLabel(model, view)
	end)
	local function onState()
		local state = model:GetAttribute("State")
		view.state = state
		view.stateStart=os.clock()
		local ground = model:GetPivot().Position
		if state == "Rising" then
			local accent = model:GetAttribute("Accent")
			local surface = ground + Vector3.new(0, size * 1.6, 0)
			VFX.dust(surface, Color3.fromRGB(150, 120, 90), 40)
			VFX.scorch(surface + Vector3.new(0, 0.15, 0), size * 2.2, 3)
			VFX.cubeBurst(surface + Vector3.new(0, 0.5, 0), { Color3.fromRGB(120, 95, 70), Color3.fromRGB(90, 75, 60), typeof(accent) == "Color3" and accent or Color3.fromRGB(150, 120, 90) }, 14, 22, surface.Y)
			VFX.pillar(surface + Vector3.new(0, size * 2, 0), typeof(accent) == "Color3" and accent or Color3.new(1, 1, 1), size * 0.8, size * 6, 0.7)
			if (workspace.CurrentCamera.CFrame.Position - surface).Magnitude < 70 then
				VFX.shake(0.5, 0.6)
			end
			VFX.ring(CFrame.lookAt(ground + Vector3.new(0, size * 1.6 + 0.3, 0), ground + Vector3.new(0, size * 1.6 + 5, 0)), typeof(accent) == "Color3" and accent or Color3.new(1, 1, 1), 2, size * 3.5, 0.7)
		elseif state == "Windup" then
			-- Aviso: brilla mientras carga el golpe. Rojo = se puede parar con la
			-- guardia; naranja = imparable, hay que apartarse o esquivar.
			local attack = model:GetAttribute("Attack") or "Thrust"
			local def = Combat.Attacks[attack]
			view.attack = attack
			view.windup=math.max(.15,model:GetAttribute("WindupTime") or (def and def.windup) or .65)
			local pos=player.Character and player.Character:GetPivot().Position
			if pos and (pos-ground).Magnitude<23 then
				VFX.sound("Warn",root.Position,if def and def.unblockable then 1.27 else .94,if def and def.unblockable then .94 else .69)
			end
			highlight.FillTransparency = 1
			highlight.OutlineTransparency = 0.2
			highlight.FillColor = (def and def.unblockable) and Color3.fromRGB(255, 150, 30) or Color3.fromRGB(255, 60, 60)
			highlight.OutlineColor = highlight.FillColor
			VFX.tween(highlight, model:GetAttribute("WindupTime") or Combat.WINDUP_TIME, { FillTransparency = 0.35 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			if attack == "Burrow" then
				VFX.dust(ground, Color3.fromRGB(150, 120, 90), 40)
				VFX.cubeBurst(ground + Vector3.new(0, 0.5, 0), { Color3.fromRGB(120, 95, 70), Color3.fromRGB(90, 75, 60) }, 10, 18, ground.Y)
			end
		elseif state == "Strike" and (view.attack == "Slam" or view.attack == "Nova" or view.attack == "Burrow" or view.attack == "Spin") then
			-- Ataques de área: onda en el suelo, polvo y cascotes.
			local def = Combat.Attacks[view.attack]
			local radius = (def and def.radius or 8) + size / 2
			local accent = model:GetAttribute("Accent")
			local color = typeof(accent) == "Color3" and accent or Combat.ENEMY_ENERGY
			local spin = view.attack == "Spin"
			task.delay((def and def.strike or 0.3) * (spin and 0.3 or 0.45), function()
				if not model.Parent then
					return
				end
				local at = model:GetPivot().Position
				local flat = CFrame.lookAt(at + Vector3.new(0, spin and size * 0.5 or 0.4, 0), at + Vector3.new(0, 6, 0))
				VFX.ring(flat, color, size, radius * 2, 0.35)
				VFX.ring(flat, Color3.new(1, 1, 1), size * 0.6, radius * 1.6, 0.25)
				if not spin then
					VFX.dust(at, Color3.fromRGB(150, 120, 90), 50)
					VFX.scorch(at + Vector3.new(0, 0.15, 0), radius * 1.2, 2.5)
					VFX.cubeBurst(at + Vector3.new(0, 0.5, 0), { Color3.fromRGB(120, 95, 70), Color3.fromRGB(90, 75, 60), color }, 16, 26, at.Y)
					local distance = (workspace.CurrentCamera.CFrame.Position - at).Magnitude
					if distance < 80 then
						VFX.shake(distance < radius + 12 and 1.1 or 0.5, 0.4)
					end
				end
			end)
			VFX.tween(highlight, 0.25, { FillTransparency = 1, OutlineTransparency = 1 })
		elseif state == "Roar" then
			highlight.FillColor = Color3.fromRGB(255, 90, 60)
			highlight.OutlineColor = Color3.new(1, 1, 1)
			highlight.FillTransparency = 0.3
			highlight.OutlineTransparency = 0
			VFX.tween(highlight, Combat.BOSS.roarTime, { FillTransparency = 1, OutlineTransparency = 1 })
		elseif state == "Strike" then
			local tip = root:FindFirstChild("Tip")
			if tip and tip:IsA("Attachment") then
				local forward = root.CFrame.LookVector
				VFX.sparks(tip.WorldPosition, Combat.ENEMY_ENERGY, 14, 35)
				VFX.ring(CFrame.lookAt(tip.WorldPosition, tip.WorldPosition + forward), Combat.ENEMY_ENERGY, 0.5, size * 1.4, 0.3)
				for _ = 1, 4 do
					local offset = Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * size * 0.6
					VFX.streak(tip.WorldPosition + offset - forward * 2, forward, Combat.ENEMY_ENERGY, size * 1.2, 0.2)
				end
			end
			VFX.tween(highlight, 0.25, { FillTransparency = 1, OutlineTransparency = 1 })
		elseif state ~= "Clash" then
			VFX.tween(highlight, 0.2, { FillTransparency = 1, OutlineTransparency = 1 })
		end
	end
	model:GetAttributeChangedSignal("State"):Connect(onState)
	onState()
	-- Élite furioso: se queda con un contorno rojo y suelta un fogonazo.
	model:GetAttributeChangedSignal("Enraged"):Connect(function()
		local at = root.Position
		VFX.flash(at, Color3.fromRGB(255, 60, 60), size * 2, 0.4)
		VFX.star(at, Color3.fromRGB(255, 60, 60), size * 2.5, 0.4)
		VFX.damageNumber(at + Vector3.new(0, size, 0), "¡FURIOSO!", Color3.fromRGB(255, 60, 60))
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 40, 40)
		light.Range = size * 3
		light.Brightness = 2
		light.Parent = root
	end)
end

local function detach(model: Instance)
	views[model] = nil
end

-- Golpe normal de un jugador a un enemigo.
local function onHit(model: Model, damage: number, who: Player, step: number?, flag: string?)
	local heavy = step == 3
	if typeof(model) ~= "Instance" then
		return
	end
	local view = views[model]
	if flag == "immune" or flag == "armored" then
		-- Inmune (jefe rugiendo) o escudo de frente: chispas grises y poco más.
		local tipCF = typeof(who) == "Instance" and VFX.drillTip(who.Character)
		local at = tipCF and tipCF.Position or model:GetPivot().Position + Vector3.new(0, 3, 0)
		VFX.sparks(at, Color3.fromRGB(210, 215, 230), 16, 30)
		VFX.ring(CFrame.lookAt(at, at + (tipCF and tipCF.LookVector or Vector3.zAxis)), Color3.fromRGB(210, 215, 230), 0.5, 5, 0.2)
		local label = flag == "immune" and "INMUNE" or ("BLINDADO -" .. NumberFormat(damage))
		VFX.damageNumber(at + Vector3.new(0, 2, 0), label, Color3.fromRGB(190, 195, 210))
		VFX.sound("Hit", at)
		return
	end
	local tip = typeof(who) == "Instance" and VFX.drillTip(who.Character)
	local position = tip and tip.Position or model:GetPivot().Position + Vector3.new(0, 3, 0)
	local energy = typeof(who) == "Instance" and VFX.energyOf(who.Character) or Combat.PLAYER_ENERGY
	VFX.sparks(position, energy, 22, 36)
	VFX.flash(position, energy, 5, 0.2)
	VFX.star(position, Color3.new(1, 1, 1), 7, 0.2)
	local facing = tip and tip.LookVector or Vector3.new(0, 0, -1)
	VFX.ring(CFrame.lookAt(position, position + facing), energy, 0.5, 6, 0.25)
	-- Saltan trocitos del enemigo.
	local accent = model:GetAttribute("Accent")
	VFX.cubeBurst(position, { typeof(accent) == "Color3" and accent or Color3.new(1, 1, 1), Color3.fromRGB(200, 200, 215) }, 5, 16, model:GetPivot().Position.Y)
	if view then
		view.squash = 1
		view.freezeUntil = os.clock() + (heavy and 0.14 or 0.07) -- parón de golpe
	end
	VFX.sound("Hit", position)
	if type(damage) == "number" then
		VFX.damageNumber(position + Vector3.new(0, 2, 0), (heavy and "¡-" or "-") .. NumberFormat(damage), heavy and Color3.fromRGB(255, 205, 60) or Color3.fromRGB(255, 230, 255))
	end
	if heavy then
		-- Golpe fuerte: más de todo.
		local gold = Color3.fromRGB(255, 205, 60)
		VFX.flash(position, gold, 9, 0.3)
		VFX.star(position, gold, 16, 0.3)
		VFX.sparks(position, gold, 40, 50)
		VFX.ring(CFrame.lookAt(position, position + Vector3.yAxis), gold, 1, 14, 0.35)
		for _ = 1, 3 do
			VFX.lightning(position, position + Vector3.new(math.random(-6, 6), math.random(0, 6), math.random(-6, 6)), gold, 4, 1, 0.15)
		end
	end
	if view and view.state ~= "Windup" then
		view.highlight.FillColor = Color3.new(1, 1, 1)
		view.highlight.FillTransparency = 0.2
		VFX.tween(view.highlight, 0.18, { FillTransparency = 1 })
	end
	if who == player then
		VFX.shake(heavy and 0.9 or 0.45, heavy and 0.25 or 0.15)
		VFX.fovPunch(-4, 0.2)
	end
end

-- Cómo anda y cómo se entretiene cada tipo. stride = lo que avanza en un ciclo
-- de dos pasos (en veces su tamaño); swing = giro de las patas; bob = bote del
-- cuerpo; roll = balanceo lateral; arm = braceo; lean = inclinación al andar;
-- fidget = gesto que hace de vez en cuando si está parado.
local GAITS = {
	Grunt    = { stride = 1.5, swing = 0.7,  bob = 0.05, roll = 0.06, arm = 0.25, lean = -0.1,  fidget = "rev",    time = 1.6 },
	Swarm    = { stride = 0.9, swing = 0.9,  bob = 0.03, roll = 0.12, arm = 0.15, lean = -0.15, fidget = "twitch", time = 0.9 },
	Charger  = { stride = 2.2, swing = 0.85, bob = 0.09, roll = 0.04, arm = 0.2,  lean = -0.22, fidget = "paw",    time = 1.5 },
	Shooter  = { stride = 1.6, swing = 0.55, bob = 0.03, roll = 0.03, arm = 0.15, lean = -0.05, fidget = "scan",   time = 2.6 },
	Brute    = { stride = 2.0, swing = 0.6,  bob = 0.07, roll = 0.1,  arm = 0.35, lean = -0.12, fidget = "pound",  time = 1.5 },
	Burrower = { stride = 1.3, swing = 0.7,  bob = 0.04, roll = 0.12, arm = 0.2,  lean = -0.18, fidget = "sniff",  time = 1.8 },
	Shield   = { stride = 1.6, swing = 0.6,  bob = 0.04, roll = 0.04, arm = 0.1,  lean = -0.06, fidget = "salute", time = 1.4 },
	Boss     = { stride = 2.4, swing = 0.55, bob = 0.06, roll = 0.07, arm = 0.25, lean = -0.08, fidget = "pound",  time = 2.0 },
}

-- Muelle: lleva view[key] hacia goal con un poco de rebote, para que los
-- gestos arranquen y frenen como un cuerpo con peso en vez de a tirones.
local function spring(view, key: string, goal: number, stiffness: number, damping: number, dt: number): number
	local velocity = view.vel[key] or 0
	local value = view[key]
	velocity += ((goal - value) * stiffness - velocity * damping) * dt
	value += velocity * dt
	view.vel[key] = velocity
	view[key] = value
	return value
end

-- Mueve todas las articulaciones de un enemigo. Los brazos y la mandíbula van
-- montados sobre el cuerpo (lo siguen cuando se inclina o gira) y todo el
-- modelo sigue al Root con un pequeño suavizado, así el movimiento que manda
-- el servidor no se ve a saltos.
local function animate(view, frame: number, now: number)
	local size = view.size
	local state = view.state
	local attack = view.attack
	local gait = GAITS[view.kind] or GAITS.Grunt
	local dt = math.min(frame, 1 / 30)

	-- Posición suavizada y velocidad real: los pasos siguen a lo que de verdad avanza.
	local rootCFrame = view.root.CFrame
	local before = view.smooth.Position
	if (rootCFrame.Position - before).Magnitude > size * 4 then
		view.smooth = rootCFrame -- teletransporte
		before = rootCFrame.Position
	else
		local follow = (state == "Clash" or state == "Strike") and 40 or 24
		view.smooth = view.smooth:Lerp(rootCFrame, 1 - math.exp(-frame * follow))
	end
	local delta = view.smooth.Position - before
	local flat = Vector3.new(delta.X, 0, delta.Z) / math.max(frame, 1 / 240)
	local blend = math.min(frame * 10, 1)
	view.forward += (flat:Dot(rootCFrame.LookVector) - view.forward) * blend
	view.sideways += (flat:Dot(rootCFrame.RightVector) - view.sideways) * blend
	view.speed += (flat.Magnitude - view.speed) * blend
	local speed = view.speed

	-- Objetivos de cada gesto según el estado.
	local lean, armZ, armPitch, twist, crouch, fistPitch, stance, roll = 0, 0, 0, 0, 0, 0, 0, 0
	local jitter, spinning, jawGoal = 0, false, 0.04 + math.sin(now * 2.5 + view.seed) * 0.03
	local breathRate, breathSize = 2.5, 0.03
	local legExtra = 0 -- giro extra de la pata derecha (escarbar)
	if state == "Windup" then
		jawGoal = 0.4
		if attack == "Slam" or attack == "Nova" then
			-- Levanta los dos brazos por encima de la cabeza.
			lean, armPitch, fistPitch, crouch, stance = 0.35, 1.5, 1.4, -0.05, 0.2
		elseif attack == "Charge" then
			-- Agacha la cabeza y escarba el suelo como un toro.
			lean, crouch, jitter = -0.3, 0.08, 0.02
			legExtra = math.sin(now * 11) * 0.7
		elseif attack == "Spin" then
			lean, armZ, armPitch, twist, crouch = 0.1, -size * 0.2, 0.2, 0.9, 0.08
		elseif attack == "Burrow" then
			lean, armPitch, crouch, jitter = -0.5, -0.9, 0.1, 0.06 -- taladra hacia abajo
		elseif attack == "Shot" or attack == "Volley" then
			-- Apunta: adelanta el lado del cañón y se afianza.
			lean, twist, fistPitch, stance, crouch, jitter = 0.08, 0.35, 0.12, 0.25, 0.04, 0.02
		else
			-- Estocada: echa atrás el taladro girando la cintura y se agacha.
			lean, twist, armZ, crouch, stance, fistPitch, jitter = 0.18, 0.42, size * 0.22, 0.06, 0.25, 0.3, 0.02
		end
	elseif state == "Strike" then
		jawGoal = 0.55
		if attack == "Slam" or attack == "Nova" then
			lean, armZ, armPitch, fistPitch, crouch = -0.5, -size * 0.1, -0.7, -0.6, 0.14
		elseif attack == "Charge" then
			lean, armZ, crouch = -0.6, -size * 0.3, 0.05
		elseif attack == "Spin" then
			armZ, crouch, spinning = -size * 0.3, 0.05, true
		elseif attack == "Burrow" then
			lean, armPitch, crouch = 0.3, 1.4, -0.1 -- sale con el taladro hacia arriba
		elseif attack == "Shot" or attack == "Volley" then
			lean, twist, fistPitch, stance = 0.22, 0.15, 0.5, 0.25 -- retroceso
		else
			lean, twist, armZ, crouch, stance, fistPitch = -0.42, -0.45, -size * 0.4, 0.04, 0.35, -0.2
		end
	elseif state == "Roar" then
		lean, armPitch, fistPitch, stance, jitter, jawGoal = 0.4, 1.3, 1.3, 0.3, 0.07, 0.7
	elseif state == "Launched" then
		-- Por los aires: patalea y da vueltas hacia atrás.
		lean, armPitch, fistPitch, jitter, jawGoal = 1.2 + math.sin(now * 9) * 0.5, 0.8, 0.9, 0.03, 0.6
	elseif state == "Recover" then
		-- Recupera el aliento, encorvado.
		lean, armZ, crouch, fistPitch = -0.2, -size * 0.08, 0.05, -0.15
		breathRate, breathSize = 7, 0.05
	elseif state == "Stagger" then
		lean, fistPitch, jitter, jawGoal = 0.25, -0.3, 0.05, 0.3
		twist = math.sin(now * 6) * 0.25
		roll = math.sin(now * 4.5) * 0.12
	elseif state == "Clash" then
		lean, armZ, stance, crouch, jitter = -0.25, -size * 0.15, 0.35, 0.06, 0.06
	elseif state == "Rising" then
		armPitch, fistPitch, jitter = 1.2, 0.8, 0.08 -- sale de la tierra con el taladro por delante
	elseif state == "Dying" then
		jitter = 0.08
	end

	-- Parado: desplaza el peso, mira alrededor y, de vez en cuando, hace su gesto.
	local calm = state == "Chase" or state == "" or state == nil
	local fidget = 0
	if calm and speed < size * 0.4 then
		if now > view.fidgetAt + view.fidgetLen then
			view.fidgetAt = now + 2 + math.random() * 4
			view.fidgetLen = gait.time * (0.85 + math.random() * 0.3)
		end
		if now >= view.fidgetAt then
			fidget = math.sin(math.pi * (now - view.fidgetAt) / view.fidgetLen)
		end
		roll += math.sin(now * 0.8 + view.seed) * 0.03
		twist += math.sin(now * 0.5 + view.seed * 2) * 0.07
	elseif view.fidgetAt < now + 1 then
		view.fidgetAt = now + 1.5 + math.random() * 2
	end
	local hop = 0
	local revving = false
	if fidget > 0 then
		local kindOfFidget = gait.fidget
		if kindOfFidget == "rev" then
			-- Levanta el taladro y lo acelera, mirándolo.
			armPitch += 0.55 * fidget
			twist += 0.18 * fidget
			revving = true
		elseif kindOfFidget == "twitch" then
			-- Saltitos nerviosos mirando a los lados.
			hop = math.abs(math.sin(now * 10)) * 0.03 * size * fidget
			twist += math.sin(now * 5) * 0.18 * fidget
		elseif kindOfFidget == "paw" then
			-- Resopla y escarba con una pata.
			lean -= 0.15 * fidget
			legExtra = math.sin(now * 10) * 0.6 * fidget
			jawGoal = 0.25 * fidget
		elseif kindOfFidget == "scan" then
			-- Barre el horizonte con el visor.
			twist += math.sin((now - view.fidgetAt) / view.fidgetLen * math.pi * 2) * 0.6
			fistPitch += 0.2 * fidget
		elseif kindOfFidget == "pound" then
			-- Se golpea el pecho.
			fistPitch += (0.9 + math.sin(now * 16) * 0.35) * fidget
			armPitch += (0.7 - math.sin(now * 16) * 0.3) * fidget
			lean += 0.15 * fidget
			jawGoal = 0.5 * fidget
		elseif kindOfFidget == "sniff" then
			-- Olfatea el suelo.
			lean += (-0.28 + math.sin(now * 12) * 0.05) * fidget
			jawGoal = (0.15 + math.sin(now * 18) * 0.1) * fidget
		else
			-- Golpea el escudo y saluda.
			fistPitch += (0.5 + math.sin(now * 10) * 0.12) * fidget
			twist -= 0.12 * fidget
		end
	end

	-- Andar: el ciclo avanza con la distancia recorrida.
	local walk = math.clamp(speed / (size * 1.2), 0, 1.6)
	if state == "Launched" then
		walk, speed = 2, size * 4
		view.forward = speed
	end
	local direction = view.forward < -size * 0.2 and -1 or 1
	-- Como mucho 2,6 ciclos por segundo: los pequeños y rápidos no patalean a lo loco.
	local cycles = math.min(speed / (size * gait.stride), 2.6)
	view.phase += direction * cycles * dt * math.pi * 2
	local wave = math.sin(view.phase)
	local swing = wave * walk
	lean += gait.lean * math.min(walk, 1)
	roll += wave * gait.roll * math.min(walk, 1) + math.clamp(view.sideways / (size * 3), -1, 1) * 0.12
	local bob = (math.abs(math.cos(view.phase)) - 0.5) * gait.bob * size * math.min(walk, 1)

	-- Preparación, tensión final y salida. La alerta visual dura lo mismo que la ventana del servidor.
	local age=math.max(0,now-view.stateStart)
	if state=="Windup" then
		local t=math.clamp(age/view.windup,0,1)
		local draw=.61+.39*(1-(1-t)^2)
		local brace=math.sin(math.pi*t)
		armPitch*=draw
		fistPitch*=draw
		twist=twist*draw+brace*.078
		armZ=armZ*draw+size*.044*brace
		crouch+=.055*brace
		roll+=.064*brace
		jawGoal*=draw
		jitter*=t*t*.7
	elseif state=="Strike" then
		local springback=math.sin(math.min(1,age/.23)*math.pi)
		armZ-=springback*size*.049
		roll-=springback*.11
	elseif state=="Recover" then
		local rebound=math.sin(age*15)*math.exp(-age*4)
		armPitch+=.34*rebound
		lean+=.112*rebound
	end
	local reduced=player:GetAttribute("ReducedMotion") or game:GetService("GuiService").ReducedMotionEnabled
	if reduced then jitter=0 end
	-- Muelles: el golpe sale seco y rebota; lo demás, con calma.
	local stiff, damp = 140, 15
	if state == "Strike" then
		stiff, damp = 520, 26
	end
	lean = spring(view, "lean", lean, stiff, damp, dt)
	armZ = spring(view, "armZ", armZ, stiff, damp, dt)
	armPitch = spring(view, "armPitch", armPitch, stiff, damp, dt)
	twist = spring(view, "twist", twist, stiff, damp, dt)
	crouch = spring(view, "crouch", crouch, stiff, damp, dt)
	fistPitch = spring(view, "fistPitch", fistPitch, stiff, damp, dt)
	stance = spring(view, "stance", stance, stiff, damp, dt)
	roll = spring(view, "roll", roll, 90, 14, dt)
	view.squash *= math.max(1 - dt * 9, 0)
	view.jawOpen += (jawGoal - view.jawOpen) * math.min(dt * 14, 1)
	if spinning then
		view.yaw += dt * 22 -- giro de taladro: todo el cuerpo da vueltas
	else
		view.yaw = 0
	end
	if revving and view.motor then
		view.angle += dt * 30
	end

	local shake = jitter > 0 and Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * jitter * size or Vector3.zero
	local breathe = math.sin(now * breathRate + view.seed) * breathSize * size
	local armBreathe = math.sin(now * breathRate + view.seed - 0.7) * breathSize * size

	-- Todo el modelo: suavizado respecto al Root y giro del ataque en remolino.
	local whole = rootCFrame:ToObjectSpace(view.smooth) * CFrame.Angles(0, view.yaw, 0)
	local bodyMove = CFrame.new(shake + Vector3.new(0, breathe + bob + hop - (crouch + view.squash * 0.08) * size, 0))
		* CFrame.Angles(lean + view.squash * 0.3, twist, roll)
	local onBody = whole -- lo que va montado en el cuerpo se mueve con él
	local body = view.body
	if body then
		local c0 = body.C0
		body.Transform = c0:Inverse() * whole * c0 * bodyMove
		onBody = whole * c0 * bodyMove * c0:Inverse()
	end
	local extra=view.secondary
	if extra and extra.Parent then
		local flutter=math.sin(now*(if view.kind=="Swarm" then 9 else 4.8)+view.seed)
		local drag=math.clamp(lean*.53+speed*.013,-.27,.46)
		local angle=if reduced then 0 else drag+flutter*(.076+math.min(.068,speed*.004))
		extra.Transform=CFrame.Angles(angle,0,-roll*.44)
	end
	local jaw = view.jaw
	if jaw then
		local c0 = jaw.C0
		jaw.Transform = c0:Inverse() * onBody * c0 * CFrame.Angles(-view.jawOpen, 0, 0)
	end
	local armJoint = view.armJoint
	if armJoint then
		local c0 = armJoint.C0
		armJoint.Transform = c0:Inverse() * onBody * c0 * CFrame.new(shake * 0.5 + Vector3.new(0, armBreathe - breathe, armZ))
			* CFrame.Angles(armPitch - swing * gait.arm, 0, 0)
	end
	local fist = view.fist
	if fist then
		local c0 = fist.C0
		fist.Transform = c0:Inverse() * onBody * c0 * CFrame.new(0, armBreathe - breathe, 0)
			* CFrame.Angles(fistPitch + swing * gait.arm, 0, 0)
	end
	-- Patas: zancada, pie que se levanta al avanzar y postura abierta al atacar.
	local lift = gait.bob * size * 1.2 * math.min(walk, 1)
	local legL = view.legL
	if legL then
		local c0 = legL.C0
		legL.Transform = c0:Inverse() * whole * c0 * CFrame.new(0, math.max(math.cos(view.phase), 0) * lift, 0)
			* CFrame.Angles(swing * gait.swing + stance, 0, 0)
	end
	local legR = view.legR
	if legR then
		local c0 = legR.C0
		legR.Transform = c0:Inverse() * whole * c0 * CFrame.new(0, math.max(-math.cos(view.phase), 0) * lift, 0)
			* CFrame.Angles(-swing * gait.swing - stance + legExtra, 0, 0)
	end
end

local sightParams = RaycastParams.new()
sightParams.FilterType = Enum.RaycastFilterType.Exclude
sightParams.IgnoreWater = true

-- Enciende solo los carteles cercanos (los jefes, el doble de lejos) y a la vista.
local function refreshPlates()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local origin = camera.CFrame.Position
	local near = {}
	-- Para la línea de visión solo cuentan el mapa y el terreno.
	local ignore = { workspace:FindFirstChild("CombatEnemies"), player.Character, workspace:FindFirstChild("Mechas") }
	local list = {}
	for _, item in ignore do
		if item then
			table.insert(list, item)
		end
	end
	sightParams.FilterDescendantsInstances = list
	for model, view in views do
		local billboard = view.billboard
		if billboard and model.Parent then
			local distance = (view.root.Position - origin).Magnitude
			local limit = (view.ratio < 1 and PLATE_FAR or PLATE_NEAR) * (model:GetAttribute("Boss") and 2 or 1)
			if distance <= limit and view.state ~= "Dying" then
				table.insert(near, { view = view, distance = model:GetAttribute("Boss") and 0 or distance })
			elseif billboard.Enabled then
				billboard.Enabled = false
			end
		end
	end
	table.sort(near, function(a, b)
		return a.distance < b.distance
	end)
	for index, entry in near do
		local show = index <= PLATE_MAX
		if show then
			local billboard = entry.view.billboard
			local target = entry.view.root.Position + billboard.StudsOffset
			local hit = workspace:Raycast(origin, target - origin, sightParams)
			show = hit == nil
		end
		if entry.view.billboard.Enabled ~= show then
			entry.view.billboard.Enabled = show
		end
	end
end

function EnemyView.start(remotes)
	CollectionService:GetInstanceAddedSignal(ENEMY_TAG):Connect(function(model)
		task.spawn(attach, model)
	end)
	CollectionService:GetInstanceRemovedSignal(ENEMY_TAG):Connect(detach)
	for _, model in CollectionService:GetTagged(ENEMY_TAG) do
		task.spawn(attach, model)
	end
	player:GetAttributeChangedSignal("CombatLevel"):Connect(function()
		for model, view in views do
			refreshLabel(model, view)
		end
	end)
	remotes.Hit.OnClientEvent:Connect(onHit)
	task.spawn(function()
		while true do
			refreshPlates()
			task.wait(0.25)
		end
	end)

	-- La broca gira siempre; más rápido cuando carga, golpea o choca.
	RunService.RenderStepped:Connect(function(dt)
		for model, view in views do
			if not model.Parent then
				views[model] = nil
				continue
			end
			local now = os.clock()
			if now < view.freezeUntil then
				continue
			end
			local state = view.state
			local motor = view.motor
			if motor and motor:IsA("Motor6D") then
				local fast = state == "Windup" or state == "Strike" or state == "Clash"
				local rev=if state=="Windup" then 15+34*math.min(1,(now-view.stateStart)/view.windup)^2 elseif fast then 52 else 10
				view.angle += dt * rev
				motor.Transform = CFrame.Angles(0, 0, view.angle)
			end

			animate(view, dt, now)
		end
	end)
end

-- Enemigo más cercano al jugador (o nil) y su distancia.
function EnemyView.nearest(position: Vector3): (Model?, number)
	local best, bestDistance = nil, math.huge
	for model, view in views do
		if view.state ~= "Dying" and model.Parent then
			local distance = (view.root.Position - position).Magnitude
			if distance < bestDistance then
				best, bestDistance = model, distance
			end
		end
	end
	return best, bestDistance
end

return EnemyView
