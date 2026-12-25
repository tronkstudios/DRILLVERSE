-- Cómo es cada mineral: una figura propia para cada uno de los 60, más la perla y la geoda gigante, y seis maneras
-- distintas de asomar de la roca según la profundidad. Nada de cubos: todo se esculpe con Shared/Esculpido.
--
--   FormasMineral.hacer(id, nivel, etapa) -> { cuerpo, color, brillo, luz }
--     nivel = capa de la mina (1 a 6); etapa = desgaste (0 entera a 3 casi rota)
--
-- Referencia: 02-Minerales-y-suerte.png. De ahí salen el cobre en cintas, el oro en árbol, la geoda de zafiro, la
-- seta lunar y el coral que guarda la perla. Los demás son dibujos nuevos con las mismas reglas: facetas grandes,
-- cantos claros, pie de roca oscura y grietas con la luz del mineral.
local Taller = require(script.Parent.Esculpido)
local Perfiles = require(script.Parent.PerfilesMena)
local Suerte = require(script.Parent.FormasSuerte) -- el Bloque de la Suerte: mismas mallas, otras figuras

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, pi = math.sin, math.cos, math.pi
local UP = V(0, 1, 0)
local WHITE = Color3.new(1, 1, 1)
local CORTE = { 0.92, 0.62, 0.36 } -- las mismas alturas que RockWear.CUT
local ALTO = 1.08 -- altura de casi todas las figuras, en anchos de roca

local function hex(n: number): Color3
	return Color3.fromRGB(math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256)
end
local function P(sombra: number, cara: number, luz: number, contraste: number?)
	return { sombra = hex(sombra), cara = hex(cara), luz = hex(luz), contraste = contraste or 0.13 }
end
-- Dirección: azimut a (0 = de frente) e inclinación t desde la vertical.
local function hacia(a: number, t: number): Vector3
	return V(sin(a) * sin(t), cos(t), cos(a) * sin(t))
end

local ORO = P(0x7a3d08, 0xffb514, 0xfff2a0, 0.16)
local PLATA = P(0x37426e, 0xb9cdf2, 0xffffff, 0.14)
local NEGRA = P(0x0c0c1a, 0x33344e, 0x8086ab, 0.12)
local IRIS = { hex(0x69aeff), hex(0xff9dc8), hex(0x67fff2), hex(0xffd97a), hex(0xc39bff), hex(0xffffff) }

-- Cada zona: sus cinco minerales en orden de rareza, la piedra que los rodea y lo que crece en ella.
local ZONAS = {
	{ { "Piedra", "Arcilla", "Carbón", "Cobre", "Oro" }, P(0x262c46, 0x737d9b, 0xc6d2ea), P(0x2a5512, 0x84bf1d, 0xd6f75c) },
	{ { "Musgorita", "Corteza", "Esporita", "Jade", "Seta lunar" }, P(0x231d3a, 0x5d567e, 0xaaa2cf), P(0x14502e, 0x3bb155, 0xa9f58a) },
	{ { "Concha", "Coral rosa", "Aguamarina", "Ámbar", "Perla gigante" }, P(0x0b4a58, 0x2f9c9b, 0x9ff2dc), P(0x9a5a2c, 0xffc983, 0xffeec4) },
	{ { "Granito", "Hierro", "Plata", "Malaquita", "Diamante" }, P(0x352d42, 0x857990, 0xd9cede), P(0x8a3d10, 0xf08a2c, 0xffd27a) },
	{ { "Amatista", "Fluorita", "Cuarzo", "Zafiro", "Ópalo" }, P(0x1f1640, 0x4f4386, 0x9b8ce2), P(0x2b2f7e, 0x6d74e8, 0xc4ccff) },
	{ { "Estaño", "Plomo", "Pirita", "Granate", "Oro antiguo" }, P(0x2b1d20, 0x6b4f45, 0xb99a7e), P(0x5a2f12, 0xb26a2c, 0xf0b868) },
	{ { "Escarcha", "Cobalto", "Topacio azul", "Platino", "Corazón helado" }, P(0x1b3768, 0x6296c6, 0xd2efff), P(0xa9cbe8, 0xf1fbff, 0xffffff) },
	{ { "Obsidiana", "Azufre", "Rubí", "Magmita", "Corazón de lava" }, P(0x100a14, 0x37283a, 0x7d6474), P(0x4a1408, 0xc23c0c, 0xffa030) },
	{ { "Arenisca", "Turquesa", "Lapislázuli", "Cornalina", "Ojo del faraón" }, P(0x65341e, 0xcf9553, 0xffe0a2), P(0x3c5a1c, 0x86a83a, 0xd6ea86) },
	{ { "Nubita", "Peridoto", "Cuarzo rosa", "Celestita", "Pluma solar" }, P(0x5c6fb8, 0xbccbf1, 0xffffff), P(0xc7d4f7, 0xffffff, 0xffffff) },
	{ { "Chatarra", "Circuitos", "Acero negro", "Titanio", "Chip cuántico" }, P(0x211f2a, 0x575462, 0xa7a2b3), P(0x4b1c10, 0xb4532a, 0xf59a55) },
	{ { "Pizarra", "Galvanita", "Electrum", "Cristal de rayo", "Ojo del huracán" }, P(0x0e1028, 0x3a4070, 0x8b97d3), P(0x173a66, 0x3f8fd8, 0xa8e2ff) },
}

local M = {} -- las figuras: M[id](s, p). Miden 1 de alto y 1 de ancho; el pie en y = 0.

------------------------------------------------------------------ TROZOS QUE SE REPITEN

-- Media geoda abierta hacia +Z: corteza, bandas onduladas de color y hueco.
local function cuenco(s, R: number, corteza, bandas: { Color3 }, hueco: Color3, n: number?)
	local sides = n or 15
	local onda = table.create(sides)
	for i = 1, sides do
		onda[i] = (if i % 2 == 0 then 0.6 else -0.6) + s:azar(-0.6, 0.6)
	end
	local filas, tonos = {}, {}
	local function fila(r, z, k, tono)
		local row = table.create(sides)
		for i = 1, sides do
			local a = (i - 1) / sides * 2 * pi
			local m = r * (1 + onda[i] * k)
			row[i] = V(cos(a) * m, sin(a) * m, z)
		end
		table.insert(filas, row)
		table.insert(tonos, tono)
	end
	fila(R * 0.4, -R * 0.62, 0.1, -0.1)
	fila(R * 0.84, -R * 0.4, 0.09, 0)
	fila(R, -R * 0.08, 0.06, 0.15)
	fila(R * 1.02, R * 0.1, 0.06, 0.45)
	fila(R * 0.93, R * 0.12, 0.07, 0.25)
	fila(R * 0.9, R * 0.08, 0.07, -0.2)
	local r = R * 0.89
	for b, color in bandas do
		fila(r, R * (0.07 - b * 0.012), 0.06 + b * 0.008, color)
		r -= R * (0.075 + 0.02 * (b % 2))
		fila(r + R * 0.012, R * (0.07 - b * 0.012), 0.06 + b * 0.008, color)
	end
	fila(r, -R * 0.02, 0.1, hueco)
	fila(r * 0.82, -R * 0.24, 0.1, hueco:Lerp(Color3.new(0, 0, 0), 0.25))
	fila(r * 0.4, -R * 0.36, 0.1, hueco:Lerp(Color3.new(0, 0, 0), 0.45))
	local z = s:anillos(filas, corteza, { tono = function(j) return tonos[j] end })
	z.fria = true
	return z, r
end

-- Concha de vieira de pie, mirando a +Z. abre = curvatura.
local function vieira(s, R: number, claro, oscuro, costillas: number)
	for i = 1, costillas do
		local a = (i - (costillas + 1) / 2) * (2.3 / costillas)
		local d = V(sin(a), cos(a), 0)
		local largo = R * (1 - 0.13 * math.abs(a))
		local w = R * 0.2 * 9 / costillas
		s:tubo({ V(0, 0, -0.02), d * (largo * 0.4) + V(0, 0, R * 0.17), d * (largo * 0.78) + V(0, 0, R * 0.16), d * largo + V(0, 0, R * 0.02) },
			{ { w * 0.2, w * 0.3 }, { w * 0.62, w * 0.42 }, { w * 1.02, w * 0.46 }, { w * 0.75, w * 0.18 } }, 6, if i % 2 == 1 then claro else oscuro, { frente = V(0, 0, 1) })
	end
	s:tubo({ V(-R * 0.3, R * 0.05, 0), V(0, R * 0.12, R * 0.06), V(R * 0.3, R * 0.05, 0) }, { R * 0.05, R * 0.1, R * 0.05 }, 5, claro, {})
end

-- Contorno de corazón (r = media anchura).
local function corazon(r: number, n: number)
	local out = {}
	for i = 0, n - 1 do
		local t = -i / n * 2 * pi
		out[i + 1] = { 16 * sin(t) ^ 3 / 16 * r, (13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t)) / 16 * r }
	end
	return out
end
-- Gema de contorno libre: gorda en el centro y afilada en el borde.
local function gema(s, cont, grueso: number, pincel, mesa: number?)
	local function fila(k, z)
		local row = {}
		for i, p in cont do
			row[i] = V(p[1] * k, p[2] * k, z)
		end
		return row
	end
	return s:anillos({ fila(0.3, -grueso), fila(0.72, -grueso * 0.75), fila(1, 0), fila(0.74, grueso * 0.72), fila(mesa or 0.4, grueso) }, pincel, {
		tono = function(j, i) return if j == 5 then 0.25 elseif j == 4 and i % 2 == 0 then 0.35 else 0 end,
	})
end

-- Disco de bandas mirando a +Z, como una lámina de ágata pulida.
local function diana(s, R: number, grueso: number, pincel, colores: { Color3 }, n: number, tosco: number?)
	local m = {}
	for i = 1, n do
		m[i] = 1 + s:azar(-1, 1) * (tosco or 0.05)
	end
	local filas, tonos = {}, {}
	local function fila(r, z, tono)
		local row = {}
		for i = 1, n do
			local a = (i - 1) / n * 2 * pi
			row[i] = V(cos(a) * r * m[i], sin(a) * r * m[i], z)
		end
		table.insert(filas, row)
		table.insert(tonos, tono)
	end
	fila(R * 0.8, -grueso, -0.2)
	fila(R, -grueso * 0.3, 0)
	fila(R, grueso * 0.6, 0.4)
	local r = R * 0.93
	for b, color in colores do
		fila(r, grueso * (1 + 0.1 * b), color)
		r -= R * 0.86 / #colores
		if b < #colores then
			fila(r + R * 0.02, grueso * (1 + 0.1 * b), color)
		end
	end
	return s:anillos(filas, pincel, { tono = function(j) return tonos[j] end })
end

-- Octaedro (dos pirámides).
local function octa(s, c: Vector3, r: number, alto: number, pincel, o)
	o = o or {}
	local g = o.giro or s:azar(0, 1.5)
	local row = Taller.aro(o.lados or 4, r, r, 0, g)
	for i, p in row do
		row[i] = p + c
	end
	return s:anillos({ { c - UP * alto }, row, { c + UP * alto } }, pincel, { filo = o.filo, tono = o.tono })
end

-- Hélice de puntos: vueltas, radio y altura van de uno a otro.
local function helice(vueltas, r0, r1, y0, y1, n, fase)
	local pts = {}
	for i = 0, n do
		local t = i / n
		local a, r = t * vueltas * 2 * pi + (fase or 0), r0 + (r1 - r0) * t
		pts[i + 1] = V(sin(a) * r, y0 + (y1 - y0) * t, cos(a) * r)
	end
	return pts
end

-- Direcciones repartidas por media esfera, la primera hacia arriba.
local function reparto(n, abierto)
	local out = {}
	for i = 0, n - 1 do
		out[i + 1] = hacia(i * 2.39996, math.acos(1 - (i + 0.35) / n * (abierto or 0.95)))
	end
	return out
end

------------------------------------------------------------------ 1 · PRADERA PEDRUSCA

-- Canto rodado con un cinturón de cuarzo blanco.
M["Piedra"] = function(s, p)
	local perfil = { { 0.72, 0 }, { 1, 0.24 }, { 0.98, 0.55 }, { 0.66, 0.86 }, { 0.2, 1 } }
	local z = s:roca(V(-0.05, 0, -0.03), 0.41, 0.8, 0.36, p, { lados = 9, perfil = perfil, tosco = 0.06, ladera = 0.12 })
	s:roca(V(0.33, 0, 0.13), 0.2, 0.36, 0.18, p, { lados = 7, perfil = perfil, tosco = 0.07 })
	local banda = P(0x8fa6cc, 0xf4faff, 0xffffff, 0.05)
	s:veta(z, { { 3, 1 }, { 3, 2 }, { 2, 3 }, { 3, 4 }, { 3, 5 }, { 4, 6 }, { 3, 7 }, { 3, 8 }, { 2, 9 }, { 3, 1 } }, 0.034, banda)
	s:veta(z, { { 3, 2 }, { 4, 2 }, { 5, 1 } }, 0.017, banda)
end

-- Vasija de barro a medio salir de la tierra, con sus franjas de crema.
M["Arcilla"] = function(s, p)
	local crema = p.luz:Lerp(WHITE, 0.2)
	local perfil = { { 0.16, -0.02, 0 }, { 0.32, 0.14, 0 }, { 0.375, 0.27, 1 }, { 0.38, 0.33, 1 }, { 0.36, 0.42, 0 }, { 0.27, 0.57, 0 }, { 0.215, 0.61, 1 }, { 0.17, 0.66, 0 }, { 0.165, 0.76, 0 }, { 0.255, 0.86, 1 }, { 0.215, 0.87, 1 }, { 0.13, 0.76, 2 }, { 0, 0.7, 2 } }
	local function vasija()
		s:torno(perfil, 11, p, { radio = function() return s:azar(0.965, 1.035) end, tono = function(j, i) local k = perfil[j][3] return if k == 1 then crema elseif k == 2 then -0.6 else (if i % 4 == 0 then 0.3 else 0.05) end })
		for _, k in { -1, 1 } do
			s:tubo({ V(k * 0.17, 0.74, 0), V(k * 0.33, 0.76, 0), V(k * 0.4, 0.6, 0), V(k * 0.32, 0.45, 0) }, { 0.035, 0.045, 0.045, 0.03 }, 5, p, { tono = function() return 0.35 end })
		end
	end
	s:en(C(-0.05, 0, -0.02) * A(0.06, 0.25, 0.13), 1.08, vasija)
	s:en(C(0.33, 0.02, 0.2) * A(1.05, 0.7, 0), 0.42, vasija)
	s:roca(V(-0.3, 0, 0.18), 0.17, 0.15, 0.14, p, { tosco = 0.07 })
	s:tubo({ V(0.02, 0.62, 0.23), V(0.07, 0.5, 0.33), V(0.0, 0.4, 0.4), V(0.09, 0.28, 0.41), V(0.03, 0.17, 0.38) }, { 0.006, 0.014, 0.016, 0.014, 0 }, 4, nil, {})
end

-- Haz de carbones partidos, con la brasa azul dentro.
M["Carbón"] = function(s, p)
	s:roca(V(0, 0, 0), 0.22, 0.3, 0.2, nil, {})
	for i, d in { { 0.2, 0.12, 0.96, 0.27 }, { 1.7, 0.5, 0.82, 0.23 }, { 4.5, 0.52, 0.78, 0.24 }, { 3.1, 0.3, 0.9, 0.22 }, { 0.75, 0.68, 0.55, 0.18 }, { 5.6, 0.62, 0.6, 0.19 } } do
		local dir = hacia(d[1], d[2])
		local z = s:tubo({ dir * -0.05, dir * (d[3] * 0.45), dir * d[3] }, { d[4] * 0.42, d[4] * 0.55, d[4] * 0.4 }, 5, p, { desfase = i, giro = 0.3, tono = function(j, k) return if j == 3 then 0.35 + 0.5 * (k % 2) else 0 end })
		if i % 2 == 1 then
			s:veta(z, { { 1, 1 }, { 2, 1 }, { 2, 2 }, { 3, 2 } }, 0.014)
		end
	end
end

-- Cintas de cobre que se abren y se enroscan, con pátina.
local function cinta(s, a, alto, rizo, ancho, p, patina)
	local d = V(sin(a), 0, cos(a))
	local pts = { V(0, -0.04, 0), d * 0.03 + UP * (alto * 0.28), d * 0.0 + UP * (alto * 0.55), d * 0.05 + UP * (alto * 0.78) }
	local c = d * (0.05 + rizo) + UP * (alto * 0.8)
	for i = 0, 7 do
		local b, r = pi - 0.35 - i * 0.62, rizo * (1 - i * 0.075)
		table.insert(pts, c + d * (cos(b) * r) + UP * (sin(b) * r))
	end
	local radios = {}
	for i = 1, #pts do
		local w = ancho * (if i == 1 then 0.45 elseif i < 6 then 0.62 + 0.09 * i else 1.05 - (i - 5) * 0.11)
		radios[i] = { w, 0.03 }
	end
	s:tubo(pts, radios, 6, p, { frente = d, tono = function(j, i)
		local h = (j * 7 + i * 5 + math.floor(a * 3)) % 9
		return if h < 2 and j > 1 and j < 8 then patina:Lerp(WHITE, 0.15 * h) else (if i % 3 == 1 then 0.45 else 0)
	end })
end
M["Cobre"] = function(s, p)
	local patina = hex(0x35c9ad)
	s:en(C(0.02, 0, -0.04), 1, function() cinta(s, 1.25, 0.86, 0.17, 0.16, p, patina) end)
	s:en(C(-0.13, 0, 0.06), 1, function() cinta(s, -1.75, 0.55, 0.13, 0.13, p, patina) end)
	s:en(C(0.17, 0, 0.12), 1, function() cinta(s, 1.0, 0.42, 0.12, 0.12, p, patina) end)
	s:en(C(-0.04, 0, -0.18), 1, function() cinta(s, 3.6, 0.6, 0.12, 0.11, p, patina) end)
end

-- Árbol de oro con copas de pepitas.
M["Oro"] = function(s, p)
	local tronco = { V(0.05, -0.05, 0.02), V(-0.04, 0.17, 0.02), V(0.08, 0.36, 0), V(0, 0.55, 0), V(0.09, 0.76, 0) }
	s:tubo(tronco, { 0.13, 0.085, 0.07, 0.058, 0.04 }, 6, p, { filo = 0.18 })
	local function rama(j, a, b, r)
		s:tubo({ tronco[j], a, b }, { 0.05, 0.036, 0.022 }, 5, p, { filo = 0.2 })
		for i = 0, 2 do
			s:bola(b + V(sin(i * 2.2) * r * 0.75, r * (0.2 + 0.25 * (i % 2)), cos(i * 2.2) * r * 0.6), r * (1 - i * 0.16), p, { tosco = 0.16, estira = V(1.12, 0.85, 1), tono = function(f) return if f % 4 == 0 then 0.55 else 0 end })
		end
	end
	rama(5, V(0.12, 0.82, 0), V(0.12, 0.86, 0), 0.17)
	rama(3, V(-0.2, 0.36, 0.08), V(-0.35, 0.44, 0.1), 0.125)
	rama(4, V(0.22, 0.58, 0.05), V(0.36, 0.68, 0.06), 0.12)
	rama(4, V(-0.14, 0.68, -0.08), V(-0.24, 0.78, -0.12), 0.1)
	for i = 0, 3 do -- raíces
		local a = i * 1.7 + 0.4
		s:tubo({ V(0, 0.08, 0.02), V(sin(a) * 0.2, 0.05, cos(a) * 0.2), V(sin(a) * 0.36, -0.06, cos(a) * 0.36) }, { 0.06, 0.036, 0 }, 4, p, {})
	end
end

------------------------------------------------------------------ 2 · BOSQUE DE SETAS

-- Lomo de musgo con brotes enroscados.
M["Musgorita"] = function(s, p)
	local piedra = P(0x26302e, 0x5b6f66, 0xa2bfae)
	local z = s:roca(V(0, 0, 0), 0.42, 0.52, 0.36, piedra, { lados = 8 })
	for i, m in { { -0.06, 0.46, 0, 0.32 }, { 0.2, 0.36, 0.08, 0.2 }, { -0.28, 0.3, 0.1, 0.19 }, { 0.05, 0.38, 0.2, 0.17 }, { 0.02, 0.36, -0.2, 0.2 } } do
		s:bola(V(m[1], m[2], m[3]), m[4], p, { tosco = 0.13, estira = V(1, 0.55, 0.95), tono = function(f) return if (f + i) % 3 == 0 then 0.5 else 0.05 end })
	end
	for i, b in { { -0.12, 0.55, 0.42, 0.09, -1.3 }, { 0.1, 0.55, 0.3, 0.075, 1.2 }, { 0.24, 0.42, 0.2, 0.06, 1.5 }, { -0.3, 0.38, 0.2, 0.055, -1.7 } } do
		local d = V(sin(b[5]), 0, cos(b[5]))
		local top = V(b[1], b[2] + b[3], 0.03)
		local pts = { V(b[1], b[2] - 0.06, 0.03), V(b[1], b[2] + b[3] * 0.55, 0.03) }
		for k = 0, 8 do
			local t = pi - k * 0.75
			local r = b[4] * (1 - k * 0.095)
			table.insert(pts, top + d * (b[4] + cos(t) * r) + UP * (sin(t) * r))
		end
		s:tubo(pts, { 0.03, 0.028, 0.03, 0.03, 0.028, 0.026, 0.024, 0.024, 0.024, 0.03, 0.03 }, 5, p, { frente = d, tono = function() return 0.35 end })
		if i <= 2 then
			s:bola(pts[#pts], 0.035, nil, {})
		end
	end
	s:veta(z, { { 1, 1 }, { 2, 1 }, { 2, 2 }, { 3, 2 } }, 0.014)
end

-- Tocón con raíces y los anillos del tronco a la vista.
M["Corteza"] = function(s, p)
	local clara, oscura = hex(0xffcf92), hex(0xa65a2c)
	local tonos = { 0, 0, 0.1, 0.35, clara, clara, oscura, oscura, clara, clara, oscura, clara }
	local perfil = { { 0.4, 0 }, { 0.3, 0.16 }, { 0.27, 0.46 }, { 0.31, 0.72 }, { 0.27, 0.74 }, { 0.225, 0.71 }, { 0.215, 0.71 }, { 0.165, 0.7 }, { 0.155, 0.7 }, { 0.1, 0.7 }, { 0.09, 0.7 }, { 0, 0.69 } }
	s:torno(perfil, 13, p, { radio = function(j, i) return if j <= 4 then 1 + (if i % 2 == 0 then -0.13 else 0.07) + 0.05 * sin(i * 2.7) else 1 end, tono = function(j, i) return if j <= 4 then tonos[j] + (if i % 2 == 0 then -0.35 else 0.2) else tonos[j] end })
	for i = 0, 5 do
		local a = i * 1.05 + 0.3
		local d = V(sin(a), 0, cos(a))
		s:tubo({ d * 0.2 + UP * 0.24, d * 0.36 + UP * 0.1, d * (0.46 + 0.06 * (i % 2)) - UP * 0.02 }, { 0.1, 0.07, 0.02 }, 5, p, { tono = function(_, k) return if k == 1 then 0.35 else -0.1 end })
	end
	for i, b in { { 0.95, 0.5, 0.26 }, { 4.7, 0.42, 0.2 } } do -- hongos de repisa
		s:en(CFrame.new(0, b[2], 0) * A(0, b[1], 0) * C(0, 0, 0.27), 1, function()
			s:torno({ { 0.05, -0.05 }, { b[3] * 0.62, 0 }, { b[3] * 0.55, 0.035 }, { 0, 0.06 } }, 8, P(0x7a2c12, 0xffa04a, 0xfff0c0), {})
		end)
	end
	s:tubo({ V(-0.02, 0.705, 0.02), V(0.1, 0.71, 0.1), V(0.2, 0.74, 0.18), V(0.25, 0.7, 0.22), V(0.24, 0.42, 0.21) }, { 0.012, 0.016, 0.02, 0.02, 0 }, 4, nil, {})
end

-- Bolas de esporas con púas y poros encendidos.
M["Esporita"] = function(s, p)
	local tallo = P(0x7a3a2a, 0xffd6a0, 0xfff4d8)
	for i, b in { { 0.02, 0.66, 0, 0.27 }, { -0.31, 0.38, 0.1, 0.17 }, { 0.32, 0.42, 0.06, 0.18 }, { 0.12, 0.22, 0.29, 0.12 } } do
		local c, r = V(b[1], b[2], b[3]), b[4]
		s:tubo({ V(b[1] * 0.35, -0.04, b[3] * 0.4), V(b[1] * 0.75, b[2] * 0.45, b[3] * 0.8), c }, { 0.07 * r / 0.2, 0.045 * r / 0.2, 0.06 * r / 0.2 }, 6, tallo, {})
		s:bola(c, r, p, { fina = i == 1, tosco = 0.03 })
		for k, d in Taller.ICO do
			if i == 1 or k % 2 == 0 then
				s:cristal(c + d * (r * 0.86), d, r * 0.5, r * 0.34, 4, p, { hombro = 0.05, tono = function(j) return if j >= 2 then 0.7 else 0 end })
			end
		end
		for k = 1, (if i == 1 then 5 else 2) do
			local d = hacia(k * 1.25 - 0.9, 1.05 + 0.25 * (k % 2))
			s:bola(c + d * (r * 0.93), r * 0.17, nil, {})
		end
	end
end

-- Cañas de bambú de jade, cortadas al sesgo.
M["Jade"] = function(s, p)
	for i, b in { { -0.03, -0.04, 0.98, 0.115, 0.05, 1 }, { 0.2, 0.02, 0.74, 0.095, 0.16, 1.5 }, { -0.23, 0.04, 0.6, 0.09, 0.17, -1.6 }, { 0.08, 0.2, 0.42, 0.075, 0.14, 0.4 }, { -0.12, -0.2, 0.8, 0.08, 0.12, 3.4 } } do
		local d = hacia(b[6], b[5])
		local pts, radios, tonos = { V(b[1], -0.04, b[2]) }, { b[4] }, { 0 }
		local nudos = math.floor(b[3] / 0.24 + 0.5)
		for k = 1, nudos do
			local y = b[3] * k / nudos
			for _, e in { { -0.02, 0.92, 0 }, { 0, 1.22, 0.9 }, { 0.02, 0.92, 0 } } do
				if k < nudos or e[1] < 0 then
					table.insert(pts, V(b[1], 0, b[2]) + d * (y + e[1]))
					table.insert(radios, b[4] * e[2])
					table.insert(tonos, e[3])
				end
			end
		end
		table.insert(pts, V(b[1], 0, b[2]) + d * (b[3] + 0.1))
		table.insert(radios, { b[4] * 0.62, b[4] * 0.95 })
		table.insert(tonos, 0.6)
		s:tubo(pts, radios, 7, p, { tono = function(j, k) return tonos[j] + (if k % 7 == 2 then 0.35 else 0) end })
		if i <= 3 then
			for _, side in { -1, 1 } do
				local from = V(b[1], 0, b[2]) + d * (b[3] * 0.62)
				local out = V(side * 0.8, 0.35, 0.5).Unit
				s:tubo({ from, from + out * 0.13, from + out * 0.27 - UP * 0.05 }, { { 0.015, 0.01 }, { 0.045, 0.012 }, 0 }, 4, P(0x0b5a2c, 0x5fe06a, 0xe4ffa0), {})
			end
		end
	end
end

-- Setas de cristal violeta con las láminas encendidas (referencia).
local function seta(s, x, z, alto, R, p, tallo, lean)
	local top = V(x + lean, alto, z)
	s:tubo({ V(x, -0.05, z), V(x - lean * 0.3, alto * 0.4, z), V(x + lean * 0.5, alto * 0.75, z), top }, { R * 0.36, R * 0.24, R * 0.2, R * 0.27 }, 6, tallo, { tono = function(j, i) return if i % 2 == 0 then 0.3 else 0 end })
	s:en(C(top.X, alto, z) * A(0.1, 0, -lean * 0.9), 1, function()
		local h = R * 0.78
		s:torno({ { R * 0.3, -h * 0.05 }, { R * 0.96, -h * 0.16 }, { R * 1.02, h * 0.02 }, { R * 0.74, h * 0.55 }, { R * 0.32, h * 0.9 }, { 0, h } }, 8, p, { desfase = s:azar(0, 1), giro = 0.2, filo = 0.05 })
		s:torno({ { R * 0.9, -h * 0.175 }, { R * 0.24, -h * 0.08 } }, 8, nil, {})
		for i = 0, 7 do -- láminas
			local a = i / 8 * 2 * pi
			s:tubo({ V(sin(a) * R * 0.22, -h * 0.2, cos(a) * R * 0.22), V(sin(a) * R * 0.86, -h * 0.2, cos(a) * R * 0.86) }, { R * 0.025, R * 0.05 }, 3, p, {})
		end
		for i = 0, 3 do
			local a = i * 1.45 - 0.7
			s:bola(V(sin(a) * R * 0.72, h * (0.52 - 0.2 * (i % 2)), cos(a) * R * 0.72), R * (0.11 - 0.02 * (i % 2)), nil, {})
		end
	end)
end
M["Seta lunar"] = function(s, p)
	local tallo = P(0x7a5fc4, 0xe6d4ff, 0xffffff, 0.1)
	seta(s, 0, -0.05, 0.66, 0.4, p, tallo, 0.02)
	seta(s, -0.27, 0.15, 0.34, 0.22, p, tallo, -0.07)
	seta(s, 0.3, 0.12, 0.27, 0.18, p, tallo, 0.05)
end

------------------------------------------------------------------ 3 · ARRECIFE

-- Vieira de pie y una caracola delante.
M["Concha"] = function(s, p)
	local claro = { sombra = p.cara, cara = hex(0xfff0dc), luz = WHITE, contraste = 0.08 }
	s:en(C(-0.04, 0.02, -0.06) * A(-0.22, 0.12, 0.08), 1, function() vieira(s, 0.86, claro, p, 9) end)
	local pts = helice(2.6, 0.13, 0.01, 0, 0.36, 15, 0)
	local radios = {}
	for i = 1, #pts do
		radios[i] = 0.115 * (1 - (i - 1) / #pts) + 0.012
	end
	s:en(C(0.27, 0.13, 0.24) * A(0.3, 0, -1.05), 1, function()
		s:tubo(pts, radios, 6, p, { tono = function(j) return if j % 2 == 0 then hex(0xfff0dc) else 0.1 end })
	end)
	s:bola(V(-0.26, 0.05, 0.3), 0.07, claro, {})
	s:bola(V(-0.02, 0.12, 0.09), 0.075, nil, { fina = true })
end

-- Coral en abanico, con las puntas encendidas.
local function coral(s, desde: Vector3, d: Vector3, largo: number, r: number, n: number, p, luz: boolean?)
	local medio = desde + d * (largo * 0.55) + V(s:azar(-0.03, 0.03), 0, s:azar(-0.03, 0.03))
	local fin = desde + d * largo
	s:tubo({ desde - d * (r * 0.6), medio, fin }, { r, r * 0.8, r * (if n == 0 then 0.95 else 0.72) }, 5, p, { filo = 0.16, tono = function(j) return if n == 0 and j == 3 then 0.8 else 0 end })
	if n == 0 then
		if luz then
			s:bola(fin, r * 0.75, nil, {})
		end
		return
	end
	local giro = s:azar(-0.35, 0.35)
	for _, k in { -1, 1 } do
		local e = (d + V(k * s:azar(0.55, 0.8), 0.18, giro * k)).Unit
		coral(s, fin, e, largo * s:azar(0.62, 0.8), r * 0.7, n - 1, p, luz)
	end
	if n >= 2 then
		coral(s, medio, (d + V(giro * 2, 0.25, 0.75)).Unit, largo * 0.55, r * 0.6, 0, p, luz)
	end
end
M["Coral rosa"] = function(s, p)
	coral(s, V(0, 0, 0), V(0.05, 1, 0).Unit, 0.32, 0.115, 3, p, true)
	coral(s, V(-0.08, 0, 0.05), V(-0.75, 0.75, 0.2).Unit, 0.27, 0.09, 2, p, true)
	coral(s, V(0.08, 0, 0.05), V(0.8, 0.65, 0.25).Unit, 0.25, 0.085, 2, p, true)
end

-- Una ola a punto de romper, hecha de prismas.
M["Aguamarina"] = function(s, p)
	for fila = 0, 1 do
		for i = 0, 6 do
			local t = i / 6
			local x = -0.4 + t * 0.62
			local d = V(0.12 + t * t * 1.0, 1, (fila - 0.5) * 0.35).Unit
			local largo = (0.34 + 0.62 * sin(t * 2.0)) * (if fila == 1 then 0.78 else 1)
			s:cristal(V(x + fila * 0.05, -0.05, -0.08 + fila * 0.2), d, largo, 0.15, 6, p, { hombro = 0.74, filo = 0.14 })
		end
	end
	for i, b in { { 0.36, 0.72, 0.05, 0.05 }, { 0.46, 0.56, 0.1, 0.035 }, { 0.42, 0.86, -0.05, 0.03 }, { 0.3, 0.52, 0.18, 0.03 }, { 0.5, 0.7, 0, 0.022 } } do
		if i % 2 == 1 then
			s:bola(V(b[1], b[2], b[3]), b[4], nil, {})
		else
			octa(s, V(b[1], b[2], b[3]), b[4], b[4] * 1.6, p, {})
		end
	end
end

-- Gota de resina con un mosquito de hace millones de años.
M["Ámbar"] = function(s, p)
	local function gota(cf, k)
		s:en(cf, k, function()
			s:torno({ { 0.16, 0 }, { 0.33, 0.12 }, { 0.38, 0.33 }, { 0.3, 0.56 }, { 0.15, 0.76 }, { 0.055, 0.92 }, { 0, 1.02 } }, 9, p, { giro = 0.18, radio = function() return s:azar(0.94, 1.06) end, tono = function(j, i) return if (i + j * 2) % 7 == 0 then 0.7 elseif j <= 2 then -0.25 else 0.1 end })
		end)
	end
	gota(C(-0.03, -0.02, 0) * A(0, 0, -0.1), 1)
	gota(C(0.33, -0.02, 0.12) * A(0, 0, -0.32), 0.5)
	gota(C(-0.32, -0.02, 0.14) * A(0, 0, 0.3), 0.42)
	local bicho = P(0x2a0d04, 0x5a2408, 0xb05a1c, 0.08)
	s:en(C(0.0, 0.4, 0.365) * A(-0.18, 0, 0.5), 1, function()
		s:bola(V(0, 0, 0), 0.055, bicho, { estira = V(0.7, 1.9, 0.55) })
		s:bola(V(0, 0.125, 0.005), 0.035, bicho, {})
		s:tubo({ V(0, 0.14, 0.01), V(0, 0.22, 0.02) }, { 0.01, 0 }, 3, bicho, {})
		for i = -1, 1 do
			for _, k in { -1, 1 } do
				s:tubo({ V(0, i * 0.045, 0), V(k * 0.085, i * 0.06 + 0.03, 0.02), V(k * 0.135, i * 0.09 - 0.03, 0) }, { 0.012, 0.01, 0.004 }, 3, bicho, {})
			end
		end
		for _, k in { -1, 1 } do
			s:tubo({ V(0, 0.06, 0.02), V(k * 0.1, 0.12, 0.03), V(k * 0.17, 0.1, 0.02) }, { { 0.01, 0.006 }, { 0.04, 0.006 }, 0 }, 4, nil, { frente = V(0, 0, 1) })
		end
	end)
end

-- Ostra abierta con la perla rajada en oro y un coral que la guarda (referencia).
local function perla(s, c: Vector3, r: number)
	local nacar = P(0xa58bd8, 0xfbeeff, 0xffffff, 0.06)
	s:bola(c, r, nacar, { fina = true, tono = function(i) return if i % 3 == 0 then IRIS[i % 5 + 1]:Lerp(WHITE, 0.42) else 0.2 end })
	local pts = {}
	for i = 0, 6 do
		local t = -0.95 + i * 0.32
		pts[i + 1] = c + V(0.28 + 0.11 * (i % 2) - 0.03 * i, sin(t), cos(t) * 0.92).Unit * (r * 0.985)
	end
	s:tubo(pts, { r * 0.03, r * 0.09, r * 0.13, r * 0.1, r * 0.12, r * 0.07, 0 }, 4, ORO, {})
end
M["Perla gigante"] = function(s, p)
	local claro = { sombra = p.cara, cara = hex(0xffe9ff), luz = WHITE, contraste = 0.08 }
	s:en(C(0, 0.1, -0.24) * A(-0.42, 0, 0), 1, function() vieira(s, 0.86, p, claro, 9) end)
	s:en(C(0, 0.1, -0.2) * A(1.22, 0, 0), 1, function() vieira(s, 0.62, claro, p, 9) end)
	perla(s, V(0.03, 0.36, 0.07), 0.25)
	local rojo = P(0x7a1238, 0xff4a5e, 0xffc0a8)
	coral(s, V(-0.34, 0.02, 0.08), V(-0.12, 1, 0.12).Unit, 0.24, 0.05, 1, rojo, false)
	coral(s, V(0.36, 0.02, 0.1), V(0.2, 1, 0.12).Unit, 0.17, 0.042, 1, rojo, false)
end

------------------------------------------------------------------ 4 · CANTERA DE GRANITO

-- Piedras en equilibrio, moteadas.
M["Granito"] = function(s, p)
	local mota = { hex(0x2a2636), hex(0xf0b7a8), hex(0xffffff), hex(0xff8a4a) }
	local y = 0
	for i, b in { { 0.44, 0.34, 0 }, { 0.33, 0.27, 0.05 }, { 0.24, 0.21, -0.05 }, { 0.15, 0.16, 0.03 } } do
		local z = s:roca(V(b[3], y - 0.03, 0), b[1], b[2] + 0.03, b[1] * 0.9, p, { lados = 9, tosco = 0.07, perfil = { { 0.55, 0 }, { 0.97, 0.3 }, { 0.95, 0.68 }, { 0.5, 1 } }, ladera = 0.14 })
		for k = 1, 11 - i * 2 do -- motas incrustadas
			local fila = z.filas[2 + k % 2]
			local q, e = fila[(k * 5) % 9 + 1], fila[(k * 5 + 1) % 9 + 1]
			local cf, esc = s.cf, s.k
			s.cf, s.k = C(0, 0, 0), 1
			local color = mota[k % 4 + 1]
			octa(s, q:Lerp(e, 0.3 + 0.1 * (k % 4)), 0.035 * esc, 0.035 * esc, { sombra = color:Lerp(p.sombra, 0.4), cara = color, luz = WHITE, contraste = 0.1 }, {})
			s.cf, s.k = cf, esc
		end
		y += b[2] * 0.9
	end
end

-- Erizo de hierro imantado, con óxido encendido entre las púas.
M["Hierro"] = function(s, p)
	local c = V(0, 0.36, 0)
	s:bola(c, 0.255, nil, { fina = false })
	s:bola(c, 0.25, P(0x5a2410, 0xb5562a, 0xffa050), { fina = true, tosco = 0.05 })
	for i, d in reparto(30, 1.5) do
		local largo = 0.42 - 0.2 * (i / 30)
		s:cristal(c + d * 0.2, d, largo, 0.13, 4, p, { hombro = 0.08, pie = 0.9, filo = 0.16 })
	end
end

-- Ramas de plata como helechos de escarcha metálica.
M["Plata"] = function(s, p)
	local function fronda(cf, k)
		s:en(cf, k, function()
			s:tubo({ V(0, -0.05, 0), V(0, 0.45, 0.02), V(0, 1, 0) }, { 0.05, 0.036, 0 }, 4, p, { filo = 0.2 })
			for i = 1, 8 do
				local y = 0.12 + i * 0.09
				local largo = 0.34 * (1 - i / 10.5) * (if i % 2 == 0 then 1 else 0.82)
				for _, side in { -1, 1 } do
					local d = V(side * 0.82, 0.57, 0.08)
					s:tubo({ V(0, y, 0), V(0, y, 0) + d * (largo * 0.6), V(0, y, 0) + d * largo }, { { 0.026, 0.022 }, { 0.05, 0.022 }, 0 }, 4, p, { frente = V(0, 0, 1), tono = function(j) return if j == 2 then 0.4 else 0 end })
				end
			end
		end)
	end
	fronda(C(0, 0, -0.05) * A(-0.06, 0.1, 0), 1)
	fronda(C(-0.12, 0, 0.08) * A(0.05, 0.45, 0.5), 0.72)
	fronda(C(0.12, 0, 0.08) * A(0.05, -0.45, -0.5), 0.66)
	s:bola(V(0, 0.08, 0.1), 0.07, nil, {})
end

-- Discos de malaquita pulida, como dianas verdes.
M["Malaquita"] = function(s, p)
	local oscuro, claro = hex(0x04583f), hex(0x5cf0a0)
	local col = { claro, oscuro, p.cara, oscuro, claro, oscuro }
	s:roca(V(0, 0, -0.12), 0.4, 0.5, 0.26, p, { lados = 8 })
	for _, d in { { -0.1, 0.58, 0.0, 0.36, 0.12, 0.1 }, { 0.26, 0.36, 0.12, 0.25, -0.3, 0.1 }, { -0.28, 0.24, 0.2, 0.2, 0.35, -0.1 }, { 0.2, 0.78, -0.08, 0.2, -0.2, 0 } } do
		s:en(C(d[1], d[2], d[3]) * A(-0.2, -d[5], 0), 1, function()
			diana(s, d[4], 0.07, p, col, 13, 0.05)
			s:bola(V(0, 0, 0.09), d[4] * 0.12, nil, {})
		end)
	end
end

-- Un brillante enorme clavado de punta.
M["Diamante"] = function(s, p)
	s:en(C(0, 0.0, 0) * A(0.24, 0, -0.2), 1.04, function()
		s:torno({ { 0, 0 }, { 0.25, 0.28 }, { 0.48, 0.57 }, { 0.475, 0.61 }, { 0.39, 0.74 }, { 0.27, 0.83 } }, 8, p, { giro = pi / 8, diag = true, filo = 0.06, tono = function(j, i)
			return if (i * 3 + j) % 7 == 0 then IRIS[(i + j) % 5 + 1]:Lerp(WHITE, 0.35) elseif (i + j) % 3 == 0 then 0.55 elseif (i + j) % 4 == 1 then -0.4 else 0.1 end })
	end)
	for i, a in { 0.6, 2.5, 4.4 } do
		s:cristal(V(sin(a) * 0.28, -0.03, cos(a) * 0.28), hacia(a, 0.55), 0.3 - i * 0.03, 0.1, 5, p, { filo = 0.12 })
	end
	for i = 0, 4 do
		local a = i * 1.3 + 0.3
		octa(s, V(sin(a) * 0.5, 0.72 + 0.16 * sin(i * 2.3), cos(a) * 0.4), 0.016, 0.055, nil, {})
	end
end

------------------------------------------------------------------ 5 · GRUTA DE AMATISTA

-- Estallido de puntas moradas.
M["Amatista"] = function(s, p)
	for i, d in reparto(19, 1.0) do
		local largo = 0.88 - 0.34 * (i / 19) + 0.12 * sin(i * 2.7)
		s:cristal(V(d.X * 0.1, -0.04, d.Z * 0.1), d, largo, 0.17 - 0.03 * (i % 3), 6, p, { hombro = 0.74, pie = 0.55, filo = 0.12, tono = function(j) return if j == 1 then -0.35 elseif j == 3 then 0.6 else 0 end })
	end
	s:bola(V(0, 0.1, 0), 0.15, nil, {})
end

-- Octaedros que se atraviesan, del turquesa al violeta.
M["Fluorita"] = function(s, p)
	local violeta = hex(0x9a5cff)
	local bandas = { violeta:Lerp(p.sombra, 0.4), p.cara:Lerp(violeta, 0.5), violeta, violeta, p.cara, p.cara, violeta, violeta, hex(0xc8fff6), WHITE }
	local function octa(_, _, r, alto, _, _)
		local filas = {}
		for j, h in { -1, 0, 0.04, 0.17, 0.18, 0.42, 0.43, 0.6, 0.61, 1 } do
			local q = r * (1 - math.abs(h)) * (if j == 5 or j == 6 or j == 9 then 0.985 else 1)
			filas[j] = if q < 1e-3 then { V(0, h * alto, 0) } else Taller.aro(4, q, q, h * alto, 0)
		end
		s:anillos(filas, p, { tono = function(j) return bandas[j] end })
	end
	local tono
	s:en(C(-0.03, 0.5, 0) * A(0.08, 0.3, 0.12), 1, function() octa(s, V(0, 0, 0), 0.4, 0.5, p, { giro = 0, filo = 0.05, tono = tono }) end)
	s:en(C(0.3, 0.28, 0.16) * A(0.2, 0.7, -0.35), 1, function() octa(s, V(0, 0, 0), 0.22, 0.29, p, { giro = 0, filo = 0.07, tono = tono }) end)
	s:en(C(-0.32, 0.23, 0.14) * A(-0.1, 0.2, 0.4), 1, function() octa(s, V(0, 0, 0), 0.18, 0.24, p, { giro = 0, filo = 0.07, tono = tono }) end)
	s:en(C(0.17, 0.72, -0.16) * A(0, 0.4, -0.3), 1, function() octa(s, V(0, 0, 0), 0.17, 0.23, p, { giro = 0, filo = 0.07, tono = tono }) end)
	s:bola(V(0.1, 0.1, 0.22), 0.07, nil, {})
end

-- Torre de cuarzo con fantasmas de luz dentro.
M["Cuarzo"] = function(s, p)
	local z = s:cristal(V(0, -0.05, -0.03), V(0.04, 1, 0), 1.12, 0.36, 6, p, { hombro = 0.76, pie = 0.95, filo = 0.1, desfase = 0.26 })
	for k = 1, 3 do -- galones encendidos en las caras de delante
		for i = 1, 6 do
			local l, u = z.filas[1], z.filas[2]
			local e = i % 6 + 1
			local y = 0.2 + k * 0.2
			local a, b = l[i]:Lerp(u[i], y - 0.06), l[e]:Lerp(u[e], y - 0.06)
			local m = l[i]:Lerp(l[e], 0.5):Lerp(u[i]:Lerp(u[e], 0.5), y)
			local cf, esc = s.cf, s.k
			s.cf, s.k = C(0, 0, 0), 1
			s:tubo({ a, m, b }, { 0.008 * esc, 0.013 * esc, 0.008 * esc }, 3, nil, {})
			s.cf, s.k = cf, esc
		end
	end
	for _, c in { { 0.27, 0.1, 0.56, 0.17 }, { -0.26, 0.08, 0.66, 0.18 }, { 0.12, 0.27, 0.36, 0.13 }, { -0.14, 0.26, 0.28, 0.12 }, { 0.2, -0.22, 0.74, 0.17 }, { -0.16, -0.24, 0.5, 0.15 } } do
		s:cristal(V(c[1], -0.05, c[2]), V(c[1] * 0.12, 1, c[2] * 0.12), c[3], c[4], 6, p, { hombro = 0.76, pie = 0.95, filo = 0.12 })
	end
end

-- Geoda de ágata azul con cristales que flotan delante (referencia).
M["Zafiro"] = function(s, p)
	s:en(C(0, 0.46, -0.06) * A(-0.16, 0, 0), 1, function()
		local _, r = cuenco(s, 0.5, P(0x232a44, 0x6d7690, 0xbcc8e0), { hex(0x3fe0ff), hex(0x1a34c0), hex(0x9cc4ff), hex(0x3a2fd0), hex(0xd9b8ff) }, hex(0x121878), 22)
		for i = 0, 12 do
			local a = i / 13 * 2 * pi
			local d = V(cos(a), sin(a), 0)
			s:cristal(d * r + V(0, 0, -0.04), (d * -1 + V(0, 0, 0.7)).Unit, 0.13 + 0.05 * (i % 2), 0.08, 4, p, { hombro = 0.4 })
		end
		s:bola(V(0, 0, -0.14), 0.08, nil, {})
	end)
	local palido = { sombra = hex(0x4f8cff), cara = hex(0xc4e4ff), luz = WHITE, contraste = 0.22 }
	for _, c in { { 0.24, 0.72, 0.2, 0.62, 0.2, 0.14 }, { -0.25, 0.27, 0.27, 0.46, 0.17, -0.16 }, { 0.3, 0.22, 0.28, 0.36, 0.14, -0.5 } } do
		local d = V(sin(c[6]), cos(c[6]), 0.1).Unit
		s:cristal(V(c[1], c[2], c[3]) - d * (c[4] / 2), d, c[4], c[5] * 1.1, 6, palido, { doble = true, hombro = 0.62, filo = 0.12, tono = function(j, i) return if i % 2 == 0 then 0.45 else 0.05 end })
	end
end

-- Huevo de ópalo saliendo de su cáscara.
M["Ópalo"] = function(s, p)
	s:en(C(0, 0.02, 0) * A(0.06, 0, -0.1), 1, function()
		s:torno({ { 0.1, 0 }, { 0.3, 0.14 }, { 0.38, 0.36 }, { 0.33, 0.62 }, { 0.2, 0.84 }, { 0, 0.98 } }, 11, p, { giro = 0.28, tono = function(j, i)
			return IRIS[(i * 7 + j * 3) % 6 + 1]:Lerp(p.cara, if (i + j) % 2 == 0 then 0.15 else 0.5) end })
	end)
	local fuera = P(0x2a1f4c, 0x6a5a9c, 0xb8a8ec)
	for i = 0, 9 do -- cáscara rota
		local a, b = i / 10 * 2 * pi, (i + 1.05) / 10 * 2 * pi
		local m = (a + b) / 2
		local alto = 0.4 + 0.16 * (i % 2) - 0.12 * cos(m) + s:azar(-0.04, 0.04)
		s:tubo({ V(sin(m) * 0.2, -0.04, cos(m) * 0.2), V(sin(m) * 0.41, alto * 0.45, cos(m) * 0.41), V(sin(m) * 0.45, alto, cos(m) * 0.45) }, { { 0.09, 0.05 }, { 0.145, 0.05 }, { 0.03, 0.02 } }, 4, fuera, { frente = V(sin(m), 0.3, cos(m)) })
	end
	for i = 0, 2 do
		local a = i * 2.1 + 0.5
		s:tubo({ V(sin(a) * 0.38, 0.12, cos(a) * 0.38), V(sin(a + 0.12) * 0.46, 0.24, cos(a + 0.12) * 0.46), V(sin(a - 0.05) * 0.475, 0.4, cos(a - 0.05) * 0.475) }, { 0.012, 0.018, 0 }, 4, nil, {})
	end
end

------------------------------------------------------------------ 6 · MINA VIEJA

-- Láminas de estaño onduladas, unas sobre otras.
M["Estaño"] = function(s, p)
	for i = 0, 5 do
		local w = 0.44 - 0.045 * math.abs(i - 1.5)
		local pts, y = {}, 0.05 + i * 0.145
		for k = 0, 8 do
			local x = -w + k / 8 * 2 * w
			pts[k + 1] = V(x, y + 0.055 * sin(k * 1.57 + i * 1.3) + 0.02 * i * (k / 8 - 0.5), 0)
		end
		s:en(CFrame.new(0, 0, 0) * A(0, i * 0.22 - 0.5, 0), 1, function()
			s:tubo(pts, { { 0.24 + 0.05 * (i % 2), 0.03 }, { 0.3, 0.034 }, { 0.3, 0.034 }, { 0.3, 0.034 }, { 0.3, 0.034 }, { 0.3, 0.034 }, { 0.3, 0.034 }, { 0.3, 0.034 }, { 0.24, 0.028 } }, 4, p, { frente = UP, desfase = pi / 4, tono = function(j) return if j % 4 == 2 then 0.6 elseif j % 4 == 0 then -0.35 else 0.05 end })
		end)
	end
	s:tubo({ V(-0.3, 0.4, 0.22), V(-0.05, 0.36, 0.32), V(0.2, 0.42, 0.28) }, { 0, 0.018, 0 }, 4, nil, {})
end

-- Pirámide de balas de plomo.
M["Plomo"] = function(s, p)
	local r = 0.215
	for i = 0, 2 do
		local a = i * 2 * pi / 3 + 0.52
		s:bola(V(sin(a) * r * 1.16, r * 0.9, cos(a) * r * 1.16), r, p, { fina = true })
	end
	s:bola(V(0, r * 2.5, 0), r, p, { fina = true })
	s:en(C(0, r * 2.5, 0) * A(0.3, 0, 0.5), 1, function()
		s:torno({ { r * 0.98, -0.02 }, { r * 1.04, 0 }, { r * 0.98, 0.02 } }, 12, P(0x3a2f5c, 0xb59be0, 0xffffff), { abierto = true })
	end)
	for i = 0, 2 do -- remaches y juntas encendidas
		local a = i * 2 * pi / 3 + 0.52 + pi / 3
		s:bola(V(sin(a) * 0.17, r * 1.1, cos(a) * 0.17), 0.07, nil, {})
	end
	s:bola(V(0.36, 0.09, 0.2), 0.1, p, { fina = false })
	s:bola(V(-0.38, 0.07, 0.17), 0.08, p, { fina = false })
end

-- Dodecaedros dorados: la forma de verdad de la pirita, sin un solo cubo.
local function dodeca(s, c: Vector3, r: number, p, giro)
	local ico, caras = Taller.ICO, Taller.CARAS
	local mid = {}
	for i, f in caras do
		mid[i] = giro * (((ico[f[1]] + ico[f[2]] + ico[f[3]]) / 3).Unit)
	end
	local z = s:pieza(p)
	for v, d in ico do
		local n = giro * d
		local ring = {}
		for i, f in caras do
			if f[1] == v or f[2] == v or f[3] == v then
				table.insert(ring, mid[i])
			end
		end
		local u = (ring[1] - n * ring[1]:Dot(n)).Unit
		local w = n:Cross(u)
		table.sort(ring, function(a, b) return math.atan2(a:Dot(w), a:Dot(u)) < math.atan2(b:Dot(w), b:Dot(u)) end)
		local centro = s:punto(c + n * (r * 0.8))
		for i = 1, 5 do
			local a, b = ring[i], ring[i % 5 + 1]
			local ia, ib = n * 0.8 + (a - n * 0.795) * 0.8, n * 0.8 + (b - n * 0.795) * 0.8
			local A1, B1, A2, B2 = s:punto(c + a * r), s:punto(c + b * r), s:punto(c + ia * (r * 1.02)), s:punto(c + ib * (r * 1.02))
			local t = 0.12 * ((v * 3) % 4) - 0.1
			Taller.tri(z, A1, B1, B2, 0.75, 0.75, 0.45)
			Taller.tri(z, A1, B2, A2, 0.75, 0.45, 0.45)
			Taller.tri(z, A2, B2, centro, t, t, t + 0.12)
		end
	end
end
M["Pirita"] = function(s, p)
	dodeca(s, V(-0.03, 0.46, -0.02), 0.4, p, A(0.3, 0.4, 0.1))
	dodeca(s, V(0.3, 0.23, 0.18), 0.22, p, A(0.9, 0.1, 0.5))
	dodeca(s, V(-0.34, 0.2, 0.15), 0.19, p, A(0.2, 1.1, 0.7))
	dodeca(s, V(0.12, 0.88, -0.08), 0.15, p, A(0.6, 0.4, 0.2))
	s:bola(V(0.12, 0.2, 0.3), 0.05, nil, {})
end

-- Granada abierta llena de granos.
M["Granate"] = function(s, p)
	local c = V(0, 0.42, 0)
	s:torno({ { 0.14, 0.02 }, { 0.36, 0.17 }, { 0.43, 0.42 }, { 0.34, 0.68 }, { 0.12, 0.82 } }, 11, p, { radio = function() return s:azar(0.95, 1.05) end })
	for i = 0, 5 do -- corona
		local a = i / 6 * 2 * pi
		s:tubo({ V(sin(a) * 0.07, 0.78, cos(a) * 0.07), V(sin(a) * 0.1, 0.9, cos(a) * 0.1), V(sin(a) * 0.19, 1.0, cos(a) * 0.19) }, { { 0.05, 0.02 }, { 0.05, 0.02 }, 0 }, 4, p, { frente = V(sin(a), 0, cos(a)) })
	end
	local cont = {}
	for i = 0, 13 do
		local a = i / 14 * 2 * pi
		cont[i + 1] = { cos(a) * (0.2 + 0.035 * (i % 2)), sin(a) * (0.27 + 0.04 * (i % 2)) }
	end
	s:en(C(0, 0.43, 0.36) * A(-0.05, 0, 0.2), 1, function()
		s:placa(cont, 0.12, 0.03, P(0xb0602c, 0xffd9a0, 0xfff6dc), {})
		for i = 0, 15 do
			local r, a = 0.05 * math.sqrt(i) , i * 2.4
			local at = V(cos(a) * r * 0.82, sin(a) * r * 1.15, 0.075 - r * 0.1)
			if i % 4 == 1 then
				s:bola(at, 0.05, nil, {})
			else
				s:bola(at, 0.052, P(0x8a0626, 0xff2a55, 0xffb0b8, 0.2), {})
			end
		end
	end)
	for i, b in { { 0.33, 0.05, 0.27 }, { -0.36, 0.05, 0.22 }, { 0.42, 0.04, 0.12 } } do
		s:bola(V(b[1], b[2], b[3]), 0.05, P(0x8a0626, 0xff2a55, 0xffb0b8, 0.2), {})
	end
end

-- Pilas de monedas antiguas y una grande de pie con una estrella.
M["Oro antiguo"] = function(s, p)
	local function moneda(cf, r, g, adorno)
		s:en(cf, 1, function()
			s:torno({ { r * 0.9, -g }, { r, -g * 0.6 }, { r, g * 0.6 }, { r * 0.9, g }, { r * 0.82, g * 0.7 } }, 12, p, { tono = function(j) return if j == 4 then 0.9 elseif j == 5 then -0.15 else 0 end })
			if adorno then
				s:en(C(0, g, 0) * A(-pi / 2, 0, 0), 1, function()
					s:placa(Taller.estrella(5, r * 0.6, r * 0.27), g * 1.6, g * 0.3, ORO, {})
				end)
			end
		end)
	end
	for pila, d in { { -0.24, -0.06, 7, 0.19 }, { 0.26, -0.1, 5, 0.18 }, { 0.02, -0.22, 9, 0.18 }, { 0.3, 0.2, 2, 0.16 }, { -0.28, 0.24, 3, 0.15 } } do
		local filas = {}
		for i = 0, d[3] - 1 do
			table.insert(filas, C(d[1] + 0.025 * sin(i * 2.3 + pila), 0.035 + i * 0.075, d[2] + 0.025 * cos(i * 1.9)))
		end
		local perfil, sitio = {}, {}
		for i, cf in filas do
			for _, e in { { 0.92, -0.034, -0.4 }, { 1, -0.02, 0 }, { 1, 0.02, 0.2 }, { 0.92, 0.034, 0.9 } } do
				table.insert(perfil, { e[1] * d[4], cf.Position.Y + e[2], e[3] })
				table.insert(sitio, cf.Position)
			end
		end
		local rows = {}
		for j, e in perfil do
			rows[j] = Taller.aro(10, e[1], e[1], e[2], 0)
			for k, q in rows[j] do
				rows[j][k] = q + V(sitio[j].X, 0, sitio[j].Z)
			end
		end
		s:anillos(rows, p, { tono = function(j) return perfil[j][3] end })
		s:en(filas[#filas] * C(0, 0.034, 0) * A(-pi / 2, 0, 0), 1, function()
			s:placa(Taller.estrella(5, d[4] * 0.62, d[4] * 0.28), 0.03, 0.006, ORO, {})
		end)
	end
	moneda(C(0.02, 0.33, 0.13) * A(1.2, 0, 0) * A(0, 0.3, 0), 0.3, 0.05, true)
	s:cristal(V(-0.12, 0.52, -0.05), V(0.1, 1, 0), 0.2, 0.09, 6, nil, { doble = true })
end

------------------------------------------------------------------ 7 · PICO HELADO

-- Copo de nieve de pie, con el corazón encendido.
M["Escarcha"] = function(s, p)
	s:en(C(0, 0.52, 0) * A(-0.12, 0.2, 0.12), 1, function()
		for i = 0, 5 do
			local a = i / 6 * 2 * pi
			local d = V(sin(a), cos(a), 0)
			local e = V(cos(a), -sin(a), 0)
			s:tubo({ d * 0.06, d * 0.34, d * 0.5 }, { { 0.045, 0.05 }, { 0.05, 0.045 }, 0 }, 4, p, { frente = V(0, 0, 1), filo = 0.2 })
			for n, k in { 0.2, 0.34 } do
				for _, side in { -1, 1 } do
					local b = (d * 0.62 + e * (side * 0.78)).Unit
					s:tubo({ d * k, d * k + b * (0.13 / n ^ 0.3), d * k + b * (0.21 / n ^ 0.4) }, { { 0.028, 0.034 }, { 0.036, 0.03 }, 0 }, 4, p, { frente = V(0, 0, 1), tono = function(j) return if j == 2 then 0.5 else 0.1 end })
				end
			end
			s:tubo({ d * 0.1 + V(0, 0, 0.045), d * 0.36 + V(0, 0, 0.044) }, { 0.014, 0.008 }, 3, nil, {})
		end
		s:placa(Taller.poligono(6, 0.13, pi / 6), 0.13, 0.04, p, {})
		s:bola(V(0, 0, 0.07), 0.05, nil, {})
	end)
	s:cristal(V(-0.2, -0.03, 0.1), V(-0.5, 1, 0.2), 0.3, 0.13, 6, p, { filo = 0.12 })
	s:cristal(V(0.2, -0.03, 0.12), V(0.55, 1, 0.2), 0.25, 0.12, 6, p, { filo = 0.12 })
end

-- Cuernos de cobalto retorcidos.
M["Cobalto"] = function(s, p)
	for i, b in { { 0, -0.03, 1.05, 0.2, 0, 0 }, { 0.22, 0.04, 0.72, 0.15, 0.35, 1.35 }, { -0.23, 0.05, 0.62, 0.15, 0.38, -1.3 }, { 0.05, 0.22, 0.4, 0.11, 0.4, 0.2 } } do
		local d = hacia(b[6], b[5])
		local pts, radios = {}, {}
		for k = 0, 9 do
			pts[k + 1] = V(b[1], -0.05, b[2]) + d * (b[3] * k / 9)
			radios[k + 1] = b[4] * (1 - (k / 9) ^ 1.3)
		end
		local z = s:tubo(pts, radios, 8, p, { giro = 0.34, perfil = function(k) return if k % 2 == 0 then 0.58 else 1.08 end, tono = function(j, k) return if k % 2 == 1 then 0.6 else -0.3 end })
		if i <= 3 then
			s:veta(z, { { 1, 4 }, { 2, 4 }, { 3, 4 }, { 4, 4 }, { 5, 4 }, { 6, 4 }, { 7, 4 } }, 0.014)
		end
	end
end

-- Gota tallada de topacio, sujeta por garras de hielo.
M["Topacio azul"] = function(s, p)
	s:en(C(0, 0.06, 0) * A(-0.06, 0.2, 0.06), 1, function()
		s:torno({ { 0.06, 0 }, { 0.26, 0.12 }, { 0.39, 0.33 }, { 0.36, 0.5 }, { 0.2, 0.75 }, { 0, 1 } }, 9, p, { giro = 0.349, diag = true, plano = 0.8, filo = 0.05, tono = function(j, i) return if (i + j) % 3 == 0 then 0.6 elseif (i * 2 + j) % 5 == 0 then -0.45 else 0.1 end })
	end)
	for i = 0, 4 do
		local a = i / 5 * 2 * pi + 0.63
		local d = V(sin(a), 0, cos(a))
		s:tubo({ d * 0.2 - UP * 0.04, d * 0.4 + UP * 0.1, d * 0.43 + UP * 0.3, d * 0.31 + UP * 0.46 }, { 0.07, 0.06, 0.045, 0 }, 5, P(0x4f86bd, 0xd4f0ff, 0xffffff), {})
	end
	for i = 0, 3 do
		local a = i * 1.57 + 0.3
		octa(s, V(sin(a) * 0.42, 0.74 + 0.12 * sin(i * 2.6), cos(a) * 0.36), 0.017, 0.055, nil, {})
	end
end

-- Pagoda de platino: platos de seis lados que se estrechan.
M["Platino"] = function(s, p)
	local perfil, tonos = {}, {}
	for i = 0, 4 do
		local r, y = 0.44 - i * 0.082, i * 0.185
		for _, e in { { r * 0.45, y, -0.5 }, { r, y + 0.075, 0.1 }, { r * 0.97, y + 0.105, 0.9 }, { r * 0.42, y + 0.15, 0.2 } } do
			table.insert(perfil, { e[1], e[2] })
			table.insert(tonos, e[3])
		end
	end
	table.insert(perfil, { 0, 1.05 })
	table.insert(tonos, 0.8)
	s:en(CFrame.new(0, 0, 0) * A(0.05, 0.2, -0.05), 1, function()
		s:torno(perfil, 6, p, { filo = 0.06, tono = function(j) return tonos[j] end })
		for i = 0, 3 do
			local r, y = 0.44 - i * 0.082, i * 0.185
			s:torno({ { r * 0.52, y + 0.155 }, { r * 0.52, y + 0.18 } }, 6, nil, { abierto = true })
		end
	end)
end

-- Corazón de hielo preso entre carámbanos.
M["Corazón helado"] = function(s, p)
	s:en(C(0, 0.55, 0.02) * A(-0.08, 0.12, 0.1), 1, function()
		gema(s, corazon(0.42, 18), 0.19, p, 0.4)
		gema(s, corazon(0.155, 12), 0.225, nil, 0.6)
	end)
	local hielo = P(0x3f8fd0, 0xc8f4ff, 0xffffff)
	for i, b in { { -0.36, 0.0, 0.62, 0.14, -0.12 }, { 0.37, -0.02, 0.72, 0.14, 0.1 }, { -0.22, 0.2, 0.3, 0.12, -0.2 }, { 0.2, 0.22, 0.26, 0.11, 0.25 }, { -0.16, -0.22, 0.85, 0.16, -0.08 }, { 0.17, -0.24, 0.6, 0.14, 0.14 } } do
		s:cristal(V(b[1], -0.05, b[2]), V(b[5], 1, 0), b[3], b[4], 5, hielo, { hombro = 0.35, filo = 0.12 })
	end
end

------------------------------------------------------------------ 8 · VOLCÁN

-- Garras de obsidiana.
M["Obsidiana"] = function(s, p)
	for i, b in { { 0, -0.06, 1.0, 0.17, 1.2 }, { -0.18, 0.08, 0.72, 0.14, -1.35 }, { 0.2, 0.1, 0.56, 0.13, 1.0 }, { 0.05, 0.22, 0.38, 0.11, -0.4 }, { -0.08, -0.22, 0.86, 0.14, -2.0 } } do
		local d = V(sin(b[5]), 0, cos(b[5]))
		local h = b[3]
		local at = V(b[1], -0.05, b[2])
		local z = s:tubo({ at, at + d * (-0.05 * h) + UP * (h * 0.3), at + d * (0.02 * h) + UP * (h * 0.62), at + d * (0.16 * h) + UP * (h * 0.87), at + d * (0.36 * h) + UP * h },
			{ { b[4] * 0.7, b[4] * 0.5 }, { b[4], b[4] * 0.62 }, { b[4] * 0.82, b[4] * 0.5 }, { b[4] * 0.45, b[4] * 0.3 }, 0 }, 4, p, { frente = d, filo = 0.12, tono = function(j, k) return if k == 2 then 0.55 elseif k == 4 then -0.25 else 0 end })
		s:veta(z, { { 1, 3 }, { 2, 3 }, { 3, 3 }, { 4, 3 } }, 0.013)
	end
end

-- Chimenea de azufre con la boca encendida.
M["Azufre"] = function(s, p)
	local roca = P(0x3a1c14, 0x8a5a3a, 0xd8a860)
	local z = s:torno({ { 0.42, -0.02 }, { 0.32, 0.2 }, { 0.2, 0.48 }, { 0.17, 0.66 }, { 0.22, 0.8 }, { 0.15, 0.82 }, { 0.1, 0.66 } }, 9, roca, { giro = 0.15, radio = function(j, i) return if j <= 5 then 1 + 0.12 * sin(i * 3.1 + j) else 1 end, tono = function(j) return if j >= 5 then 0.5 else 0 end })
	s:torno({ { 0.12, 0.7 }, { 0.11, 0.75 } }, 8, nil, {})
	for i = 0, 17 do -- costra de cristales amarillos
		local a, y = i * 2.4, 0.06 + 0.73 * ((i * 7) % 18) / 18
		local r = 0.38 * (1 - y) ^ 1.25 + 0.15
		local q = 0.05 + 0.045 * ((i * 5) % 4) / 3
		octa(s, V(sin(a) * r, y, cos(a) * r), q, q * 1.5, p, { filo = 0.15 })
	end
	for i = 0, 2 do -- vapor
		s:bola(V(0.05 * sin(i * 2), 0.92 + i * 0.09, 0.03 * i), 0.055 - 0.012 * i, p, { tosco = 0.1, tono = function() return 0.7 end })
	end
	s:veta(z, { { 1, 1 }, { 2, 1 }, { 3, 1 }, { 4, 9 } }, 0.02)
end

-- Llama de rubí: pétalos afilados que se cierran.
M["Rubí"] = function(s, p)
	s:cristal(V(0, -0.02, 0), UP, 1.05, 0.26, 6, p, { hombro = 0.55, filo = 0.12, tono = function(j) return if j == 3 then 0.7 else 0.1 end })
	for i = 0, 7 do
		local a = i / 8 * 2 * pi + 0.2
		local d = V(sin(a), 0, cos(a))
		local h = 0.8 - 0.26 * (i % 2) - 0.1 * (0.5 + 0.5 * cos(a))
		s:tubo({ d * 0.08 - UP * 0.04, d * (0.3 + 0.06 * (i % 2)) + UP * (h * 0.35), d * (0.29 + 0.08 * (i % 2)) + UP * (h * 0.7), d * (0.15 + 0.13 * (i % 2)) + UP * h },
			{ { 0.07, 0.05 }, { 0.12, 0.055 }, { 0.08, 0.04 }, 0 }, 4, p, { frente = d, filo = 0.14, tono = function(j, k) return if k == 1 then 0.35 elseif j == 1 then -0.3 else 0 end })
	end
	s:bola(V(0, 0.2, 0), 0.17, nil, {})
end

-- Bola de magma con la corteza partida en placas.
M["Magmita"] = function(s, p)
	local c = V(0, 0.44, 0)
	s:bola(c, 0.335, nil, { fina = true })
	local ico, caras = Taller.ICO, Taller.CARAS
	local giro = A(0.35, 0.3, 0.1)
	for i, f in caras do
		local a, b, e = giro * ico[f[1]], giro * ico[f[2]], giro * ico[f[3]]
		local m = (a + b + e) / 3
		local k = 0.8 + 0.07 * (i % 3)
		local r = 0.43 + 0.03 * ((i * 7) % 4) / 3
		local z = s:pieza(p)
		local out, inn = {}, {}
		for n, v in { a, b, e } do
			out[n] = s:punto(c + (m + (v - m) * k) * r)
			inn[n] = s:punto(c + (m + (v - m) * k) * 0.3)
		end
		local top = s:punto(c + m.Unit * (r * 0.99))
		for n = 1, 3 do
			local q = n % 3 + 1
			Taller.tri(z, out[n], out[q], top, 0.1, 0.1, 0.35)
			Taller.tri(z, inn[n], inn[q], out[q], -0.3, -0.3, 0.75)
			Taller.tri(z, inn[n], out[q], out[n], -0.3, 0.75, 0.75)
		end
	end
	for i, a in { 0.5, 1.9, 3.6, 5.1 } do -- goterones
		s:tubo({ V(sin(a) * 0.2, 0.16, cos(a) * 0.2), V(sin(a) * 0.3, 0.05, cos(a) * 0.3), V(sin(a) * 0.4, -0.02, cos(a) * 0.4) }, { 0.05, 0.045, 0.02 }, 5, nil, {})
	end
end

-- Corazón de lava: corteza negra que se abre y llamas arriba.
M["Corazón de lava"] = function(s, p)
	s:en(C(0, 0.5, 0) * A(-0.08, -0.1, -0.08), 1, function()
		local cont = corazon(0.4, 18)
		gema(s, cont, 0.18, p, 0.45)
		local negra = P(0x14080c, 0x43242a, 0xa04a3c, 0.1)
		for i = 0, 7 do -- placas de corteza sobre el corazón
			local a = i * 2.4 + 0.4
			local r = 0.06 + 0.07 * math.sqrt(i)
			local x, y = cos(a) * r, sin(a) * r * 0.8 - 0.02
			s:en(C(x, y, 0.185 - r * r * 0.75) * A(-y * 1.1, x * 1.1, i), 1, function()
				s:placa(Taller.poligono(5, 0.078 + 0.014 * (i % 3), i), 0.07, 0.02, negra, {})
			end)
		end
		for i, b in { { -0.2, 0.2, 0.34, -0.05 }, { -0.03, 0.06, 0.56, 0.03 }, { 0.16, 0.2, 0.4, 0.05 }, { 0.06, 0.1, 0.4, 0.07 }, { -0.12, 0.12, 0.42, -0.06 }, { 0.28, 0.16, 0.26, 0.09 } } do
			s:tubo({ V(b[1], b[2], -0.02), V(b[1] + b[4] * 0.2, b[2] + b[3] * 0.4, -0.02), V(b[1] + b[4] * 0.9, b[2] + b[3] * 0.72, -0.02), V(b[1] + b[4] * 0.6, b[2] + b[3], -0.02) }, { { 0.07, 0.06 }, { 0.085, 0.06 }, { 0.05, 0.04 }, 0 }, 5, if i % 2 == 0 then nil else p, { frente = V(0, 0, 1), tono = function(j) return if j >= 3 then 0.9 else 0.35 end })
		end
	end)
	for i = 0, 4 do
		local a = i * 1.26 + 0.6
		s:cristal(V(sin(a) * 0.3, -0.04, cos(a) * 0.3), hacia(a, 0.4), 0.2 + 0.08 * (i % 2), 0.13, 4, P(0x14080c, 0x43242a, 0xa04a3c, 0.1), { hombro = 0.3 })
	end
end

------------------------------------------------------------------ 9 · DESIERTO

-- Chimenea de hadas: cuello fino y sombrero ancho, con sus capas.
M["Arenisca"] = function(s, p)
	local clara, roja = hex(0xffe3ac), hex(0xc9642f)
	local perfil = { { 0.38, -0.02, 0 }, { 0.3, 0.12, 1 }, { 0.27, 0.14, 2 }, { 0.19, 0.3, 2 }, { 0.17, 0.32, 1 }, { 0.14, 0.47, 1 }, { 0.17, 0.56, 2 }, { 0.36, 0.63, 2 }, { 0.43, 0.7, 1 }, { 0.42, 0.78, 0 }, { 0.3, 0.88, 2 }, { 0.16, 0.95, 1 }, { 0, 0.97, 1 } }
	s:torno(perfil, 11, p, { radio = function(j, i) return 1 + 0.1 * sin(i * 2.2 + j * 0.35) + s:azar(-0.03, 0.03) end, tono = function(j) local t = perfil[j][3] return if t == 1 then clara elseif t == 2 then roja else 0 end })
	s:en(C(0.33, 0, 0.16), 0.42, function()
		s:torno(perfil, 8, p, { radio = function(j, i) return 1 + 0.1 * sin(i * 2 + j) end, tono = function(j) local t = perfil[j][3] return if t == 1 then clara elseif t == 2 then roja else 0 end })
	end)
	s:tubo({ V(0.05, 0.14, 0.27), V(0, 0.3, 0.2), V(0.04, 0.46, 0.155), V(-0.03, 0.6, 0.28) }, { 0.01, 0.018, 0.018, 0 }, 4, nil, {})
end

-- Racimo de turquesa sobre su piedra parda.
M["Turquesa"] = function(s, p)
	local parda = P(0x2c1710, 0x7a4630, 0xc98a5a)
	s:roca(V(0, -0.02, -0.03), 0.38, 0.42, 0.33, parda, { lados = 8 })
	local uvas = { { 0, 0.62, 0.02, 0.25 }, { -0.25, 0.4, 0.12, 0.19 }, { 0.25, 0.42, 0.1, 0.2 }, { 0.02, 0.32, 0.25, 0.18 }, { -0.2, 0.7, -0.08, 0.15 }, { 0.2, 0.74, -0.06, 0.14 }, { -0.3, 0.16, 0.22, 0.12 }, { 0.3, 0.16, 0.22, 0.12 }, { 0.02, 0.9, -0.02, 0.12 } }
	for i, b in uvas do
		s:bola(V(b[1], b[2], b[3]), b[4], p, { fina = i <= 4, tosco = 0.03, tono = function(f) return if f % 7 == 0 then parda.cara elseif f % 5 == 1 then 0.5 else 0.05 end })
	end
	s:tubo({ V(-0.13, 0.55, 0.23), V(-0.12, 0.44, 0.27), V(-0.02, 0.47, 0.25), V(0.12, 0.45, 0.25), V(0.14, 0.32, 0.27) }, { 0.01, 0.02, 0.02, 0.02, 0 }, 4, nil, {})
end

-- Obelisco de lapislázuli con la punta de oro.
M["Lapislázuli"] = function(s, p)
	local function aguja(h, r, oro)
		local z = s:torno({ { r * 1.35, -0.04 }, { r * 1.3, h * 0.07 }, { r, h * 0.09 }, { r * 0.68, h * 0.8 } }, 4, p, { desfase = 0.5, filo = 0.07 })
		if oro then
			s:torno({ { r * 0.76, h * 0.79 }, { r * 0.76, h * 0.83 }, { 0, h * 1.02 } }, 4, ORO, { desfase = 0.5, filo = 0.1 })
			s:torno({ { r * 0.97, h * 0.3 }, { r * 0.95, h * 0.35 } }, 4, ORO, { desfase = 0.5 })
		end
		return z
	end
	local z = aguja(1.04, 0.27, true)
	for i = 0, 15 do -- motas de pirita
		local a = math.floor(i / 4) * pi / 2 + 0.5 + pi / 4 + 0.35 * sin(i * 2.3)
		local y = 0.18 + 0.58 * ((i * 5) % 16) / 16
		local r = (0.27 - 0.1 * y) * 0.735 / cos(0.35 * sin(i * 2.3))
		octa(s, V(sin(a) * r, y, cos(a) * r), 0.018 + 0.01 * (i % 3), 0.024, ORO, {})
	end
	s:en(C(0.3, 0, 0.18) * A(0, 0.4, -0.5), 0.45, function() aguja(1, 0.27, false) end)
	s:en(C(-0.32, 0, 0.12) * A(0, 0.2, 0.35), 0.42, function() aguja(1, 0.27, false) end)
	s:veta(z, { { 2, 1 }, { 3, 1 }, { 4, 1 } }, 0.014)
end

-- Medio sol de cornalina con sus rayos.
M["Cornalina"] = function(s, p)
	local claro, oscuro = hex(0xffd99a), hex(0xb8302a)
	s:en(C(0, 0.2, 0) * A(-0.14, 0, 0), 1, function()
		diana(s, 0.4, 0.09, p, { claro, p.cara, oscuro, hex(0xff9a5a), claro, p.cara }, 18, 0.03)
		for i = -1, 9 do
			local a = i / 8 * pi
			local d = V(cos(a), sin(a), 0)
			local largo = if i % 2 == 0 then 0.36 else 0.22
			s:tubo({ d * 0.36, d * 0.48, d * (0.44 + largo) }, { { 0.05, 0.05 }, { 0.085, 0.045 }, 0 }, 4, p, { frente = V(0, 0, 1), tono = function(j) return if j == 3 then 0.9 else 0.15 end })
		end
		s:bola(V(0, 0, 0.13), 0.075, nil, { fina = false })
	end)
end

-- El ojo del faraón, en oro y esmalte.
M["Ojo del faraón"] = function(s, p)
	local azul = P(0x0c1550, 0x2446c8, 0x7fb4ff)
	s:en(C(0, 0.56, 0) * A(-0.12, 0.06, 0), 1, function()
		local cont = {}
		for i = 0, 15 do
			local a = i / 16 * 2 * pi
			cont[i + 1] = { cos(a) * 0.46, sin(a) * 0.235 * (1 - 0.25 * cos(a) ^ 2) + 0.05 * cos(a) }
		end
		s:placa(cont, 0.17, 0.04, ORO, {})
		local dentro = {}
		for i, q in cont do
			dentro[i] = { q[1] * 0.78, q[2] * 0.72 }
		end
		s:placa(dentro, 0.21, 0.02, P(0x8fa2c8, 0xffffff, 0xffffff, 0.05), {})
		s:en(C(0, 0.0, 0.1), 1, function()
			diana(s, 0.165, 0.045, azul, { hex(0x2446c8), hex(0x101a66) }, 12, 0)
			s:bola(V(0, 0, 0.055), 0.075, nil, { fina = true })
		end)
		s:tubo({ V(-0.42, 0.24, 0), V(-0.15, 0.38, 0), V(0.18, 0.4, 0), V(0.5, 0.26, 0) }, { { 0.03, 0.05 }, { 0.055, 0.06 }, { 0.055, 0.06 }, { 0.02, 0.03 } }, 5, azul, {})
		local pts = { V(0.1, -0.2, 0), V(0.18, -0.36, 0), V(0.32, -0.42, 0) }
		for k = 0, 5 do
			local a = -1.2 + k * 0.85
			table.insert(pts, V(0.36 + cos(a) * (0.1 - k * 0.012), -0.3 + sin(a) * (0.1 - k * 0.012), 0))
		end
		s:tubo(pts, { 0.045, 0.045, 0.045, 0.042, 0.04, 0.036, 0.032, 0.028, 0.02 }, 5, ORO, {})
		s:tubo({ V(-0.12, -0.2, 0), V(-0.14, -0.4, 0), V(-0.12, -0.56, 0) }, { { 0.05, 0.05 }, { 0.075, 0.05 }, { 0.05, 0.04 } }, 5, ORO, {})
	end)
end

------------------------------------------------------------------ 10 · ISLAS DEL CIELO

-- Nube de cristal que suelta gotas de luz.
M["Nubita"] = function(s, p)
	for i, b in { { 0, 0.62, 0, 0.29 }, { -0.28, 0.54, 0.04, 0.21 }, { 0.29, 0.55, 0.03, 0.22 }, { -0.14, 0.78, -0.05, 0.2 }, { 0.16, 0.8, -0.04, 0.18 }, { 0.06, 0.5, 0.2, 0.2 }, { -0.12, 0.5, -0.16, 0.2 } } do
		s:bola(V(b[1], b[2], b[3]), b[4], p, { fina = i <= 3, tosco = 0.04, estira = V(1, 0.86, 1), tono = function(f) return if f % 6 == 0 then 0.6 else 0.25 end })
	end
	for i = 0, 6 do
		local a = i * 2.4
		local r = 0.08 * math.sqrt(i) + 0.05
		s:cristal(V(sin(a) * r * 1.3, 0.34 - 0.08 * (i % 3), cos(a) * r), V(0, -1, 0), 0.17, 0.055, 4, if i % 2 == 0 then nil else P(0x3aa0e0, 0xbdf4ff, 0xffffff), { hombro = 0.7 })
	end
	s:cristal(V(-0.2, -0.04, 0.1), V(-0.2, 1, 0), 0.2, 0.1, 5, p, {})
	s:cristal(V(0.24, -0.04, 0.06), V(0.3, 1, 0), 0.16, 0.09, 5, p, {})
end

-- Césped de cristal verde: muchas briznas cortas.
M["Peridoto"] = function(s, p)
	for i = 0, 29 do
		local a, r = i * 2.39996, 0.075 * math.sqrt(i)
		local largo = (0.72 - 0.95 * r * r - 0.5 * r) * (0.78 + 0.44 * ((i * 7) % 10) / 10)
		s:cristal(V(sin(a) * r, -0.04, cos(a) * r), hacia(a, r * 1.25 + 0.03), largo, 0.095, 4, if i % 9 == 4 then nil else p, { hombro = 0.42, pie = 0.6, plano = 0.6, tono = function(j) return if j == 3 then 0.8 elseif j == 1 then -0.4 else 0.1 end })
	end
end

-- Rosa de cuarzo.
M["Cuarzo rosa"] = function(s, p)
	for capa, c in { { 6, 0.44, 0.34, 0.95, 0 }, { 6, 0.33, 0.52, 0.62, 0.5 }, { 5, 0.22, 0.68, 0.3, 0.2 }, { 3, 0.11, 0.78, 0.05, 0.6 } } do
		for i = 0, c[1] - 1 do
			local a = i / c[1] * 2 * pi + c[5]
			local d = V(sin(a), 0, cos(a))
			local w = 0.98 * c[2] * pi / c[1] + 0.03
			s:tubo({ d * 0.05 + UP * 0.08, d * (c[2] * 0.72) + UP * (c[3] * 0.42), d * c[2] + UP * (c[3] * 0.8), d * (c[2] + 0.1 * c[4]) + UP * c[3] },
				{ { 0.05, 0.03 }, { w * 0.95, 0.035 }, { w * 0.9, 0.028 }, { w * 0.34, 0.012 } }, 6, p, { frente = d, tono = function(j, k) return if j == 4 then 1.1 elseif j == 1 then -0.1 elseif k == 1 then 0.5 else 0.3 end })
		end
	end
	s:bola(V(0, 0.74, 0), 0.07, nil, {})
	local hoja = P(0x14502e, 0x3bb155, 0xc9f58a)
	for i = 0, 3 do
		local a = i * 1.6 + 0.8
		local d = V(sin(a), 0, cos(a))
		s:tubo({ d * 0.1 + UP * 0.02, d * 0.34 + UP * 0.12, d * 0.52 + UP * 0.03 }, { { 0.03, 0.015 }, { 0.09, 0.02 }, 0 }, 4, hoja, { frente = UP })
	end
end

-- Estrella celeste de veinte puntas.
M["Celestita"] = function(s, p)
	local c = V(0, 0.56, 0)
	local ico = Taller.ICO
	local giro = A(0.36, 0.2, 0)
	for i, f in Taller.CARAS do
		local a, b, e = giro * ico[f[1]] * 0.2, giro * ico[f[2]] * 0.2, giro * ico[f[3]] * 0.2
		local m = (a + b + e).Unit
		local tip = c + m * (0.5 + 0.06 * (i % 3) - 0.06)
		local z = s:pieza(p)
		local P0, P1, P2, T = s:punto(c + a), s:punto(c + b), s:punto(c + e), s:punto(tip)
		Taller.tri(z, P0, P1, T, -0.15, -0.15, 0.9)
		Taller.tri(z, P1, P2, T, 0.2, 0.2, 1)
		Taller.tri(z, P2, P0, T, 0, 0, 0.9)
	end
	for i = 0, 5 do
		local a = i / 6 * 2 * pi
		octa(s, V(sin(a) * 0.46, 0.56 + 0.16 * sin(a * 2 + 0.5), cos(a) * 0.46), 0.026, 0.05, nil, {})
	end
	s:cristal(V(0, -0.05, 0), UP, 0.2, 0.2, 6, p, { romo = 0.5 })
end

-- Pluma de sol, con el raquis encendido.
M["Pluma solar"] = function(s, p)
	local pts = { V(0.16, -0.05, 0), V(0.05, 0.22, 0), V(-0.01, 0.5, 0), V(0.04, 0.78, 0), V(0.2, 1.06, 0) }
	s:en(C(-0.05, 0, 0) * A(-0.1, 0.15, -0.05), 1, function()
		s:tubo(pts, { 0.035, 0.032, 0.028, 0.02, 0 }, 5, nil, {})
		for i = 0, 11 do
			local t = 0.17 + i * 0.068
			local seg = math.min(3, math.floor(t * 4))
			local at = pts[seg + 1]:Lerp(pts[seg + 2], t * 4 - seg)
			local up = (pts[seg + 2] - pts[seg + 1]).Unit
			local w = 0.4 * sin(pi * (0.16 + 0.8 * i / 11)) + 0.03
			for _, side in { -1, 1 } do
				local d = (V(up.Y, -up.X, 0) * side * 0.82 + up * 0.75).Unit
				s:tubo({ at, at + d * (w * 0.6) + V(0, 0, 0.03), at + d * w + V(0, 0, -0.01) }, { { 0.03, 0.02 }, { 0.066, 0.02 }, 0 }, 4, p, { frente = V(0, 0, 1), tono = function(j) return if j == 3 then 1 elseif (i + (side + 1) / 2) % 2 == 0 then 0.45 else -0.05 end })
			end
		end
	end)
	for i = 0, 2 do
		s:cristal(V(0.12 + 0.12 * sin(i * 2.1), -0.05, 0.1 * cos(i * 2.1)), hacia(i * 2.1 + 0.4, 0.35), 0.2, 0.09, 4, p, {})
	end
end

------------------------------------------------------------------ 11 · DESGUACE

-- Montón de engranajes, tubo y tuercas.
M["Chatarra"] = function(s, p)
	local acero = P(0x2c2e3e, 0x8d93a8, 0xe0e6f4)
	local function rueda(cf, r, n, pincel)
		s:en(cf, 1, function()
			s:placa(Taller.engranaje(n, r, r * 0.76), r * 0.34, r * 0.05, pincel, {})
			diana(s, r * 0.5, r * 0.22, acero, { hex(0x3a3d52), hex(0xb9c0d4) }, 10, 0)
			s:placa(Taller.poligono(6, r * 0.16), r * 0.62, r * 0.03, pincel, {})
		end)
	end
	rueda(C(-0.04, 0.6, 0) * A(-0.1, 0.15, 0.1), 0.38, 9, p)
	rueda(C(0.31, 0.27, 0.16) * A(-0.2, -0.3, 0.2), 0.23, 8, acero)
	rueda(C(-0.32, 0.2, 0.16) * A(-0.5, 0.4, 0), 0.19, 7, p)
	s:tubo({ V(0.12, -0.03, -0.18), V(0.2, 0.4, -0.2), V(0.26, 0.72, -0.17), V(0.42, 0.8, -0.1) }, { 0.075, 0.075, 0.075, 0.075 }, 8, acero, { tono = function(j) return if j == 4 then -0.5 else 0 end })
	s:tubo({ V(0.4, 0.79, -0.11), V(0.47, 0.82, -0.08) }, { 0.1, 0.1 }, 8, p, {})
	s:bola(V(-0.04, 0.6, 0.13), 0.045, nil, {})
	s:bola(V(0.1, 0.12, 0.3), 0.05, nil, {})
end

-- Placa de circuito clavada en la roca, con las pistas encendidas.
M["Circuitos"] = function(s, p)
	local metal, negro = P(0x7a4a10, 0xffc93a, 0xfff6b0), P(0x07140f, 0x1d3a34, 0x5f9a86, 0.06)
	s:en(C(0, 0.5, 0) * A(-0.2, 0.18, 0.16), 1, function()
		s:placa({ { -0.42, -0.3 }, { -0.3, -0.5 }, { 0.3, -0.5 }, { 0.42, -0.36 }, { 0.42, 0.24 }, { 0.26, 0.46 }, { 0.06, 0.46 }, { -0.02, 0.36 }, { -0.14, 0.46 }, { -0.34, 0.46 }, { -0.42, 0.34 } }, 0.09, 0.02, p, {})
		s:en(C(0.02, 0.0, 0.07), 1, function() s:placa(Taller.poligono(8, 0.16, pi / 8), 0.08, 0.02, negro, {}) s:placa(Taller.poligono(8, 0.075, pi / 8), 0.12, 0.01, nil, {}) end)
		for i, t in { { 0.1, 0.12, 0.2, 0.3, 0.2, 0.42 }, { -0.1, 0.1, -0.22, 0.2, -0.24, 0.42 }, { 0.17, 0.02, 0.3, 0.06, 0.39, 0.16 }, { -0.15, 0, -0.3, -0.02, -0.39, 0.12 }, { 0.12, -0.12, 0.26, -0.22, 0.26, -0.46 }, { -0.1, -0.13, -0.2, -0.24, -0.22, -0.46 }, { 0, -0.16, 0.02, -0.3, 0, -0.46 } } do
			s:tubo({ V(t[1], t[2], 0.05), V(t[3], t[4], 0.05), V(t[5], t[6], 0.05) }, { 0.013, 0.013, 0.013 }, 4, nil, {})
			s:en(C(t[3], t[4], 0.05), 1, function() s:placa(Taller.poligono(6, 0.034), 0.05, 0.01, metal, {}) end)
		end
		for i, b in { { -0.3, 0.33, 0.055 }, { 0.32, -0.33, 0.06 }, { 0.3, 0.27, 0.04 } } do -- condensadores
			s:en(C(b[1], b[2], 0.04) * A(pi / 2, 0, 0), 1, function() s:torno({ { b[3], 0 }, { b[3], 0.13 }, { b[3] * 0.8, 0.15 } }, 8, if i == 2 then metal else P(0x3a1050, 0xb04af0, 0xf0c0ff), {}) end)
		end
	end)
end

-- Escudos de acero negro, unos sobre otros, con el filo encendido.
M["Acero negro"] = function(s, p)
	local cont = { { 0, -0.56 }, { 0.2, -0.32 }, { 0.3, 0.02 }, { 0.3, 0.32 }, { 0.14, 0.38 }, { 0, 0.48 }, { -0.14, 0.38 }, { -0.3, 0.32 }, { -0.3, 0.02 }, { -0.2, -0.32 } }
	local function escudo(cf, k)
		s:en(cf, k, function()
			local z = gema(s, cont, 0.1, p, 0.42)
			local pts, radios = {}, {}
			for i = 1, 11 do
				local q = cont[(i - 1) % 10 + 1]
				pts[i], radios[i] = V(q[1] * 0.99, q[2] * 0.99, 0.005), 0.014
			end
			s:tubo(pts, radios, 4, nil, {})
			for _, q in { { 0, 0.26 }, { 0.17, 0.1 }, { -0.17, 0.1 }, { 0, -0.3 } } do
				octa(s, V(q[1], q[2], 0.085), 0.028, 0.028, P(0x4a4a66, 0xb8b8dc, 0xffffff), {})
			end
			return z
		end)
	end
	escudo(C(0, 0.56, 0.02) * A(-0.12, 0, 0), 1)
	escudo(C(0.28, 0.42, -0.1) * A(-0.1, 0.35, -0.42), 0.82)
	escudo(C(-0.28, 0.42, -0.1) * A(-0.1, -0.35, 0.42), 0.82)
end

-- Turbina de titanio irisado.
M["Titanio"] = function(s, p)
	s:en(C(0, 0.54, 0) * A(-0.2, 0.2, 0), 1, function()
		for i = 0, 10 do
			local a = i / 11 * 2 * pi
			local d, e = V(cos(a), sin(a), 0), V(-sin(a), cos(a), 0)
			local col = IRIS[i % 5 + 1]
			s:tubo({ d * 0.1, d * 0.27 + e * 0.05 + V(0, 0, 0.03), d * 0.43 + e * 0.14 }, { { 0.035, 0.05 }, { 0.085, 0.028 }, { 0.07, 0.018 } }, 4, p, { frente = (V(0, 0, 1) + e * 0.7).Unit, tono = function(j) return if j == 3 then col elseif j == 2 then p.cara:Lerp(col, 0.5) else 0 end })
		end
		local aro = {}
		for i = 0, 18 do
			local a = i / 18 * 2 * pi
			aro[i + 1] = V(cos(a) * 0.47, sin(a) * 0.47, 0)
		end
		s:tubo(aro, { { 0.05, 0.028 } }, 4, p, { frente = V(1, 0, 0), abierto = true, tono = function(_, k) return if k == 1 then 0.6 else 0 end })
		s:en(A(pi / 2, 0, 0) * C(0, 0, 0), 1, function()
			s:torno({ { 0.15, -0.08 }, { 0.15, 0.05 }, { 0.09, 0.14 }, { 0, 0.22 } }, 9, p, { giro = 0.25, tono = function(j) return if j >= 3 then 0.5 else 0 end })
			s:torno({ { 0.165, 0.0 }, { 0.165, 0.03 } }, 9, nil, { abierto = true })
		end)
	end)
	s:roca(V(0, -0.04, 0), 0.22, 0.2, 0.17, p, { lados = 6 })
end

-- Lámpara de discos de oro de un ordenador cuántico, con el chip abajo.
M["Chip cuántico"] = function(s, p)
	local function disco(y, r, n)
		s:torno({ { r * 0.92, y - 0.022 }, { r, y - 0.012 }, { r, y + 0.012 }, { r * 0.92, y + 0.024 } }, n, ORO, { tono = function(j) return if j >= 3 then 0.5 else 0 end })
	end
	disco(1.0, 0.4, 14)
	disco(0.8, 0.32, 12)
	disco(0.62, 0.245, 11)
	disco(0.46, 0.17, 10)
	for i = 0, 5 do
		local a = i / 6 * 2 * pi
		s:tubo({ V(sin(a) * 0.29, 1, cos(a) * 0.29), V(sin(a) * 0.2, 0.62, cos(a) * 0.2) }, { 0.016, 0.016 }, 4, if i % 2 == 0 then nil else ORO, {})
		s:tubo({ V(sin(a + 0.5) * 0.17, 0.62, cos(a + 0.5) * 0.17), V(sin(a + 0.5) * 0.11, 0.42, cos(a + 0.5) * 0.11) }, { 0.013, 0.013 }, 4, if i % 2 == 1 then nil else ORO, {})
	end
	for i = 0, 2 do -- patas que la sostienen
		local a = i / 3 * 2 * pi + pi / 3
		s:tubo({ V(sin(a) * 0.36, 1, cos(a) * 0.36), V(sin(a) * 0.47, 0.6, cos(a) * 0.47), V(sin(a) * 0.36, -0.04, cos(a) * 0.36) }, { 0.024, 0.03, 0.045 }, 5, p, {})
	end
	s:en(C(0, 0.24, 0) * A(0, 0.4, 0), 1, function()
		s:torno({ { 0.05, -0.1 }, { 0.16, 0 }, { 0.16, 0.03 }, { 0.05, 0.12 } }, 6, p, { filo = 0.12 })
		s:torno({ { 0.175, 0.005 }, { 0.175, 0.025 } }, 6, nil, { abierto = true })
		s:bola(V(0, 0.13, 0), 0.05, nil, {})
	end)
end

------------------------------------------------------------------ 12 · TORMENTA

-- Hojas de pizarra abiertas como un libro.
M["Pizarra"] = function(s, p)
	for i = 0, 6 do
		local t = (i - 3) / 3
		local h = 0.98 - 0.34 * t * t - 0.05 * (i % 2)
		local w = 0.3 - 0.05 * math.abs(t)
		s:en(C(t * 0.17, -0.04, -0.02 - 0.03 * (i % 2)) * A(0.05 * (i % 3), 0.75 - t * 0.35, -t * 0.62), 1, function()
			s:placa({ { -w, 0 }, { w * 0.9, 0 }, { w * 1.05, h * 0.45 }, { w * 0.72, h * 0.82 }, { w * 0.25, h }, { -w * 0.35, h * 0.9 }, { -w * 0.95, h * 0.6 } }, 0.062, 0.014, p, { tono = function(j) return if j >= 3 and j < 4 then 0.8 elseif j == 4 then 0.1 + 0.18 * (i % 3) else -0.1 end })
		end)
	end
	s:tubo({ V(-0.12, 0.04, 0.2), V(0.0, 0.2, 0.2), V(-0.04, 0.42, 0.16), V(0.08, 0.6, 0.12) }, { 0.01, 0.02, 0.016, 0 }, 4, nil, {})
	s:bola(V(0, 0.03, 0.12), 0.09, nil, {})
end

-- Bobina de galvanita con su rosca arriba y chispas.
M["Galvanita"] = function(s, p)
	s:torno({ { 0.25, -0.04 }, { 0.2, 0.08 }, { 0.12, 0.12 }, { 0.1, 0.66 }, { 0.14, 0.72 } }, 8, P(0x1c2238, 0x55608c, 0xaab6e0), {})
	local pts, radios = helice(5.5, 0.19, 0.145, 0.14, 0.66, 44, 0), {}
	for i = 1, #pts do
		radios[i] = 0.036
	end
	s:tubo(pts, radios, 4, p, { tono = function(j, i) return if i == 1 then 0.6 else 0.05 end })
	local rosca = {}
	for i = 0, 14 do
		local a = i / 14 * 2 * pi
		rosca[i + 1] = V(sin(a) * 0.24, 0.8, cos(a) * 0.24)
	end
	s:tubo(rosca, { 0.105 }, 6, p, { abierto = true, frente = UP, tono = function(j, i) return if i == 1 then 0.6 else 0 end })
	s:bola(V(0, 0.84, 0), 0.12, p, { fina = false })
	for i, a in { 0.5, 2.3, 4.2, 5.6 } do -- chispas
		local d = V(sin(a), 0, cos(a))
		s:tubo({ d * 0.33 + UP * 0.84, d * 0.4 + UP * (0.95 - 0.1 * (i % 2)), d * 0.42 + UP * (0.82 - 0.1 * (i % 2)), d * 0.52 + UP * (0.93 - 0.2 * (i % 2)) }, { 0.016, 0.02, 0.016, 0 }, 4, nil, {})
	end
end

-- Dos metales trenzados que se funden arriba en una gota.
M["Electrum"] = function(s, p)
	for k = 0, 1 do
		local pts, radios = helice(1.6, 0.21, 0.07, -0.05, 0.84, 16, k * pi), {}
		for i = 1, #pts do
			radios[i] = 0.105 - 0.04 * (i / #pts)
		end
		s:tubo(pts, radios, 6, if k == 0 then ORO else PLATA, { tono = function(j, i) return if i % 6 == 1 then 0.5 else 0 end })
	end
	s:torno({ { 0.06, 0.76 }, { 0.17, 0.85 }, { 0.17, 0.94 }, { 0.07, 1.04 }, { 0, 1.12 } }, 8, p, { giro = 0.3, filo = 0.08 })
	s:cristal(V(0, 0.02, 0), UP, 0.76, 0.1, 5, nil, { hombro = 0.6 })
	for i = 0, 2 do
		local a = i * 2.1 + 0.4
		s:roca(V(sin(a) * 0.3, -0.03, cos(a) * 0.3), 0.11, 0.13, 0.1, if i % 2 == 0 then ORO else PLATA, { lados = 6 })
	end
end

-- Rayos de cristal clavados en la roca.
M["Cristal de rayo"] = function(s, p)
	local cont = { { 0.02, -0.56 }, { 0.2, -0.06 }, { 0.05, -0.02 }, { 0.26, 0.5 }, { -0.1, 0.5 }, { -0.25, -0.02 }, { -0.08, -0.06 } }
	local function rayo(cf, k)
		s:en(cf, k, function()
			s:placa(cont, 0.17, 0.05, p, {})
			local dentro = {}
			for i, q in cont do
				dentro[i] = { q[1] * 0.52, q[2] * 0.72 }
			end
			s:placa(dentro, 0.195, 0.01, nil, {})
		end)
	end
	rayo(C(0.0, 0.54, 0) * A(-0.08, 0.18, 0), 1)
	rayo(C(0.3, 0.33, 0.1) * A(-0.08, -0.35, -0.42), 0.62)
	rayo(C(-0.3, 0.28, 0.12) * A(-0.08, 0.4, 0.42), 0.54)
	for i = 0, 3 do
		local a = i * 1.6 + 0.3
		s:cristal(V(sin(a) * 0.24, -0.05, cos(a) * 0.24), hacia(a, 0.5), 0.22, 0.09, 4, p, {})
	end
end

-- Remolino con el ojo encendido en el centro.
M["Ojo del huracán"] = function(s, p)
	for k = 0, 2 do
		local pts, radios = helice(1.75, 0.05, 0.42, 0, 0.92, 20, k * 2 * pi / 3), {}
		for i = 1, #pts do
			local t = (i - 1) / (#pts - 1)
			radios[i] = { 0.035 + 0.075 * t, 0.022 }
		end
		radios[#radios] = 0
		s:tubo(pts, radios, 4, p, { frente = V(sin(k * 2 * pi / 3), -0.25, cos(k * 2 * pi / 3)), tono = function(j, i) return if i == 1 then 0.75 elseif j > 17 then 0.5 else 0 end })
	end
	s:torno({ { 0.03, 0 }, { 0.09, 0.3 }, { 0.17, 0.6 }, { 0.2, 0.78 } }, 8, P(0x140f2e, 0x34246e, 0x7a5ad0), { giro = 0.4 })
	s:bola(V(0, 0.84, 0), 0.19, P(0x8fb8e8, 0xf4fbff, 0xffffff, 0.05), { fina = true })
	s:bola(V(0, 0.88, 0.09), 0.13, nil, { fina = true })
	s:en(C(0, 0.92, 0.2) * A(-0.35, 0, 0), 1, function()
		s:placa({ { 0, -0.09 }, { 0.022, 0 }, { 0, 0.09 }, { -0.022, 0 } }, 0.05, 0.008, P(0x05030f, 0x120a2c, 0x3a2a70), {})
	end)
	for i = 0, 5 do
		local a = i * 1.05 + 0.2
		octa(s, V(sin(a) * 0.47, 0.3 + 0.1 * i, cos(a) * 0.47), 0.03, 0.045, if i % 2 == 0 then nil else p, {})
	end
end

------------------------------------------------------------------ TESOROS

-- Perla suelta en su ostra (vale para cualquier zona).
M["Perla"] = function(s, p)
	local claro = P(0xc79ad8, 0xffe9ff, 0xffffff, 0.08)
	local fuera = P(0x5a3a7a, 0xa87ad0, 0xe8c8ff)
	s:en(C(0, 0.08, -0.22) * A(-0.5, 0, 0), 1, function() vieira(s, 0.72, fuera, claro, 9) end)
	s:en(C(0, 0.08, -0.18) * A(1.25, 0, 0), 1, function() vieira(s, 0.6, claro, fuera, 9) end)
	perla(s, V(0, 0.4, 0.08), 0.29)
	for i = 0, 4 do
		local a = i * 1.26 + 0.3
		octa(s, V(sin(a) * 0.45, 0.5 + 0.2 * sin(i * 2.2), cos(a) * 0.4), 0.018, 0.06, nil, {})
	end
end

-- Geoda gigante: bola entera de roca que se raja y deja ver los cristales.
M["Geoda gigante"] = function(s, p)
	local c = V(0, 0.5, 0)
	s:bola(c, 0.44, nil, { fina = true })
	local ico, caras = Taller.ICO, Taller.CARAS
	local giro = A(0.1, 0.62, 0.05)
	local corteza = P(0x1d1830, 0x574c78, 0xa99cd6)
	for i, f in caras do
		local a, b, e = giro * ico[f[1]], giro * ico[f[2]], giro * ico[f[3]]
		local m = (a + b + e) / 3
		if m.Z > 0.62 and math.abs(m.X) < 0.45 then
			for k = 0, 3 do -- por la ventana asoman cristales
				local d = (m + ({ a, b, e, m })[k + 1] * 0.6).Unit
				s:cristal(c + d * 0.36, d, 0.2 + 0.05 * (k % 2), 0.12, 6, p, { hombro = 0.55, filo = 0.14 })
			end
			continue
		end
		local z = s:pieza(corteza)
		local out, inn = {}, {}
		for n, v in { a, b, e } do
			out[n] = s:punto(c + (m + (v - m) * 0.93) * (0.52 + 0.02 * (i % 3)))
			inn[n] = s:punto(c + (m + (v - m) * 0.93) * 0.4)
		end
		local top = s:punto(c + m.Unit * 0.51)
		for n = 1, 3 do
			local q = n % 3 + 1
			Taller.tri(z, out[n], out[q], top, 0.05, 0.05, 0.4)
			Taller.tri(z, inn[n], inn[q], out[q], -0.3, -0.3, 0.7)
			Taller.tri(z, inn[n], out[q], out[n], -0.3, 0.7, 0.7)
		end
	end
end

--FIN-FIGURAS
------------------------------------------------------------------ CÓMO ASOMA SEGÚN LA PROFUNDIDAD

-- Mata pegada a la piedra: musgo, nieve, arena... según la zona.
local function mata(s, H, at: Vector3, r: number)
	s:bola(at, r, H.mata, { tosco = 0.2, estira = V(1.15, 0.5, 1), tono = function(i) return if i % 3 == 0 then 0.55 else 0 end })
end
-- Corro de pedruscos: bajos por delante, para no tapar la figura.
local function corro(s, H, n: number, r: number, alto: number, ancho: number)
	local list = {}
	for i = 1, n do
		local a = i / n * 2 * pi + s:azar(-0.2, 0.2)
		local q = s:azar(0.8, 1.2) * (1 - 0.32 * cos(a))
		list[i] = s:roca(V(sin(a) * r, 0, cos(a) * r), ancho * s:azar(0.85, 1.15), alto * q, ancho * s:azar(0.8, 1.05), H.roca, { lados = 6 })
	end
	return list
end

-- Cada capa devuelve dónde va la figura y a qué escala.
local CAPAS = {
	-- 1 · Suelta sobre cascotes, con hierba y una grieta fina.
	function(s, H)
		s:roca(V(0, 0, 0), 0.4, 0.15, 0.36, H.roca, { lados = 8 })
		local list = corro(s, H, 7, 0.37, 0.17, 0.15)
		mata(s, H, V(-0.3, 0.13, 0.27), 0.09)
		mata(s, H, V(0.36, 0.13, 0.14), 0.08)
		mata(s, H, V(0.16, 0.12, -0.36), 0.09)
		s:veta(list[7], { { 1, 1 }, { 2, 1 }, { 3, 2 }, { 4, 2 } }, 0.012)
		return C(0, 0.12, 0), 0.92
	end,
	-- 2 · Un pedrusco partido en dos: la figura sale de la raja, que está encendida.
	function(s, H)
		local perfil = { { 0.95, 0 }, { 1, 0.4 }, { 0.8, 0.78 }, { 0.42, 1 } }
		local a = s:roca(V(-0.31, 0, -0.07), 0.2, 0.62, 0.32, H.roca, { lados = 7, perfil = perfil, ladera = 0.3 })
		local b = s:roca(V(0.32, 0, -0.1), 0.19, 0.5, 0.3, H.roca, { lados = 7, perfil = perfil, ladera = 0.3 })
		s:roca(V(0, 0, 0), 0.2, 0.17, 0.33, nil, {})
		corro(s, H, 5, 0.36, 0.13, 0.13)
		s:veta(a, { { 1, 2 }, { 2, 2 }, { 3, 2 }, { 4, 3 } }, 0.022)
		s:veta(a, { { 2, 5 }, { 3, 5 }, { 4, 5 } }, 0.02)
		s:veta(b, { { 1, 6 }, { 2, 6 }, { 3, 5 }, { 4, 5 } }, 0.022)
		s:veta(b, { { 1, 2 }, { 2, 2 }, { 3, 3 } }, 0.02)
		mata(s, H, V(-0.33, 0.56, -0.04), 0.09)
		return C(0, 0.13, 0.05), 0.92
	end,
	-- 3 · Corona de lajas afiladas alrededor, con vetas que suben.
	function(s, H)
		s:roca(V(0, 0, 0), 0.38, 0.13, 0.36, H.roca, { lados = 8 })
		for i = 0, 8 do
			local a = i / 9 * 2 * pi + 0.35
			local back = 0.5 - 0.5 * cos(a)
			local d = hacia(a, 0.42 + s:azar(-0.08, 0.1))
			local z = s:cristal(V(sin(a) * 0.36, -0.03, cos(a) * 0.36), d, 0.24 + 0.5 * back + s:azar(-0.05, 0.05), 0.17 + 0.06 * back, 5, H.roca, { hombro = 0.55, plano = 0.7, filo = 0.12 })
			if i % 2 == 0 or back > 0.7 then
				s:veta(z, { { 1, 1 }, { 2, 1 }, { 2, 2 }, { 3, 1 } }, 0.017)
			end
		end
		return C(0, 0.08, 0.02), 0.88
	end,
	-- 4 · Dentro de una geoda abierta, con dientes de cristal y bandas de luz.
	function(s, H, p, luz)
		s:en(C(0, 0.47, -0.1) * A(-0.12, 0, 0), 1, function()
			local _, r = cuenco(s, 0.53, H.roca, { p.sombra:Lerp(p.cara, 0.35), p.cara, p.luz }, p.sombra)
			for i = 0, 10 do
				local a = i / 11 * 2 * pi + 0.2
				local d = V(cos(a), sin(a), 0)
				s:cristal(d * (r * 0.98) + V(0, 0, -0.03), (d * -1 + V(0, 0, 0.55)).Unit, 0.12 + 0.05 * (i % 3), 0.075, 4, p, { hombro = 0.4, tono = function(j) return if j == 3 then 0.8 else 0.1 end })
			end
			s:bola(V(0, 0, -0.2), 0.1, nil, {})
		end)
		corro(s, H, 6, 0.36, 0.15, 0.15)
		s:roca(V(0, 0, 0.12), 0.3, 0.12, 0.24, H.roca, { lados = 7 })
		return C(0, 0.09, 0.1), 0.74
	end,
	-- 5 · En lo alto de columnas de basalto, con la veta en espiral.
	function(s, H)
		local perfil = { { 1.06, 0 }, { 1, 0.5 }, { 0.98, 0.93 }, { 0.8, 1 } }
		local z = s:roca(V(0, 0, -0.03), 0.24, 0.46, 0.23, H.roca, { lados = 6, perfil = perfil, tosco = 0.03, ladera = 0.02 })
		for i = 0, 8 do
			local a = i / 9 * 2 * pi + 0.2
			local back = 0.5 - 0.5 * cos(a)
			local r = 0.3 + 0.06 * (i % 2)
			s:roca(V(sin(a) * r, 0, cos(a) * r), 0.115, 0.13 + 0.26 * back + 0.07 * (i % 3), 0.115, H.roca, { lados = 6, perfil = perfil, tosco = 0.03, ladera = 0.05 })
		end
		s:veta(z, { { 1, 1 }, { 1, 2 }, { 2, 3 }, { 2, 4 }, { 3, 5 }, { 3, 6 }, { 4, 1 } }, 0.024)
		for i = 0, 2 do
			local a = 0.6 + i * 2.1
			s:cristal(V(sin(a) * 0.38, 0.1, cos(a) * 0.38), hacia(a, 0.25), 0.26, 0.05, 4, nil, { hombro = 0.3 })
		end
		return C(0, 0.44, -0.03), 0.72
	end,
	-- 6 · Flotando sobre un cráter encendido, con esquirlas en órbita.
	function(s, H, p)
		for i = 0, 7 do
			local a = i / 8 * 2 * pi + 0.2
			local z = s:tubo({ V(sin(a) * 0.27, -0.03, cos(a) * 0.27), V(sin(a) * 0.38, 0.1, cos(a) * 0.38), V(sin(a) * 0.47, 0.17 - 0.05 * cos(a), cos(a) * 0.47) }, { { 0.14, 0.09 }, { 0.15, 0.07 }, { 0.07, 0.03 } }, 5, H.roca, { frente = UP })
			s:veta(z, { { 1, 1 }, { 2, 1 }, { 3, 1 } }, 0.014)
		end
		s:torno({ { 0.33, 0.01 }, { 0.3, 0.045 } }, 10, nil, {})
		s:en(C(0, 0.2, 0), 1, function()
			local z = s:torno({ { 0, 0 }, { 0.1, 0.08 }, { 0.25, 0.2 }, { 0.3, 0.27 }, { 0.26, 0.31 } }, 8, H.roca, { radio = function() return s:azar(0.86, 1.14) end })
			s:veta(z, { { 1, 1 }, { 2, 1 }, { 3, 2 }, { 4, 2 } }, 0.02)
			s:veta(z, { { 1, 1 }, { 2, 6 }, { 3, 7 }, { 4, 7 } }, 0.02)
			s:veta(z, { { 1, 1 }, { 2, 3 }, { 3, 4 }, { 4, 5 } }, 0.02)
		end)
		for i = 0, 6 do
			local a = i / 7 * 2 * pi + 0.5
			octa(s, V(sin(a) * 0.45, 0.4 + 0.22 * sin(i * 2.4), cos(a) * 0.45), 0.035 + 0.012 * (i % 3), 0.075, if i % 3 == 0 then nil else p, {})
		end
		return C(0, 0.49, 0), 0.7
	end,
}

local Formas = {}
Formas.ALTO = ALTO
Formas.CORTE = CORTE
Formas.NIVELES = #CAPAS

local porId: { [string]: { H: any, rareza: number, zona: number } } = {}
for zona, fila in ZONAS do
	for rareza, id in fila[1] do
		porId[id] = { H = { roca = fila[2], mata = fila[3] }, rareza = rareza, zona = zona }
	end
end
-- La perla y la geoda gigante salen en cualquier zona: llevan siempre la misma roca.
porId["Perla"] = { H = { roca = ZONAS[3][2], mata = ZONAS[3][3] }, rareza = 6, zona = 0 }
porId["Geoda gigante"] = { H = { roca = ZONAS[5][2], mata = ZONAS[5][3] }, rareza = 6, zona = 0 }
local TESOROS = { ["Perla"] = { "", 0x503997, 0xc985ed, 0xffebf7 }, ["Geoda gigante"] = { "", 0x461583, 0xb93bff, 0xff92f9 } }
local pinceles: { [string]: any } = {}
local function pincelDe(id: string)
	if not pinceles[id] then
		local f = Perfiles[id] or TESOROS[id]
		local cara, luz = hex(f[3]), hex(f[4])
		pinceles[id] = { sombra = hex(f[2]), cara = cara, luz = cara:Lerp(luz, 0.55):Lerp(WHITE, 0.35), contraste = 0.14, veta = luz }
	end
	return pinceles[id]
end

function Formas.tiene(id: any): boolean
	return porId[id] ~= nil and M[id] ~= nil or Suerte.tiene(id)
end

local function semilla(id: string, nivel: number): number
	local n = nivel * 131
	for i = 1, #id do
		n = (n * 31 + string.byte(id, i)) % 100003
	end
	return n
end

-- Triángulos de un mineral en una capa y con un desgaste. respira: ver Esculpido.nuevo.
function Formas.hacer(id: string, nivel: number, etapa: number, respira: (() -> ())?)
	if Suerte.tiene(id) then
		return Suerte.hacer(id, nivel, respira)
	end
	local de = porId[id]
	local p = pincelDe(id)
	local s = Taller.nuevo(semilla(id, nivel), respira)
	local cf, k = CAPAS[math.clamp(nivel, 1, #CAPAS)](s, de.H, p)
	s:en(cf, k, function()
		M[id](s, p)
	end)
	for i = 1, etapa * 3 do -- cascotes que ya han caído
		local a = i * 2.4 + etapa
		s:roca(V(sin(a) * 0.47, 0, cos(a) * 0.47), 0.05 + 0.02 * (i % 3), 0.08, 0.05, if i % 2 == 0 then p else de.H.roca, { lados = 5 })
	end
	local cuerpo, color, brillo = s:mallas(if etapa > 0 then ALTO * CORTE[etapa] else nil)
	return { cuerpo = cuerpo, color = color, brillo = brillo, luz = p.veta }
end

-- Cómo se parte cada mineral: en agujas las gemas y los cristales, en pepitas los metales, en lajas lo que va por capas
-- y en pedruscos lo demás. Siempre salta también un trozo de la roca que lo envolvía.
local ROTURA = {
	metal = "pepita", pepitas = "pepita", monedas = "moneda", tubos = "pepita", cubos = "aguja",
	drusa = "aguja", gema = "aguja", opalo = "aguja", brillante = "aguja", ojo = "aguja", copo = "aguja",
	corazon = "aguja", perla = "aguja", coral = "aguja", remolino = "aguja",
	capas = "laja", bandas = "laja", corteza = "laja", concha = "laja", pluma = "laja", chip = "laja",
}
function Formas.trozos(id: string, respira: (() -> ())?)
	local de, p = porId[id], pincelDe(id)
	local perfil = Perfiles[id]
	local clase = if perfil then ROTURA[perfil[1]] or "pedrusco" else "aguja"
	local lista = {}
	for i = 1, 2 do
		local s = Taller.nuevo(semilla(id, 7 + i), respira)
		if i == 2 then -- la roca, con una cara de mineral
			s:roca(V(0, -0.1, 0), 0.13, 0.22, 0.11, de.H.roca, { lados = 6, tosco = 0.1 })
			s:cristal(V(0.03, -0.04, 0.05), V(0.3, 0.5, 0.8), 0.13, 0.09, 5, p, { hombro = 0.6 })
		elseif clase == "aguja" then
			s:cristal(V(0, -0.17, 0), V(0.08, 1, 0.05), 0.36, 0.17, 6, p, { doble = true, hombro = 0.6, filo = 0.14 })
			s:cristal(V(0.05, -0.1, 0.02), V(0.6, 0.8, 0.2), 0.2, 0.1, 5, p, { doble = true, hombro = 0.6 })
		elseif clase == "pepita" then
			s:roca(V(0, -0.1, 0), 0.13, 0.2, 0.12, p, { lados = 7, tosco = 0.12 })
			s:roca(V(0.09, -0.07, 0.04), 0.08, 0.13, 0.08, p, { lados = 6, tosco = 0.1 })
		elseif clase == "moneda" then
			s:torno({ { 0.13, -0.022 }, { 0.145, -0.012 }, { 0.145, 0.012 }, { 0.13, 0.022 } }, 10, p, { tono = function(j) return if j >= 3 then 0.6 else 0 end })
		elseif clase == "laja" then
			s:placa({ { -0.17, -0.12 }, { 0.09, -0.16 }, { 0.18, -0.02 }, { 0.1, 0.14 }, { -0.08, 0.17 }, { -0.19, 0.04 } }, 0.075, 0.016, p, {})
		else
			s:roca(V(0, -0.11, 0), 0.15, 0.24, 0.13, p, { lados = 6, tosco = 0.14 })
			s:roca(V(-0.08, -0.09, 0.05), 0.09, 0.13, 0.08, de.H.roca, { lados = 5, tosco = 0.1 })
		end
		local cuerpo, color = s:mallas()
		lista[i] = { cuerpo = cuerpo, color = color }
	end
	return lista
end

return Formas
