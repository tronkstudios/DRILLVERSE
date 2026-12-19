-- Objetos del mapa natural: madera en tablones, piedra en sillares y tejados con vuelo.
-- Todo son cubos en rejilla, pero cada objeto tiene capas, ribetes claros por arriba y
-- oscuros por abajo, y huecos que dan sombra. Los muy detallados, solo en plaza y tiendas.
-- Convenio: cf es el centro de la base del objeto y su frente mira a -Z.
local Models = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared").Models)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local SOLID = { CanCollide = true }
local SOFT = { CastShadow = false }

local Props = {}

Props.WOOD = { RGB(146, 106, 70), RGB(132, 94, 62), RGB(158, 117, 79) }
Props.STONE = { RGB(142, 138, 130), RGB(128, 125, 119), RGB(155, 150, 141) }
Props.BEAM = RGB(96, 68, 46)
Props.IRON = RGB(74, 74, 80)
Props.PLASTER = RGB(224, 211, 186)
Props.GLOW = RGB(255, 222, 158)
local WOOD, STONE, BEAM, IRON, GLOW = Props.WOOD, Props.STONE, Props.BEAM, Props.IRON, Props.GLOW

-- Elige un tono de una lista de forma ordenada pero sin que se note el patrón.
local function tone(list, i, j)
	return list[(i * 5 + (j or 0) * 3 + i * (j or 0)) % #list + 1]
end

------------------------------------------------------------------ PIEZAS BÁSICAS
-- Pared de tablones horizontales con junta hundida.
local function planks(m, cf, w, h, d, n, list)
	list = list or WOOD
	local each = h / n
	box(m, w - 0.3, h - 0.1, d * 0.6, cf * C(0, h / 2, 0), dark(list[1], 0.5), SOLID)
	for i = 0, n - 1 do
		box(m, w, each - 0.16, d + (i % 2) * 0.1, cf * C(0, each * (i + 0.5), 0), tone(list, i), SOLID)
	end
end
Props.planks = planks

-- Tablones verticales.
local function slats(m, cf, w, h, d, n, list)
	list = list or WOOD
	local each = w / n
	box(m, w - 0.2, h - 0.3, d * 0.6, cf * C(0, h / 2, 0), dark(list[1], 0.5), SOLID)
	for i = 0, n - 1 do
		box(m, each - 0.16, h - (i * 7 % 3) * 0.12, d + (i % 2) * 0.1, cf * C(-w / 2 + each * (i + 0.5), h / 2, 0), tone(list, i, 1), SOLID)
	end
end
Props.slats = slats

-- Muro de sillares: filas a soga, de tonos distintos y con la junta hundida.
local function masonry(m, cf, w, h, d, rows, block)
	block = block or 3.2
	local each = h / rows
	box(m, w - 0.4, h - 0.2, d - 0.5, cf * C(0, h / 2, 0), dark(STONE[2], 0.42), SOLID)
	for r = 0, rows - 1 do
		local n = math.max(1, math.round(w / block))
		local size = w / n
		local from, to = 0, n - 1
		if r % 2 == 1 and n > 1 then -- fila desplazada medio sillar
			to = n
		end
		for i = from, to do
			local a = -w / 2 + size * i - (r % 2 == 1 and n > 1 and size / 2 or 0)
			local b = math.min(a + size, w / 2)
			a = math.max(a, -w / 2)
			box(m, b - a - 0.16, each - 0.16, d + (i + r) % 3 * 0.14, cf * C((a + b) / 2, each * (r + 0.5), 0), tone(STONE, i, r), SOLID)
		end
	end
end
Props.masonry = masonry

-- Viga vertical con basa de piedra, capitel y arista clara.
local function post(m, cf, h, w)
	box(m, w + 0.9, 0.9, w + 0.9, cf * C(0, 0.45, 0), STONE[2], SOLID)
	box(m, w + 0.5, 0.4, w + 0.5, cf * C(0, 1.1, 0), STONE[3])
	box(m, w, h, w, cf * C(0, h / 2, 0), BEAM, SOLID)
	box(m, w * 0.4, h - 2.8, w + 0.2, cf * C(0, h / 2, 0), light(BEAM, 0.12), SOFT)
	box(m, w + 0.7, 0.7, w + 0.7, cf * C(0, h - 0.8, 0), dark(BEAM, 0.18))
	box(m, w + 1.1, 0.4, w + 1.1, cf * C(0, h - 0.25, 0), light(BEAM, 0.16))
end
Props.post = post

-- Tejado a dos aguas con la cumbrera a lo largo de X: tejas en dos tonos, alero y
-- tabla de remate. w y d son los del edificio; base, la altura del alero.
local function roof(m, cf, w, d, base, colors, over)
	over = over or 2.4
	local W, D = w + over * 1.6, d + over * 2
	local layers = math.max(3, math.round(D / 2 / 2.4))
	local run, rise = D / 2 / layers, 1.5
	local cols = math.max(3, math.round(W / 4))
	for i = 0, layers - 1 do
		local y = base + i * rise
		for _, s in { -1, 1 } do
			local z = s * (D / 2 - run * (i + 0.5))
			box(m, W - 0.6, 0.5, run + 0.9, cf * C(0, y + 0.2, z - s * 0.2), dark(colors[1], 0.5), SOLID)
			for c = 0, cols - 1 do
				local cw = W / cols
				local drop = (c + i) % 2 * 0.16
				box(m, cw - 0.12, 0.8, run + 0.7 + drop, cf * C(-W / 2 + cw * (c + 0.5), y + 0.8 + drop / 2, z + s * (0.25 + drop / 2)), tone(colors, c, i), SOLID)
			end
		end
		if i > 0 then -- hastial: tablas que cierran el triángulo, metidas hacia dentro
			local inner = D - run * 2 * i - 1
			for _, s in { -1, 1 } do
				box(m, 0.8, rise - 0.1, math.min(inner, d), cf * C(s * (w / 2 - 0.5), y - rise / 2 + 0.2, 0), tone(WOOD, i), SOLID)
			end
		end
	end
	local top = base + layers * rise
	box(m, W + 0.5, 0.9, 1.8, cf * C(0, top + 0.1, 0), dark(colors[1], 0.22), SOLID)
	box(m, W - 1, 0.4, 1, cf * C(0, top + 0.75, 0), light(colors[1], 0.12))
	for _, s in { -1, 1 } do -- tabla del alero, con canecillos debajo
		box(m, W - 0.2, 0.6, 0.5, cf * C(0, base - 0.1, s * (D / 2 - 0.1)), BEAM)
		for i = 0, 3 do
			box(m, 0.8, 0.8, over, cf * C(-w / 2 + 2 + i * (w - 4) / 3, base - 0.5, s * (d / 2 + over / 2 - 0.4)), light(BEAM, 0.08))
		end
	end
	return top
end
Props.roof = roof

-- Cartel colgante: tabla con marco, clavos, tejadillo y dos cadenas.
local function hangingSign(m, cf, w, h, text, noChains)
	local face = box(m, w, h, 0.7, cf, WOOD[2], { Name = "Sign" })
	box(m, w + 0.2, 0.5, 1, cf * C(0, h / 2 + 0.05, 0), light(WOOD[3], 0.12))
	box(m, w + 0.2, 0.5, 1, cf * C(0, -h / 2 - 0.05, 0), dark(BEAM, 0.1))
	for _, s in { -1, 1 } do
		box(m, 0.6, h + 1, 1.1, cf * C(s * (w / 2 + 0.1), 0, 0), BEAM)
		box(m, 0.4, 0.4, 1.3, cf * C(s * (w / 2 + 0.1), h / 2 - 0.3, 0), IRON, SOFT)
		box(m, 0.4, 0.4, 1.3, cf * C(s * (w / 2 + 0.1), -h / 2 + 0.3, 0), IRON, SOFT)
		for i = 0, noChains and -1 or 2 do -- cadena
			box(m, i % 2 == 0 and 0.5 or 0.2, 0.5, i % 2 == 0 and 0.2 or 0.5, cf * C(s * w * 0.36, h / 2 + 0.6 + i * 0.45, 0), IRON, SOFT)
		end
	end
	Models.writeOn(face, text, RGB(250, 240, 218))
	return face
end
Props.hangingSign = hangingSign

-- Farol colgado o apoyado. Da luz cálida sin usar neón.
local function lantern(m, cf, power)
	box(m, 1.3, 0.3, 1.3, cf * C(0, 0.15, 0), IRON)
	local glass = box(m, 0.9, 1.2, 0.9, cf * C(0, 0.9, 0), GLOW, SOFT)
	for _, x in { -0.5, 0.5 } do
		for _, z in { -0.5, 0.5 } do
			box(m, 0.2, 1.2, 0.2, cf * C(x, 0.9, z), IRON, SOFT)
		end
	end
	box(m, 1.5, 0.35, 1.5, cf * C(0, 1.65, 0), IRON)
	box(m, 0.8, 0.4, 0.8, cf * C(0, 2, 0), light(IRON, 0.15))
	if power then
		local glow = Instance.new("PointLight")
		glow.Color = GLOW
		glow.Range = 16
		glow.Brightness = power
		glow.Parent = glass
	end
end
Props.lantern = lantern

------------------------------------------------------------------ OBJETOS SUELTOS
function Props.barrel(m, cf, open)
	for i = 0, 3 do -- duelas
		local turn = cf * A(0, math.rad(i * 90), 0)
		box(m, 1.5, 3.4, 0.6, turn * C(0, 1.7, -1.15), tone(WOOD, i), SOLID)
		box(m, 0.9, 3.2, 0.9, turn * C(-0.95, 1.65, -0.95), tone(WOOD, i + 1))
	end
	for _, y in { 0.6, 2.8 } do
		box(m, 2.7, 0.35, 2.2, cf * C(0, y, 0), IRON, SOFT)
		box(m, 2.2, 0.3, 2.7, cf * C(0, y, 0), IRON, SOFT)
	end
	box(m, 1.8, 0.2, 1.8, cf * C(0, 3.1, 0), open or dark(WOOD[1], 0.3))
end

function Props.crate(m, cf, s, ore)
	box(m, s - 0.3, s - 0.5, s - 0.3, cf * C(0, s / 2 - 0.1, 0), dark(WOOD[2], 0.4), SOLID)
	for i = 0, 2 do
		local y = s * (0.17 + i * 0.31)
		box(m, s, s * 0.26, s - 0.1, cf * C(0, y, 0), tone(WOOD, i), SOLID)
	end
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			box(m, 0.5, s, 0.5, cf * C(x * (s / 2 - 0.1), s / 2, z * (s / 2 - 0.1)), BEAM)
		end
	end
	if ore then
		for i = 0, 4 do
			local b = s * (i % 2 == 0 and 0.34 or 0.28)
			box(m, b, b, b, cf * C((i % 3 - 1) * s * 0.26, s * 0.98 + i % 2 * 0.2, (i % 2 - 0.5) * s * 0.4), i % 2 == 0 and ore or light(ore, 0.15))
		end
	end
end

function Props.sack(m, cf, color)
	color = color or RGB(188, 164, 122)
	box(m, 2.2, 1.6, 1.8, cf * C(0, 0.8, 0), color, SOLID)
	box(m, 1.8, 0.8, 1.5, cf * C(0, 1.9, 0), light(color, 0.1))
	box(m, 0.9, 0.3, 0.8, cf * C(0, 2.4, 0), BEAM)
	box(m, 1.2, 0.5, 1, cf * C(0, 2.75, 0), light(color, 0.18))
	box(m, 2.4, 0.3, 2, cf * C(0, 0.2, 0), dark(color, 0.2))
end

function Props.pot(m, cf, flower)
	local clay = RGB(168, 104, 74)
	box(m, 1.6, 1.4, 1.6, cf * C(0, 0.7, 0), clay, SOLID)
	box(m, 2, 0.5, 2, cf * C(0, 1.5, 0), light(clay, 0.1))
	box(m, 2.1, 1.1, 2.1, cf * C(0, 2.2, 0), RGB(92, 128, 70))
	box(m, 1.3, 0.9, 1.3, cf * C(0.2, 3, 0.1), RGB(110, 146, 80))
	for i = 0, 2 do
		box(m, 0.5, 0.5, 0.5, cf * C(-0.7 + i * 0.7, 2.8 + i % 2 * 0.5, -0.9 + i * 0.3), flower or RGB(216, 150, 120), SOFT)
	end
end

-- Ventana con marco, cruceta, alféizar y contraventanas abiertas. cf: centro del hueco.
local function window(m, cf, paint)
	box(m, 3.4, 3.6, 0.5, cf, RGB(66, 74, 84))
	box(m, 3.2, 0.3, 0.8, cf, BEAM)
	box(m, 0.3, 3.4, 0.8, cf, BEAM)
	box(m, 4.2, 0.6, 1, cf * C(0, 2, 0), BEAM)
	box(m, 4.8, 0.5, 1.6, cf * C(0, -2, -0.2), light(WOOD[3], 0.1))
	for _, s in { -1, 1 } do
		box(m, 0.5, 3.6, 0.9, cf * C(s * 1.9, 0, 0), BEAM)
		box(m, 1.7, 3.7, 0.4, cf * C(s * 3, 0, -0.3), paint)
		for i = -1, 1 do
			box(m, 1.3, 0.3, 0.6, cf * C(s * 3, i * 1.1, -0.3), light(paint, 0.15), SOFT)
		end
	end
end

function Props.bench(m, cf)
	for i = -1, 1 do
		box(m, 6.4, 0.35, 0.62, cf * C(0, 1.7, i * 0.72), tone(WOOD, i + 1), SOLID)
	end
	for i = 0, 1 do
		box(m, 6.4, 0.6, 0.3, cf * C(0, 2.7 + i * 0.85, 1.4), tone(WOOD, i + 2))
	end
	for _, x in { -2.4, 2.4 } do
		box(m, 0.9, 1.5, 3.2, cf * C(x, 0.75, 0.3), STONE[2], SOLID)
		box(m, 0.5, 2.8, 0.4, cf * C(x, 2.6, 1.7), BEAM)
	end
end

-- Farola de poste de madera con brazo y farol colgando hacia -Z.
function Props.lamp(m, cf)
	box(m, 2.2, 0.8, 2.2, cf * C(0, 0.4, 0), STONE[1], SOLID)
	box(m, 1.6, 0.5, 1.6, cf * C(0, 1, 0), STONE[3])
	box(m, 0.9, 9, 0.9, cf * C(0, 5, 0), BEAM, SOLID)
	box(m, 0.7, 0.7, 4, cf * C(0, 9, -1.4), light(BEAM, 0.1))
	box(m, 0.5, 0.5, 1.6, cf * C(0, 8.1, -0.9), BEAM)
	box(m, 1.4, 0.5, 1.4, cf * C(0, 9.7, 0), dark(BEAM, 0.15))
	box(m, 0.2, 0.6, 0.2, cf * C(0, 8.4, -2.8), IRON, SOFT)
	lantern(m, cf * C(0, 5.9, -2.8), 0.5)
end

-- Valla rústica: postes desiguales y dos travesaños, con alguno caído si broken.
function Props.fence(m, from, to, broken)
	local diff = to - from
	local n = math.max(1, math.round(diff.Magnitude / 7))
	local cf = CFrame.lookAt(from, to)
	local step = diff.Magnitude / n
	for i = 0, n do
		local h = 3.6 + i % 3 * 0.35
		box(m, 0.9, h + 3, 0.9, cf * C(0, h / 2 - 1.5, -step * i), tone(WOOD, i), SOLID)
		box(m, 1.2, 0.35, 1.2, cf * C(0, h + 0.1, -step * i), light(BEAM, 0.14))
		if i < n then
			local middle = -step * (i + 0.5)
			box(m, 0.5, 0.6, step + 0.7, cf * C(0, 2.8, middle), tone(WOOD, i + 1), SOLID)
			if broken and i % 3 == 1 then
				box(m, 0.5, 0.6, step + 0.5, cf * C(0, 1.5, middle) * A(math.rad(11), 0, 0), dark(WOOD[2], 0.1))
			else
				box(m, 0.5, 0.6, step + 0.7, cf * C(0, 1.4, middle), tone(WOOD, i + 2), SOLID)
			end
		end
	end
end

-- Poste indicador: tablas de madera con punta, una por destino. Se lee hacia el norte y
-- hacia el sur. arrows = { { texto, "N" | "S" | "E" | "W" } } de arriba abajo.
function Props.signpost(m, pos, arrows)
	local top = 5 + #arrows * 3.6
	local cf = C(pos)
	box(m, 3.4, 0.9, 3.4, cf * C(0, 0.45, 0), STONE[2], SOLID)
	box(m, 2.4, 0.7, 2.4, cf * C(0, 1.2, 0), STONE[3], SOLID)
	box(m, 1.2, top, 1.2, cf * C(0, top / 2, 0), BEAM, SOLID)
	box(m, 2.6, 0.5, 2.6, cf * C(0, top + 0.2, 0), dark(BEAM, 0.15))
	box(m, 1.6, 0.5, 1.6, cf * C(0, top + 0.7, 0), light(BEAM, 0.1))
	for i, arrow in arrows do
		local y = top - 1.7 - (i - 1) * 3.6
		local side = arrow[2] == "E" and 1 or arrow[2] == "W" and -1 or 0
		local at = cf * C(side * 2, y, 0)
		local face = box(m, 15, 2.5, 1.7, at, WOOD[i % 2 + 1], { Name = "Arrow" })
		box(m, 15.2, 0.35, 2, at * C(0, 1.3, 0), light(WOOD[3], 0.15))
		box(m, 15.2, 0.35, 2, at * C(0, -1.3, 0), BEAM)
		if side ~= 0 then
			box(m, 1, 1.9, 1.7, at * C(side * 8, 0, 0), WOOD[i % 2 + 1])
			box(m, 0.9, 1, 1.7, at * C(side * 8.9, 0, 0), WOOD[i % 2 + 1])
		end
		for _, s in { -1, 1 } do
			box(m, 0.35, 0.35, 2.2, at * C(s * 6.9, 0.6, 0), IRON, SOFT)
		end
		local north, south = arrow[1], arrow[1]
		if side == 0 then
			local up = arrow[2] == "N"
			north = (up and "▲  " or "▼  ") .. north
			south = (up and "▼  " or "▲  ") .. south
		end
		Models.writeOn(face, north, RGB(250, 240, 218))
		for _, gui in face:GetChildren() do
			if gui:IsA("SurfaceGui") and gui.Face == Enum.NormalId.Front then
				gui.Label.Text = south
			end
		end
	end
end

-- Tablón de madera con tejadillo. Devuelve la pizarra, con su lista "List" (R1, R2...),
-- igual que Models.board: los clasificatorios y los encargos escriben ahí.
function Props.board(m, cf, width, height, title, rows)
	local temp = Instance.new("Folder")
	local face = Models.board(temp, cf, width, height, title, BEAM, rows)
	face.Color = RGB(62, 54, 48)
	face.Parent = m
	temp:Destroy()
	for _, s in { -1, 1 } do
		post(m, cf * C(s * (width / 2 + 0.9), 0, 0), height + 5.2, 1.3)
	end
	planks(m, cf * C(0, 1.4, 0.75), width + 0.4, height + 1.2, 0.6, math.round(height / 1.8))
	box(m, width + 0.8, 0.6, 1.5, cf * C(0, 1.7, 0), light(WOOD[3], 0.1))
	local plate = box(m, width - 1, 2.4, 1.1, cf * C(0, height + 3.5, 0), WOOD[2], { Name = "Sign" })
	box(m, width - 0.6, 2.8, 0.7, cf * C(0, height + 3.5, 0), BEAM)
	Models.writeOn(plate, title, RGB(250, 240, 218))
	local y = height + 5.3
	for i = 0, 2 do
		for _, s in { -1, 1 } do
			box(m, width + 4.4, 0.6, 1.5, cf * C(0, y + i * 0.6, s * (2.2 - i * 0.95)), i % 2 == 0 and RGB(122, 78, 58) or RGB(136, 90, 66), SOLID)
		end
	end
	for _, s in { -1, 1 } do -- brazos que sostienen el tejadillo
		box(m, 1, 0.7, 5.4, cf * C(s * (width / 2 + 0.9), height + 5.2, 0), BEAM)
	end
	box(m, width + 4.8, 0.5, 1, cf * C(0, y + 1.75, 0), RGB(104, 66, 50))
	return face
end

------------------------------------------------------------------ TIENDAS
local function addCounter(m, cf, w)
	local counter = box(m, w, 3, 2.6, cf * C(0, 1.9, 0), dark(WOOD[1], 0.45), { Name = "Counter", CanCollide = true })
	box(m, w + 0.4, 0.7, 3.2, cf * C(0, 0.35, 0), STONE[2], SOLID) -- zócalo
	local n = math.round(w / 3.4)
	for i = 0, n - 1 do -- cajones con tirador
		local x = -w / 2 + w / n * (i + 0.5)
		box(m, w / n - 0.3, 1.1, 3, cf * C(x, 2.6, 0), tone(WOOD, i), SOFT)
		box(m, w / n - 0.3, 1.1, 2.9, cf * C(x, 1.35, 0), tone(WOOD, i + 1), SOFT)
		box(m, 0.9, 0.25, 3.5, cf * C(x, 2.7, 0), IRON, SOFT)
	end
	box(m, w + 1, 0.5, 3.8, cf * C(0, 3.65, 0), light(WOOD[3], 0.14), SOLID) -- encimera
	box(m, w + 0.6, 0.25, 3.4, cf * C(0, 3.3, 0), BEAM, SOFT)
	return counter
end
Props.counter = addCounter

-- Edificio abierto por delante: zócalo de piedra, entramado de madera y tejado.
local function house(m, cf, o)
	local w, d, h = o.w, o.d, o.h
	-- Base de sillares y suelo de tablas.
	masonry(m, cf * C(0, -1, -d / 2), w + 2, 1.8, 1.6, 1, 4)
	masonry(m, cf * C(0, -1, d / 2), w + 2, 1.8, 1.6, 1, 4)
	for _, s in { -1, 1 } do
		masonry(m, cf * C(s * w / 2, -1, 0) * A(0, math.rad(90), 0), d - 1.8, 1.8, 1.8, 1, 4)
	end
	box(m, w - 1.4, 1.2, d - 1.4, cf * C(0, 0, 0), dark(WOOD[2], 0.4), SOLID)
	for i = 0, math.floor((d - 2) / 2) - 1 do
		box(m, w - 1.8, 0.4, 1.84, cf * C(0, 0.6, -d / 2 + 2 + i * 2), tone(WOOD, i), SOLID)
	end
	local floor = cf * C(0, 0.8, 0)
	-- Paredes: piedra abajo, revoco arriba y vigas a la vista.
	local function wall(at, length, windows)
		masonry(m, at, length, 3.4, 1.1, 2, 3)
		box(m, length, h - 3.4, 0.8, at * C(0, 3.4 + (h - 3.4) / 2, 0), o.plaster or Props.PLASTER, SOLID)
		box(m, length, 0.7, 1.3, at * C(0, 3.7, 0), BEAM)
		box(m, length, 0.8, 1.3, at * C(0, h - 0.5, 0), BEAM)
		for i = 0, windows - 1 do
			window(m, at * C((i - (windows - 1) / 2) * 11, 6.9, -0.5), o.paint)
		end
		for _, s in { -1, 1 } do -- riostras escalonadas
			box(m, 0.7, 2, 1, at * C(s * (length / 2 - 1.2), h - 1.9, 0), light(BEAM, 0.06))
		end
	end
	wall(floor * C(0, 0, d / 2 - 0.9) * A(0, math.rad(180), 0), w - 1.6, 2)
	wall(floor * C(-w / 2 + 0.9, 0, 0.6) * A(0, math.rad(90), 0), d - 2.4, 1)
	wall(floor * C(w / 2 - 0.9, 0, 0.6) * A(0, math.rad(-90), 0), d - 2.4, 1)
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			post(m, cf * C(x * (w / 2 - 0.7), 0.8, z * (d / 2 - 0.7)), h, 1.5)
		end
		-- Escuadras de las esquinas del frente.
		for i = 0, 2 do
			box(m, 0.9, 0.9, 0.9, cf * C(x * (w / 2 - 1.9 - i * 0.9), h - 2 + i * 0.85, -d / 2 + 0.7), light(BEAM, 0.1))
		end
	end
	box(m, w - 1, 1.3, 1.4, cf * C(0, h + 0.4, -d / 2 + 0.7), BEAM, SOLID) -- dintel
	box(m, w - 1, 0.3, 1.7, cf * C(0, h - 0.2, -d / 2 + 0.7), light(BEAM, 0.16))
	local top = roof(m, cf, w, d, h + 1.2, o.roof)
	-- Chimenea de piedra.
	masonry(m, cf * C(-w / 2 + 5, h + 3, d / 4), 3.2, 7.5, 3, 4, 2)
	box(m, 4, 0.7, 3.8, cf * C(-w / 2 + 5, h + 10.8, d / 4), STONE[3])
	box(m, 2, 0.6, 1.8, cf * C(-w / 2 + 5, h + 11.4, d / 4), dark(STONE[2], 0.4))
	-- Cartel colgado del dintel, por delante del alero, y faroles.
	if o.highSign then -- clavado en el alero, para que se vea la cara de quien atiende
		hangingSign(m, cf * C(0, h + 1.5, -d / 2 - 3.2), w * 0.46, 2.8, o.title, true)
	else
		hangingSign(m, cf * C(0, h - 1.7, -d / 2 - 1.3), w * 0.46, 2.8, o.title)
	end
	for _, s in { -1, 1 } do
		box(m, 0.4, 0.4, 1, cf * C(s * (w / 2 - 3.4), h + 0.1, -d / 2 - 0.45), IRON, SOFT)
		lantern(m, cf * C(s * (w / 2 - 3.4), h - 4, -d / 2 - 0.6), 0.6)
		box(m, 0.2, 2.2, 0.2, cf * C(s * (w / 2 - 3.4), h - 0.9, -d / 2 - 0.6), IRON, SOFT)
	end
	-- Escalón de entrada.
	for i = 0, 2 do
		box(m, w / 3 - 0.3, 0.55, 2.6, cf * C((i - 1) * w / 3, 0.2, -d / 2 - 2), tone(STONE, i), SOLID)
	end
	return floor, top
end

local function newModel(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

-- Baldas con cosas en la pared del fondo.
local function shelves(m, at, w, colors)
	for i = 0, 1 do
		box(m, w, 0.4, 2.2, at * C(0, 4.6 + i * 2.6, 0.2), light(WOOD[3], 0.05))
		for _, s in { -1, 1 } do
			box(m, 0.4, 1, 1.4, at * C(s * (w / 2 - 1), 4 + i * 2.6, 0.1), BEAM, SOFT)
		end
		for k = 0, math.floor(w / 2.4) - 1 do
			local b = 0.9 + (k * 5 + i) % 3 * 0.25
			box(m, b, b, b, at * C(-w / 2 + 1.4 + k * 2.4, 4.8 + i * 2.6 + b / 2, 0), colors[(k + i) % #colors + 1], SOFT)
		end
	end
end

function Props.drillShop(parent, cf)
	local m = newModel(parent, "Taladros")
	local roofs = { RGB(138, 84, 62), RGB(124, 74, 56), RGB(150, 95, 70) }
	local floor = house(m, cf, { w = 26, d = 18, h = 12, title = "TALADROS", roof = roofs, paint = RGB(96, 116, 104) })
	local counter = addCounter(m, floor * C(0, 0, -5), 17)
	for i, id in { 2, 4, 6 } do -- taladros en sus caballetes
		local at = floor * C(-5.6 + (i - 1) * 5.6, 3.9, -5)
		box(m, 2.6, 0.4, 2, at * C(0, 0.2, 0), BEAM)
		box(m, 0.5, 1.2, 1.4, at * C(0.7, 0.9, 0), WOOD[3])
		box(m, 0.5, 1.2, 1.4, at * C(-0.7, 0.9, 0), WOOD[3])
		Models.drillDisplay(m, id, at * C(0, 2.2, 0) * A(0, math.rad(90), 0), 0.8)
	end
	shelves(m, floor * C(0, 0, 6.4), 15, { STONE[3], IRON, RGB(176, 128, 72), RGB(150, 96, 70) })
	-- Yunque y piedra de afilar a la entrada.
	local anvil = cf * C(-9.6, 0, -13.5)
	box(m, 2.4, 1.6, 2.4, anvil * C(0, 0.8, 0), WOOD[2], SOLID)
	box(m, 1.4, 0.8, 1.2, anvil * C(0, 2, 0), IRON)
	box(m, 3.2, 0.8, 1.6, anvil * C(0, 2.8, 0), light(IRON, 0.15), SOLID)
	box(m, 0.9, 0.5, 1, anvil * C(2, 2.8, 0), IRON)
	Props.barrel(m, cf * C(10.6, 0, -12.6), RGB(120, 126, 136))
	Props.crate(m, cf * C(13.8, 0, -11), 3, RGB(150, 146, 140))
	Props.sack(m, cf * C(12.4, 0, -15))
	Props.pot(m, cf * C(-13.6, 0, -11.4))
	return m, counter
end

function Props.robotShop(parent, cf)
	local m = newModel(parent, "Robots")
	local roofs = { RGB(92, 108, 118), RGB(82, 96, 106), RGB(104, 120, 130) }
	local floor = house(m, cf, { w = 26, d = 18, h = 12, title = "ROBOTS", roof = roofs, paint = RGB(128, 98, 74) })
	local counter = addCounter(m, floor * C(0, 0, -5), 17)
	for i, id in { "Minibot", "Topo" } do
		Models.minerDisplay(m, id, floor * C(-5 + (i - 1) * 4.6, 3.9, -5), 0.8)
	end
	-- Engranajes y herramientas sobre la encimera.
	for i = 0, 1 do
		local at = floor * C(4.2 + i * 2.4, 4.9 + i * 0.3, -5)
		box(m, 1.7, 1.7, 0.5, at, IRON)
		box(m, 2.3, 0.6, 0.45, at, light(IRON, 0.12))
		box(m, 0.6, 2.3, 0.45, at, light(IRON, 0.12))
		box(m, 0.6, 0.6, 0.8, at, RGB(176, 128, 72))
	end
	shelves(m, floor * C(0, 0, 6.4), 15, { IRON, RGB(96, 124, 140), RGB(176, 128, 72), STONE[3] })
	-- Banco de trabajo fuera, con un robot a medio reparar.
	local bench = cf * C(10.5, 0, -14)
	for _, x in { -2.2, 2.2 } do
		box(m, 0.7, 2, 2.6, bench * C(x, 1, 0), BEAM, SOLID)
	end
	for i = 0, 2 do
		box(m, 6, 0.4, 1, bench * C(0, 2.2, -1.05 + i * 1.05), tone(WOOD, i), SOLID)
	end
	box(m, 1.2, 1.2, 1.2, bench * C(0, 3, 0), STONE[2])
	Models.minerDisplay(m, "Dron", bench * C(0, 2.4, 0), 0.8)
	Props.crate(m, cf * C(-11, 0, -13), 3, RGB(176, 128, 72))
	Props.barrel(m, cf * C(-14.4, 0, -11.6))
	Props.pot(m, cf * C(15, 0, -11), RGB(196, 170, 96))
	return m, counter
end

-- Lonja: cobertizo con balanza y cajas de mineral, y una báscula de suelo para vender.
function Props.sellShop(parent, cf)
	local m = newModel(parent, "Vender")
	local roofs = { RGB(116, 124, 80), RGB(104, 112, 72), RGB(128, 137, 90) }
	local floor = house(m, cf, { w = 22, d = 14, h = 11, title = "VENDER", roof = roofs, paint = RGB(116, 124, 80), highSign = true })
	local counter = addCounter(m, floor * C(0, 0, -3.4), 14)
	-- Balanza de platillos, a un lado: en el centro se ve la cara del vendedor.
	local side = 4
	local at = floor * C(side, 3.9, -3.4)
	local brass = RGB(184, 146, 80)
	box(m, 2, 0.4, 1.4, at * C(0, 0.2, 0), BEAM)
	box(m, 0.4, 2.6, 0.4, at * C(0, 1.6, 0), brass)
	box(m, 5, 0.3, 0.4, at * C(0, 2.9, 0), light(brass, 0.12))
	for _, s in { -1, 1 } do
		box(m, 0.15, 1.2, 0.15, at * C(s * 2.2, 2.2, 0), IRON, SOFT)
		box(m, 1.7, 0.25, 1.5, at * C(s * 2.2, 1.5, 0), brass)
	end
	box(m, 0.8, 0.8, 0.8, at * C(2.2, 2, 0), RGB(206, 168, 74))
	box(m, 1.6, 0.4, 1.2, at * C(-5 - side, 0.25, 0), RGB(214, 200, 168)) -- libro de cuentas
	shelves(m, floor * C(0, 0, 4.4), 12, { RGB(206, 168, 74), RGB(196, 118, 78), RGB(96, 96, 102), RGB(120, 150, 140) })
	Props.crate(m, cf * C(9.4, 0, -10.6), 3.2, RGB(206, 168, 74))
	Props.crate(m, cf * C(12.8, 0, -8.4), 3.2, RGB(196, 118, 78))
	Props.crate(m, cf * C(-10, 0, -10.4), 3.2, RGB(90, 90, 98))
	Props.sack(m, cf * C(-13, 0, -8.6))
	-- Báscula de suelo: se vende al pisarla.
	local pad = cf * C(0, 0, -16)
	box(m, 13, 0.5, 8, pad * C(0, 0.25, 0), BEAM, SOLID)
	for i = 0, 5 do
		box(m, 1.9, 0.4, 7.2, pad * C(-5 + i * 2, 0.6, 0), tone(WOOD, i), SOLID)
	end
	local plate = box(m, 9, 0.3, 5, pad * C(0, 0.95, 0), RGB(122, 158, 96), { Name = "SellPad", CanCollide = true, CastShadow = false })
	for _, s in { -1, 1 } do
		box(m, 9.6, 0.4, 0.5, pad * C(0, 0.95, s * 2.8), light(WOOD[3], 0.15))
		box(m, 0.5, 0.4, 6, pad * C(s * 4.9, 0.95, 0), light(WOOD[3], 0.15))
		box(m, 1, 1.6, 1, pad * C(s * 6.1, 1.1, 3.5), IRON)
	end
	Models.postSign(m, pad * C(-8.2, 0, 0) * CFrame.Angles(0, math.rad(-90), 0), 5, 1.6, "Písame para\nvender")
	return m, counter, plate
end

-- Puesto pequeño de venta para los caminos: mostrador, toldo de lona y cajas.
function Props.sellStand(parent, cf)
	local m = newModel(parent, "PuestoDeVenta")
	local counter = addCounter(m, cf * C(0, 0, -1.4), 11)
	for _, x in { -6, 6 } do
		post(m, cf * C(x, 0, -2.6), 8.4, 0.9)
		post(m, cf * C(x, 0, 3.6), 10, 0.9)
	end
	local cloth = { RGB(196, 176, 134), RGB(150, 158, 106) }
	for i = 0, 5 do -- lona en paños, cada vez más baja hacia delante, con faldón
		local x = -6.25 + i * 2.5
		for k = 0, 3 do
			box(m, 2.4, 0.4, 2.4, cf * C(x, 10.4 - k * 0.55, 3.6 - k * 2.2), cloth[i % 2 + 1], SOLID)
		end
		box(m, 2.4, 1.1 + i % 2 * 0.4, 0.4, cf * C(x, 8.2 - i % 2 * 0.2, -4.1), dark(cloth[i % 2 + 1], 0.08))
	end
	box(m, 15.4, 0.5, 0.6, cf * C(0, 8.4, -3), BEAM)
	hangingSign(m, cf * C(0, 6, -3.2), 7, 2, "VENDER")
	slats(m, cf * C(0, 0, 3.8), 11, 6, 0.6, 6)
	Props.crate(m, cf * C(-3.6, 3.9, -1.4), 1.8, RGB(206, 168, 74))
	Props.crate(m, cf * C(3.6, 3.9, -1.4), 1.8, RGB(196, 118, 78))
	Props.barrel(m, cf * C(9, 0, -0.6))
	Props.sack(m, cf * C(9.4, 0, 2.6))
	Props.crate(m, cf * C(-9.2, 0, 0.4), 3, RGB(90, 90, 98))
	return m, counter
end

------------------------------------------------------------------ PIEZAS GRANDES
-- Castillete de mina: la pieza central de la plaza, con su polea y una cuba colgando.
function Props.headframe(parent, cf)
	local m = newModel(parent, "Castillete")
	masonry(m, cf * C(0, 0, -5.4), 12.4, 2.4, 1.8, 2, 3)
	masonry(m, cf * C(0, 0, 5.4), 12.4, 2.4, 1.8, 2, 3)
	masonry(m, cf * C(-5.4, 0, 0) * A(0, math.rad(90), 0), 9, 2.4, 1.8, 2, 3)
	masonry(m, cf * C(5.4, 0, 0) * A(0, math.rad(90), 0), 9, 2.4, 1.8, 2, 3)
	box(m, 9, 0.6, 9, cf * C(0, 0.5, 0), RGB(44, 40, 40), SOLID)
	local H = 22
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			for i = 0, 3 do -- patas que se van cerrando
				local out = 5.4 - i * 0.7
				box(m, 1.5 - i * 0.1, H / 4 + 0.6, 1.5 - i * 0.1, cf * C(x * out, 2.4 + H / 4 * (i + 0.5), z * out), tone({ BEAM, light(BEAM, 0.08) }, i), SOLID)
			end
		end
		for i = 1, 3 do
			local out = 5.4 - i * 0.7 + 0.3
			local y = 2.4 + H / 4 * i
			box(m, 0.9, 0.9, out * 2 + 1.2, cf * C(x * out, y, 0), WOOD[2])
			box(m, out * 2 + 1.2, 0.9, 0.8, cf * C(0, y + 0.2, x * out), WOOD[1])
		end
	end
	-- Caseta de la polea.
	local top = cf * C(0, 2.4 + H, 0)
	for i = 0, 3 do
		box(m, 9, 0.5, 2.1, top * C(0, 0.3, -3.2 + i * 2.14), tone(WOOD, i), SOLID)
	end
	for _, x in { -2.4, 2.4 } do
		box(m, 1, 4.6, 1, top * C(x, 2.7, 0), BEAM)
	end
	box(m, 7.4, 0.6, 0.8, top * C(0, 5.1, 0), BEAM)
	box(m, 6, 0.6, 0.6, top * C(0, 2.8, 0), IRON)
	box(m, 0.8, 3.8, 2.2, top * C(0, 2.8, 0), RGB(120, 84, 60))
	box(m, 0.8, 2.2, 3.8, top * C(0, 2.8, 0), RGB(120, 84, 60))
	box(m, 1.1, 1.2, 1.2, top * C(0, 2.8, 0), IRON)
	roof(m, top, 8, 6, 4.6, { RGB(138, 84, 62), RGB(124, 74, 56), RGB(150, 95, 70) }, 1.2)
	-- Cuerda y cuba con mineral.
	box(m, 0.3, 13, 0.3, cf * C(0, 2.4 + H - 5.8, -1.9), RGB(196, 176, 134), SOFT)
	local tub = cf * C(0, 9, -1.9)
	planks(m, tub * C(0, 0, 0), 3.4, 2.6, 3.2, 3)
	box(m, 3.8, 0.4, 3.6, tub * C(0, 0.5, 0), IRON)
	box(m, 3.8, 0.4, 3.6, tub * C(0, 2.2, 0), IRON)
	for i = 0, 3 do
		box(m, 1.2, 1.2, 1.2, tub * C(-0.7 + i % 2 * 1.4, 2.8 + i % 2 * 0.2, -0.7 + math.floor(i / 2) * 1.4), i % 2 == 0 and RGB(206, 168, 74) or STONE[3])
	end
	return m
end

-- Puente de tablas con pilas de piedra y barandilla. Va de a hacia b (misma altura).
function Props.bridge(parent, a, b, width)
	local m = newModel(parent, "Puente")
	local length = (b - a).Magnitude
	local cf = CFrame.lookAt(a, b) -- -Z = hacia b
	local n = math.round(length / 1.6)
	for _, s in { -1, 1 } do
		box(m, 1, 1.2, length + 2, cf * C(s * (width / 2 - 1.4), -0.4, -length / 2), BEAM, SOLID)
	end
	for i = 0, n - 1 do
		local step = length / n
		box(m, width + i % 3 * 0.5, 0.45, step - 0.14, cf * C(0, 0.42, -step * (i + 0.5)), tone(WOOD, i), SOLID)
	end
	for _, s in { -1, 1 } do
		local posts = math.round(length / 7)
		for i = 0, posts do
			local at = cf * C(s * (width / 2 - 0.2), 0, -length * i / posts)
			box(m, 1.1, 5, 1.1, at * C(0, 2, 0), BEAM, SOLID)
			box(m, 1.5, 0.4, 1.5, at * C(0, 4.6, 0), light(BEAM, 0.16))
		end
		box(m, 0.6, 0.6, length, cf * C(s * (width / 2 - 0.2), 3.9, -length / 2), WOOD[3], SOLID)
		box(m, 0.5, 0.5, length, cf * C(s * (width / 2 - 0.2), 2.3, -length / 2), WOOD[1], SOLID)
		for _, t in { 0.38, 0.62 } do
			masonry(m, cf * C(s * (width / 2 - 1.4), -5, -length * t), 2.6, 4, 2.6, 2, 2)
		end
	end
	return m
end

-- Puerta de una zona: dos pilares de piedra y madera con tejadillo y cartel colgado.
-- cf mira hacia fuera (a quien llega). Devuelve el cartel.
function Props.gate(parent, cf, width, text)
	local m = newModel(parent, "Puerta")
	for _, s in { -1, 1 } do
		masonry(m, cf * C(s * width / 2, 0, 0), 3.6, 4.4, 3.6, 3, 2)
		box(m, 4.2, 0.5, 4.2, cf * C(s * width / 2, 4.6, 0), light(STONE[3], 0.06))
		box(m, 1.8, 11, 1.8, cf * C(s * width / 2, 9.5, 0), BEAM, SOLID)
		box(m, 0.8, 8, 2, cf * C(s * width / 2, 9.4, 0), light(BEAM, 0.12), SOFT)
		for i = 0, 2 do -- escuadra
			box(m, 1, 1, 1.2, cf * C(s * (width / 2 - 1.4 - i), 11.8 + i, 0), light(BEAM, 0.08))
		end
		lantern(m, cf * C(s * width / 2, 4.85, -1.6), 0.5)
	end
	box(m, width + 4, 1.4, 1.6, cf * C(0, 14.6, 0), BEAM, SOLID)
	box(m, width + 4.4, 0.4, 2, cf * C(0, 15.5, 0), light(BEAM, 0.16))
	roof(m, cf, width + 2, 2.4, 16, { RGB(138, 84, 62), RGB(124, 74, 56), RGB(150, 95, 70) }, 1.4)
	return hangingSign(m, cf * C(0, 11.2, 0), width - 7, 3, text)
end

------------------------------------------------------------------ NATURALEZA
-- Hojas que se mecen con el viento: las mueve el cliente (PlantSway) girándolas un poco
-- alrededor de Pivot, el pie de la planta. Sway = cuántos grados como mucho.
function Props.sway(part, pivot, degrees)
	part:SetAttribute("Pivot", pivot)
	part:SetAttribute("Sway", degrees)
	part:AddTag("Sway")
	return part
end

local OAK = { RGB(98, 134, 72), RGB(112, 148, 80), RGB(86, 122, 66), RGB(128, 150, 76) }
local PINE = { RGB(70, 106, 78), RGB(62, 96, 72), RGB(80, 116, 82) }

-- Árbol grande de copa ancha, en varias alturas.
function Props.oak(m, pos, rng, k)
	k = k or 1
	local leaf = OAK[rng:NextInteger(1, #OAK)]
	local bark = RGB(108, 80, 58)
	local h = rng:NextInteger(8, 12) * k
	local cf = C(pos) * A(0, math.rad(rng:NextInteger(0, 3) * 90), 0)
	local function leaves(w, t, d, x, y, z, color)
		Props.sway(box(m, w * k, t * k, d * k, cf * C(x * k, h + y * k, z * k), color), pos, 1.1)
	end
	box(m, 2.6 * k, h, 2.6 * k, cf * C(0, h / 2, 0), bark, SOLID)
	box(m, 4 * k, 1.4 * k, 1.8 * k, cf * C(0, 0.7 * k, 0), dark(bark, 0.14), SOLID)
	box(m, 1.6 * k, 1 * k, 4.4 * k, cf * C(0.3, 0.5 * k, 0), dark(bark, 0.2))
	leaves(5, 1.2, 1.2, 3, -2.2, 0, bark)
	leaves(6, 3, 6, 6, -0.6, 0.6, dark(leaf, 0.08))
	leaves(13, 1.2, 12, 0, 0.4, 0, dark(leaf, 0.3))
	leaves(15, 3.6, 13, 0, 2.6, 0, dark(leaf, 0.1))
	leaves(11, 3.4, 11, -0.8, 6, 0.6, leaf)
	leaves(6, 2.4, 6.4, -1, 8.8, 0, light(leaf, 0.1))
	leaves(5, 3, 5, -6, 4.4, -4, leaf)
	leaves(4.4, 2.4, 4.4, 4.6, 5.4, 5, light(leaf, 0.06))
end

function Props.pine(m, pos, rng, k)
	k = k or 1
	local leaf = PINE[rng:NextInteger(1, #PINE)]
	local bark = RGB(96, 72, 54)
	box(m, 2 * k, 5 * k, 2 * k, C(pos + V(0, 2.5 * k, 0)), bark, SOLID)
	box(m, 3 * k, 0.8 * k, 3 * k, C(pos + V(0, 0.4 * k, 0)), dark(bark, 0.15))
	local y = 4 * k
	for i = 0, 4 do
		local w = (10 - i * 1.9) * k
		Props.sway(box(m, w, 1.5 * k, w, C(pos + V(0, y + 0.75 * k, 0)), dark(leaf, 0.2 - i * 0.02)), pos, 0.9)
		Props.sway(box(m, w - 2 * k, 1.9 * k, w - 2 * k, C(pos + V(0, y + 2.4 * k, 0)), light(leaf, i * 0.03)), pos, 0.9)
		y += 3.1 * k
	end
end

-- Peñasco de tres bloques con la cara de arriba más clara y musgo.
function Props.boulder(m, pos, rng, s)
	local cf = C(pos) * A(0, math.rad(rng:NextInteger(0, 3) * 90), 0)
	local stone = STONE[rng:NextInteger(1, 3)]
	box(m, s, s * 0.7, s * 0.8, cf * C(0, s * 0.3, 0), stone, SOLID)
	box(m, s * 0.7, s * 0.3, s * 0.6, cf * C(-s * 0.06, s * 0.78, 0), light(stone, 0.1), SOLID)
	box(m, s * 0.55, s * 0.4, s * 0.5, cf * C(s * 0.6, s * 0.18, s * 0.2), dark(stone, 0.1), SOLID)
	box(m, s * 0.4, s * 0.12, s * 0.34, cf * C(-s * 0.1, s * 0.97, s * 0.04), RGB(112, 138, 84), SOFT)
end

function Props.bush(m, pos, rng)
	local leaf = OAK[rng:NextInteger(1, #OAK)]
	local cf = C(pos) * A(0, math.rad(rng:NextInteger(0, 3) * 90), 0)
	for _, b in { { 4.4, 1.8, 3.4, 0, 0.9, 0, dark(leaf, 0.16) }, { 3, 1.4, 2.6, -0.4, 2.4, 0.1, leaf }, { 2, 1.8, 2, 2.2, 0.9, 1, light(leaf, 0.06) } } do
		Props.sway(box(m, b[1], b[2], b[3], cf * C(b[4], b[5], b[6]), b[7]), pos, 2.5)
	end
end

-- Matas de hierba alta y grupos de flores: rompen el suelo liso sin estorbar.
function Props.tuft(m, pos, rng, flowers)
	local grass = RGB(122, 156, 82)
	for i = 0, 3 do
		local h = 0.9 + rng:NextNumber() * 1.1
		local foot = pos + V(rng:NextNumber(-1.5, 1.5), 0, rng:NextNumber(-1.5, 1.5))
		Props.sway(box(m, 0.4, h, 0.4, C(foot + V(0, h / 2, 0)), i % 2 == 0 and grass or light(grass, 0.12), SOFT), foot, 7)
	end
	if flowers then
		for _ = 1, 3 do
			local at = pos + V(rng:NextNumber(-2, 2), 0, rng:NextNumber(-2, 2))
			Props.sway(box(m, 0.25, 1.2, 0.25, C(at + V(0, 0.6, 0)), dark(grass, 0.15), SOFT), at, 6)
			Props.sway(box(m, 0.8, 0.5, 0.8, C(at + V(0, 1.4, 0)), flowers, SOFT), at, 6)
			Props.sway(box(m, 0.35, 0.3, 0.35, C(at + V(0, 1.75, 0)), RGB(226, 190, 104), SOFT), at, 6)
		end
	end
end

-- Tronco caído con corteza, corte claro y musgo.
function Props.log(m, cf, length)
	local bark = RGB(106, 80, 58)
	box(m, length, 1.9, 1.5, cf * C(0, 0.95, 0), bark, SOLID)
	box(m, length - 0.5, 1.4, 2, cf * C(0, 0.95, 0), dark(bark, 0.1), SOLID)
	box(m, length + 0.3, 1.1, 1, cf * C(0, 0.95, 0), RGB(198, 168, 122))
	box(m, length * 0.4, 0.3, 1.2, cf * C(-length * 0.15, 1.95, 0), RGB(112, 138, 84), SOFT)
	box(m, 0.8, 1.8, 0.8, cf * C(length * 0.25, 2.2, 0), bark)
end

function Props.stump(m, pos)
	local bark = RGB(106, 80, 58)
	box(m, 3, 1.6, 3, C(pos + V(0, 0.8, 0)), bark, SOLID)
	box(m, 3.8, 0.6, 1.4, C(pos + V(0, 0.3, 0)), dark(bark, 0.15))
	box(m, 2.4, 0.3, 2.4, C(pos + V(0, 1.7, 0)), RGB(198, 168, 122))
	box(m, 1.2, 0.2, 1.2, C(pos + V(0, 1.9, 0)), RGB(176, 144, 100))
end

------------------------------------------------------------------ AGRUPAR Y PLANTAR
-- Modelo con el atributo Objeto: MapCheck comprueba que no se meta en otros.
function Props.group(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m:SetAttribute("Objeto", true)
	m.Parent = parent
	return m
end

for key, name in {
	barrel = "Barril", crate = "Caja", sack = "Saco", pot = "Maceta", bench = "Banco", lamp = "Farola", fence = "Valla",
	signpost = "Poste", board = "Tablon", drillShop = "Tienda", robotShop = "Tienda", sellShop = "Tienda", sellStand = "Puesto",
	headframe = "Torre", bridge = "Puente", oak = "Roble", pine = "Pino", boulder = "Penasco", bush = "Arbusto", tuft = "Mata",
	log = "Tronco", stump = "Tocon",
} do
	local make = Props[key]
	Props[key] = function(parent, ...)
		return make(Props.group(parent, name), ...)
	end
end

-- Huecos que pide cada planta: { ancho, desde, hasta } por unidad de tamaño.
local ROOM = {
	oak = { { 4.4, 0.4, 6 }, { 17, 5.6, 21 } }, pine = { { 3.2, 0.4, 4 }, { 10.4, 3.8, 20 } },
	bush = { { 5.6, 0.4, 3.4 } }, boulder = { { 1.8, 0.1, 1 } }, log = { { 10.4, 0.4, 3 } },
	stump = { { 4.2, 0.4, 2.2 } }, tuft = { { 4.4, 0.4, 2.2 } },
}

-- Planta solo si hay sitio: nada dentro de otra cosa, ni copas metidas en una ladera.
-- what = función de aquí; extra = tamaño (árboles, peñascos) o color de las flores.
function Props.plant(what, parent, pos, rng, extra)
	local k = type(extra) == "number" and extra or 1
	for _, r in ROOM[what] do
		local h = (r[3] - r[2]) * k
		if #workspace:GetPartBoundsInBox(C(pos + V(0, r[2] * k + h / 2, 0)), V(r[1] * k, h, r[1] * k)) > 0 then
			return false
		end
	end
	if what == "log" then
		Props.log(parent, C(pos) * A(0, math.rad(rng:NextInteger(0, 1) * 90), 0), 9)
	elseif what == "stump" then
		Props.stump(parent, pos)
	else
		Props[what](parent, pos, rng, extra)
	end
	return true
end

return Props
