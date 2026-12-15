-- Trazado del mundo abierto, compartido por servidor y cliente (no crea nada).
-- Terreno natural en terrazas de 4, sin caminos: solo son llanos las zonas de extracción,
-- las orillas y las guaridas (FLATS: { x, z, medio ancho, medio fondo, altura, disco? }).
-- Los biomas son celdas alrededor de los centros de World.Regions, con bordes irregulares.
local Shared = script.Parent.Parent
local World = require(Shared.Config.World)

local Layout = {}

------------------------------------------------------------------ SITIOS
-- Guarida del jefe de cada bioma (una cueva natural): x, z, medio ancho, medio fondo, altura.
Layout.LAIRS = {
	[1] = { -300, 440, 32, 30, 4 }, [2] = { -470, 370, 32, 32, 8 }, [3] = { 300, 500, 32, 30, 2 },
	[4] = { 418, 452, 32, 30, 2 }, [5] = { 440, 0, 32, 32, 10 }, [6] = { -480, -180, 32, 32, 16 },
	[7] = { -470, -470, 30, 28, 30 }, [8] = { 450, -200, 30, 28, 20 }, [9] = { -70, -480, 32, 30, 18 },
}
local S = World.SCALE
for _, c in Layout.LAIRS do
	c[1] *= S
	c[2] *= S
end

Layout.LAKE = { 0, 30 * S, 62 * 1.6 }   -- x, z, radio (agua a 0)
Layout.ISLAND = { Layout.LAKE[1] - Layout.LAKE[3] + 44, Layout.LAKE[2] + 10, 15 } -- islote con las ruinas, cerca de la orilla oeste
Layout.LAGOON = { 380 * S, 320 * S, 50 * 1.5 } -- laguna turquesa de la playa
Layout.VOLCANO = { 380 * S, -410 * S, 116 * 1.6, 92, 34 } -- x, z, radio, altura, cráter
Layout.SEA = 150                        -- la playa da al mar en los últimos studs del este

-- Sitios llanos: las zonas de extracción (las primeras de la lista, en su orden), la
-- explanada de la base de mechas, las orillas y las guaridas. Lo demás es terreno natural.
Layout.FLATS = {}
for _, e in World.EXTRACTS do
	table.insert(Layout.FLATS, { e.x, e.z, World.EXTRACT_RADIUS, World.EXTRACT_RADIUS, e.h, true })
end
table.insert(Layout.FLATS, { 0, World.Z0 + 22, 46, 26, World.MECHA_FLOOR })
table.insert(Layout.FLATS, { Layout.LAKE[1], Layout.LAKE[2], Layout.LAKE[3] + 20, 0, 2, true })
table.insert(Layout.FLATS, { Layout.LAGOON[1], Layout.LAGOON[2], Layout.LAGOON[3] + 14, 0, 2, true })
for _, c in Layout.LAIRS do
	table.insert(Layout.FLATS, { c[1], c[2], c[3], c[4], c[5] })
end

-- Río: nace en una cascada de los Picos, llena el lago y sale al sur por el pantano.
Layout.RIVER = { { -160, -530, 36 }, { -200, -400, 26 }, { -190, -260, 16 }, { -120, -120, 8 }, { -40, 10, 0 },
	{ 60, 90, 0 }, { 150, 220, 0 }, { 200, 320, 0 }, { 240, 450, 0 }, { 250, 0, 0 } }
for _, p in Layout.RIVER do
	p[1] *= S
	p[2] *= S
end
Layout.RIVER[#Layout.RIVER][2] = World.Z1 + 20
Layout.RIVER_HALF = 9

------------------------------------------------------------------ MEDIDAS
-- Distancia a una línea quebrada y altura en ese punto (igual que MapRelief.along).
function Layout.along(points, x, z)
	local best, height = math.huge, 0
	for i = 1, #points - 1 do
		local a, b = points[i], points[i + 1]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local t = math.clamp(((x - a[1]) * dx + (z - a[2]) * dz) / (dx * dx + dz * dz), 0, 1)
		local px, pz = a[1] + dx * t - x, a[2] + dz * t - z
		local d = math.sqrt(px * px + pz * pz)
		if d < best then
			best, height = d, a[3] + (b[3] - a[3]) * t
		end
	end
	return best, height
end

function Layout.flatDistance(f, x, z)
	local dx, dz = math.abs(x - f[1]), math.abs(z - f[2])
	if f[6] then
		return math.max(0, math.sqrt(dx * dx + dz * dz) - f[3])
	end
	dx, dz = math.max(0, dx - f[3]), math.max(0, dz - f[4])
	return math.sqrt(dx * dx + dz * dz)
end

-- Bioma de un punto (id de World.Regions): el centro más cercano, con bordes ondulados.
function Layout.regionAt(x, z)
	local wx = x + math.noise(x / 210, z / 210, 3.7) * 60 * S
	local wz = z + math.noise(x / 210, z / 210, 8.1) * 60 * S
	local best, bestDistance = 1, math.huge
	for _, region in World.Regions do
		local dx, dz = wx - region.center.X, wz - region.center.Z
		local d = dx * dx + dz * dz
		if d < bestDistance then
			best, bestDistance = region.id, d
		end
	end
	return best
end

-- Zona de extracción en la que está un punto (o nil). margin = studs de más alrededor.
Layout.STATION_EXTRACT = { x = World.Space.STATION.x, z = World.Space.STATION.z, h = World.Space.FLOOR, name = World.Space.STATION.name, station = true }
Layout.STATION_EXTRACT.position = Vector3.new(Layout.STATION_EXTRACT.x, World.Space.FLOOR, Layout.STATION_EXTRACT.z)

function Layout.extractAt(position, margin)
	if position.Y >= World.Sky.CLOUD_BOTTOM then
		-- en el espacio, la estación entera es zona segura
		local s = World.Space.STATION
		local reach = s.r + (margin or 4)
		if position.Y > World.Space.FLOOR - 20 and (position.X - s.x) ^ 2 + (position.Z - s.z) ^ 2 < reach * reach then
			return Layout.STATION_EXTRACT
		end
		return nil
	end
	local reach = World.EXTRACT_RADIUS + (margin or 4)
	for _, e in World.EXTRACTS do
		local dx, dz = position.X - e.x, position.Z - e.z
		if dx * dx + dz * dz < reach * reach then
			return e
		end
	end
	return nil
end

-- Taller de robots grandes (RobotYardService): ni plantas, ni rocas, ni enemigos.
local RobotSizes = require(Shared.Config.RobotSizes)
function Layout.inYard(x, z, margin)
	local y = RobotSizes.YARD
	local m = margin or 10
	return math.abs(x - y.x) < y.width / 2 + m and math.abs(z - y.z) < y.depth / 2 + m
end

-- Zona segura = cualquier zona de extracción.
function Layout.inCamp(position)
	return Layout.extractAt(position) ~= nil
end

-- Altura base del terreno: mezcla suave de la altura de los biomas de alrededor, para
-- que de uno a otro se suba poco a poco y no por un muro.
function Layout.baseHeight(x, z)
	local total, sum = 0, 0
	for _, region in World.Regions do
		local dx, dz = x - region.center.X, z - region.center.Z
		local w = 1 / (dx * dx + dz * dz + 160 * 160) ^ 2
		total += w
		sum += w * region.height
	end
	return sum / total
end

-- Haces de lanzamiento: { x, z, y (si no sale del suelo), target = { x, z, y, r, name } }.
-- Tres salen del suelo junto a zonas de extracción y suben hasta la estación orbital; en
-- la estación hay uno hacia cada planeta y, junto a cada planeta, uno de vuelta.
local Space = World.Space
local B = Space.BLOCK
Layout.STATION_TARGET = { x = Space.STATION.x, z = Space.STATION.z, y = Space.FLOOR, r = Space.STATION.r, name = Space.STATION.name }
Layout.PLANET_TARGETS = {}
for i, planet in Space.PLANETS do
	Layout.PLANET_TARGETS[i] = { x = planet.x, z = planet.z, y = planet.y + planet.r * B, r = planet.r * B, name = planet.name, planet = i }
end
Layout.UPDRAFTS = {}
do
	local station = Layout.STATION_TARGET
	for _, index in { 1, 3, 5 } do -- Prado (la llegada), Playa y Cañón
		local e = World.EXTRACTS[index]
		local dx, dz = e.x - 0, e.z - 0
		local len = math.max(math.sqrt(dx * dx + dz * dz), 1)
		-- al lado de la zona de extracción, hacia el centro del mapa
		table.insert(Layout.UPDRAFTS, { ground = true, x = math.round(e.x - dx / len * 34), z = math.round(e.z - dz / len * 34), target = station })
	end
	-- Una plataforma por planeta en el borde de la estación, en la dirección de su planeta
	-- repartidas a partes iguales para que no se pisen.
	local order = {}
	for i, planet in Layout.PLANET_TARGETS do
		table.insert(order, { i = i, a = math.atan2(planet.z - station.z, planet.x - station.x) })
	end
	table.sort(order, function(a, b)
		return a.a < b.a
	end)
	-- mismo orden que los planetas, pero repartidas a partes iguales alrededor del borde
	local first = order[1] and order[1].a or 0
	for k, o in order do
		o.a = first + (k - 1) * math.pi * 2 / #order
	end
	for _, o in order do
		local i, planet = o.i, Layout.PLANET_TARGETS[o.i]
		local edge = station.r - 8
		table.insert(Layout.UPDRAFTS, { x = math.round(station.x + math.cos(o.a) * edge), z = math.round(station.z + math.sin(o.a) * edge), y = station.y, target = planet, station = true })
		-- boya de vuelta: flota junto al planeta, del lado de la estación
		local dx, dz = planet.x - station.x, planet.z - station.z
		local len = math.sqrt(dx * dx + dz * dz)
		local back = planet.r + 14
		table.insert(Layout.UPDRAFTS, { x = math.round(planet.x - dx / len * back), z = math.round(planet.z - dz / len * back), y = planet.y - 6, target = station, buoy = i })
	end
end

-- Lo que hay bajo un punto del espacio: la estación o un planeta (o nil).
function Layout.spaceTargetAt(x, z, y)
	if y and y < World.Sky.SPACE_START then
		return nil
	end
	local s = Layout.STATION_TARGET
	if (x - s.x) ^ 2 + (z - s.z) ^ 2 < s.r * s.r then
		return s
	end
	for _, p in Layout.PLANET_TARGETS do
		if (x - p.x) ^ 2 + (z - p.z) ^ 2 < p.r * p.r and (not y or y > p.y - p.r * 2 - 30) then
			return p
		end
	end
	return nil
end

-- Capa en la que está una altura: "ground", "clouds", "sky" o "space".
function Layout.layerAt(y)
	local sky = World.Sky
	if y >= sky.SPACE_START then
		return "space"
	elseif y >= sky.CLOUD_TOP then
		return "sky"
	elseif y >= sky.CLOUD_BOTTOM then
		return "clouds"
	end
	return "ground"
end

-- Nombre del sitio para el cartel de llegada (y el bioma, si es uno).
function Layout.placeName(position)
	local layer = Layout.layerAt(position.Y)
	if layer == "space" then
		local target = Layout.spaceTargetAt(position.X, position.Z, position.Y)
		return target and target.name or "El Espacio", nil
	elseif layer == "clouds" then
		return "Mar de Nubes", nil
	elseif layer == "sky" then
		return "Cielo Abierto", nil
	end
	local extract = Layout.extractAt(position)
	if extract then
		return extract.name, nil
	end
	if position.Z < World.Z0 - 20 then
		return "Base de Mechas", nil
	end
	local region = World.Regions[Layout.regionAt(position.X, position.Z)]
	return region.name, region
end

return Layout
