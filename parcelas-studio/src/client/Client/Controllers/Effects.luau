-- Efectos visuales del minado (solo en el cliente). La puerta que usan los demás; el dibujo está en Fx*:
--   Effects.impact     -> golpe: lo que salta según el material, y la grieta que crece (FxRoca, FxGrietas)
--   Effects.stage      -> la roca pasa de etapa (75 %, 50 %, 25 %): se desprende el borde
--   Effects.rockBreak  -> rotura según profundidad y rareza, y gemas que vuelan al jugador
--   Effects.setTarget  -> contorno en la roca que estás minando
-- `info` (último argumento) es la ficha de PicarEventos; sin ella se compone una con lo demás.
-- Nada se crea por golpe: emisores, fragmentos, haces y gemas salen de reservas con tope y se reutilizan.
-- Los colores y formas de cada material y hondura están en FxPaleta; los límites por dispositivo, en RockFeel.
local TweenService = game:GetService("TweenService")

local FxFondo = require(script.Parent.FxFondo)
local FxGrietas = require(script.Parent.FxGrietas)
local FxPaleta = require(script.Parent.FxPaleta)
local FxRoca = require(script.Parent.FxRoca)
local FxTrozos = require(script.Parent.FxTrozos)
local FxVuelos = require(script.Parent.FxVuelos)
local RockFeel = require(script.Parent.RockFeel)
local Looks = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("MineralLooks"))

local Effects = {}

local CONFIG = {
	collectGems = 4, -- gemas que vuelan hacia ti al romper tu roca (sube con el ritmo)
	maxGems = 8,
	gemFly = 0.42, -- s que las gemas saltan por el suelo antes de ir hacia ti
}
Effects.CONFIG = CONFIG

local WHITE = Color3.new(1, 1, 1)
local HOT = Color3.fromRGB(255, 138, 31)
local HIDDEN = CFrame.new(0, 2000, 0)
local random = Random.new()

local function tween(obj: Instance, time: number, goal: { [string]: any })
	TweenService:Create(obj, TweenInfo.new(time, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
end

-- Fragmentos sueltos. options: floor = altura del suelo, direction = hacia dónde salen, size = tamaño medio.
function Effects.chips(position: Vector3, stone: Color3, ore: Color3, material: string, count: number, power: number, options: { floor: number?, direction: Vector3?, size: number? }?)
	local recipe = FxPaleta.MATERIAL[material] or FxPaleta.MATERIAL.stone
	FxTrozos.suelta({
		posicion = position, piedra = stone, mineral = ore, trozo = recipe.trozo, cuantos = count, fuerza = power,
		talla = options and options.size, hacia = options and options.direction, suelo = options and options.floor or FxFondo.suelo(position),
	})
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
	local part = Looks.put(FxFondo.carpeta(), def, HIDDEN, size, true)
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
				local energy = FxPaleta.energia(gem.color)
				FxFondo.emite("guino", gem.position, nil, energy, 1, FxFondo.MIO, 1)
				FxFondo.emite("astilla", gem.position, Vector3.yAxis, energy, 2, FxFondo.MIO, 0.5, 0.6, 180)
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
		FxFondo.emite("fogonazo", at, nil, color, 1, FxFondo.MIO, 0.7)
		FxFondo.emite("chispa_larga", at, nil, color, 12, FxFondo.MIO, 0.7, 0.6, 180)
	end
end

-- Golpe sobre una roca. direction = hacia dónde salen las chispas (normalmente hacia el jugador).
-- strength = 1 en un golpe corriente; sube cuanto más pedazo de roca se lleva (hasta 2).
function Effects.impact(position: Vector3, stone: Color3, ore: Color3, material: string, direction: Vector3?, floor: number?, strength: number?, info: any?)
	local hit = info or FxRoca.ficha({
		posicion = position, piedra = stone, color = ore, material = material, suelo = floor, fuerza = strength,
		normal = if direction and direction.Magnitude > 0.01 then direction.Unit else Vector3.yAxis,
	})
	FxRoca.golpe(hit)
	-- El relleno del contorno solo parpadea en los golpes que cuentan: a seis por segundo sería un estrobo.
	if (hit.primero or hit.debil or hit.ultimo) and RockFeel.tryFlash() then
		Effects.flashTarget(ore, 0.62)
	end
end

-- La roca pierde una etapa: cae un buen trozo del borde. En la última asoma el mineral.
function Effects.stage(position: Vector3, stone: Color3, ore: Color3, material: string, stage: number, floor: number, info: any?)
	FxRoca.etapa(info or FxRoca.ficha({ posicion = position, piedra = stone, color = ore, material = material, etapa = stage, suelo = floor }))
end

-- Rotura de una roca. collector = pieza hacia la que vuelan las gemas (tu personaje) o nil.
-- withGems = false si no te llevas nada (mochila llena). rockId = qué mineral es (forma de las gemas).
-- onArrive(índice, posición) se llama cuando cada gema llega a ti.
function Effects.rockBreak(position: Vector3, stone: Color3, ore: Color3, material: string, collector: BasePart?, withGems: boolean?, rockId: string?, onArrive: ((number, Vector3) -> ())?, info: any?)
	if not collector and FxFondo.distancia(position) > RockFeel.limits().others then
		return
	end
	local broken = info or FxRoca.ficha({ posicion = position, piedra = stone, color = ore, material = material, mineral = rockId, mio = collector ~= nil })
	local floor = broken.suelo or FxFondo.suelo(position)
	broken = if broken.suelo then broken else FxRoca.con(broken, "suelo", floor)
	FxRoca.rotura(broken)
	if collector and withGems ~= false then
		launchGems(rockId or "Piedra", position, ore, floor, collector, onArrive)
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
	FxFondo.start()
	FxTrozos.start()
	FxGrietas.start()
	FxVuelos.start()
	FxFondo.cada("Gemas", updateGems)
end

return Effects
