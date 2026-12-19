-- Decorado de Navidad: el gran abeto del campamento del Bosque, la plaza de alrededor, los puntos
-- de venta y las tiendas, los árboles de las zonas cuadradas, y los gorros y regalos de las rocas.
-- Solo crea piezas; quien enciende y apaga es el script Navidad (build al encender, Destroy al
-- apagar). Casi todo es de adorno: sin colisión, sin sombra y fuera de los raycasts. Lo que se
-- pisa (el pedestal y el propio abeto, que se puede escalar) sí choca y da sombra.
-- Mientras está puesto, el Roble Abuelo y las cajas de debajo se guardan en ServerStorage y
-- vuelven a su sitio al quitar el decorado.
-- Nieve (josemi: «quiero nieve, pero no tanto blanco»): el prado sigue verde (SNOW_BY_ZONE del Bosque,
-- que pone el mapa); aquí solo escarcha encima de vallas, farolas, poste y troncos, puntas del abeto y
-- cumbreras, y unos montones al pie de casas y valla. Nada de nieve en arena, setas ni cuevas.
-- Bóveda: «World Composition and Set Dressing» (un protagonista por zona, mucho más alto que lo
-- demás; despejado alrededor de caminos, avisos y aparición; grupos impares; todo apoyado),
-- «Lobby and Hub Design» (el decorado de evento va en su carpeta y no mueve puestos ni avisos) y
-- «Voxel Palettes» (rampas de 3 a 5 tonos: la sombra tira a azul y la luz a amarillo).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config.Navidad)
local Fields = require(Shared.Config.Fields)
local Models = require(Shared.Models)
local Zonas = require(Shared.Zonas)

local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local RAD = math.rad
local WHITE = Color3.new(1, 1, 1)
local WOOD = RGB(106, 72, 46)
local COAL = RGB(38, 40, 52)
local BARK = { RGB(92, 62, 42), RGB(76, 50, 34), RGB(108, 74, 50) }
-- Hojas del abeto: sombra azulada, base, claro y punta amarillenta.
local LEAF = { RGB(24, 74, 62), RGB(32, 96, 66), RGB(42, 116, 72), RGB(58, 138, 78), RGB(90, 162, 84) }
local FIR = { RGB(34, 96, 64), RGB(48, 120, 72) }
local TINSEL = RGB(255, 204, 80)
local SNOW_SHADE = RGB(198, 214, 236)
local SNOW_LIGHT = RGB(242, 247, 252)
local STONE = { RGB(150, 146, 138), RGB(134, 131, 124), RGB(164, 159, 150) }
local BAUBLES = { Config.RED, RGB(255, 192, 56), RGB(64, 124, 226), RGB(226, 232, 242), RGB(150, 84, 206) }
local GIFTS = { Config.RED, RGB(64, 124, 226), Config.GREEN, RGB(242, 238, 228), RGB(150, 84, 206), RGB(255, 160, 48) }
local RIBBONS = { Config.GOLD, WHITE, Config.RED, Config.GOLD, Config.GOLD, WHITE }

local Decorado = {}

-- Adorno: sin colisión, sin sombra, fuera de los raycasts.
local function box(parent, x, y, z, cf, color, extra)
	local props = { CastShadow = false, CanQuery = false, CanTouch = false }
	for key, value in extra or {} do
		props[key] = value
	end
	return Models.box(parent, x, y, z, cf, color, props)
end
-- Lo que se pisa y da sombra.
local SOLID = { CanCollide = true, CastShadow = true, CanQuery = true }

local function hash(a, b, c)
	local n = math.sin(a * 12.9898 + b * 78.233 + c * 37.719) * 43758.5453
	return n - math.floor(n)
end

local function bulb(parent, at, index, size)
	local part = box(parent, size, size, size, C(at), Config.LIGHTS[index % #Config.LIGHTS + 1], { Name = "Bombilla", Material = Enum.Material.Neon })
	part:SetAttribute("Luz", index % #Config.LIGHTS)
	part:AddTag("LuzNavidad") -- el cliente las hace cambiar de color despacio
	return part
end

-- Cable fino con bombillas colgando entre dos puntos.
local function lightString(parent, a, b, sag, step, seed)
	local count = math.max(2, math.round((b - a).Magnitude / (step or 2)))
	local last = a
	for i = 1, count do
		local t = i / count
		local at = a:Lerp(b, t) - V(0, math.sin(t * math.pi) * sag, 0)
		box(parent, 0.12, 0.12, (at - last).Magnitude, CFrame.lookAt((at + last) / 2, at), RGB(34, 48, 40))
		if i < count then
			bulb(parent, at - V(0, 0.3, 0), i + (seed or 0), 0.55)
		end
		last = at
	end
end

-- Guirnalda de abeto con luces que cuelga entre dos puntos.
local function garland(parent, a, b, sag, opts)
	opts = opts or {}
	local thick = opts.thick or 0.55
	local count = math.max(3, math.round((b - a).Magnitude / (opts.step or 2.4)))
	local last = a
	for i = 1, count do
		local t = i / count
		local at = a:Lerp(b, t) - V(0, math.sin(t * math.pi) * sag, 0)
		box(parent, thick, thick, (at - last).Magnitude + thick * 0.6, CFrame.lookAt((at + last) / 2, at), FIR[i % 2 + 1])
		if i < count and opts.lights ~= false then
			bulb(parent, at - V(0, thick / 2 + 0.2, 0), i + (opts.seed or 0), opts.bulb or 0.5)
		end
		last = at
	end
end

-- Lazo de cubos que mira a -Z de cf.
local function bow(parent, cf, s, color)
	color = color or Config.RED
	box(parent, 0.5 * s, 0.5 * s, 0.4 * s, cf, Models.dark(color, 0.12))
	for _, side in { -1, 1 } do
		box(parent, 0.75 * s, 0.55 * s, 0.3 * s, cf * C(side * 0.55 * s, 0.12 * s, 0.05 * s) * A(0, 0, RAD(side * 18)), color)
		box(parent, 0.28 * s, 0.8 * s, 0.25 * s, cf * C(side * 0.22 * s, -0.55 * s, 0.02 * s) * A(0, 0, RAD(side * 14)), color)
	end
end

-- Corona de abeto con bayas y lazo. cf: centro, mirando a -Z.
local function wreath(parent, cf, r)
	local n = 8
	local side = 2 * r * math.tan(math.pi / n) + 0.35
	for k = 0, n - 1 do
		box(parent, side, 0.75, 0.6, cf * A(0, 0, k * 2 * math.pi / n) * C(0, r, 0), FIR[k % 2 + 1])
	end
	for k = 0, 2 do
		local a = RAD(205 + k * 22)
		box(parent, 0.42, 0.42, 0.42, cf * C(math.cos(a) * r, math.sin(a) * r, -0.38), Config.RED)
	end
	bow(parent, cf * C(0, -r, -0.4), math.max(0.9, r * 0.75))
end

-- Regalo: caja, dos cintas y lazo. cf en el suelo.
local function gift(parent, cf, w, h, d, color, ribbon, solid)
	box(parent, w, h, d, cf * C(0, h / 2, 0), color, solid and SOLID or nil)
	box(parent, w + 0.08, h + 0.06, math.min(0.42, d * 0.22), cf * C(0, h / 2 + 0.01, 0), ribbon)
	box(parent, math.min(0.42, w * 0.22), h + 0.06, d + 0.08, cf * C(0, h / 2 + 0.01, 0), ribbon)
	local top = cf * C(0, h + 0.18, 0)
	box(parent, 0.5, 0.36, 0.5, top, ribbon)
	for _, s in { -1, 1 } do
		box(parent, 0.72, 0.4, 0.3, top * C(s * 0.48, 0.1, 0) * A(0, 0, RAD(s * 20)), ribbon)
	end
end

-- Bastón de caramelo: caña a franjas y gancho de cubos. cf en el suelo; el gancho cae hacia +X.
local function candyCane(parent, cf, height, thick)
	height = height or 8
	thick = thick or 1
	local segs = math.max(4, math.round(height / (thick * 1.25)))
	local each = height / segs
	for i = 0, segs - 1 do
		box(parent, thick, each, thick, cf * C(0, each * (i + 0.5), 0), i % 2 == 0 and Config.RED or WHITE)
	end
	local r = thick * 1.45
	local center = cf * C(r, height, 0)
	local n = 5
	for k = 1, n do
		local a = math.pi * (k - 0.5) / n
		local at = center * C(-math.cos(a) * r, math.sin(a) * r, 0) * A(0, 0, -(a - math.pi / 2))
		box(parent, thick * 1.02, thick * 1.12, thick, at, (segs + k) % 2 == 0 and Config.RED or WHITE)
	end
	box(parent, thick, thick * 1.1, thick, cf * C(2 * r, height - thick * 0.45, 0), (segs + n + 1) % 2 == 0 and Config.RED or WHITE)
end

-- Montón de nieve de cubos (bajo, sin colisión). size = ancho.
local function mound(parent, at, size, turn)
	-- Tres bultos redondeados de distinto tamaño y giro: se lee como nieve amontonada, no como un
	-- escalón. Cada bulto es una cruz baja y un remate; la base se hunde un poco en el suelo.
	local cf = C(at) * A(0, turn or 0, 0)
	for k, lump in { { 0, 0, 0.62, 0.26 }, { 0.34, 0.14, 0.44, 0.19 }, { -0.31, -0.17, 0.36, 0.15 } } do
		local s, h = size * lump[3], size * lump[4]
		local base = cf * C(size * lump[1], -0.15, size * lump[2]) * A(0, k * 0.7, 0)
		box(parent, s, h * 0.6, s * 0.62, base * C(0, h * 0.3, 0), Config.SNOW)
		box(parent, s * 0.62, h * 0.6, s, base * C(0, h * 0.3, 0), Config.SNOW)
		box(parent, s * 0.56, h * 0.45, s * 0.56, base * C(0, h * 0.6 + h * 0.2, 0), SNOW_LIGHT)
	end
end

-- Disco escalonado de celdas (filas a lo largo de X). Para el pedestal.
local function disc(parent, center, r, y0, height, colors, props, cell)
	cell = cell or 2
	local n = math.floor(r / cell)
	for k = -n, n do
		local z = k * cell
		local imax = math.floor(math.sqrt(math.max(0, r * r - z * z)) / cell)
		box(parent, (2 * imax + 1) * cell, height, cell, center * C(0, y0 + height / 2, z), colors[k % #colors + 1], props)
	end
end

-- Abeto pequeño en sierra: cada piso, una losa ancha y otra estrecha, en cruz (unas 35 piezas).
local function fir(parent, at, height, width)
	local model = Instance.new("Model")
	model.Name = "Abeto"
	local trunk = math.max(0.8, height * 0.1)
	box(model, width * 0.2, trunk + 0.6, width * 0.2, C(at + V(0, (trunk + 0.6) / 2, 0)), WOOD, { CanCollide = true })
	local star = math.max(0.8, width * 0.16)
	local tiers = math.max(4, math.round(height / 1.9))
	local step = (height - trunk - star * 0.5) / tiers
	local n = 0
	for i = 0, tiers - 1 do
		local w = width * (1 - i / tiers * 0.78)
		local y = trunk + step * i
		for k, f in { 1, 0.7 } do
			local cf = C(at + V(0, y + step * (k - 0.5) * 0.5, 0))
			local color = LEAF[k == 1 and 4 or 3]
			box(model, w * f, step * 0.5, w * f * 0.66, cf, color)
			box(model, w * f * 0.66, step * 0.5, w * f, cf, color)
			box(model, w * f * 0.84, step * 0.5 - 0.06, w * f * 0.84, cf, LEAF[2])
		end
		n += 1
		local turn = C(at + V(0, y + step * 0.2, 0)) * A(0, RAD(i * 97), 0)
		bulb(model, (turn * C(0, 0, w / 2 + 0.05)).Position, n + i, math.max(0.4, width * 0.08))
		if i % 2 == 0 then
			box(model, width * 0.1 + 0.3, width * 0.1 + 0.3, width * 0.1 + 0.3, turn * C(w * 0.33, -step * 0.05, -w * 0.33), BAUBLES[i % #BAUBLES + 1])
		end
	end
	local top = C(at + V(0, height - star * 0.5, 0))
	box(model, star, star, star * 0.4, top * A(0, 0, RAD(45)), Config.GOLD, { Material = Enum.Material.Neon })
	box(model, star * 0.4, star, star, top * A(RAD(45), 0, 0), Config.GOLD, { Material = Enum.Material.Neon })
	model.Parent = parent
	return model
end

-- Muñeco de nieve grande, de cubos. cf en el suelo, mirando a -Z.
local function ball(parent, cf, r, h, color, solid)
	local props = solid and SOLID or nil
	box(parent, r * 2, h * 0.62, r * 1.24, cf, color, props)
	box(parent, r * 1.24, h * 0.62, r * 2, cf, color, props)
	box(parent, r * 1.52, h, r * 1.52, cf, color, props)
end
local function snowman(parent, cf)
	local model = Instance.new("Model")
	model.Name = "MunecoNieve"
	box(model, 7.2, 0.4, 6.4, cf * C(0, 0.2, 0), SNOW_SHADE) -- nieve al pie
	ball(model, cf * C(0, 2.5, 0), 2.8, 4.6, Config.SNOW, true)
	ball(model, cf * C(0, 6.3, 0), 2.1, 3.6, Config.SNOW)
	ball(model, cf * C(0, 9.3, 0), 1.55, 2.8, SNOW_LIGHT)
	-- Cara: ojos, nariz de zanahoria y sonrisa de carbón.
	for _, s in { -1, 1 } do
		box(model, 0.42, 0.48, 0.3, cf * C(s * 0.55, 9.75, -1.6), COAL)
	end
	box(model, 0.5, 0.5, 1.2, cf * C(0, 9.25, -2.1), RGB(255, 136, 44))
	box(model, 0.3, 0.3, 0.7, cf * C(0, 9.25, -2.95), RGB(240, 110, 30))
	for i, p in { { -0.75, 8.75 }, { -0.3, 8.5 }, { 0.3, 8.5 }, { 0.75, 8.75 } } do
		box(model, 0.3, 0.3, 0.25, cf * C(p[1], p[2], -1.58 - (i % 2) * 0.02), COAL)
	end
	for i = 0, 2 do -- botones
		box(model, 0.45, 0.45, 0.3, cf * C(0, 5.3 + i * 0.85, -2.18), COAL)
	end
	-- Bufanda roja con su punta y gorro de copa con cinta.
	box(model, 3.1, 0.6, 3.1, cf * C(0, 7.95, 0), Config.RED)
	box(model, 0.7, 1.7, 0.35, cf * C(0.75, 7.05, -2.05) * A(0, 0, RAD(-8)), Config.RED)
	box(model, 0.7, 0.25, 0.37, cf * C(0.66, 6.3, -2.06) * A(0, 0, RAD(-8)), WHITE)
	box(model, 3.4, 0.3, 3.4, cf * C(0, 10.82, 0), COAL)
	box(model, 2.2, 2.1, 2.2, cf * C(0, 11.97, 0), COAL)
	box(model, 2.26, 0.45, 2.26, cf * C(0, 11.25, 0), Config.RED)
	box(model, 0.5, 0.5, 0.3, cf * C(0.6, 11.25, -1.2), Config.GREEN)
	-- Brazos de rama.
	for _, s in { -1, 1 } do
		local arm = cf * C(s * 3.2, 7.0, 0) * A(0, 0, RAD(s * 28))
		box(model, 2.8, 0.3, 0.3, arm, WOOD)
		box(model, 0.9, 0.22, 0.22, arm * C(s * 1.2, 0.35, 0) * A(0, 0, RAD(s * 40)), WOOD)
	end
	model.Parent = parent
	return model
end

------------------------------------------------------------------ SUELO Y SITIO LIBRE
local ground = RaycastParams.new()
ground.FilterType = Enum.RaycastFilterType.Include

local function floorAt(x, z, near)
	local hit = workspace:Raycast(V(x, near + 24, z), V(0, -34, 0), ground)
	return hit and math.abs(hit.Position.Y - near) < 7 and hit.Position or nil
end

-- Sitio sin nada que estorbe (el suelo y las matas pequeñas no cuentan).
local function free(at, width)
	for _, part in workspace:GetPartBoundsInBox(C(at + V(0, 8, 0)), V(width, 13, width)) do
		if part.Name ~= "Ground" and part.Name ~= "Tile" and part.Name ~= "Limit" and part.Size.Magnitude > 3 then
			return false
		end
	end
	return true
end

-- Hueco libre de sx x sy x sz encima de at: no cuenta lo que no sobresale del suelo.
local function clear(at, sx, sy, sz)
	for _, part in workspace:GetPartBoundsInBox(C(at + V(0, sy / 2 + 0.3, 0)), V(sx, sy, sz)) do
		if part.Transparency < 1 then
			local cf, s = part.CFrame, part.Size
			local top = cf.Y + 0.5 * (math.abs(cf.RightVector.Y) * s.X + math.abs(cf.UpVector.Y) * s.Y + math.abs(cf.LookVector.Y) * s.Z)
			if top > at.Y + 0.4 then
				return false
			end
		end
	end
	return true
end

------------------------------------------------------------------ EL GRAN ABETO
-- Pisos en sierra: cuántas capas de 2 studs tiene cada piso, de abajo arriba.
local TIERS = { 4, 4, 4, 3, 3, 3, 2 }
local CELL = 2
local R0 = 17 -- radio de la capa de abajo
local ENVELOPE = 0.7 -- lo que se estrecha el árbol por capa
local INSIDE = 1.6 -- lo que se estrecha cada piso por capa (la sierra)

local function cellKey(i, k)
	return (i + 40) * 128 + (k + 40)
end

local function cellsOf(r)
	local set = {}
	local n = math.floor((r + 0.3) / CELL)
	for i = -n, n do
		for k = -n, n do
			local x, z = i * CELL, k * CELL
			if x * x + z * z <= (r + 0.3) * (r + 0.3) then
				set[cellKey(i, k)] = true
			end
		end
	end
	return set, n
end

-- Abeto de unos 60 studs con pedestal, regalos, bolas, luces, espumillón y estrella.
-- at = centro en el suelo. Devuelve el modelo.
local function granAbeto(parent, at)
	local model = Instance.new("Model")
	model.Name = "GranAbeto"
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent -- se ve desde todo el bosque
	local base = C(at)
	-- Pedestal de piedra en dos escalones: se pisa (sitio para la foto).
	disc(model, base, 20, 0, 1, { STONE[2] }, SOLID)
	disc(model, base, 17.5, 1, 1, { STONE[3] }, SOLID)
	-- Tronco con raíces.
	box(model, 4, 8, 4, base * C(0, 6, 0), BARK[1], SOLID)
	box(model, 1, 3, 4.2, base * C(1, 3.6, 0), BARK[3])
	for k = 0, 3 do
		box(model, 1.4, 1.2, 1.7, base * A(0, k * math.pi / 2, 0) * C(0.4, 2.6, -2.6), BARK[2], SOLID)
	end
	-- Copa: capas de 2 studs hechas de celdas de 2 x 2. Lo de dentro va en filas de un color;
	-- lo que se ve (por arriba o de lado) va celda a celda con su tono.
	local layers = {}
	local j = 0
	for t, count in TIERS do
		local start = R0 - ENVELOPE * j
		for k = 0, count - 1 do
			table.insert(layers, { r = start - INSIDE * k, tier = t, first = k == 0 })
			j += 1
		end
	end
	local F0 = 5 -- altura de la primera capa sobre el suelo
	local sets, sizes = {}, {}
	for idx, layer in layers do
		sets[idx], sizes[idx] = cellsOf(layer.r)
	end
	local foliage = Instance.new("Model")
	foliage.Name = "Copa"
	foliage.Parent = model
	local sides, tips, snowy = {}, {}, {}
	for idx, layer in layers do
		local set, n = sets[idx], sizes[idx]
		local above = sets[idx + 1] or {}
		local below = sets[idx - 1]
		local yc = F0 + (idx - 1) * 2 + 1
		for k = -n, n do
			local run, runColor, runFrom = 0, nil, 0
			local function flush()
				if run > 0 then
					local x = (runFrom + (run - 1) / 2) * CELL
					box(foliage, run * CELL, 2, CELL, base * C(x, yc, k * CELL), runColor, SOLID)
				end
				run, runColor = 0, nil
			end
			for i = -n, n + 1 do
				local color = nil
				if set[cellKey(i, k)] then
					local side = not (set[cellKey(i + 1, k)] and set[cellKey(i - 1, k)] and set[cellKey(i, k + 1)] and set[cellKey(i, k - 1)])
					local top = not above[cellKey(i, k)]
					local x, z = i * CELL, k * CELL
					local d = math.sqrt(x * x + z * z)
					if side or top then
						local h = hash(i, k, idx)
						local tone
						if top then
							tone = if layer.first then (h > 0.6 and 5 or 4) else (h > 0.68 and 4 or 3)
						else -- de lado y tapada por arriba: a la sombra del piso de encima
							tone = h > 0.62 and 2 or 1
						end
						color = LEAF[tone]
						if side then
							-- hacia fuera: el lado libre que más mira al exterior
							local best, out = -2, nil
							for _, dir in { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } } do
								if not set[cellKey(i + dir[1], k + dir[2])] then
									local dot = if d > 0 then (dir[1] * x + dir[2] * z) / d else 0
									if dot > best then
										best, out = dot, dir
									end
								end
							end
							local entry = { i = i, k = k, idx = idx, x = x, z = z, y = yc, out = out, angle = math.atan2(z, x) }
							table.insert(sides, entry)
							if layer.first then
								entry.hangs = not (below and below[cellKey(i, k)])
								table.insert(tips, entry)
								if top and hash(k, i, idx * 3) < 0.26 then
									table.insert(snowy, entry)
								end
							end
						end
					else
						color = LEAF[1]
					end
				end
				if color ~= runColor then
					flush()
					if color then
						runColor, runFrom = color, i
					end
				end
				if color then
					run += 1
				end
			end
			flush()
		end
	end
	local topY = F0 + #layers * 2
	-- Nieve en algunas puntas (poca: se ve verde).
	for _, e in snowy do
		box(model, 1.7, 0.36, 1.7, base * C(e.x + e.out[1] * 0.1, e.y + 1.18, e.z + e.out[2] * 0.1), SNOW_LIGHT)
	end
	-- Bolas colgando de las puntas de cada piso.
	local used = {}
	local count = 0
	local anchors = {}
	for t = 1, #TIERS - 1 do
		anchors[t] = {}
		local list = {}
		local radius = 0
		for _, e in tips do
			if layers[e.idx].tier == t then
				table.insert(list, e)
				radius = layers[e.idx].r
			end
		end
		local want = math.max(2, math.round(radius * 0.55))
		local offset = t * 2.39996
		for m = 0, want - 1 do
			local target = offset + m * 2 * math.pi / want
			local best, bestDiff = nil, math.huge
			for _, e in list do
				if not used[e] then
					local diff = math.abs((e.angle - target + math.pi) % (2 * math.pi) - math.pi)
					if diff < bestDiff then
						best, bestDiff = e, diff
					end
				end
			end
			if best then
				used[best] = true
				count += 1
				local size = 1.15 + hash(count, t, 7) * 0.5
				local color = BAUBLES[count % #BAUBLES + 1]
				local props = { Reflectance = 0.15 }
				local ax, az, ay
				if best.hangs then -- cuelga bajo la punta
					local bottom = best.y - 1
					ax, az, ay = best.x + best.out[1] * 0.45, best.z + best.out[2] * 0.45, bottom - 0.05
					local p = base * C(ax, 0, az)
					box(model, 0.5, 0.34, 0.5, p * C(0, bottom - 0.17, 0), RGB(214, 172, 66))
					box(model, size, size, size, p * C(0, bottom - 0.34 - size / 2, 0), color, props)
				else -- pegada al lado
					ax, az = best.x + best.out[1] * (CELL / 2 + size * 0.22), best.z + best.out[2] * (CELL / 2 + size * 0.22)
					ay = best.y - 0.2 + size / 2
					local p = base * C(ax, best.y - 0.2, az)
					box(model, size, size, size, p, color, props)
					box(model, 0.45, 0.3, 0.45, p * C(0, size / 2 + 0.12, 0), RGB(214, 172, 66))
				end
				table.insert(anchors[t], { a = math.atan2(az, ax), r = math.sqrt(ax * ax + az * az), y = ay })
			end
		end
	end
	-- Cuentas doradas que cuelgan de bola a bola por fuera de cada piso (los cinco de abajo).
	for t = 1, math.min(5, #TIERS - 1) do
		local list = anchors[t]
		table.sort(list, function(a, b)
			return a.a < b.a
		end)
		for m = 1, #list do
			local a, b = list[m], list[m % #list + 1]
			local span = (b.a - a.a) % (2 * math.pi)
			if #list == 1 then
				break
			end
			local sag = 0.7 + span * a.r * 0.06
			local last
			for u = 0, 6 do
				local f = u / 6
				local angle = a.a + span * f
				local radius = a.r + (b.r - a.r) * f + 0.35 + math.sin(f * math.pi) * 0.3
				local p = V(math.cos(angle) * radius, a.y + (b.y - a.y) * f - math.sin(f * math.pi) * sag, math.sin(angle) * radius)
				if last then
					local q1, q2 = (base * C(last)).Position, (base * C(p)).Position
					box(model, 0.34, 0.34, (q2 - q1).Magnitude + 0.2, CFrame.lookAt((q1 + q2) / 2, q2), TINSEL, { Reflectance = 0.2 })
				end
				last = p
			end
		end
	end
	-- Luces repartidas por los lados (separadas al menos 3 studs).
	local lights = {}
	local order = {}
	for _, e in sides do
		if not used[e] then
			table.insert(order, { e = e, h = hash(e.i * 3, e.k * 5, e.idx) })
		end
	end
	table.sort(order, function(a, b)
		return a.h < b.h
	end)
	local n = 0
	for _, item in order do
		local e = item.e
		local p = V(e.x + e.out[1] * (CELL / 2 + 0.1), e.y + (item.h - 0.5) * 0.8, e.z + e.out[2] * (CELL / 2 + 0.1))
		local ok = true
		for _, q in lights do
			if (q - p).Magnitude < 3.3 then
				ok = false
				break
			end
		end
		if ok then
			table.insert(lights, p)
			n += 1
			bulb(model, (base * C(p)).Position, n, 0.7)
		end
	end
	-- Estrella de píxeles en dos planos cruzados, con luz.
	local STAR = {
		".....#.....",
		"....###....",
		"....###....",
		"###########",
		".#########.",
		"..#######..",
		"...#####...",
		"..###.###..",
		"..##...##..",
		".##.....##.",
		".#.......#.",
	}
	local px = 0.75
	local starBase = topY - 1.5
	local starModel = Instance.new("Model")
	starModel.Name = "Estrella"
	local core
	for plane = 0, 2 do
		local turn = base * A(0, plane * math.pi / 3, 0)
		for row, text in STAR do
			local y = starBase + (#STAR - row + 0.5) * px
			local i = 1
			while i <= #text do
				if string.sub(text, i, i) == "#" then
					local j2 = i
					while j2 + 1 <= #text and string.sub(text, j2 + 1, j2 + 1) == "#" do
						j2 += 1
					end
					local x = ((i + j2) / 2 - 6) * px
					local part = box(starModel, (j2 - i + 1) * px, px, px * (1 - plane * 0.03), turn * C(x, y, 0), Config.GOLD, { Material = Enum.Material.Neon })
					if row == 5 and plane == 0 then
						core = part
					end
					i = j2 + 1
				else
					i += 1
				end
			end
		end
	end
	box(starModel, 0.8, 3.5, 0.8, base * C(0, topY + 0.75, 0), RGB(214, 172, 66)) -- vástago
	starModel.Parent = model
	if core then
		local glow = Instance.new("PointLight")
		glow.Color, glow.Range, glow.Brightness, glow.Shadows = Config.GOLD, 40, 1.4, false
		glow.Parent = core
	end
	-- Regalos sobre el escalón de fuera, en grupos de tres (uno grande mirando a la aparición).
	local g = 0
	for _, group in { { 90, 1.15 }, { 212, 1 }, { 332, 1 } } do
		for m, spot in { { -6, 18.9 }, { 0, 18.7 }, { 6.5, 18.95 } } do
			g += 1
			local a = RAD(group[1] + spot[1])
			local s = group[2] * (m == 2 and 1.18 or 0.86 + hash(g, 3, 1) * 0.2)
			local w, h, d = 2.1 * s, (1.5 + hash(g, 5, 2) * 0.7) * s, 1.9 * s
			local cf = base * C(math.cos(a) * spot[2], 1, math.sin(a) * spot[2]) * A(0, -a + RAD(90 + (hash(g, 1, 9) - 0.5) * 14), 0)
			gift(model, cf, w, h, d, GIFTS[g % #GIFTS + 1], RIBBONS[g % #RIBBONS + 1], true)
		end
	end
	-- Y un montón al pie, delante (lo primero que se ve al llegar).
	local front = base * C(0, 0, 22.4) * A(0, RAD(8), 0)
	gift(model, front * C(-1.4, 0, 0), 2.8, 2.4, 2.6, Config.RED, Config.GOLD, true)
	gift(model, front * C(1.6, 0, 0.3) * A(0, RAD(-14), 0), 2.2, 1.7, 2.2, RGB(64, 124, 226), WHITE, true)
	gift(model, front * C(-1.3, 2.4, 0.1) * A(0, RAD(22), 0), 1.6, 1.4, 1.6, RGB(242, 238, 228), Config.RED, true)
	model.Parent = parent
	return model, topY
end

------------------------------------------------------------------ PLAZA ANTIGUA
local function oldPlaza(folder)
	local map = workspace:FindFirstChild("Map")
	if not (map and map:FindFirstChild("Plaza")) then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Plaza"
	local at = floorAt(-36, -8, 2)
	if at and free(at, 13) then
		fir(model, at, 22, 12)
		for i, p in { { 6, 6.5 }, { 2, 8 }, { -4.5, 7 }, { 8, 1.5 }, { 7.4, -4.5 } } do
			local s = 1.6 + i % 3 * 0.45
			gift(model, C(at + V(p[1], 0, p[2])) * A(0, RAD(i * 37), 0), s, s * 0.8, s, GIFTS[i % #GIFTS + 1], RIBBONS[i % #RIBBONS + 1])
		end
	end
	local man = floorAt(24, 46, 2)
	if man then
		snowman(model, CFrame.lookAt(man, V(0, man.Y, 62)))
	end
	local sign = floorAt(16, 78, 2)
	if sign then
		Models.postSign(model, CFrame.lookAt(sign, V(0, sign.Y, 60)), 13, 4, "¡Feliz Navidad!", Config.RED)
	end
	for _, s in { -1, 1 } do -- de farola a farola y del castillete a cada farola
		garland(model, V(-25, 10, s * 27), V(25, 10, s * 27), 2.2, { lights = true, step = 3 })
		for _, x in { -1, 1 } do
			garland(model, V(x * 5, 26, s * 5), V(x * 25, 10.4, s * 27), 2, { step = 3 })
		end
	end
	model.Parent = folder
end

-- Dos abetos con luces a los lados del camino de cada puerta (solo zonas cuadradas).
local function gate(folder, field)
	local f = field.entry == "E" and 1 or -1
	local model = Instance.new("Model")
	model.Name = "Puerta" .. field.id
	local tops = {}
	for _, s in { -1, 1 } do
		for _, spot in { { 84, 15 }, { 80, 19 }, { 90, 14 }, { 96, 14 }, { 102, 14 } } do
			local at = floorAt(field.center.X + spot[1] * f, field.center.Z + spot[2] * s, field.center.Y)
			if at and free(at, 6) then
				fir(model, at, 12, 6)
				gift(model, C(at + V(-f * 1, 0, -s * 4)), 1.5, 1.2, 1.5, s > 0 and Config.RED or Config.GREEN, Config.GOLD)
				tops[s] = at + V(0, 11.5, 0)
				break
			end
		end
		local cane = floorAt(field.center.X + 76 * f, field.center.Z + 12.5 * s, field.center.Y)
		if cane and free(cane, 1.5) then
			candyCane(model, C(cane) * A(0, RAD(s > 0 and 90 or -90), 0), 6, 0.8)
		end
	end
	if tops[1] and tops[-1] then
		lightString(model, tops[1], tops[-1], 1.6, 3)
	end
	model.Parent = folder
end

-- Dentro de cada zona cuadrada: abetos, regalos y nieve en sitios libres, lejos de la puerta.
local function inside(folder, field)
	local f = field.entry == "E" and 1 or -1
	local model = Instance.new("Model")
	model.Name = "Zona" .. field.id
	local islands = field.theme == "islands"
	local rng = Random.new(2026 + field.id)
	local list = {}
	if islands then
		for x = -64, 64, 8 do
			for z = -64, 64, 8 do
				table.insert(list, { x, z })
			end
		end
	else
		for i = -62, 62, 4 do
			table.insert(list, { i, -62 })
			table.insert(list, { i, 62 })
			table.insert(list, { -62, i })
		end
	end
	rng:Shuffle(list)
	local used, trees, piles = {}, 0, 0
	for _, p in list do
		if trees >= 4 and piles >= 5 then
			break
		end
		local wantTree = trees < 4
		local at = floorAt(field.center.X + p[1] * f, field.center.Z + p[2], field.center.Y)
		local ok = at ~= nil
		for _, other in used do
			ok = ok and (other - at).Magnitude > (islands and 18 or 24)
		end
		if ok and free(at, wantTree and 7 or 4) then
			table.insert(used, at)
			if wantTree then
				trees += 1
				fir(model, at, 10 + trees * 1.5, 6)
				if trees % 2 == 0 then
					gift(model, C(at + V(3.6, 0, 1)), 1.8, 1.4, 1.8, trees == 2 and Config.RED or Config.GREEN, Config.GOLD)
				end
			else
				piles += 1
				if field.theme ~= "volcano" and field.theme ~= "coral" then
					mound(model, at, 3 + piles % 3, piles)
				end
				gift(model, C(at + V(2.8, 0, 2)) * A(0, piles, 0), 1.5, 1.2, 1.5, piles % 2 == 0 and Config.RED or RGB(64, 124, 226), Config.GOLD)
			end
		end
	end
	model.Parent = folder
end

-- Camino a las zonas: guirnaldas de farola a farola sobre la avenida y abetos en la superficie.
local function avenue(folder)
	local map = workspace:FindFirstChild("Map")
	if not (map and map:FindFirstChild("Plaza")) then
		return
	end
	local model = Instance.new("Model")
	model.Name = "Avenida"
	for _, row in { { -900, -1380, -40 }, { -1620, -2030, 40 } } do
		for z = row[1], row[2], -64 do
			lightString(model, V(-14, row[3] + 9.6, z), V(14, row[3] + 9.6, z), 1.4, 3)
		end
	end
	for i, p in { { -15, -112 }, { -40, -150 }, { -66, -200 }, { -30, -262 }, { -34, -330 }, { 12, -440 }, { 12, -540 }, { -14, -680 }, { 15, 112 }, { -15, 124 }, { 17, 136 } } do
		local hit = workspace:Raycast(V(p[1], 60, p[2]), V(0, -80, 0), ground)
		if hit and hit.Instance.Name == "Ground" and free(hit.Position, 6) then
			fir(model, hit.Position, 11 + i % 3, 6)
		end
	end
	model.Parent = folder
end

------------------------------------------------------------------ PUNTOS DE VENTA Y TIENDAS
-- Casas de MapProps (house): medidas y dónde está el mostrador respecto al centro de la base.
local HOUSES = {
	Taladros = { w = 26, d = 18, h = 12, counter = 5 },
	Robots = { w = 26, d = 18, h = 12, counter = 5 },
	Vender = { w = 22, d = 14, h = 11, counter = 3.4, highSign = true, pad = true },
}

-- Unos regalos delante, donde haya sitio (lista de sitios en coordenadas de cf, por orden).
local function giftsAt(model, cf, spots, want)
	local placed = 0
	for i, p in spots do
		if placed >= want then
			break
		end
		local at = (cf * C(p[1], 0, p[2])).Position
		local y = floorAt(at.X, at.Z, at.Y)
		if y then
			at = V(at.X, y.Y, at.Z)
			if clear(at, 2.6, 2.4, 2.6) then
				placed += 1
				local s = 1 + (i % 3) * 0.2
				gift(model, C(at) * (cf - cf.Position) * A(0, RAD(i * 23), 0), 1.8 * s, 1.4 * s, 1.7 * s, GIFTS[(i + 2) % #GIFTS + 1], RIBBONS[i % #RIBBONS + 1])
			end
		end
	end
end

local function house(folder, shop, counter, spec)
	local model = Instance.new("Model")
	model.Name = "Navidad_" .. shop.Name
	local cf = counter.CFrame * C(0, -2.7, spec.counter)
	local w, d, h = spec.w, spec.d, spec.h
	local base = h + 1.2
	local W, D = w + 3.84, d + 4.8
	-- Guirnalda de abeto con luces bajo el alero de delante (a los lados del cartel si cuelga ahí).
	local z, y = -(D / 2 - 0.1), base - 0.45
	local edge = W / 2 - 1.2
	if spec.highSign then
		local gap = w * 0.23 + 1.2
		for _, s in { -1, 1 } do
			garland(model, (cf * C(s * edge, y, z)).Position, (cf * C(s * gap, y, z)).Position, 1, { seed = s })
		end
	else
		local third = edge * 2 / 3
		for k = 0, 2 do
			local a, b = -edge + third * k, -edge + third * (k + 1)
			garland(model, (cf * C(a, y, z)).Position, (cf * C(b, y, z)).Position, 1.1, { seed = k * 3 })
			if k > 0 then
				bow(model, cf * C(a, y - 0.2, z - 0.45), 1.1)
			end
		end
	end
	-- Coronas en los dos postes de delante.
	for _, s in { -1, 1 } do
		wreath(model, cf * C(s * (w / 2 - 0.7), 0.8 + h * 0.55, -(d / 2 + 0.42)), 1.25)
	end
	-- Un poco de nieve en la cumbrera.
	local layers = math.max(3, math.round(D / 2 / 2.4))
	local top = base + layers * 1.5
	box(model, W - 1.4, 0.3, 1.1, cf * C(0, top + 1.1, 0), SNOW_LIGHT)
	-- Regalos junto a la entrada, donde quepan.
	giftsAt(model, cf, { { -w / 2 + 1.6, -d / 2 - 3.4 }, { w / 2 - 1.6, -d / 2 - 3.4 }, { -w / 2 - 1.8, -d / 2 + 1 }, { w / 2 + 1.8, -d / 2 + 1 }, { -w / 2 + 4, -d / 2 - 4.6 } }, 2)
	if spec.pad then
		-- Báscula de Don Bellota: luces por el borde, bastones en las esquinas y un abeto.
		local pad = cf * C(0, 0, -16)
		local seed = 0
		for _, s in { -1, 1 } do
			for k = 0, 4 do
				seed += 1
				bulb(model, (pad * C(-4 + k * 2, 1.4, s * 2.8)).Position, seed, 0.5)
			end
			for k = 0, 1 do
				seed += 1
				bulb(model, (pad * C(s * 4.9, 1.4, -1 + k * 2)).Position, seed, 0.5)
			end
		end
		for _, s in { -1, 1 } do
			candyCane(model, pad * C(s * 6.9, 0, -5.3) * A(0, RAD(s > 0 and 0 or 180), 0), 6.2, 0.8)
		end
		local tree = (pad * C(9.6, 0, -1.6)).Position
		local spot = floorAt(tree.X, tree.Z, tree.Y)
		if spot and clear(spot, 5.6, 6, 5.6) then
			fir(model, spot, 9, 6)
		end
	end
	model.Parent = folder
end

-- Puesto pequeño de VENDER (MineStalls): luces bajo el toldo, bastones y regalos.
local function stall(folder, shop, counter)
	local model = Instance.new("Model")
	model.Name = "Navidad_" .. shop.Name
	local cf = counter.CFrame * C(0, -1.5, 1)
	lightString(model, (cf * C(-5.8, 6.15, -3.7)).Position, (cf * C(5.8, 6.15, -3.7)).Position, 0.5, 1.7, 2)
	for _, s in { -1, 1 } do
		candyCane(model, cf * C(s * 6.3, 0, -2.6) * A(0, RAD(s > 0 and 0 or 180), 0), 5, 0.7)
	end
	bow(model, cf * C(0, 6.75, -4.05), 0.9)
	giftsAt(model, cf, { { -7.2, 0.8 }, { 7.2, 1 }, { -7.6, 3.4 }, { 7.6, 3.6 } }, 2)
	model.Parent = folder
end

-- Puesto de venta de los caminos (MapProps.sellStand).
local function stand(folder, shop, counter)
	local model = Instance.new("Model")
	model.Name = "Navidad_" .. shop.Name
	local cf = counter.CFrame * C(0, -1.9, 1.4)
	lightString(model, (cf * C(-7, 7.2, -4.3)).Position, (cf * C(7, 7.2, -4.3)).Position, 0.6, 1.8, 4)
	for _, s in { -1, 1 } do
		candyCane(model, cf * C(s * 7.3, 0, -3.4) * A(0, RAD(s > 0 and 0 or 180), 0), 5.5, 0.75)
	end
	giftsAt(model, cf, { { -8.6, 0 }, { 8.6, 0 }, { -8.6, 3 }, { 8.6, 3 } }, 2)
	model.Parent = folder
end

-- Taller de Brainbots (BosqueBuilder.taller): guirnalda bajo el tejado y regalos.
local function taller(folder, counter)
	local model = Instance.new("Model")
	model.Name = "Navidad_Brainbots"
	local cf = counter.CFrame * C(-4, -2.7, 4)
	for _, s in { -1, 1 } do
		garland(model, (cf * C(s * 11.4, 9.85, -9.3)).Position, (cf * C(s * 0.4, 9.85, -9.3)).Position, 0.9, { seed = s * 5 })
	end
	bow(model, cf * C(0, 9.6, -9.8), 1.3)
	giftsAt(model, cf, { { -9, -11 }, { 9.5, -11 }, { -12.5, -9 } }, 2)
	model.Parent = folder
end

-- Caja Fuerte: arco de abeto con luces alrededor de la puerta redonda y lazo arriba.
local function vaultDoor(folder, door)
	local model = Instance.new("Model")
	model.Name = "Navidad_CajaFuerte"
	local cf = door.CFrame * C(0, -5.6, 5.4) -- base del edificio (frente a -Z)
	local center = cf * C(0, 5.6, -5.95)
	local r = 5.3
	local last = (center * C(r, -4.2, 0)).Position
	local points = { last, (center * C(r, 0, 0)).Position }
	for k = 1, 9 do
		local a = math.pi * k / 10
		table.insert(points, (center * C(math.cos(a) * r, math.sin(a) * r, 0)).Position)
	end
	table.insert(points, (center * C(-r, 0, 0)).Position)
	table.insert(points, (center * C(-r, -4.2, 0)).Position)
	for i = 2, #points do
		local a, b = points[i - 1], points[i]
		box(model, 0.85, 0.85, (b - a).Magnitude + 0.5, CFrame.lookAt((a + b) / 2, b), FIR[i % 2 + 1])
		bulb(model, b + (b - (center.Position)).Unit * 0.1 + (center.LookVector * 0.45), i, 0.55)
	end
	bow(model, center * C(0, r + 0.2, -0.5), 1.6)
	model.Parent = folder
end

local function shops(folder)
	local map = workspace:FindFirstChild("Map")
	if not map then
		return
	end
	for _, part in map:GetDescendants() do
		if part:IsA("BasePart") then
			local key = part:GetAttribute("Shop")
			local shop = part.Parent
			local ok, err = true, nil
			if key and shop then
				local spec = HOUSES[shop.Name]
				if spec and part.Name == "Counter" then
					ok, err = pcall(house, folder, shop, part, spec)
				elseif shop.Name == "PuestoMina" then
					ok, err = pcall(stall, folder, shop, part)
				elseif shop.Name == "PuestoDeVenta" then
					ok, err = pcall(stand, folder, shop, part)
				end
			elseif part.Name == "MostradorBrainbots" then
				ok, err = pcall(taller, folder, part)
			elseif part.Name == "PuertaCaja" then
				ok, err = pcall(vaultDoor, folder, part)
			end
			if not ok then
				warn("[Navidad] decorado de", part:GetFullName(), err)
			end
		end
	end
end

------------------------------------------------------------------ CAMPAMENTO DEL BOSQUE
-- Guarda en ServerStorage el Roble Abuelo y lo que haya bajo el abeto; vuelven al quitar el decorado.
-- Postal provisional en el tablón del cartel: un abeto de píxeles bajo la nieve (marcos de UI, no
-- piezas). Va por debajo (ZOffset -1): cuando llegue el dibujo «navidad» (CartelController), lo tapa.
local POSTAL = {
	"..............................",
	"..W...........YY.........W....",
	".............YYYY.............",
	"......W.......LG..............",
	".............LGGD.......W.....",
	"............LGRGGD............",
	"...W.......LGGGGBGD...........",
	"............LGGGGD.........W..",
	"...........LGYGGGGD...........",
	"..........LGGGGGRGGD..........",
	"..W......LGBGGGGGGYGD.....W...",
	"...........LGGGGGGD...........",
	"..........LGRGGGYGGD..........",
	".........LGGGGBGGGGGD.........",
	"........LGYGGGGGRGGGGD........",
	"........RRYRR.TT..BBWBB.......",
	"W.......YYYYY.TT..WWWWW.PPYP.W",
	"WWWWWWWWRRYRRWWWWWBBWBBWPPYPWW",
	"WWWWWWWWWWWWWWWWWWWWWWWWWWWWWW",
	"WWWWWWWWWWWWWWWWWWWWWWWWWWWWWW",
}
local POSTAL_COLORS = {
	W = RGB(238, 244, 252), Y = RGB(255, 206, 84), G = RGB(48, 128, 72), L = RGB(84, 160, 84),
	D = RGB(30, 92, 60), R = RGB(206, 44, 52), B = RGB(80, 150, 240), T = RGB(110, 72, 44),
	P = RGB(150, 84, 206),
}
local function postal(board)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "CartelProvisional"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 0.35
	gui.ZOffset = -1
	local sky = Instance.new("Frame")
	sky.Size = UDim2.fromScale(1, 1)
	sky.BorderSizePixel = 0
	sky.BackgroundColor3 = RGB(34, 48, 92)
	sky.Parent = gui
	local rows, cols = #POSTAL, #POSTAL[1]
	for r, line in POSTAL do
		local c = 1
		while c <= cols do
			local ch = string.sub(line, c, c)
			local run = c
			while run < cols and string.sub(line, run + 1, run + 1) == ch do
				run += 1
			end
			local color = POSTAL_COLORS[ch]
			if color then
				local pixel = Instance.new("Frame")
				pixel.BorderSizePixel = 0
				pixel.BackgroundColor3 = color
				pixel.Position = UDim2.fromScale((c - 1) / cols, (r - 1) / rows)
				pixel.Size = UDim2.fromScale((run - c + 1) / cols, 1 / rows)
				pixel.Parent = sky
			end
			c = run + 1
		end
	end
	gui.Parent = board
end

-- Escarcha encima de las cosas del campamento (vallas, farolas, poste, troncos): una tira fina de nieve
-- en cada cara de arriba que queda al aire. El suelo sigue verde: la nieve se ve en lo alto, no en el
-- prado. Se calcula con las piezas reales, así que si el mapa mueve algo, la nieve va detrás.
local FROSTED = { Valla = true, Farola = true, Poste = true, Tronco = true }
local function frost(parent, camp)
	local made = 0
	for _, prop in camp:GetChildren() do
		if FROSTED[prop.Name] and prop:IsA("Model") then
			local parts = {}
			for _, d in prop:GetDescendants() do
				if d:IsA("BasePart") and d.Transparency < 0.3 then
					local cf, size = d.CFrame, d.Size
					local hx = math.abs(cf.RightVector.X) * size.X / 2 + math.abs(cf.UpVector.X) * size.Y / 2 + math.abs(cf.LookVector.X) * size.Z / 2
					local hy = math.abs(cf.RightVector.Y) * size.X / 2 + math.abs(cf.UpVector.Y) * size.Y / 2 + math.abs(cf.LookVector.Y) * size.Z / 2
					local hz = math.abs(cf.RightVector.Z) * size.X / 2 + math.abs(cf.UpVector.Z) * size.Y / 2 + math.abs(cf.LookVector.Z) * size.Z / 2
					local p = cf.Position
					table.insert(parts, { part = d, x0 = p.X - hx, x1 = p.X + hx, y0 = p.Y - hy, y1 = p.Y + hy, z0 = p.Z - hz, z1 = p.Z + hz })
				end
			end
			-- ¿Hay algo encima de este punto de la cara de arriba (o la tapa por dentro)?
			local function covered(me, at, top)
				for _, o in parts do
					if o ~= me and at.X > o.x0 and at.X < o.x1 and at.Z > o.z0 and at.Z < o.z1 and o.y1 > top + 0.02 and o.y0 < top + 8 then
						return true
					end
				end
				return false
			end
			for _, info in parts do
				local d = info.part
				local cf, size = d.CFrame, d.Size
				if cf.UpVector.Y > 0.98 and d.Material ~= Enum.Material.Neon and d.CastShadow and size.X >= 0.4
					and size.Z >= 0.4 and math.min(size.X, size.Z) <= 3.5 then
					local top = info.y1
					local alongX = size.X >= size.Z
					local length = if alongX then size.X else size.Z
					local width = if alongX then size.Z else size.X
					local n = math.max(1, math.floor(length))
					local seg = length / n
					local run = nil
					for k = 1, n + 1 do
						local open = false
						if k <= n then
							local off = -length / 2 + (k - 0.5) * seg
							local at = (cf * (if alongX then C(off, size.Y / 2, 0) else C(0, size.Y / 2, off))).Position
							open = not covered(info, at, top)
						end
						if open and not run then
							run = k
						elseif not open and run then
							local a, b = -length / 2 + (run - 1) * seg, -length / 2 + (k - 1) * seg
							local mid, len = (a + b) / 2, b - a - 0.08
							local sx, sz = if alongX then len else width - 0.08, if alongX then width - 0.08 else len
							local place = cf * (if alongX then C(mid, size.Y / 2 + 0.11, 0) else C(0, size.Y / 2 + 0.11, mid))
							box(parent, sx, 0.22, sz, place, SNOW_LIGHT)
							made += 1
							run = nil
						end
					end
				end
			end
		end
	end
	return made
end

local function stash(folder, camp, center, radius)
	local store = ServerStorage:FindFirstChild("NavidadGuardado")
	if not store then
		store = Instance.new("Folder")
		store.Name = "NavidadGuardado"
		store.Parent = ServerStorage
	end
	local moved = {}
	for _, child in camp:GetChildren() do
		if child:IsA("Model") and not child:FindFirstChildWhichIsA("ProximityPrompt", true) then
			local cf = child:GetBoundingBox()
			local flat = V(cf.X - center.X, 0, cf.Z - center.Z).Magnitude
			if child.Name == "RobleAbuelo" or flat < radius then
				table.insert(moved, child)
				child.Parent = store
			end
		end
	end
	folder.Destroying:Connect(function()
		for _, child in moved do
			if child.Parent == store and camp.Parent then
				child.Parent = camp
			end
		end
	end)
	return #moved
end

local function bosque(folder)
	local map = workspace:FindFirstChild("Map")
	local root = map and map:FindFirstChild("Bosque")
	local services = game:GetService("ServerScriptService"):FindFirstChild("Server")
	services = services and services:FindFirstChild("Services")
	local builder = services and services:FindFirstChild("BosqueBuilder")
	if not root or not builder then
		return
	end
	local B = require(builder)
	local camp = root:FindFirstChild("Campamento")
	local terrainOnly = RaycastParams.new()
	terrainOnly.FilterType = Enum.RaycastFilterType.Include
	terrainOnly.FilterDescendantsInstances = { root:FindFirstChild("Relieve") or workspace.Terrain }
	local function soil(p)
		local hit = workspace:Raycast(V(p.X, p.Y + 60, p.Z), V(0, -120, 0), terrainOnly)
		return hit and hit.Position or nil
	end
	local function at(x, z)
		local p = B.plaza(x, z)
		return soil(p) or p
	end
	-- Nieve amontonada solo en la Pradera (o fuera de las zonas): nada en arena, setas ni cantera.
	local function snowy(p)
		local zone = Zonas.at(V(p.X, p.Y, p.Z))
		return zone == nil or zone == 1
	end
	local model = Instance.new("Model")
	model.Name = "Bosque"
	local function try(what, fn)
		local ok, err = pcall(fn)
		if not ok then
			warn("[Navidad] decorado del Bosque (" .. what .. "):", err)
		end
	end
	-- El gran abeto, en el sitio del Roble Abuelo (el centro de la plaza). El roble se guarda solo si
	-- el abeto sale bien.
	local center = at(0, 0)
	local tree = Instance.new("Model")
	local grown, err = pcall(granAbeto, tree, center)
	if grown and tree:FindFirstChild("GranAbeto") then
		if camp then
			stash(folder, camp, center, 21.5)
		end
		tree.GranAbeto.Parent = model
	else
		warn("[Navidad] gran abeto:", err)
	end
	tree:Destroy()
	-- Corro de bastones de caramelo con guirnaldas alrededor (dos enmarcan la llegada).
	try("bastones", function()
		local canes = {}
		for k = 0, 5 do
			local a = RAD(k * 60)
			local p = at(math.cos(a) * 26, math.sin(a) * 26)
			-- el gancho mira hacia fuera, del lado de la x de cada bastón (los de delante, simétricos)
			local tangent = V(-math.sin(a), 0, math.cos(a))
			if math.abs(math.cos(a)) > 0.9 then
				tangent = V(0, 0, 1)
			elseif tangent.X * math.cos(a) < 0 then
				tangent = -tangent
			end
			candyCane(model, C(p) * A(0, math.atan2(-tangent.Z, tangent.X), 0), 8.2, 1.1)
			table.insert(canes, p)
		end
		for k = 1, #canes do
			local a, b = canes[k], canes[k % #canes + 1]
			garland(model, a + V(0, 7.6, 0), b + V(0, 7.6, 0), 1.6, { seed = k * 7, step = 2.6 }) -- lo más bajo, a 6 studs: no roza cabezas
			local outward = V(a.X - center.X, 0, a.Z - center.Z).Unit
			bow(model, CFrame.lookAt(a + V(0, 7.4, 0), a + V(0, 7.4, 0) + outward) * C(0, 0, -0.75), 1.2)
		end
	end)
	-- Escarcha encima de vallas, farolas, el poste de flechas y los troncos.
	if camp then
		try("escarcha", function()
			frost(model, camp)
		end)
	end
	-- Muñeco de nieve entre el abeto y Don Bellota, mirando a la aparición.
	try("muñeco", function()
		local man = at(36, -10)
		snowman(model, CFrame.lookAt(man, V(B.SPAWN.X, man.Y, B.SPAWN.Z)))
		gift(model, CFrame.lookAt(man, V(B.SPAWN.X, man.Y, B.SPAWN.Z)) * C(-4.6, 0, -1.4) * A(0, RAD(18), 0), 1.8, 1.4, 1.8, Config.RED, Config.GOLD)
	end)
	-- Cartel de ¡Feliz Navidad! junto a la aparición: tablón con el dibujo (CartelDibujado) y rótulo.
	try("cartel", function()
		local spot = at(-32, 64)
		local face = CFrame.lookAt(spot, V(B.SPAWN.X, spot.Y, B.SPAWN.Z))
		local sign = Instance.new("Model")
		sign.Name = "CartelNavidad"
		for _, s in { -1, 1 } do
			box(sign, 0.8, 8.6, 0.8, face * C(s * 4.25, 4.3, 0.5), WOOD, { CanCollide = true })
		end
		box(sign, 8.3, 5.8, 0.4, face * C(0, 4.9, 0.25), Models.dark(WOOD, 0.25))
		local board = box(sign, 7.5, 5, 0.5, face * C(0, 4.9, 0), RGB(196, 150, 96), { Name = "Cartel" })
		board:AddTag("CartelDibujado")
		board:SetAttribute("Dibujo", "navidad")
		board:SetAttribute("Cara", "Front")
		local drawn, why = pcall(postal, board)
		if not drawn then
			warn("[Navidad] postal del cartel:", why)
		end
		local header = box(sign, 9.2, 1.5, 0.6, face * C(0, 8.4, 0.1), Config.RED, { Name = "Sign" })
		Models.writeOn(header, "¡Feliz Navidad!", RGB(255, 248, 228))
		garland(sign, (face * C(-4.7, 9.42, 0.1)).Position, (face * C(4.7, 9.42, 0.1)).Position, 0, { lights = false, step = 1.6, thick = 0.55 })
		for k = 0, 4 do
			bulb(sign, (face * C(-3.6 + k * 1.8, 9.92, 0.05)).Position, k + 1, 0.5)
		end
		bow(sign, face * C(0, 9.3, -0.5), 1.1)
		sign.Parent = model
	end)
	-- Montones de nieve en los bordes de la plaza y al pie de las casas (pocos: que siga verde).
	try("nieve", function()
		local turn = 0
		-- (al pie de las casas, de la valla y de la caja fuerte; sueltos en el prado parecían papeles)
		for _, p in { { -73, -63 }, { -35, -71 }, { 73, -63 }, { 35, -71 }, { 75, 25 }, { -71, -4 }, { -71, 22 }, { -66, 56 }, { -30, -36 } } do
			turn += 1
			local q = at(p[1], p[2])
			if (V(q.X, 0, q.Z) - V(B.SPAWN.X, 0, B.SPAWN.Z)).Magnitude > 30 and snowy(q) and clear(q, 5, 2, 5) then
				mound(model, q, 3.8 + turn % 3 * 0.7, turn * 1.3)
			end
		end
	end)
	-- Bocas de mina: guirnalda de poste a poste, bastones a los lados y nieve al pie.
	try("bocas de mina", function()
		for _, mouth in root:GetDescendants() do
			if mouth:IsA("BasePart") and mouth.Name == "Boca" then
				local cf = mouth.CFrame * C(0, -7.5, -1.5)
				garland(model, (cf * C(-8.6, 15, -1.4)).Position, (cf * C(8.6, 15, -1.4)).Position, 1.8, { step = 2.2 })
				for _, x in { -11.5, 11.5 } do
					local cane = soil((cf * C(x, 0, -3)).Position)
					if cane then
						candyCane(model, CFrame.lookAt(cane, cane + cf.LookVector) * A(0, RAD(x > 0 and -90 or 90), 0), 6.5, 0.9)
					end
					local pile = soil((cf * C(x * 1.2, 0, -8)).Position)
					if pile and snowy(pile) then
						mound(model, pile, 3.4, x)
					end
				end
			end
		end
	end)
	model.Parent = folder
end

function Decorado.build()
	local folder = Instance.new("Folder")
	folder.Name = "DecoradoNavidad"
	folder.Parent = workspace
	ground.FilterDescendantsInstances = { workspace.Map }
	oldPlaza(folder)
	avenue(folder)
	local ok, err = pcall(bosque, folder)
	if not ok then
		warn("[Navidad] decorado del Bosque:", err)
	end
	ok, err = pcall(shops, folder)
	if not ok then
		warn("[Navidad] decorado de las tiendas:", err)
	end
	for _, field in Fields do
		if not field.area then -- las zonas abiertas (Pradera, Setas) ya no son parcelas cuadradas
			gate(folder, field)
			inside(folder, field)
			task.wait()
		end
	end
	return folder
end

------------------------------------------------------------------ GORROS
-- Gorro de bloques unido a una pieza. at = centro de la base respecto a esa pieza.
function Decorado.hat(model, to, at, width)
	local hat = Instance.new("Model")
	hat.Name = "GorroNavidad"
	local base = to.CFrame * at
	for _, p in {
		{ 1.12, 0.26, 1.12, 0, 0.13, Config.SNOW }, { 0.96, 0.34, 0.96, 0, 0.42, Config.RED }, { 0.68, 0.32, 0.68, 0.06, 0.74, Config.RED },
		{ 0.42, 0.3, 0.42, 0.2, 1.02, Config.RED }, { 0.32, 0.32, 0.32, 0.42, 1.14, WHITE },
	} do
		local part = box(hat, p[1] * width, p[2] * width, p[3] * width, base * C(p[4] * width, p[5] * width, 0), p[6])
		part.Massless = true
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = to, part
		weld.Parent = part
		part.Anchored = false
	end
	hat.Parent = model
	return hat
end

-- El robot lleva el gorro en su pieza ancha más alta (así la antena queda dentro).
function Decorado.robotHat(model)
	local root = model.PrimaryPart
	if not root or model:FindFirstChild("GorroNavidad") then
		return
	end
	local mount = model:FindFirstChild("HatMount") -- los robots de RobotModels dicen dónde va
	if mount then
		Decorado.hat(model, mount, C(), mount:GetAttribute("HatWidth") or 1.5)
		return
	end
	local best, top = root, root.Size.Y / 2
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") and part.Transparency < 1 then
			local offset = root.CFrame:ToObjectSpace(part.CFrame)
			local high = offset.Y + part.Size.Y / 2
			if offset.UpVector.Y > 0.9 and math.min(part.Size.X, part.Size.Z) >= 0.75 and math.abs(offset.X) < 0.5 and high > top then
				best, top = part, high
			end
		end
	end
	local at = root.CFrame:ToObjectSpace(best.CFrame)
	Decorado.hat(model, root, C(at.X, top, at.Z), math.clamp(math.min(best.Size.X, best.Size.Z) * 0.85, 0.8, 2.6))
end

------------------------------------------------------------------ ROCAS
-- Nieve arriba y dos regalos apoyados. Como en las vetas, el desgaste corta estas piezas por altura.
-- Encima, el icono del regalo (lo pinta el cliente: etiqueta IconoDibujado, atributo Icono).
function Decorado.rock(rock)
	local radius, height = rock:GetAttribute("Radius"), rock:GetAttribute("Height")
	local base = C(rock:GetAttribute("SpawnPos"))
	local model = Instance.new("Model")
	model.Name = "RocaNavidad"
	box(model, radius * 0.8, 0.35, radius * 0.8, base * C(0, height - 0.1, 0), Config.SNOW)
	for i = 0, 1 do
		local cf = base * A(0, RAD(40 + i * 170), 0) * C(0, 0, radius + 0.5)
		local s = 1.5 - i * 0.3
		gift(model, cf, s, s * 0.8, s, i == 0 and Config.RED or Config.GREEN, Config.GOLD)
	end
	model.Parent = rock
	local sign = Instance.new("BillboardGui")
	sign.Name = "SignoNavidad"
	sign.Size = UDim2.fromScale(3, 3)
	sign.StudsOffset = V(0, height - rock.Size.Y / 2 + 4.2, 0)
	sign.MaxDistance = 150
	sign:SetAttribute("Icono", "gift")
	sign:AddTag("IconoDibujado")
	sign.Parent = rock
end

function Decorado.clearRock(rock)
	for _, name in { "RocaNavidad", "SignoNavidad" } do
		local child = rock:FindFirstChild(name)
		if child then
			child:Destroy()
		end
	end
end

return Decorado
