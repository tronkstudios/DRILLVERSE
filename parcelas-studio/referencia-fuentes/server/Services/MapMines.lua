-- Valle de las minas privadas, al sur de la plaza: un camino de tierra sube serpenteando
-- entre laderas y cada parcela es una boca de mina excavada en la roca, a su altura.
-- Cada parcela mira al camino con su -Z local y guarda lo que usan PlotService y
-- MinerService: atributos Plot y Center, "NameSign" y "UpgradeCounter". El patio llano es
-- de 48 x 48 y queda PLOT_FLOOR por encima de Center; las rocas van en el medio.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Models = require(Shared.Models)
local Props = require(script.Parent.MapProps)
local Relief = require(script.Parent.MapRelief)
local World = require(Shared.Config.World)

local box, dark, light = Models.box, Models.dark, Models.light
local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local SOLID = { CanCollide = true }
local SOFT = { CastShadow = false }
local WOOD, STONE, BEAM, IRON = Props.WOOD, Props.STONE, Props.BEAM, Props.IRON
local ROCK = Relief.ROCK

local MapMines = {}
MapMines.BOUNDS = { -188, 140, 180, 568 } -- x0, z0, x1, z1

------------------------------------------------------------------ TRAZADO
-- Parcelas: centro x, z, altura del suelo y hacia dónde mira la entrada.
local PLOTS = {
	{ -64, 200, 2, V(1, 0, 0) }, { 88, 220, 4, V(-1, 0, 0) },
	{ -72, 276, 6, V(1, 0, 0) }, { 76, 300, 8, V(-1, 0, 0) },
	{ -104, 352, 10, V(1, 0, 0) }, { 56, 380, 12, V(-1, 0, 0) },
	{ -88, 432, 13, V(1, 0, 0) }, { 16, 496, 14, V(0, 0, -1) },
}
local HALF = 24
-- Mineral de los montones de cada parcela: todos apagados y distintos.
local ORES = {
	RGB(196, 118, 78), RGB(206, 168, 74), RGB(96, 96, 106), RGB(120, 158, 128),
	RGB(172, 112, 120), RGB(128, 150, 176), RGB(150, 124, 164), RGB(214, 196, 150),
}
-- Camino principal y ramal a cada boca: media anchura y puntos { x, z, altura }.
local ROAD = { { 0, 136, 0 }, { 0, 168, 0 }, { 20, 204, 2 }, { 24, 248, 4 }, { -2, 292, 6 }, { -28, 340, 9 }, { -20, 392, 11 }, { 8, 432, 13 }, { 16, 470, 14 } }
local PATHS = {
	{ 7, ROAD },
	{ 5, { { -40, 200, 2 }, { 18, 200, 2 } } }, { 5, { { 64, 220, 4 }, { 22, 220, 3 } } },
	{ 5, { { -48, 276, 6 }, { 8, 276, 5 } } }, { 5, { { 52, 300, 8 }, { -6, 300, 6 } } },
	{ 5, { { -80, 352, 10 }, { -28, 352, 9 } } }, { 5, { { 32, 380, 12 }, { -22, 380, 11 } } },
	{ 5, { { -64, 432, 13 }, { 8, 432, 13 } } },
}
for _, path in World.GATE.paths do -- ramal a la puerta del mundo abierto
	table.insert(PATHS, path)
end

-- Coordenadas del punto vistas desde la parcela: lado y fondo (+ = hacia la roca).
local function inPlot(p, x, z)
	local dx, dz, look = x - p[1], z - p[2], p[4]
	return -dx * look.Z + dz * look.X, -(dx * look.X + dz * look.Z)
end

local X0, Z0, X1, Z1 = table.unpack(MapMines.BOUNDS)

-- Altura y tipo de suelo de un punto del valle.
local function sample(x, z)
	local wobble = math.noise(x / 11, z / 11, 31.7)
	-- Sin costa: el valle acaba contra las montañas del borde (MapBorder).
	local edge = math.min(x - X0, X1 - x, Z1 - z)
	local coast = -100
	local beach = false

	local total, sum, near = 0, 0, math.huge
	local function add(d, h)
		local w = 1 / (d + 2) ^ 3
		total += w
		sum += w * h
		near = math.min(near, d)
	end
	local rise = 0 -- ladera que abraza cada mina por detrás y por los lados
	for _, p in PLOTS do
		local side, deep = inPlot(p, x, z)
		local u = math.abs(side)
		if u < 8 and deep >= HALF and deep < 40 then
			return p[3], "dirt2", 0 -- hueco de la galería
		elseif u < HALF + 4 and math.abs(deep) < HALF + (deep < 0 and 4 or 0) then
			return p[3], "dirt2", 0
		end
		add(math.max(0, math.max(u, math.abs(deep)) - HALF - 4), p[3])
		if deep >= HALF and u < HALF + 12 + wobble * 10 and deep < 62 + wobble * 12 then
			local step = deep < HALF + 4 and 12 or 16
			if deep >= 40 and wobble > -0.1 then
				step = 20
			end
			if u > HALF + 4 then
				step -= 4
			end
			rise = math.max(rise, p[3] + step)
		elseif deep > -2 + wobble * 8 and u < HALF + 14 + wobble * 8 then -- hombros laterales
			rise = math.max(rise, p[3] + (deep > 12 and 8 or 4))
		end
	end
	local kind, pathHeight
	for _, path in PATHS do
		local d, h = Relief.along(path[2], x, z)
		add(math.max(0, d - path[1] - 2), h)
		if d < path[1] + wobble * 2.6 then
			kind, pathHeight = "dirt", h
		end
		if d < path[1] + 4 then
			rise = 0 -- la ladera nunca tapa el camino
		end
	end
	if kind then
		return math.round(pathHeight), kind, 0
	elseif beach then
		return -3, math.noise(x / 30, z / 30, 8.8) > 0 and "sand" or "sand2", 0
	end

	-- Monte entre minas: sube al alejarse de lo llano y baja hacia la costa.
	local lift = math.clamp((near - 8) / 34, 0, 1) * (9 + 16 * (math.noise(x / 60, z / 60, 14.7) + 0.35))
	lift *= math.clamp((edge - coast + 10) / 26, 0.15, 1)
	if z < 170 then -- enlace llano con la plaza
		lift *= math.clamp((z - 140) / 30, 0, 1)
	end
	local height = math.round(sum / total) + math.max(0, math.floor(lift / 4)) * 4
	local crag = rise >= height + 4 and edge > coast + 4
	if rise > height then
		height = edge > coast + 10 and rise or math.max(height, rise - 8)
	end
	if edge - coast < 5 and z > 152 then
		height = math.min(height, 3) -- escalón hasta la playa
	end
	local patch = math.noise(x / 34, z / 34, 2.6)
	if crag and wobble > 0.22 then
		return height, patch > 0 and "crag" or "crag2", near + 4
	end
	return height, patch > 0.16 and "meadow" or patch < -0.2 and "grass2" or "grass", near
end

local grid

------------------------------------------------------------------ PIEZAS DE MINA
-- Montón de mineral: base de tierra, capas de piedras y trozos de color.
local function heap(m, cf, ore, k)
	k = k or 1
	m = Props.group(m, "Monton")
	box(m, 6 * k, 1.1 * k, 5 * k, cf * C(0, 0.5 * k, 0), dark(STONE[2], 0.16), SOLID)
	box(m, 4.4 * k, 1.1 * k, 6 * k, cf * C(0.2 * k, 0.5 * k, 0), dark(STONE[1], 0.12), SOLID)
	box(m, 4 * k, 1.3 * k, 3.6 * k, cf * C(0, 1.6 * k, 0), STONE[1], SOLID)
	for i, p in { { -1.6, 1.3, -1.8 }, { 1.4, 1.4, -1.9 }, { 0, 2.6, 0 }, { 1.8, 1.5, 1.4 }, { -1.5, 2.3, 0.8 }, { 0.6, 2.4, -1.1 }, { -2.5, 0.9, 1.6 } } do
		local s = (1.2 + i % 3 * 0.35) * k
		box(m, s, s, s, cf * C(p[1] * k, p[2] * k, p[3] * k) * A(0, math.rad(i * 25), 0), i % 2 == 0 and ore or light(ore, 0.14))
	end
end

-- Vagoneta de madera con herrajes, ruedas y carga.
local function wagon(m, cf, ore)
	m = Props.group(m, "Vagoneta")
	box(m, 4.4, 0.6, 6, cf * C(0, 1.5, 0), BEAM, SOLID)
	for _, z in { -1.8, 1.8 } do -- ejes y ruedas
		box(m, 4.4, 0.4, 0.4, cf * C(0, 1, z), IRON)
		for _, x in { -1.75, 1.75 } do
			box(m, 0.5, 1.5, 0.9, cf * C(x, 1, z), IRON)
			box(m, 0.54, 0.9, 1.5, cf * C(x, 1, z), IRON)
		end
	end
	for _, s in { -1, 1 } do
		Props.planks(m, cf * C(s * 2, 1.8, 0) * A(0, math.rad(90), 0), 6, 2.7, 0.5, 3)
		Props.planks(m, cf * C(0, 1.8, s * 2.8), 3.6, 2.7, 0.5, 3)
		box(m, 0.8, 3.2, 0.8, cf * C(2, 3.3, s * 2.9), IRON)
		box(m, 0.8, 3.2, 0.8, cf * C(-2, 3.3, s * 2.9), IRON)
		box(m, 0.7, 0.35, 6.4, cf * C(s * 2, 4.7, 0), IRON)
	end
	for i = 0, 5 do
		local s = 1.5 + i % 2 * 0.4
		box(m, s, s, s, cf * C(-0.8 + i % 2 * 1.6, 4.5 + i % 3 * 0.25, -1.8 + math.floor(i / 2) * 1.8) * A(0, math.rad(i * 20), 0), i % 2 == 0 and ore or light(ore, 0.15))
	end
end

-- Cuadro de entibado: dos pies, travesaño, cuñas y escuadras. hw = medio hueco.
local function timberSet(m, cf, hw, h, w)
	for _, s in { -1, 1 } do
		box(m, w + 0.7, 0.8, w + 0.7, cf * C(s * hw, 0.4, 0), STONE[2], SOLID)
		box(m, w, h, w, cf * C(s * hw, h / 2, 0), BEAM, SOLID)
		box(m, w * 0.4, h - 2, w + 0.16, cf * C(s * hw, h / 2, 0), light(BEAM, 0.12), SOFT)
		for i = 0, 2 do -- escuadra en escalera
			box(m, 0.8, 0.8, w * 0.8, cf * C(s * (hw - w / 2 - 0.4 - i * 0.7), h - 2.2 + i * 0.7, 0), light(BEAM, 0.08))
		end
		box(m, w + 0.5, 0.5, w + 0.5, cf * C(s * hw, h - 0.3, 0), WOOD[3])
	end
	box(m, hw * 2 + w + 1.8, w, w + 0.2, cf * C(0, h + w / 2, 0), BEAM, SOLID)
	box(m, hw * 2 + w + 2.2, 0.35, w + 0.6, cf * C(0, h + w + 0.1, 0), light(BEAM, 0.16))
	for _, s in { -1, 1 } do -- corte claro de los extremos
		box(m, 0.3, w * 0.7, w * 0.7, cf * C(s * (hw + w / 2 + 0.95), h + w / 2, 0), RGB(198, 168, 122))
	end
end

local function rails(m, cf, from, to)
	local length = to - from
	for i = 0, math.floor(length / 2.2) do
		box(m, 5.2, 0.4, 1, cf * C(0, 0.1, from + 0.6 + i * 2.2), WOOD[i % 3 + 1], SOFT)
	end
	for _, x in { -1.6, 1.6 } do
		box(m, 0.35, 0.5, length, cf * C(x, 0.5, (from + to) / 2), IRON, SOFT)
		box(m, 0.6, 0.16, length, cf * C(x, 0.8, (from + to) / 2), light(IRON, 0.25), SOFT)
	end
end

-- Puesto de mejoras: banco de herrero con tejadillo, yunque, plano y herramientas.
-- Su frente mira a -Z. Devuelve el mostrador.
local function workshop(m, cf, ore)
	m = Props.group(m, "Taller")
	local counter = Props.counter(m, cf * C(0, 0, -1.4), 9)
	for _, s in { -1, 1 } do
		Props.post(m, cf * C(s * 5.4, 0, -2.6), 9, 0.9)
		Props.post(m, cf * C(s * 5.4, 0, 3), 9, 0.9)
		box(m, 0.6, 0.7, 5.4, cf * C(s * 5.4, 8.2, 0.2), BEAM)
	end
	Props.masonry(m, cf * C(0, 0, 3.2), 10, 2.6, 1, 2, 2.6)
	Props.planks(m, cf * C(0, 2.6, 3.2), 9.8, 5.4, 0.6, 4)
	for i = -2, 2 do -- herramientas colgadas
		box(m, 0.3, 2.8, 0.3, cf * C(i * 1.8, 5.4, 2.6), WOOD[3], SOFT)
		box(m, i % 2 == 0 and 1.6 or 0.9, i % 2 == 0 and 0.4 or 0.9, 0.5, cf * C(i * 1.8, 6.7, 2.5), IRON, SOFT)
	end
	Props.roof(m, cf * C(0, 0, 0.2), 11, 5.6, 9.2, { RGB(122, 84, 62), RGB(110, 76, 57), RGB(134, 94, 70) }, 1.5)
	Props.hangingSign(m, cf * C(0, 7, -3.4), 8.6, 1.8, "MEJORAR MINA")
	-- Sobre el mostrador: plano extendido, muestras de mineral y martillo.
	local desk = cf * C(0, 3.9, -1.4)
	box(m, 3.4, 0.12, 2.2, desk * C(1.8, 0.1, 0), RGB(214, 202, 170), SOFT)
	for i, p in { { 1.2, 0.3, 1.6, 0.16 }, { 1.2, -0.5, 1.2, 0.16 }, { 2.6, 0, 0.16, 1.2 } } do
		box(m, p[3], 0.1, p[4], desk * C(p[1] + i * 0.05, 0.2, p[2]), RGB(92, 112, 128), SOFT)
	end
	for i = 0, 2 do
		box(m, 0.9, 0.9, 0.9, desk * C(-3.4 + i * 1.2, 0.45, 0.3) * A(0, i * 0.5, 0), ({ ore, RGB(206, 168, 74), RGB(128, 150, 176) })[i + 1])
	end
	box(m, 0.3, 0.3, 1.8, desk * C(-0.5, 0.2, -0.4), WOOD[3], SOFT)
	box(m, 1, 0.6, 0.6, desk * C(-0.5, 0.35, -1.2), IRON)
	-- Yunque sobre tocón, a un lado.
	local anvil = cf * C(-8, 0, -1)
	box(m, 2.2, 2, 2.2, anvil * C(0, 1, 0), WOOD[2], SOLID)
	box(m, 1.8, 0.2, 1.8, anvil * C(0, 2.1, 0), RGB(198, 168, 122))
	box(m, 1, 0.8, 1.2, anvil * C(0, 2.5, 0), IRON)
	box(m, 2.6, 0.8, 1.4, anvil * C(0, 3.2, 0), light(IRON, 0.12))
	box(m, 0.9, 0.5, 0.8, anvil * C(-1.6, 3.3, 0), light(IRON, 0.12))
	return counter
end

-- Arco de entrada: dos postes sobre piedra, viga y cartel del dueño colgado de cadenas.
local function entrance(m, cf)
	local plot = Props.group(m, "Entrada")
	for _, s in { -1, 1 } do
		Props.masonry(plot, cf * C(s * 10, 0, 0), 3.2, 2.6, 3.2, 2, 1.8)
		box(plot, 3.7, 0.4, 3.7, cf * C(s * 10, 2.8, 0), light(STONE[3], 0.06))
		box(plot, 1.7, 11.4, 1.7, cf * C(s * 10, 8.4, 0), BEAM, SOLID)
		box(plot, 0.7, 9, 1.86, cf * C(s * 10, 8, 0), light(BEAM, 0.12), SOFT)
		box(plot, 2.1, 0.5, 2.1, cf * C(s * 10, 5.4, 0), IRON, SOFT)
		for i = 0, 2 do
			box(plot, 0.9, 0.9, 1.1, cf * C(s * (8.6 - i * 0.9), 11.4 + i * 0.9, 0), light(BEAM, 0.08))
		end
		Props.lantern(plot, cf * C(s * 10, 3, -2.3), 0.5)
		box(plot, 1.6, 0.4, 1.4, cf * C(s * 10, 2.8, -2.3), STONE[2])
	end
	box(plot, 25, 1.5, 1.6, cf * C(0, 14.6, 0), BEAM, SOLID)
	box(plot, 25.4, 0.4, 2, cf * C(0, 15.5, 0), light(BEAM, 0.16))
	for _, s in { -1, 1 } do
		box(plot, 0.3, 1, 1, cf * C(s * 12.6, 14.6, 0), RGB(198, 168, 122))
	end
	local face = Props.hangingSign(plot, cf * C(0, 11.2, 0), 15, 2.8, "MINA LIBRE")
	face.Name = "NameSign"
	face.Parent = m -- MapService lo busca en la parcela
end

-- Pared de roca con la boca de la mina, entibada, y la galería hacia dentro.
local function mouth(m, cf, p, rng)
	local tall = 12
	m = Props.group(m, "Bocamina")
	-- Laterales y techo de la galería: rellenan el hueco que deja el relieve.
	for _, s in { -1, 1 } do
		box(m, 3, tall, 15.6, cf * C(s * 6.5, tall / 2, 32), dark(ROCK, 0.18), SOLID)
		for i = 0, 2 do
			box(m, 0.9, 3 + i, 3.4, cf * C(s * 4.9, 2.5 + i * 1.6, 27.5 + i * 4), dark(ROCK, 0.26 - i * 0.04), SOLID)
		end
	end
	box(m, 15.8, 1.9, 3.8, cf * C(0, 10.9, 26), dark(ROCK, 0.1), SOLID)
	box(m, 15.8, 5.9, 11.8, cf * C(0, 12.8, 34), dark(ROCK, 0.1), SOLID)
	box(m, 15.8, 1, 3.8, cf * C(0, 12.1, 26), Relief.GROUND.grass2, SOLID)
	box(m, 15.8, 1, 11.8, cf * C(0, 16.1, 34), Relief.GROUND.grass, SOLID)
	box(m, 10, 10, 0.8, cf * C(0, 5, 39.2), RGB(26, 22, 24), SOLID)
	for i, z in { 23.2, 28.6, 34 } do
		timberSet(m, cf * C(0, 0, z), 4.3, i == 1 and 8.4 or 8, i == 1 and 1.7 or 1.2)
	end
	for i = 0, 5 do -- tablas del techo
		box(m, 1.4, 0.4, 14, cf * C(-3.9 + i * 1.56, 9.6, 31), WOOD[i % 3 + 1])
	end
	Props.lantern(m, cf * C(2.6, 5.6, 27), 0.9)
	box(m, 0.2, 1.8, 0.2, cf * C(2.6, 8.4, 27), IRON, SOFT)
	-- Contrafuertes de roca a los lados: bloques desiguales en dos o tres alturas.
	for _, s in { -1, 1 } do
		for i = 0, 4 do
			local x = s * (8.2 + i * 3.6)
			local deep = 2.6 + rng:NextInteger(0, 3) * 0.8
			local y, w = 0, 4.4
			for k = 0, 2 do
				local h = ({ 4.6, 4, 2.8 })[k + 1] + rng:NextInteger(0, 2) * 0.5
				local tone = (i + k) % 3 == 0 and light(ROCK, 0.06) or (i + k) % 3 == 1 and ROCK or dark(ROCK, 0.07)
				local out = math.max(1, deep - k * 0.9)
				box(m, w - k * 0.5, h, out + 1, cf * C(x, y + h / 2, 24.4 - out / 2), tone, SOLID)
				if rng:NextNumber() < 0.6 then
					box(m, w - k * 0.5 - 0.6, 0.3, out * 0.6, cf * C(x, y + h + 0.1, 24 - out * 0.7), k == 2 and Relief.GROUND.grass2 or light(tone, 0.12), SOFT)
				end
				y += h
				if k == 1 and rng:NextNumber() < 0.35 then
					break
				end
			end
			if rng:NextNumber() < 0.5 then -- veta del mineral de la parcela
				box(m, 1.1, 0.8, 0.8, cf * C(x - 0.6, 2.4 + i % 2, 24 - deep), p.ore)
				box(m, 0.8, 1.1, 0.8, cf * C(x + 0.5, 3.4 + i % 2, 24 - deep + 0.1), light(p.ore, 0.14))
			end
		end
	end
	rails(m, cf, 15.5, 38)
	for _, x in { -1.6, 1.6 } do -- tope de la vía
		box(m, 0.7, 2.2, 0.7, cf * C(x, 1.1, 15), BEAM, SOLID)
	end
	box(m, 4.6, 0.8, 0.8, cf * C(0, 1.9, 14.8), WOOD[1], SOLID)
	wagon(m, cf * C(0, 0, 20.4), p.ore)
end

local function buildPlot(parent, id, floor)
	local def = PLOTS[id]
	local rng = Random.new(700 + id)
	local center = V(def[1], def[3], def[2])
	local cf = CFrame.lookAt(center, center + def[4])
	local plot = Instance.new("Model")
	plot.Name = "Mina" .. id
	plot:SetAttribute("Plot", id)
	plot:SetAttribute("Center", cf)
	local yard = cf * C(0, floor, 0)
	local p = { ore = ORES[id] }
	for i = 0, 3 do -- patio llano
		for j = 0, 3 do
			box(plot, 12, 1.6, 12, yard * C(-18 + i * 12, -0.8, -18 + j * 12), (i + j) % 2 == 0 and RGB(164, 136, 102) or RGB(157, 130, 97), { Name = "Tile", CanCollide = true, CastShadow = false })
		end
	end
	for i = 1, 16 do -- gravilla suelta junto a los bordes
		local s = rng:NextNumber(0.4, 0.9)
		box(plot, s * 1.3, s, s, yard * C((i % 2 == 0 and 1 or -1) * rng:NextNumber(13, 22), s * 0.2, rng:NextNumber(-21, 15)) * A(0, i, 0), STONE[i % 3 + 1], SOFT)
	end
	-- Bordillo de troncos a los lados y valla rústica en el frente.
	for _, s in { -1, 1 } do
		for i = 0, 4 do
			local at = yard * C(s * 24.6, 0, -19 + i * 9.4)
			box(plot, 1.6, 1.5 + i % 2 * 0.2, 9.1, at * C(0, 0.1, 0), WOOD[i % 3 + 1], SOLID)
			box(plot, 1, 0.25, 8.6, at * C(0, 0.95 + i % 2 * 0.1, 0), light(WOOD[i % 3 + 1], 0.14), SOFT)
			box(plot, 2.1, 2.6, 1, at * C(0, 0.4, 4.7), BEAM, SOLID)
		end
		Props.fence(plot, (yard * C(s * 24.4, 0, -24)).Position, (yard * C(s * 12.8, 0, -24)).Position, (id + s) % 4 == 0)
	end
	entrance(plot, yard * C(0, 0, -23.6))
	mouth(plot, yard, p, rng)

	local counter = workshop(plot, yard * C(19.4, 0, -13.4) * A(0, math.rad(90), 0), p.ore)
	counter.Name = "UpgradeCounter"
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Mejorar"
	prompt.ObjectText = "Tu mina y tus robots"
	prompt.MaxActivationDistance = 11
	prompt.RequiresLineOfSight = false
	prompt.Parent = counter

	-- Montones, cajas y herramientas en los bordes; cada mina los tiene en otro orden.
	heap(plot, yard * C(id % 2 == 0 and -20 or 20.4, 0, 16), p.ore, 0.9)
	local corner = yard * C(id % 2 == 0 and 20 or -20, 0, 17.4)
	Props.crate(plot, corner, 3.2, p.ore)
	Props.crate(plot, corner * C(-0.2, 3.3, 0.2), 2.4)
	Props.barrel(plot, corner * C(0.4, 0, -3.4), id % 3 == 0 and p.ore or nil)
	Props.lamp(plot, yard * C(-21.6, 0, -20.6) * A(0, math.rad(-90), 0))
	local pile = yard * C(-22, 0, -11.4)
	local stack = Props.group(plot, "Puntales")
	for i = 0, 5 do -- pila de puntales para entibar
		local row = i < 3 and 0 or i < 5 and 1 or 2
		local x = ({ -1.3, 0, 1.3, -0.65, 0.65, 0 })[i + 1]
		box(stack, 1.15, 1.15, 8 - i % 2 * 0.6, pile * C(x, 0.6 + row * 1.16, 0), WOOD[i % 3 + 1], SOLID)
		box(stack, 0.7, 0.7, 8.3 - i % 2 * 0.6, pile * C(x, 0.6 + row * 1.16, 0), RGB(198, 168, 122))
	end
	plot.Parent = parent
end

------------------------------------------------------------------ VALLE
function MapMines.heightAt(x, z)
	grid = grid or Relief.new({ x0 = X0, x1 = X1, z0 = Z0, z1 = Z1, base = -5, sample = sample })
	return grid:heightAt(x, z)
end

function MapMines.build(service)
	grid = Relief.new({ x0 = X0, x1 = X1, z0 = Z0, z1 = Z1, base = -5, sample = sample })
	local valley = Instance.new("Model")
	valley.Name = "ValleDeLasMinas"
	valley.Parent = workspace.Map
	grid:plinth(valley, { 5, 8 })
	grid:terrain(valley)
	for id in PLOTS do
		buildPlot(valley, id, service.PLOT_FLOOR)
		task.wait()
	end

	local detail = Instance.new("Model")
	detail.Name = "Detalles"
	local function ground(x, z)
		return V(x, grid:heightAt(x, z), z)
	end
	Props.signpost(detail, ground(-12, 166), { { "Plaza", "N" }, { "Minas 1 a 8", "S" } })
	for _, p in { { 12, 178, -90 }, { 36, 238, -90 }, { -18, 262, 90 }, { -40, 318, 90 }, { -10, 356, -90 }, { -32, 408, 90 }, { 22, 440, -90 } } do
		Props.lamp(detail, C(ground(p[1], p[2])) * A(0, math.rad(p[3] + 180), 0))
	end
	for i, f in { { 34, 246, 26, 268 }, { -14, 312, -24, 324 }, { -38, 364, -34, 388 }, { -6, 400, 6, 414 } } do
		local h = math.max(grid:heightAt(f[1], f[2]), grid:heightAt(f[3], f[4]))
		Props.fence(detail, V(f[1], h, f[2]), V(f[3], h, f[4]), i % 2 == 1)
	end
	-- Paradas del camino: mineral amontonado, una vagoneta vieja y un banco con vistas.
	for i, p in { { 36, 262 }, { -20, 222 }, { 10, 334 }, { -48, 396 } } do
		if grid:isFlat(p[1], p[2], 4) then
			heap(detail, C(ground(p[1], p[2])) * A(0, math.rad(i * 90), 0), ORES[i * 2], 1.2)
		end
	end

	detail.Parent = valley
	return valley
end

-- Vegetación: pinos en las alturas, robles abajo, matas en las orillas. Va lo último.
function MapMines.plant()
	local rng = Random.new(187)
	local valley = workspace.Map.ValleDeLasMinas
	local detail = valley.Detalles
	local nature = Instance.new("Model")
	nature.Name = "Vegetacion"
	nature.Parent = valley
	grid:scatter(rng, 13, function(p, kind, near, roll)
		if kind == "sand" or kind == "sand2" then
			if roll < 0.2 then
				Props.plant("boulder", nature, p, rng, rng:NextNumber(2, 5))
			elseif roll < 0.42 then
				Props.plant("tuft", nature, p, rng)
			end
			return
		elseif near < 5 or kind == "dirt" or kind == "dirt2" then
			return
		end
		if roll < 0.3 and near > 8 then
			if p.Y > 12 or math.noise(p.X / 50, p.Z / 50, 3.3) > 0 then
				Props.plant("pine", nature, p, rng, rng:NextNumber(0.8, 1.25))
			else
				Props.plant("oak", nature, p, rng, rng:NextNumber(0.8, 1.1))
			end
		elseif roll < 0.48 then
			Props.plant("bush", nature, p, rng)
		elseif roll < 0.6 and grid:isFlat(p.X, p.Z, 4) then
			Props.plant("boulder", nature, p, rng, rng:NextNumber(3, 6))
		elseif roll < 0.64 then
			Props.plant("stump", nature, p, rng)
		elseif roll < 0.95 then
			Props.plant("tuft", nature, p, rng, roll > 0.82 and RGB(228, 214, 190) or roll > 0.77 and RGB(196, 146, 140) or nil)
		end
	end)
	for i = 1, #ROAD - 1 do -- orillas del camino
		local a, b = ROAD[i], ROAD[i + 1]
		local from, to = V(a[1], 0, a[2]), V(b[1], 0, b[2])
		local side = (to - from).Unit:Cross(Vector3.yAxis)
		for t = 5, (to - from).Magnitude - 4, 9 do
			for _, s in { -1, 1 } do
				local at = from:Lerp(to, t / (to - from).Magnitude) + side * s * rng:NextNumber(10, 13)
				local h, kind = grid:at(at.X, at.Z)
				if kind ~= "dirt" and kind ~= "dirt2" and grid:isFlat(at.X, at.Z, 4) and rng:NextNumber() < 0.65 then
					if rng:NextNumber() < 0.3 then
						Props.plant("boulder", detail, V(at.X, h, at.Z), rng, rng:NextNumber(1.8, 3.2))
					else
						Props.plant("tuft", detail, V(at.X, h, at.Z), rng, rng:NextNumber() < 0.4 and RGB(228, 214, 190) or nil)
					end
				end
			end
		end
	end
end

return MapMines
