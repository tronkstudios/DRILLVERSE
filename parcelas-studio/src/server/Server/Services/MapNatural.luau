-- Estilo natural del mapa: colinas escalonadas, caminos de tierra, arroyo, puentes de
-- madera y campos de minería llanos, rectangulares y con bordillo.
-- Aquí están la plaza, toda la superficie y la Pradera (zona 1); las minas, en MapMines.
--
-- La rejilla y las losas las hace MapRelief. La altura sale de los sitios llanos
-- (FLATS, PATHS): cerca de ellos el suelo es llano; al alejarse sube en escalones.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Models = require(Shared.Models)
local Props = require(script.Parent.MapProps)
local MapGates = require(script.Parent.MapGates)
local Relief = require(script.Parent.MapRelief)
local Zones = require(script.Parent.MapZonesSurface)
local Wild = require(script.Parent.MapWild)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB

local X0, X1, Z0, Z1 = -272, 272, -720, 140
local WATER = 0.2        -- nivel del arroyo
local FIELD = 76         -- media anchura reservada a cada campo

local MapNatural = {}
MapNatural.STYLED = { [1] = true, [3] = true } -- zonas que ya usan buildField de aquí
MapNatural.SPAWN = V(0, 2, 62)

local GROUND, ROCK = Relief.GROUND, Relief.ROCK
local grid -- relieve de la superficie; se calcula al construir

------------------------------------------------------------------ TRAZADO
-- Discos y rectángulos llanos: { x, z, medio ancho, medio fondo, altura, disco? }.
local FLATS = {
	{ 0, 0, 98, 98, 2, true },        -- plaza
	{ 0, 146, 92, 6, 0 },             -- enlace con la calle de las minas
	{ -160, -350, FIELD, FIELD, 8 },  -- Pradera, en alto
	{ 160, -350, FIELD, FIELD, 0 },   -- Bosque de Setas
	{ -160, -610, FIELD, FIELD, 2 },  -- Playa de Coral, sobre la arena
	{ 160, -610, FIELD, FIELD, 0 },
	{ -54, -308, 14, 12, 6 },         -- puesto de venta de la Pradera
	{ 60, -456, 25, 25, 1, true },    -- laguna
	{ -228, -494, 22, 20, 1, true },  -- charca de marea entre las dunas de la Playa
	{ -168, -482, 9, 8, 6 },          -- mirador en lo alto de la duna
}
-- Caminos: media anchura y puntos { x, z, altura }.
local PATHS = {
	{ 7, { { 0, -40, 2 }, { 0, -92, 2 }, { -16, -134, 3 }, { -42, -184, 4 }, { -46, -240, 5 }, { -26, -300, 4 }, { -12, -350, 4 }, { 4, -420, 3 }, { -8, -500, 1 }, { 0, -560, 0 }, { 0, -724, 0 } } },
	{ 7, { { -12, -350, 4 }, { -52, -350, 6 }, { -84, -350, 8 } } },
	{ 6, { { -12, -350, 4 }, { 22, -350, 2 }, { 54, -350, 2 }, { 84, -350, 0 } } },
	{ 6, { { 0, -610, 0 }, { -44, -610, 1 }, { -84, -610, 2 } } },
	-- Sendero de la duna: de la Playa sube al mirador y baja a la Pradera.
	{ 4, { { -174, -534, 2 }, { -170, -512, 4 }, { -168, -488, 6 }, { -162, -458, 7 }, { -160, -430, 8 } } },
	{ 6, { { 0, -610, 0 }, { 84, -610, 0 } } },
	{ 7, { { 0, 40, 2 }, { 0, 96, 2 }, { 0, 144, 0 } } },
	{ 5, { { -20, -20, 2 }, { -56, -46, 2 } } },
	{ 5, { { 20, -20, 2 }, { 56, -46, 2 } } },
	{ 5, { { 30, 8, 2 }, { 66, 8, 2 } } },
	{ 5, { { -30, 8, 2 }, { -70, 8, 2 } } },
}
-- Arroyo: baja de la cascada, pasa bajo el puente y acaba en la laguna.
local STREAM = { 6, { { 44, -234, 2 }, { 34, -286, 2 }, { 38, -350, 2 }, { 42, -402, 2 }, { 58, -440, 1 } } }
local POND = { 60, -456, 21 }
local PONDS = { POND, { -228, -494, 17 } }
-- La costa: alrededor de la Playa de Coral el suelo es arena y las peñas, roca clara.
local function coast(x, z)
	return x < -66 and z < -462 + math.noise(x / 30, z / 30, 3.3) * 10
end
-- Peñas con forma fija (la cascada): { x, z, medio ancho, medio fondo, altura }.
local CRAGS = { { 46, -198, 38, 24, 10 }, { 46, -206, 24, 18, 17 } }

-- Altura y tipo de suelo de un punto.
local function sample(x, z)
	local wobble = math.noise(x / 11, z / 11, 7.3)
	local inside, total, sum, near = nil, 0, 0, math.huge
	local function add(d, h)
		local w = 1 / (d + 2) ^ 3
		total += w
		sum += w * h
		near = math.min(near, d)
	end
	for i, f in FLATS do
		local d = Relief.flatDistance(f, x, z)
		add(d, f[5])
		if d == 0 then
			inside = { f[5], i }
		end
	end
	local kind, pathHeight
	for _, path in PATHS do
		local d, h = Relief.along(path[2], x, z)
		add(math.max(0, d - path[1] - 2), h)
		if d < path[1] + wobble * 2.6 then
			kind, pathHeight = "dirt", h
		end
	end
	local ds, hs = Relief.along(STREAM[2], x, z)
	local pond = math.huge
	for _, p in PONDS do
		pond = math.min(pond, math.sqrt((x - p[1]) ^ 2 + (z - p[2]) ^ 2) - p[3])
	end
	add(math.max(0, ds - STREAM[1] - 3), hs)
	if ds < STREAM[1] + wobble * 2 or pond < wobble * 5 then
		return -2, "bed", 0
	end

	if inside then
		if inside[2] == 1 then -- plaza: losas en el centro, tierra y hierba alrededor
			local r = math.sqrt(x * x + z * z)
			if r < 32 + wobble * 3 then
				return 2, (math.floor(x / 8) + math.floor(z / 8)) % 2 == 0 and "stone" or "stone2", 0
			end
		end
		local tone = math.noise(x / 46, z / 46, 2.1) > 0.12 and "meadow" or "grass"
		if coast(x, z) then
			tone = math.noise(x / 46, z / 46, 2.1) > 0.12 and "sand" or "sand2"
		end
		return pathHeight and inside[2] == 1 and math.round(pathHeight) or inside[1], kind or tone, 0
	elseif kind then
		return math.round(pathHeight), kind, 0
	end

	-- Monte: sube en escalones de 4 al alejarse de lo llano; más alto hacia el borde.
	local edge = math.min(x - X0, X1 - x, Z1 - z, z - Z0)
	local lift = math.clamp((near - 10) / 46, 0, 1) * (8 + 18 * (math.noise(x / 88, z / 88, 4.7) + 0.42))
	lift += math.clamp((near - 6) / 16, 0, 1) * math.clamp((46 - edge) / 34, 0, 1) * 12
	lift += math.noise(x / 24, z / 24, 9.1) * 2.4 * math.clamp((near - 12) / 12, 0, 1)
	local height = math.round(sum / total) + math.max(0, math.floor(lift / 4)) * 4
	for _, crag in CRAGS do
		local dx, dz = math.max(0, math.abs(x - crag[1]) - crag[3] - wobble * 4), math.max(0, math.abs(z - crag[2]) - crag[4])
		if dx + dz == 0 and near > 3 then
			height = math.max(height, crag[5])
		end
	end
	local patch = math.noise(x / 40, z / 40, 2.1)
	if coast(x, z) then -- dunas en escalones; lo más alto, peña
		if height >= 12 then
			return height, patch > 0 and "crag" or "crag2", near
		end
		return height, patch > 0.1 and "sand" or "sand2", near
	end
	return height, patch > 0.16 and "meadow" or patch < -0.2 and "grass2" or "grass", near
end

-- Altura del suelo bajo un punto de la superficie.
function MapNatural.heightAt(x, z)
	grid = grid or Relief.new({ x0 = X0, x1 = X1, z0 = Z0, z1 = Z1, base = -4, water = WATER, sample = sample })
	return grid:heightAt(x, z)
end

------------------------------------------------------------------ VEGETACIÓN Y DETALLES
-- Bosquecillos por manchas de ruido, siempre fuera de caminos, campos y plaza.
local function plants(model, rng)
	local nature = Instance.new("Model")
	nature.Name = "Vegetacion"
	nature.Parent = model
	grid:scatter(rng, 15, function(p, kind, near, roll)
		if near <= 5 or kind == "bed" or kind == "dirt" then
			return
		end
		local x, z = p.X, p.Z
		if kind == "sand" or kind == "sand2" or kind == "crag" or kind == "crag2" then
			if roll < 0.16 and near > 8 then
				Wild.palm(nature, p, rng, rng:NextNumber(0.85, 1.2))
			elseif roll < 0.3 and grid:isFlat(x, z, 4) then
				Props.plant("boulder", nature, p, rng, rng:NextInteger(3, 7))
			elseif roll < 0.62 then
				Wild.dune(nature, p, rng)
			end
			return
		end
		if roll < 0.34 + math.noise(x / 70, z / 70, 12.9) * 0.9 and near > 8 then
			if math.noise(x / 60, z / 60, 21.5) > 0 then
				Props.plant("oak", nature, p, rng, rng:NextNumber(0.85, 1.25))
			else
				Props.plant("pine", nature, p, rng, rng:NextNumber(0.85, 1.35))
			end
		elseif roll < 0.5 then
			Props.plant("bush", nature, p, rng)
		elseif roll < 0.6 and grid:isFlat(x, z, 4) then
			Props.plant("boulder", nature, p, rng, rng:NextInteger(4, 8))
		elseif roll < 0.64 and grid:isFlat(x, z, 8) then
			Props.plant("log", nature, p, rng)
		elseif roll < 0.67 then
			Props.plant("stump", nature, p, rng)
		elseif roll < 0.95 then
			Props.plant("tuft", nature, p, rng, roll > 0.82 and RGB(228, 214, 190) or roll > 0.76 and RGB(196, 146, 140) or nil)
		end
	end)
end

-- Matas y flores en la orilla de los caminos: rompen la línea sin estorbar el paso.
local function waysides(model, rng)
	for _, path in PATHS do
		for i = 1, #path[2] - 1 do
			local a, b = path[2][i], path[2][i + 1]
			local from, to = V(a[1], 0, a[2]), V(b[1], 0, b[2])
			local length = (to - from).Magnitude
			local side = (to - from).Unit:Cross(Vector3.yAxis)
			for t = 8, length - 6, 13 do
				for _, s in { -1, 1 } do
					local p = from:Lerp(to, t / length) + side * s * (path[1] + rng:NextNumber(3, 6))
					local height, kind = grid:at(p.X, p.Z)
					if (kind == "grass" or kind == "meadow" or kind == "grass2") and rng:NextNumber() < 0.6 then
						local at = V(p.X, height, p.Z)
						if rng:NextNumber() < 0.25 then
							Props.plant("boulder", model, at, rng, rng:NextNumber(1.8, 3))
						else
							Props.plant("tuft", model, at, rng, rng:NextNumber() < 0.4 and RGB(228, 214, 190) or nil)
						end
					end
				end
			end
		end
	end
end

local function waterfall(model)
	local at = C(44, 0, -224)
	local wet = dark(ROCK, 0.12)
	for i, r in { { -13, 12, 9, 8 }, { 13, 14, 9, 9 }, { -9, 18, 6, 5 }, { 10, 19, 6, 5 } } do
		box(model, r[3], r[2], r[4], at * C(r[1], r[2] / 2 - 2, 1), i % 2 == 0 and ROCK or wet, { CanCollide = true })
		box(model, r[3] - 1.4, 1, r[4] - 1.2, at * C(r[1], r[2] - 1.6, 1), GROUND.grass2, { CanCollide = true })
	end
	box(model, 18, 17, 5, at * C(0, 6.5, 2.6), wet, { CanCollide = true })
	local water = RGB(132, 178, 186)
	box(model, 9, 0.7, 8, at * C(0, 15.4, 1), water, { Transparency = 0.2, CastShadow = false })
	for i = -1, 1 do -- cortina de agua en tres paños
		box(model, 2.8, 16 - math.abs(i), 0.8, at * C(i * 3, 7.6, -0.6 - (i + 1) * 0.35), i == 0 and light(water, 0.25) or water, { Transparency = 0.18, CastShadow = false })
	end
	for i = 0, 5 do -- espuma y piedras al pie
		box(model, 2.2, 0.7, 1.8, at * C(-5 + i * 2, 0.5 + i % 2 * 0.2, -3 - i % 3), RGB(226, 236, 234), { Transparency = 0.15, CastShadow = false })
	end
	box(model, 3.4, 2.6, 3, at * C(-7, 0.6, -5), ROCK, { CanCollide = true })
	box(model, 2.6, 2, 2.8, at * C(7, 0.4, -6), light(ROCK, 0.06), { CanCollide = true })
end

-- Piedras dentro del agua, juncos y nenúfares en la laguna.
local function pond(model, rng, POND)
	for _ = 1, 12 do
		local angle = rng:NextNumber(0, math.pi * 2)
		local r = POND[3] - rng:NextNumber(2, 9)
		local p = V(POND[1] + math.cos(angle) * r, WATER, POND[2] + math.sin(angle) * r)
		box(model, 2.4, 0.25, 2, C(p), RGB(98, 136, 78), { CastShadow = false })
		if rng:NextNumber() < 0.4 then
			box(model, 0.9, 0.7, 0.9, C(p + V(0.3, 0.45, 0)), RGB(226, 196, 196), { CastShadow = false })
		end
	end
	for _ = 1, 9 do
		local angle = rng:NextNumber(0, math.pi * 2)
		local r = POND[3] - 1
		for _ = 1, 3 do
			local h = rng:NextNumber(3.4, 5.4)
			local p = V(POND[1] + math.cos(angle) * r + rng:NextNumber(-1.4, 1.4), -2, POND[2] + math.sin(angle) * r + rng:NextNumber(-1.4, 1.4))
			box(model, 0.3, h + 1, 0.3, C(p + V(0, h / 2 + 0.5, 0)), RGB(118, 142, 78), { CastShadow = false })
			box(model, 0.6, 1.2, 0.6, C(p + V(0, h + 1, 0)), RGB(122, 86, 58), { CastShadow = false })
		end
	end
end

-- Toda la superficie: relieve, agua, vegetación y piezas de los caminos. Aquí no hay
-- tiendas ni zonas. prompt(parte, acción, objeto, distancia) lo pone MapBuilder.
function MapNatural.buildSurface(prompt)
	local rng = Random.new(1987)
	grid = Relief.new({ x0 = X0, x1 = X1, z0 = Z0, z1 = Z1, base = -4, water = WATER, sample = sample })
	local model = Instance.new("Model")
	model.Name = "Superficie"
	model.Parent = workspace.Map -- se ve crecer y no entra todo de golpe
	grid:plinth(model, { 5, 7, 8, 10, 12 })
	grid:terrain(model)
	local detail = Instance.new("Model")
	detail.Name = "Detalles"
	detail.Parent = model
	waterfall(detail)
	for _, p in PONDS do
		pond(detail, rng, p)
	end
	Props.bridge(detail, V(24, 2.2, -350), V(52, 2.2, -350), 12)

	-- Señales en los cruces, con los nombres de verdad.
	Props.signpost(detail, V(6, MapNatural.heightAt(6, -330), -330), {
		{ Fields[3].name .. " y más", "N" }, { Fields[2].name, "E" }, { Fields[1].name, "W" }, { "Plaza", "S" },
	})
	Props.signpost(detail, V(18, 0, -594), { { "Subsuelo", "N" }, { Fields[4].name, "E" }, { Fields[3].name, "W" }, { "Plaza", "S" } })

	-- Puesto de venta junto a la Pradera, mirando al camino.
	local _, counter = Props.sellStand(detail, C(-64, 6, -299)) -- al oeste de la vía de las vagonetas
	counter:SetAttribute("Shop", "Sell")
	prompt(counter, "Vender mochila", "Vender", 16)

	-- Faroles en las curvas y vallas donde el camino roza el monte.
	for _, p in { { -10, -108, 90 }, { -28, -176, 90 }, { -60, -236, -90 }, { -56, -292, 90 }, { -60, -338, 180 }, { 14, -338, 180 }, { 60, -340, 180 }, { 16, -430, 90 }, { -18, -520, -90 }, { 12, -650, 90 } } do
		Props.lamp(detail, C(p[1], MapNatural.heightAt(p[1], p[2]), p[2]) * A(0, math.rad(p[3]), 0))
	end
	local look = V(-168, MapNatural.heightAt(-168, -482), -482) -- mirador de la duna
	Props.bench(detail, CFrame.lookAt(look + V(4, 0, -2), look + V(4, 0, -12)))
	Props.lamp(detail, C(look + V(-6, 0, 4)) * A(0, math.rad(90), 0))
	for i, f in { { -34, -214, -34, -246 }, { -60, -364, -53, -364 }, { 20, -372, 20, -400 }, { 14, -672, 14, -704 } } do
		local h = math.max(MapNatural.heightAt(f[1], f[2]), MapNatural.heightAt(f[3], f[4]))
		Props.fence(detail, V(f[1], h, f[2]), V(f[3], h, f[4]), i % 2 == 0)
	end
	return model
end

-- Plantas de toda la superficie. Va lo último: solo ocupan el sitio que queda libre.
function MapNatural.plant()
	local rng = Random.new(1988)
	local model = workspace.Map.Superficie
	waysides(model.Detalles, rng)
	plants(model, rng)
end

------------------------------------------------------------------ PLAZA
function MapNatural.buildHub(prompt)
	local rng = Random.new(62)
	local hub = Instance.new("Model")
	hub.Name = "Plaza"
	hub.Parent = workspace.Map
	local Y = 2
	Props.headframe(hub, C(0, Y, 0))

	local function shop(make, key, action, object, cf)
		local _, counter = make(hub, cf)
		counter:SetAttribute("Shop", key)
		prompt(counter, action, object, 18)
	end
	local south = A(0, math.rad(180), 0)
	shop(Props.drillShop, "Drills", "Abrir tienda", "Taladros", C(-54, Y, -66) * south)
	shop(Props.robotShop, "Miners", "Abrir tienda", "Robots mineros", C(54, Y, -66) * south)
	shop(Props.sellShop, "Sell", "Vender mochila", "Vender", CFrame.lookAt(V(82, Y, 8), V(0, Y, 8)))

	-- Clasificaciones en tablones de madera, al oeste.
	local empty = {}
	for i = 1, 10 do
		empty[i] = i .. ".  ---"
	end
	for i, def in { { "Coins", "MONEDAS GANADAS" }, { "Rocks", "ROCAS ROTAS" }, { "Enemies", "ENEMIGOS" } } do
		local at = V(-82, Y, -20 + (i - 1) * 28)
		local face = Props.board(hub, CFrame.lookAt(at, at + V(1, 0, 0)), 17, 15, def[2], empty)
		face:SetAttribute("Leaderboard", def[1])
	end
	local news = V(-40, Y, 74)
	Props.board(hub, CFrame.lookAt(news, news - V(0, 0, 1)), 15, 8, "NOVEDADES", { "12 zonas, todas a pie", "60 minerales", "Tus robots te acompañan" })

	Props.signpost(hub, V(20, Y, -82), { { "Zonas de minerales", "N" }, { "Vender", "E" }, { "Minas privadas", "S" } })
	Props.signpost(hub, V(18, Y, 92), { { "Plaza", "N" }, { "Minas privadas", "S" } })

	-- Bancos, farolas y macetas alrededor del centro.
	for i, s in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		Props.bench(hub, C(s[1] * 17, Y, s[2] * 25) * A(0, math.rad(s[2] < 0 and 0 or 180), 0))
		Props.lamp(hub, C(s[1] * 27, Y, s[2] * 27) * A(0, math.rad(s[1] * 90), 0))
		Props.pot(hub, C(s[1] * 22, Y, s[2] * 26), i % 2 == 0 and RGB(216, 150, 120) or RGB(228, 206, 150))
	end
	-- Carga junto al castillete: cajas, sacos y una vagoneta.
	Props.crate(hub, C(10, Y, -9), 3.4, RGB(150, 146, 140))
	Props.crate(hub, C(13.6, Y, -7), 2.8)
	Props.sack(hub, C(10.4, Y, -5))
	Props.barrel(hub, C(-10.4, Y, 8))
	Props.barrel(hub, C(-13.2, Y, 6.6), RGB(96, 130, 140))

	-- Árboles grandes y arbustos en el borde: pocos y bien puestos.
	for _, p in { { -84, -50 }, { 84, -48 }, { 78, 52 }, { -62, 66 }, { 48, 80 }, { -22, -90 }, { 92, -18 } } do
		Props.oak(hub, V(p[1], Y, p[2]), rng, rng:NextNumber(1.05, 1.4))
	end
	for _, p in { { -78, -60 }, { 76, -56 }, { 70, 60 }, { -70, 58 }, { 56, 74 }, { -30, -84 }, { 88, 34 } } do
		Props.bush(hub, V(p[1], Y, p[2]), rng)
	end
	for _ = 1, 46 do
		local angle, r = rng:NextNumber(0, math.pi * 2), rng:NextNumber(40, 94)
		local x, z = math.cos(angle) * r, math.sin(angle) * r
		local _, kind = grid:at(x, z)
		local busy = (math.abs(math.abs(x) - 54) < 18 and math.abs(z + 60) < 26) or (x > 58 and math.abs(z - 8) < 16) or (x > 30 and x < 66 and z > 26 and z < 42)
		if not busy and (kind == "grass" or kind == "meadow") then
			Props.plant("tuft", hub, V(x, Y, z), rng, rng:NextNumber() < 0.45 and RGB(228, 214, 190) or nil)
		end
	end
	Props.fence(hub, V(-12, Y, 98), V(-40, Y, 90), false)
	Props.fence(hub, V(26, Y, 96), V(44, Y, 88), true)

	-- Aparición: losa de piedra al sur, mirando a las tiendas.
	local at = C(MapNatural.SPAWN)
	Props.masonry(hub, at * C(0, -0.5, 0), 13, 1, 13, 1, 3.2)
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = V(11, 0.6, 11)
	spawn.CFrame = at * C(0, 0.5, 0)
	spawn.Color = RGB(182, 174, 160)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = hub
	return hub
end

------------------------------------------------------------------ CAMPOS DE MINERÍA
-- Paleta de cada campo: suelo en dos tonos cercanos y piedra del bordillo.
local FIELD_STYLE = {
	[1] = { RGB(152, 176, 92), RGB(143, 167, 86), { RGB(150, 144, 132), RGB(162, 156, 143), RGB(140, 134, 123) } },
	[3] = { Zones.coral.ground[1], Zones.coral.ground[2], Zones.coral.stones },
}

-- Campo llano con bordillo bajo. Devuelve el modelo y P(x, y, z), con +X hacia la puerta.
-- chest(modelo, punto) esconde el cofre de la zona; los encargos los etiqueta MapBuilder.
function MapNatural.buildField(field, chest)
	local style = FIELD_STYLE[field.id]
	local rng = Random.new(400 + field.id)
	local model = Instance.new("Model")
	model.Name = field.name
	model:SetAttribute("FieldId", field.id)
	local c, f = field.center, field.entry == "E" and 1 or -1
	local function P(x, y, z)
		return c + V(x * f, y, z)
	end
	for i = 0, 6 do
		for j = 0, 6 do
			box(model, 20, 1.6, 20, C(c + V(-60 + i * 20, -0.5, -60 + j * 20)), (i + j) % 2 == 0 and style[1] or style[2], { Name = "Tile", CanCollide = true, CastShadow = false })
		end
	end
	-- Bordillo de sillares: bajo, para entrar y salir saltando por cualquier lado.
	local stones = style[3]
	local function curb(x, z, sx, sz, n)
		local h = 1.5 + n % 3 * 0.15
		box(model, sx, h + 0.8, sz, C(c + V(x, h / 2 - 0.4, z)), stones[n % 3 + 1], { CanCollide = true })
		box(model, sx - 0.5, 0.2, sz - 0.5, C(c + V(x, h + 0.08, z)), light(stones[n % 3 + 1], 0.12), { CastShadow = false })
	end
	local framed = field.id ~= 1 -- la Pradera va sin marco: la hierba sigue hacia fuera (PraderaPedrusca)
	for i = 0, framed and 13 or -1 do
		local at = -65 + i * 10
		for _, s in { -1, 1 } do
			curb(at, s * 71.2, 9.8, 2.4, i + (s > 0 and 1 or 0))
			if not (s == f and math.abs(at) < 11) then
				curb(s * 71.2, at, 2.4, 9.8, i + (s > 0 and 2 or 0))
			end
		end
	end
	for _, x in framed and { -1, 1 } or {} do
		for _, z in { -1, 1 } do -- mojones de las esquinas
			Props.masonry(model, C(c + V(x * 71.2, 0, z * 71.2)), 3.6, 3, 3.6, 2, 2)
			box(model, 4.2, 0.5, 4.2, C(c + V(x * 71.2, 3.2, z * 71.2)), light(stones[2], 0.1))
		end
	end
	local out = CFrame.lookAt(P(71, 0.2, 0), P(90, 0.2, 0))
	local title = MapGates.build(field.theme, model, out, field.name)
	local function W(x, z)
		return V(x, MapNatural.heightAt(x, z), z)
	end

	local theme = field.id ~= 1 and Zones[field.theme]
	if theme then -- decorado propio del tema (Playa: faro, pecio, palmeras, corales...)
		theme.decor({ m = model, rng = rng, P = P, W = W })
		chest(model, W(theme.hide[1], theme.hide[2]))
		return model, P, out, title
	end

	-- Decorado: todo fuera del bordillo, para que el campo quede limpio.
	for _, p in { { -52, -84 }, { 30, -86 }, { -20, 84 }, { 46, 86 } } do
		local at = P(p[1], 0, p[2])
		Props.oak(model, V(at.X, MapNatural.heightAt(at.X, at.Z), at.Z), rng, rng:NextNumber(1, 1.35))
	end
	-- Carro de heno junto a la puerta, por dentro.
	local cart = C(P(57, 0.3, -52))
	Props.planks(model, cart * C(0, 2, 0), 8, 1.2, 5, 1)
	for _, s in { -1, 1 } do
		Props.slats(model, cart * C(0, 3, s * 2.6), 8, 1.8, 0.4, 5)
		for _, x in { -2.4, 2.4 } do -- ruedas de bloques
			box(model, 2.6, 1.2, 0.6, cart * C(x, 1.3, s * 3), Props.BEAM, { CanCollide = true })
			box(model, 1.2, 2.6, 0.6, cart * C(x, 1.3, s * 3), Props.BEAM, { CanCollide = true })
			box(model, 0.7, 0.7, 0.9, cart * C(x, 1.3, s * 3), Props.IRON)
		end
	end
	for i, b in { { -2, 4, 0, 3.4 }, { 1.6, 3.9, 0.3, 3 }, { -0.2, 6, 0, 2.8 } } do
		box(model, b[4], 2, b[4] + 0.6, cart * C(b[1], b[2], b[3]), i % 2 == 0 and RGB(206, 178, 98) or RGB(216, 190, 112), { CanCollide = true })
		box(model, 0.4, 2.2, b[4] + 0.8, cart * C(b[1], b[2], b[3]), RGB(168, 136, 72))
	end
	local hide = P(-80, 0, -106) -- fuera del campo, detrás de los árboles
	chest(model, V(hide.X, MapNatural.heightAt(hide.X, hide.Z), hide.Z))
	return model, P, out, title
end

return MapNatural
