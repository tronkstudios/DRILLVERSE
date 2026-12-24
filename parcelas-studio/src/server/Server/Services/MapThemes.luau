-- Decorado de cada zona. Cada tema recibe o = { m = modelo, c = centro, f = lado de la
-- puerta, P(x, y, z) = punto (+X hacia la puerta), rng, edge(tamaño) = hueco libre en el
-- borde, reserve(x, z, tamaño) }. El centro (40 studs a cada lado) es para las rocas.
-- Puede devolver una lista de sitios para las rocas si la zona no es un cuadrado.
local Models = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Models)
local Props = require(script.Parent.MapProps)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local NEON = { Material = Enum.Material.Neon, CastShadow = false }
local SOLID = { CanCollide = true }
local SOFT_SOLID = { CanCollide = true, CastShadow = false }
local WHITE = RGB(250, 250, 255)
local WOOD = RGB(170, 112, 66)

local MapThemes = {}
local T = {}

------------------------------------------------------------------ PIEZAS
local function scatter(o, n, size, make)
	for i = 1, n do
		local p = o.edge(size)
		if p then
			make(p, i)
		end
	end
end

-- Torre de bloques cada vez más estrechos.
local function tower(m, p, w, h, steps, shrink, a, b)
	for i = 0, steps - 1 do
		local s = w - i * shrink
		box(m, s, h, s, C(p + V(0, h * (i + 0.5), 0)), i % 2 == 0 and a or b, SOLID)
	end
	return p + V(0, h * steps, 0)
end

-- Cofre escondido de una zona, sobre el punto at.
function MapThemes.chest(m, at, id)
	local cf = C(at)
	local gold = RGB(255, 206, 50)
	local body = box(m, 4.4, 2.2, 3, cf * C(0, 1.1, 0), RGB(150, 84, 44), { Name = "Chest", CanCollide = true })
	box(m, 4.8, 1.4, 3.4, cf * C(0, 2.9, 0), RGB(176, 102, 54), SOLID)
	for _, s in { -1.5, 1.5 } do
		box(m, 0.6, 3.8, 3.8, cf * C(s, 1.9, 0), gold)
	end
	box(m, 1, 1.2, 4.2, cf * C(0, 2.2, 0), gold)
	body:SetAttribute("Chest", id)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Abrir"
	prompt.ObjectText = "Cofre escondido"
	prompt.HoldDuration = 0.6
	prompt.MaxActivationDistance = 9
	prompt.RequiresLineOfSight = false
	prompt.Parent = body
end

-- En las zonas que aún no tienen el estilo natural no hay cofre: quedaban a la vista y
-- sobraban. Cada zona recupera el suyo, escondido, al pasarla a MapNatural.


local function giantMushroom(m, p, color, h)
	local stem = RGB(250, 238, 214)
	box(m, 6, 1.6, 6, C(p + V(0, 0.8, 0)), dark(stem, 0.18), SOLID)
	box(m, 4, h, 4, C(p + V(0, h / 2, 0)), stem, SOLID)
	box(m, 12, 1, 12, C(p + V(0, h + 0.2, 0)), dark(stem, 0.1), SOLID)
	box(m, 18, 3.4, 18, C(p + V(0, h + 2.4, 0)), color, SOLID)
	box(m, 13, 3, 13, C(p + V(0, h + 5.6, 0)), light(color, 0.08), SOLID)
	box(m, 7, 2, 7, C(p + V(0, h + 8, 0)), light(color, 0.16), SOLID)
	for i, d in { V(9, 0, 2), V(-9, 0, -4), V(3, 0, 9), V(-4, 0, -9) } do -- lunares
		local thin = math.abs(d.X) == 9
		box(m, thin and 0.8 or 3.4, 2, thin and 3.4 or 0.8, C(p + d + V(0, h + 2.4 + i % 2 * 0.3, 0)), WHITE)
	end
end

local function palm(m, p)
	local bark, leaf = RGB(190, 140, 88), RGB(70, 190, 96)
	for i = 0, 4 do
		box(m, 1.8 - i * 0.1, 2.6, 1.8 - i * 0.1, C(p + V(i * 0.5, 1.3 + i * 2.6, 0)), i % 2 == 0 and bark or dark(bark, 0.12), SOLID)
	end
	local top = p + V(2.4, 13.4, 0)
	box(m, 2.4, 1.2, 2.4, C(top), leaf)
	for _, d in { V(1, 0, 0), V(-1, 0, 0), V(0, 0, 1), V(0, 0, -1) } do
		local long = V(math.abs(d.X), 0, math.abs(d.Z))
		box(m, 1.8 + long.X * 3.4, 0.7, 1.8 + long.Z * 3.4, C(top + d * 3.4 + V(0, 0.2, 0)), light(leaf, 0.1))
		box(m, 1.6 + long.X * 1.6, 0.7, 1.6 + long.Z * 1.6, C(top + d * 6.6 + V(0, -0.7, 0)), dark(leaf, 0.1))
	end
	for _, x in { -0.8, 0.8 } do
		box(m, 1.1, 1.1, 1.1, C(top + V(x, -1.1, 0.7)), RGB(120, 76, 44))
	end
end

local function coral(m, p, color, scale)
	local k = scale or 1
	box(m, 3.4 * k, 0.8, 3.4 * k, C(p + V(0, 0.4, 0)), dark(color, 0.45))
	for i, b in { { 0, 5, 0 }, { 1.4, 3.4, 0.6 }, { -1.3, 3, -0.7 }, { 0.4, 2.2, -1.5 } } do
		box(m, k, b[2] * k, k, C(p + V(b[1] * k, b[2] * k / 2 + 0.6, b[3] * k)), i % 2 == 0 and light(color, 0.2) or color)
		box(m, 1.5 * k, 0.9 * k, 1.5 * k, C(p + V(b[1] * k, b[2] * k + 0.9, b[3] * k)), light(color, 0.4))
	end
end

local function column(m, p, h, whole)
	local stone = RGB(236, 206, 146)
	box(m, 5, 1.2, 5, C(p + V(0, 0.6, 0)), dark(stone, 0.2), SOLID)
	for i = 0, math.floor(h / 4) - 1 do
		box(m, i % 2 == 0 and 3.2 or 3, 4, i % 2 == 0 and 3.2 or 3, C(p + V(0, 3.2 + i * 4, 0)), i % 2 == 0 and stone or dark(stone, 0.08), SOLID)
	end
	if whole then
		box(m, 5, 1.4, 5, C(p + V(0, math.floor(h / 4) * 4 + 1.9, 0)), light(stone, 0.2), SOLID)
	end
end

local function spike(m, p, h, color) -- pico de hielo o de roca, escalonado
	tower(m, p, 4, h / 3, 3, 1.2, color, light(color, 0.3))
end

local function rail(m, cf, length)
	for _, x in { -1.6, 1.6 } do
		box(m, 0.5, 0.5, length, cf * C(x, 0.6, 0), RGB(176, 182, 202), { CastShadow = false })
	end
	for i = 0, math.floor(length / 4) - 1 do
		box(m, 5, 0.4, 1.2, cf * C(0, 0.2, -length / 2 + 2 + i * 4), RGB(116, 76, 46), { CastShadow = false })
	end
end

------------------------------------------------------------------ REGIÓN 1
function T.meadow(o)
	local m, P = o.m, o.P
	local leaf = { RGB(86, 196, 88), RGB(140, 206, 70), RGB(255, 170, 190) }
	o.reserve(-54, -54, 24) Models.windmill(m, P(-54, 0, -54))
	o.reserve(-54, 52, 26) Models.pool(m, P(-54, 0, 52), 18, RGB(70, 190, 255), RGB(190, 195, 205))
	for i = 0, 2 do -- nenúfares
		box(m, 2.4, 0.3, 2.4, C(P(-58 + i * 4, 0.7, 48 + i % 2 * 7)), RGB(70, 180, 80))
	end
	o.reserve(50, -54, 24) -- pajar
	local barn = C(P(50, 0, -56))
	box(m, 18, 10, 12, barn * C(0, 5, 0), RGB(214, 70, 60), SOLID)
	box(m, 18.6, 1.2, 12.6, barn * C(0, 0.6, 0), WHITE)
	for i = 0, 3 do
		box(m, 20 - i * 4, 2, 14, barn * C(0, 11 + i * 2, 0), i % 2 == 0 and RGB(120, 70, 50) or RGB(140, 84, 60), SOLID)
	end
	box(m, 6, 7, 0.8, barn * C(0, 3.5, 6.2), WHITE)
	box(m, 4.8, 6, 1, barn * C(0, 3.2, 6.4), RGB(150, 46, 42))
	for i = 0, 2 do
		box(m, 5, 4, 4, C(P(36 + i % 2 * 5, 2 + (i == 1 and 0 or i * 2), -58)), RGB(240, 200, 90), SOLID)
	end
	scatter(o, 7, 9, function(p, i) Models.tree(m, p, leaf[i % 3 + 1], o.rng) end)
	scatter(o, 8, 5, function(p) Models.bush(m, p, leaf[1]) end)
	scatter(o, 18, 3, function(p) Models.flower(m, p, o.rng) end)
end

function T.mushroom(o)
	local m, P = o.m, o.P
	local red, violet, orange = RGB(235, 70, 80), RGB(160, 100, 235), RGB(255, 160, 60)
	o.reserve(-54, -54, 24) giantMushroom(m, P(-54, 0, -54), red, 20)
	o.reserve(-54, 54, 24) giantMushroom(m, P(-54, 0, 54), violet, 15)
	o.reserve(50, -54, 22) -- casa seta
	local at = P(50, 0, -54)
	box(m, 11, 8, 11, C(at + V(0, 4, 0)), RGB(250, 238, 214), SOLID)
	box(m, 18, 3.4, 18, C(at + V(0, 9.6, 0)), orange, SOLID)
	box(m, 12, 3, 12, C(at + V(0, 12.8, 0)), light(orange, 0.12), SOLID)
	box(m, 3.4, 5.4, 0.8, C(at + V(0, 2.7, 5.6)), RGB(120, 76, 45))
	for _, x in { -3.8, 3.8 } do
		box(m, 2, 2, 0.8, C(at + V(x, 5, 5.6)), RGB(255, 230, 130), NEON)
		box(m, 2.6, 1.6, 0.8, C(at + V(x * 1.4, 9.8, 9)), WHITE)
	end
	scatter(o, 9, 6, function(p, i) Models.mushroom(m, p, ({ red, violet, orange })[i % 3 + 1]) end)
	scatter(o, 6, 9, function(p) Models.tree(m, p, RGB(60, 170, 120), o.rng) end)
	scatter(o, 10, 3, function(p) -- hongos luminosos
		box(m, 0.7, 2, 0.7, C(p + V(0, 1, 0)), RGB(220, 240, 255))
		box(m, 2, 0.9, 2, C(p + V(0, 2.3, 0)), RGB(110, 240, 255), NEON)
	end)
	scatter(o, 7, 4, function(p) Models.bush(m, p, RGB(56, 160, 104)) end)
end

function T.coral(o)
	local m, P = o.m, o.P
	o.reserve(-54, -50, 28) -- barco varado
	local ship = C(P(-54, 0, -52))
	box(m, 12, 3, 22, ship * C(0, 1.5, 0), RGB(132, 84, 50), SOLID)
	box(m, 15, 3, 25, ship * C(0, 4.5, 0), RGB(156, 102, 60), SOLID)
	box(m, 15.8, 1, 25.8, ship * C(0, 6.4, 0), RGB(240, 200, 96), SOLID)
	box(m, 13, 5, 6, ship * C(0, 9.4, -8), RGB(176, 118, 70), SOLID)
	box(m, 1.6, 22, 1.6, ship * C(0, 17, 2), RGB(116, 74, 44), SOLID)
	box(m, 13, 9, 0.8, ship * C(0, 20, 3.2), WHITE)
	box(m, 13.4, 2, 1.2, ship * C(0, 20, 3.2), RGB(235, 80, 90))
	o.reserve(-54, 54, 22) -- faro
	local top = tower(m, P(-54, 0, 54), 11, 5, 6, 0.9, WHITE, RGB(235, 80, 90))
	box(m, 9, 1, 9, C(top + V(0, 0.5, 0)), RGB(60, 70, 100), SOLID)
	box(m, 4.4, 4, 4.4, C(top + V(0, 3, 0)), RGB(255, 236, 140), NEON)
	box(m, 7, 1.6, 7, C(top + V(0, 5.8, 0)), RGB(235, 80, 90))
	o.reserve(50, -52, 24) Models.pool(m, P(50, 0, -54), 16, RGB(60, 220, 226), RGB(255, 236, 190))
	coral(m, P(47, 0.2, -56), RGB(255, 110, 150))
	scatter(o, 8, 9, function(p) palm(m, p) end)
	scatter(o, 12, 4, function(p, i) coral(m, p, ({ RGB(255, 110, 150), RGB(255, 170, 70), RGB(150, 110, 255) })[i % 3 + 1]) end)
	scatter(o, 8, 3, function(p, i) -- estrellas y conchas
		box(m, 2.4, 0.5, 0.8, C(p + V(0, 0.25, 0)), i % 2 == 0 and RGB(255, 140, 90) or WHITE)
		box(m, 0.8, 0.6, 2.4, C(p + V(0, 0.3, 0)), i % 2 == 0 and RGB(255, 140, 90) or WHITE)
	end)
	scatter(o, 2, 7, function(p, i) -- sombrillas
		box(m, 0.6, 8, 0.6, C(p + V(0, 4, 0)), WHITE, SOLID)
		box(m, 8, 0.8, 8, C(p + V(0, 8, 0)), i == 1 and RGB(255, 90, 100) or RGB(60, 170, 240))
		box(m, 4.6, 0.9, 4.6, C(p + V(0, 8.8, 0)), WHITE)
	end)
end

-- Cantera Vieja (20-12, más detalle): Josemi veía las casas «como 4 cuadrados mal puestos».
-- La caseta, el graderío y los bloques cortados son ahora piezas con capas, juntas y remates,
-- al nivel del taladro. Se pueden construir solas (MapThemes.caseta, .graderio, .sillares) para
-- rehacer las que ya están guardadas en el mapa (DetalleHorno).
local CUT = { RGB(204, 186, 160), RGB(186, 168, 142), RGB(218, 202, 178), RGB(196, 176, 150) }
local function cutTone(i, j)
	return CUT[(i * 5 + j * 3 + i * j) % #CUT + 1]
end

-- Sillar cortado: bloque con junta oscura debajo, arista clara arriba y marcas de cuña.
local function ashlar(m, cf, w, h, d, i)
	local color = cutTone(i, 1)
	box(m, w, h - 0.12, d, cf * C(0, h / 2, 0), color, SOLID)
	box(m, w + 0.12, 0.22, d + 0.12, cf * C(0, h - 0.11, 0), light(color, 0.14))
	box(m, w - 0.3, 0.2, d - 0.3, cf * C(0, 0.1, 0), dark(color, 0.35), { CastShadow = false })
	for k = 0, 2 do -- marcas de las cuñas en la cara de delante
		box(m, 0.22, h * 0.32, 0.12, cf * C(-w / 3 + k * w / 3, h * 0.72, -d / 2 - 0.03), dark(color, 0.22), { CastShadow = false })
	end
end

-- Caseta de obra: zócalo de bloques, paredes de chapa ondulada, ventanas con marco y reja,
-- puerta con escalones, tejado a un agua con vuelo, aire acondicionado y cartel. cf en el suelo,
-- con la puerta hacia -Z.
function MapThemes.caseta(m, cf)
	local blue, blue2, white = RGB(70, 150, 220), RGB(58, 132, 200), RGB(240, 242, 248)
	local steel, glass = RGB(84, 90, 116), RGB(170, 226, 255)
	local w, d, h = 16, 10, 8
	-- Zócalo de bloques de hormigón.
	for x = 0, 3 do
		for z = 0, 1 do
			box(m, 3.4, 1.2, 4.4, cf * C(-6 + x * 4, 0.6, -2.4 + z * 4.8), RGB(150, 150, 156), SOLID)
		end
	end
	box(m, w + 0.6, 0.6, d + 0.6, cf * C(0, 1.5, 0), steel, SOLID) -- bastidor
	-- Paredes de chapa: listones verticales de dos tonos (la onda de la chapa).
	local y0 = 1.8
	box(m, w - 0.4, h, d - 0.4, cf * C(0, y0 + h / 2, 0), blue2, SOLID)
	for k = 0, 15 do -- frente y trasera
		local x = -w / 2 + 0.5 + k * (w - 1) / 15
		for _, z in { -d / 2, d / 2 } do
			box(m, 0.5, h, 0.3, cf * C(x, y0 + h / 2, z), if k % 2 == 0 then blue else blue2, SOFT_SOLID)
		end
	end
	for k = 0, 9 do -- laterales
		local z = -d / 2 + 0.5 + k * (d - 1) / 9
		for _, x in { -w / 2, w / 2 } do
			box(m, 0.3, h, 0.5, cf * C(x, y0 + h / 2, z), if k % 2 == 0 then blue else blue2, SOFT_SOLID)
		end
	end
	for _, x in { -1, 1 } do -- esquineros blancos
		for _, z in { -1, 1 } do
			box(m, 0.7, h + 0.2, 0.7, cf * C(x * w / 2, y0 + h / 2, z * d / 2), white, SOLID)
		end
	end
	box(m, w + 0.4, 0.4, d + 0.4, cf * C(0, y0 + 0.2, 0), white)
	-- Tejado a un agua, con vuelo, canalón y remate.
	local roofCf = cf * C(0, y0 + h + 0.6, -0.4) * A(math.rad(-6), 0, 0)
	box(m, w + 2.4, 0.7, d + 3, roofCf, white, SOLID)
	box(m, w + 2.6, 0.3, d + 3.2, roofCf * C(0, 0.45, 0), RGB(200, 204, 214))
	for k = 0, 7 do
		box(m, 0.3, 0.25, d + 3, roofCf * C(-w / 2 + 0.6 + k * (w + 1) / 7, 0.65, 0), RGB(214, 218, 228), { CastShadow = false })
	end
	box(m, w + 2.6, 0.6, 0.6, roofCf * C(0, -0.1, -d / 2 - 1.6), steel) -- canalón
	box(m, 0.5, h + 0.4, 0.5, cf * C(w / 2 + 0.9, y0 + h / 2, -d / 2 - 1.1), steel) -- bajante
	-- Puerta con marco, ventanita, tirador, y escalones de rejilla.
	local door = cf * C(-4, y0, -d / 2 - 0.2)
	box(m, 3.6, 6.6, 0.3, door * C(0, 3.3, 0), white)
	box(m, 3, 6.2, 0.35, door * C(0, 3.1, -0.05), RGB(230, 236, 244))
	box(m, 1.6, 1.4, 0.4, door * C(0, 4.8, -0.08), glass)
	box(m, 0.3, 0.8, 0.45, door * C(1.1, 3, -0.15), steel)
	for k = 0, 2 do
		box(m, 4, 0.35, 1.2, cf * C(-4, 1.6 - k * 0.55, -d / 2 - 0.9 - k * 1.1), steel, SOLID)
		box(m, 3.6, 0.1, 1, cf * C(-4, 1.8 - k * 0.55, -d / 2 - 0.9 - k * 1.1), light(steel, 0.25), { CastShadow = false })
	end
	for _, s in { -1, 1 } do -- barandilla
		box(m, 0.25, 3, 0.25, cf * C(-4 + s * 2, 2.6, -d / 2 - 3), steel)
		box(m, 0.25, 0.25, 3, cf * C(-4 + s * 2, 4, -d / 2 - 1.6), steel)
	end
	-- Ventanas con marco, cristal, travesaño, reja y alféizar.
	local function window(at)
		box(m, 4.6, 3.4, 0.3, at, white)
		box(m, 4, 2.8, 0.35, at * C(0, 0, -0.04), glass, { Material = Enum.Material.Glass, Transparency = 0.2 })
		box(m, 0.2, 2.8, 0.45, at * C(0, 0, -0.1), white)
		for k = -1, 1 do
			box(m, 0.15, 3, 0.15, at * C(k * 1.2, 0, -0.35), steel, { CastShadow = false })
		end
		box(m, 5, 0.35, 0.8, at * C(0, -1.85, -0.25), white)
	end
	window(cf * C(3.6, y0 + 4.6, -d / 2 - 0.2))
	window(cf * C(w / 2 + 0.2, y0 + 4.6, 0) * A(0, math.rad(-90), 0))
	-- Aire acondicionado en la pared de fuera, con rejilla.
	local ac = cf * C(-w / 2 - 0.9, y0 + 5.6, 1.5)
	box(m, 1.4, 2.2, 3.2, ac, RGB(226, 228, 234))
	for k = 0, 3 do
		box(m, 0.15, 0.2, 2.6, ac * C(-0.72, -0.7 + k * 0.45, 0), RGB(150, 156, 170), { CastShadow = false })
	end
	-- Cartel de obra encima de la puerta y luz.
	local sign = box(m, 7, 1.6, 0.3, cf * C(2, y0 + h - 0.6, -d / 2 - 0.4), RGB(255, 196, 40), { Name = "Sign" })
	Models.writeOn(sign, "OFICINA DE OBRA", RGB(40, 40, 46))
	box(m, 7.4, 2, 0.2, cf * C(2, y0 + h - 0.6, -d / 2 - 0.25), RGB(44, 44, 50))
	box(m, 0.5, 0.5, 0.6, cf * C(-4, y0 + 7.2, -d / 2 - 0.4), steel)
	box(m, 0.8, 0.5, 0.8, cf * C(-4, y0 + 6.8, -d / 2 - 0.7), RGB(255, 226, 150), NEON)
	-- Al lado: tablones apilados y cascos en un banco.
	for k = 0, 3 do
		box(m, 7, 0.5, 1.1, cf * C(w / 2 + 3.6, 0.25 + k * 0.55, -d / 2 + 1 + (k % 2) * 0.15), Props.WOOD[k % 3 + 1], SOLID)
	end
	box(m, 4, 0.4, 1.4, cf * C(5.5, 1.2, -d / 2 - 2.4), Props.WOOD[2], SOLID)
	for _, x in { -1, 1 } do
		box(m, 0.4, 1, 1.2, cf * C(5.5 + x * 1.6, 0.5, -d / 2 - 2.4), steel)
	end
	for k, color in { RGB(255, 196, 40), RGB(255, 120, 40) } do
		local hat = cf * C(4.6 + k * 1.4, 1.7, -d / 2 - 2.4)
		box(m, 1, 0.5, 1, hat, color)
		box(m, 1.3, 0.15, 1.4, hat * C(0, -0.25, -0.05), color)
	end
end

-- Graderío de piedra de la cantera: cuatro gradas de sillares con la junta hundida, bloques
-- sueltos en el borde, una escalera de mano y un pico clavado. cf en el suelo, cara a -Z.
function MapThemes.graderio(m, cf)
	for i = 0, 3 do
		local w = 24 - i * 5
		local at = cf * C(-i * 1.5, i * 4, i * 1.5)
		box(m, w - 0.6, 4, w - 0.6, at * C(0, 2, 0), dark(CUT[2], 0.3), SOLID) -- núcleo
		-- Frente y lado de cada grada en dos hiladas de sillares, a soga.
		for row = 0, 1 do
			local n = math.max(2, math.round(w / 4))
			local each = w / n
			for k = 0, n - 1 do
				local shift = if row == 1 then each / 2 else 0
				local a = math.max(-w / 2, -w / 2 + each * k - shift)
				local b = math.min(w / 2, a + each)
				if k == n - 1 and row == 1 then
					b = w / 2
				end
				local tone = cutTone(k + i, row)
				box(m, b - a - 0.14, 1.86, 0.6, at * C((a + b) / 2, 1 + row * 2, -w / 2 + 0.25), tone, SOLID)
				box(m, 0.6, 1.86, b - a - 0.14, at * C(w / 2 - 0.25, 1 + row * 2, (a + b) / 2), cutTone(k + i + 2, row), SOLID)
			end
		end
		box(m, w, 0.3, w, at * C(0, 4.05, 0), light(CUT[3], 0.06)) -- pisada
		box(m, w + 0.2, 0.25, 0.5, at * C(0, 4.05, -w / 2 + 0.1), light(CUT[3], 0.18))
	end
	-- Bloques sueltos y herramientas en las gradas.
	ashlar(m, cf * C(9.9, 4.15, 0) * A(0, 0.2, 0), 3.2, 2.4, 2.6, 1)
	ashlar(m, cf * C(6, 8.15, 2) * A(0, -0.25, 0), 3, 2, 2.4, 2)
	ashlar(m, cf * C(-3, 12.15, -2.1) * A(0, 0.4, 0), 2.6, 1.8, 2.2, 3)
	local pick = cf * C(5.6, 8.1, -6) * A(0, 0, math.rad(-20))
	box(m, 0.35, 4, 0.35, pick * C(0, 2, 0), RGB(170, 120, 72))
	box(m, 2.6, 0.45, 0.45, pick * C(0, 3.9, 0), RGB(150, 156, 170))
	-- Escalera de mano apoyada en la primera grada.
	local ladder = cf * C(-8, 0, -14.1) * A(math.rad(18), 0, 0)
	for _, x in { -0.9, 0.9 } do
		box(m, 0.3, 6, 0.3, ladder * C(x, 3, 0), Props.WOOD[1])
	end
	for k = 0, 4 do
		box(m, 1.8, 0.25, 0.25, ladder * C(0, 0.8 + k * 1.1, 0), Props.WOOD[3])
	end
end

-- Montón de sillares cortados sobre un palé, atados con fleje. p = suelo; big = con otro encima.
function MapThemes.sillares(m, p, i)
	local cf = C(p) * A(0, math.rad((i or 0) * 37 % 90), 0)
	for k = 0, 2 do -- palé
		box(m, 6, 0.35, 1, cf * C(0, 0.55, -2 + k * 2), Props.WOOD[k % 3 + 1], SOLID)
	end
	for _, x in { -2.4, 0, 2.4 } do
		box(m, 0.9, 0.4, 5.2, cf * C(x, 0.2, 0), dark(Props.WOOD[2], 0.2), SOLID)
	end
	ashlar(m, cf * C(-1.3, 0.75, 0), 2.6, 2.4, 4.6, i or 0)
	ashlar(m, cf * C(1.4, 0.75, 0), 2.6, 2.4, 4.6, (i or 0) + 1)
	for _, z in { -1.4, 1.4 } do -- fleje
		box(m, 5.5, 0.12, 0.25, cf * C(0, 3.1, z), RGB(84, 90, 116), { CastShadow = false })
		for _, x in { -2.75, 2.75 } do
			box(m, 0.12, 2.4, 0.25, cf * C(x, 1.95, z), RGB(84, 90, 116), { CastShadow = false })
		end
	end
	if (i or 0) % 2 == 0 then
		ashlar(m, cf * C(0.2, 3.2, 0.2) * A(0, 0.3, 0), 3, 2, 2.6, (i or 0) + 2)
	end
end

function T.quarry(o)
	local m, P = o.m, o.P
	local yellow, steel = RGB(255, 190, 40), RGB(84, 90, 116)
	o.reserve(-54, -54, 24) -- grúa
	local base = P(-56, 0, -56)
	box(m, 10, 2, 10, C(base + V(0, 1, 0)), steel, SOLID)
	for i = 0, 6 do
		box(m, 3.4, 5, 3.4, C(base + V(0, 4.5 + i * 5, 0)), i % 2 == 0 and yellow or dark(yellow, 0.3), SOLID)
	end
	box(m, 6, 5, 6, C(base + V(0, 39.5, 0)), yellow, SOLID)
	box(m, 46, 2, 2.4, C(base + V(o.f * 14, 43, 0)), dark(yellow, 0.12))
	box(m, 6, 5, 5, C(base + V(-o.f * 9, 41.5, 0)), steel)
	box(m, 0.5, 18, 0.5, C(base + V(o.f * 30, 33, 0)), RGB(50, 54, 70))
	box(m, 4, 4, 4, C(base + V(o.f * 30, 22, 0)), RGB(150, 130, 120))
	o.reserve(-54, 54, 24) -- graderío de piedra
	MapThemes.graderio(m, C(P(-54, 0, 54)) * A(0, math.rad(if o.f > 0 then 0 else 90), 0)) -- las gradas, hacia el centro
	o.reserve(50, -54, 22) -- caseta de obra (la puerta mira al centro de la parcela)
	MapThemes.caseta(m, CFrame.lookAt(P(50, 0, -56), P(50, 0, 0)))
	scatter(o, 7, 6, function(p, i) -- bloques cortados en su palé
		MapThemes.sillares(m, p, i)
	end)
	scatter(o, 6, 5, function(p) Models.crate(m, p, 4) end)
	scatter(o, 5, 4, function(p) Models.barrel(m, p, RGB(214, 60, 50)) end)
	scatter(o, 3, 8, function(p) Models.barrow(m, C(p), RGB(255, 206, 50)) end)
	scatter(o, 8, 3, function(p) -- conos
		box(m, 2.4, 0.4, 2.4, C(p + V(0, 0.2, 0)), RGB(60, 60, 70))
		box(m, 1.6, 1.4, 1.6, C(p + V(0, 1, 0)), RGB(255, 120, 40))
		box(m, 1.1, 1, 1.1, C(p + V(0, 2.2, 0)), WHITE)
		box(m, 0.7, 1, 0.7, C(p + V(0, 3.1, 0)), RGB(255, 120, 40))
	end)
end

------------------------------------------------------------------ REGIÓN 2
function T.crystal(o)
	local m, P = o.m, o.P
	local colors = { RGB(185, 95, 255), RGB(95, 190, 255), RGB(255, 135, 225) }
	local rock = RGB(84, 66, 130)
	-- Dos costillas de cueva con cristales colgando, al fondo y en medio.
	for _, x in { -46, 4 } do
		for _, s in { -1, 1 } do
			box(m, 8, 22, 9, C(P(x, 11, s * 62)), rock, SOLID)
			box(m, 7, 8, 14, C(P(x, 26, s * 55)), dark(rock, 0.12))
			box(m, 8, 7, 26, C(P(x, 33, s * 37)), light(rock, 0.06))
			box(m, 2.4, 10, 2.4, C(P(x, 25, s * 34)), colors[2], NEON)
		end
		box(m, 7, 7, 50, C(P(x, 37, 0)), rock)
		box(m, 3, 12, 3, C(P(x, 28, 0)), colors[x < 0 and 1 or 3], NEON)
		o.reserve(x, -60, 14) o.reserve(x, 60, 14)
	end
	for i, p in { { -56, -38 }, { -56, 38 }, { 52, -54 }, { -26, 58 } } do
		o.reserve(p[1], p[2], 13)
		Models.crystal(m, P(p[1], 0, p[2]), colors[i % 3 + 1], o.rng, true)
	end
	o.reserve(-56, 0, 20) Models.pool(m, P(-57, 0, 0), 13, RGB(90, 230, 255), rock, true)
	scatter(o, 12, 6, function(p, i) Models.crystal(m, p, colors[i % 3 + 1], o.rng) end)
	scatter(o, 8, 5, function(p, i) Models.mushroom(m, p, i % 2 == 0 and RGB(90, 230, 255) or RGB(255, 120, 220)) end)
end

function T.mine(o)
	local m, P = o.m, o.P
	local beam, lamp = RGB(140, 92, 54), RGB(255, 214, 110)
	-- Vía en bucle por el borde: por ella corre la vagoneta cargada (MechanicsService).
	for _, s in { -1, 1 } do
		rail(m, C(P(s * 46, 0, 0)), 88)
		rail(m, C(P(0, 0, s * 46)) * A(0, math.rad(90), 0), 88)
		for _, z in { -1, 1 } do
			box(m, 6, 0.9, 6, C(P(s * 46, 0.45, z * 46)), RGB(96, 100, 120), SOLID)
		end
	end
	for _, z in { -30, 0, 30 } do -- pórticos de madera al fondo
		for _, s in { -5, 5 } do
			box(m, 2, 13, 2, C(P(-58 + s, 6.5, z)), beam, SOLID)
		end
		box(m, 14, 2, 2.6, C(P(-58, 14, z)), dark(beam, 0.15))
		box(m, 1.6, 2, 1.6, C(P(-58, 12, z)), lamp, NEON)
		o.reserve(-58, z, 14)
	end
	o.reserve(-56, -57, 22) -- castillete con su rueda
	local tip = tower(m, P(-57, 0, -58), 14, 6, 5, 2, beam, dark(beam, 0.16))
	box(m, 2, 9, 9, C(tip + V(0, 4.5, 0)), RGB(90, 96, 124))
	box(m, 2.6, 5, 5, C(tip + V(0, 4.5, 0)), RGB(255, 190, 60))
	o.reserve(-57, 57, 20) -- depósito de agua
	for _, a in { -4, 4 } do
		for _, b in { -4, 4 } do
			box(m, 1.4, 12, 1.4, C(P(-57 + a, 6, 58 + b)), dark(beam, 0.2), SOLID)
		end
	end
	box(m, 13, 1.4, 13, C(P(-57, 12.7, 58)), beam, SOLID)
	box(m, 11, 8, 11, C(P(-57, 17.4, 58)), RGB(176, 118, 70), SOLID)
	box(m, 11.8, 1, 11.8, C(P(-57, 17.4, 58)), RGB(90, 96, 124))
	box(m, 12.6, 1.6, 12.6, C(P(-57, 22.2, 58)), RGB(116, 70, 46))
	scatter(o, 9, 5, function(p) Models.crate(m, p, o.rng:NextInteger(3, 4)) end)
	scatter(o, 6, 4, function(p) Models.barrel(m, p) end)
	scatter(o, 6, 4, function(p) Models.lamp(m, p, lamp) end)
	scatter(o, 4, 6, function(p) -- montones de carbón
		box(m, 5, 1.8, 5, C(p + V(0, 0.9, 0)), RGB(48, 46, 56), SOLID)
		box(m, 3, 1.6, 3, C(p + V(0.3, 2.6, 0)), RGB(64, 62, 74), SOLID)
	end)
end

function T.ice(o)
	local m, P = o.m, o.P
	local ice, snow = RGB(130, 214, 255), RGB(244, 250, 255)
	o.reserve(-53, -53, 26) -- iglú
	local at = P(-54, 0, -54)
	box(m, 20, 5, 20, C(at + V(0, 2.5, 0)), snow, SOLID)
	box(m, 16, 4, 16, C(at + V(0, 7, 0)), dark(snow, 0.05), SOLID)
	box(m, 10, 3, 10, C(at + V(0, 10.5, 0)), snow, SOLID)
	box(m, 8, 7, 5, C(at + V(0, 3.5, 12)), dark(snow, 0.08), SOLID)
	box(m, 4.6, 5, 1, C(at + V(0, 2.5, 14.4)), RGB(60, 90, 140))
	o.reserve(-53, 53, 26) -- pingüino gigante de nieve
	local q = P(-54, 0, 54)
	box(m, 12, 10, 10, C(q + V(0, 5, 0)), RGB(50, 66, 104), SOLID)
	box(m, 8.4, 8, 10.8, C(q + V(0, 4.6, 0)), snow)
	box(m, 9, 7, 8, C(q + V(0, 13.5, 0)), RGB(50, 66, 104), SOLID)
	for _, s in { -1, 1 } do
		box(m, 1.4, 1.6, 8.6, C(q + V(s * 2.2, 14.6, 0)), RGB(250, 250, 255))
		box(m, 2, 7, 5, C(q + V(s * 6.8, 6, 0)), RGB(62, 80, 124))
		box(m, 4, 1.2, 13, C(q + V(s * 3, 0.6, 0)), RGB(255, 160, 50), SOLID)
	end
	box(m, 3, 1.6, 10.6, C(q + V(0, 12.6, 0)), RGB(255, 160, 50))
	box(m, 10, 1.6, 9, C(q + V(0, 10.4, 0)), RGB(230, 70, 80))
	o.reserve(50, -52, 26) Models.pool(m, P(50, 0, -54), 17, RGB(176, 234, 255), snow)
	scatter(o, 12, 5, function(p, i) spike(m, p, 9 + i % 3 * 3, ice) end)
	scatter(o, 7, 8, function(p) Models.pine(m, p, RGB(170, 220, 236)) end)
	scatter(o, 8, 6, function(p) -- montones de nieve
		box(m, 6, 1.4, 5, C(p + V(0, 0.7, 0)), snow, SOLID)
		box(m, 3.4, 1.2, 3, C(p + V(0.6, 2, 0)), light(snow, 0.5), SOLID)
	end)
end

function T.volcano(o)
	local m, P = o.m, o.P
	local basalt, lava = RGB(66, 46, 52), RGB(255, 115, 20)
	o.reserve(-52, -52, 32) -- volcán escalonado con río de lava hacia la zona
	local at = P(-53, 0, -53)
	for i = 0, 6 do
		local w = 32 - i * 4
		box(m, w, 5, w, C(at + V(0, 2.5 + i * 5, 0)), i % 2 == 0 and basalt or light(basalt, 0.12), SOLID)
		box(m, 5, 5.2, 1, C(at + V(0, 2.6 + i * 5, w / 2 + 0.2)), lava, NEON)
	end
	local top = box(m, 5, 1, 5, C(at + V(0, 35.4, 0)), RGB(255, 190, 60), NEON)
	local smoke = Instance.new("ParticleEmitter")
	smoke.Color = ColorSequence.new(RGB(90, 78, 84))
	smoke.Size = NumberSequence.new(4, 12)
	smoke.Transparency = NumberSequence.new(0.4, 1)
	smoke.Lifetime = NumberRange.new(4, 6)
	smoke.Rate = 5
	smoke.Speed = NumberRange.new(7, 10)
	smoke.Parent = top
	for _, p in { { -54, 22 }, { -30, 58 }, { 30, 58 }, { 36, -56 } } do -- géiseres
		o.reserve(p[1], p[2], 14)
		local g = P(p[1], 0, p[2])
		box(m, 11, 1, 11, C(g + V(0, 0.5, 0)), basalt, SOLID)
		box(m, 8, 1.6, 8, C(g + V(0, 1.4, 0)), light(basalt, 0.14), SOLID)
		local hole = box(m, 4, 1, 4, C(g + V(0, 2, 0)), lava, { Name = "Geyser", Material = Enum.Material.Neon })
		hole:SetAttribute("Geyser", true)
	end
	o.reserve(-56, 54, 18) Models.pool(m, P(-57, 0, 55), 12, lava, basalt, true)
	scatter(o, 14, 4, function(p, i) -- columnas de basalto
		local h = o.rng:NextInteger(3, 11)
		box(m, 3.4, h, 3.4, C(p + V(0, h / 2, 0)), light(basalt, i % 3 * 0.07), SOLID)
		if i % 2 == 0 then box(m, 1.8, 0.6, 1.8, C(p + V(0, h + 0.2, 0)), lava, NEON) end
	end)
	scatter(o, 6, 6, function(p) -- árboles quemados
		box(m, 1.4, 8, 1.4, C(p + V(0, 4, 0)), RGB(40, 32, 36), SOLID)
		box(m, 4, 1, 1, C(p + V(1.8, 5.6, 0)), RGB(52, 42, 46))
		box(m, 1, 1, 3.4, C(p + V(0, 7, -1.6)), RGB(52, 42, 46))
	end)
end

------------------------------------------------------------------ REGIÓN 3
function T.ruins(o)
	local m, P = o.m, o.P
	local stone = RGB(240, 206, 134)
	o.reserve(-51, -51, 34) -- pirámide escalonada
	local tip = tower(m, P(-51, 0, -51), 34, 4, 7, 4.4, stone, dark(stone, 0.1))
	box(m, 3.4, 3.4, 3.4, C(tip + V(0, 1.7, 0)), RGB(60, 230, 220), NEON)
	o.reserve(-54, 48, 26) -- templo
	for _, x in { -62, -48 } do
		for _, z in { 40, 56 } do
			column(m, P(x, 0, z), 12, true)
		end
	end
	box(m, 22, 2.4, 24, C(P(-55, 16, 48)), dark(stone, 0.1), SOLID)
	box(m, 15, 2, 17, C(P(-55, 18.2, 48)), stone, SOLID)
	for i, z in { -50, 50 } do -- obeliscos junto a la puerta
		o.reserve(48, z, 10)
		local top = tower(m, P(48, 0, z + (i == 1 and 0 or 6)), 7, 6, 4, 1.1, stone, light(stone, 0.2))
		box(m, 2.2, 2, 2.2, C(top + V(0, 1, 0)), RGB(255, 206, 60), NEON)
	end
	scatter(o, 8, 5, function(p, i) column(m, p, 4 + i % 3 * 4, false) end)
	scatter(o, 8, 5, function(p) -- cactus
		local green = RGB(70, 170, 90)
		box(m, 2, 7, 2, C(p + V(0, 3.5, 0)), green, SOLID)
		box(m, 2.6, 1.2, 1.2, C(p + V(2, 3.4, 0)), green)
		box(m, 1.2, 3, 1.2, C(p + V(3, 4.6, 0)), light(green, 0.1))
		box(m, 1.4, 0.8, 1.4, C(p + V(0, 7.4, 0)), RGB(255, 120, 170))
	end)
	scatter(o, 8, 5, function(p) -- dunas y losas caídas
		box(m, 5, 1.2, 4, C(p + V(0, 0.6, 0)), light(stone, 0.15), SOLID)
		box(m, 3, 1, 2.4, C(p + V(0.4, 1.7, 0)), dark(stone, 0.12), SOLID)
	end)
end

-- Cinco islas unidas por puentes; en la del centro, la roca gigante.
function T.islands(o)
	local m, P, f = o.m, o.P, o.f
	local grass, soil, stone = RGB(120, 220, 120), RGB(170, 120, 90), RGB(150, 140, 170)
	local spots = {}
	for i, s in { { 50, 0, 40 }, { -2, 0, 44 }, { -52, 0, 34 }, { 0, -51, 36 }, { 0, 51, 36 } } do
		local at, w = P(s[1], 0, s[2]), s[3]
		local ground = box(m, w, 2, w, C(at + V(0, -1, 0)), i % 2 == 0 and light(grass, 0.1) or grass, { CanCollide = true })
		ground:SetAttribute("AllowFloating", true) -- la isla flota; lo de encima, no
		box(m, w + 1, 1.4, w + 1, C(at + V(0, -2.2, 0)), dark(grass, 0.2), SOLID)
		for k = 0, 3 do
			box(m, w - 3 - k * 7, 5, w - 3 - k * 7, C(at + V(0, -5.2 - k * 5, 0)), k < 1 and soil or (k % 2 == 0 and stone or dark(stone, 0.12)), SOLID)
		end
		if i ~= 2 then -- la del centro es para la roca gigante
			local r = i == 1 and 10 or 10
			for _, a in { { -r, -r }, { r, -r }, { -r, r }, { r, r } } do
				if i == 1 then
					table.insert(spots, P(s[1] + a[1] - 4, 0, a[2] * 1.2))
				else
					table.insert(spots, at + V(a[1], 0, a[2]))
				end
			end
			if i ~= 1 then table.insert(spots, at) end
		end
	end
	local function bridge(from, to) -- tablones con barandilla de cuerda
		local dir, len = (to - from).Unit, (to - from).Magnitude
		local along, across = V(math.abs(dir.X), 0, math.abs(dir.Z)), V(math.abs(dir.Z), 0, math.abs(dir.X))
		local n = math.max(2, math.round(len / 3))
		for i = 1, n do
			local size = across * 10 + along * (len / n - 0.3)
			box(m, size.X, 0.8, size.Z, C(from + dir * len * (i - 0.5) / n + V(0, -0.4, 0)), i % 2 == 0 and WOOD or dark(WOOD, 0.14), SOLID)
		end
		for _, s in { -1, 1 } do
			local beam = across * 0.7 + along * (len + 1) -- larguero bajo las tablas
			box(m, beam.X, 0.6, beam.Z, C((from + to) / 2 + across * s * 3.4 + V(0, -1, 0)), dark(WOOD, 0.3), SOLID)
			local size = across * 0.6 + along * len
			box(m, size.X, 0.6, size.Z, C((from + to) / 2 + across * s * 5 + V(0, 3.4, 0)), WHITE, SOLID)
			for _, e in { from + dir * 0.8, to - dir * 0.8 } do
				box(m, 1.4, 4.4, 1.4, C(e + across * s * 5 + V(0, 2.2, 0)), dark(WOOD, 0.3), SOLID)
			end
		end
	end
	bridge(P(30, 0, 0), P(20, 0, 0))
	bridge(P(-24, 0, 0), P(-35, 0, 0))
	bridge(P(0, 0, -22), P(0, 0, -33))
	bridge(P(0, 0, 22), P(0, 0, 33))
	bridge(P(100, 0, 0), P(70, 0, 0)) -- desde el acantilado hasta la puerta
	for _, s in { -1, 1 } do
		-- En el borde de cada isla, entre dos rocas: en la esquina el tronco se metía en la roca.
		Models.tree(m, P(-52, 0, s * 14), RGB(255, 160, 210), o.rng)
		Models.tree(m, P(-14, 0, s * 51), RGB(190, 150, 250), o.rng)
		Models.bush(m, P(13, 0, s * 65), RGB(90, 200, 120))
		Models.flower(m, P(-17, 0, s * 17), o.rng)
		Models.flower(m, P(16, 0, s * 18), o.rng)
		Models.lamp(m, P(34, 0, s * 17), RGB(255, 226, 140))
	end
	for i = 0, 5 do -- islotes de adorno y nubes bajas
		local a = o.c + V(({ -44, 44, -44, 44, 62, -62 })[i + 1], ({ 14, 20, 24, 12, 34, 30 })[i + 1], ({ -44, -42, 44, 42, 60, -60 })[i + 1])
		box(m, 10, 2, 10, C(a), light(grass, 0.15)):SetAttribute("AllowFloating", true)
		box(m, 7, 3, 7, C(a - V(0, 2.4, 0)), soil)
		box(m, 3.6, 3, 3.6, C(a - V(0, 5.2, 0)), stone)
		Models.crystal(m, a + V(0, 1, 0), i % 2 == 0 and RGB(255, 150, 220) or RGB(120, 220, 255), o.rng)
		box(m, 24, 5, 14, C(a + V(0, -30, 0)), WHITE, { CastShadow = false }):SetAttribute("AllowFloating", true)
		box(m, 14, 8, 10, C(a + V(2, -29, 0)), WHITE, { CastShadow = false })
	end
	return spots
end

function T.scrap(o)
	local m, P = o.m, o.P
	local rust, steel, green = RGB(190, 100, 62), RGB(110, 118, 140), RGB(90, 235, 120)
	o.reserve(-53, -53, 28) -- cabeza de robot gigante medio enterrada
	local at = P(-54, 0, -54)
	box(m, 24, 12, 20, C(at + V(0, 6, 0)), steel, SOLID)
	box(m, 25, 2, 21, C(at + V(0, 11, 0)), dark(steel, 0.25), SOLID)
	box(m, 20, 4, 17, C(at + V(0, 14, 0)), light(steel, 0.1), SOLID)
	for _, s in { -1, 1 } do
		box(m, 5, 4, 1, C(at + V(s * 5.5, 8, 10.2)), s < 0 and green or RGB(60, 66, 84), s < 0 and NEON or nil)
		box(m, 3, 6, 6, C(at + V(s * 13, 6, 0)), rust, SOLID)
	end
	box(m, 13, 2, 1, C(at + V(0, 3, 10.2)), RGB(50, 54, 70))
	box(m, 1.4, 10, 1.4, C(at + V(7, 21, 0)), dark(steel, 0.2))
	box(m, 3, 3, 3, C(at + V(7, 27, 0)), RGB(255, 80, 80), NEON)
	o.reserve(-53, 53, 26) -- prensa
	local q = P(-54, 0, 54)
	box(m, 20, 3, 16, C(q + V(0, 1.5, 0)), dark(steel, 0.3), SOLID)
	for _, s in { -1, 1 } do
		box(m, 3, 20, 5, C(q + V(s * 8, 13, 0)), RGB(255, 190, 50), SOLID)
	end
	box(m, 20, 4, 8, C(q + V(0, 24, 0)), steel)
	box(m, 4, 8, 4, C(q + V(0, 18, 0)), light(steel, 0.25))
	box(m, 12, 3, 10, C(q + V(0, 13, 0)), dark(steel, 0.2), SOLID)
	box(m, 7, 4, 7, C(q + V(0, 5, 0)), rust, SOLID)
	scatter(o, 10, 7, function(p, i) -- montones de chatarra ordenados en cubos
		box(m, 6, 3, 6, C(p + V(0, 1.5, 0)), i % 2 == 0 and rust or steel, SOLID)
		box(m, 4, 3, 4, C(p + V(0.6, 4.5, -0.4)), i % 2 == 0 and dark(steel, 0.1) or light(rust, 0.15), SOLID)
		box(m, 2, 2, 2, C(p + V(0, 7, 0.3)), ({ RGB(80, 160, 230), RGB(255, 200, 60), RGB(230, 80, 80) })[i % 3 + 1])
	end)
	scatter(o, 7, 5, function(p) -- ruedas apiladas
		for i = 0, 2 do
			box(m, 4.4, 1.3, 3.2, C(p + V(0, 0.65 + i * 1.3, 0)), RGB(50, 52, 64), SOLID)
			box(m, 3.2, 1.2, 4.4, C(p + V(0, 0.65 + i * 1.3, 0)), RGB(62, 64, 78))
		end
	end)
	scatter(o, 6, 4, function(p) -- farolas torcidas no: postes con luz verde
		box(m, 1, 9, 1, C(p + V(0, 4.5, 0)), dark(steel, 0.2), SOLID)
		box(m, 2.4, 1.6, 2.4, C(p + V(0, 9.6, 0)), green, NEON)
	end)
end

function T.storm(o)
	local m, P = o.m, o.P
	local slate, bolt = RGB(88, 96, 146), RGB(255, 240, 110)
	for i, p in { { -52, -52 }, { -52, 52 } } do -- picos nevados
		o.reserve(p[1], p[2], 30)
		local tip = tower(m, P(p[1], 0, p[2]), 30, 6, 5 + i, 4, slate, light(slate, 0.1))
		box(m, 6, 4, 6, C(tip + V(0, 2, 0)), WHITE, SOLID)
	end
	o.reserve(50, -54, 18) -- molino de viento
	local w = P(50, 0, -56)
	box(m, 8, 2, 8, C(w + V(0, 1, 0)), dark(slate, 0.3), SOLID)
	box(m, 3, 26, 3, C(w + V(0, 15, 0)), WHITE, SOLID)
	box(m, 4, 4, 6, C(w + V(0, 29, 0)), slate)
	Models.spinningBit(m, C(w + V(0, 29, 3)) * A(0, math.rad(180), 0), 4, 3, WHITE, bolt, 3)
	for i = 0, 3 do
		local arm = C(w + V(0, 29, 4)) * A(0, 0, math.rad(i * 90))
		box(m, 2, 10, 0.6, arm * C(0, 6.5, 0), i % 2 == 0 and WHITE or light(slate, 0.5))
	end
	scatter(o, 8, 5, function(p) -- pararrayos
		box(m, 4, 1.4, 4, C(p + V(0, 0.7, 0)), dark(slate, 0.35), SOLID)
		box(m, 1, 14, 1, C(p + V(0, 8, 0)), RGB(196, 204, 226), SOLID)
		for i = 0, 2 do box(m, 2.4, 0.7, 2.4, C(p + V(0, 6 + i * 3, 0)), RGB(120, 128, 170)) end
		box(m, 1.6, 1.6, 1.6, C(p + V(0, 15.6, 0)), bolt, NEON)
	end)
	scatter(o, 9, 5, function(p, i) spike(m, p, 8 + i % 3 * 4, slate) end)
	scatter(o, 6, 5, function(p) Models.crystal(m, p, RGB(130, 170, 255), o.rng) end)
	for i = 0, 5 do -- nubarrones
		local p = P(-48 + i * 19, 52 + i % 3 * 5, (i % 2 == 0 and -1 or 1) * (24 + i * 5))
		box(m, 26, 6, 18, C(p), RGB(96, 102, 134), { CastShadow = false }):SetAttribute("AllowFloating", true)
		box(m, 16, 10, 13, C(p + V(2, 2, 0)), RGB(116, 122, 156), { CastShadow = false })
		if i % 2 == 0 then
			box(m, 1.6, 6, 1.6, C(p + V(0, -6, 0)), bolt, NEON)
			box(m, 1.6, 5, 1.6, C(p + V(1.2, -10, 0)), bolt, NEON)
		end
	end
end

MapThemes.props = { tower = tower, palm = palm, coral = coral } -- las usa Paisajes

function MapThemes.build(field, o)
	o.id = field.id
	return T[field.theme](o)
end

return MapThemes
