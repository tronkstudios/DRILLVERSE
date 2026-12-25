-- Con un taladro en la mano, mantén pulsado (ratón, dedo o gatillo del mando): la broca gira mientras pulses.
-- Con ratón y dedo se pica la roca señalada y ninguna otra (DrillPuntero): pulsar el suelo, un robot o un
-- puesto no pica nada. El mando no señala: pica la roca de delante, la que ya lleva el contorno.
-- El cliente solo pide golpes; el servidor decide el daño.
local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local DrillAnimator = require(script.Parent.DrillAnimator)
local SoundController = require(script.Parent.SoundController)
local AvisoCentral = require(script.Parent.AvisoCentral)
local FloatingNumbers = require(script.Parent.FloatingNumbers)
local RockWearController = require(script.Parent.RockWearController)
local RockWearDespiece = require(script.Parent.RockWearDespiece)
local RockFeel = require(script.Parent.RockFeel)
local ComfortButton = require(script.Parent.ComfortButton)
local DrillReach = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("DrillReach"))
local DrillPuntero = require(script.Parent.DrillPuntero)
local PicarEventos = require(ReplicatedStorage.Shared.PicarEventos)

local APPROACH_RANGE = 45 -- studs: si pulsas una roca más lejana, el personaje no va solo hasta ella
local FRONT_COS = math.cos(math.rad(30)) -- cono de 60° delante del personaje: solo se taladra lo que tiene delante
local TURN_COS = math.cos(math.rad(60)) -- más de lado que esto, ni se gira ni se taladra
local FULL_ASK_GAP = 2.5 -- con la mochila llena se pregunta al servidor como mucho cada 2,5 s
local SERVER_LAG = 0.07 -- s que tarda el servidor en contar un golpe y en que se vea aquí, sin la red
local MARK_EVERY = 0.12 -- s entre miradas a la roca que tocaría picar, sin pulsar
local KEEP = 1.5 -- studs de ventaja de la roca que ya se pica: entre dos iguales no se salta de una a otra
local STILL, STILL_TIME = 14, 0.2 -- px y s: con el dedo en marcha se gira la cámara, no se señala otra roca
local LOOK_TIME = 0.25 -- s: un dedo que se mueve nada más tocar viene a mirar, no a picar
local JUMP = 8 -- studs: más alto que esto no es un salto normal
local OTHERS_GAP = 0.125 -- s entre avisos de roturas ajenas a los que escuchan
local BLOCKED = 1.5 -- s caminando hacia una roca sin ganar terreno: se para y se dice
local RETRY = 1.5 -- studs que hay que moverse para volver a intentarlo sin soltar
local SILENCE = 2 -- s de golpes sin que a la roca le cambie la vida: el servidor no los está contando
local RANGE_MARGIN = 1 -- studs menos que el alcance del servidor, que ve al personaje un poco más atrás
local FULL_TEXT = "¡Mochila llena! Pulsa VENDER para vaciarla"
local FAR_TEXT = "Acércate más: desde aquí no llegas a esa roca"
local UNHEARD_TEXT = "Acércate más: esos golpes no están contando"
-- Lo que se paga aparte (PicarEventos.especial): no entra en la mochila, así que no vuela ninguna gema.
local PAID_APART = { prisma = true, megaveta = true, gigante = true }

local remotes = ReplicatedStorage:WaitForChild("Remotes")
local Controls = require(script.Parent.Controles)
local Target = require(script.Parent.Objetivo)
local player = Players.LocalPlayer

local DrillController = {}

local holding = false
local pointer = Vector2.zero
local hitsPerSecond = 3
local openZones = math.huge -- zonas abiertas (las manda el servidor): con el mando no se elige una roca de detrás de una puerta cerrada
local drillPower = 1 -- potencia real del taladro (la manda el servidor): para ver la etapa y la rotura a tiempo
local lastHit = 0
local lastRock = nil -- última roca que has golpeado tú
local lastOtherBreak = 0
local markAt, nextRock = 0, nil -- roca que tocaría picar si se pulsara ahora
local bagFull = false -- mochila llena: las gemas no vuelan hacia ti, porque no te llevas nada
local lastFullAsk = -math.huge
local pressId = 0 -- cada pulsación nueva (para que el sonido de «no» salga al momento)
local deniedPress = 0 -- última pulsación que ya ha sonado a «mochila llena»
local mouseHeld = false -- pica con el botón del ratón (no con el dedo ni con el mando)
local padHeld = false -- pica con el gatillo del mando: la roca es la de delante, la que lleva el contorno
local touching = false -- pica con el dedo
local lost = false -- el dedo está girando la cámara: esta pulsación no elige ninguna roca
local wasDrilling = false
local stillAt, stillSince = Vector2.zero, 0 -- dónde y desde cuándo está quieto el dedo
local cancelPress -- suelta la pulsación en curso
local groundY = 0 -- altura del personaje cuando pisa: un salto no lo cambia de planta
-- La roca que se pica o, sin pulsar, la que se picaría. La lee la guía para su aro y su flecha.
local chosen = Instance.new("ObjectValue")
chosen.Name = "RocaElegida"
chosen.Parent = player
local stall = DrillReach.tracker() -- el personaje va hacia la roca pero ya no se acerca
local rockParts = setmetatable({}, { __mode = "k" }) -- [roca] = sus piezas (no cambian)
local walkingByHand = false -- el jugador mueve el personaje con el mando, las teclas o el dedo
local approaching = false -- el personaje está caminando solo hacia la roca pulsada
local path = DrillReach.tracker() -- lo que le queda hasta ella: si deja de bajar, algo corta el paso
local stuck, stuckAt, stuckPress = nil, Vector3.zero, 0 -- roca a la que no se ha podido llegar, desde dónde y en qué pulsación
local toldPress = 0 -- última pulsación en la que ya se ha dicho
local unheard = { rock = nil, press = 0, life = 0, hits = 0, since = 0 } -- golpes seguidos sin respuesta del servidor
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
	if humanoid then
		local y = root.Position.Y
		if humanoid.FloorMaterial ~= Enum.Material.Air or y < groundY or y - groundY > JUMP then
			groundY = y
		end
	end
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

-- Con una ventana abierta, de viaje o montado no se pica.
local function free()
	local character = player.Character
	return Controls.foot() and not player:GetAttribute("Viajando") and not (character and character:GetAttribute("Riding"))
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
-- "acercando", "bajando", "girando", "lejos", "mochila" o nil. PicarAtascos cuenta las veces que el personaje no
-- podía acercarse más y ha golpeado desde donde estaba (el arreglo de las rocas «a 2 de vida»).
local function waiting(reason)
	if player:GetAttribute("PicarEspera") ~= reason then
		player:SetAttribute("PicarEspera", reason)
	end
end

-- Las que se pican también con la mochila llena, porque no meten nada en ella: el Bloque de la Suerte y la Megaveta.
-- El servidor aplica la misma regla.
local function worksFull(rock)
	return rock:GetAttribute("Lucky") == true or rock:GetAttribute("Megaveta") == true
end

-- Aviso corto en el carril de arriba a la derecha.
local function say(text)
	require(script.Parent.Toasts).show(text)
end

-- ¿Contaría el servidor un golpe a esta roca dado desde `from`? Mide a su manera, también en altura
-- (DrillReach.counts). Un golpe que va a rechazar no se manda.
local function counts(rock, from)
	return DrillReach.counts(from, rock, -RANGE_MARGIN)
end

-- Dónde está el personaje cuando pisa el suelo: saltando no cambia.
local function standing(root)
	return Vector3.new(root.Position.X, groundY, root.Position.Z)
end

-- Mochila llena: no se pica. El «no» suena al momento en cada pulsación nueva y luego cada
-- FULL_ASK_GAP mientras se mantiene; el servidor, que es quien decide, manda el aviso de texto. A una roca lejana no
-- se le pregunta: contestaría que está lejos, no que la mochila está llena.
local function denyFull(rock, weak, root)
	local now = os.clock()
	local newPress = deniedPress ~= pressId
	if newPress or now - lastFullAsk >= FULL_ASK_GAP then
		deniedPress = pressId
		local shown = AvisoCentral.mochila() -- aviso en el centro, con su sonido
		if not shown then
			SoundController.play("bag_full")
		end
		if now - lastFullAsk >= FULL_ASK_GAP then
			lastFullAsk = now
			if counts(rock, root.Position) then
				remotes.Drill:FireServer(rock, weak)
			elseif not shown then
				say(FULL_TEXT)
			end
		end
	end
	waiting("mochila")
end

-- No hay manera de llegar: se para y se dice, una vez por pulsación. No se insiste hasta que el jugador se mueva,
-- vuelva a pulsar o elija otra roca.
local function giveUp(rock, root, text)
	stopApproach()
	stuck, stuckAt, stuckPress = rock, root.Position, pressId
	waiting("lejos")
	if toldPress ~= pressId then
		toldPress = pressId
		say(text)
	end
end

-- El personaje va solo hacia la roca (approachStep), mientras gane terreno.
local function walkTo(rock, root, point, reason)
	local now = os.clock()
	if not approaching or walkingByHand then
		DrillReach.reset(path)
	end
	DrillReach.stalled(path, rock, (rock.Position - root.Position).Magnitude, now)
	if now - path.since >= BLOCKED then
		giveUp(rock, root, FAR_TEXT)
		return
	end
	approaching, standPoint = true, point
	waiting(reason)
end

-- ¿Lleva el servidor SILENCE segundos sin contar los golpes a esta roca? Cada uno le cambia la vida o el hielo. La
-- Megaveta no: baja con el tiempo que se pica entre todos.
local function ignored(rock, now)
	local life = (tonumber(rock:GetAttribute("HP")) or 0) + (tonumber(rock:GetAttribute("Ice")) or 0)
	if unheard.rock ~= rock or unheard.press ~= pressId or unheard.life ~= life then
		unheard.rock, unheard.press, unheard.life, unheard.hits, unheard.since = rock, pressId, life, 0, now
	end
	unheard.hits += 1
	return unheard.hits > 3 and now - unheard.since >= SILENCE + player:GetNetworkPing() and not rock:GetAttribute("Megaveta")
end

-- ¿En qué planta queda? 0 = en la mía, -1 = debajo, 1 = encima (las capas de una mina están a 12 studs).
local function levelOf(rock)
	local spawn = rock:GetAttribute("SpawnPos")
	return DrillReach.level(groundY, if typeof(spawn) == "Vector3" then spawn.Y else rock.Position.Y - rock.Size.Y / 2, RockWearController.topY(rock))
end

-- Mando: roca más cercana delante del personaje, al alcance de la herramienta. keep = la que ya se pica.
-- only = función: solo vale la roca que la cumpla.
local function rockInFront(root, reach, keep, only)
	local best, bestDistance = nil, math.huge
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	for _, rock in CollectionService:GetTagged("Rock") do
		if rock:IsA("BasePart") and rock:IsDescendantOf(workspace) and (not only or only(rock)) and (tonumber(rock:GetAttribute("FieldId")) or 0) <= openZones then
			local flat = (rock.Position - root.Position) * Vector3.new(1, 0, 1)
			local gap = flat.Magnitude - math.max(rock.Size.X, rock.Size.Z) / 2 - (if rock == keep then KEEP else 0)
			if gap <= reach + 1.5 and gap < bestDistance and levelOf(rock) == 0 and counts(rock, standing(root)) then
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

-- La roca señalada, si se puede ir hasta ella: ni lejos ni en una planta de más arriba.
local function rockUnderPointer(root)
	local keep = if os.clock() - lastHit < 2 then lastRock else nil
	local rock, weak, position = DrillPuntero.roca(pointer.X, pointer.Y, touching, keep)
	if not rock or not root or (rock.Position - root.Position).Magnitude > APPROACH_RANGE or levelOf(rock) > 0 then
		return nil
	end
	return rock, weak, position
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
	if lost then
		return nil
	end
	local rock, weak, position = rockUnderPointer(root)
	if selectedRock and rock ~= selectedRock and (touching or not rock or (pointer - pressedAt).Magnitude <= DRAG) then
		return selectedRock, false, selectedPoint
	end
	if rock and touching and not selectedRock and os.clock() - stillSince < STILL_TIME then
		return nil
	end
	if rock then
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

-- Golpes que pueden ir de camino sin que su daño se vea todavía en la roca (este incluido).
local function onTheWay(): number
	return math.clamp(1 + math.floor((player:GetNetworkPing() + SERVER_LAG) * hitsPerSecond + 0.5), 1, 4)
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
		or not welcome:IsDescendantOf(workspace) or not welcome:HasTag("Rock") or not free()
		or (root.Position-welcome.Position).Magnitude>24 or bagFull or not equippedDrill() then
		clearWelcome()
		stopApproach()
		return false
	end
	return true
end

-- Mando: la roca de delante o, si no hay ninguna al alcance, la piedra de bienvenida que toca. Lleva el contorno
-- antes de apretar el gatillo: se ve cuál se va a picar.
local function padTarget(root)
	local rock, weak, position
	if bagFull then -- con la mochila llena, antes la que sí se puede picar
		rock, weak, position = rockInFront(root, DrillAnimator.reach(), nextRock, worksFull)
	end
	if not rock then
		rock, weak, position = rockInFront(root, DrillAnimator.reach(), nextRock)
	end
	if rock then
		return rock, weak, position
	end
	rock = firstTarget(root)
	if rock and levelOf(rock) > 0 then
		rock = nil
	end
	return rock, false, rock and rock.Position
end

-- Sin pulsar: la roca que se picaría. Con ratón, la señalada; con mando, la suya; con el dedo no se sabe hasta que
-- toca. El contorno se enciende ya, porque cuesta un fotograma largo (Effects.setTarget) y antes caía justo en el
-- primer golpe; con ratón, solo parado: pasar junto a diez rocas no puede dar diez tirones.
local function markNext(tool)
	local humanoid, root = humanoidAndRoot()
	local rock, show = nil, false
	if tool and root and free() then
		if Controls.pad() then
			rock, show = padTarget(root), true
		elseif UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
			pointer = UserInputService:GetMouseLocation() - GuiService:GetGuiInset()
			rock = rockUnderPointer(root)
			show = humanoid.MoveDirection.Magnitude < 0.1
		end
		if rock and bagFull and not worksFull(rock) then
			rock = nil
		end
	end
	if rock == nextRock then -- dos miradas seguidas a la misma roca
		DrillAnimator.marcar(if show then rock else nil)
	end
	nextRock, chosen.Value = rock, rock
end

local function bindControls()
	local types = Enum.UserInputType
	local source, finger, short, started
	local function reset()
		clearWelcome()
		short=nil
		source, finger, holding, mouseHeld, padHeld, touching, lost = nil, nil, false, false, false, false, false
		releaseRock()
		stopApproach()
	end
	cancelPress = reset
	UserInputService.InputBegan:Connect(function(input, processed)
		-- Un dedo que mira o mueve el joystick no impide picar con el otro.
		if processed or (holding and not lost) or not free() then
			return
		end
		if input.KeyCode == Enum.KeyCode.ButtonR2 then
			source = input.UserInputType
		elseif input.UserInputType == types.MouseButton1 or input.UserInputType == types.Touch then
			if Target.pointer(input) or DrillPuntero.ajeno(input) then return end
			source = input.UserInputType
			finger = if source == types.Touch then input else nil
			touching = finger ~= nil
			pointer = Vector2.new(input.Position.X, input.Position.Y)
			stillAt, stillSince = pointer, 0
		else
			return
		end
		clearWelcome()
		started=os.clock()
		local _,root=humanoidAndRoot()
		padHeld = input.KeyCode == Enum.KeyCode.ButtonR2
		local candidate,_,point
		if root and padHeld then candidate,_,point=padTarget(root) elseif root then candidate,_,point=rockUnderPointer(root) end
		lost = touching and candidate == nil
		if candidate and candidate:GetAttribute("Bienvenida") and root and (candidate.Position-root.Position).Magnitude<=23 then
			short=candidate
			selectedRock, selectedPoint, pressedAt = candidate, candidate.Position, pointer
		else
			short=nil
			if candidate and not padHeld then
				selectedRock, selectedPoint, pressedAt = candidate, point, pointer
			end
		end
		holding = true
		mouseHeld = source == types.MouseButton1
		pressId += 1
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input == finger or (source == types.MouseButton1 and input.UserInputType == types.MouseMovement) then
			pointer = Vector2.new(input.Position.X, input.Position.Y)
			if (pointer - stillAt).Magnitude > STILL then
				if touching and stillSince == 0 and os.clock() - started < LOOK_TIME then
					lost = true
					releaseRock()
					stopApproach()
				end
				stillAt, stillSince = pointer, os.clock()
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input == finger or (source == input.UserInputType and
			(source == types.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2)) then
			local tapped = short and os.clock()-started < .4 and not walkingByHand and not (touching and stillSince > 0)
			local first=short
			reset()
			if tapped then DrillController.picarUna(first) end
		end
	end)
	Controls.onCancel(reset)
	player.CharacterRemoving:Connect(reset)
end

function DrillController.start()
	DrillPuntero.start()
	bindControls()

	DrillAnimator.start()
	RunService:BindToRenderStep("DrillApproach", Enum.RenderPriority.Character.Value, approachStep)
	FloatingNumbers.start()
	ComfortButton.start()
	-- El sonido va por sus funciones de siempre, con la ficha del evento (Shared/PicarEventos) al final,
	-- mientras Sonido no diga que atiende él ese evento.
	DrillAnimator.onStage = function(rock, stage, position, info)
		if SoundController.stage and not PicarEventos.atendido("sonido", "fractura") then
			SoundController.stage(if info then info.material else RockFeel.materialOf(rock), stage, position, info)
		end
	end
	-- Un golpe que no es del taladro de la mano (el meca): mismo temblor, chispas, sonido y número.
	PicarEventos.usar({ pintar = function(info)
		DrillAnimator.golpeAjeno(info)
		if not PicarEventos.atendido("sonido", "impacto") then
			SoundController.hit(info.roca, info.posicion, info)
		end
		if info.mio then
			FloatingNumbers.myHit(info.roca)
		end
	end })
	remotes.State.OnClientEvent:Connect(function(state)
		bagFull = state.backpackCount >= state.backpackCapacity
		drillPower = tonumber(state.power) or drillPower
		openZones = tonumber(state.zones) or openZones
	end)

	RunService.RenderStepped:Connect(function()
		local now = os.clock()
		-- "Perforando" = se mantiene pulsado y el último golpe es reciente (giro de la broca y motor).
		-- Con el taladro en la mano, pulsar siempre hace girar la broca, haya roca o no.
		if holding and not free() then
			cancelPress() -- se ha abierto una ventana, viaja o se ha montado: para seguir hay que volver a pulsar
		end
		local tool = equippedDrill()
		local assisting = validWelcome()
		local drilling = (holding and not lost or assisting) and tool ~= nil and free()
		DrillAnimator.setDrilling(drilling, hitsPerSecond)
		SoundController.setDrilling(drilling, hitsPerSecond, "hand", PicarEventos.motor)
		if drilling ~= wasDrilling then -- solo al cambiar: dentro del meca, el atributo es suyo
			wasDrilling = drilling
			player:SetAttribute("Taladrando", drilling or nil) -- el HUD pliega lo secundario (HudLayout)
		end
		if not drilling then
			releaseRock()
			stopApproach()
			DrillReach.reset(stall)
			waiting(nil)
			if now >= markAt then
				markAt = now + MARK_EVERY
				markNext(tool)
			end
			return
		end
		local humanoid, root = humanoidAndRoot()
		followMouse()
		local rock,weak,position
		if assisting then
			rock,weak,position=welcome,false,welcome.Position
		elseif padHeld and root then
			rock,weak,position=padTarget(root)
		elseif not padHeld then
			rock,weak,position=aimedRock(root)
		end
		nextRock, chosen.Value = rock, rock
		if not rock or not position or not humanoid or not root then
			DrillAnimator.marcar(nil)
			stopApproach()
			waiting(nil)
			return
		end
		-- Mochila llena: no se pica ni se camina hasta la roca. El Bloque de la Suerte sí se puede
		-- abrir (el servidor también lo deja): antes el cliente lo bloqueaba y solo entraba un golpe
		-- cada 2,5 s, sin animación.
		if bagFull and not worksFull(rock) then
			DrillAnimator.marcar(nil)
			stopApproach()
			denyFull(rock, weak, root)
			return
		end
		DrillAnimator.marcar(rock) -- mientras se acerca o se gira, no en el golpe
		if stuck == rock and stuckPress == pressId and (root.Position - stuckAt).Magnitude < RETRY then
			waiting("lejos")
			return
		end
		stuck = nil
		-- Señalada desde la orilla y en una planta de más abajo: se va hasta ella, sin golpearla desde arriba.
		if levelOf(rock) < 0 then
			walkTo(rock, root, rock.Position, "bajando")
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
				DrillAnimator.aim(position)
				walkTo(rock, root, position - flat.Unit * reach * 0.8, "acercando")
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
		-- La broca llega, pero el servidor no contaría el golpe: la punta de una roca alta que asoma desde la capa de
		-- abajo, o un salto. En el aire se espera a caer; si no, se baja hasta ella.
		if not counts(rock, root.Position) then
			if counts(rock, standing(root)) then
				stopApproach()
				waiting("saltando")
			else
				walkTo(rock, root, rock.Position, "bajando")
			end
			return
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
		lastHit, lastRock = now, rock
		-- Primero el golpe: si algún efecto falla, el golpe ya ha llegado al servidor.
		remotes.Drill:FireServer(rock, weak)
		local ok, problem = pcall(function()
			FloatingNumbers.myHit(rock)
			local info = PicarEventos.fichaGolpe(rock, position, root.Position + Vector3.new(0, 2, 0) - position, {
				mio = true, fuente = "mano", potencia = drillPower * (if weak then 3 else 1), debil = weak, enCamino = onTheWay(),
			})
			-- Animación y efectos; el sonido suena en el momento del impacto (con el pico llega un poco después).
			DrillAnimator.hit(rock, position, function()
				if not PicarEventos.atendido("sonido", "impacto") then
					SoundController.hit(rock, position, info)
				end
			end, info)
		end)
		if not ok and not warnedEffects then
			warnedEffects = true
			warn("[DrillController] fallo en los efectos del golpe (el golpe sí cuenta):", problem)
		end
		if ignored(rock, now) then
			giveUp(rock, root, UNHEARD_TEXT)
		end
	end)

	remotes.RockBroken.OnClientEvent:Connect(function(position, color, fromServer)
		-- Es tuya si le diste tú el último golpe, aunque ya estés picando la de al lado.
		local author = PicarEventos.autor(position)
		local mine = author ~= nil and author.mio
		local count = if mine then RockFeel.broke() else 0
		local info = PicarEventos.fichaRotura(position, color, fromServer, author)
		info.racha = count
		info.estilo = RockWearDespiece.estilo(info.nivel)
		info.despiece = RockWearController.romper(position, info)
		if mine then
			local _, root = humanoidAndRoot()
			local ore = if PAID_APART[info.especial] then nil else info.mineral
			info.gemas = not bagFull and ore ~= nil
			info.recoge = root
			info.alRecoger = function(index, at)
				local gem = PicarEventos.fichaMineral(info.mineral, {
					fuente = info.fuente, zona = info.zona, rareza = info.rareza, nivel = info.nivel, material = info.material,
					color = info.color, piedra = info.piedra, grado = info.grado, posicion = at, indice = index, racha = count,
				})
				if SoundController.collect and not PicarEventos.atendido("sonido", "recogida") then
					SoundController.collect(index, count, at, gem)
				end
				PicarEventos.emitir("recogida", gem)
			end
			if info.fuente == "mano" then
				FloatingNumbers.finish()
			end
			DrillAnimator.rockBroken(position, color, true, info.material, info.gemas, ore, info.alRecoger, info)
			if ore and not bagFull then
				FloatingNumbers.gain(position, ore, color)
			end
			if RockFeel.MILESTONES[count] then
				FloatingNumbers.rhythm(position, count)
			end
		else
			DrillAnimator.rockBroken(position, color, false, info.material, nil, nil, nil, info)
		end
		if not PicarEventos.atendido("sonido", "rotura") then
			SoundController.rockBroken(position, color, info)
		end
		-- Las roturas ajenas llegan a los demás con tope: de lejos o amontonadas solo son ruido.
		local camera, now = workspace.CurrentCamera, os.clock()
		if not mine then
			if now - lastOtherBreak < OTHERS_GAP or not camera or (camera.CFrame.Position - position).Magnitude > RockFeel.limits().others then
				return
			end
			lastOtherBreak = now
		end
		PicarEventos.emitir("rotura", info)
	end)
end

return DrillController
