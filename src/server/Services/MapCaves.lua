-- Suelo del Subsuelo (la mina a cielo abierto, la región morada): relieve con el estilo
-- natural en lugar de una losa plana. Las cuatro zonas, la avenida y los caminos a las
-- puertas quedan llanos a -40; alrededor el suelo sube en escalones de 4 hasta peñas
-- de roca violeta, con charcas de agua luminosa, musgo, setas y cristales.
-- Dos senderos suben a miradores: uno al noroeste y otro a un balcón al este.
local Models = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Models)
local Props = require(script.Parent.MapProps)
local Wild = require(script.Parent.MapWild)
local Relief = require(script.Parent.MapRelief)

local box, light = Models.box, Models.light
local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB

local MapCaves = {}

local TOP = -40
local X0, X1, Z0, Z1 = -248, 248, -1476, -724
local WATER = -40.6

local COLORS = {
	floor = RGB(120, 98, 150), floor2 = RGB(112, 92, 140), moss = RGB(92, 112, 122), moss2 = RGB(86, 104, 116),
	dirt = RGB(158, 136, 176), crag = RGB(92, 74, 112), crag2 = RGB(101, 82, 122), bed = RGB(64, 54, 92),
}
local CRYSTALS = { RGB(176, 72, 255), RGB(90, 220, 255), RGB(255, 120, 200) }

-- { x, z, medio ancho, medio fondo, altura, disco? }
local FLATS = {
	{ 0, -1100, 40, 376, TOP },            -- avenida, escalera y puestos
	{ -160, -1030, 78, 78, TOP }, { 160, -1030, 78, 78, TOP },
	{ -160, -1270, 78, 78, TOP }, { 160, -1270, 78, 78, TOP },
	{ -150, -862, 11, 10, TOP + 12 },      -- mirador del noroeste
	{ 168, -790, 13, 11, TOP + 16 },       -- balcón del este
	{ 112, -846, 22, 22, TOP, true },      -- orilla de la charca grande
	{ -100, -1404, 18, 18, TOP, true },    -- orilla de la charca del fondo
}
local PATHS = {
	{ 7, { { -96, -1030, TOP }, { 96, -1030, TOP } } },
	{ 7, { { -96, -1270, TOP }, { 96, -1270, TOP } } },
	{ 4, { { -40, -790, TOP }, { -70, -808, TOP + 2 }, { -102, -828, TOP + 6 }, { -132, -848, TOP + 10 }, { -150, -858, TOP + 12 } } },
	{ 4, { { 40, -900, TOP }, { 84, -896, TOP + 4 }, { 124, -872, TOP + 8 }, { 150, -830, TOP + 12 }, { 166, -798, TOP + 16 } } },
}
local PONDS = { { 112, -846, 16 }, { -100, -1404, 12 } }

local function sample(x, z)
	local wobble = math.noise(x / 11, z / 11, 5.1)
	local inside, total, sum, near = nil, 0, 0, math.huge
	local function add(d, h)
		local w = 1 / (d + 2) ^ 3
		total += w
		sum += w * h
		near = math.min(near, d)
	end
	for _, f in FLATS do
		local d = Relief.flatDistance(f, x, z)
		add(d, f[5])
		if d == 0 then
			inside = f[5]
		end
	end
	local onPath, pathHeight
	for _, path in PATHS do
		local d, h = Relief.along(path[2], x, z)
		add(math.max(0, d - path[1] - 2), h)
		if d < path[1] + wobble * 2 then
			onPath, pathHeight = true, h
		end
	end
	for _, p in PONDS do
		if math.sqrt((x - p[1]) ^ 2 + (z - p[2]) ^ 2) - p[3] < wobble * 3 then
			return TOP - 2, "bed", 0
		end
	end
	local patch = math.noise(x / 40, z / 40, 8.3)
	if inside then
		return inside, patch > 0.15 and "floor2" or "floor", 0
	elseif onPath then
		return math.round(pathHeight), "dirt", 0
	end
	-- Monte: sube en escalones al alejarse de lo llano y más aún junto a las paredes.
	local edge = math.min(x - X0, X1 - x, z - Z0, Z1 - z)
	local lift = math.clamp((near - 8) / 34, 0, 1) * (6 + 16 * (math.noise(x / 70, z / 70, 2.7) + 0.45))
	lift += math.clamp((near - 6) / 14, 0, 1) * math.clamp((40 - edge) / 30, 0, 1) * 10
	lift += math.noise(x / 22, z / 22, 6.6) * 2.2 * math.clamp((near - 10) / 10, 0, 1)
	local steps = math.max(0, math.floor(lift / 4))
	local height = math.round(sum / total) + steps * 4
	if steps >= 3 then
		return height, patch > 0 and "crag" or "crag2", near
	end
	if math.noise(x / 34, z / 34, 4.4) > 0.18 then
		return height, patch > 0 and "moss" or "moss2", near
	end
	return height, patch > 0.15 and "floor2" or "floor", near
end

local grid

function MapCaves.heightAt(x, z)
	return grid and grid:heightAt(x, z) or TOP
end

local function decorate(model, rng)
	local nature = Instance.new("Model")
	nature.Name = "Vegetacion"
	nature.Parent = model
	grid:scatter(rng, 14, function(p, kind, near, roll)
		if near <= 6 or kind == "bed" or kind == "dirt" then
			return
		end
		local color = CRYSTALS[rng:NextInteger(1, #CRYSTALS)]
		if kind == "crag" or kind == "crag2" then
			if roll < 0.4 and grid:isFlat(p.X, p.Z, 4) then
				Models.crystal(nature, p, color, rng, roll < 0.12 and grid:isFlat(p.X, p.Z, 8))
			end
		elseif kind == "moss" or kind == "moss2" then
			if roll < 0.08 and near > 12 and grid:isFlat(p.X, p.Z, 8) then
				Wild.mushroom(nature, p, rng:NextNumber(8, 12), rng:NextNumber(0.45, 0.6), roll < 0.04 and RGB(150, 110, 220) or RGB(96, 196, 220))
			elseif roll < 0.3 and grid:isFlat(p.X, p.Z, 4) then
				Wild.ring(nature, p, rng, RGB(170, 120, 230))
			end
		elseif roll < 0.14 and grid:isFlat(p.X, p.Z, 4) then
			Models.crystal(nature, p, color, rng)
		end
	end)
	-- Cristales luminosos en la orilla de las charcas.
	for _, pond in PONDS do
		for i = 0, 5 do
			local angle = i / 6 * math.pi * 2 + 0.4
			local r = pond[3] + 3
			local x, z = pond[1] + math.cos(angle) * r, pond[2] + math.sin(angle) * r
			local at = V(x, grid:heightAt(x, z), z)
			if grid:isFlat(x, z, 4) then
				Models.crystal(nature, at, CRYSTALS[i % 3 + 1], rng)
			end
		end
		local glow = box(model, 2, 0.4, 2, C(pond[1], WATER - 1.2, pond[2]), RGB(200, 160, 255), {
			Name = "LuzCharca", Material = Enum.Material.Neon, CastShadow = false,
		})
		local light0 = Instance.new("PointLight")
		light0.Color, light0.Range, light0.Brightness = RGB(190, 140, 255), pond[3] * 1.6, 1.2
		light0.Parent = glow
	end
end

-- Banco y farol en los dos miradores.
local function lookouts(model)
	for _, f in { FLATS[6], FLATS[7] } do
		local at = V(f[1], f[5], f[2])
		Props.bench(model, CFrame.lookAt(at + V(0, 0, -4), at + V(0, 0, -14)))
		Props.lamp(model, C(at + V(-f[3] + 3, 0, f[4] - 3)) * A(0, math.rad(90), 0))
	end
end

function MapCaves.build(model)
	local rng = Random.new(5150)
	grid = Relief.new({
		x0 = X0, x1 = X1, z0 = Z0, z1 = Z1, base = TOP - 4, water = WATER, sample = Relief.railBed(sample),
		colors = COLORS, soil = RGB(98, 80, 120), rock = RGB(84, 70, 104),
		waterColor = RGB(150, 104, 236), waterTransparency = 0.2,
	})
	local floor = Instance.new("Model")
	floor.Name = "SueloSubsuelo"
	floor.Parent = model
	-- Losa de fondo y las tiras junto a las paredes (la rejilla va de 4 en 4).
	box(floor, X1 - X0, 4, Z1 - Z0, C(0, TOP - 6, (Z0 + Z1) / 2), COLORS.bed, { Name = "Ground", CanCollide = true, CastShadow = false })
	for _, s in { -1, 1 } do
		box(floor, 2, 4, Z1 - Z0 + 8, C(s * 249, TOP - 2, (Z0 + Z1) / 2), COLORS.floor2, { Name = "Ground", CanCollide = true, CastShadow = false })
	end
	box(floor, X1 - X0, 4, 4, C(0, TOP - 2, Z0 - 2), COLORS.floor2, { Name = "Ground", CanCollide = true, CastShadow = false })
	box(floor, X1 - X0, 4, 4, C(0, TOP - 2, Z1 + 2), COLORS.floor2, { Name = "Ground", CanCollide = true, CastShadow = false })
	grid:terrain(floor)
	lookouts(floor)
	decorate(floor, rng)
	return floor
end

return MapCaves
