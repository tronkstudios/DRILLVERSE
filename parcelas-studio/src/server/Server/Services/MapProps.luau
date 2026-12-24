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

-- Puesto de la Mochila, al lado del taller (josemi, 19-12: «para mejorarte la mochila [...] al 100 %»):
-- mostrador con una mochila gigante detrás y dos pequeñas encima (se ve que crece), toldo a rayas y el
-- cartel MOCHILA en el tejado. Su aviso abre la tienda de TALADROS, donde está la mejora Mochila; el
-- atributo AbrirEn (en el mostrador y en el aviso) pide la pestaña de mejoras. El precio y la compra
-- siguen en el servidor (GameService), como en la tienda.
local function backpackStand(parent, cf)
	local k = newModel(parent, "PuestoMochila")
	box(k, 10.4, 0.5, 8.6, cf * C(0, 0.25, 0.4), STONE[2], SOLID)
	for i = 0, 4 do
		box(k, 1.98, 0.4, 8.2, cf * C(-4 + i * 2, 0.65, 0.4), tone(WOOD, i), SOLID)
	end
	local floor = cf * C(0, 0.85, 0)
	local counter = addCounter(k, floor * C(0, 0, -1.8), 7)
	counter.Name = "MostradorMochila"
	-- Postes y toldo a rayas naranja y crema, más bajo por delante, con su faldón.
	for _, x in { -4.2, 4.2 } do
		post(k, floor * C(x, 0, -3.2), 7.4, 0.8)
		post(k, floor * C(x, 0, 3.6), 8.8, 0.8)
	end
	local cloth = { RGB(236, 140, 60), RGB(246, 234, 206) }
	for i = 0, 4 do
		for j = 0, 3 do
			box(k, 2.05, 0.35, 2.3, floor * C(-4.1 + i * 2.05, 9.05 - j * 0.45, 3.5 - j * 2.2), cloth[i % 2 + 1], SOLID)
		end
	end
	box(k, 10.6, 0.8, 0.3, floor * C(0, 7.35, -4.25), cloth[1], { Name = "ToldoMochila" })
	for i = 0, 4 do
		box(k, 1.4, 0.6, 0.28, floor * C(-4.1 + i * 2.05, 6.7, -4.25), cloth[(i + 1) % 2 + 1])
	end
	-- La mochila gigante, sobre una caja detrás del mostrador.
	local bag = floor * C(0, 0, 1.6)
	local orange = RGB(226, 128, 56)
	box(k, 3.6, 1.6, 2.6, bag * C(0, 0.8, 0), dark(WOOD[1], 0.2), SOLID)
	box(k, 4.2, 4.6, 2.6, bag * C(0, 3.9, 0), orange, SOLID)
	box(k, 4.4, 1.3, 2.9, bag * C(0, 6.3, 0.1), dark(orange, 0.15), SOLID)
	box(k, 4, 1.6, 0.4, bag * C(0, 5.5, -1.45), dark(orange, 0.15))
	box(k, 0.9, 0.9, 0.3, bag * C(0, 4.9, -1.7), RGB(236, 196, 80))
	box(k, 3, 2, 0.7, bag * C(0, 3.1, -1.6), light(orange, 0.12))
	box(k, 2.6, 0.18, 0.1, bag * C(0, 3.95, -1.98), dark(orange, 0.4))
	for _, s in { -1, 1 } do
		box(k, 0.7, 2.4, 1.9, bag * C(s * 2.4, 3.4, 0), light(orange, 0.06))
		box(k, 0.5, 4.2, 0.3, bag * C(s * 1.3, 4.2, 1.4), dark(orange, 0.35))
	end
	box(k, 1.6, 0.5, 0.5, bag * C(0, 7.2, 0), dark(orange, 0.3))
	-- Dos mochilas pequeñas encima del mostrador: la de ahora y la siguiente.
	for i, s in { { -2.5, 0.75, RGB(110, 180, 90) }, { 2.4, 1, RGB(80, 140, 220) } } do
		local at = floor * C(s[1], 3.9, -1.8) * A(0, (i - 1.5) * 0.5, 0)
		local u = s[2]
		box(k, 1.3 * u, 1.5 * u, 0.9 * u, at * C(0, 0.75 * u, 0), s[3])
		box(k, 1.4 * u, 0.45 * u, 1 * u, at * C(0, 1.45 * u, 0.04), dark(s[3], 0.15))
		box(k, 0.9 * u, 0.6 * u, 0.3 * u, at * C(0, 0.55 * u, -0.5 * u), light(s[3], 0.12))
	end
	-- Cartel en el tejado, que se ve desde lejos.
	local top = floor * C(0, 10.7, 0.9)
	for _, x in { -2.6, 2.6 } do
		box(k, 0.4, 2.6, 0.4, top * C(x, -1.25, 0.3), BEAM)
	end
	local board = box(k, 7.2, 2.1, 0.5, top, WOOD[2], { Name = "CartelMochila" })
	box(k, 7.6, 0.35, 0.7, top * C(0, 1.2, 0), cloth[1])
	box(k, 7.6, 0.3, 0.7, top * C(0, -1.18, 0), dark(BEAM, 0.1))
	Models.writeOn(board, "MOCHILA", RGB(255, 246, 226))
	-- Aviso: abre la tienda de TALADROS en la pestaña de mejoras.
	counter:SetAttribute("Shop", "Drills")
	counter:SetAttribute("AbrirEn", "Upgrade")
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Mejorar mochila"
	prompt.ObjectText = "Mochila"
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 12
	prompt.RequiresLineOfSight = false
	prompt:SetAttribute("AbrirEn", "Upgrade")
	prompt.Parent = counter
	return k, counter
end
Props.backpackStand = backpackStand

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
	backpackStand(m, cf * C(-20.5, 0, -3))
	return m, counter
end

-- Banco de pruebas. Las piezas están fijas en el mostrador mientras el robot saluda.
function Props.drillStand(parent, at, id)
	local rack = Instance.new("Model")
	rack.Name = "Banco_" .. id
	local color = if id=="Topo" then RGB(255,184,63) else RGB(69,240,244)
	local navy, edge = RGB(22,33,52), RGB(56,76,97)
	local lamp = {Material=Enum.Material.Neon,CastShadow=false,CanQuery=false,CanTouch=false}
	local finish = {Material=Enum.Material.Metal,CastShadow=false,CanQuery=false,CanTouch=false}
	local function disc(w,h,y,tint,material)
		local p=box(rack,h,w,w,at*C(0,y,0)*A(0,0,math.pi/2),tint,material)
		p.Shape=Enum.PartType.Cylinder
		return p
	end
	disc(3.43,0.12,0.06,navy,finish)
	disc(3.37,0.055,0.143,color,lamp)
	disc(3.28,0.07,0.205,edge,finish)
	disc(2.83,0.035,0.23,navy,finish)
	for j=-1,1,2 do
		box(rack,0.26,0.42,0.44,at*C(j*1.53,0.19,-0.48),navy,finish)
		box(rack,0.19,0.078,0.36,at*C(j*1.53,0.43,-0.48),color,lamp)
		for i=0,2 do
			box(rack,0.12,0.035,0.29,at*C(j*(0.6+i*0.22),0.254,-1.15)*A(0,j*0.36,0),color,lamp)
		end
	end
	local plaque=box(rack,3.55,0.62,0.16,at*C(0,-0.2,-1.97),navy,finish)
	Models.writeOn(plaque, if id=="Topo" then "Topo Mecánico" else "Minibot",color)
	for _,g in plaque:GetChildren() do
		if g:IsA("SurfaceGui") then g.MaxDistance=38 g.PixelsPerStud=80 end
	end
	for _,sign in {-1,1} do
		box(rack,0.085,0.52,0.19,at*C(sign*1.86,-0.2,-1.97),color,lamp)
	end
	local arm=box(rack,0.36,4.52,0.25,at*C(0,2.26,1.58),navy,finish)
	box(rack,3.35,0.22,0.4,arm.CFrame*C(0,2.15,0),edge,finish)
	local strip=box(rack,2.96,0.09,0.32,arm.CFrame*C(0,1.999,-0.03),color,lamp)
	local light=Instance.new("PointLight")
	light.Color=color:Lerp(Color3.new(1,1,1),0.54)
	light.Range=6
	light.Brightness=1.55
	light.Shadows=false
	light.Parent=strip
	rack.Parent=parent
	return rack
end

function Props.robotShop(parent, cf)
	local m = newModel(parent, "Robots")
	local roofs = { RGB(92, 108, 118), RGB(82, 96, 106), RGB(104, 120, 130) }
	local floor = house(m, cf, { w = 26, d = 18, h = 12, title = "ROBOTS", roof = roofs, paint = RGB(128, 98, 74) })
	local counter = addCounter(m, floor * C(0, 0, -5), 17)
	for i, id in { "Minibot", "Topo" } do
		local at = floor * C(-5 + (i - 1) * 4.6, 3.9, -5)
		Props.drillStand(m, at, id)
		Models.minerDisplay(m, id, at * C(0,0.25,0) * A(0,math.rad(if i==1 then 12 else -12),0), 0.8)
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
	Models.minerDisplay(m, "Dron", bench * C(0, 3.48, 0), 0.8)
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

------------------------------------------------------------------ SENDEROS
-- Sendero de verdad (josemi, 19-12: «caminitos bien hechos, como si fuese un sendero»): sigue una curva
-- suave por los puntos, con el borde de tierra oscura irregular, el centro más claro y pisado, losas de
-- piedra sueltas por el medio y tierra desmigada por fuera. Pocas piezas: tramos largos y una losa cada
-- 4 studs. points = Vector3 a ras de suelo; si el primero y el último coinciden, es un anillo.
-- Es todo de adorno: sin colisión, sin sombra y fuera de los raycasts (se anda por el suelo de debajo).
-- Cada capa va a su altura (borde +0,10, centro +0,16, losas +0,22): no parpadea donde se cruzan.
local TRAIL = {
	edge = RGB(132, 100, 68),
	worn = RGB(172, 138, 98),
	crumb = RGB(118, 90, 62),
	stones = { RGB(170, 162, 148), RGB(152, 146, 134), RGB(184, 176, 160) },
}
local FLAT = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
Props.TRAIL = TRAIL

-- Curva de Catmull-Rom por los puntos, muestreada cada medio stud. Devuelve la lista y si es anillo.
local function smooth(points)
	local P = table.clone(points)
	local closed = #P > 3 and (P[1] - P[#P]).Magnitude < 0.5
	if closed then
		table.remove(P)
	end
	local n = #P
	local function at(i)
		if closed then
			return P[(i - 1) % n + 1]
		elseif i < 1 then
			return P[1] * 2 - P[2]
		elseif i > n then
			return P[n] * 2 - P[n - 1]
		end
		return P[i]
	end
	local out = {}
	for i = 1, if closed then n else n - 1 do
		local p0, p1, p2, p3 = at(i - 1), at(i), at(i + 1), at(i + 2)
		local steps = math.max(2, math.ceil((p2 - p1).Magnitude / 0.5))
		for s = 0, steps - 1 do
			local t = s / steps
			local t2 = t * t
			table.insert(out, (p1 * 2 + (p2 - p0) * t + (p0 * 2 - p1 * 5 + p2 * 4 - p3) * t2 + (p1 * 3 - p0 - p2 * 3 + p3) * (t2 * t)) * 0.5)
		end
	end
	table.insert(out, if closed then P[1] else P[n])
	return out, closed
end

-- Recorrido por distancia: walk(d) -> punto y dirección (plana) a d studs del principio.
local function walker(dense)
	local acc = { 0 }
	for i = 2, #dense do
		acc[i] = acc[i - 1] + (dense[i] - dense[i - 1]).Magnitude
	end
	local j = 1
	local function walk(d)
		d = math.clamp(d, 0, acc[#dense])
		if d < acc[j] then
			j = 1
		end
		while j < #dense - 1 and acc[j + 1] < d do
			j += 1
		end
		local span = acc[j + 1] - acc[j]
		local p = dense[j]:Lerp(dense[j + 1], if span > 0 then (d - acc[j]) / span else 0)
		local dir = dense[j + 1] - dense[j]
		dir = V(dir.X, 0, dir.Z)
		return p, if dir.Magnitude > 1e-4 then dir.Unit else V(0, 0, -1)
	end
	return acc[#dense], walk
end

-- Una tira a lo largo del camino (tramos de step studs), de ancho width * (lo, hi), a la altura y.
local function strip(m, total, walk, rng, width, lo, hi, y, color, wander, closed)
	local step = math.clamp(width * 0.55, 3.5, 6)
	local n = math.max(1, math.round(total / step))
	step = total / n
	local made = 0
	for k = 0, n - 1 do
		local a = walk(k * step)
		local b = walk((k + 1) * step)
		local dir = V(b.X - a.X, 0, b.Z - a.Z)
		if dir.Magnitude > 0.05 then
			local w = width * rng:NextNumber(lo, hi)
			if not closed and (k == 0 or k == n - 1) then
				w *= 0.9
			end
			local side = V(-dir.Z, 0, dir.X).Unit * rng:NextNumber(-wander, wander)
			local mid = (a + b) / 2 + side
			local long = dir.Magnitude + 0.7 + width * 0.12 -- solapa lo justo para tapar las curvas
			box(m, w, 0.2, long, CFrame.lookAt(mid, mid + dir) * C(0, y - 0.1, 0), color, FLAT)
			made += 1
		end
	end
	return made
end

function Props.sendero(parent, points, width)
	width = width or 8
	if #points < 2 then
		return parent
	end
	local dense, closed = smooth(points)
	local total, walk = walker(dense)
	if total < 1 then
		return parent
	end
	local m = parent
	local rng = Random.new(math.floor(math.abs(points[1].X * 7.3 + points[1].Z * 13.1 + total * 3)))
	-- Tierra del borde (irregular) y centro pisado, que serpentea un poco.
	strip(m, total, walk, rng, width, 0.86, 1.0, 0.1, TRAIL.edge, 0.25, closed)
	strip(m, total, walk, rng, width, if width >= 12 then 0.56 else 0.5, if width >= 12 then 0.66 else 0.62, 0.16, TRAIL.worn, 0.4, closed)
	-- Remates redondeados en las puntas (no en los anillos).
	if not closed then
		for _, tip in { { 0, -1 }, { total, 1 } } do
			local p, dir = walk(tip[1])
			dir *= tip[2]
			local cf = CFrame.lookAt(p, p + dir)
			box(m, width * 0.66, 0.2, width * 0.34, cf * C(0, 0, -width * 0.17), TRAIL.edge, FLAT)
			box(m, width * 0.36, 0.2, width * 0.18, cf * C(0, 0.06, -width * 0.09), TRAIL.worn, FLAT)
		end
	end
	-- Losas de piedra por el medio (dos por fila en los anchos), sin acercarse a las puntas: ahí se
	-- juntan otros senderos.
	local keep = if closed then 0 else width * 0.7
	local gap = 3.2 + width * 0.08
	local row = 0
	for d = keep + gap * 0.5, total - keep, gap do
		row += 1
		local p, dir = walk(d + rng:NextNumber(-0.4, 0.4))
		local side = V(-dir.Z, 0, dir.X)
		local lanes = if width >= 12 then { -0.2, 0.2 } else { if row % 2 == 0 then 0.11 else -0.11 }
		for i, lane in lanes do
			local off = (lane + rng:NextNumber(-0.04, 0.04)) * width
			if width >= 12 and row % 2 == 0 then
				off += 0.07 * width * (if i == 1 then 1 else -1)
			end
			local at = p + side * off
			local turn = CFrame.lookAt(at, at + dir) * A(0, math.rad(rng:NextNumber(-32, 32)), 0)
			local sx, sz = rng:NextNumber(1.6, 2.7), rng:NextNumber(1.3, 2.2)
			local top = 0.21 + (row + i) % 2 * 0.02
			box(m, sx, 0.16, sz, turn * C(0, top - 0.08, 0), TRAIL.stones[(row * 2 + i) % #TRAIL.stones + 1], FLAT)
			if sx > 2.3 and rng:NextNumber() < 0.4 then -- una piedrecita pegada a las grandes
				box(m, 0.8, 0.16, 0.7, turn * C(sx * 0.5 + 0.35, top - 0.1, sz * 0.2), TRAIL.stones[(row + i) % #TRAIL.stones + 1], FLAT)
			end
		end
	end
	-- Tierra desmigada por fuera del borde, a un lado y a otro.
	local k = 0
	for d = keep + 2, total - keep, 5.5 do
		k += 1
		local p, dir = walk(d + rng:NextNumber(-1, 1))
		local side = V(-dir.Z, 0, dir.X) * (if k % 2 == 0 then 1 else -1)
		local at = p + side * (width / 2 + rng:NextNumber(0.1, 0.6))
		box(m, rng:NextNumber(0.9, 1.7), 0.14, rng:NextNumber(0.6, 1.2), CFrame.lookAt(at, at + dir) * A(0, math.rad(rng:NextNumber(-40, 40)), 0) * C(0, -0.01, 0), TRAIL.crumb, FLAT)
	end
	return m
end

------------------------------------------------------------------ ENTRADAS DEL CAMPAMENTO
-- Josemi (19-12): «el hub no está para picar, está para ir». Una entrada pequeña por zona que se
-- reconoce de lejos por su forma: un pedrusco enorme con musgo y un pico clavado (Pradera Pedrusca), una
-- colina de musgo con su cueva y setas gigantes (Bosque de Setas), un acantilado de arena con palmeras y
-- coral (Playa de Coral) y un frente de sillares con su grúa (Cantera Vieja). Abajo, un portal de luz
-- con «Viajar» (E); encima, el nombre en dos líneas y el dibujo de la zona (pieza 3:2 «CartelDibujado»).
--   Props.entrada(padre, cf, id) -> pieza «Viaje» (BosqueBuilder le pone Zona, la etiqueta y el aviso).
--   Devuelve nil si la zona no tiene entrada propia: entonces BosqueBuilder pone su arco de troncos.
-- cf = suelo bajo el centro del portal, mirando a -Z (al cruce). Ocupa unos 28 x 26 studs (de -14 a 14
-- de lado y de -8 a 17 de fondo); el sendero llega por delante y un umbral lo mete hasta el portal.
local NEON = Enum.Material.Neon
local DECO = { CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false }
local ENTRADAS = {
	{ glow = RGB(255, 200, 92), strip = RGB(214, 132, 70), dibujo = "minaPedrusco" }, -- luz de sol
	{ glow = RGB(196, 112, 255), strip = RGB(176, 86, 214), dibujo = "minaSeta" }, -- violeta de seta
	{ glow = RGB(80, 206, 255), strip = RGB(52, 160, 214), dibujo = "zonaPlaya" }, -- agua
	{ glow = RGB(255, 150, 64), strip = RGB(214, 120, 52), dibujo = "zonaCantera" }, -- ascua
}
local PORTAL_W, PORTAL_H = 7, 9.6 -- hueco del portal
local HOLE = { hw = PORTAL_W / 2, top = PORTAL_H, back = 1.2 } -- lo que se vacía en la mole
local NAME_W, NAME_H, NAME_Y = 13.2, 4.4, 13.2 -- tablón del nombre: ancho, alto y centro
local PIC_W, PIC_H = 7.2, 4.8 -- dibujo 3:2, encima del nombre
local PIC_Y = NAME_Y + NAME_H / 2 + 0.7 + (PIC_H + 0.8) / 2
local SIGN_Z = -1.85 -- plano del rótulo: la cara de cada mole va en -1,2, justo detrás

-- Parte el nombre en dos líneas lo más iguales posible («PRADERA / PEDRUSCA», «BOSQUE / DE SETAS»).
local function twoLines(text)
	local best, longest = text, math.huge
	for at in string.gmatch(text, "() ") do
		local a, b = string.sub(text, 1, at - 1), string.sub(text, at + 1)
		local len = math.max(utf8.len(a) or #a, utf8.len(b) or #b)
		if len < longest then
			best, longest = a .. "\n" .. b, len
		end
	end
	return best
end

-- Rótulo: el nombre en dos líneas (se lee a 80 studs) y, encima, el dibujo de la zona en una tabla 3:2
-- (etiqueta CartelDibujado: lo pinta el cliente cuando la imagen está en Shared/CartelesImagen; mientras,
-- es una tabla con su marco). cf = plano del rótulo a ras de suelo. La tabla del nombre se llama
-- «CartelEntrada»: el decorado de Navidad le cuelga una tira de luces debajo.
local function sign(m, cf, text, look)
	local y = NAME_Y
	box(m, NAME_W + 1, NAME_H + 1, 0.5, cf * C(0, y, 0.55), dark(BEAM, 0.3), SOLID)
	local face = box(m, NAME_W, NAME_H, 0.8, cf * C(0, y, 0), WOOD[2], { Name = "CartelEntrada", CanCollide = true })
	box(m, NAME_W + 1.4, 0.6, 1.2, cf * C(0, y + NAME_H / 2 + 0.5, 0.05), look.strip, SOLID)
	box(m, NAME_W + 0.9, 0.25, 1, cf * C(0, y + NAME_H / 2 + 0.92, 0.05), light(look.strip, 0.25), DECO)
	box(m, NAME_W + 1.4, 0.45, 1.1, cf * C(0, y - NAME_H / 2 - 0.5, 0.1), dark(BEAM, 0.1), SOLID)
	for _, s in { -1, 1 } do -- clavos en las esquinas
		for _, v in { -1, 1 } do
			box(m, 0.45, 0.45, 0.2, cf * C(s * (NAME_W / 2 - 0.55), y + v * (NAME_H / 2 - 0.55), -0.45), IRON, DECO)
		end
	end
	Models.writeOn(face, twoLines(text), RGB(255, 246, 226))
	box(m, PIC_W + 0.8, PIC_H + 0.8, 0.5, cf * C(0, PIC_Y, 0.45), dark(BEAM, 0.25), SOLID)
	local picture = box(m, PIC_W, PIC_H, 0.4, cf * C(0, PIC_Y, 0.05), WOOD[3], { Name = "CartelDibujo", CanCollide = true })
	picture:SetAttribute("Dibujo", look.dibujo)
	picture:SetAttribute("Cara", "Front")
	picture:AddTag("CartelDibujado")
	return face
end

-- Portal de luz en el hueco: fondo oscuro, la pieza «Viaje» y dos marcos más claros hacia dentro (del
-- color de la zona, sin llegar a blanco), chispas que salen hacia quien llega y una luz sin sombras.
local function portal(m, cf, color, name)
	local w, h = PORTAL_W, PORTAL_H
	box(m, w + 0.6, h + 0.3, 0.8, cf * C(0, h / 2, 1.4), dark(color, 0.72), SOLID)
	local pad = box(m, w, h, 0.3, cf * C(0, h / 2, 0.8), color, { Name = "Viaje", Material = NEON, Transparency = 0.35, CanCollide = false, CastShadow = false })
	box(m, w * 0.7, h * 0.76, 0.2, cf * C(0, h * 0.46, 0.6), light(color, 0.22), { Material = NEON, Transparency = 0.45, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	box(m, w * 0.38, h * 0.48, 0.2, cf * C(0, h * 0.42, 0.45), light(color, 0.45), { Material = NEON, Transparency = 0.5, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	local sparks = Instance.new("ParticleEmitter")
	sparks.Name = "Chispas"
	sparks.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	sparks.Color = ColorSequence.new(light(color, 0.4))
	sparks.LightEmission = 0.7
	sparks.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.4, 0.5), NumberSequenceKeypoint.new(1, 0) })
	sparks.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6), NumberSequenceKeypoint.new(0.3, 0.1), NumberSequenceKeypoint.new(1, 1) })
	sparks.Lifetime = NumberRange.new(1.2, 2.2)
	sparks.Rate = 5
	sparks.Speed = NumberRange.new(0.8, 1.8)
	sparks.SpreadAngle = Vector2.new(25, 25)
	sparks.EmissionDirection = Enum.NormalId.Front
	sparks.Parent = pad
	local lamp = Instance.new("PointLight")
	lamp.Color, lamp.Range, lamp.Brightness, lamp.Shadows = color, 14, 1, false
	lamp.Parent = pad
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "Viajar"
	prompt.ActionText = "Viajar"
	prompt.ObjectText = name
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 16
	prompt.RequiresLineOfSight = false
	prompt.Parent = pad
	return pad
end

-- Umbral: el sendero sigue hasta el portal (tierra pisada y tres losas), un pelo por encima del sendero
-- (borde +0,12, centro +0,18, losas +0,25). La cantera lleva raíles en vez de losas.
local function threshold(m, cf, rails)
	box(m, 6.6, 0.24, 8.6, cf * C(0, 0, -2.6), TRAIL.edge, FLAT)
	box(m, 4.4, 0.24, 8.2, cf * C(0, 0.06, -2.6), TRAIL.worn, FLAT)
	if rails then
		return
	end
	for i, p in { { -0.9, -5.8, 2.4, 1.7, 14 }, { 1, -3.3, 2.2, 1.6, -20 }, { -0.7, -0.9, 2.5, 1.8, 8 } } do
		box(m, p[3], 0.16, p[4], cf * C(p[1], 0.16 + i % 2 * 0.02, p[2]) * A(0, math.rad(p[5]), 0), TRAIL.stones[i], FLAT)
	end
end

-- Mancha de suelo casi redonda (radio r): seis losas cuadradas giradas de 15 en 15 grados y algo
-- descentradas, de dos tonos muy cercanos; el borde sale dentado y suave, sin puntas de estrella.
-- Quedan por debajo del sendero (+0,10) y del umbral.
local function blob(m, cf, colors, r)
	local side = r / 0.66
	for i = 1, 6 do
		local off = r * 0.07
		box(m, side * (0.95 + 0.05 * (i % 2)), 0.1, side * (1 - 0.05 * (i % 2)), cf * C(math.cos(i * 2.1) * off, -0.035 + i * 0.011, math.sin(i * 2.1) * off) * A(0, math.rad(i * 15), 0), colors[i % 2 + 1], FLAT)
	end
end

-- Pone la caja (x0..x1, y0..y1, z0..z1, en el marco cf) quitándole el hueco del portal: lo que queda a
-- los lados, encima y detrás del portal. grow agranda el hueco (el relleno de las juntas queda hundido
-- y no comparte cara con los sillares).
local function carved(m, cf, x0, x1, y0, y1, z0, z1, color, props, grow)
	local g = grow or 0
	local hw, top, back = HOLE.hw + g, HOLE.top + g, HOLE.back + g
	local function put(a0, a1, b0, b1, c0, c1)
		if a1 - a0 > 0.05 and b1 - b0 > 0.05 and c1 - c0 > 0.05 then
			box(m, a1 - a0, b1 - b0, c1 - c0, cf * C((a0 + a1) / 2, (b0 + b1) / 2, (c0 + c1) / 2), color, props)
		end
	end
	if y0 >= top or y1 <= 0 or x1 <= -hw or x0 >= hw or z0 >= back then
		put(x0, x1, y0, y1, z0, z1)
		return
	end
	put(x0, -hw, y0, y1, z0, z1)
	put(hw, x1, y0, y1, z0, z1)
	local a0, a1 = math.max(x0, -hw), math.min(x1, hw)
	put(a0, a1, top, y1, z0, z1)
	put(a0, a1, y0, math.min(y1, top), back, z1)
end

-- Mole redondeada por capas: cada capa son tres losas del mismo color (estrecha y honda, media, ancha
-- y corta); de lejos se ve redonda. layers = { { desde y, alto, ancho, frente z, fondo z }, ... };
-- colors va por capas (vetas). round = { mitad del ancho, cuánto se mete por delante y por detrás }.
local ROUND = { { 0.33, 0 }, { 0.42, 0.06 }, { 0.5, 0.18 } }
local FLAT_FRONT = { { 0.38, 0 }, { 0.46, 0.08 }, { 0.5, 0.2 } }
local function mound(m, cf, layers, colors, round)
	for i, L in layers do
		local d = L[5] - L[4]
		for _, s in round or ROUND do
			carved(m, cf, -L[3] * s[1], L[3] * s[1], L[1], L[1] + L[2], L[4] + d * s[2], L[5] - d * s[2], colors[(i - 1) % #colors + 1], SOLID)
		end
	end
end

-- Musgo sobre una capa: sus mismas tres losas un pelo más pequeñas, asomando 0,28 por encima.
local function mossOn(m, cf, L, color, round)
	local d = L[5] - L[4]
	for _, s in round or ROUND do
		box(m, L[3] * s[1] * 2 - 0.3, 0.4, d * (1 - 2 * s[2]) - 0.3, cf * C(0, L[1] + L[2] + 0.08, (L[4] + L[5]) / 2), color, DECO)
	end
end

-- La z de la cara delantera de una mole en (x, y), para pegar cosas en ella.
local function frontAt(layers, x, y, round)
	for _, L in layers do
		if y >= L[1] and y < L[1] + L[2] then
			for _, s in round or ROUND do
				if math.abs(x) <= L[3] * s[1] then
					return L[4] + (L[5] - L[4]) * s[2]
				end
			end
			return nil
		end
	end
	return nil
end

-- Piedra suelta de dos pisos (dos losas en cruz por piso).
local function stone(m, cf, w, h, d, colors)
	box(m, w, h * 0.6, d * 0.7, cf * C(0, h * 0.3, 0), colors[1], SOLID)
	box(m, w * 0.7, h * 0.6, d, cf * C(0, h * 0.3, 0), colors[1], SOLID)
	box(m, w * 0.66, h * 0.44, d * 0.56, cf * C(0, h * 0.78, 0), colors[2], SOLID)
	box(m, w * 0.48, h * 0.44, d * 0.76, cf * C(0, h * 0.78, 0), colors[2], SOLID)
end

-- Mata de hierba, con dos flores si se le da color.
local function tuft(m, cf, flower, grass)
	grass = grass or RGB(120, 170, 78)
	for i, b in { { -0.5, 1.4, 0.2 }, { 0.3, 1.8, -0.3 }, { 0.6, 1.2, 0.5 } } do
		box(m, 0.4, b[2], 0.4, cf * C(b[1], b[2] / 2, b[3]), if i == 2 then light(grass, 0.12) else grass, DECO)
	end
	if flower then
		for i, f in { { -1.1, -0.4 }, { 1, 0.8 } } do
			box(m, 0.25, 1.1, 0.25, cf * C(f[1], 0.55, f[2]), dark(grass, 0.15), DECO)
			box(m, 0.8, 0.45, 0.8, cf * C(f[1], 1.25, f[2]) * A(0, i * 0.6, 0), flower, DECO)
			box(m, 0.35, 0.3, 0.35, cf * C(f[1], 1.55, f[2]), RGB(250, 214, 96), DECO)
		end
	end
end

-- Viga entre dos puntos.
local function beam(m, a, b, size, color, props)
	box(m, size, size, (b - a).Magnitude, CFrame.lookAt((a + b) / 2, b), color, props)
end

------------------------------------------------------------------ 1 · PRADERA PEDRUSCA: el pedrusco
local ROCK = { RGB(160, 156, 146), RGB(148, 145, 137), RGB(170, 166, 155), RGB(152, 148, 140) }
local MOSS = { RGB(112, 160, 74), RGB(124, 172, 82), RGB(102, 148, 70) }
local BOULDER = { -- { desde y, alto, ancho, frente z, fondo z }
	{ 0, 3.6, 24, -3.4, 17 }, { 3.6, 3.6, 23.6, -3, 17 }, { 7.2, 3.4, 23.2, -2.2, 16.6 },
	{ 10.6, 4, 22.2, -1.2, 16.2 }, { 14.6, 4, 21, -1.2, 15.6 }, { 18.6, 3, 19.2, -1.2, 14.8 },
	{ 21.6, 2, 16.4, -0.4, 13.6 }, { 23.6, 1.6, 12.6, 1.4, 12 }, { 25.2, 1.2, 8.2, 3.6, 10.4 }, { 26.4, 0.8, 4.2, 5.6, 8.8 },
}

local function pedrusco(m, cf)
	mound(m, cf, BOULDER, ROCK)
	for i = 6, #BOULDER do
		mossOn(m, cf, BOULDER[i], MOSS[i % #MOSS + 1])
	end
	-- Bultos girados que rompen la silueta (a los lados y arriba, lejos del rótulo).
	for i, b in { { 4.6, 4.6, 6, -11.6, 2.3, 5, 0.3 }, { 4.4, 3.8, 5.2, 12.4, 1.9, 8, -0.25 }, { 6, 3, 5.4, -8.8, 20.6, 7, 0.2 }, { 4.6, 2.8, 4.6, 9.2, 19.2, 6.2, -0.35 } } do
		box(m, b[1], b[2], b[3], cf * C(b[4], b[5], b[6]) * A(0, b[7], 0), ROCK[i % #ROCK + 1], SOLID)
	end
	-- Grietas en los costados.
	for _, c in { { 2, -1, 0.72 }, { 3, 1, 0.3 }, { 4, 1, 0.7 }, { 5, -1, 0.42 } } do
		local L = BOULDER[c[1]]
		box(m, 0.2, L[2] - 0.8, 0.45, cf * C(c[2] * (L[3] / 2 + 0.02), L[1] + L[2] / 2, L[4] + (L[5] - L[4]) * c[3]), dark(ROCK[2], 0.22), DECO)
	end
	-- Jambas de piedra clara con capitel y basa: se ve que es una puerta.
	for _, s in { -1, 1 } do
		box(m, 1.2, PORTAL_H, 1.8, cf * C(s * 4, PORTAL_H / 2, -2.8), light(ROCK[3], 0.1), SOLID)
		box(m, 1.7, 0.6, 2.1, cf * C(s * 4.1, PORTAL_H - 0.1, -2.8), ROCK[2], SOLID)
		box(m, 1.8, 0.8, 2.2, cf * C(s * 4.1, 0.4, -2.8), ROCK[4], SOLID)
	end
	-- Un pico clavado en la cima: aquí se viene a picar.
	local base = cf * C(1.2, 27, 7.2) * A(0, 0.5, math.rad(-25))
	box(m, 0.45, 4.4, 0.45, base * C(0, 2.2, 0), RGB(150, 110, 72), SOLID)
	box(m, 3.4, 0.6, 0.6, base * C(0, 4.1, 0) * A(0, 0, math.rad(8)), IRON, SOLID)
	box(m, 1.2, 0.4, 0.4, base * C(1.9, 3.9, 0) * A(0, 0, math.rad(-12)), light(IRON, 0.2), DECO)
	-- Piedras sueltas, una losa y matas con flores al pie (fuera del sendero).
	stone(m, cf * C(-11.4, 0, -5.6) * A(0, 0.4, 0), 4.2, 3.2, 3.6, { ROCK[2], ROCK[3] })
	stone(m, cf * C(11, 0, -4.2) * A(0, -0.5, 0), 3.2, 2.4, 2.8, { ROCK[4], ROCK[1] })
	box(m, 2.4, 0.5, 2, cf * C(9.6, 0.25, -7.8) * A(0, 0.7, 0), ROCK[3], DECO)
	for i, t in { { -6.8, -5.2, RGB(250, 120, 140) }, { 7.4, -5.4, RGB(255, 236, 120) }, { -13.6, -1.2, nil }, { 13.6, 2.6, RGB(176, 140, 255) } } do
		tuft(m, cf * C(t[1], 0, t[2]) * A(0, i * 0.7, 0), t[3])
	end
end

------------------------------------------------------------------ 2 · BOSQUE DE SETAS: la cueva
local HILL = { -- tres capas de roca (la boca de la cueva) y el resto, musgo
	{ 0, 3.2, 25, -3, 15.6 }, { 3.2, 3.2, 24, -2.6, 15.2 }, { 6.4, 3.4, 22.6, -2, 14.6 },
	{ 9.8, 3.4, 21, -1.2, 14 }, { 13.2, 3.4, 18.8, -1.2, 13 }, { 16.6, 2.8, 15.6, -1.2, 11.8 },
	{ 19.4, 2.4, 12.4, -1.2, 10.6 }, { 21.8, 1.4, 7.6, 1.4, 8.6 },
}
local HILL_COLORS = {
	RGB(100, 108, 96), RGB(90, 98, 88), RGB(108, 116, 102), -- roca
	RGB(84, 140, 96), RGB(96, 154, 106), RGB(78, 130, 92), RGB(92, 148, 102), RGB(100, 158, 110), -- musgo
}

local function setas(m, cf)
	local Setas = require(script.Parent.SetasGigantes)
	blob(m, cf * C(0, 0, 3), { RGB(96, 150, 84), RGB(92, 144, 82) }, 15)
	mound(m, cf, HILL, HILL_COLORS)
	for i = 4, #HILL do
		mossOn(m, cf, HILL[i], light(HILL_COLORS[i], 0.1))
	end
	-- Boca de la cueva: raíces a los lados y musgo que cuelga del borde de arriba.
	for _, s in { -1, 1 } do
		box(m, 0.6, 5.4, 0.6, cf * C(s * 4.5, 2.5, -3.2) * A(0, 0, math.rad(s * -14)), RGB(110, 82, 60), DECO)
		box(m, 0.5, 3.6, 0.5, cf * C(s * 5.6, 5.4, -2.75) * A(0, 0, math.rad(s * -30)), RGB(98, 72, 52), DECO)
	end
	for i, x in { -3, -1.8, -0.5, 0.8, 2, 3.1 } do
		local long = 0.8 + (i * 7 % 4) * 0.35
		box(m, 0.45, long, 0.2, cf * C(x, PORTAL_H - long / 2 + 0.15, -2.05), if i % 2 == 0 then RGB(72, 124, 84) else RGB(88, 142, 96), DECO)
	end
	-- Motas de luz en la roca y el musgo (a los lados del rótulo).
	for i, g in { { -9.4, 4.2 }, { 8.6, 2.2 }, { -6.6, 7.6 }, { 9.2, 11.8 }, { -8.6, 14.8 }, { 7.6, 18.2 } } do
		local z = frontAt(HILL, g[1], g[2])
		if z then
			box(m, 0.6, 0.6, 0.2, cf * C(g[1], g[2], z - 0.05), if i % 2 == 0 then RGB(120, 255, 220) else RGB(255, 150, 230), { Material = NEON, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
		end
	end
	-- Setas gigantes a los lados (se ven por encima de la colina), setitas arriba y al pie.
	local rng = Random.new(2002)
	local function at(x, y, z)
		return (cf * C(x, y, z)).Position
	end
	Setas.make(m, at(-12.4, 0, -2.4), rng, { h = 18, r = 5.2, kind = "cupula", cap = RGB(222, 52, 52), spores = true })
	Setas.make(m, at(13.4, 0, -1.2), rng, { h = 13, r = 5, kind = "cono", cap = RGB(150, 84, 206), glow = RGB(255, 150, 230), light = true })
	Setas.make(m, at(-2, 23.2, 4.8), rng, { h = 3.2, r = 2, kind = "cupula", cap = RGB(60, 140, 226), glow = RGB(150, 210, 255) })
	Setas.make(m, at(4.6, 21.8, 3.6), rng, { h = 2.4, r = 1.6, cap = RGB(240, 176, 50) })
	Setas.make(m, at(-7, 19.4, 6.2), rng, { h = 2.2, r = 2.6, kind = "plana" })
	for i, s in { { -8.6, -5.6, 2.2, 1.2 }, { -6.4, -7, 1.5, 0.9 }, { 7.6, -5.8, 1.9, 1.1 }, { 9.6, -4.4, 2.6, 1.4 } } do
		Setas.make(m, at(s[1], 0, s[2]), rng, { h = s[3], r = s[4], kind = if i % 2 == 0 then "cono" else "cupula", glow = if i == 4 then RGB(120, 255, 220) else nil })
	end
	Setas.fireflies(m, at(0, 0, -2), RGB(200, 255, 140), 22)
end

------------------------------------------------------------------ 3 · PLAYA DE CORAL: el acantilado
local SAND = { RGB(246, 220, 160), RGB(240, 212, 150), RGB(250, 228, 172) }
local SANDSTONE = { RGB(224, 198, 152), RGB(206, 178, 134), RGB(234, 210, 166), RGB(214, 186, 142) }
local CLIFF = { -- vetas de arenisca, frente más plano que el pedrusco
	{ 0, 2.4, 21, -3, 12.4 }, { 2.4, 2.4, 20.6, -2.7, 12.2 }, { 4.8, 2.4, 20.2, -2.4, 12 }, { 7.2, 2.6, 19.8, -2, 11.8 },
	{ 9.8, 2.4, 19.2, -1.2, 11.4 }, { 12.2, 2.4, 18.6, -1.2, 11 }, { 14.6, 2.4, 17.8, -1.2, 10.6 },
	{ 17, 2.4, 16.6, -1.2, 10.2 }, { 19.4, 2.4, 14.6, -1.2, 9.6 }, { 21.8, 1, 11.4, 0, 8.6 },
}

-- Palmera de cubos, inclinada hacia out (vector plano), con hojas que caen y cocos.
local function palm(m, foot, out, height)
	local bark = { RGB(190, 140, 88), RGB(168, 122, 76) }
	local leaf = RGB(70, 182, 96)
	local n = math.round(height / 2.6)
	local top = foot
	for i = 0, n - 1 do
		local t = i / n
		local p = foot + out * (t * t * height * 0.2) + V(0, 1.3 + i * 2.6, 0)
		box(m, 1.9 - t * 0.6, 2.7, 1.9 - t * 0.6, C(p) * A(0, i * 0.3, 0), bark[i % 2 + 1], SOLID)
		top = p + V(0, 1.6, 0)
	end
	box(m, 2.6, 1.3, 2.6, C(top), dark(leaf, 0.1), DECO)
	for k = 0, 5 do
		local a = k * math.pi / 3 + 0.3
		local base = CFrame.lookAt(top, top + V(math.cos(a), 0, math.sin(a)))
		box(m, 1.8, 0.6, 4.4, base * C(0, 0.2, -2.5) * A(math.rad(8), 0, 0), light(leaf, 0.08), DECO)
		box(m, 1.4, 0.55, 3.8, base * C(0, -0.9, -6.1) * A(math.rad(-32), 0, 0), leaf, DECO)
	end
	for _, d in { V(0.9, -1.2, 0.5), V(-0.7, -1.1, -0.7) } do
		box(m, 1.1, 1.1, 1.1, C(top + d), RGB(120, 78, 44), DECO)
	end
end

-- Coral de ramas con la punta más clara (k = tamaño).
local function coral(m, cf, color, k)
	box(m, 3 * k, 0.7, 3 * k, cf * C(0, 0.35, 0), dark(color, 0.4), DECO)
	for i, b in { { 0, 4.4, 0 }, { 1.3, 3, 0.6 }, { -1.2, 2.6, -0.6 }, { 0.4, 2, -1.4 } } do
		box(m, k, b[2] * k, k, cf * C(b[1] * k, b[2] * k / 2 + 0.5, b[3] * k), if i % 2 == 0 then light(color, 0.2) else color, DECO)
		box(m, 1.4 * k, 0.8 * k, 1.4 * k, cf * C(b[1] * k, b[2] * k + 0.5 + 0.2 * k, b[3] * k), light(color, 0.4), DECO) -- punta, montada en la rama
	end
end

local function playa(m, cf)
	blob(m, cf * C(0, 0, 2), SAND, 15)
	mound(m, cf, CLIFF, SANDSTONE, FLAT_FRONT)
	-- Hierba de duna en la cima.
	for i, t in { { -3.6, 4.4 }, { 3.2, 6.2 }, { 0.4, 2.6 } } do
		tuft(m, cf * C(t[1], 22.8, t[2]) * A(0, i, 0), nil, RGB(170, 182, 92))
	end
	-- Charca de agua clara a un lado, con su orilla mojada y un coral dentro.
	local pool = cf * C(-9.4, 0, -4.8) * A(0, math.rad(12), 0)
	box(m, 7.4, 0.16, 5.4, pool * C(0, 0.01, 0), RGB(206, 182, 132), FLAT)
	box(m, 6, 0.18, 4, pool * C(0, 0.03, 0), RGB(72, 170, 220), { Material = Enum.Material.Glass, Transparency = 0.15, CanCollide = false, CanQuery = false, CanTouch = false, CastShadow = false })
	coral(m, pool * C(-1.2, -0.2, 0.6), RGB(150, 110, 255), 0.5)
	-- Corales en la arena, palmeras que se abren a los lados, estrellas y conchas.
	coral(m, cf * C(-5.8, 0, -6.4) * A(0, 0.5, 0), RGB(255, 110, 150), 0.8)
	coral(m, cf * C(7.4, 0, -4.4) * A(0, -0.4, 0), RGB(255, 170, 70), 0.75)
	coral(m, cf * C(12, 0, -0.6) * A(0, 1.1, 0), RGB(150, 110, 255), 0.6)
	palm(m, (cf * C(-11.8, 0, 3.6)).Position, (cf.RightVector * -0.85 + cf.LookVector * 0.45).Unit, 23)
	palm(m, (cf * C(11.4, 0, 5.4)).Position, (cf.RightVector * 0.9 + cf.LookVector * 0.35).Unit, 20)
	for i, s in { { 4.4, -6.6, RGB(255, 120, 70) }, { -13.4, -1.4, RGB(255, 196, 70) } } do
		local spot = cf * C(s[1], 0.14, s[2]) * A(0, i * 0.8, 0)
		box(m, 1.8, 0.2, 0.5, spot, s[3], DECO)
		box(m, 0.5, 0.2, 1.8, spot, s[3], DECO)
		box(m, 0.6, 0.3, 0.6, spot * C(0, 0.05, 0), light(s[3], 0.2), DECO)
	end
	for i, s in { { -4.6, -7.6 }, { 13.2, -3.4 } } do
		local spot = cf * C(s[1], 0.12, s[2]) * A(0, i, 0)
		box(m, 0.9, 0.3, 0.7, spot, RGB(252, 232, 226), DECO)
		box(m, 0.5, 0.35, 0.3, spot * C(0, 0.05, 0.25), RGB(244, 196, 190), DECO)
	end
end

------------------------------------------------------------------ 4 · CANTERA VIEJA: el frente de sillares
local CUT = { RGB(206, 192, 168), RGB(190, 176, 152), RGB(218, 204, 180), RGB(178, 164, 142) }
local QUARRY = { RGB(190, 172, 146), RGB(180, 162, 136), RGB(198, 182, 156) }
local FACE = { -- hiladas de sillares en tres gradas anchas y planas, como el frente de una cantera
	{ 0, 3.2, 26, -2.6, 14 }, { 3.2, 3.2, 26, -2.6, 14 }, { 6.4, 3.4, 26, -2.2, 14 },
	{ 9.8, 3.2, 20, -1.2, 11.6 }, { 13, 3.2, 20, -1.2, 11.6 }, { 16.2, 3.2, 20, -1.2, 11.6 },
	{ 19.4, 2.8, 13, -1.2, 8.6 },
}

-- Una hilada: sillares de tonos distintos con junta hundida (el relleno oscuro de detrás asoma en ellas).
local function course(m, cf, L, row)
	local y0, h, w, fz, bz = L[1], L[2], L[3], L[4], L[5]
	carved(m, cf, -w / 2 + 0.2, w / 2 - 0.2, y0 - 0.06, y0 + h - 0.06, fz + 0.3, bz - 0.3, dark(CUT[4], 0.35), SOLID, 0.12)
	local n = math.max(1, math.round(w / 3.6))
	local bw = w / n
	local shift = if row % 2 == 0 then bw / 2 else 0
	for c = 0, n do
		local a = math.max(-w / 2, -w / 2 + bw * c - shift)
		local b = math.min(w / 2, -w / 2 + bw * (c + 1) - shift)
		if b - a > 0.6 then
			carved(m, cf, a + 0.07, b - 0.07, y0 + 0.08, y0 + h, fz + ((c + row) % 3) * 0.1, bz - 0.15, CUT[(c * 3 + row * 2) % #CUT + 1], SOLID)
		end
	end
end

local function cantera(m, cf)
	blob(m, cf * C(0, 0, 2), QUARRY, 15)
	for row, L in FACE do
		course(m, cf, L, row)
	end
	-- Boca de mina: postes, cabecero y tornapuntas de madera.
	for _, s in { -1, 1 } do
		box(m, 1.4, PORTAL_H, 1.6, cf * C(s * (PORTAL_W / 2 + 0.55), PORTAL_H / 2, -2.9), BEAM, SOLID)
		box(m, 2, 0.8, 2, cf * C(s * (PORTAL_W / 2 + 0.55), 0.4, -2.9), dark(BEAM, 0.3), SOLID)
		box(m, 0.9, 3, 0.9, cf * C(s * (PORTAL_W / 2 - 0.7), PORTAL_H - 1.6, -2.9) * A(0, 0, math.rad(s * 40)), light(BEAM, 0.06), DECO)
	end
	box(m, PORTAL_W + 3.6, 0.8, 1.8, cf * C(0, PORTAL_H - 0.4, -2.9), BEAM, SOLID)
	-- Raíles que salen del portal (sobre el umbral) y una vagoneta con piedra a un lado.
	for i = 0, 3 do
		box(m, 4.4, 0.2, 0.8, cf * C(0, 0.24, -6.2 + i * 1.9), BEAM, FLAT)
	end
	for _, x in { -1.6, 1.6 } do
		box(m, 0.35, 0.25, 7.6, cf * C(x, 0.42, -3.2), RGB(86, 86, 94), FLAT)
	end
	local cart = cf * C(8.4, 0, -5.2) * A(0, math.rad(-12), 0)
	box(m, 4.2, 2.4, 3, cart * C(0, 1.9, 0), RGB(96, 98, 106), SOLID)
	box(m, 4.6, 0.4, 3.4, cart * C(0, 3.1, 0), RGB(72, 74, 82), DECO)
	for i, p in { { -1, 3.4, -0.4 }, { 0.8, 3.6, 0.5 }, { 0.2, 3.9, -0.3 } } do
		box(m, 1.4, 1.2, 1.3, cart * C(p[1], p[2], p[3]) * A(0, i, 0), CUT[i], DECO)
	end
	for _, x in { -1.3, 1.3 } do
		for _, z in { -1.6, 1.6 } do
			box(m, 0.9, 0.9, 0.4, cart * C(x, 0.6, z), RGB(40, 40, 46), DECO)
		end
	end
	-- Sillares sueltos con un pico clavado.
	local pile = cf * C(-8.4, 0, -5.4) * A(0, math.rad(14), 0)
	box(m, 3.4, 2.2, 2.6, pile * C(0, 1.1, 0), CUT[1], SOLID)
	box(m, 2.6, 1.8, 2.2, pile * C(1.9, 0.9, 1.4) * A(0, 0.3, 0), CUT[2], SOLID)
	box(m, 2.4, 1.8, 2, pile * C(-0.3, 3.1, 0.2) * A(0, -0.2, 0), CUT[3], SOLID)
	box(m, 0.4, 3.6, 0.4, pile * C(0.4, 5, 0) * A(0, 0, math.rad(-22)), RGB(150, 110, 72), DECO)
	box(m, 2.8, 0.5, 0.5, pile * C(1.1, 6.6, 0) * A(0, 0, math.rad(-22)), IRON, DECO)
	-- Grúa de madera en la grada del medio, subiendo un sillar por encima del dibujo.
	local foot = cf * C(8, 19.4, 3.6)
	box(m, 1.8, 0.6, 1.8, foot * C(0, 0.3, 0), dark(BEAM, 0.3), SOLID)
	box(m, 0.8, 9.6, 0.8, foot * C(0, 4.8, 0), BEAM, SOLID)
	local top, tip = (foot * C(0, 9, 0)).Position, (cf * C(-0.6, 30.2, 2.6)).Position
	beam(m, top, tip, 0.6, light(BEAM, 0.08), SOLID)
	beam(m, (foot * C(0, 4.8, 0)).Position, top:Lerp(tip, 0.55), 0.4, BEAM, DECO)
	local hang = (cf * C(-0.6, 25.4, 2.6)).Position
	beam(m, tip, hang + V(0, 0.8, 0), 0.15, RGB(196, 172, 120), DECO)
	box(m, 1.8, 1.6, 1.8, C(hang), CUT[3], DECO)
	-- Sillares sueltos en la grada de abajo, a un lado.
	box(m, 2.6, 1.8, 2.2, cf * C(-11.4, 10.7, 4) * A(0, 0.25, 0), CUT[2], SOLID)
	box(m, 2, 1.4, 1.8, cf * C(-11.2, 12.3, 4.4) * A(0, -0.3, 0), CUT[3], SOLID)
end

------------------------------------------------------------------ LA ENTRADA
local SCENES = { pedrusco, setas, playa, cantera }

function Props.entrada(parent, cf, id)
	local n = tonumber(id)
	local scene = n and SCENES[n]
	if not scene then
		return nil -- zona sin entrada propia: BosqueBuilder pone su arco de troncos
	end
	local Fields = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("Fields"))
	local name = if Fields[n] then Fields[n].name else tostring(id)
	local look = ENTRADAS[n]
	local m = Props.group(parent, "Entrada")
	m:SetAttribute("Entrada", n)
	scene(m, cf)
	sign(m, cf * C(0, 0, SIGN_Z), string.upper(name), look)
	threshold(m, cf, n == 4)
	return portal(m, cf, look.glow, name)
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
