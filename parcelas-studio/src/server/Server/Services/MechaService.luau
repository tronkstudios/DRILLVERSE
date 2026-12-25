-- Fase de mechas (todo se decide en el servidor; el cliente solo pide):
--   llamar al mecha -> taladrar montañas -> subir al espacio -> taladrar el cielo,
--   con peleas mecha contra mecha y pilotos que salen eyectados al perder.
-- Reglas de combate (las mismas que a pie):
--   * Choque con quick time SOLO si los dos atacan a la vez.
--   * Si el enemigo tiene >= 3x tu poder: 2 s de choque, se rompe tu taladro y pierdes.
--   * Al matar, atraviesas al enemigo.
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local PhysicsService = game:GetService("PhysicsService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Formulas = require(Shared.Formulas)
local Drills = require(Shared.Config.Drills)
local NumberFormat = require(Shared.NumberFormat)
local Config = require(Shared.Mecha.MechaConfig)
local Models = require(Shared.Mecha.MechaModels)
local Catalogo = require(Shared.Mecha.MecaCatalogo)
local Compra = require(Shared.Compra)
local MechaWorld -- se carga al construir la base (en el mundo abierto no hace falta)

local DataService = require(script.Parent.DataService)
local GameService = require(script.Parent.GameService)
local MecaMina = require(script.Parent.MecaMina) -- subirse y picar las rocas de siempre

-- Combate a pie (opcional): si está, se apaga mientras vas en mecha y las habilidades
-- del mecha lanzan también su equivalente a pie con el poder del mecha.
local combatModule = script.Parent:FindFirstChild("CombatService")
local CombatService = combatModule and (require :: any)(combatModule) or nil
local function combat(method, ...)
	if CombatService and CombatService[method] then
		local ok, result = pcall(CombatService[method], ...)
		if not ok then
			warn("[MechaService] CombatService." .. method .. ":", result)
			return nil
		end
		return result
	end
	return nil
end

-- Con el combate en pausa (Config/Combate) no salen mechas enemigos ni nada que haga daño.
local function enPausa()
	local modulo = Shared.Config:FindFirstChild("Combate")
	return not (modulo and (require :: any)(modulo).ON)
end

local C = CFrame.new
local RGB = Color3.fromRGB
local box = Models.box
local Combat = Config.Combat
local Ride = Config.Ride
local UP = Vector3.new(0, 1, 0)

local MechaService = {}

local pilotSpawned = Instance.new("BindableEvent")
local mechaDestroyed = Instance.new("BindableEvent")
MechaService.PilotSpawned = pilotSpawned.Event     -- (modeloDelPiloto, jugadorQueLoDerribó)
MechaService.MechaDestroyed = mechaDestroyed.Event -- (jugador, idDelEnemigo)
local mechaPurchased = Instance.new("BindableEvent")
local mechaBuilt = Instance.new("BindableEvent")
MechaService.MechaPurchased = mechaPurchased.Event -- (jugador, idDelMecha, segundosDeObra)
MechaService.MechaBuilt = mechaBuilt.Event         -- (jugador, idDelMecha)
local launchedToSpace = Instance.new("BindableEvent")
MechaService.LaunchedToSpace = launchedToSpace.Event -- (jugador): un XL/XXL ha despegado desde su parcela

local actionRemote, eventRemote, requestRemote
local folder       -- workspace.Mechas
local riders = {}  -- [Player] = datos del mecha montado
local targets = {} -- [Model] = montaña o trozo de cielo
local enemies = {} -- [Model] = mecha enemigo
local pilots = {}  -- [Model] = piloto eyectado
local pads = {}    -- [Part] = { mode, zone, ground, destination }
local padByKey = {} -- ["Launch"] / [idDeZona] = plataforma de llegada
local zoneState = {} -- [idDeZona] = { zone, cf, half, groundY, model, eventTarget }
local comprando = {} -- [Player] = "guardando" mientras se guarda su compra, "duda" si el almacén no ha contestado
local cupos = setmetatable({}, { __mode = "k" }) -- [Player] = peticiones que le quedan
local docks = {}  -- [Player] = peana de su parcela (MechaService.setDock)
local gunnerOf = {} -- [Player artillero] = Player que conduce el mecha combinado
local invites = {}  -- [Player invitado] = { from = Player, at = reloj }
local busyPlayers = {} -- jugadores en mitad de una animación de llegada

local function flat(v)
	return Vector3.new(v.X, 0, v.Z)
end

local function fireAll(name, ...)
	eventRemote:FireAllClients(name, ...)
end

-- Evento para el piloto y, si va combinado, también para su artillero.
local function fireCrew(player, ...)
	eventRemote:FireClient(player, ...)
	local rider = riders[player]
	local gunner = rider and rider.gunner
	if gunner and gunner.Parent then
		eventRemote:FireClient(gunner, ...)
	end
end

-- En un mecha combinado el artillero cobra lo mismo que el piloto.
function shareReward(player, amount)
	local rider = riders[player]
	local gunner = rider and rider.gunner
	local data = gunner and gunner.Parent and DataService.get(gunner)
	if data then
		GameService.addCoins(gunner, data, amount)
		GameService.sync(gunner)
	end
end

local function notify(player, text)
	GameService.notify(player, text)
end

local function tween(instance, seconds, style, direction, goal)
	local t = TweenService:Create(instance, TweenInfo.new(seconds, style, direction), goal)
	t:Play()
	return t
end

------------------------------------------------------------------ DATOS
-- El progreso de mechas vive en data.mecha (se guarda solo con el resto de datos).
local function mechaData(data)
	if type(data.mecha) ~= "table" then
		data.mecha = { tier = 0, kills = 0, broken = 0 }
	end
	local m = data.mecha
	m.tier = m.tier or 0
	m.kills = m.kills or 0
	m.broken = m.broken or 0
	-- Todos se compran en el hangar, también el primero. Quien ya lo tenía guardado (antes lo regalaba el taladro 13) lo conserva.
	-- Mecha equipado (cualquiera de los que tienes) y pintura.
	m.equipped = math.clamp(m.equipped or m.tier, math.min(m.tier, 1), m.tier)
	m.paint = Config.Paints[m.paint or 1] and m.paint or 1
	return m
end

local function powerOf(player)
	local data = DataService.get(player)
	if not data then
		return 0
	end
	local rider = riders[player]
	if rider and rider.fusionPower then
		return rider.fusionPower
	end
	return Config.mechaPower(Formulas.power(data), mechaData(data).equipped)
end
MechaService.powerOf = powerOf

-- Definición del mecha que lleva equipado el jugador, con su pintura.
local function equippedDef(m)
	local def = Config.Mechas[m.equipped]
	return def and Config.painted(def, m.paint) or nil
end

local function rootOf(player)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return root, humanoid, character
	end
	return nil
end

-- ¿Está el jugador en el mundo abierto? Lo marca quien gestiona ese mundo con
-- player:SetAttribute("OpenWorld", true), o registrando MechaService.flightCheck(player).
local function inOpenWorld(player)
	if player:GetAttribute("OpenWorld") == true then
		return true
	end
	local check = MechaService.flightCheck
	if check then
		local ok, result = pcall(check, player)
		return ok and result == true
	end
	return false
end

-- Talla del mecha que lleva (o tiene equipado) el jugador.
local function sizeOfPlayer(player)
	local rider = riders[player]
	if rider and rider.def and rider.def.size then
		return rider.def.size
	end
	local data = DataService.get(player)
	return data and Config.sizeOf(mechaData(data).equipped) or "M"
end

-- Solo los XL y XXL vuelan: en el mundo abierto y en los sectores del espacio.
local function canFly(player)
	if not Config.FLY_SIZES[sizeOfPlayer(player)] then
		return false
	end
	if inOpenWorld(player) then
		return true
	end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local rider = riders[player]
	local base = rider and rider.root
	local position = (base or root) and (base or root).Position
	return position ~= nil and Config.inSpace(position)
end

-- Obra en curso (data.mechaBuild = { id, start, finish }, con os.time()).
local function buildOf(data)
	local b = data.mechaBuild
	if type(b) == "table" and Config.Mechas[b.id] and type(b.finish) == "number" then
		return b
	end
	data.mechaBuild = nil
	return nil
end

-- La peana de la parcela enseña a todos el mecha equipado de su dueño (lo dibuja cada
-- cliente con estos atributos) y se esconde mientras va montado o hay obra.
local function updateDock(player, data, m)
	local slab = docks[player]
	if not slab then
		return
	end
	slab:SetAttribute("Equipped", m.equipped)
	slab:SetAttribute("Paint", m.paint)
	slab:SetAttribute("Hidden", riders[player] ~= nil or buildOf(data) ~= nil)
end

-- Atributos del jugador para cualquier pantalla: qué meca tiene, cuál lleva y cuánto le falta para el siguiente.
local function atributos(player, data, m)
	local function pon(nombre, valor)
		if player:GetAttribute(nombre) ~= valor then
			player:SetAttribute(nombre, valor)
		end
	end
	local build = buildOf(data)
	local progreso = Catalogo.progreso(data.coins, build and build.id or m.tier)
	pon("MecaNivel", m.tier)
	pon("MecaEquipado", MecaMina.puesto(data, m))
	pon("MecaSiguiente", progreso and progreso.id or nil)
	pon("MecaPrecio", progreso and progreso.precio or nil)
	pon("MecaProgreso", progreso and math.floor(progreso.parte * 100) / 100 or nil)
	pon("MecaObra", build and build.id or nil)
	pon("MecaObraFin", build and build.finish or nil)
end

local function sendState(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local m = mechaData(data)
	updateDock(player, data, m)
	atributos(player, data, m)
	local build = buildOf(data)
	local mina = MecaMina.jinete(player)
	-- Para otros sistemas: talla del mecha montado (nil a pie) y del equipado.
	local mounted = riders[gunnerOf[player] or player]
	player:SetAttribute("MechaSize", mounted and (mounted.def.size or Config.sizeOf(m.equipped)) or nil)
	player:SetAttribute("MechaEquippedSize", m.equipped > 0 and Config.sizeOf(m.equipped) or nil)
	local driver = gunnerOf[player]
	local rider = riders[driver or player]
	local nextDef = Config.Mechas[m.tier + 1]
	eventRemote:FireClient(player, "State", {
		unlocked = m.tier > 0,
		tier = m.tier,
		equipped = m.equipped,
		paint = m.paint, -- la de los ocho del hangar
		pinturas = m.pinturas, -- la de cada uno de geoda: { [id] = n }. nil = todas de fábrica
		modo = rider and "titan" or mina and "mina" or false,
		puesto = MecaMina.puesto(data, m) or false, -- 1 a 8, o el id de uno de geoda
		mechaName = rider and rider.def.name or mina and Catalogo.nombre(mina.id) or m.equipped > 0 and Config.Mechas[m.equipped].name or false,
		gunner = driver ~= nil,                       -- vas de artillero en el mecha de otro
		fused = rider ~= nil and rider.gunner ~= nil, -- mecha combinado
		nextName = nextDef and nextDef.name or false,
		nextPrice = nextDef and nextDef.price or false,
		power = powerOf(driver or player),
		mounted = rider ~= nil or mina ~= nil,
		canFly = driver == nil and canFly(player),
		flying = driver == nil and rider ~= nil and rider.flying == true,
		hp = rider and rider.hp or 0,
		maxHp = rider and rider.maxHp or 0,
		kills = m.kills,
		ability = rider and rider.def.ability or m.equipped > 0 and Config.Mechas[m.equipped].ability or false,
		size = m.equipped > 0 and Config.sizeOf(m.equipped) or false,
		coins = data.coins,
		-- Obra en curso: segundos que faltan y total (el cliente sigue la cuenta atrás).
		build = build and { id = build.id, left = math.max(0, build.finish - os.time()), total = build.finish - build.start } or false,
	})
end

------------------------------------------------------------------ MONTAR
-- PILOTO SENTADO. Con cuerpo R15 el piloto conduce sentado, con las manos en las palancas:
-- se doblan sus articulaciones (lo ven todos) y el cliente para sus animaciones de andar.
-- Con R6 va de pie, como antes.
local SEAT_LIFT = 1.5 -- de la tarima de la cabina a la base de la raíz, sentado
local SIT_POSE = {
	LeftHip = CFrame.Angles(math.rad(85), 0, 0), RightHip = CFrame.Angles(math.rad(85), 0, 0),
	LeftKnee = CFrame.Angles(math.rad(-80), 0, 0), RightKnee = CFrame.Angles(math.rad(-80), 0, 0),
	LeftShoulder = CFrame.Angles(math.rad(60), 0, 0), RightShoulder = CFrame.Angles(math.rad(60), 0, 0),
	LeftElbow = CFrame.Angles(math.rad(25), 0, 0), RightElbow = CFrame.Angles(math.rad(25), 0, 0),
}

-- Altura de la base de la raíz del personaje sobre el suelo de la cabina.
local function seatLift(humanoid)
	if humanoid.RigType == Enum.HumanoidRigType.R15 then
		return SEAT_LIFT
	end
	return humanoid.HipHeight + 2 -- R6: de pie (HipHeight no incluye las piernas)
end

local function sitDown(rider, character)
	if rider.humanoid.RigType ~= Enum.HumanoidRigType.R15 then
		return
	end
	rider.pose = {}
	for _, d in character:GetDescendants() do
		local turn = d:IsA("Motor6D") and SIT_POSE[d.Name]
		if turn then
			table.insert(rider.pose, { motor = d, c0 = d.C0 })
			d.C0 = d.C0 * turn
		end
	end
end

local function restoreHumanoid(rider)
	local humanoid = rider.humanoid
	for _, joint in rider.pose or {} do
		if joint.motor.Parent then
			joint.motor.C0 = joint.c0
		end
	end
	rider.pose = nil
	if humanoid.Parent then
		humanoid.HipHeight = rider.origHip
		humanoid.WalkSpeed = rider.origSpeed
		humanoid.UseJumpPower = rider.origUseJumpPower
		humanoid.JumpHeight = rider.origJumpHeight
		humanoid.JumpPower = rider.origJumpPower
	end
	if rider.root.Parent then
		rider.root.Anchored = false
	end
end

-- Suelta al artillero de un mecha combinado: vuelve a ser un jugador a pie.
function releaseGunner(rider)
	local gunner = rider.gunner
	if not gunner then
		return
	end
	rider.gunner = nil
	gunnerOf[gunner] = nil
	if rider.gunnerWeld then
		rider.gunnerWeld:Destroy()
		rider.gunnerWeld = nil
	end
	for _, part in rider.gunnerParts or {} do
		if part.Parent then
			part.Massless = false
		end
	end
	rider.gunnerParts = nil
	local character = gunner.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid then
		humanoid.PlatformStand = false
	end
	if root then
		root.RootPriority = 0
		root.AssemblyLinearVelocity = Vector3.zero
	end
	combat("setEnabled", gunner, true)
	if gunner.Parent then
		sendState(gunner)
	end
end

-- Quita el mecha. shatter = true lo rompe en pedazos; si no, desaparece.
local function dismount(player, shatter)
	local rider = riders[player]
	if not rider then
		return
	end
	riders[player] = nil
	releaseGunner(rider)
	combat("setEnabled", player, true)
	restoreHumanoid(rider)
	if rider.weld then
		rider.weld:Destroy()
	end
	if rider.model.Parent then
		if shatter then
			Models.shatter(rider.model, rider.model:GetPivot().Position + UP * 8, 70, 5)
		else
			rider.model:Destroy()
		end
	end
	if player.Parent then
		sendState(player)
	end
end

-- CFrame de la raíz del personaje cuando el mecha está de pie sobre "ground".
local function riderRootCFrame(rider, ground)
	return ground * C(0, rider.rootHeight, 0)
end

local function groundUnder(rider)
	return rider.root.CFrame * C(0, -rider.rootHeight, 0)
end

-- Mete al jugador en la cabina de un mecha nuevo plantado en "ground".
local function mount(player, ground, fusion)
	MecaMina.guardar(player)
	local root, humanoid, character = rootOf(player)
	local data = DataService.get(player)
	if not root or not data or riders[player] then
		return nil
	end
	local m = mechaData(data)
	local tier = m.tier -- el mejor que tienes: decide a qué zonas puedes entrar
	local def = fusion and fusion.def or equippedDef(m)
	if not def then
		return nil
	end
	local model = Models.mecha(def)
	model.Name = "Mecha de " .. player.Name
	model:SetAttribute("OwnerUserId", player.UserId)
	local cockpit = model:GetAttribute("CockpitFloor")
	local scale = model:GetAttribute("Scale")
	local lift = seatLift(humanoid)
	local seated = humanoid.RigType == Enum.HumanoidRigType.R15
	local power = fusion and fusion.power or Config.mechaPower(Formulas.power(data), m.equipped)
	local rider = {
		player = player,
		model = model,
		base = model.PrimaryPart,
		root = root,
		humanoid = humanoid,
		def = def,
		tier = tier,
		origHip = humanoid.HipHeight,
		origSpeed = humanoid.WalkSpeed,
		origUseJumpPower = humanoid.UseJumpPower,
		origJumpHeight = humanoid.JumpHeight,
		origJumpPower = humanoid.JumpPower,
		rootHeight = cockpit + lift + root.Size.Y / 2,
		baseOffset = 0.2 * scale,
		hp = power * Ride.HP_FACTOR,
		maxHp = power * Ride.HP_FACTOR,
		reach = model:GetAttribute("DrillReach"),
		arm = model:GetAttribute("ArmOffset"),
		range = model:GetAttribute("Range"),
		drillY = model:GetAttribute("DrillY"),
		scale = scale,
		lastHit = 0,
		lastAbility = -1000,
		lastAttack = 0,
		lastDamaged = 0,
		lastSync = 0,
		busy = false,
		clash = nil,
		weld = nil,
		fusionPower = fusion and fusion.power or nil,
		gunner = nil,
	}
	humanoid:UnequipTools()
	humanoid.Sit = false
	humanoid.HipHeight = cockpit + (seated and SEAT_LIFT or rider.origHip)
	sitDown(rider, character)
	humanoid.WalkSpeed = Ride.WALK_SPEED * math.max(0.85, math.sqrt(scale))
	humanoid.UseJumpPower = false
	humanoid.JumpHeight = Ride.JUMP_HEIGHT * math.max(1, math.sqrt(scale))

	character:PivotTo(riderRootCFrame(rider, ground))
	model:PivotTo(ground * C(0, rider.baseOffset, 0))
	rider.weld = Models.weld(root, rider.base)
	model.Parent = folder
	CollectionService:AddTag(model, "Mecha")
	riders[player] = rider
	combat("setEnabled", player, false)
	sendState(player)
	return rider
end

-- Animación de llegada: el mecha cae del cielo sobre "ground" y el jugador sube.
local function summon(player, ground, after)
	local data = DataService.get(player)
	local root = rootOf(player)
	if not data or not root or busyPlayers[player] then
		return
	end
	busyPlayers[player] = true
	local def = equippedDef(mechaData(data))
	if not def then
		busyPlayers[player] = nil
		return
	end
	local ghost = Models.mecha(def)
	ghost.Name = "MechaLlegando"
	local base = ghost.PrimaryPart
	base.Anchored = true
	local offset = 0.2 * ghost:GetAttribute("Scale")
	ghost:PivotTo(ground * C(0, 320 + offset, 0))
	Models.setEmitters(ghost, "Thrust", true)
	ghost.Parent = folder
	CollectionService:AddTag(ghost, "Mecha")
	tween(base, 0.75, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { CFrame = ground * C(0, offset, 0) })
	task.delay(0.75, function()
		fireAll("Impact", ground.Position, 1)
		task.wait(0.35)
		ghost:Destroy()
		busyPlayers[player] = nil
		if not player.Parent then
			return
		end
		local rider = mount(player, ground)
		if rider and after then
			after(rider)
		end
	end)
end

------------------------------------------------------------------ VUELO (MUNDO ABIERTO)
-- El movimiento lo hace el cliente (el personaje es suyo); el servidor decide si puede,
-- enciende las toberas y avisa a todos con el atributo "Flying" del modelo.
local function setFlying(player, on)
	local rider = riders[player]
	if not rider or (rider.flying == true) == on then
		return
	end
	rider.flying = on
	rider.model:SetAttribute("Flying", on)
	Models.setEmitters(rider.model, "Thrust", on)
	eventRemote:FireClient(player, "Flight", on)
	if on then
		fireAll("Impact", groundUnder(rider).Position, 0.5 * math.max(rider.scale, 0.6))
	end
	sendState(player)
end

-- ¿Hay suelo justo debajo del mecha? (en el espacio solo se aterriza sobre algo, p. ej. una estación)
local function floorBelow(rider)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { rider.model, rider.player.Character }
	return workspace:Raycast(rider.root.Position, -UP * (rider.rootHeight + 30), params) ~= nil
end

local function onFly(player)
	local rider = riders[player]
	if not rider or rider.busy then
		return
	end
	if rider.flying and Config.inSpace(rider.root.Position) and not floorBelow(rider) then
		notify(player, "En el espacio no hay suelo: para volver pulsa Volver a tierra")
		return
	end
	if not rider.flying and not canFly(player) then
		notify(player, Config.FLY_SIZES[sizeOfPlayer(player)] and "Tu mecha solo puede volar en el mundo abierto y en el espacio"
			or "Solo los mechas XL y XXL pueden volar")
		return
	end
	setFlying(player, not rider.flying)
end

-- No hacen falta peanas: llamas al meca donde estés y lo guardas igual. En las minas y la plaza es el meca de mina
-- (MecaMina); en el mundo abierto y en el espacio, el gigante.
local function onCall(player)
	local here = rootOf(player)
	if not here or busyPlayers[player] then
		return
	end
	local rider = riders[player]
	if not rider and not inOpenWorld(player) and not Config.inSpace(here.Position) then
		if not MecaMina.guardar(player) then
			local _, motivo = MecaMina.montar(player)
			if motivo then
				notify(player, motivo)
			end
		end
		return
	end
	if rider then
		if rider.busy then
			notify(player, "Espera a que tu mecha termine la maniobra")
			return
		end
		if rider.flying then
			if Config.inSpace(rider.root.Position) and floorBelow(rider) then
				setFlying(player, false) -- sobre una estación: se posa y se guarda
			else
				notify(player, "Aterriza antes de guardar el mecha")
				return
			end
		end
		dismount(player, false)
		return
	end
	local data = DataService.get(player)
	local root, _, character = rootOf(player)
	if not data or not root then
		return
	end
	if mechaData(data).tier < 1 or data.drill < Config.UNLOCK_DRILL then
		notify(player, "Para pilotar en grande necesitas un meca y el taladro " .. Drills[Config.UNLOCK_DRILL].name)
		return
	end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local hit = workspace:Raycast(root.Position, -UP * 40, params)
	if not hit then
		notify(player, "Baja al suelo para llamar a tu mecha")
		return
	end
	local look = flat(root.CFrame.LookVector)
	look = look.Magnitude > 0.1 and look.Unit or Vector3.new(0, 0, -1)
	summon(player, CFrame.lookAt(hit.Position, hit.Position + look))
end

-- Embarque en la peana de la tienda: subes hasta la cabina por un rayo de luz, el mecha
-- se enciende y sales andando. El cliente pone la cámara y los efectos.
local function board(player, ground, fromDock)
	local data = DataService.get(player)
	local root, humanoid = rootOf(player)
	local def = data and equippedDef(mechaData(data))
	if not data or not root or not humanoid or not def or busyPlayers[player] or riders[player] then
		return
	end
	busyPlayers[player] = true
	humanoid:UnequipTools()
	root.Anchored = true
	-- El piloto trepa por el mecha, se sienta y gira la llave. Lo mueve cada cliente en su
	-- pantalla (más fluido que replicarlo); aquí solo se espera lo que dura.
	local m = mechaData(data)
	local climb = math.clamp(3 + def.scale * 0.45, 3.2, 5)
	local key = 1.5
	fireAll("Climb", player.UserId, ground, m.equipped, m.paint, climb, key)
	eventRemote:FireClient(player, "Board", ground, def.scale, climb + key + 1.9, false, climb, key)
	task.wait(climb + key)
	busyPlayers[player] = nil
	if not player.Parent or not root.Parent then
		return
	end
	local rider = mount(player, ground)
	if not rider then
		root.Anchored = false
		return
	end
	-- Arranque: propulsores, golpe en el suelo y un segundo de pose antes de soltarlo.
	rider.busy = true
	root.Anchored = true
	Models.setEmitters(rider.model, "Thrust", true)
	fireAll("Impact", ground.Position, 0.8 * math.max(def.scale, 0.6))
	task.wait(1.9)
	if riders[player] == rider then
		Models.setEmitters(rider.model, "Thrust", false)
		root.Anchored = false
		rider.busy = false
		-- Desde tu parcela, los XL y XXL no caben en tierra: en la misma animación despegan
		-- hacia el espacio.
		if fromDock and Config.FLY_SIZES[def.size] then
			MechaService.launchToSpace(player)
		end
	end
end

------------------------------------------------------------------ FUSIÓN DE MECHAS
-- Deshace la fusión: el piloto se queda con su mecha normal y el artillero baja a pie.
local function separate(driver)
	local rider = riders[driver]
	if not rider or rider.busy or not rider.gunner then
		return
	end
	if rider.flying then
		notify(driver, "Aterrizad antes de separar los mechas")
		return
	end
	local gunner = rider.gunner
	local ground = groundUnder(rider)
	local fraction = rider.hp / rider.maxHp
	dismount(driver, false)
	local again = mount(driver, ground)
	if again then
		again.hp = again.maxHp * fraction
		sendState(driver)
	end
	local root = rootOf(gunner)
	if root then
		root.CFrame = ground * C(14 * rider.scale + 8, 5, 0)
	end
	notify(driver, "Mechas separados")
	notify(gunner, "Mechas separados. Llama a tu mecha en una plataforma")
end

-- Combina los mechas de dos jugadores. Conduce el dueño del más fuerte; el otro ataca.
local function startFusion(a, b)
	local driver, gunner = a, b
	if powerOf(b) > powerOf(a) then
		driver, gunner = b, a
	end
	local dr, gr = riders[driver], riders[gunner]
	if not dr or not gr or dr.busy or gr.busy then
		return
	end
	busyPlayers[driver], busyPlayers[gunner] = true, true
	dr.busy, gr.busy = true, true
	dr.root.Anchored, gr.root.Anchored = true, true
	local ground = groundUnder(dr)
	local total = (powerOf(driver) + powerOf(gunner)) * Config.Fusion.POWER_BONUS
	local def = Config.fusedDef(dr.def, gr.def)
	local fraction = math.max(dr.hp / dr.maxHp, gr.hp / gr.maxHp)
	-- Cada pareja se junta a su manera, según la diferencia de tamaño.
	local style = Config.fusionStyle(dr.def, gr.def)
	fireAll("Fusion", ground.Position, dr.model, gr.model, def.scale, gr.def.glow, 1.8, style)
	Models.setEmitters(gr.model, "Thrust", true)
	Models.setEmitters(dr.model, "Thrust", true)
	local out = Enum.EasingDirection.Out
	if style == "backpack" then
		-- El pequeño salta por encima del grande y se acopla a su espalda.
		tween(gr.root, 1, Enum.EasingStyle.Quad, out, { CFrame = dr.root.CFrame * C(0, 22 * dr.def.scale, 10 * dr.def.scale) })
		task.wait(1.05)
		tween(gr.root, 0.7, Enum.EasingStyle.Back, Enum.EasingDirection.In, { CFrame = dr.root.CFrame * C(0, 4 * dr.def.scale, 5 * dr.def.scale) })
	elseif style == "twins" then
		-- Tamaños parecidos: suben a la vez, cada uno por un lado, y chocan en el centro.
		local centre = dr.root.CFrame + UP * 30 * def.scale
		local apart = 26 * def.scale
		tween(dr.root, 1, Enum.EasingStyle.Quad, out, { CFrame = centre * C(apart, 0, 0) * CFrame.Angles(0, math.rad(-90), 0) })
		tween(gr.root, 1, Enum.EasingStyle.Quad, out, { CFrame = centre * C(-apart, 0, 0) * CFrame.Angles(0, math.rad(90), 0) })
		task.wait(1.05)
		tween(dr.root, 0.7, Enum.EasingStyle.Quart, Enum.EasingDirection.In, { CFrame = centre })
		tween(gr.root, 0.7, Enum.EasingStyle.Quart, Enum.EasingDirection.In, { CFrame = centre })
	else
		-- El mecha del artillero despega y cae en picado sobre el del piloto.
		tween(gr.root, 1, Enum.EasingStyle.Quad, out, { CFrame = gr.root.CFrame + UP * 40 * def.scale })
		task.wait(1.05)
		tween(gr.root, 0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { CFrame = dr.root.CFrame + UP * 8 * def.scale })
	end
	task.wait(0.75)
	busyPlayers[driver], busyPlayers[gunner] = nil, nil
	local intact = riders[driver] == dr and riders[gunner] == gr and driver.Parent and gunner.Parent
	dismount(gunner, false)
	dismount(driver, false)
	if not intact then
		return
	end
	local rider = mount(driver, ground, { def = def, power = total })
	if not rider then
		return
	end
	rider.hp = rider.maxHp * fraction
	local root, humanoid, character = rootOf(gunner)
	if root then
		rider.gunner = gunner
		gunnerOf[gunner] = driver
		rider.model:SetAttribute("GunnerUserId", gunner.UserId)
		humanoid:UnequipTools()
		humanoid.Sit = false
		humanoid.PlatformStand = true
		rider.gunnerParts = {}
		for _, part in character:GetDescendants() do
			if part:IsA("BasePart") and not part.Massless then
				part.Massless = true
				table.insert(rider.gunnerParts, part)
			end
		end
		root.RootPriority = -1 -- la raíz del conjunto es la del piloto
		root.Anchored = false
		root.CFrame = rider.root.CFrame * C(2.6, 0, 0.6)
		rider.gunnerWeld = Models.weld(rider.root, root)
		combat("setEnabled", gunner, false)
		sendState(gunner)
		notify(gunner, "¡Fusión! Tú llevas los ataques y la habilidad")
	end
	sendState(driver)
	notify(driver, "¡Fusión! Tú mueves el mecha" .. (root and "" or ". Tu compañero no ha podido subir"))
	fireCrew(driver, "Board", ground, def.scale, 3, "¡FUSIÓN!")
	-- Pose de arranque del mecha combinado.
	rider.busy = true
	rider.root.Anchored = true
	Models.setEmitters(rider.model, "Thrust", true)
	fireAll("Impact", ground.Position, 1.2 * math.max(def.scale, 0.6))
	task.wait(2.6)
	if riders[driver] == rider then
		Models.setEmitters(rider.model, "Thrust", false)
		rider.root.Anchored = false
		rider.busy = false
	end
end

-- Un solo botón: separa si vais combinados, acepta si te han invitado, o invita al más cercano.
local function onCombine(player)
	if busyPlayers[player] then
		return
	end
	if gunnerOf[player] then
		separate(gunnerOf[player])
		return
	end
	local rider = riders[player]
	if not rider or rider.busy then
		return
	end
	if rider.gunner then
		separate(player)
		return
	end
	if rider.flying then
		notify(player, "Aterriza para combinar mechas")
		return
	end
	local now = os.clock()
	local function available(other)
		local r = riders[other]
		return r and not r.busy and not r.gunner and not r.flying and not busyPlayers[other]
			and (r.root.Position - rider.root.Position).Magnitude <= Config.Fusion.RANGE + r.range + rider.range
	end
	local invite = invites[player]
	invites[player] = nil
	if invite and now - invite.at < Config.Fusion.INVITE_SECONDS and invite.from.Parent and available(invite.from) then
		startFusion(invite.from, player)
		return
	end
	local best, bestDistance = nil, math.huge
	for other, r in riders do
		if other ~= player and available(other) then
			local d = (r.root.Position - rider.root.Position).Magnitude
			if d < bestDistance then
				best, bestDistance = other, d
			end
		end
	end
	if not best then
		notify(player, "Acércate al mecha de un amigo para combinar")
		return
	end
	invites[best] = { from = player, at = now }
	eventRemote:FireClient(best, "FusionAsk", player.DisplayName, Config.Fusion.INVITE_SECONDS)
	notify(player, "Petición de fusión enviada a " .. best.DisplayName)
end

------------------------------------------------------------------ VIAJES
-- Despega y aterriza en otra plataforma (subir al espacio, cambiar de sector o volver).
local function travel(rider, destination, up, title, airborne)
	if rider.busy or not destination then
		return
	end
	local player = rider.player
	-- Si iba volando, se para el vuelo del cliente antes de llevárselo: si no, al soltarlo
	-- al llegar su control de vuelo seguiría tirando hacia el sitio de antes.
	if rider.flying then
		setFlying(player, false)
	end
	rider.busy = true
	rider.travelling = true
	rider.root.Anchored = true
	-- Pase lo que pase (se baja, se cae el jugador o hay un error), el mecha no se queda
	-- bloqueado: a los 8 s se suelta sí o sí.
	task.delay(8, function()
		if riders[player] == rider and rider.travelling then
			warn("[MechaService] viaje sin terminar para", player.Name, "- se suelta el mecha")
			rider.travelling = false
			rider.busy = false
			if rider.root.Parent then
				rider.root.Anchored = false
			end
			Models.setEmitters(rider.model, "Thrust", false)
			sendState(player)
		end
	end)
	Models.setEmitters(rider.model, "Thrust", true)
	fireCrew(player, "Launch", up, 3.2)
	fireAll("Impact", groundUnder(rider).Position, 0.6)
	local start = rider.root.CFrame
	tween(rider.root, 3.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { CFrame = start + UP * (up and 600 or 250) })
	task.wait(3.2)
	if riders[player] ~= rider or not rider.root.Parent then
		return
	end
	local goal = riderRootCFrame(rider, destination)
	rider.root.CFrame = goal + UP * 260
	tween(rider.root, 1.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, { CFrame = goal })
	task.wait(1.3)
	if riders[player] ~= rider or not rider.root.Parent then
		return
	end
	Models.setEmitters(rider.model, "Thrust", false)
	rider.root.Anchored = false
	rider.busy = false
	rider.travelling = false
	if airborne then
		setFlying(player, true) -- llega volando y sigue volando: en el espacio no hay suelo
	else
		fireAll("Impact", destination.Position, 1)
	end
	notify(player, title)
	sendState(player) -- en el espacio cambia si puedes volar
end

-- Despegue al espacio de un XL / XXL. Quien gestione el mundo abierto puede registrar
-- MechaService.spaceDestination(player) -> CFrame del suelo donde aterriza; si no hay, va
-- al primer sector del espacio de este place o, si no existe, se queda volando alto.
function MechaService.launchToSpace(player)
	local rider = riders[player]
	if not rider or rider.busy or not Config.FLY_SIZES[rider.def.size or "M"] then
		return false
	end
	local goal = nil
	local pick = MechaService.spaceDestination
	if pick then
		local ok, result = pcall(pick, player)
		goal = ok and typeof(result) == "CFrame" and result or nil
	end
	goal = goal or padByKey[201]
	launchedToSpace:Fire(player)
	if goal then
		task.spawn(travel, rider, goal, true, "Rumbo al espacio", true)
	else
		setFlying(player, true)
		fireCrew(player, "Launch", true, 3.2)
	end
	return true
end

-- Volver a tierra desde el espacio (botón del cliente: en el espacio no hay plataformas).
-- Otro place puede registrar MechaService.groundDestination(player) -> CFrame del suelo (pies).
local function onReturn(player)
	local rider = riders[player]
	if not rider or rider.busy or not Config.inSpace(rider.root.Position) then
		return
	end
	local goal = nil
	local pick = MechaService.groundDestination
	if pick then
		local ok, result = pcall(pick, player)
		goal = ok and typeof(result) == "CFrame" and result or nil
	end
	goal = goal or padByKey.Launch
	if goal then
		task.spawn(travel, rider, goal, false, "De vuelta en tierra")
	end
end

------------------------------------------------------------------ OBJETIVOS
local function pickWeighted(list)
	local total = 0
	for _, item in list do
		total += item.weight
	end
	local roll = math.random() * total
	for _, item in list do
		roll -= item.weight
		if roll <= 0 then
			return item
		end
	end
	return list[1]
end

local function targetTitle(t)
	return string.format("%s  %s", t.def.id, NumberFormat(math.max(t.hp, 0)))
end

-- Crea un objetivo taladrable. def = nil elige uno al azar de la zona.
local function spawnTarget(zs, position, def, temporary)
	local zone = zs.zone
	def = def or pickWeighted(zone.targets)
	local model = Models.target(def, position, Random.new())
	local t = { model = model, def = def, zs = zs, position = position, hp = def.hp, radius = def.size / 2, temporary = temporary }
	local primary = model.PrimaryPart
	local topY = model:GetAttribute("TopY")
	Models.healthBar(primary, targetTitle(t), Vector3.new(0, topY + 8 - (primary.Position.Y - position.Y), 0), math.max(def.size * 0.9, 24))
	model:SetAttribute("FieldId", zone.id)
	model:SetAttribute("RockId", def.id)
	model:SetAttribute("HP", def.hp)
	model:SetAttribute("MaxHP", def.hp)
	model.Parent = zs.model
	CollectionService:AddTag(model, "MechaTarget")
	targets[model] = t
	return t
end

local function removeTarget(t)
	targets[t.model] = nil
	CollectionService:RemoveTag(t.model, "MechaTarget")
	if t.zs.eventTarget == t then
		t.zs.eventTarget = nil
	end
end

local damageTarget

local function onDrill(player, model)
	local rider = riders[player]
	local t = typeof(model) == "Instance" and targets[model]
	local data = DataService.get(player)
	if not rider or rider.busy or not t or not data then
		return
	end
	local now = os.clock()
	if now - rider.lastHit < (1 / Ride.HITS_PER_SECOND) * 0.8 then
		return
	end
	if flat(rider.root.Position - t.position).Magnitude > rider.range + t.radius then
		return
	end
	rider.lastHit = now
	local zone = t.zs.zone
	if rider.tier < zone.requiredMecha then
		if now - (rider.lastLockNotice or 0) > 3 then
			rider.lastLockNotice = now
			notify(player, string.format("%s: necesitas el mecha %s", zone.name, Config.Mechas[zone.requiredMecha].name))
		end
		return
	end
	damageTarget(player, t, powerOf(player))
end

-- Quita vida a un objetivo y, si se rompe, paga y lo hace pedazos.
function damageTarget(player, t, amount)
	local model = t.model
	local data = DataService.get(player)
	if not data or targets[model] ~= t then
		return
	end
	t.golpes = (t.golpes or 0) + math.clamp(t.hp, 0, amount) / math.max(powerOf(player), 1)
	t.hp -= amount
	if t.hp > 0 then
		model:SetAttribute("HP", t.hp)
		Models.setHealth(model.PrimaryPart, t.hp / t.def.hp, targetTitle(t))
		return
	end
	removeTarget(t)
	local paga = math.floor(math.max(t.golpes, 1) * Config.pagaGolpe(t.zs.zone) * (t.def.valueMult or 1))
	local gained = GameService.addCoins(player, data, paga)
	shareReward(player, paga)
	mechaData(data).broken += 1
	fireAll("TargetBroken", t.position + UP * t.radius, t.def.color, t.def.size)
	Models.shatter(model, t.position, 55, 4)
	notify(player, string.format("¡%s! +%s", t.def.id, NumberFormat(gained)))
	GameService.sync(player)
	if not t.temporary then
		local zs, position = t.zs, t.position
		task.delay(Config.TARGET_RESPAWN, function()
			spawnTarget(zs, position)
		end)
	end
end

------------------------------------------------------------------ ENEMIGOS
local function enemyTitle(e)
	local title = string.format("%s%s  ·  Poder %s", e.def.boss and "JEFE  ·  " or "", e.def.name, NumberFormat(e.def.power))
	if e.def.pilotName then
		title ..= "\nPiloto: " .. e.def.pilotName
	end
	return title
end

local spawnEnemy
function spawnEnemy(zs, def, home)
	local model = Models.mecha(def, def.scale, true)
	local s = def.scale
	local base = model.PrimaryPart
	model.Name = def.name
	local hrp = box(model, 4 * s, 4 * s, 3 * s, base.CFrame * C(0, 11 * s, 0), def.main,
		{ Name = "HumanoidRootPart", Transparency = 1, Anchored = false, CanQuery = false })
	Models.weld(hrp, base)
	model.PrimaryPart = hrp
	local humanoid = Instance.new("Humanoid")
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.HipHeight = 9.2 * s -- de la base de la raíz al suelo
	humanoid.WalkSpeed = 20 * math.max(0.8, math.sqrt(s))
	humanoid.MaxHealth = 1e9
	humanoid.Health = 1e9
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.Parent = model
	model:PivotTo(C(home + UP * 11.2 * s) * CFrame.Angles(0, math.random() * math.pi * 2, 0))
	local e = {
		model = model, def = def, zs = zs, home = home, humanoid = humanoid, hrp = hrp,
		hp = def.power * Combat.ENEMY_HP_FACTOR, maxHp = def.power * Combat.ENEMY_HP_FACTOR,
		reach = model:GetAttribute("DrillReach"), arm = model:GetAttribute("ArmOffset"),
		range = model:GetAttribute("Range"), drillY = model:GetAttribute("DrillY"),
		nextAttack = 0, strikeAt = nil, strikeTarget = nil, lastStrikeAt = nil, lastStrikeTarget = nil,
		nextWander = 0, busy = false, dead = false,
	}
	local bar = Models.healthBar(hrp, enemyTitle(e), Vector3.new(0, 20 * s + 4, 0), math.max(18, 26 * s))
	bar.MaxDistance = 260 + 200 * s
	-- En el espacio los mechas enemigos van volando: flotan sobre el suelo con las toberas
	-- encendidas y la pose de vuelo (atributo "Flying").
	if zs.zone.kind == "Sky" then
		-- En el espacio no hay suelo: vuelan libres en 3D (los mueve el servidor).
		e.flyer = true
		e.bob = math.random() * math.pi * 2
		model:SetAttribute("Flying", true)
		model:SetAttribute("AllowFloating", true)
		Models.setEmitters(model, "Thrust", true)
	end
	model:SetAttribute("Power", def.power)
	model:SetAttribute("ZoneId", zs.zone.id)
	model.Parent = folder
	hrp:SetNetworkOwner(nil)
	if e.flyer then
		hrp.Anchored = true
		e.lastStep = os.clock()
		e.goal = home
	end
	CollectionService:AddTag(model, "Mecha")
	CollectionService:AddTag(model, "MechaEnemy")
	enemies[model] = e
	return e
end

local destroyRider

local function damageRider(player, amount, fromPosition)
	local rider = riders[player]
	if not rider then
		return
	end
	rider.hp -= amount
	rider.lastDamaged = os.clock()
	if rider.hp <= 0 then
		destroyRider(player, fromPosition)
	else
		fireCrew(player, "Hurt")
		sendState(player)
	end
end

------------------------------------------------------------------ PILOTOS
local function spawnPilot(def, position, owner)
	local model, humanoid = Models.pilot(def)
	local power = math.max(1, math.floor(def.power / Combat.PILOT_POWER_DIVISOR))
	local hrp = model.PrimaryPart
	humanoid.WalkSpeed = Combat.PILOT_SPEED
	humanoid.MaxHealth = 1e9
	humanoid.Health = 1e9
	model:PivotTo(C(position + UP * 3))
	local p = {
		model = model, humanoid = humanoid, hrp = hrp, def = def, power = power, owner = owner,
		hp = power * Combat.PILOT_HP_FACTOR, maxHp = power * Combat.PILOT_HP_FACTOR,
		reward = math.floor(def.reward * Combat.PILOT_REWARD),
		nextAttack = os.clock() + 1, expires = os.clock() + Combat.PILOT_LIFETIME,
	}
	Models.healthBar(hrp, string.format("%s  ·  Poder %s", def.pilotName or "Piloto", NumberFormat(power)), Vector3.new(0, 5, 0), 9)
	model:SetAttribute("Power", power)
	model:SetAttribute("Reward", p.reward)
	model:SetAttribute("OwnerUserId", owner and owner.UserId or 0)
	model.Parent = folder
	hrp:SetNetworkOwner(nil)
	CollectionService:AddTag(model, "Mecha") -- para la animación de piernas
	CollectionService:AddTag(model, "MechaPilot")
	pilots[model] = p
	humanoid.Jump = true -- salta del asiento
	pilotSpawned:Fire(model, owner)
	return p
end

-- Asiento eyectable: sale disparado, abre el paracaídas, cae y el piloto sale.
local function ejectPilot(def, from, owner, groundY)
	task.spawn(function()
		local seat = Models.ejectionSeat(def)
		local primary = seat.PrimaryPart
		seat:PivotTo(C(from))
		Models.setEmitters(seat, "Flame", true)
		seat.Parent = folder
		fireAll("Eject", from)
		local apex = from + Vector3.new(math.random(-22, 22), 60, math.random(-22, 22))
		tween(primary, 0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out,
			{ CFrame = C(apex) * CFrame.Angles(math.rad(-20), math.random() * 6, 0) })
		task.wait(0.85)
		Models.setEmitters(seat, "Flame", false)
		Models.setChute(seat, true)
		local landing = Vector3.new(apex.X, groundY + 0.4, apex.Z)
		local fall = math.max((apex.Y - landing.Y) / 30, 0.6)
		tween(primary, fall, Enum.EasingStyle.Linear, Enum.EasingDirection.In, { CFrame = C(landing) })
		task.wait(fall)
		Models.setChute(seat, false)
		fireAll("SeatLand", landing)
		task.wait(0.6)
		local dummy = seat:FindFirstChild("Rider")
		if dummy then
			dummy:Destroy()
		end
		spawnPilot(def, landing + Vector3.new(3, 0, 0), owner)
		Debris:AddItem(seat, 10)
	end)
end

local function killPilot(player, p, through)
	if not pilots[p.model] then
		return
	end
	pilots[p.model] = nil
	local position = p.hrp.Position
	local data = DataService.get(player)
	if data then
		local gained = GameService.addCoins(player, data, p.reward)
		shareReward(player, p.reward)
		notify(player, "¡Piloto derrotado! +" .. NumberFormat(gained))
		GameService.sync(player)
	end
	if riders[player] and through ~= false then
		fireCrew(player, "DrillThrough", position, 10)
	end
	fireAll("PilotDefeated", position, p.def.main)
	Models.shatter(p.model, position - UP, 40, 4)
end

local function attackPilot(player, p)
	local root = rootOf(player)
	local data = DataService.get(player)
	if not root or not data or p.model:GetAttribute("CombatManaged") then
		return
	end
	local now = os.clock()
	local rider = riders[player]
	local distance = flat(root.Position - p.hrp.Position).Magnitude
	if rider then
		if rider.busy or now - rider.lastAttack < Combat.ATTACK_COOLDOWN or distance > rider.range then
			return
		end
		rider.lastAttack = now
		killPilot(player, p) -- un mecha contra un piloto a pie: lo atraviesa de un golpe
		return
	end
	-- A pie: daño normal con tu taladro (si el sistema de combate a pie no lo gestiona).
	local last = player:GetAttribute("MechaFootAttack") or 0
	if now - last < 0.4 or distance > 14 then
		return
	end
	player:SetAttribute("MechaFootAttack", now)
	p.hp -= Formulas.power(data)
	if p.hp <= 0 then
		killPilot(player, p)
	else
		Models.setHealth(p.hrp, p.hp / p.maxHp)
		fireAll("MechaHit", p.hrp.Position, p.def.glow, 0.3)
	end
end

------------------------------------------------------------------ COMBATE
-- Coloca a los dos mechas cara a cara con las puntas de los taladros tocándose.
local function align(rider, e)
	local origin = rider.root.Position
	local look = flat(e.hrp.Position - origin)
	look = look.Magnitude > 0.1 and look.Unit or flat(rider.root.CFrame.LookVector).Unit
	local right = look:Cross(UP)
	rider.root.Anchored = true
	rider.root.AssemblyLinearVelocity = Vector3.zero
	rider.root.CFrame = CFrame.lookAt(origin, origin + look)
	e.humanoid:MoveTo(e.hrp.Position)
	e.hrp.Anchored = true
	local spot = origin + look * (rider.reach + e.reach + 1) + right * (rider.arm + e.arm)
	-- Cada uno mantiene su altura: las puntas quedan casi a la misma (los dos taladros van a la cintura).
	local groundY = origin.Y - rider.rootHeight
	-- Si son de tamaños distintos, el pequeño salta con los propulsores hasta la altura
	-- del taladro del grande para que las dos puntas se toquen.
	local lift = e.drillY - rider.drillY
	if lift > 0 then
		rider.root.CFrame += UP * lift
		Models.setEmitters(rider.model, "Thrust", true)
	elseif lift < 0 then
		Models.setEmitters(e.model, "Thrust", true)
	end
	spot = Vector3.new(spot.X, groundY + 11.2 * e.def.scale + math.max(-lift, 0), spot.Z)
	e.hrp.CFrame = CFrame.lookAt(spot, spot - look)
	Models.setEmitters(rider.model, "Sparks", true)
	Models.setEmitters(e.model, "Sparks", true)
end

local function release(rider, e)
	if rider and rider.model.Parent then
		Models.setEmitters(rider.model, "Sparks", false)
		Models.setEmitters(rider.model, "Thrust", false)
		rider.root.Anchored = false
	end
	if e and e.model.Parent and not e.dead then
		Models.setEmitters(e.model, "Sparks", false)
		Models.setEmitters(e.model, "Thrust", e.flyer == true)
		e.hrp.Anchored = e.flyer == true -- los del espacio no tienen suelo: siguen anclados
		e.busy = false
		e.nextAttack = os.clock() + Combat.ENEMY_ATTACK_EVERY
	end
end

-- Tu mecha se rompe. Sales eyectado en tu asiento (o mueres, según la config).
function destroyRider(player, fromPosition)
	local rider = riders[player]
	if not rider then
		return
	end
	local root, humanoid = rider.root, rider.humanoid
	local position = rider.model:GetPivot().Position + UP * 12
	fireAll("MechaDestroyed", position, rider.def.main, 1)
	-- El taladro primero, en pedazos.
	local drill = rider.model:FindFirstChild("Drill")
	if drill then
		Models.shatter(drill, fromPosition or position, 60, 5)
	end
	dismount(player, true)
	mechaDestroyed:Fire(player, nil)
	notify(player, "¡Tu mecha ha quedado destrozado! Ve a una plataforma y llámalo otra vez")
	if not Ride.PLAYER_EJECTS then
		humanoid.Health = 0
		return
	end
	if not root.Parent then
		return
	end
	local seat = Models.ejectionSeat(rider.def)
	local dummy = seat:FindFirstChild("Rider")
	if dummy then
		dummy:Destroy()
	end
	local primary = seat.PrimaryPart
	primary.Massless = true
	seat:PivotTo(root.CFrame * C(0, -2.4, 0.4))
	primary.Anchored = false
	Models.weld(root, primary)
	Models.setEmitters(seat, "Flame", true)
	seat.Parent = folder
	eventRemote:FireClient(player, "Ejected")
	fireAll("Eject", root.Position)
	task.delay(1, function()
		if seat.Parent then
			Models.setEmitters(seat, "Flame", false)
			Models.setChute(seat, true)
		end
	end)
	Debris:AddItem(seat, 4.5)
	-- En el espacio no hay donde caer: tras el asiento eyectable vuelves a la base.
	if Config.inSpace(root.Position) and padByKey.Launch then
		task.delay(3, function()
			local back = rootOf(player)
			if back and not riders[player] then
				back.AssemblyLinearVelocity = Vector3.zero
				back.CFrame = padByKey.Launch * C(0, 6, 0)
			end
		end)
	end
end

-- through = false: revienta en el sitio (muerte por habilidad a distancia).
local function killEnemy(player, e, through)
	if e.dead then
		return
	end
	e.dead = true
	enemies[e.model] = nil
	CollectionService:RemoveTag(e.model, "MechaEnemy")
	local data = DataService.get(player)
	if data then
		local gained = GameService.addCoins(player, data, e.def.reward)
		shareReward(player, e.def.reward)
		mechaData(data).kills += 1
		notify(player, string.format("¡%s destruido! +%s", e.def.name, NumberFormat(gained)))
		GameService.sync(player)
	end
	local rider = riders[player]
	local center = e.hrp.Position
	if rider and through ~= false then
		-- Atraviesas al enemigo de lado a lado.
		rider.busy = true
		rider.root.Anchored = false
		fireCrew(player, "DrillThrough", center, 22 * e.def.scale)
		task.delay(0.6, function()
			if riders[player] == rider then
				rider.busy = false
			end
		end)
	end
	mechaDestroyed:Fire(player, e.def.id)
	local zs, def, home, model = e.zs, e.def, e.home, e.model
	local parents = e.parents -- mecha combinado: vuelven los dos de antes y saltan dos pilotos
	task.delay(0.3, function()
		if not model.Parent then
			return
		end
		local base = model:FindFirstChild("Base")
		local cockpit = (base and base.Position or center) + UP * (model:GetAttribute("CockpitFloor") + 2)
		local dummy = model:FindFirstChild("PilotDummy")
		if dummy then
			dummy:Destroy()
		end
		fireAll("MechaDestroyed", center, def.main, def.scale)
		Models.shatter(model, center - UP * 4, 80, 5)
		if zs.zone.kind == "Sky" then
			fireAll("Eject", cockpit) -- en el espacio el piloto sale disparado y se pierde
		elseif parents then
			for _, parent in parents do
				ejectPilot(parent.def, cockpit, player, zs.groundY)
			end
		else
			ejectPilot(def, cockpit, player, zs.groundY)
		end
	end)
	task.delay(def.boss and Config.BOSS_RESPAWN or Combat.ENEMY_RESPAWN, function()
		if parents then
			for _, parent in parents do
				spawnEnemy(zs, parent.def, parent.home)
			end
		else
			spawnEnemy(zs, def, home)
		end
	end)
end

-- Gran diferencia de nivel: sin cambio de cámara, 2 s de choque y se rompe tu taladro.
local function overpower(player, rider, e)
	rider.busy = true
	e.busy = true
	e.strikeAt = nil
	align(rider, e)
	fireAll("Overpower", rider.model, e.model, Combat.OVERPOWER_SECONDS)
	task.delay(Combat.OVERPOWER_SECONDS, function()
		local still = riders[player] == rider
		release(still and rider or nil, e)
		if still then
			destroyRider(player, e.hrp.Parent and e.hrp.Position or nil)
		end
	end)
end

local function endClash(player, won)
	local rider = riders[player]
	local clash = rider and rider.clash
	if not clash then
		return
	end
	rider.clash = nil
	clash.done = true
	local e = clash.enemy
	fireCrew(player, "ClashEnd", won)
	fireAll("ClashFx", false, rider.model, e.model)
	if won then
		Models.setEmitters(rider.model, "Sparks", false)
		Models.setEmitters(rider.model, "Thrust", false)
		rider.busy = false
		if e.model.Parent then
			killEnemy(player, e)
		else
			rider.root.Anchored = false
		end
	else
		release(rider, e)
		rider.busy = false
		damageRider(player, rider.maxHp * Combat.CLASH_LOSE_DAMAGE, e.hrp.Parent and e.hrp.Position or nil)
	end
end

-- Los dos han atacado a la vez: choque de taladros con quick time.
local function startClash(player, rider, e)
	rider.busy = true
	e.busy = true
	e.strikeAt = nil
	align(rider, e)
	local now = os.clock()
	local required = Config.clashPresses(powerOf(player), e.def.power)
	local clash = {
		enemy = e, required = required, presses = 0, lastPress = 0, done = false,
		opensAt = now + Combat.CLASH_INTRO,
		endsAt = now + Combat.CLASH_INTRO + Combat.CLASH_SECONDS,
	}
	rider.clash = clash
	fireCrew(player, "ClashStart", rider.model, e.model, required, Combat.CLASH_INTRO, Combat.CLASH_SECONDS)
	fireAll("ClashFx", true, rider.model, e.model)
	task.delay(Combat.CLASH_INTRO + Combat.CLASH_SECONDS + 0.15, function()
		if clash.done then
			return
		end
		local current = riders[player]
		if current and current.clash == clash then
			endClash(player, false)
		else
			clash.done = true
			release(nil, e) -- el jugador se fue en mitad del choque
		end
	end)
end

local function onClashPress(player)
	local rider = riders[player]
	local clash = rider and rider.clash
	if not clash then
		return
	end
	local now = os.clock()
	if now < clash.opensAt or now > clash.endsAt or now - clash.lastPress < 1 / Combat.MAX_PRESS_RATE then
		return
	end
	clash.lastPress = now
	clash.presses += 1
	if clash.presses >= clash.required then
		endClash(player, true)
	end
end

------------------------------------------------------------------ MECHA CONTRA JUGADOR A PIE
-- Si el combate a pie dice que se pueden pegar (los dos con PvP activado y en mundo
-- abierto), el mecha arrasa a quien esté a pie dentro del golpe. Sin CombatService.canPvp
-- no hace nada.
local function pvpSweep(player, rider, centre, radius)
	if not CombatService or not CombatService.canPvp then
		return
	end
	for _, other in Players:GetPlayers() do
		if other ~= player and not riders[other] and not busyPlayers[other] then
			local root, humanoid = rootOf(other)
			if root and humanoid and humanoid.Health > 0 and flat(root.Position - centre).Magnitude <= radius
				and math.abs(root.Position.Y - centre.Y) < radius + 40 and combat("canPvp", player, other) == true then
				fireAll("MechaHit", root.Position, rider.def.glow, 0.5, rider.model, other.Character)
				humanoid.Health = 0
				combat("pvpKill", player, other, true)
			end
		end
	end
end

local function onAttack(player, model)
	if typeof(model) ~= "Instance" then
		return
	end
	if pilots[model] then
		attackPilot(player, pilots[model])
		return
	end
	local rider = riders[player]
	local e = enemies[model]
	if not rider or rider.busy or not e or e.busy or e.dead then
		return
	end
	local now = os.clock()
	if now - rider.lastAttack < Combat.ATTACK_COOLDOWN then
		return
	end
	if flat(rider.root.Position - e.hrp.Position).Magnitude > rider.range + e.arm then
		return
	end
	rider.lastAttack = now
	pvpSweep(player, rider, e.hrp.Position, rider.range * 0.5)
	local power = powerOf(player)
	if Config.isOverpowered(power, e.def.power) then
		overpower(player, rider, e)
		return
	end
	-- ¿Ha atacado el enemigo a la vez? (está a punto de golpear o acaba de hacerlo)
	local aboutToStrike = e.strikeAt and e.strikeTarget == player and e.strikeAt - now <= Combat.CLASH_WINDOW
	local justStruck = e.lastStrikeAt and e.lastStrikeTarget == player and now - e.lastStrikeAt <= Combat.CLASH_WINDOW
	if aboutToStrike or justStruck then
		e.lastStrikeAt = nil
		startClash(player, rider, e)
		return
	end
	e.hp -= power
	fireAll("MechaHit", e.hrp.Position, e.def.glow, e.def.scale, rider.model, e.model)
	if e.hp <= 0 then
		killEnemy(player, e)
	else
		Models.setHealth(e.hrp, e.hp / e.maxHp)
	end
end

------------------------------------------------------------------ HABILIDADES
-- Cada mecha tiene su habilidad (Config.Abilities). El servidor decide a quién da.
local function abilityHits(def, rider, origin, dir)
	local unit = rider.range
	local right = dir:Cross(UP)
	local function inShape(position, radius)
		local offset = flat(position - origin)
		if def.shape == "line" then
			local along = offset:Dot(dir)
			local side = math.abs(offset:Dot(right))
			return along > -radius and along < def.length * unit + radius and side < def.width * unit / 2 + radius
		elseif def.shape == "circle" then
			return offset.Magnitude < def.radius * unit + radius
		elseif def.shape == "chain" then
			return offset.Magnitude < def.range * unit + radius
		end
		local centre = origin + dir * def.length * unit -- vortex
		return flat(position - centre).Magnitude < def.radius * unit + radius
	end
	local hitEnemies, hitTargets, hitPilots = {}, {}, {}
	for _, e in enemies do
		if not e.dead and not e.busy and inShape(e.hrp.Position, e.arm) then
			table.insert(hitEnemies, e)
		end
	end
	for _, p in pilots do
		if inShape(p.hrp.Position, 3) then
			table.insert(hitPilots, p)
		end
	end
	if def.shape ~= "chain" then
		for _, t in targets do
			if inShape(t.position, t.radius) and rider.tier >= t.zs.zone.requiredMecha then
				table.insert(hitTargets, t)
			end
		end
	end
	if def.shape == "chain" then
		-- Solo los más cercanos, hasta "count".
		table.sort(hitEnemies, function(a, b)
			return (a.hrp.Position - origin).Magnitude < (b.hrp.Position - origin).Magnitude
		end)
		for i = #hitEnemies, def.count + 1, -1 do
			table.remove(hitEnemies, i)
		end
	end
	return hitEnemies, hitTargets, hitPilots
end

local function abilityStrike(player, rider, def, origin, dir)
	local power = powerOf(player)
	local hitEnemies, hitTargets, hitPilots = abilityHits(def, rider, origin, dir)
	local points = {}
	for _, e in hitEnemies do
		local strong = Config.isOverpowered(power, e.def.power)
		e.hp -= power * def.mult * (strong and Config.OVERPOWERED_MULT or 1)
		table.insert(points, e.hrp.Position)
		if not strong then
			e.strikeAt = nil -- le corta el golpe y lo deja aturdido
			e.nextAttack = math.max(e.nextAttack, os.clock() + def.stagger)
		end
		if e.hp <= 0 then
			killEnemy(player, e, false)
		else
			Models.setHealth(e.hrp, e.hp / e.maxHp)
		end
	end
	for _, p in hitPilots do
		table.insert(points, p.hrp.Position)
		killPilot(player, p, false)
	end
	for _, t in hitTargets do
		table.insert(points, t.position + UP * t.radius)
		damageTarget(player, t, power * def.mult)
	end
	return points
end

local function onAbility(player, aim)
	local rider = riders[player]
	local def = rider and Config.Abilities[rider.def.ability]
	if not rider or rider.busy or not def then
		return
	end
	local now = os.clock()
	if now - rider.lastAbility < def.cooldown * 0.95 then
		return
	end
	rider.lastAbility = now
	local dir = typeof(aim) == "Vector3" and flat(aim) or flat(rider.root.CFrame.LookVector)
	if dir.Magnitude < 0.1 or dir.Magnitude ~= dir.Magnitude then
		dir = flat(rider.root.CFrame.LookVector)
	end
	dir = dir.Unit
	local origin = groundUnder(rider).Position
	local unit = rider.range
	local key = rider.def.ability
	pvpSweep(player, rider, origin + dir * unit * 0.6, unit * 1.2)

	if def.shape == "vortex" then
		-- Primero atrae a los enemigos hacia el agujero y luego estalla.
		local centre = origin + dir * def.length * unit
		fireAll("Ability", rider.model, key, origin, dir, unit, {})
		local caught = abilityHits(def, rider, origin, dir)
		for _ = 1, 8 do
			task.wait(0.1)
			for _, e in caught do
				if not e.dead and not e.busy and e.hrp.Parent and not Config.isOverpowered(powerOf(player), e.def.power) then
					local position = e.hrp.Position
					local pull = flat(centre - position) * 0.2
					e.strikeAt = nil
					e.hrp.CFrame = e.hrp.CFrame + pull
				end
			end
		end
		if riders[player] ~= rider then
			return
		end
		local points = abilityStrike(player, rider, def, origin, dir)
		fireAll("AbilityHit", key, centre, unit, points)
	else
		local points = abilityStrike(player, rider, def, origin, dir)
		fireAll("Ability", rider.model, key, origin, dir, unit, points)
		for tick = 2, def.ticks or 1 do
			task.delay((tick - 1) * def.interval, function()
				if riders[player] == rider and not rider.busy then
					local at = def.dash and origin or groundUnder(rider).Position
					fireAll("AbilityHit", key, at, unit, abilityStrike(player, rider, def, at, dir))
				end
			end)
		end
	end
	-- Mecha combinado: medio segundo después cae el golpe del compañero.
	local second = def.combo and Config.Abilities[def.combo]
	if second then
		task.delay(def.comboDelay or 0.5, function()
			if riders[player] ~= rider or rider.busy then
				return
			end
			local at = groundUnder(rider).Position
			local strike = table.clone(second)
			strike.mult = second.mult * (def.comboMult or 0.7)
			fireAll("Ability", rider.model, def.combo, at, dir, unit, abilityStrike(player, rider, strike, at, dir), true)
		end)
	end
	-- Enemigos a pie que pille por medio: su habilidad equivalente, con el poder del mecha.
	if def.hook then
		combat("useAbility", player, def.hook, origin, dir, powerOf(player))
	end
end

-- El enemigo termina su aviso y golpea.
local function resolveStrike(e, now)
	local player = e.strikeTarget
	e.strikeAt = nil
	e.nextAttack = now + Combat.ENEMY_ATTACK_EVERY
	local rider = player and riders[player]
	if not rider or rider.busy then
		return
	end
	local gap = rider.root.Position - e.hrp.Position
	if (e.flyer and gap.Magnitude or flat(gap).Magnitude) > e.range * 1.15 + rider.arm then
		return
	end
	if Config.isOverpowered(powerOf(player), e.def.power) then
		overpower(player, rider, e)
		return
	end
	e.lastStrikeAt = now
	e.lastStrikeTarget = player
	fireAll("MechaHit", rider.root.Position - UP * 6, e.def.glow, rider.scale, e.model, rider.model)
	damageRider(player, e.def.power, e.hrp.Position)
end

------------------------------------------------------------------ IA
local function nearestRider(position, range)
	local best, bestDistance = nil, range
	for player, rider in riders do
		if not rider.busy and rider.root.Parent then
			local d = (rider.root.Position - position).Magnitude
			if d < bestDistance then
				best, bestDistance = player, d
			end
		end
	end
	return best, bestDistance
end

-- FUSIÓN DE ENEMIGOS (zonas con enemyFusion). Un mecha tocado llama a otro de su zona:
-- los dos quedan invulnerables (busy), hacen su animación según sus tamaños y en su lugar
-- aparece un mecha combinado con el poder y la recompensa de los dos.
local lastEnemyFusion = {} -- [id de zona] = os.clock() de la última
local function tryEnemyFusion(e, now)
	local rules = Config.EnemyFusion
	local zone = e.zs.zone
	if not zone.enemyFusion or e.def.boss or e.def.fused or e.hp > e.maxHp * rules.HP_TRIGGER
		or now - (lastEnemyFusion[zone.id] or -1000) < rules.COOLDOWN then
		return false
	end
	local partner, best = nil, rules.RANGE
	for _, other in enemies do
		if other ~= e and other.zs == e.zs and not other.dead and not other.busy and not other.strikeAt
			and not other.def.boss and not other.def.fused and other.model.Parent then
			local d = (other.hrp.Position - e.hrp.Position).Magnitude
			if d < best then
				partner, best = other, d
			end
		end
	end
	if not partner then
		return false
	end
	lastEnemyFusion[zone.id] = now
	-- El cuerpo lo pone el más fuerte.
	local body, mate = e, partner
	if partner.def.power > e.def.power then
		body, mate = partner, e
	end
	local def = Config.fusedEnemyDef(body.def, mate.def)
	local style = Config.fusionStyle(body.def, mate.def)
	local seconds = rules.SECONDS
	for _, one in { body, mate } do
		one.busy = true -- invulnerable: ni golpes ni habilidades le hacen nada
		one.strikeAt = nil
		one.humanoid:MoveTo(one.hrp.Position)
		one.hrp.Anchored = true
		Models.setEmitters(one.model, "Thrust", true)
		Models.setHealth(one.hrp, one.hp / one.maxHp, "COMBINÁNDOSE")
	end
	local spot = body.hrp.Position
	local ground = Vector3.new(spot.X, spot.Y - 11.2 * body.def.scale, spot.Z)
	fireAll("Fusion", ground, body.model, mate.model, def.scale, mate.def.glow, seconds, style)
	for player, rider in riders do
		if (rider.root.Position - spot).Magnitude < 900 then
			notify(player, "¡Dos mechas enemigos se están combinando!")
		end
	end
	task.spawn(function()
		local out = Enum.EasingDirection.Out
		local rise = seconds * 0.58
		local close = seconds - rise
		local bodyCF, mateCF = body.hrp.CFrame, mate.hrp.CFrame
		if style == "backpack" then
			tween(mate.hrp, rise, Enum.EasingStyle.Quad, out, { CFrame = bodyCF * C(0, 22 * body.def.scale, 10 * body.def.scale) })
			task.wait(rise)
			tween(mate.hrp, close, Enum.EasingStyle.Back, Enum.EasingDirection.In, { CFrame = bodyCF * C(0, 4 * body.def.scale, 5 * body.def.scale) })
		elseif style == "twins" then
			local centre = bodyCF + UP * 30 * def.scale
			local apart = 26 * def.scale
			tween(body.hrp, rise, Enum.EasingStyle.Quad, out, { CFrame = centre * C(apart, 0, 0) * CFrame.Angles(0, math.rad(-90), 0) })
			tween(mate.hrp, rise, Enum.EasingStyle.Quad, out, { CFrame = centre * C(-apart, 0, 0) * CFrame.Angles(0, math.rad(90), 0) })
			task.wait(rise)
			tween(body.hrp, close, Enum.EasingStyle.Quart, Enum.EasingDirection.In, { CFrame = centre })
			tween(mate.hrp, close, Enum.EasingStyle.Quart, Enum.EasingDirection.In, { CFrame = centre })
		else
			tween(mate.hrp, rise, Enum.EasingStyle.Quad, out, { CFrame = mateCF + UP * 40 * def.scale })
			task.wait(rise)
			tween(mate.hrp, close, Enum.EasingStyle.Quad, Enum.EasingDirection.In, { CFrame = bodyCF + UP * 8 * def.scale })
		end
		task.wait(close + 0.05)
		for _, one in { body, mate } do
			one.dead = true
			enemies[one.model] = nil
			CollectionService:RemoveTag(one.model, "MechaEnemy")
			one.model:Destroy()
		end
		local fused = spawnEnemy(e.zs, def, ground)
		fused.parents = { { def = body.def, home = body.home }, { def = mate.def, home = mate.home } }
		fused.home = body.home
		-- Pose de llegada: un segundo más sin poder recibir daño ni atacar.
		fused.busy = true
		fireAll("Impact", ground, 1.2 * math.max(def.scale, 0.6))
		task.wait(1)
		fused.busy = false
		fused.nextAttack = os.clock() + 0.6
	end)
	return true
end

-- Enemigo volador (espacio): se mueve en 3D hacia su objetivo con un tween corto por paso,
-- se queda a su distancia de ataque y se mece en el sitio.
local function flyEnemy(e, goal, face, now)
	local dt = math.clamp(now - (e.lastStep or now), 0.05, 0.4)
	e.lastStep = now
	local position = e.hrp.Position
	local s = e.def.scale
	local speed = 34 * math.max(0.8, math.sqrt(s))
	local offset = goal - position
	local step = offset.Magnitude > speed * dt and offset.Unit * speed * dt or offset
	local bob = Vector3.new(0, math.sin(now * 1.3 + e.bob) * 0.8 * s, 0)
	local nextPosition = position + step + bob * dt
	local look = flat((face or (position + step)) - position)
	if look.Magnitude < 0.1 then
		look = flat(e.hrp.CFrame.LookVector)
	end
	if look.Magnitude < 0.1 then
		look = Vector3.new(0, 0, -1)
	end
	-- Se inclina hacia donde va, como un mecha volando de verdad.
	local tilt = math.clamp(step.Magnitude / (speed * dt + 0.01), 0, 1) * 0.25
	local cf = CFrame.lookAt(nextPosition, nextPosition + look.Unit) * CFrame.Angles(-tilt, 0, 0)
	TweenService:Create(e.hrp, TweenInfo.new(dt, Enum.EasingStyle.Linear), { CFrame = cf }):Play()
end

local function stepFlyer(e, now)
	local position = e.hrp.Position
	if e.strikeAt then
		if now >= e.strikeAt then
			resolveStrike(e, now)
		end
		return
	end
	local farFromHome = (position - e.home).Magnitude > Combat.ENEMY_LEASH * 1.5
	local player = not farFromHome and nearestRider(position, Combat.ENEMY_AGGRO) or nil
	local rider = player and riders[player]
	if not rider then
		if now >= e.nextWander or (e.goal - position).Magnitude < 4 then
			e.nextWander = now + math.random(4, 8)
			local r = math.floor(60 * math.max(1, e.def.scale))
			e.goal = e.home + Vector3.new(math.random(-r, r), math.random(-r, r) * 0.5, math.random(-r, r))
		end
		flyEnemy(e, e.goal, nil, now)
		return
	end
	if tryEnemyFusion(e, now) then
		return
	end
	local targetPosition = rider.root.Position
	local away = flat(position - targetPosition)
	away = away.Magnitude > 0.1 and away.Unit or flat(rider.root.CFrame.LookVector).Unit
	-- Se coloca a su distancia de golpe, a la altura del objetivo.
	flyEnemy(e, targetPosition + away * e.range * 0.7, targetPosition, now)
	if (targetPosition - position).Magnitude <= e.range * 1.05 and now >= e.nextAttack then
		e.strikeAt = now + Combat.ENEMY_WINDUP
		e.strikeTarget = player
		fireAll("Windup", e.model, Combat.ENEMY_WINDUP)
	end
end

local function stepEnemy(e, now)
	if e.dead or e.busy or not e.model.Parent then
		return
	end
	if e.flyer then
		stepFlyer(e, now)
		return
	end
	local position = e.hrp.Position
	if e.strikeAt then
		if now >= e.strikeAt then
			resolveStrike(e, now)
		end
		return
	end
	local farFromHome = flat(position - e.home).Magnitude > Combat.ENEMY_LEASH
	local player = not farFromHome and nearestRider(position, Combat.ENEMY_AGGRO) or nil
	local rider = player and riders[player]
	if not rider then
		if now >= e.nextWander then
			e.nextWander = now + math.random(4, 8)
			e.humanoid:MoveTo(e.home + Vector3.new(math.random(-45, 45), 0, math.random(-45, 45)))
		end
		return
	end
	if tryEnemyFusion(e, now) then
		return
	end
	local targetPosition = rider.root.Position
	local distance = flat(targetPosition - position).Magnitude
	if distance > e.range * 0.8 then
		e.humanoid:MoveTo(Vector3.new(targetPosition.X, position.Y, targetPosition.Z))
		return
	end
	e.humanoid:MoveTo(position)
	local look = flat(targetPosition - position)
	if look.Magnitude > 0.1 then
		e.hrp.CFrame = CFrame.lookAt(position, position + look)
	end
	if now >= e.nextAttack then
		e.strikeAt = now + Combat.ENEMY_WINDUP
		e.strikeTarget = player
		fireAll("Windup", e.model, Combat.ENEMY_WINDUP)
	end
end

local function stepPilot(p, now)
	local model = p.model
	if not model.Parent then
		pilots[model] = nil
		return
	end
	if model:GetAttribute("CombatManaged") then
		return -- lo lleva el sistema de combate a pie
	end
	if now >= p.expires then
		pilots[model] = nil
		fireAll("PilotDefeated", p.hrp.Position, p.def.accent)
		model:Destroy()
		return
	end
	local target, targetRoot, targetHumanoid = nil, nil, nil
	local best = 400
	for _, player in Players:GetPlayers() do
		local root, humanoid = rootOf(player)
		if root then
			local d = (root.Position - p.hrp.Position).Magnitude
			if player == p.owner then
				d *= 0.25 -- prefiere a quien le derribó
			end
			if d < best then
				best, target, targetRoot, targetHumanoid = d, player, root, humanoid
			end
		end
	end
	if not target or not targetRoot or not targetHumanoid then
		return
	end
	local rider = riders[target]
	local goal = rider and groundUnder(rider).Position or targetRoot.Position
	local distance = flat(goal - p.hrp.Position).Magnitude
	if distance > (rider and 10 + rider.arm or 5) then
		p.humanoid:MoveTo(goal)
		return
	end
	if now >= p.nextAttack then
		p.nextAttack = now + Combat.PILOT_ATTACK_EVERY
		fireAll("MechaHit", p.hrp.Position + p.hrp.CFrame.LookVector * 2, p.def.glow, 0.3)
		if rider then
			if not rider.busy then
				damageRider(target, p.power, p.hrp.Position)
			end
		else
			targetHumanoid:TakeDamage(Combat.PILOT_DAMAGE)
		end
	end
end

local function stepRiders(now, dt)
	for player, rider in riders do
		if not rider.root.Parent or not rider.model.Parent then
			dismount(player, false)
		elseif not rider.busy then
			if rider.flying and not canFly(player) then
				setFlying(player, false) -- ha salido del mundo abierto
			end
			-- Cada sector del espacio pide su mecha: si te metes en uno que no te toca, te
			-- lleva volando a la entrada del último que sí puedes visitar.
			if now >= (rider.gateAt or 0) then
				rider.gateAt = now + 1
				local zone = Config.skyZoneAt(rider.root.Position)
				if zone and rider.tier < zone.requiredMecha then
					local best = nil
					for _, other in Config.Zones do
						if other.kind == "Sky" and other.requiredMecha <= rider.tier and (not best or other.slot > best.slot) then
							best = other
						end
					end
					notify(player, string.format("Para entrar en %s necesitas el mecha %s", zone.name, Config.Mechas[zone.requiredMecha].name))
					local back = best and padByKey[best.id] or padByKey.Launch
					if back then
						task.spawn(travel, rider, back, best ~= nil, best and best.name or "De vuelta en tierra", best ~= nil)
					end
				end
			end
			if rider.hp < rider.maxHp and now - rider.lastDamaged > Ride.REGEN_DELAY then
				rider.hp = math.min(rider.maxHp, rider.hp + rider.maxHp * Ride.REGEN_PER_SECOND * dt)
				if now - rider.lastSync > 1 then
					rider.lastSync = now
					sendState(player)
				end
			end
		end
	end
	-- Quien se caiga de un asteroide vuelve a la plataforma de ese sector.
	for _, player in Players:GetPlayers() do
		local root = rootOf(player)
		local rider = riders[player]
		-- (volando no: en el mundo abierto se pasa por debajo de los sectores a propósito)
		if root and not gunnerOf[player] and not (rider and (rider.busy or rider.flying)) then
			for _, zs in zoneState do
				if zs.zone.kind == "Sky" then
					local offset = zs.cf:PointToObjectSpace(root.Position)
					if offset.Y < -140 and offset.Y > -700 and math.abs(offset.X) < zs.half + 300 and math.abs(offset.Z) < zs.half + 300 then
						local back = padByKey.Launch -- sin suelo en el espacio: de vuelta a la base
						if back then
							root.AssemblyLinearVelocity = Vector3.zero
							root.CFrame = rider and riderRootCFrame(rider, back) or back * C(0, 6, 0)
						end
						break
					end
				end
			end
		end
	end
end

------------------------------------------------------------------ EVENTOS DE ZONA
-- Cada zona tiene su evento (Config.Zones[..].event) para que no sean todas iguales.
local function randomSpot(zs, margin)
	local limit = zs.half - margin
	for _ = 1, 40 do
		local p = (zs.cf * C(math.random(-limit, limit), 0, math.random(-limit, limit))).Position
		local free = true
		for _, t in targets do
			if t.zs == zs and flat(t.position - p).Magnitude < t.radius + 40 then
				free = false
				break
			end
		end
		for _, pad in pads do
			if flat(pad.ground.Position - p).Magnitude < 70 then
				free = false
				break
			end
		end
		if free then
			if zs.zone.kind == "Sky" then
				p += Vector3.new(0, math.random(-30, 30) / 100 * zs.half, 0) -- flota a cualquier altura
			end
			return p
		end
	end
	return nil
end

local function ridersIn(zs)
	local list = {}
	for player, rider in riders do
		local offset = zs.cf:PointToObjectSpace(rider.root.Position)
		if math.abs(offset.X) < zs.half and math.abs(offset.Z) < zs.half and math.abs(offset.Y) < 400 then
			table.insert(list, player)
		end
	end
	return list
end

local function runEvent(zs)
	local event = zs.zone.event
	local players = ridersIn(zs)
	if #players == 0 or zs.eventTarget then
		return -- sin nadie en la zona no pasa nada; y de uno en uno
	end
	local spot = randomSpot(zs, 60)
	if not spot then
		return
	end
	for _, player in players do
		notify(player, event.announce)
	end
	if event.kind == "meteor" then
		-- Cae cerca de un jugador al azar: marco rojo de aviso y 2,5 s para apartarse.
		local victim = riders[players[math.random(#players)]]
		local near = groundUnder(victim).Position + Vector3.new(math.random(-50, 50), 0, math.random(-50, 50))
		local offset = zs.cf:PointToObjectSpace(near)
		if math.abs(offset.X) < zs.half - 40 and math.abs(offset.Z) < zs.half - 40 then
			spot = Vector3.new(near.X, spot.Y, near.Z)
		end
		fireAll("MeteorWarn", spot, event.radius, 2.5, event.target.top)
		task.wait(2.5)
		fireAll("Impact", spot, 1.4)
		for _, player in ridersIn(zs) do
			local rider = riders[player]
			if rider and not rider.busy and flat(rider.root.Position - spot).Magnitude < event.radius then
				damageRider(player, rider.maxHp * event.damage, spot)
			end
		end
	end
	local t = spawnTarget(zs, spot, event.target, true)
	zs.eventTarget = t
	task.delay(event.lifetime, function()
		if targets[t.model] == t then
			removeTarget(t)
			fireAll("TargetBroken", t.position + UP * t.radius, t.def.top, t.def.size * 0.5)
			t.model:Destroy()
		end
	end)
end

------------------------------------------------------------------ PLATAFORMAS
-- mode: "Hangar" (llamar / guardar) o "Travel" (despegar hacia destination).
-- key: nombre con el que otras plataformas llegan a esta. text: botón cuando vas montado.
local function registerPad(slab, mode, key, zone, destination, text, radius)
	slab:SetAttribute("Mode", mode)
	slab:SetAttribute("Radius", radius or 30)
	slab:SetAttribute("Text", text)
	CollectionService:AddTag(slab, "MechaPad")
	local ground = slab.CFrame * C(0, slab.Size.Y / 2, 0)
	pads[slab] = { mode = mode, zone = zone, ground = ground, destination = destination, radius = radius or 30 }
	if key then
		padByKey[key] = ground
	end
end

-- PEANA EN LA PARCELA (mundo abierto). Quien gestiona las parcelas dice dónde está la de
-- cada jugador: cframe con los pies en el suelo de la parcela. Ahí se ve su mecha equipado y
-- desde ahí se sube con la animación de siempre.
function MechaService.clearDock(player)
	local slab = docks[player]
	if slab then
		docks[player] = nil
		pads[slab] = nil
		slab:Destroy()
	end
end

function MechaService.setDock(player, cframe)
	MechaService.clearDock(player)
	if not folder or typeof(cframe) ~= "CFrame" then
		return
	end
	local slab = Instance.new("Part")
	slab.Name = "PeanaDe" .. player.Name
	slab.Anchored = true
	slab.CanCollide = false
	slab.CanQuery = false
	slab.CanTouch = false
	slab.Transparency = 1
	slab.Size = Vector3.new(40, 1, 40)
	slab.CFrame = cframe * C(0, -0.5, 0)
	slab:SetAttribute("AllowFloating", true) -- marcador invisible encima del suelo de la parcela
	slab:SetAttribute("Owner", player.UserId)
	slab.Parent = folder
	registerPad(slab, "Hangar", nil, nil, nil, "Guardar mecha", 30)
	docks[player] = slab
	sendState(player)
end

local function onPad(player, slab)
	local info = typeof(slab) == "Instance" and pads[slab]
	if info and slab:GetAttribute("Owner") and slab:GetAttribute("Owner") ~= player.UserId then
		return -- la peana de otro jugador
	end
	local root = rootOf(player)
	local data = DataService.get(player)
	if not info or not root or not data or busyPlayers[player] then
		return
	end
	local rider = riders[player]
	if rider and rider.busy then
		return
	end
	local offset = root.Position - info.ground.Position
	if flat(offset).Magnitude > info.radius + 8 or math.abs(offset.Y) > 140 then
		return
	end
	local m = mechaData(data)
	if m.tier < 1 or data.drill < Config.UNLOCK_DRILL then
		notify(player, "Para pilotar en grande necesitas un meca y el taladro " .. Drills[Config.UNLOCK_DRILL].name)
		return
	end
	MecaMina.guardar(player)
	if info.mode == "Hangar" then
		if rider then
			dismount(player, false)
			notify(player, "Mecha guardado")
		else
			board(player, info.ground, slab:GetAttribute("Owner") ~= nil)
		end
		return
	end
	-- Plataforma de viaje.
	local target = Config.ZoneById[info.destination]
	local goal = padByKey[info.destination]
	local up = target ~= nil
	local title = target and ("" .. target.name) or "De vuelta en tierra"
	local function go(r)
		if target and r.tier < target.requiredMecha then
			notify(player, string.format("Para ir a %s necesitas el mecha %s", target.name, Config.Mechas[target.requiredMecha].name))
			return
		end
		if target and target.kind == "Sky" and not Config.FLY_SIZES[r.def.size or "M"] then
			notify(player, "Al espacio solo pueden ir los mechas XL y XXL")
			return
		end
		travel(r, goal, up, title, target ~= nil and target.kind == "Sky")
	end
	if rider then
		go(rider)
	elseif info.zone then
		summon(player, info.ground) -- en el espacio, a pie: solo llama al mecha
	else
		-- En la plataforma de lanzamiento: llamas al mecha, te subes y despega.
		summon(player, info.ground, function(newRider)
			task.wait(0.5)
			if riders[player] == newRider then
				go(newRider)
			end
		end)
	end
end

-- Con la partida ya camino de otro lugar (o abierta en otro servidor), lo que se cambie aquí se perdería.
local function cerrada(player)
	if DataService.abierta then
		return not DataService.abierta(player)
	end
	return DataService.isTeleporting ~= nil and DataService.isTeleporting(player) == true
end
local VIAJE = "Estás de viaje: hazlo al llegar"

-- Vuelve a montar al jugador con su mecha actual (al cambiar de mecha o de pintura).
local function refreshMecha(player)
	local rider = riders[player]
	if MecaMina.jinete(player) then
		MecaMina.refrescar(player)
	elseif rider and not rider.busy then
		local ground = groundUnder(rider)
		dismount(player, false)
		mount(player, ground)
	else
		sendState(player)
	end
end

local function clockText(seconds)
	seconds = math.max(0, math.floor(seconds))
	if seconds < 60 then
		return seconds .. " s"
	end
	local minutes = seconds // 60
	local rest = seconds % 60
	return rest == 0 and (minutes .. " min") or string.format("%d min %02d s", minutes, rest)
end

-- COMPRA Y OBRA. Solo con monedas ganadas jugando, de uno en uno y en orden. Comprar cobra, lo guarda en ese momento
-- y empieza la obra (una a la vez); al acabar, el meca es tuyo y lo llevas puesto. Todas responden ok, texto, info
-- (Shared/Compra: la misma regla que los robots y las geodas).
local function confirmar(player, cambio)
	if DataService.confirmar then -- cobro y premio guardados juntos, o nada (lote de Geodas)
		return DataService.confirmar(player, cambio)
	end
	if DataService.isTeleporting and DataService.isTeleporting(player) then
		return false, "cerrado"
	end
	local ok, motivo = cambio(DataService.get(player))
	if ok then
		task.spawn(DataService.save, player)
	end
	return ok, motivo
end

-- Respuestas que aseguran que no se ha cobrado. Con cualquier otra (el almacén no contesta) aún no se sabe.
local SIN_COBRO = { monedas = true, obra = true, cerrado = true, ocupado = true, error = true }
local DUDA = "El guardado está tardando: estamos comprobando tu compra. No se cobra dos veces"

local function empiezaObra(player, id, seconds)
	GameService.sync(player)
	mechaPurchased:Fire(player, id, seconds)
	sendState(player)
	task.delay(seconds + 0.2, MechaService.finishBuild, player)
end

-- Compra sin respuesta clara. Lo que cuenta es la partida viva en cuanto se consigue guardar: si lleva la obra está
-- comprado, y si no la lleva no se ha cobrado. Hasta saberlo no se vende otro meca ni se dice ninguna de las dos cosas.
local function aclarar(player, id)
	comprando[player] = "duda"
	task.spawn(function()
		local espera, guardada = 2, false
		repeat
			task.wait(espera)
			espera = math.min(espera * 1.5, 20)
			local bien, ok = pcall(DataService.save, player)
			guardada = bien and ok == true
		until guardada or comprando[player] ~= "duda" or not player.Parent
		if comprando[player] ~= "duda" then
			return -- se ha ido: al salir se guarda la partida viva
		end
		comprando[player] = nil
		local data = DataService.get(player)
		if not data or not player.Parent then
			return
		end
		local b, def = buildOf(data), Config.Mechas[id]
		if (b and b.id == id) or mechaData(data).tier >= id then
			notify(player, "Compra comprobada: tu " .. def.name .. " es tuyo")
			empiezaObra(player, id, if b then math.max(b.finish - os.time(), 0) else 0)
		else
			notify(player, "La compra del " .. def.name .. " no se hizo y no se ha cobrado nada. Ya puedes repetirla")
			sendState(player)
		end
	end)
end

-- visto = { precio = lo que enseñaba el botón }: si ya no es ese, no se cobra nada y se vuelve a preguntar.
function MechaService.purchase(player, id, visto)
	local data = DataService.get(player)
	local def = type(id) == "number" and Config.Mechas[id]
	if not data or not def then
		return false, "Ese meca no existe", { motivo = "no" }
	end
	if cerrada(player) then
		return false, VIAJE, { motivo = "cerrado" }
	elseif comprando[player] == "duda" then
		return false, DUDA, { motivo = "comprobando" }
	elseif comprando[player] then
		return false, "Se está guardando tu compra: espera un momento", { motivo = "ocupado" }
	end
	local m = mechaData(data)
	if id <= m.tier then
		return false, "Ya tienes el " .. def.name, { motivo = "ya" }
	end
	local current = buildOf(data)
	if current then
		local quedan = math.max(current.finish - os.time(), 0)
		if current.id == id then -- la respuesta de antes se perdió: ya está pagado, no se cobra otra vez
			return true, "Tu " .. def.name .. " ya está en obra", {
				motivo = "repetida", id = id, precio = def.price, segundos = quedan, fin = workspace:GetServerTimeNow() + quedan,
			}
		end
		return false, string.format("Antes hay que terminar tu %s (faltan %s)", Config.Mechas[current.id].name, clockText(quedan)), { motivo = "obra" }
	end
	if id > m.tier + 1 then
		return false, "Primero compra el " .. Config.Mechas[m.tier + 1].name, { motivo = "orden" }
	end
	local precio = def.price
	local texto, info = Compra.revisar(visto, precio, data.coins)
	if texto then
		return false, texto, info
	end
	local seconds = Config.buildSeconds(id)
	comprando[player] = "guardando"
	local bien, ok, motivo = pcall(confirmar, player, function(d)
		if d.coins < precio then
			return false, "monedas"
		elseif d.mechaBuild then
			return false, "obra"
		end
		local now = os.time()
		d.coins -= precio
		d.mechaBuild = { id = id, start = now, finish = now + seconds }
		return true
	end)
	comprando[player] = nil
	if not bien then
		warn("[MechaService] compra:", ok)
	end
	if not bien or not ok then
		if bien and motivo == "monedas" then
			return false, Compra.revisar(visto, precio, data.coins)
		end
		if bien and SIN_COBRO[motivo] then
			-- «cerrado» puede llegar con la partida ya abierta en otro servidor: allí manda lo guardado (la obra o el nivel
			-- hacen de recibo y no dejan cobrarla otra vez), así que aquí no se afirma nada del cobro.
			return false, if motivo == "cerrado" then "Estás de viaje o saliendo: al llegar verás aquí si tu meca está en obra"
				else "Ahora mismo no se puede comprar. No se ha cobrado nada: prueba otra vez", { motivo = motivo }
		end
		aclarar(player, id)
		return false, DUDA, { motivo = "comprobando" }
	end
	empiezaObra(player, id, seconds)
	return true, "¡Comprado! Tu " .. def.name .. " se está montando", {
		id = id, precio = precio, segundos = seconds, fin = workspace:GetServerTimeNow() + seconds,
	}
end

-- Termina la obra si ya ha pasado su tiempo. Se puede llamar las veces que haga falta.
function MechaService.finishBuild(player)
	local data = DataService.get(player)
	local b = data and buildOf(data)
	if not b or os.time() < b.finish then
		return false
	end
	local m = mechaData(data)
	data.mechaBuild = nil
	m.tier = math.max(m.tier, b.id)
	if not riders[player] and not MecaMina.jinete(player) then
		m.equipped, m.puesto = b.id, nil -- recién terminado: es el que llevas. Montado no se te cambia bajo los pies
	end
	mechaBuilt:Fire(player, b.id)
	eventRemote:FireClient(player, "MontajeListo", { id = b.id })
	notify(player, string.format("¡Tu %s está listo! Súbete y vete a picar", Config.Mechas[b.id].name))
	GameService.sync(player)
	sendState(player)
	return true
end

-- id = 1 a 8, o el texto de uno de geoda. Los de geoda no suben de nivel ni abren el siguiente.
function MechaService.equip(player, id)
	local data = DataService.get(player)
	if not data then
		return false, "Tus datos aún se están cargando", { motivo = "no" }
	elseif cerrada(player) then
		return false, VIAJE, { motivo = "cerrado" }
	end
	local m = mechaData(data)
	if type(id) == "number" and Config.Mechas[id] then
		if id > m.tier then
			return false, "Aún no tienes el " .. Config.Mechas[id].name, { motivo = "orden" }
		end
		m.equipped, m.puesto = id, nil
	elseif MecaMina.tieneGeoda(data, id) then
		m.puesto = id
	else
		return false, "Ese meca no existe", { motivo = "no" }
	end
	refreshMecha(player)
	return true, Catalogo.nombre(id) .. " equipado", { id = id }
end

-- n = número de pintura. id = el meca que se está viendo; sin él, el que llevas. Los ocho del hangar comparten la suya
-- y cada uno de geoda tiene la propia.
function MechaService.pintar(player, n, id)
	local data = DataService.get(player)
	local pintura = type(n) == "number" and Config.Paints[n]
	if not data or not pintura then
		return false, "Esa pintura no existe", { motivo = "no" }
	elseif cerrada(player) then
		return false, VIAJE, { motivo = "cerrado" }
	end
	local m = mechaData(data)
	if id == nil then
		id = MecaMina.puesto(data, m)
	end
	local geoda = MecaMina.tieneGeoda(data, id)
	if geoda then
		m.pinturas = if type(m.pinturas) == "table" then m.pinturas else {}
		m.pinturas[id] = n
	elseif type(id) == "number" and Config.Mechas[id] and id <= m.tier then
		m.paint = n
	else
		return false, "Aún no tienes ese meca: no se puede pintar", { motivo = "no" }
	end
	-- Si vas montado en uno de los que cambian de color, se ve al momento.
	local mina = MecaMina.jinete(player)
	local montado = if mina then mina.id elseif riders[player] then m.equipped else nil
	if montado ~= nil and (montado == id or not geoda and type(montado) == "number") then
		refreshMecha(player)
	else
		sendState(player)
	end
	return true, Catalogo.nombre(id) .. ": pintura " .. pintura.name, { id = id, pintura = n }
end

-- Baja al jugador de su meca, sea el de mina o el gigante, sin romper nada (antes de moverlo de sitio).
function MechaService.store(player)
	local rider = riders[player]
	if rider and not rider.busy then
		dismount(player, false)
	end
	MecaMina.guardar(player)
end

-- Para avisar de que ha cambiado algo suyo fuera de aquí (por ejemplo, un meca salido de una geoda).
function MechaService.cambiado(player)
	sendState(player)
end

local PEDIR = {
	Buy = MechaService.purchase,
	Equip = MechaService.equip,
	Paint = MechaService.pintar,
}

-- Unas 25 peticiones por segundo y jugador: de sobra para jugar y poco para abusar.
local function cabe(player, coste)
	local now = os.clock()
	local c = cupos[player] or { n = 40, at = now }
	cupos[player] = c
	c.n, c.at = math.min(c.n + (now - c.at) * 25, 40), now
	if c.n < coste then
		return false
	end
	c.n -= coste
	return true
end

-- Las naves de la base de mechas abren la misma tienda que el mostrador.
local function onBay(player, id)
	eventRemote:FireClient(player, "OpenShop", id)
end

local function onPaint(player)
	local data = DataService.get(player)
	if not data then
		return
	end
	local m = mechaData(data)
	local id = MecaMina.puesto(data, m)
	if not id then
		notify(player, "Aún no tienes un meca que pintar")
		return
	end
	local _, texto = MechaService.pintar(player, MecaMina.pintura(m, id) % #Config.Paints + 1, id)
	notify(player, texto)
end

------------------------------------------------------------------ MAPA
-- Reparte puntos separados dentro de un rectángulo, evitando las zonas "avoid".
local function scatter(count, center, halfX, halfZ, spacing, avoid, taken)
	local points = {}
	for _ = 1, count do
		for _ = 1, 60 do
			local p = center + Vector3.new(math.random(-halfX, halfX), 0, math.random(-halfZ, halfZ))
			local ok = true
			for _, other in taken do
				if (other - p).Magnitude < spacing then
					ok = false
					break
				end
			end
			for _, zone in avoid do
				if flat(zone.position - p).Magnitude < zone.radius then
					ok = false
					break
				end
			end
			if ok then
				table.insert(points, p)
				table.insert(taken, p)
				break
			end
		end
	end
	return points
end

local function populate(zs, avoid)
	local zone = zs.zone
	local center = zs.cf.Position
	local reach = zs.half - 60
	local taken = {}
	local biggest = 0
	for _, def in zone.targets do
		biggest = math.max(biggest, def.size)
	end
	-- Los mapas grandes del espacio llevan más objetivos y más enemigos, en proporción.
	local density = Config.zoneDensity(zone)
	-- En el espacio todo flota repartido también en altura.
	local sky = zone.kind == "Sky"
	local function lift(p)
		if sky then
			return p + Vector3.new(0, math.random(-35, 35) / 100 * zs.half, 0)
		end
		return p
	end
	for _, p in scatter(math.floor(Config.TARGETS_PER_ZONE * density + 0.5), center, reach, reach, math.max(80, biggest * 1.3), avoid, taken) do
		spawnTarget(zs, lift(p))
	end
	for _, def in if enPausa() then {} else zone.enemies do
		local count = def.boss and def.count or math.floor(def.count * math.min(density, 2.5) + 0.5)
		for _, p in scatter(count, center, reach, reach, 70, avoid, taken) do
			spawnEnemy(zs, def, lift(p))
		end
	end
end

local function newZone(zone)
	local model = Instance.new("Model")
	model.Name = zone.name
	if zone.kind ~= "Mountains" then
		model:SetAttribute("AllowFloating", true) -- sectores del cielo: flotan a propósito
		CollectionService:AddTag(model, "SkySector") -- el cliente los esconde desde tierra
	end
	model.Parent = folder
	local cf = Config.zoneCFrame(zone)
	local zs = { zone = zone, cf = cf, half = Config.zoneSize(zone) / 2, groundY = cf.Position.Y, model = model, eventTarget = nil }
	zoneState[zone.id] = zs
	return zs
end

-- Base de mechas: terreno, puerta colosal, tienda de robots, peana de tu mecha,
-- cabina de pintura, plataforma de lanzamiento y los colosos de fondo.
local function buildHub()
	MechaWorld.terrain(folder)
	local hub = Instance.new("Model")
	hub.Name = "BaseDeMechas"
	hub.Parent = folder
	local at = MechaWorld.at
	MechaWorld.gate(hub, C(at(0, 16)), 76, 132, "BASE DE MECHAS", RGB(255, 170, 40))

	MechaWorld.shop(folder, onBay)
	MechaWorld.market(folder)
	local dock = MechaWorld.dock(folder)
	registerPad(dock, "Hangar", nil, nil, nil, "Guardar mecha", 44)
	MechaWorld.paintBooth(folder, onPaint)
	local launch = MechaWorld.launch(folder)
	registerPad(launch, "Travel", "Launch", nil, 201, "Subir al espacio")
	MechaWorld.colossi(folder)

	MechaWorld.zoneGates(hub)
end

local function buildMountainZone(zone)
	local zs = newZone(zone)
	populate(zs, {})
end

local function buildSkyZone(zone, skyZones)
	local zs = newZone(zone)
	local cf, half = zs.cf, zs.half
	MechaWorld.skySector(zs.model, cf, half, zone)
	-- Sin suelo ni plataformas: se llega volando a la entrada del sector, mirando hacia dentro.
	local entry = cf * C(0, 0, half * 0.8)
	padByKey[zone.id] = CFrame.lookAt(entry.Position, cf.Position)
	populate(zs, { { position = entry.Position, radius = 140 } })
end

local function buildWorld()
	MechaWorld = (require :: any)(script.Parent.MechaWorld)
	buildHub()
	local skyZones = {}
	for _, zone in Config.Zones do
		if zone.kind == "Sky" then
			skyZones[zone.slot] = zone
		end
	end
	for _, zone in Config.Zones do
		if zone.kind == "Mountains" then
			buildMountainZone(zone)
		else
			buildSkyZone(zone, skyZones)
		end
	end
	-- Caras a ras fuera: sin esto parpadean (z-fighting) al regenerarse en cada arranque.
	local ok, left = pcall(MechaWorld.settle, folder)
	if not ok or left ~= 0 then
		warn("[MechaService] caras a ras sin corregir:", left)
	end
	-- Un bucle por zona para su evento.
	for _, zs in zoneState do
		local event = zs.zone.event
		if event and not (event.kind == "meteor" and enPausa()) then -- la lluvia hace daño: espera con el combate
			task.spawn(function()
				while true do
					task.wait(event.every * (0.8 + math.random() * 0.4))
					local ok, err = pcall(runEvent, zs)
					if not ok then
						warn("[MechaService] evento de zona:", err)
					end
				end
			end)
		end
	end
end

------------------------------------------------------------------ ARRANQUE
-- El artillero muere o se va: el piloto vuelve a su mecha normal.
function gunnerLost(player)
	local driver = gunnerOf[player]
	local rider = driver and riders[driver]
	if not rider then
		gunnerOf[player] = nil
		return
	end
	releaseGunner(rider)
	task.defer(function()
		if riders[driver] == rider and not rider.busy and driver.Parent then
			local ground = groundUnder(rider)
			local fraction = rider.hp / rider.maxHp
			dismount(driver, false)
			local again = mount(driver, ground)
			if again then
				again.hp = again.maxHp * fraction
				sendState(driver)
			end
		end
	end)
end

local GUNNER_ACTIONS = { Drill = true, Attack = true, Ability = true, ClashPress = true }

-- options.world = false: sin base ni zonas (para el place del mundo abierto).
function MechaService.start(options)
	pcall(function()
		PhysicsService:RegisterCollisionGroup(Models.DEBRIS_GROUP)
		PhysicsService:CollisionGroupSetCollidable(Models.DEBRIS_GROUP, Models.DEBRIS_GROUP, false)
	end)

	local remotes = Instance.new("Folder")
	remotes.Name = "MechaRemotes"
	actionRemote = Instance.new("RemoteEvent")
	actionRemote.Name = "Action" -- cliente -> servidor
	actionRemote.Parent = remotes
	eventRemote = Instance.new("RemoteEvent")
	eventRemote.Name = "Event" -- servidor -> cliente
	eventRemote.Parent = remotes
	requestRemote = Instance.new("RemoteFunction")
	requestRemote.Name = "Request" -- cliente -> servidor, con respuesta: comprar, equipar y pintar
	requestRemote.OnServerInvoke = function(player, accion, dato, visto)
		local hacer = type(accion) == "string" and PEDIR[accion]
		if not hacer or not cabe(player, 4) then
			return false, "Espera un momento", { motivo = "ocupado" }
		end
		local bien, ok, texto, info = pcall(hacer, player, dato, visto)
		if not bien then
			warn("[MechaService]", accion, ok)
			return false, "Algo ha fallado. Míralo otra vez en un momento", { motivo = "no" }
		end
		return ok, texto, info
	end
	requestRemote.Parent = remotes
	remotes.Parent = ReplicatedStorage

	-- La vista previa que se deja en el place (MechaWorld.preview) es solo para mirar en
	-- edición: se quita y se construye la de verdad.
	local preview = workspace:FindFirstChild("Mechas")
	if preview then
		preview:Destroy()
	end
	folder = Instance.new("Folder")
	folder.Name = "Mechas"
	folder.Parent = workspace
	if not (options and options.world == false) then
		-- El mundo de los mechas es enorme (más de 5.000 piezas) y está en la otra punta: no se construye hasta que
		-- alguien se acerca.
		task.spawn(function()
			local function alguienCerca()
				for _, player in Players:GetPlayers() do
					local root = rootOf(player)
					if root and (Config.inSpace(root.Position) or flat(root.Position - Config.MOUNTAIN_ORIGIN.Position).Magnitude < 1300) then
						return true
					end
				end
				return false
			end
			while not alguienCerca() do
				task.wait(1.5)
			end
			local ok, err = pcall(buildWorld)
			if not ok then
				warn("[MechaService] error construyendo el mundo de los mechas:", err)
			end
		end)
	end

	-- El taladro y las chapas de los mecas se tallan una vez aquí; los clientes las clonan. Y con ellas, el hangar de la
	-- plaza, si el place no lo trae ya puesto.
	task.spawn(function()
		local pasos: { any } = { require(Shared.BrocaHelicoidal).publicar, require(Shared.Mecha.MecaForja).publicar }
		if not (options and options.world == false) then
			table.insert(pasos, require(script.Parent.HangarMecas).asegurar)
		end
		for _, paso in pasos do
			local ok, err = pcall(paso)
			if not ok then
				warn("[MechaService] hangar:", err)
			end
		end
	end)
	MecaMina.iniciar({
		datos = mechaData,
		estado = sendState,
		avisar = notify,
		soldar = Models.weld,
		carpeta = function()
			return folder
		end,
		combate = function(player, activo)
			combat("setEnabled", player, activo)
		end,
	})

	local actions = {
		Picar = MecaMina.picar,
		Pad = onPad,
		Drill = onDrill,
		Attack = onAttack,
		ClashPress = onClashPress,
		Ability = onAbility,
		Fly = onFly,
		Call = onCall,
		Combine = onCombine,
		Return = onReturn,
		Sync = sendState,
	}
	actionRemote.OnServerEvent:Connect(function(player, action, arg)
		local handler = type(action) == "string" and actions[action]
		if not handler or not cabe(player, action == "Call" and 6 or 1) then
			return
		end
		-- Mecha combinado: los ataques los lleva el artillero (cuentan como del piloto) y
		-- el piloto solo mueve. Al choque de taladros pueden darle los dos.
		local driver = gunnerOf[player]
		local rider = riders[player]
		if driver then
			if GUNNER_ACTIONS[action] then
				player = driver
			elseif action ~= "Combine" and action ~= "Sync" then
				return
			end
		elseif rider and rider.gunner and GUNNER_ACTIONS[action] and action ~= "ClashPress" then
			return
		end
		handler(player, arg)
	end)

	local function onCharacter(player, character)
		local humanoid = character:WaitForChild("Humanoid", 10)
		if humanoid then
			humanoid.Died:Connect(function()
				gunnerLost(player)
				MecaMina.guardar(player)
				dismount(player, true)
			end)
		end
		task.defer(sendState, player)
	end
	local function onPlayer(player)
		player:GetAttributeChangedSignal("OpenWorld"):Connect(function()
			sendState(player)
		end)
		player.CharacterAdded:Connect(function(character)
			onCharacter(player, character)
		end)
		player.CharacterRemoving:Connect(function()
			MecaMina.guardar(player)
			dismount(player, false)
		end)
		-- Geodas pone este atributo al ganar uno de los suyos: se ve en el hangar sin esperar.
		player:GetAttributeChangedSignal("MecasGeoda"):Connect(function()
			sendState(player)
		end)
		if player.Character then
			task.spawn(onCharacter, player, player.Character)
		end
	end
	Players.PlayerAdded:Connect(onPlayer)
	for _, player in Players:GetPlayers() do
		onPlayer(player)
	end
	Players.PlayerRemoving:Connect(function(player)
		gunnerLost(player)
		invites[player] = nil
		MecaMina.guardar(player)
		dismount(player, false)
		comprando[player] = nil
		busyPlayers[player] = nil
		MechaService.clearDock(player)
	end)

	-- Obras que terminan (también las que acabaron estando desconectado).
	task.spawn(function()
		while true do
			for _, player in Players:GetPlayers() do
				pcall(MechaService.finishBuild, player)
				local data = DataService.get(player)
				if data then
					atributos(player, data, mechaData(data)) -- lo ahorrado para el siguiente va cambiando al vender
				end
			end
			task.wait(1)
		end
	end)

	local elapsed = 0
	RunService.Heartbeat:Connect(function(dt)
		elapsed += dt
		if elapsed < 0.15 then
			return
		end
		local step = elapsed
		elapsed = 0
		local now = os.clock()
		for _, e in enemies do
			stepEnemy(e, now)
		end
		for _, p in pilots do
			stepPilot(p, now)
		end
		stepRiders(now, step)
	end)
	print("[Drillverse] fase de mechas lista")
end

-- Arranque para el place del mundo abierto: mechas, vuelo y combate, sin construir zonas.
function MechaService.startOpenWorld()
	MechaService.start({ world = false })
end

return MechaService
