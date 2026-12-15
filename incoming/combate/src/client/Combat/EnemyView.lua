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

local function refreshLabel(model: Model, view)
	local level = model:GetAttribute("Level") or 1
	local color = CombatFormulas.threatColor(myLevel(), level)
	local skull = CombatFormulas.clashMode(myLevel(), level) == "crushed" and "☠ " or ""
	view.level.Text = skull .. "Nv. " .. level
	view.level.TextColor3 = color
	local hp = model:GetAttribute("HP") or 0
	local maxHp = math.max(model:GetAttribute("MaxHP") or 1, 1)
	view.fill.Size = UDim2.fromScale(math.clamp(hp / maxHp, 0, 1), 1)
	view.fill.BackgroundColor3 = color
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

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "EnemyInfo"
	billboard.Size = UDim2.fromOffset(190, 78)
	-- Height = altura total del modelo; el cartel va justo por encima.
	local height = model:GetAttribute("Height") or size * 1.6
	billboard.StudsOffset = Vector3.new(0, math.max(size * 0.8 + 2.6, height - size * 0.8 + 1.8), 0)
	billboard.LightInfluence = 0
	billboard.MaxDistance = 140
	billboard.Parent = root
	local level = text(billboard, UDim2.fromScale(1, 0.48), UDim2.fromScale(0, 0), "")
	local name = text(billboard, UDim2.fromScale(1, 0.26), UDim2.fromScale(0, 0.48), model:GetAttribute("EnemyName") or "Enemigo")
	if model:GetAttribute("Elite") then
		name.TextColor3 = Color3.fromRGB(255, 205, 60)
	end
	local bar = Instance.new("Frame")
	bar.Size = UDim2.fromScale(0.8, 0.14)
	bar.Position = UDim2.fromScale(0.1, 0.8)
	bar.BackgroundColor3 = Color3.fromRGB(30, 20, 40)
	bar.BorderSizePixel = 0
	bar.Parent = billboard
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BorderSizePixel = 0
	fill.Parent = bar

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
		lean = 0,
		armZ = 0,
		armPitch = 0,
		yaw = 0,
		attack = "Thrust",
		walk = 0,
		squash = 0,
		freezeUntil = 0,
		angle = math.random() * 6,
		level = level,
		fill = fill,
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
		local label = flag == "immune" and "INMUNE" or ("🛡 -" .. NumberFormat(damage))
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
		VFX.damageNumber(position + Vector3.new(0, 2, 0), (heavy and "💥 -" or "-") .. NumberFormat(damage), heavy and Color3.fromRGB(255, 205, 60) or Color3.fromRGB(255, 230, 255))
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
				view.angle += dt * (fast and 42 or 12)
				motor.Transform = CFrame.Angles(0, 0, view.angle)
			end

			-- Animación por articulaciones: objetivos según el estado, suavizados.
			local size = view.size
			local leanGoal, armGoal, walkGoal = 0, 0, 0
			local pitchGoal, spinning = 0, false
			local jitter = 0
			local attack = view.attack
			if state == "Chase" then
				leanGoal, walkGoal = -0.12, 1
			elseif state == "Windup" then
				leanGoal, armGoal, jitter = 0.3, size * 0.22, 0.03
				if attack == "Slam" or attack == "Nova" then
					leanGoal, armGoal, pitchGoal = 0.35, 0, 1.5 -- levanta el taladro por encima de la cabeza
				elseif attack == "Charge" then
					leanGoal, walkGoal, jitter = -0.3, 1.4, 0.02 -- escarba el suelo como un toro
				elseif attack == "Spin" then
					leanGoal, armGoal, pitchGoal = 0.1, -size * 0.2, 0.2
				elseif attack == "Burrow" then
					leanGoal, pitchGoal, jitter = -0.5, -0.9, 0.06 -- taladra hacia abajo
				elseif attack == "Shot" or attack == "Volley" then
					leanGoal, armGoal, jitter = 0.1, size * 0.3, 0.04
				end
			elseif state == "Strike" then
				leanGoal, armGoal = -0.42, -size * 0.4
				if attack == "Slam" or attack == "Nova" then
					leanGoal, armGoal, pitchGoal = -0.5, -size * 0.1, -0.7
				elseif attack == "Charge" then
					leanGoal, armGoal, walkGoal = -0.6, -size * 0.3, 2
				elseif attack == "Spin" then
					leanGoal, armGoal, spinning = 0, -size * 0.3, true
				elseif attack == "Burrow" then
					leanGoal, armGoal, pitchGoal = 0.3, 0, 1.4 -- sale con el taladro hacia arriba
				elseif attack == "Shot" or attack == "Volley" then
					leanGoal, armGoal = 0.25, size * 0.15 -- retroceso
				end
			elseif state == "Roar" then
				leanGoal, pitchGoal, jitter = 0.4, 1.3, 0.07
			elseif state == "Launched" then
				-- Por los aires: patalea y da vueltas hacia atrás.
				leanGoal, walkGoal, pitchGoal, jitter = 1.2 + math.sin(now * 9) * 0.5, 2, 0.8, 0.03
			elseif state == "Recover" then
				leanGoal, armGoal = -0.2 + math.sin(now * 5) * 0.05, -size * 0.08
			elseif state == "Stagger" then
				leanGoal, jitter = 0.25, 0.05
			elseif state == "Clash" then
				leanGoal, armGoal, jitter = -0.25, -size * 0.15, 0.06
			elseif state == "Rising" or state == "Dying" then
				jitter = 0.08
			end
			local quick = math.min(dt * (state == "Strike" and 30 or 12), 1)
			view.lean += (leanGoal - view.lean) * quick
			view.armZ += (armGoal - view.armZ) * quick
			view.armPitch += (pitchGoal - view.armPitch) * quick
			-- Giro de taladro: todo el cuerpo da vueltas sobre sí mismo.
			if spinning then
				view.yaw += dt * 22
			elseif view.yaw ~= 0 then
				view.yaw = 0
			end
			local yaw = view.yaw
			local function around(x: number, z: number): CFrame
				-- Gira una articulación alrededor del eje vertical del cuerpo.
				return yaw == 0 and CFrame.identity or CFrame.new(-x, 0, -z) * CFrame.Angles(0, yaw, 0) * CFrame.new(x, 0, z)
			end
			view.walk += (walkGoal - view.walk) * math.min(dt * 8, 1)
			view.squash *= math.max(1 - dt * 9, 0)
			view.phase += dt * 9

			local swing = math.sin(view.phase) * view.walk
			local shake = jitter > 0 and Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * jitter * size or Vector3.zero
			local breathe = math.sin(now * 2.5 + view.angle * 0.01) * 0.03 * size
			if view.body then
				view.body.Transform = CFrame.Angles(0, yaw, 0) * CFrame.new(shake + Vector3.new(0, breathe - view.squash * size * 0.08, 0))
					* CFrame.Angles(view.lean + view.squash * 0.3, 0, swing * 0.07)
			end
			if view.jaw then
				-- La mandíbula se abre al cargar, al golpear y al rugir; si no, respira.
				local open = (state == "Roar" and 0.7 or state == "Windup" and 0.4 or state == "Strike" and 0.55
					or state == "Launched" and 0.6 or state == "Stagger" and 0.3 or 0.04 + math.sin(now * 2.5) * 0.03)
				view.jawOpen += (open - view.jawOpen) * math.min(dt * 14, 1)
				view.jaw.Transform = CFrame.Angles(0, yaw, 0) * CFrame.new(shake) * CFrame.Angles(-view.jawOpen, 0, 0)
			end
			if view.legL then
				view.legL.Transform = around(-size * 0.26, 0) * CFrame.Angles(swing * 0.75, 0, 0)
			end
			if view.legR then
				view.legR.Transform = around(size * 0.26, 0) * CFrame.Angles(-swing * 0.75, 0, 0)
			end
			if view.armJoint then
				view.armJoint.Transform = around(-size * 0.65, size * 0.1) * CFrame.new(shake * 1.5 + Vector3.new(0, breathe, view.armZ))
					* CFrame.Angles(view.lean * 0.5 - swing * 0.2 + view.armPitch, 0, 0)
			end
			if view.fist then
				view.fist.Transform = around(size * 0.61, size * 0.1) * CFrame.new(0, breathe, 0) * CFrame.Angles(swing * 0.5 + view.lean, 0, 0)
			end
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
