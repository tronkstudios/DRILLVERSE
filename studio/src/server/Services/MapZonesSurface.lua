-- Aspecto de las zonas 1 a 4 (Superficie) con el estilo natural. Cada tema tiene:
--   ground = dos tonos cercanos del suelo, stones = tres tonos del bordillo,
--   curb = "stone" | "log" | "block", gate = color de la barrera cerrada,
--   decor(o) = objetos del campo y de alrededor, hide = { x, z } del cofre escondido.
-- o = { m = modelo, rng, P(x, y, z) = punto del campo (+X hacia la puerta),
--       W(x, z) = punto del mapa apoyado en el suelo }.
-- El campo se deja limpio: solo hay una pieza junto a la puerta; lo grande va fuera.
local Models = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Models)
local Props = require(script.Parent.MapProps)
local Wild = require(script.Parent.MapWild)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local SOLID = { CanCollide = true }
local SOFT = { CastShadow = false }
local WOOD, BEAM, IRON = Props.WOOD, Props.BEAM, Props.IRON

local Z = {}

local function turn(cf, degrees)
	return cf * A(0, math.rad(degrees), 0)
end

------------------------------------------------------------------ 1. PRADERA
Z.meadow = {
	ground = { RGB(152, 176, 92), RGB(143, 167, 86) },
	stones = { RGB(150, 144, 132), RGB(162, 156, 143), RGB(140, 134, 123) },
	curb = "stone", gate = RGB(206, 178, 98), hide = { -240, -456 },
	decor = function(o)
		local m = o.m
		for _, p in { { -52, -84 }, { 30, -86 }, { -20, 84 }, { 46, 86 } } do
			local at = o.P(p[1], 0, p[2])
			Props.oak(m, o.W(at.X, at.Z), o.rng, o.rng:NextNumber(1, 1.35))
		end
		-- Carro de heno junto a la puerta, por dentro.
		local cart = C(o.P(57, 0.3, -52))
		Props.planks(m, cart * C(0, 2, 0), 8, 1.2, 5, 1)
		for _, s in { -1, 1 } do
			Props.slats(m, cart * C(0, 3, s * 2.6), 8, 1.8, 0.4, 5)
			for _, x in { -2.4, 2.4 } do -- ruedas de bloques
				box(m, 2.6, 1.2, 0.6, cart * C(x, 1.3, s * 3), BEAM, SOLID)
				box(m, 1.2, 2.6, 0.6, cart * C(x, 1.3, s * 3), BEAM, SOLID)
				box(m, 0.7, 0.7, 0.9, cart * C(x, 1.3, s * 3), IRON)
			end
		end
		for i, b in { { -2, 4, 0, 3.4 }, { 1.6, 3.9, 0.3, 3 }, { -0.2, 6, 0, 2.8 } } do
			box(m, b[4], 2, b[4] + 0.6, cart * C(b[1], b[2], b[3]), i % 2 == 0 and RGB(206, 178, 98) or RGB(216, 190, 112), SOLID)
			box(m, 0.4, 2.2, b[4] + 0.8, cart * C(b[1], b[2], b[3]), RGB(168, 136, 72))
		end
	end,
}

------------------------------------------------------------------ 2. SETAS
local CAPS = { RGB(176, 82, 76), RGB(150, 112, 158), RGB(202, 146, 86) }

-- Casita dentro de una seta: pie con puerta, ventanas, chimenea y escalón.
local function mushroomHouse(m, cf)
	local wallColor = RGB(224, 210, 182)
	box(m, 15, 1.4, 13, cf * C(0, 0.7, 0), Props.STONE[2], SOLID)
	box(m, 12.6, 9, 10.6, cf * C(0, 5.6, 0), wallColor, SOLID)
	box(m, 13.4, 2, 11.4, cf * C(0, 2.2, 0), dark(wallColor, 0.14), SOLID)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			box(m, 1.2, 8.4, 1.2, cf * C(x * 6.2, 5.6, z * 5.2), dark(wallColor, 0.1))
		end
	end
	box(m, 4.4, 6.8, 0.6, cf * C(-2.6, 4.7, -5.5), BEAM) -- puerta
	Props.slats(m, cf * C(-2.6, 1.5, -5.8), 3.6, 6, 0.4, 3)
	box(m, 0.5, 0.5, 0.5, cf * C(-1.4, 4.4, -6.2), RGB(206, 168, 74), SOFT)
	box(m, 5.2, 0.7, 2.6, cf * C(-2.6, 0.7, -7.4), Props.STONE[3], SOLID)
	box(m, 3.4, 3.2, 0.6, cf * C(3.2, 6, -5.4), BEAM) -- ventana
	box(m, 2.6, 2.4, 0.8, cf * C(3.2, 6, -5.4), Props.GLOW, SOFT)
	box(m, 2.6, 0.3, 1, cf * C(3.2, 6, -5.4), BEAM)
	box(m, 4.2, 1, 1.3, cf * C(3.2, 3.9, -5.9), WOOD[3]) -- jardinera
	for i = -1, 1 do
		box(m, 0.9, 0.9, 0.9, cf * C(3.2 + i * 1.2, 4.7, -5.9), i == 0 and RGB(228, 214, 190) or RGB(216, 150, 120), SOFT)
	end
	Wild.cap(m, cf * C(0, 10, 0), 22, CAPS[3])
	box(m, 2.4, 5, 2.4, cf * C(5, 15.6, 3), Props.STONE[1], SOLID)
	box(m, 3, 0.8, 3, cf * C(5, 18.4, 3), Props.STONE[3])
	Props.lantern(m, cf * C(-5.6, 2, -7.4), 0.5)
	box(m, 1.4, 2, 1.4, cf * C(-5.6, 1, -7.4), Props.STONE[1], SOLID)
end

Z.mushroom = {
	ground = { RGB(120, 148, 100), RGB(112, 140, 95) },
	stones = { RGB(112, 88, 66), RGB(122, 96, 72), RGB(102, 80, 60) },
	curb = "log", gate = RGB(150, 74, 72), hide = { 262, -286 },
	decor = function(o)
		local m, W, rng = o.m, o.W, o.rng
		Wild.mushroom(m, W(250, -404), 30, 1.5, CAPS[1])
		Wild.mushroom(m, W(252, -298), 23, 1.2, CAPS[2])
		Wild.mushroom(m, W(246, -350), 15, 0.9, CAPS[3])
		Wild.mushroom(m, W(112, -434), 19, 1, CAPS[2])
		Wild.mushroom(m, W(196, -436), 25, 1.25, CAPS[1])
		Wild.mushroom(m, W(124, -262), 17, 0.95, CAPS[1])
		mushroomHouse(m, turn(C(W(190, -260)), 0))
		Props.fence(m, W(168, -268), W(178, -268), false)
		Props.bench(m, turn(C(W(206, -266)), 0))
		for _, p in { { 92, -272 }, { 150, -268 }, { 152, -432 }, { 226, -430 }, { 244, -376 }, { 240, -322 } } do
			Wild.ring(m, W(p[1], p[2]), rng, CAPS[rng:NextInteger(1, 3)])
		end
		-- Junto a la puerta: tronco caído lleno de setas y una cesta.
		local log = turn(C(o.P(57, 0.3, -50)), 90)
		Props.log(m, log, 16)
		for i = 0, 3 do
			Wild.toadstool(m, log * C(-5.5 + i * 3.2, 1.9, (i % 2 - 0.5) * 0.8), 1.4 + i % 3 * 0.6, CAPS[i % 3 + 1])
			Wild.toadstool(m, log * C(-4 + i * 3.4, 0, -2 - i % 2), 1.8 + i % 2, CAPS[(i + 1) % 3 + 1])
		end
		local basket = C(o.P(52, 0.3, -42))
		Props.planks(m, basket, 3.4, 1.8, 2.6, 3)
		box(m, 0.4, 2.2, 0.4, basket * C(-1.6, 2.4, 0), BEAM)
		box(m, 0.4, 2.2, 0.4, basket * C(1.6, 2.4, 0), BEAM)
		box(m, 3.6, 0.4, 0.4, basket * C(0, 3.5, 0), BEAM)
		for i = -1, 1 do
			box(m, 1.1, 0.8, 1.1, basket * C(i, 2.1, i * 0.3), CAPS[i + 2])
		end
	end,
}

------------------------------------------------------------------ 3. CORAL
local CORALS = { RGB(206, 122, 122), RGB(214, 156, 104), RGB(146, 124, 164), RGB(112, 160, 158) }

-- Barca de remos varada, con su remo y la red dentro.
local function rowboat(m, cf)
	for i, w in { 3.6, 5, 5.6, 5.6, 5, 3.4 } do -- casco por cuadernas
		local z = -7.5 + i * 2.4
		box(m, w, 0.8, 2.4, cf * C(0, 0.5, z), dark(WOOD[2], 0.16), SOLID)
		for _, s in { -1, 1 } do
			box(m, 0.6, 1.5, 2.36, cf * C(s * w / 2, 1.4, z), i % 2 == 0 and RGB(96, 134, 146) or RGB(88, 126, 138), SOLID)
			box(m, 0.9, 0.4, 2.36, cf * C(s * w / 2, 2.3, z), RGB(222, 210, 184))
		end
	end
	box(m, 2.6, 2.6, 0.9, cf * C(0, 1.6, -6.8), WOOD[2], SOLID)
	box(m, 3.4, 1.8, 0.7, cf * C(0, 1.5, 8.2), WOOD[2], SOLID)
	for _, z in { -2, 3 } do
		box(m, 5, 0.4, 1.4, cf * C(0, 1.9, z), WOOD[3], SOLID)
	end
	local oar = cf * C(3.3, 2.7, 0.5) * A(math.rad(-8), math.rad(6), 0)
	box(m, 0.4, 0.4, 11, oar, WOOD[3])
	box(m, 1.2, 0.3, 2.6, oar * C(0, 0, -6.5), WOOD[1]) -- pala en la punta del remo
	Props.sack(m, cf * C(0, 0.8, 5.4), RGB(150, 158, 136))
end

-- Pecio: casco partido y escorado, con cuadernas al aire, mástil roto y vela raída.
local function wreck(m, cf)
	local hull, rib = RGB(104, 82, 62), RGB(82, 64, 50)
	for i = 0, 6 do
		local z = -14 + i * 4
		local w = 13 - math.abs(i - 2.6) * 1.5
		box(m, w - 2, 2, 3.9, cf * C(0, 1, z), dark(hull, 0.2), SOLID)
		for _, s in { -1, 1 } do
			local tall = (s == 1 and i > 3) and 2.4 or 6.4 - i % 2 * 0.9 -- un costado, roto
			for k = 0, math.floor(tall / 1.6) - 1 do
				box(m, 0.9, 1.44, 3.86, cf * C(s * (w / 2 - 0.6 + k * 0.22), 2.4 + k * 1.6, z), (i + k) % 3 == 0 and light(hull, 0.08) or (i + k) % 3 == 1 and hull or dark(hull, 0.08), SOLID)
			end
			box(m, 0.8, tall + 3, 0.8, cf * C(s * (w / 2 + 0.3), tall / 2 + 1.4, z + 1.4), rib, SOLID)
		end
		if i < 4 then
			box(m, w - 1.2, 0.5, 3.7, cf * C(0, 6.4, z), WOOD[i % 3 + 1], SOLID)
		end
	end
	for k = 0, 3 do -- proa en punta
		box(m, 6 - k * 1.5, 7 + k * 0.7, 2, cf * C(0, 4 + k * 0.4, -17 - k * 1.7), k % 2 == 0 and hull or light(hull, 0.06), SOLID)
	end
	box(m, 0.8, 0.8, 8, cf * C(0, 9, -25) * A(math.rad(18), 0, 0), rib)
	box(m, 1.5, 22, 1.5, cf * C(0, 15, -5), rib, SOLID)
	box(m, 2.2, 0.6, 2.2, cf * C(0, 19, -5), IRON)
	box(m, 15, 0.8, 0.8, cf * C(0, 23, -5.6), rib)
	for i = 0, 4 do -- vela a jirones
		local long = ({ 11, 8, 12, 6, 9 })[i + 1]
		box(m, 2.5, long, 0.4, cf * C(-5.6 + i * 2.8, 22.6 - long / 2, -5.9), i % 2 == 0 and RGB(214, 202, 176) or RGB(200, 187, 160), SOFT)
	end
	Props.barrel(m, cf * C(2, 6.6, -11))
	Props.crate(m, cf * C(-2.6, 6.6, -9), 2.6, RGB(206, 168, 74))
end

-- Faro de sillares encalados con franjas, balcón, linterna y su puerta.
local function lighthouse(m, cf)
	local white, red = RGB(226, 218, 202), RGB(164, 84, 74)
	Props.masonry(m, cf, 15, 2.6, 15, 2, 3.4)
	for i = 0, 5 do
		local w = 11.4 - i * 0.9
		local color = i % 2 == 0 and white or red
		box(m, w, 4.8, w, cf * C(0, 5 + i * 4.8, 0), color, SOLID)
		box(m, w + 0.5, 0.5, w + 0.5, cf * C(0, 7.3 + i * 4.8, 0), light(color, 0.1))
		if i % 2 == 0 and i > 0 then
			box(m, 1.6, 2.2, w + 0.3, cf * C(0, 5 + i * 4.8, 0), RGB(66, 74, 84))
			box(m, 2.2, 0.4, w + 0.8, cf * C(0, 3.7 + i * 4.8, 0), Props.STONE[2])
		end
	end
	box(m, 3.4, 4.8, 0.6, cf * C(0, 5, -5.9), BEAM)
	Props.slats(m, cf * C(0, 2.7, -6.2), 2.7, 4.2, 0.4, 3)
	local top = cf * C(0, 31.4, 0)
	box(m, 10.4, 0.8, 10.4, top * C(0, 0.4, 0), Props.STONE[2], SOLID)
	for i = 0, 3 do -- barandilla
		local side = turn(top, i * 90)
		box(m, 10, 0.4, 0.4, side * C(0, 2.8, -4.8), IRON)
		for k = -2, 2 do
			box(m, 0.35, 2.2, 0.35, side * C(k * 2.3, 1.8, -4.8), IRON, SOFT)
		end
		box(m, 0.6, 4.2, 0.6, side * C(2.4, 2.8, -2.4), IRON)
	end
	local lamp = box(m, 4, 3.8, 4, top * C(0, 2.8, 0), Props.GLOW, SOFT)
	local glow = Instance.new("PointLight")
	glow.Color, glow.Range, glow.Brightness = Props.GLOW, 40, 0.8
	glow.Parent = lamp
	for i = 0, 2 do
		box(m, 7.4 - i * 2.2, 1, 7.4 - i * 2.2, top * C(0, 5.2 + i, 0), i % 2 == 0 and red or dark(red, 0.1))
	end
	box(m, 0.5, 2, 0.5, top * C(0, 8.6, 0), IRON)
end

Z.coral = {
	ground = { RGB(224, 204, 160), RGB(216, 195, 151) },
	stones = { RGB(176, 150, 116), RGB(188, 163, 128), RGB(164, 139, 108) },
	curb = "log", gate = RGB(84, 140, 146), hide = { -264, -668 },
	decor = function(o)
		local m, W, rng = o.m, o.W, o.rng
		local pool = W(-256, -610).Y
		wreck(m, turn(C(-257, pool, -616), 10))
		lighthouse(m, turn(C(W(-258, -542)), -90))
		for _, p in { { -238, -536, 0 }, { -242, -676, 180 }, { -96, -528, 90 }, { -120, -694, 0 }, { -204, -694, 270 }, { -198, -528, 180 }, { -240, -650, 90 }, { -241, -578, 270 } } do
			Wild.palm(m, W(p[1], p[2]), rng, rng:NextNumber(0.9, 1.3), p[3])
		end
		for i, p in { { -246, -632 }, { -247, -596 }, { -250, -570 }, { -252, -660 }, { -262, -584 }, { -264, -650 }, { -232, -530 }, { -150, -692 } } do
			Wild.coral(m, W(p[1], p[2]), CORALS[i % 4 + 1], 1 + i % 3 * 0.3, rng)
		end
		-- Sombrillas y toallas al sur del campo.
		for i, x in { -140, -116 } do
			local at = C(W(x, -522))
			local cloth = i == 1 and RGB(196, 112, 98) or RGB(98, 148, 158)
			box(m, 0.6, 9, 0.6, at * C(0, 4.5, 0), WOOD[3], SOLID)
			for k = 0, 3 do
				local side = turn(at, k * 90)
				box(m, 3.2, 0.5, 3.2, side * C(2.3, 8.3, -2.3), k % 2 == 0 and cloth or RGB(226, 216, 194))
				box(m, 3.2, 0.5, 1.6, side * C(0, 8.5, -3.4), k % 2 == 0 and RGB(226, 216, 194) or cloth)
			end
			box(m, 5, 0.6, 5, at * C(0, 9, 0), cloth)
			box(m, 1.2, 0.8, 1.2, at * C(0, 9.6, 0), WOOD[3])
			box(m, 3.4, 0.2, 7, at * C(5.4, 0.12, 0), light(cloth, 0.2), SOFT)
			box(m, 3.4, 0.24, 1.2, at * C(5.4, 0.14, 2), RGB(226, 216, 194), SOFT)
			box(m, 2.4, 0.6, 1.2, at * C(5.4, 0.5, -2.6), RGB(226, 216, 194), SOFT)
		end
		for i = 1, 10 do -- conchas y estrellas de mar, fuera del bordillo
			local p = W(-90 - rng:NextInteger(0, 140), rng:NextNumber() < 0.5 and -690 or -530)
			local color = i % 2 == 0 and RGB(214, 140, 108) or RGB(232, 220, 204)
			box(m, 2, 0.35, 0.6, C(p + V(0, 0.2, 0)), color, SOFT)
			box(m, 0.6, 0.4, 2, C(p + V(0, 0.2, 0)), color, SOFT)
			box(m, 0.8, 0.6, 0.8, C(p + V(0, 0.3, 0)), light(color, 0.12), SOFT)
		end
		rowboat(m, turn(C(o.P(58, 0.3, -50)), 24))
		Wild.coral(m, o.P(50, 0.3, -60), CORALS[1], 1, rng)
	end,
}

------------------------------------------------------------------ 4. CANTERA
local CUT = { RGB(190, 176, 152), RGB(178, 164, 141), RGB(202, 189, 166) }

-- Sillar cortado, con marcas de cuña.
local function cutBlock(m, cf, w, h, d, i)
	local stone = CUT[i % 3 + 1]
	box(m, w, h, d, cf * C(0, h / 2, 0), stone, SOLID)
	box(m, w - 0.5, 0.2, d - 0.5, cf * C(0, h + 0.1, 0), light(stone, 0.12))
	for k = 0, math.floor(w / 1.6) - 1 do
		box(m, 0.4, h * 0.45, d + 0.12, cf * C(-w / 2 + 1 + k * 1.6, h * 0.72, 0), dark(stone, 0.16), SOFT)
	end
end

-- Cabria de madera: mástil con tirantes, pluma, polea y un bloque colgando.
local function derrick(m, cf)
	for _, a in { 0, 90, 180, 270 } do -- patas del caballete
		local leg = turn(cf, a + 45)
		for k = 0, 3 do
			box(m, 1.4, 5.2, 1.4, leg * C(0, 2.4 + k * 4.8, -5.6 + k * 1.4), k % 2 == 0 and BEAM or light(BEAM, 0.06), SOLID)
		end
		box(m, 2.6, 0.9, 2.6, leg * C(0, 0.45, -5.8), Props.STONE[2], SOLID)
	end
	for k = 1, 3 do
		local w = 8.6 - k * 1.9
		for a = 0, 3 do
			box(m, w, 0.8, 0.7, turn(cf, a * 90) * C(0, k * 4.8, -w / 2), WOOD[k % 3 + 1])
		end
	end
	box(m, 1.8, 26, 1.8, cf * C(0, 13, 0), BEAM, SOLID)
	box(m, 2.8, 0.7, 2.8, cf * C(0, 25.6, 0), IRON)
	for k = 0, 8 do -- pluma escalonada
		box(m, 2.7, 1.3, 1.3, cf * C(1.6 + k * 2.4, 20 + k * 0.85, 0), k % 2 == 0 and WOOD[1] or WOOD[3])
	end
	box(m, 21.5, 0.25, 0.25, cf * C(10.5, 26, 0) * A(0, 0, math.rad(3)), RGB(196, 176, 134), SOFT) -- tirante
	box(m, 2.2, 2.2, 0.8, cf * C(21.4, 26, 0), IRON)
	box(m, 0.3, 15, 0.3, cf * C(21.4, 18, 0), RGB(196, 176, 134), SOFT)
	local load = cf * C(21.4, 7, 0)
	cutBlock(m, load, 5, 3.4, 4, 1)
	box(m, 5.3, 0.4, 0.5, load * C(0, 1.4, 0), IRON, SOFT)
	box(m, 0.5, 3.8, 4.3, load * C(0, 1.8, 0), IRON, SOFT)
	Props.barrel(m, cf * C(-3, 0, 2)) -- torno
end

local function hut(m, cf)
	Props.masonry(m, cf * C(0, 0, 0), 17, 1.6, 12, 1, 3.4)
	Props.planks(m, cf * C(0, 1.6, 4.4), 15, 8, 0.8, 6)
	for _, s in { -1, 1 } do
		Props.planks(m, cf * C(s * 7.1, 1.6, 0) * A(0, math.rad(90), 0), 8, 8, 0.8, 6)
		Props.post(m, cf * C(s * 7.2, 1.6, -4.2), 8.6, 1.1)
	end
	Props.planks(m, cf * C(0, 1.6, -0.6), 13.4, 3, 1.6, 2) -- banco de herramientas
	box(m, 14, 0.4, 2.4, cf * C(0, 4.8, -0.6), light(WOOD[3], 0.12))
	for i = -2, 2 do -- picos y mazas colgados
		box(m, 0.35, 3.6, 0.35, cf * C(i * 2.5, 7.2, 3.7), WOOD[3], SOFT)
		box(m, i % 2 == 0 and 2 or 1.3, i % 2 == 0 and 0.5 or 1.1, 0.6, cf * C(i * 2.5, 8.8, 3.6), IRON, SOFT)
	end
	Props.roof(m, cf, 16, 10, 10.4, { RGB(112, 108, 104), RGB(102, 98, 95), RGB(122, 117, 111) }, 1.8)
	Props.crate(m, cf * C(4.6, 5, -0.6), 1.8, RGB(120, 160, 120))
	Props.lantern(m, cf * C(-4.6, 5, -0.6), 0.5)
end

Z.quarry = {
	ground = { RGB(188, 174, 150), RGB(180, 166, 143) },
	stones = { RGB(204, 192, 170), RGB(193, 180, 157), RGB(214, 203, 182) },
	curb = "block", gate = RGB(176, 108, 62), hide = { 236, -514 },
	decor = function(o)
		local m, W, rng = o.m, o.W, o.rng
		derrick(m, C(W(118, -518)))
		hut(m, turn(C(W(176, -518)), 180))
		-- Bloques apilados, listos para cargar, al norte y al pie de la pared cortada.
		for i, p in { { 110, -694, 0 }, { 122, -695, 1 }, { 196, -694, 0 }, { 154, -694, 2 }, { 206, -526, 1 } } do
			local at = C(W(p[1], p[2]))
			cutBlock(m, at, 7, 4, 5.4, i)
			if p[3] > 0 then
				cutBlock(m, at * C(0.6, 4.2, 0.2), 5.6, 3.6, 4.6, i + 1)
			end
			if p[3] > 1 then
				cutBlock(m, at * C(-0.3, 8, 0), 4.2, 3, 3.8, i + 2)
			end
			Props.boulder(m, W(p[1] + 7, p[2] + 2), rng, 2.6)
		end
		-- Vía corta con una vagoneta de piedra, al pie de los escalones.
		for i = 0, 9 do
			box(m, 5.4, 0.4, 1.2, C(W(237, -650 + i * 4) + V(0, 0.25, 0)), BEAM, SOFT)
		end
		for _, x in { -1.6, 1.6 } do
			box(m, 0.4, 0.5, 40, C(W(237, -632) + V(x, 0.65, 0)), IRON, SOFT)
		end
		local wagon = C(W(237, -626) + V(0, 0.9, 0))
		Props.slats(m, wagon * C(0, 0.9, 0), 4.4, 2.8, 6, 4)
		box(m, 4.8, 0.4, 6.6, wagon * C(0, 3.6, 0), IRON)
		for _, z in { -1.8, 1.8 } do
			box(m, 4.4, 1.3, 1.3, wagon * C(0, 0.6, z), IRON)
		end
		for i = 0, 3 do
			box(m, 1.7, 1.5, 2, wagon * C(-0.9 + i % 2 * 1.8, 4.2 + i % 3 * 0.2, -1.4 + math.floor(i / 2) * 2.6), CUT[i % 3 + 1])
		end
		-- Junto a la puerta: bloque a medio cortar, mazas y caja de dinamita.
		local work = C(o.P(57, 0.3, -52))
		cutBlock(m, work, 7.6, 4.6, 6, 2)
		cutBlock(m, work * C(-0.6, 4.8, 0.5), 4.6, 2.6, 4, 0)
		box(m, 0.4, 0.4, 4, work * C(5, 0.6, -3) * A(0, 0.5, 0), WOOD[3])
		box(m, 1.8, 1.1, 1.1, work * C(4.1, 0.6, -4.7) * A(0, 0.5, 0), IRON)
		local tnt = C(o.P(50, 0.3, -60))
		Props.crate(m, tnt, 3)
		for i = 0, 5 do
			box(m, 0.6, 1.7, 0.6, tnt * C(-0.8 + i % 3 * 0.8, 3.5, i < 3 and -0.5 or 0.5), RGB(168, 78, 66))
			box(m, 0.15, 0.6, 0.15, tnt * C(-0.8 + i % 3 * 0.8, 4.6, i < 3 and -0.5 or 0.5), RGB(214, 200, 168), SOFT)
		end
	end,
}

return Z
