-- Vegetación y formaciones propias de las zonas (setas, palmeras, coral...), con volumen
-- y colores apagados. La vegetación común (robles, pinos, matas) está en MapProps.
local Models = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Models)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local SOLID = { CanCollide = true }
local SOFT = { CastShadow = false }

local Wild = {}
local STEM, SPOT = RGB(222, 206, 176), RGB(238, 226, 202)

local function quarter(rng)
	return A(0, math.rad(rng:NextInteger(0, 3) * 90), 0)
end

------------------------------------------------------------------ SETAS
-- Sombrero de seta de ancho w: laminillas, ala caída, cúpula en capas y manchas.
function Wild.cap(m, cf, w, color)
	local k = w / 18
	box(m, w * 0.84, 0.8 * k, w * 0.84, cf * C(0, 0.2 * k, 0), dark(STEM, 0.28), SOLID)
	for i = -3, 3 do
		box(m, 0.5 * k, 0.7 * k, w * 0.8, cf * C(i * w * 0.12, -0.35 * k, 0), dark(STEM, 0.14), SOFT)
	end
	box(m, w, 2.4 * k, w * 0.78, cf * C(0, 1.7 * k, 0), dark(color, 0.14), SOLID)
	box(m, w * 0.78, 2.3 * k, w, cf * C(0, 1.75 * k, 0), dark(color, 0.12), SOLID)
	box(m, w * 0.8, 2.2 * k, w * 0.8, cf * C(0, 3.9 * k, 0), color, SOLID)
	box(m, w * 0.54, 1.8 * k, w * 0.54, cf * C(0, 5.8 * k, 0), light(color, 0.07), SOLID)
	box(m, w * 0.28, k, w * 0.28, cf * C(0, 7.1 * k, 0), light(color, 0.14), SOLID)
	for i = 0, 3 do
		local side = cf * A(0, math.rad(i * 90), 0)
		box(m, w * 0.5, 1.2 * k, 1.1 * k, side * C(0, 0.1 * k, -w / 2 + 0.2 * k), dark(color, 0.26))
		box(m, 2.8 * k, 1.5 * k, 0.6 * k, side * C((i % 2 - 0.5) * 6 * k, 1.8 * k, -w / 2), light(SPOT, i % 2 * 0.15), SOFT)
		box(m, 2 * k, 1.1 * k, 0.6 * k, side * C((0.5 - i % 2) * 5 * k, 4 * k, -w * 0.4), SPOT, SOFT)
		box(m, 2 * k, 0.4 * k, 1.8 * k, side * C(2.2 * k, 5.1 * k, -w * 0.33), light(SPOT, 0.12), SOFT)
	end
end

-- Seta gigante de altura h; k = grosor. Con anillo, estrías, musgo y setas al pie.
function Wild.mushroom(m, pos, h, k, color)
	local cf = C(pos)
	box(m, 7 * k, 1.4 * k, 7 * k, cf * C(0, 0.7 * k, 0), dark(STEM, 0.2), SOLID)
	box(m, 5.6 * k, 3 * k, 5.6 * k, cf * C(0, 2 * k, 0), dark(STEM, 0.08), SOLID)
	box(m, 4.2 * k, h, 4.2 * k, cf * C(0, h / 2, 0), STEM, SOLID)
	for i = 0, 3 do
		local side = cf * A(0, math.rad(i * 90), 0)
		for e = -1, 1 do
			local long = h - (6 + (e + i) % 3 * 1.6) * k
			box(m, 0.6 * k, long, 0.5, side * C(e * 1.2 * k, h / 2, -2.15 * k), dark(STEM, 0.08 + (e + i) % 2 * 0.05), SOFT)
		end
	end
	box(m, 6.8 * k, 0.7 * k, 6.8 * k, cf * C(0, h * 0.72, 0), light(STEM, 0.25))
	box(m, 5.8 * k, 0.7 * k, 5.8 * k, cf * C(0, h * 0.72 - 0.6 * k, 0), dark(STEM, 0.06))
	box(m, 2.6 * k, 2.4 * k, 0.8, cf * C(-0.5 * k, 4.4 * k, -2.4 * k), RGB(92, 128, 78), SOFT)
	box(m, 0.8, 1.8 * k, 2.2 * k, cf * C(2.4 * k, 5.8 * k, 0.4 * k), RGB(78, 112, 72), SOFT)
	Wild.cap(m, cf * C(0, h, 0), 19 * k, color)
	Wild.toadstool(m, cf * C(4.8 * k, 0, -2.4 * k), 3 * k, color)
	Wild.toadstool(m, cf * C(-4.6 * k, 0, 2.8 * k), 2.2 * k, RGB(206, 150, 88))
	Wild.toadstool(m, cf * C(-3.4 * k, 0, -4.4 * k), 1.6 * k, color)
end

-- Seta pequeña de altura h.
function Wild.toadstool(m, cf, h, color)
	box(m, h * 0.3, h, h * 0.3, cf * C(0, h / 2, 0), STEM)
	box(m, h, h * 0.16, h, cf * C(0, h * 0.94, 0), dark(STEM, 0.2), SOFT)
	box(m, h * 1.15, h * 0.34, h * 1.15, cf * C(0, h * 1.16, 0), color)
	box(m, h * 0.7, h * 0.24, h * 0.7, cf * C(0, h * 1.42, 0), light(color, 0.12))
	box(m, h * 0.3, h * 0.1, h * 0.26, cf * C(h * 0.3, h * 1.36, -h * 0.3), SPOT, SOFT)
end

-- Corro de setas sobre una mancha de musgo.
function Wild.ring(m, pos, rng, color)
	local cf = C(pos) * quarter(rng)
	box(m, 5, 0.3, 4, cf * C(0, 0.15, 0), RGB(92, 128, 78), SOFT)
	box(m, 3.4, 0.4, 5.2, cf * C(0.4, 0.15, 0.2), RGB(86, 120, 74), SOFT)
	for i, p in { { -1.6, -1 }, { 1.4, -1.4 }, { 1.8, 1.2 }, { -0.6, 1.8 } } do
		Wild.toadstool(m, cf * C(p[1], 0.2, p[2]), rng:NextNumber(1.2, 3), i == 2 and RGB(206, 150, 88) or color)
	end
end

------------------------------------------------------------------ COSTA
-- Palmera de tronco curvado (hacia face grados) con hojas que caen y cocos.
function Wild.palm(m, pos, rng, k, face)
	local cf = C(pos) * A(0, math.rad(face or rng:NextInteger(0, 3) * 90), 0)
	local bark, leaf = RGB(150, 118, 84), RGB(112, 146, 84)
	box(m, 3.4 * k, 1 * k, 3.4 * k, cf * C(0, 0.5 * k, 0), dark(bark, 0.16), SOLID)
	local x, y = 0, 0
	for i = 0, 6 do -- tramos con anillo, cada vez más tumbados
		local w = (2 - i * 0.12) * k
		box(m, w, 2.5 * k, w, cf * C(x, y + 1.2 * k, 0), i % 2 == 0 and bark or light(bark, 0.06), SOLID)
		box(m, w + 0.4 * k, 0.4 * k, w + 0.4 * k, cf * C(x, y + 2.3 * k, 0), dark(bark, 0.14))
		y += 2.3 * k
		x += i * 0.16 * k
	end
	local top = cf * C(x, y + 0.4 * k, 0)
	box(m, 2.4 * k, 1.4 * k, 2.4 * k, top, dark(leaf, 0.2))
	for i = 0, 7 do
		local long = i % 2 == 0
		local side = top * A(0, math.rad(i * 45), 0)
		local tone = long and leaf or dark(leaf, 0.1)
		local up = long and 0.6 or 1.2
		for _, f in {
			box(m, 1.5 * k, 0.5 * k, 3.4 * k, side * C(0, up * k, -2.2 * k), tone),
			box(m, 2.2 * k, 0.5 * k, 3 * k, side * C(0, (up - 0.35) * k, -4.8 * k), light(tone, 0.06)),
			box(m, 1.6 * k, 0.5 * k, 2.4 * k, side * C(0, (up - 0.8) * k, -7 * k), tone), -- pegada al tramo anterior
			box(m, 0.8 * k, 1.1 * k, 1 * k, side * C(0, (up - 1.6) * k, -8.2 * k), dark(tone, 0.08)),
			box(m, 0.3 * k, 0.3 * k, 6 * k, side * C(0, (up + 0.3) * k, -3.6 * k), light(leaf, 0.2), SOFT),
		} do -- las hojas se mecen alrededor de la copa (PlantSway, en el cliente)
			f:SetAttribute("Pivot", top.Position)
			f:SetAttribute("Sway", 2.4)
			f:AddTag("Sway")
		end
	end
	for i = 0, 2 do
		box(m, 1.1 * k, 1.1 * k, 1.1 * k, top * A(0, math.rad(i * 120), 0) * C(0, -1 * k, -1.1 * k), RGB(112, 80, 56))
	end
end

-- Coral en abanico: ramas escalonadas sobre una piedra.
function Wild.coral(m, pos, color, k, rng)
	local cf = C(pos) * quarter(rng)
	local stone = RGB(168, 156, 138)
	box(m, 4.6 * k, 1 * k, 3.6 * k, cf * C(0, 0.4 * k, 0), stone, SOLID)
	box(m, 3 * k, 0.7 * k, 4.4 * k, cf * C(0.3 * k, 0.3 * k, 0), dark(stone, 0.1), SOLID)
	for i, b in { { 0, 0, 5.4 }, { -1.5, 0.5, 3.6 }, { 1.5, -0.5, 4.2 }, { 0.5, 1.3, 2.6 } } do
		local at = cf * C(b[1] * k, 0.8 * k, b[2] * k)
		local tone = i % 2 == 0 and light(color, 0.1) or color
		local h = b[3] * k
		box(m, 0.9 * k, h, 0.9 * k, at * C(0, h / 2, 0), tone)
		for _, s in { -1, 1 } do -- ramitas
			local y = h * (s > 0 and 0.45 or 0.65)
			box(m, 1.2 * k, 0.6 * k, 0.6 * k, at * C(s * 0.9 * k, y, 0), tone)
			box(m, 0.6 * k, 1.3 * k, 0.6 * k, at * C(s * 1.4 * k, y + 0.8 * k, 0), light(tone, 0.1))
			box(m, 0.8 * k, 0.3 * k, 0.8 * k, at * C(s * 1.4 * k, y + 1.5 * k, 0), light(color, 0.35), SOFT)
		end
		box(m, 1.2 * k, 0.4 * k, 1.2 * k, at * C(0, h + 0.1 * k, 0), light(color, 0.35), SOFT)
	end
end

-- Mata de hierba de duna.
function Wild.dune(m, pos, rng)
	local straw = RGB(176, 170, 112)
	box(m, 3.4, 0.5, 2.8, C(pos + V(0, 0.2, 0)), RGB(216, 195, 151), SOFT)
	for i = 0, 5 do
		local h = rng:NextNumber(1.4, 3)
		box(m, 0.35, h, 0.35, C(pos + V(rng:NextNumber(-1.2, 1.2), h / 2 + 0.3, rng:NextNumber(-1, 1))), i % 2 == 0 and straw or light(straw, 0.12), SOFT)
	end
end

return Wild
