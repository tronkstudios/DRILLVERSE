-- Adornos propios de cada robot (campo extra de RobotModels.SPECS).
-- where = "head": el origen es el centro de lo alto de la cabeza.  "body": el origen del robot.
-- tocado = true: lo esconde el gorro de Navidad.  fn(o, k): o = ficha del robot, k = medidas del cuerpo.
local Parts = require(script.Parent.RobotParts)
local B, R, J, at, dark, light = Parts.B, Parts.R, Parts.J, Parts.at, Parts.dark, Parts.light
local C, A, RGB, RAD = CFrame.new, CFrame.Angles, Color3.fromRGB, math.rad
local SCREEN, RUBBER, IRON, STEEL, WHITE, GOLD = Parts.SCREEN, Parts.RUBBER, Parts.IRON, Parts.STEEL, Parts.WHITE, Parts.GOLD
local ORANGE, CYAN, CARBON = Parts.ORANGE, Parts.CYAN, Parts.CARBON

local EXTRA = {}
local function extra(name, where, tocado, fn)
	EXTRA[name] = { where = where, tocado = tocado, fn = fn }
end
local function fizz(part, color, rate, speed, spread)
	Parts.emitter(part, "Aura", {
		Color = ColorSequence.new(color), Size = NumberSequence.new(0.2, 0), Lifetime = NumberRange.new(0.2, 0.4), Rate = rate,
		Speed = NumberRange.new(speed, speed + 2), SpreadAngle = Vector2.new(spread, spread),
	})
end

------------------------------------------------------------------ SOMBREROS Y COSAS EN LA CABEZA
extra("beacon", "head", true, function(o) -- Minibot: casco de obra con faro
	B(2.1, 0.16, 1.75, 0, 0.04, -0.04, ORANGE)
	R(1.6, 0.56, 1.3, 0, 0.34, 0, ORANGE)
	B(0.3, 0.64, 1.36, 0, 0.36, 0, light(ORANGE, 0.35))
	B(0.5, 0.4, 0.22, 0, 0.32, -0.76, CARBON)
	B(0.34, 0.26, 0.1, 0, 0.32, -0.9, RGB(255, 246, 190), "N")
end)
extra("hat", "head", true, function()
	B(2.9, 0.18, 2.7, 0, 0.1, 0, RGB(226, 190, 104))
	B(1.6, 0.34, 1.6, 0, 0.3, 0, RGB(204, 60, 50))
	R(1.5, 0.9, 1.5, 0, 0.75, 0, RGB(214, 176, 92))
	B(0.5, 0.12, 0.12, 0.9, 0.25, -1.3, RGB(255, 220, 120), nil, 0, 30)
end)
extra("sunflower", "head", true, function()
	for i = 0, 7 do
		B(0.62, 1.1, 0.2, math.sin(RAD(i * 45)) * 1.15, -0.65 + math.cos(RAD(i * 45)) * 1.15, 0.3, i % 2 == 0 and RGB(255, 205, 40) or RGB(255, 170, 30), nil, 0, 0, -i * 45)
	end
	B(1.5, 0.16, 0.5, 0, 0.1, 0.1, RGB(110, 70, 40))
end)
extra("cap", "head", true, function(o)
	R(2.8, 0.7, 2.6, 0, 0.3, 0, o.accent)
	R(2, 0.6, 1.9, 0, 0.8, 0, o.accent)
	for _, p in { { -0.8, 0.35, -1.28 }, { 0.6, 0.45, -1.28 }, { 1.36, 0.3, 0.3 }, { -1.36, 0.35, 0.2 } } do
		local side = math.abs(p[1]) > 1.2
		B(side and 0.14 or 0.5, 0.36, side and 0.5 or 0.14, p[1], p[2], p[3], WHITE)
	end
	B(0.6, 0.12, 0.6, 0.3, 1.1, 0.1, WHITE)
end)
extra("bombcap", "head", true, function(o)
	EXTRA.cap.fn(o)
	B(0.16, 0.5, 0.16, -0.3, 1.35, 0, RGB(220, 200, 160), nil, 0, 0, 14)
	fizz(B(0.3, 0.3, 0.3, -0.38, 1.66, 0, RGB(255, 190, 60), "N", 45, 45), RGB(255, 200, 80), 12, 2, 60)
end)
extra("spores", "head", true, function(o)
	for i, p in { { -0.6, 0.5, 0.1 }, { 0, 0.95, 0 }, { 0.55, 0.65, 0.2 } } do
		B(0.14, p[2], 0.14, p[1], p[2] / 2, p[3], WHITE)
		R(0.56, 0.42, 0.56, p[1], p[2] + 0.12, p[3], i == 2 and o.body or o.eye, "N")
	end
end)
extra("leaves", "head", true, function()
	B(0.2, 0.7, 0.2, 0, 0.35, 0, RGB(74, 140, 70))
	for _, s in { -1, 1 } do
		B(1, 0.16, 0.6, s * 0.55, 0.78, 0, RGB(110, 214, 90), nil, 0, 0, s * 22)
		B(0.5, 0.18, 0.36, s * 1.1, 0.95, 0, RGB(150, 236, 110), nil, 0, 0, s * 22)
	end
end)
extra("diver", "head", false, function(_, k) -- escafandra de latón y bombonas
	local brass, w = RGB(214, 160, 60), k.hw * 2
	B(w + 0.3, 0.24, 1.8, 0, 0.1, 0, brass, "M")
	B(1.2, 0.2, 1.2, 0, 0.3, 0, dark(brass, 0.2), "M")
	for _, s in { -1, 1 } do
		B(0.18, 1.2, 0.2, s * (k.hw - 0.1), -0.6, -0.86, brass, "M")
	end
	B(w, 0.18, 0.2, 0, -0.06, -0.87, brass, "M")
	B(w, 0.18, 0.2, 0, -1.14, -0.87, brass, "M")
	at(0, 0, 0, function()
		for _, s in { -1, 1 } do
			R(0.56, 1.3, 0.56, s * 0.38, k.by + 0.1, k.bb + 0.3, RGB(255, 206, 60))
			B(0.24, 0.24, 0.24, s * 0.38, k.by + 0.86, k.bb + 0.3, STEEL, "M")
		end
	end)
end)
extra("prism", "head", true, function(o)
	B(0.8, 1, 0.8, 0, 0.5, 0, o.accent, "N", 0, 45)
	B(0.5, 0.5, 0.5, 0, 1.1, 0, light(o.accent, 0.4), "N", 0, 45)
	B(0.4, 0.7, 0.4, -0.62, 0.3, 0.1, o.eye, "N", 0, 20, 18)
	B(0.4, 0.6, 0.4, 0.6, 0.25, -0.05, o.eye, "N", 0, 10, -20)
end)
extra("geode", "head", true, function(o)
	R(1.7, 0.5, 1.5, 0, 0.12, 0, RGB(96, 88, 112))
	for i, p in { { -0.45, 0.9, 0.1, 14 }, { 0, 1.25, 0, 0 }, { 0.42, 0.85, 0.15, -16 }, { 0.1, 0.7, -0.4, 4 } } do
		B(0.36, p[2], 0.36, p[1], 0.25 + p[2] / 2, p[3], i % 2 == 0 and light(o.accent, 0.3) or o.accent, "N", 0, 30, p[4])
	end
end)
extra("lantern", "head", true, function()
	B(0.9, 0.14, 0.9, 0, 0.08, 0, CARBON)
	local lamp = B(0.62, 0.8, 0.62, 0, 0.55, 0, RGB(255, 206, 96), "N")
	for _, x in { -1, 1 } do
		for _, z in { -1, 1 } do
			B(0.12, 0.84, 0.12, x * 0.38, 0.55, z * 0.38, CARBON)
		end
	end
	B(1.1, 0.18, 1.1, 0, 1.04, 0, CARBON)
	B(0.6, 0.2, 0.6, 0, 1.2, 0, CARBON)
	Parts.glow(lamp, RGB(255, 200, 100), 12, 1.2)
end)
extra("minerHat", "head", true, function(_, k)
	local w = k.hw * 2
	B(w + 0.3, 0.18, w, 0, 0.08, -0.1, RGB(255, 205, 40))
	R(w * 0.82, 0.62, w * 0.78, 0, 0.4, 0, RGB(255, 205, 40))
	B(0.3, 0.7, w * 0.8, 0, 0.42, 0, RGB(255, 232, 130))
	B(0.6, 0.44, 0.24, 0, 0.38, -w * 0.42, CARBON)
	B(0.4, 0.28, 0.1, 0, 0.38, -w * 0.42 - 0.15, RGB(255, 250, 200), "N")
end)
extra("fur", "head", false, function(_, k)
	R(k.hw * 2 + 0.2, 0.5, 1.6, 0, 0.06, 0.04, WHITE)
	for i, p in { { -0.6, 0.45, -12 }, { -0.1, 0.65, 4 }, { 0.5, 0.5, 14 } } do
		B(0.42, p[2], 0.5, p[1], 0.25 + p[2] / 2, -0.1 + i % 2 * 0.2, WHITE, nil, 0, 0, -p[3])
	end
	for _, s in { -1, 1 } do
		B(0.3, 0.7, 1.1, s * (k.hw + 0.1), -0.45, 0.1, WHITE)
	end
end)
extra("anvil", "head", true, function()
	B(1.4, 0.26, 1, 0, 0.12, 0, IRON, "M")
	B(0.8, 0.3, 0.7, 0, 0.36, 0, IRON, "M")
	B(2.1, 0.4, 0.95, 0, 0.68, 0, dark(IRON, 0.25), "M")
	B(0.6, 0.12, 0.6, 0.2, 0.9, 0, RGB(255, 130, 30), "N")
end)
extra("nemes", "head", true, function(_, k) -- tocado de faraón
	local blue = RGB(36, 84, 220)
	R(k.hw * 2 + 0.3, 0.5, 1.7, 0, 0.14, 0.05, GOLD)
	for _, s in { -1, 1 } do
		for i = 0, 3 do
			B(0.42, 0.36, 1.1, s * (k.hw + 0.24 + i * 0.05), -0.2 - i * 0.36, 0.15, i % 2 == 0 and blue or GOLD)
		end
	end
	B(0.26, 0.6, 0.26, 0, 0.5, -0.8, GOLD, "M", -15) -- cobra
	B(0.2, 0.16, 0.12, 0, 0.7, -1, RGB(40, 214, 206), "N")
end)
extra("jackal", "head", true, function(o)
	for _, s in { -1, 1 } do
		B(0.42, 1.3, 0.36, s * 0.65, 0.6, 0.1, o.body, nil, 0, 0, -s * 6)
		B(0.2, 0.9, 0.1, s * 0.65, 0.55, -0.1, GOLD, nil, 0, 0, -s * 6)
	end
	B(2.2, 0.2, 1.7, 0, 0.02, 0, GOLD, "M")
end)
extra("balloon", "head", true, function(o)
	for _, s in { -1, 1 } do
		B(0.08, 0.9, 0.08, s * 0.5, 0.45, 0, WHITE)
	end
	R(2, 1.8, 2, 0, 1.75, 0, o.accent)
	B(0.5, 1.9, 2.06, 0, 1.75, 0, light(o.accent, 0.45))
	B(0.6, 0.24, 0.6, 0, 0.8, 0, dark(o.accent, 0.2))
end)
extra("scrap", "head", true, function(o)
	B(0.8, 0.7, 0.7, 0.5, 0.2, 0.2, RGB(196, 104, 62), "M", 0, 30, 20)
	B(0.5, 0.9, 0.4, -0.45, 0.35, 0, RGB(150, 156, 170), "M", 15, 0, 12)
	B(0.9, 0.14, 0.14, 0, 0.7, 0.1, STEEL, "M", 0, 20, -30)
	B(0.24, 0.24, 0.24, -0.5, 0.9, 0, o.eye, "N")
end)
extra("press", "head", true, function(o)
	for _, s in { -1, 1 } do
		B(0.24, 1.1, 0.24, s * 0.65, 0.5, 0, STEEL, "M")
	end
	B(1.8, 0.4, 1.2, 0, 1.1, 0, o.accent)
	B(1.1, 0.34, 0.9, 0, 0.7, 0, IRON, "M")
	B(1.84, 0.12, 1.24, 0, 1.1, 0, GOLD)
end)
extra("coil", "head", true, function(o)
	for i = 0, 2 do
		B(1 - i * 0.2, 0.18, 1 - i * 0.2, 0, 0.12 + i * 0.3, 0, RGB(224, 136, 72), "M")
		B(0.5, 0.16, 0.5, 0, 0.27 + i * 0.3, 0, CARBON)
	end
	B(0.44, 0.62, 0.44, 0, 1.15, 0, o.eye, "N")
	fizz(B(0.62, 0.44, 0.62, 0, 1.15, 0, o.eye, "N"), o.eye, 8, 3, 180)
end)
extra("magnet", "head", true, function(o)
	for _, s in { -1, 1 } do
		B(0.5, 1, 0.6, s * 0.75, 0.75, 0, RGB(226, 50, 60))
		B(0.52, 0.34, 0.62, s * 0.75, 1.35, 0, WHITE)
	end
	B(2, 0.5, 0.6, 0, 0.26, 0, RGB(226, 50, 60))
	B(0.9, 0.12, 0.12, 0, 1.4, 0, o.eye, "N", 0, 0, 12)
end)
extra("cloud", "head", true, function(o)
	R(2.4, 0.8, 1.7, 0, 0.5, 0, WHITE)
	R(1.3, 0.8, 1.2, 0.35, 1, 0.1, RGB(232, 238, 252))
	B(0.8, 0.6, 0.9, -0.6, 0.85, 0, WHITE)
	B(0.22, 0.5, 0.16, -0.9, -0.05, -0.75, o.accent, "N", 0, 0, 24)
	B(0.22, 0.4, 0.16, -0.98, -0.4, -0.75, o.accent, "N", 0, 0, -10)
end)
extra("horns", "head", true, function(o)
	for _, s in { -1, 1 } do
		B(0.46, 0.7, 0.46, s * 0.8, 0.2, 0, o.accent, nil, 0, 0, -s * 40)
		B(0.32, 0.7, 0.32, s * 1.12, 0.66, 0, light(o.accent, 0.3), nil, 0, 0, -s * 8)
	end
end)
extra("crown", "head", true, function(_, k)
	local w = k.hw * 1.5
	B(w, 0.34, w * 0.9, 0, 0.16, 0, GOLD, "M")
	for i = 0, 4 do
		local h = i == 2 and 0.75 or i % 2 == 0 and 0.5 or 0.42
		B(w * 0.17, h, 0.2, (i - 2) * w * 0.205, 0.3 + h / 2, -w * 0.4, GOLD, "M")
	end
	for _, s in { -1, 1 } do
		B(0.2, 0.5, w * 0.3, s * w * 0.42, 0.5, w * 0.15, GOLD, "M")
	end
	B(0.26, 0.26, 0.12, 0, 0.2, -w * 0.47, RGB(255, 60, 90), "N", 0, 0, 45)
end)
extra("core", "head", true, function(o)
	J("Orbit", 0, 1.1, 0, function()
		B(0.9, 0.9, 0.9, 0, 1.1, 0, o.accent, "N", 45, 45)
		for _, s in { -1, 1 } do
			B(1.6, 0.12, 0.2, 0, 1.1, s * 0.8, light(o.accent, 0.4), "N")
			B(0.2, 0.12, 1.6, s * 0.8, 1.1, 0, light(o.accent, 0.4), "N")
		end
	end)
end)
extra("living", "head", true, function(o) -- broca gigante en la cabeza
	B(1.5, 0.2, 1.5, 0, 0.1, 0, CARBON)
	Parts.bit(C(0, 0.2, 0) * A(RAD(90), 0, 0), 1.9, 1.2, GOLD, o.eye)
end)
extra("tv", "head", true, function() -- Latabot: tapa de lata abierta
	B(1.7, 0.12, 1.3, 0, 0.06, 0, STEEL, "M")
	B(1.5, 0.1, 1.2, 0, 0.55, 0.45, STEEL, "M", 52)
	B(0.4, 0.1, 0.5, 0.2, 0.16, -0.2, IRON, "M")
end)
extra("bolt", "head", true, function() -- Tornillín: cabeza de tornillo
	B(1.4, 0.4, 1.4, 0, 0.2, 0, STEEL, "M")
	B(1.36, 0.38, 1.36, 0, 0.2, 0, STEEL, "M", 0, 45)
	B(1.2, 0.1, 0.24, 0, 0.42, 0, CARBON, nil, 0, 20)
	B(0.24, 0.1, 1.2, 0, 0.42, 0, CARBON, nil, 0, 20)
end)
extra("nut", "head", true, function()
	for i = 0, 2 do
		B(1.4, 0.4 - i * 0.02, 0.9, 0, 0.24, 0, RGB(176, 184, 200), "M", 0, i * 60)
	end
	B(0.6, 0.1, 0.6, 0, 0.46, 0, CARBON, nil, 0, 45)
end)
extra("sparkhair", "head", true, function(o)
	for i = -1, 1 do
		B(0.3, 0.7, 0.3, i * 0.45, 0.3, 0, o.accent, "N", 0, 0, -i * 28 + 14)
		B(0.26, 0.5, 0.26, i * 0.72 - 0.08, 0.75, 0, o.accent, "N", 0, 0, -i * 28 - 22)
	end
end)
extra("weathervane", "head", true, function(o)
	B(0.14, 0.9, 0.14, 0, 0.45, 0, IRON, "M")
	J("Orbit", 0, 0.9, 0, function()
		B(0.14, 0.14, 2, 0, 0.9, 0, o.accent)
		B(0.14, 0.6, 0.6, 0, 1, 0.85, o.accent)
		B(0.14, 0.44, 0.44, 0, 0.9, -1, GOLD, "M", 45)
	end)
end)
extra("snowball", "head", true, function()
	R(1.3, 0.4, 1.2, 0, 0.14, 0, WHITE)
	for i = 0, 2 do
		B(1.2, 0.14, 0.14, 0, 0.75, 0, CYAN, "N", 0, 0, i * 60)
	end
end)
extra("obelisk", "head", true, function(o)
	B(1.2, 0.9, 1.2, 0, 0.45, 0, o.body)
	B(0.9, 0.7, 0.9, 0, 1.2, 0, light(o.body, 0.15))
	B(0.5, 0.5, 0.5, 0, 1.75, 0, GOLD, "M", 0, 45)
	B(0.5, 0.14, 0.1, 0, 0.55, -0.63, o.eye, "N")
	B(0.14, 0.4, 0.1, 0, 0.4, -0.63, o.eye, "N")
end)

------------------------------------------------------------------ COSAS EN EL CUERPO
extra("tentacles", "body", false, function(o)
	for i = 0, 5 do
		local a = i * math.pi / 3 + 0.5
		local x, z = math.cos(a), math.sin(a)
		B(0.4, 0.7, 0.4, x * 0.75, -1, z * 0.7, o.accent)
		B(0.32, 0.6, 0.32, x * 0.95, -1.5, z * 0.9, light(o.accent, 0.2))
		B(0.34, 0.24, 0.34, x * 1.12, -1.8, z * 1.05, WHITE)
	end
end)
extra("dynamite", "body", false, function(_, k)
	for i = -1, 1 do
		B(0.4, 1.1, 0.4, i * 0.44, k.by + 0.15, k.bb + 0.24, RGB(226, 56, 44))
		B(0.1, 0.3, 0.1, i * 0.44, k.by + 0.8, k.bb + 0.24, RGB(230, 210, 170))
	end
	B(1.46, 0.2, 0.5, 0, k.by + 0.15, k.bb + 0.24, CARBON)
	fizz(B(0.24, 0.24, 0.24, 0, k.by + 1.02, k.bb + 0.24, RGB(255, 200, 80), "N", 45, 45), RGB(255, 190, 70), 10, 2, 50)
end)
extra("cart", "body", false, function(_, k) -- vagoneta enganchada detrás
	local z = k.bb + 0.85
	R(1.9, 0.95, 1.4, 0, 0.1, z, RGB(128, 88, 58))
	B(2.04, 0.18, 1.5, 0, 0.5, z, IRON, "M")
	for i, color in { RGB(255, 190, 30), RGB(80, 220, 255), RGB(230, 50, 80), RGB(255, 214, 90) } do
		B(0.56, 0.56, 0.56, -0.6 + (i - 1) * 0.4, 0.72 + i % 2 * 0.12, z + (i % 2 - 0.5) * 0.5, color, nil, 20 * i, 35 * i)
	end
	B(0.3, 0.2, 0.4, 0, -0.1, k.bb + 0.1, IRON, "M")
	for _, s in { -1, 1 } do
		B(0.2, 0.5, 0.5, s * 0.95, -0.5, z, RUBBER)
	end
end)
extra("belly", "body", false, function(_, k) -- pingüino: pechera, pico y bufanda
	R(1.3, 1.16, 0.24, 0, k.by - 0.05, k.bf - 0.1, WHITE)
	B(0.5, 0.24, 0.5, 0, k.top - 1, -1.1, RGB(255, 170, 40))
	B(2, 0.24, 1.6, 0, k.by + 0.72, 0, RGB(230, 60, 60))
	B(0.34, 0.8, 0.16, 0.45, k.by + 0.3, k.bf - 0.3, RGB(230, 60, 60))
end)
extra("walrus", "body", false, function(o, k)
	for _, s in { -1, 1 } do
		B(0.22, 0.9, 0.24, s * 0.34, k.top - 1.45, -1, WHITE)
		R(0.6, 0.36, 0.34, s * 0.32, k.top - 1, -0.98, light(o.body, 0.35))
	end
end)
extra("plow", "body", false, function(_, k)
	local z = k.bf - 0.5
	B(2.9, 1, 0.22, 0, -0.75, z, RGB(255, 200, 40), nil, -14)
	B(2.9, 0.24, 0.34, 0, -1.16, z - 0.18, STEEL, "M")
	for i = -1, 1 do
		B(0.4, 0.96, 0.1, i, -0.74, z - 0.13, CARBON, nil, -14, 0, 18)
	end
	for _, s in { -1, 1 } do
		B(0.24, 0.24, 0.9, s * 0.6, -0.72, z + 0.45, IRON, "M")
	end
end)
extra("blades", "body", false, function(_, k) -- molinete de segadora
	local z = k.bf - 0.75
	J("Wheel", 0, -0.7, z, function()
		B(2.8, 0.24, 0.24, 0, -0.7, z, STEEL, "M")
		for i = 0, 2 do
			B(2.6, 1.1, 0.14, 0, -0.7, z, i % 2 == 0 and RGB(255, 210, 60) or RGB(230, 70, 50), nil, i * 60)
		end
	end):SetAttribute("Radius", 0.55)
	for _, s in { -1, 1 } do
		B(0.2, 0.3, 1, s * 1.45, -0.6, z + 0.5, CARBON)
	end
end)
extra("squirrel", "body", false, function(o, k) -- orejas y cola enroscada
	for _, s in { -1, 1 } do
		B(0.4, 0.6, 0.24, s * 0.65, k.top + 0.2, 0, o.body, nil, 0, 0, -s * 10)
		B(0.2, 0.34, 0.12, s * 0.65, k.top + 0.2, -0.14, o.accent)
	end
	R(0.8, 0.8, 0.8, 0, -0.35, k.bb + 0.4, o.body)
	R(0.9, 1.2, 0.8, 0, 0.45, k.bb + 0.85, o.body)
	R(1, 0.8, 0.9, 0, 1.25, k.bb + 0.6, o.accent)
end)
extra("flames", "body", false, function(_, k)
	local top, z = k.shell or k.top, k.shellZ or 0
	for i = 0, 2 do
		local h = 0.9 - i * 0.18
		B(0.5, h, 0.44, 0, top + h / 2 - 0.1, z - 0.4 + i * 0.5, RGB(255, 110 + i * 30, 30), "N", 18)
		B(0.28, h * 0.6, 0.48, 0, top + h * 0.3, z - 0.4 + i * 0.5, RGB(255, 220, 90), "N", 18)
	end
end)
extra("salamander", "body", false, function(o, k)
	EXTRA.flames.fn(o, k)
	for i = 0, 2 do
		local w = 0.8 - i * 0.2
		B(w, w * 0.7, 0.7, 0, 0.1 + i * 0.12, k.bb + 0.3 + i * 0.6, i == 2 and o.accent or o.body, i == 2 and "N" or nil, -8)
	end
end)
extra("gauge", "body", false, function(_, k)
	B(0.96, 0.7, 0.14, 0, k.by + 0.1, k.bf - 0.14, WHITE)
	B(0.7, 0.96, 0.12, 0, k.by + 0.1, k.bf - 0.14, WHITE)
	B(0.1, 0.46, 0.08, 0.1, k.by + 0.2, k.bf - 0.24, RGB(225, 40, 40), nil, 0, 0, -32)
	for _, s in { -1, 1 } do
		B(0.36, 1.2, 0.36, s * 0.45, k.by + 0.7, k.bb + 0.25, RGB(196, 120, 70), "M")
		B(0.48, 0.2, 0.48, s * 0.45, k.by + 1.35, k.bb + 0.25, CARBON)
	end
end)
extra("scarab", "body", false, function(o, k)
	local y, z = k.shell or k.top, k.shellZ or 0
	for _, s in { -1, 1 } do
		B(0.95, 0.2, 1.7, s * 0.52, y - 0.02, z + 0.05, GOLD, "M", 0, s * 4, -s * 8)
		B(0.2, 0.2, 0.8, s * 0.35, 0.95, -1.7, GOLD, "M", -35, s * 14)
	end
	B(0.6, 0.3, 0.6, 0, y + 0.1, z - 0.6, o.eye, "N", 0, 45)
end)
extra("snail", "body", false, function(o, k)
	local y, z = k.shell or k.top, (k.shellZ or 0) + 0.1
	for i, w in { 1.9, 1.4, 0.8 } do
		B(0.8 + i * 0.22, w, w, 0, y + 0.65, z, i % 2 == 1 and o.accent or light(o.accent, 0.35), nil, i * 22)
	end
	for _, s in { -1, 1 } do
		B(0.14, 0.6, 0.14, s * 0.4, 1.05, -1.25, o.body)
		B(0.3, 0.3, 0.3, s * 0.4, 1.4, -1.25, o.eye, "N")
	end
end)
extra("stalks", "body", false, function(o) -- ojos de cangrejo y púas
	for _, s in { -1, 1 } do
		B(0.18, 0.55, 0.18, s * 0.5, 1.05, -1.15, o.body)
		R(0.5, 0.5, 0.5, s * 0.5, 1.45, -1.15, WHITE)
		B(0.22, 0.26, 0.1, s * 0.5, 1.45, -1.43, SCREEN)
		B(0.34, 0.4, 0.34, s * 0.95, 0.95, 0.5, o.accent, nil, 0, 0, -s * 20)
	end
end)
extra("shellfish", "body", false, function(o, k)
	local z = k.shellZ or 0
	R(2.7, 0.4, 2.3, 0, 0.55, z, WHITE)
	for i = -2, 2 do
		B(0.46, 0.3, 2.1, i * 0.5, 1.22 - math.abs(i) * 0.14, z + 0.1, i % 2 == 0 and o.accent or light(o.accent, 0.4), nil, -10, 0, -i * 7)
	end
	R(0.6, 0.6, 0.6, 0, 1.6, z - 0.4, WHITE)
end)
extra("icecube", "body", false, function(_, k)
	B(1.5, 1.1, 1.4, 0, (k.shell or k.top) + 0.5, k.shellZ or 0, RGB(190, 240, 255), "G")
	B(0.6, 0.6, 0.6, 0, (k.shell or k.top) + 0.45, k.shellZ or 0, ORANGE, "N", 30, 30)
end)
extra("rocks", "body", false, function(o, k)
	local y, z = k.shell or k.top, k.shellZ or 0
	for i, p in { { -0.5, 0.3, 0.2, 0.9 }, { 0.45, 0.2, -0.2, 0.7 }, { 0.2, 0.15, 0.7, 0.6 } } do
		B(p[4], p[4], p[4], p[1], y + p[2], z + p[3], i % 2 == 0 and o.accent or light(o.body, 0.15), nil, i * 20, i * 35, i * 12)
	end
	B(0.3, 0.5, 0.3, 0, y + 0.5, z, ORANGE, "N", 0, 20, 10)
end)
extra("wraps", "body", false, function(_, k) -- vendas
	local cloth = RGB(240, 230, 202)
	for i = 0, 3 do
		B(k.bx * 2 + 0.16, 0.22, k.bb - k.bf + 0.14, 0, k.by - 0.5 + i * 0.34, 0, cloth, nil, 0, 0, i % 2 == 0 and 7 or -7)
	end
	B(k.hw * 2 + 0.16, 0.26, 1.7, 0, k.top - 0.12, k.hz, cloth, nil, 0, 0, 6)
	B(0.3, 1, 0.1, k.bx, k.by - 0.5, k.bb + 0.16, cloth, nil, 0, 0, 14)
end)
extra("comet", "body", false, function(o, k)
	for i = 0, 3 do
		local w = 1.1 - i * 0.24
		B(w, w, 0.7, 0, 0.1 + i * 0.16, k.bb + 0.5 + i * 0.6, i % 2 == 0 and o.eye or o.body, "N", 0, 0, 45)
	end
end)
local function wings(o)
	for _, s in { -1, 1 } do
		B(1.5, 0.1, 0.8, s * 1.2, 0.75, 0.55, light(o.accent, 0.4), "G", 0, s * -18, s * 24)
		B(1, 0.1, 0.6, s * 1.05, 0.35, 0.95, light(o.accent, 0.4), "G", 0, s * -35, s * 10)
	end
end
extra("hummingbird", "body", false, function(o, k)
	wings(o)
	B(0.24, 0.24, 1.3, 0, -0.2, k.bf - 0.6, CARBON)
	for i = -1, 1 do
		B(0.36, 0.12, 1.1, i * 0.32, 0.05, k.bb + 0.7, i == 0 and o.eye or o.accent, nil, 12, i * 16)
	end
end)
extra("bee", "body", false, function(o) -- rayas, aguijón y antenas
	wings(o)
	for i = 0, 1 do
		B(1.92, 1.46, 0.26, 0, 0.06, i * 0.5, o.stripe or CARBON, o.stripe and "N" or nil)
	end
	B(0.34, 0.34, 0.6, 0, -0.3, 1.1, CARBON)
	for _, s in { -1, 1 } do
		B(0.12, 0.6, 0.12, s * 0.4, 1, -0.5, CARBON, nil, -18, 0, -s * 16)
		B(0.26, 0.26, 0.26, s * 0.48, 1.32, -0.6, o.stripe or GOLD, "N")
	end
end)
extra("whale", "body", false, function(o)
	R(2.6, 1.7, 2.6, 0, 0.1, 1.5, o.body)
	B(2.2, 0.4, 2.5, 0, -0.75, 1.4, WHITE)
	R(1.4, 1, 1.2, 0, 0.3, 3.2, o.body)
	for _, s in { -1, 1 } do
		B(1.2, 0.2, 0.8, s * 0.65, 0.65, 4, o.accent, nil, 0, -s * 24, s * 14)
		B(1.2, 0.18, 0.7, s * 1.75, -0.35, 1.4, o.accent, nil, 0, -s * 20, -s * 20)
	end
	B(0.3, 0.8, 0.3, 0, 1.25, 1.4, RGB(150, 220, 255), "N")
	B(1, 0.2, 0.4, 0, 1.7, 1.4, RGB(190, 236, 255), "N")
end)
extra("zeppelin", "body", false, function(o)
	R(2.1, 1.7, 3.6, 0, 1.9, 0.4, o.body)
	B(2.16, 0.4, 3.2, 0, 1.9, 0.4, o.accent)
	for _, s in { -1, 1 } do
		B(0.14, 0.6, 0.14, s * 0.6, 0.95, 0, IRON, "M")
		B(1, 0.14, 0.8, s * 1.1, 1.9, 2, o.accent)
	end
	B(0.14, 1.6, 0.8, 0, 2.2, 2.1, o.accent)
end)
extra("leviathan", "body", false, function(o, k)
	for i = 0, 4 do
		local w, y, z = 1.6 - i * 0.26, math.sin(i * 1.1) * 0.4, k.bb + 0.5 + i * 0.85
		R(w, w, 1, 0, y, z, i % 2 == 0 and light(o.body, 0.15) or o.body)
		B(0.14, 0.7 - i * 0.08, 0.6, 0, y + w / 2 + 0.2, z, GOLD, "M", -20)
	end
	for _, s in { -1, 1 } do
		B(2.2, 0.14, 1.2, s * 1.8, 0.2, 0.5, o.eye, "G", 0, -s * 18, s * 20)
		B(0.24, 1, 0.24, s * 0.6, 1.1, -0.2, GOLD, "M", 25, 0, -s * 22)
	end
end)
extra("recycle", "body", false, function(o, k)
	local y, z = k.by + 0.45, k.bb + 0.5
	R(1.6, 1.3, 1, 0, y, z, o.body)
	B(1.8, 0.24, 1.2, 0, y + 0.75, z, dark(o.body, 0.35), nil, 12)
	for i = 0, 2 do
		B(0.5, 0.16, 0.1, math.sin(RAD(i * 120)) * 0.3, y + math.cos(RAD(i * 120)) * 0.3, z + 0.54, o.eye, "N", 0, 0, -i * 120)
	end
	B(0.4, 0.4, 0.4, 0.4, y + 1, z, STEEL, "M", 20, 30)
end)
extra("golem", "body", false, function(_, k)
	local moss = RGB(110, 180, 80)
	for _, s in { -1, 1 } do
		B(0.95, 0.9, 0.95, s * 1.5, k.sy + 0.25, 0.4, RGB(128, 122, 114), nil, 14 * s, 25, 10)
		B(1, 0.16, 1, s * 1.5, k.sy + 0.75, 0.4, moss, nil, 14 * s, 25, 10)
	end
	B(1.4, 0.2, 1.2, 0, k.top + 0.04, k.hz, moss)
	B(0.5, 0.7, 0.4, 0.3, k.top + 0.3, 0, RGB(80, 255, 140), "N", 0, 20, -14)
	for i = 0, 2 do
		B(0.12, 0.7, 0.1, -1 + i, -0.35 + i % 2 * 0.9, k.bf - 0.06, RGB(80, 255, 140), "N", 0, 0, i * 50 - 40)
	end
end)
extra("dragon", "body", false, function(o, k)
	for _, s in { -1, 1 } do
		B(2.2, 0.22, 0.4, s * 2.3, 1.9, 1.2, dark(o.body, 0.3), nil, 0, 0, s * 35)
		for i = 0, 2 do
			B(0.8, 0.12, 1.5 - i * 0.3, s * (1.75 + i * 0.6), 1.35 + i * 0.42, 1.7 - i * 0.1, i % 2 == 0 and o.accent or light(o.accent, 0.2), nil, 0, 0, s * 35)
		end
		B(0.32, 0.9, 0.32, s * 0.6, k.top + 0.3, 0.1, RGB(255, 236, 200), nil, 30, 0, -s * 14)
	end
	R(1.2, 0.6, 0.7, 0, 1.5, -1.35, o.body) -- hocico
	for _, s in { -1, 1 } do
		B(0.18, 0.14, 0.1, s * 0.28, 1.64, -1.72, o.accent, "N")
		B(0.14, 0.24, 0.14, s * 0.4, 1.16, -1.6, WHITE)
	end
	for i = 0, 3 do
		local w = 0.95 - i * 0.17
		B(w, w, 0.85, 0, -0.5 - i * 0.22, 1.25 + i * 0.7, dark(o.body, 0.06 * i))
		B(0.18, 0.4, 0.34, 0, -0.5 - i * 0.22 + w / 2 + 0.12, 1.25 + i * 0.7, o.accent, "N", -20)
	end
end)
extra("titan", "body", false, function(o, k)
	for _, s in { -1, 1 } do
		B(0.24, 1.4, 0.24, s * 2.1, k.sy + 0.6, 0, STEEL, "M")
		B(0.5, 0.5, 0.5, s * 2.1, k.sy + 1.45, 0, o.accent, "N", 45, 45)
	end
	B(0.2, 0.56, 0.12, 0.12, 0.38, k.bf - 0.18, o.accent, "N", 0, 0, -28) -- rayo en el pecho
	B(0.5, 0.16, 0.12, 0, 0.18, k.bf - 0.18, o.accent, "N")
	B(0.2, 0.56, 0.12, -0.12, -0.02, k.bf - 0.18, o.accent, "N", 0, 0, -28)
	B(1.9, 0.2, 1.6, 0, k.top + 0.06, k.hz, dark(o.body, 0.3))
end)
extra("colossus", "body", false, function(o, k)
	for _, s in { -1, 1 } do
		for i = 0, 2 do
			B(0.9 - i * 0.16, 0.2, 0.9 - i * 0.16, s * 2.1, k.sy + 0.2 + i * 0.34, 0, RGB(224, 136, 72), "M")
		end
		B(0.4, 1, 0.4, s * 2.1, k.sy + 0.5, 0, CARBON)
		R(0.8, 0.8, 0.8, s * 2.1, k.sy + 1.5, 0, o.accent, "N")
	end
	B(3.4, 0.12, 0.12, 0, k.sy + 1.5, 0, o.eye, "N")
end)
extra("heart", "body", false, function(o, k) -- corazón de neón en el pecho
	local z = k.bf - 0.2
	B(0.44, 0.44, 0.22, 0, 0.1, z, o.accent, "N", 0, 0, 45)
	for _, s in { -1, 1 } do
		B(0.44, 0.5, 0.22, s * 0.18, 0.3, z - 0.01, o.accent, "N", 0, 0, s * 45)
		B(0.5, 1, 0.5, s * 1.3, k.sy + 0.5, 0.4, o.accent, "N", 0, 20, -s * 18)
		B(0.4, 0.7, 0.4, s * 0.8, k.sy + 0.5, 0.7, o.eye, "N", 0, 10, -s * 8)
	end
	B(1.9, 0.3, 1.6, 0, k.top + 0.1, k.hz, RGB(110, 80, 70))
end)
extra("sprout", "body", false, function(o, k) -- Semilla Primigenia
	B(0.22, 0.7, 0.22, 0, k.top + 0.3, 0, RGB(74, 150, 70))
	for i = 0, 3 do
		B(1.2, 0.14, 0.6, math.cos(RAD(i * 90)) * 0.62, k.top + 0.78, math.sin(RAD(i * 90)) * 0.62, i % 2 == 0 and RGB(120, 236, 110) or RGB(180, 255, 130), nil, 0, -i * 90, 18)
	end
	B(0.5, 0.5, 0.5, 0, k.top + 1.05, 0, o.accent, "N", 45, 45)
end)
extra("star", "body", false, function()
	for i = 0, 4 do
		local a = RAD(i * 72)
		B(0.7, 0.7, 0.4, math.sin(a) * 1.05, 0.06 + math.cos(a) * 1.05, 0.25, i % 2 == 0 and GOLD or light(GOLD, 0.3), "N", 0, 0, -i * 72 + 45)
	end
end)
extra("excavator", "body", false, function(o) -- brazo con cazo, recogido a un lado
	B(0.36, 1.6, 0.36, -0.95, 1, 1.2, o.body, nil, 28)
	B(0.3, 0.3, 1.3, -0.95, 1.85, 1.1, dark(o.body, 0.15), nil, -20)
	R(0.8, 0.6, 0.7, -0.95, 1.7, 0.3, IRON, "M")
end)
extra("tractor", "body", false, function(o) -- Tractorón: segundo escape, faros y enganche
	B(0.22, 1.3, 0.22, -0.48, 1.25, -0.35, IRON, "M")
	B(0.34, 0.16, 0.34, -0.48, 1.95, -0.35, CARBON)
	for _, s in { -1, 1 } do
		B(0.36, 0.3, 0.16, s * 0.6, 1.9, 0.05, RGB(255, 246, 190), "N")
	end
	B(1.6, 0.16, 0.3, 0, 1.82, 0.1, CARBON)
	B(1.7, 0.5, 0.3, 0, -0.1, 1.6, IRON, "M")
	B(0.3, 0.3, 0.6, 0, -0.1, 1.9, o.accent)
end)
extra("water", "body", false, function(o, k) -- regadera: pitorro y hojas
	B(0.3, 0.3, 1, -0.6, k.by + 0.5, k.bb + 0.5, STEEL, "M", -35)
	B(0.7, 0.7, 0.2, -0.6, k.by + 0.85, k.bb + 1, o.accent, "M", -35)
	at(0, k.top, k.hz, function()
		EXTRA.leaves.fn(o, k)
	end)
end)
extra("cyclone", "body", false, function(o) -- remolino
	J("Orbit", 0, -1.1, 0, function()
		for i = 0, 2 do
			local w = 2 - i * 0.5
			B(w, 0.18, w, 0, -0.95 - i * 0.4, 0, i % 2 == 0 and o.accent or WHITE, "G", 0, i * 25)
		end
	end)
end)

return EXTRA
