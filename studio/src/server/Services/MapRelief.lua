-- Relieve del estilo natural. Cada región es una rejilla de casillas de 4 studs con su
-- altura y su tipo de suelo; las casillas iguales se juntan en losas grandes.
--   local g = Relief.new({ x0, x1, z0, z1, base, sample, water })
--     sample(x, z) -> altura, tipo de suelo, distancia a lo llano (0 = no plantar ahí)
--     base = cara de arriba del zócalo; water = nivel del agua de las casillas "bed"
--   g:heightAt(x, z), g:at(x, z) -> altura, tipo, distancia; g:isFlat(x, z, alcance)
--   g:terrain(modelo), g:plinth(modelo, capas), g:scatter(rng, paso, función)
local Models = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Models)

local box, dark, light = Models.box, Models.dark, Models.light
local C, V, RGB = CFrame.new, Vector3.new, Color3.fromRGB

local CELL = 4

local Relief = {}
Relief.__index = Relief
Relief.CELL = CELL

-- Colores del suelo, todos apagados y de la misma familia.
Relief.GROUND = {
	grass = RGB(122, 156, 84), grass2 = RGB(113, 147, 79), meadow = RGB(134, 163, 90),
	dirt = RGB(172, 142, 102), dirt2 = RGB(160, 131, 94),
	stone = RGB(168, 162, 150), stone2 = RGB(156, 150, 139), bed = RGB(146, 132, 106),
	sand = RGB(216, 196, 150), sand2 = RGB(208, 187, 142), crag = RGB(150, 145, 135), crag2 = RGB(141, 136, 127),
}
local GROUND = Relief.GROUND
Relief.SOIL, Relief.ROCK = RGB(132, 104, 76), RGB(136, 131, 123)
local SOIL, ROCK = Relief.SOIL, Relief.ROCK

-- Suelos finos (caminos, agua): su losa es más gruesa para que no asome la tierra.
local THICK = { dirt = 2, dirt2 = 2, stone = 2, stone2 = 2, bed = 2, crag = 3, crag2 = 3 }

------------------------------------------------------------------ MEDIDAS
-- Distancia de un punto a una línea quebrada { {x, z, altura}, ... } y altura en ese punto.
function Relief.along(points, x, z)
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

-- Distancia a un sitio llano { x, z, medio ancho, medio fondo, altura, disco? }.
function Relief.flatDistance(f, x, z)
	local dx, dz = math.abs(x - f[1]), math.abs(z - f[2])
	if f[6] then
		return math.max(0, math.sqrt(dx * dx + dz * dz) - f[3])
	end
	dx, dz = math.max(0, dx - f[3]), math.max(0, dz - f[4])
	return math.sqrt(dx * dx + dz * dz)
end

-- Lecho de la vía de las vagonetas: envuelve el sample de una región para que el suelo, en
-- una franja a cada lado de la vía, quede a una altura fija por debajo del raíl. Así el
-- balasto (cara de arriba a raíl - 0,8; capa ancha a raíl - 1,4) siempre asoma por encima
-- del suelo, sin quedar medio enterrado ni con caras al mismo nivel que la hierba. Donde la
-- vía va alta (caballetes, bajadas) el suelo natural se queda como está.
local RAIL_BED = 11.5 -- distancia al eje de la vía (centro de casilla) que se allana
function Relief.railBed(sample)
	local Rails = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Config.Rails)
	return function(x, z)
		local height, kind, near = sample(x, z)
		local d, rail = Rails.near(x, z)
		if rail and d < RAIL_BED and kind ~= "bed" then
			local bed = math.floor(rail - 1.6) -- entero: las casillas van en escalones de 1
			if height > bed - 3 then -- por debajo de eso la vía va en caballete
				return bed, kind, 0
			end
		end
		return height, kind, near
	end
end

------------------------------------------------------------------ REJILLA
function Relief.new(o)
	local g = setmetatable(o, Relief)
	g.cols, g.rows = (g.x1 - g.x0) / CELL, (g.z1 - g.z0) / CELL
	g.heights, g.kinds, g.nears = {}, {}, {}
	for i = 0, g.cols - 1 do
		g.heights[i], g.kinds[i], g.nears[i] = {}, {}, {}
		for j = 0, g.rows - 1 do
			g.heights[i][j], g.kinds[i][j], g.nears[i][j] = g.sample(g.x0 + (i + 0.5) * CELL, g.z0 + (j + 0.5) * CELL)
		end
	end
	return g
end

function Relief:cell(x, z)
	return math.clamp(math.floor((x - self.x0) / CELL), 0, self.cols - 1), math.clamp(math.floor((z - self.z0) / CELL), 0, self.rows - 1)
end

function Relief:heightAt(x, z)
	local i, j = self:cell(x, z)
	return self.heights[i][j]
end

function Relief:at(x, z)
	local i, j = self:cell(x, z)
	return self.heights[i][j], self.kinds[i][j], self.nears[i][j]
end

-- ¿Es llano el cuadrado alrededor de un punto?
function Relief:isFlat(x, z, reach)
	local h = self:heightAt(x, z)
	for dx = -reach, reach, CELL do
		for dz = -reach, reach, CELL do
			if self:heightAt(x + dx, z + dz) ~= h then
				return false
			end
		end
	end
	return true
end

-- Recorre la región a saltos con algo de azar: fn(punto en el suelo, tipo, distancia, azar).
function Relief:scatter(rng, step, fn)
	for gx = self.x0 + 8, self.x1 - 8, step do
		for gz = self.z0 + 8, self.z1 - 8, step do
			local x = math.floor((gx + rng:NextNumber(-5, 5)) / CELL) * CELL + 2
			local z = math.floor((gz + rng:NextNumber(-5, 5)) / CELL) * CELL + 2
			local h, kind, near = self:at(x, z)
			fn(V(x, h, z), kind, near, rng:NextNumber())
		end
		task.wait()
	end
end

------------------------------------------------------------------ CONSTRUCCIÓN
-- Junta casillas iguales en rectángulos. keyOf(i, j) devuelve la clave o nil.
local function merge(g, keyOf, emit)
	local used = {}
	for i = 0, g.cols - 1 do
		used[i] = {}
	end
	for j = 0, g.rows - 1 do
		for i = 0, g.cols - 1 do
			local key = not used[i][j] and keyOf(i, j)
			if key then
				local w = 1
				while i + w < g.cols and w < 40 and not used[i + w][j] and keyOf(i + w, j) == key do
					w += 1
				end
				local d = 1
				while j + d < g.rows and d < 40 do
					local whole = true
					for k = 0, w - 1 do
						if used[i + k][j + d] or keyOf(i + k, j + d) ~= key then
							whole = false
							break
						end
					end
					if not whole then
						break
					end
					d += 1
				end
				for a = 0, w - 1 do
					for b = 0, d - 1 do
						used[i + a][j + b] = true
					end
				end
				emit(i, j, w, d)
			end
		end
	end
end

local function lowestAround(g, i, j, w, d)
	local low = math.huge
	local function look(a, b)
		if a < 0 or b < 0 or a >= g.cols or b >= g.rows then
			low = math.min(low, g.base)
		else
			low = math.min(low, g.heights[a][b])
		end
	end
	for a = i, i + w - 1 do
		look(a, j - 1)
		look(a, j + d)
	end
	for b = j, j + d - 1 do
		look(i - 1, b)
		look(i + w, b)
	end
	return low
end

function Relief:terrain(model)
	local count = 0
	local colors, soil, rock = self.colors or GROUND, self.soil or SOIL, self.rock or ROCK
	merge(self, function(i, j)
		return self.kinds[i][j] .. self.heights[i][j]
	end, function(i, j, w, d)
		local kind, top = self.kinds[i][j], self.heights[i][j]
		local low = lowestAround(self, i, j, w, d)
		local cx, cz = self.x0 + (i + w / 2) * CELL, self.z0 + (j + d / 2) * CELL
		local sx, sz = w * CELL, d * CELL
		local skin = math.min(top - self.base, THICK[kind] or 1.4)
		box(model, sx, skin, sz, C(cx, top - skin / 2, cz), colors[kind], { Name = "Ground", CanCollide = true, CastShadow = top - low > 2 })
		-- Talud: tierra bajo la hierba y piedra en los escalones altos.
		local y = top - skin
		local floor = math.max(self.base, low - 1)
		if y > floor then
			local drop = y - floor
			local band = (kind == "crag" or kind == "crag2") and 0 or drop > 6 and 2.6 or drop
			if band > 0 then
				box(model, sx - 0.3, band, sz - 0.3, C(cx, y - band / 2, cz), (i + j) % 2 == 0 and soil or light(soil, 0.05), { Name = "Ground", CanCollide = true })
			end
			if drop > band then
				box(model, sx - 0.7, drop - band, sz - 0.7, C(cx, y - band - (drop - band) / 2, cz), (i + j) % 2 == 0 and rock or dark(rock, 0.05), { Name = "Ground", CanCollide = true })
			end
		end
		count += 1
		if count % 250 == 0 then
			task.wait()
		end
	end)
	merge(self, function(i, j)
		return self.kinds[i][j] == "bed" and "agua" or nil
	end, function(i, j, w, d)
		box(model, w * CELL, 1.4, d * CELL, C(self.x0 + (i + w / 2) * CELL, self.water - 0.7, self.z0 + (j + d / 2) * CELL), self.waterColor or RGB(104, 154, 164), {
			Name = "Stream", Transparency = self.waterTransparency or 0.28, CastShadow = false, Reflectance = 0.04,
		})
	end)
end

-- Zócalo de roca de la región, en bandas, hasta bajo el mar.
function Relief:plinth(model, layers)
	local cx, cz, w, d = (self.x0 + self.x1) / 2, (self.z0 + self.z1) / 2, self.x1 - self.x0, self.z1 - self.z0
	local y = self.base
	for i, h in layers do
		local out = (i - 1) * 1.6
		box(model, w + out * 2, h, d + (i > 2 and 0 or out) * 2, C(cx, y - h / 2, cz), i % 2 == 0 and ROCK or light(ROCK, 0.07), { Name = "Ground", CanCollide = true })
		y -= h
	end
end

return Relief
