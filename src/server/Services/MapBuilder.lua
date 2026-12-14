-- Construye el mundo entero de bloques, sin portales: todo se recorre a pie.
--   Plaza (280 x 280) en el centro de la superficie, con la calle de las minas al sur.
--   Al norte, una gran avenida une las tres regiones:
--     1 Superficie (y 0) -> escalinata -> 2 Subsuelo, en una mina a cielo abierto
--     (y -40) -> gran escalera -> 3 Alturas (y 40) -> camino a la parcela reservada.
-- Las zonas salen de Config/Fields; su decorado, de MapThemes.
-- Reglas: rejilla, sin giros raros y, al final, Settle deja a cero las caras que parpadean.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Mine = require(Shared.Config.Mine)
local Models = require(Shared.Models)
local NumberFormat = require(Shared.NumberFormat)
local Settle = require(Shared.Settle)
local MapThemes = require(script.Parent.MapThemes)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local NEON = { Material = Enum.Material.Neon, CastShadow = false }

local HUB = 140       -- media anchura de la plaza
local HALF = 70       -- media anchura de cada zona
local SEA = -8
local ROAD = 8        -- media anchura de la avenida
local STREET_END = 430
local WOOD, FENCE = RGB(186, 124, 70), RGB(252, 252, 255)
local GRASS, SAND = RGB(98, 206, 70), RGB(240, 208, 146)

local REGIONS = {
	{ name = "Superficie", color = RGB(52, 168, 76), top = 0 },
	{ name = "Subsuelo", color = RGB(138, 84, 214), top = -40 },
	{ name = "Alturas", color = RGB(44, 138, 232), top = 40 },
}
local ORANGE = RGB(240, 126, 36)

-- Parcela reservada para los mechas: 960 de ancho x 1120 de fondo, llana y vacía.
local LAND = { edge = V(0, 40, -2140), width = 960, depth = 1120 }

local MapBuilder = {}
MapBuilder.LAND = LAND
MapBuilder.HALF = HALF

local rng = Random.new(1987)

local function newModel(name)
	local model = Instance.new("Model")
	model.Name = name
	return model
end

------------------------------------------------------------------ TERRENO
-- Acantilado en estratos completos, con flecos de hierba a distancias fijas.
local function cliff(parent, r, top, base, lip, soil, stone)
	local cx, cz, w, d = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2, r[3] - r[1], r[4] - r[2]
	box(parent, w + 1.4, 1.4, d + 1.4, C(cx, top - 1.1, cz), dark(lip, 0.16), { CanCollide = true })
	box(parent, w + 0.6, 3, d + 0.6, C(cx, top - 3.2, cz), soil, { CanCollide = true })
	local y, layer = top - 4.6, 0
	while y > base do
		local h = math.min(layer % 2 == 0 and 4 or 3, y - base + 0.5)
		local out = 1.2 + math.min(layer, 6) * 0.9
		local tone = ({ light(stone, 0.12), stone, dark(stone, 0.14) })[layer % 3 + 1]
		box(parent, w + out * 2, h, d + out * 2, C(cx, y - h / 2, cz), tone, { CanCollide = true })
		y -= h
		layer += 1
	end
	for _, side in { V(0, 0, -1), V(0, 0, 1), V(-1, 0, 0), V(1, 0, 0) } do
		local along = V(math.abs(side.Z), 0, math.abs(side.X))
		local length, reach = along.X > 0 and w or d, (along.X > 0 and d or w) / 2
		for i = 0, math.floor(length / 10) - 1 do
			local h = ({ 2, 3, 2, 4 })[i % 4 + 1]
			local p = V(cx, top - 1.8 - h / 2, cz) + side * (reach + 0.5) + along * (-length / 2 + 5 + i * 10)
			box(parent, along.X * 6 + math.abs(side.X) * 1, h, along.Z * 6 + math.abs(side.Z) * 1, C(p), dark(lip, 0.08), { CastShadow = false })
		end
	end
end

-- Suelo de una región: una gran losa con franjas de otro tono, como césped segado.
local function ground(parent, r, top, color, stripe)
	local cx, cz, w, d = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2, r[3] - r[1], r[4] - r[2]
	box(parent, w, 4, d, C(cx, top - 2, cz), color, { Name = "Ground", CanCollide = true, CastShadow = false })
	local n = math.floor(d / 40)
	for i = 0, n - 1 do
		box(parent, w - 2, 0.3, d / n / 2, C(cx, top, r[2] + (i + 0.5) * d / n), stripe or light(color, 0.1), { Name = "Ground", CastShadow = false })
	end
end

-- Camino recto de losas claras con bordillo. from y to comparten X o Z.
local function road(parent, from, to, half, color)
	color = color or SAND
	local diff = to - from
	local len, dir = diff.Magnitude, diff.Unit
	local across = V(math.abs(dir.Z), 0, math.abs(dir.X))
	local along = V(math.abs(dir.X), 0, math.abs(dir.Z))
	local n = math.max(1, math.round(len / 16))
	for i = 1, n do
		local p = from + dir * len * (i - 0.5) / n
		local size = across * half * 2 + along * len / n
		box(parent, size.X, 1, size.Z, C(p), i % 2 == 0 and color or light(color, 0.25), { Name = "Tile", CanCollide = true, CastShadow = false })
	end
	for _, s in { -1, 1 } do
		local size = across * 1.4 + along * len
		box(parent, size.X, 1.3, size.Z, C((from + to) / 2 + across * s * (half + 0.7)), dark(color, 0.2), { CanCollide = true, CastShadow = false })
	end
end

-- Escalera maciza hacia el norte (-Z), con barandilla escalonada y farolillos.
local function stairs(parent, start, steps, depth, rise, half, base, color)
	for i = 1, steps do
		local top = start.Y + rise * i
		local z = start.Z - depth * (i - 0.5)
		local low = math.max(base, rise < 0 and top - 8 or -60)
		box(parent, half * 2, top - low, depth, C(start.X, (top + low) / 2, z), i % 2 == 0 and color or light(color, 0.2), { CanCollide = true })
	end
	for i = 0, steps / 5 - 1 do
		local a, b = start.Y + rise * (i * 5), start.Y + rise * (i * 5 + 5)
		local high, low = math.max(a, b) + 2.6, math.max(base, math.min(a, b) - 4)
		local z = start.Z - depth * (i * 5 + 2.5)
		for _, s in { -1, 1 } do
			local x = start.X + s * (half + 1.2)
			box(parent, 2.4, high - low, depth * 5, C(x, (high + low) / 2, z), i % 2 == 0 and FENCE or dark(FENCE, 0.07), { CanCollide = true })
			if i % 2 == 0 then
				box(parent, 1.6, 2, 1.6, C(x, high + 1, z), dark(color, 0.4))
				box(parent, 2, 1.6, 2, C(x, high + 2.8, z), RGB(255, 232, 150), NEON)
			end
		end
	end
end

local function fenceLine(parent, from, to, color, step)
	local diff = to - from
	local len = diff.Magnitude
	if len < 2 then
		return
	end
	local along = diff.Unit
	local posts = math.max(1, math.round(len / step))
	for i = 0, posts do
		local p = from + along * len * i / posts
		box(parent, 1.6, 4, 1.6, C(p + V(0, 2, 0)), FENCE, { CanCollide = true })
		box(parent, 2.1, 0.7, 2.1, C(p + V(0, 4.3, 0)), color)
	end
	for _, h in { 1.4, 3 } do
		box(parent, math.abs(along.X) * len + math.abs(along.Z) * 0.7, 0.8, math.abs(along.Z) * len + math.abs(along.X) * 0.7, C((from + to) / 2 + V(0, h, 0)), dark(FENCE, 0.06), { CanCollide = true })
	end
end

-- Muro invisible: las zonas cerradas solo se cruzan por su puerta.
local function wall(parent, from, to, height)
	local diff, middle = to - from, (from + to) / 2
	box(parent, math.max(math.abs(diff.X), 1), height, math.max(math.abs(diff.Z), 1), C(middle + V(0, height / 2, 0)), FENCE, { Name = "Limit", Transparency = 1, CanCollide = true, CanQuery = false, CastShadow = false })
end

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

------------------------------------------------------------------ PLAZA
local function plazaTone(x, z, i, j)
	local ring = math.max(math.abs(x), math.abs(z))
	local even = (i + j) % 2 == 0
	if math.abs(x) < 10 then -- la avenida cruza la plaza
		return even and SAND or light(SAND, 0.25)
	elseif ring > 120 then
		return RGB(86, 178, 255)
	elseif ring < 40 then -- gran claro central
		return even and RGB(255, 196, 96) or RGB(255, 216, 140)
	end
	return even and RGB(232, 226, 218) or RGB(216, 210, 206)
end

local function buildHub()
	local hub = newModel("Plaza")
	for i = 0, 13 do
		for j = 0, 13 do
			local x, z = -130 + i * 20, -130 + j * 20
			box(hub, 20, 1, 20, C(x, 0, z), plazaTone(x, z, i, j), { Name = "Tile", CanCollide = true, CastShadow = false })
		end
	end

	-- Calle de tiendas al norte y venta al este, separadas y lejos del paso.
	local function shop(make, key, action, object, at, look)
		local cf = CFrame.lookAt(at, look)
		local model, counter = make(hub, cf)
		Models.resize(model, cf, 1.4)
		counter:SetAttribute("Shop", key)
		prompt(counter, action, object, 20)
	end
	shop(Models.drillShop, "Drills", "Abrir tienda", "Taladros", V(-62, 0.5, -104), V(-62, 0.5, 0))
	shop(Models.robotShop, "Miners", "Abrir tienda", "Robots mineros", V(62, 0.5, -104), V(62, 0.5, 0))
	shop(Models.sellShop, "Sell", "Vender mochila", "Vender", V(112, 0.5, -14), V(0, 0.5, -14))

	-- Rincón de clasificaciones, al oeste.
	local empty = {}
	for i = 1, 10 do
		empty[i] = i .. ".  ---"
	end
	for i, def in { { "Coins", "MONEDAS GANADAS", RGB(236, 156, 30) }, { "Rocks", "ROCAS ROTAS", RGB(52, 150, 224) }, { "Enemies", "ENEMIGOS DERROTADOS", RGB(222, 70, 74) } } do
		local at = V(-124, 0.5, -62 + (i - 1) * 42)
		box(hub, 10, 0.6, 30, C(at + V(0, 0.3, 0)), RGB(90, 94, 120), { CanCollide = true })
		local face = Models.board(hub, CFrame.lookAt(at, at + V(1, 0, 0)), 24, 22, def[2], def[3], empty)
		face:SetAttribute("Leaderboard", def[1])
	end

	-- Fuente con el taladro gigante (sureste) y tablones de novedades (suroeste).
	Models.statue(hub, V(84, 0.5, 88))
	for _, s in { -1, 1 } do
		Models.bench(hub, CFrame.lookAt(V(84 + s * 24, 0.5, 88), V(84 + s * 40, 0.5, 88)))
	end
	for i, def in {
		{ "NOVEDADES", RGB(232, 76, 86), { "12 zonas, todas a pie", "60 minerales", "Tus robots te acompañan", "Encargos en cada zona" } },
		{ "CÓDIGOS", RGB(46, 160, 220), { "Muy pronto podrás", "canjear códigos", "aquí mismo" } },
	} do
		local at = V(-96 + (i - 1) * 36, 0.5, 112)
		Models.board(hub, CFrame.lookAt(at, at - V(0, 0, 1)), 18, 11, def[1], def[2], def[3])
	end

	-- Señales: dentro de la plaza, a los lados del paso.
	local r1, r2, r3 = REGIONS[1], REGIONS[2], REGIONS[3]
	Models.signpost(hub, V(28, 0.5, 44), {
		{ "Zonas de minerales", r1.color, "N" }, { "Vender", RGB(40, 166, 80), "E" }, { "Minas privadas", ORANGE, "S" },
	})
	Models.signpost(hub, V(-28, 0.5, -124), { { r3.name, r3.color, "N" }, { r2.name, r2.color, "N" }, { r1.name, r1.color, "N" } })

	-- Arcos de salida: regiones (norte) y minas privadas (sur), limpios por las dos caras.
	local function arch(z, front, back, color)
		for _, s in { -1, 1 } do
			box(hub, 7, 1.6, 7, C(s * 18, 1.1, z), RGB(62, 68, 98), { CanCollide = true })
			for i = 0, 3 do
				box(hub, 4.6, 5, 4.6, C(s * 18, 4.4 + i * 5, z), i % 2 == 0 and color or FENCE, { CanCollide = true })
			end
			box(hub, 6, 1.6, 6, C(s * 18, 22.7, z), RGB(62, 68, 98))
		end
		local title = Models.sign(hub, C(0, 28, z), 42, 8, front, color)
		for _, gui in title:GetChildren() do
			if gui:IsA("SurfaceGui") and gui.Face == Enum.NormalId.Front then
				gui.Label.Text = back
			end
		end
	end
	arch(-136, "ZONAS DE MINERALES", "DRILLVERSE", r1.color)
	arch(136, "DRILLVERSE", "MINAS PRIVADAS", ORANGE)

	-- Verde y luces solo en el borde: el centro queda libre.
	local leaf = { RGB(86, 200, 84), RGB(255, 160, 196), RGB(150, 214, 70) }
	for i, p in { V(-128, 0, -128), V(128, 0, -128), V(-128, 0, 128), V(128, 0, 128), V(128, 0, 36), V(-128, 0, 62) } do
		box(hub, 13, 1.4, 13, C(p + V(0, 0.9, 0)), RGB(250, 246, 236), { CanCollide = true })
		box(hub, 11, 1.8, 11, C(p + V(0, 1, 0)), RGB(84, 186, 74), { CanCollide = true })
		Models.tree(hub, p + V(0, 1.9, 0), leaf[i % 3 + 1], rng)
	end
	for _, s in { -1, 1 } do
		for _, z in { -70, 0, 110 } do
			Models.lamp(hub, V(s * 18, 0.5, z), RGB(255, 226, 140))
		end
		Models.planter(hub, C(s * 40, 0.5, 134), 22)
		Models.planter(hub, C(s * 108, 0.5, -134), 22)
		fenceLine(hub, V(s * 24, 0, 139), V(s * 139, 0, 139), ORANGE, 14)
		fenceLine(hub, V(s * 24, 0, -139), V(s * 139, 0, -139), ORANGE, 14)
		fenceLine(hub, V(s * 139, 0, -139), V(s * 139, 0, 139), ORANGE, 14)
	end

	-- Punto de aparición, al sur del claro y mirando a las tiendas.
	box(hub, 18, 0.8, 18, C(0, 0.6, 84), RGB(62, 68, 98), { CanCollide = true })
	local spawn = Instance.new("SpawnLocation")
	spawn.Anchored = true
	spawn.Size = V(15, 0.8, 15)
	spawn.CFrame = C(0, 1, 84)
	spawn.Color = RGB(255, 150, 50)
	spawn.Material = Enum.Material.SmoothPlastic
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.Parent = hub
	return hub
end

------------------------------------------------------------------ CALLE DE LAS MINAS
-- Cada parcela mira a la calle con su -Z local.
local function buildPlot(parent, id, size, floor)
	local west = id % 2 == 1 -- impares a un lado de la calle, pares al otro
	local row = math.ceil(id / 2) - 1
	local center = V(west and -46 or 46, 0, 186 + row * 66)
	local cf = CFrame.lookAt(center, center + V(west and 1 or -1, 0, 0))
	local plot = newModel("Mina" .. id)
	plot:SetAttribute("Plot", id)
	plot:SetAttribute("Center", cf)
	local half = size / 2
	for i = 0, 3 do
		for j = 0, 3 do
			box(plot, 12, 1, 12, cf * C(-18 + i * 12, floor - 0.5, -18 + j * 12), (i + j) % 2 == 0 and RGB(150, 112, 78) or RGB(166, 126, 90), { Name = "Tile", CanCollide = true, CastShadow = false })
		end
	end
	local function edge(x0, z0, x1, z1)
		fenceLine(plot, (cf * C(x0, floor, z0)).Position, (cf * C(x1, floor, z1)).Position, RGB(255, 170, 60), 12)
	end
	local e = half - 1
	edge(-e, -e, -e, e)
	edge(e, -e, e, e)
	edge(-e, -e, -9, -e)
	edge(9, -e, e, -e)

	-- Pared de roca con la boca de la mina al fondo.
	local stone = RGB(128, 132, 148)
	for i = -4, 4 do
		if i ~= 0 then
			local h = 14 - math.abs(i) * 2
			box(plot, 5, h, 4, cf * C(i * 5 + (i > 0 and 0.5 or -0.5), floor + h / 2, 20.6), i % 2 == 0 and stone or dark(stone, 0.12), { CanCollide = true })
			box(plot, 4, h * 0.45, 2, cf * C(i * 5, floor + h * 0.22, 17.9), light(stone, 0.08), { CanCollide = true })
		end
	end
	box(plot, 7, 9, 2, cf * C(0, floor + 4.5, 21.5), RGB(26, 22, 32), { CanCollide = true })
	box(plot, 12, 4, 4.4, cf * C(0, floor + 11.5, 20.6), stone)
	for _, s in { -1, 1 } do
		box(plot, 1.2, 9, 1.4, cf * C(s * 3.6, floor + 4.5, 18.6), WOOD, { CanCollide = true })
		box(plot, 0.3, 0.3, 7, cf * C(s * 1.2, floor + 0.15, 17), RGB(170, 176, 196))
		-- Arco con el nombre del dueño: el cartel queda por encima de los postes.
		box(plot, 2.4, 10, 2.4, cf * C(s * 10, floor + 5, -23), WOOD, { CanCollide = true })
		box(plot, 3.2, 1, 3.2, cf * C(s * 10, floor + 10.4, -23), RGB(255, 170, 60))
	end
	box(plot, 9.4, 1.4, 1.6, cf * C(0, floor + 9.4, 18.6), dark(WOOD, 0.15))
	Models.cart(plot, cf * C(0, floor, 15.4), RGB(255, 206, 50), 0)
	Models.sign(plot, cf * C(0, floor + 13.6, -23), 24, 4.4, "MINA LIBRE", ORANGE, "NameSign")

	local _, counter = Models.upgradeStand(plot, cf * C(16, floor, -14) * A(0, math.rad(90), 0))
	counter.Name = "UpgradeCounter"
	prompt(counter, "Mejorar", "Tu mina y tus robots", 11)
	Models.lamp(plot, (cf * C(-20, floor, -19)).Position, RGB(255, 226, 140))
	plot.Parent = parent
end

local function buildStreet(service)
	local street = newModel("CalleDeLasMinas")
	local r = { -90, HUB, 90, STREET_END }
	ground(street, r, 0, GRASS)
	cliff(street, r, 0, SEA - 2, GRASS, RGB(156, 104, 62), RGB(140, 142, 150))
	road(street, V(0, 0, HUB), V(0, 0, STREET_END - 12), ROAD)
	for _, s in { -1, 1 } do
		fenceLine(street, V(s * 89, 0, HUB + 2), V(s * 89, 0, STREET_END - 1), ORANGE, 16)
		for row = 0, 4 do
			Models.lamp(street, V(s * 13, 0, 153 + row * 66), RGB(255, 226, 140))
			Models.pine(street, V(s * 80, 0, 153 + row * 66), RGB(60, 165, 90))
		end
	end
	fenceLine(street, V(-89, 0, STREET_END - 1), V(89, 0, STREET_END - 1), ORANGE, 16)
	Models.signpost(street, V(-34, 0, 152), { { "Plaza", ORANGE, "N" }, { "Minas privadas", ORANGE, "S" } })
	for id = 1, Mine.PLOTS do
		buildPlot(street, id, service.PLOT_SIZE, service.PLOT_FLOOR)
	end
	return street
end

------------------------------------------------------------------ REGIONES
-- Puesto de venta junto a la avenida: no hay que volver a la plaza para vender.
local function sellStand(parent, pos)
	local side = pos.X > 0 and -1 or 1
	local _, counter = Models.stand(parent, CFrame.lookAt(pos, pos + V(side, 0, 0)), "VENDER", RGB(44, 186, 84), 14)
	counter:SetAttribute("Shop", "Sell")
	prompt(counter, "Vender mochila", "Vender", 16)
	local ores = { RGB(255, 206, 50), RGB(176, 72, 255), RGB(255, 60, 80), RGB(60, 150, 255) }
	for i = 0, 3 do
		box(parent, 1.8, 1.8, 1.8, counter.CFrame * C(-4.5 + i * 3, 3, 0), ores[i + 1])
	end
	Models.crate(parent, pos + V(-side * 2, 0, 11), 4)
	Models.barrel(parent, pos + V(-side * 2, 0, -11))
end

-- Caminos a las puertas, señal en cada cruce y puesto de venta entre cruces.
local function connect(parent, region, color)
	local list = {}
	for _, field in Fields do
		if field.region == region then
			table.insert(list, field)
		end
	end
	local top = REGIONS[region].top
	local tone = REGIONS[region].color
	for i = 1, #list, 2 do
		local west, east = list[i], list[i + 1]
		local z = west.center.Z
		road(parent, V(-ROAD - 1.4, top, z), V(-HALF - 24, top, z), 7, color)
		if east.theme ~= "islands" then
			road(parent, V(ROAD + 1.4, top, z), V(HALF + 24, top, z), 7, color)
		else
			road(parent, V(ROAD + 1.4, top, z), V(60, top, z), 7, color)
		end
		local arrows = { { west.name, tone, "W" }, { east.name, tone, "E" } }
		local onward = i == 1 and (list[3].name .. " y más") or (REGIONS[region + 1] and REGIONS[region + 1].name) or "Tierra de titanes"
		table.insert(arrows, 1, { onward, i == 1 and tone or (REGIONS[region + 1] or REGIONS[region]).color, "N" })
		table.insert(arrows, { "Plaza", ORANGE, "S" })
		Models.signpost(parent, V(30, top, z + 22), arrows)
	end
	sellStand(parent, V(-30, top, (list[1].center.Z + list[3].center.Z) / 2))
end

-- Paisaje entre zonas: grupos de árboles y arbustos, nunca sobre los caminos.
local function groves(parent, top, spots, makers)
	for i, p in spots do
		local at = V(p[1], top, p[2])
		makers[(i - 1) % #makers + 1](parent, at)
		makers[i % #makers + 1](parent, at + V(13, 0, 6))
		makers[(i + 1) % #makers + 1](parent, at + V(2, 0, 14))
	end
end

local function lampRow(parent, top, z0, z1, color)
	for z = z0, z1, -64 do
		for _, s in { -1, 1 } do
			Models.lamp(parent, V(s * 14, top, z), color)
		end
	end
end

local function buildSurface()
	local model = newModel("Superficie")
	local r = { -270, -720, 270, HUB }
	ground(model, r, 0, GRASS)
	cliff(model, r, 0, -46, GRASS, RGB(156, 104, 62), RGB(140, 142, 150))
	road(model, V(0, 0, -HUB), V(0, 0, -720), ROAD)
	connect(model, 1)
	lampRow(model, 0, -170, -690, RGB(255, 226, 140))
	for _, s in { -1, 1 } do
		fenceLine(model, V(s * 269, 0, -719), V(s * 269, 0, 139), RGB(255, 170, 60), 22)
		fenceLine(model, V(s * 92, 0, 139), V(s * 269, 0, 139), RGB(255, 170, 60), 22)
		fenceLine(model, V(s * 14, 0, -719), V(s * 269, 0, -719), RGB(255, 170, 60), 22)
	end
	local greens = { RGB(86, 200, 84), RGB(150, 214, 70), RGB(255, 160, 196) }
	local makers = {
		function(m, p) Models.tree(m, p, greens[rng:NextInteger(1, 3)], rng) end,
		function(m, p) Models.bush(m, p, RGB(76, 186, 84)) end,
		function(m, p) Models.pine(m, p, RGB(60, 165, 90)) end,
		function(m, p) Models.flower(m, p, rng) end,
	}
	groves(model, 0, {
		{ -56, -200 }, { 48, -216 }, { -190, -190 }, { 180, -210 }, { -110, -240 }, { 110, -235 }, { -230, -110 }, { 200, -100 }, { -210, 20 }, { 190, 60 },
		{ -56, -300 }, { 46, -420 }, { -150, -478 }, { 150, -478 }, { -230, -476 }, { 220, -470 }, { 52, -530 }, { -60, -560 }, { -120, -700 }, { 120, -704 }, { -220, -702 }, { 210, -700 },
	}, makers)
	return model
end

-- Mina a cielo abierto: paredes en terrazas hacia dentro y escalinata de bajada.
local function buildUnderground()
	local model = newModel("Subsuelo")
	local top, floor, rock = -40, RGB(120, 98, 150), RGB(112, 92, 132)
	ground(model, { -270, -1500, 270, -720 }, top, floor, light(floor, 0.07))
	local tones = { RGB(92, 74, 112), RGB(104, 84, 122), RGB(128, 100, 116), RGB(150, 112, 96), RGB(168, 122, 80) }
	for layer = 0, 4 do
		local h = layer == 4 and 12 or 10
		local y = -48 + layer * 10 + h / 2
		local inset = 30 + (4 - layer) * 5 -- abajo salen más
		for _, s in { -1, 1 } do
			box(model, inset, h, 780, C(s * (300 - inset / 2), y, -1110), tones[layer + 1], { CanCollide = true })
			-- Fondo, con hueco para la gran escalera.
			box(model, 287, h, inset, C(s * 156.5, y, -1530 + inset / 2), tones[layer + 1], { CanCollide = true })
		end
	end
	for _, s in { -1, 1 } do -- borde con hierba
		box(model, 30, 2, 810, C(s * 285, 5, -1125), GRASS, { CanCollide = true })
		box(model, 257, 2, 30, C(s * 141.5, 5, -1515), GRASS, { CanCollide = true })
		for i = 0, 7 do
			Models.pine(model, V(s * (280 + i % 2 * 8), 6, -770 - i * 96), RGB(60, 165, 90))
			-- Vigas, vetas y cristales en las paredes.
			local z = -800 - i * 92
			box(model, 4, 30, 4, C(s * 248, -25, z), WOOD, { CanCollide = true })
			box(model, 8, 3, 8, C(s * 248, -9, z), dark(WOOD, 0.2))
			Models.crystal(model, V(s * 240, top, z - 40), ({ RGB(176, 72, 255), RGB(90, 220, 255), RGB(255, 120, 200) })[i % 3 + 1], rng, true)
		end
	end
	stairs(model, V(0, 0, -720), 40, 4, -1, 12, top - 2, RGB(176, 132, 92))
	road(model, V(0, top, -880), V(0, top, -1390), ROAD, RGB(196, 170, 210))
	connect(model, 2, RGB(196, 170, 210))
	lampRow(model, top, -900, -1380, RGB(190, 150, 255))
	groves(model, top, {
		{ -60, -850 }, { 50, -850 }, { -150, -830 }, { 140, -835 }, { -60, -1000 }, { 46, -1090 }, { -150, -1150 }, { 150, -1150 }, { -56, -1230 }, { 50, -1330 }, { -130, -1400 }, { 130, -1400 }, { -210, -1420 }, { 205, -1420 },
	}, {
		function(m, p) Models.crystal(m, p, RGB(176, 100, 255), rng) end,
		function(m, p) Models.mushroom(m, p, RGB(90, 220, 255)) end,
		function(m, p) Models.crate(m, p, 4) end,
		function(m, p) Models.crystal(m, p, RGB(90, 220, 255), rng) end,
	})
	return model
end

local function buildHeights()
	local model = newModel("Alturas")
	local top, floor = 40, RGB(150, 208, 130)
	local stone = RGB(168, 156, 176)
	stairs(model, V(0, -40, -1390), 80, 2.5, 1, 12, -60, RGB(206, 196, 214))
	box(model, 24, 100, 10, C(0, -10, -1595), RGB(206, 196, 214), { Name = "Tile", CanCollide = true })
	for _, r in { { -270, -2040, 60, -1600 }, { 60, -2040, 270, -1822 } } do
		ground(model, r, top, floor)
		cliff(model, r, top, SEA - 2, floor, RGB(170, 120, 90), stone)
	end
	local path = RGB(236, 232, 244)
	road(model, V(0, top, -1600), V(0, top, -2040), ROAD, path)
	connect(model, 3, path)
	lampRow(model, top, -1620, -2030, RGB(170, 226, 255))
	local blue = REGIONS[3].color
	for _, s in { -1, 1 } do
		fenceLine(model, V(s * 16, top, -1601), V(s < 0 and -269 or 59, top, -1601), blue, 20)
		fenceLine(model, V(s * 26, top, -2039), V(s * 269, top, -2039), blue, 20)
	end
	fenceLine(model, V(-269, top, -2039), V(-269, top, -1601), blue, 22)
	fenceLine(model, V(269, top, -2039), V(269, top, -1823), blue, 22)
	fenceLine(model, V(59, top, -1601), V(59, top, -1679), blue, 20)
	fenceLine(model, V(59, top, -1701), V(59, top, -1821), blue, 20)
	fenceLine(model, V(61, top, -1823), V(269, top, -1823), blue, 20)
	groves(model, top, {
		{ -60, -1650 }, { 34, -1630 }, { -56, -1760 }, { 36, -1760 }, { -150, -1800 }, { -230, -1796 }, { -60, -1880 }, { 50, -1960 }, { -56, -2000 }, { 150, -2016 }, { -150, -2016 },
	}, {
		function(m, p) Models.pine(m, p, RGB(90, 190, 150)) end,
		function(m, p) Models.bush(m, p, RGB(120, 210, 150)) end,
		function(m, p) Models.tree(m, p, RGB(190, 150, 240), rng) end,
		function(m, p) Models.flower(m, p, rng) end,
	})
	return model
end

-- Parcela llana y vacía para las zonas de mechas, unida por un camino ancho.
local function buildLand()
	local model = newModel("ParcelaMechas")
	local e = LAND.edge
	local r = { e.X - LAND.width / 2, e.Z - LAND.depth, e.X + LAND.width / 2, e.Z }
	local sand, stone = RGB(206, 180, 132), RGB(134, 124, 130)
	box(model, LAND.width, 4, LAND.depth, C(e.X, e.Y - 2, e.Z - LAND.depth / 2), sand, { Name = "Ground", CanCollide = true, CastShadow = false })
	cliff(model, r, e.Y, SEA - 2, sand, RGB(170, 120, 80), stone)
	local way = { -24, e.Z, 24, -2040 }
	ground(model, way, e.Y, sand)
	cliff(model, way, e.Y, SEA - 2, sand, RGB(170, 120, 80), stone)
	road(model, V(0, e.Y, -2040), e, 14, RGB(222, 204, 168))
	for _, s in { -1, 1 } do
		fenceLine(model, V(s * 23, e.Y, -2041), V(s * 23, e.Y, e.Z + 1), REGIONS[3].color, 16)
	end
	return model
end

------------------------------------------------------------------ ZONAS
local function buildField(field, service)
	local model = newModel(field.name)
	local c, f = field.center, field.entry == "E" and 1 or -1
	model:SetAttribute("FieldId", field.id)
	local accent, tone = field.accent, field.ground
	local function P(x, y, z) -- +X local = hacia la puerta
		return c + V(x * f, y, z)
	end

	-- Suelo a cuadros sobre una terraza de dos alturas.
	local spots
	if field.theme ~= "islands" then
		for i = 0, 6 do
			for j = 0, 6 do
				box(model, 20, 1, 20, C(c + V(-60 + i * 20, -0.5, -60 + j * 20)), (i + j) % 2 == 0 and tone or light(tone, 0.1), { Name = "Tile", CanCollide = true, CastShadow = false })
			end
		end
		box(model, 141, 1.2, 141, C(c + V(0, -0.9, 0)), dark(tone, 0.22), { CanCollide = true })
		box(model, 142.4, 2.6, 142.4, C(c + V(0, -2.4, 0)), field.stone, { CanCollide = true })
		box(model, 64, 0.4, 14, C(P(37, 0.1, 0)), light(tone, 0.4), { CanCollide = true, CastShadow = false })
		for i = 1, 2 do -- dos peldaños hasta la puerta
			box(model, 6, i, 22, C(P(HALF + 10 - i * 3, -2 + i / 2, 0)), light(tone, 0.2 + i * 0.1), { CanCollide = true })
		end
		for _, s in { -1, 1 } do
			fenceLine(model, P(-HALF + 1, 0, s * (HALF - 1)), P(HALF - 1, 0, s * (HALF - 1)), accent, 17)
			fenceLine(model, P(HALF - 1, 0, s * 15), P(HALF - 1, 0, s * (HALF - 1)), accent, 17)
		end
		fenceLine(model, P(-HALF + 1, 0, -HALF + 1), P(-HALF + 1, 0, HALF - 1), accent, 17)
	end
	for _, s in { -1, 1 } do
		wall(model, P(-HALF, -2, s * HALF), P(HALF, -2, s * HALF), 34)
		wall(model, P(HALF, -2, s * 11), P(HALF, -2, s * HALF), 34)
	end
	wall(model, P(-HALF, -2, -HALF), P(-HALF, -2, HALF), 34)

	-- Arco de entrada: nombre limpio arriba y el requisito debajo, en la puerta.
	local gate = CFrame.lookAt(P(HALF - 2, 0, 0), P(HALF + 10, 0, 0))
	for _, s in { -1, 1 } do
		box(model, 6, 1.4, 6, gate * C(s * 13, 0.7, 0), dark(accent, 0.5), { CanCollide = true })
		for i = 0, 3 do
			box(model, 4, 4, 4, gate * C(s * 13, 3 + i * 4, 0), i % 2 == 0 and accent or FENCE, { CanCollide = true })
		end
		box(model, 5.4, 1.4, 5.4, gate * C(s * 13, 17.7, 0), dark(accent, 0.4))
	end
	box(model, 22, 2.2, 3, gate * C(0, 17.6, 0), dark(accent, 0.3))
	local title = box(model, 36, 7, 2, gate * C(0, 23, 0), REGIONS[field.region].color, { Name = "ZoneSign" })
	box(model, 37.2, 8.2, 1.4, gate * C(0, 23, 0), FENCE)
	Models.writeOn(title, field.name)
	if field.id > 1 then -- la primera zona está siempre abierta
		local barrier = box(model, 22, 16.4, 0.8, gate * C(0, 8.3, 0), accent, {
			Name = "Barrier", Material = Enum.Material.Neon, Transparency = 0.4, CanCollide = true, CastShadow = false,
		})
		Models.writeOn(barrier, NumberFormat(field.requiredPower) .. " de potencia\ny los encargos de\n" .. Fields[field.id - 1].name)
		barrier:SetAttribute("FieldId", field.id)
		CollectionService:AddTag(barrier, "FieldBarrier")
	end

	-- Sitios libres en el borde, en rejilla de 1 stud; nunca delante de la puerta.
	local used = {}
	local function reserve(x, z, size)
		table.insert(used, { x, z, size })
	end
	local function edge(size)
		local limit = math.floor(HALF - 5 - size / 2)
		for _ = 1, 160 do
			local x, z = rng:NextInteger(-limit, limit), rng:NextInteger(-limit, limit)
			if (math.abs(x) > 49 + size / 4 or math.abs(z) > 49 + size / 4) and not (x > 30 and math.abs(z) < 18 + size / 2) then
				local free = true
				for _, u in used do
					local gap = (u[3] + size) / 2 + 0.5
					if math.abs(u[1] - x) < gap and math.abs(u[2] - z) < gap then
						free = false
						break
					end
				end
				if free then
					reserve(x, z, size)
					return P(x, 0, z)
				end
			end
		end
		return nil
	end
	reserve(56, 32, 22) -- tablón de encargos
	spots = MapThemes.build(field, { m = model, c = c, f = f, P = P, rng = rng, edge = edge, reserve = reserve })

	-- Tablón de encargos, junto a la puerta (el cliente escribe tu progreso).
	local boardAt = field.theme == "islands" and P(60, 0, 12) or P(60, 0, 32)
	local lines = {}
	for i, mission in field.missions do
		lines[i] = mission.text or mission.kind == "break" and "Rompe rocas de la zona" or "Consigue " .. (mission.ore or "")
	end
	lines[4] = field.hint
	local face = Models.board(model, CFrame.lookAt(boardAt, boardAt - V(f, 0, 0)), 16, 11, "ENCARGOS", accent, lines)
	face:SetAttribute("Missions", field.id)
	face:AddTag("MissionBoard")

	local rocks = Instance.new("Folder")
	rocks.Name = "Rocks"
	rocks.Parent = model
	if not spots then -- 20 rocas en el claro central
		spots = {}
		for _ = 1, 20 do
			for _ = 1, 120 do
				local p = P(rng:NextInteger(-40, 40), 0, rng:NextInteger(-40, 40))
				local free = math.abs(p.Z - c.Z) > 9 or (p.X - c.X) * f < 20
				for _, other in spots do
					free = free and (other - p).Magnitude >= 15
				end
				if free then
					table.insert(spots, p)
					break
				end
			end
		end
	end
	for _, p in spots do
		local _, place = service.spawnRock(field, p, rocks)
		place()
	end
	return model
end

------------------------------------------------------------------ MAR Y CIELO
local function buildScenery()
	local scenery = newModel("Entorno")
	local blue = RGB(58, 176, 244)
	local function sea(x0, z0, x1, z1)
		box(scenery, x1 - x0, 8, z1 - z0, C((x0 + x1) / 2, SEA - 4, (z0 + z1) / 2), blue, { Name = "Water", CanCollide = true, CastShadow = false })
	end
	sea(-1000, -722, 1000, 1200) -- el hueco de la mina a cielo abierto queda seco
	sea(-1000, -1528, -298, -722)
	sea(298, -1528, 1000, -722)
	sea(-1000, -3500, 1000, -1528)
	for _, s in { -1, 1 } do
		for i = 0, 2 do
			local z1 = 1200 - i * 1566
			sea(math.min(s * 1000, s * 3000), z1 - 1566, math.max(s * 1000, s * 3000), z1)
		end
	end
	for i = 0, 70 do -- olas en filas ordenadas, a los lados
		local s = i % 2 == 0 and 1 or -1
		box(scenery, 12 + i % 3 * 6, 0.4, 2.4, C(s * (330 + i * 37 % 300), SEA + 0.1, 400 - i * 37), RGB(150, 222, 255), { Name = "Wave", CastShadow = false })
	end
	for i, r in { { -270, -722, 270, HUB }, { -90, HUB, 90, STREET_END } } do -- playa y espuma
		local cx, cz, w, d = (r[1] + r[3]) / 2, (r[2] + r[4]) / 2, r[3] - r[1], r[4] - r[2]
		box(scenery, w + 44, 1, d + 44, C(cx, SEA + 0.1 + i * 0.13, cz), RGB(224, 246, 255), { Name = "Foam", CastShadow = false })
		box(scenery, w + 30, 2, d + 30, C(cx, SEA + 0.5 + i * 0.13, cz), RGB(255, 232, 170), { Name = "Beach", CanCollide = true, CastShadow = false })
	end
	for i, p in { V(-400, SEA, 60), V(420, SEA, -120), V(-430, SEA, -420), V(400, SEA, -560), V(-260, SEA, 330), V(260, SEA, 380) } do -- islotes
		local w = 28 + i % 3 * 8
		box(scenery, w + 10, 2, w + 10, C(p + V(0, 0.6, 0)), RGB(255, 232, 170))
		box(scenery, w, 6, w, C(p + V(0, 3.4, 0)), RGB(156, 104, 62))
		box(scenery, w + 1, 1.6, w + 1, C(p + V(0, 6.8, 0)), GRASS)
		Models.tree(scenery, p + V(-6, 7.6, 3), RGB(86, 200, 84), rng)
		Models.pine(scenery, p + V(7, 7.6, -5), RGB(60, 165, 90))
	end
	for i = 0, 35 do -- nubes a los dos lados de la avenida
		local s = i % 2 == 0 and 1 or -1
		local p = V(s * (190 + i * 53 % 260), 170 + i % 5 * 16, 400 - i * 78)
		local w = 40 + i % 4 * 10
		box(scenery, w, 10, 24, C(p), FENCE, { CastShadow = false })
		box(scenery, w * 0.6, 16, 18, C(p + V(w * 0.1, 3, 0)), FENCE, { CastShadow = false })
		box(scenery, w * 0.5, 7, 18, C(p + V(w * 0.6, -0.6, 2)), FENCE, { CastShadow = false })
	end
	return scenery
end

local function setupLighting()
	Lighting.ClockTime = 14
	Lighting.GeographicLatitude = 22
	Lighting.Brightness = 2.1
	Lighting.ExposureCompensation = 0
	Lighting.Ambient = RGB(150, 146, 150)
	Lighting.OutdoorAmbient = RGB(158, 156, 160)
	Lighting.ColorShift_Top = RGB(255, 246, 226)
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
	effect("Atmosphere", { Density = 0.26, Offset = 0.05, Color = RGB(206, 236, 255), Decay = RGB(150, 206, 250), Glare = 0, Haze = 1 })
	effect("ColorCorrectionEffect", { Saturation = 0.14, Contrast = 0.06, Brightness = 0.02 })
	effect("BloomEffect", { Intensity = 0.3, Size = 18, Threshold = 1.7 })
	local blur = Lighting:FindFirstChildOfClass("DepthOfFieldEffect")
	if blur then
		blur.Enabled = false -- desenfocaba el fondo
	end
end

------------------------------------------------------------------ MONTAJE
function MapBuilder.build(service)
	-- Fuera el mapa anterior y lo que trae la plantilla Baseplate.
	for _, name in { "Map", "Baseplate", "SpawnLocation" } do
		local old = workspace:FindFirstChild(name)
		if old then
			old:Destroy()
		end
	end
	rng = Random.new(1987)
	local map = Instance.new("Folder")
	map.Name = "Map"
	map:SetAttribute("Version", 0) -- a medias: si algo falla, el servidor lo rehace
	map.Parent = workspace
	setupLighting()
	for _, build in { buildHub, buildStreet, buildSurface, buildUnderground, buildHeights, buildLand, buildScenery } do
		build(service).Parent = map
		task.wait()
	end
	for _, field in Fields do
		buildField(field, service).Parent = map
		task.wait()
	end
	local left = Settle.fix(map)
	if left > 0 then
		warn("[MapBuilder] quedan", left, "caras que pueden parpadear")
	end
	map:SetAttribute("Version", service.VERSION)
	return map
end

return MapBuilder
