-- Paisaje propio de las zonas abiertas de la región 1 (lo llama BosqueBuilder.build). Encargo de
-- Josemi (19-12): que cada zona sea de verdad lo que dice su nombre, no un cuadrado decorado.
--   lomas   -> Pradera Pedrusca: lomas bajas de hierba con su pedrusco y mantos de flores
--   playa   -> Playa de Coral: palmeras, corales, barco varado, faro y la cascada del monte al lago
--   cantera -> Cantera Vieja: gradas de piedra cortada, grúa, bloques, cajas y conos
--   arco    -> cartel a la entrada de una zona, en su camino
-- ctx = { Bosque, O, G, name, blocked, sign, group, onlyHere, height(mina, p) }. Todo estático; sin luces.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Models = require(Shared.Models)
local Fields = require(Shared.Config.Fields)
local Zonas = require(Shared.Zonas)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local SOLID, SOFT = { CanCollide = true }, { CastShadow = false }
local WHITE = RGB(250, 248, 240)
local FLOWERS = { RGB(250, 214, 70), RGB(240, 110, 140), RGB(245, 245, 250), RGB(150, 110, 230), RGB(250, 140, 60) }

local Paisajes = {}

local function far(a, b)
	return math.sqrt((a.X - b.X) ^ 2 + (a.Z - b.Z) ^ 2)
end

-- Reparte n sitios libres de la zona id; make(p, i) los viste. r = lo que ocupa cada uno.
local function spread(ctx, rng, used, id, n, r, make)
	local area = Fields[id].area
	local done = 0
	for i = 1, 2400 do
		if done >= n then
			break
		end
		local p = area.center + V(rng:NextNumber(-area.half.X, area.half.X), 0, rng:NextNumber(-area.half.Z, area.half.Z))
		p = V(p.X, ctx.G, p.Z)
		local ok = Zonas.at(p) == id and not ctx.blocked(p, r - 10)
		for _, u in used do
			ok = ok and far(p, u.at) > u.r + r
		end
		if ok then
			done += 1
			table.insert(used, { at = p, r = r })
			make(p, done)
		end
		if i % 120 == 0 then
			task.wait()
		end
	end
	return done
end

local function flower(m, p, color, rng)
	local h = rng:NextNumber(0.9, 1.7)
	box(m, 0.25, h, 0.25, C(p + V(0, h / 2, 0)), RGB(84, 150, 66), SOFT)
	box(m, 0.85, 0.45, 0.85, C(p + V(0, h, 0)) * A(0, rng:NextNumber(0, 1.5), 0), color, SOFT)
end

-- Corro de flores de un color, con alguna blanca.
local function patch(m, at, rng, n, r, color)
	for i = 1, n do
		local a, d = i * 2.4, r * math.sqrt(i / n)
		flower(m, at + V(math.cos(a) * d, 0, math.sin(a) * d), if i % 6 == 0 then FLOWERS[3] else color, rng)
	end
end

------------------------------------------------------------------ PRADERA
-- Loma de escalones de 1,2: se suben andando.
local function loma(parent, ctx, hill, rng, crag)
	local m = ctx.group(parent, "Loma")
	local greens = { RGB(104, 166, 72), RGB(118, 180, 80), RGB(132, 192, 90) }
	for k = 0, hill.steps - 1 do
		local r = hill.r * (1 - k / (hill.steps + 0.6))
		local color = greens[math.min(k + 1, 3)]
		for s = 0, 1 do
			local cf = C(hill.at + V(0, k * 1.2 + 0.6, 0)) * A(0, hill.turn + s * math.pi / 2, 0)
			box(m, r * 2, 1.2 - s * 0.04, r * 1.25, cf, color, SOLID)
		end
		box(m, r * 1.62, 1.12, r * 1.62, C(hill.at + V(0, k * 1.2 + 0.56, 0)) * A(0, hill.turn, 0), color, SOLID)
	end
	local top = hill.at + V(0, hill.steps * 1.2, 0)
	if hill.kind == 1 then -- un pedrusco grande en lo alto
		crag(m, top - V(0, 0.4, 0), rng, rng:NextNumber(5, 7), rng:NextNumber(8, 13), 2)
	else
		patch(m, top, rng, 12, hill.r * 0.3, FLOWERS[rng:NextInteger(1, #FLOWERS)])
	end
	return m
end

-- Lo que hace pradera a una pradera: un molino que se ve desde la llegada, vallas a los lados del
-- sendero y unas balas de paja. Pocas piezas y lejos del paso.
local function farm(parent, ctx, rng)
	local wood, pale = RGB(150, 108, 70), RGB(246, 238, 220)
	local mill = ctx.group(parent, "Molino")
	ctx.onlyHere(mill)
	local at = V(ctx.O.X + 128, ctx.G, ctx.O.Z + 34)
	local cf = CFrame.lookAt(at, V(ctx.O.X, ctx.G, ctx.O.Z + 120))
	box(mill, 22, 2, 22, cf * C(0, 1, 0), RGB(160, 156, 150), SOLID)
	for k = 0, 5 do
		local w = 17 - k * 1.5
		box(mill, w, 5, w, cf * C(0, 4.5 + k * 5, 0), if k % 2 == 0 then pale else dark(pale, 0.05), SOLID)
		box(mill, w + 0.4, 0.6, w + 0.4, cf * C(0, 2.3 + k * 5, 0), wood, SOFT)
	end
	for k = 0, 3 do -- tejado a escalones
		box(mill, 12.5 - k * 3, 2, 12.5 - k * 3, cf * C(0, 33 + k * 2, 0), if k % 2 == 0 then RGB(206, 74, 58) else RGB(186, 62, 50), SOLID)
	end
	box(mill, 4.4, 7, 0.6, cf * C(0, 5.4, -8.6), dark(wood, 0.25), SOFT)
	box(mill, 3, 3, 0.6, cf * C(0, 17, -6.8), RGB(120, 190, 230), SOFT)
	box(mill, 1.8, 1.8, 5, cf * C(0, 27, -6.6), dark(wood, 0.2), SOFT)
	for k = 0, 3 do -- aspas
		local arm = cf * C(0, 27, -9) * A(0, 0, math.rad(20 + k * 90))
		box(mill, 0.9, 19, 0.7, arm * C(0, 9.5, 0), dark(wood, 0.1), SOFT)
		box(mill, 4.4, 13, 0.3, arm * C(2.2, 12, 0.1), pale, SOFT)
	end
	-- Vallas: dos tramos a cada lado, junto a la llegada.
	local fence = ctx.group(parent, "Vallas")
	for _, side in { -1, 1 } do
		for part = 0, 1 do
			local base = C(ctx.O + V(side * 30, 0, 62 - part * 40))
			for k = 0, 4 do
				box(fence, 1, 4.4, 1, base * C(0, 2.2, k * 7 - 14), wood, SOLID)
			end
			for _, y in { 1.8, 3.5 } do
				box(fence, 0.5, 0.7, 29.5, base * C(0, y, 0), light(wood, 0.08), SOLID)
			end
		end
	end
	for k, p in { { 46, 74 }, { 52, 66 }, { -52, 40 } } do -- paja
		local bale = C(ctx.O + V(p[1], 2.2, p[2])) * A(0, k * 0.8, 0)
		box(fence, 6.4, 4.4, 4.4, bale, RGB(232, 196, 96), SOLID)
		for _, x in { -1.8, 1.8 } do
			box(fence, 0.5, 4.6, 4.6, bale * C(x, 0, 0), RGB(196, 150, 66), SOFT)
		end
	end
end

function Paisajes.lomas(parent, ctx)
	local crag = require(script.Parent.PraderaPedrusca).crag
	local rng = Random.new(1501)
	local folder = ctx.group(parent, "Lomas")
	for _, hill in ctx.Bosque.hills do
		loma(folder, ctx, hill, rng, crag)
	end
	farm(folder, ctx, rng)
	-- Mantos de flores por el prado.
	spread(ctx, rng, {}, 1, 18, 9, function(p, i)
		patch(ctx.group(folder, "Flores"), p, rng, 14, rng:NextNumber(5, 8), FLOWERS[i % #FLOWERS + 1])
	end)
	return #ctx.Bosque.hills
end

------------------------------------------------------------------ PLAYA
-- Cascada: baja por la ladera del monte de la mina y acaba en la laguna.
local function waterfall(parent, ctx)
	local m = ctx.group(parent, "Cascada")
	local mt, lake = ctx.Bosque.MINES[1], ctx.Bosque.LAKE
	local len = far(lake.at, mt.peak)
	local cf = CFrame.lookAt(V(mt.peak.X, ctx.G, mt.peak.Z), V(lake.at.X, ctx.G, lake.at.Z))
	local blue, foam = RGB(80, 176, 232), RGB(226, 244, 252)
	local WATER = { CastShadow = false, CanCollide = false, Name = "Agua" }
	local before
	for d = 28, len - lake.r + 4, 8 do
		-- La altura más grande de lo que cubre la losa: así nunca queda enterrada.
		local y = 0
		for _, side in { -5, 0, 5 } do
			for _, along in { -4, 0, 4 } do
				y = math.max(y, ctx.height(mt, (cf * C(side, 0, -d + along)).Position))
			end
		end
		if before then
			y = math.min(y, before) -- el agua nunca sube
		end
		box(m, 11, 0.7, 8.4, cf * C(0, y + 0.3, -d), blue, WATER)
		box(m, 2.2, 0.3, 8, cf * C(if d % 16 == 4 then 2.6 else -2.4, y + 0.75, -d), light(blue, 0.35), WATER)
		if before and before - y > 1 then -- el salto
			local mid, drop = (before + y) / 2 + 0.3, before - y
			box(m, 10.4, drop + 0.6, 1.2, cf * C(0, mid, -d + 4.4), light(blue, 0.18), WATER)
			for _, x in { -3.4, 0.4, 3.2 } do
				box(m, 1.1, drop, 0.5, cf * C(x, mid, -d + 3.6), foam, WATER)
			end
			box(m, 12, 1, 2.6, cf * C(0, y + 0.8, -d + 2.6), foam, WATER)
		end
		before = y
	end
end

function Paisajes.playa(parent, ctx)
	local props = require(script.Parent.MapThemes).props
	local rng = Random.new(3003)
	local m = ctx.group(parent, "Playa")
	local used = {}
	waterfall(m, ctx)
	spread(ctx, rng, used, 3, 1, 18, function(p) -- barco varado
		local g = ctx.group(m, "Barco")
		local ship = C(p) * A(0, 0.5, math.rad(7))
		box(g, 12, 3, 22, ship * C(0, 1.5, 0), RGB(132, 84, 50), SOLID)
		box(g, 15, 3, 25, ship * C(0, 4.5, 0), RGB(156, 102, 60), SOLID)
		box(g, 15.8, 1, 25.8, ship * C(0, 6.4, 0), RGB(240, 200, 96), SOLID)
		box(g, 13, 5, 6, ship * C(0, 9.4, -8), RGB(176, 118, 70), SOLID)
		box(g, 1.6, 22, 1.6, ship * C(0, 17, 2), RGB(116, 74, 44), SOLID)
		box(g, 13, 9, 0.8, ship * C(0, 20, 3.2), WHITE)
		box(g, 13.4, 2, 1.2, ship * C(0, 20, 3.2), RGB(235, 80, 90))
	end)
	spread(ctx, rng, used, 3, 1, 12, function(p)
		local g = ctx.group(m, "Faro")
		ctx.onlyHere(g) -- se ve desde todo el mapa
		local top = props.tower(g, p, 12, 6, 7, 0.9, WHITE, RGB(235, 80, 90))
		box(g, 10, 1, 10, C(top + V(0, 0.5, 0)), RGB(60, 70, 100), SOLID)
		box(g, 4.8, 4.4, 4.8, C(top + V(0, 3.2, 0)), RGB(255, 236, 140), { Material = Enum.Material.Neon, CastShadow = false })
		box(g, 8, 1.8, 8, C(top + V(0, 6.2, 0)), RGB(235, 80, 90))
	end)
	local n = 0
	-- Colores distintos de los del mineral de la zona: así no se confunden con lo que se pica.
	local tones = { RGB(160, 110, 255), RGB(240, 84, 70), RGB(184, 220, 80), RGB(80, 130, 240), RGB(214, 90, 200) }
	n += spread(ctx, rng, used, 3, 20, 5, function(p)
		props.palm(ctx.group(m, "Palmera"), p)
	end)
	n += spread(ctx, rng, used, 3, 5, 6, function(p, i) -- sombrilla con toalla
		local g = ctx.group(m, "Sombrilla")
		box(g, 0.6, 8, 0.6, C(p + V(0, 4, 0)), WHITE, SOLID)
		box(g, 8, 0.8, 8, C(p + V(0, 8, 0)), tones[i])
		box(g, 4.6, 0.9, 4.6, C(p + V(0, 8.8, 0)), WHITE)
		box(g, 3, 0.2, 6, C(p + V(4.5, 0.1, 0)), light(tones[i % 5 + 1], 0.2), SOFT)
	end)
	n += spread(ctx, rng, used, 3, 34, 3, function(p, i)
		props.coral(ctx.group(m, "Coral"), p, tones[i % #tones + 1], rng:NextNumber(0.9, 2.4))
	end)
	n += spread(ctx, rng, used, 3, 26, 1.5, function(p, i) -- estrellas y conchas
		local g = ctx.group(m, "Estrella")
		local color = if i % 2 == 0 then RGB(255, 140, 90) else WHITE
		local cf = C(p + V(0, 0.2, 0)) * A(0, i, 0)
		box(g, 2.4, 0.5, 0.8, cf, color, SOFT)
		box(g, 0.8, 0.6, 2.4, cf, color, SOFT)
	end)
	return n
end

------------------------------------------------------------------ CANTERA
function Paisajes.cantera(parent, ctx)
	local rng = Random.new(4004)
	local m = ctx.group(parent, "Cantera")
	local used = {}
	local yellow, steel = RGB(255, 190, 40), RGB(84, 90, 116)
	local stone = { RGB(176, 156, 136), RGB(196, 178, 158), RGB(160, 146, 134) }
	local peak = ctx.Bosque.MINES[1].peak
	spread(ctx, rng, used, 4, 1, 12, function(base) -- grúa
		local g = ctx.group(m, "Grua")
		ctx.onlyHere(g) -- se ve desde todo el mapa
		local cf = CFrame.lookAt(base, V(peak.X, base.Y, peak.Z)) * A(0, math.rad(60), 0)
		box(g, 10, 2, 10, cf * C(0, 1, 0), steel, SOLID)
		for i = 0, 8 do
			box(g, 3.4, 5, 3.4, cf * C(0, 4.5 + i * 5, 0), if i % 2 == 0 then yellow else dark(yellow, 0.3), SOLID)
		end
		box(g, 6, 5, 6, cf * C(0, 49.5, 0), yellow, SOLID)
		box(g, 2.4, 2, 46, cf * C(0, 53, -14), dark(yellow, 0.12))
		box(g, 5, 5, 6, cf * C(0, 51.5, 9), steel)
		box(g, 0.5, 26, 0.5, cf * C(0, 39, -30), RGB(50, 54, 70))
		box(g, 5, 5, 5, cf * C(0, 24, -30), stone[1])
	end)
	spread(ctx, rng, used, 4, 5, 14, function(p, i) -- gradas de piedra cortada
		local g = ctx.group(m, "Grada")
		local cf = C(p) * A(0, i * 1.1, 0)
		for k = 0, 3 do
			local w = 24 - k * 5
			local color = stone[k % 3 + 1]
			box(g, w, 4, w * 0.8, cf * C(-k * 1.5, 2 + k * 4, k), color, SOLID)
			for s = 0, 2 do -- cortes a la vista
				box(g, 0.4, 3.4, 0.3, cf * C(-k * 1.5 - w / 3 + s * w / 3, 2 + k * 4, k - w * 0.4 - 0.1), dark(color, 0.25), SOFT)
			end
		end
	end)
	spread(ctx, rng, used, 4, 1, 10, function(p) -- caseta de obra
		local g = ctx.group(m, "Caseta")
		local hut = CFrame.lookAt(p, V(ctx.O.X, p.Y, ctx.O.Z)) * A(0, math.pi, 0)
		box(g, 16, 9, 10, hut * C(0, 4.5, 0), RGB(70, 150, 220), SOLID)
		box(g, 17.4, 1.4, 11.4, hut * C(0, 9.6, 0), WHITE, SOLID)
		box(g, 4, 6.4, 0.8, hut * C(-4, 3.2, 5.2), steel)
		box(g, 5, 3, 0.8, hut * C(3.4, 5.4, 5.2), RGB(190, 236, 255))
	end)
	local n = 0
	n += spread(ctx, rng, used, 4, 18, 5, function(p, i) -- bloques cortados
		local g = ctx.group(m, "Bloques")
		local cf = C(p) * A(0, i * 0.7, 0)
		box(g, 5, 4, 5, cf * C(0, 2, 0), stone[i % 3 + 1], SOLID)
		box(g, 4, 3, 4.6, cf * C(4.8, 1.5, 0.6), stone[(i + 1) % 3 + 1], SOLID)
		if i % 2 == 0 then
			box(g, 3.6, 3, 3.6, cf * C(0.5, 5.5, 0) * A(0, 0.3, 0), stone[(i + 2) % 3 + 1], SOLID)
		end
	end)
	n += spread(ctx, rng, used, 4, 8, 4, function(p, i)
		local g = ctx.group(m, "Cajas")
		Models.crate(g, p, 4)
		if i % 2 == 0 then
			Models.barrel(g, p + V(4.5, 0, 1), RGB(214, 60, 50))
		end
	end)
	n += spread(ctx, rng, used, 4, 4, 5, function(p, i)
		Models.barrow(ctx.group(m, "Carretilla"), C(p) * A(0, i, 0), Fields[4].rocks[i].color)
	end)
	n += spread(ctx, rng, used, 4, 16, 2, function(p)
		local g = ctx.group(m, "Cono")
		box(g, 2.4, 0.4, 2.4, C(p + V(0, 0.2, 0)), RGB(60, 60, 70), SOFT)
		box(g, 1.6, 1.4, 1.6, C(p + V(0, 1, 0)), RGB(255, 120, 40), SOFT)
		box(g, 1.1, 1, 1.1, C(p + V(0, 2.2, 0)), WHITE, SOFT)
		box(g, 0.7, 1, 0.7, C(p + V(0, 3.1, 0)), RGB(255, 120, 40), SOFT)
	end)
	return n
end

------------------------------------------------------------------ CARTEL DE ENTRADA
-- post(parent, sitio) pone cada poste del arco (un pedrusco, una seta, una palmera, unos bloques).
-- El cartel cuelga de una viga entre dos postes de verdad y por encima de las cabezas. Antes flotaba
-- entre dos peñascos que le tapaban las puntas y por detrás no ponía nada (josemi: «está bugueado»).
function Paisajes.arco(parent, ctx, cf, color, post)
	local m = ctx.group(parent, "Arco")
	local wood = RGB(120, 86, 58)
	for _, x in { -15, 15 } do
		post(m, (cf * C(x * 1.12, 0, 0)).Position)
		box(m, 2.2, 20.5, 2.2, cf * C(x, 10.25, 0), wood, SOLID)
		box(m, 3, 1, 3, cf * C(x, 20.8, 0), dark(wood, 0.25), SOFT)
		box(m, 1, 5, 1, cf * C(x * 0.86, 17.8, 0) * A(0, 0, math.rad(if x > 0 then 45 else -45)), dark(wood, 0.15), SOFT)
	end
	box(m, 33, 1.6, 1.6, cf * C(0, 19.6, 0), dark(wood, 0.1), SOFT)
	for _, x in { -8, 8 } do
		box(m, 0.4, 1.6, 0.4, cf * C(x, 18.4, 0), RGB(70, 70, 76), SOFT)
	end
	ctx.sign(m, cf * C(0, 15.6, 0), 22, 4.2, string.upper(ctx.name), color, nil, true)
	return m
end

return Paisajes
