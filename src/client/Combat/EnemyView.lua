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
	billboard.StudsOffset = Vector3.new(0, size * 0.65 + 2.6, 0)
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
		legL = joint("LegLJoint"),
		legR = joint("LegRJoint"),
		armJoint = joint("ArmJoint"),
		fist = joint("FistJoint"),
		phase = math.random() * 6,
		lean = 0,
		armZ = 0,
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
			-- Aviso: brilla en rojo mientras carga el golpe.
			highlight.FillTransparency = 1
			highlight.OutlineTransparency = 0.2
			highlight.FillColor = Color3.fromRGB(255, 60, 60)
			VFX.tween(highlight, Combat.WINDUP_TIME, { FillTransparency = 0.35 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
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
end

local function detach(model: Instance)
	views[model] = nil
end

-- Golpe normal de un jugador a un enemigo.
local function onHit(model: Model, damage: number, who: Player, step: number?)
	local heavy = step == 3
	if typeof(model) ~= "Instance" then
		return
	end
	local view = views[model]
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
			local jitter = 0
			if state == "Chase" then
				leanGoal, walkGoal = -0.12, 1
			elseif state == "Windup" then
				leanGoal, armGoal, jitter = 0.3, size * 0.22, 0.03
			elseif state == "Strike" then
				leanGoal, armGoal = -0.42, -size * 0.4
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
			view.walk += (walkGoal - view.walk) * math.min(dt * 8, 1)
			view.squash *= math.max(1 - dt * 9, 0)
			view.phase += dt * 9

			local swing = math.sin(view.phase) * view.walk
			local shake = jitter > 0 and Vector3.new(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * 2 * jitter * size or Vector3.zero
			local breathe = math.sin(now * 2.5 + view.angle * 0.01) * 0.03 * size
			if view.body then
				view.body.Transform = CFrame.new(shake + Vector3.new(0, breathe - view.squash * size * 0.08, 0))
					* CFrame.Angles(view.lean + view.squash * 0.3, 0, swing * 0.07)
			end
			if view.legL then
				view.legL.Transform = CFrame.Angles(swing * 0.75, 0, 0)
			end
			if view.legR then
				view.legR.Transform = CFrame.Angles(-swing * 0.75, 0, 0)
			end
			if view.armJoint then
				view.armJoint.Transform = CFrame.new(shake * 1.5 + Vector3.new(0, breathe, view.armZ))
					* CFrame.Angles(view.lean * 0.5 - swing * 0.2, 0, 0)
			end
			if view.fist then
				view.fist.Transform = CFrame.new(0, breathe, 0) * CFrame.Angles(swing * 0.5 + view.lean, 0, 0)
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
