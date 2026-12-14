-- Carretillas en pantalla: postura de empujar, rueda que gira y saltar para bajarse.
-- Quién la lleva lo decide el servidor (CartService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local ARMS = math.rad(34)  -- cuánto se estiran los brazos hacia las varas
local LEAN = math.rad(-7)  -- inclinación del tronco
local WHEEL_RADIUS = 1

local CartController = {}
local turns = setmetatable({}, { __mode = "k" }) -- [eje] = ángulo de la rueda

local function push(character, partName, jointName, rotation)
	local part = character:FindFirstChild(partName)
	local joint = part and part:FindFirstChild(jointName)
	if joint and (joint:IsA("AnimationConstraint") or joint:IsA("Motor6D")) then
		joint.Transform = rotation
	end
end

local function update(dt)
	for _, other in Players:GetPlayers() do
		local character = other.Character
		if character and character:GetAttribute("Riding") then
			push(character, "RightUpperArm", "RightShoulder", CFrame.Angles(ARMS, 0, 0))
			push(character, "LeftUpperArm", "LeftShoulder", CFrame.Angles(ARMS, 0, 0))
			push(character, "RightLowerArm", "RightElbow", CFrame.new())
			push(character, "LeftLowerArm", "LeftElbow", CFrame.new())
			push(character, "UpperTorso", "Waist", CFrame.Angles(LEAN, 0, 0))
			local pointer = character:FindFirstChild("Cart")
			local cart = pointer and pointer.Value
			local hub = cart and cart:FindFirstChild("Rueda")
			local axle = hub and hub:FindFirstChild("Eje")
			local root = character:FindFirstChild("HumanoidRootPart")
			if axle and root then
				local speed = root.AssemblyLinearVelocity:Dot(root.CFrame.LookVector)
				turns[axle] = ((turns[axle] or 0) - speed * dt / WHEEL_RADIUS) % (math.pi * 2)
				axle.C0 = CFrame.new(axle.C0.Position) * CFrame.Angles(turns[axle], 0, 0)
			end
		end
	end
end

function CartController.start()
	RunService.PreSimulation:Connect(update)
	UserInputService.JumpRequest:Connect(function()
		local character = player.Character
		if character and character:GetAttribute("Riding") then
			ReplicatedStorage.Remotes.Request:InvokeServer("LeaveCart")
		end
	end)
end

return CartController
