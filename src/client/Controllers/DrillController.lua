-- Con un taladro en la mano, mantén pulsado (ratón o dedo) sobre una roca.
-- Con el pico hay que pulsar una vez por cada golpe.
-- El cliente solo pide golpes; el servidor decide el daño.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local DrillAnimator = require(script.Parent.DrillAnimator)
local SoundController = require(script.Parent.SoundController)
local FloatingNumbers = require(script.Parent.FloatingNumbers)
local RockWearController = require(script.Parent.RockWearController)

local APPROACH_RANGE = 45 -- studs: si pulsas una roca más lejana, el personaje no va solo hasta ella

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local DrillController = {}

local holding = false
local pointer = Vector2.zero
local hitsPerSecond = 3
local lastHit = 0
local lastRockPosition = nil -- última roca que has golpeado tú (para saber si la rotura es tuya)
local lastRockName = nil -- su mineral, para el "+1 Oro" al romperla
local clickQueued = false -- pico: hay un clic pendiente de convertirse en golpe
local clickTime = 0
local CLICK_MEMORY = 3 -- s que se recuerda un clic mientras el personaje se acerca a la roca
local approaching = false -- el personaje está caminando solo hacia la roca pulsada
local standPoint = Vector3.zero -- hasta dónde tiene que acercarse

local function humanoidAndRoot()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root then
		return humanoid, root
	end
	return nil, nil
end

local function stopApproach()
	if approaching then
		approaching = false
		DrillAnimator.aim(nil)
	end
end

-- Anda hacia la roca. Va después del mando del jugador en cada fotograma: si no, el mando, que
-- está parado, cancelaría el paso. Si el jugador se mueve por su cuenta, manda él.
local function approachStep()
	local humanoid, root = humanoidAndRoot()
	if not approaching or not humanoid or humanoid.MoveDirection.Magnitude > 0.1 then
		return
	end
	local way = (standPoint - root.Position) * Vector3.new(1, 0, 1)
	if way.Magnitude > 0.2 then
		humanoid:Move(way.Unit)
	end
end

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
	return hit, weak, result and result.Position
end

-- Punto de la roca que toca la herramienta: la cara que mira al personaje a la altura pulsada
-- o, si ahí no llega (las rocas anchas no dejan acercarse más), un poco más abajo.
local function touchPoint(rock, root, position, reach)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { rock }
	local ground = rock.Position.Y - rock.Size.Y / 2
	local point = position
	for _, part in { 1, 0.65, 0.35 } do
		local goal = Vector3.new(position.X, ground + (position.Y - ground) * part, position.Z)
		local from = Vector3.new(root.Position.X, goal.Y, root.Position.Z)
		local result = workspace:Raycast(from, (goal - from) * 1.2, params)
		point = result and result.Position or goal
		if (point - from).Magnitude <= reach then
			break
		end
	end
	return point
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
			clickQueued = true
			clickTime = os.clock()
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

	DrillAnimator.start()
	RunService:BindToRenderStep("DrillApproach", Enum.RenderPriority.Character.Value, approachStep)
	FloatingNumbers.start()

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		-- "Perforando" = se mantiene pulsado y el último golpe es reciente (giro de la broca y motor).
		local drilling = holding and now - lastHit < 1 / hitsPerSecond + 0.2
		DrillAnimator.setDrilling(drilling, hitsPerSecond)
		SoundController.setDrilling(drilling, hitsPerSecond)
		local tool = equippedDrill()
		-- El pico (taladro 1) da un golpe por clic; los taladros pican mientras mantienes pulsado.
		local isPick = tool ~= nil and tool:GetAttribute("DrillId") == 1
		local wants = if isPick then clickQueued and now - clickTime < CLICK_MEMORY else holding
		if not tool or not wants then
			clickQueued = clickQueued and isPick and wants
			stopApproach()
			return
		end
		local rock, weak, position = rockUnderPointer()
		local humanoid, root = humanoidAndRoot()
		if not rock or not position or not humanoid or not root then
			stopApproach()
			return
		end
		-- La roca se va rompiendo desde arriba: se apunta a lo que queda de ella, no al aire.
		local top = RockWearController.topY(rock)
		if position.Y > top - 0.15 then
			position = Vector3.new(position.X, top - 0.15, position.Z)
		end
		-- Si la roca queda fuera del alcance del brazo, el personaje se acerca solo y no se golpea
		-- hasta que la punta llega: así nunca se taladra el aire.
		local reach = DrillAnimator.reach()
		position = touchPoint(rock, root, position, reach)
		local flat = Vector3.new(position.X - root.Position.X, 0, position.Z - root.Position.Z)
		if flat.Magnitude > reach then
			if flat.Magnitude > APPROACH_RANGE then
				stopApproach()
				return
			end
			approaching = true
			DrillAnimator.aim(position)
			standPoint = position - flat.Unit * reach * 0.8
			return
		end
		approaching = false
		if now - lastHit < 1 / hitsPerSecond then
			return
		end
		lastHit = now
		clickQueued = false
		lastRockPosition = rock.Position
		lastRockName = rock:GetAttribute("RockId")
		FloatingNumbers.myHit(rock)
		-- Animación y efectos; el sonido suena en el momento del impacto (con el pico llega un poco después).
		DrillAnimator.hit(rock, position, function()
			SoundController.hit(rock, position)
		end)
		remotes.Drill:FireServer(rock, weak)
	end)

	remotes.RockBroken.OnClientEvent:Connect(function(position, color)
		local mine = lastRockPosition ~= nil and os.clock() - lastHit < 1.5 and (lastRockPosition - position).Magnitude < 1
		DrillAnimator.rockBroken(position, color, mine)
		if mine and typeof(lastRockName) == "string" then
			FloatingNumbers.gain(position, lastRockName, color)
		end
		SoundController.rockBroken(position, color)
	end)
end

return DrillController
