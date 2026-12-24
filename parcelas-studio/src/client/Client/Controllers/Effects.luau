-- Efectos visuales del minado (solo en el cliente). Todo en estilo cubo/vóxel:
--   Effects.impact     -> golpe: chispas, polvo y esquirlas según el material de la roca
--   Effects.stage      -> la roca pasa de etapa (75 %, 50 %, 25 %): desprendimiento
--   Effects.rockBreak  -> rotura: onda, fogonazo, fragmentos y gemas que vuelan al jugador
--   Effects.setTarget  -> contorno en la roca que estás minando
-- Nada se crea por golpe: emisores, fragmentos y gemas salen de reservas con tope y se reutilizan.
-- Los fragmentos no usan la física del motor: un solo bucle los mueve todos (barato en móvil).
-- Las recetas de cada material y los límites por dispositivo están en RockFeel.lua.
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local RockFeel = require(script.Parent.RockFeel)
local Looks = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MineralLooks"))

local Effects = {}

local CONFIG = {
	chipsPerHit = 4,
	chipsOnBreak = 20,
	collectGems = 4, -- gemas que vuelan hacia ti al romper tu roca (sube con el ritmo)
	maxGems = 8,
	gemFly = 0.42, -- s que las gemas saltan por el suelo antes de ir hacia ti
	ringSize = 18, -- diámetro final de la onda expansiva
	farCut = 60, -- studs: a partir de aquí, los efectos de los demás van al 40 %
}
Effects.CONFIG = CONFIG

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local WHITE = Color3.new(1, 1, 1)
local HOT = Color3.fromRGB(255, 138, 31)
local HIDDEN = CFrame.new(0, 2000, 0)
local random = Random.new()

local folder: Folder? = nil
local function container(): Folder
	if not folder or not folder.Parent then
		local new = Instance.new("Folder")
		new.Name = "MineFx"
		new.Parent = workspace
		folder = new
	end
	return folder :: Folder
end

local function fxPart(): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = Enum.Material.Neon
	part.CFrame = HIDDEN
	part.Parent = container()
	return part
end

local function tween(obj: Instance, time: number, goal: { [string]: any })
	TweenService:Create(obj, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

local function cameraDistance(position: Vector3): number
	local camera = workspace.CurrentCamera
	return if camera then (camera.CFrame.Position - position).Magnitude else 0
end

------------------------------------------------------------------ PARTÍCULAS
type Rig = { at: Attachment, sparks: ParticleEmitter, dust: ParticleEmitter }
local RIGS = 10
local rigs: { Rig } = {}
local nextRig = 0

local function newRig(): Rig
	local at = Instance.new("Attachment")
	at.Name = "MineFx"
	at.Parent = workspace.Terrain
	local s = Instance.new("ParticleEmitter")
	s.Rate = 0
	s.LightEmission = 0.9
	s.Brightness = 2.5
	s.Drag = 2
	s.Orientation=Enum.ParticleOrientation.VelocityParallel
	s.Squash=NumberSequence.new(-.62,-.18)
	s.Rotation=NumberRange.new(-8,8)
	s.RotSpeed=NumberRange.new(-50,50)
	s.Parent = at
	local d = Instance.new("ParticleEmitter")
	d.Rate = 0
	d.Texture = SMOKE
	d.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
	d.Lifetime = NumberRange.new(0.4, 0.85)
	d.Speed = NumberRange.new(2, 7)
	d.SpreadAngle = Vector2.new(180, 180)
	d.Drag = 3
	d.Rotation = NumberRange.new(0, 360)
	d.RotSpeed = NumberRange.new(-60, 60)
	d.Parent = at
	return { at = at, sparks = s, dust = d }
end

-- power = 1 en un golpe normal. amount multiplica las cantidades del material.
local function burst(position: Vector3, direction: Vector3?, profile, color: Color3, amount: number, power: number, spread: number)
	nextRig = nextRig % RIGS + 1
	local rig = rigs[nextRig]
	if not rig or not rig.at.Parent then
		rig = newRig()
		rigs[nextRig] = rig
	end
	rig.at.WorldCFrame = if direction and direction.Magnitude > 0.01 then CFrame.lookAt(position, position + direction) else CFrame.new(position)
	local s, d = rig.sparks, rig.dust
	-- Las partículas salen hacia el eje Z negativo (la dirección que mira el punto).
	s.EmissionDirection = Enum.NormalId.Front
	local hot = RockFeel.heat()
	local base = profile.sparkColor or color
	s.Color = ColorSequence.new(WHITE:Lerp(base, 0.25), base:Lerp(HOT, hot * 0.5))
	s.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, profile.sparkSize * (0.8 + 0.4 * power)), NumberSequenceKeypoint.new(1, 0) })
	s.Lifetime = NumberRange.new(profile.sparkLife * 0.5, profile.sparkLife)
	s.Speed = NumberRange.new(profile.sparkSpeed * 0.4 * power, profile.sparkSpeed * power)
	s.SpreadAngle = Vector2.new(spread, spread)
	s.Acceleration = Vector3.new(0, profile.sparkAccel, 0)
	if not RockFeel.reducedFlashes() then
		s:Emit(RockFeel.count(profile.sparks * amount * (1 + hot * 0.6)))
	end
	if profile.dust > 0 then
		local size = profile.dustSize * (0.7 + 0.5 * power)
		d.Color = ColorSequence.new(profile.dustColor:Lerp(color, 0.15))
		d.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size) })
		d.Acceleration = Vector3.new(0, profile.dustRise, 0)
		d:Emit(RockFeel.count(profile.dust * amount))
	end
end

------------------------------------------------------------------ FOGONAZO, ONDA Y COLUMNA
-- Dos cubos de luz que se turnan. light = ilumina alrededor (solo en los momentos grandes).
local cubes: { { part: Part, light: PointLight } } = {}
local nextCube = 0
local function flash(position: Vector3, color: Color3, size: number, time: number, light: boolean)
	nextCube = nextCube % 4 + 1
	local cube = cubes[nextCube]
	if not cube or not cube.part.Parent then
		local part = fxPart()
		part.Name="BrilloMineral"
		part.Shape=Enum.PartType.Ball
		local lamp = Instance.new("PointLight")
		lamp.Enabled = false
		lamp.Parent = part
		cube = { part = part, light = lamp }
		cubes[nextCube] = cube
	end
	cube.part.Size = Vector3.one * size * 0.3
	cube.part.Color = color:Lerp(WHITE, 0.6)
	cube.part.Transparency = if light then 0.48 else 0.28
	cube.part.CFrame = CFrame.new(position) * CFrame.Angles(random:NextNumber(0, 6.28), random:NextNumber(0, 6.28), 0)
	tween(cube.part, time, { Size = Vector3.one * size, Transparency = 1 })
	cube.light.Enabled = light
	if light then
		cube.light.Color = color
		cube.light.Brightness = 3
		cube.light.Range = math.min(size * 4, 26)
		tween(cube.light, time, { Brightness = 0 })
	end
end

-- Ondas en el suelo. Dos anillos reutilizables para que una roca lejana no
-- corte a mitad la rotura propia. Cada segmento se abre, adelgaza y cae.
local waves = {}
local function shockwave(position: Vector3, color: Color3, size: number, mine: boolean)
	if RockFeel.reducedMotion() or not mine and (cameraDistance(position)>42 or RockFeel.tier()==1) then return end
	local slot=if mine then 1 else 2
	local wave=waves[slot]
	if not wave then
		wave={parts={},beams={},age=0,live=false}
		waves[slot]=wave
	end
	if wave.live and not mine and wave.age<.14 then return end
	local tier=RockFeel.tier()
	local sides=if not mine then 9 else 8+3*tier
	local columns=if not mine or RockFeel.reducedFlashes() then 0 else tier+2
	local function deploy(pool,n,name)
		for i=1,n do
			local p=pool[i]
			if not p or not p.Parent then
				p=fxPart() p.Name=name pool[i]=p
			end
			p.Color=if i%3==0 then color:Lerp(WHITE,.51) else color:Lerp(HOT,RockFeel.heat()*.34)
			p.Material=if RockFeel.reducedFlashes() then Enum.Material.SmoothPlastic else Enum.Material.Neon
			p.Transparency=1
		end
		for i=n+1,#pool do pool[i].Transparency=1 end
	end
	deploy(wave.parts,sides,"Onda")
	deploy(wave.beams,columns,"Veta")
	wave.live,wave.age,wave.at=true,0,position
	wave.sides,wave.columns=sides,columns
	wave.phase,wave.radius=random:NextNumber(0,6),size*.43
	wave.life=if mine then .43 else .34
	wave.dim=if RockFeel.reducedFlashes() then .58 else .16
end

local function advanceWaves(dt)
	for _,wave in waves do
		if not wave.live then continue end
		wave.age+=dt
		local t=math.clamp(wave.age/wave.life,0,1)
		local out=1-(1-t)^3
		local radius=.65+(wave.radius-.65)*out
		local angle=math.pi*2/wave.sides
		local width=radius*math.tan(angle/2)*1.97*(1-.64*t*t)
		local transparency=wave.dim+(1-wave.dim)*t^1.36
		local origin=CFrame.new(wave.at)
		if RockFeel.reducedMotion() then t=1 transparency=1 end
		for i=1,wave.sides do
			local p=wave.parts[i]
			p.Transparency=transparency
			if t<1 then
				p.Size=Vector3.new(width,.04+.18*(1-t),.045+.32*(1-out))
				p.CFrame=origin*CFrame.Angles(0,i*angle+wave.phase+t*.2,0)*CFrame.new(0,.1*math.sin(math.pi*t),radius)
			end
		end
		for i=1,wave.columns do
			local p=wave.beams[i]
			p.Transparency=transparency
			if t<1 then
				local k=math.clamp((t-(i%3)*.035)*1.15,0,1)
				local length=(1+math.sin(k*math.pi)*4.5)*(1-.18*(i%3))
				local w=.08+.2*(1-k)^2
				p.Size=Vector3.new(w,length,w)
				p.CFrame=origin*CFrame.Angles(0,i*math.pi*2/wave.columns+wave.phase,0)
					*CFrame.new(0,length*.5+3*k^2,.46+1.6*out)*CFrame.Angles(.1+.14*k,0,.03)
			end
		end
		wave.live=t<1
	end
end

------------------------------------------------------------------ FRAGMENTOS
type Chip = {
	part: Part, position: Vector3, velocity: Vector3, rotation: CFrame, spin: Vector3, size: Vector3,
	age: number, life: number, floor: number, gravity: number, bounce: number,
}
local chips: { Chip } = {}
local freeChips: { Part } = {}
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}

-- Suelo bajo un punto (sin contar rocas ni personajes).
local floorParams = RaycastParams.new()
floorParams.FilterType = Enum.RaycastFilterType.Exclude
floorParams.RespectCanCollide = true
local function floorAt(position: Vector3): number
	local ignore: { Instance } = game:GetService("CollectionService"):GetTagged("Rock")
	for _, other in game:GetService("Players"):GetPlayers() do
		if other.Character then
			table.insert(ignore, other.Character)
		end
	end
	floorParams.FilterDescendantsInstances = ignore
	local result = workspace:Raycast(position + Vector3.new(0, 0.5, 0), Vector3.new(0, -24, 0), floorParams)
	return if result then result.Position.Y else position.Y - 4
end

local function chipSize(shape: string, size: number): Vector3
	if shape == "shard" then
		return Vector3.new(size * 0.45, size * random:NextNumber(1.5, 2.4), size * 0.45)
	elseif shape == "plate" then
		return Vector3.new(size * random:NextNumber(1, 1.5), size * 0.28, size)
	end
	return Vector3.new(size * random:NextNumber(0.8, 1.3), size, size * random:NextNumber(0.8, 1.2))
end

-- options: floor = altura del suelo, direction = hacia dónde salen, size = tamaño medio.
function Effects.chips(position: Vector3, stone: Color3, ore: Color3, material: string, count: number, power: number, options: { floor: number?, direction: Vector3?, size: number? }?)
	local profile = RockFeel.profile(material)
	local limit = RockFeel.limits().chips
	local floor = options and options.floor or floorAt(position)
	local push = options and options.direction
	local away = if push and push.Magnitude > 0.1 then push.Unit * power * 0.8 else Vector3.zero
	local medium = options and options.size or 0.42
	for _ = 1, RockFeel.count(count) do
		if #chips >= limit then
			return
		end
		local isOre = random:NextNumber() < profile.oreMix
		local part = table.remove(freeChips)
		if not part or not part.Parent then
			part = fxPart()
		end
		local chip = part :: Part
		local size = chipSize(profile.shape, medium * random:NextNumber(0.6, 1.4))
		chip.Size = size
		chip.Material = if isOre and profile.oreNeon then Enum.Material.Neon else profile.material
		chip.Color = (if isOre then ore else profile.chipColor or stone):Lerp(WHITE, random:NextNumber(0, 0.22))
		chip.Transparency = profile.chipAlpha
		table.insert(chips, {
			part = chip,
			position = position,
			velocity = away + Vector3.new(random:NextNumber(-1, 1), random:NextNumber(0.5, 1.5), random:NextNumber(-1, 1)) * power,
			rotation = CFrame.Angles(random:NextNumber(0, 6.28), random:NextNumber(0, 6.28), 0),
			spin = Vector3.new(random:NextNumber(-16, 16), random:NextNumber(-16, 16), random:NextNumber(-16, 16)),
			size = size,
			age = 0,
			life = random:NextNumber(0.7, 1.25),
			floor = floor + math.min(size.X, size.Y, size.Z) / 2,
			gravity = profile.gravity,
			bounce = profile.bounce,
		})
	end
end

local function updateChips(dt: number)
	if #chips == 0 then
		return
	end
	table.clear(moveParts)
	table.clear(moveFrames)
	for i = #chips, 1, -1 do
		local chip = chips[i]
		chip.age += dt
		if chip.age >= chip.life then
			chip.part.Transparency = 1
			table.insert(freeChips, chip.part)
			chips[i] = chips[#chips]
			chips[#chips] = nil
			continue
		end
		local velocity = chip.velocity - Vector3.new(0, chip.gravity * dt, 0)
		local position = chip.position + velocity * dt
		if position.Y < chip.floor and velocity.Y < 0 then
			position = Vector3.new(position.X, chip.floor, position.Z)
			velocity = Vector3.new(velocity.X * 0.6, -velocity.Y * chip.bounce, velocity.Z * 0.6)
			chip.spin *= 0.55
			if math.abs(velocity.Y) < 3 then
				velocity = Vector3.new(velocity.X * 0.5, 0, velocity.Z * 0.5)
				chip.spin = Vector3.zero
			end
		end
		chip.velocity, chip.position = velocity, position
		local spin = chip.spin * dt
		chip.rotation = chip.rotation * CFrame.Angles(spin.X, spin.Y, spin.Z)
		-- Al final encogen en vez de desaparecer de golpe.
		local left = (chip.life - chip.age) / (chip.life * 0.3)
		if left < 1 then
			chip.part.Size = chip.size * math.max(left, 0.05)
		end
		table.insert(moveParts, chip.part)
		table.insert(moveFrames, CFrame.new(position) * chip.rotation)
	end
	workspace:BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged)
end

------------------------------------------------------------------ GEMAS QUE RECOGES
type Gem = {
	item: { part: BasePart, trail: Trail, alpha: number }, rockId: string,
	part: BasePart, trail: Trail, target: BasePart, position: Vector3, velocity: Vector3, age: number,
	wait: number, floor: number, index: number, color: Color3, onArrive: ((number, Vector3) -> ())?,
}
local gems: { Gem } = {}
-- Cada mineral vuela con su propia forma y acabado. Una reserva pequeña por mineral.
local freeGems: { [string]: { { part: BasePart, trail: Trail, alpha: number } } } = {}
local GEM_SIZE = { 0.8, 0.85, 0.95, 1.1, 1.3 } -- los valiosos se ven más grandes

local function takeGem(rockId: string, color: Color3)
	local free = freeGems[rockId]
	if not free then
		free = {}
		freeGems[rockId] = free
	end
	local item = table.remove(free)
	if item and item.part.Parent then
		return item
	end
	local def = Looks.def(rockId) or { id = rockId, color = color }
	local size = GEM_SIZE[Looks.finish(rockId)]
	local part = Looks.put(container(), def, HIDDEN, size, true)
	part.CanQuery = false
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = Vector3.new(0, size * 0.36, 0), Vector3.new(0, -size * 0.36, 0)
	a.Parent, b.Parent = part, part
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Lifetime = 0.16
	trail.LightEmission = 0.7
	trail.FaceCamera = true
	trail.Transparency = NumberSequence.new(0.35, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Enabled = false
	trail.Parent = part
	return { part = part, trail = trail, alpha = part.Transparency }
end

local function launchGems(rockId: string, position: Vector3, color: Color3, floor: number, collector: BasePart, onArrive: ((number, Vector3) -> ())?)
	local count = math.min(CONFIG.collectGems + math.floor(RockFeel.heat() * 4), CONFIG.maxGems)
	if RockFeel.tier() == 1 or RockFeel.reducedMotion() then
		count = 3
	end
	for i = 1, count do
		local item = takeGem(rockId, color)
		local part, trail = item.part, item.trail
		local angle = (i / count) * math.pi * 2 + random:NextNumber(-0.4, 0.4)
		part.Transparency = item.alpha
		part.CFrame = CFrame.new(position)
		trail.Color = ColorSequence.new(color:Lerp(WHITE, 0.35), color:Lerp(Looks.rarityColor(rockId), 0.5))
		trail.Enabled = false
		trail:Clear()
		table.insert(gems, {
			item = item, rockId = rockId, part = part, trail = trail, target = collector, position = position,
			velocity = Vector3.new(math.cos(angle) * 11, random:NextNumber(20, 28), math.sin(angle) * 11),
			age = 0, wait = CONFIG.gemFly + (i - 1) * 0.055, floor = floor + 0.35, index = i, color = color, onArrive = onArrive,
		})
	end
end

local function updateGems(dt: number)
	for i = #gems, 1, -1 do
		local gem = gems[i]
		gem.age += dt
		local goal = gem.target.Position + Vector3.new(0, 0.6, 0)
		if gem.age < gem.wait then
			-- Primero saltan y botan alrededor de la roca...
			gem.velocity -= Vector3.new(0, 90 * dt, 0)
			gem.position += gem.velocity * dt
			if gem.position.Y < gem.floor and gem.velocity.Y < 0 then
				gem.position = Vector3.new(gem.position.X, gem.floor, gem.position.Z)
				gem.velocity = Vector3.new(gem.velocity.X * 0.6, -gem.velocity.Y * 0.45, gem.velocity.Z * 0.6)
			end
		else
			-- ...y luego vuelan hacia el jugador cada vez más rápido.
			if not gem.trail.Enabled and RockFeel.tier() > 1 then
				gem.trail.Enabled = true
			end
			local speed = 18 + (gem.age - gem.wait) * 260
			local offset = goal - gem.position
			if offset.Magnitude > 0.01 then
				gem.position += offset.Unit * math.min(speed * dt, offset.Magnitude)
			end
		end
		gem.part.CFrame = CFrame.new(gem.position) * CFrame.Angles(gem.age * 9, gem.age * 7, 0)
		local arrived = gem.age >= gem.wait and (goal - gem.position).Magnitude < 1.4
		if arrived or gem.age > 2.5 or not gem.target.Parent then
			gem.trail.Enabled = false
			gem.part.Transparency = 1
			table.remove(gems, i)
			local free = freeGems[gem.rockId]
			if #free < CONFIG.maxGems then
				table.insert(free, gem.item)
			else
				gem.part:Destroy()
			end
			if arrived then
				burst(gem.position, Vector3.yAxis, RockFeel.profile("crystal"), gem.color, 0.5, 0.6, 180)
				if gem.onArrive then
					gem.onArrive(gem.index, gem.position)
				end
			end
		end
	end
end

------------------------------------------------------------------ GOLPE, ETAPA Y ROTURA
-- El núcleo de un taladro nuevo se enciende: una luz de su color que se apaga despacio y, si no
-- pides menos destellos, un fogonazo pequeño en la base de la broca.
local core: PointLight? = nil
function Effects.ignite(handle: BasePart, offset: Vector3, color: Color3)
	local lamp = core
	if not lamp or not lamp.Parent then
		lamp = Instance.new("PointLight")
		core = lamp
	end
	local light = lamp :: PointLight
	light.Name = "Nucleo"
	light.Color = color
	light.Range = 14
	light.Brightness = if RockFeel.reducedFlashes() then 1 else 3
	light.Parent = handle
	TweenService:Create(light, TweenInfo.new(1.6, Enum.EasingStyle.Sine, Enum.EasingDirection.In), { Brightness = 0 }):Play()
	if RockFeel.tryFlash() then
		local at = (handle.CFrame * CFrame.new(offset)).Position
		flash(at, color, 2.4, 0.3, false)
		burst(at, nil, RockFeel.profile("metal"), color, 1, 0.7, 180)
	end
end

-- Golpe sobre una roca. direction = hacia dónde salen las chispas (normalmente hacia el jugador).
-- strength = 1 en un golpe corriente; sube cuanto más pedazo de roca se lleva (hasta 2).
function Effects.impact(position: Vector3, stone: Color3, ore: Color3, material: string, direction: Vector3?, floor: number?, strength: number?)
	local force = strength or 1
	local profile = RockFeel.profile(material)
	burst(position, direction, profile, ore, force, 0.7 + force * 0.3 + RockFeel.heat() * 0.3, 55)
	if RockFeel.tryFlash() then flash(position, ore, 1.1 + force * 0.4, 0.12, false) end
	Effects.chips(position, stone, ore, material, CONFIG.chipsPerHit * force, 8 + 3 * force, { direction = direction, floor = floor, size = 0.24 + 0.1 * force })
	Effects.flashTarget(ore, 0.72)
end

-- La roca pierde una etapa: cae un buen trozo desde lo alto. En la última asoma el mineral.
function Effects.stage(position: Vector3, stone: Color3, ore: Color3, material: string, stage: number, floor: number)
	local far = cameraDistance(position) > CONFIG.farCut
	local amount = if far then 0.4 else 1
	local profile = RockFeel.profile(material)
	burst(position, Vector3.yAxis, profile, ore, (1 + stage * 0.5) * amount, 1.25, 120)
	Effects.chips(position, stone, ore, material, (5 + stage * 3) * amount, 15 + stage * 2, { floor = floor, size = 0.5 + stage * 0.1 })
	if stage == 3 then
		burst(position, Vector3.yAxis, RockFeel.profile("crystal"), ore, 1.4 * amount, 1, 100) -- brillo del mineral
	end
	if not far and RockFeel.tryFlash() then
		flash(position, ore, 2.6 + stage * 0.6, 0.18, stage == 3)
	end
end

-- Rotura de una roca. collector = pieza hacia la que vuelan las gemas (tu personaje) o nil.
-- withGems = false si no te llevas nada (mochila llena). rockId = qué mineral es (forma de las gemas).
-- onArrive(índice, posición) se llama cuando cada gema llega a ti.
function Effects.rockBreak(position: Vector3, stone: Color3, ore: Color3, material: string, collector: BasePart?, withGems: boolean?, rockId: string?, onArrive: ((number, Vector3) -> ())?)
	local distance = cameraDistance(position)
	if not collector and distance > RockFeel.limits().others then
		return
	end
	local amount = if collector then 1 + RockFeel.heat() * 0.5 elseif distance > CONFIG.farCut then 0.4 else 0.65
	local floor = floorAt(position)
	local profile = RockFeel.profile(material)
	burst(position, Vector3.yAxis, profile, ore, 3 * amount, 1.6, 180)
	Effects.chips(position, stone, ore, material, CONFIG.chipsOnBreak * amount, 22, { floor = floor, size = 0.7 })
	shockwave(Vector3.new(position.X, floor + 0.15, position.Z), ore, CONFIG.ringSize * (0.7 + 0.3 * amount), collector ~= nil)
	if collector then
		if RockFeel.tryFlash() then
			flash(position, ore, 6, 0.26, true)
		end
		-- Los minerales buenos se celebran más: destellos del color de su rareza.
		local finish = if rockId then Looks.finish(rockId) else 1
		if rockId and finish >= 3 then
			burst(position, Vector3.yAxis, RockFeel.profile("crystal"), Looks.rarityColor(rockId), finish - 1.5, 0.8 + finish * 0.2, 120)
		end
		if withGems ~= false then
			launchGems(rockId or "Piedra", position, ore, floor, collector, onArrive)
		end
	end
end

------------------------------------------------------------------ CONTORNO
local highlight: Highlight? = nil

-- Contorno de la roca que estás minando. Pasa nil para quitarlo.
function Effects.setTarget(rock: Instance?)
	-- Encender el contorno o cambiarlo de roca cuesta un fotograma largo (unos 45 ms medidos en Studio):
	-- en calidad baja se pica sin contorno.
	if RockFeel.tier() == 1 then
		rock = nil
		if not highlight then
			return
		end
	end
	if not highlight then
		local h = Instance.new("Highlight")
		h.Name = "DrillTarget"
		h.DepthMode = Enum.HighlightDepthMode.Occluded
		h.FillTransparency = 1
		h.OutlineColor = WHITE
		h.OutlineTransparency = 0.15
		h.Parent = workspace
		highlight = h
	end
	local h = highlight :: Highlight
	if h.Adornee ~= rock then
		h.Adornee = rock
	end
	h.Enabled = rock ~= nil
	-- El contorno se calienta con el ritmo: de blanco a naranja.
	h.OutlineColor = WHITE:Lerp(HOT, RockFeel.heat())
end

function Effects.flashTarget(color: Color3, strength: number)
	local h = highlight
	if h and h.Enabled and not RockFeel.reducedFlashes() then
		h.FillColor = color:Lerp(WHITE, 0.5)
		h.FillTransparency = strength
		tween(h, 0.14, { FillTransparency = 1 })
	end
end

local started = false
function Effects.start()
	if started then
		return
	end
	started = true
	RockFeel.start()
	RunService.RenderStepped:Connect(function(dt)
		debug.profilebegin("MineFx")
		dt = math.min(dt, 0.1)
		advanceWaves(dt)
		updateChips(dt)
		updateGems(dt)
		debug.profileend()
	end)
end

return Effects
