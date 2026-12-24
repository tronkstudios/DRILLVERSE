-- Construye el mundo entero de bloques, sin portales: todo se recorre a pie.
--   La plaza, la superficie y la Pradera ya usan el estilo natural (ver MapNatural).
--   Plaza en el centro de la superficie, con el valle de las minas al sur (MapMines).
--   Al norte, una gran avenida une las tres regiones:
--     1 Superficie (y 0) -> escalinata -> 2 Subsuelo, en una mina a cielo abierto
--     (y -40) -> gran escalera -> 3 Alturas (y 40) -> camino a la parcela reservada.
-- Las zonas salen de Config/Fields; su decorado, de MapThemes.
-- Reglas: rejilla, sin giros raros y, al final, Settle deja a cero las caras que parpadean.
local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Fields = require(Shared.Config.Fields)
local Models = require(Shared.Models)
local NumberFormat = require(Shared.NumberFormat)
local Quests = require(Shared.Config.Quests)
local Settle = require(Shared.Settle)
local CartService = require(script.Parent.CartService)
local GachaMachines = require(script.Parent.GachaMachines)
local LegacyAltar = require(script.Parent.LegacyAltar)
local MapNatural = require(script.Parent.MapNatural)
local MapCaves = require(script.Parent.MapCaves)
local MapRails = require(script.Parent.MapRails)
local MapMines = require(script.Parent.MapMines)
local MapBorder = require(script.Parent.MapBorder)
local Relief = require(script.Parent.MapRelief)
local MapGates = require(script.Parent.MapGates)
local ZoneGates = require(script.Parent.ZoneGates)
local WorldGate = require(script.Parent.WorldGate)
local MapThemes = require(script.Parent.MapThemes)
local Props = require(script.Parent.MapProps)
local QuestNpcs = require(script.Parent.QuestNpcs)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local NEON = { Material = Enum.Material.Neon, CastShadow = false }

local HUB = 140       -- media anchura de la plaza
local HALF = 70       -- media anchura de cada zona
local SEA = -8
-- Vagonetas: el trazado (Config/Rails) se sacó del mapa v17. Si el relieve cambia mucho, hay que
-- volver a sacarlo; con false no se construyen.
local RAILS = true
local ROAD = 8        -- media anchura de la avenida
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

-- Mina a cielo abierto: paredes en terrazas hacia dentro y escalinata de bajada.
local function buildUnderground()
	local model = newModel("Subsuelo")
	local top, floor, rock = -40, RGB(120, 98, 150), RGB(112, 92, 132)
	MapCaves.build(model) -- suelo con relieve (antes una losa plana)
	local tones = { RGB(92, 74, 112), RGB(104, 84, 122), RGB(128, 100, 116), RGB(150, 112, 96), RGB(168, 122, 80) }
	-- Paredes en terrazas, en tramos de 20 que entran y salen un poco: un cortado de roca, no
	-- una caja. Cada terraza sale menos que la de debajo (el salto entre ellas es de 5 y el
	-- vaivén de ±2), así que nunca hay voladizos. Algunos tramos llevan una veta que brilla.
	local VEINS = { RGB(176, 72, 255), RGB(90, 220, 255), RGB(255, 120, 200) }
	local function jag(a, b, layer) -- la de abajo solo sale: si entrase, dejaría un hueco junto al suelo
		local d = math.round(math.noise(a / 37, b / 37, layer * 1.7 + 0.3) * 2.4)
		return layer == 0 and math.max(0, d) or d
	end
	for layer = 0, 4 do
		local h = layer == 4 and 12 or 10
		local y = -48 + layer * 10 + h / 2
		local tone = tones[layer + 1]
		for _, s in { -1, 1 } do
			for i = 0, 38 do -- laterales: de z -1500 a -720
				local z = -1490 + i * 20
				local inset = 30 + (4 - layer) * 5 + jag(s * 300, z, layer)
				box(model, inset, h, 20, C(s * (300 - inset / 2), y, z), i % 3 == 0 and dark(tone, 0.05) or tone, { CanCollide = true })
				if layer < 4 and (i + layer) % 7 == 3 then
					box(model, 0.6, 1.4, 12, C(s * (300 - inset - 0.25), y + 1, z), VEINS[(i + layer) % 3 + 1], { Material = Enum.Material.Neon, CastShadow = false })
				end
			end
			-- Fondo, con hueco para la gran escalera: de x ±13 a ±300.
			for i = 0, 13 do
				local x = s * (23.5 + i * 20.5)
				local inset = 30 + (4 - layer) * 5 + jag(x, -1530, layer)
				box(model, 20.5, h, inset, C(x, y, -1530 + inset / 2), (i + layer) % 3 == 0 and dark(tone, 0.05) or tone, { CanCollide = true })
				if layer < 4 and (i + layer) % 5 == 2 then
					box(model, 12, 1.4, 0.6, C(x, y + 1, -1530 + inset + 0.25), VEINS[(i + layer) % 3 + 1], { Material = Enum.Material.Neon, CastShadow = false })
				end
			end
		end
	end
	for _, s in { -1, 1 } do -- borde con hierba
		box(model, 30, 2, 810, C(s * 285, 5, -1125), GRASS, { CanCollide = true })
		box(model, 257, 2, 30, C(s * 141.5, 5, -1515), GRASS, { CanCollide = true })
		for i = 0, 7 do
			Models.pine(model, V(s * (280 + i % 2 * 8), 6, -770 - i * 96), RGB(60, 165, 90))
			-- Vigas, vetas y cristales en las paredes.
			local z = -800 - i * 92
			local foot = math.max(MapCaves.heightAt(s * 247, z - 2), MapCaves.heightAt(s * 247, z + 2)) -- el suelo ya no es llano
			if foot < -16 then
				box(model, 4, -10.5 - foot, 4, C(s * 248, (foot - 10.5) / 2, z), WOOD, { CanCollide = true })
				box(model, 8, 3, 8, C(s * 248, -9, z), dark(WOOD, 0.2))
			end
			local cz = math.max(z - 40, -1466) -- dentro del relieve del Subsuelo
			Models.crystal(model, V(s * 238, MapCaves.heightAt(s * 238, cz), cz), ({ RGB(176, 72, 255), RGB(90, 220, 255), RGB(255, 120, 200) })[i % 3 + 1], rng, true)
		end
	end
	stairs(model, V(0, 0, -720), 40, 4, -1, 12, top - 2, RGB(176, 132, 92))
	road(model, V(0, top, -880), V(0, top, -1390), ROAD, RGB(196, 170, 210))
	connect(model, 2, RGB(196, 170, 210))
	lampRow(model, top, -900, -1380, RGB(190, 150, 255))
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
	-- El borde lo cierran las montañas y la empalizada de las islas (MapBorder).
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
-- Tablón de encargos (el cliente escribe tu progreso). make(líneas) devuelve la pizarra.
local function missionBoard(field, make)
	local lines = {}
	for i, mission in field.missions do
		lines[i] = mission.text or mission.kind == "break" and "Rompe rocas de la zona" or "Consigue " .. (mission.ore or "")
	end
	lines[4] = field.hint
	local face = make(lines)
	face:SetAttribute("Missions", field.id)
	face:AddTag("MissionBoard")
end

-- Personaje de misiones de la zona, mirando a quien entra por la puerta.
local function questNpc(model, field, at, toward)
	for _, npc in Quests.NPCS do
		if npc.place == field.id then
			QuestNpcs.build(model, CFrame.lookAt(at, toward), npc.id)
		end
	end
end

-- Pone las 20 rocas de la zona; sin sitios fijos, repartidas a reach studs del centro.
-- used: huecos ya ocupados por el decorado ({x, z, lado}); ninguna roca cae dentro (el volcán y
-- la pirámide se comían una esquina de roca).
local function placeRocks(model, field, service, P, reach, spots, used)
	local rocks = Instance.new("Folder")
	rocks.Name = "Rocks"
	rocks.Parent = model
	if not spots then
		spots = {}
		for _ = 1, 20 do
			for _ = 1, 160 do
				local x, z = rng:NextInteger(-reach, reach), rng:NextInteger(-reach, reach)
				local p = P(x, 0, z)
				local free = math.abs(z) > 9 or x < 20 -- paso libre desde la puerta
				free = free and not (x > 40 and math.abs(z) > 26) -- tablón y carro
				for _, u in used or {} do
					local gap = u[3] / 2 + 5
					free = free and not (math.abs(u[1] - x) < gap and math.abs(u[2] - z) < gap)
				end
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
end

-- Barrera con el requisito en el hueco de la puerta, y la placa colgada delante.
local function gateBarrier(model, gate, field, high)
	if field.id <= 1 then -- la primera zona está siempre abierta
		return
	end
	local barrier = box(model, 22, high - 0.2, 0.8, gate * C(0, high / 2, 0), field.accent, {
		Name = "Barrier", Material = Enum.Material.Neon, Transparency = 0.4, CanCollide = true, CastShadow = false,
	})
	-- Placa de madera colgada de dos cadenas delante de la barrera, con lo que pide la zona.
	-- Va dentro de la barrera: se esconde con ella cuando la zona se abre (BarrierController).
	local plaque = Instance.new("Model")
	plaque.Name = "PlacaRequisito"
	plaque:SetAttribute("AllowFloating", true) -- cuelga de la barrera, que es invisible al abrirse
	local wood = RGB(150, 104, 62)
	local at = gate * C(0, high - 3.4, -1.1)
	box(plaque, 13, 5, 0.4, at, dark(wood, 0.5), { CanCollide = false })
	local board = box(plaque, 12.2, 4.2, 0.6, at * C(0, 0, -0.05), wood, { Name = "Sign", CanCollide = false })
	Models.writeOn(board, NumberFormat(field.requiredPower) .. " de potencia\nEncargos de " .. Fields[field.id - 1].name, RGB(255, 246, 222))
	for _, s in { -1, 1 } do
		box(plaque, 0.3, 0.9, 0.3, at * C(s * 5, 2.95, 0), RGB(70, 70, 78), { CanCollide = false }) -- cadena
	end
	plaque.Parent = barrier
	barrier:SetAttribute("FieldId", field.id)
	CollectionService:AddTag(barrier, "FieldBarrier")
end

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

	-- Puerta con el tema de la zona (MapGates las rústicas, ZoneGates el resto) y, en el hueco,
	-- la barrera con el requisito.
	local gate = CFrame.lookAt(P(HALF - 2, 0, 0), P(HALF + 10, 0, 0))
	local title = MapGates.build(field.theme, model, gate, field.name)
	local high = title and MapGates.BARRIER or ZoneGates.OPENING.height
	if not title then
		ZoneGates.build(model, gate, field)
	end
	gateBarrier(model, gate, field, high)

	if field.theme ~= "islands" then -- allí la puerta cuelga sobre el vacío
		CartService.stand(model, gate * C(19, -2, -16))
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
	if field.id == #Fields then -- Altar de la Estirpe al fondo de la cumbre, mirando a la puerta; 35 de llano a cada lado
		reserve(-58, 0, 72)
		LegacyAltar.build(model, CFrame.lookAt(P(-58, 0, 0), P(0, 0, 0)))
	end
	spots = MapThemes.build(field, { m = model, c = c, f = f, P = P, rng = rng, edge = edge, reserve = reserve })

	missionBoard(field, function(lines)
		local boardAt = field.theme == "islands" and P(60, 0, 12) or P(60, 0, 32)
		return Models.board(model, CFrame.lookAt(boardAt, boardAt - V(f, 0, 0)), 16, 11, "ENCARGOS", accent, lines)
	end)
	local islands = field.theme == "islands"
	questNpc(model, field, islands and P(64, 0, -4) or P(60, 0, 18), islands and P(74, 0, 4) or P(72, 0, 6))
	placeRocks(model, field, service, P, 40, spots, used)
	return model
end

-- Zona con el estilo natural: el campo lo hace MapNatural; aquí, los encargos y las rocas.
local function buildNaturalField(field, service)
	local f = field.entry == "E" and 1 or -1
	local model, P, gate, title = MapNatural.buildField(field, function(m, at)
		MapThemes.chest(m, at, field.id)
	end)
	if not title then
		ZoneGates.build(model, gate, field)
	end
	gateBarrier(model, gate, field, title and MapGates.BARRIER or ZoneGates.OPENING.height)
	if field.id > 1 then -- muros invisibles por fuera del bordillo: a la zona se entra por la puerta
		local e = 72.8
		for _, s in { -1, 1 } do
			wall(model, P(-e, -2, s * e), P(e, -2, s * e), 34)
			wall(model, P(e, -2, s * 11), P(e, -2, s * e), 34)
		end
		wall(model, P(-e, -2, -e), P(-e, -2, e), 34)
	end
	missionBoard(field, function(lines)
		local at = P(56, 0.3, 40)
		return Props.board(model, CFrame.lookAt(at, at - V(f, 0, 0)), 16, 10, "ENCARGOS", lines)
	end)
	CartService.stand(model, CFrame.lookAt(P(60, 0.3, 20), P(60, 0.3, 0)))
	questNpc(model, field, P(58, 0.3, -18), P(70, 0.3, -6))
	placeRocks(model, field, service, P, 54)
	return model
end

------------------------------------------------------------------ MAR Y CIELO
local function buildScenery()
	local scenery = newModel("Entorno")
	local blue = RGB(86, 146, 168)
	local function sea(x0, z0, x1, z1)
		box(scenery, x1 - x0, 8, z1 - z0, C((x0 + x1) / 2, SEA - 4, (z0 + z1) / 2), blue, { Name = "Water", CanCollide = true, CastShadow = false })
	end
	sea(-1000, -722, 1000, 1200) -- el hueco de la mina a cielo abierto queda seco
	sea(-1000, -1528, -298, -722)
	sea(298, -1528, 1000, -722)
	sea(-1000, -3800, 1000, -1528)
	for _, s in { -1, 1 } do
		for i = 0, 2 do
			local z1 = 1200 - i * 1566
			sea(math.min(s * 1000, s * 3000), z1 - 1566 - (i == 2 and 300 or 0), math.max(s * 1000, s * 3000), z1)
		end
	end
	local clouds = Instance.new("Model")
	clouds.Name = "Nubes"
	clouds:SetAttribute("AllowFloating", true)
	clouds.Parent = scenery
	for i = 0, 35 do -- nubes a los dos lados de la avenida
		local s = i % 2 == 0 and 1 or -1
		local p = V(s * (190 + i * 53 % 260), 170 + i % 5 * 16, 400 - i * 78)
		local w = 40 + i % 4 * 10
		box(clouds, w, 10, 24, C(p), FENCE, { CastShadow = false })
		box(clouds, w * 0.6, 16, 18, C(p + V(w * 0.1, 3, 0)), FENCE, { CastShadow = false })
		box(clouds, w * 0.5, 7, 18, C(p + V(w * 0.6, -0.6, 2)), FENCE, { CastShadow = false })
	end
	return scenery
end

local function setupLighting()
	Lighting.ClockTime = 15.2
	Lighting.GeographicLatitude = 22
	Lighting.Brightness = 2.15
	Lighting.ExposureCompensation = -0.18
	Lighting.Ambient = RGB(73, 78, 111)
	Lighting.OutdoorAmbient = RGB(105, 121, 154)
	Lighting.ColorShift_Top = RGB(243, 211, 176)
	Lighting.EnvironmentDiffuseScale = 0.51
	Lighting.EnvironmentSpecularScale = 0.83
	Lighting.GlobalShadows = true
	local function effect(class, props)
		local e = Lighting:FindFirstChildOfClass(class) or Instance.new(class)
		for k, v in props do
			e[k] = v
		end
		e.Parent = Lighting
	end
	effect("Atmosphere", { Density = 0.3, Offset = 0.1, Color = RGB(204, 216, 220), Decay = RGB(168, 184, 190), Glare = 0, Haze = 1.2 })
	effect("ColorCorrectionEffect", { Saturation = 0.02, Contrast = 0.08, Brightness = 0 })
	effect("BloomEffect", { Intensity = 0.12, Size = 18, Threshold = 1.9 })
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
	MapNatural.buildSurface(prompt) -- el relieve primero: la plaza se apoya en él
	task.wait()
	MapMines.build(service)
	WorldGate.build(map) -- puerta del mundo abierto, antes de plantar
	task.wait()
	local hub = MapNatural.buildHub(prompt)
	CartService.stand(hub, CFrame.lookAt(V(24, 2, -58), V(0, 2, -58)))
	QuestNpcs.build(hub, CFrame.lookAt(V(-13, 2, 46), V(-4, 2, 62)), "Bujia")
	QuestNpcs.build(hub, CFrame.lookAt(V(13, 2, 46), V(4, 2, 62)), "Chispa")
	for i = 1, 3 do -- máquinas de cápsulas, en fila al este de la plaza, mirando al camino de la tienda
		local at = V(28 + i * 10, 2, 34)
		GachaMachines.build(hub, CFrame.lookAt(at, at - V(0, 0, 1)), i)
	end
	for _, build in { buildUnderground, buildHeights, buildLand, buildScenery } do
		build(service).Parent = map
		task.wait()
	end
	for _, field in Fields do
		local build = MapNatural.STYLED[field.id] and buildNaturalField or buildField
		build(field, service).Parent = map
		task.wait()
	end
	-- Vagonetas: la vía se apoya en el relieve (sin plantas aún: luego no crecen encima).
	local ground = RaycastParams.new()
	ground.FilterType = Enum.RaycastFilterType.Include
	local relief = {}
	for _, name in { "Superficie", "ValleDeLasMinas", "Subsuelo", "Alturas", "ParcelaMechas", "Entorno" } do
		table.insert(relief, map:FindFirstChild(name))
	end
	ground.FilterDescendantsInstances = relief
	if RAILS then
		MapRails.build(function(x, z)
			local hit = workspace:Raycast(V(x, 400, z), V(0, -600, 0), ground)
			return hit and hit.Position.Y or SEA
		end)
	end
	task.wait()
	MapBorder.build()
	if RAILS then
		MapRails.carve() -- túneles: hueco dentro del monte
	end
	task.wait()
	MapNatural.plant()
	MapMines.plant()
	local gap = workspace:FindFirstChild("HuecoVia") -- pasillo sin árboles de las vagonetas
	if gap then
		gap:Destroy()
	end
	local left = Settle.fix(map)
	if left > 0 then
		warn("[MapBuilder] quedan", left, "caras que pueden parpadear")
	end
	map:SetAttribute("Version", service.VERSION)
	return map
end

return MapBuilder
