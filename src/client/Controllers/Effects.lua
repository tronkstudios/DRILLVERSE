-- Efectos visuales del minado (solo en el cliente). Todo en estilo cubo/vóxel:
--   Effects.impact     -> golpe: destello, chispas, polvo y cubitos del color del mineral
--   Effects.rockBreak  -> rotura: onda expansiva, fogonazo, lluvia de cubos y gemas que vuelan al jugador
--   Effects.setTarget  -> contorno en la roca que estás minando (parpadea en cada golpe)
-- Ajusta las cantidades en CONFIG si quieres más o menos espectáculo.
local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Effects = {}

local CONFIG = {
	chipsPerHit = 4,
	chipsOnBreak = 18,
	sparksPerHit = 12,
	sparksOnBreak = 45,
	collectOrbs = 7, -- gemas que vuelan hacia ti al romper tu roca
	ringSize = 18, -- diámetro final de la onda expansiva
}
Effects.CONFIG = CONFIG

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local WHITE = Color3.new(1, 1, 1)
local random = Random.new()

local highlight: Highlight? = nil
local orbs: { { part: BasePart, target: BasePart, velocity: Vector3, age: number } } = {}

local function fxPart(props: { [string]: any }): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	for key, value in props do
		(part :: any)[key] = value
	end
	part.Parent = workspace
	return part
end

local function tween(obj: Instance, time: number, goal: { [string]: any }, style: Enum.EasingStyle?)
	TweenService:Create(obj, TweenInfo.new(time, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

-- Punto invisible con emisores de partículas; se borra solo.
local function emitterPoint(position: Vector3, direction: Vector3?): Attachment
	local attachment = Instance.new("Attachment")
	attachment.WorldCFrame = if direction and direction.Magnitude > 0.01
		then CFrame.lookAt(position, position + direction)
		else CFrame.new(position)
	attachment.Parent = workspace.Terrain
	Debris:AddItem(attachment, 2.5)
	return attachment
end

local function sparks(parent: Attachment, color: Color3, count: number, speed: number, spread: number)
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.Color = ColorSequence.new(WHITE, color)
	e.LightEmission = 0.9
	e.Brightness = 3
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 0) })
	e.Lifetime = NumberRange.new(0.25, 0.6)
	e.Speed = NumberRange.new(speed * 0.5, speed)
	e.SpreadAngle = Vector2.new(spread, spread)
	e.Acceleration = Vector3.new(0, -50, 0)
	e.Drag = 2
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-300, 300)
	e.Parent = parent
	e:Emit(count)
end

local function dust(parent: Attachment, color: Color3, count: number, size: number)
	local e = Instance.new("ParticleEmitter")
	e.Rate = 0
	e.Texture = SMOKE
	e.Color = ColorSequence.new(Color3.fromRGB(205, 200, 195):Lerp(color, 0.35))
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.4), NumberSequenceKeypoint.new(1, size) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.45, 0.9)
	e.Speed = NumberRange.new(2, 7)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 3
	e.Rotation = NumberRange.new(0, 360)
	e.RotSpeed = NumberRange.new(-60, 60)
	e.Parent = parent
	e:Emit(count)
end

-- Cubo de luz que crece y se desvanece, con un destello que ilumina alrededor.
local function flash(position: Vector3, color: Color3, size: number, time: number)
	local cube = fxPart({
		Size = Vector3.one * size * 0.3,
		Color = color:Lerp(WHITE, 0.6),
		Transparency = 0.15,
		CFrame = CFrame.new(position) * CFrame.Angles(random:NextNumber(0, 6.28), random:NextNumber(0, 6.28), 0),
	})
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = 4
	light.Range = size * 5
	light.Parent = cube
	tween(cube, time, { Size = Vector3.one * size, Transparency = 1 })
	tween(light, time, { Brightness = 0 })
	Debris:AddItem(cube, time + 0.05)
end

-- Cubitos del color del mineral que salen despedidos. bounce = rebotan en el suelo.
function Effects.chips(position: Vector3, color: Color3, count: number, power: number, neon: boolean?, bounce: boolean?)
	for _ = 1, count do
		local size = random:NextNumber(0.25, 0.6) * (if bounce then 1.4 else 1)
		local chip = Instance.new("Part")
		chip.Size = Vector3.one * size
		chip.Color = color:Lerp(WHITE, random:NextNumber(0, 0.3))
		chip.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		chip.CanCollide = bounce == true
		chip.CanQuery = false
		chip.CanTouch = false
		chip.CastShadow = false
		chip.CustomPhysicalProperties = PhysicalProperties.new(0.01, 0.4, 0.6)
		chip.CFrame = CFrame.new(position) * CFrame.Angles(random:NextNumber(0, 6.28), random:NextNumber(0, 6.28), 0)
		chip.Parent = workspace
		chip.AssemblyLinearVelocity = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(0.7, 1.8), random:NextNumber(-1, 1)) * power
		chip.AssemblyAngularVelocity = Vector3.new(random:NextNumber(-25, 25), random:NextNumber(-25, 25), random:NextNumber(-25, 25))
		local life = random:NextNumber(0.6, 1) * (if bounce then 1.6 else 1)
		TweenService:Create(chip, TweenInfo.new(life * 0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.In, 0, false, life * 0.6), { Size = Vector3.zero }):Play()
		Debris:AddItem(chip, life)
	end
end

-- Golpe sobre una roca. direction = hacia dónde salen las chispas (normalmente hacia el jugador).
function Effects.impact(position: Vector3, color: Color3, direction: Vector3?, neon: boolean?)
	local point = emitterPoint(position, direction)
	sparks(point, color, CONFIG.sparksPerHit, 26, 65)
	dust(point, color, 3, 2.2)
	flash(position, color, 2.2, 0.16)
	Effects.chips(position, color, CONFIG.chipsPerHit, 15, neon)
	Effects.flashTarget(color)
end

-- Rotura de una roca. collector = pieza hacia la que vuelan las gemas (tu personaje) o nil.
function Effects.rockBreak(position: Vector3, color: Color3, collector: BasePart?)
	local point = emitterPoint(position)
	sparks(point, color, CONFIG.sparksOnBreak, 42, 180)
	dust(point, color, 12, 6)
	flash(position, color, 7, 0.3)
	Effects.chips(position, color, CONFIG.chipsOnBreak, 28, false, true)

	-- Onda expansiva a ras de suelo.
	local ring = fxPart({
		Size = Vector3.new(2, 0.25, 2),
		Color = color:Lerp(WHITE, 0.4),
		Transparency = 0.25,
		CFrame = CFrame.new(position - Vector3.new(0, 1, 0)),
	})
	tween(ring, 0.4, { Size = Vector3.new(CONFIG.ringSize, 0.05, CONFIG.ringSize), Transparency = 1 })
	Debris:AddItem(ring, 0.45)

	-- Columna de luz.
	local beam = fxPart({ Size = Vector3.new(1.6, 1, 1.6), Color = color:Lerp(WHITE, 0.5), Transparency = 0.3, CFrame = CFrame.new(position) })
	tween(beam, 0.35, { Size = Vector3.new(0.1, 22, 0.1), Transparency = 1, CFrame = CFrame.new(position + Vector3.new(0, 9, 0)) })
	Debris:AddItem(beam, 0.4)

	if collector then
		for _ = 1, CONFIG.collectOrbs do
			local orb = fxPart({ Size = Vector3.one * 0.55, Color = color:Lerp(WHITE, 0.25), CFrame = CFrame.new(position) })
			table.insert(orbs, {
				part = orb,
				target = collector,
				velocity = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(0.8, 1.6), random:NextNumber(-1, 1)) * 22,
				age = 0,
			})
		end
	end
	if highlight and highlight.Adornee and not highlight.Adornee:IsDescendantOf(workspace) then
		Effects.setTarget(nil)
	end
end

-- Contorno de la roca que estás minando. Pasa nil para quitarlo.
function Effects.setTarget(rock: Instance?)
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
end

function Effects.flashTarget(color: Color3)
	local h = highlight
	if h and h.Enabled then
		h.FillColor = color:Lerp(WHITE, 0.5)
		h.FillTransparency = 0.35
		tween(h, 0.18, { FillTransparency = 1 })
	end
end

local function updateOrbs(dt: number)
	for i = #orbs, 1, -1 do
		local orb = orbs[i]
		orb.age += dt
		local goal = orb.target.Position
		local position = orb.part.Position
		if orb.age < 0.3 then
			-- Primero saltan hacia fuera...
			orb.velocity -= orb.velocity * math.min(dt * 5, 1)
			position += orb.velocity * dt
		else
			-- ...y luego vuelan hacia el jugador cada vez más rápido.
			local speed = 30 + (orb.age - 0.3) * 160
			local offset = goal - position
			position += offset.Unit * math.min(speed * dt, offset.Magnitude)
		end
		orb.part.CFrame = CFrame.new(position) * CFrame.Angles(orb.age * 9, orb.age * 7, 0)
		if (goal - position).Magnitude < 1.2 or orb.age > 2 or not orb.target.Parent then
			orb.part:Destroy()
			table.remove(orbs, i)
		end
	end
end

local started = false
function Effects.start()
	if started then
		return
	end
	started = true
	RunService.RenderStepped:Connect(updateOrbs)
end

return Effects
