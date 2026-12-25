-- Taller de formas: con esto se esculpen los minerales (Shared/FormasMineral) y el Bloque de la Suerte.
-- Cada figura es una lista de triángulos con su color, sin bloques ni imágenes planas. Aquí solo se hacen cuentas:
-- quien las convierte en mallas de Roblox es Shared/MineralEsculpido. Así también se pueden dibujar y revisar fuera
-- de Studio (pruebas/ver_formas.js).
--
-- Medidas en anchos de roca: x y z van de -0,5 a 0,5 y la altura empieza en 0.
local V = Vector3.new
local sin, cos, pi = math.sin, math.cos, math.pi
local UP = V(0, 1, 0)
local FRONT = V(0, 0, 1)
local SUN = V(0.42, 0.72, 0.55).Unit
local BLACK, WHITE = Color3.new(0, 0, 0), Color3.new(1, 1, 1)

local Taller = {}
Taller.__index = Taller

-- sombra, cara y luz: del tono más oscuro al más claro. contraste: cuánto cambia de una faceta a otra.
export type Pincel = { sombra: Color3, cara: Color3, luz: Color3, contraste: number }

-- respira = función que se llama en cada pieza, para repartir el trabajo entre fotogramas (o nil).
function Taller.nuevo(semilla: number, respira: (() -> ())?)
	return setmetatable({ piezas = {}, x = (semilla * 7919 + 13) % 2147483646 + 1, cf = CFrame.new(0, 0, 0), k = 1, respira = respira }, Taller)
end

-- Número al azar, pero siempre el mismo para la misma figura.
function Taller:azar(a: number, b: number): number
	self.x = self.x * 16807 % 2147483647
	return a + (b - a) * self.x / 2147483647
end

-- Dibuja lo que haga fn en otro sitio, girado y a otra escala.
function Taller:en(cf: CFrame, k: number, fn: () -> ())
	local cf0, k0 = self.cf, self.k
	self.cf, self.k = cf0 * (cf.Rotation + cf.Position * k0), k0 * k
	fn()
	self.cf, self.k = cf0, k0
end

------------------------------------------------------------------ PIEZAS

-- pincel = nil: pieza de luz (neón).
function Taller:pieza(pincel: Pincel?)
	if self.respira then
		self.respira()
	end
	local z = { p = {}, q = {}, pincel = pincel }
	table.insert(self.piezas, z)
	return z
end

local function tri(z, a, b, c, qa, qb, qc)
	local p, q = z.p, z.q
	local n = #p
	p[n + 1], p[n + 2], p[n + 3] = a, b, c
	q[n + 1], q[n + 2], q[n + 3] = qa or 0, qb or qa or 0, qc or qa or 0
end

Taller.tri = tri -- para figuras hechas cara a cara: puntos ya colocados con s:punto
function Taller:punto(p: Vector3): Vector3
	return self.cf * (p * self.k)
end

-- Une anillos de puntos, de abajo arriba, y tapa los extremos. Un anillo de un solo punto es una punta.
-- o.tono(j, i): más claro (+), más oscuro (-) o un color entero. o.filo: canto claro en las aristas (parte de la cara).
-- o.abierto: sin tapas. o.diag: todas las caras partidas hacia el mismo lado (para tallas de medio en medio lado).
function Taller:anillos(filas: { { Vector3 } }, pincel: Pincel?, o: any)
	o = o or {}
	local z = self:pieza(pincel)
	local cf, k0, tono = self.cf, self.k, o.tono
	local w = table.create(#filas)
	for j, fila in filas do
		local r = table.create(#fila)
		for i, p in fila do
			r[i] = cf * (p * k0)
		end
		w[j] = r
	end
	z.filas = w
	local function q(j, i)
		return if tono then tono(j, i) else 0
	end
	for j = 1, #w - 1 do
		local l, u = w[j], w[j + 1]
		local n = math.max(#l, #u)
		if n < 3 then
			continue
		end
		for i = 1, n do
			local k = i % n + 1
			if #l == 1 then
				tri(z, l[1], u[k], u[i], q(j, i), q(j + 1, k), q(j + 1, i))
			elseif #u == 1 then
				tri(z, l[i], l[k], u[1], q(j, i), q(j, k), q(j + 1, i))
			elseif not o.diag and (i + j) % 2 == 0 then
				tri(z, l[i], l[k], u[k], q(j, i), q(j, k), q(j + 1, k))
				tri(z, l[i], u[k], u[i], q(j, i), q(j + 1, k), q(j + 1, i))
			else
				tri(z, l[i], l[k], u[i], q(j, i), q(j, k), q(j + 1, i))
				tri(z, l[k], u[k], u[i], q(j, k), q(j + 1, k), q(j + 1, i))
			end
			if o.filo and #l > 1 then
				local up2 = if #u == 1 then u[1] else u[i]
				local n1 = (l[k] - l[i]):Cross(up2 - l[i])
				if n1.Magnitude > 1e-9 then
					local off = n1.Unit * 0.003
					local a, b = l[i] + off, l[i]:Lerp(l[k], o.filo) + off
					local c, d = up2 + off, (if #u == 1 then u[1] else u[i]:Lerp(u[k], o.filo)) + off
					tri(z, a, b, d, 1.1, 0.7, 0.9)
					if #u > 1 then
						tri(z, a, d, c, 1.1, 0.9, 1.3)
					end
				end
			end
		end
	end
	if not o.abierto then
		local first, last = w[1], w[#w]
		for side, ring in { first, last } do
			local n = #ring
			if n >= 3 then
				local m = V(0, 0, 0)
				for _, p in ring do
					m += p
				end
				m /= n
				local j = if side == 1 then 1 else #w
				for i = 1, n do
					local k = i % n + 1
					if side == 1 then
						tri(z, ring[k], ring[i], m, q(j, k), q(j, i), q(j, i))
					else
						tri(z, ring[i], ring[k], m, q(j, i), q(j, k), q(j, i))
					end
				end
			end
		end
	end
	return z
end

-- Anillo de n puntos alrededor del eje Y. fn(i, ángulo) multiplica el radio.
function Taller.aro(n: number, rx: number, rz: number, y: number, giro: number?, fn: any): { Vector3 }
	local row = table.create(n)
	for i = 1, n do
		local a = (i - 1) / n * 2 * pi + (giro or 0)
		local m = if fn then fn(i, a) else 1
		row[i] = V(sin(a) * rx * m, y, cos(a) * rz * m)
	end
	return row
end

-- Figura de torno: perfil = { { radio, altura }, ... } de abajo arriba. Radio 0 = punta.
function Taller:torno(perfil: { { number } }, lados: number, pincel: Pincel?, o: any)
	o = o or {}
	local filas = {}
	for j, r in perfil do
		filas[j] = if r[1] <= 1e-4 then { V(0, r[2], 0) } else Taller.aro(lados, r[1], r[1] * (o.plano or 1), r[2], (o.desfase or 0) + (o.giro or 0) * j, if o.radio then function(i, a) return o.radio(j, i, a) end else nil)
	end
	return self:anillos(filas, pincel, o)
end

-- Tubo por unos puntos. radios[j] = radio o { ancho, grueso }; 0 = punta. o.frente: hacia dónde mira el grueso.
-- o.perfil(i, ángulo, j) multiplica el radio; o.giro lo retuerce en cada anillo.
function Taller:tubo(puntos: { Vector3 }, radios: { any }, lados: number, pincel: Pincel?, o: any)
	o = o or {}
	local T = (puntos[2] - puntos[1]).Unit
	local N = o.frente or (if math.abs(T.Y) > 0.9 then FRONT else UP)
	local filas = {}
	for j, p in puntos do
		if j > 1 then
			local before = (p - puntos[j - 1]).Unit
			T = if j < #puntos then (before + (puntos[j + 1] - p).Unit).Unit else before
		end
		N = (N - T * N:Dot(T)).Unit
		local B = T:Cross(N)
		local r = radios[j] or radios[#radios]
		local rx, ry = r, r
		if type(r) == "table" then
			rx, ry = r[1], r[2]
		end
		if rx <= 1e-4 then
			filas[j] = { p }
		else
			local g = (o.giro or 0) * (j - 1) + (o.desfase or 0)
			local row = table.create(lados)
			for i = 1, lados do
				local a = (i - 1) / lados * 2 * pi + g
				local m = if o.perfil then o.perfil(i, a, j) else 1
				row[i] = p + B * (sin(a) * rx * m) + N * (cos(a) * ry * m)
			end
			filas[j] = row
		end
	end
	return self:anillos(filas, pincel, o)
end

-- Cristal: prisma con la punta tallada. o.hombro (dónde empieza la punta), o.pie (ancho del pie), o.doble (también
-- acaba en punta por abajo), o.romo (punta cortada), o.plano (aplastado).
function Taller:cristal(pie: Vector3, hacia: Vector3, largo: number, ancho: number, lados: number, pincel: Pincel?, o: any)
	o = o or {}
	local d, r, h = hacia.Unit, ancho / 2, o.hombro or 0.68
	local ry = r * (o.plano or 1)
	local side = d:Cross(if math.abs(d.X) > 0.8 then UP else V(1, 0, 0)).Unit
	local tip = pie + d * largo + side * (self:azar(-0.3, 0.3) * r)
	local puntos = { pie, pie + d * (largo * h), tip }
	local radios: { any } = { { r * (o.pie or 0.78), ry * (o.pie or 0.78) }, { r, ry }, if o.romo then { r * o.romo, ry * o.romo } else 0 }
	if o.doble then
		table.insert(puntos, 2, pie + d * (largo * (1 - h)))
		radios = { 0, { r, ry }, { r, ry }, 0 }
	end
	o.desfase = o.desfase or self:azar(0, 1)
	return self:tubo(puntos, radios, lados, pincel, o)
end

local PEDRUSCO = { { 0.88, 0 }, { 1, 0.34 }, { 0.82, 0.74 }, { 0.42, 1 } }
-- Pedrusco facetado con la base plana. c = centro del pie. o.lados, o.perfil, o.ladera (cae hacia un lado).
function Taller:roca(c: Vector3, rx: number, ry: number, rz: number, pincel: Pincel?, o: any)
	o = o or {}
	local n = o.lados or 7
	local giro, tosco = self:azar(0, 6), o.tosco or 0.13
	local slope, toward = o.ladera or self:azar(0, 0.22), self:azar(0, 6.28)
	local filas = {}
	for j, r in o.perfil or PEDRUSCO do
		local row = table.create(n)
		for i = 1, n do
			local a = (i - 1) / n * 2 * pi + giro + (j % 2) * 0.35 + self:azar(-0.12, 0.12)
			local m = r[1] * (1 + self:azar(-tosco, tosco))
			local x, z = sin(a) * m, cos(a) * m
			local y = r[2] * (1 + self:azar(-0.07, 0.07)) * (1 - slope * (x * sin(toward) + z * cos(toward)) * r[2])
			row[i] = c + V(x * rx, y * ry, z * rz)
		end
		filas[j] = row
	end
	return self:anillos(filas, pincel, o)
end

-- Bola facetada (icosaedro). fina = 80 caras en vez de 20. o.tosco la abolla; o.estira = Vector3 de escala.
local G = (1 + math.sqrt(5)) / 2
local ICO = { V(-1, G, 0), V(1, G, 0), V(-1, -G, 0), V(1, -G, 0), V(0, -1, G), V(0, 1, G), V(0, -1, -G), V(0, 1, -G), V(G, 0, -1), V(G, 0, 1), V(-G, 0, -1), V(-G, 0, 1) }
local FACES = { { 1, 12, 6 }, { 1, 6, 2 }, { 1, 2, 8 }, { 1, 8, 11 }, { 1, 11, 12 }, { 2, 6, 10 }, { 6, 12, 5 }, { 12, 11, 3 }, { 11, 8, 7 }, { 8, 2, 9 }, { 4, 10, 5 }, { 4, 5, 3 }, { 4, 3, 7 }, { 4, 7, 9 }, { 4, 9, 10 }, { 5, 10, 6 }, { 3, 5, 12 }, { 7, 3, 11 }, { 9, 7, 8 }, { 10, 9, 2 } }
for i, p in ICO do
	ICO[i] = p.Unit
end
Taller.ICO, Taller.CARAS = ICO, FACES
local FINE, FINE_FACES = table.clone(ICO), {}
do
	local mids = {}
	local function mid(a, b)
		local key = math.min(a, b) * 100 + math.max(a, b)
		if not mids[key] then
			table.insert(FINE, ((ICO[a] + ICO[b]) / 2).Unit)
			mids[key] = #FINE
		end
		return mids[key]
	end
	for _, f in FACES do
		local a, b, c = mid(f[1], f[2]), mid(f[2], f[3]), mid(f[3], f[1])
		table.insert(FINE_FACES, { f[1], a, c })
		table.insert(FINE_FACES, { f[2], b, a })
		table.insert(FINE_FACES, { f[3], c, b })
		table.insert(FINE_FACES, { a, b, c })
	end
end
function Taller:bola(c: Vector3, r: number, pincel: Pincel?, o: any)
	o = o or {}
	local z = self:pieza(pincel)
	local base, faces = if o.fina then FINE else ICO, if o.fina then FINE_FACES else FACES
	local turn = CFrame.Angles(self:azar(0, 6), self:azar(0, 6), 0)
	local pts = table.create(#base)
	for i, p in base do
		local q = turn * p * (r * (1 + self:azar(-1, 1) * (o.tosco or 0)))
		pts[i] = self.cf * ((c + (if o.estira then q * o.estira else q)) * self.k)
	end
	for i, f in faces do
		local t = if o.tono then o.tono(i, base[f[1]]) else 0
		tri(z, pts[f[1]], pts[f[2]], pts[f[3]], t, t, t)
	end
	return z
end

-- Triángulos de un contorno cualquiera (x, y), en sentido contrario a las agujas.
local function triangular(cont)
	local list, out = {}, {}
	for i = 1, #cont do
		list[i] = i
	end
	local function cross(a, b, c)
		return (b[1] - a[1]) * (c[2] - a[2]) - (b[2] - a[2]) * (c[1] - a[1])
	end
	local guard = 0
	while #list > 3 and guard < 400 do
		guard += 1
		local done = false
		for i = 1, #list do
			local a, b, c = list[(i - 2) % #list + 1], list[i], list[i % #list + 1]
			local A, B, D = cont[a], cont[b], cont[c]
			if cross(A, B, D) > 1e-9 then
				local ear = true
				for _, k in list do
					if k ~= a and k ~= b and k ~= c then
						local P = cont[k]
						if cross(A, B, P) >= 0 and cross(B, D, P) >= 0 and cross(D, A, P) >= 0 then
							ear = false
							break
						end
					end
				end
				if ear then
					table.insert(out, { a, b, c })
					table.remove(list, i)
					done = true
					break
				end
			end
		end
		if not done then
			table.remove(list, 1)
		end
	end
	if #list == 3 then
		table.insert(out, { list[1], list[2], list[3] })
	end
	return out
end

-- Chapa de contorno libre ({x, y}, contrario a las agujas visto de frente) con el canto biselado. Mira hacia +Z.
function Taller:placa(cont: { { number } }, grueso: number, bisel: number, pincel: Pincel?, o: any)
	o = o or {}
	local n = #cont
	local inner = table.create(n)
	for i = 1, n do
		local p, a, b = cont[i], cont[(i - 2) % n + 1], cont[i % n + 1]
		local u, v = V(p[1] - a[1], p[2] - a[2], 0).Unit, V(b[1] - p[1], b[2] - p[2], 0).Unit
		local m = V(-u.Y - v.Y, u.X + v.X, 0)
		m = if m.Magnitude > 0.05 then m.Unit else V(-u.Y, u.X, 0)
		local reach = bisel / math.max(0.45, m:Dot(V(-u.Y, u.X, 0)))
		inner[i] = { p[1] + m.X * reach, p[2] + m.Y * reach }
	end
	local g = grueso / 2
	local rows = { {}, {}, {}, {} }
	for i = 1, n do
		rows[1][i] = V(inner[i][1], inner[i][2], -g)
		rows[2][i] = V(cont[i][1], cont[i][2], -g + bisel)
		rows[3][i] = V(cont[i][1], cont[i][2], g - bisel)
		rows[4][i] = V(inner[i][1], inner[i][2], g)
	end
	local tono = o.tono
	local z = self:anillos(rows, pincel, { abierto = true, tono = tono or function(j) return if j >= 3 then 0.35 else -0.1 end })
	local w = z.filas
	for _, t in triangular(inner) do
		local a, b, c = t[1], t[2], t[3]
		local front = if tono then tono(4, a) else 0.12
		tri(z, w[4][a], w[4][b], w[4][c], front, front, front)
		tri(z, w[1][c], w[1][b], w[1][a], -0.2)
	end
	return z
end

-- Contornos para placa.
function Taller.poligono(n: number, r: number, giro: number?): { { number } }
	local out = {}
	for i = 0, n - 1 do
		local a = i / n * 2 * pi + (giro or 0)
		out[i + 1] = { cos(a) * r, sin(a) * r }
	end
	return out
end
function Taller.estrella(n: number, fuera: number, dentro: number, giro: number?): { { number } }
	local out = {}
	for i = 0, n * 2 - 1 do
		local a = i / n * pi + (giro or pi / 2)
		local r = if i % 2 == 0 then fuera else dentro
		out[i + 1] = { cos(a) * r, sin(a) * r }
	end
	return out
end
function Taller.engranaje(n: number, fuera: number, dentro: number): { { number } }
	local out = {}
	for i = 0, n - 1 do
		for k, r in { dentro, fuera, fuera, dentro } do
			local a = (i + ({ 0.02, 0.18, 0.46, 0.62 })[k]) / n * 2 * pi
			table.insert(out, { cos(a) * r, sin(a) * r })
		end
	end
	return out
end

-- Veta de luz pegada a la piedra: sigue las aristas de una pieza hecha con anillos. camino = { { anillo, lado }, ... }.
function Taller:veta(z: any, camino: { { number } }, ancho: number, pincel: Pincel?)
	local pts, radios = {}, {}
	for n, node in camino do
		local row = z.filas[node[1]]
		if not row then
			continue
		end
		local p = row[(node[2] - 1) % #row + 1]
		if #pts > 0 and (p - pts[#pts]).Magnitude < 1e-3 then
			continue
		end
		if #pts > 0 then -- a mitad de cada tramo se aparta un poco: una grieta nunca es recta
			local other = z.filas[node[1]][(node[2] + (if n % 2 == 0 then 0 else -2)) % #row + 1]
			local m = pts[#pts]:Lerp(p, 0.5)
			table.insert(pts, m + (other - m) * 0.09)
			table.insert(radios, ancho * self:azar(0.7, 1.25))
		end
		table.insert(pts, p)
		table.insert(radios, ancho)
	end
	if #pts < 2 then
		return
	end
	radios[1], radios[#radios] = ancho * 0.35, 0
	local cf, k = self.cf, self.k
	self.cf, self.k = CFrame.new(0, 0, 0), 1
	self:tubo(pts, radios, 4, pincel, {})
	self.cf, self.k = cf, k
end

------------------------------------------------------------------ ROTURA Y COLOR

local function mix(a, b, t)
	return if type(a) == "number" and type(b) == "number" then a + (b - a) * t else (if t < 0.5 then a else b)
end

-- Corta una pieza por un plano y tapa el hueco con una cara rota. Devuelve la pieza cortada y la brasa de dentro.
local function cortar(self, z, corte: number, vacio: boolean?)
	local n = V(self:azar(-0.34, 0.34), 1, self:azar(-0.34, 0.34)).Unit
	local at = corte + self:azar(-0.045, 0.045)
	local p, q = z.p, z.q
	local low = true
	for i = 1, #p do
		if p[i].Y > at - 0.1 then
			low = false
			break
		end
	end
	if low then
		return z, nil
	end
	local out = { p = {}, q = {}, pincel = z.pincel }
	local segs = {}
	local mid = V(0, 0, 0)
	for i = 1, #p do
		mid += p[i]
	end
	mid /= #p
	local origin = V(mid.X, at, mid.Z)
	for i = 1, #p, 3 do
		local d1, d2, d3 = (p[i] - origin):Dot(n), (p[i + 1] - origin):Dot(n), (p[i + 2] - origin):Dot(n)
		if d1 <= 0 and d2 <= 0 and d3 <= 0 then
			tri(out, p[i], p[i + 1], p[i + 2], q[i], q[i + 1], q[i + 2])
		elseif d1 < 0 or d2 < 0 or d3 < 0 then
			local pts, qs, ds = { p[i], p[i + 1], p[i + 2] }, { q[i], q[i + 1], q[i + 2] }, { d1, d2, d3 }
			local poly, tones, cutFrom, cutTo = {}, {}, nil, nil
			for a = 1, 3 do
				local b = a % 3 + 1
				if ds[a] <= 0 then
					table.insert(poly, pts[a])
					table.insert(tones, qs[a])
				end
				if (ds[a] <= 0) ~= (ds[b] <= 0) then
					local t = ds[a] / (ds[a] - ds[b])
					local x = pts[a]:Lerp(pts[b], t)
					table.insert(poly, x)
					table.insert(tones, mix(qs[a], qs[b], t))
					if ds[a] <= 0 then
						cutFrom = x -- sale por aquí
					else
						cutTo = x -- y vuelve a entrar por aquí
					end
				end
			end
			for a = 3, #poly do
				tri(out, poly[1], poly[a - 1], poly[a], tones[1], tones[a - 1], tones[a])
			end
			if cutFrom and cutTo then
				table.insert(segs, { cutFrom, cutTo })
			end
		end
	end
	if #out.p == 0 then
		return nil, nil
	end
	if not z.pincel or #segs < 3 then
		return out, nil
	end
	local m, size = V(0, 0, 0), 0
	for _, s in segs do
		m += (s[1] + s[2]) / 2
	end
	m /= #segs
	for _, s in segs do
		size += (s[1] - m).Magnitude / #segs
	end
	local heart = m - n * (size * self:azar(0.05, 0.4))
	for _, s in segs do
		tri(out, s[2], s[1], heart, 0.75, 0.75, 0.25)
	end
	if size < 0.05 or vacio then
		return out, nil
	end
	local ember = { p = {}, q = {}, pincel = nil }
	for _, s in segs do
		local a, b = s[2]:Lerp(heart, 0.45) + n * 0.008, s[1]:Lerp(heart, 0.45) + n * 0.008
		tri(ember, a, b, heart + n * 0.012)
	end
	return out, ember
end

local function pintar(b: Pincel, shade: number, q: any): Color3
	if type(q) ~= "number" then
		return if shade < 0.5 then q:Lerp(b.sombra, math.clamp(0.5 - shade, 0, 0.45)) else q:Lerp(WHITE, math.clamp((shade - 0.7) * 0.35, 0, 0.3))
	end
	local t = shade + q
	if t < 0 then
		return b.sombra:Lerp(BLACK, math.min(-t * 0.6, 0.45))
	elseif t <= 1 then
		return b.sombra:Lerp(b.cara, t)
	end
	return b.cara:Lerp(b.luz, math.min(t - 1, 1))
end

-- Mallas de la figura: cuerpo = triángulos (tres puntos seguidos), color = uno por punto, brillo = triángulos de luz.
-- corte = altura por la que se ha roto, o nil si está entera.
function Taller:mallas(corte: number?)
	local cuerpo, color, brillo = {}, {}, {}
	local list = {}
	for _, z in self.piezas do
		if corte then
			local cut, ember = cortar(self, z, corte, z.fria)
			if cut then
				table.insert(list, cut)
			end
			if ember then
				table.insert(list, ember)
			end
		else
			table.insert(list, z)
		end
	end
	for _, z in list do
		if self.respira then
			self.respira()
		end
		local p, q, b = z.p, z.q, z.pincel
		if not b then
			table.move(p, 1, #p, #brillo + 1, brillo)
			continue
		end
		local low, high = math.huge, -math.huge
		for _, v in p do
			low, high = math.min(low, v.Y), math.max(high, v.Y)
		end
		local span = math.max(high - low, 0.02)
		for i = 1, #p, 3 do
			local n = (p[i + 1] - p[i]):Cross(p[i + 2] - p[i])
			local size = n.Magnitude
			if size < 1e-8 then
				continue
			end
			n /= size
			local shade = 0.40 + 0.24 * n.Y + 0.24 * n:Dot(SUN) + self:azar(-1, 1) * b.contraste
			for k = i, i + 2 do
				table.insert(cuerpo, p[k])
				table.insert(color, pintar(b, shade + ((p[k].Y - low) / span - 0.5) * 0.34, q[k]))
			end
		end
	end
	return cuerpo, color, brillo
end

return Taller
