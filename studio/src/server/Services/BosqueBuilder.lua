-- Región 1 (docs/regiones/PLAN.md). Encargo de Josemi (19-12): «el hub no está para picar, está para
-- ir», un solo hub, sencillo, y cada sitio en su propio mapa. Son seis mapas cerrados y lejos unos de
-- otros (Config/Mapas):
--   * El campamento (hub): el árbol gigante en medio, Bujía, Chispa, las tiendas, la Caja Fuerte y una
--     entrada pequeña a cada zona (E), todo unido por senderos.
--   * Pradera Pedrusca, Bosque de Setas, Playa de Coral y Cantera Vieja: un mapa por zona, con sus
--     montañas, tres minas (Zonas.mines), rocas al aire libre y la puerta de vuelta.
--   * El Bosque Salvaje (PvE y taller de Brainbots); se entra desde el Bosque de Setas.
-- La misma tubería construye todos: useMap(id) cambia el mapa en curso (O, HALF, MINES...).
--
-- Se hornea en modo edición y se guarda en el place, como el resto del mapa:
--   require(game.ServerScriptService.Server.Services.BosqueBuilder).build()
-- Queda en Workspace.Map.Bosque (así MapService y la guía encuentran sus mostradores). Si se
-- rehace el mapa entero con MapBuilder.build, hay que volver a llamar a esta función.
--
-- Presupuesto para móvil (PLAN §1.6): el relieve (suelo, montañas, laguna) es de cubos grandes y lo carga
-- solo quien está en ese mapa (PersistentPerPlayer, etiqueta RelieveMapa, BosqueService.keepLoaded);
-- el detalle fino va en trozos de 128 studs que el streaming carga y descarga. Luces: una por boca y
-- pocas en el campamento, todas sin sombras.
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Models = require(Shared.Models)
local Fields = require(Shared.Config.Fields)
local Zonas = require(Shared.Zonas)
local Mapas = require(Shared.Config.Mapas)

local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local box, dark, light = Models.box, Models.dark, Models.light
local SOLID = { CanCollide = true }
local SOFT = { CastShadow = false }

local Bosque = {}

-- El campamento, a ras de suelo. El suelo de todos los mapas está a Y = 4 (rejilla del terreno).
Bosque.ORIGIN = Mapas.HUB.center
local G = Bosque.ORIGIN.Y

-- Coordenadas del campamento: lo que en la plaza antigua estaba en (x, z), aquí está en
-- (x + 2000, z - 114). Las usa también navidad/Decorado.
local function plaza(x, z)
	return V(x + 2000, G, z - 114)
end
Bosque.plaza = plaza
Bosque.SPAWN = plaza(0, 120) -- aparición, mirando al norte: el gran árbol al fondo y las entradas en abanico
Bosque.CRUCE = plaza(0, 95) -- de aquí salen los senderos a las cuatro entradas
Bosque.PUERTAS = {
	{ id = 1, at = plaza(-66, 79), color = RGB(196, 120, 72) },
	{ id = 2, at = plaza(-35, 50), color = RGB(190, 70, 90) },
	{ id = 3, at = plaza(35, 50), color = RGB(60, 170, 220) },
	{ id = 4, at = plaza(66, 79), color = RGB(220, 150, 70) },
}

-- Dónde se llega en cada mapa: al sur, mirando al centro, con la puerta de vuelta a la espalda.
local ARRIVE = { zone = 140, salvaje = 140 }
-- Primeras rocas del juego (StarterQuarry): delante de la llegada a la Pradera, a los lados del camino.
Bosque.QUARRY = {}
for i, p in { { -13, -20 }, { 14, -22 }, { -22, -34 }, { 22, -36 }, { -13, -48 }, { 14, -50 } } do
	Bosque.QUARRY[i] = Fields[1].area.center + V(p[1], 0, ARRIVE.zone + p[2])
end

-- Lo propio de cada mapa. soil = suelo; lake = laguna (desde el centro); los números, cuántas cosas.
-- Pocas y bien puestas: josemi lo quiere sencillo, y cada zona no debe pasar de unas 6.000 piezas.
local STYLES = {
	hub = { half = 128, soil = "grass", trees = 20, bushes = 10, tufts = 24, floor = 0.1, crags = 0 },
	[1] = { half = 224, soil = "grass", trees = 34, bushes = 22, tufts = 50, floor = 0.45, crags = 10, veins = 8, gap = 42, hills = 5, lake = { at = V(-150, 0, 150), r = 40 } },
	[2] = { half = 224, soil = "fungal", trees = 0, bushes = 0, tufts = 30, floor = 0.3, crags = 4, veins = 7, gap = 42, hills = 0, lake = { at = V(150, 0, 150), r = 34 } },
	-- La laguna de la Playa es una bahía: entra por todo el lado oeste.
	[3] = { half = 224, soil = "beach", trees = 0, bushes = 0, tufts = 0, floor = 0, crags = 0, veins = 7, gap = 42, hills = 0, lake = { at = V(-215, 0, 60), r = 105 } },
	[4] = { half = 224, soil = "quarry", trees = 0, bushes = 0, tufts = 0, floor = 0, crags = 8, veins = 7, gap = 42, hills = 0 },
	salvaje = { half = 192, soil = "leafy", trees = 46, bushes = 18, tufts = 30, floor = 0.3, crags = 8 },
}
-- Campamentos de bichos del Bosque Salvaje (PvE, PLAN §1.4). Cada uno es una pieza con la etiqueta
-- PveCamp (Config/Pve.Camps).
Bosque.PVE = {
	{ id = "charca", at = Mapas.SALVAJE.center + V(-74, 0, 34) },
	{ id = "madriguera", at = Mapas.SALVAJE.center + V(74, 0, 26) },
	{ id = "colmena", at = Mapas.SALVAJE.center + V(-70, 0, -96) },
	{ id = "claro", at = Mapas.SALVAJE.center + V(70, 0, -102) },
}
Bosque.PVE_RADIUS = 48

-- Mapa en curso: lo leen todas las funciones de abajo.
local O, style, zone
local routeList
local function useMap(id)
	local map = Mapas.byId(id)
	style = STYLES[id]
	zone = map.zone
	O = map.center
	routeList = nil
	Bosque.MAP = id
	Bosque.HALF = style.half -- el suelo llega 32 studs más allá, hasta la sierra
	Bosque.MINES = if zone then Zonas.mines(Fields[zone]) else {}
	Bosque.LAKE = style.lake and { at = O + style.lake.at, r = style.lake.r }
	Bosque.ARRIVAL = if id == "hub" then Bosque.SPAWN else O + V(0, 0, ARRIVE[id] or ARRIVE.zone)
	Bosque.veins, Bosque.hills = {}, {}
	return map
end
Bosque.useMap = useMap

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
local FUNGAL = { RGB(112, 94, 140), RGB(96, 128, 112), RGB(126, 100, 148), RGB(84, 124, 100) } -- micelio violeta y musgo
local BEACH = { RGB(246, 220, 160), RGB(240, 212, 150), RGB(250, 226, 170) }
local QUARRY = { RGB(190, 172, 146), RGB(180, 162, 136), RGB(172, 160, 144), RGB(198, 182, 156) }
local LEAFY = { RGB(84, 128, 60), RGB(78, 120, 56), RGB(92, 136, 64) }
local DIRT = { RGB(176, 136, 90), RGB(166, 126, 84), RGB(184, 144, 96) }
local SAND = RGB(222, 204, 150)
local WATER = RGB(72, 150, 214)
local ROCKS = { RGB(140, 136, 130), RGB(126, 122, 118), RGB(152, 146, 138) }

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
local function soilAt(p)
	local lake = Bosque.LAKE
	if lake then
		local dl = dist2(p, lake.at)
		if dl < lake.r then
			return "water"
		elseif dl < lake.r + 10 then
			return "sand"
		end
	end
	return style.soil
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
					local capColor = if rel > 0.78 then light(rock, 0.14) elseif rel > 0.4 then light(rock, 0.06) elseif zone == 4 then QUARRY[(gx // 16 + gz // 16) % #QUARRY + 1] else GRASS[(gx // 16 + gz // 16) % #GRASS + 1]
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

-- Todos los montes son huecos: detrás de la boca está la cueva de su mina (Bosque.cave). "room" deja
-- libre hasta HIGH y por encima sigue la montaña.
local HIGH = 24
local function caveCut(mt)
	local base = mouthCut(mt.mouth, mt.z0 + 2)
	local cf = CFrame.lookAt(mt.mouth, mt.mouth + mt.out)
	return function(p)
		local l = cf:PointToObjectSpace(V(p.X, mt.mouth.Y, p.Z))
		if math.abs(l.X) < mt.half + 10 and l.Z > mt.z0 - 9 and l.Z < mt.z1 + 10 then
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
		elseif kind == "beach" then
			return BEACH[math.floor(hash(x, z) * #BEACH) + 1], 0
		elseif kind == "quarry" then
			return QUARRY[math.floor(hash(x, z) * #QUARRY) + 1], 0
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

local MOUNT = { RGB(196, 120, 72), RGB(120, 190, 100), RGB(80, 170, 230), RGB(200, 200, 215) } -- color de los montes de cada zona
function Bosque.mountains(parent)
	local count = 0
	for i, mt in Bosque.MINES do
		local _, n = columns(parent, "Monte" .. i, mt.peak, mt.r + 8, function(p)
			return mountainHeight(mt, p), mt.h
		end, caveCut(mt), ROCKS[1]:Lerp(MOUNT[zone], 0.12))
		count += n
		task.wait()
	end
	return count
end

-- Sierra del borde: cierra cada mapa con riscos de cubos. Dos filas de columnas de 32.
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
				local base = 38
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

-- Solo lo carga quien está en el mapa (BosqueService.keepLoaded).
local function onlyHere(model)
	model.ModelStreamingMode = Enum.ModelStreamingMode.PersistentPerPlayer
	model:SetAttribute("Mapa", Bosque.MAP)
	CollectionService:AddTag(model, "RelieveMapa")
	return model
end

-- Senderos del mapa, cada uno con sus puntos. Campamento: avenida de la aparición al árbol, corro
-- alrededor del árbol y ramales a las entradas, las tiendas y la Caja Fuerte. En las zonas: de la
-- llegada al centro y del centro a cada mina, con una curva suave.
local function routes()
	if routeList then
		return routeList
	end
	local list = {}
	routeList = list
	if Bosque.MAP == "hub" then
		table.insert(list, { points = { Bosque.SPAWN, Bosque.CRUCE, plaza(0, 34) }, width = 12 })
		local ring = {}
		for k = 0, 12 do
			local a = math.rad(90 + k * 30)
			ring[k + 1] = plaza(math.cos(a) * 34, math.sin(a) * 34)
		end
		table.insert(list, { points = ring, width = 8 })
		for _, door in Bosque.PUERTAS do
			local to = door.at + flat(Bosque.CRUCE - door.at).Unit * 8
			table.insert(list, { points = { Bosque.CRUCE, (Bosque.CRUCE + to) / 2 + V(0, 0, 5), to }, width = 8 })
		end
		for _, spot in { { { -33, 8 }, { -50, 18 }, { -66, 23 } }, { { 33, 8 }, { 50, 18 }, { 66, 23 } }, { { 22, -26 }, { 31, -36 }, { 37, -42 } }, { { -22, -26 }, { -31, -36 }, { -37, -42 } } } do
			local points = {}
			for i, p in spot do
				points[i] = plaza(p[1], p[2])
			end
			table.insert(list, { points = points, width = 8 })
		end
		return list
	end
	local color = if zone then MOUNT[zone] else RGB(150, 110, 70)
	local function bend(a, b, push, width)
		local dir = flat(b - a)
		local side = V(-dir.Z, 0, dir.X).Unit
		table.insert(list, { points = { a, (a * 2 + b) / 3 + side * push, (a + b * 2) / 3 + side * push * 0.7, b }, width = width, color = color })
	end
	bend(Bosque.ARRIVAL, O, 7, 12)
	for i, mt in Bosque.MINES do
		bend(O, mt.mouth + mt.out * 2, if i % 2 == 0 then 5 else -5, 10)
	end
	if Bosque.MAP == "salvaje" then
		for i, camp in Bosque.PVE do
			bend(O, camp.at, if i % 2 == 0 then 6 else -6, 8)
		end
	end
	return list
end

-- Distancia de un punto al sendero más cercano, contando su ancho.
local function offPath(p)
	local best = math.huge
	for _, route in routes() do
		for i = 1, #route.points - 1 do
			best = math.min(best, segDist(p, route.points[i], route.points[i + 1]) - route.width / 2)
		end
	end
	return best
end

-- Un sendero: MapProps.sendero lo dibuja; si no está, baldosas de tierra.
local function trail(parent, route)
	local Props = require(script.Parent.MapProps)
	if Props.sendero then
		Props.sendero(parent, route.points, route.width)
		return
	end
	for i = 1, #route.points - 1 do
		pathTiles(parent, route.points[i], route.points[i + 1], route.width)
	end
end

function Bosque.relief(parent)
	relief = onlyHere(group(parent, "Relieve"))
	local counts = {}
	counts.suelo = Bosque.ground(relief)
	counts.montes = Bosque.mountains(relief)
	counts.sierra = Bosque.border(relief)
	-- Los senderos no hace falta verlos de lejos: van fuera del relieve (se cargan por trozos).
	local paths = group(parent, "Senderos")
	for i, route in routes() do
		trail(group(paths, "Sendero" .. i), route)
	end
	return counts
end

------------------------------------------------------------------ BOCAS DE MINA
local WOOD = RGB(132, 94, 62)
local BEAM = RGB(96, 68, 46)

local function mouth(parent, m)
	local cf = CFrame.lookAt(m.mouth, m.mouth + m.out) -- frente (-Z) hacia el centro del mapa
	local color = MOUNT[zone]
	-- Se ve desde la llegada aunque esté lejos (40 piezas por boca).
	local model = onlyHere(group(parent, "Mina" .. m.index))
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
	local long = m.z0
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
	-- Raíles hacia dentro.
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
	-- Cartel con el nombre de la mina y la franja del color del mapa.
	local board = sign(model, cf * C(0, 20.6, -0.4), 24, 5.6, m.name, dark(color, 0.35))
	box(model, 20.6, 0.7, 0.7, cf * C(0, 18.2, -0.8), color, SOFT)
	board.Name = "CartelMina"
	-- Vagoneta con mineral del color de la mina, a un lado.
	local cart = cf * C(12.5, 0, -4)
	box(model, 4.6, 2.6, 3.2, cart * C(0, 2.1, 0), RGB(90, 92, 100), SOLID)
	box(model, 4, 0.8, 2.6, cart * C(0, 3.6, 0), color)
	for _, x in { -1.5, 1.5 } do
		box(model, 1.1, 1.1, 3.6, cart * C(x, 0.55, 0), RGB(40, 40, 44), SOFT)
	end
	-- Se entra andando. La pieza «Boca» la usa el decorado de Navidad para colgar la guirnalda.
	local door = box(model, 16, 13, 1, cf * C(0, 7.5, 1.5), RGB(0, 0, 0), { Name = "Boca", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	door:SetAttribute("Mina", m.zone)
	return model
end

------------------------------------------------------------------ PUERTAS DE VIAJE
-- Todas llevan la pieza «Viaje» (atributo Zona = id del mapa, etiqueta PuertaViaje) con su aviso
-- «Viajar»; BosqueService las conecta. Las entradas las dibuja MapProps.entrada; este arco de troncos
-- es la puerta de vuelta, y el respaldo por si aquella no estuviera.
-- Dibujo encima del nombre de cada entrada (assets/carteles): se entiende sin saber leer.
local DIBUJOS = { "minaPedrusco", "minaSeta", "zonaPlaya", "zonaCantera" }
local function arch(parent, cf, id, text, color)
	local m = group(parent, "Puerta")
	local tones = { RGB(110, 80, 56), RGB(92, 66, 46) }
	for _, x in { -6, 6 } do
		for k = 0, 3 do
			box(m, 2.4, 3, 2.4, cf * C(x, 1.5 + k * 3, 0) * A(0, math.rad(k * 20), 0), tones[k % 2 + 1], SOLID)
		end
	end
	for k = -2, 2 do
		box(m, 2.9, 2.2, 2.6, cf * C(k * 2.8, 12.8 + (2 - math.abs(k)) * 0.5, 0), tones[k % 2 + 1], SOLID)
	end
	local pad = box(m, 9.6, 11.4, 0.6, cf * C(0, 5.8, 0), color, { Name = "Viaje", Material = Enum.Material.Neon, Transparency = 0.5, CanCollide = false, CastShadow = false })
	sign(m, cf * C(0, 17, -0.6), 17, 3.2, text, color)
	if DIBUJOS[id] then
		box(m, 9, 6.2, 0.4, cf * C(0, 21.8, -0.2), tones[2])
		local board = box(m, 8.4, 5.6, 0.4, cf * C(0, 21.8, -0.5), tones[1], { Name = "Cartel" })
		board:SetAttribute("Dibujo", DIBUJOS[id])
		board:AddTag("CartelDibujado")
	end
	return pad
end

local function travelDoor(parent, at, look, id, text, color)
	local cf = CFrame.lookAt(at, V(look.X, at.Y, look.Z))
	local Props = require(script.Parent.MapProps)
	local pad = Props.entrada and id ~= "hub" and Props.entrada(parent, cf, id) or arch(parent, cf, id, text, color)
	pad:SetAttribute("Zona", id)
	pad:AddTag("PuertaViaje")
	local p = pad:FindFirstChildOfClass("ProximityPrompt") or prompt(pad, "Viajar", "", 18)
	p.ActionText, p.ObjectText = "Viajar", Mapas.byId(id).name
	return pad
end

-- Llegada a un mapa: losa, pieza «Llegada» (atributo Mapa) y, a la espalda, la puerta de vuelta.
function Bosque.arrival(parent, Props)
	local m = group(parent, "Llegada")
	local at = CFrame.lookAt(Bosque.ARRIVAL, O)
	Props.masonry(m, at * C(0, -0.5, 0), 13, 1, 13, 1, 3.2)
	local mark = box(m, 4, 1, 4, at * C(0, 3.5, 0), RGB(0, 0, 0), { Name = "Llegada", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	mark:SetAttribute("Mapa", Bosque.MAP)
	travelDoor(m, (at * C(0, 0, 26)).Position, Bosque.ARRIVAL, "hub", "VOLVER", RGB(90, 150, 230))
	return at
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

------------------------------------------------------------------ CAMPAMENTO
function Bosque.camp(parent, Props, QuestNpcs)
	local camp = group(parent, "Campamento")
	local function shop(make, key, action, object, cf)
		local _, counter = make(camp, cf)
		counter:SetAttribute("Shop", key)
		prompt(counter, action, object, 18)
		return counter
	end
	shop(Props.drillShop, "Drills", "Abrir tienda", "Taller de Bujía", CFrame.lookAt(plaza(-78, 26), plaza(0, 50)))
	shop(Props.robotShop, "Miners", "Abrir tienda", "Robots mineros", CFrame.lookAt(plaza(46, -54), plaza(6, 0)))
	local sellCf = CFrame.lookAt(plaza(78, 26), plaza(0, 50))
	local sell = shop(Props.sellShop, "Sell", "Vender mochila", "Don Bellota", sellCf)
	sell:SetAttribute("Bellota", true)
	-- Don Bellota detrás de su mostrador, y Bujía a un lado de la aparición.
	QuestNpcs.build(camp, sell.CFrame * C(0, -1.9, 2.6), "Bellota")
	vault(camp, CFrame.lookAt(plaza(-46, -54), plaza(-6, 0)))
	-- Bujía y Chispa se mudan al campamento (en la plaza no quedan dos iguales).
	local plazaModel = parent.Parent:FindFirstChild("Plaza")
	for _, id in { "Bujia", "Chispa" } do
		local old = plazaModel and plazaModel:FindFirstChild("Npc_" .. id)
		if old then
			old:Destroy()
		end
	end
	QuestNpcs.build(camp, CFrame.lookAt(plaza(-13, 104), plaza(-4, 120)), "Bujia")
	QuestNpcs.build(camp, CFrame.lookAt(plaza(13, 104), plaza(4, 120)), "Chispa")
	-- El Roble Abuelo: el árbol enorme que se ve desde todo el bosque (Bosque.grandOak).
	Bosque.grandOak(camp, plaza(0, 0))
	-- Dos faroles junto al árbol y las entradas a cada mapa. Nada más: el campamento va despejado.
	for i, p in { { -11, 42 }, { 11, 42 } } do
		Props.lamp(camp, C(plaza(p[1], p[2])) * A(0, math.rad(i % 2 == 1 and 90 or -90), 0))
	end
	for _, door in Bosque.PUERTAS do
		travelDoor(camp, door.at, Bosque.CRUCE, door.id, string.upper(Mapas.byId(door.id).name), door.color)
	end
	-- Aparición: losa de piedra mirando al árbol, con las entradas en abanico delante.
	local at = CFrame.lookAt(Bosque.SPAWN, plaza(0, 0))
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
	spawn:SetAttribute("Mira", plaza(0, 40))
	spawn.Parent = camp
	return camp
end

------------------------------------------------------------------ ÁRBOLES Y MATAS
-- ¿Sitio ocupado? Campamento o llegada, montañas, bocas, caminos, laguna, campamentos de bichos y borde.
function Bosque.blocked(p, margin)
	if math.abs(p.X - O.X) > Bosque.HALF + 16 - margin or math.abs(p.Z - O.Z) > Bosque.HALF + 16 - margin then
		return true
	end
	if Bosque.MAP == "hub" then
		return dist2(p, plaza(0, 0)) < 96 + margin or dist2(p, plaza(0, 70)) < 92 + margin
	end
	if dist2(p, Bosque.ARRIVAL) < 50 + margin or dist2(p, O) < 34 + margin then
		return true
	end
	for _, c in Bosque.veins do -- corros de rocas para picar
		if dist2(p, c.at) < 21 + margin then
			return true
		end
	end
	for _, h in Bosque.hills do -- lomas (Paisajes)
		if dist2(p, h.at) < h.r + margin then
			return true
		end
	end
	for _, m in Bosque.MINES do
		if dist2(p, m.peak) < m.r + 20 + margin or dist2(p, m.mouth) < 36 + margin then
			return true
		end
	end
	if offPath(p) < 4 + margin then
		return true
	end
	if Bosque.MAP == "salvaje" then
		for _, camp in Bosque.PVE do
			if dist2(p, camp.at) < Bosque.PVE_RADIUS * 0.55 then
				return true
			end
		end
	end
	return Bosque.LAKE ~= nil and dist2(p, Bosque.LAKE.at) < Bosque.LAKE.r + 14
end

function Bosque.plants(parent, Props)
	local woods = group(parent, "Arboleda")
	local rng = Random.new(1024)
	local blocked = Bosque.blocked
	local trees, bushes, tufts = 0, 0, 0
	local groves = {}
	for _ = 1, 28 do
		table.insert(groves, O + V(rng:NextNumber(-Bosque.HALF + 20, Bosque.HALF - 20), 0, rng:NextNumber(-Bosque.HALF + 20, Bosque.HALF - 20)))
	end
	for i = 1, 1800 do
		local p = O + V(rng:NextNumber(-Bosque.HALF, Bosque.HALF), 0, rng:NextNumber(-Bosque.HALF, Bosque.HALF))
		if i % 3 ~= 0 then -- dos de cada tres, en bosquecillos: así hay claros y espesuras
			local c = groves[rng:NextInteger(1, #groves)]
			p = c + V(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * rng:NextNumber(0, 46)
		end
		if trees < style.trees and not blocked(p, 6) then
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
		local p = O + V(rng:NextNumber(-Bosque.HALF, Bosque.HALF), 0, rng:NextNumber(-Bosque.HALF, Bosque.HALF))
		if not blocked(p, 2) then
			if bushes < style.bushes and rng:NextNumber() < 0.5 then
				if Props.plant("bush", woods, p, rng) then
					bushes += 1
				end
			elseif tufts < style.tufts then
				local colors = { RGB(250, 220, 90), RGB(236, 120, 150), RGB(240, 240, 250) }
				if Props.plant("tuft", woods, p, rng, colors[rng:NextInteger(1, 3)]) then
					tufts += 1
				end
			end
		end
	end
	return trees, bushes, tufts
end

------------------------------------------------------------------ ROCAS Y PUESTOS DE CADA ZONA
-- Las rocas al aire libre salen en corros de 4 o 5 alrededor de un peñasco, una seta, un coral o una
-- pila de piedra: siempre hay otra al lado y se ven de lejos.
function Bosque.findVeins()
	local rng = Random.new(3030 + zone)
	local reach = Bosque.HALF - 20
	local list = {}
	for _ = 1, 9000 do
		if #list >= style.veins then
			break
		end
		local p = O + V(rng:NextNumber(-reach, reach), 0, rng:NextNumber(-reach, reach))
		local ok = not Bosque.blocked(p, 14) and offPath(p) < 66 -- cerca del sendero: se ven y se llega enseguida
		for _, other in list do
			ok = ok and dist2(p, other.at) > style.gap
		end
		if ok then
			table.insert(list, { at = V(p.X, G, p.Z), n = rng:NextInteger(4, 5), turn = rng:NextNumber(0, math.pi * 2) })
		end
	end
	Bosque.veins = list
	-- Lomas: se eligen aquí para que nada más caiga encima (Bosque.blocked).
	local hills = {}
	for _ = 1, 4000 do
		if #hills >= style.hills then
			break
		end
		local p = O + V(rng:NextNumber(-reach, reach), 0, rng:NextNumber(-reach, reach))
		local r = rng:NextNumber(13, 22)
		local ok = not Bosque.blocked(p, r)
		for _, other in hills do
			ok = ok and dist2(p, other.at) > other.r + r + 10
		end
		if ok then
			table.insert(hills, { at = V(p.X, G, p.Z), r = r, steps = if r > 19 then 4 else 3, turn = rng:NextNumber(0, math.pi), kind = #hills % 2 + 1 })
		end
	end
	Bosque.hills = hills
	return list
end

local ZONES = { -- personaje y cartel del paso desde la parcela antigua
	{ npc = "Azadon", way = "A LA PRADERA PEDRUSCA" },
	{ npc = "Trufa", way = "AL BOSQUE DE SETAS" },
	{ npc = "Percebe", way = "A LA PLAYA DE CORAL" },
	{ npc = "Barreno", way = "A LA CANTERA VIEJA" },
}
-- Monta una zona: sus corros de rocas, sus minas y, en la llegada, sus puestos.
function Bosque.openZone(m, Props, QuestNpcs)
	local id = zone
	local MapService = require(script.Parent.MapService)
	local crag = require(script.Parent.PraderaPedrusca).crag
	local Setas = require(script.Parent.SetasGigantes)
	local field = Fields[id]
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
		if id == 1 then
			crag(m, vein.at, rng, rng:NextNumber(3.2, 4.6), rng:NextNumber(3.5, 7), 1.6)
		elseif id == 3 then -- un coral grande
			require(script.Parent.MapThemes).props.coral(m, vein.at, RGB(160, 110, 255), rng:NextNumber(2.6, 3.4))
		elseif id == 4 then -- una pila de piedra cortada
			for k = 0, 2 do
				box(m, 8 - k * 2, 3.4, 7 - k * 1.6, C(vein.at + V(k * 0.4, 1.7 + k * 3.4, 0)) * A(0, vein.turn + k * 0.2, 0), light(field.stone, 0.12 + k * 0.1), SOLID)
			end
		else -- una seta que brilla en medio del corro, para verlo de lejos
			Setas.make(m, vein.at, rng, { h = rng:NextNumber(12, 17), r = rng:NextNumber(6.5, 8.5), glow = true, light = true })
		end
		for k = 1, vein.n do
			local a = vein.turn + (k / vein.n) * math.pi * 2
			rock(vein.at + V(math.cos(a), 0, math.sin(a)) * rng:NextNumber(12.5, 15.5))
		end
	end
	for _, mine in Bosque.MINES do
		for _, spot in Bosque.cave(m, mine, CFrame.lookAt(mine.mouth, mine.mouth + mine.out)) do
			rock(spot)
		end
		task.wait()
	end
	-- En la llegada, a los lados y de cara a quien llega: encargos, el personaje, VENDER y carretillas.
	local at = CFrame.lookAt(Bosque.ARRIVAL, O)
	local function facing(x, z)
		local p = (at * C(x, 0, z)).Position
		return CFrame.lookAt(p, V(Bosque.ARRIVAL.X, p.Y, Bosque.ARRIVAL.Z))
	end
	local face = Props.board(m, facing(-36, -8), 16, 10, "ENCARGOS", {})
	face:SetAttribute("Missions", field.id)
	face:AddTag("MissionBoard")
	QuestNpcs.build(m, facing(-20, 2), ZONES[id].npc)
	require(script.Parent.MineStalls).stall(m, facing(32, -8))
	require(script.Parent.CartService).stand(m, facing(34, 16))
	if id == 2 then -- el Bosque Salvaje empieza aquí
		travelDoor(m, (at * C(-40, 0, 24)).Position, Bosque.ARRIVAL, "salvaje", "BOSQUE SALVAJE", RGB(84, 130, 66))
	end
	return count
end

local CAVE_STYLE = {
	{ rock = { RGB(104, 96, 90), RGB(92, 85, 80), RGB(116, 107, 99) }, floor = RGB(122, 100, 78), light = RGB(255, 222, 170) },
	{ rock = { RGB(92, 84, 112), RGB(80, 76, 100), RGB(84, 98, 100) }, floor = RGB(84, 116, 92), light = RGB(190, 255, 224) },
	{ rock = { RGB(112, 124, 132), RGB(96, 114, 126), RGB(134, 128, 116) }, floor = RGB(226, 200, 148), light = RGB(196, 240, 255) },
	{ rock = { RGB(136, 122, 110), RGB(120, 108, 98), RGB(150, 136, 122) }, floor = RGB(168, 148, 122), light = RGB(255, 226, 180) },
}
-- La cueva de una mina, dentro de su montaña: una sala (Zonas.CAVES) con paredes de bloques, vigas,
-- faroles, cristales y raíles. cf = la boca (+Z hacia dentro). Devuelve dónde van las rocas.
function Bosque.cave(parent, mine, cf)
	local look = CAVE_STYLE[mine.zone]
	local field = Fields[mine.zone]
	local H, X, Z0, Z1 = HIGH, mine.half, mine.z0, mine.z1
	local m = group(parent, "Cueva")
	local rng = Random.new(5149 + mine.zone * 10 + mine.index)
	local rockTones = look.rock
	local function tone()
		return rockTones[rng:NextInteger(1, 3)]
	end
	local mid = (Z0 + Z1) / 2
	-- Suelo de losas de tierra y roca, un pelo por encima del terreno.
	for x = -X - 2, X - 8, 12 do
		for z = Z0 - 2, Z1 - 8, 12 do
			box(m, 12, 2, 12, cf * C(x + 6, -0.64, z + 6), look.floor:Lerp(tone(), rng:NextNumber(0.1, 0.55)), { Name = "Suelo", CanCollide = true })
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
	for s = Z0 + 4, Z1 - 4, 8 do
		pillar(V(X, 0, s), math.rad(90), 5)
		pillar(V(-X, 0, s), math.rad(-90), 5)
	end
	for s = -X + 4, X - 4, 8 do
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
			local edge = math.max(math.abs(x + 6) / X, math.abs(z + 6 - mid) / (mid - Z0))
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
	local post = if X > 30 then 18 else X - 7 -- pies de los pórticos
	-- Pórticos de vigas con su farol: la única luz fuerte, para que se vean las rocas.
	for _, z in if Z1 - Z0 > 50 then { Z0 + 12, mid, Z1 - 12 } else { Z0 + 11, Z1 - 11 } do
		for _, x in { -post, post } do
			box(m, 2, H - 2, 2, cf * C(x, (H - 2) / 2, z), WOOD, SOLID)
			box(m, 2.8, 1, 2.8, cf * C(x, 0.6, z), dark(WOOD, 0.3), SOLID)
			box(m, 1.1, 6, 1.1, cf * C(x * 0.86, H - 4.6, z) * A(0, 0, math.rad(if x > 0 then 45 else -45)), BEAM, SOFT)
		end
		box(m, post * 2 + 4, 2, 2.2, cf * C(0, H - 2, z), BEAM, SOLID)
		box(m, 0.3, 2.6, 0.3, cf * C(0, H - 4.2, z), RGB(60, 60, 66), SOFT)
		local lamp = box(m, 1.8, 2.2, 1.8, cf * C(0, H - 6.4, z), RGB(255, 214, 120), { Material = Enum.Material.Neon, CastShadow = false })
		box(m, 2.4, 0.4, 2.4, cf * C(0, H - 5.1, z), RGB(60, 60, 66), SOFT)
		local glow = Instance.new("PointLight")
		glow.Range = 46
		glow.Brightness = 1.7
		glow.Color = look.light
		glow.Shadows = false
		glow.Parent = lamp
	end
	-- Vetas en la pared: racimos con los colores de los minerales de la zona.
	local ores = { field.rocks[5].color, field.rocks[4].color, field.rocks[2].color }
	for k = 1, 12 do
		local side = if k % 2 == 0 then 1 else -1
		local at = cf * C(side * (X - 2.4), rng:NextNumber(3, 13), Z0 + 8 + k * (Z1 - Z0 - 15) / 12)
		for _ = 1, 4 do
			local s = rng:NextNumber(0.8, 1.9)
			box(m, s * 1.6, s, s, at * C(0, rng:NextNumber(-1.8, 1.8), rng:NextNumber(-1.8, 1.8)) * A(0, 0, math.rad(rng:NextInteger(0, 3) * 15)), ores[k % 3 + 1], SOFT)
		end
	end
	-- Raíles hasta el centro, con su vagoneta llena.
	for _, x in { -2, 2 } do
		box(m, 0.4, 0.3, mid - Z0, cf * C(x, 0.5, (Z0 + mid) / 2), RGB(80, 80, 88), SOFT)
	end
	for k = 0, math.floor((mid - Z0) / 4) - 1 do
		box(m, 5.6, 0.25, 0.9, cf * C(0, 0.4, Z0 + 2 + k * 4), BEAM, SOFT)
	end
	Models.cart(m, cf * C(0, 0.3, mid - 2), field.rocks[5].color, 0)
	if mine.zone > 1 then -- al pie de las paredes: setas que brillan, corales o cajas, según la zona
		local Setas = require(script.Parent.SetasGigantes)
		local coral = require(script.Parent.MapThemes).props.coral
		for k = 1, 14 do
			local side = if k % 2 == 0 then 1 else -1
			local spot = if k <= 10 then V(side * rng:NextNumber(X - 6, X - 4), 0.3, Z0 + 6 + k * (Z1 - Z0 - 14) / 10) else V((-22 + (k - 10) * 11) * X / 34, 0.3, Z1 - 5)
			if k ~= 11 then -- junto al cofre
				local at = (cf * C(spot)).Position
				if mine.zone == 2 then
					Setas.make(m, at, rng, { h = rng:NextNumber(3, 7), r = rng:NextNumber(1.8, 3.4), glow = true })
				elseif mine.zone == 3 then
					coral(m, at, field.rocks[k % 4 + 1].color, rng:NextNumber(0.8, 1.5))
				elseif k % 3 == 0 then
					Models.barrel(m, at, RGB(214, 60, 50))
				elseif k % 3 == 1 then
					Models.crate(m, at, rng:NextNumber(2.6, 3.6))
				end
			end
		end
	end
	-- Cofre escondido de la zona (uno solo), al fondo de la mina más honda.
	local hidden = mine.kind == "honda"
	if hidden then
		require(script.Parent.MapThemes).chest(m, (cf * C(10 - X, 0.3, Z1 - 5)).Position, mine.zone)
	end
	local spots = {}
	for x = 10 - X, X - 10, 12 do
		for z = Z0 + 10, Z1 - 8, 12 do
			local aisle = math.abs(x) < 6 and z < mid + 8
			local chest = hidden and x == 10 - X and z > Z1 - 14
			if not aisle and not chest then
				table.insert(spots, (cf * C(x + rng:NextNumber(-1.6, 1.6), 0.3, z + rng:NextNumber(-1.6, 1.6))).Position)
			end
		end
	end
	return spots
end

-- Las parcelas cuadradas antiguas de las zonas 1 a 4, en el mapa de siempre, se jubilan: sin rocas,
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
		if d.Name == "Rocks" or d.Name == "Npc_" .. ZONES[id].npc or d.Name == "PuestoMina" then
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
	local pad = Models.portal(old, cf, RGB(120, 200, 90), 18, 11)
	pad.CanTouch = true
	pad:SetAttribute("Zona", id)
	CollectionService:AddTag(pad, "PasoPradera")
	sign(old, cf * C(0, 14.6, -0.8), 20, 3, ZONES[id].way, RGB(70, 110, 60))
	return true
end

-- Lo propio de cada zona (Paisajes) y el arco con su nombre, al salir de la llegada.
function Bosque.landscape(root)
	local Paisajes = require(script.Parent.Paisajes)
	local Setas = require(script.Parent.SetasGigantes)
	local props = require(script.Parent.MapThemes).props
	local crag = require(script.Parent.PraderaPedrusca).crag
	local ctx = {
		Bosque = Bosque, O = O, G = G, name = Fields[zone].name, blocked = Bosque.blocked, sign = sign, group = group, onlyHere = onlyHere,
		height = function(mine, p)
			return mountainHeight(mine, p)
		end,
	}
	local rng = Random.new(77)
	local at = CFrame.lookAt(Bosque.ARRIVAL, O) * C(-5, 0, -64) * A(0, math.pi, 0) -- de cara a quien llega
	if zone == 1 then
		Paisajes.arco(root, ctx, at, RGB(196, 120, 60), function(m, p)
			crag(m, p, rng, 4.4, 12, 2)
		end)
		return Paisajes.lomas(root, ctx)
	elseif zone == 2 then
		Paisajes.arco(root, ctx, at, RGB(150, 50, 60), function(m, p)
			Setas.make(m, p, rng, { h = 17, r = 7.5, cap = Setas.CAPS[1], light = true, glow = Setas.GLOW[4] })
		end)
		return Bosque.fungi(root)
	elseif zone == 3 then
		Paisajes.arco(root, ctx, at, RGB(30, 130, 170), function(m, p)
			props.palm(m, p)
			props.coral(m, p + V(0, 0, 3), RGB(160, 110, 255), 1.6)
		end)
		return Paisajes.playa(root, ctx)
	end
	Paisajes.arco(root, ctx, at, RGB(170, 96, 40), function(m, p)
		for k = 0, 3 do
			box(m, 5 - k * 0.7, 4, 5 - k * 0.7, C(p + V(0, 2 + k * 4, 0)) * A(0, k * 0.15, 0), RGB(196, 178, 158):Lerp(RGB(150, 136, 124), k % 2), SOLID)
		end
	end)
	return Paisajes.cantera(root, ctx)
end

-- El Bosque de Setas (zona 2): setas gigantes por todas partes, una descomunal en la cima del
-- monte más alto y un arco de setas en el camino.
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
			local ok = not Bosque.blocked(p, if r > 5 then r * 0.3 else -3) and (r < 10 or offPath(p) > 26) -- las gigantes no tapan las bocas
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
	scatter(16, 3000, 26, 46, 13, 20, 0.72, function(n, h, r)
		local kind = KINDS[n % #KINDS + 1]
		return { h = h, r = if kind == "cono" then r * 0.8 else r, kind = kind, cap = if kind == "plana" then nil else Setas.CAPS[(n % #Setas.CAPS) + 1], spores = true, glow = n % 3 == 0, light = n % 3 == 0 }
	end)
	scatter(34, 2500, 8, 17, 5.2, 9, 0.72, function(n, h, r)
		return { h = h, r = r, kind = KINDS[(n + 1) % #KINDS + 1], glow = n % 3 == 0 }
	end)
	scatter(50, 2500, 1.6, 5, 1.2, 3, 0.8, function(n, h, r)
		return { h = h, r = r, kind = if n % 5 == 0 then "cono" elseif n % 4 == 0 then "plana" else "cupula", glow = n % 2 == 0 }
	end)
	-- Luciérnagas de colores por todo el bosque (y más cerca del camino).
	local lights = 0
	for i = 1, 900 do
		if lights >= 40 then
			break
		end
		local p = area.center + V(rng:NextNumber(-area.half.X, area.half.X), 0, rng:NextNumber(-area.half.Z, area.half.Z))
		if not Bosque.blocked(p, -12) then
			lights += 1
			Setas.fireflies(folder, V(p.X, G, p.Z), Setas.GLOW[lights % #Setas.GLOW + 1])
		end
	end
	-- La seta de la cima.
	local mt = Bosque.MINES[1]
	local crown = Setas.make(folder, V(mt.peak.X, G + mt.h - 10, mt.peak.Z), rng, { h = 44, r = 46, cap = Setas.CAPS[1], stem = 17 })
	onlyHere(crown)
	return count
end

------------------------------------------------------------------ BOSQUE SALVAJE (PvE) Y TALLER DE BRAINBOTS
function Bosque.wild(parent)
	local m = group(parent, "BosqueSalvaje")
	local at = CFrame.lookAt(Bosque.ARRIVAL, O)
	sign(m, at * C(-6, 9, -34) * A(0, math.pi, 0), 20, 4, "¡Cuidado, bichos!", RGB(150, 60, 40))
	for _, x in { -14, 2 } do
		box(m, 1.4, 11, 1.4, at * C(x - 1, 5.5, -33.4), BEAM, SOLID)
	end
	-- Marcas de cada campamento de bichos (invisibles) y un claro de piedras alrededor.
	for _, camp in Bosque.PVE do
		local mark = box(m, 4, 1, 4, C(camp.at + V(0, 0.5, 0)), RGB(0, 0, 0), { Name = "PveCamp_" .. camp.id, Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
		mark:SetAttribute("Camp", camp.id)
		mark:SetAttribute("Radius", Bosque.PVE_RADIUS)
		CollectionService:AddTag(mark, "PveCamp")
	end
	return m
end

-- Taller de Brainbots en la llegada al Bosque Salvaje (BrainbotService abre su tienda con el aviso).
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

-- Bordes de los senderos: piedras sueltas a los lados y un farolillo cada tanto.
function Bosque.paths(parent)
	local rng = Random.new(77)
	local folder = group(parent, "Caminos")
	if Bosque.MAP == "hub" then
		return folder -- MapProps.sendero ya trae sus piedras: el hub, despejado
	end
	for r, route in routes() do
		local m = group(folder, "Camino" .. r)
		local step = 0
		for i = 1, #route.points - 1 do
			local from, to = route.points[i], route.points[i + 1]
			local dir = flat(to - from)
			local len = dir.Magnitude
			dir = dir.Unit
			local side = V(-dir.Z, 0, dir.X)
			for d = 2, len, 6 do
				step += 1
				for _, sign_ in { -1, 1 } do
					local at = from + dir * (d + rng:NextNumber(-1.5, 1.5)) + side * sign_ * (route.width / 2 + rng:NextNumber(1, 2.6))
					if rng:NextNumber() < 0.5 and offPath(at) > 0.6 then
						pebbles(m, V(at.X, G, at.Z), rng, rng:NextNumber(0.7, 1.1))
					end
				end
				if step % 9 == 5 then
					local post = from + dir * d + side * (if step % 2 == 0 then 1 else -1) * (route.width / 2 + 3)
					if offPath(post) > 2 then
						waypost(m, V(post.X, G, post.Z), route.color)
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
		if done >= style.crags then
			break
		end
		local big = done < style.crags / 3
		local r = if big then rng:NextNumber(6.5, 10) else rng:NextNumber(2.6, 4.6)
		local p = O + V(rng:NextNumber(-Bosque.HALF, Bosque.HALF), 0, rng:NextNumber(-Bosque.HALF, Bosque.HALF))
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
		local m = group(folder, "Ladera" .. mine.index)
		local out = mine.out
		local placed = 0
		for _ = 1, 160 do
			local angle = rng:NextNumber(0, math.pi * 2)
			local r = mine.r * rng:NextNumber(0.45, 1.05)
			local x, z = mine.peak.X + math.cos(angle) * r, mine.peak.Z + math.sin(angle) * r
			local y, normal = groundY(x, z)
			local nearMouth = (flat(V(x, 0, z) - mine.mouth) - out * -10).Magnitude < 34
			if y and normal and not nearMouth and y < G + mine.h * 0.6 then
				local p = V(x, y, z)
				if zone == 2 and normal.Y > 0.82 and rng:NextNumber() < 0.6 then -- Monte Seta: setas en la ladera
					require(script.Parent.SetasGigantes).make(m, p, rng, { h = rng:NextNumber(5, 12), r = rng:NextNumber(3, 7) })
					placed += 1
				elseif (zone == 1 or zone == 2) and normal.Y > 0.82 and rng:NextNumber() < 0.4 then
					if Props.plant("pine", m, p, rng, rng:NextNumber(0.9, 1.3)) then
						placed += 1
					end
				else
					Props.boulder(m, p, rng, rng:NextNumber(3, 7))
					placed += 1
				end
			end
			if placed >= 12 then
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
function Bosque.floor(parent, Props)
	local n, blocked = style.floor, Bosque.blocked
	local rng = Random.new(2048)
	local folder = group(parent, "Detalle")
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
		local p = O + V(rng:NextNumber(-Bosque.HALF, Bosque.HALF), 0, rng:NextNumber(-Bosque.HALF, Bosque.HALF))
		if not blocked(p, 1) then
			local roll = rng:NextNumber()
			local m = cell(p)
			if roll < 0.34 and counts.flores < 90 * n then
				if Props.plant("tuft", m, p, rng, if rng:NextNumber() < 0.7 then colors[rng:NextInteger(1, #colors)] else nil) then
					counts.flores += 1
				end
			elseif roll < 0.62 and counts.piedras < 120 * n then
				pebbles(m, p, rng, rng:NextNumber(0.8, 1.5))
				counts.piedras += 1
			elseif roll < 0.82 and counts.setas < 60 * n then
				for _ = 1, rng:NextInteger(1, 3) do
					mushroom(m, p + V(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2)), rng)
				end
				counts.setas += 1
			elseif roll < 0.93 and counts.tocones < 22 * n then
				if Props.plant("stump", m, p, rng) then
					counts.tocones += 1
				end
			elseif counts.troncos < 16 * n then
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
	onlyHere(m) -- se ve desde todo el campamento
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
	local size = 1324
	terrain:FillBlock(C(Bosque.ORIGIN.X, G + 100, Bosque.ORIGIN.Z), V(size, 300, size), Enum.Material.Air)
	task.wait()
	local root = Instance.new("Model")
	root.Name = "Bosque"
	root:SetAttribute("Region", 1)
	root:SetAttribute("Origin", Bosque.ORIGIN)
	root.Parent = map
	local report = {}
	local function parts(model)
		local n = 0
		for _, d in model:GetDescendants() do
			if d:IsA("BasePart") then
				n += 1
			end
		end
		return n
	end
	-- Lo común a todos los mapas: peñascos, plantas, bordes de los senderos, laderas y suelo.
	local function dress(m)
		Bosque.crags(m) -- antes que los árboles: así cogen los claros
		Bosque.plants(m, Props)
		Bosque.paths(m)
		Bosque.slopes(m, Props)
		Bosque.floor(m, Props)
	end

	-- El campamento. «Campamento» y «Relieve» cuelgan de la raíz: ahí los busca navidad/Decorado.
	useMap("hub")
	Bosque.relief(root)
	Bosque.camp(root, Props, QuestNpcs)
	dress(root)
	table.insert(report, "campamento " .. parts(root))
	task.wait()

	for id in ZONES do
		useMap(id)
		local m = group(root, "Mapa" .. id)
		Bosque.findVeins()
		Bosque.relief(m)
		local mines = group(m, "Minas")
		for _, mine in Bosque.MINES do
			mouth(mines, mine)
		end
		local mineable = Bosque.openZone(m, Props, QuestNpcs)
		Bosque.arrival(m, Props)
		Bosque.landscape(m)
		dress(m)
		Bosque.retireOldField(root, map, id)
		table.insert(report, string.format("%s %d (%d rocas, %d corros, %d lomas)", Fields[id].name, parts(m), mineable, #Bosque.veins, #Bosque.hills))
		task.wait()
	end

	useMap("salvaje")
	local wild = group(root, "MapaSalvaje")
	Bosque.relief(wild)
	local arrival = Bosque.arrival(wild, Props)
	Bosque.wild(wild)
	local shopAt = (arrival * C(36, 0, 4)).Position
	Bosque.taller(wild, CFrame.lookAt(shopAt, V(Bosque.ARRIVAL.X, shopAt.Y, Bosque.ARRIVAL.Z)))
	-- Aparición segura del PvE: si te derriban, vuelves a la llegada de este mapa con todo.
	local safe = box(wild, 6, 1, 6, C(Bosque.ARRIVAL + V(0, 0.5, 0)), RGB(0, 0, 0), { Name = "PveSeguro", Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	safe:SetAttribute("Region", "bosque")
	CollectionService:AddTag(safe, "PveSafeSpawn")
	dress(wild)
	table.insert(report, "Bosque Salvaje " .. parts(wild))

	-- Solo hay un hub: la plaza antigua se quita. Donde se aparecía queda una puerta al campamento, por si
	-- alguien llega andando desde su mina privada.
	useMap("hub")
	local plazaModel = map:FindFirstChild("Plaza")
	if plazaModel then
		plazaModel:Destroy()
	end
	travelDoor(group(root, "PlazaAntigua"), V(0, 2, 40), V(0, 2, 62), "hub", "AL CAMPAMENTO", RGB(90, 150, 230))
	return "Piezas por mapa: " .. table.concat(report, "; ") .. ". Total " .. parts(root)
end

return Bosque
