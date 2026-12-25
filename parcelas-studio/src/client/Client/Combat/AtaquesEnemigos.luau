-- Cómo se ven los ataques enemigos (josemi, 25-12: «mejorar los efectos visuales de los ataques»).
-- La forma dice qué hacer, no solo el color: aro LISO y rojo = se para con la guardia; aro CON DIENTES y
-- naranja = no se para, sal de ahí. Flechas en el suelo = por ahí viene. El relleno crece y, al llegar al
-- borde, llega el golpe. Todo sale de Beams, piezas talladas y partículas del motor: no se sube nada.
--   Ataques.circulo(centro, radio, imparable, tierra?)   Ataques.carril(largo, ancho, fino)
--      marca:pinta(cframe, avance)  marca:quita()  carril:alarga(largo)
--   Ataques.carga(model, root, tamaño, ataque, segundos)  la energía se junta en la punta mientras prepara
--   Ataques.golpe(model, root, tamaño, ataque)            estocada, embestida, pisotón, giro, topo, mecha
--   Ataques.onda(centro, radio, color, fuerte)            onda en el suelo con grietas y piedras
--   Ataques.broca(posición, dirección, color) -> proyectil:mueve(posición, dt) :quita()
--   Ataques.impacto(posición, dirección, color)           Ataques.herido(model?)  borde rojo del lado del golpe
--   Ataques.paso(dt, ahora)                               lo llama Telegraphs en cada fotograma
-- En móvil lleva la mitad de piezas; con «reducir movimiento» nada gira ni salta.
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Combat = require(ReplicatedStorage:WaitForChild("Shared").Config.Combat)
local VFX = require(script.Parent.VFX)

local player = Players.LocalPlayer
local Ataques = {}

local V = Vector3.new
local RGB = Color3.fromRGB
local UP, PI = Vector3.yAxis, math.pi
local RED, ORANGE, HOT, WHITE = RGB(255, 48, 58), RGB(255, 134, 12), RGB(255, 240, 160), Color3.new(1, 1, 1)
local EARTH = { RGB(122, 96, 70), RGB(92, 76, 60), RGB(150, 120, 90) }
local DARK = RGB(30, 22, 30)
local LIFT = 0.22 -- studs sobre el suelo
local FAR = { small = 90, full = 170 } -- más lejos no se dibuja

local live = {} -- efectos que se mueven solos: { start, life, step(u, now, dt), drop() }

local function amount(count: number): number
	return if VFX.quiet() then math.ceil(count * 0.25) elseif VFX.small then math.ceil(count * 0.5) else count
end
local function visible(position: Vector3): boolean
	local camera = workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - position).Magnitude < (if VFX.small then FAR.small else FAR.full)
end
local function animate(life: number, step, drop)
	table.insert(live, { start = os.clock(), life = life, step = step, drop = drop })
end

------------------------------------------------------------------ TRAZOS EN EL SUELO
-- Altura del suelo en un punto (las parcelas son planas; la zona salvaje, no).
local groundParams = nil
local function groundAt(position: Vector3, base: number): number
	if not groundParams then
		groundParams = RaycastParams.new()
		groundParams.FilterType = Enum.RaycastFilterType.Include
		groundParams.FilterDescendantsInstances = { workspace.Terrain, workspace:FindFirstChild("Map") }
	end
	local hit = workspace:Raycast(V(position.X, base + 5, position.Z), UP * -11, groundParams)
	if not hit then
		return base
	end
	-- Sobre una roca o una caja no se sube; por una cuesta de terreno, sí.
	local allowed = if hit.Instance == workspace.Terrain then 4.5 else 1
	return if math.abs(hit.Position.Y - base) <= allowed then hit.Position.Y else base
end

local function anchor(cframe: CFrame): Part
	return VFX.part({ Name = "MarcaAtaque", Transparency = 1, Size = V(0.2, 0.2, 0.2), Material = Enum.Material.SmoothPlastic, CFrame = cframe })
end
-- Punto de un trazo tumbado: `width` es hacia dónde se ensancha.
local function flat(position: Vector3, width: Vector3): CFrame
	return CFrame.fromMatrix(position, width:Cross(UP), width, UP)
end
local function point(part: BasePart, cframe: CFrame): Attachment
	local at = Instance.new("Attachment")
	at.CFrame = cframe
	at.Parent = part
	return at
end
local function beam(part: BasePart, from: Attachment, to: Attachment, width0: number, width1: number, color: Color3, fade: number, glow: number?, segments: number?): Beam
	local b = Instance.new("Beam")
	b.Attachment0, b.Attachment1 = from, to
	b.Width0, b.Width1 = width0, width1
	b.CurveSize0, b.CurveSize1 = 0, 0
	b.Color = ColorSequence.new(color)
	b.Transparency = NumberSequence.new(fade)
	b.LightEmission, b.LightInfluence = glow or 0, 0
	b.FaceCamera = false
	b.Segments = segments or 1
	b.Parent = part
	return b
end

-- Aro de `count` arcos. layers = { { ancho, transparencia, brillo }, ... }. standing: de pie, como un muro.
local function newRing(part: BasePart, count: number, color: Color3, layers, standing: boolean?)
	local ring = { points = {}, beams = {}, count = count, k = 4 / 3 * math.tan(PI / 2 / count), standing = standing }
	for i = 1, count do
		ring.points[i] = point(part, CFrame.new())
	end
	for i = 1, count do
		for n, layer in layers do
			table.insert(ring.beams, { beam = beam(part, ring.points[i], ring.points[i % count + 1], layer[1], layer[1], color, layer[2], layer[3], if count >= 8 then 5 else 10), layer = n, fade = layer[2] })
		end
	end
	return ring
end
local function setRing(ring, radius: number, heights, share: number?)
	for i, at in ring.points do
		local a = (i - 1) / ring.count * PI * 2
		local c, s = math.cos(a), math.sin(a)
		local position = V(c * radius, LIFT + (if heights then heights[i] * (share or 1) else 0), s * radius)
		at.CFrame = if ring.standing then CFrame.fromMatrix(position, V(-s, 0, c), UP) else CFrame.fromMatrix(position, V(-s, 0, c), V(c, 0, s), UP)
	end
	for _, b in ring.beams do
		b.beam.CurveSize0, b.beam.CurveSize1 = ring.k * radius, ring.k * radius
	end
end
local function fadeRing(ring, u: number, width: number?)
	for _, b in ring.beams do
		b.beam.Transparency = NumberSequence.new(b.fade + (1 - b.fade) * u)
		if width then
			b.beam.Width0, b.beam.Width1 = width, width
		end
	end
end

local Circle = {}
Circle.__index = Circle
function Circle:pinta(cframe: CFrame, u: number, now: number)
	local r = self.radius
	setRing(self.edge, math.max(r * u, 0.3), self.heights, u)
	self.fill.Size = V(0.12, r * 2 * math.max(u, 0.03), r * 2 * math.max(u, 0.03))
	if self.gear and not VFX.quiet() then
		self.gear.CFrame = CFrame.new(self.center) * CFrame.Angles(0, now * 1.1, 0)
	end
	-- Justo antes del golpe el borde se pone al rojo vivo.
	local hot = math.clamp((u - 0.78) / 0.2, 0, 1)
	if hot > 0 then
		local color = ColorSequence.new(self.color:Lerp(HOT, hot))
		for _, b in self.ring.beams do
			if b.layer == 1 then
				b.beam.Color = color
			end
		end
		self.fill.Transparency = 0.72 - 0.22 * hot
	end
	if self.mound then
		local h = 0.35 + 1.1 * u
		self.mound.Size = V(r * (0.7 + 0.5 * u), h, r * (0.7 + 0.5 * u))
		self.mound.CFrame = CFrame.new(self.center + UP * h * 0.35) * CFrame.Angles(0, if VFX.quiet() then 0 else math.sin(now * 40) * 0.05, 0)
	end
end
function Circle:quita()
	self.part:Destroy()
	self.fill:Destroy()
	self.back:Destroy()
	if self.gear then
		self.gear:Destroy()
	end
	if self.mound then
		self.mound:Destroy()
	end
end

function Ataques.circulo(center: Vector3, radius: number, unblockable: boolean, dirt: boolean?)
	local color = if unblockable then ORANGE else RED
	local self = setmetatable({ center = center, radius = radius, color = color, heights = {} }, Circle)
	self.part = anchor(CFrame.new(center))
	for i = 1, 8 do
		local a = (i - 1) / 8 * PI * 2
		self.heights[i] = groundAt(center + V(math.cos(a) * radius, 0, math.sin(a) * radius), center.Y) - center.Y
	end
	local glow = { 1.7, 0.7, 0.3 }
	self.ring = newRing(self.part, 8, color, if VFX.small then { { 0.5, 0, 0 } } else { { 0.5, 0, 0 }, glow })
	setRing(self.ring, radius, self.heights)
	if not unblockable then
		local second = newRing(self.part, 8, color, { { 0.22, 0.25, 0 } }) -- doble línea: escudo
		setRing(second, radius - 0.75, self.heights)
	end
	self.edge = newRing(self.part, 8, color:Lerp(HOT, 0.35), { { 0.3, 0.1, 0 } })
	local lying = CFrame.new(center + UP * 0.1) * CFrame.Angles(0, 0, PI / 2)
	self.back = VFX.part({ Shape = Enum.PartType.Cylinder, Size = V(0.1, radius * 2, radius * 2), CFrame = lying, Color = color, Transparency = 0.88 })
	self.fill = VFX.part({ Shape = Enum.PartType.Cylinder, Size = V(0.12, 0.3, 0.3), CFrame = lying, Color = color, Transparency = 0.72 })
	if unblockable then
		-- Dientes de broca hacia fuera: «sal de aquí».
		self.gear = anchor(CFrame.new(center))
		local teeth = math.clamp(math.floor(radius * (if VFX.small then 1.3 else 1.9)), 12, 28)
		for i = 1, teeth do
			local a = i / teeth * PI * 2
			local out = V(math.cos(a), 0, math.sin(a))
			local side = V(-math.sin(a), 0, math.cos(a))
			local h = UP * (LIFT + 0.04)
			beam(self.gear, point(self.gear, flat(out * (radius + 0.35) + h, side)), point(self.gear, flat(out * (radius + 2.1) + h, side)), 2, 0, color, 0.05)
		end
	end
	if dirt then -- el Topo empuja la tierra justo antes de salir
		self.mound = VFX.part({ Talla = "Domo", Size = V(radius, 0.4, radius), CFrame = CFrame.new(center), Color = EARTH[1], Material = Enum.Material.Ground })
	end
	return self
end

local Lane = {}
Lane.__index = Lane
function Lane:pinta(cframe: CFrame, u: number, now: number)
	-- Sigue la cuesta: mira la altura del final del carril de vez en cuando.
	if now >= self.look then
		self.look = now + 0.12
		local far = cframe * V(0, 0, -self.length)
		self.drop = math.clamp(groundAt(far, cframe.Position.Y) - cframe.Position.Y, -self.length * 0.3, self.length * 0.3)
	end
	local origin = cframe.Position
	local at = CFrame.lookAt(origin, cframe * V(0, self.drop, -self.length))
	self.part.CFrame = at
	local long = self.length * math.clamp(u, 0.02, 1)
	if self.back then
		self.back.CFrame = at * CFrame.new(0, 0.08, -self.length / 2)
		self.fill.Size = V(self.width, 0.12, long)
		self.fill.CFrame = at * CFrame.new(0, 0.1, -long / 2)
	end
	local run = if VFX.quiet() then 0 else now * 0.9
	for i, arrow in self.arrows do
		local z = -((i / #self.arrows + run) % 1) * (self.length - 3) - 1
		for n, p in arrow.points do
			local base = arrow.base[n]
			p.CFrame = base.Rotation + V(base.X, base.Y, z + base.Z)
		end
	end
	if self.laser then
		local wide = 0.18 + 0.34 * u * u
		self.laser.Width0, self.laser.Width1 = wide, wide
		self.laser.Color = ColorSequence.new(RED:Lerp(HOT, math.clamp((u - 0.6) / 0.4, 0, 1)))
	end
end
-- El rival se gira mientras apunta y la pared le queda más cerca o más lejos: cambia de largo sin crearse otra vez.
function Lane:alarga(length: number)
	if math.abs(length - self.length) < 0.05 then
		return
	end
	self.length = length
	for _, tip in self.tips do
		tip.at.CFrame = flat(tip.from + V(0, 0, -length), Vector3.xAxis)
	end
	if self.back then
		self.back.Size = V(self.width, 0.1, length)
	end
end
function Lane:quita()
	self.part:Destroy()
	if self.back then
		self.back:Destroy()
		self.fill:Destroy()
	end
end

function Ataques.carril(length: number, width: number, thin: boolean?)
	local self = setmetatable({ length = length, width = width, look = 0, drop = 0, arrows = {}, tips = {}, part = anchor(CFrame.new()) }, Lane)
	local part = self.part
	local right, ahead, lift = Vector3.xAxis, V(0, 0, -1), UP * LIFT
	if thin then -- puntería: un láser que se aviva
		local h = UP * 0.35
		local a, b = point(part, flat(h, right)), point(part, flat(h + ahead * length, right))
		self.tips[1] = { at = b, from = h }
		beam(part, a, b, 1.5, 1.5, RED, 0.78, 0.3)
		self.laser = beam(part, a, b, 0.2, 0.2, RED, 0, 0)
		return self
	end
	for _, side in { -1, 1 } do
		local x = right * side * width / 2
		local a, b = point(part, flat(x + lift, right)), point(part, flat(x + lift + ahead * length, right))
		table.insert(self.tips, { at = b, from = x + lift })
		beam(part, a, b, 0.45, 0.45, RED, 0)
		if not VFX.small then
			beam(part, a, b, 1.6, 1.6, RED, 0.74, 0.3)
		end
	end
	for i = 1, if VFX.small then 4 else 6 do
		local arm, back = width * 0.3, 1.7
		local base = {
			flat(V(-arm, LIFT + 0.05, back), ahead), flat(V(0, LIFT + 0.05, 0), ahead), flat(V(arm, LIFT + 0.05, back), ahead),
		}
		local arrow = { base = base, points = {} }
		for n = 1, 3 do
			arrow.points[n] = point(part, base[n])
		end
		beam(part, arrow.points[1], arrow.points[2], 1.25, 1.25, RED:Lerp(HOT, 0.3), 0.12)
		beam(part, arrow.points[2], arrow.points[3], 1.25, 1.25, RED:Lerp(HOT, 0.3), 0.12)
		self.arrows[i] = arrow
	end
	self.back = VFX.part({ Size = V(width, 0.1, length), Color = RED, Transparency = 0.9 })
	self.fill = VFX.part({ Size = V(width, 0.12, 0.5), Color = RED, Transparency = 0.74 })
	return self
end

------------------------------------------------------------------ PREPARACIÓN
local function emitter(parent: Instance, props): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.LightEmission = 1
	e.Rate = 0
	for key, value in props do
		(e :: any)[key] = value
	end
	e.Parent = parent
	return e
end
local function shrink(from: number, to: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(1, to) })
end
local function tipOf(root: BasePart): Vector3
	local tip = root:FindFirstChild("Tip")
	return if tip and tip:IsA("Attachment") then tip.WorldPosition else root.Position + root.CFrame.LookVector * root.Size.Z
end

-- La energía se junta en la punta del taladro y crece hasta soltarse.
function Ataques.carga(model: Model, root: BasePart, size: number, attack: string, seconds: number)
	local def = Combat.Attacks[attack]
	if not def or not visible(root.Position) then
		return
	end
	local color = if def.unblockable then ORANGE else RED
	local fuse = attack == "Fuse"
	local function where(): Vector3
		return if fuse then root.Position + UP * size * 0.95 else tipOf(root)
	end
	local reach = size * 0.55
	local holder = VFX.part({ Transparency = 1, Shape = Enum.PartType.Ball, Size = Vector3.one * reach * 2, Position = where() })
	local pull = emitter(holder, {
		Rate = amount(46), Speed = NumberRange.new(reach / 0.3), Lifetime = NumberRange.new(0.24, 0.32), SpreadAngle = Vector2.zero,
		Shape = Enum.ParticleEmitterShape.Sphere, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward,
		Color = ColorSequence.new(color, HOT), Size = shrink(size * 0.09, size * 0.03),
	})
	local orb = VFX.part({ Shape = Enum.PartType.Ball, Size = Vector3.one * 0.2, Position = where(), Color = color, Transparency = 0.15 })
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = color, size * 1.4, 0, false
	light.Parent = orb
	local dust = 0
	animate(seconds + 0.1, function(u, now)
		if not model.Parent or model:GetAttribute("State") ~= "Windup" then
			return true
		end
		local at = where()
		local beat = if VFX.quiet() then 1 else 1 + math.sin(now * (14 + 26 * u)) * 0.12
		orb.Size = Vector3.one * size * (0.06 + 0.24 * u * u) * beat
		orb.Position, holder.Position = at, at
		orb.Color = color:Lerp(HOT, u * u)
		light.Brightness = 2.6 * u * u
		-- La embestida escarba el suelo como un toro.
		if attack == "Charge" and now >= dust then
			dust = now + 0.2
			VFX.dust(model:GetPivot().Position - model:GetPivot().LookVector * size * 0.4, EARTH[3], amount(7))
		end
		return false
	end, function()
		pull.Enabled = false
		orb:Destroy()
		Debris:AddItem(holder, 0.4)
	end)
	if attack == "Burrow" then
		-- Se entierra: un surtidor de tierra mientras se hunde.
		local ground = model:GetPivot().Position
		VFX.cubeBurst(ground + UP * 0.5, EARTH, 12, 18, ground.Y)
		for i = 0, 3 do
			task.delay(i * (def.dig or 0.6) / 4, VFX.dust, ground, EARTH[3], amount(22))
		end
	end
end

------------------------------------------------------------------ GOLPES
-- Onda por el suelo: cresta, muro de energía, polvo en corro, grietas y piedras que saltan.
function Ataques.onda(center: Vector3, radius: number, color: Color3, strong: boolean?)
	if not visible(center) then
		return
	end
	local part = anchor(CFrame.new(center))
	local crest = newRing(part, 8, color, { { 1.6, 0.05, 0.4 } }) :: any
	local wall = if VFX.small then nil else newRing(part, 8, color:Lerp(WHITE, 0.35), { { 3, 0.45, 0.7 } }, true)
	local time = 0.26 + radius * 0.008
	local cracks, tips = {}, {}
	if strong then
		for i = 1, amount(9) do
			local a = i / amount(9) * PI * 2 + math.random() * 0.5
			local out, side = V(math.cos(a), 0, math.sin(a)), V(-math.sin(a), 0, math.cos(a))
			local lift = UP * (LIFT - 0.06)
			local wide = radius * 0.13
			local p0 = point(part, flat(lift, side))
			local p1 = point(part, flat(lift, side))
			local p2 = point(part, flat(lift, side))
			-- Las grietas se abren al paso de la onda.
			table.insert(tips, { p0, flat(out * radius * 0.1 + lift, side) })
			table.insert(tips, { p1, flat(out * radius * 0.42 + side * (math.random() - 0.5) * radius * 0.22 + lift, side) })
			table.insert(tips, { p2, flat(out * radius * (0.72 + math.random() * 0.2) + side * (math.random() - 0.5) * radius * 0.3 + lift, side) })
			table.insert(cracks, beam(part, p0, p1, wide, wide * 0.6, DARK, 0.1))
			table.insert(cracks, beam(part, p1, p2, wide * 0.6, 0, DARK, 0.1))
			table.insert(cracks, beam(part, p0, p1, wide * 0.5, wide * 0.3, color, 0, 0.5))
			table.insert(cracks, beam(part, p1, p2, wide * 0.3, 0, color, 0, 0.5))
		end
	end
	local rest = if strong then 1.5 else 0
	animate(time + rest, function(_, now, _, age)
		local u = math.clamp(age / time, 0, 1)
		local grow = 1 - (1 - u) ^ 2.4
		if u < 1 or crest then
			setRing(crest, math.max(radius * grow, 0.4))
			fadeRing(crest, u, 1.6 * (1 - 0.75 * u))
			if wall then
				setRing(wall, math.max(radius * grow, 0.4))
				fadeRing(wall, u, 3.2 * (1 - u))
			end
			for _, tip in tips do
				tip[1].CFrame = tip[2].Rotation + tip[2].Position * V(grow, 1, grow)
			end
		end
		if age > time * 1.2 then
			-- Se enfría: primero el brillo, luego la grieta.
			local cool = math.clamp((age - time * 1.2) / (rest * 0.45 + 0.01), 0, 1)
			local gone = math.clamp((age - time - rest * 0.5) / (rest * 0.5 + 0.01), 0, 1)
			for i, b in cracks do
				b.Transparency = NumberSequence.new(if (i - 1) % 4 >= 2 then cool else 0.1 + 0.9 * gone)
			end
		end
		return false
	end, function()
		part:Destroy()
	end)
	-- Polvo en corro, hacia fuera.
	local ringDust = VFX.part({ Transparency = 1, Shape = Enum.PartType.Cylinder, Size = V(0.4, radius * 1.1, radius * 1.1), CFrame = CFrame.new(center + UP * 0.6) * CFrame.Angles(0, 0, PI / 2) })
	emitter(ringDust, {
		LightEmission = 0, Shape = Enum.ParticleEmitterShape.Cylinder, ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface, ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward,
		Color = ColorSequence.new(EARTH[3]), Size = shrink(radius * 0.16, radius * 0.42), Speed = NumberRange.new(radius * 1.1, radius * 2), Drag = 3,
		Lifetime = NumberRange.new(0.45, 0.8), SpreadAngle = Vector2.new(12, 12), Transparency = NumberSequence.new(0.45, 1), Acceleration = V(0, 4, 0),
	}):Emit(amount(if strong then 34 else 20))
	Debris:AddItem(ringDust, 1)
	-- Piedras que asoman al paso de la onda y vuelven a hundirse.
	if strong and not VFX.quiet() then
		local count = amount(math.clamp(math.floor(radius * 1.1), 8, 18))
		for i = 1, count do
			local a = (i + math.random() * 0.6) / count * PI * 2
			local far = radius * (0.55 + math.random() * 0.4)
			local w = 0.8 + math.random() * 1.1
			local tall = w * (1.6 + math.random())
			local at = center + V(math.cos(a) * far, 0, math.sin(a) * far)
			local lean = CFrame.lookAt(at, at + V(math.cos(a), 0, math.sin(a))) * CFrame.Angles(-0.45, 0, math.random() - 0.5)
			local spike = VFX.part({
				Talla = if i % 3 == 0 then "Cristal" else "Roca", Size = V(w, tall, w), CFrame = lean * CFrame.new(0, -tall, 0),
				Color = if i % 3 == 0 then color else EARTH[i % 2 + 1], Material = if i % 3 == 0 then Enum.Material.Neon else Enum.Material.Slate,
			})
			local down = spike.CFrame
			task.delay(time * far / radius * 0.8, function()
				VFX.tween(spike, 0.1, { CFrame = down + lean.UpVector * tall * 1.25 }, Enum.EasingStyle.Back)
				task.delay(0.38, VFX.tween, spike, 0.4, { CFrame = down }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			end)
			Debris:AddItem(spike, time + 1)
		end
	end
end

-- Lanza de energía: el taladro se estira hacia delante y se recoge.
local function spear(root: BasePart, size: number, color: Color3, seconds: number, long: number)
	local drill = VFX.energyDrill(size * long, size * 0.3, color)
	animate(seconds, function(u, now)
		if not root.Parent then
			return true
		end
		local look = root.CFrame.LookVector
		local reach = math.sin(math.min(u * 1.7, 1) * PI / 2)
		local from = tipOf(root) - look * size * 0.55
		drill:update(CFrame.lookAt(from, from + look), 0.35 + 0.65 * reach, now * 38, math.clamp((u - 0.55) / 0.45, 0, 1))
		return false
	end, function()
		drill:destroy()
	end)
end

-- Cuchillas de luz que dan vueltas alrededor del enemigo.
local function whirl(model: Model, radius: number, size: number, color: Color3, seconds: number)
	local function blades(count: number, r: number, height: number, tint: Color3)
		local part = anchor(CFrame.new())
		local arc = math.rad(105)
		local curve = 4 / 3 * math.tan(arc / 4) * r
		local list = {}
		for i = 1, count do
			local ends = {}
			for n, a in { i / count * PI * 2, i / count * PI * 2 + arc } do
				ends[n] = point(part, CFrame.fromMatrix(V(math.cos(a) * r, height, math.sin(a) * r), V(-math.sin(a), 0, math.cos(a)), V(math.cos(a), 0, math.sin(a)), UP))
			end
			local b = beam(part, ends[1], ends[2], 0, r * 0.34, tint, 0.15, 0.5, 14)
			b.CurveSize0, b.CurveSize1 = curve, curve
			table.insert(list, b)
		end
		return part, list
	end
	local low, lowBeams = blades(3, radius * 0.92, size * 0.25, color)
	local high, highBeams = blades(if VFX.small then 2 else 3, radius * 0.66, size * 0.7, WHITE:Lerp(color, 0.4))
	local puff = 0
	animate(seconds, function(u, now)
		if not model.Parent then
			return true
		end
		local at = CFrame.new(model:GetPivot().Position)
		local turn = if VFX.quiet() then 0 else now * 17
		low.CFrame = at * CFrame.Angles(0, -turn, 0)
		high.CFrame = at * CFrame.Angles(0, -turn * 1.35 + 1, 0)
		local fade = math.clamp((u - 0.7) / 0.3, 0, 1)
		if fade > 0 then
			for _, list in { lowBeams, highBeams } do
				for _, b in list do
					b.Transparency = NumberSequence.new(0.15 + 0.85 * fade)
				end
			end
		end
		if now >= puff then
			puff = now + 0.12
			VFX.dust(at.Position, EARTH[3], amount(10))
		end
		return false
	end, function()
		low:Destroy()
		high:Destroy()
	end)
end

-- Embestida: cono de energía por delante, polvo y rayas de velocidad.
local function ram(model: Model, size: number, color: Color3)
	local drill = VFX.energyDrill(size * 1.25, size * 0.62, color)
	local puff = 0
	animate(1.2, function(_, now, _, age)
		if not model.Parent or (age > 0.1 and model:GetAttribute("State") ~= "Strike") then
			return true
		end
		local pivot = model:GetPivot()
		local look = pivot.LookVector
		local front = pivot.Position + UP * size * 0.6 + look * size * 0.62
		drill:update(CFrame.lookAt(front, front + look), math.min(1, 0.4 + age * 5), now * 30, 0.35)
		if now >= puff then
			puff = now + (if VFX.small then 0.12 else 0.06)
			VFX.dust(pivot.Position - look * size * 0.5, EARTH[3], amount(9))
			for _ = 1, amount(2) do
				local off = pivot.RightVector * (math.random() - 0.5) * size * 1.6 + UP * math.random() * size
				VFX.streak(front + off, -look, color:Lerp(WHITE, 0.4), size * 1.7, 0.22)
			end
		end
		return false
	end, function()
		drill:destroy()
	end)
end

local function near(position: Vector3): number
	return (workspace.CurrentCamera.CFrame.Position - position).Magnitude
end

function Ataques.golpe(model: Model, root: BasePart, size: number, attack: string)
	local def = Combat.Attacks[attack]
	if not def or not visible(root.Position) then
		return
	end
	local accent = model:GetAttribute("Accent")
	local color = if typeof(accent) == "Color3" then accent else Combat.ENEMY_ENERGY
	local danger = if def.unblockable then ORANGE else RED
	if attack == "Spin" then
		VFX.sound("Dodge", root.Position, 0.72, 0.9)
		whirl(model, def.radius + size / 2, size, color, def.strike)
	elseif def.radius then
		local radius = def.radius + size / 2
		task.delay(def.strike * (if attack == "Burrow" then 0.3 else 0.5), function()
			local at = if model.Parent then model:GetPivot().Position else root.Position
			at = V(at.X, groundAt(at, at.Y), at.Z)
			Ataques.onda(at, radius, if attack == "Fuse" then danger else color, true)
			VFX.sound(if attack == "Fuse" then "Shatter" else "Slam", at, if radius < 9 then 1.15 else 0.95, 0.9)
			VFX.cubeBurst(at + UP * 0.5, { EARTH[1], EARTH[2], color }, if attack == "Fuse" then 18 else 12, 26, at.Y)
			if attack == "Fuse" then
				local heart = at + UP * size * 0.6
				VFX.flash(heart, HOT, radius * 1.5, 0.32)
				VFX.star(heart, WHITE, radius * 2.2, 0.3)
				VFX.sparks(heart, ORANGE, amount(44), 52)
				VFX.scorch(at + UP * 0.12, radius * 1.3, 3)
			elseif attack == "Burrow" then
				VFX.pillar(at + UP * size, EARTH[3], size * 0.9, size * 3, 0.45)
			end
			local distance = near(at)
			if distance < 80 then
				VFX.shake(if distance < radius + 14 then 1.1 else 0.45, 0.4)
			end
		end)
	elseif attack == "Charge" then
		VFX.sound("Dodge", root.Position, 0.6, 1)
		ram(model, size, color)
	else
		local tip, look = tipOf(root), root.CFrame.LookVector
		local shot = def.speed ~= nil
		VFX.sound("Slash", tip, if shot then 1.35 else 0.8, 0.7)
		VFX.sparks(tip, color, amount(if shot then 18 else 14), 35)
		VFX.flash(tip, color:Lerp(HOT, 0.4), size * (if shot then 0.9 else 0.55), 0.16)
		-- Boca de fuego o punta: aro de cara al golpe.
		local mouth = anchor(CFrame.lookAt(tip, tip + look) * CFrame.Angles(PI / 2, 0, 0))
		local ring = newRing(mouth, 4, color:Lerp(WHITE, 0.3), { { size * 0.16, 0, 0.6 } })
		animate(0.24, function(u)
			setRing(ring, size * (0.15 + 0.75 * (1 - (1 - u) ^ 2)))
			fadeRing(ring, u)
			return false
		end, function()
			mouth:Destroy()
		end)
		if not shot then
			spear(root, size, color, def.strike + 0.08, if attack == "Jab" then 1 else 1.45)
		end
		for _ = 1, amount(5) do
			local off = V(math.random() - 0.5, math.random() - 0.5, math.random() - 0.5) * size * 0.7
			VFX.streak(tip + off - look * 2, look, color:Lerp(WHITE, 0.3), size * 1.3, 0.2)
		end
	end
end

------------------------------------------------------------------ PROYECTILES
local Bit = {}
Bit.__index = Bit
function Bit:mueve(position: Vector3, dt: number)
	self.at = position
	self.spin += dt * 34
	local cf = CFrame.lookAt(position, position + self.dir)
	self.core.CFrame = cf
	self.drill:update(cf * CFrame.new(0, 0, 1.6), 1, self.spin, 0)
end
function Bit:quita()
	self.drill:destroy()
	self.core:Destroy()
end

-- Una broca de verdad, con su rosca girando, estela y luz.
function Ataques.broca(position: Vector3, dir: Vector3, color: Color3)
	local core = VFX.part({ Transparency = 0.2, Size = V(0.7, 0.7, 1.4), Color = color:Lerp(WHITE, 0.5), CFrame = CFrame.lookAt(position, position + dir) })
	VFX.trail(core, color, 1.5, 0.3)
	if not VFX.small then
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness = color, 9, 1.2
		light.Parent = core
	end
	local self = setmetatable({ core = core, drill = VFX.energyDrill(3.4, 0.85, color), dir = dir, spin = 0, at = position }, Bit)
	self:mueve(position, 0)
	return self
end

function Ataques.impacto(position: Vector3, dir: Vector3, color: Color3)
	VFX.sparks(position, color, amount(20), 34)
	VFX.flash(position, color, 5, 0.16)
	local face = anchor(CFrame.lookAt(position, position + dir) * CFrame.Angles(PI / 2, 0, 0))
	local ring = newRing(face, 4, color:Lerp(WHITE, 0.4), { { 0.6, 0, 0.6 } })
	animate(0.26, function(u)
		setRing(ring, 0.4 + 3.4 * (1 - (1 - u) ^ 2))
		fadeRing(ring, u, 0.6 * (1 - 0.7 * u))
		return false
	end, function()
		face:Destroy()
	end)
	for _ = 1, amount(5) do
		local side = V(math.random() - 0.5, math.random() - 0.3, math.random() - 0.5) * 1.6
		VFX.streak(position, (side - dir).Unit, color:Lerp(WHITE, 0.4), 4.5, 0.2)
	end
end

------------------------------------------------------------------ TE HAN DADO
-- En vez de teñir toda la pantalla: los bordes, y más fuerte por donde ha venido el golpe.
local edges = nil
local SIDES = { -- { ancla, posición, tamaño, giro del degradado }
	arriba = { Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(1, 0.24), 90 },
	abajo = { Vector2.new(0, 1), UDim2.fromScale(0, 1), UDim2.fromScale(1, 0.24), -90 },
	izquierda = { Vector2.new(0, 0), UDim2.fromScale(0, 0), UDim2.fromScale(0.2, 1), 0 },
	derecha = { Vector2.new(1, 0), UDim2.fromScale(1, 0), UDim2.fromScale(0.2, 1), 180 },
}
function Ataques.lado(camera: CFrame, from: Vector3): string
	local to = from - camera.Position
	local x, z = to:Dot(camera.RightVector), to:Dot(camera.LookVector)
	if math.abs(x) > math.abs(z) then
		return if x > 0 then "derecha" else "izquierda"
	end
	return if z > 0 then "arriba" else "abajo"
end
function Ataques.herido(model: Instance?)
	if not edges then
		edges = {}
		local gui = Instance.new("ScreenGui")
		gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder = "CombatHerido", false, true, 1
		for name, def in SIDES do
			local frame = Instance.new("Frame")
			frame.Name = name
			frame.AnchorPoint, frame.Position, frame.Size = def[1], def[2], def[3]
			frame.BackgroundColor3, frame.BackgroundTransparency, frame.BorderSizePixel = RGB(255, 34, 44), 1, 0
			local gradient = Instance.new("UIGradient")
			gradient.Rotation = def[4]
			gradient.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.35, 0.55), NumberSequenceKeypoint.new(1, 1) })
			gradient.Parent = frame
			frame.Parent = gui
			edges[name] = frame
		end
		gui.Parent = player:WaitForChild("PlayerGui")
	end
	local main = if model and model:IsA("Model") and model.Parent then Ataques.lado(workspace.CurrentCamera.CFrame, model:GetPivot().Position) else nil
	for name, frame in edges do
		frame.BackgroundTransparency = if name == main then 0.05 elseif main then 0.62 else 0.4
		VFX.tween(frame, if name == main then 0.6 else 0.4, { BackgroundTransparency = 1 })
	end
end

------------------------------------------------------------------ FOTOGRAMA
function Ataques.paso(dt: number, now: number)
	for i = #live, 1, -1 do
		local effect = live[i]
		local age = now - effect.start
		local done = age >= effect.life
		if not done then
			local ok, stop = pcall(effect.step, age / effect.life, now, dt, age)
			done = not ok or stop == true
			if not ok then
				warn("[AtaquesEnemigos]", stop)
			end
		end
		if done then
			table.remove(live, i)
			effect.drop()
		end
	end
end

-- Quita todo lo que quede a medias, también el borde rojo. Al salir de la sala de práctica.
function Ataques.limpia()
	for _, effect in live do
		effect.drop()
	end
	table.clear(live)
	if edges then
		local _, frame = next(edges)
		if frame and frame.Parent then
			frame.Parent:Destroy()
		end
		edges = nil
	end
end

-- Cuántos efectos hay en marcha (pruebas).
function Ataques.vivos(): number
	return #live
end

return Ataques
