-- Región 1, el Bosque Pedrusco (docs/regiones/PLAN.md, fase 1): un bosque grande de terreno al
-- este del mapa de siempre, con el campamento (taller de Bujía, Don Bellota y los robots), la
-- cantera de bienvenida, cuatro montañas con la boca de las minas 1 a 4 y dos túneles cerrados
-- hacia las regiones 2 y 3. Por dentro, cada mina es hoy su zona de siempre (BosqueService lleva
-- y trae); las copias por dentro y por encima del mapa son la fase 2.
--
-- Se hornea en modo edición y se guarda en el place, como el resto del mapa:
--   require(game.ServerScriptService.Server.Services.BosqueBuilder).build()
-- Queda en Workspace.Map.Bosque (así MapService y la guía encuentran sus mostradores). Si se
-- rehace el mapa entero con MapBuilder.build, hay que volver a llamar a esta función.
--
-- Presupuesto para móvil (PLAN §1.6): el relieve (suelo, montañas, lago, caminos) es de cubos
-- grandes, como el resto del mapa, en un modelo siempre cargado; el detalle fino va en trozos de
-- 128 studs que el streaming carga y descarga. Luces: una por boca y pocas en el campamento,
-- todas sin sombras. Tope: unas 16.000 piezas en todo el bosque.
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Models = require(Shared.Models)
local Fields = require(Shared.Config.Fields)
local Zonas = require(Shared.Zonas)

local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local box, dark, light = Models.box, Models.dark, Models.light
local SOLID = { CanCollide = true }
local SOFT = { CastShadow = false }

local Bosque = {}

-- Centro del campamento a ras de suelo. El suelo del bosque está a Y = 4 (rejilla del terreno).
Bosque.ORIGIN = V(2000, 4, -100)
Bosque.HALF = 512 -- 1.024 x 1.024 studs
local O = Bosque.ORIGIN
local G = O.Y

-- El campamento copia la colocación de la plaza (probada con la cámara y el tutorial):
-- lo que en la plaza está en (x, z), aquí está en (x + 2000, z - 114).
local function plaza(x, z)
	return V(x + 2000, G, z - 114)
end
Bosque.plaza = plaza
Bosque.SPAWN = plaza(0, 62) -- aparición, mirando al norte
-- Cantera de bienvenida: los mismos sitios que en la plaza (StarterQuarry los usa si hay bosque).
Bosque.QUARRY = {}
for i, p in { { -34, 40 }, { -36, 24 }, { -46, 20 }, { -46, 34 }, { -54, 44 }, { -55, 27 } } do
	Bosque.QUARRY[i] = plaza(p[1], p[2])
end

-- Las cuatro minas: cima de la montaña (centro de la base), radio de la base, altura y boca.
-- La boca mira al campamento. Paseo desde la aparición (medido sobre el plano, a 28 studs/s).
Bosque.MINES = {
	{ id = 1, name = "Monte Pedrusco", peak = O + V(190, 0, 175), r = 95, h = 120, mouth = O + V(112, 0, 112), rock = Enum.Material.Rock, color = RGB(196, 120, 72) },
	{ id = 2, name = "Monte Seta", peak = O + V(270, 0, -300), r = 110, h = 135, mouth = O + V(176, 0, -214), rock = Enum.Material.Slate, color = RGB(120, 190, 100) },
	{ id = 3, name = "Cascada del Lago", peak = O + V(-350, 0, -20), r = 105, h = 125, mouth = O + V(-250, 0, -14), rock = Enum.Material.Rock, color = RGB(80, 170, 230) },
	{ id = 4, name = "Cantera del Roble", peak = O + V(-150, 0, -400), r = 115, h = 150, mouth = O + V(-104, 0, -296), rock = Enum.Material.Basalt, color = RGB(200, 200, 215) },
}
-- Túneles cerrados hacia las regiones que aún no existen.
Bosque.GATES = {
	{ name = "VALLE DE LAS SETAS GIGANTES", at = O + V(-330, 0, 380), color = RGB(170, 110, 230), hint = "Termina el Bosque" },
	{ name = "TIERRAS DE LA TORMENTA", at = O + V(440, 0, -100), color = RGB(240, 200, 60), hint = "Termina el Valle" },
}
Bosque.LAKE = { at = O + V(-200, 0, 90), r = 64 }
-- Bosque salvaje (PvE, PLAN §1.4): al sur, con su borde marcado (suelo de hojas y un arco de
-- troncos). Cada campamento de bichos es una pieza con la etiqueta PveCamp (Config/Pve.Camps).
Bosque.WILD = { at = O + V(0, 0, 360), r = 150, gate = O + V(0, 0, 196) }
Bosque.PVE = {
	{ id = "charca", at = O + V(-62, 0, 300) },
	{ id = "madriguera", at = O + V(62, 0, 292) },
	{ id = "colmena", at = O + V(-60, 0, 410) },
	{ id = "claro", at = O + V(62, 0, 404) },
}
Bosque.PVE_RADIUS = 48

------------------------------------------------------------------ AYUDAS
local function flat(v)
	return V(v.X, 0, v.Z)
end

local function dist2(a, b)
	return (flat(a) - flat(b)).Magnitude
end

-- Distancia de un punto a un tramo (en planta).
local function segDist(p, a, b)
	local ab, ap = flat(b - a), flat(p - a)
	local t = math.clamp(ap:Dot(ab) / math.max(ab:Dot(ab), 1e-3), 0, 1)
	return (ap - ab * t).Magnitude
end

local function group(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function prompt(parent, action, object, distance)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = 0
	p.MaxActivationDistance = distance or 16
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

-- Cartel de madera con texto grande por delante (la cara Front mira hacia donde mira cf).
local function sign(parent, cf, w, h, text, color, textColor)
	local board = box(parent, w, h, 0.6, cf, color or RGB(96, 68, 46), { Name = "Cartel", CanCollide = false })
	box(parent, w + 0.6, h + 0.6, 0.4, cf * C(0, 0, 0.25), dark(color or RGB(96, 68, 46), 0.35), { CanCollide = false })
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0
	gui.Parent = board
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = textColor or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Parent = gui
	return board
end

------------------------------------------------------------------ RELIEVE DE CUBOS
-- Suelo, montañas, sierra del borde, lago y caminos son bloques, como el resto del mapa
-- (el terreno liso de Roblox no pegaba con los cubos). Pocas piezas grandes: suelo en losas de
-- 32, montañas en columnas de 16 y caminos en baldosas de 8. Todo va en Bosque.Relieve, que
-- está siempre cargado (Persistent): así el horizonte no se queda vacío con el streaming.
local terrain = Workspace.Terrain -- solo para borrar el terreno liso de versiones anteriores
local relief -- Model Bosque.Relieve (se crea en build)

local GRASS = { RGB(112, 168, 72), RGB(104, 160, 68), RGB(120, 174, 78), RGB(98, 152, 64) }
local FUNGAL = { RGB(86, 122, 96), RGB(96, 104, 120), RGB(110, 92, 132), RGB(78, 112, 92) } -- musgo y micelio morado
local LEAFY = { RGB(84, 128, 60), RGB(78, 120, 56), RGB(92, 136, 64) }
local DIRT = { RGB(176, 136, 90), RGB(166, 126, 84), RGB(184, 144, 96) }
local SAND = RGB(222, 204, 150)
local WATER = RGB(72, 150, 214)
local ROCKS = { RGB(140, 136, 130), RGB(126, 122, 118), RGB(152, 146, 138) }
local SNOW = RGB(236, 242, 248)

-- Ruido suave y repetible (sin math.noise para que sea igual en todas partes).
local function hash(x, z)
	local n = math.sin(x * 12.9898 + z * 78.233) * 43758.5453
	return n - math.floor(n)
end
local function noise(x, z)
	return math.noise(x * 0.013, z * 0.013, 0.37) -- -1..1
end

local function slab(parent, x0, z0, w, d, top, height, color, extra)
	local props = { Name = "Suelo", CanCollide = true, Material = Enum.Material.SmoothPlastic }
	for k, v in extra or {} do
		props[k] = v
	end
	return box(parent, w, height, d, C(x0 + w / 2, top - height / 2, z0 + d / 2), color, props)
end

-- Qué hay en cada punto del suelo (sin contar montañas).
-- ¿Es suelo del Bosque de Setas (zona 2)? wobble = borde irregular, para que no sea una raya recta.
local function fungal(p, wobble)
	if wobble then
		p = p + V(noise(p.Z * 2, p.X) * 26, 0, noise(p.X * 2, p.Z) * 26)
	end
	return Zonas.inArea(Fields[2], V(p.X, G, p.Z))
end

local function soilAt(p)
	local lake = Bosque.LAKE
	local dl = dist2(p, lake.at)
	if dl < lake.r then
		return "water"
	elseif dl < lake.r + 10 then
		return "sand"
	elseif dist2(p, O) < 96 and p.Z - O.Z < 60 then
		return "dirt" -- explanada; al sur de la aparición queda el prado de bienvenida
	elseif dist2(p, Bosque.WILD.at) < Bosque.WILD.r then
		return "leafy"
	elseif fungal(p, true) then
		return "fungal"
	end
	return "grass"
end

-- Altura (sobre el suelo) de una montaña en un punto: cono con ruido, a escalones de 4.
local function mountainHeight(mt, p)
	local d = dist2(p, mt.peak)
	local R = mt.r + 8
	if d >= R then
		return 0
	end
	local t = 1 - d / R
	local h = mt.h * t ^ 1.25 + noise(p.X * 3, p.Z * 3) * 10 * t
	return math.max(0, math.floor(h / 4 + 0.5) * 4)
end

-- Columnas de 16 x 16: cuerpo de roca y una tapa del color de su altura (hierba, roca o nieve).
-- corridor(p) -> true si el punto está en el túnel o delante de la boca (no se tapa).
local function columns(parent, name, center, radius, heightAt, corridor, rock)
	local m = group(parent, name)
	local n = 0
	local R = math.ceil(radius / 16) * 16
	for gx = -R, R - 16, 16 do
		for gz = -R, R - 16, 16 do
			local p = V(center.X + gx + 8, 0, center.Z + gz + 8)
			local h, maxH = heightAt(p)
			if h and h >= 4 then
				local cut = corridor and corridor(p)
				local base = G
				if cut == "open" then
					h = 0
				elseif cut == "tunnel" then
					base = G + 18 -- puente de roca por encima del túnel
				elseif cut == "room" then
					base = G + 28 -- la bóveda de la cueva
				end
				if h > base - G + 2 then
					local rel = h / (maxH or h)
					local capColor = if rel > 0.78 then SNOW elseif rel > 0.4 then light(rock, 0.06) else GRASS[(gx // 16 + gz // 16) % #GRASS + 1]
					local bodyColor = if rel > 0.4 then rock else dark(rock, 0.04)
					local body = G + h - 2 - base
					if body > 0.5 then
						box(m, 16, body, 16, C(p.X, base + body / 2, p.Z), ROCKS[(gx // 16 * 3 + gz // 16) % #ROCKS + 1]:Lerp(bodyColor, 0.6), { Name = "Roca", CanCollide = true })
					end
					box(m, 16, 2, 16, C(p.X, G + h - 1, p.Z), capColor, { Name = "Cima", CanCollide = true })
					n += 2
				end
			end
		end
	end
	return m, n
end

-- Corte de la boca: devuelve "open" delante de la boca, "tunnel" dentro del túnel.
local function mouthCut(mouth, depth, width, front)
	width = width or 14
	front = front or 2
	local out = flat(O - mouth).Unit
	local cf = CFrame.lookAt(mouth, mouth + out) -- -Z hacia el campamento
	return function(p)
		local l = cf:PointToObjectSpace(V(p.X, mouth.Y, p.Z))
		if math.abs(l.X) < width and l.Z < front then
			return "open"
		elseif math.abs(l.X) < 12 and l.Z < depth then
			return "tunnel"
		end
		return nil
	end
end

-- Monte Pedrusco y Monte Seta son huecos: detrás de la boca está la cueva de su mina (Bosque.cave).
-- "room" deja libre hasta high y por encima sigue la montaña. Medidas desde la boca hacia dentro; la
-- de Monte Seta va más al fondo porque su ladera es más tendida.
Bosque.CAVES = {
	[1] = { half = 34, z0 = 28, z1 = 96, high = 24 },
	[2] = { half = 34, z0 = 52, z1 = 120, high = 24 },
}
local function caveCut(mt)
	local cave = Bosque.CAVES[mt.id]
	local base = mouthCut(mt.mouth, if cave then cave.z0 + 2 else 30)
	if not cave then
		return base
	end
	local cf = CFrame.lookAt(mt.mouth, mt.mouth + flat(O - mt.mouth).Unit)
	return function(p)
		local l = cf:PointToObjectSpace(V(p.X, mt.mouth.Y, p.Z))
		if math.abs(l.X) < cave.half + 10 and l.Z > cave.z0 - 9 and l.Z < cave.z1 + 10 then
			return "room"
		end
		return base(p)
	end
end

-- Suelo: losas de 32 x 32 (las de hierba seguidas del mismo color se juntan en una sola
-- tira); donde hay lago o campamento se parte en losas de 16 para que el borde sea redondo
-- (de cubos). Bajo las montañas no hay suelo: no se ve.
local function covered(p)
	for _, mt in Bosque.MINES do
		if mountainHeight(mt, p) >= 8 and not caveCut(mt)(p) then
			return true
		end
	end
	return false
end

function Bosque.ground(parent)
	local m = group(parent, "Suelo")
	local half = Bosque.HALF + 32
	local function paint(kind, x, z)
		if kind == "dirt" then
			return DIRT[math.floor(hash(x, z) * #DIRT) + 1], 0
		elseif kind == "sand" then
			return SAND, -0.2
		elseif kind == "water" then
			return WATER, -0.8
		elseif kind == "leafy" then
			return LEAFY[math.floor(hash(x, z) * #LEAFY) + 1], 0
		elseif kind == "fungal" then
			return FUNGAL[math.clamp(math.floor((noise(x * 1.7, z * 1.7) + 1) * 2) + 1, 1, #FUNGAL)], 0
		end
		local n = noise(x, z)
		return GRASS[math.clamp(math.floor((n + 1) * 2) + 1, 1, #GRASS)], 0
	end
	local function water(part)
		part.Material = Enum.Material.Glass
		part.Transparency = 0.15
		part.Reflectance = 0.05
	end
	local count = 0
	for gz = -half, half - 32, 32 do
		local z0 = O.Z + gz
		local run -- tira abierta: { x0, w, color, dy }
		local function flush()
			if run then
				slab(m, run.x0, z0, run.w, 32, G + run.dy, 6, run.color)
				count += 1
				run = nil
			end
		end
		for gx = -half, half - 32, 32 do
			local x0 = O.X + gx
			local corners = { { 0, 0 }, { 31, 0 }, { 0, 31 }, { 31, 31 }, { 16, 16 } }
			local hidden = true
			for _, c in corners do
				if not covered(V(x0 + c[1], 0, z0 + c[2])) then
					hidden = false
					break
				end
			end
			-- ¿Esta losa cruza un borde (lago, campamento, bosque salvaje)? Entonces en losas de 16.
			local kinds, n = {}, 0
			for _, c in corners do
				local kind = soilAt(V(x0 + c[1], 0, z0 + c[2]))
				kind = if kind == "leafy" or kind == "fungal" then "grass" else kind -- el borde de hojas va en losas de 32
				if not kinds[kind] then
					kinds[kind] = true
					n += 1
				end
			end
			if hidden then
				flush()
			elseif n == 1 then
				local kind = soilAt(V(x0 + 16, 0, z0 + 16))
				local color, dy = paint(kind, x0, z0)
				if kind == "water" then
					flush()
					water(slab(m, x0, z0, 32, 32, G + dy, 6, color))
					count += 1
				elseif run and run.color == color and run.dy == dy and run.w < 256 then
					run.w += 32
				else
					flush()
					run = { x0 = x0, w = 32, color = color, dy = dy }
				end
			else
				flush()
				for sx = 0, 16, 16 do
					for sz = 0, 16, 16 do
						local kind = soilAt(V(x0 + sx + 8, 0, z0 + sz + 8))
						local color, dy = paint(kind, x0 + sx, z0 + sz)
						local part = slab(m, x0 + sx, z0 + sz, 16, 16, G + dy, 6, color)
						if kind == "water" then
							water(part)
						end
						count += 1
					end
				end
			end
		end
		flush()
		task.wait()
	end
	return count
end

function Bosque.mountains(parent)
	local count = 0
	for _, mt in Bosque.MINES do
		local _, n = columns(parent, "Monte" .. mt.id, mt.peak, mt.r + 8, function(p)
			return mountainHeight(mt, p), mt.h
		end, caveCut(mt), ROCKS[1]:Lerp(mt.color, 0.12))
		count += n
		task.wait()
	end
	-- Los dos túneles cerrados: un cerro pequeño con hueco para la puerta.
	for _, g in Bosque.GATES do
		local out = flat(O - g.at).Unit
		local hill = g.at - out * 26
		local _, n = columns(parent, "Cerro", hill, 44, function(p)
			local d = dist2(p, hill)
			if d > 44 then
				return 0
			end
			return math.floor((40 * (1 - d / 44) ^ 0.8) / 4 + 0.5) * 4, 40
		end, mouthCut(g.at, 18, 20, 9), ROCKS[2]) -- hueco ancho y hondo: el cartel mide 22
		count += n
	end
	return count
end

-- Sierra del borde: cierra el bosque con riscos de cubos (más altos al oeste, que tapan el
-- mapa de siempre). Dos filas de columnas de 32.
function Bosque.border(parent)
	local m = group(parent, "Sierra")
	local half = Bosque.HALF + 32
	local n = 0
	for s = -half, half - 32, 32 do
		for _, side in { "N", "S", "E", "W" } do
			for row = 0, 1 do
				local x, z
				if side == "N" then
					x, z = s, -half - 32 * (row + 1)
				elseif side == "S" then
					x, z = s, half + 32 * row
				elseif side == "E" then
					x, z = half + 32 * row, s
				else
					x, z = -half - 32 * (row + 1), s
				end
				local base = if side == "W" then 70 else 34
				local h = base + math.floor((hash(x, z) * 24 + row * 18) / 4) * 4
				local px, pz = O.X + x + 16, O.Z + z + 16
				box(m, 32, h, 32, C(px, G + h / 2 - 6, pz), ROCKS[(row + math.floor(hash(z, x) * 3)) % #ROCKS + 1], { Name = "Risco", CanCollide = true })
				box(m, 32, 2, 32, C(px, G + h - 5, pz), GRASS[math.floor(hash(x, z) * #GRASS) + 1], { Name = "Cima", CanCollide = true })
				n += 2
			end
		end
		task.wait()
	end
	-- Esquinas.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			local px, pz = O.X + sx * (half + 32), O.Z + sz * (half + 32)
			box(m, 64, 60, 64, C(px, G + 24, pz), ROCKS[1], { Name = "Risco", CanCollide = true })
			n += 1
		end
	end
	return n
end

-- Caminos de tierra: baldosas de 8 un poco por encima del suelo, a escalones (estilo cubos).
local function pathTiles(parent, a, b, width, color)
	local m = group(parent, "Camino")
	local dir = flat(b - a)
	local len = dir.Magnitude
	dir = dir.Unit
	local side = V(-dir.Z, 0, dir.X)
	local seen = {}
	local n = 0
	for d = 0, len, 4 do
		for w = -width / 2, width / 2, 4 do
			local p = a + dir * d + side * w
			local kx, kz = math.floor(p.X / 8), math.floor(p.Z / 8)
			local key = kx .. "_" .. kz
			if not seen[key] and soilAt(V(kx * 8 + 4, 0, kz * 8 + 4)) ~= "water" then
				seen[key] = true
				local tone = DIRT[(kx + kz) % #DIRT + 1]
				box(m, 8, 0.4, 8, C(kx * 8 + 4, G + 0.2, kz * 8 + 4), color and tone:Lerp(color, 0.06) or tone, { Name = "Camino", CanCollide = false, CastShadow = false })
				n += 1
			end
		end
	end
	return n
end

function Bosque.relief(parent)
	relief = group(parent, "Relieve")
	relief.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local counts = {}
	counts.suelo = Bosque.ground(relief)
	counts.montes = Bosque.mountains(relief)
	counts.sierra = Bosque.border(relief)
	-- Los caminos no hace falta verlos de lejos: van fuera del relieve (se cargan por zonas).
	local paths = group(parent, "CaminosTierra")
	local n = 0
	for _, mt in Bosque.MINES do
		local out = flat(O - mt.mouth).Unit
		n += pathTiles(paths, O - out * 90, mt.mouth + out * 2, 14)
	end
	for _, g in Bosque.GATES do
		local out = flat(O - g.at).Unit
		n += pathTiles(paths, O - out * 90, g.at + out * 2, 10)
	end
	local out = flat(Bosque.WILD.gate - O).Unit
	n += pathTiles(paths, O + out * 90, Bosque.WILD.gate, 10)
	counts.caminos = n
	return counts
end

------------------------------------------------------------------ BOCAS DE MINA
local WOOD = RGB(132, 94, 62)
local BEAM = RGB(96, 68, 46)

local function mouth(parent, m)
	local out = flat(O - m.mouth).Unit
	local cf = CFrame.lookAt(m.mouth, m.mouth + out) -- frente (-Z) hacia el campamento
	local model = group(parent, "Mina" .. m.id)
	-- Se ve desde el campamento aunque esté lejos (40 piezas por boca): siempre cargada.
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	-- Marco de vigas: dos postes, dintel y tornapuntas.
	for _, x in { -8.6, 8.6 } do
		box(model, 2.4, 15, 2.4, cf * C(x, 7.5, 0), WOOD, SOLID)
		box(model, 3.2, 1.2, 3.2, cf * C(x, 0.6, 0), dark(WOOD, 0.3), SOLID)
		box(model, 1.2, 4.6, 1.2, cf * C(x * 0.82, 12.4, 0) * A(0, 0, math.rad(x > 0 and 40 or -40)), BEAM)
	end
	box(model, 21, 2.6, 2.8, cf * C(0, 15.6, 0), BEAM, SOLID)
	box(model, 22, 0.8, 3.2, cf * C(0, 17.1, 0), light(WOOD, 0.1))
	-- Paredes y techo del túnel (las columnas de la montaña dejan un hueco más ancho).
	local tunnelRock = RGB(70, 64, 60)
	local cave = Bosque.CAVES[m.id]
	local long = if cave then cave.z0 else 28
	for _, x in { -9.8, 9.8 } do
		box(model, 2.4, 18, long, cf * C(x, 9, long / 2), tunnelRock, SOLID)
	end
	box(model, 22, 2.4, long, cf * C(0, 17.4, long / 2), dark(tunnelRock, 0.15), SOLID)
	box(model, 17.4, 0.3, long, cf * C(0, 0.15, long / 2), RGB(58, 50, 44), SOFT)
	for z = 16, long - 10, 14 do -- puntales y farolillos en los túneles largos
		for _, x in { -8, 8 } do
			box(model, 1.2, 16, 1.2, cf * C(x, 8, z), WOOD, SOFT)
			box(model, 0.7, 1.1, 0.7, cf * C(x * 0.87, 10, z), RGB(255, 214, 120), { Material = Enum.Material.Neon, CastShadow = false })
		end
		box(model, 17, 1.2, 1.2, cf * C(0, 15.6, z), BEAM, SOFT)
	end
	-- Fondo oscuro dentro del túnel y raíles hacia dentro.
	if not cave then
		box(model, 18, 16, 1, cf * C(0, 8, 26), RGB(16, 13, 11), { Name = "Fondo", CastShadow = false })
	end
	for _, x in { -2, 2 } do
		box(model, 0.4, 0.3, 34, cf * C(x, 0.25, 10), RGB(80, 80, 88), SOFT)
	end
	for i = 0, 7 do
		box(model, 5.6, 0.25, 0.9, cf * C(0, 0.12, -4 + i * 4), BEAM, SOFT)
	end
	-- Farol con luz (la cosa más brillante de su sitio, PLAN §1.3).
	local lamp = box(model, 1.4, 1.8, 1.4, cf * C(0, 13.2, -1.8), RGB(255, 214, 120), { Material = Enum.Material.Neon, CastShadow = false })
	box(model, 0.3, 1.6, 0.3, cf * C(0, 14.6, -1.8), RGB(60, 60, 66), SOFT)
	local glow = Instance.new("PointLight")
	glow.Range = 18
	glow.Brightness = 1.6
	glow.Color = RGB(255, 210, 140)
	glow.Shadows = false
	glow.Parent = lamp
	-- Cartel con número y nombre, y la franja del color de la mina.
	local board = sign(model, cf * C(0, 20.4, -0.4), 20, 4.2, m.id .. " · " .. string.upper(m.name), BEAM)
	local field = Fields[m.id]
	local open = cave ~= nil -- se pasa andando a su cueva
	if field then
		sign(model, cf * C(0, 23.6, -0.4), 15, 2, if open then "¡Entra y pica!" else "Mina: " .. field.name, m.color, RGB(30, 24, 20))
	end
	box(model, 20.6, 0.7, 0.7, cf * C(0, 18.2, -0.8), m.color, SOFT)
	board.Name = "CartelMina"
	-- Vagoneta con mineral del color de la mina, a un lado.
	local cart = cf * C(12.5, 0, -4)
	box(model, 4.6, 2.6, 3.2, cart * C(0, 2.1, 0), RGB(90, 92, 100), SOLID)
	box(model, 4, 0.8, 2.6, cart * C(0, 3.6, 0), m.color)
	for _, x in { -1.5, 1.5 } do
		box(model, 1.1, 1.1, 3.6, cart * C(x, 0.55, 0), RGB(40, 40, 44), SOFT)
	end
	-- Boca: el aviso de «Entrar» y la parte que mira el cliente para pintar el candado.
	local door = box(model, 16, 13, 1, cf * C(0, 7.5, 1.5), RGB(0, 0, 0), { Name = "Boca", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	door:SetAttribute("Mina", m.id)
	door:SetAttribute("Salida", cf * C(0, 3, -12))
	if m.id == 1 then
		return model -- siempre abierta
	elseif open then
		-- Cerrada hasta tener la zona: barrera de color (BarrierController la quita solo para ti) y el
		-- aviso que dice qué falta (BosqueController lo esconde al abrirse).
		door:SetAttribute("Cueva", true)
		local barrier = box(model, 17, 14.6, 0.8, cf * C(0, 7.4, 3), field.accent, { Name = "Barrier", Material = Enum.Material.Neon, Transparency = 0.4, CanCollide = true, CastShadow = false })
		barrier:SetAttribute("FieldId", m.id)
		CollectionService:AddTag(barrier, "FieldBarrier")
		prompt(door, "Ver qué falta", m.id .. " · " .. m.name, 18)
		CollectionService:AddTag(door, "BocaMina")
		return model
	end
	prompt(door, "Entrar", m.id .. " · " .. m.name, 18)
	CollectionService:AddTag(door, "BocaMina")
	-- Dentro del túnel: al pisarlo se entra (para quien no lee el aviso).
	local trigger = box(model, 14, 10, 4, cf * C(0, 5, 14), RGB(0, 0, 0), { Name = "Entrada", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = true, CastShadow = false })
	trigger:SetAttribute("Mina", m.id)
	return model
end

local function gate(parent, g)
	local out = flat(O - g.at).Unit
	local cf = CFrame.lookAt(g.at, g.at + out)
	local model = group(parent, "Tunel")
	for _, x in { -7.4, 7.4 } do
		box(model, 2, 13, 2, cf * C(x, 6.5, 0), WOOD, SOLID)
	end
	box(model, 17, 2, 2.4, cf * C(0, 13.4, 0), BEAM, SOLID)
	-- Puerta de tablones cerrada con candado.
	for i = 0, 5 do
		box(model, 2.2, 12, 0.8, cf * C(-5.5 + i * 2.2, 6, 0.6), if i % 2 == 0 then WOOD else light(WOOD, 0.08), SOLID)
	end
	box(model, 13.4, 1, 1, cf * C(0, 3, 0), BEAM, SOLID)
	box(model, 13.4, 1, 1, cf * C(0, 9, 0), BEAM, SOLID)
	box(model, 2.4, 2.2, 0.8, cf * C(0, 6, -0.4), RGB(250, 200, 40), { Material = Enum.Material.Metal })
	box(model, 1.6, 1.4, 0.5, cf * C(0, 7.7, -0.4), RGB(120, 120, 130))
	sign(model, cf * C(0, 17.9, -0.6), 22, 3.4, g.name, g.color, RGB(30, 24, 20))
	sign(model, cf * C(0, 14.3, -1.4), 13, 1.8, "CERRADO · " .. g.hint, RGB(60, 50, 44))
	return model
end

------------------------------------------------------------------ CAJA FUERTE Y SALIDAS
-- Puerta de la Caja Fuerte del campamento (CajaFuerteService.bindDoor la conecta al arrancar).
local function vault(parent, cf)
	local model = group(parent, "CajaFuerte")
	local stone, steel, gold = RGB(150, 146, 140), RGB(120, 126, 136), RGB(236, 190, 70)
	box(model, 18, 1, 14, cf * C(0, 0.5, 0), dark(stone, 0.15), SOLID)
	box(model, 16, 11, 12, cf * C(0, 6.5, 2), stone, SOLID)
	box(model, 17, 1.2, 13, cf * C(0, 12.6, 2), light(stone, 0.12), SOLID)
	for _, x in { -6.6, 6.6 } do
		box(model, 1.6, 11, 1.4, cf * C(x, 6.5, -4.3), dark(stone, 0.12), SOLID)
	end
	-- Puerta redonda de acero (en cubos) con su rueda dorada.
	box(model, 8, 8, 0.8, cf * C(0, 5.6, -4.2), steel, SOLID)
	box(model, 6, 9.2, 0.8, cf * C(0, 5.6, -4.25), steel, SOLID)
	box(model, 9.2, 6, 0.8, cf * C(0, 5.6, -4.25), steel, SOLID)
	box(model, 3.6, 0.6, 0.6, cf * C(0, 5.6, -4.9), gold, SOFT)
	box(model, 0.6, 3.6, 0.6, cf * C(0, 5.6, -4.9), gold, SOFT)
	box(model, 1.2, 1.2, 0.8, cf * C(0, 5.6, -5), light(gold, 0.15), SOFT)
	local door = box(model, 9, 10, 1, cf * C(0, 5.6, -5.4), RGB(0, 0, 0), { Name = "PuertaCaja", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	door:SetAttribute("CajaFuerte", 1)
	prompt(door, "Abrir", "Caja Fuerte", 14)
	sign(model, cf * C(0, 15.2, -2), 15, 3, "CAJA FUERTE", RGB(60, 64, 72), gold)
	return model
end

-- Salida de cada mina (1-4) de vuelta a su boca del Bosque: un arco junto a donde se llega.
local function exits(parent, map)
	local folder = group(parent, "Salidas")
	local ray = RaycastParams.new()
	ray.FilterType = Enum.RaycastFilterType.Include
	ray.FilterDescendantsInstances = { map }
	for _, m in Bosque.MINES do
		local field = Fields[m.id]
		if field and not Bosque.CAVES[m.id] then -- las minas con cueva ya están en la región
			-- Junto a la puerta de la zona, en el primer sitio libre (sin carteles, vallas ni rocas
			-- dentro de un hueco de 16 x 14 x 14 por encima del suelo).
			local side = if field.entry == "W" then -1 else 1
			local at, cf
			local fewest = math.huge
			local tries = { { 48, 30 }, { 48, -30 }, { 40, 36 }, { 40, -36 }, { 34, 26 }, { 34, -26 }, { 48, 16 } }
			for _, t in tries do
				local spot = field.center + V(side * t[1], 0, t[2])
				local hit = Workspace:Raycast(spot + V(0, 40, 0), V(0, -90, 0), ray)
				local ground = if hit then hit.Position.Y else field.center.Y
				local here = V(spot.X, ground, spot.Z)
				local look = CFrame.lookAt(here, V(field.center.X, ground, field.center.Z)) -- frente hacia el centro
				local around = OverlapParams.new()
				around.FilterType = Enum.RaycastFilterType.Include
				around.FilterDescendantsInstances = { map }
				local count = #Workspace:GetPartBoundsInBox(look * C(0, 8, 0), V(16, 14, 14), around)
				if count < fewest then -- si ninguno está libre, el menos ocupado
					fewest, at, cf = count, here, look
				end
				if count == 0 then
					break
				end
			end
			local model = group(folder, "Salida" .. m.id)
			for _, x in { -4.6, 4.6 } do
				box(model, 1.6, 10, 1.6, cf * C(x, 5, 0), WOOD, SOLID)
			end
			box(model, 11.6, 1.6, 2, cf * C(0, 10.6, 0), BEAM, SOLID)
			-- Hojas: es una puerta al bosque, se distingue de las vallas de la zona.
			for i, x in { -4, 0, 4 } do
				box(model, 4, 1.6, 2.6, cf * C(x, 11.8 + (i % 2) * 0.5, 0), RGB(98, 150, 76), SOFT)
			end
			local pad = box(model, 7.6, 9, 0.6, cf * C(0, 4.6, 0), RGB(130, 200, 110), { Name = "Salida", Material = Enum.Material.Neon, Transparency = 0.55, CanCollide = false, CastShadow = false })
			pad:SetAttribute("Mina", m.id)
			prompt(pad, "Salir", "A la Pradera Pedrusca", 14)
			-- El cartel mira hacia el centro de la zona (por donde llega el jugador).
			sign(model, cf * C(0, 13.6, -0.6), 12, 2.2, "A LA PRADERA", RGB(70, 110, 60))
		end
	end
	return folder
end

------------------------------------------------------------------ CAMPAMENTO
function Bosque.camp(parent, Props, QuestNpcs)
	local camp = group(parent, "Campamento")
	local south = A(0, math.rad(180), 0)
	local function shop(make, key, action, object, cf)
		local _, counter = make(camp, cf)
		counter:SetAttribute("Shop", key)
		prompt(counter, action, object, 18)
		return counter
	end
	shop(Props.drillShop, "Drills", "Abrir tienda", "Taller de Bujía", C(plaza(-54, -66)) * south)
	shop(Props.robotShop, "Miners", "Abrir tienda", "Robots mineros", C(plaza(54, -66)) * south)
	local sellCf = CFrame.lookAt(plaza(82, 8), plaza(0, 8))
	local sell = shop(Props.sellShop, "Sell", "Vender mochila", "Don Bellota", sellCf)
	sell:SetAttribute("Bellota", true)
	-- Don Bellota detrás de su mostrador, y Bujía junto a la cantera (como en la plaza).
	QuestNpcs.build(camp, sell.CFrame * C(0, -1.9, 2.6), "Bellota")
	vault(camp, CFrame.lookAt(plaza(-82, 8), plaza(0, 8)))
	-- Bujía y Chispa se mudan al campamento (en la plaza no quedan dos iguales).
	local plazaModel = parent.Parent:FindFirstChild("Plaza")
	for _, id in { "Bujia", "Chispa" } do
		local old = plazaModel and plazaModel:FindFirstChild("Npc_" .. id)
		if old then
			old:Destroy()
		end
	end
	QuestNpcs.build(camp, CFrame.lookAt(plaza(-13, 46), plaza(-4, 62)), "Bujia")
	QuestNpcs.build(camp, CFrame.lookAt(plaza(13, 46), plaza(4, 62)), "Chispa")
	-- El Roble Abuelo: el árbol enorme que se ve desde todo el bosque (Bosque.grandOak).
	Bosque.grandOak(camp, plaza(0, 0))
	-- Faroles del campamento (dos con luz).
	for i, p in { { -22, 30 }, { 22, 30 } } do
		Props.lamp(camp, C(plaza(p[1], p[2])) * A(0, math.rad(i == 1 and 90 or -90), 0))
	end
	-- Recinto de la cantera: valla baja y cartel.
	Props.fence(camp, plaza(-64, 14), plaza(-64, 52), false)
	Props.fence(camp, plaza(-64, 12), plaza(-28, 12), true)
	sign(camp, CFrame.lookAt(plaza(-46, 10) + V(0, 6, 0), plaza(-46, 40) + V(0, 6, 0)) * south, 12, 2.6, "CANTERA", RGB(196, 120, 60))
	for _, x in { -51.5, -40.5 } do
		box(camp, 0.9, 6, 0.9, C(plaza(x, 10) + V(0, 3, 0)), BEAM, SOLID)
	end
	-- Postes con flechas hacia cada mina (con nombre y número).
	local function compass(to)
		local d = flat(to - O)
		if math.abs(d.X) > math.abs(d.Z) then
			return if d.X > 0 then "E" else "W"
		end
		return if d.Z > 0 then "S" else "N"
	end
	local arrows = {}
	for _, m in Bosque.MINES do
		table.insert(arrows, { m.id .. " " .. m.name, compass(m.mouth) })
	end
	Props.signpost(camp, plaza(20, 26), arrows) -- detrás de Chispa, que no lo tape
	-- Cajas, sacos y barriles para que se note que es un campamento minero.
	Props.crate(camp, C(plaza(12, -10)), 3.4, RGB(150, 146, 140))
	Props.crate(camp, C(plaza(15.6, -8)), 2.8)
	Props.sack(camp, C(plaza(12.4, -6)))
	Props.barrel(camp, C(plaza(-12, 8)))
	Props.barrel(camp, C(plaza(-14.8, 6.6)), RGB(96, 130, 140))
	Props.log(camp, C(plaza(-24, -20)) * A(0, math.rad(30), 0), 9)
	Props.log(camp, C(plaza(24, -22)) * A(0, math.rad(-30), 0), 9)
	-- Aparición: losa de piedra mirando a la primera roca de la cantera.
	local first = Bosque.QUARRY[1]
	local at = CFrame.lookAt(Bosque.SPAWN, V(first.X, Bosque.SPAWN.Y, first.Z)) -- mirando a la primera roca
	Props.masonry(camp, at * C(0, -0.5, 0), 13, 1, 13, 1, 3.2)
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "AparicionBosque"
	spawn.Anchored = true
	spawn.Size = V(11, 0.6, 11)
	spawn.CFrame = at * C(0, 0.5, 0)
	spawn.Color = RGB(182, 174, 160)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Neutral = true
	spawn.Duration = 0
	spawn:SetAttribute("Mira", Bosque.QUARRY[1])
	spawn.Parent = camp
	return camp
end

------------------------------------------------------------------ ÁRBOLES Y MATAS
-- ¿Sitio ocupado? Campamento, montañas, bocas, caminos, lago, campamentos de bichos y borde.
function Bosque.blocked(p, margin)
	if dist2(p, O) < 150 then
		return true
	end
	for _, c in Bosque.veins or {} do -- corros de rocas para picar (Bosque.meadow)
		if dist2(p, c.at) < 21 + margin then
			return true
		end
	end
	for _, m in Bosque.MINES do
		if dist2(p, m.peak) < m.r + 24 + margin or dist2(p, m.mouth) < (if Bosque.CAVES[m.id] then 58 else 42) then
			return true
		end
		if segDist(p, O, m.mouth) < 14 + margin then
			return true
		end
	end
	for _, g in Bosque.GATES do
		if segDist(p, O, g.at) < 12 + margin or dist2(p, g.at) < 40 then
			return true
		end
	end
	if segDist(p, O, Bosque.WILD.gate) < 12 + margin then
		return true
	end
	for _, camp in Bosque.PVE do
		if dist2(p, camp.at) < Bosque.PVE_RADIUS * 0.55 then
			return true
		end
	end
	if dist2(p, Bosque.LAKE.at) < Bosque.LAKE.r + 14 then
		return true
	end
	return math.abs(p.X - O.X) > Bosque.HALF - 70 or math.abs(p.Z - O.Z) > Bosque.HALF - 70
end

function Bosque.plants(parent, Props)
	local woods = group(parent, "Arboleda")
	local rng = Random.new(1024)
	local blocked = Bosque.blocked
	local trees, bushes, tufts = 0, 0, 0
	local groves = {}
	for _ = 1, 28 do
		table.insert(groves, O + V(rng:NextNumber(-Bosque.HALF + 90, Bosque.HALF - 90), 0, rng:NextNumber(-Bosque.HALF + 90, Bosque.HALF - 90)))
	end
	for i = 1, 1800 do
		local p = O + V(rng:NextNumber(-Bosque.HALF + 60, Bosque.HALF - 60), 0, rng:NextNumber(-Bosque.HALF + 60, Bosque.HALF - 60))
		if i % 3 ~= 0 then -- dos de cada tres, en bosquecillos: así hay claros y espesuras
			local c = groves[rng:NextInteger(1, #groves)]
			p = c + V(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * rng:NextNumber(0, 46)
		end
		if trees < 90 and not blocked(p, 6) and not fungal(p, true) then
			local kind = if rng:NextNumber() < 0.55 then "pine" else "oak"
			if Props.plant(kind, woods, p, rng, rng:NextNumber(1.1, 1.6)) then
				trees += 1
			end
		end
		if i % 60 == 0 then
			task.wait()
		end
	end
	-- Arbustos y matas con flores a los lados de los caminos (sin estorbar).
	for _ = 1, 1100 do
		local p = O + V(rng:NextNumber(-Bosque.HALF + 70, Bosque.HALF - 70), 0, rng:NextNumber(-Bosque.HALF + 70, Bosque.HALF - 70))
		if not blocked(p, 2) and not fungal(p, true) then
			if bushes < 90 and rng:NextNumber() < 0.5 then
				if Props.plant("bush", woods, p, rng) then
					bushes += 1
				end
			elseif tufts < 190 then
				local colors = { RGB(250, 220, 90), RGB(236, 120, 150), RGB(240, 240, 250) }
				if Props.plant("tuft", woods, p, rng, colors[rng:NextInteger(1, 3)]) then
					tufts += 1
				end
			end
		end
	end
	return trees, bushes, tufts
end

------------------------------------------------------------------ PRADERA PEDRUSCA (zona 1)
-- Encargo de Josemi (19-12): la Pradera es una pradera de verdad, grande y abierta, con las minas
-- dentro y rocas para picar por todo el prado. Las rocas salen en corros de 4 o 5 alrededor de un
-- peñasco: siempre hay otra al lado y se ven de lejos. Cuentan como la zona 1 (Fields[1].area).
function Bosque.findVeins()
	Bosque.veins = nil
	local rng = Random.new(3030)
	local list = {}
	local reach = Bosque.HALF - 90
	for _, want in { { zone = 1, n = 18, gap = 66 }, { zone = 2, n = 12, gap = 54 } } do
		local found = 0
		for i = 1, 9000 do
			if found >= want.n then
				break
			end
			local p = O + V(rng:NextNumber(-reach, reach), 0, rng:NextNumber(-reach, reach))
			local close = want.zone == 1 and found < 8 -- los ocho primeros, a un paseo corto del campamento
			local ok = Zonas.at(V(p.X, G, p.Z)) == want.zone and not Bosque.blocked(p, 16)
				and dist2(p, Bosque.WILD.at) > Bosque.WILD.r + 22 and (not close or dist2(p, O) < 270 or i > 3000)
				-- todas las rocas del corro caen en su zona
				and Zonas.at(V(p.X + 17, G, p.Z)) == want.zone and Zonas.at(V(p.X - 17, G, p.Z)) == want.zone
				and Zonas.at(V(p.X, G, p.Z + 17)) == want.zone and Zonas.at(V(p.X, G, p.Z - 17)) == want.zone
			for _, other in list do
				ok = ok and dist2(p, other.at) > want.gap
			end
			if ok then
				found += 1
				table.insert(list, { zone = want.zone, at = V(p.X, G, p.Z), n = rng:NextInteger(4, 5), turn = rng:NextNumber(0, math.pi * 2) })
			end
		end
	end
	Bosque.veins = list
	return list
end

-- Monta una zona abierta (1 = Pradera, 2 = Bosque de Setas): sus corros, su cueva y sus puestos.
function Bosque.openZone(parent, Props, QuestNpcs, id)
	local MapService = require(script.Parent.MapService)
	local crag = require(script.Parent.PraderaPedrusca).crag
	local Setas = require(script.Parent.SetasGigantes)
	local field = Fields[id]
	local m = group(parent, if id == 1 then "Pradera" else "BosqueDeSetas")
	m:SetAttribute("FieldId", field.id)
	local rocks = Instance.new("Folder")
	rocks.Name = "Rocks"
	rocks.Parent = m
	local rng = Random.new(3030 + id)
	local count = 0
	local function rock(at)
		local _, place = MapService.spawnRock(field, at, rocks)
		place()
		count += 1
	end
	for _, vein in Bosque.veins do
		if vein.zone ~= id then
			continue
		elseif id == 1 then
			crag(m, vein.at, rng, rng:NextNumber(3.2, 4.6), rng:NextNumber(3.5, 7), 1.6)
		else -- una seta que brilla en medio del corro, para verlo de lejos
			Setas.make(m, vein.at, rng, { h = rng:NextNumber(12, 17), r = rng:NextNumber(6.5, 8.5), glow = true, light = true })
		end
		for k = 1, vein.n do
			local a = vein.turn + (k / vein.n) * math.pi * 2
			rock(vein.at + V(math.cos(a), 0, math.sin(a)) * rng:NextNumber(12.5, 15.5))
		end
	end
	local mine = Bosque.MINES[id]
	local cf = CFrame.lookAt(mine.mouth, mine.mouth + flat(O - mine.mouth).Unit)
	for _, spot in Bosque.cave(m, mine, cf) do
		rock(spot)
	end
	-- Delante de la cueva: tablón de encargos, el personaje de la zona, puesto de VENDER y
	-- carretillas.
	local face = Props.board(m, cf * C(-25, 0, -13) * A(0, math.rad(-12), 0), 16, 10, "ENCARGOS", {})
	face:SetAttribute("Missions", field.id)
	face:AddTag("MissionBoard")
	QuestNpcs.build(m, cf * C(19, 0, -15), if id == 1 then "Azadon" else "Trufa")
	require(script.Parent.MineStalls).stall(m, cf * C(34, 0, -13) * A(0, math.rad(12), 0))
	require(script.Parent.CartService).stand(m, cf * C(-45, 0, -14) * A(0, math.rad(-16), 0))
	return count
end

-- La cueva de una mina, dentro de su montaña (Bosque.CAVES): sala de 68 x 68 con paredes de bloques, vigas,
-- faroles, cristales y raíles. cf = la boca (+Z hacia dentro). Devuelve dónde van las rocas.
function Bosque.cave(parent, mine, cf)
	local cave = Bosque.CAVES[mine.id]
	local shroom = mine.id == 2
	local field = Fields[mine.id]
	local H, X, Z0, Z1 = cave.high, cave.half, cave.z0, cave.z1
	local m = group(parent, "Cueva")
	local rng = Random.new(5149 + mine.id)
	local rockTones = if shroom then { RGB(92, 84, 112), RGB(80, 76, 100), RGB(84, 98, 100) } else { RGB(104, 96, 90), RGB(92, 85, 80), RGB(116, 107, 99) }
	local function tone()
		return rockTones[rng:NextInteger(1, 3)]
	end
	local mid = (Z0 + Z1) / 2
	-- Suelo de losas de tierra y roca, un pelo por encima del terreno.
	for x = -X - 2, X - 8, 12 do
		for z = Z0 - 2, Z1 - 8, 12 do
			box(m, 12, 2, 12, cf * C(x + 6, -0.64, z + 6), (if shroom then RGB(84, 116, 92) else RGB(122, 100, 78)):Lerp(tone(), rng:NextNumber(0.1, 0.55)), { Name = "Suelo", CanCollide = true })
		end
	end
	-- Paredes: pilares de 8 con distinto saliente, en dos alturas, para que no sea una caja lisa.
	local function pillar(at, yaw, out)
		local low = rng:NextNumber(7, 14)
		local jut = rng:NextNumber(0, 3.4)
		local base = cf * C(at.X, 0, at.Z) * A(0, yaw, 0)
		box(m, 8.2, low, 10 + jut, base * C(0, low / 2 - 0.5, out - jut / 2), tone(), SOLID)
		box(m, 8.2, H + 4 - low, 10 + jut * 0.35, base * C(0, low + (H + 4 - low) / 2 - 0.5, out - jut * 0.35 / 2), dark(tone(), 0.07), SOLID)
		if rng:NextNumber() < 0.5 then -- repisa con un canto
			box(m, rng:NextNumber(2.5, 5), 1.6, 2.4, base * C(rng:NextNumber(-1.5, 1.5), low + 0.2, out - 5 - jut * 0.6), light(tone(), 0.08), SOFT)
		end
	end
	for s = -X + 4, X - 4, 8 do
		pillar(V(X, 0, mid + s), math.rad(90), 5)
		pillar(V(-X, 0, mid + s), math.rad(-90), 5)
		pillar(V(s, 0, Z1), 0, 5)
		if math.abs(s) > 12 then
			pillar(V(s, 0, Z0), math.rad(180), 5)
		end
	end
	-- Junto al túnel: jambas y dintel.
	for _, side in { -1, 1 } do
		box(m, 7, H + 4, 10, cf * C(side * 12.4, (H + 4) / 2 - 0.5, Z0 - 5), tone(), SOLID)
	end
	box(m, 20, H - 12, 10, cf * C(0, 16 + (H - 12) / 2, Z0 - 5), tone(), SOLID)
	-- Esquinas en chaflán.
	for _, x in { -1, 1 } do
		for _, z in { Z0, Z1 } do
			box(m, 15, H + 3, 15, cf * C(x * X, H / 2, z) * A(0, math.rad(45), 0), tone(), SOLID)
			box(m, 8, rng:NextNumber(5, 9), 8, cf * C(x * (X - 8), 2.4, z + (if z == Z0 then 8 else -8)) * A(0, math.rad(20), 0), light(tone(), 0.05), SOLID)
		end
	end
	-- Bóveda de losas a distinta altura y estalactitas de cubos.
	for x = -X - 4, X - 8, 12 do
		for z = Z0 - 4, Z1 - 4, 12 do
			local edge = math.max(math.abs(x + 6), math.abs(z + 6 - mid)) / X
			local y = H - (if edge > 0.75 then 3 else 0) + rng:NextInteger(0, 2)
			box(m, 12.1, H + 5 - y, 12.1, cf * C(x + 6, (y + H + 5) / 2, z + 6), dark(tone(), 0.16), SOLID)
			if edge < 0.8 and rng:NextNumber() < 0.4 then
				for k = 0, 2 do
					local w = 2.6 - k * 0.8
					box(m, w, 1.8, w, cf * C(x + 6, y - 0.9 - k * 1.7, z + 6) * A(0, math.rad(k * 20), 0), tone(), SOFT)
				end
			end
		end
	end
	-- Dos pórticos de vigas con su farol: la única luz fuerte, para que se vean las rocas.
	for _, z in { Z0 + 12, mid, Z1 - 12 } do
		for _, x in { -18, 18 } do
			box(m, 2, H - 2, 2, cf * C(x, (H - 2) / 2, z), WOOD, SOLID)
			box(m, 2.8, 1, 2.8, cf * C(x, 0.6, z), dark(WOOD, 0.3), SOLID)
			box(m, 1.1, 6, 1.1, cf * C(x * 0.86, H - 4.6, z) * A(0, 0, math.rad(if x > 0 then 45 else -45)), BEAM, SOFT)
		end
		box(m, 40, 2, 2.2, cf * C(0, H - 2, z), BEAM, SOLID)
		box(m, 0.3, 2.6, 0.3, cf * C(0, H - 4.2, z), RGB(60, 60, 66), SOFT)
		local lamp = box(m, 1.8, 2.2, 1.8, cf * C(0, H - 6.4, z), RGB(255, 214, 120), { Material = Enum.Material.Neon, CastShadow = false })
		box(m, 2.4, 0.4, 2.4, cf * C(0, H - 5.1, z), RGB(60, 60, 66), SOFT)
		local glow = Instance.new("PointLight")
		glow.Range = 46
		glow.Brightness = 1.7
		glow.Color = if shroom then RGB(190, 255, 224) else RGB(255, 222, 170)
		glow.Shadows = false
		glow.Parent = lamp
	end
	-- Vetas en la pared: racimos con los colores de los minerales de la zona.
	local ores = { field.rocks[5].color, field.rocks[4].color, field.rocks[2].color }
	for k = 1, 12 do
		local side = if k % 2 == 0 then 1 else -1
		local at = cf * C(side * (X - 2.4), rng:NextNumber(3, 13), Z0 + 8 + k * 4.4)
		for _ = 1, 4 do
			local s = rng:NextNumber(0.8, 1.9)
			box(m, s * 1.6, s, s, at * C(0, rng:NextNumber(-1.8, 1.8), rng:NextNumber(-1.8, 1.8)) * A(0, 0, math.rad(rng:NextInteger(0, 3) * 15)), ores[k % 3 + 1], SOFT)
		end
	end
	-- Raíles hasta el centro, con su vagoneta llena.
	for _, x in { -2, 2 } do
		box(m, 0.4, 0.3, 34, cf * C(x, 0.5, Z0 + 17), RGB(80, 80, 88), SOFT)
	end
	for k = 0, 7 do
		box(m, 5.6, 0.25, 0.9, cf * C(0, 0.4, Z0 + 2 + k * 4), BEAM, SOFT)
	end
	Models.cart(m, cf * C(0, 0.3, mid - 2), field.rocks[5].color, 0)
	if shroom then -- setas que brillan al pie de las paredes
		local Setas = require(script.Parent.SetasGigantes)
		for k = 1, 14 do
			local side = if k % 2 == 0 then 1 else -1
			local spot = if k <= 10 then V(side * rng:NextNumber(X - 6, X - 4), 0.3, Z0 + 6 + k * 5.4) else V(-22 + (k - 10) * 11, 0.3, Z1 - 5)
			if k ~= 11 then -- ahí está el cofre
				Setas.make(m, (cf * C(spot)).Position, rng, { h = rng:NextNumber(3, 7), r = rng:NextNumber(1.8, 3.4), glow = true })
			end
		end
	end
	-- Cofre escondido de la zona, al fondo.
	require(script.Parent.MapThemes).chest(m, (cf * C(-24, 0.3, Z1 - 5)).Position, mine.id)
	local spots = {}
	for x = -24, 24, 12 do
		for z = Z0 + 10, Z1 - 8, 12 do
			local aisle = math.abs(x) < 6 and z < mid + 8
			local chest = x == -24 and z > Z1 - 14
			if not aisle and not chest then
				table.insert(spots, (cf * C(x + rng:NextNumber(-1.6, 1.6), 0.3, z + rng:NextNumber(-1.6, 1.6))).Position)
			end
		end
	end
	return spots
end

-- Las parcelas cuadradas antiguas de las zonas 1 y 2, en el mapa de siempre, se jubilan: sin rocas,
-- sin tablón ni personaje, y su puerta es ahora un paso a la zona de verdad (BosqueService).
function Bosque.retireOldField(root, map, id)
	local field = Fields[id]
	local old
	for _, child in map:GetChildren() do
		if child ~= root and child:IsA("Model") and child:GetAttribute("FieldId") == id then
			old = child
		end
	end
	if not old then
		return false -- ya estaba hecho en un horneado anterior
	end
	for _, d in old:GetDescendants() do
		if d.Name == "Rocks" or d.Name == "Npc_Azadon" or d.Name == "Npc_Trufa" or d.Name == "PuestoMina" then
			d:Destroy()
		elseif d:IsA("BasePart") and d:GetAttribute("Missions") then
			d:SetAttribute("Missions", nil)
			CollectionService:RemoveTag(d, "MissionBoard")
			local list = d:FindFirstChild("List")
			if list then
				list:Destroy()
			end
		elseif d:IsA("BasePart") and d:GetAttribute("Chest") then
			d:SetAttribute("Chest", nil)
			local p = d:FindFirstChildOfClass("ProximityPrompt")
			if p then
				p:Destroy()
			end
		end
	end
	old:SetAttribute("FieldId", nil)
	old:SetAttribute("Retirada", true)
	local side = if field.entry == "W" then -1 else 1
	local cf = CFrame.lookAt(field.center + V(side * 68, 0.3, 0), field.center + V(side * 90, 0.3, 0))
	local mouthAt = Bosque.MINES[id].mouth
	local pad = Models.portal(old, cf, RGB(120, 200, 90), 18, 11)
	pad.CanTouch = true
	pad:SetAttribute("Salida", CFrame.lookAt(mouthAt + flat(O - mouthAt).Unit * 14 + V(0, 3, 0), mouthAt + V(0, 3, 0)))
	CollectionService:AddTag(pad, "PasoPradera")
	sign(old, cf * C(0, 14.6, -0.8), 20, 3, if id == 1 then "A LA PRADERA PEDRUSCA" else "AL BOSQUE DE SETAS", RGB(70, 110, 60))
	return true
end

-- El Bosque de Setas (zona 2): setas gigantes por todas partes, una descomunal en la cima de Monte
-- Seta (se ve desde el campamento) y un arco de setas en el camino.
function Bosque.fungi(parent)
	local Setas = require(script.Parent.SetasGigantes)
	local rng = Random.new(7070)
	local folder = group(parent, "Setas")
	local area = Fields[2].area
	local used = {}
	local KINDS = { "cupula", "plana", "cupula", "cono", "doble" } -- muchos tipos, como pidió Josemi
	local count = 0
	local function scatter(total, tries, hMin, hMax, rMin, rMax, spread, each)
		local done = 0
		for i = 1, tries do
			if done >= total then
				break
			end
			local p = area.center + V(rng:NextNumber(-area.half.X, area.half.X), 0, rng:NextNumber(-area.half.Z, area.half.Z))
			local r = rng:NextNumber(rMin, rMax)
			local ok = not Bosque.blocked(p, if r > 5 then r * 0.3 else -8)
			for _, u in used do
				ok = ok and dist2(p, u.at) > (u.r + r) * spread
			end
			if ok then
				table.insert(used, { at = p, r = r })
				done += 1
				-- Altas si son anchas, con algo de azar.
				local h = hMin + (hMax - hMin) * math.clamp((r - rMin) / (rMax - rMin) + rng:NextNumber(-0.25, 0.25), 0, 1)
				Setas.make(folder, V(p.X, G, p.Z), rng, each(done, h, r))
			end
			if i % 100 == 0 then
				task.wait()
			end
		end
		count += done
	end
	scatter(20, 2500, 26, 46, 13, 20, 0.72, function(n, h, r)
		local kind = KINDS[n % #KINDS + 1]
		return { h = h, r = if kind == "cono" then r * 0.8 else r, kind = kind, cap = if kind == "plana" then nil else Setas.CAPS[(n % #Setas.CAPS) + 1], spores = true, glow = n % 3 == 0, light = n % 3 == 0 }
	end)
	scatter(44, 2500, 8, 17, 5.2, 9, 0.72, function(n, h, r)
		return { h = h, r = r, kind = KINDS[(n + 1) % #KINDS + 1], glow = n % 3 == 0 }
	end)
	scatter(90, 2500, 1.6, 5, 1.2, 3, 0.8, function(n, h, r)
		return { h = h, r = r, kind = if n % 5 == 0 then "cono" elseif n % 4 == 0 then "plana" else "cupula", glow = n % 2 == 0 }
	end)
	-- Luciérnagas de colores por todo el bosque (y más cerca del camino).
	local lights = 0
	for i = 1, 900 do
		if lights >= 34 then
			break
		end
		local p = area.center + V(rng:NextNumber(-area.half.X, area.half.X), 0, rng:NextNumber(-area.half.Z, area.half.Z))
		if dist2(p, Bosque.MINES[2].peak) > Bosque.MINES[2].r + 12 and fungal(p) then
			lights += 1
			Setas.fireflies(folder, V(p.X, G, p.Z), Setas.GLOW[lights % #Setas.GLOW + 1])
		end
	end
	-- La seta de la cima.
	local mt = Bosque.MINES[2]
	local crown = Setas.make(folder, V(mt.peak.X, G + mt.h - 10, mt.peak.Z), rng, { h = 44, r = 46, cap = Setas.CAPS[1], stem = 17 })
	crown.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	-- Arco del camino: una seta a cada lado y el cartel colgado entre las dos.
	local out = flat(O - mt.mouth).Unit
	local at = O - out * 166
	local cf = CFrame.lookAt(V(at.X, G, at.Z), O)
	for _, x in { -13, 13 } do
		Setas.make(folder, (cf * C(x, 0, 0)).Position, rng, { h = 17, r = 7.5, cap = Setas.CAPS[1], light = true, glow = Setas.GLOW[4] })
	end
	box(folder, 24, 1, 1, cf * C(0, 15, 0), RGB(120, 86, 58), SOFT)
	sign(folder, cf * C(0, 12.4, -0.5), 19, 3.4, "BOSQUE DE SETAS", RGB(150, 50, 60))
	sign(folder, cf * C(0, 9.8, -0.5), 15, 1.5, "Para picar aquí: potencia 3 y los encargos de la mina 1", RGB(70, 60, 80))
	return count
end

------------------------------------------------------------------ BOSQUE SALVAJE (PvE) Y TALLER DE BRAINBOTS
function Bosque.wild(parent)
	local m = group(parent, "BosqueSalvaje")
	-- El suelo de hojas lo pone Bosque.ground (soilAt); aquí, el arco y las marcas.
	local w = Bosque.WILD
	local out = flat(w.gate - O).Unit
	-- Arco de troncos con cartel.
	local cf = CFrame.lookAt(w.gate, w.gate - out) -- frente hacia el campamento
	for _, x in { -8, 8 } do
		for k = 0, 3 do
			box(m, 2.6, 3.4, 2.6, cf * C(x, 1.7 + k * 3.4, 0) * A(0, math.rad(k * 20), 0), if k % 2 == 0 then RGB(110, 80, 56) else RGB(92, 66, 46), SOLID)
		end
	end
	for k = -3, 3 do
		box(m, 2.6, 2.4, 2.8, cf * C(k * 2.6, 14.6 + (3 - math.abs(k)) * 0.4, 0), if k % 2 == 0 then RGB(110, 80, 56) else RGB(92, 66, 46), SOLID)
	end
	sign(m, cf * C(0, 19, -0.6), 18, 3, "BOSQUE SALVAJE", RGB(70, 110, 60))
	sign(m, cf * C(0, 16.6, -1.4), 14, 1.8, "¡Cuidado, bichos! Ve con tu Brainbot", RGB(150, 60, 40))
	-- Marcas de cada campamento de bichos (invisibles) y un claro de piedras alrededor.
	for _, camp in Bosque.PVE do
		local mark = box(m, 4, 1, 4, C(camp.at + V(0, 0.5, 0)), RGB(0, 0, 0), { Name = "PveCamp_" .. camp.id, Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
		mark:SetAttribute("Camp", camp.id)
		mark:SetAttribute("Radius", Bosque.PVE_RADIUS)
		CollectionService:AddTag(mark, "PveCamp")
	end
	return m
end

-- Taller de Brainbots en el campamento (BrainbotService abre su tienda con el aviso).
function Bosque.taller(parent, cf)
	local m = group(parent, "TallerBrainbots")
	local wall, roof, steel = RGB(120, 110, 100), RGB(70, 96, 130), RGB(110, 116, 128)
	box(m, 22, 1, 16, cf * C(0, 0.5, 0), dark(wall, 0.2), SOLID)
	box(m, 22, 10, 1.2, cf * C(0, 5.5, 7.4), wall, SOLID)
	for _, x in { -10.4, 10.4 } do
		box(m, 1.2, 10, 16, cf * C(x, 5.5, 0), wall, SOLID)
	end
	for k = 0, 4 do -- tejado en escalones
		box(m, 24 - k * 3, 1, 18, cf * C(0, 10.5 + k, 0), if k % 2 == 0 then roof else light(roof, 0.08), SOLID)
	end
	-- Puerta de garaje a rayas y un Brainbot de cubos de muestra.
	for k = 0, 3 do
		box(m, 9, 0.8, 0.4, cf * C(0, 8.2 + k * 0.4, -7.6), if k % 2 == 0 then RGB(240, 190, 50) else RGB(40, 40, 44), SOFT)
	end
	local bot = cf * C(-5, 1, -2)
	box(m, 3, 3.4, 2.4, bot * C(0, 3.4, 0), RGB(90, 220, 255))
	box(m, 2.4, 2, 2, bot * C(0, 6.1, 0), RGB(200, 210, 220))
	box(m, 1.8, 0.5, 0.3, bot * C(0, 6.2, -1.05), RGB(40, 230, 255), { Material = Enum.Material.Neon })
	for _, x in { -0.8, 0.8 } do
		box(m, 1, 2, 1, bot * C(x, 1, 0), steel)
		box(m, 0.9, 2.6, 0.9, bot * C(x * 2.3, 3.4, 0), steel)
	end
	box(m, 0.3, 1.4, 0.3, bot * C(0, 7.8, 0), steel)
	box(m, 0.6, 0.6, 0.6, bot * C(0, 8.7, 0), RGB(255, 90, 80), { Material = Enum.Material.Neon })
	local counter = box(m, 8, 3.4, 2.4, cf * C(4, 1.7 + 1, -4), RGB(80, 84, 96), { Name = "MostradorBrainbots", CanCollide = true })
	box(m, 8.6, 0.5, 3, cf * C(4, 4.65, -4), light(steel, 0.12), SOLID)
	prompt(counter, "Abrir taller", "Brainbots", 16)
	CollectionService:AddTag(counter, "BrainbotTaller")
	sign(m, cf * C(0, 13.6, -9.2), 16, 3, "BRAINBOTS", RGB(50, 60, 80), RGB(90, 220, 255))
	return m
end

------------------------------------------------------------------ DETALLE (cubos pequeños)
-- Encargo de Josemi (19-12): que nada se vea vacío ni plano. Todo son cubos pequeños, como los
-- taladros y los robots, pero contados: sin colisión, sin sombra y agrupados por zonas para
-- que el streaming los cargue y descargue por trozos.
local reliefOnly = RaycastParams.new()
reliefOnly.FilterType = Enum.RaycastFilterType.Include

local function groundY(x, z)
	reliefOnly.FilterDescendantsInstances = { relief }
	local hit = Workspace:Raycast(V(x, G + 300, z), V(0, -400, 0), reliefOnly)
	return hit and hit.Position.Y, hit and hit.Normal, hit and hit.Material
end

local PEBBLE = { RGB(150, 146, 138), RGB(128, 124, 118), RGB(170, 164, 152), RGB(116, 112, 108) }

-- Piedrecitas: 2 o 3 cubos de tamaños distintos, el de arriba más claro.
local function pebbles(m, pos, rng, k)
	k = k or 1
	local n = rng:NextInteger(2, 3)
	for i = 1, n do
		local sz = rng:NextNumber(0.7, 1.6) * k
		local off = V(rng:NextNumber(-1.4, 1.4), 0, rng:NextNumber(-1.4, 1.4)) * k
		local color = PEBBLE[rng:NextInteger(1, #PEBBLE)]
		box(m, sz, sz * 0.7, sz, C(pos + off + V(0, sz * 0.3, 0)) * A(0, math.rad(rng:NextInteger(0, 8) * 11), 0), if i == 1 then light(color, 0.06) else color, SOFT)
	end
end

-- Seta de bosque: pie claro, sombrero rojo con motas blancas (5 cubos).
local function mushroom(m, pos, rng)
	local h = rng:NextNumber(1, 1.8)
	local cap = if rng:NextNumber() < 0.7 then RGB(214, 64, 56) else RGB(190, 140, 90)
	box(m, 0.6, h, 0.6, C(pos + V(0, h / 2, 0)), RGB(240, 232, 214), SOFT)
	box(m, 2, 0.6, 2, C(pos + V(0, h + 0.2, 0)), cap, SOFT)
	box(m, 1.3, 0.5, 1.3, C(pos + V(0, h + 0.65, 0)), light(cap, 0.08), SOFT)
	box(m, 0.35, 0.2, 0.35, C(pos + V(0.5, h + 0.95, 0.2)), RGB(250, 246, 236), SOFT)
	box(m, 0.35, 0.2, 0.35, C(pos + V(-0.4, h + 0.95, -0.3)), RGB(250, 246, 236), SOFT)
end

-- Farolillo de camino sin luz (solo neón): marca el camino de noche sin gastar luces.
local function waypost(m, pos, color)
	box(m, 1.6, 0.5, 1.6, C(pos + V(0, 0.25, 0)), PEBBLE[2], SOFT)
	box(m, 0.7, 5, 0.7, C(pos + V(0, 2.9, 0)), BEAM, SOFT)
	box(m, 1.2, 0.3, 1.2, C(pos + V(0, 5.5, 0)), RGB(70, 70, 76), SOFT)
	box(m, 0.9, 1, 0.9, C(pos + V(0, 6.15, 0)), RGB(255, 220, 140), { Material = Enum.Material.Neon, CastShadow = false })
	box(m, 1.2, 0.3, 1.2, C(pos + V(0, 6.8, 0)), RGB(70, 70, 76), SOFT)
	-- Franja del color de la mina a la que lleva el camino.
	box(m, 0.8, 0.6, 0.8, C(pos + V(0, 4.4, 0)), color, SOFT)
end

-- Bordes de los caminos: piedras a los lados y un farolillo cada tanto.
function Bosque.paths(parent)
	local rng = Random.new(77)
	local folder = group(parent, "Caminos")
	local routes = {}
	for _, m in Bosque.MINES do
		local out = flat(O - m.mouth).Unit
		table.insert(routes, { from = O - out * 92, to = m.mouth + out * 16, width = 16, color = m.color })
	end
	for _, g in Bosque.GATES do
		local out = flat(O - g.at).Unit
		table.insert(routes, { from = O - out * 92, to = g.at + out * 14, width = 12, color = g.color })
	end
	for r, route in routes do
		local m = group(folder, "Camino" .. r)
		local dir = flat(route.to - route.from)
		local len = dir.Magnitude
		dir = dir.Unit
		local side = V(-dir.Z, 0, dir.X)
		local step = 0
		for d = 4, len - 4, 5 do
			step += 1
			for _, s in { -1, 1 } do
				local at = route.from + dir * (d + rng:NextNumber(-1.5, 1.5)) + side * s * (route.width / 2 + rng:NextNumber(0.5, 2.5))
				local y = groundY(at.X, at.Z)
				if y and rng:NextNumber() < 0.8 then
					pebbles(m, V(at.X, y, at.Z), rng, rng:NextNumber(0.8, 1.3))
				end
				if step % 10 == 5 and s == 1 then
					local post = route.from + dir * d + side * (route.width / 2 + 3)
					local py = groundY(post.X, post.Z)
					if py then
						waypost(m, V(post.X, py, post.Z), route.color)
					end
				end
			end
		end
		task.wait()
	end
	return folder
end

-- Peñascos de cubos por los claros (josemi: hierba abierta con rocas grandes y pequeñas).
function Bosque.crags(parent)
	local crag = require(script.Parent.PraderaPedrusca).crag
	local rng = Random.new(4096)
	local folder = group(parent, "Pedruscos")
	local around = OverlapParams.new()
	around.FilterType = Enum.RaycastFilterType.Include
	around.FilterDescendantsInstances = { parent }
	local done = 0
	for i = 1, 900 do
		if done >= 44 then
			break
		end
		local big = done < 16
		local r = if big then rng:NextNumber(6.5, 10) else rng:NextNumber(2.6, 4.6)
		local p = O + V(rng:NextNumber(-Bosque.HALF + 80, Bosque.HALF - 80), 0, rng:NextNumber(-Bosque.HALF + 80, Bosque.HALF - 80))
		if not Bosque.blocked(p, r + 4) then
			local y = groundY(p.X, p.Z)
			if y and y < G + 3 and #Workspace:GetPartBoundsInBox(C(p.X, y + 6, p.Z), V(r * 2 + 2, 10, r * 2 + 2), around) == 0 then
				crag(folder, V(p.X, y, p.Z), rng, r, if big then rng:NextNumber(9, 17) else rng:NextNumber(3, 6), if big then 3 else 1.6)
				done += 1
			end
		end
		if i % 60 == 0 then
			task.wait()
		end
	end
	return done
end

-- Ladera de cada montaña: peñascos y pinos sobre el terreno, y piedras sueltas al pie.
function Bosque.slopes(parent, Props)
	local rng = Random.new(512)
	local folder = group(parent, "Laderas")
	for _, mine in Bosque.MINES do
		local m = group(folder, "Ladera" .. mine.id)
		local out = flat(O - mine.mouth).Unit
		local placed = 0
		for _ = 1, 160 do
			local angle = rng:NextNumber(0, math.pi * 2)
			local r = mine.r * rng:NextNumber(0.45, 1.05)
			local x, z = mine.peak.X + math.cos(angle) * r, mine.peak.Z + math.sin(angle) * r
			local y, normal = groundY(x, z)
			local nearMouth = (flat(V(x, 0, z) - mine.mouth) - out * -10).Magnitude < 34
			if y and normal and not nearMouth and y < G + mine.h * 0.6 then
				local p = V(x, y, z)
				if mine.id == 2 and normal.Y > 0.82 and rng:NextNumber() < 0.6 then -- Monte Seta: setas en la ladera
					require(script.Parent.SetasGigantes).make(m, p, rng, { h = rng:NextNumber(5, 12), r = rng:NextNumber(3, 7) })
					placed += 1
				elseif normal.Y > 0.82 and rng:NextNumber() < 0.45 then
					if Props.plant("pine", m, p, rng, rng:NextNumber(0.9, 1.3)) then
						placed += 1
					end
				else
					Props.boulder(m, p, rng, rng:NextNumber(3, 7))
					placed += 1
				end
			end
			if placed >= 30 then
				break
			end
		end
		-- Cascajo al pie, alrededor de la boca.
		for _ = 1, 14 do
			local a = rng:NextNumber(-1.2, 1.2)
			local at = mine.mouth + (CFrame.Angles(0, a, 0) * (-out)) * rng:NextNumber(6, 22)
			local y = groundY(at.X, at.Z)
			if y then
				pebbles(m, V(at.X, y, at.Z), rng, rng:NextNumber(1, 1.8))
			end
		end
		task.wait()
	end
	return folder
end

-- Suelo del bosque: matas con flores, setas, piedrecitas, tocones y troncos caídos.
function Bosque.floor(parent, Props, blocked)
	local rng = Random.new(2048)
	local folder = group(parent, "Suelo")
	-- En cuadrados de 128 studs: cada uno es un modelo (el streaming carga trozos).
	local cells = {}
	local function cell(p)
		local key = math.floor((p.X - O.X) / 128) .. "_" .. math.floor((p.Z - O.Z) / 128)
		local m = cells[key]
		if not m then
			m = group(folder, "Trozo" .. key)
			cells[key] = m
		end
		return m
	end
	local counts = { flores = 0, setas = 0, piedras = 0, tocones = 0, troncos = 0 }
	local colors = { RGB(250, 220, 90), RGB(236, 120, 150), RGB(240, 240, 250), RGB(150, 120, 230) }
	for i = 1, 1600 do
		local p = O + V(rng:NextNumber(-Bosque.HALF + 70, Bosque.HALF - 70), 0, rng:NextNumber(-Bosque.HALF + 70, Bosque.HALF - 70))
		if not blocked(p, 1) then
			local roll = rng:NextNumber()
			local m = cell(p)
			if roll < 0.34 and counts.flores < 110 then
				if Props.plant("tuft", m, p, rng, if rng:NextNumber() < 0.7 then colors[rng:NextInteger(1, #colors)] else nil) then
					counts.flores += 1
				end
			elseif roll < 0.62 and counts.piedras < 220 then
				pebbles(m, p, rng, rng:NextNumber(0.8, 1.5))
				counts.piedras += 1
			elseif roll < 0.82 and counts.setas < 90 then
				for _ = 1, rng:NextInteger(1, 3) do
					mushroom(m, p + V(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)), rng)
				end
				counts.setas += 1
			elseif roll < 0.93 and counts.tocones < 40 then
				if Props.plant("stump", m, p, rng) then
					counts.tocones += 1
				end
			elseif counts.troncos < 26 then
				if Props.plant("log", m, p, rng) then
					counts.troncos += 1
				end
			end
		end
		if i % 100 == 0 then
			task.wait()
		end
	end
	return counts
end

-- El Roble Abuelo: tronco con raíces, ramas y una copa de cubos de 3-4 studs en capas.
function Bosque.grandOak(parent, base)
	local m = group(parent, "RobleAbuelo")
	m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- se ve desde todo el bosque
	local rng = Random.new(1931)
	local bark, barkDark = RGB(110, 80, 56), RGB(84, 60, 42)
	local leaves = { RGB(84, 140, 64), RGB(98, 156, 72), RGB(72, 124, 58), RGB(112, 168, 80), RGB(128, 176, 86) }
	-- Raíces que salen del tronco.
	for k = 0, 7 do
		local a = math.rad(k * 45 + 10)
		local dir = V(math.cos(a), 0, math.sin(a))
		for j = 0, 2 do
			local sz = 3.4 - j * 0.9
			box(m, sz, sz * 0.8, sz, C(base + dir * (5.5 + j * 2.6) + V(0, sz * 0.35, 0)), if j % 2 == 0 then bark else barkDark, SOLID)
		end
	end
	-- Tronco por anillos de cubos (cada anillo un poco girado).
	local height = 30
	for y = 0, height, 3 do
		local w = 9 - y * 0.08
		local cf = C(base + V(0, y + 1.5, 0)) * A(0, math.rad(y * 3), 0)
		box(m, w, 3.1, w, cf, if (y / 3) % 2 == 0 then bark else light(bark, 0.05), SOLID)
		box(m, w + 0.8, 1.2, w * 0.5, cf * C(0, -0.6, 0), barkDark)
	end
	-- Ramas gruesas hacia fuera, cada una con su racimo de hojas.
	local clusters = {}
	for k = 0, 5 do
		local a = math.rad(k * 60 + 25)
		local dir = V(math.cos(a), 0, math.sin(a))
		local start = base + V(0, 22 + (k % 3) * 3, 0)
		for j = 1, 4 do
			box(m, 2.6, 2.6, 2.6, C(start + dir * j * 2.6 + V(0, j * 1.4, 0)), if j % 2 == 0 then bark else barkDark)
		end
		table.insert(clusters, start + dir * 14 + V(0, 8, 0))
	end
	table.insert(clusters, base + V(0, height + 10, 0))
	table.insert(clusters, base + V(4, height + 16, -3))
	-- Copa: cada racimo es una nube de cubos de 3-4 studs; abajo más oscuros, arriba más claros.
	for _, center in clusters do
		for _ = 1, 22 do
			local off = V(rng:NextNumber(-8, 8), rng:NextNumber(-4, 5), rng:NextNumber(-8, 8))
			if off.Magnitude < 10 then
				local sz = rng:NextInteger(3, 5)
				local shade = leaves[rng:NextInteger(1, #leaves)]
				local tone = if off.Y < -1 then dark(shade, 0.12) elseif off.Y > 2.5 then light(shade, 0.08) else shade
				local part = box(m, sz, sz, sz, C(center + off), tone, SOFT)
				part:SetAttribute("Pivot", base)
				part:SetAttribute("Sway", 0.5)
				part:AddTag("Sway")
			end
		end
	end
	-- Hojas caídas y unas flores al pie.
	for _ = 1, 16 do
		local a, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(9, 16)
		box(m, 1.2, 0.2, 1.2, C(base + V(math.cos(a) * r, 0.1, math.sin(a) * r)) * A(0, a, 0), leaves[rng:NextInteger(1, #leaves)], SOFT)
	end
	return m
end

-- Más vida en el campamento: hoguera, tiendas, leña, vagoneta con mineral y macetas.
-- Prado de bienvenida al sur de la aparición: un enlosado de piedra alrededor del punto de
-- aparición, cuatro parterres y el MAPA DEL BOSQUE, un tablón con las minas dibujadas con
-- cubos de colores (arriba del tablón = lo que tienes delante al mirarlo).
local STONES = { RGB(170, 166, 158), RGB(156, 152, 146), RGB(184, 178, 168), RGB(146, 142, 136) }
local FLOWERS = { RGB(255, 214, 72), RGB(255, 120, 150), RGB(250, 250, 250), RGB(170, 120, 255), RGB(255, 150, 60) }

function Bosque.welcome(camp)
	local rng = Random.new(1225)
	local m = group(camp, "Bienvenida")
	local s = Bosque.SPAWN
	-- Enlosado de 4 x 4 con juntas, menos el centro (allí está la aparición).
	for x = -14, 14, 4 do
		for z = -14, 14, 4 do
			if math.abs(x) > 4 or math.abs(z) > 4 then
				local tone = STONES[rng:NextInteger(1, #STONES)]
				box(m, 3.7, 0.3, 3.7, C(s + V(x, 0.15, z)), tone, { Name = "Losa", CanCollide = false, CastShadow = false })
			end
		end
	end
	-- Bordillo de madera alrededor del enlosado.
	for _, side in { -1, 1 } do
		box(m, 32, 0.6, 0.8, C(s + V(0, 0.3, side * 16.4)), RGB(120, 86, 58), SOFT)
		box(m, 0.8, 0.6, 32, C(s + V(side * 16.4, 0.3, 0)), RGB(120, 86, 58), SOFT)
	end
	-- Cuatro parterres en las esquinas, con flores de cubos.
	for _, c in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		local at = s + V(c[1] * 22, 0, c[2] * 22)
		box(m, 7, 1, 7, C(at + V(0, 0.5, 0)), RGB(110, 78, 52), SOLID)
		box(m, 6, 0.3, 6, C(at + V(0, 1.1, 0)), RGB(86, 60, 40), SOFT)
		for k = 1, 7 do
			local p = at + V(rng:NextNumber(-2.4, 2.4), 1.6, rng:NextNumber(-2.4, 2.4))
			box(m, 0.3, 1, 0.3, C(p), RGB(70, 130, 60), SOFT)
			box(m, 0.9, 0.9, 0.9, C(p + V(0, 0.8, 0)) * A(0, rng:NextNumber(0, 1.5), 0), FLOWERS[rng:NextInteger(1, #FLOWERS)], SOFT)
		end
	end
	-- El mapa: una lámina dibujada (CartelController la pinta en el cliente con la imagen
	-- «mapaBosque»). Norte arriba y el tablón mira al sur: lo de arriba es lo que tienes delante.
	local at = plaza(27, 49)
	local cf = C(V(at.X, G + 6.9, at.Z)) * A(0, math.rad(180 - 20), 0)
	for _, x in { -7.8, 7.8 } do
		box(m, 1, 12.4, 1, cf * C(x, -0.7, 0.4), RGB(110, 78, 52), SOLID)
		box(m, 1.5, 0.5, 1.5, cf * C(x, 5.7, 0.4), RGB(196, 156, 104), SOFT)
	end
	box(m, 15.4, 10.6, 0.5, cf * C(0, 0, 0.4), RGB(96, 66, 44), SOLID)
	local map = box(m, 14.4, 9.6, 0.3, cf, RGB(150, 196, 104), { Name = "MapaRegion", CastShadow = false })
	map:SetAttribute("Dibujo", "mapaBosque")
	map:SetAttribute("Cara", "Front")
	map:SetAttribute("Pines", "pinMine,0.609,0.609;pinMine,0.672,0.291;pinMine,0.256,0.486;pinMine,0.398,0.211;pinCamp,0.5,0.547")
	CollectionService:AddTag(map, "CartelDibujado")
	sign(m, cf * C(0, 6.4, 0.1), 9, 1.8, "MAPA", RGB(96, 66, 44))
	return m
end

function Bosque.campDetail(camp, Props)
	local rng = Random.new(808)
	local m = group(camp, "Detalle")
	-- Hoguera con piedras, troncos y llamas de cubos (una luz cálida).
	local fire = plaza(-20, 40)
	fire = V(fire.X, G, fire.Z)
	for k = 0, 9 do
		local a = math.rad(k * 36)
		box(m, 1.4, 1, 1.4, C(fire + V(math.cos(a) * 3, 0.5, math.sin(a) * 3)) * A(0, a, 0), PEBBLE[k % 4 + 1], SOLID)
	end
	for k = 0, 2 do
		box(m, 4.6, 0.9, 0.9, C(fire + V(0, 0.7, 0)) * A(0, math.rad(k * 60), 0), RGB(96, 66, 44))
	end
	local flames = { { 1.6, 1.4, RGB(255, 140, 40) }, { 1.1, 2.4, RGB(255, 190, 60) }, { 0.6, 3.2, RGB(255, 236, 140) } }
	local core
	for _, f in flames do
		core = box(m, f[1], f[1] * 1.2, f[1], C(fire + V(0, f[2], 0)) * A(0, math.rad(45), 0), f[3], { Material = Enum.Material.Neon, CastShadow = false })
	end
	local glow = Instance.new("PointLight")
	glow.Range = 20
	glow.Brightness = 1.4
	glow.Color = RGB(255, 170, 90)
	glow.Shadows = false
	glow.Parent = core
	for k = 0, 2 do -- troncos para sentarse
		local a = math.rad(30 + k * 120)
		Props.log(m, C(fire + V(math.cos(a) * 8, 0, math.sin(a) * 8)) * A(0, -a + math.pi / 2, 0), 6)
	end
	-- Dos tiendas de lona de cubos.
	for i, spot in { { 54, 52, 200 }, { 46, 34, 160 } } do
		local at = plaza(spot[1], spot[2])
		local cf = C(V(at.X, G, at.Z)) * A(0, math.rad(spot[3]), 0)
		local cloth = if i == 1 then RGB(196, 120, 70) else RGB(90, 140, 120)
		for k = 0, 4 do
			local w = 9 - k * 1.8
			box(m, w, 1.2, 8, cf * C(0, 0.6 + k * 1.2, 0), if k % 2 == 0 then cloth else light(cloth, 0.08), SOLID)
		end
		box(m, 2.4, 3, 0.3, cf * C(0, 1.5, -4.05), dark(cloth, 0.45), SOFT)
		box(m, 0.4, 7.4, 0.4, cf * C(0, 3.7, -4.3), BEAM, SOFT)
	end
	-- Pila de leña.
	local pile = plaza(-28, -40)
	for row = 0, 2 do
		for k = 0, 3 - row do
			box(m, 1.2, 1.2, 5, C(V(pile.X + (k - (3 - row) / 2) * 1.3, G + 0.6 + row * 1.15, pile.Z)), if (k + row) % 2 == 0 then RGB(120, 86, 58) else RGB(146, 108, 72), SOLID)
		end
	end
	-- Vagoneta con mineral junto a Don Bellota.
	local cart = plaza(64, 30)
	local cf = C(V(cart.X, G, cart.Z)) * A(0, math.rad(20), 0)
	box(m, 5, 2.6, 3.4, cf * C(0, 2.1, 0), RGB(90, 92, 100), SOLID)
	box(m, 5.4, 0.4, 3.8, cf * C(0, 3.5, 0), RGB(120, 122, 130))
	for k, col in { RGB(206, 168, 74), RGB(196, 118, 78), RGB(176, 72, 255), RGB(60, 150, 255) } do
		box(m, 1.4, 1.4, 1.4, cf * C(-1.6 + (k - 1) * 1.1, 3.9 + (k % 2) * 0.3, (k % 2 - 0.5) * 1.2), col, SOFT)
	end
	for _, x in { -1.6, 1.6 } do
		for _, z in { -1.8, 1.8 } do
			box(m, 1.2, 1.2, 0.5, cf * C(x, 0.6, z), RGB(40, 40, 44), SOFT)
		end
	end
	-- Macetas, bancos y cajas repartidos por el borde de la explanada.
	for k = 0, 11 do
		local a = math.rad(k * 30 + 8)
		local at = O + V(math.cos(a) * 84, 0, math.sin(a) * 84)
		if k % 3 == 0 then
			Props.pot(m, C(at), if k % 2 == 0 then RGB(216, 150, 120) else RGB(228, 206, 150))
		elseif k % 3 == 1 then
			pebbles(m, at, rng, 1.4)
		else
			Props.crate(m, C(at) * A(0, a, 0), 2.6, RGB(150, 146, 140))
		end
	end
	Props.bench(m, CFrame.lookAt(V(fire.X + 10, G, fire.Z - 6), V(fire.X, G, fire.Z)))
	return m
end

------------------------------------------------------------------ TODO
function Bosque.build()
	local Props = require(script.Parent.MapProps)
	local QuestNpcs = require(script.Parent.QuestNpcs)
	local map = Workspace:FindFirstChild("Map")
	assert(map, "Falta Workspace.Map: hornea antes el mapa (MapService.build)")
	local old = map:FindFirstChild("Bosque")
	if old then
		old:Destroy()
	end
	-- Borra el terreno liso de versiones anteriores (solo su cuadrado).
	local size = Bosque.HALF * 2 + 300
	terrain:FillBlock(C(O.X, G + 100, O.Z), V(size, 300, size), Enum.Material.Air)
	task.wait()
	local root = Instance.new("Model")
	root.Name = "Bosque"
	root:SetAttribute("Region", 1)
	root:SetAttribute("Origin", O)
	root:SetAttribute("Half", Bosque.HALF)
	root.Parent = map
	Bosque.findVeins()
	local reliefCounts = Bosque.relief(root)
	Bosque.camp(root, Props, QuestNpcs)
	local mines = group(root, "Minas")
	for _, m in Bosque.MINES do
		mouth(mines, m)
	end
	local gates = group(root, "Tuneles")
	for _, g in Bosque.GATES do
		gate(gates, g)
	end
	exits(root, map)
	Bosque.wild(root)
	local camp = root:FindFirstChild("Campamento")
	Bosque.taller(camp, CFrame.lookAt(plaza(84, -40), plaza(0, -40)))
	-- Aparición segura del PvE: donde se aparece (al caer, vuelves al campamento con todo).
	local safe = box(camp, 6, 1, 6, C(Bosque.SPAWN + V(0, 0.5, 0)), RGB(0, 0, 0), { Name = "PveSeguro", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	safe:SetAttribute("Region", "bosque")
	CollectionService:AddTag(safe, "PveSafeSpawn")
	Bosque.campDetail(camp, Props)
	Bosque.welcome(camp)
	local mineable = Bosque.openZone(root, Props, QuestNpcs, 1) + Bosque.openZone(root, Props, QuestNpcs, 2)
	Bosque.retireOldField(root, map, 1)
	Bosque.retireOldField(root, map, 2)
	local fungi = Bosque.fungi(root)
	Bosque.crags(root) -- antes que los árboles: así cogen los claros
	local trees, bushes, tufts = Bosque.plants(root, Props)
	Bosque.paths(root)
	Bosque.slopes(root, Props)
	local floor = Bosque.floor(root, Props, Bosque.blocked)
	-- La aparición de la plaza se apaga: se aparece en el bosque.
	local plazaModel = map:FindFirstChild("Plaza")
	local old = plazaModel and plazaModel:FindFirstChildOfClass("SpawnLocation")
	if old then
		old.Enabled = false
	end
	local parts = 0
	for _, d in root:GetDescendants() do
		if d:IsA("BasePart") then
			parts += 1
		end
	end
	return string.format("Pradera y Setas: %d rocas para picar en %d corros y dos cuevas, %d setas. ", mineable, #Bosque.veins, fungi) .. string.format("Relieve: %d losas, %d de montes, %d de sierra, %d de caminos. ", reliefCounts.suelo, reliefCounts.montes, reliefCounts.sierra, reliefCounts.caminos) .. string.format("Bosque: %d piezas (%d árboles, %d arbustos, %d matas; suelo: %d flores, %d piedras, %d setas, %d tocones, %d troncos)",
		parts, trees, bushes, tufts, floor.flores, floor.piedras, floor.setas, floor.tocones, floor.troncos)
end

return Bosque
