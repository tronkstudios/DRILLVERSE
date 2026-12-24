-- Da vida a los personajes de misión (los construye QuestNpcs en el servidor).
-- Todo pasa solo en tu pantalla, moviendo los bloques de cada grupo del personaje:
--   * respiran y se balancean un poco;
--   * parpadean de vez en cuando;
--   * cuando te acercas se giran hacia ti dando pasitos y te siguen con la cabeza;
--   * los que saludan (pose "wave") agitan la mano al verte;
--   * mientras hablan asienten con la cabeza y gesticulan con el brazo.
-- NpcAnimator.talk(npcId, segundos) lo llama la caja de diálogo.
-- NpcAnimator.find(npcId) devuelve el modelo del personaje (para el retrato).
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local C, A = CFrame.new, CFrame.Angles
local RAD = math.rad

local NEAR = 22 -- a esta distancia te miran y saludan
local FAR = 110 -- más lejos no se anima nada
local MID = 45 -- entre MID y FAR se anima a menos fotogramas

local NpcAnimator = {}
local rigs = {}
local talking = {}

local function about(pivot, rotation)
	return pivot * rotation * pivot:Inverse()
end

local function setup(model)
	local root = model:GetAttribute("Root")
	if typeof(root) ~= "CFrame" or rigs[model] then
		return
	end
	local rig = {
		model = model, root = root, id = model:GetAttribute("NpcId"), pose = model:GetAttribute("Pose") or "rest",
		groups = {}, lids = {}, yaw = 0, step = 0, seed = math.random() * 100,
		nextBlink = os.clock() + 1 + math.random() * 3, blinkUntil = 0, accum = 0, count = 0,
	}
	for _, sub in model:GetChildren() do
		local pivot = sub:IsA("Model") and sub:GetAttribute("Pivot")
		if typeof(pivot) == "CFrame" and sub.Name ~= "Static" then
			local group = { parts = {}, rel = {}, pivot = pivot }
			for _, part in sub:GetDescendants() do
				if part:IsA("BasePart") then
					table.insert(group.parts, part)
					table.insert(group.rel, root:ToObjectSpace(part.CFrame))
					if part.Name == "Lid" then
						table.insert(rig.lids, part)
					end
					rig.count += 1
				end
			end
			rig.groups[sub.Name] = group
		end
	end
	if rig.count == 0 then
		-- Con streaming las piezas pueden llegar más tarde: se vuelve a intentar.
		task.delay(2, function()
			if model.Parent then
				setup(model)
			end
		end)
		return
	end
	rigs[model] = rig
end

function NpcAnimator.talk(npcId, seconds)
	talking[npcId] = os.clock() + (seconds or 3)
end

function NpcAnimator.stopTalking(npcId)
	talking[npcId] = nil
end

function NpcAnimator.find(npcId)
	for model, rig in rigs do
		if rig.id == npcId and model.Parent then
			return model, rig
		end
	end
	for _, model in CollectionService:GetTagged("QuestNpc") do
		if model:GetAttribute("NpcId") == npcId then
			return model
		end
	end
	return nil
end

local parts, frames = {}, {}

local function push(group, world)
	if not group then
		return
	end
	for i, part in group.parts do
		parts[#parts + 1] = part
		frames[#frames + 1] = world * group.rel[i]
	end
end

local function animate(rig, now, dt, target)
	local t = now + rig.seed
	local root = rig.root
	local isTalking = (talking[rig.id] or 0) > now

	-- Girarse hacia el jugador si está cerca (como mucho 75º), si no, volver a su sitio.
	local wantYaw, headYaw, near = 0, math.sin(t * 0.45) * RAD(14), false
	if target then
		local rel = root:PointToObjectSpace(target)
		local dist = Vector3.new(rel.X, 0, rel.Z).Magnitude
		if dist < NEAR then
			near = true
			local angle = math.atan2(-rel.X, -rel.Z) -- 0 = justo delante (-Z)
			wantYaw = math.clamp(angle, RAD(-75), RAD(75))
			headYaw = math.clamp(angle - wantYaw, RAD(-45), RAD(45))
		end
	end
	local before = rig.yaw
	rig.yaw += (wantYaw - rig.yaw) * math.min(1, dt * 3)
	local turnSpeed = math.abs(rig.yaw - before) / math.max(dt, 1e-3)
	if turnSpeed > 0.25 then
		rig.step += dt * 11
	else
		rig.step = 0
	end

	-- Parpadeo
	if now > rig.nextBlink then
		rig.blinkUntil = now + 0.12
		rig.nextBlink = now + 2.5 + math.random() * 3.5
		for _, lid in rig.lids do
			lid.Transparency = 0
		end
	elseif rig.blinkUntil > 0 and now > rig.blinkUntil then
		rig.blinkUntil = 0
		for _, lid in rig.lids do
			lid.Transparency = 1
		end
	end

	local base = root * A(0, rig.yaw, 0)
	local g = rig.groups
	local lift = rig.step > 0 and math.sin(rig.step) * 0.3 or 0
	push(g.LegL, base * C(0, math.max(0, lift), 0))
	push(g.LegR, base * C(0, math.max(0, -lift), 0))

	local breathe = math.sin(t * 2.2) * 0.05
	local hop = rig.step > 0 and math.abs(math.sin(rig.step)) * 0.08 or 0
	local torso = base * C(0, breathe + hop, 0) * about(g.Torso.pivot, A(0, 0, math.sin(t * 1.1) * RAD(1.5)))
	push(g.Torso, torso)

	local nod = isTalking and math.sin(t * 9) * RAD(6) or math.sin(t * 0.9) * RAD(2)
	push(g.Head, torso * about(g.Head.pivot, A(nod, headYaw, 0)))

	local sway = math.sin(t * 2.2 + 1) * RAD(3)
	local leftRx, leftRz = sway, 0
	if rig.pose == "wave" then
		leftRz = near and math.sin(t * 7) * RAD(16) or math.sin(t * 1.5) * RAD(4)
	end
	local rightRx = -sway
	if isTalking then
		rightRx += (math.sin(t * 3.3) * 0.5 + 0.5) * RAD(-22) -- gesto al hablar
		if rig.pose ~= "wave" and rig.pose ~= "hip" then
			leftRx += math.sin(t * 2.7 + 2) * RAD(10)
		end
	end
	if g.ArmL then
		push(g.ArmL, torso * about(g.ArmL.pivot, A(leftRx, 0, leftRz)))
	end
	if g.ArmR then
		push(g.ArmR, torso * about(g.ArmR.pivot, A(rightRx, 0, 0)))
	end
end

function NpcAnimator.start()
	for _, model in CollectionService:GetTagged("QuestNpc") do
		task.defer(setup, model)
	end
	CollectionService:GetInstanceAddedSignal("QuestNpc"):Connect(function(model)
		task.defer(setup, model)
	end)
	CollectionService:GetInstanceRemovedSignal("QuestNpc"):Connect(function(model)
		rigs[model] = nil
	end)

	RunService.Heartbeat:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if not camera then
			return
		end
		local eye = camera.CFrame.Position
		local character = player.Character
		local hrp = character and character:FindFirstChild("HumanoidRootPart")
		local target = hrp and hrp.Position or nil
		local now = os.clock()
		table.clear(parts)
		table.clear(frames)
		for model, rig in rigs do
			if not model.Parent then
				rigs[model] = nil
				continue
			end
			local distance = (rig.root.Position - eye).Magnitude
			if distance > FAR then
				continue
			end
			rig.accum += dt
			if distance > MID and rig.accum < 1 / 15 then
				continue
			end
			animate(rig, now, rig.accum, target)
			rig.accum = 0
		end
		if #parts > 0 then
			workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		end
	end)
end

return NpcAnimator
