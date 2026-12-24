-- Cuerpos de los robots, su cara y su herramienta. Lo usa RobotModels.
-- Cada cuerpo devuelve sus medidas (k), que usan los adornos y la rareza:
--   top, hz, hw   parte alta, centro en Z y media anchura de la cabeza
--   bx, by, bf, bb   media anchura, centro en Y, cara delantera y trasera del cuerpo
--   sx, sy        hombro · hat = ancho del gorro · reach = punta de la broca
--   pivot, neck   altura de las articulaciones Body y Head · headIn = "Body" si el gorro va en la cabina
--   body, head, armR, armL   construyen cada parte
local Parts = require(script.Parent.RobotParts)
local B, R, J, dark, light = Parts.B, Parts.R, Parts.J, Parts.dark, Parts.light
local C, A, RGB, RAD = CFrame.new, CFrame.Angles, Color3.fromRGB, math.rad
local SCREEN, RUBBER, IRON, STEEL, WHITE, GOLD, CARBON = Parts.SCREEN, Parts.RUBBER, Parts.IRON, Parts.STEEL, Parts.WHITE, Parts.GOLD, Parts.CARBON

------------------------------------------------------------------ CARAS
-- Pantalla oscura con ojos de neón en el plano z. Los ojos contentos (^ ^) van ocultos.
local function face(o, y, z, w, h)
	local style = o.face or "dots"
	Parts.piece(C(0,y,z),w+.08,h+.07,.175,dark(o.body,.34),nil,"Visor")
	Parts.piece(C(0,y,z-.047),w,h,.152,SCREEN,nil,"Visor")
	local front, gap = z - 0.144, w * 0.25
	local ew, eh = w * 0.2, h * 0.5
	if style == "visor" then
		B(w * 0.82, h * 0.3, 0.08, 0, y + h * 0.06, front, dark(o.eye, 0.45), nil, 0, 0, 0, "Eye")
		for _, s in { -1, 1 } do
			B(w * 0.24, h * 0.3, 0.1, s * gap * 0.95, y + h * 0.06, front - 0.03, o.eye, "N", 0, 0, 0, "Eye")
		end
	elseif style == "cyclops" then
		local d = h * 0.7
		B(d, d * 0.64, 0.08, 0, y, front, o.eye, "N", 0, 0, 0, "Eye")
		B(d * 0.64, d, 0.08, 0, y, front - 0.01, o.eye, "N", 0, 0, 0, "Eye")
		B(d * 0.34, d * 0.34, 0.08, 0, y, front - 0.06, SCREEN, nil, 0, 0, 0, "Eye")
		B(d * 0.16, d * 0.16, 0.06, d * 0.2, y + d * 0.2, front - 0.07, WHITE, "N", 0, 0, 0, "Eye")
	else
		local lift = (style == "sleepy" or style == "angry") and -h * 0.05 or h * 0.06
		for _, s in { -1, 1 } do
			local tall = style == "sleepy" and eh * 0.5 or eh
			B(ew, tall * 0.74, 0.08, s * gap, y + lift, front, o.eye, "N", 0, 0, 0, "Eye")
			B(ew * 0.68, tall, 0.08, s * gap, y + lift, front - 0.01, o.eye, "N", 0, 0, 0, "Eye")
			if style ~= "sleepy" then
				B(ew * 0.3, ew * 0.3, 0.05, s * gap + ew * 0.16, y + lift + eh * 0.2, front - 0.05, WHITE, "N", 0, 0, 0, "Eye")
			end
			if style == "angry" then
				B(ew * 1.8, h * 0.16, 0.2, s * gap, y + h * 0.36, front - 0.03, o.brow or dark(o.body, 0.35), nil, 0, 0, s * 16)
			elseif style == "sleepy" then
				B(ew * 1.5, h * 0.12, 0.16, s * gap, y + lift + tall * 0.6, front - 0.02, o.brow or dark(o.body, 0.35))
			end
		end
		if style == "dots" and o.mouth ~= false then
			Parts.piece(C(0,y-h*.224,front)*A(0,0,math.pi),w*.19,h*.176,.081,o.eye,"N","Sonrisa")
			for _,s in {-1,1} do
				Parts.piece(C(s*w*.368,y-.192*h,front)*A(0,0,RAD(-26)),w*.042,h*.119,.06,light(o.accent,.35),"N","Visor")
			end
		end
	end
	for _,s in {-1,1} do
		local eye=Parts.piece(C(s*gap,y+h*.09,front),w*.25,h*.386,.076,o.eye,"N","Sonrisa")
		eye.Name="EyeHappy"
		eye.Transparency=1
	end
end

------------------------------------------------------------------ HERRAMIENTA
-- El puño sujeta un taladro de batería. El eje está encima del índice.
-- La longitud se calcula desde la distancia de trabajo que ya usa el servidor.
local function tool(o, cf, s, reach)
	local tier, color = o.tier, o.accent
	local steel = tier >= 6 and light(o.eye, 0.25) or tier == 5 and GOLD or tier == 4 and STEEL:Lerp(o.accent, 0.35) or STEEL
	local hand = if cf.X < 0 then -1 else 1
	local glow = if tier >= 4 then o.eye else Parts.CYAN
	local function part(name, sx, sy, sz, x, y, z, c, mat, rotation, round)
		local p = Parts.piece(cf * C(x * s, y * s, z * s) * (rotation or CFrame.identity), sx * s, sy * s, sz * s, c, mat, if round then "Cilindro" else "Bisel")
		p.Name = name
		return p
	end
	local function drum(name, diameter, length, z, c, mat)
		local p = part(name, length, diameter, diameter, 0, 0.48, z, c, mat, A(0, RAD(90), 0),true)
	end
	-- Mango, batería extraíble y dos dedos que rodean el gatillo.
	part("Empuñadura", 0.3, 0.8, 0.31, 0, -0.02, 0.04, RUBBER, nil, A(RAD(-8),0,0))
	part("Bateria", 0.56, 0.2, 0.58, 0, -0.4, 0.05, color)
	part("Zapata", 0.52, 0.09, 0.54, 0, -0.54, 0.06, CARBON)
	part("Guante", 0.615, 0.57, 0.46, 0, -0.015, 0.198, dark(o.body, 0.1))
	part("Pulgar", 0.21, 0.392, 0.426, -hand*0.265, 0, -0.03, IRON, "M", A(RAD(22),0,0))
	for i = 0, 2 do
		part(if i == 0 then "Indice" else "Pinza", 0.478, 0.155, 0.35, hand * 0.088, 0.129 - i * 0.17, -0.17, IRON:Lerp(steel,.23), "M", A(0,0,RAD(-9*hand)))
	end
	-- Cuerpo, tapa de motor, aro eléctrico y mandril.
	part("TaladroMano", 0.72, 0.55, 0.74, 0, 0.48, 0.096, color)
	drum("Motor", 0.64, 0.79, 0.126, color)
	drum("Escape", 0.53, 0.14, 0.56, CARBON, "M")
	drum("Mandril", 0.63, 0.26, -0.328, CARBON, "M")
	drum("Aro", 0.657, 0.086, -0.34, glow, "N")
	for i = 0, 1 do
		part("Rejilla", 0.729, 0.24, 0.075, 0, 0.48, 0.162+i*0.14, CARBON, nil, A(RAD(-18),0,0))
	end
	if o.tool == "hammer" then
		part("Martillo", 0.91, 0.18, 0.36, 0, 0.81, -0.05, IRON, "M")
	elseif o.tool == "laser" then
		part("Mira", 0.14, 0.14, 0.55, 0, 0.81, -0.1, glow, "N")
	elseif o.tool == "scoop" then
		part("Pala", 0.84, 0.1, 0.65, 0, 0.13, -0.49, IRON, "M")
	elseif o.tool == "claw" then
		for _, side in {-1,1} do
			part("Garra", 0.11, 0.26, 0.67, side*0.43, 0.48, -0.3, dark(color,0.2))
		end
	end
	local axis = cf * C(0, 0.48 * s, -0.43 * s)
	local distance = reach - math.abs(axis.Position:Dot(axis.LookVector))
	local joint = Parts.bit(axis, distance / (1 + 0.65 / 7), 0.69 * s, steel, glow, if tier >= 6 then "N" else "M")
	joint:SetAttribute("Longitud", distance)
end

local KINDS = {tool=tool}

-- Pequeño con orugas y cabezón.
function KINDS.tracked(o)
	for _, s in { -1, 1 } do
		B(0.56, 0.48, 2.15, s * 0.86, -0.74, 0, RUBBER)
		B(0.52, 0.76, 1.6, s * 0.86, -0.72, 0, RUBBER)
		B(0.64, 0.28, 1.35, s * 0.86, -0.72, 0, IRON, "M")
		for _, z in { -0.5, 0, 0.5 } do
			B(0.7, 0.17, 0.17, s * 0.86, -0.72, z, o.accent)
		end
	end
	B(1.3, 0.32, 1.5, 0, -0.55, 0, CARBON)
	return {
		pivot = -0.45, top = 1.78, hz = 0, hw = 0.98, bx = 0.75, by = -0.02, bf = -0.69, bb = 0.69, sx = 1, sy = 0.34, hat = 1.5, reach = 2.45,
		neck = 0.45,
		body = function()
			R(1.5, 0.84, 1.38, 0, -0.02, 0, o.body)
			B(0.82, 0.4, 0.1, 0, 0, -0.72, o.accent)
		end,
		head = function()
			B(0.6, 0.24, 0.6, 0, 0.47, 0, IRON, "M")
			R(1.96, 1.24, 1.55, 0, 1.16, 0, o.top)
			face(o, 1.14, -0.8, 1.5, 0.86)
			for _, s in { -1, 1 } do
				B(0.2, 0.52, 0.52, s * 1.03, 1.14, 0, o.accent)
			end
		end,
		armR = function(reach)
			B(0.42, 0.52, 0.52, 0.98, 0.05, 0, dark(o.body, 0.2))
			B(0.28, 0.28, 0.75, 1.08, -0.02, -0.5, STEEL, "M")
			tool(o, C(1.08, -0.02, -1), 0.9, reach)
		end,
		armL = function()
			B(0.42, 0.52, 0.52, -0.98, 0.05, 0, dark(o.body, 0.2))
			B(0.28, 0.28, 0.6, -1.08, -0.02, -0.45, STEEL, "M")
			B(0.5, 0.46, 0.26, -1.08, -0.02, -0.8, o.accent)
			for _, t in { -1, 1 } do
				B(0.13, 0.36, 0.36, -1.08 + t * 0.19, -0.02, -1.05, IRON, "M")
			end
		end,
	}
end

-- Dos patas, brazos con pistón.
function KINDS.walker(o)
	for _, s in { -1, 1 } do
		J(s < 0 and "LegL" or "LegR", s * 0.5, -0.75, 0, function()
			B(0.36, 0.6, 0.36, s * 0.5, -1, 0, STEEL, "M")
			B(0.66, 0.5, 0.66, s * 0.5, -1.42, 0, dark(o.body, 0.3))
			B(0.8, 0.42, 1.12, s * 0.5, -1.93, -0.14, o.accent)
			B(0.62, 0.2, 0.6, s * 0.5, -1.66, 0.02, dark(o.accent, 0.3))
		end)
	end
	return {
		pivot = -0.7, top = 2.2, hz = 0, hw = 1, bx = 0.88, by = 0.05, bf = -0.66, bb = 0.66, sx = 1.18, sy = 0.72, hat = 1.55, reach = 2.6,
		neck = 0.85,
		body = function()
			B(1.3, 0.4, 1, 0, -0.75, 0, CARBON)
			R(1.76, 1.36, 1.32, 0, 0.05, 0, o.body)
			B(1.06, 0.6, 0.12, 0, 0.08, -0.69, light(o.body, 0.28))
			B(0.5, 0.18, 0.1, 0, 0.18, -0.78, o.accent)
			B(0.5, 0.1, 0.1, 0, -0.06, -0.78, o.accent)
		end,
		head = function()
			B(0.62, 0.24, 0.62, 0, 0.82, 0, IRON, "M")
			R(2, 1.3, 1.6, 0, 1.54, 0, o.top)
			face(o, 1.52, -0.82, 1.56, 0.9)
			for _, s in { -1, 1 } do
				B(0.2, 0.56, 0.56, s * 1.05, 1.52, 0, o.accent)
			end
		end,
		armR = function(reach)
			R(0.6, 0.6, 0.66, 1.2, 0.42, 0, o.accent)
			B(0.32, 0.6, 0.32, 1.24, -0.05, 0, STEEL, "M")
			B(0.52, 0.52, 0.86, 1.24, -0.32, -0.36, dark(o.body, 0.2))
			tool(o, C(1.24, -0.32, -1.05), 1, reach)
		end,
		armL = function()
			R(0.6, 0.6, 0.66, -1.2, 0.42, 0, o.accent)
			B(0.32, 0.6, 0.32, -1.24, -0.05, 0, STEEL, "M")
			B(0.52, 0.52, 0.8, -1.24, -0.32, -0.33, dark(o.body, 0.2))
			B(0.6, 0.54, 0.5, -1.24, -0.32, -0.95, o.accent)
			B(0.2, 0.22, 0.4, -0.86, -0.24, -0.95, o.accent) -- pulgar
		end,
	}
end

-- Bicho bajo de seis patas. Las patas van en dos grupos que se alternan.
function KINDS.crawler(o)
	for g = 0, 1 do
		J(g == 0 and "LegL" or "LegR", 0, -0.1, 0, function()
			for _, s in { -1, 1 } do
				for i = -1, 1 do
					if (i + 1 + (s > 0 and 1 or 0)) % 2 == g then
						B(0.95, 0.24, 0.28, s * 1.5, 0.02, 0.1 + i * 0.78, IRON, "M", 0, 0, s * 12)
						B(0.28, 0.74, 0.32, s * 1.95, -0.3, 0.1 + i * 0.82, dark(o.body, 0.3))
						B(0.38, 0.24, 0.46, s * 1.95, -0.78, 0.06 + i * 0.82, o.accent)
					end
				end
			end
		end)
	end
	return {
		pivot = -0.2, top = 0.85, hz = -1.2, hw = 0.8, bx = 1.15, by = 0.1, bf = -0.95, bb = 1.15, sx = 1.2, sy = 0.45, hat = 1.2, reach = 2.85,
		neck = 0.2, neckZ = -0.85, shell = 1.16, shellZ = 0.15,
		body = function()
			R(2.3, 0.84, 2.1, 0, 0.06, 0.1, o.body)
			R(1.9, 0.5, 1.7, 0, 0.62, 0.15, o.top)
			B(1.2, 0.28, 1.05, 0, 1, 0.15, light(o.top, 0.2))
		end,
		head = function()
			R(1.6, 1, 0.85, 0, 0.35, -1.25, light(o.body, 0.12))
			face(o, 0.34, -1.7, 1.26, 0.7)
		end,
		armR = function(reach)
			B(0.34, 0.34, 0.75, 1.2, -0.2, -1.05, STEEL, "M")
			tool(o, C(1.2, -0.2, -1.55), 0.82, reach)
		end,
		armL = function()
			B(0.34, 0.34, 0.7, -1.2, -0.2, -1.05, STEEL, "M")
			R(0.62, 0.54, 0.5, -1.2, -0.2, -1.55, o.accent)
			for _, t in { -1, 1 } do
				B(0.2, 0.44, 0.6, -1.2 + t * 0.24, -0.2, -1.98, t < 0 and o.accent or dark(o.accent, 0.2), nil, 0, -t * 14)
			end
		end,
	}
end

-- Volador: un cuerpo con cara grande y hélices (o.rotors = 0, 2 o 4). Taladra hacia abajo.
function KINDS.flyer(o)
	local function rotor(x, y, z, size)
		J("Prop", x, y + 0.36, z, function()
			B(0.22, 0.2, 0.22, x, y + 0.36, z, IRON, "M")
			B(size, 0.08, 0.26, x, y + 0.42, z, WHITE)
			B(0.26, 0.08, size, x, y + 0.43, z, o.accent)
		end)
	end
	return {
		pivot = 0, top = 0.78, hz = 0, hw = 0.92, bx = 0.92, by = 0.05, bf = -0.8, bb = 0.8, sx = 0.95, sy = 0.5, hat = 1.45, reach = 2.55,
		neck = 0, drop = -0.8,
		body = function()
			if o.rotors == 4 then
				for _, x in { -1, 1 } do
					for _, z in { -1, 1 } do
						B(0.9, 0.16, 0.2, x * 1.05, 0.2, z * 0.85, IRON, "M", 0, x * z * 35)
						R(0.46, 0.42, 0.46, x * 1.45, 0.25, z * 1.15, o.accent)
						rotor(x * 1.45, 0.2, z * 1.15, 1.35)
					end
				end
			elseif o.rotors ~= 0 then
				for _, s in { -1, 1 } do
					B(0.6, 0.18, 0.34, s * 1.15, 0.3, 0, IRON, "M")
					R(0.52, 0.6, 0.6, s * 1.62, 0.3, 0, o.accent)
					rotor(s * 1.62, 0.32, 0, 1.8)
				end
			end
		end,
		head = function()
			R(1.84, 1.4, 1.6, 0, 0.06, 0, o.body)
			B(1.3, 0.3, 1.2, 0, -0.72, 0, CARBON)
			B(1.3, 0.14, 1.1, 0, 0.74, 0, o.top)
			face(o, 0.1, -0.82, 1.46, 0.9)
			B(0.34, 0.34, 0.6, 0, 0.1, 1, dark(o.body, 0.25))
			B(0.14, 0.7, 0.5, 0, 0.4, 1.32, o.accent, nil, -18)
		end,
		armR = function(reach)
			B(0.39, 0.53, 0.43, 0.52, -0.85, 0, o.accent)
			B(0.45, 0.22, 0.26, 0.4, -1.04, 0, STEEL, "M")
			tool(o, C(0, -1.15, 0) * A(RAD(-90), 0, 0), 1, reach)
		end,
	}
end

-- Grandullón: torso enorme, cabeza hundida entre los hombros.
function KINDS.big(o)
	for _, s in { -1, 1 } do
		J(s < 0 and "LegL" or "LegR", s * 0.85, -1.2, 0, function()
			B(0.6, 0.7, 0.6, s * 0.85, -1.5, 0, STEEL, "M")
			R(1.16, 0.95, 1.2, s * 0.85, -2.12, 0, dark(o.body, 0.25))
			B(1.36, 0.5, 1.8, s * 0.85, -2.9, -0.2, o.accent)
			B(1.1, 0.24, 1.1, s * 0.85, -2.6, -0.1, dark(o.accent, 0.3))
		end)
	end
	return {
		pivot = -1.1, top = 2.56, hz = -0.25, hw = 0.88, bx = 1.5, by = 0.1, bf = -0.95, bb = 0.95, sx = 2.1, sy = 1.43, hat = 1.5, reach = 3.75,
		neck = 1.4, big = true,
		body = function()
			B(2, 0.6, 1.4, 0, -1.1, 0, CARBON)
			R(3, 1.9, 1.9, 0, 0.1, 0, o.body)
			B(2.3, 0.5, 1.6, 0, 1.2, 0, o.top)
			B(1.6, 1, 0.16, 0, 0.18, -1, CARBON)
			if not o.noCore then
				B(0.62, 0.62, 0.14, 0, 0.18, -1.1, o.eye, "N", 0, 0, 45)
			end
			for _, s in { -1, 1 } do
				B(0.2, 0.7, 0.1, s * 0.66, 0.18, -1.1, o.accent)
			end
		end,
		head = function()
			R(1.76, 1.16, 1.45, 0, 1.97, -0.25, o.top)
			face(o, 1.95, -1, 1.4, 0.82)
			for _, s in { -1, 1 } do
				B(0.2, 0.5, 0.6, s * 0.93, 1.95, -0.2, o.accent)
			end
		end,
		armR = function(reach)
			R(1.26, 1.16, 1.4, 2.1, 0.85, 0, o.top)
			B(0.54, 0.7, 0.54, 2.15, 0.1, 0, STEEL, "M")
			R(1, 1, 1.3, 2.15, -0.45, -0.45, dark(o.body, 0.15))
			tool(o, C(2.15, -0.45, -1.4), 1.6, reach)
		end,
		armL = function()
			R(1.26, 1.16, 1.4, -2.1, 0.85, 0, o.top)
			B(0.54, 0.7, 0.54, -2.15, 0.1, 0, STEEL, "M")
			R(1, 1, 1.3, -2.15, -0.45, -0.45, dark(o.body, 0.15))
			R(1.1, 0.96, 0.8, -2.15, -0.45, -1.45, o.accent)
			B(0.34, 0.36, 0.6, -1.5, -0.3, -1.5, o.accent)
		end,
	}
end

-- Vehículo: morro con cara, cabina y ruedas (o cadenas con o.tracks).
local function wheel(o, x, y, z, r, w)
	local joint = J("Wheel", x, y, z, function()
		for i = 0, 2 do
			B(w - i * 0.04, r * 1.45, r * 1.45, x, y, z, RUBBER, nil, i * 30)
		end
		B(w + 0.12, r * 0.95, r * 0.95, x, y, z, o.accent)
		B(w + 0.2, r * 0.36, r * 0.36, x, y, z, STEEL, "M", 45)
	end)
	joint:SetAttribute("Radius", r)
end
function KINDS.wheeler(o)
	if o.tracks then
		for _, s in { -1, 1 } do
			B(0.72, 0.6, 3.3, s * 1.12, -0.88, 0, RUBBER)
			B(0.68, 0.92, 2.7, s * 1.12, -0.87, 0, RUBBER)
			B(0.8, 0.34, 2.4, s * 1.12, -0.87, 0, IRON, "M")
			for i = -1, 1 do
				B(0.86, 0.22, 0.22, s * 1.12, -0.87, i * 0.8, o.accent)
			end
		end
	else
		for _, s in { -1, 1 } do
			wheel(o, s * 1.2, -0.4, 0.8, 0.95, 0.6)
			wheel(o, s * 0.98, -0.79, -1.1, 0.55, 0.42)
		end
	end
	B(1.5, 0.36, 3, 0, -0.52, 0, CARBON)
	return {
		pivot = -0.5, top = 1.82, hz = 0.75, hw = 0.88, bx = 0.82, by = 0.3, bf = -1.8, bb = 1.42, sx = 1, sy = 0.42, hat = 1.6, reach = 3.35,
		neck = 0, headIn = "Body",
		body = function()
			R(1.64, 0.9, 1.34, 0, 0.16, 0.75, o.body)
			B(1.34, 0.9, 1.1, 0, 1.02, 0.75, RGB(150, 226, 255), "G")
			for _, s in { -1, 1 } do
				B(0.14, 0.9, 0.14, s * 0.66, 1.02, 0.2, dark(o.body, 0.3))
				B(0.14, 0.9, 0.14, s * 0.66, 1.02, 1.3, dark(o.body, 0.3))
				if not o.tracks then
					B(0.7, 0.16, 1.5, s * 1.18, 0.62, 0.8, o.top) -- guardabarros
				end
			end
			B(1.76, 0.28, 1.5, 0, 1.6, 0.75, o.top)
			B(0.22, 1, 0.22, 0.48, 1.1, -0.35, IRON, "M")
			local cap = B(0.34, 0.16, 0.34, 0.48, 1.66, -0.35, CARBON)
			Parts.emitter(cap, "Humo", {
				Color = ColorSequence.new(RGB(225, 230, 240)), Size = NumberSequence.new(0.25, 0.9), Transparency = NumberSequence.new(0.45, 1),
				Lifetime = NumberRange.new(0.7, 1.1), Rate = 4, Speed = NumberRange.new(1.5, 2.5), SpreadAngle = Vector2.new(12, 12),
			})
		end,
		head = function()
			R(1.56, 1.2, 1.9, 0, 0.24, -0.88, o.body)
			B(0.5, 0.14, 1.5, 0, 0.88, -0.85, o.accent)
			face(o, 0.3, -1.86, 1.3, 0.8)
			B(1.5, 0.22, 0.3, 0, -0.32, -1.86, IRON, "M") -- parachoques
		end,
		armR = function(reach)
			B(0.6, 0.44, 0.5, 1.05, 0.02, -0.55, dark(o.body, 0.25))
			B(0.28, 0.28, 1, 1.28, -0.02, -1.15, STEEL, "M")
			tool(o, C(1.28, -0.02, -1.85), 0.95, reach)
		end,
		armL = function()
			B(0.6, 0.44, 0.5, -1.05, 0.02, -0.55, dark(o.body, 0.25))
			B(0.28, 0.28, 0.9, -1.28, -0.02, -1.1, STEEL, "M")
			B(0.5, 0.48, 0.36, -1.28, -0.02, -1.65, o.accent)
		end,
	}
end

-- Topo: barrigón, hocico y dos garras con broca.
function KINDS.mole(o)
	local paw = o.paw or RGB(255, 150, 170)
	for _, s in { -1, 1 } do
		J(s < 0 and "LegL" or "LegR", s * 0.6, -0.8, 0, function()
			B(0.82, 0.36, 1.2, s * 0.62, -1.12, -0.12, paw)
			for i = -1, 1 do
				B(0.18, 0.2, 0.3, s * 0.62 + i * 0.25, -1.18, -0.82, WHITE)
			end
		end)
	end
	local function claw(s, reach)
		R(0.72, 0.7, 0.75, s * 1.3, -0.1, -0.3, dark(o.body, 0.15))
		tool(o, C(s * 1.35, -0.12, -0.95), 0.9, reach)
	end
	return {
		pivot = -0.9, top = 1.2, hz = -0.1, hw = 1.05, bx = 1.15, by = 0.1, bf = -1, bb = 1.12, sx = 1.2, sy = 0.5, hat = 1.75, reach = 2.45,
		neck = 0.35,
		body = function()
			R(2.3, 1.6, 2.1, 0, -0.2, 0.06, o.body)
			B(1.5, 1, 0.16, 0, -0.35, -1.03, light(o.body, 0.45))
			B(0.4, 0.4, 0.7, 0, -0.6, 1.25, paw)
		end,
		head = function()
			R(2.1, 0.95, 1.9, 0, 0.72, -0.1, o.body)
			face({ body = o.body, eye = o.eye, face = o.face, mouth = false }, 0.78, -1.06, 1.7, 0.6)
			R(1.1, 0.6, 0.7, 0, 0.18, -1.3, light(o.body, 0.4))
			B(0.46, 0.34, 0.3, 0, 0.42, -1.68, RGB(255, 110, 140))
			B(0.36, 0.26, 0.12, 0, -0.18, -1.52, WHITE)
			for _, s in { -1, 1 } do
				B(0.34, 0.4, 0.2, s * 0.95, 1.1, 0.2, paw)
			end
		end,
		armR = function(reach) claw(1, reach) end,
		armL = function(reach) claw(-1, reach) end,
	}
end

return KINDS
