-- Marcos de las puertas de cada zona, cada uno con el tema de su zona.
--   ZoneGates.build(padre, cf, field) -> cartel con el nombre (Part llamada "ZoneSign")
--   cf: centro de la puerta a ras de suelo, mirando hacia fuera (hacia quien llega),
--       igual que el "gate" de MapBuilder y Props.gate.
-- El hueco de paso queda libre: 22 de ancho (x entre -11 y 11) y 16,6 de alto, justo
-- lo que ocupa la barrera de neón que pone MapBuilder. El cartel va a 23 de altura.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Models = require(Shared.Models)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB

local SOLID = { CanCollide = true }
local NEON = { Material = Enum.Material.Neon, CastShadow = false }
local GLASS = { Material = Enum.Material.Glass, Transparency = 0.25, CanCollide = true }
local WHITE = RGB(250, 250, 255)

local ZoneGates = {}
ZoneGates.OPENING = { width = 22, height = 16.6 }

------------------------------------------------------------------ AYUDAS
-- b(x, y, z, ancho, alto, fondo, color, extra): bloque centrado en (x, y, z) relativo a la puerta.
local function maker(m, cf)
	return function(x, y, z, sx, sy, sz, color, extra)
		return box(m, sx, sy, sz, cf * C(x, y, z), color, extra)
	end
end

-- Cartel del nombre con marco; plate = color de la placa, rim = color del marco.
local function title(m, cf, text, plate, rim, y)
	y = y or 23
	box(m, 37.2, 8.2, 1.4, cf * C(0, y, 0), rim)
	local sign = box(m, 36, 7, 2, cf * C(0, y, 0), plate, { Name = "ZoneSign" })
	Models.writeOn(sign, text)
	return sign
end

-- Pila de bloques que se van estrechando (columnas, troncos, setas...).
local function stack(b, x, z, w, h, n, a, c)
	local y = 0
	for i = 0, n - 1 do
		local s = w - i * 0.25
		b(x, y + h / 2, z, s, h, s, i % 2 == 0 and a or c, SOLID)
		y += h
	end
	return y
end

------------------------------------------------------------------ TEMAS
local T = {}

-- Pradera: arco de troncos con enredadera, girasoles y tejadillo de paja.
function T.meadow(m, cf, field)
	local b = maker(m, cf)
	local bark, leaf, straw = RGB(120, 82, 52), RGB(86, 170, 64), RGB(232, 196, 104)
	for _, s in { -1, 1 } do
		b(s * 13.5, 9, 0, 3.6, 18, 3.6, bark, SOLID)
		b(s * 13.5, 9, 0, 2.6, 18.2, 2.6, light(bark, 0.12))
		for i = 0, 5 do -- enredadera en zigzag
			b(s * (13.5 + (i % 2 == 0 and 1.6 or -1.6)), 2 + i * 2.8, -1.9, 1.6, 2.2, 0.6, i % 3 == 0 and light(leaf, 0.15) or leaf)
		end
		for k, z in { -3.2, 3.2 } do -- girasoles en la base
			local x = s * (13.5 + 3)
			b(x, 2.2, z, 0.5, 4.4, 0.5, RGB(70, 140, 50))
			b(x, 4.9, z, 2.6, 2.6, 0.5, RGB(255, 206, 40), { CanCollide = false })
			b(x, 4.9, z - 0.2 * k, 1.2, 1.2, 0.6, RGB(110, 70, 36))
		end
	end
	b(0, 18.6, 0, 33, 2.2, 3.6, bark, SOLID)
	for i = 0, 2 do -- tejadillo de paja escalonado
		b(0, 20.1 + i * 0.9, 0, 35 - i * 4, 0.9, 6 - i * 1.5, i % 2 == 0 and straw or dark(straw, 0.1))
	end
	return title(m, cf, field.name, RGB(96, 170, 70), WHITE, 25)
end

-- Bosque de Setas: dos setas gigantes cuyos sombreros forman el arco.
function T.mushroom(m, cf, field)
	local b = maker(m, cf)
	local stem, cap, dot = RGB(244, 232, 210), RGB(226, 56, 70), RGB(255, 250, 240)
	for _, s in { -1, 1 } do
		stack(b, s * 13.5, 0, 4.4, 3, 5, stem, dark(stem, 0.06))
		b(s * 13.5, 14, 0, 6, 0.8, 6, dark(stem, 0.12)) -- anillo
		b(s * 12, 17, 0, 12, 2.4, 10, cap, SOLID)
		b(s * 12, 19.2, 0, 9, 2, 8, light(cap, 0.06), SOLID)
		b(s * 12, 20.8, 0, 5, 1.2, 5, cap)
		for _, d in { { -3, 18, -5.05 }, { 2, 17.4, -5.05 }, { -1, 20, -4.05 }, { 3.5, 19.6, 4.05 } } do
			b(s * 12 + d[1], d[2], d[3], 1.4, 1.2, 0.3, dot)
		end
		for i = 1, 3 do -- setitas en la base
			local x = s * (16.5 + i * 1.3)
			b(x, i * 0.5, -2 + i, 0.8, i, 0.8, stem)
			b(x, i + 0.4, -2 + i, 2, 0.8, 2, i == 2 and RGB(255, 140, 180) or cap)
		end
	end
	for i = 0, 5 do -- luciérnagas
		b(-10 + i * 4, 15.4 + (i % 2) * 1.2, -2.4, 0.5, 0.5, 0.5, RGB(190, 255, 140), NEON)
	end
	return title(m, cf, field.name, RGB(70, 150, 100), RGB(255, 236, 210), 25)
end

-- Playa de Coral: arco de coral, conchas y un salvavidas.
function T.coral(m, cf, field)
	local b = maker(m, cf)
	local pink, orange, sand = RGB(255, 120, 150), RGB(255, 150, 80), RGB(244, 214, 160)
	for _, s in { -1, 1 } do
		b(s * 13.5, 1, 0, 6, 2, 6, sand, SOLID)
		for i = 0, 7 do -- coral retorcido
			local off = (i % 3 - 1) * 0.8
			b(s * (13.5 + off), 2.6 + i * 2, 0, 3.4, 2.2, 3.4, i % 2 == 0 and pink or orange, SOLID)
		end
		for i = 1, 3 do -- ramas
			b(s * (13.5 + 2.4), 5 + i * 3.6, 0, 4.4, 0.9, 0.9, light(pink, 0.15))
			b(s * (13.5 + 4.2), 6 + i * 3.6, 0, 0.9, 2.4, 0.9, light(pink, 0.15))
		end
		b(s * 13.5, 7, -1.9, 1.8, 1.4, 0.4, RGB(255, 240, 226)) -- concha
		b(s * 13.5, 12, -1.9, 1.4, 1.1, 0.4, RGB(255, 214, 190))
	end
	for i = -5, 5 do -- dintel ondulado
		b(i * 3, 18.4 + math.abs(i) % 2 * 0.8, 0, 3.1, 2.4, 3, i % 2 == 0 and pink or orange, SOLID)
	end
	-- salvavidas colgado a un lado del dintel
	local ring = cf * C(-8, 15.6, -1.8)
	for _, piece in { { 0, 1.5, 3.4, 0.8 }, { 0, -1.5, 3.4, 0.8 }, { 1.5, 0, 0.8, 3.4 }, { -1.5, 0, 0.8, 3.4 } } do
		box(m, piece[3], piece[4], 0.7, ring * C(piece[1], piece[2], 0), (piece[1] + piece[2]) % 3 == 0 and WHITE or RGB(240, 60, 60))
	end
	return title(m, cf, field.name, RGB(50, 190, 215), WHITE, 24.2)
end

-- Cantera Vieja: andamio con vigas cruzadas, dinamita y polea con cubo.
function T.quarry(m, cf, field)
	local b = maker(m, cf)
	local wood, plank, red = RGB(176, 122, 72), RGB(206, 156, 98), RGB(214, 52, 40)
	for _, s in { -1, 1 } do
		for _, z in { -1.6, 1.6 } do
			b(s * 12.6, 9, z, 1.4, 18, 1.4, wood, SOLID)
			b(s * 15, 9, z, 1.4, 18, 1.4, wood, SOLID)
		end
		for i = 0, 2 do -- travesaños
			b(s * 13.8, 3 + i * 5.5, -1.6, 3.8, 0.8, 0.6, plank)
			b(s * 13.8, 3 + i * 5.5, 1.6, 3.8, 0.8, 0.6, plank)
		end
		for i = 0, 1 do -- cruz de San Andrés con bloques en escalera
			for k = 0, 4 do
				b(s * (12.6 + k * 0.6), 6 + i * 6 + k, -2.4, 0.6, 1, 0.5, dark(wood, 0.1))
			end
		end
		b(s * 16.8, 1, -1, 3, 2, 2.4, RGB(150, 104, 60), SOLID) -- caja de dinamita
		for k = -1, 1 do
			b(s * 16.8 + k * 0.7, 2.8, -1, 0.5, 1.6, 0.5, red)
		end
	end
	b(0, 18.6, 0, 33, 1.8, 4.6, wood, SOLID)
	b(0, 19.8, 0, 34, 0.6, 5, plank)
	b(-14, 20.8, -0.6, 2.4, 2.4, 0.6, RGB(90, 90, 96)) -- polea
	b(-14, 18, -2.8, 0.2, 5, 0.2, RGB(220, 210, 180))
	b(-14, 15.2, -2.8, 1.6, 1.6, 1.6, RGB(120, 120, 128))
	for i = -2, 2 do -- franjas de aviso
		b(i * 6, 17.4, -2.3, 3, 0.8, 0.2, i % 2 == 0 and RGB(255, 200, 40) or RGB(40, 40, 44))
	end
	return title(m, cf, field.name, RGB(240, 120, 40), RGB(255, 236, 200), 24.5)
end

-- Cueva de Cristal: racimos de cristal que crecen del suelo y brillan.
function T.crystal(m, cf, field)
	local b = maker(m, cf)
	local rock, purple, pink = RGB(84, 64, 132), RGB(176, 72, 255), RGB(255, 170, 240)
	for _, s in { -1, 1 } do
		b(s * 14, 8, 0, 6, 16, 5, rock, SOLID)
		b(s * 14, 17, 0, 5, 2, 4.4, dark(rock, 0.15), SOLID)
		for i, c in { { 0, 2, 3.2, 9 }, { 2.4, 1, 2, 6 }, { -1.8, 3, 1.6, 5 }, { 1.2, 12, 1.8, 6 }, { -0.8, 15, 2.2, 7 } } do
			local w, h = c[3], c[4]
			local crystalCf = cf * C(s * (14 + c[1]), c[2] + h / 2, -2.8) * A(0, 0, math.rad(s * (i % 2 == 0 and 12 or -8)))
			box(m, w, h, w, crystalCf, i % 2 == 0 and pink or purple, { Material = Enum.Material.Glass, Transparency = 0.15, CastShadow = false })
			box(m, w * 0.4, h * 0.8, w * 0.4, crystalCf, light(purple, 0.4), NEON)
		end
	end
	for i = -4, 4 do -- estalactitas de cristal en el dintel
		b(i * 3.6, 18.8, 0, 3.8, 2.4, 5, i % 2 == 0 and rock or dark(rock, 0.1), SOLID)
		if i ~= 0 then
			b(i * 3.6, 16.9 - math.abs(i) % 2, -1.6, 1, 1.6 + math.abs(i) % 2, 1, purple, NEON)
		end
	end
	return title(m, cf, field.name, RGB(120, 60, 200), RGB(230, 200, 255), 24)
end

-- Mina Abandonada: entibado con vías que entran, farolillos y cartel de peligro.
function T.mine(m, cf, field)
	local b = maker(m, cf)
	local beam, darkBeam, iron = RGB(130, 88, 54), RGB(96, 64, 40), RGB(80, 80, 88)
	for _, s in { -1, 1 } do
		b(s * 13, 8.5, 0, 3, 17, 3, beam, SOLID)
		b(s * 13, 0.6, 0, 4, 1.2, 4, darkBeam, SOLID)
		b(s * 12.2, 13.5, -1.6, 1.4, 4, 0.4, iron) -- pletina
		b(s * 11.4, 11, -2, 0.6, 0.6, 0.6, iron) -- farolillo colgado
		b(s * 11.4, 10, -2, 1.2, 1.4, 1.2, RGB(255, 200, 90), NEON)
		b(s * 11.4, 9.1, -2, 1.4, 0.3, 1.4, iron)
		b(s * 15.5, 2.4, -1, 2, 4.8, 2, RGB(200, 60, 40)) -- barril
	end
	b(0, 17.9, 0, 30, 2.6, 3.4, beam, SOLID)
	b(0, 19.3, 0, 31, 0.4, 3.8, darkBeam)
	for _, s in { -1, 1 } do -- tornapuntas
		for k = 0, 3 do
			b(s * (11 - k), 13.5 + k, 0, 1, 1, 2.6, darkBeam)
		end
	end
	for _, x in { -4, 4 } do -- vías que salen por la puerta
		b(x, 0.15, -6, 0.6, 0.3, 14, RGB(150, 150, 160))
	end
	for z = -12, 0, 3 do
		b(0, 0.05, z, 10, 0.2, 1.2, darkBeam)
	end
	local danger = b(0, 15.9, -1.9, 9, 2, 0.4, RGB(255, 200, 40))
	Models.writeOn(danger, "PELIGRO", RGB(40, 30, 20))
	return title(m, cf, field.name, RGB(255, 176, 50), RGB(60, 42, 30), 23.5)
end

-- Gruta Helada: bloques de hielo translúcido con carámbanos.
function T.ice(m, cf, field)
	local b = maker(m, cf)
	local ice, deep, snow = RGB(170, 220, 255), RGB(90, 160, 230), RGB(245, 250, 255)
	for _, s in { -1, 1 } do
		for i = 0, 5 do
			local off = (i % 2 == 0) and 0 or 0.8
			b(s * (13.5 + off), 1.5 + i * 3, 0, 5, 3, 5, i % 2 == 0 and ice or deep, GLASS)
		end
		b(s * 13.5, 18.4, 0, 6, 1, 6, snow)
		b(s * 16.6, 0.8, -1, 3, 1.6, 4, snow) -- montón de nieve
	end
	b(0, 18.6, 0, 33, 3, 5, ice, GLASS)
	b(0, 20.4, 0, 34, 0.8, 5.6, snow)
	for i = -7, 7 do -- carámbanos de varias largas
		local h = 1.2 + (i * 7 % 5) * 0.5
		b(i * 2, 17.1 - h / 2, -1.8, 0.9, h, 0.9, light(ice, 0.3), { Material = Enum.Material.Glass, Transparency = 0.2, CastShadow = false })
	end
	return title(m, cf, field.name, RGB(70, 170, 250), snow, 24.5)
end

-- Volcán Burbujeante: basalto con grietas de lava y humo.
function T.volcano(m, cf, field)
	local b = maker(m, cf)
	local basalt, lava = RGB(52, 40, 44), RGB(255, 100, 20)
	for _, s in { -1, 1 } do
		for i = 0, 5 do
			b(s * (13.5 + (i % 2) * 0.6), 1.5 + i * 3, 0, 5.2 - i * 0.2, 3, 5, i % 2 == 0 and basalt or dark(basalt, 0.2), SOLID)
		end
		for i = 0, 4 do -- grieta de lava en zigzag
			b(s * (13.5 + (i % 2 == 0 and 0.8 or -0.8)), 2.5 + i * 3.2, -2.55, 0.7, 2.6, 0.2, lava, NEON)
		end
		b(s * 16.5, 0.6, -2, 2.4, 1.2, 2.4, lava, NEON) -- charco
	end
	for i = -5, 5 do
		b(i * 3, 18.4 + (i % 2) * 0.6, 0, 3.1, 2.6, 5, i % 2 == 0 and basalt or dark(basalt, 0.15), SOLID)
	end
	b(0, 17, -2.55, 26, 0.5, 0.2, lava, NEON)
	for i, p in { { -9, 21 }, { 2, 21.6 }, { 10, 21 } } do -- humo
		b(p[1], p[2], 0, 2.4, 2.4, 2.4, RGB(110, 100, 104), { Transparency = 0.3, CastShadow = false })
		b(p[1] + 0.6, p[2] + 2, 0.4, 1.8, 1.8, 1.8, RGB(150, 140, 144), { Transparency = 0.45, CastShadow = false })
		b(p[1] - 0.4, p[2] + 3.6, 0, 1.2, 1.2, 1.2, RGB(190, 184, 186), { Transparency = 0.6, CastShadow = false })
	end
	return title(m, cf, field.name, RGB(200, 60, 20), RGB(255, 190, 90), 27)
end

-- Desierto de Ruinas: pilono de arenisca con jeroglíficos y dos gatos.
function T.ruins(m, cf, field)
	local b = maker(m, cf)
	local sand, sandDark, blue, gold = RGB(226, 186, 120), RGB(196, 152, 92), RGB(36, 84, 220), RGB(255, 206, 60)
	for _, s in { -1, 1 } do
		for i = 0, 5 do -- pilono que se estrecha
			b(s * 14.5, 1.5 + i * 3, 0, 7 - i * 0.3, 3, 5, i % 2 == 0 and sand or sandDark, SOLID)
		end
		for i = 0, 3 do -- jeroglíficos de bloques
			b(s * 14.5, 3 + i * 3.6, -2.6, 1.6, 1.2, 0.2, i % 2 == 0 and blue or RGB(200, 60, 40))
			b(s * 14.5 + 1.4, 3.6 + i * 3.6, -2.6, 0.6, 2, 0.2, dark(sand, 0.4))
		end
		local cat = cf * C(s * 19.5, 0, -1) -- gato sentado
		box(m, 2.4, 1, 3.4, cat * C(0, 0.5, 0), sandDark, SOLID)
		box(m, 2, 3, 2.2, cat * C(0, 2.5, 0.4), RGB(40, 36, 44), SOLID)
		box(m, 1.6, 1.6, 1.6, cat * C(0, 4.8, -0.2), RGB(40, 36, 44))
		box(m, 0.4, 0.8, 0.4, cat * C(-0.5, 5.9, -0.2), RGB(40, 36, 44))
		box(m, 0.4, 0.8, 0.4, cat * C(0.5, 5.9, -0.2), RGB(40, 36, 44))
		box(m, 1.8, 0.3, 1.8, cat * C(0, 3.9, -0.1), gold)
	end
	b(0, 18.5, 0, 35, 3, 5.4, sand, SOLID)
	b(0, 20.3, 0, 36, 0.6, 6, gold)
	b(0, 18.5, -2.8, 3, 2, 0.3, gold) -- disco solar con alas
	for _, s in { -1, 1 } do
		b(s * 4, 18.6, -2.8, 4, 0.6, 0.3, blue)
		b(s * 3.6, 18, -2.8, 3, 0.6, 0.3, blue)
	end
	return title(m, cf, field.name, RGB(36, 60, 130), gold, 24.5)
end

-- Islas Flotantes: arco de nubes con globos y una isla pequeña encima.
function T.islands(m, cf, field)
	local b = maker(m, cf)
	local cloud, shade = RGB(255, 255, 255), RGB(220, 232, 250)
	for _, s in { -1, 1 } do
		for i = 0, 5 do
			b(s * (13.5 + (i % 2) * 0.8), 1.6 + i * 3, 0, 5 + (i % 2), 3.2, 5 + (i % 3) * 0.5, i % 2 == 0 and cloud or shade, SOLID)
		end
		for k, c in { RGB(255, 120, 180), RGB(120, 200, 255), RGB(255, 220, 90) } do -- globos
			local x, y = s * (17 + k * 0.8), 10 + k * 2.2
			b(x, y, -1, 1.8, 2.2, 1.8, c)
			b(x, y - 2.6, -1, 0.15, 3, 0.15, WHITE)
		end
	end
	for i = -5, 5 do
		b(i * 3, 18.4 + (math.abs(i) % 2) * 0.8, 0, 3.6, 2.8, 5, i % 2 == 0 and cloud or shade, SOLID)
	end
	-- isla pequeña sobre el arco, con su árbol
	b(0, 28.8, 1, 8, 1.4, 6, RGB(120, 220, 120))
	b(0, 27.4, 1, 6, 1.4, 4.4, RGB(170, 120, 90))
	b(0, 26.2, 1, 3, 1.2, 2.4, RGB(150, 140, 170))
	b(2, 30.5, 1.4, 0.8, 2, 0.8, RGB(140, 100, 70))
	b(2, 32.3, 1.4, 3, 2, 3, RGB(255, 150, 200))
	return title(m, cf, field.name, RGB(255, 130, 200), WHITE, 23)
end

-- Chatarrería: pilas de chatarra, engranaje gigante y un brazo robot.
function T.scrap(m, cf, field)
	local b = maker(m, cf)
	local rust, steel, green = RGB(190, 100, 60), RGB(140, 146, 160), RGB(90, 220, 110)
	local colors = { rust, steel, RGB(96, 100, 116), RGB(220, 180, 70) }
	for _, s in { -1, 1 } do
		for i = 0, 6 do -- chatarra apilada, cada bloque algo desplazado
			local w = 5.4 - (i % 3) * 0.6
			b(s * (13.6 + ((i * 5) % 3 - 1) * 0.5), 1.2 + i * 2.4, (i % 2) * 0.4, w, 2.4, 4.6, colors[i % 4 + 1], SOLID)
		end
		b(s * 13.6, 9, -2.5, 2, 2, 0.2, green, NEON) -- pantallita
		b(s * 17, 1, -1.5, 2, 2, 2, RGB(70, 70, 80)) -- neumático
		b(s * 17, 1, -1.5, 0.9, 0.9, 2.1, steel)
	end
	b(0, 18, 0, 32, 2.2, 3.6, RGB(96, 100, 116), SOLID)
	-- engranaje gigante: anillo de dientes alrededor del centro del dintel
	local gear = cf * C(0, 18, -2)
	box(m, 6, 6, 0.8, gear, steel)
	box(m, 2.4, 2.4, 1, gear, RGB(70, 74, 86))
	for k = 0, 7 do
		box(m, 1.4, 1.6, 0.8, gear * A(0, 0, k * math.pi / 4) * C(0, 3.6, 0), dark(steel, 0.1))
	end
	-- brazo robot apoyado en la columna derecha
	local arm = cf * C(13.6, 17, 0)
	box(m, 1.4, 6, 1.4, arm * A(0, 0, math.rad(-30)) * C(0, 3, 0), RGB(255, 180, 40))
	box(m, 1.8, 1.8, 1.8, arm * A(0, 0, math.rad(-30)) * C(0, 6, 0), RGB(60, 60, 70))
	box(m, 1.2, 4, 1.2, arm * A(0, 0, math.rad(-30)) * C(0, 6, 0) * A(0, 0, math.rad(80)) * C(0, 2, 0), RGB(255, 180, 40))
	return title(m, cf, field.name, RGB(40, 46, 60), green, 25)
end

-- Cumbre de la Tormenta: torres de bobina con un rayo de neón entre ellas.
function T.storm(m, cf, field)
	local b = maker(m, cf)
	local metal, copper, bolt = RGB(70, 74, 110), RGB(214, 130, 70), RGB(255, 236, 90)
	for _, s in { -1, 1 } do
		b(s * 13.5, 1, 0, 6, 2, 6, metal, SOLID)
		b(s * 13.5, 9, 0, 2.6, 16, 2.6, dark(metal, 0.2), SOLID)
		for i = 0, 6 do -- bobina de cobre
			b(s * 13.5, 3.5 + i * 2, 0, 4.2 - (i % 2) * 0.6, 0.8, 4.2 - (i % 2) * 0.6, copper)
		end
		b(s * 13.5, 18, 0, 3.4, 3.4, 3.4, RGB(130, 170, 255), NEON) -- esfera
		b(s * 13.5, 20.2, 0, 0.5, 2, 0.5, metal)
	end
	-- rayo en zigzag de esfera a esfera, por encima del hueco
	local points = { V(-11.8, 18, -0.5), V(-6, 20.5, -0.5), V(-2, 17.6, -0.5), V(3, 20.2, -0.5), V(7, 17.8, -0.5), V(11.8, 18, -0.5) }
	for i = 1, #points - 1 do
		local a, c = cf * points[i], cf * points[i + 1]
		local length = (c - a).Magnitude
		box(m, 0.6, 0.6, length, CFrame.lookAt((a + c) / 2, c), bolt, NEON)
	end
	return title(m, cf, field.name, RGB(60, 64, 110), bolt, 25)
end

------------------------------------------------------------------ API
function ZoneGates.build(parent, cf, field)
	local m = Instance.new("Model")
	m.Name = "Marco"
	local make = T[field.theme] or T.meadow
	local sign = make(m, cf, field)
	m.Parent = parent
	return sign, m
end

return ZoneGates
