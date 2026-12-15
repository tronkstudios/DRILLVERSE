-- Construye el mundo abierto con el estilo natural de la Pradera (MapRelief + MapProps):
-- relieve escalonado en casillas de 4, caminos de tierra, río con puentes, lago con
-- ruinas, nueve biomas con su vegetación y su paleta, cuevas con jefe y las zonas de
-- extracción. Sin caminos ni campamentos: las rocas y los enemigos los pone el juego al azar.
-- El mapa se guarda en Workspace.Map (atributo Version = World.VERSION). Para rehacerlo:
--   require(game.ServerScriptService.Server.Services.WorldBuilder).build()
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local World = require(Shared.Config.World)
local Fields = require(Shared.Config.Fields)
local Models = require(Shared.Models)
local Settle = require(Shared.Settle)
local Layout = require(Shared.World.WorldLayout)
local Relief = require(script.Parent.MapRelief)
local Props = require(script.Parent.MapProps)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local SOLID = { CanCollide = true }
local SOFT = { CastShadow = false }
local NEON = { Material = Enum.Material.Neon, CastShadow = false }
local STONE, BEAM, IRON, WOOD = Props.STONE, Props.BEAM, Props.IRON, Props.WOOD

local X0, X1, Z0, Z1 = World.X0, World.X1, World.Z0, World.Z1
local S = World.SCALE
local CELL = Relief.CELL
local BASE = -8

local WorldBuilder = {}

------------------------------------------------------------------ PALETA
-- Las de la Pradera y, para cada bioma, sus propios tonos apagados.
local COLORS = table.clone(Relief.GROUND)
for kind, color in {
	forest = RGB(84, 118, 70), forest2 = RGB(76, 108, 64), moss = RGB(96, 126, 74),
	bog = RGB(110, 118, 78), bog2 = RGB(100, 108, 72), mud = RGB(118, 98, 74),
	beach = RGB(226, 206, 156), beach2 = RGB(216, 196, 148), dune = RGB(214, 182, 128),
	mycel = RGB(118, 150, 136), mycel2 = RGB(108, 140, 128), spore = RGB(150, 128, 160),
	ochre = RGB(206, 166, 116), ochre2 = RGB(196, 156, 108), redrock = RGB(178, 120, 90), redrock2 = RGB(166, 110, 82),
	snow = RGB(234, 238, 242), snow2 = RGB(222, 228, 236), tundra = RGB(146, 158, 138), tundra2 = RGB(136, 150, 132),
	ash = RGB(92, 86, 86), ash2 = RGB(82, 78, 80), basalt = RGB(62, 58, 62), basalt2 = RGB(70, 64, 66),
	lilac = RGB(184, 174, 214), lilac2 = RGB(174, 164, 206), quartz = RGB(216, 212, 232), quartz2 = RGB(204, 200, 222),
	riverbed = RGB(146, 132, 106), swampbed = RGB(84, 78, 60), lagoonbed = RGB(212, 196, 150), lavabed = RGB(60, 40, 36),
} do
	COLORS[kind] = color
end
-- Tres tonos de suelo por bioma (claro, normal, oscuro) y dos de roca para lo empinado.
local TONES = {
	meadow = { "meadow", "grass", "grass2", rock = { "crag", "crag2" } },
	forest = { "moss", "forest", "forest2", rock = { "crag", "crag2" } },
	swamp = { "bog", "bog", "bog2", rock = { "mud", "crag2" } },
	beach = { "beach", "beach", "beach2", rock = { "sand", "crag" } },
	mushroom = { "mycel", "mycel", "mycel2", rock = { "spore", "crag2" } },
	desert = { "dune", "ochre", "ochre2", rock = { "redrock", "redrock2" } },
	snow = { "tundra", "tundra", "tundra2", rock = { "crag", "crag2" } },
	volcano = { "ash", "ash", "ash2", rock = { "basalt", "basalt2" } },
	crystal = { "lilac", "lilac", "lilac2", rock = { "quartz", "quartz2" } },
}
local HILLS = { meadow = 1, forest = 1.15, swamp = 0.35, beach = 0.4, mushroom = 1.1, desert = 1.3, snow = 1.7, volcano = 1.2, crystal = 1.4 }
-- Agua de cada cauce: color, transparencia y si brilla (lava).
local WATERS = {
	riverbed = { RGB(104, 154, 164), 0.28 },
	swampbed = { RGB(96, 116, 84), 0.18 },
	lagoonbed = { RGB(86, 196, 200), 0.3 },
	lavabed = { RGB(255, 120, 40), 0, true },
}

------------------------------------------------------------------ RELIEVE
local LAKE, ISLAND, LAGOON, VOLCANO = Layout.LAKE, Layout.ISLAND, Layout.LAGOON, Layout.VOLCANO

-- Altura, tipo de suelo y distancia a lo llano (0 = no plantar ahí) de un punto.
local function sample(x, z)
	local wobble = math.noise(x / 11, z / 11, 7.3)
	local total, sum, near = 0, 0, math.huge
	local function add(d, h)
		local w = 1 / (d + 2) ^ 3
		total += w
		sum += w * h
		near = math.min(near, d)
	end
	local inside
	for i, f in Layout.FLATS do
		local d = Layout.flatDistance(f, x, z)
		add(d, f[5])
		if d == 0 then
			inside = { f[5], i }
		end
	end

	-- Islote, lago, laguna, mar y río.
	local island = math.sqrt((x - ISLAND[1]) ^ 2 + (z - ISLAND[2]) ^ 2) - ISLAND[3]
	if island < wobble * 2 then
		return 2, island < -6 and ((math.floor(x / 8) + math.floor(z / 8)) % 2 == 0 and "stone" or "stone2") or "grass", 0
	end
	local lake = math.sqrt((x - LAKE[1]) ^ 2 + (z - LAKE[2]) ^ 2) - LAKE[3]
	local lagoon = math.sqrt((x - LAGOON[1]) ^ 2 + (z - LAGOON[2]) ^ 2) - LAGOON[3]
	local dr, hr = Layout.along(Layout.RIVER, x, z)
	add(math.max(0, dr - Layout.RIVER_HALF - 3), hr)
	local widen = math.clamp((40 - hr) / 40, 0, 1) * 2
	if lake < wobble * 5 then
		return -2, "riverbed", 0
	elseif lagoon < wobble * 6 then
		return -2, "lagoonbed", 0
	elseif dr < Layout.RIVER_HALF + widen + wobble * 2 then
		return math.round(hr) - 2, "riverbed", 0
	end

	local region = World.Regions[Layout.regionAt(x, z)]
	local key = region.key
	local tones = TONES[key]
	local patch = math.noise(x / 64, z / 64, 2.1)
	local tone = patch > 0.16 and tones[1] or patch < -0.2 and tones[3] or tones[2]
	-- La playa acaba en el mar por el este.
	if key == "beach" and World.X1 - x < Layout.SEA + wobble * 10 then
		return World.X1 - x < Layout.SEA - 14 and -2 or 1, World.X1 - x < Layout.SEA - 14 and "lagoonbed" or "beach", 0
	end
	if inside then
		if inside[2] <= #World.EXTRACTS then -- zona de extracción: losas en el centro
			local f = Layout.FLATS[inside[2]]
			local r = math.sqrt((x - f[1]) ^ 2 + (z - f[2]) ^ 2)
			if r < 17 + wobble * 2 then
				return inside[1], (math.floor(x / 8) + math.floor(z / 8)) % 2 == 0 and "stone" or "stone2", 0
			end
		end
		return inside[1], tone, 0
	end

	-- Claros y espesura: hace de "distancia a lo llano" para la vegetación (0 = claro pelado).
	local glade = math.noise(x / 170, z / 170, 12.4)
	local wild = glade < -0.2 and 3 or math.clamp(8 + (glade + 0.2) * 90, 8, 60)

	-- Charcas del pantano.
	if key == "swamp" and near > 30 and math.noise(x / 30, z / 30, 6.6) > 0.02 then
		return math.max(0, math.round(sum / total / 4) * 4) - 2, "swampbed", 0
	end

	-- Terreno natural: lomas anchas en terrazas de 4 (se suben saltando), macizos donde toca
	-- y una sierra en el borde. Cerca de un sitio llano se funde con su altura.
	local northEdge = math.abs(x) < 64 and math.huge or (z - Z0)
	local eastEdge = key == "beach" and math.huge or (X1 - x)
	local edge = math.min(x - X0, eastEdge, Z1 - z, northEdge)
	local hills = HILLS[key]
	local lift = math.noise(x / 260, z / 260, 4.7) * 16 * hills + math.noise(x / 95, z / 95, 9.1) * 4
	lift += math.max(0, math.noise(x / 420, z / 420, 1.3) - 0.24) * 170 * hills -- macizos
	if key == "desert" then -- dunas suaves
		lift += math.max(0, math.noise(x / 30, z / 70, 1.9)) * 6
	end
	local wall = math.clamp((76 - edge) / 60, 0, 1)
	lift += wall * wall * 58
	local flat = sum / total
	local blend = math.clamp((near - 4) / 44, 0, 1)
	blend = blend * blend * (3 - 2 * blend)
	local height = math.max(2, math.round((flat + (Layout.baseHeight(x, z) + lift - flat) * blend) / 4) * 4)
	near = wild

	-- Volcán: cono en escalones con cráter de lava y coladas.
	local dv = math.sqrt((x - VOLCANO[1]) ^ 2 + (z - VOLCANO[2]) ^ 2)
	if dv < VOLCANO[3] then
		local cone = math.floor(VOLCANO[4] * (1 - dv / VOLCANO[3]) ^ 1.15 / 4) * 4
		if dv < VOLCANO[5] then
			return VOLCANO[4] - 18, "lavabed", 0
		end
		local flow = math.abs(math.noise(x / 26, z / 26, 4.4))
		if flow < 0.035 and dv > VOLCANO[5] + 6 and cone > 12 then
			return math.max(height, cone) - 2, "lavabed", 0
		end
		if cone > height then
			return cone, cone > 30 and (patch > 0 and "basalt" or "basalt2") or tone, near + 4
		end
	end
	if key == "volcano" and near > 14 and math.noise(x / 46, z / 46, 3.3) > 0.5 then
		return height - 2, "lavabed", 0 -- charcos de lava
	end

	if key == "snow" and height >= 40 then
		return height, patch > 0 and "snow" or "snow2", near
	elseif wall > 0.45 or (key == "desert" and lift > 16 and wobble > -0.3) or (key == "crystal" and lift > 22) then
		local rock = tones.rock
		if wall > 0.45 and key ~= "desert" and key ~= "volcano" and key ~= "crystal" then
			rock = { "crag", "crag2" }
		end
		return height, patch > 0 and rock[1] or rock[2], near + 4
	end
	return height, tone, near
end

-- Rejilla del relieve. Cada casilla se calcula la primera vez que se pide: construir el
-- mapa las recorre todas, pero un servidor con el mapa ya guardado solo calcula las que
-- pisan jugadores, rocas y enemigos, y arranca al momento.
local grid
function WorldBuilder.grid()
	if grid then
		return grid
	end
	local g = { x0 = X0, x1 = X1, z0 = Z0, z1 = Z1, base = BASE, water = -1000, sample = sample, colors = COLORS }
	g.cols, g.rows = (X1 - X0) / CELL, (Z1 - Z0) / CELL
	local heights, kinds, nears = {}, {}, {}
	local function fill(i, j)
		local h, k, n = sample(X0 + (i + 0.5) * CELL, Z0 + (j + 0.5) * CELL)
		rawset(heights[i], j, h)
		rawset(kinds[i], j, k)
		rawset(nears[i], j, n)
	end
	local function lazy(store)
		return setmetatable(store, { __index = function(rows, i)
			if type(i) ~= "number" or i < 0 or i >= g.cols then
				return nil
			end
			local row = setmetatable({}, { __index = function(self, j)
				if type(j) ~= "number" or j < 0 or j >= g.rows then
					return nil
				end
				fill(i, j)
				return rawget(self, j)
			end })
			rawset(rows, i, row)
			return row
		end })
	end
	g.heights, g.kinds, g.nears = lazy(heights), lazy(kinds), lazy(nears)
	grid = setmetatable(g, Relief) :: any
	return grid
end

-- Altura del suelo. y (opcional): si va por el cielo, la de la isla que tenga debajo.
function WorldBuilder.heightAt(x, z, y)
	if y and y > World.Sky.CLOUD_BOTTOM then
		local island = Layout.skyIslandAt(x, z, y)
		if island then
			return island.y
		end
	end
	if x < X0 or x >= X1 or z < Z0 or z >= Z1 then
		return World.MECHA_FLOOR + 1
	end
	local h, kind = WorldBuilder.grid():at(x, z)
	if WATERS[kind] then
		return h + 1.6 -- la superficie del agua
	end
	return h
end

local function ground(x, z)
	return V(x, WorldBuilder.grid():heightAt(x, z), z)
end

-- Agua, charcas, laguna y lava: losas encima de cada tramo de cauce.
local function water(model)
	local g = WorldBuilder.grid()
	local used = {}
	for i = 0, g.cols - 1 do
		used[i] = {}
	end
	local count = 0
	for j = 0, g.rows - 1 do
		for i = 0, g.cols - 1 do
			local kind = g.kinds[i][j]
			local look = WATERS[kind]
			if not used[i][j] and look then
				local h = g.heights[i][j]
				local function same(a, b)
					return not used[a][b] and g.kinds[a][b] == kind and g.heights[a][b] == h
				end
				local w = 1
				while i + w < g.cols and w < 40 and same(i + w, j) do
					w += 1
				end
				local d = 1
				while j + d < g.rows and d < 40 do
					local whole = true
					for k = 0, w - 1 do
						if not same(i + k, j + d) then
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
				local part = box(model, w * CELL, 1.4, d * CELL, C(X0 + (i + w / 2) * CELL, h + 1.2, Z0 + (j + d / 2) * CELL), look[1], {
					Name = look[3] and "Lava" or "Stream", Transparency = look[2], CastShadow = false, Reflectance = look[3] and 0 or 0.04,
					Material = look[3] and Enum.Material.Neon or Enum.Material.SmoothPlastic,
				})
				if look[3] then
					part:SetAttribute("Lava", true)
				end
				count += 1
				if count % 200 == 0 then
					task.wait()
				end
			end
		end
	end
end

------------------------------------------------------------------ AYUDAS
local function prompt(parent, action, object, distance)
	local p = Instance.new("ProximityPrompt")
	p.ActionText = action
	p.ObjectText = object
	p.HoldDuration = 0
	p.MaxActivationDistance = distance or 18
	p.RequiresLineOfSight = false
	p.Parent = parent
	return p
end

-- ¿Hay sitio libre? Caja de ancho w desde y0 hasta y1 por encima de pos.
local function free(pos, w, y0, y1)
	return #workspace:GetPartBoundsInBox(C(pos + V(0, (y0 + y1) / 2, 0)), V(w, y1 - y0, w)) == 0
end

-- Marcador invisible que lee el juego (vetas, campamentos, guaridas, rondas).
local spots
local function spot(kind, position, attributes)
	local p = Instance.new("Part")
	p.Name = kind
	p.Size = V(1, 1, 1)
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Position = position
	for k, v in attributes or {} do
		p:SetAttribute(k, v)
	end
	p.Parent = spots
	return p
end

local function axisToward(from, to)
	local d = to - from
	if math.abs(d.X) > math.abs(d.Z) then
		return V(math.sign(d.X), 0, 0)
	end
	return V(0, 0, math.sign(d.Z))
end

------------------------------------------------------------------ PLANTAS PROPIAS
-- Igual que las de MapProps: piezas grandes de bloques, colores apagados.
local function cactus(parent, pos, rng, k)
	local m = Props.group(parent, "Cactus")
	local green, h = RGB(112, 142, 92), rng:NextInteger(6, 10) * k
	box(m, 2 * k, h, 2 * k, C(pos + V(0, h / 2, 0)), green, SOLID)
	box(m, 2.4 * k, 0.6 * k, 2.4 * k, C(pos + V(0, 0.3 * k, 0)), dark(green, 0.15))
	for i, s in { -1, 1 } do
		local y = h * (0.35 + i * 0.12)
		local side = (i == 1 and V(1, 0, 0) or V(0, 0, 1)) * s
		box(m, 1.4 * k + math.abs(side.X) * 1.6 * k, 1.3 * k, 1.4 * k + math.abs(side.Z) * 1.6 * k, C(pos + side * 1.6 * k + V(0, y, 0)), dark(green, 0.06), SOLID)
		box(m, 1.3 * k, 3 * k, 1.3 * k, C(pos + side * 2.6 * k + V(0, y + 1.6 * k, 0)), light(green, 0.05), SOLID)
	end
	box(m, 0.8 * k, 0.5 * k, 0.8 * k, C(pos + V(0, h + 0.25 * k, 0)), RGB(226, 168, 150))
end

local function deadTree(parent, pos, rng)
	local m = Props.group(parent, "ArbolSeco")
	local bark, h = RGB(128, 108, 90), rng:NextInteger(7, 11)
	box(m, 1.6, h, 1.6, C(pos + V(0, h / 2, 0)), bark, SOLID)
	box(m, 3, 0.8, 1.4, C(pos + V(0, 0.4, 0)), dark(bark, 0.15))
	for i, d in { V(1, 0, 0), V(0, 0, -1), V(-1, 0, 0) } do
		local y = h * (0.5 + i * 0.14)
		box(m, 1 + math.abs(d.X) * 3, 0.9, 1 + math.abs(d.Z) * 3, C(pos + d * 2 + V(0, y, 0)), light(bark, 0.05))
		box(m, 0.8, 2.2, 0.8, C(pos + d * 3.4 + V(0, y + 1.4, 0)), bark)
	end
end

local function snowPine(parent, pos, rng, k)
	local m = Props.group(parent, "PinoNevado")
	local leaf = ({ RGB(70, 104, 84), RGB(62, 94, 78) })[rng:NextInteger(1, 2)]
	local bark = RGB(96, 72, 54)
	box(m, 2 * k, 5 * k, 2 * k, C(pos + V(0, 2.5 * k, 0)), bark, SOLID)
	local y = 4 * k
	for i = 0, 4 do
		local w = (10 - i * 1.9) * k
		box(m, w, 1.5 * k, w, C(pos + V(0, y + 0.75 * k, 0)), dark(leaf, 0.18 - i * 0.02))
		box(m, w - 2 * k, 1.9 * k, w - 2 * k, C(pos + V(0, y + 2.4 * k, 0)), light(leaf, i * 0.03))
		box(m, w - 2.6 * k, 0.5 * k, w - 2.6 * k, C(pos + V(0, y + 3.5 * k, 0)), RGB(238, 242, 246), SOFT) -- nieve
		y += 3.1 * k
	end
end

local function iceCrystal(parent, pos, rng)
	local m = Props.group(parent, "Hielo")
	local ice = RGB(176, 214, 236)
	for i, p in { { 0, 0, 7 }, { 2, 1, 4.6 }, { -1.6, 1.4, 3.6 }, { 0.8, -1.8, 3 } } do
		local h = p[3] * rng:NextNumber(0.8, 1.2)
		box(m, 1.6, h, 1.6, C(pos + V(p[1], h / 2, p[2])), i % 2 == 0 and light(ice, 0.12) or ice, { CanCollide = true, Transparency = 0.12, Material = Enum.Material.Glass })
	end
	box(m, 0.6, 4, 0.6, C(pos + V(0, 2.4, 0)), RGB(210, 240, 255), NEON)
end

local function toadstool(parent, pos, rng)
	local m = Props.group(parent, "Seta")
	local cap = ({ RGB(186, 92, 82), RGB(176, 120, 80) })[rng:NextInteger(1, 2)]
	local h = rng:NextNumber(2.4, 4)
	box(m, 1.2, h, 1.2, C(pos + V(0, h / 2, 0)), RGB(226, 214, 192), SOLID)
	box(m, 4, 1.2, 4, C(pos + V(0, h + 0.4, 0)), cap, SOLID)
	box(m, 2.8, 0.8, 2.8, C(pos + V(0, h + 1.3, 0)), light(cap, 0.06))
	for _, d in { V(1.2, 0, 0.8), V(-0.9, 0, -1.1), V(0.2, 0, 1.4) } do
		box(m, 0.6, 0.2, 0.6, C(pos + d + V(0, h + 1.75, 0)), RGB(240, 232, 218), SOFT)
	end
end

-- Palmera: tronco en bloques que se inclina por pasos y hojas en cruz.
local function palm(parent, pos, rng, k)
	local m = Props.group(parent, "Palmera")
	local bark, leaf = RGB(150, 118, 84), RGB(104, 150, 84)
	local lean = ({ V(1, 0, 0), V(-1, 0, 0), V(0, 0, 1), V(0, 0, -1) })[rng:NextInteger(1, 4)]
	local top = pos
	for i = 0, 6 do
		top = pos + lean * (i * i * 0.08) * k + V(0, (i + 0.5) * 2 * k, 0)
		box(m, 1.5 * k, 2 * k, 1.5 * k, C(top), i % 2 == 0 and bark or light(bark, 0.08), SOLID)
	end
	top += V(0, 1.2 * k, 0)
	for _, d in { V(1, 0, 0), V(-1, 0, 0), V(0, 0, 1), V(0, 0, -1) } do
		box(m, 1.8 * k + math.abs(d.X) * 5 * k, 0.6 * k, 1.8 * k + math.abs(d.Z) * 5 * k, C(top + d * 3 * k), leaf)
		box(m, 1.6 * k + math.abs(d.X) * 2 * k, 0.6 * k, 1.6 * k + math.abs(d.Z) * 2 * k, C(top + d * 6.2 * k - V(0, 1 * k, 0)), dark(leaf, 0.08))
	end
	box(m, 2.4 * k, 1 * k, 2.4 * k, C(top), light(leaf, 0.06))
	for _, d in { V(0.7, 0, 0.6), V(-0.6, 0, 0.7) } do
		box(m, 0.9 * k, 0.9 * k, 0.9 * k, C(top + d * k - V(0, 1.1 * k, 0)), RGB(120, 92, 60)) -- cocos
	end
end

-- Juncos de charca y tronco muerto con musgo colgando.
local function reeds(parent, pos, rng)
	local m = Props.group(parent, "Juncos")
	for _ = 1, 5 do
		local h = rng:NextNumber(3, 5.5)
		local p = pos + V(rng:NextNumber(-1.6, 1.6), 0, rng:NextNumber(-1.6, 1.6))
		box(m, 0.3, h, 0.3, C(p + V(0, h / 2, 0)), RGB(110, 130, 74), SOFT)
		box(m, 0.55, 1.1, 0.55, C(p + V(0, h, 0)), RGB(116, 84, 58), SOFT)
	end
end

local function swampTree(parent, pos, rng)
	local m = Props.group(parent, "ArbolDelPantano")
	local bark, moss = RGB(86, 78, 64), RGB(110, 128, 76)
	local h = rng:NextInteger(9, 13)
	for _, d in { V(1.4, 0, 0), V(-1.4, 0, 0), V(0, 0, 1.4) } do -- raíces
		box(m, 1 + math.abs(d.X) * 1.4, 2.4, 1 + math.abs(d.Z) * 1.4, C(pos + d + V(0, 1, 0)), dark(bark, 0.1), SOLID)
	end
	box(m, 2, h, 2, C(pos + V(0, h / 2, 0)), bark, SOLID)
	box(m, 9, 1.6, 8, C(pos + V(0, h, 0)), dark(moss, 0.15))
	box(m, 6, 1.4, 6, C(pos + V(0.5, h + 1.4, 0)), moss)
	for _, d in { V(3.6, 0, 2), V(-3.4, 0, -2.6), V(2, 0, -3.4) } do -- musgo colgando
		box(m, 0.6, rng:NextNumber(2, 4), 0.6, C(pos + d + V(0, h - 2, 0)), light(moss, 0.05), SOFT)
	end
end

-- Seta gigante con sombrero enorme (se puede subir de una a otra).
local function giantMushroom(parent, pos, rng, k)
	local m = Props.group(parent, "SetaGigante")
	local caps = { RGB(170, 96, 160), RGB(110, 150, 170), RGB(196, 120, 96) }
	local cap = caps[rng:NextInteger(1, #caps)]
	local stem = RGB(226, 214, 196)
	local h = rng:NextInteger(14, 24) * k
	box(m, 4 * k, h, 4 * k, C(pos + V(0, h / 2, 0)), stem, SOLID)
	box(m, 5.4 * k, 1.4 * k, 5.4 * k, C(pos + V(0, 0.7 * k, 0)), dark(stem, 0.12), SOLID)
	box(m, 6 * k, 0.8 * k, 6 * k, C(pos + V(0, h * 0.7, 0)), light(stem, 0.05)) -- anillo
	box(m, 20 * k, 2.4 * k, 20 * k, C(pos + V(0, h + 1.2 * k, 0)), cap, SOLID)
	box(m, 15 * k, 2 * k, 15 * k, C(pos + V(0, h + 3.4 * k, 0)), light(cap, 0.06), SOLID)
	box(m, 8 * k, 1.4 * k, 8 * k, C(pos + V(0, h + 5 * k, 0)), light(cap, 0.12), SOLID)
	box(m, 17 * k, 0.6 * k, 17 * k, C(pos + V(0, h - 0.2 * k, 0)), RGB(236, 222, 236), SOFT) -- láminas
	for _, d in { V(5, 0, 3), V(-4, 0, -5), V(-6, 0, 4), V(3, 0, -6) } do
		box(m, 1.6 * k, 0.4 * k, 1.6 * k, C(pos + d * k + V(0, h + 4.5 * k, 0)), RGB(246, 238, 230), SOFT)
	end
	local glow = box(m, 1.2 * k, 1.2 * k, 1.2 * k, C(pos + V(0, h - 1 * k, 0)), RGB(255, 220, 255), NEON)
	local l = Instance.new("PointLight")
	l.Color, l.Range, l.Brightness = RGB(240, 190, 255), 16 * k, 0.7
	l.Parent = glow
end

-- Aguja de cristal: columnas que se estrechan, con brillo en la punta.
local function crystalSpire(parent, pos, rng, k)
	local m = Props.group(parent, "AgujaDeCristal")
	local tints = { RGB(196, 176, 240), RGB(170, 210, 240), RGB(232, 196, 236) }
	local tint = tints[rng:NextInteger(1, #tints)]
	local h = rng:NextInteger(10, 22) * k
	local y = 0
	for i = 0, 3 do
		local w = (4.6 - i) * k
		local part = h / 4
		box(m, w, part, w, C(pos + V(0, y + part / 2, 0)), i % 2 == 0 and tint or light(tint, 0.1), { CanCollide = true, Material = Enum.Material.Glass, Transparency = 0.1 })
		y += part
	end
	box(m, 1 * k, 2 * k, 1 * k, C(pos + V(0, y + 1 * k, 0)), light(tint, 0.3), NEON)
	for _, d in { V(2.6, 0, 1), V(-2, 0, -2.4) } do
		local s = rng:NextNumber(2, 4) * k
		box(m, 1.4 * k, s, 1.4 * k, C(pos + d * k + V(0, s / 2, 0)), tint, { CanCollide = true, Material = Enum.Material.Glass, Transparency = 0.1 })
	end
end

-- Pincho de obsidiana y fumarola con brasas.
local function obsidian(parent, pos, rng)
	local m = Props.group(parent, "Obsidiana")
	local black = RGB(46, 40, 50)
	local h = rng:NextNumber(5, 10)
	box(m, 3, h, 3, C(pos + V(0, h / 2, 0)), black, SOLID)
	box(m, 1.8, 2.4, 1.8, C(pos + V(0.3, h + 1.2, 0)), light(black, 0.1), SOLID)
	box(m, 0.4, h * 0.7, 0.2, C(pos + V(1.55, h * 0.4, 0)), RGB(255, 110, 40), NEON) -- grieta
end

local function vent(parent, pos)
	local m = Props.group(parent, "Fumarola")
	box(m, 5, 1.6, 5, C(pos + V(0, 0.8, 0)), RGB(70, 64, 66), SOLID)
	box(m, 3, 1.2, 3, C(pos + V(0, 2, 0)), RGB(84, 78, 78), SOLID)
	local ember = box(m, 1.6, 0.4, 1.6, C(pos + V(0, 2.7, 0)), RGB(255, 130, 50), NEON)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Color = ColorSequence.new(RGB(120, 110, 110))
	smoke.Size = NumberSequence.new(1.5, 5)
	smoke.Transparency = NumberSequence.new(0.4, 1)
	smoke.Lifetime = NumberRange.new(2, 3)
	smoke.Rate = 3
	smoke.Speed = NumberRange.new(4, 6)
	smoke.Parent = ember
end

local function shells(parent, pos, rng)
	local m = Props.group(parent, "Conchas")
	for i = 1, 3 do
		local p = pos + V(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2))
		box(m, 1.2, 0.5, 0.9, C(p + V(0, 0.25, 0)), ({ RGB(240, 200, 190), RGB(236, 226, 206), RGB(220, 170, 150) })[i], SOFT)
	end
end

local function bones(parent, pos)
	local m = Props.group(parent, "Huesos")
	local bone = RGB(232, 222, 200)
	box(m, 8, 1.2, 1.2, C(pos + V(0, 0.6, 0)), bone)
	for i = -1, 1 do
		box(m, 0.9, 3.4 - math.abs(i), 0.9, C(pos + V(i * 2.4, 1.8, 1.2)), bone)
		box(m, 0.9, 3.4 - math.abs(i), 0.9, C(pos + V(i * 2.4, 1.8, -1.2)), bone)
	end
	box(m, 2.4, 2, 2.6, C(pos + V(5, 1, 0)), bone)
end

-- Árbol del cielo: copa rosada en pisos, para las islas.
local function skyTree(parent, pos, rng, k)
	local m = Props.group(parent, "ArbolDelCielo")
	local bark, leaf = RGB(150, 120, 110), ({ RGB(236, 176, 196), RGB(250, 214, 226), RGB(200, 180, 236) })[rng:NextInteger(1, 3)]
	local h = rng:NextInteger(6, 9) * k
	box(m, 1.8 * k, h, 1.8 * k, C(pos + V(0, h / 2, 0)), bark, SOLID)
	box(m, 11 * k, 2.4 * k, 11 * k, C(pos + V(0, h + 0.8 * k, 0)), dark(leaf, 0.08))
	box(m, 8 * k, 2.4 * k, 8 * k, C(pos + V(0.6, h + 3 * k, 0)), leaf)
	box(m, 4.4 * k, 2 * k, 4.4 * k, C(pos + V(0, h + 5 * k, 0.4)), light(leaf, 0.1))
end

-- Montón de mineral (igual que los de las minas) con el color de la veta.
local function heap(parent, cf, ore)
	local m = Props.group(parent, "Monton")
	box(m, 6, 1.1, 5, cf * C(0, 0.5, 0), dark(STONE[2], 0.16), SOLID)
	box(m, 4.4, 1.1, 6, cf * C(0.2, 0.5, 0), dark(STONE[1], 0.12), SOLID)
	box(m, 4, 1.3, 3.6, cf * C(0, 1.6, 0), STONE[1], SOLID)
	for i, p in { { -1.6, 1.3, -1.8 }, { 1.4, 1.4, -1.9 }, { 0, 2.6, 0 }, { 1.8, 1.5, 1.4 }, { -1.5, 2.3, 0.8 } } do
		local s = 1.1 + i % 3 * 0.3
		box(m, s, s, s, cf * C(p[1], p[2], p[3]), i % 2 == 0 and ore or light(ore, 0.12))
	end
end

-- Cueva de bloques: cúpula escalonada de piedra con la sala del jefe dentro.
-- cf = centro del suelo, con la boca hacia -Z. Hueco interior de 40 x 40 x 16.
local function cave(parent, cf, stone, glow)
	local m = Props.group(parent, "Cueva")
	local inner, wall = 20, 9
	local tones = { stone, dark(stone, 0.08), light(stone, 0.06), dark(stone, 0.14) }
	local layer = 0
	for y = 0, 15, 3 do -- paredes: capas de bloques que sobresalen al azar
		local t = tones[layer % 4 + 1]
		local out = inner + wall - layer * 0.6
		for _, s in { -1, 1 } do
			box(m, wall, 3, 2 * out, cf * C(s * (inner + wall / 2), y + 1.5, 0), t, SOLID) -- lados
			box(m, 2 * inner, 3, wall, cf * C(0, y + 1.5, inner + wall / 2), t, SOLID)      -- fondo
			if y >= 12 then -- sobre la boca
				box(m, 2 * inner, 3, wall, cf * C(0, y + 1.5, -(inner + wall / 2)), t, SOLID)
			else -- a los lados de la boca (14 de ancho)
				box(m, inner - 7, 3, wall, cf * C(s * (7 + (inner - 7) / 2), y + 1.5, -(inner + wall / 2)), t, SOLID)
			end
		end
		layer += 1
	end
	-- Techo en gradas, cada vez más estrecho: de lejos es una colina de roca.
	for i = 0, 4 do
		local w = 2 * (inner + wall) - i * 9
		box(m, w, 3, w, cf * C(0, 19.5 + i * 3, 0), tones[i % 4 + 1], SOLID)
		box(m, w - 2, 0.8, w - 2, cf * C(0, 21.2 + i * 3, 0), i == 4 and RGB(120, 140, 92) or light(tones[i % 4 + 1], 0.08), SOFT)
	end
	-- Entibado de madera en la boca, con faroles.
	for _, s in { -1, 1 } do
		box(m, 1.8, 13, 1.8, cf * C(s * 7.6, 6.5, -(inner + wall)), BEAM, SOLID)
		Props.lantern(m, cf * C(s * 7.6, 9, -(inner + wall) - 1.4), 0.5)
	end
	box(m, 17.4, 1.6, 2, cf * C(0, 13.6, -(inner + wall)), BEAM, SOLID)
	-- Dentro: suelo de losas, cristales brillantes y una luz tenue.
	for i = -2, 1 do
		for j = -2, 1 do
			box(m, 10, 0.6, 10, cf * C(i * 10 + 5, 0.3, j * 10 + 5), (i + j) % 2 == 0 and dark(stone, 0.2) or dark(stone, 0.26), { CanCollide = true, CastShadow = false })
		end
	end
	for _, p in { { -16, -14 }, { 16, -12 }, { -15, 15 }, { 15, 16 }, { 0, 18 } } do
		local at = cf * C(p[1], 0.6, p[2])
		for k, h in { 6, 4, 3 } do
			box(m, 1.4, h, 1.4, at * C((k - 2) * 1.3, h / 2, (k % 2) * 1.1), glow, NEON)
		end
		local light_ = Instance.new("PointLight")
		light_.Color = glow
		light_.Range = 18
		light_.Brightness = 0.9
		light_.Parent = m:GetChildren()[#m:GetChildren()]
	end
	return m
end

-- Torre en ruinas del islote: sillares que faltan, arco caído y hiedra.
local function ruins(parent, at)
	local m = Props.group(parent, "Ruinas")
	local ivy = RGB(104, 140, 80)
	for y = 0, 7 do
		for i = 0, 3 do
			for _, s in { -1, 1 } do
				if not (y > 4 and (i + y + (s > 0 and 1 or 0)) % 3 == 0) and not (y > 6 and i > 1) then
					local t = STONE[(i + y) % 3 + 1]
					box(m, 3, 2.2, 1.6, C(at + V(-4.5 + i * 3, 1.1 + y * 2.2, s * 5.2)), t, SOLID)
					box(m, 1.6, 2.2, 3, C(at + V(s * 5.2, 1.1 + y * 2.2, -4.5 + i * 3)), t, SOLID)
				end
			end
		end
	end
	for _, p in { { -5.2, 3, 2 }, { 5.2, 6, -1 }, { 2, 9, 5.2 } } do
		box(m, 1.8, 4, 1.8, C(at + V(p[1], p[2], p[3])), ivy, SOFT)
	end
	for i, p in { { 9, 0, 4 }, { 11, 0, -3 }, { -9, 0, 8 } } do -- sillares caídos
		box(m, 3, 1.6, 1.6, C(at + V(p[1], 0.8, p[3])) * A(0, math.rad(i * 90), 0), STONE[i], SOLID)
	end
	box(m, 3, 0.6, 3, C(at + V(0, 0.3, 0)), RGB(200, 170, 90), NEON)
end

local function waterfall(parent, cf)
	local m = Props.group(parent, "Cascada")
	local wet, water = dark(Relief.ROCK, 0.12), RGB(132, 178, 186)
	for i, r in { { -15, 26, 10, 10 }, { 15, 30, 10, 10 }, { -10, 36, 7, 6 }, { 11, 38, 7, 6 } } do
		box(m, r[3], r[2], r[4], cf * C(r[1], r[2] / 2 - 4, 2), i % 2 == 0 and Relief.ROCK or wet, SOLID)
	end
	box(m, 20, 34, 6, cf * C(0, 13, 4), wet, SOLID)
	for i = -1, 1 do
		box(m, 3.4, 33 - math.abs(i) * 2, 0.8, cf * C(i * 3.6, 13.5, 0.6 - (i + 1) * 0.35), i == 0 and light(water, 0.25) or water, { Transparency = 0.18, CastShadow = false })
	end
	for i = 0, 6 do
		box(m, 2.4, 0.7, 2, cf * C(-6 + i * 2, 0.4 + i % 2 * 0.2, -3 - i % 3), RGB(226, 236, 234), { Transparency = 0.15, CastShadow = false })
	end
end

------------------------------------------------------------------ CAMPAMENTO
-- Zona de extracción: plataforma de losas, arco con el portal de vuelta y un haz de luz
-- que se ve desde lejos. Nada más: aquí no acampa nadie.
local function buildExtract(map, extract, index)
	local m = Instance.new("Model")
	m.Name = "Extraccion" .. index
	m.Parent = map
	local c = extract.position
	local glow = RGB(110, 220, 255)
	-- Portal: arco de piedra al norte de la plataforma, mirando al centro.
	local portalAt = c + V(0, 0, 16)
	local portalCf = CFrame.lookAt(portalAt, portalAt - V(0, 0, 1))
	local frame = Props.group(m, "PortalDeExtraccion")
	for _, s in { -1, 1 } do
		Props.masonry(frame, portalCf * C(s * 10, 0, 0), 4, 16, 4, 6, 2.4)
		box(frame, 4.6, 0.6, 4.6, portalCf * C(s * 10, 16.3, 0), light(STONE[3], 0.08))
		box(frame, 1.2, 1.2, 1.2, portalCf * C(s * 10, 17.2, 0), glow, NEON)
	end
	box(frame, 25, 2.4, 4.4, portalCf * C(0, 17.6, 0), STONE[2], SOLID)
	local sign = box(frame, 18, 3, 1, portalCf * C(0, 21, 0), RGB(58, 64, 82), SOLID)
	Models.writeOn(sign, "EXTRACCIÓN")
	local core = box(frame, 16, 15.5, 0.6, portalCf * C(0, 8, 0), glow, {
		Name = "WorldPortal", Material = Enum.Material.Neon, Transparency = 0.3, CastShadow = false,
	})
	core:SetAttribute("Destination", "main")
	CollectionService:AddTag(core, "PortalCore")
	-- Haz de luz: sale de lo alto del arco y sube hasta las nubes.
	box(frame, 2.4, 420, 2.4, portalCf * C(0, 21.6 + 1.5 + 210, 0), glow, {
		Name = "Haz", Material = Enum.Material.Neon, Transparency = 0.55, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false,
	})
	-- Cuatro mojones con luz en el borde de la plataforma.
	for i = 0, 3 do
		local a = math.rad(45 + i * 90)
		local at = c + V(math.round(math.cos(a) * 20), 0, math.round(math.sin(a) * 20))
		local post = Props.group(m, "Mojon")
		Props.masonry(post, C(at), 2.4, 3, 2.4, 2, 1.5)
		local lamp = box(post, 1.4, 1.4, 1.4, C(at + V(0, 3.7, 0)), glow, NEON)
		local light1 = Instance.new("PointLight")
		light1.Color = glow
		light1.Range = 18
		light1.Brightness = 1.1
		light1.Parent = lamp
	end
	spot("Extract", c, { Index = index })
	if index == 1 then
		-- Aparición y tablón con las reglas.
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "Llegada"
		spawn.Anchored = true
		spawn.Size = V(11, 0.6, 11)
		spawn.CFrame = CFrame.lookAt(World.CAMP.spawn + V(0, 0.3, 0), World.CAMP.spawn + V(0, 0.3, -1))
		spawn.Color = RGB(182, 174, 160)
		spawn.Material = Enum.Material.SmoothPlastic
		spawn.TopSurface = Enum.SurfaceType.Smooth
		spawn.Neutral = true
		spawn.Duration = 0
		spawn.Parent = m
		local boardAt = c + V(-19, 0, 4)
		Props.board(m, CFrame.lookAt(boardAt, boardAt + V(1, 0, 0)), 18, 12, "MUNDO ABIERTO", {
			"Rocas y enemigos salen al azar",
			"Lo que picas va a la mochila",
			"Si mueres, pierdes la mochila",
			"Para conservarla: EXTRACCIÓN",
			"Busca los haces de luz azul",
		})
	end
	return m
end

------------------------------------------------------------------ CLAROS DE CADA REGIÓN
local ORE_COLORS = {}
local function oreColor(fieldId)
	if not ORE_COLORS[fieldId] then
		ORE_COLORS[fieldId] = Fields[fieldId].rocks[3].color
	end
	return ORE_COLORS[fieldId]
end

-- Veta: marcador para el juego (las rocas salen al arrancar) y montones de decorado.
local function vein(parent, center, fieldId, regionId, rng)
	spot("Vein", center, { FieldId = fieldId, Region = regionId })
	for i = 0, 1 do
		local a = rng:NextNumber(0, math.pi * 2)
		local p = center + V(math.cos(a) * 15, 0, math.sin(a) * 15)
		if free(V(p.X, WorldBuilder.grid():heightAt(p.X, p.Z), p.Z), 6, 0.4, 3) then
			heap(parent, C(ground(p.X, p.Z)) * A(0, math.rad(i * 90), 0), oreColor(fieldId))
		end
	end
end

-- Hitos de cada bioma: algo grande que se ve de lejos y sirve para orientarse.
local LANDMARKS = {
	meadow = { -110, 420 }, forest = { -500, 120 }, swamp = { 262, 398 }, beach = { 490, 330 },
	mushroom = { 392, 132 }, desert = { -470, 30 }, snow = { -262, -470 }, volcano = nil, crystal = { 112, -420 },
}
for _, mark in LANDMARKS do -- en unidades de diseño, como el trazado
	mark[1] *= S
	mark[2] *= S
end

local function landmark(parent, key, at, rng, accent)
	local m = Props.group(parent, "Hito")
	if key == "meadow" then -- círculo de menhires con una losa en medio
		for i = 0, 7 do
			local a = i * math.pi / 4
			local h = 7 + (i % 3) * 2
			local p = at + V(math.cos(a) * 14, 0, math.sin(a) * 14)
			box(m, 3, h, 2.4, C(p + V(0, h / 2, 0)), STONE[i % 3 + 1], SOLID)
			box(m, 3.4, 0.8, 2.8, C(p + V(0, h + 0.4, 0)), RGB(112, 138, 84), SOFT)
		end
		box(m, 8, 1.2, 5, C(at + V(0, 0.6, 0)), STONE[2], SOLID)
	elseif key == "forest" then -- árbol anciano gigante
		Props.oak(m, at, rng, 2.8)
	elseif key == "swamp" then -- cabaña sobre pilotes
		for _, s in { V(-5, 0, -5), V(5, 0, -5), V(-5, 0, 5), V(5, 0, 5) } do
			box(m, 1.2, 7, 1.2, C(at + s + V(0, 3.5, 0)), BEAM, SOLID)
		end
		Props.planks(m, C(at + V(0, 7.2, 0)), 13, 0.8, 13, 8)
		for _, s in { -1, 1 } do
			box(m, 11, 6, 0.8, C(at + V(0, 10.6, s * 5.2)), WOOD[2], SOLID)
			box(m, 0.8, 6, 9.6, C(at + V(s * 5.2, 10.6, 0)), WOOD[1], SOLID)
		end
		for i = 0, 3 do
			box(m, 13 - i * 3, 1.2, 13 - i * 3, C(at + V(0, 14.2 + i * 1.2, 0)), i % 2 == 0 and RGB(150, 140, 96) or RGB(132, 124, 86), SOLID)
		end
		Props.lantern(m, C(at + V(0, 9.6, -5.8)), 0.6)
	elseif key == "beach" then -- barco hundido, medio en el agua
		local hull = RGB(118, 86, 62)
		for i = 0, 6 do
			local w = 10 - math.abs(i - 3) * 1.6
			box(m, w, 5, 4, C(at + V(0, 1.5, -12 + i * 4)) * A(0, 0, math.rad(8)), i % 2 == 0 and hull or dark(hull, 0.1), SOLID)
		end
		box(m, 1.4, 22, 1.4, C(at + V(1, 12, -2)) * A(0, 0, math.rad(14)), BEAM, SOLID)
		box(m, 9, 7, 0.4, C(at + V(2.6, 16, -2)) * A(0, 0, math.rad(14)), RGB(226, 216, 196))
		Props.crate(m, C(at + V(8, 0, 6)), 3)
		Props.barrel(m, C(at + V(-8, 0, 9)))
	elseif key == "mushroom" then -- corro de setas gigantes
		for i = 0, 4 do
			local a = i * math.pi * 2 / 5
			giantMushroom(m, at + V(math.cos(a) * 26, 0, math.sin(a) * 26), rng, 1.3 + (i % 2) * 0.3)
		end
	elseif key == "desert" then -- arco de roca y esqueleto
		local rock = RGB(178, 120, 90)
		for _, s in { -1, 1 } do
			for y = 0, 5 do
				box(m, 7 - y * 0.4, 4, 7, C(at + V(s * 14, 2 + y * 4, 0)), y % 2 == 0 and rock or light(rock, 0.06), SOLID)
			end
		end
		for i = -3, 3 do
			box(m, 5, 5 - math.abs(i) * 0.4, 7, C(at + V(i * 4.4, 25 + math.abs(i) * -0.8 + 2, 0)), i % 2 == 0 and rock or dark(rock, 0.06), SOLID)
		end
		bones(m, at + V(0, 0, 14))
	elseif key == "snow" then -- arco de hielo y estatua congelada
		local ice = RGB(186, 220, 240)
		for _, s in { -1, 1 } do
			box(m, 5, 18, 5, C(at + V(s * 11, 9, 0)), ice, { CanCollide = true, Material = Enum.Material.Glass, Transparency = 0.15 })
		end
		box(m, 27, 5, 5, C(at + V(0, 20, 0)), light(ice, 0.1), { CanCollide = true, Material = Enum.Material.Glass, Transparency = 0.15 })
		box(m, 4, 6, 3, C(at + V(0, 3, 8)), RGB(150, 160, 176), SOLID)
		box(m, 3, 3, 3, C(at + V(0, 7.5, 8)), RGB(160, 170, 186), SOLID)
		box(m, 6, 1, 6, C(at + V(0, 0.5, 8)), RGB(236, 240, 246))
	elseif key == "crystal" then -- aguja de cristal gigante
		crystalSpire(m, at, rng, 3)
		for i = 0, 5 do
			local a = i * math.pi / 3
			crystalSpire(m, at + V(math.cos(a) * 16, 0, math.sin(a) * 16), rng, 0.8)
		end
	end
	local glow = box(m, 1.6, 1.6, 1.6, C(at + V(0, 0.8, 0)), accent, NEON)
	glow.Transparency = 0.2
end

local function buildRegion(map, regionId, rng)
	local region = World.Regions[regionId]
	local m = Instance.new("Model")
	m.Name = region.name
	m.Parent = map
	local fields = region.fields

	-- Guarida del jefe: cueva de bloques con los colores del bioma y una veta rica dentro.
	local b = Layout.LAIRS[regionId]
	local bc = V(b[1], b[5], b[2])
	local toward = axisToward(bc, region.center) -- la boca mira hacia el centro del bioma
	local caveCf = CFrame.lookAt(bc, bc + toward) -- la boca (-Z local) mira al camino
	local key = region.key
	local stone = (key == "desert" and RGB(176, 122, 92)) or (key == "snow" and RGB(160, 176, 190)) or (key == "volcano" and RGB(70, 62, 64))
		or (key == "crystal" and RGB(176, 166, 206)) or (key == "mushroom" and RGB(130, 116, 140)) or (key == "beach" and RGB(196, 180, 150))
		or (key == "swamp" and RGB(98, 96, 80)) or Relief.ROCK
	cave(m, caveCf, stone, region.accent)
	spot("Lair", bc + V(0, 0.6, 0), { Region = regionId })
	vein(m, (caveCf * C(0, 0.6, 12)).Position, fields[2], regionId, rng)

	-- El hito del bioma: algo grande que se ve de lejos.
	local mark = LANDMARKS[key]
	if mark then
		landmark(m, key, ground(mark[1], mark[2]), rng, region.accent)
	end
	if key == "volcano" then -- fumarolas alrededor del cono
		for i = 0, 7 do
			local ang = i * math.pi / 4 + 0.3
			local p = V(Layout.VOLCANO[1] + math.cos(ang) * (Layout.VOLCANO[3] + 18), 0, Layout.VOLCANO[2] + math.sin(ang) * (Layout.VOLCANO[3] + 18))
			local at = ground(p.X, p.Z)
			if free(at, 6, 0.3, 4) then
				vent(m, at)
			end
		end
	end
	return m
end

------------------------------------------------------------------ CIELO
-- Mar de nubes: una capa casi continua de losas blancas con bultos encima. Desde abajo es
-- un techo de niebla que hay que atravesar; desde arriba, un mar de nubes del que salen
-- las islas. No se choca con ellas. Unos claros dejan ver el suelo.
local function buildClouds(map)
	local m = Instance.new("Model")
	m.Name = "MarDeNubes"
	pcall(function() -- con StreamingEnabled se ven siempre, aunque estén lejos
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
	m.Parent = map
	local sky = World.Sky
	local rng = Random.new(77)
	local soft = { Name = "Nube", CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false, Material = Enum.Material.SmoothPlastic }
	local whites = { RGB(250, 251, 255), RGB(240, 243, 250), RGB(232, 236, 246) }
	local count = 0
	local step = 104
	for x = X0 - 240, X1 + 240, step do
		for z = Z0 - 1360, Z1 + 240, step do
			local cover = math.noise(x / 520, z / 520, 5.1)
			if cover > -0.38 then
				local cx, cz = x + rng:NextNumber(-18, 18), z + rng:NextNumber(-18, 18)
				local top = sky.CLOUD_TOP - 14 + math.noise(x / 300, z / 300, 2.2) * 10
				local w, d = rng:NextNumber(120, 150), rng:NextNumber(120, 150)
				soft.Transparency = rng:NextNumber(0.04, 0.12)
				box(m, w, 22, d, C(cx, top - 11, cz), whites[rng:NextInteger(1, 3)], soft)
				for _ = 1, rng:NextInteger(1, 3) do -- bultos por encima
					local pw = rng:NextNumber(36, 72)
					local ph = rng:NextNumber(10, 26)
					soft.Transparency = rng:NextNumber(0.02, 0.1)
					box(m, pw, ph, pw * rng:NextNumber(0.7, 1.3), C(cx + rng:NextNumber(-44, 44), top + ph / 2 - 4, cz + rng:NextNumber(-44, 44)), whites[rng:NextInteger(1, 2)], soft)
				end
				if cover > 0.1 and rng:NextNumber() < 0.6 then -- la parte de abajo, más gris
					soft.Transparency = 0.2
					box(m, w * 0.8, 18, d * 0.8, C(cx, sky.CLOUD_BOTTOM + 14, cz), RGB(214, 220, 232), soft)
				end
				count += 1
				if count % 60 == 0 then
					task.wait()
				end
			end
		end
	end
	-- Cirros: hebras largas y finas muy por encima de las islas.
	for _ = 1, 70 do
		local at = V(rng:NextNumber(X0, X1), rng:NextNumber(1380, 1470), rng:NextNumber(Z0 - 1200, Z1))
		soft.Transparency = rng:NextNumber(0.45, 0.65)
		box(m, rng:NextNumber(140, 280), 3, rng:NextNumber(14, 26), C(at) * A(0, math.rad(rng:NextInteger(-2, 2) * 10 + 30), 0), RGB(255, 255, 255), soft)
	end
end

-- Roca que flota sola junto a una isla y sube y baja despacio.
local function floater(parent, at, size, color, rng)
	local m = Props.group(parent, "RocaFlotante")
	box(m, size, size * 0.7, size, C(at), color, SOLID)
	box(m, size * 0.7, size * 0.5, size * 0.7, C(at - V(0, size * 0.55, 0)), dark(color, 0.1), SOLID)
	box(m, size * 0.75, size * 0.25, size * 0.75, C(at + V(0, size * 0.45, 0)), RGB(150, 196, 120))
	m:SetAttribute("Speed", rng:NextNumber(0.5, 0.9))
	m:SetAttribute("AllowFloating", true)
	CollectionService:AddTag(m, "Bob")
end

-- Cascada que cae por el borde de la isla hasta perderse en las nubes.
local function skyFall(parent, island, angle)
	local m = Props.group(parent, "Cascada")
	m:SetAttribute("AllowFloating", true)
	local dir = V(math.cos(angle), 0, math.sin(angle))
	local lip = V(island.x, island.y, island.z) + dir * (island.r - 2)
	local face = CFrame.lookAt(lip, lip + dir)
	local water = { CanCollide = false, CanQuery = false, CastShadow = false, Material = Enum.Material.Glass, Transparency = 0.25 }
	-- Arroyo sobre la isla que acaba en el borde.
	box(m, 6, 0.6, 18, face * C(0, 0.1, 9), RGB(96, 176, 214), water)
	box(m, 7.6, 0.8, 2, face * C(0, 0.5, -0.4), RGB(236, 248, 255), NEON)
	-- La caída: tramos cada vez más anchos y más claros.
	local drop = island.y - World.Sky.CLOUD_TOP + 10
	local done, width = 0, 6
	while done < drop do
		local h = math.min(40, drop - done)
		water.Transparency = 0.25 + done / drop * 0.5
		box(m, width, h, 1.6, face * C(0, -done - h / 2, -2.2 - done * 0.04), RGB(150, 214, 240), water)
		box(m, 1, h, 1.8, face * C(-width / 2 + 0.5, -done - h / 2, -2.3 - done * 0.04), RGB(236, 248, 255), { CanCollide = false, CanQuery = false, CastShadow = false, Material = Enum.Material.Neon, Transparency = 0.4 })
		done += h
		width += 1.2
	end
	local mist = box(m, 10, 1, 10, face * C(0, -drop, -2.2 - drop * 0.04), RGB(255, 255, 255), { CanCollide = false, CanQuery = false, Transparency = 1 })
	local spray = Instance.new("ParticleEmitter")
	spray.Color = ColorSequence.new(RGB(255, 255, 255))
	spray.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 4), NumberSequenceKeypoint.new(1, 14) })
	spray.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1) })
	spray.Lifetime = NumberRange.new(2, 3.5)
	spray.Rate = 8
	spray.Speed = NumberRange.new(4, 8)
	spray.SpreadAngle = Vector2.new(60, 60)
	spray.Parent = mist
end

-- Ruinas de piedra clara: columnas, un arco y losas rotas.
local function skyRuins(parent, at, rng)
	local m = Props.group(parent, "Ruinas")
	local marble = { RGB(232, 228, 220), RGB(214, 210, 204), RGB(196, 192, 188) }
	box(m, 22, 1, 22, C(at + V(0, 0.5, 0)), marble[2], SOLID)
	for i = 0, 5 do
		local a = i * math.pi / 3
		local p = at + V(math.cos(a) * 8, 1, math.sin(a) * 8)
		local h = rng:NextInteger(2, 6) * 2
		box(m, 2.4, h, 2.4, C(p + V(0, h / 2, 0)), marble[i % 3 + 1], SOLID)
		box(m, 3, 0.8, 3, C(p + V(0, 0.4, 0)), marble[3], SOLID)
		if h >= 10 then
			box(m, 3, 0.8, 3, C(p + V(0, h + 0.4, 0)), marble[1], SOLID)
		end
	end
	box(m, 2.4, 12, 2.4, C(at + V(-5, 7, -12)), marble[1], SOLID)
	box(m, 2.4, 12, 2.4, C(at + V(5, 7, -12)), marble[1], SOLID)
	box(m, 12.4, 2, 2.6, C(at + V(0, 14, -12)), marble[2], SOLID)
	box(m, 1.6, 1.6, 1.6, C(at + V(0, 15.8, -12)), RGB(150, 220, 255), NEON)
end

-- Isla flotante. La cima es llana (ahí salen las rocas) con lomas y adornos según su tipo;
-- debajo, un cono de roca en capas con raíces y cristales colgando.
local function buildIsland(parent, island, index, rng)
	local m = Instance.new("Model")
	m.Name = island.name
	m.Parent = parent
	local kind = island.kind
	local grass = ({ garden = RGB(140, 196, 112), crystal = RGB(156, 176, 206), citadel = RGB(150, 196, 122) })[kind] or RGB(150, 190, 120)
	local soil = RGB(150, 116, 86)
	local rocks = kind == "crystal" and { RGB(170, 160, 204), RGB(152, 144, 190), RGB(136, 128, 176) } or { RGB(176, 168, 188), RGB(160, 152, 174), RGB(146, 140, 160) }
	local r, y = island.r, island.y
	-- Cima por filas, con el borde un poco irregular.
	for dz = -r + 2, r - 2, 4 do
		local w = math.sqrt(math.max(r * r - dz * dz, 0)) + math.noise(island.x / 9, dz / 9, 2.2) * 3
		if w > 3 then
			local zc = island.z + dz
			box(m, w * 2, 2, 4, C(island.x, y - 1, zc), (dz / 4) % 2 == 0 and grass or light(grass, 0.05), { Name = "Ground", CanCollide = true, CastShadow = false })
			box(m, w * 2 - 1, 3, 4, C(island.x, y - 3.5, zc), soil, { Name = "Ground", CanCollide = true })
		end
	end
	-- Debajo: capas de roca cada vez más estrechas.
	local layers = kind == "citadel" and 11 or 8
	for layer = 1, layers do
		local lr = r * (1 - layer / (layers + 1)) ^ 0.85
		for dz = -lr + 4, lr - 4, 8 do
			local w = math.sqrt(math.max(lr * lr - dz * dz, 0)) + math.noise(island.x / 7, dz / 7, layer) * 4
			if w > 4 then
				box(m, w * 2, 7, 8, C(island.x + math.noise(layer, dz / 10, 1) * 3, y - 5 - layer * 7, island.z + dz), rocks[(layer + math.floor(dz / 8)) % 3 + 1], { CanCollide = true })
			end
		end
	end
	-- Raíces y cristales colgando.
	for i = 1, math.floor(r / 5) do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(0.3, 0.75) * r
		local top = y - 6 - (d / r) * 10
		local len = rng:NextNumber(6, 16)
		local at = V(island.x + math.cos(a) * d, top - len / 2, island.z + math.sin(a) * d)
		if i % 3 == 0 then
			box(m, 2.2, len * 0.7, 2.2, C(at), kind == "crystal" and RGB(170, 220, 255) or RGB(190, 170, 255), NEON)
		else
			box(m, 0.8, len, 0.8, C(at), RGB(120, 92, 70))
			box(m, 1.6, 1.6, 1.6, C(at - V(0, len / 2, 0)), RGB(110, 150, 90))
		end
	end
	-- Lomas en la cima: escalones de hierba para darle relieve, lejos del centro.
	for i = 1, (kind == "citadel" and 0 or 2) do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(0.45, 0.6) * r
		local at = V(math.round(island.x + math.cos(a) * d), y, math.round(island.z + math.sin(a) * d))
		local w = rng:NextInteger(3, 5) * 4
		box(m, w, 4, w, C(at + V(0, 2, 0)), light(grass, 0.04), { Name = "Ground", CanCollide = true })
		box(m, w - 8, 4, w - 8, C(at + V(2, 6, -2)), grass, { Name = "Ground", CanCollide = true })
	end
	-- Rocas flotando alrededor.
	for i = 1, 3 + math.floor(r / 20) do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = r + rng:NextNumber(12, 34)
		floater(m, V(island.x + math.cos(a) * d, y - rng:NextNumber(-6, 26), island.z + math.sin(a) * d), rng:NextNumber(4, 9), rocks[i % 3 + 1], rng)
	end
	-- Lo propio de cada tipo de isla.
	local trees = kind == "garden" and 7 or kind == "crystal" and 1 or kind == "citadel" and 8 or 4
	for _ = 1, trees do
		local a = rng:NextNumber(0, math.pi * 2)
		local d = rng:NextNumber(r * 0.5, r - 8)
		skyTree(m, V(island.x + math.cos(a) * d, y, island.z + math.sin(a) * d), rng, rng:NextNumber(0.9, 1.4))
	end
	if kind == "garden" or kind == "meadow" then -- macizos de flores
		local petals = { RGB(255, 176, 200), RGB(255, 236, 140), RGB(190, 170, 255), RGB(255, 255, 255) }
		for _ = 1, kind == "garden" and 22 or 10 do
			local a = rng:NextNumber(0, math.pi * 2)
			local d = rng:NextNumber(4, r - 4)
			local at = V(island.x + math.cos(a) * d, y, island.z + math.sin(a) * d)
			box(m, 0.4, 1.2, 0.4, C(at + V(0, 0.6, 0)), RGB(96, 150, 80))
			box(m, 1.2, 0.8, 1.2, C(at + V(0, 1.5, 0)), petals[rng:NextInteger(1, #petals)])
		end
	end
	if kind == "falls" or kind == "citadel" then
		skyFall(m, island, rng:NextNumber(0, math.pi * 2))
		if kind == "citadel" then
			skyFall(m, island, rng:NextNumber(0, math.pi * 2))
		end
	end
	if kind == "ruins" then
		local a = rng:NextNumber(0, math.pi * 2)
		skyRuins(m, V(math.round(island.x + math.cos(a) * r * 0.35), y, math.round(island.z + math.sin(a) * r * 0.35)), rng)
	end
	if kind == "crystal" then -- agujas de cristal que brillan
		for i = 1, 6 do
			local a = i * math.pi / 3 + rng:NextNumber(-0.3, 0.3)
			local d = rng:NextNumber(0.45, 0.8) * r
			local at = V(island.x + math.cos(a) * d, y, island.z + math.sin(a) * d)
			local h = rng:NextInteger(3, 6) * 3
			local spire = Props.group(m, "Aguja")
			box(spire, 3.2, h, 3.2, C(at + V(0, h / 2, 0)) * A(0, math.rad(45), math.rad(rng:NextNumber(-8, 8))), RGB(190, 220, 255), { Material = Enum.Material.Glass, Transparency = 0.15, CanCollide = true })
			box(spire, 1.6, h * 0.6, 1.6, C(at + V(1.8, h * 0.3, 1)), RGB(200, 170, 255), NEON)
		end
	end
	if kind == "citadel" then
		-- Ciudadela: plaza de mármol en escalones, anillo de columnas y torre con un cristal que gira.
		local c = V(island.x, y, island.z)
		local marble = { RGB(236, 232, 224), RGB(218, 214, 208), RGB(198, 194, 190) }
		box(m, 52, 1, 52, C(c + V(0, 0.5, 0)), marble[2], SOLID)
		box(m, 40, 1, 40, C(c + V(0, 1.5, 0)), marble[1], SOLID)
		box(m, 28, 1, 28, C(c + V(0, 2.5, 0)), marble[3], SOLID)
		for i = 0, 11 do
			local a = i * math.pi / 6
			local p = c + V(math.cos(a) * 34, 0, math.sin(a) * 34)
			box(m, 3, 18, 3, C(p + V(0, 9, 0)), marble[i % 2 + 1], SOLID)
			box(m, 4, 1, 4, C(p + V(0, 18.5, 0)), marble[3], SOLID)
			box(m, 1.4, 1.4, 1.4, C(p + V(0, 19.7, 0)), RGB(150, 220, 255), NEON)
		end
		box(m, 10, 30, 10, C(c + V(0, 18, 0)), marble[1], SOLID)
		box(m, 13, 2, 13, C(c + V(0, 34, 0)), marble[3], SOLID)
		local gem = Props.group(m, "CristalDeLaCiudadela")
		box(gem, 5, 9, 5, C(c + V(0, 41, 0)) * A(0, math.rad(45), 0), RGB(150, 220, 255), NEON)
		box(gem, 3, 4, 3, C(c + V(0, 47.5, 0)) * A(0, math.rad(45), 0), RGB(220, 240, 255), NEON)
		local glow = Instance.new("PointLight")
		glow.Color = RGB(150, 220, 255)
		glow.Range = 60
		glow.Brightness = 2
		glow.Parent = gem:FindFirstChildWhichIsA("BasePart")
		gem:SetAttribute("Speed", 0.6)
		gem:SetAttribute("AllowFloating", true)
		CollectionService:AddTag(gem, "Spin")
		for i = 0, 3 do -- escaleras hacia la plaza
			local a = i * math.pi / 2
			local dir = V(math.cos(a), 0, math.sin(a))
			for step = 0, 2 do
				box(m, 10, 1, 3, CFrame.lookAt(c + dir * (27.5 + step * 3) + V(0, 2.5 - step, 0), c + dir * 40 + V(0, 2.5 - step, 0)), marble[2], SOLID)
			end
		end
	end
	-- Cartel con el nombre, de pie en el borde que mira al centro del mapa.
	local toCenter = V(-island.x, 0, -island.z)
	local dir = toCenter.Magnitude > 1 and toCenter.Unit or V(0, 0, 1)
	local at = V(island.x, y, island.z) + dir * (r - 10)
	local signCf = CFrame.lookAt(at, at + dir)
	for _, s in { -1, 1 } do
		box(m, 1.6, 7, 1.6, signCf * C(s * 5, 3.5, 0), WOOD[2], SOLID)
	end
	local sign = box(m, 12, 3, 0.8, signCf * C(0, 6.2, -0.4), RGB(58, 64, 82), SOLID)
	Models.writeOn(sign, island.name)
	-- Marcadores para el juego.
	local fieldId = World.Sky.ISLAND_FIELDS[(index - 1) % #World.Sky.ISLAND_FIELDS + 1]
	spot("Vein", V(island.x - r * 0.3, y, island.z + r * 0.25), { FieldId = fieldId, Region = 0, Sky = true })
	spot("SkyRoam", V(island.x + r * 0.4, y, island.z - r * 0.3), { Island = index })
	return m
end

-- Corriente de viento: plataforma con anillos de luz que suben y una estela de anillos
-- hasta la isla de destino. El cliente (WorldController) hace el resto.
local function buildCurrent(parent, current, index)
	local m = Props.group(parent, "CorrienteDeViento")
	m:SetAttribute("AllowFloating", true)
	local base = current.ground and ground(current.x, current.z) or V(current.x, current.y, current.z)
	local target = current.target
	local glow = RGB(170, 230, 255)
	local ring = { Material = Enum.Material.Neon, Transparency = 0.5, CastShadow = false, CanCollide = false, CanQuery = false, CanTouch = false }
	if current.ground then
		box(m, 16, 1, 16, C(base + V(0, 0.5, 0)), STONE[2], SOLID)
	end
	local pad = box(m, 12, 0.6, 12, C(base + V(0, current.ground and 1.2 or 0.3, 0)), glow, NEON)
	Models.writeOn(pad, "VIENTO")
	-- Subida: anillos cada 30 studs hasta la altura de la isla.
	local topY = target.y + 14
	for yy = 14, topY - base.Y, 30 do
		for _, d in { V(1, 0, 0), V(-1, 0, 0), V(0, 0, 1), V(0, 0, -1) } do
			box(m, 1 + math.abs(d.Z) * 9, 0.8, 1 + math.abs(d.X) * 9, C(base + V(0, yy, 0) + d * 5.5), glow, ring)
		end
	end
	-- Estela: anillos verticales hacia la isla.
	local from = V(base.X, topY, base.Z)
	local to = V(target.x, topY, target.z)
	local length = (to - from).Magnitude - target.r
	if length > 0 then
		local dir = (to - from).Unit
		for t = 30, length, 36 do
			local cf = CFrame.lookAt(from + dir * t, from + dir * t + dir)
			for _, o in { V(5, 0, 0), V(-5, 0, 0), V(0, 5, 0), V(0, -5, 0) } do
				box(m, 1 + math.abs(o.Y) * 1.8, 1 + math.abs(o.X) * 1.8, 0.8, cf * C(o), glow, ring)
			end
		end
	end
	spot("Updraft", base, { Index = index })
end

local function buildSky(map)
	buildClouds(map)
	local m = Instance.new("Model")
	m.Name = "IslasDelCielo"
	pcall(function()
		m.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end)
	m.Parent = map
	local rng = Random.new(900)
	for i, island in World.SkyIslands do
		buildIsland(m, island, i, rng)
		task.wait()
	end
	for i, current in Layout.UPDRAFTS do
		buildCurrent(m, current, i)
	end
	if Layout.UPDRAFTS[1] then -- la de abajo, con su poste
		local first = Layout.UPDRAFTS[1]
		Props.signpost(map, ground(first.x - 14, first.z + 8), { { "Islas del cielo", "N" }, { "Lago", "S" } })
	end
end

------------------------------------------------------------------ VEGETACIÓN
local PLANTERS = {}
PLANTERS.meadow = function(nature, p, near, roll, rng) -- como la Pradera
	local x, z = p.X, p.Z
	if roll < 0.3 + math.noise(x / 70, z / 70, 12.9) * 0.9 and near > 8 then
		Props.plant(math.noise(x / 60, z / 60, 21.5) > -0.2 and "oak" or "pine", nature, p, rng, rng:NextNumber(0.9, 1.3))
	elseif roll < 0.46 then
		Props.plant("bush", nature, p, rng)
	elseif roll < 0.55 and grid:isFlat(x, z, 4) then
		Props.plant("boulder", nature, p, rng, rng:NextInteger(4, 8))
	elseif roll < 0.59 and grid:isFlat(x, z, 8) then
		Props.plant("log", nature, p, rng)
	elseif roll < 0.62 then
		Props.plant("stump", nature, p, rng)
	elseif roll < 0.97 then
		Props.plant("tuft", nature, p, rng, roll > 0.84 and RGB(228, 214, 190) or roll > 0.76 and RGB(196, 146, 140) or roll > 0.7 and RGB(214, 190, 120) or nil)
	end
end
PLANTERS.forest = function(nature, p, near, roll, rng) -- bosque cerrado de pinos
	local x, z = p.X, p.Z
	if roll < 0.55 + math.noise(x / 60, z / 60, 5.5) * 0.5 and near > 7 then
		Props.plant("pine", nature, p, rng, rng:NextNumber(0.9, 1.5))
	elseif roll < 0.64 and near > 6 then
		Props.plant("oak", nature, p, rng, rng:NextNumber(0.8, 1.1))
	elseif roll < 0.72 and free(p, 4, 0.3, 6) then
		toadstool(nature, p, rng)
	elseif roll < 0.78 and grid:isFlat(x, z, 8) then
		Props.plant("log", nature, p, rng)
	elseif roll < 0.83 then
		Props.plant("stump", nature, p, rng)
	elseif roll < 0.97 then
		Props.plant("bush", nature, p, rng)
	end
end
PLANTERS.swamp = function(nature, p, near, roll, rng)
	if roll < 0.22 and near > 6 and free(p, 10, 0.3, 16) then
		swampTree(nature, p, rng)
	elseif roll < 0.5 and free(p, 4, 0.3, 6) then
		reeds(nature, p, rng)
	elseif roll < 0.6 and free(p, 4, 0.3, 6) then
		toadstool(nature, p, rng)
	elseif roll < 0.7 and grid:isFlat(p.X, p.Z, 8) then
		Props.plant("log", nature, p, rng)
	elseif roll < 0.85 then
		Props.plant("tuft", nature, p, rng)
	end
end
PLANTERS.beach = function(nature, p, near, roll, rng)
	if roll < 0.16 and near > 5 then
		local k = rng:NextNumber(0.9, 1.3)
		if free(p, 14 * k, 0.4, 18 * k) then
			palm(nature, p, rng, k)
		end
	elseif roll < 0.32 and free(p, 5, 0.1, 2) then
		shells(nature, p, rng)
	elseif roll < 0.4 and grid:isFlat(p.X, p.Z, 4) then
		Props.plant("boulder", nature, p, rng, rng:NextInteger(2, 5))
	elseif roll < 0.55 then
		Props.plant("tuft", nature, p, rng)
	end
end
PLANTERS.mushroom = function(nature, p, near, roll, rng)
	if roll < 0.12 and near > 10 then
		local k = rng:NextNumber(0.8, 1.3)
		if free(p, 20 * k, 0.4, 30 * k) then
			giantMushroom(nature, p, rng, k)
		end
	elseif roll < 0.45 and free(p, 4, 0.3, 6) then
		toadstool(nature, p, rng)
	elseif roll < 0.55 then
		Props.plant("bush", nature, p, rng)
	elseif roll < 0.8 then
		Props.plant("tuft", nature, p, rng, roll > 0.7 and RGB(210, 170, 230) or nil)
	end
end
PLANTERS.desert = function(nature, p, near, roll, rng) -- cactus, árboles secos, huesos
	local x, z = p.X, p.Z
	if roll < 0.14 and near > 5 and free(p, 6, 0.3, 11) then
		cactus(nature, p, rng, rng:NextNumber(0.8, 1.2))
	elseif roll < 0.2 and near > 6 and free(p, 8, 0.3, 12) then
		deadTree(nature, p, rng)
	elseif roll < 0.23 and free(p, 12, 0.3, 4) then
		bones(nature, p)
	elseif roll < 0.38 and grid:isFlat(x, z, 4) then
		Props.plant("boulder", nature, p, rng, rng:NextInteger(3, 7))
	elseif roll < 0.62 then
		Props.plant("tuft", nature, p, rng, roll > 0.55 and RGB(214, 170, 120) or nil)
	end
end
PLANTERS.snow = function(nature, p, near, roll, rng) -- pinos nevados y hielo
	local x, z = p.X, p.Z
	if roll < 0.4 + math.noise(x / 60, z / 60, 7.7) * 0.4 and near > 7 then
		local k = rng:NextNumber(0.9, 1.4)
		if free(p, 10 * k, 0.4, 20 * k) then
			snowPine(nature, p, rng, k)
		end
	elseif roll < 0.5 and free(p, 6, 0.3, 8) then
		iceCrystal(nature, p, rng)
	elseif roll < 0.62 and grid:isFlat(x, z, 4) then
		Props.plant("boulder", nature, p, rng, rng:NextInteger(4, 8))
	elseif roll < 0.78 then
		Props.plant("tuft", nature, p, rng)
	end
end
PLANTERS.volcano = function(nature, p, near, roll, rng)
	if roll < 0.18 and free(p, 4, 0.3, 12) then
		obsidian(nature, p, rng)
	elseif roll < 0.24 and free(p, 6, 0.3, 4) then
		vent(nature, p)
	elseif roll < 0.32 and near > 6 and free(p, 8, 0.3, 12) then
		deadTree(nature, p, rng)
	elseif roll < 0.44 and grid:isFlat(p.X, p.Z, 4) then
		Props.plant("boulder", nature, p, rng, rng:NextInteger(3, 6))
	end
end
PLANTERS.crystal = function(nature, p, near, roll, rng)
	if roll < 0.2 and near > 6 then
		local k = rng:NextNumber(0.6, 1.2)
		if free(p, 6 * k, 0.3, 24 * k) then
			crystalSpire(nature, p, rng, k)
		end
	elseif roll < 0.3 and near > 8 then
		local k = rng:NextNumber(0.8, 1.1)
		if free(p, 12 * k, 0.3, 14 * k) then
			skyTree(nature, p, rng, k)
		end
	elseif roll < 0.42 and grid:isFlat(p.X, p.Z, 4) then
		Props.plant("boulder", nature, p, rng, rng:NextInteger(3, 6))
	elseif roll < 0.72 then
		Props.plant("tuft", nature, p, rng, roll > 0.6 and RGB(222, 200, 255) or nil)
	end
end

local ROCKY = { snow = true, snow2 = true, crag = true, crag2 = true, redrock = true, redrock2 = true, basalt = true, basalt2 = true, quartz = true, quartz2 = true }
local BARE = { riverbed = true, swampbed = true, lagoonbed = true, lavabed = true, dirt = true, stone = true, stone2 = true }

local function plantAll(map)
	local rng = Random.new(2026)
	local nature = Instance.new("Model")
	nature.Name = "Vegetacion"
	nature.Parent = map
	grid:scatter(rng, 25, function(p, kind, near, roll)
		if near <= 5 or BARE[kind] then
			return
		end
		if ROCKY[kind] then
			if roll < 0.12 and grid:isFlat(p.X, p.Z, 4) then
				Props.plant("boulder", nature, p, rng, rng:NextInteger(4, 9))
			end
			return
		end
		PLANTERS[World.Regions[Layout.regionAt(p.X, p.Z)].key](nature, p, near, roll, rng)
	end)
end

------------------------------------------------------------------ RÍO, LAGO Y CAMINOS
local function buildWater(map, rng)
	local m = Instance.new("Model")
	m.Name = "RioYLago"
	m.Parent = map
	water(m)
	-- Cascada donde nace el río, al pie de la sierra.
	local source = Layout.RIVER[1]
	local nextPoint = Layout.RIVER[2]
	waterfall(m, CFrame.lookAt(V(source[1], source[3] - 2, source[2]), V(nextPoint[1], source[3] - 2, nextPoint[2])))
	-- Islote con ruinas, nenúfares y juncos.
	ruins(m, V(ISLAND[1], 2, ISLAND[2]))
	spot("Treasure", V(ISLAND[1], 2.6, ISLAND[2]), {})
	for _ = 1, 16 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = LAKE[3] - rng:NextNumber(3, 12)
		local p = V(LAKE[1] + math.cos(a) * r, 0.25, LAKE[2] + math.sin(a) * r)
		if (V(p.X, 0, p.Z) - V(ISLAND[1], 0, ISLAND[2])).Magnitude > ISLAND[3] + 5 then
			box(m, 2.4, 0.25, 2, C(p), RGB(98, 136, 78), SOFT)
			if rng:NextNumber() < 0.4 then
				box(m, 0.9, 0.7, 0.9, C(p + V(0.3, 0.45, 0)), RGB(226, 196, 196), SOFT)
			end
		end
	end
	for _ = 1, 14 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = LAKE[3] - 1
		for _ = 1, 3 do
			local h = rng:NextNumber(3.4, 5.4)
			local p = V(LAKE[1] + math.cos(a) * r + rng:NextNumber(-1.4, 1.4), -2, LAKE[2] + math.sin(a) * r + rng:NextNumber(-1.4, 1.4))
			box(m, 0.3, h + 1, 0.3, C(p + V(0, h / 2 + 0.5, 0)), RGB(118, 142, 78), SOFT)
			box(m, 0.6, 1.2, 0.6, C(p + V(0, h + 1, 0)), RGB(122, 86, 58), SOFT)
		end
	end
	-- Pasarela de madera hasta el islote, desde la orilla del camino.
	local shore = V(LAKE[1] - LAKE[3] - 6, 2.2, ISLAND[2])
	Props.bridge(m, shore, V(ISLAND[1] - ISLAND[3] + 2, 2.2, ISLAND[2]), 6)
end

-- Faroles a lo largo del camino principal y entrada de la base de mechas.
local function buildMechaGate(map)
	local m = Instance.new("Model")
	m.Name = "PuertaMechas"
	m.Parent = map
	-- Puerta de madera de la base de mechas, en la explanada del norte.
	local gateAt = V(0, World.MECHA_FLOOR, Z0 + 6)
	local face = Props.gate(m, CFrame.lookAt(gateAt, gateAt + V(0, 0, 1)), 30, "BASE DE MECHAS")
	face.Name = "MechaGateSign"
	for _, s in { -1, 1 } do
		Props.fence(m, V(s * 20, World.MECHA_FLOOR, Z0 + 8), V(s * 44, World.MECHA_FLOOR, Z0 + 8), s > 0)
	end
	-- Losa de la parcela de mechas (MechaWorld pone su relieve 1 stud por encima).
	box(map, 960, 4, 1120, C(0, World.MECHA_FLOOR - 2, Z0 - 560), Relief.ROCK, { Name = "Ground", CanCollide = true, CastShadow = false })
end

------------------------------------------------------------------ LUZ
function WorldBuilder.lighting()
	Lighting.ClockTime = 14.5
	Lighting.GeographicLatitude = 22
	Lighting.Brightness = 2.3
	Lighting.Ambient = RGB(112, 112, 118)
	Lighting.OutdoorAmbient = RGB(128, 128, 132)
	Lighting.ColorShift_Top = RGB(255, 238, 208)
	Lighting.EnvironmentDiffuseScale = 0.25
	Lighting.EnvironmentSpecularScale = 0.1
	Lighting.GlobalShadows = true
	local function effect(class, props)
		local e = Lighting:FindFirstChildOfClass(class) or Instance.new(class)
		for k, v in props do
			e[k] = v
		end
		e.Parent = Lighting
	end
	effect("Atmosphere", { Density = 0.32, Offset = 0.12, Color = RGB(204, 216, 220), Decay = RGB(168, 184, 190), Glare = 0, Haze = 1.4 })
	effect("ColorCorrectionEffect", { Saturation = 0.02, Contrast = 0.08, Brightness = 0 })
	effect("BloomEffect", { Intensity = 0.14, Size = 18, Threshold = 1.8 })
	local clouds = workspace.Terrain:FindFirstChildOfClass("Clouds") or Instance.new("Clouds")
	clouds.Cover = 0.55
	clouds.Density = 0.6
	clouds.Color = RGB(250, 248, 244)
	clouds.Parent = workspace.Terrain
end

------------------------------------------------------------------ MONTAJE
-- Paredes invisibles en el borde del mundo a pie (hasta las nubes: volando se pasa).
local function limits(map)
	local h = World.Sky.CLOUD_BOTTOM
	local props = { Name = "Limit", Transparency = 1, CanCollide = true, CanQuery = false, CastShadow = false }
	local w, d = X1 - X0, Z1 - Z0
	box(map, w + 8, h, 4, C((X0 + X1) / 2, h / 2 - 10, Z1 + 2), RGB(255, 255, 255), props)
	box(map, 4, h, d, C(X0 - 2, h / 2 - 10, (Z0 + Z1) / 2), RGB(255, 255, 255), props)
	box(map, 4, h, d, C(X1 + 2, h / 2 - 10, (Z0 + Z1) / 2), RGB(255, 255, 255), props)
	for _, s in { -1, 1 } do -- al norte, a los lados de la base de mechas
		local x0, x1 = s < 0 and X0 or 480, s < 0 and -480 or X1
		box(map, x1 - x0, h, 4, C((x0 + x1) / 2, h / 2 - 10, Z0 - 2), RGB(255, 255, 255), props)
	end
end

function WorldBuilder.build()
	for _, name in { "Map", "Baseplate", "SpawnLocation" } do
		local old = workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	local map = Instance.new("Folder")
	map.Name = "Map"
	map:SetAttribute("Version", 0) -- a medias: si algo falla, se rehace
	map.Parent = workspace
	spots = Instance.new("Folder")
	spots.Name = "Spots"
	spots.Parent = map
	WorldBuilder.lighting()

	local g = WorldBuilder.grid()
	local land = Instance.new("Model")
	land.Name = "Relieve"
	land.Parent = map
	g:plinth(land, { 6, 8, 10 })
	g:terrain(land)
	task.wait()
	local rng = Random.new(1214)
	buildWater(map, rng)
	buildMechaGate(map)
	for index, extract in World.EXTRACTS do
		buildExtract(map, extract, index)
	end
	for id in World.Regions do
		buildRegion(map, id, rng)
		task.wait()
	end
	buildSky(map)
	limits(map)
	plantAll(map)
	local left = Settle.fix(map)
	if left > 0 then
		warn("[WorldBuilder] quedan", left, "caras que pueden parpadear")
	end
	map:SetAttribute("Version", World.VERSION)
	return map
end

return WorldBuilder
