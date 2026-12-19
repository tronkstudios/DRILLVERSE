-- Con un taladro en la mano, mantén pulsado en cualquier punto de la pantalla (ratón, dedo o
-- gatillo del mando): la broca gira mientras pulses. Si el cursor está sobre una roca, va a por
-- ella; si no, taladra la roca que tengas delante al alcance del brazo.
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
local RockFeel = require(script.Parent.RockFeel)
local ComfortButton = require(script.Parent.ComfortButton)

local APPROACH_RANGE = 45 -- studs: si pulsas una roca más lejana, el personaje no va solo hasta ella
local FRONT_COS = math.cos(math.rad(30)) -- cono de 60° delante del personaje: solo se taladra lo que tiene delante
local TURN_COS = math.cos(math.rad(60)) -- más de lado que esto, ni se gira ni se taladra

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local DrillController = {}

local holding = false
local pointer = Vector2.zero
local hitsPerSecond = 3
local lastHit = 0
local lastRockPosition = nil -- última roca que has golpeado tú (para saber si la rotura es tuya)
local lastRockName = nil -- su mineral, para el "+1 Oro" al romperla
local lastRockMaterial = nil -- y de qué estaba hecha (chispas, fragmentos y sonido)
local bagFull = false -- mochila llena: las gemas no vuelan hacia ti, porque no te llevas nada
local lastFullAsk = -math.huge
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

-- Roca más cercana delante del personaje, al alcance de la herramienta (sin apuntar).
local function rockInFront(root, reach)
	local best, bestDistance = nil, math.huge
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	for _, rock in CollectionService:GetTagged("Rock") do
		if rock:IsA("BasePart") and rock:IsDescendantOf(workspace) then
			local flat = (rock.Position - root.Position) * Vector3.new(1, 0, 1)
			local gap = flat.Magnitude - math.max(rock.Size.X, rock.Size.Z) / 2
			if gap <= reach + 1.5 and gap < bestDistance and math.abs(rock.Position.Y - root.Position.Y) < 14 then
				if flat.Magnitude < 0.1 or look.Magnitude < 0.1 or flat.Unit:Dot(look.Unit) > TURN_COS then
					best, bestDistance = rock, gap
				end
			end
		end
	end
	if not best then
		return nil
	end
	local y = math.min(root.Position.Y, RockWearController.topY(best) - 0.4)
	return best, false, Vector3.new(best.Position.X, math.max(y, best.Position.Y - best.Size.Y / 2 + 0.6), best.Position.Z)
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

-- Al andar cambia la cámara aunque el dedo siga quieto. Durante la primera
-- cantera conserva el blanco elegido al pulsar. Arrastrar permite cambiar de roca.
local selectedRock, selectedPoint, pressedAt
local function releaseRock()
	selectedRock, selectedPoint, pressedAt = nil, nil, nil
end

local function aimedRock(root)
	if selectedRock then
		if not selectedRock:IsDescendantOf(workspace) or not selectedRock:HasTag("Rock")
			or not root or (root.Position - selectedRock.Position).Magnitude > APPROACH_RANGE
			or (pointer - pressedAt).Magnitude > 20 or not player:GetAttribute("GuiaNino") then
			releaseRock()
		else
			return selectedRock, false, selectedPoint
		end
	end
	local rock, weak, position = rockUnderPointer()
	if root and rock and position and rock:GetAttribute("Starter") and player:GetAttribute("GuiaNino")
		and (rock.Position - root.Position).Magnitude <= APPROACH_RANGE then
		selectedRock, selectedPoint, pressedAt = rock, position, pointer
	end
	return rock, weak, position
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

-- Solo suelta o mueve el taladro el control que inició el golpe. El segundo dedo
-- puede mover el joystick, saltar o tocar el HUD sin cambiar el objetivo.
local function bindControls()
	local types = Enum.UserInputType
	local source, finger
	local function reset()
		source, finger, holding = nil, nil, false
		releaseRock()
		stopApproach()
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or holding then
			return
		end
		if input.KeyCode == Enum.KeyCode.ButtonR2 then
			source = input.UserInputType
			pointer = workspace.CurrentCamera.ViewportSize / 2
		elseif input.UserInputType == types.MouseButton1 or input.UserInputType == types.Touch then
			source = input.UserInputType
			finger = if source == types.Touch then input else nil
			pointer = Vector2.new(input.Position.X, input.Position.Y)
		else
			return
		end
		holding = true
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input == finger or (source == types.MouseButton1 and input.UserInputType == types.MouseMovement) then
			pointer = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == finger or (source == input.UserInputType and
			(source == types.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2)) then
			reset()
		end
	end)
	UserInputService.WindowFocusReleased:Connect(reset)
	player.CharacterRemoving:Connect(reset)
end

function DrillController.start()
	bindControls()

	DrillAnimator.start()
	RunService:BindToRenderStep("DrillApproach", Enum.RenderPriority.Character.Value, approachStep)
	FloatingNumbers.start()
	ComfortButton.start()
	-- Ganchos para el sonido (opcionales): SoundController.stage(material, etapa, posición) y
	-- SoundController.collect(índice de la gema, rocas seguidas, posición).
	DrillAnimator.onStage = function(rock, stage, position)
		if SoundController.stage then
			SoundController.stage(RockFeel.materialOf(rock), stage, position)
		end
	end
	remotes.State.OnClientEvent:Connect(function(state)
		bagFull = state.backpackCount >= state.backpackCapacity
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		-- "Perforando" = se mantiene pulsado y el último golpe es reciente (giro de la broca y motor).
		-- Con el taladro en la mano, pulsar siempre hace girar la broca, haya roca o no.
		local tool = equippedDrill()
		local drilling = holding and tool ~= nil
		DrillAnimator.setDrilling(drilling, hitsPerSecond)
		SoundController.setDrilling(drilling, hitsPerSecond)
		if player:GetAttribute("Taladrando") ~= (drilling or nil) then
			player:SetAttribute("Taladrando", drilling or nil) -- el HUD pliega lo secundario (HudLayout)
		end
		if not drilling then
			releaseRock()
			stopApproach()
			return
		end
		local humanoid, root = humanoidAndRoot()
		local rock, weak, position = aimedRock(root)
		-- Un toque explícito tiene prioridad. Solo se busca delante si no se pulsó una roca.
		if root and not rock then
			rock, weak, position = rockInFront(root, DrillAnimator.reach())
		elseif root and rock and (rock.Position - root.Position).Magnitude > APPROACH_RANGE then
			stopApproach()
			return
		end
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
		-- Solo se taladra lo que queda delante. Parado, el personaje se gira hacia la roca y empieza
		-- cuando ya la encara; andando no se gira: la broca da vueltas en vacío hacia delante.
		local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		local facing = if flat.Magnitude > 0.5 and look.Magnitude > 0.1 then flat.Unit:Dot(look.Unit) else 1
		if facing < FRONT_COS then
			local turn = humanoid.MoveDirection.Magnitude < 0.1
			DrillAnimator.aim(if turn then position else nil)
			return
		end
		if now - lastHit < 1 / hitsPerSecond then
			return
		end
		if bagFull then
			-- Mochila llena: no se pica. Se pregunta al servidor de vez en cuando, que es quien
			-- decide y manda el aviso «¡Mochila llena!» (no se anima un golpe que no cuenta).
			if now - lastFullAsk >= 2.5 then
				lastFullAsk = now
				remotes.Drill:FireServer(rock, weak)
			end
			return
		end
		lastHit = now
		lastRockPosition = rock.Position
		lastRockName = rock:GetAttribute("RockId")
		lastRockMaterial = RockFeel.materialOf(rock)
		FloatingNumbers.myHit(rock)
		-- Animación y efectos; el sonido suena en el momento del impacto (con el pico llega un poco después).
		DrillAnimator.hit(rock, position, function()
			SoundController.hit(rock, position)
		end)
		remotes.Drill:FireServer(rock, weak)
	end)

	remotes.RockBroken.OnClientEvent:Connect(function(position, color)
		local mine = lastRockPosition ~= nil and os.clock() - lastHit < 1.5 and (lastRockPosition - position).Magnitude < 1
		if mine then
			local count = RockFeel.broke()
			FloatingNumbers.finish()
			DrillAnimator.rockBroken(position, color, true, lastRockMaterial, not bagFull, if typeof(lastRockName) == "string" then lastRockName else nil, function(index, at)
				if SoundController.collect then
					SoundController.collect(index, count, at)
				end
			end)
			if typeof(lastRockName) == "string" and not bagFull then
				FloatingNumbers.gain(position, lastRockName, color)
			end
			if RockFeel.MILESTONES[count] then
				FloatingNumbers.rhythm(position, count)
			end
		else
			DrillAnimator.rockBroken(position, color, false)
		end
		SoundController.rockBroken(position, color)
	end)
end

return DrillController
