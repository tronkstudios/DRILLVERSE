-- Borde y fondo del mundo: un anillo de montañas de bloques pegado a todo lo jugable.
--   Primera fila: pared de roca de más de 24 studs, imposible de saltar, con contrafuertes y
--   pinos encima; detrás lleva un bloqueo invisible de seguridad que nunca se llega a tocar.
--   Detrás, dos planos más de sierras, cada vez más altas, grandes y claras, que tapan el
--   horizonte desde cualquier sitio. Solo queda agua bajo las Islas Flotantes y alrededor de
--   la parcela de mechas, donde van sus colosos (|x| de 480 a 760 y hasta z = -3560): ahí el
--   mar tiene vida (espuma, bajíos, islotes, faro, barcas y boyas; las olas las mueve el
--   cliente, WaveController). La parcela la cierran por dentro las cordilleras de MechaWorld.
-- El mundo se recorta en casillas que respetan el contorno de AREAS.
local Models = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Models)
local MapMines = require(script.Parent.MapMines)
local MapNatural = require(script.Parent.MapNatural)
local Props = require(script.Parent.MapProps)
local Relief = require(script.Parent.MapRelief)

local box, dark, light = Models.box, Models.dark, Models.light
local C, V, RGB = CFrame.new, Vector3.new, Color3.fromRGB

local BASE = -14         -- hasta dónde bajan las montañas (el agua está a -8)
local NEAR, MID = 72, 260 -- hasta dónde llega cada plano
local FAR = 720
local HAZE = RGB(172, 196, 206)
local SNOW = RGB(236, 240, 242)
local GRASS = { Relief.GROUND.grass, Relief.GROUND.grass2, Relief.GROUND.meadow }

local MapBorder = {}
MapBorder.NEAR = NEAR

------------------------------------------------------------------ CONTORNO
-- Sitios por los que se anda: { x0, z0, x1, z1, altura o función(x, z) del suelo }.
local AREAS = {
	{ -271, -720, 271, 140, function(x, z) return MapNatural.heightAt(x, z) end },
	{ MapMines.BOUNDS[1], 140, MapMines.BOUNDS[3], MapMines.BOUNDS[4], function(x, z) return MapMines.heightAt(x, z) end },
	{ -271, -1500, 271, -720, 4 },     -- mina a cielo abierto: cuenta el borde de arriba
	{ -13, -1600, 13, -1500, 40 },     -- gran escalera, entre dos paredes
	{ -271, -2040, 271, -1600, 40 },
	{ -25, -2140, 25, -2040, 40 },     -- camino a la parcela
	{ -480, -3260, 480, -2140, 41 },   -- parcela de mechas
}
MapBorder.AREAS = AREAS
local MECHAS = AREAS[7]

local function distance(a, x, z)
	local dx, dz = math.max(a[1] - x, x - a[3], 0), math.max(a[2] - z, z - a[4], 0)
	return math.sqrt(dx * dx + dz * dz)
end

-- Altura del suelo jugable en el borde más cercano a (x, z), mirando un poco hacia dentro.
local function groundNear(a, x, z)
	if type(a[5]) == "number" then
		return a[5]
	end
	local px, pz = math.clamp(x, a[1] + 2, a[3] - 2), math.clamp(z, a[2] + 2, a[4] - 2)
	local best = -math.huge
	for dx = -12, 12, 6 do
		for dz = -12, 12, 6 do
			best = math.max(best, a[5](math.clamp(px + dx, a[1] + 2, a[3] - 2), math.clamp(pz + dz, a[2] + 2, a[4] - 2)))
		end
	end
	return best
end

-- Cortes de la rejilla en un eje: pasan por el contorno y, entre medias, cada `step`.
local function cuts(edges, step, from, to, wide)
	local list = {}
	for x = from, edges[1] - wide, wide do
		table.insert(list, x)
	end
	for i = 1, #edges - 1 do
		local n = math.max(1, math.round((edges[i + 1] - edges[i]) / step))
		for k = 0, n - 1 do
			table.insert(list, edges[i] + (edges[i + 1] - edges[i]) * k / n)
		end
	end
	for x = edges[#edges], to, wide do
		table.insert(list, x)
	end
	return list
end

-- Casilla (x0..x1, z0..z1): nil si no hay montaña, o { altura, plano, d, clave }.
local function cellAt(x0, z0, x1, z1)
	local x, z = (x0 + x1) / 2, (z0 + z1) / 2
	local d, touch = math.huge, math.huge
	for _, a in AREAS do
		if x > a[1] and x < a[3] and z > a[2] and z < a[4] then
			return nil
		end
		d = math.min(d, distance(a, x, z))
		local gx, gz = math.max(a[1] - x1, x0 - a[3], 0), math.max(a[2] - z1, z0 - a[4], 0)
		touch = math.min(touch, math.max(gx, gz))
	end
	if d > FAR then
		return nil
	end
	local plane = d < NEAR and 1 or d < MID and 2 or 3
	if z < -2140 and math.abs(x) < 770 and z > -3570 then
		return nil -- mar y colosos de la parcela de mechas
	end
	if plane > 1 and z < -2040 and math.abs(x) < 770 and z > -3570 then
		return nil
	end
	if plane == 1 then
		local ground = -math.huge
		for _, a in AREAS do
			if distance(a, x, z) < d + 40 then
				ground = math.max(ground, groundNear(a, x, z))
			end
		end
		local h = ground + 26 + math.floor(d / 18) * 6 + (math.noise(x / 42, z / 42, 3.7) + 0.5) * 12
		h = math.round(h / 2) * 2
		return { h, 1, touch, h }
	end
	-- Planos lejanos: bloques más grandes, con cumbres por ruido.
	local size = plane == 2 and 54 or 126
	local sx, sz = math.floor(x / size), math.floor(z / size)
	local peak = math.clamp(math.noise(sx * 0.63, sz * 0.63, plane * 5.1) + 0.5, 0, 1)
	local h
	if plane == 2 then
		h = 84 + math.floor((d - NEAR) / 47) * 10 + peak * 52
	else
		h = 168 + math.min(math.floor((d - MID) / 115), 3) * 22 + peak * 96
	end
	h = math.round(h / 4) * 4 + (sx + sz) % 2
	return { h, plane, touch, sx .. "," .. sz .. "," .. h }
end

------------------------------------------------------------------ PIEZAS
local function mountain(parts, x0, z0, x1, z1, cell, n)
	local h, plane, touch = cell[1], cell[2], cell[3]
	local w, d, cx, cz = x1 - x0, z1 - z0, (x0 + x1) / 2, (z0 + z1) / 2
	local fade = plane == 1 and 0 or plane == 2 and 0.3 or 0.58
	local solid = { Name = "Ground", CanCollide = plane == 1, CanQuery = plane == 1, CastShadow = plane == 1 and touch < 1 }
	local function tint(color)
		return color:Lerp(HAZE, fade)
	end
	local cap = plane == 1 and 2 or plane == 2 and 5 or 12
	local top = h > 236 and SNOW or h > 150 and light(Relief.ROCK, 0.1) or GRASS[n % 3 + 1]
	box(parts, w, cap, d, C(cx, h - cap / 2, cz), tint(top), solid)
	local band = plane == 1 and 3.4 or plane == 2 and 9 or 26
	box(parts, w - 0.2, band, d - 0.2, C(cx, h - cap - band / 2, cz), tint(h > 150 and dark(Relief.ROCK, 0.05) or Relief.SOIL), solid)
	local y = h - cap - band
	box(parts, w - 0.4, y - BASE, d - 0.4, C(cx, (y + BASE) / 2, cz), tint(n % 2 == 0 and Relief.ROCK or dark(Relief.ROCK, 0.07)), solid)
end

-- Cresta: uno o dos bloques más estrechos encima de la casilla, descentrados, para que la
-- silueta no quede cortada en plano. Devuelve el centro y la altura de lo más alto.
local function crest(parts, x0, z0, x1, z1, cell, n, rng)
	local h, plane = cell[1], cell[2]
	local fade = plane == 1 and 0 or 0.3
	local solid = { Name = "Ground", CanCollide = plane == 1, CanQuery = plane == 1, CastShadow = plane == 1 }
	local cx, cz, w, d = (x0 + x1) / 2, (z0 + z1) / 2, x1 - x0, z1 - z0
	local top = h
	local tiers = plane == 1 and (rng:NextNumber() < 0.8 and (rng:NextNumber() < 0.45 and 2 or 1) or 0)
		or (rng:NextNumber() < 0.7 and (rng:NextNumber() < 0.4 and 2 or 1) or 0)
	for _ = 1, tiers do
		local nw, nd = w * rng:NextNumber(0.42, 0.72), d * rng:NextNumber(0.42, 0.72)
		if nw < 4 or nd < 4 then
			break
		end
		local tall = plane == 1 and math.round(rng:NextNumber(4, 12) / 2) * 2 or math.round(rng:NextNumber(10, 26) / 2) * 2
		cx += rng:NextNumber(-1, 1) * (w - nw) / 2 * 0.8
		cz += rng:NextNumber(-1, 1) * (d - nd) / 2 * 0.8
		w, d = nw, nd
		local cap = plane == 1 and 1.6 or 4
		local grass = GRASS[(n + tiers) % 3 + 1]
		local capColor = top + tall > 236 and SNOW or top + tall > 150 and light(Relief.ROCK, 0.12) or grass
		box(parts, w - 0.2, tall - cap, d - 0.2, C(cx, top + (tall - cap) / 2, cz), dark(Relief.ROCK, rng:NextNumber(-0.04, 0.08)):Lerp(HAZE, fade), solid)
		box(parts, w, cap, d, C(cx, top + tall - cap / 2, cz), capColor:Lerp(HAZE, fade), solid)
		top += tall
	end
	return cx, cz, top
end

-- Contrafuertes de roca que rompen la pared, por el lado que da a lo jugable.
local function buttresses(parts, x0, z0, x1, z1, h, rng)
	for _, side in { { x0, (z0 + z1) / 2, -1, 0 }, { x1, (z0 + z1) / 2, 1, 0 }, { (x0 + x1) / 2, z0, 0, -1 }, { (x0 + x1) / 2, z1, 0, 1 } } do
		local px, pz = side[1] + side[3] * 1.2, side[2] + side[4] * 1.2
		for _, a in AREAS do
			if a ~= AREAS[3] and px > a[1] and px < a[3] and pz > a[2] and pz < a[4] and rng:NextNumber() < 0.7 then
				local ground = groundNear(a, px, pz)
				local tall = (h - ground) * rng:NextNumber(0.45, 0.7)
				local wide = rng:NextNumber(6, 12)
				local deep = rng:NextNumber(1.6, 3)
				local at = C(side[1] + side[3] * deep / 2, ground - 6 + (tall + 6) / 2, side[2] + side[4] * deep / 2)
				local along = side[3] ~= 0
				box(parts, along and deep or wide, tall + 6, along and wide or deep, at, light(Relief.ROCK, rng:NextNumber(0, 0.1)), { Name = "Ground", CanCollide = true })
				if rng:NextNumber() < 0.6 then -- repisa con hierba
					box(parts, along and deep + 0.8 or wide + 0.8, 1, along and wide + 0.8 or deep + 0.8, at * C(0, (tall + 6) / 2 + 0.4, 0), GRASS[2], { Name = "Ground", CanCollide = true })
				end
			end
		end
	end
end

-- Empalizada de troncos, más alta que cualquier salto.
function MapBorder.palisade(parent, from, to)
	local m = Props.group(parent, "Empalizada")
	local diff = to - from
	local n = math.round(diff.Magnitude / 3)
	local cf = CFrame.lookAt(from, to)
	local step = diff.Magnitude / n
	for i = 0, n do
		local h = 10 + i * 7 % 4 * 0.5
		local thick = i % 6 == 0 and 2.6 or 2.2
		box(m, thick, h + 3, step - 0.1, cf * C(0, h / 2 - 1.5, -step * i), Props.WOOD[i * 5 % 3 + 1], { CanCollide = true })
		box(m, thick - 0.9, 1.1, step - 1, cf * C(0, h + 0.5, -step * i), dark(Props.WOOD[i * 5 % 3 + 1], 0.12), { CanCollide = true })
	end
	for _, y in { 2.6, 7.4 } do
		box(m, 3, 0.9, diff.Magnitude, cf * C(0, y, -diff.Magnitude / 2), Props.BEAM, { CanCollide = true })
	end
	return m
end

------------------------------------------------------------------ MAR CON VIDA
local SEA = -8
local FOAM, SHALLOW = RGB(236, 246, 248), RGB(112, 172, 182)

-- Islote de roca en capas, con hierba, piedras y pinos.
local function islet(parent, pos, size, rng, bare)
	local m = Props.group(parent, "Islote")
	local y = SEA - 2
	for i, k in { 1, 0.8, 0.58 } do
		local h = i == 1 and 6 or 4
		local w = size * k
		box(m, w, h, w * 0.84, C(pos.X + (i - 1) * 1.5, y + h / 2, pos.Z - (i - 1)), i % 2 == 0 and Relief.ROCK or light(Relief.ROCK, 0.08), { CanCollide = true })
		box(m, w * 0.84 + 1.2, h * 0.7, w + 1.2, C(pos.X + (i - 1) * 1.5, y + h * 0.35, pos.Z - (i - 1)), dark(Relief.ROCK, 0.05), { CanCollide = true })
		y += h
	end
	local top = y
	local w = size * 0.58
	box(m, w + 0.6, 1, w * 0.84 + 0.6, C(pos.X + 3, top + 0.5, pos.Z - 2), GRASS[1], { CanCollide = true })
	box(parent, size + 8, 0.3, size * 0.84 + 8, C(pos.X, SEA + 0.15, pos.Z), FOAM, { Name = "Foam", CastShadow = false })
	local ground = top + 1
	for _, o in bare and {} or { V(-w * 0.25, 0, -w * 0.2), V(w * 0.22, 0, w * 0.18) } do
		Props.pine(m, V(pos.X + 3, ground, pos.Z - 2) + o, rng, rng:NextNumber(1.1, 1.5))
	end
	Props.boulder(m, V(pos.X - size * 0.38, SEA - 2 + 6, pos.Z + size * 0.3), rng, 3)
	return m, V(pos.X + 3, ground, pos.Z - 2)
end

local function lighthouse(parent, at)
	local m = Props.group(parent, "Faro")
	local y = at.Y
	for i = 0, 5 do
		local w = 9 - i * 0.6
		box(m, w, 5, w, C(at.X, y + 2.5, at.Z), i % 2 == 0 and RGB(240, 238, 232) or RGB(200, 70, 60), { CanCollide = true })
		y += 5
	end
	box(m, 8.6, 1, 8.6, C(at.X, y + 0.5, at.Z), Props.BEAM, { CanCollide = true }) -- galería
	for _, s in { -1, 1 } do
		box(m, 8.6, 1.4, 0.4, C(at.X, y + 1.7, at.Z + s * 4.1), dark(Props.BEAM, 0.2))
		box(m, 0.4, 1.4, 7.8, C(at.X + s * 4.1, y + 1.7, at.Z), dark(Props.BEAM, 0.2))
	end
	local lamp = box(m, 3.4, 3.4, 3.4, C(at.X, y + 2.7, at.Z), RGB(255, 236, 160), { Material = Enum.Material.Neon, CastShadow = false })
	local light1 = Instance.new("PointLight")
	light1.Color = RGB(255, 226, 150)
	light1.Range = 40
	light1.Parent = lamp
	box(m, 5, 1.4, 5, C(at.X, y + 5.1, at.Z), RGB(200, 70, 60), { CanCollide = true })
	box(m, 3, 1.4, 3, C(at.X, y + 6.5, at.Z), RGB(180, 60, 52))
	box(m, 3.4, 4, 0.3, C(at.X, at.Y + 2, at.Z - 4.6), Props.BEAM) -- puerta
end

-- Barca de remos y boya: se mecen en el cliente (atributo Mece).
local function boat(parent, at, turn)
	local m = Props.group(parent, "Barca")
	m:SetAttribute("Mece", true)
	local cf = C(at.X, SEA, at.Z) * CFrame.Angles(0, turn, 0)
	local wood = Props.WOOD[1]
	box(m, 4, 1.2, 10, cf * C(0, 0, 0), dark(wood, 0.1), { CanCollide = true })
	for _, s in { -1, 1 } do
		box(m, 0.6, 1.4, 10, cf * C(s * 2.2, 1.1, 0), wood, { CanCollide = true })
	end
	box(m, 4.8, 1.4, 0.6, cf * C(0, 1.1, 5.1), wood)
	box(m, 3.2, 1.4, 0.6, cf * C(0, 1.1, -5.1), wood)
	box(m, 3.8, 0.4, 1.4, cf * C(0, 1.3, 0), light(wood, 0.1))
	box(m, 0.4, 0.4, 7, cf * C(1.2, 1.7, 0.5), Props.BEAM) -- remo, sobre el banco
end

local function buoy(parent, at)
	local m = Props.group(parent, "Boya")
	m:SetAttribute("Mece", true)
	box(m, 2.6, 1.6, 2.6, C(at.X, SEA + 0.3, at.Z), RGB(220, 70, 60), { CanCollide = true })
	box(m, 1.8, 1.2, 1.8, C(at.X, SEA + 1.7, at.Z), RGB(240, 238, 232))
	box(m, 1, 1.4, 1, C(at.X, SEA + 3, at.Z), RGB(220, 70, 60))
	box(m, 0.6, 0.6, 0.6, C(at.X, SEA + 4, at.Z), RGB(255, 220, 120), { Material = Enum.Material.Neon, CastShadow = false })
end

function MapBorder.sea(parent)
	local rng = Random.new(77)
	local model = Instance.new("Model")
	model.Name = "MarConVida"
	model.Parent = parent
	-- Bajíos de agua clara y espuma contra el acantilado de la parcela.
	local water = { Name = "Water", CanCollide = true, CastShadow = false }
	for _, s in { -1, 1 } do
		box(model, 28, 0.2, 1120, C(s * 501, SEA + 0.1, -2700), SHALLOW, water)
		box(model, 3, 0.3, 1120, C(s * 488.5, SEA + 0.15, -2700), FOAM, { Name = "Foam", CastShadow = false })
	end
	box(model, 1012, 0.2, 28, C(0, SEA + 0.1, -3281), SHALLOW, water)
	box(model, 980, 0.3, 3, C(0, SEA + 0.15, -3268.5), FOAM, { Name = "Foam", CastShadow = false })
	local _, top = islet(model, V(586, 0, -2262), 30, rng, true)
	lighthouse(model, top)
	islet(model, V(-600, 0, -3440), 34, rng)
	islet(model, V(620, 0, -3330), 24, rng)
	boat(model, V(548, 0, -2300), 0.6)
	boat(model, V(-560, 0, -3380), -0.4)
	for _, p in { V(530, 0, -2420), V(540, 0, -3200), V(-530, 0, -3300), V(520, 0, -2160) } do
		buoy(model, p)
	end
	return model
end

------------------------------------------------------------------ MONTAJE
function MapBorder.build()
	local rng = Random.new(404)
	local model = Instance.new("Model")
	model.Name = "Montanas"
	model.Parent = workspace.Map
	local planes = {}
	for i, name in { "Cerca", "Sierra", "Horizonte" } do
		planes[i] = Instance.new("Model")
		planes[i].Name = name
		if i > 1 then
			planes[i].ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- siempre a la vista
		end
		planes[i].Parent = model
	end

	local xs, zs = {}, {}
	for _, a in AREAS do
		for _, x in { a[1], a[3] } do
			if not table.find(xs, x) then
				table.insert(xs, x)
			end
		end
		for _, z in { a[2], a[4] } do
			if not table.find(zs, z) then
				table.insert(zs, z)
			end
		end
	end
	table.sort(xs)
	table.sort(zs)
	xs = cuts({ -560, table.unpack(xs) }, 18, -1190, 0, 63)
	local right = { 480, 560 }
	while xs[#xs] >= 480 do
		table.remove(xs)
	end
	for _, x in cuts(right, 18, 9999, 1190, 63) do
		table.insert(xs, x)
	end
	local north, south = zs[1], zs[#zs]
	zs = cuts({ north - 72, table.unpack(zs) }, 18, north - 720, south + 640, 63)
	_ = south

	-- Casillas y fusión en rectángulos iguales.
	local cells = {}
	for i = 1, #xs - 1 do
		cells[i] = {}
		for j = 1, #zs - 1 do
			cells[i][j] = cellAt(xs[i], zs[j], xs[i + 1], zs[j + 1]) or false
		end
		if i % 12 == 0 then
			task.wait()
		end
	end
	local count = 0
	local pines = {} -- para no plantar dos pinos que se metan uno en otro
	for i = 1, #xs - 1 do
		for j = 1, #zs - 1 do
			local cell = cells[i][j]
			if cell then
				local far = cell[2] > 1
				local function same(a, b)
					local other = cells[a] and cells[a][b]
					return other and other[2] == cell[2] and other[4] == cell[4] and (far or (other[3] < 1) == (cell[3] < 1))
				end
				local w, d = 1, 1
				while w < (far and 99 or 2) and same(i + w, j) do
					w += 1
				end
				while d < (far and 99 or 2) do
					local whole = true
					for k = 0, w - 1 do
						whole = whole and same(i + k, j + d)
					end
					if not whole then
						break
					end
					d += 1
				end
				for a = i, i + w - 1 do
					for b = j, j + d - 1 do
						cells[a][b] = false
					end
				end
				count += 1
				local x0, z0, x1, z1 = xs[i], zs[j], xs[i + w], zs[j + d]
				mountain(planes[cell[2]], x0, z0, x1, z1, cell, count)
				local px, pz, peak = (x0 + x1) / 2, (z0 + z1) / 2, cell[1]
				if cell[2] < 3 then
					px, pz, peak = crest(planes[cell[2]], x0, z0, x1, z1, cell, count, rng)
				end
				if cell[3] < 1 then
					buttresses(planes[1], x0, z0, x1, z1, cell[1], rng)
					box(planes[1], x1 - x0 - 1.4, 60, z1 - z0 - 1.4, C((x0 + x1) / 2, cell[1] + 30, (z0 + z1) / 2), SNOW, {
						Name = "Limit", Transparency = 1, CanCollide = true, CanQuery = false, CanTouch = false, CastShadow = false,
					})
				elseif cell[2] == 1 and rng:NextNumber() < 0.35 then
					local k = rng:NextNumber(1.1, 1.7)
					local at = V(px + rng:NextNumber(-1, 1), peak, pz + rng:NextNumber(-1, 1))
					local free = true
					for _, other in pines do
						free = free and (V(other.X, 0, other.Z) - V(at.X, 0, at.Z)).Magnitude > 16
					end
					if free then
						table.insert(pines, at)
						Props.pine(planes[1], at, rng, k)
					end
				end
				if count % 120 == 0 then
					task.wait()
				end
			end
		end
	end

	MapBorder.sea(model)
	-- El hueco de las Islas Flotantes: empalizada en el borde del acantilado.
	MapBorder.palisade(planes[1], V(57, 40, -1604), V(57, 40, -1678))
	MapBorder.palisade(planes[1], V(57, 40, -1702), V(57, 40, -1818))
	MapBorder.palisade(planes[1], V(62, 40, -1826), V(268, 40, -1826))
	return model
end

return MapBorder
