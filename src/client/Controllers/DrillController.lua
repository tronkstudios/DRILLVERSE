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
	local weak = hit ~= nil and hit.Name == "Weak" -- cubo brillante de la Cueva de Cristal
	while hit and not hit:HasTag("Rock") do
		hit = hit.Parent
		if hit == workspace then
			return nil
		end
	end
	return hit, weak
end

local function cube(position, size, color, velocity, life)
	local part = Instance.new("Part")
	part.Size = Vector3.one * size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Position = position
	part.AssemblyLinearVelocity = velocity
	part.AssemblyAngularVelocity = Vector3.new(math.random(-12, 12), math.random(-12, 12), math.random(-12, 12))
	part.Parent = workspace
	TweenService:Create(part, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Size = Vector3.one * 0.05 }):Play()
	task.delay(life, part.Destroy, part)
end

-- Cada golpe saca unos cubitos del color del mineral.
local function punch(rock)
	local color = rock:GetAttribute("OreColor") or rock.Color
	local top = rock.Position + Vector3.new(0, rock.Size.Y / 2, 0)
	for _ = 1, 3 do
		cube(top, 0.35, color, Vector3.new(math.random(-12, 12), math.random(14, 26), math.random(-12, 12)), 0.4)
	end
end

-- Al romperse, la roca salta en cubos.
local function burst(position, color)
	for i = 1, 10 do
		local offset = Vector3.new(math.random() - 0.5, math.random() * 0.5, math.random() - 0.5) * 3
		local tone = i % 3 == 0 and Color3.fromRGB(150, 150, 160) or color
		cube(position + offset, 0.5 + math.random() * 0.8, tone, Vector3.new(math.random(-22, 22), math.random(20, 42), math.random(-22, 22)), 0.7)
	end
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
		if not equippedDrill() then
			return
		end
		local rock, weak = rockUnderPointer()
		if rock then
			lastHit = now
			punch(rock)
			remotes.Drill:FireServer(rock, weak)
		end
	end)

	remotes.RockBroken.OnClientEvent:Connect(burst)
end

return DrillController
