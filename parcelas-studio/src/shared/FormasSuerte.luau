-- El Bloque de la Suerte, esculpido con el mismo taller que los minerales (Shared/Esculpido). Se reconoce por la forma,
-- también sin color: bloque de gema con un «?» blanco en relieve y cerco oscuro en cada lado, ocho cantoneras de bronce
-- con estrella y un nido roto de piedra y oro debajo. Referencia: 02-Minerales-y-suerte.png.
--
--   FormasSuerte.hacer(id, variante) -> { cuerpo, color, brillo, luz }   (igual que FormasMineral.hacer)
--     "Suerte bloque"
--     "Suerte cantonera"  1 = las de arriba, 2 = las de abajo (la de la esquina derecha de delante; las demás, girándola)
--     "Suerte grietas"    1 a 3 = etapa de desgaste
--     "Suerte nido"       1 a 3 = trozos distintos de la corona rota, mirando hacia fuera (+Z)
--     "Suerte chispa"     destello de cuatro puntas
--
-- Medidas: 1 = lado del bloque. El origen es el centro del bloque; en el nido, su centro a ras de suelo.
-- Lo monta Shared/PrismaModel y lo pasa a mallas Shared/MineralEsculpido.
local Taller = require(script.Parent.Esculpido)

local V, C, A = Vector3.new, CFrame.new, CFrame.Angles
local sin, cos, pi = math.sin, math.cos, math.pi
local tri = Taller.tri

local MEDIO = 0.5 -- medio lado
local CANTO = 0.43 -- hasta dónde llega cada cara; de ahí a MEDIO, el bisel
local QUIEBRO = 0.27 -- dónde empieza la esquina cortada que tapa la cantonera
local HONDO = 0.455 -- el fondo de gema, algo metido
local LETRA = 0.575 -- hasta dónde sobresale el «?»
local PLACA = 0.565 -- hasta dónde sobresalen las cantoneras
local BRAZO = 0.215 -- dónde empieza la cantonera, desde el centro de la cara

local function hex(n: number): Color3
	return Color3.fromRGB(math.floor(n / 65536) % 256, math.floor(n / 256) % 256, n % 256)
end
local function P(sombra: number, cara: number, luz: number, contraste: number)
	return { sombra = hex(sombra), cara = hex(cara), luz = hex(luz), contraste = contraste }
end
local ORO = P(0x9a5408, 0xffc638, 0xfff4b8, 0.04)
local AMBAR = P(0x9a4203, 0xf7960c, 0xffe27c, 0.3)
local BRONCE = P(0x4a2606, 0xbd7a22, 0xffdc90, 0.04)
local BLANCO = P(0xa49cbc, 0xf7f4ff, 0xffffff, 0.012)
local CERCO = P(0x1c0b03, 0x3c1c08, 0x5e3210, 0.02)
local PIEDRA = P(0x1b1a2b, 0x4a4862, 0x8f8bab, 0.12)
local LUZ = Color3.fromRGB(255, 226, 128)

-- El gancho y el punto del «?», en sentido contrario a las agujas.
local GANCHO = {
	{ -0.065, -0.095 }, { 0.065, -0.095 }, { 0.065, -0.045 }, { 0.15, 0.01 }, { 0.2, 0.075 }, { 0.2, 0.245 }, { 0.125, 0.32 }, { -0.125, 0.32 }, { -0.2, 0.245 },
	{ -0.2, 0.13 }, { -0.07, 0.13 }, { -0.07, 0.165 }, { -0.045, 0.19 }, { 0.045, 0.19 }, { 0.07, 0.165 }, { 0.07, 0.105 }, { 0.045, 0.08 }, { -0.065, 0.015 },
}
local PUNTO = { { -0.05, -0.31 }, { 0.05, -0.31 }, { 0.072, -0.288 }, { 0.072, -0.182 }, { 0.05, -0.16 }, { -0.05, -0.16 }, { -0.072, -0.182 }, { -0.072, -0.288 } }

-- El mismo contorno, un poco más gordo: el cerco oscuro que lo separa del fondo.
local function engorda(cont: { { number } }, d: number): { { number } }
	local out = {}
	for i, p in cont do
		local a, b = cont[(i - 2) % #cont + 1], cont[i % #cont + 1]
		local u, v = V(p[1] - a[1], p[2] - a[2], 0).Unit, V(b[1] - p[1], b[2] - p[2], 0).Unit
		local m = V(u.Y + v.Y, -u.X - v.X, 0).Unit
		local k = d / math.max(0.6, m:Dot(V(u.Y, -u.X, 0)))
		out[i] = { p[1] + m.X * k, p[2] + m.Y * k }
	end
	return out
end

-- Chapa que asoma de `desde` a `hasta` sobre la cara en la que se dibuja.
local function relieve(s, cont, desde: number, hasta: number, bisel: number, pincel, tono)
	s:en(C(0, 0, (desde + hasta) / 2), 1, function()
		s:placa(cont, hasta - desde, bisel, pincel, { tono = tono })
	end)
end

-- Cuadrado con las esquinas cortadas, visto de frente: a = medio lado, b = donde empieza el corte.
local function ochavo(a: number, b: number, z: number): { Vector3 }
	return { V(a, -b, z), V(a, b, z), V(b, a, z), V(-b, a, z), V(-a, b, z), V(-a, -b, z), V(-b, -a, z), V(b, -a, z) }
end

-- Cara del bloque, mirando a +Z: marco claro, rebaje y un fondo de facetas desiguales, como una gema.
local function cara(s)
	local giro, medio, tonos = s:azar(-0.3, 0.3), {}, {}
	for i = 1, 8 do
		local a = (i - 1) / 8 * 2 * pi - 0.55 + giro
		local r = s:azar(0.15, 0.24)
		medio[i] = V(cos(a) * r, sin(a) * r, HONDO + s:azar(-0.01, 0.012))
		tonos[i] = s:azar(0.15, 1.25)
	end
	local marco = { 0.75, 0.45, -0.45 }
	s:anillos({ ochavo(CANTO, QUIEBRO, MEDIO), ochavo(0.378, 0.24, MEDIO), ochavo(0.352, 0.225, HONDO) }, ORO, { abierto = true, tono = function(j)
		return marco[j]
	end })
	s:anillos({ ochavo(0.352, 0.225, HONDO), medio, { V(s:azar(-0.05, 0.05), s:azar(-0.05, 0.05), HONDO + 0.012) } }, AMBAR, { abierto = true, tono = function(j, i)
		return if j == 2 then tonos[i] elseif j == 1 then 0.35 else 1
	end })
end

local function interrogante(s)
	local function claro(j)
		return if j == 4 then 0.75 elseif j == 3 then 0.35 else -0.3
	end
	for _, cont in { GANCHO, PUNTO } do
		relieve(s, engorda(cont, 0.032), HONDO - 0.02, HONDO + 0.03, 0.008, CERCO)
		relieve(s, cont, HONDO, LETRA, 0.014, BLANCO, claro)
	end
end

local M: { [string]: (any, number) -> () } = {}

M["Suerte bloque"] = function(s)
	for k = 0, 3 do
		s:en(A(0, k * pi / 2, 0), 1, function()
			cara(s)
			interrogante(s)
		end)
	end
	s:en(A(-pi / 2, 0, 0), 1, function() -- por arriba, una estrella: se ve igual desde cualquier lado
		cara(s)
		local estrella = Taller.estrella(5, 0.25, 0.115)
		relieve(s, engorda(estrella, 0.03), HONDO - 0.02, HONDO + 0.03, 0.008, CERCO)
		relieve(s, estrella, HONDO, LETRA - 0.02, 0.014, BLANCO, function(j)
			return if j >= 3 then 0.1 else -0.3
		end)
	end)
	s:en(A(pi / 2, 0, 0), 1, function()
		s:anillos({ ochavo(CANTO, QUIEBRO, MEDIO), { V(0, 0, MEDIO) } }, AMBAR, { abierto = true })
	end)
	-- Biseles de las doce aristas y, en las ocho esquinas, el corte con la luz de dentro: se ve al caer la cantonera.
	local a, b, h = CANTO, QUIEBRO, MEDIO
	for k = 0, 3 do
		s:en(A(0, k * pi / 2, 0), 1, function()
			local z = s:pieza(ORO)
			local function tira(p, q, r, t, tono)
				p, q, r, t = s:punto(p), s:punto(q), s:punto(r), s:punto(t)
				tri(z, p, q, r, tono)
				tri(z, p, r, t, tono)
			end
			tira(V(a, -b, h), V(h, -b, a), V(h, b, a), V(a, b, h), 0.5)
			tira(V(-b, a, h), V(b, a, h), V(b, h, a), V(-b, h, a), 0.45)
			tira(V(b, -a, h), V(-b, -a, h), V(-b, -h, a), V(b, -h, a), 0.2)
			for _, lado in { 1, -1 } do
				local seis = { V(a, b, h), V(h, b, a), V(h, a, b), V(a, h, b), V(b, h, a), V(b, a, h) }
				if lado < 0 then -- la de abajo: media vuelta
					for i, p in seis do
						seis[i] = V(p.X, -p.Y, -p.Z)
					end
				end
				local m = (seis[1] + seis[3] + seis[5]) / 3
				local borde, luz = s:pieza(CERCO), s:pieza(nil)
				for i, p in seis do
					local q = seis[i % 6 + 1]
					local p2, q2 = m:Lerp(p, 0.62), m:Lerp(q, 0.62)
					tri(borde, s:punto(p), s:punto(q), s:punto(q2), 0.4)
					tri(borde, s:punto(p), s:punto(q2), s:punto(p2), 0.4)
					tri(luz, s:punto(p2), s:punto(q2), s:punto(m))
				end
			end
		end)
	end
end

-- Cubo de medio lado `r` al que se le quita lo que sobresale de cada plano { hacia fuera, distancia }.
local function tallado(s, r: number, planos: { any }, pincel, tono)
	local caras = {}
	for _, eje in { V(1, 0, 0), V(-1, 0, 0), V(0, 1, 0), V(0, -1, 0), V(0, 0, 1), V(0, 0, -1) } do
		local u = if eje.X ~= 0 then V(0, 1, 0) elseif eje.Y ~= 0 then V(0, 0, 1) else V(1, 0, 0)
		local w = eje:Cross(u)
		table.insert(caras, { (eje + u + w) * r, (eje - u + w) * r, (eje - u - w) * r, (eje + u - w) * r })
	end
	for _, plano in planos do
		local n = plano[1].Unit
		local d = plano[2] / plano[1].Magnitude
		local quedan, corte = {}, {}
		for _, cara_ in caras do
			local out = {}
			for i, p in cara_ do
				local q = cara_[i % #cara_ + 1]
				local dp, dq = p:Dot(n) - d, q:Dot(n) - d
				if dp <= 0 then
					table.insert(out, p)
				end
				if (dp <= 0) ~= (dq <= 0) then
					local x = p:Lerp(q, dp / (dp - dq))
					table.insert(out, x)
					table.insert(corte, x)
				end
			end
			if #out >= 3 then
				table.insert(quedan, out)
			end
		end
		if #corte >= 3 then -- la cara nueva, con sus puntos en orden alrededor del centro
			local m = V(0, 0, 0)
			for _, p in corte do
				m += p
			end
			m /= #corte
			local u = (corte[1] - m).Unit
			local w = n:Cross(u)
			table.sort(corte, function(p, q)
				return math.atan2((p - m):Dot(w), (p - m):Dot(u)) < math.atan2((q - m):Dot(w), (q - m):Dot(u))
			end)
			local limpio = {}
			for _, p in corte do
				if #limpio == 0 or (p - limpio[#limpio]).Magnitude > 1e-4 then
					table.insert(limpio, p)
				end
			end
			table.insert(quedan, limpio)
		end
		caras = quedan
	end
	local z = s:pieza(pincel)
	for _, cara_ in caras do
		for i = 3, #cara_ do
			tri(z, s:punto(cara_[1]), s:punto(cara_[i - 1]), s:punto(cara_[i]), tono)
		end
	end
	return z
end

-- Abraza una esquina: se ve en tres caras, con el pico de dentro cortado y todos los cantos biselados.
M["Suerte cantonera"] = function(s, variante)
	local y = if variante == 2 then -1 else 1
	local lo, hi, pico, bisel = BRAZO, PLACA, 0.13, 0.028
	local planos = {}
	local function plano(a: number, b: number, c: number, d: number)
		table.insert(planos, { V(a, b * y, c), d })
	end
	for i = 0, 2 do
		local function eje(p, q, r, d) -- el mismo corte, en los tres ejes
			local t = { p, q, r }
			plano(t[(0 - i) % 3 + 1], t[(1 - i) % 3 + 1], t[(2 - i) % 3 + 1], d)
		end
		eje(-1, 0, 0, -lo)
		eje(-1, -1, 0, -(2 * lo + pico))
		eje(1, 1, 0, 2 * hi - 0.06)
		eje(-1, 0, 1, hi - lo - bisel)
		eje(-1, 1, 0, hi - lo - bisel)
		eje(-0.7071, -0.7071, 1, hi - 0.7071 * (2 * lo + pico) - bisel)
	end
	plano(1, 1, 1, 3 * hi - 0.15)
	tallado(s, hi, planos, BRONCE, 0.42)
	local estrella = Taller.estrella(5, 0.092, 0.042)
	local cerco = engorda(estrella, 0.016)
	local at = 0.39
	local caras = { C(at, at * y, 0), A(0, pi / 2, 0) * C(-at, at * y, 0) } -- delante, a la derecha y, las de arriba, encima
	if y > 0 then
		table.insert(caras, A(-pi / 2, 0, 0) * C(at, -at, 0))
	end
	for _, sitio in caras do
		s:en(sitio, 1, function()
			relieve(s, cerco, hi - 0.02, hi + 0.006, 0.004, CERCO)
			relieve(s, estrella, hi, hi + 0.026, 0.008, nil)
		end)
	end
end

-- Grietas de luz en el fondo de cada cara: en cada etapa siguen las de antes, más anchas, y se abren otras.
local RAJAS = { 2, 4, 6 }
M["Suerte grietas"] = function(s, etapa)
	local gordo = 0.5 + 0.25 * etapa
	for k = 0, 4 do
		s:en(if k == 4 then A(-pi / 2, 0, 0) else A(0, k * pi / 2, 0), 1, function()
			local z = s:pieza(nil)
			for i = 1, RAJAS[3] do
				local a = i * 2.4 + k * 1.3 + s:azar(-0.3, 0.3)
				local lejos = 0.345 / math.max(math.abs(cos(a)), math.abs(sin(a)), (math.abs(cos(a)) + math.abs(sin(a))) * 0.62)
				local puntos, dibuja = {}, i <= RAJAS[etapa]
				for j = 0, 4 do -- del borde hacia dentro, en zigzag
					local r = lejos * (1 - 0.17 * j)
					local g = a + (if j % 2 == 0 then 0.1 else -0.1) * (1 + s:azar(-0.6, 0.9))
					puntos[j + 1] = V(cos(g) * r, sin(g) * r, HONDO + 0.016)
				end
				if dibuja then
					for j = 1, 4 do
						local p, q = puntos[j], puntos[j + 1]
						local ancho = (q - p).Unit:Cross(V(0, 0, 1)) * (0.026 * gordo)
						local w1, w2 = 1.25 - 0.25 * j, 1 - 0.25 * j
						local a1, a2, b1, b2 = s:punto(p + ancho * w1), s:punto(p - ancho * w1), s:punto(q + ancho * w2), s:punto(q - ancho * w2)
						tri(z, a1, b1, b2)
						tri(z, a1, b2, a2)
					end
				end
			end
		end)
	end
end

-- Un trozo del nido: pedruscos oscuros y encima un pedazo de la cáscara de oro, con el borde roto.
local PICOS = { { 0.38, 0.55, 0.34, 0.42 }, { 0.36, 0.28, 0.4, 0.3 }, { 0.42, 0.33, 0.37, 0.52 } }
M["Suerte nido"] = function(s, variante)
	local lado = if variante % 2 == 0 then -1 else 1
	s:roca(V(0.02 * lado, 0, 0.55), 0.24, 0.2 + 0.02 * variante, 0.17, PIEDRA, { lados = 7 })
	s:roca(V(0.17 * lado, 0, 0.68), 0.13, 0.15, 0.11, PIEDRA, { lados = 6 })
	s:roca(V(-0.13 * lado, 0, 0.72), 0.1, 0.09, 0.09, PIEDRA, { lados = 5 })
	local filas = {}
	for j, alto in PICOS[variante] do
		local a = ((j - 1) / 3 * 2 - 1) * 0.43
		local d = V(sin(a), 0, cos(a))
		filas[j] = { d * 0.4 + V(0, 0.14, 0), d * 0.52 + V(0, 0.08, 0), d * 0.72 + V(0, alto - 0.07, 0), d * 0.63 + V(0, alto, 0) }
	end
	s:anillos(filas, ORO, { tono = function(_, i)
		return if i == 3 or i == 4 then 0.6 else -0.1
	end })
end

M["Suerte chispa"] = function(s)
	s:placa(Taller.estrella(4, 0.14, 0.036), 0.034, 0.014, nil, {})
end

local FormasSuerte = {}

function FormasSuerte.tiene(id: any): boolean
	return M[id] ~= nil
end

function FormasSuerte.hacer(id: string, variante: number, respira: (() -> ())?)
	local s = Taller.nuevo(#id * 17, respira)
	M[id](s, variante)
	local cuerpo, color, brillo = s:mallas()
	return { cuerpo = cuerpo, color = color, brillo = brillo, luz = LUZ }
end

return FormasSuerte
