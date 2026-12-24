-- Trazado del mundo abierto, compartido por servidor y cliente (no crea nada).
-- Mismo método que la Pradera (MapNatural): sitios llanos (FLATS) y caminos (PATHS);
-- cerca de ellos el suelo es llano y al alejarse sube en escalones de 4.
--   FLATS: { x, z, medio ancho, medio fondo, altura, disco? }
--   PATHS: { media anchura, { { x, z, altura }, ... } }
-- Los biomas son celdas alrededor de los centros de World.Regions, con bordes irregulares.
local Shared = script.Parent.Parent
local World = require(Shared.Config.World)

local Layout = {}

------------------------------------------------------------------ SITIOS
-- Claros de cada bioma: A = vetas y campamento enemigo, B = guarida del jefe con su veta.
Layout.CLEARINGS = {
	[1] = { A = { -170, 330, 36, 30, 4 }, B = { -300, 440, 32, 30, 4 } },
	[2] = { A = { -430, 200, 34, 32, 8 }, B = { -470, 370, 32, 32, 8 } },
	[3] = { A = { 150, 380, 34, 30, 2 }, B = { 300, 500, 32, 30, 2 } },
	[4] = { A = { 436, 210, 34, 32, 2 }, B = { 418, 452, 32, 30, 2 } },
	[5] = { A = { 300, 80, 36, 32, 8 }, B = { 440, 0, 32, 32, 10 } },
	[6] = { A = { -360, -40, 36, 32, 14 }, B = { -480, -180, 32, 32, 16 } },
	[7] = { A = { -330, -380, 34, 32, 24 }, B = { -470, -470, 30, 28, 30 } },
	[8] = { A = { 240, -250, 34, 30, 18 }, B = { 450, -200, 30, 28, 20 } },
	[9] = { A = { 80, -300, 34, 30, 16 }, B = { -70, -440, 32, 30, 18 } },
}

local camp = World.CAMP.center
Layout.LAKE = { 0, 30, 62 }        -- x, z, radio (agua a 0)
Layout.ISLAND = { 12, 40, 15 }     -- islote con las ruinas
Layout.LAGOON = { 380, 320, 50 }   -- laguna turquesa de la playa
Layout.VOLCANO = { 380, -410, 116, 74, 22 } -- x, z, radio, altura, cráter
Layout.SEA = 96                    -- la playa da al mar en los últimos studs del este

Layout.FLATS = {
	{ camp.X, camp.Z, World.CAMP.radius, World.CAMP.radius, 4, true }, -- campamento
	{ 0, World.Z0 + 22, 46, 26, World.MECHA_FLOOR },                   -- explanada de la base de mechas
	{ Layout.LAKE[1], Layout.LAKE[2], Layout.LAKE[3] + 20, 0, 2, true }, -- orilla del lago
	{ Layout.LAGOON[1], Layout.LAGOON[2], Layout.LAGOON[3] + 14, 0, 2, true },
	{ 0, -150, 24, 0, 12, true },                                        -- cruce del norte
}
for _, region in Layout.CLEARINGS do
	for _, key in { "A", "B" } do
		local c = region[key]
		table.insert(Layout.FLATS, { c[1], c[2], c[3], c[4], c[5] })
	end
end

-- Camino principal (del campamento a la base de mechas, rodeando el lago por el oeste)
-- y ramales a los claros de cada bioma.
Layout.SPINE = { { 0, 452, 4 }, { -20, 360, 4 }, { -60, 250, 4 }, { -84, 130, 3 }, { -92, 60, 2 },
	{ -70, -60, 6 }, { 0, -150, 12 }, { 10, -260, 16 }, { -6, -380, 16 }, { 0, -470, 12 }, { 0, World.Z0 - 4, 12 } }
Layout.PATHS = {
	{ 7, Layout.SPINE },
	{ 6, { { -20, 360, 4 }, { -100, 340, 4 }, { -170, 330, 4 }, { -240, 392, 4 }, { -300, 440, 4 } } },  -- prado
	{ 6, { { -170, 330, 4 }, { -300, 280, 6 }, { -430, 200, 8 }, { -452, 290, 8 }, { -470, 370, 8 } } }, -- bosque
	{ 6, { { 50, 452, 4 }, { 104, 410, 3 }, { 150, 380, 2 }, { 230, 460, 2 }, { 300, 500, 2 } } },      -- pantano
	{ 6, { { 150, 380, 2 }, { 258, 290, 4 }, { 360, 248, 2 }, { 436, 210, 2 }, { 452, 320, 2 }, { 418, 452, 2 } } }, -- playa
	{ 6, { { 258, 290, 4 }, { 290, 170, 6 }, { 300, 80, 8 }, { 380, 40, 9 }, { 440, 0, 10 } } },       -- setas
	{ 5, { { 70, -14, 2 }, { 180, 40, 6 }, { 300, 80, 8 } } },                                          -- lago -> setas
	{ 6, { { -70, -60, 6 }, { -200, -50, 10 }, { -360, -40, 14 }, { -430, -110, 15 }, { -480, -180, 16 } } }, -- cañón
	{ 6, { { -360, -40, 14 }, { -344, -200, 18 }, { -330, -380, 24 }, { -400, -430, 27 }, { -470, -470, 30 } } }, -- picos
	{ 6, { { 10, -260, 16 }, { 130, -262, 17 }, { 240, -250, 18 }, { 350, -228, 19 }, { 450, -200, 20 } } }, -- volcán
	{ 5, { { -6, -380, 16 }, { -70, -440, 18 } } },                                                     -- cristal
}

-- Río: nace en una cascada de los Picos, llena el lago y sale al sur por el pantano.
Layout.RIVER = { { -160, -530, 36 }, { -200, -400, 26 }, { -190, -260, 16 }, { -120, -120, 8 }, { -40, 10, 0 },
	{ 60, 90, 0 }, { 150, 220, 0 }, { 200, 320, 0 }, { 240, 450, 0 }, { 250, World.Z1 + 20, 0 } }
Layout.RIVER_HALF = 7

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
	local wx = x + math.noise(x / 150, z / 150, 3.7) * 60
	local wz = z + math.noise(x / 150, z / 150, 8.1) * 60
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

function Layout.inCamp(position)
	local d = position - World.CAMP.center
	return Vector3.new(d.X, 0, d.Z).Magnitude < World.CAMP.radius + 6 and position.Y < World.Sky.CLOUD_BOTTOM
end

-- Isla del cielo bajo un punto (o nil).
function Layout.skyIslandAt(x, z, y)
	for _, island in World.SkyIslands do
		local dx, dz = x - island.x, z - island.z
		if dx * dx + dz * dz < island.r * island.r and (not y or math.abs(y - island.y) < 60) then
			return island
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
		return "El Espacio", nil
	elseif layer == "clouds" then
		return "Mar de Nubes", nil
	elseif layer == "sky" then
		local island = Layout.skyIslandAt(position.X, position.Z, position.Y)
		return island and island.name or "Cielo Abierto", nil
	end
	if Layout.inCamp(position) then
		return "Campamento", nil
	end
	if position.Z < World.Z0 - 20 then
		return "Base de Mechas", nil
	end
	local region = World.Regions[Layout.regionAt(position.X, position.Z)]
	return region.name, region
end

return Layout
