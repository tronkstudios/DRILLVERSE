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
local RGB = Color3.fromRGB
-- Encargo de Josemi (19-12 noche): cada mineral se parece a su dibujo de referencia
-- (arte-minerales-64: zonas01-04, zonas05-08, zonas09-12 y raros-premios).
-- color = color del mineral sacado del dibujo (manda sobre Fields.color, que no se toca).
-- body = color de la roca cuando no es el mismo mineral (musgo sobre piedra, óxido sobre hierro...).
-- rock = silueta de la roca (Models.rock): lump = un pedrusco gordo, heap = montón de trozos,
--   slab = capas, cluster = el propio mineral es la roca. Si no se pone, la de Fields.
-- detail = lo que tiene el dibujo encima de la piedra: motas, vetas, grietas (brillan si es
--   valioso), musgo o nieve. Son 2 o 3 piezas por roca.
-- shape "cubo" y "bola" son piezas normales de Roblox, no hace falta el GemKit.
local LOOKS: { [string]: any } = {
	-- Pradera Pedrusca
	["Piedra"] = { shape = "tosco", rock = "lump", color = RGB(182, 180, 204) },
	["Arcilla"] = { shape = "pepita", rock = "lump", color = RGB(246, 116, 56) },
	["Carbón"] = { shape = "cubos", rock = "cluster", color = RGB(78, 78, 100), body = RGB(70, 70, 88) },
	["Cobre"] = { shape = "cubos", rock = "cluster", metal = true, color = RGB(240, 120, 50), body = RGB(150, 90, 60) },
	["Oro"] = { shape = "pepita", rock = "cluster", metal = true, color = RGB(252, 186, 20), body = RGB(170, 120, 60) },
	-- Bosque de Setas
	["Musgorita"] = { shape = "tosco", rock = "lump", color = RGB(120, 200, 30), body = RGB(160, 160, 178),
		detail = { kind = "musgo", color = RGB(130, 210, 40) } },
	["Corteza"] = { shape = "laminas", rock = "slab", color = RGB(214, 124, 70) },
	["Esporita"] = { shape = "seta", rock = "cluster", color = RGB(248, 100, 176), body = RGB(160, 120, 150) },
	["Jade"] = { shape = "gota", rock = "lump", color = RGB(30, 185, 110), detail = { kind = "vetas", color = RGB(140, 240, 185) } },
	["Seta lunar"] = { shape = "seta", rock = "cluster", color = RGB(30, 200, 246), body = RGB(90, 110, 170) },
	-- Playa de Coral
	["Concha"] = { shape = "concha", rock = "cluster", color = RGB(255, 230, 204), body = RGB(236, 200, 160) },
	["Coral rosa"] = { shape = "coral", rock = "cluster", color = RGB(250, 92, 138), body = RGB(214, 170, 140) },
	["Aguamarina"] = { shape = "drusa", rock = "cluster", color = RGB(20, 206, 214), body = RGB(90, 130, 150) },
	["Ámbar"] = { shape = "gota", rock = "lump", color = RGB(255, 186, 30) },
	["Perla gigante"] = { shape = "perla", rock = "lump", color = RGB(252, 238, 250), body = RGB(226, 84, 164),
		detail = { kind = "vetas", color = RGB(250, 160, 210) } },
	["Perla"] = { shape = "perla", finish = 4, color = RGB(252, 238, 250) },
	-- Cantera Vieja
	["Granito"] = { shape = "tosco", rock = "lump", color = RGB(244, 150, 172), detail = { kind = "motas", color = RGB(70, 62, 84) } },
	["Hierro"] = { shape = "tosco", rock = "lump", color = RGB(206, 100, 46), body = RGB(150, 144, 156),
		detail = { kind = "motas", color = RGB(206, 100, 46) } },
	["Plata"] = { shape = "tosco", rock = "lump", metal = true, color = RGB(214, 218, 240) },
	["Malaquita"] = { shape = "gota", rock = "lump", color = RGB(8, 172, 112), detail = { kind = "vetas", color = RGB(110, 240, 196) } },
	["Diamante"] = { shape = "brillante", rock = "cluster", color = RGB(120, 222, 255), body = RGB(96, 110, 140) },
	-- Cueva de Cristal
	["Amatista"] = { shape = "drusa", rock = "cluster", finish = 2, color = RGB(160, 62, 222), body = RGB(96, 84, 120) },
	["Fluorita"] = { shape = "cubo", rock = "cluster", color = RGB(120, 240, 176), body = RGB(84, 110, 110) },
	["Cuarzo"] = { shape = "drusa", rock = "cluster", color = RGB(236, 182, 208), body = RGB(170, 150, 170) },
	["Zafiro"] = { face = true, shape = "brillante", rock = "cluster", color = RGB(40, 110, 252), body = RGB(70, 80, 120) },
	["Ópalo"] = { shape = "gota", rock = "lump", color = RGB(170, 226, 236), body = RGB(150, 170, 220),
		detail = { kind = "motas", colors = { RGB(40, 230, 150), RGB(250, 120, 220), RGB(255, 220, 60) } } },
	-- Mina Abandonada
	["Estaño"] = { shape = "tosco", rock = "heap", metal = true, color = RGB(200, 204, 228) },
	["Plomo"] = { shape = "lingotes", rock = "cluster", metal = true, color = RGB(130, 142, 200), body = RGB(90, 96, 130) },
	["Pirita"] = { shape = "cubos", rock = "cluster", metal = true, color = RGB(228, 176, 18), body = RGB(140, 110, 60) },
	["Granate"] = { face = true, shape = "brillante", rock = "cluster", color = RGB(220, 40, 100), body = RGB(96, 56, 72) },
	["Oro antiguo"] = { shape = "lingotes", rock = "cluster", metal = true, color = RGB(248, 170, 18), body = RGB(150, 110, 70) },
	-- Gruta Helada
	["Escarcha"] = { shape = "drusa", rock = "cluster", color = RGB(110, 200, 250), body = RGB(200, 228, 250),
		detail = { kind = "nieve", color = RGB(245, 250, 255) } },
	["Cobalto"] = { shape = "tosco", rock = "lump", color = RGB(24, 64, 206), body = RGB(112, 112, 128),
		detail = { kind = "motas", color = RGB(24, 64, 206) } },
	["Topacio azul"] = { face = true, shape = "esmeralda", rock = "cluster", color = RGB(20, 180, 250), body = RGB(150, 190, 220) },
	["Platino"] = { shape = "lingotes", rock = "cluster", metal = true, color = RGB(222, 226, 244), body = RGB(130, 140, 170) },
	["Corazón helado"] = { shape = "corazon", rock = "cluster", color = RGB(40, 202, 226), body = RGB(200, 228, 250),
		detail = { kind = "nieve", color = RGB(245, 250, 255) } },
	-- Volcán Burbujeante
	["Obsidiana"] = { shape = "tosco", rock = "lump", finish = 2, color = RGB(130, 90, 180), body = RGB(70, 58, 94) },
	["Azufre"] = { shape = "tosco", rock = "cluster", color = RGB(252, 226, 40), body = RGB(170, 150, 80) },
	["Rubí"] = { shape = "brillante", rock = "cluster", color = RGB(240, 20, 60), body = RGB(90, 60, 66) },
	["Magmita"] = { shape = "tosco", rock = "lump", color = RGB(255, 140, 10), body = RGB(84, 48, 50),
		detail = { kind = "grietas", color = RGB(255, 170, 20) } },
	["Corazón de lava"] = { shape = "corazon", rock = "lump", color = RGB(255, 104, 24), body = RGB(70, 44, 58),
		detail = { kind = "grietas", color = RGB(255, 170, 20) } },
	-- Desierto de Ruinas
	["Arenisca"] = { shape = "laminas", rock = "slab", color = RGB(248, 176, 50) },
	["Turquesa"] = { shape = "gota", rock = "lump", color = RGB(20, 206, 216), detail = { kind = "vetas", color = RGB(124, 74, 44) } },
	["Lapislázuli"] = { shape = "tosco", rock = "lump", color = RGB(40, 62, 222), detail = { kind = "motas", color = RGB(255, 206, 40) } },
	["Cornalina"] = { shape = "gota", rock = "lump", color = RGB(246, 86, 20), detail = { kind = "vetas", color = RGB(255, 160, 90) } },
	["Ojo del faraón"] = { shape = "ojo", rock = "cluster", metal = true, color = RGB(246, 176, 24), body = RGB(214, 170, 96),
		accent = { shape = "iris", size = 0.36, color = Color3.fromRGB(40, 110, 255) } },
	-- Islas Flotantes
	["Nubita"] = { shape = "bola", rock = "cluster", finish = 2, color = RGB(236, 238, 252), body = RGB(210, 214, 244) },
	["Geoda gigante"] = { shape = "drusa", finish = 4 }, -- la roca enorme de todos
	["Peridoto"] = { face = true, shape = "brillante", rock = "cluster", finish = 3, color = RGB(160, 224, 20), body = RGB(120, 140, 90) },
	["Cuarzo rosa"] = { shape = "drusa", rock = "cluster", color = RGB(245, 130, 176), body = RGB(200, 170, 200) },
	["Celestita"] = { shape = "drusa", rock = "cluster", color = RGB(120, 180, 250), body = RGB(200, 214, 240) },
	["Pluma solar"] = { shape = "pluma", rock = "cluster", color = RGB(252, 186, 20), body = RGB(250, 226, 170) },
	-- Chatarrería de Robots
	["Chatarra"] = { shape = "engranaje", rock = "cluster", metal = true, color = RGB(196, 98, 44), body = RGB(130, 126, 138) },
	["Circuitos"] = { shape = "placa", rock = "slab", color = RGB(40, 150, 64), body = RGB(50, 110, 60),
		accent = { shape = "cubo", size = 0.34, color = RGB(44, 44, 56), neon = false },
		detail = { kind = "motas", color = RGB(240, 206, 40) } },
	["Acero negro"] = { shape = "lingotes", rock = "cluster", metal = true, color = RGB(116, 122, 160), body = RGB(80, 84, 104) },
	["Titanio"] = { shape = "drusa", rock = "cluster", metal = true, color = RGB(204, 212, 232), body = RGB(120, 130, 156) },
	["Chip cuántico"] = { shape = "placa", rock = "cluster", color = RGB(20, 190, 166), body = RGB(54, 60, 84),
		accent = { shape = "iris", size = 0.42, color = Color3.fromRGB(200, 255, 245) } },
	-- Cumbre de la Tormenta
	["Pizarra"] = { shape = "laminas", rock = "slab", color = RGB(124, 140, 196) },
	["Galvanita"] = { shape = "tosco", rock = "lump", color = RGB(252, 226, 20), body = RGB(112, 92, 72),
		detail = { kind = "grietas", color = RGB(255, 230, 30) } },
	["Electrum"] = { shape = "lingotes", rock = "cluster", metal = true, color = RGB(248, 222, 160), body = RGB(150, 140, 110) },
	["Cristal de rayo"] = { shape = "cristal", rock = "cluster", color = RGB(90, 186, 240), body = RGB(70, 80, 120),
		accent = { shape = "rayo", size = 0.55, color = RGB(255, 230, 40) } },
	["Ojo del huracán"] = { shape = "ojo", rock = "cluster", color = RGB(182, 104, 250), body = RGB(210, 200, 245),
		accent = { shape = "iris", size = 0.36, color = Color3.fromRGB(235, 220, 255) } },
}

-- Encargo de Josemi (20-12): «toda la mena que sea mineral, no pongas cubo». La roca ya no tiene
-- cuerpo de piedra: es un montón de trozos del propio mineral (Models.rock). Los trozos de relleno
-- usan una forma que se pueda amontonar; las formas «con cara» (corazón, ojo, pluma...) van solo
-- arriba, como pieza principal. LOOKS[id].fill manda sobre esta tabla.
local FILL = {
	tosco = "tosco", pepita = "pepita", cubos = "cubos", cubo = "cubo", drusa = "drusa", cristal = "cristal",
	aguja = "aguja", brillante = "octaedro", esmeralda = "cristal", lingotes = "lingotes", gota = "gota",
	laminas = "laminas", perla = "perla", bola = "bola", seta = "seta", coral = "coral", concha = "concha",
	corazon = "tosco", ojo = "pepita", pluma = "pluma", engranaje = "cubos", placa = "placa", octaedro = "octaedro",
}
local FILL_BY_ID = {
	["Corazón helado"] = "drusa", ["Ojo del huracán"] = "bola", ["Chip cuántico"] = "cubos", ["Nubita"] = "bola",
	["Esporita"] = "seta", ["Seta lunar"] = "seta", ["Musgorita"] = "tosco", ["Escarcha"] = "drusa",
}

-- Forma de los trozos de relleno del montón de un mineral.
function Looks.fill(id: string): string
	local look = LOOKS[id]
	local shape = look and look.shape or "tosco"
	return FILL_BY_ID[id] or FILL[shape] or "tosco"
end

-- Colores del montón: el del mineral y, si su dibujo lo tiene, un segundo color que se reparte entre
-- los trozos (vetas, motas, musgo, roca de alrededor) y el de los trocitos que brillan (grietas).
--   main = color de los trozos, alt = color de algunos trozos (o nil), glow = trozos de neón (o nil)
--   caps = manto encima (musgo o nieve), specks = motas de colores sobre los trozos
function Looks.palette(def: any)
	local look = LOOKS[def.id] or {}
	local color = Looks.color(def)
	local detail = look.detail
	local out = { main = color }
	if detail then
		if detail.kind == "vetas" then
			out.alt = detail.color
		elseif detail.kind == "grietas" then
			out.main = look.body or color:Lerp(BLACK, 0.55)
			out.glow = detail.color
		elseif detail.kind == "musgo" or detail.kind == "nieve" then
			out.caps = detail.color
			if detail.kind == "musgo" and look.body then
				out.main = look.body
			end
		elseif detail.kind == "motas" then
			if look.body then -- mineral metido en roca (Hierro, Cobalto): mitad y mitad
				out.alt = look.body
			end
			out.specks = detail.colors or { detail.color }
		end
	end
	return out
end

-- Formas con cara: se ponen de pie mirando hacia fuera de la roca.
local FACING = { anillos = true, corazon = true, concha = true, engranaje = true, rayo = true, pluma = true, ojo = true }
-- Gemas talladas: las que en su dibujo se ven de frente (face = true en LOOKS) se ponen de pie,
-- con la tabla mirando hacia fuera; las demás (Diamante, Rubí) de lado, con la punta abajo.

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

-- Color del mineral como en su dibujo de referencia (si no hay, el de Fields).
function Looks.color(def: any): Color3
	local look = LOOKS[def.id]
	return look and look.color or def.color
end

-- Silueta de la roca (Models.rock / MineralModels): la del dibujo, o la de Fields si no hay.
function Looks.rockShape(def: any): string
	local look = LOOKS[def.id]
	return look and look.rock or def.shape
end

local function raw(shape: string): BasePart
	local kit = script.Parent:FindFirstChild("GemKit")
	local source = kit and kit:FindFirstChild(shape)
	local part: BasePart
	if shape == "cubo" or shape == "bola" then -- piezas normales de Roblox, sin GemKit
		part = Instance.new("Part");
		(part :: any).Shape = if shape == "bola" then Enum.PartType.Ball else Enum.PartType.Block
		part.Size = Vector3.one;
		(part :: any).TopSurface = Enum.SurfaceType.Smooth;
		(part :: any).BottomSurface = Enum.SurfaceType.Smooth
	elseif source and source:IsA("BasePart") then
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
	local tint = Looks.color(def)
	local _, _, value = tint:ToHSV()
	local color = if look.body then look.body elseif value < 0.3 then tint:Lerp(WHITE, 0.12) else tint:Lerp(BLACK, 0.07)
	if look.body then -- la roca es otra cosa (piedra con musgo, con óxido...): mate, sin metal
		return color, if finish <= 1 then Enum.Material.Slate else Enum.Material.SmoothPlastic, 0
	end
	if look.metal and finish >= 3 then
		return color, Enum.Material.Metal, 0.06
	elseif finish <= 1 and not look.color then -- con color del dibujo, liso como en el dibujo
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
	local tint = Looks.color(def)
	dress(main, tint, finish, look.metal)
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
		core.Color = tint:Lerp(WHITE, 0.35)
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
		accent.Material = if look.accent.neon == false then Enum.Material.SmoothPlastic else Enum.Material.Neon
		accent.Color = look.accent.color
		accent.CanQuery = false
		accent.Parent = parent
	end
	return main
end

-- Trozo del montón (Models.rock): una pieza de la forma de relleno del mineral, con su acabado.
-- cf = centro, size = lado más largo. opts (todo opcional): color = el del trozo (si no, el del
-- mineral), shape = otra forma, stone = es la roca de alrededor (mate, sin cristal ni metal),
-- neon = trocito que brilla (lava, rayo). Siempre «crystal»: al desgastarse la roca encoge.
function Looks.chunk(parent: Instance?, def: any, cf: CFrame, size: number, opts: any?): BasePart
	opts = opts or {}
	local look = LOOKS[def.id] or {}
	local finish = if byId[def.id] then Looks.finish(def.id) else look.finish or 3
	local part = raw(opts.shape or Looks.fill(def.id))
	part.Name = "Gema"
	part:SetAttribute("Gem", true)
	part:SetAttribute("Crystal", true)
	fit(part, size)
	part.CFrame = cf
	if opts.stone then
		dress(part, opts.color, math.min(finish, 2), false)
	else
		dress(part, opts.color or Looks.color(def), finish, look.metal)
	end
	if opts.neon then
		part.Material = Enum.Material.Neon
		part.Transparency = 0
		part.Reflectance = 0
	end
	part.Parent = parent
	return part
end

-- Coloca un mineral saliendo de un punto de la roca. out = hacia dónde sale.
-- simple = una sola pieza, sin luz dentro (gemas pequeñas como las de la corona).
function Looks.grow(parent: Instance, def: any, at: Vector3, out: Vector3, size: number, spin: number, crystal: boolean?, simple: boolean?)
	local shape = Looks.shape(def.id)
	local flat = out * Vector3.new(1, 0, 1)
	local cf: CFrame
	local look = LOOKS[def.id]
	local upright = look and look.face
	if FACING[shape] or upright then
		local face = if flat.Magnitude > 0.1 then flat.Unit else Vector3.zAxis
		cf = CFrame.lookAt(at, at - face) * A(0, 0, RAD(spin * 7 - 10))
		if upright then
			cf *= A(RAD(72), 0, 0) -- la tabla (arriba en la pieza) mira hacia fuera, un poco al cielo
		end
		cf += Vector3.yAxis * size * 0.22 + face * size * 0.14
	else
		local up = out.Unit
		local side = if math.abs(up.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
		local right = up:Cross(side).Unit
		cf = CFrame.fromMatrix(at, right, up) * A(0, RAD(spin * 67), 0)
		cf += up * size * (if shape == "cristal" or shape == "drusa" or shape == "aguja" or shape == "coral" or shape == "seta" or shape == "brillante" then 0.34 else 0.16)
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
		part.Transparency = 0.6 -- de día, opaco, parecía una baldosa rosa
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

-- Lo que lleva el dibujo encima de la piedra (LOOKS.detail), sobre la pieza principal de la roca
-- o del icono: motas (3 cuadraditos en la cara de delante y arriba), vetas (2 franjas finas),
-- grietas (3 rayas; brillan de neón solo si el mineral es épico o mejor), musgo o nieve
-- (2 mantos planos encima). Piezas sin Gem: al desgastarse la roca se van con la piedra.
local DOTS = { { 0.22, 0.5, -0.5 }, { -0.26, 0.1, 0.5 }, { 0.05, 0.5, 0.12 }, { -0.2, 0.3, -0.5 } }
function Looks.detail(parent: Instance, def: any, stone: BasePart)
	local look = LOOKS[def.id]
	local detail = look and look.detail
	if not detail then
		return
	end
	local cf, size = stone.CFrame, stone.Size
	local w, h, d = size.X, size.Y, size.Z
	local glow = Looks.finish(def.id) >= 4
	local function piece(sx, sy, sz, at: CFrame, color: Color3, neon: boolean?)
		local part = Instance.new("Part")
		part.Name = "Detalle"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false;
		(part :: any).TopSurface = Enum.SurfaceType.Smooth;
		(part :: any).BottomSurface = Enum.SurfaceType.Smooth
		part.Material = if neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Size = Vector3.new(sx, sy, sz)
		part.CFrame = at
		part.Color = color
		part.Parent = parent
		return part
	end
	local kind = detail.kind
	if kind == "motas" then
		for i, at in DOTS do
			local color = if detail.colors then detail.colors[(i - 1) % #detail.colors + 1] else detail.color
			local k = math.min(w, d) * (0.2 - i * 0.02)
			if math.abs(at[3]) >= 0.5 then -- en la cara de delante o la de detrás
				piece(k, k, 0.12, cf * C(at[1] * w, at[2] * h * 0.6 - h * 0.1, at[3] * (d + 0.04)), color)
			else -- encima
				piece(k, 0.12, k, cf * C(at[1] * w, at[2] * h + 0.02, at[3] * d), color)
			end
		end
	elseif kind == "vetas" then
		for i = 1, 3 do -- dos delante y una detrás
			local y = h * (if i == 1 then 0.12 else -0.16)
			local z = if i == 3 then d / 2 + 0.02 else -d / 2 - 0.02
			piece(w * 0.72, h * 0.08, 0.12, cf * C(0, y, z) * A(0, 0, RAD(if i == 1 then 8 else -6)), detail.color)
		end
	elseif kind == "grietas" then
		local t = math.min(w, h) * 0.06
		piece(t, h * 0.55, 0.12, cf * C(-w * 0.12, h * 0.05, -d / 2 - 0.02) * A(0, 0, RAD(18)), detail.color, glow)
		piece(w * 0.4, t, 0.12, cf * C(w * 0.1, -h * 0.12, -d / 2 - 0.02) * A(0, 0, RAD(-14)), detail.color, glow)
		piece(t, 0.12, d * 0.5, cf * C(w * 0.16, h / 2 + 0.02, 0) * A(0, RAD(30), 0), detail.color, glow)
		piece(t, h * 0.5, 0.12, cf * C(w * 0.1, 0, d / 2 + 0.02) * A(0, 0, RAD(-22)), detail.color, glow)
	elseif kind == "musgo" or kind == "nieve" then
		piece(w * 0.86, h * 0.14, d * 0.8, cf * C(-w * 0.04, h * 0.5, d * 0.02) * A(0, RAD(10), 0), detail.color)
		piece(w * 0.5, h * 0.12, d * 0.46, cf * C(w * 0.18, h * 0.54 + h * 0.08, -d * 0.1) * A(0, RAD(-16), 0), detail.color:Lerp(WHITE, 0.15))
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
	local tint = Looks.color(def)
	shine.Color = ColorSequence.new(WHITE, tint:Lerp(rarity, 0.5))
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
	lamp.Color = tint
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
