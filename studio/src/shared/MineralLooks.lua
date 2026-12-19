-- Aspecto 3D de cada mineral: su forma y lo bien trabajado que se ve.
-- Cuanto más raro, mejor luce (finish). Una línea de LOOKS puede subir el acabado, nunca bajarlo
-- de su rareza: así un épico nunca parece más pobre que un raro (lo tiene que ver un niño de 5 años).
--   1 tosco: pedrusco mate y apagado          2 limpio: color vivo, sin brillo
--   3 pulido: algo de reflejo y algún destello  4 tallado: gema o metal brillante, pieza grande
--   5 joya: cristal con luz dentro (o metal dorado), la pieza más grande, aura y columna de luz
-- Las formas son piezas únicas ya talladas (Shared/GemKit), así que cada mineral cuesta menos
-- piezas que con cubos. Si falta una forma, se usa un bloque y todo sigue funcionando.
-- Lo usan las rocas (Models.rock), las gemas que vuelan al jugador (Effects), el contador
-- (FloatingNumbers) y los iconos 3D de la mochila (MineralModels).
--
-- Escalera de rareza (RUNG): además del acabado, cada rareza suma una señal que se entiende sin
-- leer. Común: 2 minerales. Poco común: 3. Raro: 4 y una estrella blanca. Épico: 5, dos estrellas,
-- chispas y un aro morado en el suelo. Legendario: corona de 3 gemas, tres estrellas, aro dorado
-- en forma de estrella, luz y columna. Glow solo arriba de la escalera (nota de la bóveda
-- «Voxel Chibi Heroes - Class Roster and Rarity Ladder»: el brillo en todo aplana la escalera).
local Fields = require(script.Parent.Config.Fields)
local Minerals = require(script.Parent.Config.Minerals)
local Treasures = require(script.Parent.Config.Treasures)

local Looks = {}

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local GREY = Color3.fromRGB(140, 138, 136)
local C, A, RAD = CFrame.new, CFrame.Angles, math.rad

-- shape = forma del kit. finish = acabado (si no se pone, su rareza en la zona; nunca menos que ella).
-- metal = brilla como metal y no como cristal. accent = segunda pieza en el centro.
local LOOKS: { [string]: any } = {
	-- Pradera Pedrusca
	["Piedra"] = { shape = "tosco" },
	["Arcilla"] = { shape = "laminas" },
	["Carbón"] = { shape = "cubos" },
	["Cobre"] = { shape = "coral", metal = true }, -- épico: metal brillante (antes, basto a propósito)
	["Oro"] = { shape = "pepita", metal = true },
	-- Bosque de Setas
	["Musgorita"] = { shape = "tosco" },
	["Corteza"] = { shape = "laminas" },
	["Esporita"] = { shape = "estrella" },
	["Jade"] = { shape = "gota" },
	["Seta lunar"] = { shape = "seta" },
	-- Playa de Coral
	["Concha"] = { shape = "concha" },
	["Coral rosa"] = { shape = "coral" },
	["Aguamarina"] = { shape = "cristal" },
	["Ámbar"] = { shape = "gota" },
	["Perla gigante"] = { shape = "perla" },
	["Perla"] = { shape = "perla", finish = 4 },
	-- Cantera Vieja
	["Granito"] = { shape = "tosco" },
	["Hierro"] = { shape = "cubos", metal = true },
	["Plata"] = { shape = "aguja", metal = true },
	["Malaquita"] = { shape = "anillos" },
	["Diamante"] = { shape = "brillante" },
	-- Cueva de Cristal
	["Amatista"] = { shape = "drusa", finish = 2 },
	["Fluorita"] = { shape = "octaedro" },
	["Cuarzo"] = { shape = "cristal" },
	["Zafiro"] = { shape = "esmeralda" },
	["Ópalo"] = { shape = "iris" },
	-- Mina Abandonada
	["Estaño"] = { shape = "lingotes", metal = true },
	["Plomo"] = { shape = "pepita", metal = true },
	["Pirita"] = { shape = "cubos", metal = true },
	["Granate"] = { shape = "iris" },
	["Oro antiguo"] = { shape = "lingotes", metal = true },
	-- Gruta Helada
	["Escarcha"] = { shape = "estrella" },
	["Cobalto"] = { shape = "cubos" },
	["Topacio azul"] = { shape = "esmeralda" },
	["Platino"] = { shape = "lingotes", metal = true },
	["Corazón helado"] = { shape = "corazon" },
	-- Volcán Burbujeante
	["Obsidiana"] = { shape = "aguja", finish = 2 },
	["Azufre"] = { shape = "drusa" },
	["Rubí"] = { shape = "brillante" },
	["Magmita"] = { shape = "pepita" },
	["Corazón de lava"] = { shape = "corazon" },
	-- Desierto de Ruinas
	["Arenisca"] = { shape = "laminas" },
	["Turquesa"] = { shape = "gota" },
	["Lapislázuli"] = { shape = "octaedro" },
	["Cornalina"] = { shape = "anillos" },
	["Ojo del faraón"] = { shape = "ojo", metal = true, accent = { shape = "iris", size = 0.36, color = Color3.fromRGB(40, 110, 255) } },
	-- Islas Flotantes
	["Nubita"] = { shape = "pepita", finish = 2 },
	["Geoda gigante"] = { shape = "drusa", finish = 4 }, -- la roca enorme de todos
	["Peridoto"] = { shape = "brillante", finish = 3 },
	["Cuarzo rosa"] = { shape = "drusa" },
	["Celestita"] = { shape = "cristal" },
	["Pluma solar"] = { shape = "pluma" },
	-- Chatarrería de Robots
	["Chatarra"] = { shape = "engranaje", metal = true },
	["Circuitos"] = { shape = "placa" },
	["Acero negro"] = { shape = "cubos", metal = true },
	["Titanio"] = { shape = "lingotes", metal = true },
	["Chip cuántico"] = { shape = "placa", accent = { shape = "iris", size = 0.42, color = Color3.fromRGB(200, 255, 245) } },
	-- Cumbre de la Tormenta
	["Pizarra"] = { shape = "laminas" },
	["Galvanita"] = { shape = "estrella" },
	["Electrum"] = { shape = "pepita", metal = true },
	["Cristal de rayo"] = { shape = "rayo" },
	["Ojo del huracán"] = { shape = "ojo", accent = { shape = "iris", size = 0.36, color = Color3.fromRGB(235, 220, 255) } },
}

-- Formas con cara: se ponen de pie mirando hacia fuera de la roca.
local FACING = { anillos = true, corazon = true, concha = true, engranaje = true, rayo = true, pluma = true, ojo = true }

-- Tamaño de los minerales en la roca (proporción de la roca): los normales y el principal.
Looks.SIZE = { 0.54, 0.58, 0.62, 0.64, 0.68 }
Looks.HERO = { 0.7, 0.8, 0.95, 1.2, 1.5 }

-- Lo que suma cada rareza (1 común ... 5 legendario; 6 mítico, solo tesoros, como el 5).
--   minerals = minerales en la roca, stars = estrellas blancas fijas junto al principal,
--   ring = aro brillante en el suelo (1 cuadrado, 2 estrella de ocho puntas), crown = gemas de corona,
--   sparks = chispas por segundo (ParticleEmitter), lamp = luz y columna de luz.
-- Presupuesto: con 20 rocas por zona salen unas 14 chispas/s de media (tope en la prueba: 60/s);
-- la luz solo la llevan los legendarios (4 de cada 100 rocas).
Looks.RUNG = {
	{ minerals = 2, stars = 0, ring = 0, crown = 0, sparks = 0, lamp = false },
	{ minerals = 3, stars = 0, ring = 0, crown = 0, sparks = 0, lamp = false },
	{ minerals = 4, stars = 1, ring = 0, crown = 0, sparks = 1.2, lamp = false },
	{ minerals = 5, stars = 2, ring = 1, crown = 0, sparks = 3, lamp = false },
	{ minerals = 5, stars = 3, ring = 2, crown = 3, sparks = 7, lamp = true },
	{ minerals = 5, stars = 3, ring = 2, crown = 3, sparks = 8, lamp = true },
}

local byId: { [string]: { def: any, tier: number } } = {}
for _, field in Fields do
	for tier, def in field.rocks do
		byId[def.id] = { def = def, tier = tier }
	end
end
for _, item in Treasures.LIST do
	byId[item.id] = byId[item.id] or { def = item, tier = item.rarity }
end

function Looks.rung(id: string)
	return Looks.RUNG[math.clamp(Looks.tier(id), 1, #Looks.RUNG)]
end

-- Rareza en su zona: 1 común ... 5 legendario (la del álbum y la mochila).
function Looks.tier(id: string): number
	local entry = byId[id]
	return if entry then entry.tier else 3
end

function Looks.def(id: string): any
	local entry = byId[id]
	return entry and entry.def
end

function Looks.finish(id: string): number
	local look = LOOKS[id]
	local tier = math.min(Looks.tier(id), 5)
	return math.max(look and look.finish or tier, tier)
end

function Looks.rarityColor(id: string): Color3
	return Minerals.RARITY[Looks.tier(id)].color
end

function Looks.shape(id: string): string
	local look = LOOKS[id]
	return look and look.shape or "tosco"
end

local function raw(shape: string): BasePart
	local kit = script.Parent:FindFirstChild("GemKit")
	local source = kit and kit:FindFirstChild(shape)
	local part: BasePart
	if source and source:IsA("BasePart") then
		part = source:Clone()
	else
		part = Instance.new("Part")
		if shape == "perla" then
			(part :: any).Shape = Enum.PartType.Ball
		end
		part.Size = Vector3.one;
		(part :: any).TopSurface = Enum.SurfaceType.Smooth;
		(part :: any).BottomSurface = Enum.SurfaceType.Smooth
	end
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

-- Piedra de la roca: bloque con las aristas rotas, estirado a cualquier medida.
function Looks.stone(variant: number): BasePart
	return raw(if variant % 2 == 0 then "roca" else "roca2")
end

-- Cuerpo de la roca: el mismo mineral, un punto más oscuro que sus cristales para que destaquen.
-- Devuelve color, material y reflejo. Los comunes, mates; los metales, metal; las gemas, pulidas.
function Looks.body(def: any): (Color3, Enum.Material, number)
	local look = LOOKS[def.id] or {}
	local finish = if byId[def.id] then Looks.finish(def.id) else 3
	local _, _, value = def.color:ToHSV()
	local color = if value < 0.3 then def.color:Lerp(WHITE, 0.12) else def.color:Lerp(BLACK, 0.24)
	if look.metal and finish >= 3 then
		return color, Enum.Material.Metal, 0.06
	elseif finish <= 1 then
		return color, Enum.Material.Slate, 0
	end
	return color, Enum.Material.SmoothPlastic, if finish >= 4 then 0.06 else 0
end

-- Escala la pieza para que su lado más largo mida `size`.
local function fit(part: BasePart, size: number)
	local s = part.Size
	part.Size = s * (size / math.max(s.X, s.Y, s.Z))
end

local function dress(part: BasePart, color: Color3, finish: number, metal: boolean?)
	part.Transparency = 0
	if finish <= 1 then
		part.Color = color:Lerp(GREY, 0.18):Lerp(BLACK, 0.08) -- apagado, pero que se distinga de la piedra
		part.Material = if metal then Enum.Material.CorrodedMetal else Enum.Material.Slate
		part.Reflectance = 0
	elseif finish == 2 then
		part.Color = color:Lerp(GREY, if metal then 0.22 else 0.08)
		part.Material = if metal then Enum.Material.Metal else Enum.Material.SmoothPlastic
		part.Reflectance = 0
	elseif finish == 3 then
		part.Color = color
		part.Material = if metal then Enum.Material.Metal else Enum.Material.SmoothPlastic
		part.Reflectance = if metal then 0.14 else 0.1
	elseif finish == 4 then
		part.Color = color:Lerp(WHITE, 0.06)
		part.Material = if metal then Enum.Material.Foil else Enum.Material.Glass
		part.Transparency = if metal then 0 else 0.06
		part.Reflectance = if metal then 0.22 else 0.18
	else
		part.Color = color:Lerp(WHITE, 0.1)
		part.Material = if metal then Enum.Material.Foil else Enum.Material.Glass
		part.Transparency = if metal then 0 else 0.16
		part.Reflectance = if metal then 0.32 else 0.22
	end
end

-- Pone un mineral en cf (centro de la pieza). size = lado más largo.
-- simple = una sola pieza (gemas que vuelan). crystal = la pieza es la propia roca (racimos):
-- al desgastarse encoge en vez de caerse. Devuelve la pieza principal.
function Looks.put(parent: Instance?, def: any, cf: CFrame, size: number, simple: boolean?, crystal: boolean?): BasePart
	local look = LOOKS[def.id] or { shape = "tosco" }
	local finish = if byId[def.id] then Looks.finish(def.id) else look.finish or (if def.rare then 5 else 3)
	local main = raw(look.shape)
	main.Name = "Gema"
	main:SetAttribute("Gem", true)
	main:SetAttribute("Crystal", crystal)
	fit(main, size)
	main.CFrame = cf
	dress(main, def.color, finish, look.metal)
	main.Parent = parent
	if simple then
		return main
	end
	if (finish >= 5 or def.glow) and not look.metal then
		-- Luz dentro de la joya.
		local core = raw(look.shape)
		core.Name = "Luz"
		core:SetAttribute("Gem", true)
		core:SetAttribute("Crystal", crystal)
		fit(core, size * 0.62)
		core.CFrame = cf
		core.Material = Enum.Material.Neon
		core.Color = def.color:Lerp(WHITE, 0.35)
		core.CanQuery = false
		core.Parent = parent
	end
	if look.accent then
		local accent = raw(look.accent.shape)
		accent.Name = "Centro"
		accent:SetAttribute("Gem", true)
		accent:SetAttribute("Crystal", crystal)
		fit(accent, size * look.accent.size)
		accent.CFrame = if look.shape == "placa" then cf * C(0, size * 0.12, 0) * A(RAD(90), 0, 0) else cf
		accent.Material = Enum.Material.Neon
		accent.Color = look.accent.color
		accent.CanQuery = false
		accent.Parent = parent
	end
	return main
end

-- Coloca un mineral saliendo de un punto de la roca. out = hacia dónde sale.
-- simple = una sola pieza, sin luz dentro (gemas pequeñas como las de la corona).
function Looks.grow(parent: Instance, def: any, at: Vector3, out: Vector3, size: number, spin: number, crystal: boolean?, simple: boolean?)
	local shape = Looks.shape(def.id)
	local flat = out * Vector3.new(1, 0, 1)
	local cf: CFrame
	if FACING[shape] then
		local face = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
		cf = CFrame.lookAt(at, at - face) * A(0, 0, RAD(spin * 7 - 10))
		cf += Vector3.yAxis * size * 0.22 + face * size * 0.14
	else
		local up = out.Unit
		local side = if math.abs(up.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
		local right = up:Cross(side).Unit
		cf = CFrame.fromMatrix(at, right, up) * A(0, RAD(spin * 67), 0)
		cf += up * size * (if shape == "cristal" or shape == "drusa" or shape == "aguja" or shape == "coral" or shape == "seta" then 0.34 else 0.16)
	end
	return Looks.put(parent, def, cf, size, simple, crystal)
end

-- Destello suelto con forma de estrella (iconos de los legendarios).
function Looks.spark(parent: Instance, cf: CFrame, size: number): BasePart
	local part = raw("estrella")
	part.Name = "Destello"
	part:SetAttribute("Gem", true) -- al desgastarse la roca se cae entera, no se parte
	fit(part, size)
	part.CFrame = cf
	part.Material = Enum.Material.Neon
	part.Color = WHITE
	part.CanQuery = false
	part.Parent = parent
	return part
end

-- Estrellas blancas fijas alrededor de un punto (encima del mineral principal), según la rareza.
-- top = punto de arriba del mineral; size = tamaño de la roca o del icono.
local STAR_AT = { Vector3.new(-0.42, 0.1, 0.3), Vector3.new(0.48, -0.1, 0.25), Vector3.new(0.05, 0.32, -0.35) }
function Looks.stars(parent: Instance, id: string, top: Vector3, size: number)
	for i = 1, Looks.rung(id).stars do
		local at = top + STAR_AT[i] * size
		Looks.spark(parent, CFrame.new(at) * A(0, RAD(25 + i * 40), RAD(i * 15)), size * (0.3 - i * 0.04))
	end
end

-- Aro brillante en el suelo, del color de la rareza: lo que antes se ve de lejos sin leer nada.
-- Cuadrado para el épico; cuadrado y otro girado 45 grados (estrella de ocho puntas) para el
-- legendario. Son losas planas de neón (1 o 2 piezas), por debajo de la roca.
function Looks.ring(parent: Instance, id: string, base: CFrame, width: number, depth: number)
	local ring = Looks.rung(id).ring
	local color = Looks.rarityColor(id)
	for i = 1, ring do
		local part = Instance.new("Part")
		part.Name = "Aro"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false;
		(part :: any).TopSurface = Enum.SurfaceType.Smooth;
		(part :: any).BottomSurface = Enum.SurfaceType.Smooth
		part.Material = Enum.Material.Neon
		part.Color = if i == 1 then color else color:Lerp(WHITE, 0.25)
		local k = if i == 1 then 1 else 0.86
		part.Size = Vector3.new(width * k, 0.16 + (i - 1) * 0.02, depth * k)
		part.CFrame = base * C(0, 0.08 + (i - 1) * 0.01, 0) * A(0, RAD((i - 1) * 45), 0)
		part.Parent = parent
	end
end

-- Destellos y luz de la roca según el mineral. Se llama una vez por roca.
function Looks.aura(rock: BasePart, def: any, height: number, ground: Vector3)
	local rung = Looks.rung(def.id)
	local tier = math.min(Looks.tier(def.id), 5)
	if rung.sparks <= 0 then
		return
	end
	local rarity = Looks.rarityColor(def.id)
	local shine = Instance.new("ParticleEmitter")
	shine.Name = "Destellos"
	shine.Color = ColorSequence.new(WHITE, def.color:Lerp(rarity, 0.5))
	local size = ({ 0, 0, 0.4, 0.55, 0.75 })[tier]
	shine.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.25, size), NumberSequenceKeypoint.new(1, 0) })
	shine.Lifetime = NumberRange.new(0.6, 1.3)
	shine.Rate = rung.sparks
	shine.Speed = NumberRange.new(1.5, 4.5)
	shine.SpreadAngle = Vector2.new(70, 70)
	shine.RotSpeed = NumberRange.new(-120, 120)
	shine.LightEmission = 0.9
	shine.Parent = rock
	if not rung.lamp then
		return
	end
	local lamp = Instance.new("PointLight")
	lamp.Color = def.color
	lamp.Range = 14
	lamp.Brightness = 1.4
	lamp.Parent = rock
	-- Columna de luz del color de la rareza: un legendario se ve desde lejos.
	local low, high = Instance.new("Attachment"), Instance.new("Attachment")
	low.Name, high.Name = "AuraAbajo", "AuraArriba"
	low.Parent, high.Parent = rock, rock
	low.WorldPosition = ground + Vector3.yAxis * 0.4
	high.WorldPosition = ground + Vector3.yAxis * (height + 13)
	local beam = Instance.new("Beam")
	beam.Name = "Aura"
	beam.Attachment0, beam.Attachment1 = low, high
	beam.FaceCamera = true
	beam.Segments = 1
	beam.Width0, beam.Width1 = height * 0.5, height * 0.08
	beam.Color = ColorSequence.new(rarity, rarity:Lerp(WHITE, 0.4))
	beam.Transparency = NumberSequence.new(0.84, 1)
	beam.LightEmission = 0.8
	beam.Parent = rock
end

return Looks
