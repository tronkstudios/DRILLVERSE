-- La roca que se rompe salta en sus propios trozos (solo visual, en el cliente). Antes el modelo de cerca
-- desaparecía y en su sitio salían cascotes iguales para todas: ahora se ve partirse ESA roca.
-- No crea piezas: lanza las más grandes del modelo que le dan y quita las demás. Los minerales esculpidos son una sola
-- malla: para ellos RockWearController pone antes sus trozos (MineralEsculpido.trozos), tantos como diga cuantos().
--
-- Cómo se rompe depende de lo hondo que esté (info.estilo, también para Sonido y Efectos):
--   derrumbe   niveles 1 y 2: se desmorona y cae al lado
--   estallido  niveles 3 y 4: revienta hacia fuera
--   implosion  niveles 5 y 6: se encoge hacia dentro un instante y entonces revienta
-- Y de su material: el metal rebota, el cristal sale en abanico, el hielo resbala, la lava salta hacia arriba
-- y lo cósmico casi flota.
local RunService = game:GetService("RunService")

local RockFeel = require(script.Parent.RockFeel)

local RockWearDespiece = {}

local MAX_ROCKS = 3 -- rocas saltando a la vez: la más vieja se quita
local PIECES = { 0, 7, 11 } -- trozos según la calidad del dispositivo (RockFeel.tier)
local PIECES_MAX = 16
local FAR = 75 -- studs de la cámara: más lejos no se nota
local LIFE = 0.6 -- s
local SHRINK = 0.2 -- s finales en los que los trozos encogen hasta desaparecer
local SUCK = 0.11 -- s que se encoge antes de una implosión

-- out y up en studs/s; suck = parte del camino hacia el centro que recorre antes de reventar.
local STYLES = {
	derrumbe = { out = 7, up = 9, spin = 5, suck = 0 },
	estallido = { out = 15, up = 15, spin = 9, suck = 0 },
	implosion = { out = 21, up = 17, spin = 13, suck = 0.42 },
}
local MATERIALS = {
	stone = { gravity = 95, bounce = 0.25, slide = 0.55, up = 0 },
	metal = { gravity = 105, bounce = 0.5, slide = 0.7, up = 0 },
	crystal = { gravity = 72, bounce = 0.35, slide = 0.6, up = 2 },
	ice = { gravity = 85, bounce = 0.12, slide = 0.92, up = 0 },
	lava = { gravity = 70, bounce = 0.1, slide = 0.4, up = 8 },
	cosmic = { gravity = 14, bounce = 0.6, slide = 0.9, up = 3 },
}

type Shard = { part: BasePart, cf: CFrame, from: Vector3, velocity: Vector3, axis: Vector3, rate: number, size: Vector3, low: number }
type Burst = { model: Model, shards: { Shard }, age: number, wait: number, suck: number, centre: Vector3, floor: number, kind: any }
local live: { Burst } = {}
local random = Random.new()

function RockWearDespiece.estilo(nivel: number): string
	return if nivel >= 5 then "implosion" elseif nivel >= 3 then "estallido" else "derrumbe"
end

local function finish(index: number)
	live[index].model:Destroy()
	table.remove(live, index)
end

-- Trozos que van a saltar de una roca rota en base (0 = no se ve o el jugador ha reducido el movimiento).
function RockWearDespiece.cuantos(base: CFrame, info: any): number
	local camera = workspace.CurrentCamera
	local count = PIECES[RockFeel.tier()]
	if count == 0 or RockFeel.reducedMotion() or not camera or (camera.CFrame.Position - base.Position).Magnitude > FAR then
		return 0
	end
	return math.min(count + info.grado - 1 + (if info.mio then 1 else -3), PIECES_MAX)
end

-- model = modelo que ya no usa nadie (se destruye al acabar). base = su sitio en el suelo. from = quien la ha
-- roto, o nil. Devuelve true si salta en trozos; si no, lo quita sin más.
function RockWearDespiece.lanzar(model: Model, base: CFrame, from: Vector3?, info: any): boolean
	local count = RockWearDespiece.cuantos(base, info)
	if count == 0 then
		model:Destroy()
		return false
	end
	local parts: { { part: BasePart, volume: number } } = {}
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			local s = item.Size
			table.insert(parts, { part = item, volume = s.X * s.Y * s.Z })
		end
	end
	if #parts == 0 then
		model:Destroy()
		return false
	end
	table.sort(parts, function(a, b)
		return a.volume > b.volume
	end)
	local centre = Vector3.zero
	for i, item in parts do
		if i > count then
			item.part:Destroy()
		else
			centre += item.part.Position / math.min(#parts, count)
		end
	end
	local style = STYLES[info.estilo] or STYLES.derrumbe
	local kind = MATERIALS[info.material] or MATERIALS.stone
	local push = Vector3.zero
	if from then -- hacia el otro lado de quien pica, para que no le tapen la cámara
		local away = (centre - from) * Vector3.new(1, 0, 1)
		push = if away.Magnitude > 0.1 then away.Unit * 5 else push
	end
	local shards = table.create(count)
	for i = 1, math.min(#parts, count) do
		local part = parts[i].part
		part.CastShadow = false
		local side = (part.Position - centre) * Vector3.new(1, 0, 1)
		local angle = i * 2.4 + random:NextNumber(-0.4, 0.4)
		side = if side.Magnitude > 0.35 then side.Unit else Vector3.new(math.cos(angle), 0, math.sin(angle))
		local light = 1.15 - 0.45 * (parts[i].volume / parts[1].volume) -- los grandes, más pesados
		local size = part.Size
		shards[i] = {
			part = part,
			cf = part.CFrame,
			from = part.Position,
			velocity = (side * style.out * random:NextNumber(0.75, 1.2) + Vector3.yAxis * (style.up + kind.up) * random:NextNumber(0.7, 1.25)) * light + push,
			axis = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1) + 0.01).Unit,
			rate = style.spin * random:NextNumber(0.6, 1.3) * light,
			size = size,
			low = math.min(size.X, size.Y, size.Z) / 2,
		}
	end
	if #live >= MAX_ROCKS then
		finish(1)
	end
	local wait = if style.suck > 0 then SUCK else 0
	table.insert(live, { model = model, shards = shards, age = -wait, wait = wait, suck = style.suck, centre = centre, floor = base.Y, kind = kind })
	return true
end

local function update(dt: number)
	for index = #live, 1, -1 do
		local burst = live[index]
		burst.age += dt
		local age = burst.age
		if age >= LIFE or not burst.model.Parent then
			finish(index)
			continue
		end
		if age < 0 then -- la implosión: todo va hacia el centro, cada vez más deprisa
			local t = 1 + age / burst.wait
			for _, shard in burst.shards do
				local at = shard.from:Lerp(burst.centre, burst.suck * t * t)
				shard.cf = shard.part.CFrame.Rotation + at
				shard.part.CFrame = shard.cf
			end
			continue
		end
		local kind = burst.kind
		local small = math.clamp((LIFE - age) / SHRINK, 0.04, 1)
		for _, shard in burst.shards do
			local velocity = shard.velocity - Vector3.yAxis * kind.gravity * dt
			local at = shard.cf.Position + velocity * dt
			if at.Y < burst.floor + shard.low and velocity.Y < 0 then
				at = Vector3.new(at.X, burst.floor + shard.low, at.Z)
				velocity = Vector3.new(velocity.X * kind.slide, -velocity.Y * kind.bounce, velocity.Z * kind.slide)
				shard.rate *= 0.6
			end
			shard.velocity = velocity
			shard.cf = CFrame.fromAxisAngle(shard.axis, shard.rate * dt) * shard.cf.Rotation + at
			if small < 1 then
				shard.part.Size = shard.size * small
			end
			shard.part.CFrame = shard.cf
		end
	end
end

function RockWearDespiece.start()
	RunService.RenderStepped:Connect(update)
end

return RockWearDespiece
