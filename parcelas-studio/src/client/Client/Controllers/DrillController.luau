-- Con un taladro en la mano, mantén pulsado en cualquier punto de la pantalla (ratón, dedo o
-- gatillo del mando): la broca gira mientras pulses. Si el cursor está sobre una roca, va a por
-- ella; si no, taladra la roca que tengas delante al alcance del brazo.
-- El cliente solo pide golpes; el servidor decide el daño.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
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
local DrillReach = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DrillReach"))

local APPROACH_RANGE = 45 -- studs: si pulsas una roca más lejana, el personaje no va solo hasta ella
local FRONT_COS = math.cos(math.rad(30)) -- cono de 60° delante del personaje: solo se taladra lo que tiene delante
local TURN_COS = math.cos(math.rad(60)) -- más de lado que esto, ni se gira ni se taladra
local FULL_ASK_GAP = 2.5 -- con la mochila llena se pregunta al servidor como mucho cada 2,5 s

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local Controls = require(script.Parent.Controles)
local Target = require(script.Parent.Objetivo)
local player = Players.LocalPlayer

local DrillController = {}

local holding = false
local pointer = Vector2.zero
local hitsPerSecond = 3
local lastHit = 0
local lastRockPosition = nil -- última roca que has golpeado tú (para saber si la rotura es tuya)
local lastLucky = false -- era el Prisma de la Suerte: no suelta mineral
local lastRockName = nil -- su mineral, para el "+1 Oro" al romperla
local lastRockMaterial = nil -- y de qué estaba hecha (chispas, fragmentos y sonido)
local bagFull = false -- mochila llena: las gemas no vuelan hacia ti, porque no te llevas nada
local lastFullAsk = -math.huge
local pressId = 0 -- cada pulsación nueva (para que el sonido de «no» salga al momento)
local deniedPress = 0 -- última pulsación que ya ha sonado a «mochila llena»
local mouseHeld = false -- pica con el botón del ratón (no con el dedo ni con el mando)
local stall = DrillReach.tracker() -- el personaje va hacia la roca pero ya no se acerca
local rockParts = setmetatable({}, { __mode = "k" }) -- [roca] = sus piezas (no cambian)
local walkingByHand = false -- el jugador mueve el personaje con el mando, las teclas o el dedo
local approaching = false -- el personaje está caminando solo hacia la roca pulsada
local standPoint = Vector3.zero -- hasta dónde tiene que acercarse
local warnedEffects = false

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
	-- Aquí el mando ya ha escrito su orden de este fotograma y el acercamiento todavía no.
	walkingByHand = humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0.1
	if not approaching or not humanoid or walkingByHand then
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

local function partsOf(rock)
	local list = rockParts[rock]
	if not list then
		list = DrillReach.parts(rock)
		rockParts[rock] = list
	end
	return list
end

local function flatTo(position, root)
	return Vector3.new(position.X - root.Position.X, 0, position.Z - root.Position.Z)
end

-- Por qué se está pulsando sin picar (atributo del jugador, para probar en Studio):
-- "acercando", "girando", "mochila" o nil. PicarAtascos cuenta las veces que el personaje no
-- podía acercarse más y ha golpeado desde donde estaba (el arreglo de las rocas «a 2 de vida»).
local function waiting(reason)
	if player:GetAttribute("PicarEspera") ~= reason then
		player:SetAttribute("PicarEspera", reason)
	end
end

-- Mochila llena: no se pica. El «no» suena al momento en cada pulsación nueva y luego cada
-- FULL_ASK_GAP mientras se mantiene; el servidor, que es quien decide, manda el aviso de texto.
local function denyFull(rock, weak)
	local now = os.clock()
	local newPress = deniedPress ~= pressId
	if newPress or now - lastFullAsk >= FULL_ASK_GAP then
		deniedPress = pressId
		SoundController.play("bag_full")
		if now - lastFullAsk >= FULL_ASK_GAP then
			lastFullAsk = now
			remotes.Drill:FireServer(rock, weak)
		end
	end
	waiting("mochila")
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

-- El ratón se lee en cada fotograma: la posición que trae la pulsación puede ser la de antes de
-- moverlo (pulsar justo al llegar a la roca), y sin otro movimiento no se corregía nunca.
local function followMouse()
	if mouseHeld then
		pointer = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
	end
end

local NEAR_MISS = 0.8 -- studs
local function rockUnderPointer()
	local camera = workspace.CurrentCamera
	-- input.Position no cuenta la barra superior de Roblox: hay que usar ScreenPointToRay.
	local ray = camera:ScreenPointToRay(pointer.X, pointer.Y)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = CollectionService:GetTagged("Rock")
	local result = workspace:Raycast(ray.Origin, ray.Direction * 250, params)
	if not result then
		-- Por muy poco: justo en el borde de una roca pequeña o con el dedo, que tapa lo que toca.
		result = workspace:Spherecast(ray.Origin, NEAR_MISS, ray.Direction * 250, params)
	end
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

-- Mientras el personaje camina solo hacia la roca, la cámara va con él y el cursor, quieto, deja de
-- estar encima: antes eso soltaba el blanco a medio camino y el taladro giraba en vacío a 8 o 10
-- studs. Ahora la roca pulsada se conserva hasta que se rompe, se aleja, el jugador anda por su
-- cuenta o arrastra el cursor hasta otra roca.
local DRAG = 20 -- px que hay que mover el cursor para elegir otra roca sin soltar
local selectedRock, selectedPoint, pressedAt
local function releaseRock()
	selectedRock, selectedPoint, pressedAt = nil, nil, nil
end

local function aimedRock(root)
	if selectedRock and (not selectedRock:IsDescendantOf(workspace) or not selectedRock:HasTag("Rock")
		or not root or (root.Position - selectedRock.Position).Magnitude > APPROACH_RANGE
		or walkingByHand) then
		releaseRock()
	end
	local rock, weak, position = rockUnderPointer()
	if selectedRock and rock ~= selectedRock and (not rock or (pointer - pressedAt).Magnitude <= DRAG) then
		return selectedRock, false, selectedPoint
	end
	if root and rock and position and (rock.Position - root.Position).Magnitude <= APPROACH_RANGE then
		if rock ~= selectedRock then
			pressedAt = pointer
		end
		selectedRock, selectedPoint = rock, position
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
-- Solo las piedras de bienvenida admiten una pulsación corta. Mantienen
-- el mismo alcance, ritmo, daños y validaciones del servidor que las demás.
local welcome,deadline
local function clearWelcome()
	welcome,deadline=nil,nil
	player:SetAttribute("PicarUna",nil)
end
local function firstTarget(root)
	if not root then return end
	local marker=player.PlayerGui:FindFirstChild("GestoGuia")
	local focus=marker and marker.Enabled and marker.Adornee
	if focus and focus:GetAttribute("Bienvenida") and focus:HasTag("Rock") and (focus.Position-root.Position).Magnitude<=21 then return focus end
	local zone=workspace:FindFirstChild("CanteraBienvenida")
	local best,score=nil,18
	for _,p in zone and zone:GetChildren() or {} do
		if p:IsA("BasePart") and p:GetAttribute("Bienvenida") and p:HasTag("Rock") then
			local v=(p.Position-root.Position)*Vector3.new(1,0,1)
			local d=v.Magnitude
			if d<score and (d<.01 or v.Unit:Dot(root.CFrame.LookVector)>.29) then best,score=p,d end
		end
	end
	return best
end
function DrillController.picarUna(rock)
	if not rock or not rock:IsA("BasePart") or not rock:GetAttribute("Bienvenida") or not rock:HasTag("Rock") or not Controls.foot() then return false end
	local humanoid,root=humanoidAndRoot()
	if not root or humanoid.Health<=0 or (rock.Position-root.Position).Magnitude>23 then return false end
	if not equippedDrill() then
		local bag=player:FindFirstChildOfClass("Backpack")
		local best
		for _,t in bag and bag:GetChildren() or {} do
			if t:IsA("Tool") and t:GetAttribute("DrillId") and (not best or t:GetAttribute("DrillId")>best:GetAttribute("DrillId")) then best=t end
		end
		if not best then return false end
		humanoid:EquipTool(best)
	end
	pressId+=1
	welcome=rock
	deadline=os.clock()+4.6
	player:SetAttribute("PicarUna",true)
	return true
end
local function validWelcome()
	if not welcome then return false end
	local humanoid,root=humanoidAndRoot()
	if walkingByHand or not humanoid or humanoid.Health<=0 or humanoid.Jump or not root or os.clock()>deadline
		or not welcome:IsDescendantOf(workspace) or not welcome:HasTag("Rock") or not Controls.foot()
		or (root.Position-welcome.Position).Magnitude>24 or bagFull or not equippedDrill() then
		clearWelcome()
		stopApproach()
		return false
	end
	return true
end

local function bindControls()
	local types = Enum.UserInputType
	local source, finger, short, started
	local function reset()
		clearWelcome()
		short=nil
		source, finger, holding, mouseHeld = nil, nil, false, false
		releaseRock()
		stopApproach()
	end
	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or holding or not Controls.foot() then
			return
		end
		if input.KeyCode == Enum.KeyCode.ButtonR2 then
			source = input.UserInputType
			pointer = workspace.CurrentCamera.ViewportSize / 2
		elseif input.UserInputType == types.MouseButton1 or input.UserInputType == types.Touch then
			if Target.pointer(input) then return end
			source = input.UserInputType
			finger = if source == types.Touch then input else nil
			pointer = Vector2.new(input.Position.X, input.Position.Y)
		else
			return
		end
		clearWelcome()
		started=os.clock()
		local _,root=humanoidAndRoot()
		local candidate=if input.KeyCode==Enum.KeyCode.ButtonR2 then firstTarget(root) else rockUnderPointer()
		if candidate and candidate:GetAttribute("Bienvenida") and root and (candidate.Position-root.Position).Magnitude<=23 then
			short=candidate
			selectedRock, selectedPoint, pressedAt = candidate, candidate.Position, pointer
		else
			short=nil
		end
		holding = true
		mouseHeld = source == types.MouseButton1
		pressId += 1
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input == finger or (source == types.MouseButton1 and input.UserInputType == types.MouseMovement) then
			pointer = Vector2.new(input.Position.X, input.Position.Y)
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == finger or (source == input.UserInputType and
			(source == types.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2)) then
			local tapped = short and os.clock()-started < .4 and not walkingByHand
			local first=short
			reset()
			if tapped then DrillController.picarUna(first) end
		end
	end)
	Controls.onCancel(reset)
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
		local assisting = validWelcome()
		local drilling = (holding or assisting) and tool ~= nil and Controls.foot()
		DrillAnimator.setDrilling(drilling, hitsPerSecond)
		SoundController.setDrilling(drilling, hitsPerSecond)
		if player:GetAttribute("Taladrando") ~= (drilling or nil) then
			player:SetAttribute("Taladrando", drilling or nil) -- el HUD pliega lo secundario (HudLayout)
		end
		if not drilling then
			releaseRock()
			stopApproach()
			DrillReach.reset(stall)
			waiting(nil)
			return
		end
		local humanoid, root = humanoidAndRoot()
		followMouse()
		local rock,weak,position
		if assisting then
			rock,weak,position=welcome,false,welcome.Position
		else
			rock,weak,position=aimedRock(root)
		end
		-- Un toque explícito tiene prioridad. Solo se busca delante si no se pulsó una roca.
		if root and not rock then
			rock, weak, position = rockInFront(root, DrillAnimator.reach())
		elseif root and rock and (rock.Position - root.Position).Magnitude > APPROACH_RANGE then
			stopApproach()
			return
		end
		if not rock or not position or not humanoid or not root then
			stopApproach()
			waiting(nil)
			return
		end
		-- Mochila llena: no se pica ni se camina hasta la roca. El Bloque de la Suerte sí se puede
		-- abrir (el servidor también lo deja): antes el cliente lo bloqueaba y solo entraba un golpe
		-- cada 2,5 s, sin animación.
		if bagFull and rock:GetAttribute("Lucky") ~= true then
			stopApproach()
			denyFull(rock, weak)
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
		local flat = flatTo(position, root)
		if flat.Magnitude > reach then
			-- El rayo no ha encontrado la cara de la roca a esa altura (pasa en el último desgaste,
			-- cuando se apunta muy abajo): se mira la cara más cercana y, si el personaje ya no
			-- puede acercarse más, se golpea desde donde está (DrillReach).
			local surface, gap = DrillReach.surfacePoint(partsOf(rock), root.Position, position.Y)
			local stalled = approaching and DrillReach.stalled(stall, rock, gap, now)
			local action, useSurface = DrillReach.decide(flat.Magnitude, gap, reach, stalled)
			if action == "approach" then
				if flat.Magnitude > APPROACH_RANGE then
					stopApproach()
					waiting(nil)
					return
				end
				if not approaching then
					DrillReach.reset(stall)
					DrillReach.stalled(stall, rock, gap, now)
				end
				approaching = true
				DrillAnimator.aim(position)
				standPoint = position - flat.Unit * reach * 0.8
				waiting("acercando")
				return
			end
			if useSurface and surface then
				if stalled then
					player:SetAttribute("PicarAtascos", (player:GetAttribute("PicarAtascos") or 0) + 1)
				end
				position = surface
				flat = flatTo(position, root)
			end
		end
		approaching = false
		DrillReach.reset(stall)
		-- Solo se taladra lo que queda delante. Parado, el personaje se gira hacia la roca y empieza
		-- cuando ya la encara; andando no se gira: la broca da vueltas en vacío hacia delante.
		local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
		local facing = if flat.Magnitude > 0.5 and look.Magnitude > 0.1 then flat.Unit:Dot(look.Unit) else 1
		if facing < FRONT_COS then
			local turn = humanoid.MoveDirection.Magnitude < 0.1
			DrillAnimator.aim(if turn then position else nil)
			waiting("girando")
			return
		end
		waiting(nil)
		if now - lastHit < 1 / hitsPerSecond then
			return
		end
		lastHit = now
		lastRockPosition = rock.Position
		lastLucky = rock:GetAttribute("Lucky") == true
		lastRockName = if lastLucky then nil else rock:GetAttribute("RockId")
		lastRockMaterial = RockFeel.materialOf(rock)
		-- Primero el golpe: si algún efecto falla, el golpe ya ha llegado al servidor.
		remotes.Drill:FireServer(rock, weak)
		local ok, problem = pcall(function()
			FloatingNumbers.myHit(rock)
			-- Animación y efectos; el sonido suena en el momento del impacto (con el pico llega un poco después).
			DrillAnimator.hit(rock, position, function()
				SoundController.hit(rock, position)
			end)
		end)
		if not ok and not warnedEffects then
			warnedEffects = true
			warn("[DrillController] fallo en los efectos del golpe (el golpe sí cuenta):", problem)
		end
	end)

	remotes.RockBroken.OnClientEvent:Connect(function(position, color)
		local mine = lastRockPosition ~= nil and os.clock() - lastHit < 1.5 and (lastRockPosition - position).Magnitude < 1
		if mine then
			local count = RockFeel.broke()
			FloatingNumbers.finish()
			DrillAnimator.rockBroken(position, color, true, lastRockMaterial, not bagFull and not lastLucky, if typeof(lastRockName) == "string" then lastRockName else nil, function(index, at)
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
