-- Con el taladro en la mano, mantén pulsado (ratón o dedo) sobre una roca.
-- El cliente solo pide golpes; el servidor decide el daño.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local DrillController = {}

local holding = false
local pointer = Vector2.zero
local hitsPerSecond = 3
local lastHit = 0

local function equippedDrill()
	local character = player.Character
	local tool = character and character:FindFirstChildOfClass("Tool")
	return tool and tool:GetAttribute("DrillId") and tool
end

local function rockUnderPointer()
	local camera = workspace.CurrentCamera
	-- input.Position no cuenta la barra superior de Roblox: hay que usar ScreenPointToRay.
	local ray = camera:ScreenPointToRay(pointer.X, pointer.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = CollectionService:GetTagged("Rock")
	local result = workspace:Raycast(ray.Origin, ray.Direction * 250, params)
	local hit = result and result.Instance
	while hit and not hit:HasTag("Rock") do
		hit = hit.Parent
		if hit == workspace then
			return nil
		end
	end
	return hit
end

local function punch(rock, tool)
	local original = rock:GetAttribute("BaseSize") or rock.Size
	rock:SetAttribute("BaseSize", original)
	rock.Size = original * 0.93
	TweenService:Create(rock, TweenInfo.new(0.12, Enum.EasingStyle.Back), { Size = original }):Play()
	-- Pequeño retroceso del taladro.
	local handle = tool:FindFirstChild("Handle")
	if handle then
		local spark = Instance.new("Sparkles")
		spark.SparkleColor = Color3.fromRGB(255, 230, 120)
		spark.Parent = handle
		task.delay(0.15, function()
			spark:Destroy()
		end)
	end
end

local function burst(position, color)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.Transparency = 1
	part.Position = position
	part.Parent = workspace
	local emitter = Instance.new("ParticleEmitter")
	emitter.Color = ColorSequence.new(color)
	emitter.Size = NumberSequence.new(0.8, 0)
	emitter.Speed = NumberRange.new(15, 30)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Lifetime = NumberRange.new(0.4, 0.8)
	emitter.Acceleration = Vector3.new(0, -40, 0)
	emitter.Parent = part
	emitter:Emit(35)
	task.delay(1.5, function()
		part:Destroy()
	end)
end

function DrillController.setHitsPerSecond(value)
	hitsPerSecond = value
end

function DrillController.start()
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			holding = true
			pointer = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			pointer = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			holding = false
		end
	end)

	RunService.RenderStepped:Connect(function()
		if not holding then
			return
		end
		local now = os.clock()
		if now - lastHit < 1 / hitsPerSecond then
			return
		end
		local tool = equippedDrill()
		local rock = tool and rockUnderPointer()
		if rock then
			lastHit = now
			punch(rock, tool)
			remotes.Drill:FireServer(rock)
		end
	end)

	remotes.RockBroken.OnClientEvent:Connect(burst)
end

return DrillController
