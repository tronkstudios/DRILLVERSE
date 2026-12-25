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

------------------------------------------------------------------ PIEZAS DE SUPERROBOT
local chapa = Parts.chapa
local function golden(color: Color3): boolean -- ¿ya es dorado? Entonces el metal va en acero, que si no no se distingue
	local hue, saturation, value = color:ToHSV()
	return hue > 0.08 and hue < 0.17 and saturation > 0.45 and value > 0.55
end

-- El antebrazo ES el taladro: manga blindada, aro de oro y broca cónica en espiral hasta la punta. Ni mano ni mango.
-- cf = donde estaría la muñeca, mirando a lo que pica. La punta llega a `reach`, la distancia que ya usa el servidor.
local function tool(o, cf, s, reach)
	local tier, color = o.tier, o.sleeve or o.accent
	local left = cf.X < 0
	local side = if left then -1 else 1
	local glow = if tier >= 4 then o.eye else Parts.CYAN
	local trim = if golden(color) then STEEL else GOLD
	local function plate(name, form, sx, sy, sz, x, y, z, c, mat, turn)
		return chapa(form, cf * C(x * s, y * s, z * s) * (turn or CFrame.identity), sx * s, sy * s, sz * s, c, mat, left, name)
	end
	local function ring(name, diameter, long, z, c, mat)
		local p = Parts.piece(cf * C(0, 0, z * s) * A(0, RAD(90), 0), long * s, diameter * s, diameter * s, c, mat, "Cilindro")
		p.Name = name
	end
	plate("Antebrazo", "bloque", 0.9, 0.9, 1.02, 0, 0, 0.42, color)
	plate("Puño", "bloque", 1.02, 1.02, 0.2, 0, 0, -0.06, trim, "M")
	ring("Aro", 0.98, 0.14, -0.2, glow, "N")
	for i = 0, 1 do
		plate("Rejilla", "bloque", 0.1, 0.52, 0.13, side * 0.44, 0, 0.26 + i * 0.27, CARBON, nil, A(RAD(-18), 0, 0))
	end
	if o.tool == "hammer" then
		plate("Yunque", "bloque", 1.02, 0.26, 0.56, 0, 0.52, 0.34, IRON, "M")
	elseif o.tool == "laser" then
		plate("Mira", "bloque", 0.17, 0.17, 0.8, 0, 0.54, 0.3, glow, "N")
	elseif o.tool == "scoop" then
		plate("Pala", "placa", 1.02, 0.86, 0.2, 0, -0.5, 0.36, IRON, "M", A(RAD(90), 0, 0))
	elseif o.tool == "claw" then
		for _, k in { -1, 1 } do
			plate("Garra", "punta", 0.2, 0.86, 0.34, k * 0.56, 0, -0.32, trim, "M", A(RAD(-90), 0, RAD(k * 7)))
		end
	else
		plate("Aleta", "punta", 0.24, 0.82, 0.3, 0, 0.56, 0.6, trim, "M", A(RAD(58), 0, 0))
	end
	-- Cuanto más valioso, más noble el metal de la broca.
	local metal = if tier >= 6 then light(o.eye, 0.25) elseif tier >= 3 or o.gilded then trim else STEEL
	local axis = cf * C(0, 0, -0.24 * s)
	local distance = reach - math.abs(axis.Position:Dot(axis.LookVector))
	local groove = if tier >= 5 then o.eye else dark(if golden(color) then IRON else color, 0.5)
	local joint = Parts.bit(axis, distance, 0.98 * s, metal, light(metal, 0.45), if tier >= 5 then "N" else "M", left, groove)
	joint:SetAttribute("Longitud", distance)
end

-- Hombrera ancha y en ángulo, con el canto de metal. Va en la articulación del brazo; x, y = su centro.
local function shoulder(o, x, y, z, s)
	local left = x < 0
	local side = if left then -1 else 1
	local color = o.pad or o.accent
	local trim = if golden(color) then STEEL else GOLD
	local cf = C(x, y, z) * A(0, 0, RAD(-9 * side))
	chapa("hombrera", cf, 1.06 * s, 0.78 * s, 1.24 * s, color, nil, left, "Hombrera")
	chapa("bloque", cf * C(0.03 * side * s, -0.36 * s, 0), 1.04 * s, 0.15 * s, 1.16 * s, trim, "M", left, "Canto")
	if o.tier >= 3 then -- pico: la silueta crece con la rareza
		chapa("punta", cf * C(0.12 * side * s, 0.52 * s, 0) * A(0, 0, RAD(-34 * side)), 0.28 * s, (if o.tier >= 5 then 1.15 else 0.72) * s, 0.34 * s, trim, "M", left, "Pico")
	end
	if o.tier >= 4 then
		chapa("bloque", cf * C(0.22 * side * s, 0.02, -0.6 * s), 0.5 * s, 0.13 * s, 0.1 * s, o.eye, "N", left, "Filo")
	end
end

-- El pecho sugiere una cara: ceño y ojos arriba, boca con dientes abajo. z = plano delantero del cuerpo.
local function chest(o, y, z, w, h)
	local trim = if golden(o.body) then STEEL else GOLD
	for _, s in { -1, 1 } do
		chapa("bloque", C(s * w * 0.225, y + h * 0.36, z - 0.05) * A(0, 0, RAD(s * 15)), w * 0.45, h * 0.13, 0.2, trim, "M", s < 0, "Ceño")
		chapa("ojo", C(s * w * 0.22, y + h * 0.15, z - 0.04), w * 0.3, h * 0.24, 0.16, if o.tier >= 4 then o.eye else light(o.accent, 0.35), if o.tier >= 4 then "N" else nil, s < 0, "OjoPecho")
	end
	chapa("rodillera", C(0, y + h * 0.17, z - 0.08), w * 0.13, h * 0.32, 0.22, trim, "M", nil, "Nariz")
	if o.big or o.kind == "big" or o.face == "angry" then
		chapa("bloque", C(0, y - h * 0.21, z + 0.02), w * 0.46, h * 0.22, 0.2, CARBON, nil, nil, "BocaPecho")
		for i = -1, 1 do
			chapa("punta", C(i * w * 0.13, y - h * 0.18, z - 0.09) * A(0, 0, math.pi), w * 0.1, h * 0.15, 0.1, WHITE, nil, nil, "Diente")
		end
	else -- los pequeños sonríen
		chapa("bloque", C(0, y - h * 0.27, z + 0.02), w * 0.24, h * 0.11, 0.2, CARBON, nil, nil, "BocaPecho")
		for _, s in { -1, 1 } do
			chapa("bloque", C(s * w * 0.17, y - h * 0.22, z + 0.02) * A(0, 0, RAD(s * 38)), w * 0.16, h * 0.11, 0.2, CARBON, nil, s < 0, "BocaPecho")
		end
	end
end

-- Ceño en V sobre el visor, joya en la frente y, si no lleva sombrero ni adorno en la cabeza, cuernos de oro.
local function brow(o, y, z, w)
	local trim = if golden(o.top or o.body) then STEEL else GOLD
	for _, s in { -1, 1 } do
		chapa("bloque", C(s * w * 0.26, y, z) * A(0, 0, RAD(s * 11)), w * 0.54, 0.15, 0.24, trim, "M", s < 0, "Ceño")
		if o.crest then
			chapa("punta", C(s * w * 0.27, y + 0.5, z + 0.12) * A(RAD(6), 0, RAD(-s * 37)), 0.26, 1.05, 0.24, trim, "M", s < 0, "Tocado")
		end
	end
	chapa("rodillera", C(0, y + 0.1, z - 0.05), 0.34, 0.46, 0.26, trim, "M", nil, "Frente")
	chapa("rodillera", C(0, y + 0.12, z - 0.16), 0.17, 0.24, 0.16, o.eye, "N", nil, "JoyaFrente")
end

local KINDS = { tool = tool, shoulder = shoulder, chest = chest, brow = brow }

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
			B(1.2, 0.4, 1.2, 0, -0.34, 0, CARBON)
			chapa("pecho", C(0, 0.04, 0), 2, 0.98, 1.46, o.body)
			if not o.bare then
				chest(o, 0.03, -0.72, 1.62, 0.86)
			end
		end,
		head = function()
			B(0.6, 0.24, 0.6, 0, 0.47, 0, IRON, "M")
			R(1.96, 1.24, 1.55, 0, 1.16, 0, o.top)
			face(o, 1.1, -0.8, 1.5, 0.82)
			brow(o, 1.58, -0.86, 1.7)
			for _, s in { -1, 1 } do
				B(0.2, 0.52, 0.52, s * 1.03, 1.14, 0, o.accent)
			end
		end,
		armR = function(reach)
			shoulder(o, 1.28, 0.36, 0, 0.9)
			tool(o, C(1.2, -0.12, -0.74), 0.88, reach)
		end,
		armL = function(reach)
			shoulder(o, -1.28, 0.36, 0, 0.9)
			tool(o, C(-1.2, -0.12, -0.74), 0.88, reach)
		end,
	}
end

-- Dos patas, brazos con pistón.
function KINDS.walker(o)
	for _, s in { -1, 1 } do
		J(s < 0 and "LegL" or "LegR", s * 0.5, -0.75, 0, function()
			B(0.4, 0.6, 0.4, s * 0.5, -0.98, 0, CARBON)
			chapa("bota", C(s * 0.54, -1.5, 0), 0.92, 0.72, 0.98, o.accent, nil, s < 0)
			chapa("rodillera", C(s * 0.54, -1.22, -0.42), 0.5, 0.52, 0.3, if golden(o.accent) then STEEL else GOLD, "M")
			chapa("pie", C(s * 0.54, -1.93, -0.12), 0.94, 0.42, 1.28, dark(o.body, 0.35), nil, s < 0)
		end)
	end
	return {
		pivot = -0.7, top = 2.2, hz = 0, hw = 1, bx = 0.88, by = 0.05, bf = -0.66, bb = 0.66, sx = 1.18, sy = 0.72, hat = 1.55, reach = 2.6,
		neck = 0.85,
		body = function()
			B(1.02, 0.56, 0.92, 0, -0.62, 0, CARBON)
			chapa("pecho", C(0, 0.14, 0), 2.24, 1.44, 1.42, o.body)
			if not o.bare then
				chest(o, 0.12, -0.7, 1.78, 1.12)
			end
		end,
		head = function()
			B(0.62, 0.24, 0.62, 0, 0.82, 0, IRON, "M")
			R(2, 1.3, 1.6, 0, 1.54, 0, o.top)
			face(o, 1.48, -0.82, 1.56, 0.86)
			brow(o, 1.98, -0.88, 1.74)
			for _, s in { -1, 1 } do
				B(0.2, 0.56, 0.56, s * 1.05, 1.52, 0, o.accent)
			end
		end,
		armR = function(reach)
			shoulder(o, 1.42, 0.7, 0, 1.06)
			B(0.42, 0.7, 0.42, 1.34, 0.1, 0, CARBON)
			tool(o, C(1.36, -0.34, -0.72), 0.96, reach)
		end,
		armL = function(reach)
			shoulder(o, -1.42, 0.7, 0, 1.06)
			B(0.42, 0.7, 0.42, -1.34, 0.1, 0, CARBON)
			tool(o, C(-1.36, -0.34, -0.72), 0.96, reach)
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
			face(o, 0.32, -1.7, 1.26, 0.68)
			brow(o, 0.74, -1.74, 1.4)
		end,
		armR = function(reach)
			shoulder(o, 1.3, 0.24, -0.86, 0.78)
			tool(o, C(1.24, -0.2, -1.26), 0.82, reach)
		end,
		armL = function(reach)
			shoulder(o, -1.3, 0.24, -0.86, 0.78)
			tool(o, C(-1.24, -0.2, -1.26), 0.82, reach)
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
			face(o, 0.06, -0.82, 1.46, 0.86)
			brow(o, 0.55, -0.88, 1.62)
			B(0.34, 0.34, 0.6, 0, 0.1, 1, dark(o.body, 0.25))
			B(0.14, 0.7, 0.5, 0, 0.4, 1.32, o.accent, nil, -18)
		end,
		armR = function(reach)
			tool(o, C(0, -1.06, 0) * A(RAD(-90), 0, 0), 1.04, reach)
		end,
	}
end

-- Grandullón: torso enorme, cabeza hundida entre los hombros.
function KINDS.big(o)
	for _, s in { -1, 1 } do
		J(s < 0 and "LegL" or "LegR", s * 0.85, -1.2, 0, function()
			B(0.7, 0.8, 0.7, s * 0.85, -1.45, 0, CARBON)
			chapa("bota", C(s * 0.95, -2.18, 0), 1.6, 1.24, 1.66, o.accent, nil, s < 0)
			chapa("rodillera", C(s * 0.95, -1.75, -0.74), 0.92, 0.9, 0.46, if golden(o.accent) then STEEL else GOLD, "M")
			chapa("pie", C(s * 0.95, -2.86, -0.2), 1.6, 0.56, 2.1, dark(o.body, 0.35), nil, s < 0)
		end)
	end
	return {
		pivot = -1.1, top = 2.56, hz = -0.25, hw = 0.88, bx = 1.5, by = 0.1, bf = -0.95, bb = 0.95, sx = 2.1, sy = 1.43, hat = 1.5, reach = 3.75,
		neck = 1.4, big = true,
		body = function()
			B(1.7, 0.8, 1.3, 0, -1, 0, CARBON)
			chapa("pecho", C(0, 0.26, 0), 3.8, 2.3, 2.2, o.body)
			B(2.3, 0.44, 1.5, 0, 1.3, 0, o.top)
			if not o.bare and not o.noCore then
				chest(o, 0.24, -1.06, 2.9, 1.76)
			end
		end,
		head = function()
			R(1.76, 1.16, 1.45, 0, 1.97, -0.25, o.top)
			face(o, 1.9, -1, 1.4, 0.78)
			brow(o, 2.36, -1.05, 1.66)
			for _, s in { -1, 1 } do
				B(0.2, 0.5, 0.6, s * 0.93, 1.95, -0.2, o.accent)
			end
		end,
		armR = function(reach)
			shoulder(o, 2.42, 1.2, 0, 1.72)
			B(0.7, 1, 0.7, 2.3, 0.2, 0, CARBON)
			tool(o, C(2.3, -0.5, -1.1), 1.58, reach)
		end,
		armL = function(reach)
			shoulder(o, -2.42, 1.2, 0, 1.72)
			B(0.7, 1, 0.7, -2.3, 0.2, 0, CARBON)
			tool(o, C(-2.3, -0.5, -1.1), 1.58, reach)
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
			face(o, 0.28, -1.86, 1.3, 0.78)
			brow(o, 0.74, -1.92, 1.46)
			B(1.5, 0.22, 0.3, 0, -0.32, -1.86, IRON, "M") -- parachoques
		end,
		armR = function(reach)
			shoulder(o, 1.4, 0.4, -0.95, 0.9)
			tool(o, C(1.36, -0.06, -1.56), 0.92, reach)
		end,
		armL = function(reach)
			shoulder(o, -1.4, 0.4, -0.95, 0.9)
			tool(o, C(-1.36, -0.06, -1.56), 0.92, reach)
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
		shoulder(o, s * 1.42, 0.3, -0.1, 0.92)
		tool(o, C(s * 1.4, -0.16, -0.76), 0.92, reach)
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
