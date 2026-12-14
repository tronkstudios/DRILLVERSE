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
