-- La mina grande de cada zona, por dentro (la llama BosqueBuilder.openZone en modo edición). Encargo de
-- Josemi (19-12): una sola mina por zona, grande, en la que se baja de planta y salen minerales más
-- valiosos; todo se regenera y se vende dentro, sin viajar.
--   * Plantas iguales (Zonas.MINA) una debajo de otra. Se baja andando por una rampa de madera pegada a
--     la pared: la de la planta 1 a la derecha, la de la 2 a la izquierda; así se cruza cada planta.
--   * Un puesto de VENDER por planta, con el atributo Alcance: el botón VENDER vende desde toda la planta.
--   * Sobre cada rampa, una flecha y el cartel de la planta con sus minerales, que se entienden sin leer.
-- Coordenadas de la mina: cf = la boca, +Z hacia dentro; z se cuenta desde la pared de la entrada.
-- La sala se reparte en 6 x 6 casillas (PASO): suelo, techo, rampas y rocas van por casillas.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Models = require(Shared.Models)
local Fields = require(Shared.Config.Fields)
local Zonas = require(Shared.Zonas)

local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local box, dark, light = Models.box, Models.dark, Models.light
local SOLID, SOFT = { CanCollide = true }, { CastShadow = false }
local NEON = { Material = Enum.Material.Neon, CastShadow = false }
local WOOD, BEAM = RGB(132, 94, 62), RGB(96, 68, 46)

local Mina = {}
Mina.ALTO = 24 -- del suelo al techo de una planta
Mina.ALCANCE = 78 -- desde dónde vende el puesto: toda su planta

local X, FONDO, DROP = Zonas.MINA.half, Zonas.MINA.depth, Zonas.MINA.drop
local PASO = X * 2 / 6
local H = Mina.ALTO

-- Color de las paredes y la luz de cada zona; y cuánto cambia al bajar.
local STYLE = {
	{ rock = { RGB(128, 112, 98), RGB(114, 100, 88), RGB(142, 126, 110) }, floor = RGB(146, 116, 84), light = RGB(255, 226, 180) },
	{ rock = { RGB(104, 94, 126), RGB(92, 84, 112), RGB(96, 112, 112) }, floor = RGB(92, 124, 98), light = RGB(196, 255, 226), glow = 0.85 },
	{ rock = { RGB(124, 136, 144), RGB(108, 126, 138), RGB(146, 140, 128) }, floor = RGB(226, 200, 148), light = RGB(204, 242, 255) },
	{ rock = { RGB(148, 132, 118), RGB(132, 118, 106), RGB(162, 146, 130) }, floor = RGB(176, 154, 126), light = RGB(255, 230, 188) },
}
local TINT = { nil, { RGB(86, 106, 136), 0.42, RGB(190, 224, 255) }, { RGB(104, 72, 60), 0.5, RGB(255, 206, 120) } }

-- Rampa de bajada de la planta n: 1 = por la derecha (x positiva), -1 = por la izquierda.
local function sideOf(n)
	return if n % 2 == 1 then 1 else -1
end

-- Casilla (i, j) de 1 a 6: centro. La rampa de la planta n ocupa la columna de su lado, filas 2 a 5.
local function tile(i, j)
	return -X + (i - 0.5) * PASO, (j - 0.5) * PASO
end
local function isRamp(n, i, j)
	return n >= 1 and n < #Zonas.PLANTAS and i == (if sideOf(n) == 1 then 6 else 1) and j >= 2 and j <= 5
end

-- Flecha de cubos que apunta hacia abajo.
local function arrow(m, cf, color)
	box(m, 1.6, 3, 0.7, cf * C(0, 2.6, 0), color, NEON)
	for k, w in { 5, 3.6, 2.2, 0.9 } do
		box(m, w, 0.75, 0.7, cf * C(0, 1.5 - k * 0.72, 0), color, NEON)
	end
end

-- Una planta. at(x, y, z) -> CFrame en el mundo, con y = 0 en su suelo. Devuelve dónde van las rocas.
local function planta(parent, mine, n, ctx, cf)
	local look, tint, field = STYLE[mine.zone], TINT[n], Fields[mine.zone]
	local total = #Zonas.PLANTAS
	local m = ctx.group(parent, "Planta" .. n)
	local rng = Random.new(5149 + mine.zone * 10 + n)
	local function at(x, y, z)
		return cf * C(x, y - (n - 1) * DROP, mine.z0 + z)
	end
	local function tone()
		local color = look.rock[rng:NextInteger(1, 3)]
		return if tint then color:Lerp(tint[1], tint[2]) else color
	end
	local floorColor = if tint then look.floor:Lerp(tint[1], tint[2] * 0.7) else look.floor
	local glowColor = if tint then tint[3] else look.light

	-- Suelo: losas gruesas que se pisan (con el hueco de la rampa) y encima un mosaico de tonos.
	local function slab(x0, x1, z0, z1)
		box(m, x1 - x0, 5, z1 - z0, at((x0 + x1) / 2, -2.5, (z0 + z1) / 2), dark(floorColor, 0.3), { Name = "Suelo", CanCollide = true })
	end
	if n == total then
		slab(-X - 4, X + 4, -6, FONDO + 4)
	else
		local s = sideOf(n)
		local inner = X - PASO
		slab(math.min(-s * (X + 4), s * inner), math.max(-s * (X + 4), s * inner), -6, FONDO + 4)
		slab(math.min(s * inner, s * (X + 4)), math.max(s * inner, s * (X + 4)), -6, PASO)
		slab(math.min(s * inner, s * (X + 4)), math.max(s * inner, s * (X + 4)), PASO * 5, FONDO + 4)
	end
	for i = 1, 6 do
		for j = 1, 6 do
			local x, z = tile(i, j)
			if not isRamp(n, i, j) then
				box(m, PASO, 0.4, PASO, at(x, 0.2, z), floorColor:Lerp(tone(), rng:NextNumber(0.05, 0.45)), { Name = "Suelo", CanCollide = true, CastShadow = false })
			end
			-- Techo: losas a distinta altura, con alguna estalactita de cubos. Hueco donde baja la rampa.
			if not isRamp(n - 1, i, j) then
				local edge = i == 1 or i == 6 or j == 1 or j == 6
				local y = H - (if edge then 2.5 else 0) + rng:NextInteger(0, 3) * 0.5
				box(m, PASO + 0.1, H + 2 - y + 1, PASO + 0.1, at(x, (y + H + 3) / 2, z), dark(tone(), 0.16), SOLID)
				if not edge and rng:NextNumber() < 0.35 then
					for k = 0, 2 do
						box(m, 2.8 - k * 0.8, 1.8, 2.8 - k * 0.8, at(x + 3, y - 0.9 - k * 1.7, z - 3) * A(0, k * 0.35, 0), tone(), SOFT)
					end
				end
			end
		end
	end

	-- Paredes: pilares con distinto saliente, en dos alturas, para que no sea una caja lisa.
	local W = X * 2 / 8
	local function pillar(x, z, yaw)
		local low, jut = rng:NextNumber(7, 14), rng:NextNumber(0, 2.6)
		local base = at(x, 0, z) * A(0, yaw, 0)
		box(m, W + 0.2, low + 5, 10 + jut, base * C(0, low / 2 - 2.5, 5 - jut / 2), tone(), SOLID)
		box(m, W + 0.2, H + 3 - low, 10 + jut * 0.35, base * C(0, low + (H + 3 - low) / 2, 5 - jut * 0.175), dark(tone(), 0.07), SOLID)
		if rng:NextNumber() < 0.4 then -- repisa con un canto
			box(m, rng:NextNumber(3, 6), 1.6, 2.4, base * C(rng:NextNumber(-2, 2), low + 0.4, -jut * 0.6), light(tone(), 0.08), SOFT)
		end
	end
	for k = 1, 8 do
		local s = (k - 0.5) * W
		pillar(X, s, math.rad(90))
		pillar(-X, s, math.rad(-90))
		pillar(-X + s, FONDO, 0)
		if n > 1 or math.abs(-X + s) > 16 then -- en la primera, la entrada
			pillar(-X + s, 0, math.rad(180))
		end
	end
	for _, x in { -1, 1 } do -- esquinas en chaflán
		for _, z in { 0, FONDO } do
			box(m, 11, H + 3, 11, at(x * X, H / 2, z) * A(0, math.rad(45), 0), tone(), SOLID)
		end
	end
	if n == 1 then -- jambas y dintel del túnel
		for _, side in { -1, 1 } do
			box(m, 13, H + 4, 10, at(side * 18.4, (H + 4) / 2 - 1, -5), tone(), SOLID)
		end
		box(m, 26, H - 17, 10, at(0, 19.5 + (H - 17) / 2, -5), tone(), SOLID)
	end

	-- Dos pórticos de vigas con su farol; los postes caen entre casillas, sin estorbar a las rocas.
	for _, z in { PASO * 2, PASO * 4 } do
		for _, x in { -PASO, PASO } do
			box(m, 2, H - 2, 2, at(x, (H - 2) / 2, z), WOOD, SOLID)
			box(m, 2.8, 1, 2.8, at(x, 0.8, z), dark(WOOD, 0.3), SOLID)
			box(m, 1.1, 6, 1.1, at(x * 0.86, H - 4.6, z) * A(0, 0, math.rad(if x > 0 then 45 else -45)), BEAM, SOFT)
		end
		box(m, PASO * 2 + 6, 2, 2.2, at(0, H - 2, z), BEAM, SOLID)
		box(m, 0.3, 2.6, 0.3, at(0, H - 4.2, z), RGB(60, 60, 66), SOFT)
		box(m, 2.6, 0.4, 2.6, at(0, H - 5.1, z), RGB(60, 60, 66), SOFT)
		local lamp = box(m, 2, 2.4, 2, at(0, H - 6.5, z), glowColor:Lerp(RGB(255, 214, 120), 0.5), NEON)
		local glow = Instance.new("PointLight")
		glow.Range, glow.Brightness, glow.Color, glow.Shadows = if n == 1 then 46 else 60, look.glow or 0.45, glowColor, false -- más brillo quema las rocas claras (visto en Play); la planta 1, más corta, para no iluminar la montaña por fuera
		glow.Parent = lamp
	end

	-- Vetas en las paredes, con los colores de lo que más sale en esta planta: abajo, más y más grandes.
	local weights, order = Zonas.PLANTAS[n], { 1, 2, 3, 4, 5 }
	table.sort(order, function(a, b)
		return weights[a] * a > weights[b] * b
	end)
	for k = 1, 8 + n * 2 do
		local side = if k % 2 == 0 then 1 else -1
		local ore = field.rocks[order[k % 3 + 1]]
		local spot = at(side * (X - 1.6), rng:NextNumber(4, 14), (k - 0.5) * FONDO / (8 + n * 2))
		for _ = 1, 4 do
			local s = rng:NextNumber(0.9, 1.7) * (1 + n * 0.14)
			box(m, s * 1.6, s, s, spot * C(0, rng:NextNumber(-2, 2), rng:NextNumber(-2, 2)) * A(0, 0, math.rad(rng:NextInteger(0, 3) * 15)), ore.color, if n == 3 and k % 3 == 0 then NEON else SOFT)
		end
	end

	-- Rampa a la planta de abajo: tablones, travesaños para no resbalar, barandilla y cartel.
	if n < total then
		local s = sideOf(n)
		local x, long = s * (X - PASO / 2), PASO * 4
		local slope = math.atan2(DROP, long)
		local plank = at(x, -DROP / 2, PASO * 3) * A(slope, 0, 0)
		local len = math.sqrt(long * long + DROP * DROP)
		box(m, PASO, 2, len + 1.4, plank * C(0, -1, 0), WOOD, { Name = "Rampa", CanCollide = true })
		for k = 0, 15 do
			box(m, PASO - 1.5, 0.35, 0.8, plank * C(0, 0.1, -len / 2 + (k + 0.5) * len / 16), if k % 2 == 0 then light(WOOD, 0.12) else BEAM, SOFT)
		end
		for _, e in { -1, 1 } do
			box(m, 0.9, 1, len, plank * C(e * (PASO / 2 - 0.5), 0.3, 0), BEAM, SOFT)
		end
		for k = 1, 3 do -- puntales por debajo
			local z = PASO + long * k / 4
			local top = -DROP * k / 4 - 2
			for _, e in { -1, 1 } do
				box(m, 1.4, DROP + top, 1.4, at(x + e * (PASO / 2 - 1), (top - DROP) / 2, z), BEAM, SOFT)
			end
		end
		local edge = s * (X - PASO) -- barandilla del lado de la sala
		for k = 0, 4 do
			box(m, 1, 4, 1, at(edge, 2, PASO * 1.35 + k * (long - PASO * 0.35) / 4), WOOD, SOLID)
		end
		for _, y in { 1.9, 3.5 } do
			box(m, 0.6, 0.6, long - PASO * 0.3, at(edge, y, PASO * 3.2), light(WOOD, 0.1), SOLID)
			box(m, PASO, 0.6, 0.6, at(x, y, PASO * 5 + 0.6), light(WOOD, 0.1), SOLID)
		end
		-- Pórtico de la bajada, de cara a quien llega.
		local gate = at(x, 0, PASO - 0.6)
		for _, e in { -1, 1 } do
			box(m, 1.6, 13, 1.6, gate * C(e * (PASO / 2 - 0.8), 6.5, 0), WOOD, SOLID)
		end
		box(m, PASO + 1, 1.6, 2, gate * C(0, 13.4, 0), BEAM, SOFT)
		ctx.sign(m, gate * C(0, 17, -0.4), PASO - 1, 3.6, "PLANTA " .. (n + 1), RGB(70, 52, 40), RGB(255, 226, 130))
		arrow(m, gate * C(0, 9.4, -0.5), RGB(255, 214, 60))
		-- Muestras de lo que espera abajo, en una repisa a cada lado del cartel: los tres que más pesan.
		local below, rank = Zonas.PLANTAS[n + 1], { 1, 2, 3, 4, 5 }
		table.sort(rank, function(a, b)
			return below[a] * a > below[b] * b
		end)
		for k = 1, 3 do
			local ore = field.rocks[rank[k]]
			local spot = gate * C((k - 2) * 4.4, 19.9, -0.2)
			box(m, 2.6, 2, 2, spot * A(0, 0.4, 0), ore.color, SOFT)
			box(m, 1.4, 1.2, 1.4, spot * C(0.5, 1.3, 0) * A(0, 0.9, 0), light(ore.color, 0.18), SOFT)
		end
	end

	-- Raíles de la entrada con su vagoneta llena.
	if n == 1 then
		for _, x in { -2, 2 } do
			box(m, 0.4, 0.3, PASO, at(x, 0.5, PASO / 2 - 3), RGB(80, 80, 88), SOFT)
		end
		for k = 0, 3 do
			box(m, 5.6, 0.25, 0.9, at(0, 0.45, -2 + k * 4), BEAM, SOFT)
		end
	end
	-- Al pie de las paredes, lo propio de la zona.
	local Setas, Themes = require(script.Parent.SetasGigantes), require(script.Parent.MapThemes)
	for k = 1, 6 do
		local side = if k % 2 == 0 then 1 else -1
		local spot = at(side * (X - 4.5), 0.4, (k - 0.5) * FONDO / 6).Position
		-- Ni en las rampas ni donde empiezan y acaban: un cajón ahí estorbaba al bajar.
		local blocked = (n < total and side == sideOf(n)) or (n > 1 and side == sideOf(n - 1))
		if not blocked then
			if mine.zone == 2 then
				Setas.make(m, spot, rng, { h = rng:NextNumber(3, 7), r = rng:NextNumber(1.8, 3.2), glow = true })
			elseif mine.zone == 3 then
				Themes.props.coral(m, spot, field.rocks[k % 4 + 1].color, rng:NextNumber(0.8, 1.4))
			elseif k % 3 == 0 then
				Models.barrel(m, spot, RGB(214, 60, 50))
			else
				Models.crate(m, spot, rng:NextNumber(2.6, 3.6))
			end
		end
	end

	-- Puesto de VENDER: junto a la entrada arriba; abajo, al llegar por la rampa.
	local sx, sz
	if n == 1 then
		sx, sz = tile(2, 1)
	else
		sx, sz = tile(if sideOf(n - 1) == 1 then 5 else 2, 6)
	end
	local stand = at(sx, 0.4, sz).Position
	local front = at(if n == 1 then sx * 0.3 else sx * 1.25, 0.4, if n == 1 then PASO * 2 else PASO * 4).Position
	local stall = require(script.Parent.MineStalls).stall(m, CFrame.lookAt(stand, V(front.X, stand.Y, front.Z)))
	local counter = stall and stall:FindFirstChild("Counter")
	if counter then
		counter:SetAttribute("Alcance", Mina.ALCANCE)
		counter:SetAttribute("Planta", n)
	end
	-- Cofre escondido de la zona, en la planta más honda, lejos de la rampa.
	local cx, cz = tile(if sideOf(total - 1) == 1 then 1 else 6, 1)
	if n == total then
		Themes.chest(m, at(cx, 0.4, cz).Position, mine.zone)
	end

	-- Rocas: una por casilla, menos la rampa, el puesto, el cofre y el pasillo de la entrada.
	local spots = {}
	for i = 1, 6 do
		for j = 1, 6 do
			local x, z = tile(i, j)
			local landing = n > 1 and i == (if sideOf(n - 1) == 1 then 6 else 1) and (j == 6 or j == 1)
			local start = n < total and i == (if sideOf(n) == 1 then 6 else 1) and (j == 1 or j == 6)
			local busy = isRamp(n, i, j) or isRamp(n - 1, i, j) or landing or start
				or (n == 1 and j == 1 and (i == 3 or i == 4))
				or (n == total and x == cx and z == cz)
				or math.abs(x - sx) < PASO * 0.6 and math.abs(z - sz) < PASO * 0.6
			if not busy then
				table.insert(spots, { at = at(x + rng:NextNumber(-1.6, 1.6), 0.4, z + rng:NextNumber(-1.6, 1.6)).Position, planta = n })
			end
		end
	end
	return spots
end

-- La mina entera. ctx = { group, sign }. Devuelve la lista { at, planta } de las rocas.
function Mina.build(parent, mine, ctx, cf)
	local m = ctx.group(parent, "Mina")
	local spots = {}
	for n = 1, #Zonas.PLANTAS do
		for _, spot in planta(m, mine, n, ctx, cf) do
			table.insert(spots, spot)
		end
		task.wait()
	end
	return spots
end

return Mina
