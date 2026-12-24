-- Setas gigantes de cubos para el Bosque de Setas (zona 2, en la región 1; las coloca BosqueBuilder).
-- Encargo de Josemi (19-12): que sea literalmente un bosque de setas. Cada seta lleva pie en tramos,
-- falda, láminas por debajo, sombrero en capas redondeadas y motas; las grandes sueltan esporas.
--   Setas.make(padre, sitio, rng, { h, r, cap, kind?, glow?, light?, spores?, stem? }) -> modelo
--   kind: "cupula" (la de siempre), "plana" (parda y ancha, como la de Minecraft), "cono" (gorro de
--   duende), "doble" (dos sombreros en pisos). Si falta, la cúpula.
--   Setas.fireflies(padre, sitio, color) -> luciérnagas de un color flotando alrededor
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Models = require(Shared.Models)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local SOLID, SOFT = { CanCollide = true }, { CastShadow = false }
local NEON = Enum.Material.Neon

local Setas = {}

-- Rojo el que más sale: es «la» seta. Los demás, para que el bosque no sea de un solo color.
Setas.CAPS = { RGB(222, 52, 52), RGB(222, 52, 52), RGB(236, 92, 60), RGB(150, 84, 206), RGB(60, 140, 226), RGB(240, 176, 50), RGB(232, 96, 160) }
Setas.BROWN = { RGB(150, 106, 78), RGB(170, 124, 92), RGB(134, 92, 72) }
Setas.GLOW = { RGB(120, 255, 220), RGB(255, 150, 230), RGB(150, 210, 255), RGB(200, 255, 130) }
local STEM = { RGB(244, 234, 212), RGB(232, 220, 198), RGB(250, 242, 224) }

function Setas.make(parent, at, rng, o)
	local m = Instance.new("Model")
	m.Name = "Seta"
	m.Parent = parent
	local h, r = o.h, o.r
	local kind = o.kind or "cupula"
	local cap = o.cap or (if kind == "plana" then Setas.BROWN[rng:NextInteger(1, #Setas.BROWN)] else Setas.CAPS[rng:NextInteger(1, #Setas.CAPS)])
	local big = r >= 5
	local base = C(at) * A(0, rng:NextNumber(0, math.pi * 2), 0)
	local lean = V(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * h * 0.05
	-- Pie: tramos cada vez más finos, algo torcido.
	local parts = if big then math.clamp(math.round(h / 7), 3, 6) else 1
	local thick = o.stem or math.max(0.5, r * 0.36)
	for i = 1, parts do
		local t = (i - 0.5) / parts
		local w = thick * (1.28 - 0.42 * t)
		box(m, w, h / parts + 0.1, w, base * C(lean * t * t + V(0, h * t, 0)) * A(0, i * 0.35, 0), STEM[(i % 3) + 1], if big then SOLID else SOFT)
	end
	if big then
		for k = 0, 3 do -- raíces
			local a = k * math.pi / 2 + 0.4
			local w = thick * 0.5
			box(m, w, w * 0.9, w, base * C(math.cos(a) * thick * 0.75, w * 0.25, math.sin(a) * thick * 0.75) * A(0, -a, 0), STEM[2], SOLID)
		end
		box(m, thick * 1.7, 0.5, thick * 1.7, base * C(lean * 0.5 + V(0, h * 0.72, 0)), STEM[3], SOFT) -- falda
		box(m, thick * 1.45, 0.5, thick * 1.45, base * C(lean * 0.5 + V(0, h * 0.72 - 0.5, 0)) * A(0, 0.78, 0), STEM[2], SOFT)
	end
	-- Sombrero: capas en octógono (dos losas cruzadas), de ancha a estrecha.
	local top = base * C(lean + V(0, h, 0))
	local layers = if kind == "plana" then 2 elseif kind == "cono" then (if big then 7 else 3) elseif r >= 12 then 6 elseif big then 4 else 2
	local height = r * (if kind == "plana" then 0.26 elseif kind == "cono" then 1.7 elseif big then 0.72 else 0.8)
	local step = height / layers
	local function octagon(radius, y, thickness, color, props)
		local a = box(m, radius * 2, thickness, radius * 1.3, top * C(0, y, 0), color, props)
		box(m, radius * 1.3, thickness - 0.04, radius * 2, top * C(0, y, 0), color, props)
		if radius > 5 then -- la esquina cortada: otra losa girada
			box(m, radius * 1.62, thickness - 0.08, radius * 1.62, top * C(0, y, 0), color, props)
		end
		return a
	end
	local gills = octagon(r * 0.86, -0.35, 0.7, RGB(250, 226, 200), SOFT)
	if big then
		for k = 0, 3 do -- láminas
			box(m, r * 1.6, 0.9, 0.35, top * C(0, -0.9, 0) * A(0, k * math.pi / 4, 0), RGB(232, 204, 176), SOFT)
		end
	end
	local rings = {}
	for k = 0, layers - 1 do
		local radius = r * (if kind == "cono" then 1 - 0.88 * k / layers elseif kind == "plana" then 1 - 0.16 * k else math.sqrt(math.max(0.06, 1 - (k / layers) ^ 2)))
		local tone = if k == 0 then dark(cap, 0.14) elseif k == layers - 1 then light(cap, 0.1) else cap
		octagon(radius, step * (k + 0.5), step + 0.1, tone, if big and k < 2 then {} else SOFT)
		rings[k] = radius
	end
	-- Motas: blancas, o de luz en las setas que brillan.
	local glow = if o.glow then (if typeof(o.glow) == "Color3" then o.glow else Setas.GLOW[rng:NextInteger(1, #Setas.GLOW)]) else nil
	local spots = if kind == "plana" then (if glow then 6 else 0) elseif r >= 12 then 16 elseif big then 8 else 3
	for i = 1, spots do
		local k = i % layers
		local a = i * 2.4 + rng:NextNumber(-0.3, 0.3)
		local inner = rings[k + 1] or 0
		local far = if k == layers - 1 then rings[k] * 0.35 else (inner + rings[k]) / 2 * 0.94
		local size = math.max(0.35, r * rng:NextNumber(0.13, 0.24))
		local thin = math.max(0.25, r * 0.06)
		box(m, size, thin, size, top * C(math.cos(a) * far, step * (k + 1) + thin * 0.35, math.sin(a) * far) * A(0, a, 0), glow or RGB(255, 250, 240),
			if glow then { Material = NEON, CastShadow = false } else SOFT)
	end
	if kind == "doble" then -- otro sombrero más pequeño a media altura, hacia un lado
		local side = rng:NextNumber(0, math.pi * 2)
		local at2 = (base * C(math.cos(side) * r * 0.55, 0, math.sin(side) * r * 0.55)).Position
		Setas.make(m, at2, rng, { h = h * 0.56, r = r * 0.56, cap = light(cap, 0.12), glow = o.glow, stem = thick * 0.6 })
	end
	if o.light then
		local lamp = Instance.new("PointLight")
		lamp.Range = math.clamp(r * 2.6, 16, 46)
		lamp.Brightness = 1.2
		lamp.Color = glow or cap
		lamp.Shadows = false
		lamp.Parent = gills
	end
	if o.spores then
		local e = Instance.new("ParticleEmitter")
		e.Name = "Esporas"
		e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		e.Color = ColorSequence.new(glow or light(cap, 0.45))
		e.LightEmission = 0.7
		e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.15), NumberSequenceKeypoint.new(0.3, 0.45), NumberSequenceKeypoint.new(1, 0) })
		e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(0.3, 0.15), NumberSequenceKeypoint.new(1, 1) })
		e.Lifetime = NumberRange.new(5, 8)
		e.Rate = 3
		e.Speed = NumberRange.new(0.6, 1.6)
		e.SpreadAngle = Vector2.new(30, 30)
		e.EmissionDirection = Enum.NormalId.Bottom
		e.Acceleration = V(0.3, -0.5, 0.2)
		e.Parent = gills
	end
	return m
end

-- Luciérnagas: una pieza invisible que suelta puntos de luz de colores. Son partículas: no gastan
-- instancias por bicho y el motor baja su número en móviles flojos.
function Setas.fireflies(parent, at, color, size)
	local part = box(parent, size or 34, 12, size or 34, C(at + V(0, 8, 0)), color, { Name = "Luciernagas", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.5, 0.75), NumberSequenceKeypoint.new(1, 0.1) })
	-- Parpadean dos veces antes de apagarse.
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0), NumberSequenceKeypoint.new(0.4, 0.8),
		NumberSequenceKeypoint.new(0.6, 0), NumberSequenceKeypoint.new(0.8, 0.5), NumberSequenceKeypoint.new(1, 1),
	})
	e.Lifetime = NumberRange.new(4, 7)
	e.Rate = 3
	e.Speed = NumberRange.new(0.8, 2.2)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Parent = part
	return part
end

return Setas
