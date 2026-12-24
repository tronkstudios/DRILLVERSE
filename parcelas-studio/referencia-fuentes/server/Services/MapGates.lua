-- Puertas de las zonas, una por temática. Todas comparten medidas: hueco de 22 studs de
-- ancho y BARRIER de alto, con el cartel del nombre colgado por encima del paso.
--   MapGates.build(tema, modelo, cf, nombre)  cf: centro del paso, a ras de suelo y mirando
--   hacia fuera (a quien llega). Devuelve el cartel, o nil si el tema aún no tiene puerta.
local Models = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Models)
local Props = require(script.Parent.MapProps)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, RGB = CFrame.new, CFrame.Angles, Color3.fromRGB
local SOLID = { CanCollide = true }
local SOFT = { CastShadow = false }

local MapGates = {}
MapGates.BARRIER = 13.6 -- altura de la barrera de bloqueo, justo bajo el cartel
MapGates.SIZE = 34      -- hueco que ocupa en el borde de la zona

local T = {}

-- Florecilla de bloques mirando hacia fuera.
local function flower(m, cf, color)
	box(m, 1.5, 0.6, 0.5, cf, color, SOFT)
	box(m, 0.6, 1.5, 0.5, cf, color, SOFT)
	box(m, 0.6, 0.6, 0.8, cf, RGB(232, 196, 104), SOFT)
end

-- Pradera: arco de troncos atados con cuerda, cubierto de enredadera en flor.
function T.meadow(m, cf, name)
	local bark, cut = RGB(112, 82, 56), RGB(204, 174, 128)
	local rope = RGB(206, 186, 142)
	local leaf = { RGB(104, 140, 72), RGB(120, 156, 82), RGB(90, 126, 64) }
	local petals = { RGB(240, 232, 214), RGB(222, 160, 150), RGB(234, 206, 130) }
	for _, s in { -1, 1 } do
		Props.masonry(m, cf * C(s * 13.6, 0, 0), 6, 2.6, 5.6, 2, 2.2)
		box(m, 6.6, 0.5, 6.2, cf * C(s * 13.6, 2.8, 0), light(Props.STONE[3], 0.06), SOLID)
		-- Tres troncos juntos, de alturas distintas.
		for i, t in { { 0, 15, 0.4, 2.8 }, { 1.9, 11.4, -1, 2 }, { -0.8, 9.2, -1.9, 1.8 } } do
			local at = cf * C(s * (13.6 + t[1]), 3, t[3])
			box(m, t[4], t[2], t[4] - 0.5, at * C(0, t[2] / 2, 0), i == 2 and light(bark, 0.07) or bark, SOLID)
			box(m, t[4] - 0.5, t[2] - 0.4, t[4], at * C(0, t[2] / 2, 0), dark(bark, 0.1), SOLID)
			box(m, t[4] - 0.7, 0.3, t[4] - 0.7, at * C(0, t[2] + 0.12, 0), cut)
		end
		for _, y in { 6, 10.6 } do -- ataduras
			box(m, 5.4, 0.45, 4.6, cf * C(s * 14.1, y, -0.5), rope, SOFT)
			box(m, 5.5, 0.4, 4.7, cf * C(s * 14.1, y + 0.6, -0.5), dark(rope, 0.14), SOFT)
		end
		-- El arco se cierra en escalones.
		for i = 0, 3 do
			box(m, 3.6, 2.2, 2.6 - i * 0.1, cf * C(s * (12 - i * 2.5), 16.6 + i * 1.3, 0.3), i % 2 == 0 and bark or light(bark, 0.07), SOLID)
			box(m, 3, 0.5, 2.9, cf * C(s * (12 - i * 2.5), 17.9 + i * 1.3, 0.3), light(bark, 0.16))
		end
		-- Enredadera: sube por el poste, sigue el arco y cuelga.
		for i = 0, 5 do
			box(m, 1.7 + i % 2 * 0.6, 1.5, 1.1, cf * C(s * (15.4 - i % 3 * 0.9), 4 + i * 2, -2.1 - i % 2 * 0.25), leaf[i % 3 + 1])
		end
		for i = 0, 4 do
			local x, y = 13.6 - i * 2.7, 18.9 + math.min(i, 3) * 1.3
			box(m, 3.2, 1.2 + i % 2 * 0.5, 3.6, cf * C(s * x, y, 0.2), leaf[(i + 1) % 3 + 1])
			local drop = 1.4 + i * 5 % 3
			box(m, 0.8, drop, 0.8, cf * C(s * (x + 0.8), y - 1 - drop / 2, -1.6), leaf[i % 3 + 1], SOFT)
			flower(m, cf * C(s * (x - 0.3), y + 0.1, -1.9), petals[i % 3 + 1])
		end
		flower(m, cf * C(s * 15, 8.2, -2.9), petals[1])
		flower(m, cf * C(s * 14, 12.2, -2.9), petals[2])
		-- Matas al pie.
		box(m, 3, 1.4, 2, cf * C(s * 17.4, 0.7, -2.2), leaf[1])
		box(m, 2, 1, 1.6, cf * C(s * 11, 0.5, -3.4), leaf[2])
		flower(m, cf * C(s * 17.2, 1.7, -3.2), petals[3])
	end
	box(m, 9, 2.8, 2.8, cf * C(0, 21.6, 0.3), bark, SOLID) -- tronco de la clave
	box(m, 9.4, 1.8, 1.8, cf * C(0, 21.6, 0.3), cut)
	box(m, 5, 1.2, 3.4, cf * C(0.6, 23.2, 0.2), leaf[2])
	flower(m, cf * C(0, 23.2, -1.7), petals[1])
	return Props.hangingSign(m, cf * C(0, 16, -1.7), 16, 3.2, name)
end

-- Bosque de Setas: dos setas gigantes; sus sombreros se juntan y hacen de arco.
function T.mushroom(m, cf, name)
	local stem, cap, spot = RGB(222, 206, 176), RGB(176, 82, 76), RGB(238, 226, 202)
	local moss = { RGB(92, 128, 78), RGB(78, 112, 72) }
	for i, s in { -1, 1 } do
		local h = i == 1 and 16.4 or 18.6
		local at = cf * C(s * 14, 0, 0)
		box(m, 7.4, 1.6, 6.4, at * C(0, 0.8, 0), dark(stem, 0.2), SOLID)
		box(m, 5.8, 3, 5, at * C(0, 2.2, 0), dark(stem, 0.08), SOLID)
		box(m, 4.4, h, 4, at * C(0, h / 2, 0), stem, SOLID)
		for k = 0, 3 do -- estrías del pie
			box(m, 0.7, h - 5 - k % 2 * 2, 0.5, at * C(-1.6 + k * 1.1, h / 2 + 0.6, -2.1), dark(stem, 0.1 + k % 2 * 0.05), SOFT)
		end
		box(m, 7, 0.7, 6.4, at * C(0, h - 4.4, 0), light(stem, 0.25)) -- anillo
		box(m, 6, 0.7, 5.4, at * C(0, h - 5, 0), dark(stem, 0.06))
		-- Laminillas y sombrero en tres alturas con el borde caído.
		local top = cf * C(s * 11.6, h, 0)
		box(m, 15.4, 0.8, 11.4, top * C(0, 0.2, 0), dark(stem, 0.28), SOLID)
		for k = 0, 6 do
			box(m, 0.6, 0.7, 11, top * C(-6 + k * 2, -0.3, 0), dark(stem, 0.14), SOFT)
		end
		box(m, 18, 2.6, 13.6, top * C(0, 1.6, 0), dark(cap, 0.12), SOLID)
		box(m, 15, 2.2, 11.4, top * C(0, 3.9, 0), cap, SOLID)
		box(m, 10, 1.8, 8, top * C(-s * 0.6, 5.8, 0), light(cap, 0.07), SOLID)
		box(m, 5, 1, 4, top * C(-s * 1, 7.1, 0), light(cap, 0.14), SOLID)
		for _, e in { -1, 1 } do
			box(m, 1.2, 1.4, 10, top * C(e * 8.9, 0, 0), dark(cap, 0.24))
		end
		-- Manchas con relieve, delante y arriba.
		for k, d in { { -5.6, 1.8, 2.6 }, { 0.6, 1.4, 3.2 }, { 5.8, 2, 2.2 } } do
			box(m, d[3], 1.5, 0.7, top * C(d[1], d[2], -6.9), k == 2 and light(spot, 0.2) or spot, SOFT)
		end
		box(m, 2.4, 1.2, 0.7, top * C(-3, 4, -5.8), spot, SOFT)
		box(m, 1.8, 1, 0.7, top * C(3.6, 3.8, -5.8), light(spot, 0.2), SOFT)
		box(m, 2.6, 0.5, 2.2, top * C(3.6, 5.1, -2.4), spot, SOFT)
		-- Setas pequeñas, musgo y farol en el pie.
		for k, d in { { 4.2, -2.6, 2.6 }, { 5.6, 0.6, 1.8 }, { -3.8, -3.2, 1.6 } } do
			local p = at * C(s * d[1], 0, d[2])
			box(m, 0.8, d[3], 0.8, p * C(0, d[3] / 2, 0), stem)
			box(m, 2.4, 0.9, 2.4, p * C(0, d[3] + 0.3, 0), k % 2 == 0 and cap or RGB(206, 150, 88))
			box(m, 1.4, 0.6, 1.4, p * C(0, d[3] + 1, 0), light(k % 2 == 0 and cap or RGB(206, 150, 88), 0.12))
		end
		box(m, 2.6, 2.2, 0.8, at * C(-s * 0.8, 4.4, -2.3), moss[1], SOFT)
		box(m, 1.8, 1.4, 0.9, at * C(s * 1, 6.6, -2.2), moss[2], SOFT)
		box(m, 4, 0.7, 2.2, at * C(0, 1.8, -2.6), moss[2], SOFT)
		box(m, 0.2, 1.8, 0.2, top * C(-s * 5.6, -1.2, -5), Props.IRON, SOFT)
		Props.lantern(m, top * C(-s * 5.6, -4.2, -5), 0.6)
	end
	-- Rama que une los dos pies y sujeta el cartel.
	box(m, 24, 1.3, 1.3, cf * C(0, 15.4, -2.4), Props.BEAM, SOLID)
	for k = 0, 4 do
		local drop = 1 + k * 3 % 4 * 0.5
		box(m, 2 + k % 2, 0.7, 1.7, cf * C(-9.6 + k * 4.8, 16.2, -2.4), moss[k % 2 + 1], SOFT)
		box(m, 0.5, drop, 0.5, cf * C(-10 + k * 5, 14.6 - drop / 2, -2.4), moss[(k + 1) % 2 + 1], SOFT)
	end
	return Props.hangingSign(m, cf * C(0, 12, -2.5), 15, 2.8, name)
end

-- Viga entre dos puntos (para riostras, cuerdas y ramas inclinadas).
local function beam(m, a, b, w, color, props)
	local length = (b - a).Magnitude
	return box(m, w, w, length, CFrame.lookAt((a + b) / 2, b), color, props)
end

-- Cartel colgante pintado: el de madera de Props, con la tabla del color de la zona y un ribete.
local function paintedSign(m, cf, w, h, text, paint, trim)
	local face = Props.hangingSign(m, cf, w, h, text)
	face.Color = paint
	box(m, w - 0.8, 0.25, 0.8, cf * C(0, h / 2 - 0.35, -0.1), trim, SOFT)
	box(m, w - 0.8, 0.25, 0.8, cf * C(0, -h / 2 + 0.35, -0.1), trim, SOFT)
	return face
end

-- Playa de Coral (20-12, más detalle): dos columnas de roca de arrecife con coral que trepa,
-- conchas y estrellas de mar; dintel de madera de barco con salvavidas, ancla y gaviota; cartel azul mar.
function T.coral(m, cf, name)
	local sand, reef = RGB(236, 214, 170), { RGB(214, 196, 168), RGB(200, 180, 150), RGB(226, 208, 180) }
	local pink, orange, purple = RGB(255, 120, 150), RGB(255, 150, 80), RGB(170, 120, 255)
	local wood, rope, sea = RGB(150, 112, 78), RGB(214, 192, 146), RGB(40, 150, 190)
	for i, s in { -1, 1 } do
		local at = cf * C(s * 13.8, 0, 0)
		-- Pie de arena y columna de roca de arrecife: bloques desplazados que se estrechan.
		box(m, 8, 1, 7, at * C(0, 0.5, 0), sand, SOLID)
		box(m, 7, 0.6, 6, at * C(0, 1.2, 0), light(sand, 0.08), SOFT)
		local y = 1.5
		for k = 0, 5 do
			local w = 5.6 - k * 0.35
			local h = 2.4 + (k % 2) * 0.3
			local off = ((k * 7) % 3 - 1) * 0.35
			box(m, w, h, w - 0.6, at * C(off, y + h / 2, (k % 2) * 0.25), reef[k % 3 + 1], SOLID)
			box(m, w + 0.3, 0.35, w - 0.3, at * C(off, y + h - 0.1, (k % 2) * 0.25), light(reef[k % 3 + 1], 0.12), SOFT) -- arista clara
			for h2 = 0, 1 do -- agujeritos de la roca
				box(m, 0.6, 0.6, 0.2, at * C(off + (h2 - 0.5) * w * 0.5, y + h * (0.3 + h2 * 0.35), -(w - 0.6) / 2 - 0.05), dark(reef[2], 0.3), SOFT)
			end
			y += h
		end
		-- Coral que trepa por la cara de delante: tronco y ramas que acaban en yemas.
		local c = if i == 1 then pink else orange
		local stem = at * C(s * -1.6, 0, -3)
		beam(m, (stem * C(0, 1.5, 0)).Position, (stem * C(s * 0.6, 9, 0)).Position, 0.9, c, SOFT)
		for k, b in { { 3.5, 1.8, 2.6 }, { 6, -1.6, 2.2 }, { 8.2, 1.4, 2 } } do
			local from = (stem * C(s * 0.3, b[1], 0)).Position
			local to = (stem * C(s * 0.3 + b[2], b[1] + b[3], -0.2)).Position
			beam(m, from, to, 0.6, light(c, 0.08 * k), SOFT)
			box(m, 0.9, 0.9, 0.9, C(to), light(c, 0.25), SOFT)
		end
		-- Coral abanico morado al pie y conchas.
		local fan = at * C(s * 3.2, 1, -2.6)
		for k = -2, 2 do
			beam(m, (fan).Position, (fan * C(k * 0.9, 3.2 - math.abs(k) * 0.5, 0)).Position, 0.35, purple, SOFT)
		end
		box(m, 2.6, 0.3, 0.3, fan * C(0, 2.2, 0), light(purple, 0.2), SOFT)
		for k, p in { { -1.6, 5.2 }, { 1.4, 8.8 }, { -0.8, 12.2 } } do
			local shell = at * C(p[1], p[2], -2.95)
			box(m, 1.4, 1.1, 0.35, shell, RGB(255, 236, 222), SOFT)
			box(m, 0.9, 0.5, 0.4, shell * C(0, -0.6, 0), RGB(255, 206, 190), SOFT)
			for r = -1, 1 do
				box(m, 0.12, 1, 0.42, shell * C(r * 0.4, 0, 0), RGB(240, 200, 186), SOFT)
			end
		end
		-- Estrella de mar en la columna.
		local star = at * C(s * 1.2, 7.4, -2.95) * A(0, 0, math.rad(15 * s))
		for k = 0, 4 do
			box(m, 0.55, 1.3, 0.3, star * A(0, 0, math.rad(k * 72)) * C(0, 0.6, 0), orange, SOFT)
		end
		box(m, 0.7, 0.7, 0.35, star, light(orange, 0.2), SOFT)
	end
	-- Dintel de madera de barco: dos tablones, cabezas de clavo y cuerda enrollada en las puntas.
	box(m, 34, 2, 3, cf * C(0, 17.9, 0), wood, SOLID)
	box(m, 33, 1.2, 3.4, cf * C(0, 19.4, 0), light(wood, 0.1), SOLID)
	for k = 0, 7 do
		box(m, 3.6, 0.15, 3.1, cf * C(-14 + k * 4, 17.9, 0), dark(wood, 0.2), SOFT) -- juntas
		box(m, 0.3, 0.3, 0.3, cf * C(-14 + k * 4, 18.4, -1.55), RGB(70, 70, 76), SOFT)
	end
	for _, s in { -1, 1 } do
		for k = 0, 2 do
			box(m, 0.5, 2.6 - k * 0.2, 3.6, cf * C(s * (15.4 - k * 0.6), 17.9, 0), rope, SOFT)
		end
	end
	-- Salvavidas a rayas a la derecha.
	local ring = cf * C(9, 15.1, -1.8)
	for k = 0, 7 do
		box(m, 1.6, 0.8, 0.7, ring * A(0, 0, math.rad(k * 45)) * C(0, 1.3, 0), if k % 2 == 0 then RGB(240, 60, 60) else RGB(250, 250, 255), SOFT)
	end
	-- Ancla pequeña encima del dintel, en el centro, y gaviota.
	local anchor = cf * C(0, 21.2, -0.4)
	box(m, 0.6, 2.8, 0.5, anchor * C(0, 0.6, 0), RGB(60, 70, 86))
	box(m, 2.6, 0.5, 0.5, anchor * C(0, -0.6, 0), RGB(60, 70, 86))
	box(m, 1.2, 0.5, 0.5, anchor * C(0, 1.8, 0), RGB(60, 70, 86))
	local gull = cf * C(12, 20.4, 0.2)
	box(m, 1.6, 0.8, 0.8, gull, RGB(250, 250, 255))
	box(m, 0.6, 0.6, 0.6, gull * C(-0.9, 0.5, 0), RGB(250, 250, 255))
	box(m, 0.4, 0.2, 0.2, gull * C(-1.3, 0.4, 0), RGB(255, 180, 40))
	box(m, 0.2, 0.6, 0.2, gull * C(0.2, -0.6, 0), RGB(255, 180, 40))
	return paintedSign(m, cf * C(0, 15.8, -2.2), 16, 3.2, name, sea, RGB(250, 240, 210))
end

-- Cantera Vieja (20-12, más detalle): columnas de sillares de verdad, andamio de madera con
-- riostras en aspa, polea con cuerda y cubo, picos cruzados encima y cartel naranja de obra.
function T.quarry(m, cf, name)
	local cut = { RGB(204, 186, 160), RGB(186, 168, 142), RGB(218, 202, 178) }
	local wood, plank, iron = RGB(150, 104, 62), RGB(186, 134, 82), RGB(70, 72, 80)
	local yellow, black = RGB(255, 196, 40), RGB(44, 44, 50)
	for _, s in { -1, 1 } do
		local at = cf * C(s * 14, 0, 0)
		-- Columna de sillares: filas a soga con la junta hundida y piedra de remate.
		box(m, 7.4, 1, 6.6, at * C(0, 0.5, 0), dark(cut[2], 0.25), SOLID)
		local y = 1
		for row = 0, 4 do
			local h = 3
			box(m, 5.4, h - 0.1, 4.6, at * C(0, y + h / 2, 0), dark(cut[2], 0.45), SOLID)
			for k = 0, 1 do
				local w = if row % 2 == 0 then (if k == 0 then 3.2 else 2.4) else (if k == 0 then 2.4 else 3.2)
				local x = if k == 0 then -2.8 + w / 2 else 2.8 - w / 2
				box(m, w - 0.15, h - 0.2, 5 + (row + k) % 2 * 0.2, at * C(x, y + h / 2, 0), cut[(row * 2 + k) % 3 + 1], SOLID)
			end
			y += h
		end
		box(m, 6.6, 1, 5.8, at * C(0, y + 0.5, 0), cut[3], SOLID)
		box(m, 5.8, 0.4, 5, at * C(0, y + 1.2, 0), light(cut[3], 0.1))
		-- Andamio por fuera: dos pies derechos, tablones y aspas.
		local out = at * C(s * 4.6, 0, -0.4)
		for _, z in { -1.8, 1.8 } do
			box(m, 0.8, 15, 0.8, out * C(0, 7.5, z), wood, SOLID)
			box(m, 1.2, 0.5, 1.2, out * C(0, 0.25, z), iron)
		end
		for k = 0, 2 do
			local h = 3.2 + k * 4.6
			box(m, 1.4, 0.4, 4.8, out * C(0, h, 0), plank, SOLID)
			beam(m, (out * C(0, h + 0.3, -1.8)).Position, (out * C(0, h + 4.3, 1.8)).Position, 0.35, dark(wood, 0.1), SOFT)
			beam(m, (out * C(0, h + 0.3, 1.8)).Position, (out * C(0, h + 4.3, -1.8)).Position, 0.35, dark(wood, 0.1), SOFT)
		end
		-- Farol colgado en la columna.
		box(m, 0.3, 1.6, 0.3, at * C(-s * 1.8, 11.6, -3.2), iron, SOFT)
		Props.lantern(m, at * C(-s * 1.8, 9.1, -3.2), 0.5)
		-- Al pie: caja de dinamita (palos rojos) y un pico apoyado.
		local foot = at * C(s * 1.2, 0, -4.4)
		Props.crate(m, foot, 2.4)
		for k = -1, 1 do
			box(m, 0.45, 1.6, 0.45, foot * C(k * 0.6, 2.9, 0), RGB(214, 52, 40), SOFT)
			box(m, 0.1, 0.5, 0.1, foot * C(k * 0.6, 3.9, 0), RGB(240, 230, 200), SOFT)
		end
	end
	-- Dintel: viga gorda con zapatas, cabeza de clavos y franja de aviso amarilla y negra.
	box(m, 36, 2.4, 3.2, cf * C(0, 18.2, 0), wood, SOLID)
	box(m, 36.6, 0.5, 3.8, cf * C(0, 19.6, 0), light(wood, 0.14))
	box(m, 36.6, 0.5, 3.8, cf * C(0, 16.8, 0), dark(wood, 0.2))
	for k = 0, 5 do
		box(m, 2.6, 0.9, 0.3, cf * C(-12.5 + k * 5, 18.2, -1.7), if k % 2 == 0 then yellow else black, SOFT)
		box(m, 0.35, 0.35, 0.35, cf * C(-15 + k * 6, 19.1, -1.7), iron, SOFT)
	end
	for _, s in { -1, 1 } do -- tornapuntas
		beam(m, (cf * C(s * 11, 12.6, -0.2)).Position, (cf * C(s * 7, 16.9, -0.2)).Position, 0.8, dark(wood, 0.12), SOLID)
	end
	-- Polea con cuerda y cubo con piedras, a la izquierda.
	local pulley = cf * C(-7.5, 16.1, -1.9)
	box(m, 1.8, 1.8, 0.5, pulley, iron)
	box(m, 0.7, 0.7, 0.7, pulley, light(iron, 0.3))
	box(m, 0.15, 4.6, 0.15, pulley * C(0.8, -2.6, 0), RGB(220, 200, 150), SOFT)
	local bucket = pulley * C(0.8, -5.6, 0)
	box(m, 1.8, 1.6, 1.8, bucket, RGB(120, 122, 132))
	box(m, 2, 0.3, 2, bucket * C(0, 0.8, 0), dark(iron, 0.1))
	box(m, 0.8, 0.6, 0.8, bucket * C(-0.3, 1.1, 0.1) * A(0, 0.5, 0), cut[1])
	box(m, 0.6, 0.5, 0.6, bucket * C(0.4, 1.05, -0.2) * A(0, 1.2, 0), cut[3])
	-- Picos cruzados y sillar de clave encima del dintel.
	box(m, 4.6, 2.6, 2.6, cf * C(0, 21.1, 0), cut[3], SOLID)
	box(m, 4.2, 0.4, 2.8, cf * C(0, 22.6, 0), light(cut[3], 0.12))
	for _, s in { -1, 1 } do
		local pick = cf * C(s * 1.4, 24.4, -0.2) * A(0, 0, math.rad(s * -38))
		box(m, 0.35, 4.6, 0.35, pick, RGB(170, 120, 72))
		box(m, 2.8, 0.5, 0.5, pick * C(0, 2.2, 0), RGB(150, 156, 170))
		box(m, 0.6, 0.6, 0.6, pick * C(s * 1.5, 2.1, 0), RGB(190, 196, 210))
	end
	return paintedSign(m, cf * C(0, 15.4, -2), 16, 3.2, name, RGB(232, 120, 40), yellow)
end

function MapGates.build(theme, parent, cf, name)
	if not T[theme] then
		return nil
	end
	local m = Instance.new("Model")
	m.Name = "Puerta"
	local sign = T[theme](m, cf, name)
	sign.Name = "ZoneSign"
	m.Parent = parent
	return sign
end

return MapGates
