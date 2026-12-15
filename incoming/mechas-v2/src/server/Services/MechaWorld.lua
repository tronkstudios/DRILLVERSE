-- Escenario de la fase de mechas, al estilo natural de la Pradera pero a escala gigante:
-- relieve escalonado (MapRelief), cordilleras entre zonas con pasos anchos, bosque y
-- decorado enorme, la tienda de robots con sus ocho naves, la plataforma de tu mecha,
-- la de lanzamiento y los colosos de fondo. Todo a cubos, sobre rejilla.
--
-- La parcela (la pone el mapa) mide 960 x 1120 y mira hacia -Z desde Config.MOUNTAIN_ORIGIN.
-- El suelo de aquí va 1 stud por encima de esa losa (Config.GROUND_LIFT) para no solaparse.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared.Mecha.MechaConfig)
local Models = require(Shared.Mecha.MechaModels)
local Relief = require(script.Parent.MapRelief)
local Settle = require(Shared.Settle)
local CollectionService = game:GetService("CollectionService")

local box, dark, light = Models.box, Models.dark, Models.light
local function even(n)
	return math.max(2, math.floor(n / 2 + 0.5) * 2)
end
local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local NEON = { Material = Enum.Material.Neon }
local SOLID = { CanCollide = true }
local STEEL, STEEL2, HAZARD, INK = RGB(84, 90, 108), RGB(62, 66, 82), RGB(255, 205, 50), RGB(34, 34, 42)

local MechaWorld = {}

local ORIGIN = Config.MOUNTAIN_ORIGIN.Position
local LIFT = Config.GROUND_LIFT
local FLOOR = ORIGIN.Y + LIFT -- altura del suelo llano
local HALF = Config.ZONE_SIZE
local HUB = Config.HUB_DEPTH
local DEPTH = HUB + Config.ZONE_SIZE * 2
local FLAT = 204 -- media anchura llana de cada zona (el resto, hasta 240, es cordillera)

-- Coordenadas locales (lx = derecha, depth = hacia dentro) a punto del mundo.
local function at(lx, depth, y)
	return V(ORIGIN.X + lx, FLOOR + (y or 0), ORIGIN.Z - depth)
end
MechaWorld.at = at

------------------------------------------------------------------ RELIEVE
local mountainZones = {}
for _, zone in Config.Zones do
	if zone.kind == "Mountains" then
		local column = (zone.slot - 1) % 2
		local row = math.floor((zone.slot - 1) / 2)
		table.insert(mountainZones, { zone = zone, lx = (column - 0.5) * HALF, depth = HUB + (row + 0.5) * HALF })
	end
end

-- Pasos entre zonas: { media anchura, { lx, depth }, { lx, depth } }. Anchos, para mechas.
local PASSES = {
	{ 30, { 0, -4 }, { 0, 40 } },          -- entrada desde el camino del mapa
	{ 34, { -240, 140 }, { -240, 210 } },  -- base -> 101
	{ 34, { 240, 140 }, { 240, 210 } },    -- base -> 102
	{ 34, { -240, 590 }, { -240, 690 } },  -- 101 -> 103
	{ 34, { 240, 590 }, { 240, 690 } },    -- 102 -> 104
	{ 30, { -50, 400 }, { 50, 400 } },     -- 101 <-> 102
	{ 30, { -50, 880 }, { 50, 880 } },     -- 103 <-> 104
}

local function passDistance(lx, depth)
	local best = math.huge
	for _, pass in PASSES do
		local a, b = pass[2], pass[3]
		local dx, dz = b[1] - a[1], b[2] - a[2]
		local t = math.clamp(((lx - a[1]) * dx + (depth - a[2]) * dz) / (dx * dx + dz * dz), 0, 1)
		local px, pz = a[1] + dx * t - lx, a[2] + dz * t - depth
		best = math.min(best, math.sqrt(px * px + pz * pz) - pass[1])
	end
	return best
end

-- Zona de montaña más cercana a un punto local.
local function nearestZone(lx, depth)
	local best, bestDistance = mountainZones[1], math.huge
	for _, entry in mountainZones do
		local d = math.max(math.abs(lx - entry.lx), math.abs(depth - entry.depth))
		if d < bestDistance then
			best, bestDistance = entry, d
		end
	end
	return best, bestDistance
end

-- Altura, tipo de suelo y distancia a lo llano de un punto del mundo.
local function sample(x, z)
	local lx, depth = x - ORIGIN.X, ORIGIN.Z - z
	local entry, toZone = nearestZone(lx, depth)
	local id = entry.zone.id
	local inHub = depth < HUB - 10
	local near = math.max(0, toZone - FLAT)
	if inHub then
		near = 0
	end
	local pass = passDistance(lx, depth)
	near = math.min(near, math.max(0, pass))
	local wobble = math.noise(x / 37, z / 37, 3.3)

	if near == 0 then
		if inHub then
			-- Base: losas grandes de dos tonos y una pista central más clara.
			if math.abs(lx) < 30 then
				return FLOOR, "road", 0
			end
			return FLOOR, (math.floor(lx / 32) + math.floor(depth / 32)) % 2 == 0 and "stone" or "stone2", 0
		end
		if pass <= 0 then
			return FLOOR, "road", 0
		end
		-- Caminos de tierra que cruzan cada zona en cruz, y manchas de dos tonos.
		local cx, cz = math.abs(lx - entry.lx), math.abs(depth - entry.depth)
		if math.min(cx, cz) < 14 + wobble * 6 then
			return FLOOR, "road", 0
		end
		return FLOOR, math.noise(x / 90, z / 90, id) > 0.1 and "h" .. id or "g" .. id, 0
	end

	-- Cordillera: sube en escalones de 8; mucho más alta en el borde exterior de la parcela.
	local edge = math.min(lx + HALF, HALF - lx, DEPTH - depth)
	local ridge = math.clamp((near - 3) / 30, 0, 1) * (30 + 34 * (math.noise(x / 120, z / 120, 5.1) + 0.5))
	ridge += math.clamp((70 - edge) / 60, 0, 1) * math.clamp(near / 12, 0, 1) * 90
	ridge += wobble * 6 * math.clamp(near / 16, 0, 1)
	local steps = math.max(0, math.floor(ridge / 8))
	local kind = steps >= 9 and "s" .. id or steps >= 1 and "r" .. id or "g" .. id
	return FLOOR + steps * 8, kind, near
end

local grid

function MechaWorld.heightAt(x, z)
	return grid and grid:heightAt(x, z) or FLOOR
end

------------------------------------------------------------------ DECORADO
-- Pino gigante: tronco y copas escalonadas.
local function pine(parent, p, rng, tint)
	local h = rng:NextInteger(5, 9) * 4
	local w = math.floor(h / 4) * 2
	box(parent, 4, h * 0.5, 4, C(p + V(0, h * 0.25, 0)), RGB(110, 80, 58), SOLID)
	for i = 0, 2 do
		local s = w - i * (w / 4)
		box(parent, s, h * 0.2, s, C(p + V(0, h * (0.42 + i * 0.2), 0)), i % 2 == 0 and tint or dark(tint, 0.12), { CastShadow = i == 0 })
	end
end

-- Punto del suelo bajo una pieza: el escalón más bajo que pisa su huella, para que nunca
-- quede colgando sobre un desnivel del terreno.
local function settle(q, half)
	local y = math.huge
	for _, dx in { -half, 0, half } do
		for _, dz in { -half, 0, half } do
			y = math.min(y, MechaWorld.heightAt(q.X + dx, q.Z + dz))
		end
	end
	return V(q.X, y, q.Z)
end

local function boulders(parent, p, rng, color)
	for i = 1, rng:NextInteger(2, 3) do
		local s = rng:NextInteger(2, 6) * 2
		local q = settle(p + V(rng:NextInteger(-6, 6), 0, rng:NextInteger(-6, 6)), s / 2 - 0.1)
		box(parent, s, s - 2, s, C(q + V(0, (s - 2) / 2, 0)), i % 2 == 0 and color or dark(color, 0.12), SOLID)
	end
end

local function scrapPile(parent, p, rng, accent)
	local palette = { RGB(150, 96, 70), RGB(110, 116, 132), RGB(176, 130, 60), accent }
	local y = 0
	for i = 1, rng:NextInteger(3, 5) do
		local s = (7 - i) * 2
		local h = rng:NextInteger(1, 3) * 2
		box(parent, s + rng:NextInteger(0, 2) * 2, h, s, C(p + V(rng:NextInteger(-2, 2), y + h / 2, rng:NextInteger(-2, 2))), palette[rng:NextInteger(1, #palette)], SOLID)
		y += h
	end
	box(parent, 1, 10, 1, C(p + V(0, y + 5, 0)), STEEL2)
end

local function crystals(parent, p, rng, color, tip)
	for i = 1, rng:NextInteger(2, 4) do
		local w = rng:NextInteger(1, 3) * 2
		local h = rng:NextInteger(3, 9) * 4
		local q = settle(p + V(rng:NextInteger(-5, 5), 0, rng:NextInteger(-5, 5)), w / 2 - 0.1)
		box(parent, w, h, w, C(q + V(0, h / 2, 0)), i % 2 == 0 and color or light(color, 0.2), { CanCollide = true, Material = Enum.Material.Glass, Transparency = 0.15 })
		box(parent, math.max(w - 1, 1), 2, math.max(w - 1, 1), C(q + V(0, h + 1, 0)), tip, NEON)
	end
end

local function lavaVent(parent, p, rng, lava)
	local s = rng:NextInteger(3, 6) * 2
	box(parent, s + 4, 4, s + 4, C(p + V(0, 2, 0)), RGB(58, 44, 46), SOLID)
	box(parent, s, 6, s, C(p + V(0, 3, 0)), RGB(70, 52, 52), SOLID)
	box(parent, s - 2, 1, s - 2, C(p + V(0, 6.5, 0)), lava, NEON)
	-- Árbol quemado al lado.
	-- (sobre el borde de la chimenea, para que no quede colgando en los escalones del terreno)
	local q = p + V(s / 2 + 1, 4, 0)
	box(parent, 2, 18, 2, C(q + V(0, 9, 0)), RGB(48, 40, 40), SOLID)
	box(parent, 8, 2, 2, C(q + V(5, 14, 0)), RGB(48, 40, 40))
end

local function decorate(model, rng)
	local nature = Instance.new("Model")
	nature.Name = "Decorado"
	nature.Parent = model
	grid:scatter(rng, 26, function(p, kind, near, roll)
		if near < 8 or roll > 0.62 then
			return
		end
		local lx, depth = p.X - ORIGIN.X, ORIGIN.Z - p.Z
		local entry = nearestZone(lx, depth)
		local zone = entry.zone
		if depth < HUB or zone.id == 101 then
			if roll < 0.44 then
				pine(nature, p, rng, RGB(74, 128, 82))
			else
				boulders(nature, p, rng, RGB(150, 144, 136))
			end
		elseif zone.id == 102 then
			if roll < 0.4 then
				scrapPile(nature, p, rng, zone.accent)
			else
				boulders(nature, p, rng, RGB(150, 110, 84))
			end
		elseif zone.id == 103 then
			crystals(nature, p, rng, zone.accent, RGB(120, 255, 230))
		else
			if roll < 0.3 then
				lavaVent(nature, p, rng, zone.accent)
			else
				boulders(nature, p, rng, RGB(70, 54, 56))
			end
		end
	end)
end

function MechaWorld.terrain(folder)
	local model = Instance.new("Model")
	model.Name = "TerrenoMechas"
	model.Parent = folder
	local colors = table.clone(Relief.GROUND)
	colors.road = RGB(196, 176, 140)
	colors.stone, colors.stone2 = RGB(132, 138, 154), RGB(122, 128, 144)
	for _, entry in mountainZones do
		local zone = entry.zone
		colors["g" .. zone.id] = zone.ground
		colors["h" .. zone.id] = dark(zone.ground, 0.07)
		colors["r" .. zone.id] = zone.rock or dark(zone.ground, 0.32)
		colors["s" .. zone.id] = zone.peak or RGB(240, 244, 250)
	end
	grid = Relief.new({
		x0 = ORIGIN.X - HALF, x1 = ORIGIN.X + HALF, z0 = ORIGIN.Z - DEPTH, z1 = ORIGIN.Z,
		base = ORIGIN.Y, water = ORIGIN.Y, sample = sample, colors = colors,
		soil = RGB(118, 96, 78), rock = RGB(112, 108, 112),
	})
	grid:terrain(model)
	decorate(model, Random.new(77))
	return model
end

------------------------------------------------------------------ PIEZAS GRANDES
-- Torre de celosía: cuatro patas, travesaños alternos y luz arriba.
local function lattice(parent, cf, size, height, color, lamp)
	local half = size / 2 - 1
	for _, dx in { -1, 1 } do
		for _, dz in { -1, 1 } do
			box(parent, 2, height, 2, cf * C(dx * half, height / 2, dz * half), color, SOLID)
		end
	end
	for y = 8, height - 4, 12 do
		local alt = (y / 12) % 2 < 1
		box(parent, size - 4, 1, 1, cf * C(0, y, alt and half or -half), dark(color, 0.15))
		box(parent, 1, 1, size - 4, cf * C(alt and half or -half, y + 4, 0), dark(color, 0.15))
	end
	box(parent, size + 2, 2, size + 2, cf * C(0, height + 1, 0), dark(color, 0.25), SOLID)
	local top = box(parent, 4, 4, 4, cf * C(0, height + 4, 0), lamp, NEON)
	local light1 = Instance.new("PointLight")
	light1.Color = lamp
	light1.Range = 60
	light1.Parent = top
end

-- Franja de aviso amarilla y negra a ras de suelo (a lo largo de X).
local function hazardRow(parent, cf, length, depth)
	local count = math.floor(length / 4)
	for i = 0, count - 1 do
		box(parent, 4, 0.4, depth, cf * C(-length / 2 + 2 + i * 4, 0.2, 0), i % 2 == 0 and HAZARD or INK, { CastShadow = false })
	end
end

local function crate(parent, cf, size, color)
	box(parent, size, size, size, cf * C(0, size / 2, 0), color, SOLID)
	box(parent, size + 0.4, 1, size + 0.4, cf * C(0, size - 1.5, 0), dark(color, 0.3))
	box(parent, size + 0.4, 1, size + 0.4, cf * C(0, 1.5, 0), dark(color, 0.3))
end

local function barrel(parent, cf, color)
	box(parent, 3, 5, 3, cf * C(0, 2.5, 0), color, SOLID)
	box(parent, 3.4, 0.6, 3.4, cf * C(0, 4, 0), dark(color, 0.35))
	box(parent, 3.4, 0.6, 3.4, cf * C(0, 1.4, 0), dark(color, 0.35))
end

-- Puerta colosal: dos torres con bandas de luz y un dintel con cartel.
function MechaWorld.gate(parent, cf, width, height, title, color)
	local model = Instance.new("Model")
	model.Name = "PuertaColosal"
	model.Parent = parent
	local tower = math.floor(height / 6 / 2) * 2
	for _, side in { -1, 1 } do
		local x = side * (width / 2 + tower / 2)
		box(model, tower, height, tower, cf * C(x, height / 2, 0), STEEL, SOLID)
		box(model, tower + 4, 8, tower + 4, cf * C(x, 4, 0), STEEL2, SOLID)
		for band = 1, 3 do
			box(model, tower + 2, 4, tower + 2, cf * C(x, height * band / 4, 0), color, NEON)
		end
		box(model, tower + 6, 6, tower + 6, cf * C(x, height + 3, 0), STEEL2, SOLID)
		box(model, 4, 24, 4, cf * C(x, height + 18, 0), RGB(230, 70, 70))
		-- Taladro de piedra apuntando al cielo sobre cada torre.
		for i = 0, 3 do
			local w = tower - 2 - i * (tower / 5)
			box(model, w, 6, w, cf * C(x, height + 33 + i * 6, 0), i % 2 == 0 and RGB(205, 210, 220) or RGB(150, 156, 170))
		end
	end
	local beam = box(model, width + tower * 2 + 8, tower, tower - 4, cf * C(0, height - tower / 2 - 10, 0), STEEL2, SOLID)
	box(model, width, 3, tower - 2, cf * C(0, height - tower - 11.5, 0), color, NEON)
	Models.billboard(beam, title, UDim2.fromScale(width * 0.9, tower * 1.2), V(0, 0, 0), color).Parent.AlwaysOnTop = false
	return model
end

------------------------------------------------------------------ TIENDA DE ROBOTS
-- Ocho naves, una por mecha, de menor a mayor: cada mecha a tamaño real sobre su peana,
-- con su cartel (nombre, multiplicador, precio) y una consola para comprar o equipar.
-- Devuelve { [id] = { console = Part, sign = TextLabel } } y el ancho ocupado.
function MechaWorld.shop(folder, onBay)
	onBay = onBay or function() end -- en la vista previa no hay a quién avisar
	-- Tienda de mechas como la de taladros: un mostrador que abre el menú de la tienda.
	-- Sin mechas expuestos.
	local model = Instance.new("Model")
	model.Name = "TiendaDeMechas"
	model.Parent = folder
	local cf = C(at(-118, 110)) * A(0, math.pi, 0) -- mira hacia la pista
	box(model, 36, 1, 22, cf * C(0, 0.5, 0), RGB(104, 108, 124), SOLID)
	hazardRow(model, cf * C(0, 1, -10), 36, 2)
	box(model, 40, 20, 2, cf * C(0, 10, 12), STEEL2, SOLID) -- pared del fondo
	for _, side in { -1, 1 } do
		box(model, 2, 20, 22, cf * C(side * 19, 10, 0), STEEL, SOLID)
		box(model, 1, 16, 1, cf * C(side * 17.5, 9, -10.5), HAZARD, NEON)
	end
	box(model, 44, 2, 28, cf * C(0, 21, -1), STEEL2, SOLID) -- techo
	-- Mostrador.
	local counter = box(model, 26, 4, 4, cf * C(0, 3, -4), RGB(70, 75, 90), SOLID)
	box(model, 26, 1, 5, cf * C(0, 5.5, -4), STEEL, SOLID)
	box(model, 24, 1, 0.5, cf * C(0, 3, -6.25), HAZARD, NEON)
	crate(model, cf * C(12, 1, 7), 6, RGB(176, 130, 76))
	barrel(model, cf * C(-13, 1, 8), RGB(230, 70, 70))
	-- Rótulo encima del techo.
	local board = box(model, 36, 7, 2, cf * C(0, 25.5, -10), INK, SOLID)
	box(model, 38, 1, 3, cf * C(0, 29.5, -10), HAZARD, NEON)
	local title = Models.billboard(board, "TIENDA DE MECHAS", UDim2.fromScale(34, 6), V(0, 0, 0), HAZARD)
	title.Parent.AlwaysOnTop = false
	title.Parent.MaxDistance = 700
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Tienda de mechas"
	prompt.ActionText = "Abrir tienda"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter
	prompt.Triggered:Connect(function(player)
		onBay(player, nil)
	end)
	return { counter = counter, prompt = prompt }
end

-- MERCADO DE MECHAS: alrededor del mostrador de la tienda. Talleres abiertos, piezas sueltas,
-- grúa, cajas y mecánicos trabajando. Ningún mecha expuesto. Todo apoyado, sin solapes.
-- blk(sx, sy, sz, lx, depth, y): y es la base sobre el suelo llano.
local function marketDecor(model, blk, sign, npc, lamp)
	local WALL, WALL2, ROOF = RGB(92, 98, 118), RGB(72, 78, 96), RGB(58, 62, 78)
	local ORANGE, TEAL, RED = RGB(240, 130, 35), RGB(60, 200, 210), RGB(220, 70, 70)
	local WOOD, WOOD2 = RGB(176, 130, 76), RGB(150, 108, 62)
	local METAL, METAL2 = RGB(150, 156, 170), RGB(110, 116, 130)

	-- Taller abierto por delante (hacia la entrada): suelo, fondo, laterales, techo y rótulo.
	local function garage(lx, d, w, deep, h, accent, title)
		blk(w, 1, deep, lx, d, 0, RGB(104, 108, 124), SOLID)
		blk(w, h, 2, lx, d + deep / 2 - 1, 1, WALL, SOLID)
		for _, side in { -1, 1 } do
			blk(2, h, deep - 2, lx + side * (w / 2 - 1), d - 1, 1, WALL2, SOLID)
		end
		blk(w + 2, 2, deep + 2, lx, d, 1 + h, ROOF, SOLID)
		blk(w + 2, 1, 2, lx, d - deep / 2 - 1, 3 + h, accent, NEON) -- borde de luz del tejado
		local board = blk(w - 8, 7, 2, lx, d - deep / 2 + 4, 3 + h, INK, SOLID)
		blk(w - 6, 1, 2, lx, d - deep / 2 + 4, 10 + h, accent, NEON)
		sign(board, title, w - 10, 6, accent)
		-- Franja de aviso en el borde del suelo.
		for i = 0, math.floor((w - 4) / 4) - 1 do
			blk(4, 0.4, 2, lx - w / 2 + 4 + i * 4, d - deep / 2 + 1, 1, i % 2 == 0 and HAZARD or INK)
		end
	end

	local function crates(lx, d, color, tall, y)
		y = y or 0
		blk(6, 6, 6, lx, d, y, color, SOLID)
		blk(6.4, 0.6, 6.4, lx, d, y + 6, dark(color, 0.3))
		if tall then
			blk(5, 5, 5, lx, d, y + 6.6, light(color, 0.08), SOLID)
		end
	end

	local function drum(lx, d, color)
		blk(3, 5, 3, lx, d, 0, color, SOLID)
		blk(2.2, 0.4, 2.2, lx, d, 5, dark(color, 0.35))
	end

	-- Broca de taladro gigante tumbada (pieza de recambio), de lx hacia +lx.
	local function drillBit(lx, d, y, color)
		blk(10, 10, 10, lx, d, y, METAL2, SOLID)
		blk(6, 8, 8, lx + 8, d, y, color, SOLID)
		blk(6, 6, 6, lx + 14, d, y, light(color, 0.1), SOLID)
		blk(5, 4, 4, lx + 19.5, d, y, color, SOLID)
		blk(3, 2, 2, lx + 23.5, d, y, light(color, 0.2), SOLID)
	end

	-- Mano de mecha suelta: palma y dedos, en el suelo.
	local function hand(lx, d, y, color)
		blk(12, 5, 10, lx, d, y, color, SOLID)
		for i = -1, 1 do
			blk(3, 3, 6, lx + i * 4, d - 8, y, dark(color, 0.15), SOLID)
		end
		blk(4, 3, 4, lx + 8, d, y, dark(color, 0.15), SOLID) -- pulgar
		blk(6, 2, 6, lx, d, y + 5, METAL2) -- muñeca
	end

	-- Motor: bloque con cilindros encima.
	local function engine(lx, d, y)
		blk(12, 6, 8, lx, d, y, RGB(70, 74, 88), SOLID)
		for i = -1, 1 do
			blk(3, 4, 3, lx + i * 4, d, y + 6, METAL)
		end
		blk(12, 1, 2, lx, d - 3, y + 6, ORANGE) -- tubo de escape
	end

	-- Rueda dentada tumbada.
	local function gear(lx, d, color, y)
		y = y or 0
		blk(12, 2, 12, lx, d, y, color, SOLID)
		for _, o in { { 7, 0 }, { -7, 0 }, { 0, 7 }, { 0, -7 } } do
			blk(o[1] ~= 0 and 2 or 4, 2, o[1] ~= 0 and 4 or 2, lx + o[1], d + o[2], y, color, SOLID)
		end
		blk(4, 2, 4, lx, d, y + 2, dark(color, 0.3))
	end

	-- Palé con placas de blindaje apiladas (a la venta).
	local function platePallet(lx, d, color, y)
		y = y or 0
		blk(10, 1, 10, lx, d, y, WOOD2, SOLID)
		blk(9, 1, 9, lx, d, y + 1, color, SOLID)
		blk(8, 1, 8, lx, d, y + 2, light(color, 0.08), SOLID)
		blk(7, 1, 7, lx, d, y + 3, color, SOLID)
	end

	-- Banco de trabajo con herramientas.
	local function bench(lx, d)
		blk(10, 3, 4, lx, d, 1, WOOD2, SOLID)
		blk(10.4, 0.6, 4.4, lx, d, 4, WOOD)
		blk(3, 1, 2, lx - 3, d, 4.6, RED) -- caja de herramientas
		blk(1, 0.5, 3, lx + 2, d, 4.6, METAL) -- llave
	end

	-- Estantería maciza con piezas encima.
	local function shelf(lx, d)
		blk(10, 8, 3, lx, d, 1, METAL2, SOLID)
		blk(2, 2, 2, lx - 3, d, 9, ORANGE)
		blk(2, 1, 2, lx, d, 9, TEAL)
		blk(2, 3, 2, lx + 3, d, 9, METAL)
	end

	-- Carro de piezas con ruedas.
	local function cart(lx, d, color)
		for _, sx in { -1, 1 } do
			for _, sz in { -1, 1 } do
				blk(1.5, 1.5, 1.5, lx + sx * 3, d + sz * 2, 0, INK)
			end
		end
		blk(8, 1, 6, lx, d, 1.5, color, SOLID)
		blk(3, 2, 3, lx - 1.5, d, 2.5, METAL)
		blk(2, 3, 2, lx + 2, d, 2.5, ORANGE)
	end

	------------------------------------------------ talleres a los lados del mostrador
	garage(-188, 112, 56, 34, 22, ORANGE, "TALLER DE TALADROS")
	drillBit(-206, 116, 1, ORANGE)
	bench(-176, 124)
	shelf(-196, 125.5)
	crates(-168, 108, WOOD, true, 1)

	garage(-62, 140, 40, 24, 18, TEAL, "PIEZAS")
	hand(-66, 144, 1, RGB(90, 160, 255))
	shelf(-50, 146.5)

	garage(-262, 112, 52, 34, 22, RED, "MOTORES Y BLINDAJE")
	engine(-274, 114, 1)
	engine(-250, 118, 1)
	bench(-262, 124)
	platePallet(-276, 102, RGB(120, 126, 150), 1)

	garage(-410, 100, 80, 50, 30, HAZARD, "HANGAR DE MONTAJE")
	-- Andamio de montaje vacío y grúa dentro del hangar.
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			blk(2, 24, 2, -400 + sx * 12, 104 + sz * 12, 1, HAZARD, SOLID)
		end
	end
	blk(26, 2, 26, -400, 104, 25, METAL2, SOLID) -- plataforma del andamio, sobre los cuatro pies
	blk(20, 1, 20, -400, 104, 1, RGB(80, 84, 100)) -- marca en el suelo
	gear(-430, 90, METAL2, 1)
	hand(-428, 112, 1, RGB(225, 45, 60))
	crates(-380, 82, WOOD, true, 1)
	crates(-388, 82, WOOD2, false, 1)

	------------------------------------------------ patio: grúa con contenedor
	for _, sx in { -1, 1 } do
		for _, sz in { -1, 1 } do
			blk(3, 40, 3, -330 + sx * 18, 70 + sz * 22, 0, HAZARD, SOLID)
		end
		blk(3, 3, 47, -330 + sx * 18, 70, 40, HAZARD, SOLID)
	end
	blk(39, 3, 3, -330, 70, 43, ORANGE, SOLID)
	blk(6, 3, 6, -330, 70, 46, INK, SOLID) -- carro de la grúa
	blk(16, 8, 6, -330, 70, 0, RGB(60, 120, 200), SOLID) -- contenedor
	blk(16, 1, 6, -330, 70, 8, RGB(40, 90, 160))
	blk(0.6, 34, 0.6, -330, 70, 9, INK) -- cable hasta la viga

	------------------------------------------------ calle del mercado
	platePallet(-150, 78, RGB(225, 45, 60))
	platePallet(-136, 78, RGB(240, 245, 255))
	gear(-90, 80, RGB(255, 170, 40))
	cart(-160, 60, ORANGE)
	cart(-230, 70, TEAL)
	drillBit(-120, 52, 0, TEAL)
	crates(-60, 100, WOOD, true)
	crates(-52, 104, WOOD2, false)
	drum(-48, 112, RED)
	drum(-44, 112, TEAL)
	drum(-226, 90, ORANGE)
	drum(-222, 90, RED)
	crates(-296, 92, WOOD, false)
	crates(-304, 92, WOOD2, true)
	engine(-370, 50, 0)
	drum(-150, 100, ORANGE)
	drum(-90, 100, TEAL)

	for _, lx in { -40, -140, -240, -340, -460 } do
		lamp(lx, 40)
	end

	------------------------------------------------ mecánicos
	npc(-176, 120, ORANGE, 0, 1)        -- en el banco del taller de taladros
	npc(-262, 120, RED, 0, 1)           -- en el de motores
	npc(-398, 84, HAZARD, math.pi, 1)   -- en el hangar
	npc(-318, 64, TEAL, math.pi / 2) -- junto a la grúa
	npc(-110, 92, ORANGE, math.pi)   -- delante del mostrador
	npc(-142, 72, TEAL, 0)           -- vendiendo blindaje
end

-- Mecánico (PNJ de decorado): de cubos, con casco y llave inglesa.
local function mechanic(parent, lx, d, color, rot, y)
	local model = Instance.new("Model")
	model.Name = "Mecánico"
	model:SetAttribute("AllowFloating", true) -- brazos y casco van pegados al cuerpo, no apoyados
	model.Parent = parent
	local u = 1.3
	local cf = C(at(lx, d, y or 0)) * A(0, rot or 0, 0)
	local skin, pants, hat = RGB(232, 186, 140), RGB(50, 70, 120), RGB(255, 205, 50)
	for _, side in { -1, 1 } do
		box(model, u, 2 * u, u, cf * C(side * 0.5 * u, u, 0), pants)
		box(model, u, 2 * u, u, cf * C(side * 1.5 * u, 3 * u, 0), color)
	end
	box(model, 2 * u, 2 * u, u, cf * C(0, 3 * u, 0), color)
	box(model, 1.2 * u, 1.2 * u, 1.2 * u, cf * C(0, 4.6 * u, 0), skin)
	box(model, 1.4 * u, 0.5 * u, 1.4 * u, cf * C(0, 5.45 * u, 0), hat)
	box(model, 1.4 * u, 0.2 * u, 0.4 * u, cf * C(0, 5.3 * u, -0.9 * u), hat) -- visera
	box(model, 0.4 * u, 1.6 * u, 0.4 * u, cf * C(1.5 * u, 1.2 * u, -0.3 * u), RGB(170, 176, 190)) -- llave
	box(model, 0.3 * u, 0.3 * u, 0.3 * u, cf * C(-0.25 * u, 4.6 * u, -0.75 * u), INK) -- ojos
	box(model, 0.3 * u, 0.3 * u, 0.3 * u, cf * C(0.25 * u, 4.6 * u, -0.75 * u), INK)
	return model
end

function MechaWorld.market(folder)
	local model = Instance.new("Model")
	model.Name = "MercadoDeMechas"
	model.Parent = folder
	local function blk(sx, sy, sz, lx, d, y, color, props)
		return box(model, sx, sy, sz, C(at(lx, d, y + sy / 2)), color, props)
	end
	local function sign(board, text, w, h, color)
		local label = Models.billboard(board, text, UDim2.fromScale(w, h), V(0, 0, 0), color)
		label.Parent.AlwaysOnTop = false
		label.Parent.MaxDistance = 500
	end
	local function npc(lx, d, color, rot, y)
		mechanic(model, lx, d, color, rot, y)
	end
	local function lamp(lx, d)
		blk(1.5, 18, 1.5, lx, d, 0, STEEL, SOLID)
		local head = blk(5, 1.5, 3, lx, d, 18, RGB(255, 244, 214), NEON)
		local bulb = Instance.new("PointLight")
		bulb.Range = 40
		bulb.Brightness = 1.5
		bulb.Color = RGB(255, 236, 200)
		bulb.Parent = head
	end
	marketDecor(model, blk, sign, npc, lamp)
	return model
end

-- Peana donde espera TU mecha equipado, justo delante de la tienda. El mecha lo dibuja
-- cada cliente (cada jugador ve el suyo). Devuelve la losa central.
function MechaWorld.dock(folder)
	local model = Instance.new("Model")
	model.Name = "PeanaDelMecha"
	model.Parent = folder
	local cf = C(at(110, 70))
	box(model, 76, 1, 76, cf * C(0, 0.5, 0), STEEL2, SOLID)
	local slab = box(model, 64, 2, 64, cf * C(0, 1, 0), RGB(110, 116, 134), { CanCollide = true, Name = "Pad" })
	for _, side in { -1, 1 } do
		hazardRow(model, cf * C(0, 1, side * 35), 76, 4)
	end
	for i = -4, 4 do
		box(model, 2, 0.5, 4, cf * C(0, 2.25, i * 7), HAZARD, NEON) -- flechas de salida
	end
	-- Torre de embarque con pasarela a la altura de la cabina de los mechas medianos.
	lattice(model, cf * C(-46, 0, -20), 12, 80, STEEL, RGB(120, 230, 255))
	box(model, 30, 1, 8, cf * C(-28, 44, -20), STEEL2, SOLID) -- encaja entre las patas de la torre
	box(model, 30, 3, 1, cf * C(-28, 46, -23.5), HAZARD)
	lattice(model, cf * C(46, 0, 20), 12, 60, STEEL, HAZARD)
	-- Focos en las esquinas.
	for _, dx in { -1, 1 } do
		for _, dz in { -1, 1 } do
			box(model, 2, 16, 2, cf * C(dx * 36, 8, dz * 36), STEEL, SOLID)
			local head = box(model, 6, 3, 4, cf * C(dx * 36, 17.5, dz * 36), RGB(255, 244, 214), NEON)
			local spot = Instance.new("SpotLight")
			spot.Face = dx < 0 and Enum.NormalId.Right or Enum.NormalId.Left
			spot.Range = 80
			spot.Angle = 70
			spot.Brightness = 3
			spot.Parent = head
		end
	end
	crate(model, cf * C(30, 2, -30), 8, RGB(176, 130, 76))
	crate(model, cf * C(21, 2, -31), 6, RGB(196, 150, 90))
	barrel(model, cf * C(-30, 2, 30), RGB(230, 70, 70))
	barrel(model, cf * C(-26, 2, 31), RGB(90, 160, 255))
	local label = Models.billboard(slab, "TU MECHA", UDim2.fromScale(50, 8), V(0, 92, 0), RGB(120, 230, 255))
	label.Parent.MaxDistance = 600
	return slab
end

-- Cabina de pintura: bidones de colores y una consola.
function MechaWorld.paintBooth(folder, onPaint)
	onPaint = onPaint or function() end
	local model = Instance.new("Model")
	model.Name = "CabinaDePintura"
	model.Parent = folder
	local cf = C(at(200, 124)) * A(0, math.pi, 0)
	box(model, 44, 1, 28, cf * C(0, 0.5, 0), RGB(104, 108, 124), SOLID)
	box(model, 44, 30, 2, cf * C(0, 15, 13), STEEL, SOLID)
	box(model, 2, 30, 28, cf * C(-21, 15, 0), STEEL2, SOLID)
	box(model, 2, 30, 28, cf * C(21, 15, 0), STEEL2, SOLID)
	box(model, 48, 2, 32, cf * C(0, 31, 0), dark(STEEL, 0.2), SOLID)
	for i, paint in Config.Paints do
		local color = paint.main or RGB(200, 200, 210)
		barrel(model, cf * C(-18 + (i - 1) * 5, 1, 8), color)
		box(model, 4, 6, 1, cf * C(-18 + (i - 1) * 5, 20, 11.5), color)
	end
	local desk = Models.console(model, cf * C(0, 1, -10), RGB(255, 120, 220))
	local board = box(model, 40, 6, 2, cf * C(0, 35, -12), INK, SOLID)
	Models.billboard(board, "PINTURA", UDim2.fromScale(38, 5), V(0, 0, 0), RGB(255, 120, 220)).Parent.AlwaysOnTop = false
	local prompt = Instance.new("ProximityPrompt")
	prompt.ObjectText = "Cabina de pintura"
	prompt.ActionText = "Cambiar colores"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 40
	prompt.RequiresLineOfSight = false
	prompt.Parent = desk
	prompt.Triggered:Connect(onPaint)
end

-- Plataforma de lanzamiento con torre de servicio gigante. Devuelve la losa.
function MechaWorld.launch(folder)
	local model = Instance.new("Model")
	model.Name = "Lanzamiento"
	model.Parent = folder
	local cf = C(at(340, 80))
	local slab = Models.pad(model, cf, "LANZAMIENTO AL ESPACIO", RGB(90, 220, 255), true)
	lattice(model, cf * C(-44, 0, -36), 16, 180, RGB(200, 70, 70), RGB(255, 80, 80))
	for y = 40, 160, 40 do
		box(model, 30, 2, 12, cf * C(-28, y, -36), STEEL2, SOLID) -- apoyada entre las patas de la torre
	end
	box(model, 70, 8, 70, cf * C(0, -3.5, 0), STEEL2, SOLID)
	return slab
end

------------------------------------------------------------------ COLOSOS DE FONDO
-- Cosas enormes que dan escala: un taladro ancestral en el cruce de las cuatro zonas y,
-- por fuera de la parcela, picos, un mecha caído, agujas de cristal y un supervolcán.
local function giantPeak(parent, base, width, height, rock, cap)
	local layers = 9
	local y = base.Y
	for i = 1, layers do
		local t = (i - 1) / (layers - 1)
		local w = math.floor(width * (1 - 0.86 * t) / 4) * 4
		local h = math.floor(height / layers / 4) * 4
		box(parent, w, h, w, C(base.X, y + h / 2, base.Z), i >= layers - 2 and cap or dark(rock, 0.3 * (1 - t)), { CanCollide = true, CastShadow = i < 4 })
		y += h
	end
	return y -- altura de la cima
end

function MechaWorld.colossi(folder)
	local model = Instance.new("Model")
	model.Name = "Colosos"
	model.Parent = folder
	local sea = Config.SEA_LEVEL

	-- Taladro ancestral en el cruce central (lx 0, depth 640), de 280 de alto.
	local cross = at(0, HUB + HALF)
	local y = grid:heightAt(cross.X, cross.Z)
	box(model, 56, 12, 56, C(cross.X, y + 6, cross.Z), RGB(120, 116, 124), SOLID)
	box(model, 40, 60, 40, C(cross.X, y + 42, cross.Z), RGB(96, 100, 118), SOLID)
	for band = 0, 2 do
		box(model, 44, 4, 44, C(cross.X, y + 24 + band * 18, cross.Z), HAZARD, NEON)
	end
	for i = 0, 9 do
		local w = 52 - i * 5
		box(model, w, 20, w, C(cross.X, y + 82 + i * 20, cross.Z), i % 2 == 0 and RGB(205, 210, 220) or RGB(150, 156, 170), { CanCollide = true, Material = Enum.Material.Metal })
	end
	local tip = box(model, 4, 16, 4, C(cross.X, y + 280, cross.Z), RGB(120, 230, 255), NEON)
	local beacon = Instance.new("PointLight")
	beacon.Color = RGB(120, 230, 255)
	beacon.Range = 60
	beacon.Brightness = 4
	beacon.Parent = tip

	-- Picos nevados detrás de la zona 101 y al fondo.
	giantPeak(model, V(ORIGIN.X - HALF - 190, sea, ORIGIN.Z - 420), 340, 420, RGB(120, 116, 124), RGB(240, 244, 250))
	giantPeak(model, V(ORIGIN.X - HALF - 150, sea, ORIGIN.Z - 700), 260, 300, RGB(110, 106, 116), RGB(240, 244, 250))
	giantPeak(model, V(ORIGIN.X - 250, sea, ORIGIN.Z - DEPTH - 230), 420, 520, RGB(100, 90, 130), RGB(220, 200, 255))
	task.wait()

	-- Agujas de cristal colosales detrás de la zona 103.
	local spireRng = Random.new(31)
	for i = 0, 5 do
		local h = spireRng:NextInteger(50, 110) * 4
		local w = spireRng:NextInteger(8, 16) * 4
		local p = V(ORIGIN.X - HALF - 90 - spireRng:NextInteger(0, 160), sea, ORIGIN.Z - HUB - HALF - 80 - i * 76)
		box(model, w, h, w, C(p + V(0, h / 2, 0)), i % 2 == 0 and RGB(200, 120, 255) or RGB(120, 150, 255), { Material = Enum.Material.Glass, Transparency = 0.2, CastShadow = false })
		box(model, w - 8, 40, w - 8, C(p + V(0, h + 20, 0)), RGB(160, 255, 235), NEON)
		box(model, w - 16, 28, w - 16, C(p + V(0, h + 54, 0)), RGB(255, 255, 255), NEON)
	end

	-- Supervolcán detrás de la zona 104, con corona de lava y río.
	local vx, vz = ORIGIN.X + HALF + 230, ORIGIN.Z - HUB - HALF * 1.5
	local summit = giantPeak(model, V(vx, sea, vz), 440, 380, RGB(72, 54, 56), RGB(96, 60, 54))
	local crater = box(model, 60, 12, 60, C(vx, summit + 6, vz), RGB(255, 120, 30), NEON)
	local glow = Instance.new("PointLight")
	glow.Color = RGB(255, 120, 30)
	glow.Range = 60
	glow.Brightness = 6
	glow.Parent = crater
	box(model, 12, 380, 4, C(vx - 60, sea + 190, vz + 100), RGB(255, 150, 40), NEON)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Color = ColorSequence.new(RGB(70, 60, 60))
	smoke.Size = NumberSequence.new(30, 90)
	smoke.Transparency = NumberSequence.new(0.3, 1)
	smoke.Lifetime = NumberRange.new(8, 12)
	smoke.Speed = NumberRange.new(30, 40)
	smoke.Rate = 3
	smoke.EmissionDirection = Enum.NormalId.Top
	smoke.Parent = crater
	return model
end

-- Monolitos y anillo de bloques alrededor de un asteroide del espacio.
function MechaWorld.skyFrame(model, cf, half, zone)
	for _, dx in { -1, 1 } do
		for _, dz in { -1, 1 } do
			local p = cf * C(dx * (half + 60), 0, dz * (half + 60))
			box(model, 40, 400, 40, p * C(0, 60, 0), dark(zone.ground, 0.4), { CastShadow = false })
			for band = -1, 2 do
				box(model, 44, 8, 44, p * C(0, band * 80, 0), zone.accent, NEON)
			end
		end
	end
	for i = 0, 27 do
		local a = i / 28 * math.pi * 2
		local w = 20 + (i % 3) * 8
		box(model, w, w, w, cf * C(math.floor(math.cos(a) * (half + 320)), 180 + (i % 2) * 24, math.floor(math.sin(a) * (half + 320))),
			i % 4 == 0 and zone.accent or light(zone.ground, 0.2), { CastShadow = false, CanQuery = false, Material = i % 4 == 0 and Enum.Material.Neon or Enum.Material.SmoothPlastic })
	end
end

-- Puerta colosal en el paso de entrada a cada zona de montaña.
function MechaWorld.zoneGates(hub)
	local size, depth = Config.ZONE_SIZE, Config.HUB_DEPTH
	for _, zone in Config.Zones do
		if zone.kind == "Mountains" then
			local column = (zone.slot - 1) % 2
			local row = math.floor((zone.slot - 1) / 2)
			MechaWorld.gate(hub, C(at((column - 0.5) * size, depth + row * size + 18)), 68, 96,
				string.format("%s\n%s", string.upper(zone.name), Config.Mechas[zone.requiredMecha].name), zone.accent)
		end
	end
end

-- SECTOR DEL ESPACIO. Un asteroide enorme (el mapa) en mitad del vacío, con el espacio de
-- verdad alrededor: estrellas en todas direcciones (también por debajo), un sol, planetas
-- gigantes con franjas y anillos, lunas, nubes de nebulosa y un cinturón de rocas. Cada
-- sector es más grande que el anterior y tiene su fondo:
--   1 sobre un planeta azul, 2 junto a un gigante con anillos, 3 dentro de una nebulosa con
--   dos soles, 4 al borde de un agujero negro. En los dos últimos el suelo es cristal y debajo
--   gira una galaxia: tu mecha ya pisa el vacío.
local FAR = { CastShadow = false, CanQuery = false }
local function far(extra)
	local props = table.clone(FAR)
	for key, value in extra or {} do
		props[key] = value
	end
	return props
end

local function giantPlanet(model, centre, radius, colors, ring)
	local base = centre - V(0, radius, 0)
	Models.sphere(model, base, radius * 2, 11, function(i)
		return colors[(i - 1) % #colors + 1]
	end, FAR)
	if ring then
		local wide = radius * 0.5
		local reach = radius * 1.25
		for _, side in { -1, 1 } do
			box(model, (reach + wide) * 2, 6, wide, C(centre + V(0, 0, side * (reach + wide / 2))), ring, far({ Transparency = 0.25, Material = Enum.Material.Neon }))
			box(model, wide, 6, reach * 2, C(centre + V(side * (reach + wide / 2), 0, 0)), light(ring, 0.3), far({ Transparency = 0.35, Material = Enum.Material.Neon }))
		end
	end
end

-- SUPERFICIE DE CADA SECTOR: cráteres con borde de rocas, vetas de luz en el suelo, campos de
-- cristales, antenas con baliza, restos de una estación y rocas que flotan encima. Todo crece
-- con el sector (los mechas de allí son más grandes). Devuelve las huellas ({ position,
-- radius }) para que los objetivos y enemigos no aparezcan encima.
local function sectorSurface(model, cf, half, zone, rng, keepOut)
	local surface = Instance.new("Model")
	surface.Name = "Superficie"
	surface.Parent = model
	local origin = cf.Position
	local k = half / 480 -- escala del decorado
	local used, footprints = {}, {}
	local rock = dark(zone.ground, 0.15)
	local SLATE = { CanCollide = true, Material = Enum.Material.Slate }
	local GLOW = { Material = Enum.Material.Neon, CastShadow = false }

	local function spot(radius)
		local limit = half - radius - 30
		for _ = 1, 40 do
			local p = V(rng:NextNumber(-limit, limit), 0, rng:NextNumber(-limit, limit))
			local ok = true
			for _, u in used do
				if (u.p - p).Magnitude < u.r + radius + 40 then
					ok = false
					break
				end
			end
			for _, out in keepOut do
				if ok and (out.p - p).Magnitude < out.r + radius then
					ok = false
				end
			end
			if ok then
				table.insert(used, { p = p, r = radius })
				table.insert(footprints, { position = origin + p, radius = radius })
				return p
			end
		end
		return nil
	end
	-- Pieza apoyada: p en el plano del sector, y = altura de su base sobre el suelo (0).
	local function put(parent, sx, sy, sz, p, y, color, props, turn)
		return box(parent, sx, sy, sz, C(origin + p + V(0, y + sy / 2, 0)) * A(0, turn or 0, 0), color, props)
	end
	local function group(name)
		local g = Instance.new("Model")
		g.Name = name
		g.Parent = surface
		return g
	end

	-- Cráteres: anillo de rocas sueltas (con huecos, sin tocarse) y fondo oscuro con brillo.
	for _ = 1, math.floor(3 + 3 * k) do
		local r = even(rng:NextInteger(26, 60) * k)
		local p = spot(r + 8)
		if p then
			local g = group("Crater")
			put(g, r * 1.1, 0.4, r * 1.1, p, 0, dark(zone.ground, 0.32), { Material = Enum.Material.Slate })
			put(g, r * 0.3, 0.3, r * 0.3, p, 0.4, zone.accent, GLOW)
			local count = 12
			for i = 1, count do
				local angle = i / count * math.pi * 2
				local h = even(rng:NextInteger(3, 7) * k)
				local q = p + V(math.cos(angle), 0, math.sin(angle)) * r
				put(g, even(r * 0.4), h, even(8 * k), q, 0, i % 3 == 0 and rock or dark(zone.ground, 0.25), SLATE, -angle + math.pi / 2)
			end
		end
	end

	-- Vetas de luz: tramos rectos en zigzag, pegados al suelo y tocándose por las puntas.
	for _ = 1, math.floor(2 + 2 * k) do
		local reach = 40 * k
		local p = spot(reach)
		if p then
			local g = group("Veta")
			local x, z = p.X, p.Z
			local w = even(2 * k)
			-- En escalera (siempre hacia el mismo lado): así un tramo nunca pisa a otro.
			local dirX = rng:NextNumber() < 0.5 and -1 or 1
			local dirZ = rng:NextNumber() < 0.5 and -1 or 1
			for i = 1, 6 do
				local length = rng:NextInteger(14, 34) * k
				if i % 2 == 1 then
					local x2 = math.clamp(x + dirX * length, p.X - reach + w, p.X + reach - w)
					if math.abs(x2 - x) < 1 then
						break
					end
					put(g, math.abs(x2 - x), 0.3, w, V((x + x2) / 2, 0, z), 0, zone.accent, GLOW)
					x = x2
				else
					local from = z + dirZ * w / 2 -- empieza donde acaba el tramo anterior
					local z2 = math.clamp(from + dirZ * length, p.Z - reach + w, p.Z + reach - w)
					if (z2 - from) * dirZ < 1 then
						break
					end
					put(g, w, 0.3, math.abs(z2 - from), V(x, 0, (from + z2) / 2), 0, light(zone.accent, 0.2), GLOW)
					z = z2 + dirZ * w / 2
				end
			end
		end
	end

	-- Campos de cristales: prismas de cristal y luz, uno al lado del otro.
	for _ = 1, math.floor(3 + 2 * k) do
		local p = spot(16 * k)
		if p then
			local g = group("Cristales")
			local s = 4 * k
			put(g, s * 5, s * 0.5, s * 3, p, 0, rock, SLATE)
			for i = -2, 2 do
				local h = s * rng:NextInteger(3, 9)
				put(g, s * 0.9, h, s * 0.9, p + V(i * s, 0, rng:NextInteger(-1, 1) * s * 0.9), s * 0.5,
					i % 2 == 0 and zone.accent or light(zone.accent, 0.4),
					{ Material = i % 2 == 0 and Enum.Material.Neon or Enum.Material.Glass, Transparency = i % 2 == 0 and 0.15 or 0.35, CastShadow = false })
			end
		end
	end

	-- Antenas: base, mástil, plato y baliza que parpadea (la hace parpadear el cliente).
	for _ = 1, math.floor(2 + k) do
		local p = spot(14 * k)
		if p then
			local g = group("Antena")
			local s = 2 * k
			put(g, s * 8, s * 2, s * 8, p, 0, STEEL2, SOLID)
			put(g, s * 6, s * 1, s * 6, p, s * 2, HAZARD)
			put(g, s, s * 24, s, p, s * 3, STEEL, SOLID)
			put(g, s * 7, s * 1, s * 7, p, s * 27, RGB(200, 205, 215))
			put(g, s * 2, s * 3, s * 2, p, s * 28, STEEL2)
			local beacon = put(g, s * 1.6, s * 1.6, s * 1.6, p, s * 31, RGB(255, 70, 70), GLOW)
			CollectionService:AddTag(beacon, "SpaceBlink")
			local glow = Instance.new("PointLight")
			glow.Color = RGB(255, 80, 80)
			glow.Range = 30 * k
			glow.Parent = beacon
		end
	end

	-- Restos de una estación espacial: módulos tumbados, placas solares y un anillo roto.
	do
		local p = spot(85 * k)
		if p then
			local g = group("RestosDeEstacion")
			local s = 4 * k
			local hull, trim = RGB(205, 210, 220), RGB(70, 80, 100)
			put(g, s * 12, s * 5, s * 5, p + V(-s * 7, 0, 0), 0, hull, SOLID)       -- módulo largo
			put(g, s * 2, s * 4, s * 4, p + V(-s * 0, 0, 0), 0, trim, SOLID)        -- unión
			put(g, s * 6, s * 6, s * 6, p + V(s * 4, 0, 0), 0, hull, SOLID)         -- módulo cuadrado
			put(g, s * 10, s * 0.5, s * 3, p + V(-s * 7, 0, s * 4), 0, RGB(40, 70, 160), { Material = Enum.Material.Glass, Reflectance = 0.3 }) -- placa solar caída
			put(g, s * 10, s * 0.5, s * 3, p + V(-s * 7, 0, -s * 4), 0, RGB(40, 70, 160), { Material = Enum.Material.Glass, Reflectance = 0.3 })
			for i = 0, 2 do
				put(g, s * 2.5, s * 1, s * 1, p + V(-s * 10 + i * s * 3, 0, 0), s * 5, i % 2 == 0 and HAZARD or trim) -- franjas sobre el módulo
			end
			put(g, s * 2, s * 2, s * 2, p + V(s * 4, 0, 0), s * 6, zone.accent, GLOW) -- luz de emergencia
			-- Trozos del anillo, sueltos por el suelo.
			for i = 1, 5 do
				local angle = i * 1.1
				put(g, s * 3, s * 1.5, s * 1.5, p + V(math.cos(angle), 0, math.sin(angle)) * (s * 18), 0, i % 2 == 0 and hull or trim, SOLID, angle)
			end
		end
	end

	-- Rocas que flotan sobre el sector (se mecen en el cliente).
	for i = 1, math.floor(8 * k) do
		local w = even(rng:NextInteger(6, 16) * k)
		local p = V(rng:NextNumber(-half, half), rng:NextInteger(140, 320) * k, rng:NextNumber(-half, half))
		local g = group("RocaFlotante")
		box(g, w, even(w * 0.7), w, C(origin + p), dark(zone.ground, 0.1 + (i % 3) * 0.1), { Material = Enum.Material.Slate, CastShadow = false })
		box(g, even(w * 0.5), even(w * 0.4), even(w * 0.5), C(origin + p + V(0, even(w * 0.7) / 2 + even(w * 0.4) / 2, 0)), dark(zone.ground, 0.3), { Material = Enum.Material.Slate, CastShadow = false })
		CollectionService:AddTag(g, "SpaceDrift")
	end
	return footprints
end

function MechaWorld.skySector(model, cf, half, zone)
	local size = half * 2
	local rng = Random.new(zone.id)
	local origin = cf.Position
	local function at(x, y, z)
		return origin + V(x, y, z)
	end

	-- Suelo: mosaico de losas de regolito de varios tonos, todas a la misma altura.
	local cells = 8
	local tile = size / cells
	local glassy = { CanCollide = true, Material = Enum.Material.Glass, Transparency = 0.6, Reflectance = 0.1 }
	for ix = 0, cells - 1 do
		for iz = 0, cells - 1 do
			local tone = rng:NextNumber()
			local color = tone < 0.2 and dark(zone.ground, 0.22) or tone < 0.75 and zone.ground or light(zone.ground, 0.12)
			box(model, tile, 8, tile, C(at(-half + (ix + 0.5) * tile, -4, -half + (iz + 0.5) * tile)), color,
				zone.voidFloor and glassy or { CanCollide = true, Material = Enum.Material.Slate })
		end
		task.wait()
	end
	-- Borde irregular: salientes de roca por fuera, un escalón más abajo.
	for side = 1, 4 do
		local along = -half
		while along < half - 1 do
			local length = math.min(rng:NextInteger(3, 8) * 20, half - along)
			local out = rng:NextInteger(2, 6) * 20
			local mid = along + length / 2
			local x, z, sx, sz
			if side <= 2 then
				local sign = side == 1 and 1 or -1
				x, z, sx, sz = mid, sign * (half + out / 2), length, out
			else
				local sign = side == 3 and 1 or -1
				x, z, sx, sz = sign * (half + out / 2), mid, out, length
			end
			box(model, sx, 10, sz, C(at(x, -9, z)), dark(zone.ground, 0.18), { CanCollide = true, Material = Enum.Material.Slate })
			along += length
		end
	end
	-- Superficie: lejos de las plataformas de viaje (borde de abajo, x = 0 y ±150).
	local padsOut = {}
	for _, x in { -150, 0, 150 } do
		table.insert(padsOut, { p = V(x, 0, half - 60), r = 110 })
	end
	local footprints = sectorSurface(model, cf, half, zone, Random.new(zone.id * 7 + 1), padsOut)
	task.wait()
	-- Panza del asteroide: capas cada vez más pequeñas y picos colgando.
	if not zone.voidFloor then
		local y = -8
		for index, scale in { 0.86, 0.66, 0.44, 0.24 } do
			local h = 30 + index * 14
			box(model, size * scale, h, size * scale * rng:NextNumber(0.85, 1), C(at(rng:NextInteger(-20, 20), y - h / 2, rng:NextInteger(-20, 20))), dark(zone.ground, 0.12 + index * 0.1), FAR)
			y -= h
		end
	else
		-- Debajo del cristal, muy lejos, una galaxia en espiral.
		local below = at(0, -700, 0)
		box(model, 160, 40, 160, C(below), RGB(255, 245, 210), far({ Material = Enum.Material.Neon }))
		for arm = 0, 3 do
			for i = 1, 16 do
				local t = i / 16
				local angle = arm * math.pi / 2 + t * 4
				local r = 160 + t * size * 0.9
				local w = 90 * (1.15 - t)
				box(model, w, 14, w, C(below + V(math.cos(angle) * r, rng:NextInteger(-20, 20), math.sin(angle) * r)),
					i % 3 == 0 and RGB(255, 255, 255) or (i % 2 == 0 and zone.accent or light(zone.ground, 0.5)), far({ Material = Enum.Material.Neon, Transparency = 0.15 }))
			end
		end
	end
	task.wait()

	-- Estrellas: una esfera entera alrededor, también por debajo.
	local starColors = { RGB(255, 255, 255), RGB(255, 255, 255), RGB(190, 215, 255), RGB(255, 225, 180), zone.accent }
	for _ = 1, 220 do
		local direction = rng:NextUnitVector()
		local w = rng:NextInteger(3, 9) * 2
		box(model, w, w, w, C(origin + direction * (half * 1.6 + rng:NextInteger(900, 2200))), starColors[rng:NextInteger(1, #starColors)],
			far({ Material = Enum.Material.Neon }))
	end
	task.wait()
	-- Cinturón de rocas que rodea el mapa (marca el borde sin paredes).
	for i = 1, 46 do
		local angle = i / 46 * math.pi * 2 + rng:NextNumber(-0.05, 0.05)
		local r = half * 1.45 + rng:NextInteger(120, 420)
		local w = rng:NextInteger(10, 34) * 2
		local p = at(math.cos(angle) * r, rng:NextInteger(-160, 220), math.sin(angle) * r)
		box(model, w, even(w * 0.7), even(w * 0.8), C(p), dark(zone.ground, rng:NextNumber(0, 0.35)), far({ Material = Enum.Material.Slate }))
		box(model, even(w * 0.6), even(w * 0.4), even(w * 0.6), C(p + V(0, even(w * 0.7) / 2 + even(w * 0.4) / 2, 0)), dark(zone.ground, 0.25), far({ Material = Enum.Material.Slate }))
	end
	task.wait()

	-- Fondo propio de cada sector.
	local away = half + 1500
	local sun = at(-away * 0.9, 700, -away * 1.2)
	if zone.slot == 1 then
		-- Órbita baja: un planeta azul inmenso justo debajo, el sol y la luna.
		giantPlanet(model, at(300, -1750, -400), 1000, { RGB(60, 130, 230), RGB(70, 150, 240), RGB(235, 240, 250), RGB(70, 170, 110), RGB(60, 130, 230) })
		giantPlanet(model, sun, 240, { RGB(255, 240, 180), RGB(255, 225, 130) })
		giantPlanet(model, at(away * 0.8, 500, away * 0.9), 150, { RGB(215, 215, 225), RGB(190, 190, 205) })
	elseif zone.slot == 2 then
		-- Cinturón de asteroides junto a un gigante de gas con anillos.
		giantPlanet(model, at(away * 0.7, 300, -away * 1.3), 620, { RGB(230, 180, 120), RGB(205, 150, 100), RGB(245, 215, 170), RGB(190, 130, 90) }, RGB(240, 220, 180))
		giantPlanet(model, sun, 170, { RGB(255, 245, 200), RGB(255, 230, 150) })
		giantPlanet(model, at(-away * 0.5, -500, away), 200, { RGB(150, 160, 185), RGB(120, 128, 150) })
	elseif zone.slot == 3 then
		-- Nebulosa: nubes de colores translúcidas y dos soles.
		local clouds = { RGB(255, 120, 200), RGB(120, 160, 255), RGB(120, 255, 220), RGB(190, 120, 255) }
		for i = 1, 26 do
			local direction = rng:NextUnitVector()
			local w = rng:NextInteger(12, 30) * 20
			box(model, w, even(w * 0.45), even(w * 0.7), C(origin + direction * (half * 1.5 + rng:NextInteger(700, 1500))), clouds[i % #clouds + 1],
				far({ Material = Enum.Material.Neon, Transparency = 0.82 }))
		end
		giantPlanet(model, sun, 260, { RGB(255, 200, 230), RGB(255, 150, 210) })
		giantPlanet(model, at(away, 500, away * 0.4), 180, { RGB(190, 220, 255), RGB(140, 190, 255) })
		giantPlanet(model, at(away * 0.3, -600, -away * 1.2), 420, { RGB(120, 90, 200), RGB(160, 120, 235), RGB(100, 70, 170) }, RGB(255, 170, 230))
	else
		-- Borde del universo: un agujero negro con su disco de luz y galaxias lejanas.
		local hole = at(0, 500, -away * 1.3)
		giantPlanet(model, hole, 520, { RGB(6, 4, 12) }, RGB(255, 190, 90))
		for i = 1, 7 do
			local direction = rng:NextUnitVector()
			local centre = origin + direction * (half * 1.6 + 1700)
			box(model, 90, 30, 90, C(centre), RGB(255, 245, 220), far({ Material = Enum.Material.Neon }))
			for k = 1, 10 do
				local angle = k * 0.8 + i
				local r = 80 + k * 26
				box(model, 44, 12, 44, C(centre + V(math.cos(angle) * r, 0, math.sin(angle) * r)), k % 2 == 0 and zone.accent or RGB(200, 210, 255), far({ Material = Enum.Material.Neon, Transparency = 0.2 }))
			end
		end
	end
	return footprints
end

------------------------------------------------------------------ VISTA PREVIA (MODO EDICIÓN)
-- Construye toda la fase de mechas en workspace.Mechas para verla sin pulsar
-- Play. No necesita jugadores ni servicios, y sale siempre igual (semillas fijas). Desde la
-- barra de comandos:
--   require(game.ServerScriptService.Server.Services.MechaWorld).preview()
-- Es solo para mirar: al arrancar el juego, MechaService.start() la borra y construye la de
-- verdad (misma forma, con sus botones, objetivos y enemigos).
-- Quita el parpadeo de caras a ras (z-fighting) en todo lo que cuelga de root: pasa
-- Settle.fix por las piezas ancladas. Los mechas (modelos con atributo Scale) se saltan,
-- porque MechaModels.mecha ya se corrige a sí mismo antes de soldarse.
-- Devuelve los pares que quedan (debe ser 0).
function MechaWorld.settle(root)
	-- Por partes (cada hijo de root por separado) y cediendo entre una y otra: pasado de
	-- una vez sobre decenas de miles de piezas bloquea el servidor. Los sectores del espacio
	-- (AllowFloating) se saltan: son decorado lejano de piezas enormes. Los objetivos y los
	-- mechas tampoco: se corrigen al crearlos o no lo necesitan.
	local left = 0
	local function collect(instance, list)
		for _, child in instance:GetChildren() do
			if child:IsA("Model") and (child:GetAttribute("Scale") ~= nil or child:GetAttribute("AllowFloating")
				or CollectionService:HasTag(child, "MechaTarget")) then
				continue
			end
			if child:IsA("BasePart") and child.Anchored and child.Size.Magnitude < 400 then
				table.insert(list, child)
			end
			collect(child, list)
		end
	end
	for _, child in root:GetChildren() do
		local list = {}
		if child:IsA("BasePart") then
			table.insert(list, child)
		elseif not (child:IsA("Model") and (child:GetAttribute("AllowFloating") or child:GetAttribute("Scale") ~= nil)) then
			collect(child, list)
		end
		if #list > 1 then
			left += Settle.fix(list)
		end
		task.wait()
	end
	return left
end

MechaWorld.PREVIEW_NAME = "Mechas" -- la misma carpeta que usa el juego al arrancar

function MechaWorld.preview()
	local old = workspace:FindFirstChild(MechaWorld.PREVIEW_NAME)
	if old then
		old:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = MechaWorld.PREVIEW_NAME
	folder.Parent = workspace
	MechaWorld.terrain(folder)
	local hub = Instance.new("Model")
	hub.Name = "BaseDeMechas"
	hub.Parent = folder
	MechaWorld.gate(hub, C(at(0, 16)), 76, 132, "BASE DE MECHAS", RGB(255, 170, 40))
	MechaWorld.shop(folder, nil)
	MechaWorld.market(folder)
	local dock = MechaWorld.dock(folder)
	MechaWorld.paintBooth(folder, nil)
	MechaWorld.launch(folder)
	MechaWorld.colossi(folder)
	MechaWorld.zoneGates(hub)
	MechaWorld.settle(folder)
	-- El primer mecha, de pie en la peana "TU MECHA".
	local first = Config.Mechas[1]
	local statue = Models.mecha(first)
	statue.Name = "MechaDeMuestra"
	statue.PrimaryPart.Anchored = true
	statue:PivotTo(dock.CFrame * C(0, dock.Size.Y / 2 + 0.2 * first.scale, 0))
	statue.Parent = folder
	-- Zonas: unos cuantos objetivos de muestra en cada una y el decorado de los sectores.
	for _, zone in Config.Zones do
		local cf = Config.zoneCFrame(zone)
		local model = Instance.new("Model")
		model.Name = zone.name
		if zone.kind ~= "Mountains" then
			model:SetAttribute("AllowFloating", true)
			MechaWorld.skySector(model, cf, Config.zoneSize(zone) / 2, zone)
		end
		model.Parent = folder
		local rng = Random.new(zone.id)
		for i = 1, 8 do
			local def = zone.targets[(i - 1) % #zone.targets + 1]
			local a = (i + rng:NextNumber() * 0.5) / 8 * math.pi * 2
			local r = rng:NextInteger(90, 170)
			local target = Models.target(def, (cf * C(math.cos(a) * r, 0, math.sin(a) * r)).Position, rng)
			target.Parent = model
		end
		task.wait()
	end
	return folder
end

return MechaWorld
