-- 4. LAS CUEVAS (josemi, 25-12: «cueva transitable con identidad inspirada en su nombre, techo que respete la cámara
-- y galerías interiores donde picar por niveles, cascadas y naturaleza envolvente»).
-- Cada parcela es un pozo de seis capas con una orilla fija alrededor (ver LAS SEIS CAPAS).
-- Se puede repetir: rehace solo workspace.Map.Cuevas y devuelve antes las losas a su parcela.
-- u = hacia la puerta, v = z del mundo, y desde el centro de la parcela.
local V, C, A, RGB = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromRGB
local SOLO = nil --[[SOLO]]
local CS = game:GetService("CollectionService")
local map = workspace.Map
local fresh = game.ReplicatedStorage.Shared.Config.Fields:Clone()
fresh.Parent = game.ReplicatedStorage.Shared.Config
local Fields = require(fresh)
fresh:Destroy()
local TALLA = game.ReplicatedStorage.TallasDrillverse
local SMOOTH, NEON, GLASS = Enum.Material.SmoothPlastic, Enum.Material.Neon, Enum.Material.Glass
local HALF = 70
local root = map:FindFirstChild("Cuevas") or Instance.new("Model")
root.Name = "Cuevas"
root.Parent = map
local function dark(c: Color3, k: number) return c:Lerp(Color3.new(0.06, 0.05, 0.1), k) end
local function light(c: Color3, k: number) return c:Lerp(Color3.new(1, 1, 1), k) end
-- Color de roca que se deja iluminar: ni negro ni chillón.
local function lit(c: Color3, least: number)
	local h, s, v = c:ToHSV()
	return Color3.fromHSV(h, math.min(s, 0.5), math.max(v, least))
end
local report = {}
local function say(...) table.insert(report, string.format(...)) end

-- Recorta una caja del mundo (lo, hi) en los bloques rectos de esos grupos: deja lo que sobra alrededor.
local SUELOS = {}
for _, d in map:GetChildren() do
	if d.Name == "Superficie" or d.Name == "Entorno" or d.Name == "SueloSubsuelo" or d.Name == "Alturas" or d.Name == "Subsuelo" or string.sub(d.Name, 1, 12) == "RellenoTanda" then
		table.insert(SUELOS, d)
	end
end
local function carve(lo: Vector3, hi: Vector3): (number, number)
	local params = OverlapParams.new()
	params.FilterType, params.FilterDescendantsInstances, params.MaxParts = Enum.RaycastFilterType.Include, SUELOS, 0
	local cut, left = 0, 0
	for _, p in workspace:GetPartBoundsInBox(C((lo + hi) / 2), hi - lo, params) do
		local r = p.CFrame - p.Position
		local ax, ay, az = r.RightVector, r.UpVector, r.LookVector
		local straight = math.max(math.abs(ax.X), math.abs(ax.Y), math.abs(ax.Z)) > 0.999 and math.max(math.abs(ay.X), math.abs(ay.Y), math.abs(ay.Z)) > 0.999
		local s = p.Size
		local ext = V(math.abs(ax.X) * s.X + math.abs(ay.X) * s.Y + math.abs(az.X) * s.Z, math.abs(ax.Y) * s.X + math.abs(ay.Y) * s.Y + math.abs(az.Y) * s.Z, math.abs(ax.Z) * s.X + math.abs(ay.Z) * s.Y + math.abs(az.Z) * s.Z)
		local a, b = p.Position - ext / 2, p.Position + ext / 2
		if b.X <= lo.X + 0.05 or a.X >= hi.X - 0.05 or b.Y <= lo.Y + 0.05 or a.Y >= hi.Y - 0.05 or b.Z <= lo.Z + 0.05 or a.Z >= hi.Z - 0.05 then
			continue
		end
		if not (p.ClassName == "Part" and p.Shape == Enum.PartType.Block and straight) then
			local q = p.Position
			if q.X > lo.X and q.X < hi.X and q.Z > lo.Z and q.Z < hi.Z then p:Destroy() cut += 1 else left += 1 end
			continue
		end
		local function piece(x0, x1, y0, y1, z0, z1)
			if x1 - x0 < 0.05 or y1 - y0 < 0.05 or z1 - z0 < 0.05 then return end
			local c = p:Clone()
			c.Size = V(x1 - x0, y1 - y0, z1 - z0)
			c.CFrame = C((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
			c.Parent = p.Parent
		end
		local x0, x1, z0, z1 = math.max(a.X, lo.X), math.min(b.X, hi.X), math.max(a.Z, lo.Z), math.min(b.Z, hi.Z)
		piece(a.X, x0, a.Y, b.Y, a.Z, b.Z) piece(x1, b.X, a.Y, b.Y, a.Z, b.Z)
		piece(x0, x1, a.Y, b.Y, a.Z, z0) piece(x0, x1, a.Y, b.Y, z1, b.Z)
		piece(x0, x1, a.Y, lo.Y, z0, z1) piece(x0, x1, hi.Y, b.Y, z0, z1)
		p:Destroy()
		cut += 1
	end
	return cut, left
end

local THEMES = {}
---------------------------------------------------------------- IDENTIDAD DE CADA CUEVA
-- glow = luz de las lámparas; fall = la caída del fondo; dress(B) = lo propio de cada una.
local function lampPost(B, u, v, wood, glow) -- farol de madera arrimado a la pared
	local y = B.fl(u)
	B.put(B.gal[B.strip(u)], "Box", 0.9, 8, 0.9, u, y + 4, v, wood, { name = "Farol" })
	B.put(B.gal[B.strip(u)], "Box", 0.7, 0.7, 3.4, u, y + 7.6, v - math.sign(v) * 1.4, wood, { name = "Farol", solid = false })
	B.put(B.gal[B.strip(u)], "Suave", 1.5, 1.9, 1.5, u, y + 6, v - math.sign(v) * 2.7, glow, { name = "Farol", solid = false, mat = NEON })
	return B.lamp(B.gal[B.strip(u)], u, y + 6.5, v - math.sign(v) * 3.4, glow, 38, 1.25)
end
local function crystals(B, u, v, y, h, color, n, lean) -- racimo de cristales; lean = hacia dónde se inclina en v
	for i = 1, n do
		local k = 1 - (i - 1) * 0.22
		local w = h * 0.24 * k
		B.put(B.gal[B.strip(u)], "Cristal", w, h * k, w, u + B.jit(h * 0.16) * (i > 1 and 1 or 0), y + h * k * 0.42, v + B.jit(h * 0.16) * (i > 1 and 1 or 0), if i == 1 then color else B.light(color, 0.14 * i), { name = "Cristal", yaw = B.jit(40), pitch = (lean or 0) + B.jit(12) * (i - 1), roll = B.jit(10) * (i - 1), refl = 0.08, solid = i == 1 })
	end
end
local function mushroom(B, u, v, h, cap, stem, glow)
	local y = B.fl(u)
	local g = B.gal[B.strip(u)]
	local w = h * 0.95
	B.put(g, "Cono", w * 0.3, h * 0.8, w * 0.3, u, y + h * 0.4, v, stem, { name = "Seta" })
	B.put(g, "Domo", w, h * 0.42, w, u, y + h * 0.88, v, cap, { name = "Seta", yaw = B.jit(30) })
	B.put(g, "Domo", w * 0.86, h * 0.1, w * 0.86, u, y + h * 0.66, v, glow, { name = "Seta", solid = false, pitch = 180, mat = NEON })
	for i = 1, 3 do
		local a = i * 2.1 + h
		B.put(g, "Domo", w * 0.17, h * 0.07, w * 0.17, u + math.cos(a) * w * 0.27, y + h * 1.04, v + math.sin(a) * w * 0.27, B.light(cap, 0.75), { name = "Seta", solid = false })
	end
	B.block(u, v, w * 0.3)
end
local function mound(B, u, v, w, h, color) -- montículo al pie de la pared
	B.put(B.gal[B.strip(u)], "Domo", w, h, w * 0.8, u, B.fl(u) + h * 0.42, v, color, { name = "Monticulo", yaw = B.jit(40) })
	B.block(u, v, w * 0.4)
end
local function vine(B, u, v, len, color) -- liana que cuelga del borde de la grieta
	local y = B.CEIL + 5
	B.put(B.cave, "Box", 0.5, len, 0.5, u, y - len / 2, v, B.dark(color, 0.25), { name = "Liana", solid = false, roll = B.jit(3) })
	for i = 1, 3 do
		B.put(B.cave, "Suave", 2.1, 0.7, 1.5, u + (i % 2 * 2 - 1) * 0.8, y - len * (0.22 + 0.26 * i), v, color, { name = "Liana", solid = false, roll = (i % 2 * 2 - 1) * -28, yaw = B.jit(40) })
	end
end
local function branch(B, u, v, h, color, n) -- coral o arbusto de ramas
	local y = B.fl(u)
	for i = 1, n do
		local a = (i / n) * 6.28 + B.jit(0.3)
		local k = 0.7 + (i % 3) * 0.16
		B.put(B.gal[B.strip(u)], "Suave", h * 0.17, h * k, h * 0.17, u + math.cos(a) * h * 0.17, y + h * k * 0.46, v + math.sin(a) * h * 0.17, if i % 2 == 0 then color else B.light(color, 0.18), { name = "Coral", solid = i == 1, roll = -math.cos(a) * 24, pitch = math.sin(a) * 24 })
	end
	B.block(u, v, h * 0.3)
end
local function timber(B, u, side, wood) -- marco de madera pegado a la pared: dos postes, viga y tornapuntas
	local g, y = B.gal[B.strip(u)], B.fl(u)
	local h = 17
	for _, d in { -9, 9 } do
		B.put(g, "Box", 1.7, h, 1.7, u + d, y + h / 2, side * 63, wood, { name = "Madera" })
		B.put(g, "Box", 1.1, 6, 1.1, u + d * 0.76, y + h - 2.6, side * 63, B.dark(wood, 0.12), { name = "Madera", solid = false, roll = d > 0 and -45 or 45 })
	end
	B.put(g, "Box", 23, 1.9, 2.1, u, y + h, side * 63, B.light(wood, 0.06), { name = "Madera" })
	B.put(g, "Box", 1.4, 1.4, 9, u, y + h + 0.6, side * 66.5, wood, { name = "Madera", solid = false })
	B.block(u - 9, side * 63, 2) B.block(u + 9, side * 63, 2)
end
local function stack(B, u, v, w, h, n, color) -- bloques cortados, uno encima de otro
	local y = B.fl(u)
	for i = 1, n do
		local k = 1 - (i - 1) * 0.16
		B.put(B.gal[B.strip(u)], "Bisel", w * k, h, w * k * 0.9, u + B.jit(0.5), y + h * (i - 0.5), v + B.jit(0.5), if i % 2 == 0 then color else B.dark(color, 0.1), { name = "Bloque", yaw = B.jit(9) })
	end
	B.block(u, v, w * 0.5)
end
local function pillar(B, u, v, h, color, broken)
	local g, y = B.gal[B.strip(u)], B.fl(u)
	B.put(g, "Bisel", 6, 1.8, 6, u, y + 0.9, v, B.dark(color, 0.08), { name = "Pilar" })
	B.put(g, "Rueda", h, 4, 4, u, y + 1.8 + h / 2, v, color, { name = "Pilar", roll = 90 })
	B.put(g, "Rueda", 1, 4.5, 4.5, u, y + 1.8 + h * 0.5, v, B.light(color, 0.15), { name = "Pilar", roll = 90, solid = false })
	if not broken then B.put(g, "Bisel", 6.2, 2, 6.2, u, y + 2.8 + h, v, B.light(color, 0.08), { name = "Pilar" }) end
	B.block(u, v, 3)
end
local function spikes(B, list, w, h, color, down, mat, tr) -- agujas: del techo (down) o del suelo
	for _, p in list do
		local k = 0.75 + B.rng:NextNumber() * 0.6
		local hh = h * k
		local y = if down then B.CEIL + 5 - hh / 2 else B.fl(p[1]) + hh / 2 - 0.4
		B.put(if down then B.cave else B.gal[B.strip(p[1])], "Broca", w * k, hh, w * k, p[1] + B.jit(2), y, p[2] + B.jit(2), color, { name = "Aguja", pitch = down and 180 or 0, yaw = B.jit(40), solid = not down, mat = mat, tr = tr })
		if not down then B.block(p[1], p[2], w * 0.6) end
	end
end
local CRACK = { { 44, -25 }, { 40, 24 }, { 17, -26 }, { 12, 27 }, { -1, -24 }, { -20, 26 }, { -27, -25 }, { -45, 24 }, { -50, -26 } } -- junto a la grieta del techo
local ROOF = { { 50, -48 }, { 38, 52 }, { 20, 46 }, { 14, -52 }, { -4, 55 }, { -22, -47 }, { -34, 50 }, { -48, -50 }, { -56, 44 } }
local FOOT = { { 37, -66 }, { 45, -66 }, { 29, -66 }, { -29, -66 }, { 66, -46 }, { 66, -20 }, { 27, 67 }, { 17, 66 }, { -7, 67 }, { -20, 67 }, { -44, 67 }, { 50, 67 } } -- al pie de las paredes

THEMES[1] = { gap = 26, glow = RGB(255, 208, 132), fall = { tipo = "agua", color = RGB(112, 196, 255), w = 15 },
	lamp = function(B, u, v) return lampPost(B, u, v, RGB(120, 84, 56), RGB(255, 214, 140)) end,
	dress = function(B)
		local G1, G2 = RGB(104, 172, 78), RGB(130, 196, 88)
		for i, p in FOOT do mound(B, p[1], p[2], 11 + i % 3 * 2, 3.4 + i % 2, if i % 2 == 0 then G1 else G2) end
		for i, p in CRACK do vine(B, p[1], p[2], 9 + i % 4 * 3, if i % 2 == 0 then G1 else G2) end
		for i, p in { { 37, -60 }, { 28, -60 }, { 9, 61 }, { -28, -60 }, { -38, 61 }, { 47, 61 } } do -- flores
			for k = 1, 3 do
				local u, v = p[1] + k * 1.6 - 3, p[2] + B.jit(1.4)
				B.put(B.gal[B.strip(u)], "Box", 0.25, 1.9, 0.25, u, B.fl(u) + 0.9, v, G1, { name = "Flor", solid = false })
				B.put(B.gal[B.strip(u)], "Sello", 1.2, 0.9, 1.2, u, B.fl(u) + 2, v, ({ RGB(255, 236, 120), RGB(255, 150, 190), RGB(250, 250, 255) })[(i + k) % 3 + 1], { name = "Flor", solid = false })
			end
		end
	end }
THEMES[2] = { gap = 18, glow = RGB(190, 130, 255), fall = { tipo = "agua", color = RGB(86, 232, 214), w = 13 },
	lamp = function(B, u, v)
		mushroom(B, u, v - math.sign(v) * 1, 8, RGB(150, 92, 214), RGB(226, 214, 240), RGB(120, 255, 226))
		return B.lamp(B.gal[B.strip(u)], u, B.fl(u) + 5, v - math.sign(v) * 5, RGB(150, 235, 255), 36, 1.2)
	end,
	dress = function(B)
		local caps = { RGB(214, 72, 96), RGB(122, 86, 220), RGB(66, 150, 214), RGB(232, 128, 72) }
		for i, p in { { 38, -64 }, { 29, -64 }, { 22, 64 }, { -4, 63 }, { -16, 65 }, { -29, -64 }, { 65, -45 } } do
			mushroom(B, p[1], p[2], 5 + i % 3 * 3.5, caps[i % 4 + 1], RGB(232, 224, 240), RGB(130, 255, 220))
		end
		for i, p in ROOF do -- setas de repisa en las columnas y hongos que cuelgan
			B.put(B.cave, "Domo", 6 + i % 3 * 2, 3, 6 + i % 3 * 2, p[1], B.CEIL + 1.5, p[2], caps[i % 4 + 1], { name = "Seta", solid = false, pitch = 180 })
			B.put(B.cave, "Ball", 1.3, 1.3, 1.3, p[1], B.CEIL - 1.5 - i % 3, p[2], RGB(140, 255, 226), { name = "Espora", solid = false, mat = NEON })
		end
	end }
THEMES[3] = { gap = 27, glow = RGB(130, 232, 255), fall = { tipo = "agua", color = RGB(74, 206, 226), w = 18 },
	lamp = function(B, u, v)
		B.put(B.gal[B.strip(u)], "Domo", 6, 4, 4, u, B.fl(u) + 6, v, RGB(255, 190, 170), { name = "Concha", solid = false, pitch = math.sign(v) * 60 })
		B.put(B.gal[B.strip(u)], "Ball", 2.2, 2.2, 2.2, u, B.fl(u) + 6, v - math.sign(v) * 1.8, RGB(214, 250, 255), { name = "Perla", solid = false, mat = NEON })
		return B.lamp(B.gal[B.strip(u)], u, B.fl(u) + 6, v - math.sign(v) * 4, RGB(150, 236, 255), 38, 1.2)
	end,
	dress = function(B)
		local C3 = { RGB(255, 112, 132), RGB(255, 168, 92), RGB(198, 104, 226), RGB(92, 206, 196) }
		for i, p in FOOT do
			if i % 3 == 0 then mound(B, p[1], p[2], 12, 3, RGB(240, 220, 170)) else branch(B, p[1], p[2] - math.sign(p[2]) * 2, 6 + i % 4 * 1.6, C3[i % 4 + 1], 5) end
		end
		for i, p in ROOF do branch({ put = B.put, gal = { B.cave, B.cave, B.cave }, strip = B.strip, fl = function() return B.CEIL + 1 end, jit = B.jit, light = B.light, block = function() end }, p[1], p[2], 5, C3[(i + 1) % 4 + 1], 3) end
	end }
THEMES[4] = { gap = 28, glow = RGB(255, 204, 128), fall = { tipo = "agua", color = RGB(142, 196, 226), w = 9 },
	lamp = function(B, u, v) return lampPost(B, u, v, RGB(132, 98, 64), RGB(255, 206, 128)) end,
	dress = function(B)
		local S = RGB(186, 176, 158)
		for i, p in FOOT do stack(B, p[1], p[2] - math.sign(p[2]) * 1.5, 8 + i % 3 * 2, 3.4, 1 + i % 3, S) end
		timber(B, 36, -1, RGB(150, 110, 70)) timber(B, 20, 1, RGB(150, 110, 70)) timber(B, -26, 1, RGB(150, 110, 70))
		for i = 0, 2 do -- andamio con escalera
			B.put(B.gal[2], "Box", 18, 0.5, 5, 10, B.fl(10) + 4 + i * 5, 66, RGB(176, 132, 84), { name = "Andamio" })
		end
	end }
THEMES[5] = { gap = 15, glow = RGB(188, 128, 255), fall = { tipo = "agua", color = RGB(150, 136, 255), w = 14 },
	lamp = function(B, u, v)
		crystals(B, u, v, B.fl(u), 11, RGB(170, 96, 255), 3, math.sign(v) * -14)
		B.put(B.gal[B.strip(u)], "Cristal", 1.4, 6, 1.4, u + 2.4, B.fl(u) + 2.8, v - math.sign(v) * 1.5, RGB(236, 190, 255), { name = "Cristal", solid = false, mat = NEON, roll = -14 })
		return B.lamp(B.gal[B.strip(u)], u, B.fl(u) + 7, v - math.sign(v) * 5, RGB(200, 150, 255), 40, 1.4)
	end,
	dress = function(B)
		local K = { RGB(150, 86, 240), RGB(92, 132, 255), RGB(240, 110, 220), RGB(100, 220, 255) }
		for i, p in FOOT do crystals(B, p[1], p[2], B.fl(p[1]), 8 + i % 4 * 3, K[i % 4 + 1], 3, math.sign(p[2]) * -18) B.block(p[1], p[2], 3) end
		for i, p in ROOF do
			local h = 9 + i % 3 * 3
			B.put(B.cave, "Cristal", h * 0.26, h, h * 0.26, p[1], B.CEIL + 4 - h / 2, p[2], K[(i + 1) % 4 + 1], { name = "Cristal", solid = false, pitch = 180 + B.jit(14), refl = 0.08 })
			B.put(B.cave, "Cristal", h * 0.16, h * 0.6, h * 0.16, p[1] + 2, B.CEIL + 4 - h * 0.3, p[2] + 1, B.light(K[i % 4 + 1], 0.4), { name = "Cristal", solid = false, pitch = 172, mat = NEON })
		end
	end }
THEMES[6] = { gap = 14, glow = RGB(255, 178, 92), fall = { tipo = "agua", color = RGB(120, 160, 190), w = 8 },
	lamp = function(B, u, v) return lampPost(B, u, v, RGB(104, 74, 50), RGB(255, 184, 96)) end,
	dress = function(B)
		local WOOD = RGB(126, 88, 56)
		for _, p in { { 36, -1 }, { 44, 1 }, { 18, 1 }, { -8, 1 }, { -34, 1 } } do timber(B, p[1], p[2], WOOD) end
		for _, u in { 27, -13 } do -- viga maestra en cada boca de galería
			B.put(B.cave, "Box", 2.4, 2.6, 52, u, B.CEIL - 1, 0, B.dark(WOOD, 0.1), { name = "Madera", solid = false })
			for _, s in { -1, 1 } do B.put(B.cave, "Box", 0.35, 6, 0.35, u, B.CEIL - 5, s * 12, RGB(70, 66, 72), { name = "Cadena", solid = false }) B.put(B.cave, "Suave", 1.8, 2.2, 1.8, u, B.CEIL - 8.6, s * 12, RGB(255, 190, 104), { name = "Farol", solid = false, mat = NEON }) end
			B.lamp(B.cave, u, B.CEIL - 10, 0, RGB(255, 186, 104), 40, 1.1)
		end
		for i, p in { { 66, -44 }, { 30, 66 }, { -22, 66 }, { -30, -66 } } do
			B.put(B.gal[B.strip(p[1])], "Box", 5, 5, 5, p[1], B.fl(p[1]) + 2.5, p[2], RGB(156, 112, 70), { name = "Caja", yaw = B.jit(14) })
			B.put(B.gal[B.strip(p[1])], "Box", 3.6, 3.6, 3.6, p[1] + 4.6, B.fl(p[1]) + 1.8, p[2] + 0.6, RGB(140, 98, 60), { name = "Caja", yaw = 20 + B.jit(14) })
			B.block(p[1] + 2, p[2], 5)
		end
	end }
THEMES[7] = { gap = 20, glow = RGB(150, 220, 255), fall = { tipo = "hielo", color = RGB(170, 224, 255), w = 16 },
	lamp = function(B, u, v)
		crystals(B, u, v, B.fl(u), 9, RGB(150, 214, 250), 3, math.sign(v) * -10)
		return B.lamp(B.gal[B.strip(u)], u, B.fl(u) + 7, v - math.sign(v) * 5, RGB(170, 226, 255), 40, 1.3)
	end,
	dress = function(B)
		local ICE, SNOW2 = RGB(176, 226, 250), RGB(232, 242, 250)
		spikes(B, ROOF, 3.2, 12, ICE, true) spikes(B, CRACK, 2.4, 9, B.light(ICE, 0.3), true)
		for i, p in FOOT do if i % 2 == 0 then mound(B, p[1], p[2], 13, 3.6, SNOW2) else crystals(B, p[1], p[2], B.fl(p[1]), 9, ICE, 2, math.sign(p[2]) * -12) B.block(p[1], p[2], 3) end end
	end }
THEMES[8] = { gap = 22, glow = RGB(255, 132, 52), fall = { tipo = "lava", color = RGB(255, 110, 24), w = 12 },
	lamp = function(B, u, v)
		B.put(B.gal[B.strip(u)], "Cono", 5, 3.4, 5, u, B.fl(u) + 1.7, v, RGB(58, 46, 54), { name = "Brasero" })
		B.put(B.gal[B.strip(u)], "Domo", 3.6, 2, 3.6, u, B.fl(u) + 3.6, v, RGB(255, 150, 40), { name = "Brasero", solid = false, mat = NEON })
		return B.lamp(B.gal[B.strip(u)], u, B.fl(u) + 6, v - math.sign(v) * 3, RGB(255, 140, 60), 40, 1.5)
	end,
	dress = function(B)
		local BAS = RGB(62, 52, 62)
		for i, p in FOOT do -- columnas de basalto
			for k = 0, 2 do
				local h = 7 + (i * 3 + k * 5) % 11
				B.put(B.gal[B.strip(p[1])], "Rueda", h, 4.4, 4.4, p[1] + (k - 1) * 4, B.fl(p[1]) + h / 2, p[2] - (k == 1 and 1.5 or 0) * math.sign(p[2]), if k % 2 == 0 then BAS else B.light(BAS, 0.08), { name = "Basalto", roll = 90 })
			end
			B.block(p[1], p[2], 6)
		end
		for i, p in { { 40, -34, 16, 20 }, { 14, 36, 18, -30 }, { -18, -34, 16, 40 }, { -24, 34, 18, -18 }, { 38, 22, 12, -40 } } do -- grietas de lava en el suelo
			B.put(B.floors[1], "Box", p[3], 0.16, 1.1, p[1], B.fl(p[1]) + 0.1, p[2], RGB(255, 128, 36), { name = "Grieta", solid = false, mat = NEON, yaw = p[4] })
			B.put(B.floors[1], "Box", p[3] * 0.5, 0.16, 0.8, p[1] + 3, B.fl(p[1]) + 0.12, p[2] + 2, RGB(255, 190, 70), { name = "Grieta", solid = false, mat = NEON, yaw = p[4] + 55 })
		end
		spikes(B, ROOF, 4.4, 10, RGB(74, 58, 66), true)
	end }
THEMES[9] = { gap = 26, glow = RGB(255, 210, 120), fall = { tipo = "arena", color = RGB(238, 200, 124), w = 12 },
	lamp = function(B, u, v)
		B.put(B.gal[B.strip(u)], "Cono", 3.4, 6, 3.4, u, B.fl(u) + 3, v, RGB(206, 168, 110), { name = "Pebetero" })
		B.put(B.gal[B.strip(u)], "Domo", 3, 2.4, 3, u, B.fl(u) + 6.9, v, RGB(86, 226, 230), { name = "Pebetero", solid = false, mat = NEON })
		return B.lamp(B.gal[B.strip(u)], u, B.fl(u) + 8, v - math.sign(v) * 3, RGB(255, 216, 140), 40, 1.25)
	end,
	dress = function(B)
		local S = RGB(216, 180, 120)
		for i, p in { { 40, -62 }, { 30, -62 }, { 24, 61 }, { -28, -61 }, { -10, 61 }, { -34, 61 }, { 46, 61 } } do pillar(B, p[1], p[2], 11 + i % 3 * 4, S, i % 3 == 0) end
		for i, p in FOOT do if i % 3 == 0 then mound(B, p[1], p[2], 15, 4.5, RGB(236, 204, 140)) end end
		B.fall({ tipo = "arena", color = RGB(238, 200, 124), w = 5, u = 40, v = 61, small = true })
		B.fall({ tipo = "arena", color = RGB(238, 200, 124), w = 4, u = 61, v = -36, small = true })
	end }
THEMES[11] = { gap = 24, glow = RGB(255, 196, 88), fall = { tipo = "aceite", color = RGB(58, 46, 78), w = 11 },
	lamp = function(B, u, v)
		B.put(B.gal[B.strip(u)], "Box", 1.2, 9, 1.2, u, B.fl(u) + 4.5, v, RGB(84, 92, 104), { name = "Foco" })
		B.put(B.gal[B.strip(u)], "Bisel", 3.6, 2.2, 1.8, u, B.fl(u) + 9, v - math.sign(v) * 0.8, RGB(236, 176, 52), { name = "Foco", solid = false, pitch = math.sign(v) * 25 })
		B.put(B.gal[B.strip(u)], "Box", 2.8, 1.5, 0.3, u, B.fl(u) + 8.7, v - math.sign(v) * 1.8, RGB(255, 236, 180), { name = "Foco", solid = false, mat = NEON, pitch = math.sign(v) * 25 })
		return B.lamp(B.gal[B.strip(u)], u, B.fl(u) + 8, v - math.sign(v) * 4, RGB(255, 214, 140), 40, 1.3)
	end,
	dress = function(B)
		local MET = { RGB(196, 84, 60), RGB(72, 122, 168), RGB(218, 172, 60), RGB(120, 128, 140), RGB(88, 150, 118) }
		for i, p in FOOT do -- pacas de chatarra prensada
			for k = 1, 1 + i % 3 do
				B.put(B.gal[B.strip(p[1])], "Bisel", 7, 4, 5.4, p[1] + B.jit(0.7), B.fl(p[1]) + 4 * k - 2, p[2] - math.sign(p[2]) * 1 + B.jit(0.6), MET[(i + k * 2) % 5 + 1], { name = "Paca", yaw = B.jit(8) })
			end
			B.block(p[1], p[2], 4)
		end
		for i, p in { { 38, -1, 14 }, { 8, 1, 17 }, { -20, 1, 20 }, { -46, 1, 12 } } do -- engranajes en la pared
			local y = B.fl(p[1]) + 15
			B.put(B.gal[B.strip(p[1])], "Rueda", 2, p[3], p[3], p[1], y, p[2] * 66, RGB(150, 116, 74), { name = "Engranaje", yaw = 90, solid = false })
			B.put(B.gal[B.strip(p[1])], "Rueda", 2.6, p[3] * 0.4, p[3] * 0.4, p[1], y, p[2] * 65.6, RGB(224, 182, 84), { name = "Engranaje", yaw = 90, solid = false })
			for k = 0, 7 do
				local a = k * math.pi / 4
				B.put(B.gal[B.strip(p[1])], "Box", 2.4, 2.4, 2, p[1] + math.cos(a) * p[3] * 0.53, y + math.sin(a) * p[3] * 0.53, p[2] * 66, RGB(150, 116, 74), { name = "Engranaje", roll = math.deg(a), solid = false })
			end
		end
		for _, s in { -1, 1 } do -- tuberías a lo largo de la mina
			B.put(B.cave, "Cyl", 128, 2.4, 2.4, -2, B.CEIL - 2, s * 63, RGB(126, 134, 146), { name = "Tubo", solid = false })
			B.put(B.cave, "Cyl", 128, 1.5, 1.5, -2, B.CEIL - 4.4, s * 64, RGB(190, 110, 66), { name = "Tubo", solid = false })
		end
	end }
THEMES[12] = { gap = 27, glow = RGB(120, 196, 255), fall = { tipo = "chispa", color = RGB(128, 208, 255), w = 9 },
	lamp = function(B, u, v)
		B.put(B.gal[B.strip(u)], "Broca", 4, 11, 4, u, B.fl(u) + 5.5, v, RGB(66, 70, 104), { name = "Pararrayos" })
		B.put(B.gal[B.strip(u)], "Sello", 2.6, 2.6, 2.6, u, B.fl(u) + 11.6, v, RGB(170, 226, 255), { name = "Pararrayos", solid = false, mat = NEON })
		return B.lamp(B.gal[B.strip(u)], u, B.fl(u) + 11, v - math.sign(v) * 3, RGB(150, 210, 255), 42, 1.4)
	end,
	dress = function(B)
		local DK = RGB(62, 66, 98)
		spikes(B, FOOT, 6.5, 13, DK, false) spikes(B, ROOF, 4.4, 12, DK, true)
		for i, p in FOOT do B.put(B.gal[B.strip(p[1])], "Box", 0.5, 8, 0.5, p[1] + 1.2, B.fl(p[1]) + 4, p[2] - math.sign(p[2]) * 2.2, RGB(130, 206, 255), { name = "Vena", solid = false, mat = NEON, roll = 14, pitch = math.sign(p[2]) * 12 }) end
	end }

---------------------------------------------------------------- LAS SEIS CAPAS (josemi, 25-12, 03:50)
-- «Al agotar TODOS los nodos de la capa se quiebra físicamente el suelo y desciendes seguro a otra con materiales
-- mejores.» El pozo es el cuadrado |u| < 50, |v| < 50; la orilla de alrededor no se rompe nunca. MinaNiveles apaga el
-- grupo Suelo de cada Capa_n y los derrumbes de la escalera; lo demás (paredes, repisas, luces) se queda a la vista.
local STEP, LAYERS, PIT, WALL = 12, 6, 50, 20
local TIERRA, ORO = RGB(128, 92, 64), RGB(255, 205, 84)
local FL_U, FL_RUN = 22, 14 -- la escalera ocupa |u| < 22; cada tramo baja una capa en 28 studs

-- Lo que tienen todas: caída con su poza, hueco secreto detrás, faroles y vetas de la pared.
local function common(B)
	local put, orilla, id, f, top = B.put, B.gal[1], B.id, B.f, B.top
	local look = THEMES[id]
	local y = top
	-- o = { tipo, color, w, u, v, y0, y1, small, parent, pozo }
	function B.fall(o)
		local u, v, w = o.u or -66.5, o.v or 0, o.w
		local y0, y1 = o.y0 or y + 0.6, o.y1 or B.CEIL + 4
		local h = y1 - y0
		local glow = o.tipo == "lava" or o.tipo == "chispa"
		local m = Instance.new("Model")
		m.Name = "Caida"
		m.Parent = o.parent or orilla
		local mat = if glow then NEON else SMOOTH
		local main = put(m, "Box", 0.5, h, w, u, (y0 + y1) / 2, v, o.color, { name = "Lamina", solid = false, mat = mat, tr = if glow then 0.1 elseif o.tipo == "aceite" then 0.08 elseif o.tipo == "arena" then 0.15 else 0.32 })
		for k, val in { Tipo = o.tipo, Ancho = w, Alto = h, Suelo = B.at(0, if o.pozo then y else y0, 0).Y, Poza = if o.small or o.pozo then w * 0.6 else 9 } do main:SetAttribute(k, val) end
		if o.pozo then main:SetAttribute("Pozo", true) end -- cae hasta la capa abierta: el servidor cambia Suelo
		CS:AddTag(main, "Cascada")
		put(m, "Box", 0.5, h - 1, w * 0.62, u + 0.8, (y0 + y1) / 2 - 0.3, v - w * 0.1, B.light(o.color, if o.tipo == "aceite" then 0.14 else 0.35), { name = "Lamina", solid = false, mat = mat, tr = 0.42 })
		put(m, "Box", 0.5, h - 2, w * 0.2, u + 1.4, (y0 + y1) / 2 - 0.6, v + w * 0.18, B.light(o.color, if o.tipo == "aceite" then 0.3 else 0.72), { name = "Lamina", solid = false, mat = mat, tr = 0.35 })
		if o.tipo == "hielo" and not o.pozo then -- cascada helada: carámbanos soldados
			for i = -3, 3 do
				local hh = h * (0.5 + (i * i * 7 % 5) * 0.1)
				put(m, "Broca", 3.4, hh, 3.4, u + 1.2 + math.abs(i) % 2, y1 - hh / 2, v + i * w / 6.6, B.light(o.color, 0.1 * (i % 3)), { name = "Hielo", solid = false, pitch = 180, refl = 0.1 })
			end
		end
		local n = if o.small then 2 elseif o.pozo then 3 else 4
		for i = 1, n do -- vetas que corren: Beams, sin ningún script
			local a, b = Instance.new("Attachment"), Instance.new("Attachment")
			local off = V((1.7 + i * 0.12) * f, 0, (i - (n + 1) / 2) * w / (n + 0.4))
			local basis = CFrame.fromMatrix(V(), V(0, -1, 0), V(f, 0, 0))
			a.CFrame, b.CFrame = C(off + V(0, h / 2, 0)) * basis, C(off - V(0, h / 2, 0)) * basis
			a.Parent, b.Parent = main, main
			local beam = Instance.new("Beam")
			beam.Attachment0, beam.Attachment1 = a, b
			beam.Texture = "rbxasset://textures/particles/smoke_main.dds"
			beam.TextureMode, beam.TextureLength, beam.TextureSpeed = Enum.TextureMode.Wrap, 13, (if o.tipo == "lava" or o.tipo == "aceite" then 0.35 elseif o.tipo == "hielo" then 0.05 else 1.5) + i * 0.13
			beam.Width0, beam.Width1, beam.Segments, beam.FaceCamera = w / n * 1.5, w / n * 1.7, 1, false
			beam.LightEmission, beam.LightInfluence = if glow then 1 else 0.35, if glow then 0 else 0.7
			beam.Color = ColorSequence.new(B.light(o.color, if o.tipo == "aceite" then 0.2 else 0.75))
			beam.Transparency = NumberSequence.new(0.25)
			beam.Parent = main
		end
		if not o.pozo then put(m, "Roca", 6, 5, w + 7, u - 1, y1 + 1, v, B.dark(B.stone, 0.1), { name = "Labio" }) end
		return main
	end
	local fall = look.fall
	B.fall(fall)
	-- Poza en la orilla del fondo; lo que rebosa cae al pozo: cuantas más capas abiertas, más larga es la caída.
	local glow = fall.tipo == "lava" or fall.tipo == "chispa"
	put(orilla, "Rueda", 0.7, 16.5, 22, -59, y + 0.12, 0, if fall.tipo == "arena" then B.light(fall.color, 0.1) else B.dark(fall.color, if fall.tipo == "aceite" then 0.1 else 0.18), { name = "Poza", solid = false, roll = 90, mat = if glow then NEON else SMOOTH, tr = if fall.tipo == "agua" then 0.12 else 0, refl = if fall.tipo == "agua" or fall.tipo == "aceite" or fall.tipo == "hielo" then 0.12 else 0 })
	put(orilla, "Box", 5, 0.5, 7, -51.6, y + 0.2, 0, B.dark(fall.color, 0.08), { name = "Rebose", solid = false, mat = if glow then NEON else SMOOTH, tr = if fall.tipo == "agua" then 0.12 else 0 })
	for i = 0, 12 do
		local a = -2.6 + i * 5.2 / 12
		if math.abs(a) > 0.5 then
			local s = 3.6 + B.jit(0.7)
			put(orilla, "Roca", s, s * 0.75, s, -59 + math.cos(a) * 8.7, y + 0.6, math.sin(a) * 11.8, if i % 2 == 0 then B.stone else B.light(B.stone, 0.1), { name = "Orla", yaw = B.jit(60) })
		end
	end
	B.fall({ tipo = fall.tipo, color = fall.color, w = 6.4, u = -49.3, v = 0, y0 = B.y(LAYERS), y1 = y + 0.35, pozo = true, parent = B.cave })
	B.lamp(orilla, -57, y + 7, 0, B.light(fall.color, 0.25), 36, if glow then 1.8 else 1.1)
	-- El secreto: un hueco detrás de la caída.
	local nook = Instance.new("Model")
	nook.Name = "Secreto"
	nook.Parent = B.cave
	local dk = B.dark(B.deep, 0.1)
	put(nook, "Box", 16, 1.6, 19, -80.5, y - 0.8, 0, B.dark(B.soil, 0.2), { name = "Suelo" })
	put(nook, "Box", 16, 1.6, 19, -80.5, y + 12.3, 0, dk, { name = "Techo" })
	for _, s in { -1, 1 } do
		put(nook, "Box", 16, 13, 1.6, -80.5, y + 6, s * 9, dk, { name = "Pared" })
		put(nook, "Roca", 13, 12, 4, -81, y + 5, s * 8.2, B.stone, { name = "Relieve", yaw = B.jit(8) })
	end
	put(nook, "Box", 1.6, 13, 19, -88, y + 6, 0, dk, { name = "Pared" })
	put(nook, "Roca", 5, 12, 15, -87, y + 5, 0, B.dark(B.stone, 0.06), { name = "Relieve" })
	for i, p in { { -85, -5, 5 }, { -85.5, 5, 6 }, { -78, 6.4, 3.4 }, { -77.5, -6.4, 3 } } do
		put(nook, "Cristal", p[3] * 0.3, p[3], p[3] * 0.3, p[1], y + p[3] * 0.42, p[2], if i % 2 == 0 then look.glow else B.light(look.glow, 0.4), { name = "Cristal", solid = false, mat = NEON, pitch = B.jit(14), roll = B.jit(14) })
	end
	B.lamp(nook, -80, y + 6, 0, look.glow, 22, 1.6)
	local mark = put(nook, "Box", 3, 0.4, 3, -80, y + 0.2, 0, look.glow, { name = "HitoSecreto", solid = false, tr = 1 })
	mark.CFrame = CFrame.lookAt(mark.Position, mark.Position + V(f, 0, 0)) -- de frente a la salida
	mark:SetAttribute("Bioma", id) mark:SetAttribute("Tipo", "secreto") mark:SetAttribute("Radio", 6)
	CS:AddTag(mark, "HitoExploracion")
	for _, p in { { 38, 66 }, { 6, 66 }, { -33, 66 }, { 31, -67 }, { -26.5, -66.5 }, { 66.5, -36 }, { -66, -23 } } do look.lamp(B, p[1], p[2]) end
	-- Vetas de la pared: dos bandas de color y pepitas del mineral de la mina.
	local ores = B.field.rocks
	for _, s in { -1, 1 } do
		for k, h in { 6.5, 13 } do
			put(orilla, "Box", 139, 1.5 + k * 0.3, 0.5, 0, y + h, s * 70.25, if k == 1 then B.light(B.stone, 0.12) else B.light(B.deep, 0.1), { name = "Veta", solid = false })
		end
		for k = 1, 4 do
			local ore, u = ores[math.min(k, #ores)].color, -75 + k * 30 + B.jit(3)
			for q = 0, 2 do put(orilla, "Diamante", 1.8 - q * 0.35, 1.8 - q * 0.35, 1.8 - q * 0.35, u + q * 1.9 - 1.6, y + 8.5 + (q * 7 + k * 3) % 4, s * 69.6, B.light(ore, 0.1 * q), { name = "Pepita", solid = false, yaw = q * 40, roll = q * 25 }) end
		end
	end
end

-- Las capas de una cueva: suelo que se rompe, paredes con su color, repisas en las esquinas y escalera de vuelta.
local function layers(B, tiles: { BasePart })
	local put, cave, look, rng, jit = B.put, B.cave, THEMES[B.id], B.rng, B.jit
	local glow, stone, soil, ores = look.glow, B.stone, B.soil, B.field.rocks
	local tone = {
		{ wall = stone, floor = soil },
		{ wall = lit(soil:Lerp(TIERRA, 0.6), 0.6), floor = lit(soil:Lerp(TIERRA, 0.7), 0.56) },
		{ wall = lit(stone, 0.62), floor = lit(dark(stone, 0.12), 0.58) },
		{ wall = lit(stone:Lerp(glow, 0.3), 0.62), floor = lit(dark(stone:Lerp(glow, 0.45), 0.12), 0.56) },
		{ wall = lit(dark(stone:Lerp(glow, 0.3), 0.15), 0.52), floor = lit(dark(stone:Lerp(glow, 0.2), 0.25), 0.5) },
		{ wall = lit(dark(stone:Lerp(glow, 0.45), 0.25), 0.5), floor = lit(dark(soil:Lerp(glow, 0.45), 0.25), 0.5) },
	}
	B.tone = tone
	local real = { gal = B.gal, fl = B.fl, block = B.block }
	for n = 1, LAYERS do
		local yn = B.y(n)
		local cap = Instance.new("Model")
		cap.Name = "Capa_" .. n
		cap:SetAttribute("Capa", n)
		cap:SetAttribute("Suelo", B.at(0, yn, 0).Y)
		cap.Parent = cave
		local floor = Instance.new("Model")
		floor.Name = "Suelo"
		floor.Parent = cap
		B.floors[n], B.caps[n] = floor, cap
		local col0 = tone[n].floor
		if n == 1 then -- el suelo de siempre: sus propias losas
			for _, t in tiles do t.Parent = floor end
			put(floor, "Box", 80, 1.4, 100, 10, yn - 1.8, 0, B.dark(soil, 0.2), { name = "Losa" })
			put(floor, "Box", 20, 1.4, 80, -40, yn - 1.8, 10, B.dark(soil, 0.2), { name = "Losa" })
		else
			local col = tone[n].floor
			put(floor, "Box", 80, 2, 100, 10, yn - 1.05, 0, col, { name = "Losa" })
			put(floor, "Box", 20, 2, 80, -40, yn - 1.05, 10, col, { name = "Losa" })
			for i = 0, 4 do
				for j = 0, 4 do
					if (i + j) % 2 == 1 then
						put(floor, "Box", 20, 1, 20, -40 + i * 20, yn - 0.5, -40 + j * 20, if n < 5 then B.dark(col, 0.1) else B.light(col, 0.05), { name = "Losa" })
					end
				end
			end
		end
		-- Al pie de las paredes, lo propio de cada profundidad: brotes, estalagmitas y cristales cada vez mayores. Van en el
		-- suelo y caen con él.
		if n > 1 then
			for i, p in { { 46.6, -30 }, { 46.4, 6 }, { 46.6, 33 }, { 22, 46.6 }, { -10, 46.4 }, { -33, 46.6 }, { -46.4, 22 }, { -46.4, -14 } } do
				local east = math.abs(p[1]) > 40
				local grow = (0.75 + n * 0.14) * (1 + jit(0.12))
				local function sprout(class, w, tall, slide, color, neon)
					put(floor, class, w * grow, tall * grow, w * grow, p[1] + (if east then 0 else slide), yn + tall * grow * 0.42, p[2] + (if east then slide else 0), color, { name = "Brote", solid = false, yaw = rng:NextInteger(0, 90), pitch = jit(12), roll = jit(12), mat = if neon then NEON else SMOOTH })
				end
				if n == 2 then
					sprout("Roca", 4.2, 2.6, 0, B.light(col0, 0.12))
					sprout("Domo", 1.7, 1.5, 2.9, glow)
					sprout("Domo", 1.1, 1, -2.6, B.light(glow, 0.3))
				elseif n == 3 then
					sprout("Broca", 2.6, 6, 0, B.light(col0, 0.1))
					sprout("Broca", 1.8, 3.6, 2.4, col0)
					sprout("Diamante", 1.3, 1.3, -2.2, ores[1 + (i + n) % #ores].color)
				else
					sprout("Cristal", 1.7, 6.4, 0, glow, i % 2 == 0)
					sprout("Cristal", 1.2, 4, 1.9, B.light(glow, 0.35), i % 2 == 1)
					sprout("Cristal", 1, 2.8, -1.7, ores[1 + (i + n) % #ores].color)
				end
			end
		end
		-- Vetas de energía en el suelo de las dos más hondas, y el emblema del corazón de la mina.
		if n >= 5 then
			for i, p in { { 30, -28, 26, 24 }, { 24, 32, 22, -34 }, { -14, 30, 24, 18 }, { -12, -22, 22, -26 } } do
				put(floor, "Box", p[3], 0.14, 0.9, p[1], yn + 0.05, p[2], if i % 2 == 0 then glow else B.light(glow, 0.25), { name = "Grieta", solid = false, mat = NEON, yaw = p[4] })
				put(floor, "Box", p[3] * 0.45, 0.14, 0.7, p[1] + 3, yn + 0.05, p[2] + 2, B.light(glow, 0.3), { name = "Grieta", solid = false, mat = NEON, yaw = p[4] + 58 })
			end
		end
		if n == LAYERS then
			for i, r in { 17, 13, 7 } do
				put(floor, "Rueda", 0.24, r, r, 6, yn + 0.02 + i * 0.05, 4, ({ B.dark(ORO, 0.3), tone[n].floor, ORO })[i], { name = "Emblema", solid = false, roll = 90 })
			end
			for i = 0, 5 do
				local a = i * math.pi / 3
				put(floor, "Box", 4.4, 0.24, 1.3, 6 + math.cos(a) * 9.6, yn + 0.2, 4 + math.sin(a) * 9.6, glow, { name = "Emblema", solid = false, mat = NEON, yaw = -math.deg(a) })
			end
			continue
		end
		-- De aquí al final del bucle, la pared que deja a la vista la capa n al romperse: va de la capa n a la n + 1.
		local m = n + 1
		local y1, y0 = yn, B.y(m)
		local mid, h = (y0 + y1) / 2, y1 - y0
		local col = tone[m].wall
		local ring = Instance.new("Model")
		ring.Name = "Pared"
		ring.Parent = cap
		local left = m % 2 == 0 -- a qué lado sale la escalera
		local e0, e1 = if left then -FL_U else FL_RUN, if left then -FL_RUN else FL_U
		local function wall(su, sv, u, v, yy, hh) put(ring, "Box", su, hh or h, sv, u, yy or mid, v, col, { name = "Pared" }) end
		wall(2, 104, PIT + 1, 0)
		wall(104, 2, 0, PIT + 1)
		wall(2, 80, -PIT - 1, 10)
		wall(20, 2, -40, -29) wall(2, 20, -29, -40) -- el saliente donde sigue el hito de la esquina
		-- Su canto, macizo y redondo: entre las dos paredes quedaba una rendija de 2 studs donde se metía la cámara.
		put(ring, "Rueda", h, 5.4, 5.4, -29.6, mid, -29.6, col, { name = "Pared", roll = 90 })
		wall(e0 + 30, 2, (e0 - 30) / 2, -PIT - 1)
		wall(PIT + 2 - e1, 2, (PIT + 2 + e1) / 2, -PIT - 1)
		wall(e1 - e0, 2, (e0 + e1) / 2, -PIT - 1, y1 - 1.4, 2.8)
		-- Cornisa: la línea de cada capa, que se lee desde arriba; las hondas brillan.
		local trim = if m >= 5 then { name = "Cornisa", solid = false, mat = NEON } else { name = "Cornisa", solid = false }
		local line = if m >= 5 then glow elseif m == 4 then B.light(glow, 0.2) else B.light(col, 0.22)
		put(ring, "Box", 0.7, 0.8, 100, PIT - 0.2, y1 - 1.9, 0, line, trim)
		put(ring, "Box", 100, 0.8, 0.7, 0, y1 - 1.9, PIT - 0.2, line, trim)
		put(ring, "Box", 0.7, 0.8, 80, -PIT + 0.2, y1 - 1.9, 10, line, trim)
		put(ring, "Box", 80, 0.8, 0.7, 10, y1 - 1.9, -PIT + 0.2, line, trim)
		-- Relieve: rocas empotradas que rompen la pared recta.
		local function lump(su, sv, u, v, yaw) put(ring, "Roca", su, h + 7, sv, u, mid - 5.6 + jit(0.8), v, if rng:NextNumber() < 0.5 then col else B.dark(col, 0.12), { name = "Relieve", yaw = yaw + jit(5) }) end
		for _, v in { -28, 2, 30 } do lump(7 + jit(1), 25 + jit(4), PIT + 1.2, v + jit(4), 0) end
		for _, u in { -28, 3, 32 } do lump(25 + jit(4), 7 + jit(1), u + jit(4), PIT + 1.2, 0) end
		for _, v in { 17, 37 } do lump(7 + jit(1), 20 + jit(3), -PIT - 1.2, v + jit(2), 0) end
		lump(20 + jit(2), 7, if left then 6 else -4, -PIT - 1.4, 0)
		lump(18 + jit(2), 7, 37 + jit(1), -PIT - 1.4, 0)
		lump(17, 6, -40, -28.6, 0) lump(6, 17, -28.6, -40, 0)
		-- La salida a la escalera, con marco y luz para que se encuentre desde cualquier sitio.
		for _, e in { e0, e1 } do put(ring, "Bisel", 1.3, 9.6, 2.6, e, y0 + 4.6, -PIT - 0.2, B.light(col, 0.3), { name = "Marco" }) end
		put(ring, "Bisel", e1 - e0 + 2.4, 1.3, 2.8, (e0 + e1) / 2, y0 + 9.7, -PIT - 0.2, B.light(col, 0.3), { name = "Marco" })
		for _, k in { -1.5, 0, 1.5 } do put(ring, "Broca", 1.3, 1.5, 0.5, (e0 + e1) / 2 + k * 1.3, y0 + 9.8, -PIT + 1.3, glow, { name = "Marco", solid = false, mat = NEON }) end
		-- Una luz de ambiente por capa: MinaNiveles deja encendidas solo las de arriba de la capa abierta.
		B.power = 1
		-- Las luces no hacen sombra y se suman: esta solo luce en su capa (Propia). Con tres encendidas a la vez, de la cuarta
		-- hacia abajo el suelo y el oro se veían blancos. Medido en mapa/probar-camara.luau.
		local mood = B.lamp(cap, 4, y0 + 10, 4, B.light(glow, 0.45), 54, if m == LAYERS then 1.7 else 1)
		mood.Name = "LuzCapa"
		mood:SetAttribute("Propia", true)
		mood:SetAttribute("Capa", m)
		-- Muestras del mineral de esta profundidad, clavadas en la pared.
		local ore = ores[math.clamp(m - 1, 1, #ores)].color
		for i, p in { { 46.4, -14 }, { 46.4, 17 }, { -14, 46.4 }, { 19, 46.4 } } do
			for q = 0, 2 do
				local s = (2.6 - q * 0.55) * (1 + m * 0.05)
				local east = math.abs(p[1]) > 40
				put(ring, if m >= 4 then "Cristal" else "Diamante", s * (m >= 4 and 0.6 or 1), s * (m >= 4 and 1.7 or 1), s * (m >= 4 and 0.6 or 1), p[1] + (east and 0 or q * 2.3 - 2), mid + 0.6 + (q * 5 + i * 3) % 4, p[2] + (east and q * 2.3 - 2 or 0), B.light(ore, 0.12 * q), { name = "Pepita", solid = false, yaw = q * 40 + i * 20, roll = q * 25 - 20, refl = 0.06, mat = if m == LAYERS and q == 0 then NEON else SMOOTH })
			end
		end
		-- Repisas en tres esquinas, a la altura de la capa n: se quedan cuando el suelo cae.
		B.gal, B.fl, B.block = { cap, cap, cap }, function() return y1 end, function() end
		for i, p in { { 44.5, 44.5 }, { 44.5, -44.5 }, { -44.5, 44.5 } } do
			put(cap, "Roca", 13, 10, 13, p[1] + math.sign(p[1]) * 0.6, y1 - 5.6, p[2] + math.sign(p[2]) * 0.6, B.dark(tone[n].wall, 0.06), { name = "Repisa", yaw = i * 40 })
			put(cap, "Bisel", 11.4, 1.6, 11.4, p[1], y1 - 0.72, p[2], if n == 1 then B.dark(soil, 0.08) else tone[n].wall, { name = "Repisa" })
			if (i + n) % 3 ~= 0 then
				local l = look.lamp(B, p[1] + math.sign(p[1]) * 2.6, p[2] + math.sign(p[2]) * 2.6)
				if l then l.Name = "LuzCapa" l:SetAttribute("Capa", n) end
			elseif look.repisa then
				look.repisa(B, p[1], p[2], n)
			end
		end
		B.gal, B.fl, B.block, B.power = real.gal, real.fl, real.block, 0.85
	end
	-- Escalera de vuelta: bajo la orilla norte, dos carriles que se cruzan y un rellano con salida por capa.
	local st = Instance.new("Model")
	st.Name = "Escalera"
	st.Parent = cave
	local deepest = B.y(LAYERS)
	local rockWall = B.dark(B.deep, 0.05)
	put(st, "Box", 2 * FL_U + 5, -2.4 - deepest + 3, 2.6, 0, (B.top - 2.4 + deepest - 3) / 2, -71.4, rockWall, { name = "Pared" })
	for _, s in { -1, 1 } do put(st, "Box", 2, B.top - 2.4 - deepest + 3, 20.4, s * (FL_U + 1), (B.top - 2.4 + deepest - 3) / 2, -60.4, rockWall, { name = "Pared" }) end
	put(st, "Box", 2 * FL_U, 2, 20, 0, deepest - 1.05, -60.4, B.dark(tone[LAYERS].floor, 0.1), { name = "Suelo" })
	local slope = math.deg(math.atan2(STEP, 2 * FL_RUN))
	local long = math.sqrt(STEP * STEP + 4 * FL_RUN * FL_RUN)
	local trail = cave:GetAttribute("ColorCamino")
	-- Cierre (josemi, 25-12: andando de lado por la boca se bajaba hasta el fondo con la capa entera). Un muro invisible
	-- separa los dos carriles de arriba abajo y tapa los costados de la boca; lo que se ve son la baranda y los pasamanos.
	-- Así solo se baja por el principio de cada tramo, donde está su derrumbe. Lo mide mapa/probar-escaleras.luau.
	local y1 = B.y(1)
	local function muro(su, sv, u, low, high, v) put(st, "Box", su, high - low, sv, u, (low + high) / 2, v, stone, { name = "Muro", tr = 1 }).CanQuery = false end
	muro(2 * FL_RUN + 0.4, 0.5, 0, deepest, y1 + 16, -60.75)
	muro(0.5, 9.8, -FL_RUN - 0.2, y1 - 1.6, y1 + 16, -65.6)
	muro(2 * FL_RUN + 0.4, 9.8, 0, y1 + 13.6, y1 + 14.2, -65.6) -- y por arriba: en el volcán hay una roca desde la que se saltaba
	local post, rail = B.dark(stone, 0.3), B.light(trail, 0.1)
	for i, p in { { -14.2, -60.75 }, { -7, -60.75 }, { 0, -60.75 }, { 7, -60.75 }, { 13.8, -60.75 }, { -14.2, -69.4 } } do
		put(st, "Bisel", 0.8, 3.8, 0.8, p[1], y1 + 1.9, p[2], post, { name = "Baranda", solid = false })
		put(st, "Diamante", 0.8, 0.9, 0.8, p[1], y1 + 4.2, p[2], glow, { name = "Baranda", solid = false, mat = NEON })
	end
	for _, up in { 1.5, 3 } do
		put(st, "Bisel", 28, 0.45, 0.4, -0.2, y1 + up, -60.75, rail, { name = "Baranda", solid = false })
		put(st, "Bisel", 0.4, 0.45, 8.6, -14.2, y1 + up, -65.1, rail, { name = "Baranda", solid = false })
	end
	for n = 1, LAYERS - 1 do
		local down = if n % 2 == 1 then -1 else 1 -- hacia dónde baja el tramo n
		local v = if n % 2 == 1 then -65.6 else -55.9
		local a, b = B.y(n), B.y(n + 1)
		put(st, "Box", long, 1, 9, 0, (a + b) / 2 - 0.55, v, B.light(tone[n + 1].wall, 0.1), { name = "Tramo", roll = -down * slope })
		for i = 1, 5 do
			local k = (i - 0.5) / 5
			put(st, "Box", 0.8, 0.3, 8, -down * FL_RUN + down * 2 * FL_RUN * k, a - STEP * k + 0.12, v, B.dark(trail, 0.3), { name = "Peldano", solid = false, roll = -down * slope })
		end
		local side = v + (if n % 2 == 1 then 4.5 else -4.5) -- el pasamanos, del lado del muro
		put(st, "Bisel", long - 1, 0.45, 0.4, 0, (a + b) / 2 + 2.9, side, rail, { name = "Pasamanos", solid = false, roll = -down * slope })
		for _, k in { 0.08, 0.5, 0.92 } do
			put(st, "Bisel", 0.5, 3, 0.5, -down * FL_RUN + down * 2 * FL_RUN * k, a - STEP * k + 1.4, side, post, { name = "Pasamanos", solid = false })
		end
		if n + 1 < LAYERS then -- el de la última capa es el propio suelo de la escalera
			put(st, "Box", FL_U - FL_RUN + 0.4, 1, 20, down * (FL_U + FL_RUN) / 2, b - 0.5, -60.4, B.light(tone[n + 1].floor, 0.08), { name = "Rellano" })
		end
		put(st, "Box", 0.4, 1.4, 1.4, down * (FL_U - 0.3), b + 6, -60.4, glow, { name = "Lampara", solid = false, mat = NEON })
		local l = B.lamp(st, down * (FL_U - 3), b + 6, -60, B.light(glow, 0.2), 22, 1.5)
		l.Name = "LuzCapa"
		l:SetAttribute("Capa", n + 1)
		-- Derrumbe: tapa el tramo hasta que la mina llega a esa capa.
		local d = Instance.new("Model")
		d.Name = "Derrumbe"
		d:SetAttribute("Nivel", n + 1)
		d.Parent = st
		local du, dy = -down * (FL_RUN - 3.4), a - STEP * 3.4 / (2 * FL_RUN)
		local tall = if n == 2 then 10.5 else 16 -- que no se pase saltando; el segundo tiene la orilla justo encima
		put(d, "Box", 2.4, tall, 9.4, du, dy + tall / 2 - 0.5, v, stone, { name = "Tope", tr = 1 }).CanQuery = false
		for i, q in { { -2.6, 5.4, 0 }, { 2.4, 5, 0.4 }, { 0, 4.2, 3.2 } } do
			put(d, "Roca", q[2], q[2] * 0.95, q[2], du, dy + q[2] * 0.36 + q[3], v + q[1], if i % 2 == 0 then stone else B.dark(stone, 0.12), { name = "Piedra", yaw = jit(60) })
		end
	end
end

local BACK = {} -- [id] = { inst } lo que ya se recolocó
for id, field in Fields do
	if SOLO and not SOLO[id] or id == 10 then continue end
	local parcel = map:FindFirstChild(field.name)
	local f = if field.entry == "E" then 1 else -1
	local c0 = field.center
	local rng = Random.new(id * 977 + 5)
	local function at(u, y, v) return c0 + V(u * f, y, v) end
	local function uv(p: Vector3) return (p.X - c0.X) * f, p.Z - c0.Z end
	local old = root:FindFirstChild("Cueva_" .. id)
	local savedTiles = {}
	if old then -- las losas de siempre vuelven a la parcela antes de rehacer la cueva
		for _, t in old:GetDescendants() do if t.Name == "Tile" then table.insert(savedTiles, t) end end
		for _, t in savedTiles do t.Parent = parcel end
		old:Destroy()
	end
	local cave = Instance.new("Model")
	cave.Name = "Cueva_" .. id
	cave:SetAttribute("Parcela", id)
	local orilla = Instance.new("Model")
	orilla.Name = "Orilla"
	orilla.Parent = cave

	---------------------------------------------------------------- 1. Lo de siempre: limpiar lo que estorba
	local function every(inst) -- piezas de un hijo de la parcela
		local list = {}
		if inst:IsA("BasePart") then table.insert(list, inst) end
		for _, d in inst:GetDescendants() do if d:IsA("BasePart") then table.insert(list, d) end end
		return list
	end
	for _, d in parcel:GetDescendants() do
		if d:IsA("BasePart") and d:GetAttribute("YBase") then
			d.CFrame += V(0, d:GetAttribute("YBase") - d.Position.Y, 0)
			d:SetAttribute("YBase", nil)
		end
	end
	local top = 0 -- cara de arriba del suelo sobre el centro
	do
		local tile = parcel:FindFirstChild("Tile")
		if tile then top = tile.Position.Y + tile.Size.Y / 2 - c0.Y end
	end
	local KEEP = { Rocks = true, Puerta = true, Marco = true, Barrier = true, Board = true, Sign = true, Tablon = true, PuestoMina = true, Chest = true, AltarEstirpe = true, MontonRobots = true, Tile = true }
	local gone = 0
	local plate, road
	for _, p in parcel:GetChildren() do
		if p.Name == "Limit" then -- las paredes de la cueva hacen ya de límite
			p:Destroy()
		elseif p.Name == "Part" and p:IsA("BasePart") then
			if p.Size.X > 120 and p.Size.Z > 120 then
				plate = plate or p.Color
				p:Destroy()
			elseif p.Size.X > 60 and p.Size.Z < 15 and p.Size.Y < 1 then
				road = p.Color
				p:Destroy()
			end
		end
	end
	local sample = parcel:FindFirstChild("Tile")
	cave:SetAttribute("ColorSuelo", root:GetAttribute("Suelo_" .. id) or sample and sample.Color or plate or field.soil)
	cave:SetAttribute("ColorCamino", root:GetAttribute("Camino_" .. id) or road or light(field.soil, 0.25))
	root:SetAttribute("Suelo_" .. id, cave:GetAttribute("ColorSuelo"))
	root:SetAttribute("Camino_" .. id, cave:GetAttribute("ColorCamino"))
	-- Vallas, lo que pisa el pozo y lo que estorba al muro: fuera. Lo demás se agrupa por lo que se toca, para no
	-- partir un árbol. El hito de la esquina del fondo se queda: el pozo le hace un saliente.
	local loose = {}
	local function sweep(parent)
		for _, p in parent:GetChildren() do
			if KEEP[p.Name] and parent == parcel then continue end
			if p.Name == "CanteraDetalle" then sweep(p) continue end
			local parts = every(p)
			if #parts == 0 or p:GetAttribute("Geyser") then continue end
			local a, b = V(1e9, 1e9, 1e9), V(-1e9, -1e9, -1e9)
			for _, q in parts do
				local e = q.ExtentsSize / 2
				a, b = a:Min(q.Position - e), b:Max(q.Position + e)
			end
			local u, v = uv((a + b) / 2)
			local hu, hv = (b.X - a.X) / 2, (b.Z - a.Z) / 2
			if math.abs(v) > 66.5 or u < -66.5 or u > 66 or a.Y > c0.Y + 40 then
				if math.abs(u) < 84 and math.abs(v) < 84 and not (u > 60 and math.abs(v) < 24) then p:Destroy() gone += 1 end
			else
				table.insert(loose, { inst = p, u0 = u - hu, u1 = u + hu, v0 = v - hv, v1 = v + hv, y0 = a.Y - c0.Y, y1 = b.Y - c0.Y })
			end
		end
	end
	sweep(parcel)
	local parentOf = {}
	local function find(i) while parentOf[i] ~= i do i = parentOf[i] end return i end
	for i in loose do parentOf[i] = i end
	for i, a in loose do
		for j = i + 1, #loose do
			local b = loose[j]
			if a.u0 < b.u1 + 0.1 and b.u0 < a.u1 + 0.1 and a.v0 < b.v1 + 0.1 and b.v0 < a.v1 + 0.1 and a.y0 < b.y1 + 0.1 and b.y0 < a.y1 + 0.1 and a.y1 > 0.9 and b.y1 > 0.9 then
				parentOf[find(i)] = find(j)
			end
		end
	end
	local groups = {}
	for i, a in loose do
		local g = groups[find(i)]
		if not g then
			g = { list = {}, u0 = 1e9, u1 = -1e9, v0 = 1e9, v1 = -1e9 }
			groups[find(i)] = g
		end
		table.insert(g.list, a)
		g.u0, g.u1, g.v0, g.v1 = math.min(g.u0, a.u0), math.max(g.u1, a.u1), math.min(g.v0, a.v0), math.max(g.v1, a.v1)
	end
	-- Sitios que tienen que quedar libres: el pozo (sin el saliente), escalera, poza, robots, puestos y la entrada.
	local FREE = {
		{ -30, 50, -50, 50 }, { -50, -30, -30, 50 }, { -24, 24, -72, -50 }, { -70, -50, -14, 14 }, { -70, -50, 14, 42 },
		{ -70, -50, 50, 70 }, { 50, 69, -70, -51 }, { 50, 70, -10, 10 },
	}
	local function hits(a) for _, r in FREE do if a.u0 < r[2] - 0.3 and a.u1 > r[1] + 0.3 and a.v0 < r[4] - 0.3 and a.v1 > r[3] + 0.3 then return true end end return false end
	local kept = 0
	for _, g in groups do
		local mu, mv = (g.u0 + g.u1) / 2, (g.v0 + g.v1) / 2
		local landmark = mu < -28 and mv < -28 and g.u1 - g.u0 < 60 and g.v1 - g.v0 < 60 -- el hito de la esquina
		for _, a in g.list do
			-- De un grupo que se sale se quita solo lo que estorba si es el hito; de los demás, el grupo entero.
			if if landmark then hits(a) else hits(g) then a.inst:Destroy() gone += 1 else kept += 1 end
		end
	end
	---------------------------------------------------------------- 2. Hueco en el terreno
	local function box2(u0, u1, y0, y1, v0, v1)
		local a, b = at(u0, y0, v0), at(u1, y1, v1)
		return a:Min(b), a:Max(b)
	end
	local function y(n) return top - STEP * (n - 1) end
	local cuts, rest = 0, 0
	for _, b in { { -53, 53, y(LAYERS) - 4, 3, -53, 53 }, { -25, 25, y(LAYERS) - 4, 3, -73, -53 }, { -90, -73, -2.6, 14, -11, 11 }, { -73.2, -70.2, 0.1, 14, -9, 9 } } do
		local lo, hi = box2(b[1], b[2], b[3], b[4], b[5], b[6])
		local n, l = carve(lo, hi)
		cuts += n rest += l
	end

	---------------------------------------------------------------- 3. Ayudas para construir
	local stone = lit(dark(field.stone, 0.08), 0.56)
	local deep = lit(dark(field.stone:Lerp(field.soil, 0.35), 0.25), 0.4)
	local soil = cave:GetAttribute("ColorSuelo")
	local gal = { orilla, orilla, orilla }
	local B = { id = id, field = field, f = f, rng = rng, at = at, y = y, top = top, stone = stone, deep = deep, soil = soil, dark = dark, light = light, cave = cave, gal = gal, TALLA = TALLA, floors = {}, caps = {}, power = 0.85 }
	-- solid false = de adorno (ni choca ni para rayos)
	function B.part(parent, class, size, cf, color, o)
		o = o or {}
		local p
		if class == "Box" or class == "Cyl" or class == "Ball" then
			p = Instance.new("Part")
			if class == "Cyl" then p.Shape = Enum.PartType.Cylinder elseif class == "Ball" then p.Shape = Enum.PartType.Ball end
			p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		elseif class == "Wedge" then
			p = Instance.new("WedgePart")
		else
			p = TALLA[class]:Clone()
			p.UsePartColor = true
		end
		p.Name = o.name or class
		p.Anchored, p.CanTouch, p.CastShadow = true, false, o.shadow == true
		p.CanCollide = o.solid ~= false
		p.CanQuery = o.solid ~= false
		p.Material, p.Color, p.Transparency = o.mat or SMOOTH, color, o.tr or 0
		if o.refl then p.Reflectance = o.refl end
		p.Size, p.CFrame = size, cf
		p.Parent = parent
		return p
	end
	-- Pieza en el sitio (u, y, v) de la cueva; yaw en grados; pitch y roll también. y = centro de la pieza.
	function B.put(parent, class, su, sy, sv, u, yy, v, color, o)
		o = o or {}
		local cf = C(at(u, yy, v)) * A(0, math.rad((o.yaw or 0) * f), 0) * A(math.rad(o.pitch or 0), 0, math.rad((o.roll or 0) * f))
		return B.part(parent, class, V(su, sy, sv), cf, color, o)
	end
	function B.lamp(parent, u, yy, v, color, range, bright)
		local p = B.put(parent, "Ball", 0.4, 0.4, 0.4, u, yy, v, color, { solid = false, tr = 1, name = "Luz" })
		local l = Instance.new("PointLight")
		l.Color, l.Range, l.Brightness, l.Shadows = color, math.min((range or 34) + 6, 60), (bright or 1.1) * B.power, false
		l.Parent = p
		return p
	end
	local put = B.put
	local function jit(a) return rng:NextNumber(-a, a) end
	B.jit = jit
	function B.strip() return 1 end
	function B.fl() return top end
	function B.block() end

	---------------------------------------------------------------- 4. La orilla: el anillo que no se rompe
	local rim = { { -73, 73, 50, 73 }, { 50, 73, -50, 50 }, { -73, -50, -50, 50 }, { -50, -30, -50, -30 }, { -73, -14, -73, -50 }, { 14, 73, -73, -50 }, { -14, 14, -61.1, -50 }, { -14, 14, -73, -70 } }
	for _, r in rim do
		put(orilla, "Box", r[2] - r[1], 2.4, r[4] - r[3], (r[1] + r[2]) / 2, top - 1.22 - (sample and 0 or 0), (r[3] + r[4]) / 2, dark(soil, 0.1), { name = "Suelo" })
	end
	local broken = {}
	for _, t in parcel:GetChildren() do
		if t.Name == "Tile" then
			local u, v = uv(t.Position)
			if math.abs(u) < PIT and math.abs(v) < PIT and not (u < -30 and v < -30) then
				table.insert(broken, t)
			elseif math.abs(u) < 30 and v < -50 then
				t.Transparency, t.CanCollide, t.CanQuery = 1, false, false -- la boca de la escalera: la cubre mi suelo
			end
		end
	end
	local trail = cave:GetAttribute("ColorCamino")
	put(orilla, "Box", 20, 0.3, 14, 60, top + 0.02, 0, trail, { name = "Camino" })
	-- El borde del pozo: una banda de piedra a ras de suelo que dice dónde se rompe.
	for _, b in { { 0, 51, 104, 2 }, { 51, 0, 2, 100 }, { -51, 10, 2, 80 }, { 10, -51, 84, 2 }, { -40, -31, 20, 2 }, { -31, -41, 2, 18 } } do
		put(orilla, "Box", b[3], 0.3, b[4], b[1], top + 0.06, b[2], light(stone, 0.16), { name = "Borde" })
	end
	for i, z in { { y(2), y(1) + 40, 70 }, { y(4), y(2), 50 }, { y(6), y(4), 50 } } do
		local zone = put(cave, "Box", 2 * z[3], z[2] - z[1], 2 * z[3], 0, (z[1] + z[2]) / 2, 0, stone, { name = "Zona", solid = false, tr = 1 })
		zone:SetAttribute("Parcela", id)
		zone:SetAttribute("Galeria", i)
		CS:AddTag(zone, "CuevaZona")
	end
	local narrow = put(cave, "Box", 2 * FL_U, y(1) - y(LAYERS), 20, 0, (y(1) + y(LAYERS)) / 2, -60.4, stone, { name = "Zona", solid = false, tr = 1 })
	narrow:SetAttribute("Parcela", id) narrow:SetAttribute("Galeria", 2) narrow:SetAttribute("SinMeca", true)
	CS:AddTag(narrow, "CuevaZona")

	---------------------------------------------------------------- 5. Paredes y techo
	for _, s in { -1, 1 } do
		put(orilla, "Box", 2 * HALF + 5, WALL + 2.4, 2.6, 0, (WALL - 2.4) / 2, s * (HALF + 1.6), dark(deep, 0.12), { name = "Pared" })
		-- Fondo, con el hueco de la cascada en medio, y a los lados de la puerta.
		put(orilla, "Box", 2.6, WALL + 2.4, HALF - 6.5, -HALF - 1.6, (WALL - 2.4) / 2, s * (HALF + 6.5) / 2, dark(deep, 0.12), { name = "Pared" })
		put(orilla, "Box", 2.6, WALL + 2.4, HALF - 21, HALF + 1.6, (WALL - 2.4) / 2, s * (HALF + 21) / 2, dark(deep, 0.12), { name = "Pared" })
	end
	put(orilla, "Box", 2.6, WALL - 11.5, 13.4, -HALF - 1.6, (WALL + 11.5) / 2, 0, dark(deep, 0.12), { name = "Pared" })
	local n = 0
	for _, u in { -61, -39, -17, 7, 27, 47, 64 } do
		n += 1
		for _, s in { -1, 1 } do
			local h = 27 + jit(5)
			put(orilla, "Roca", 27 + jit(3), h, 10 + jit(1.5), u + jit(2), h / 2 - 9, s * (HALF + 1.2), if n % 2 == 0 then stone else dark(stone, 0.12), { name = "Relieve", yaw = jit(5) })
		end
	end
	for _, v in { -58, -34, 34, 58 } do
		local h = 28 + jit(5)
		put(orilla, "Roca", 10 + jit(1.5), h, 27 + jit(2), -HALF - 1, h / 2 - 9, v + jit(2), dark(stone, 0.06), { name = "Relieve", yaw = jit(5) })
	end
	B.CEIL = 27 -- por debajo de esta altura no hay techo
	local look = THEMES[id] or {}
	local gap = look.gap or 24 -- media anchura de la grieta por la que entra el cielo
	for i = 0, 4 do
		local u = -58 + i * 29
		for _, s in { -1, 1 } do
			local inner = gap + jit(5)
			local w = HALF + 8 - inner
			local sy = 15 + jit(2)
			put(cave, "Roca", 37 + jit(3), sy, w, u + jit(2), B.CEIL + sy / 2 + 2.5 + jit(1), s * (inner + w / 2), if i % 2 == 0 then stone else dark(stone, 0.1), { name = "Techo", pitch = -s * 7, shadow = true, yaw = jit(4) })
		end
	end
	put(cave, "Roca", 25, 15, 66, 60, B.CEIL + 9.5, 0, dark(stone, 0.05), { name = "Techo", shadow = true })
	put(cave, "Roca", 24, 17, 74, -64, B.CEIL + 10.5, 0, dark(stone, 0.05), { name = "Techo", shadow = true })
	cave.Parent = root
	layers(B, broken)
	common(B)
	look.dress(B)

	---------------------------------------------------------------- 6. Muebles: puestos, robots y sitios de las rocas
	local stalls = {}
	for _, m in parcel:GetChildren() do if m.Name == "PuestoMina" then table.insert(stalls, m) end end
	table.sort(stalls, function(a, b) return a:GetPivot().Position.Z < b:GetPivot().Position.Z end)
	for i, spot in { { 59, -61, 1 }, { -60, 61, -1 } } do
		local m = stalls[i]
		if not m then continue end
		local pos = m:GetBoundingBox().Position
		local d = c0 - pos
		local face = if math.abs(d.X) > math.abs(d.Z) then V(math.sign(d.X), 0, 0) else V(0, 0, math.sign(d.Z)) -- hacia dónde mira el mostrador
		if m:GetAttribute("CaraPuesta") then face = V(0, 0, m:GetAttribute("CaraPuesta")) end
		local want = V(0, 0, spot[3])
		local turn = CFrame.fromMatrix(V(), want:Cross(V(0, 1, 0)) * -1, V(0, 1, 0)) * CFrame.fromMatrix(V(), face:Cross(V(0, 1, 0)) * -1, V(0, 1, 0)):Inverse()
		local base = m:GetPivot()
		local foot = m:GetAttribute("AltoPie")
		if not foot then
			foot = base.Position.Y - c0.Y - top
			m:SetAttribute("AltoPie", foot)
		end
		m:PivotTo(C(at(spot[1], top + foot, spot[2])) * (turn * (base - base.Position)))
		m:SetAttribute("CaraPuesta", spot[3])
		local mark = put(orilla, "Box", 2, 0.4, 2, spot[1], top + 0.2, spot[2] + 9 * spot[3], stone, { name = "PuntoVenta", solid = false, tr = 1 })
		mark:SetAttribute("Parcela", id)
	end
	local pr = put(orilla, "Box", 2, 0.4, 2, -61, top + 0.2, 28, stone, { name = "PuntoRobots", solid = false, tr = 1 })
	pr.CFrame = CFrame.lookAt(pr.Position, pr.Position + V(-f, 0, 0)) -- mira a la pared que pican
	pr:SetAttribute("Parcela", id)
	local guide = put(orilla, "Box", 4, 0.4, 4, 60, top + 0.2, 0, stone, { name = "PuntoCueva", solid = false, tr = 1 })
	guide:SetAttribute("Punto", "cueva")
	guide:SetAttribute("Parcela", id)
	CS:AddTag(guide, "PuntoGuia")
	-- Lo que se usa y pisaba el pozo se aparta a la orilla: géiseres, altar y cofre.
	local free = { { 0, 60 }, { 26, 60 }, { -22, 60 }, { 60, -26 } }
	for _, d in parcel:GetChildren() do
		if d:GetAttribute("Geyser") then
			local u, v = uv(d.Position)
			if hits({ u0 = u - 2, u1 = u + 2, v0 = v - 2, v1 = v + 2 }) then
				local s = table.remove(free, 1)
				d.CFrame += at(s[1], 0, s[2]) - V(d.Position.X, c0.Y, d.Position.Z)
			end
		elseif d.Name == "AltarEstirpe" then
			local base = d:GetPivot()
			local u, v = uv(base.Position)
			if hits({ u0 = u - 2, u1 = u + 2, v0 = v - 2, v1 = v + 2 }) then d:PivotTo(base + at(0, 0, 60) - V(base.X, c0.Y, base.Z)) end
		end
	end
	-- Sitios de las rocas dentro del pozo, los mismos para todas las capas (x,z del mundo).
	local rocks = parcel:FindFirstChild("Rocks")
	local best = {}
	for apart = 14, 10, -0.5 do
		local spots = {}
		for _ = 1, 2500 do
			if #spots >= 30 then break end
			local u, v = rng:NextNumber(-44, 45), rng:NextNumber(-44, 45)
			local ok = not (u < -23 and v < -23) and not (math.abs(u) > 32 and math.abs(v) > 32) and not (u < -36 and math.abs(v) < 10) and not (math.abs(u) < 25 and v < -40)
			if ok then for _, o in spots do if (o - Vector2.new(u, v)).Magnitude < apart then ok = false break end end end
			if ok then table.insert(spots, Vector2.new(u, v)) end
		end
		if #spots > #best then best = spots end
		if #best >= 30 then break end
	end
	table.sort(best, function(a, b) return if math.abs(a.X - b.X) > 0.01 then a.X > b.X else a.Y < b.Y end)
	local text = {}
	for _, s in best do
		local p = at(s.X, 0, s.Y)
		table.insert(text, string.format("%.1f,%.1f", p.X, p.Z))
	end
	for g = 1, 3 do rocks:SetAttribute("Sitios_" .. g, nil) end
	rocks:SetAttribute("Sitios", table.concat(text, ";"))
	-- Y cuatro en la orilla, delante de la puerta: vuelven solas y son siempre las de arriba («primer clic fácil»).
	text = {}
	for _, s in { { 57, -16 }, { 61, -28 }, { 55, -38 }, { 57, 16 } } do
		local p = at(s[1], 0, s[2])
		table.insert(text, string.format("%.1f,%.1f", p.X, p.Z))
	end
	rocks:SetAttribute("Orilla", table.concat(text, ";"))
	cave:SetAttribute("Suelo1", c0.Y + top)
	cave:SetAttribute("Paso", STEP)
	cave:SetAttribute("Capas", LAYERS)
	for i, rock in rocks:GetChildren() do
		local from, s = rock:GetAttribute("SpawnPos"), best[i]
		if from and s then
			local to = at(s.X, top, s.Y)
			for _, q in every(rock) do q.CFrame += to - from end
			rock:SetAttribute("SpawnPos", to)
		elseif from then
			rock:Destroy()
		end
	end
	-- El montón de los robots, delante de su primera fila.
	local pile = parcel:FindFirstChild("MontonRobots")
	if pile then pile:Destroy() end
	pile = Instance.new("Model")
	pile.Name = "MontonRobots"
	for i = 0, 4 do
		local v = 28 + (i - 2) * 4.6
		for n2, b in { { 0, 0.9, 0, 1.8, 1 }, { 0.5, 0.6, 1.5, 1.2, 2 }, { -0.4, 0.5, -1.4, 1, 3 }, { 0.3, 2.1, 0.2, 0.9, 2 } } do
			put(pile, "Box", b[4], b[4], b[4], -66 - b[1], top + b[2], v + b[3], field.rocks[b[5]].color, { solid = false, yaw = i * 37 + n2 * 25, name = "Mena" })
		end
	end
	pile.Parent = parcel
	local count = 0
	for _, d in cave:GetDescendants() do if d:IsA("BasePart") then count += 1 end end
	say("Cueva %d %s: %d piezas; fuera %d, se quedan %d; terreno %d cortes (%d sin cortar); sitios %d; puestos %d", id, field.name, count, gone, kept, cuts, rest, #best, #stalls)
end
return table.concat(report, "\n")
