-- DRILLVERSE · ACABADO DEL MAPA (Opus) · parche reproducible
-- Fase 1: llegada y plaza, más la paleta del exterior que la rodea (el suelo de la plaza es de Superficie).
--
-- CÓMO SE USA: Studio, en Edit, en una copia. Pegar entero en la barra de comandos o ejecutarlo con el MCP.
--   ACCION = "aplicar"   pone el acabado. Se puede repetir: deshace lo suyo y lo vuelve a poner, sin duplicar.
--   ACCION = "deshacer"  devuelve el mapa exactamente como estaba.
--   ACCION = "revisar"   no cambia nada: cuenta piezas y comprueba.
--
-- QUÉ TOCA
--   1. Color y material de piezas lisas que ya existen (tabla fija, se deshace sola).
--   2. Retoques sueltos en carteles y herrajes: guardan lo anterior en atributos MO_Color, MO_Material, MO_Reflejo y
--      MO_Densidad (los píxeles por stud de un rótulo grande, para que su letra llene la tabla).
--   3. Piezas nuevas en workspace.Map.MapaOpus.<Zona>: marcos, medallones y talla. Ancladas, sin colisión, sin
--      raycast, sin toque y sin sombra.
--   4. Navidad en workspace.Map.NavidadOpus.<Zona>, aparte, para conectarla al calendario.
-- QUÉ NO TOCA: posiciones, tamaños, colisiones, etiquetas, atributos del juego, textos, prompts, luces, rocas,
-- geodas, personajes, robots y taladros expuestos, portales ni la caja fuerte. Al acabar lo comprueba y lo dice.
-- Todo se talla en Studio: no sube ni descarga nada.

local ACCION = "aplicar" -- "aplicar" | "deshacer" | "revisar"
local ZONAS = { "Plaza", "Superficie", "ValleDeLasMinas", "Montanas", "Vagonetas" }
local NAVIDAD = true -- false: no crea NavidadOpus
local VERSION, FORZAR, LIMPIAR = 1, nil, true

------------------------------------------------------------------ BASE
local SS = game:GetService("ServerStorage")
local V, C, A, HEX, M = Vector3.new, CFrame.new, CFrame.Angles, Color3.fromHex, Enum.Material
local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi
local abs, max, min, floor, sqrt = math.abs, math.max, math.min, math.floor, math.sqrt
local ORO = 2.39996 -- ángulo áureo: reparte sin repetir

------------------------------------------------------------------ TALLA (sólidos hechos en Edit; nada se sube)
local G = { taller = nil }
local CAJA, FINO, LEJOS = Enum.CollisionFidelity.Box, Enum.RenderFidelity.Precise, Enum.RenderFidelity.Automatic

function G.caja(x, y, z, cf, color)
	local p = Instance.new("Part")
	p.Anchored = true
	p.Size = V(x, y, z)
	p.CFrame = cf or CFrame.identity
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	if color then
		p.Color = color
	end
	p.Parent = G.taller
	return p
end

function G.bola(r, cf, color)
	local p = G.caja(r * 2, r * 2, r * 2, cf, color)
	p.Shape = Enum.PartType.Ball
	return p
end

-- Cilindro de eje vertical.
function G.cil(r, h, cf, color)
	local p = G.caja(h, r * 2, r * 2, (cf or CFrame.identity) * A(0, 0, pi / 2), color)
	p.Shape = Enum.PartType.Cylinder
	return p
end

function G.restar(a, lista)
	local r = a:SubtractAsync(lista, CAJA, FINO)
	r.UsePartColor, r.Color, r.Anchored = true, a.Color, true
	r.Parent = G.taller
	a:Destroy()
	for _, p in lista do
		p:Destroy()
	end
	return r
end

-- Une conservando el color de cada pieza.
function G.unir(lista)
	if #lista == 1 then
		return lista[1]
	end
	local a = lista[1]
	local r = a:UnionAsync({ table.unpack(lista, 2) }, CAJA, FINO)
	r.Anchored = true
	r.Parent = G.taller
	for _, p in lista do
		p:Destroy()
	end
	return r
end

function G.cruzar(a, lista)
	local r = a:IntersectAsync(lista, CAJA, FINO)
	r.UsePartColor, r.Color, r.Anchored = true, a.Color, true
	r.Parent = G.taller
	a:Destroy()
	for _, p in lista do
		p:Destroy()
	end
	return r
end

function G.mover(p, cf)
	p.CFrame = cf * p.CFrame
	return p
end

-- Poliedro convexo: de una caja (lim, centrada en centro) queda lo que cumple x·n <= d en cada plano.
function G.casco(planos, lim, centro, color)
	centro = centro or Vector3.zero
	local big = max(lim.X, lim.Y, lim.Z) * 3
	local a = G.caja(lim.X, lim.Y, lim.Z, C(centro), color)
	local cortes = {}
	for _, p in planos do
		local n = p[1].Unit
		local q = n * (p[2] + big / 2) + (centro - n * centro:Dot(n))
		local up = if abs(n.Y) > 0.9 then Vector3.xAxis else Vector3.yAxis
		table.insert(cortes, G.caja(big, big, big, CFrame.lookAt(q, q + n, up), color))
	end
	return G.restar(a, cortes)
end

-- Plano que pasa por un punto con esa normal.
local function plano(n, p)
	n = n.Unit
	return { n, n:Dot(p) }
end

-- Prisma vertical de n lados: radio r0 abajo y r1 arriba, con bisel arriba (y abajo si bajo).
function G.prisma(n, r0, r1, y0, y1, bisel, color, giro, bajo)
	giro = giro or 0
	local k = cos(pi / n)
	local planos = {}
	local h = y1 - y0
	for i = 0, n - 1 do
		local a = giro + i * 2 * pi / n
		local d = V(cos(a), 0, sin(a))
		table.insert(planos, plano(V(d.X * h, (r0 - r1) * k, d.Z * h), d * r0 * k + V(0, y0, 0)))
		if bisel and bisel > 0 then
			table.insert(planos, plano(V(d.X, 1, d.Z), d * (r1 * k - bisel) + V(0, y1, 0)))
			if bajo then
				table.insert(planos, plano(V(d.X, -1, d.Z), d * (r0 * k - bisel) + V(0, y0, 0)))
			end
		end
	end
	local r = max(r0, r1)
	return G.casco(planos, V(r * 2.1, h, r * 2.1), V(0, (y0 + y1) / 2, 0), color)
end

-- Losa o tablón: caja con las esquinas en planta redondeadas (r) y el canto de arriba biselado (bx, by).
function G.losa(w, h, d, r, bx, by, color, abajo)
	local planos = {}
	local function borde(ang, dist)
		local n = V(cos(ang), 0, sin(ang))
		table.insert(planos, plano(V(n.X * by, bx, n.Z * by), n * (dist - bx) + V(0, h, 0)))
		if abajo then
			table.insert(planos, plano(V(n.X * by, -bx, n.Z * by), n * (dist - bx)))
		end
		return n
	end
	for k = 0, 3 do
		borde(k * pi / 2, (k % 2 == 0) and w / 2 or d / 2)
	end
	if r > 0 then
		for sx = -1, 1, 2 do
			for sz = -1, 1, 2 do
				for _, g in { 30, 60 } do
					local n = V(sx * cos(rad(g)), 0, sz * sin(rad(g)))
					local dist = (w / 2 - r) * abs(n.X) + (d / 2 - r) * abs(n.Z) + r
					table.insert(planos, { n, dist })
					borde(math.atan2(n.Z, n.X), dist)
				end
			end
		end
	end
	return G.casco(planos, V(w, h, d), V(0, h / 2, 0), color)
end

-- Bloque de roca: caja con caras algo torcidas y aristas matadas al azar. Base en y = 0.
function G.bloque(R, w, h, d, color, mata)
	mata = mata or 0.16
	local c = V(0, h / 2, 0)
	local planos = {}
	local function sop(n)
		return abs(n.X) * w / 2 + abs(n.Y) * h / 2 + abs(n.Z) * d / 2
	end
	local function meter(n, f)
		n = n.Unit
		table.insert(planos, { n, sop(n) * f + n:Dot(c) })
	end
	local j = function(k)
		return R:NextNumber(-k, k)
	end
	meter(V(1, j(0.12), j(0.12)), 0.97)
	meter(V(-1, j(0.12), j(0.12)), 0.97)
	meter(V(j(0.14), j(0.16), -1), 0.95)
	meter(V(j(0.06), 1, j(0.08)), 0.97)
	for sx = -1, 1, 2 do
		meter(V(sx / w, 1 / h, j(0.2) / d), 1 - mata * R:NextNumber(0.5, 1.2))
		meter(V(sx / w, j(0.2) / h, -1 / d), 1 - mata * R:NextNumber(0.6, 1.5))
		meter(V(sx / w, 1 / h, -1 / d), 1 - mata * R:NextNumber(0.9, 1.6))
	end
	meter(V(j(0.3) / w, 1 / h, -1 / d), 1 - mata * R:NextNumber(0.5, 1.2))
	return G.casco(planos, V(w, h, d), c, color)
end

-- Roca suelta facetada: medio elipsoide de caras planas. Se hunde un poco en el suelo.
function G.roca(R, rx, ry, rz, n, color, suelo)
	suelo = suelo or 0.22
	local planos = {}
	for i = 0, n - 1 do
		local y = 1 - (i + 0.5) / n * 1.3
		local r = sqrt(max(0, 1 - y * y))
		local a = i * ORO + R:NextNumber(-0.4, 0.4)
		local d = V(cos(a) * r, y + R:NextNumber(-0.12, 0.12), sin(a) * r).Unit
		local s = sqrt((d.X * rx) ^ 2 + (d.Y * ry) ^ 2 + (d.Z * rz) ^ 2)
		table.insert(planos, { d, s * R:NextNumber(0.8, 0.96) })
	end
	return G.casco(planos, V(rx * 2, ry * (1 + suelo), rz * 2), V(0, ry * (1 - suelo) / 2, 0), color)
end

-- Cúpula suave: medio elipsoide con pocas caras; el ángulo de suavizado hace el resto.
function G.cupula(rx, ry, rz, nl, R, jit, color, y0)
	local planos = {}
	for _, e in { { 12, 0 }, { 38, 0.5 }, { 64, 0 } } do
		local lat = rad(e[1])
		for i = 0, nl - 1 do
			local a = (i + e[2]) * 2 * pi / nl
			local d = V(cos(a) * cos(lat), sin(lat), sin(a) * cos(lat))
			local s = sqrt((d.X * rx) ^ 2 + (d.Y * ry) ^ 2 + (d.Z * rz) ^ 2)
			table.insert(planos, { d, s * (1 - (R and R:NextNumber(0, jit) or 0)) })
		end
	end
	y0 = y0 or 0
	return G.casco(planos, V(rx * 2, ry - y0, rz * 2), V(0, (ry + y0) / 2, 0), color)
end

-- Bola de caras suaves (copas, nubes): cubo con todas las aristas matadas.
function G.bulto(r, cf, color, f)
	f = f or 1
	local planos = {}
	for x = -1, 1 do
		for y = -1, 1 do
			for z = -1, 1 do
				local k = abs(x) + abs(y) + abs(z)
				if k > 1 then
					table.insert(planos, { V(x, y, z).Unit, r * (k == 2 and 1.14 or 1.2) * f })
				end
			end
		end
	end
	return G.mover(G.casco(planos, V(r * 2, r * 2, r * 2), nil, color), cf or CFrame.identity)
end

-- Cristal: prisma de n caras que se abre un poco y acaba en punta.
function G.cristal(R, r, h, n, color, cf)
	local planos = {}
	local cuello = h * R:NextNumber(0.6, 0.72)
	local punta = V(R:NextNumber(-0.25, 0.25) * r, h, R:NextNumber(-0.25, 0.25) * r)
	for i = 0, n - 1 do
		local a = i * 2 * pi / n + R:NextNumber(-0.12, 0.12)
		local d = V(cos(a), 0, sin(a))
		local rr = r * R:NextNumber(0.86, 1)
		table.insert(planos, plano(V(d.X, -0.1, d.Z), d * rr + V(0, cuello, 0)))
		local borde = d * rr + V(0, cuello + R:NextNumber(-0.05, 0.05) * h, 0)
		local lado = V(-d.Z, 0, d.X)
		table.insert(planos, plano(lado:Cross(punta - borde) * -1, punta))
	end
	return G.mover(G.casco(planos, V(r * 2.2, h, r * 2.2), V(0, h / 2, 0), color), cf or CFrame.identity)
end

-- Cinta plana (en el suelo): une cuadriláteros entre puntos {x, z} con ancho variable. Alto h.
function G.cinta(puntos, anchos, h, color)
	local lados = {}
	for i, p in puntos do
		local a, b = puntos[max(1, i - 1)], puntos[min(#puntos, i + 1)]
		local t = V(b[1] - a[1], 0, b[2] - a[2]).Unit
		local n = V(-t.Z, 0, t.X)
		local c, w = V(p[1], 0, p[2]), anchos[i] / 2
		lados[i] = { c + n * w, c - n * w }
	end
	local lista = {}
	for i = 1, #puntos - 1 do
		local q = { lados[i][1], lados[i + 1][1], lados[i + 1][2], lados[i][2] }
		local m = (q[1] + q[2] + q[3] + q[4]) / 4
		local planos, lim = {}, 0
		for k = 1, 4 do
			local a, b = q[k], q[k % 4 + 1]
			lim = max(lim, (a - m).Magnitude)
			if (b - a).Magnitude > 0.02 then
				local n = V(-(b - a).Z, 0, (b - a).X).Unit
				if n:Dot(m - a) > 0 then
					n = -n
				end
				table.insert(planos, { n, n:Dot(a - m) + (k % 2 == 0 and 0.03 or 0) })
			end
		end
		if #planos >= 3 then
			table.insert(lista, G.mover(G.casco(planos, V(lim * 2.2, h, lim * 2.2), V(0, h / 2, 0), color), C(m)))
		end
	end
	local u = G.unir(lista)
	u.UsePartColor, u.Color = true, color
	return u
end

-- Cinta en el aire: barras cortas de un punto al siguiente.
function G.tubo(puntos, ancho, alto, color, ups)
	local lista = {}
	for i = 1, #puntos - 1 do
		local a, b = puntos[i], puntos[i + 1]
		table.insert(lista, G.caja(ancho, alto, (b - a).Magnitude + ancho * 0.35, CFrame.lookAt((a + b) / 2, b, ups and ups[i] or Vector3.yAxis), color))
	end
	local u = G.unir(lista)
	u.UsePartColor, u.Color = true, color
	return u
end

------------------------------------------------------------------ JUEGO DE PIEZAS
-- Cada receta se talla una vez, se guarda en ServerStorage.MapaOpus_Kit y luego solo se copia y se estira.
-- Origen: centro de la base; frente hacia -Z.
local Kit = { orden = {}, receta = {}, pieza = {}, off = {}, tam = {}, tris = {} }

local function receta(nombre, angulo, fn)
	table.insert(Kit.orden, nombre)
	Kit.receta[nombre] = { fn = fn, angulo = angulo }
end

function Kit.preparar(version, forzar)
	local caja = SS:FindFirstChild("MapaOpus_Kit")
	if caja and caja:GetAttribute("Version") ~= version then
		caja:Destroy()
		caja = nil
	end
	if not caja then
		caja = Instance.new("Folder")
		caja.Name = "MapaOpus_Kit"
		caja:SetAttribute("Version", version)
		caja.Parent = SS
	end
	local fallos, nuevas = {}, 0
	for _, nombre in Kit.orden do
		local p = caja:FindFirstChild(nombre)
		if p and forzar and (forzar == true or forzar[nombre]) then
			p:Destroy()
			p = nil
		end
		if not p then
			G.taller = Instance.new("Folder")
			G.taller.Name = "MapaOpus_Taller"
			G.taller.Parent = SS
			local ok, r = pcall(Kit.receta[nombre].fn)
			if ok and r then
				p = r
				p.Name = nombre
				if p:IsA("PartOperation") then
					p.SmoothingAngle = Kit.receta[nombre].angulo
				end
				p:SetAttribute("off", p.CFrame) -- sitio y giro respecto al origen de la receta
				p.CFrame = CFrame.identity
				p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
				p.Material = M.SmoothPlastic
				p.Parent = caja
				nuevas += 1
			else
				table.insert(fallos, nombre .. ": " .. tostring(r))
			end
			G.taller:Destroy()
		end
		if p then
			Kit.pieza[nombre], Kit.off[nombre], Kit.tam[nombre] = p, p:GetAttribute("off"), p.Size
			Kit.tris[nombre] = p:IsA("PartOperation") and p.TriangleCount or 12
		end
	end
	return fallos, nuevas
end

-- Coloca una copia. escala: número o Vector3. color nil = colores tallados.
local puestas = 0
local function pon(nombre, cf, escala, color, mat, padre, extra)
	local t = Kit.pieza[nombre]
	if not t then
		error("falta la pieza " .. tostring(nombre))
	end
	local s = if typeof(escala) == "number" then V(escala, escala, escala) else escala or Vector3.one
	local p = t:Clone()
	p:SetAttribute("off", nil)
	local off = Kit.off[nombre]
	local e = s
	if s.X ~= s.Y or s.Y ~= s.Z then -- estirada: la escala va en los ejes propios de la pieza
		e = off:VectorToObjectSpace(s)
		e = V(abs(e.X), abs(e.Y), abs(e.Z))
	end
	p.Size = Kit.tam[nombre] * e
	p.CFrame = cf * C(off.Position * s) * off.Rotation
	if color then
		p.UsePartColor = true
		p.Color = color
	end
	if mat then
		p.Material = mat
	end
	if extra then
		for k, v in extra do
			p[k] = v
		end
	end
	p.Parent = padre
	puestas += 1
	return p
end

-- Caja normal del escenario, con los mismos valores por defecto que las piezas talladas.
local function barra(x, y, z, cf, color, mat, padre, extra)
	local p = Instance.new("Part")
	p.Anchored, p.CanCollide, p.CanQuery, p.CanTouch, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size, p.CFrame, p.Color, p.Material = V(x, y, z), cf, color, mat or M.SmoothPlastic
	if extra then
		for k, v in extra do
			p[k] = v
		end
	end
	p.Parent = padre
	puestas += 1
	return p
end
------------------------------------------------------------------ PALETA DE LAS PIEZAS NUEVAS
-- Los verdes pasan de 0.62 de saturación para que Navidad.client no los aclare.
local P = {
	oro = HEX("f2b430"), oroOsc = HEX("c4851c"), oroClaro = HEX("ffdc7a"),
	marino = HEX("20305f"), violetaOsc = HEX("46307a"), verdeOsc = HEX("14532f"), naranjaOsc = HEX("8f3f14"),
	granate = HEX("7a1f2b"), turquesa = HEX("0f4c55"), bosque = HEX("1b5a2c"),
	maderaOsc = HEX("4a2f20"), madera = HEX("8a5a34"),
	plata = HEX("c3ccdd"), plataOsc = HEX("7e89a6"), acero = HEX("3d4878"),
	cian = HEX("58e6ff"), violeta = HEX("8e4dff"),
	crema = HEX("fbf3e2"), verde = HEX("2b8a4b"),
	nieve = HEX("f4f8ff"), rojo = HEX("cc2433"), rojoOsc = HEX("951823"), luz = HEX("ffcf73"),
	pino = { HEX("1c6f40"), HEX("23804a"), HEX("2f9656") },
}

------------------------------------------------------------------ RÓTULOS
-- Rectángulo con las cuatro esquinas en muesca, como los marcos de las láminas.
local function muesca(w, h, t, m, color)
	return G.unir({ G.caja(w - 2 * m, h, t, nil, color), G.caja(w, h - 2 * m, t, nil, color) })
end
-- Marco dorado de dos escalones que rodea un hueco. w y h, por fuera; t, fondo; b, ancho de la banda.
-- Se talla uno por medida: así las esquinas no se deforman.
local function marcoDe(w, h, t, b)
	local nombre = string.format("marco_%d_%d_%d_%d", math.round(w * 10), math.round(h * 10), math.round(t * 10), math.round(b * 100))
	if not Kit.receta[nombre] then
		receta(nombre, 0, function()
			local e = b * 1.35
			local bajo = G.restar(muesca(w, h, t, e, P.oroOsc), { muesca(w - 2 * b, h - 2 * b, t + 2, e, P.oroOsc) })
			local alto = G.restar(muesca(w - 0.5 * b, h - 0.5 * b, t + 0.18, e, P.oro), { muesca(w - 1.35 * b, h - 1.35 * b, t + 2, e, P.oro) })
			local lista = { bajo, alto }
			local r = math.clamp(b * 0.36, 0.09, 0.24)
			for sx = -1, 1, 2 do
				for sy = -1, 1, 2 do
					table.insert(lista, G.mover(G.prisma(6, r, r * 0.7, 0, t + 0.1, 0, P.oroClaro), C(sx * (w / 2 - b - e * 0.62), sy * (h / 2 - b - e * 0.62), 0) * A(-pi / 2, 0, 0) * C(0, -(t + 0.1) / 2, 0)))
				end
			end
			return G.unir(lista)
		end)
	end
	return nombre
end

-- Medallones: radio 1, mirando a -Z. El aro va aparte, en metal, y es el mismo para todos.
local function disco(n, r, z0, z1, bisel, color)
	return G.mover(G.prisma(n, r, r, 0, z1 - z0, bisel, color, pi / n), C(0, 0, -z0) * A(-pi / 2, 0, 0))
end
receta("aro", 25, function()
	local fuera = G.restar(disco(16, 1, -0.16, 0.2, 0.07, P.oro), { disco(16, 0.8, -1, 1, 0, P.oro) })
	local dentro = G.restar(disco(16, 0.84, -0.12, 0.13, 0, P.oroOsc), { disco(16, 0.74, -1, 1, 0, P.oro) })
	return G.unir({ fuera, dentro })
end)
local function medalla(nombre, fondo, fn)
	receta("medalla_" .. nombre, 28, function()
		local lista = { disco(16, 0.8, -0.12, 0.05, 0, fondo) }
		for _, p in fn() do
			table.insert(lista, p)
		end
		return G.unir(lista)
	end)
end
-- Broca cortada en diagonal: se lee la espiral.
local function broca()
	local lista = {}
	for k, e in { { 0.36, 0.66, 0.15, 0.27, P.plata }, { 0.66, 0.75, 0.22, 0.25, P.plataOsc }, { 0.75, 1.05, 0.3, 0.42, P.plata }, { 1.05, 1.14, 0.34, 0.37, P.plataOsc }, { 1.14, 1.44, 0.44, 0.53, P.plata } } do
		local y0, y1, r0, r1 = e[1], e[2], e[3], e[4]
		local planos = {}
		for i = 0, 9 do
			local a = i * pi / 5
			local d = V(cos(a), 0, sin(a))
			table.insert(planos, plano(V(d.X * (y1 - y0), r0 - r1, d.Z * (y1 - y0)), d * r0 + V(0, y0, 0)))
		end
		table.insert(planos, plano(V(-0.3, 1, 0), V(0, y1, 0)))
		table.insert(planos, plano(V(0.3, -1, 0), V(0, y0, 0)))
		table.insert(lista, G.casco(planos, V(r1 * 2.3, (y1 - y0) * 2.4, r1 * 2.3), V(0, (y0 + y1) / 2, 0), e[5]))
	end
	table.insert(lista, G.prisma(10, 0.02, 0.17, 0, 0.4, 0, P.cian))
	table.insert(lista, G.prisma(10, 0.62, 0.62, 1.42, 1.68, 0.06, P.oro, 0, true))
	table.insert(lista, G.prisma(10, 0.5, 0.42, 1.68, 1.92, 0.07, P.oroOsc))
	return lista
end
medalla("taladro", P.marino, function()
	local lista = broca()
	for _, p in lista do
		G.mover(p, C(0, 0, -0.34) * A(0, 0, rad(48)) * CFrame.new(0, -1.02, 0))
	end
	return lista
end)
receta("medalla_moneda", 25, function()
	local planos = {}
	for i = 0, 7 do
		local a = (i + 0.5) * pi / 4
		local d = V(cos(a), 0, sin(a))
		table.insert(planos, plano(V(d.X, 1.6, d.Z), d * 0.46 + V(0, 0.12, 0)))
	end
	local gema = G.mover(G.casco(planos, V(1.3, 0.3, 1.3), V(0, 0.15, 0), P.oroClaro), C(0, 0, -0.06) * A(-pi / 2, 0, 0))
	return G.unir({ disco(16, 0.8, -0.12, 0.05, 0, P.oroOsc), disco(8, 0.62, 0, 0.12, 0.05, P.oro), gema })
end)
medalla("robot", P.violetaOsc, function()
	return {
		G.mover(G.losa(1.02, 0.4, 0.8, 0.2, 0.09, 0.09, P.plata), C(0, -0.04, -0.03) * A(-pi / 2, 0, 0)),
		G.mover(G.losa(0.82, 0.46, 0.44, 0.14, 0.03, 0.03, P.marino), C(0, -0.04, -0.03) * A(-pi / 2, 0, 0)),
		G.caja(0.17, 0.2, 0.06, C(-0.2, -0.03, -0.5), P.cian), G.caja(0.17, 0.2, 0.06, C(0.2, -0.03, -0.5), P.cian),
		G.caja(0.14, 0.34, 0.24, C(-0.57, -0.04, -0.2), P.oro), G.caja(0.14, 0.34, 0.24, C(0.57, -0.04, -0.2), P.oro),
		G.caja(0.08, 0.2, 0.08, C(0, 0.45, -0.2), P.plataOsc), G.mover(G.prisma(6, 0.1, 0.1, -0.09, 0.09, 0.03, P.oro, 0, true), C(0, 0.58, -0.2)),
	}
end)
medalla("mochila", P.naranjaOsc, function()
	local lona, tapa = HEX("e2843a"), HEX("b85c22")
	return {
		G.mover(G.losa(0.86, 0.34, 0.96, 0.2, 0.09, 0.09, lona), C(0, -0.06, -0.03) * A(-pi / 2, 0, 0)),
		G.mover(G.losa(0.94, 0.42, 0.42, 0.18, 0.07, 0.07, tapa), C(0, 0.24, -0.03) * A(-pi / 2, 0, 0)),
		G.mover(G.losa(0.54, 0.46, 0.34, 0.1, 0.05, 0.05, tapa), C(0, -0.28, -0.03) * A(-pi / 2, 0, 0)),
		G.caja(0.12, 0.2, 0.08, C(0, 0.04, -0.48), P.oroClaro), G.caja(0.34, 0.1, 0.16, C(0, 0.52, -0.16), tapa),
	}
end)
medalla("hoja", P.bosque, function()
	local lista = {}
	for k, e in { { 0, 1, 0 }, { -52, 0.74, -0.06 }, { 52, 0.74, -0.06 } } do
		local l = e[2]
		local h = G.casco({
			plano(V(1, 0.42, 0), V(0.26, 0, 0)), plano(V(-1, 0.42, 0), V(-0.26, 0, 0)), plano(V(1, -1.1, 0), V(0.2, -0.3, 0)), plano(V(-1, -1.1, 0), V(-0.2, -0.3, 0)),
			plano(V(0.55, 0, -1), V(0, 0, -0.13)), plano(V(-0.55, 0, -1), V(0, 0, -0.13)),
		}, V(0.8, 1.9, 0.4), V(0, 0.2, 0), k == 1 and HEX("58c23a") or HEX("3fa32c"))
		h.Size *= l
		h.CFrame = C(h.Position * l)
		table.insert(lista, G.mover(h, C(0, -0.3, -0.1) * A(0, 0, -rad(e[1])) * C(0, 0.3 * l, e[3])))
	end
	return lista
end)
medalla("engranaje", P.turquesa, function()
	local lista = {}
	for k = 0, 3 do
		table.insert(lista, G.mover(G.caja(0.24, 1.18, 0.2, C(0, 0, -0.16), P.oro), A(0, 0, k * pi / 4)))
	end
	table.insert(lista, disco(12, 0.46, 0.02, 0.3, 0.06, P.oro))
	table.insert(lista, disco(8, 0.2, 0.2, 0.34, 0.03, P.marino))
	return { G.unir(lista) }
end)

------------------------------------------------------------------ TALLA DE POSTES Y FACHADAS
receta("collar", 20, function() -- abrazadera cuadrada de 1 x 0.4 con los cantos matados
	return G.losa(1, 0.4, 1, 0.1, 0.07, 0.07, P.oro, true)
end)
-- Banda en diagonal para un poste cuadrado de lado 1: cuatro seguidas se leen como una espiral.
receta("banda", 0, function()
	local n = V(-0.46, 1, -0.46).Unit
	return G.casco({ { V(1, 0, 0), 0.58 }, { V(-1, 0, 0), 0.58 }, { V(0, 0, 1), 0.58 }, { V(0, 0, -1), 0.58 }, { n, 0.15 }, { -n, 0.15 } }, V(1.3, 3, 1.3), nil, P.oro)
end)
receta("copa", 20, function() -- soporte de cristal: 1 de ancho
	return G.unir({ G.prisma(8, 0.3, 0.52, 0, 0.34, 0, P.oroOsc, pi / 8), G.prisma(8, 0.54, 0.54, 0.32, 0.52, 0.05, P.oro, pi / 8, true) })
end)
receta("gema", 0, function() -- cristal de seis caras, 1 de ancho y 2.4 de alto
	local planos = {}
	for i = 0, 5 do
		local a = i * pi / 3
		local d = V(cos(a), 0, sin(a))
		table.insert(planos, plano(V(d.X * 1.6, 0.8, d.Z * 1.6), V(0, 2.4, 0)))
		table.insert(planos, plano(V(d.X, -0.42, d.Z), V(0, 0, 0) + d * 0.24))
		table.insert(planos, { d, 0.46 })
	end
	return G.casco(planos, V(1.2, 2.4, 1.2), V(0, 1.2, 0), P.violeta)
end)
-- Faldón de toldo: ondas verdes y crema. 10 de ancho, cuelga de y = 0.
receta("faldon", 0, function()
	local lista = { G.caja(10, 0.2, 0.3, C(0, -0.1, 0), P.oroOsc) }
	for k = 0, 7 do
		local f = G.casco({
			{ V(0, 1, 0), -0.1 }, { V(1, 0, 0), 0.625 }, { V(-1, 0, 0), 0.625 }, { V(0.42, -1, 0).Unit, 0.94 }, { V(-0.42, -1, 0).Unit, 0.94 }, { V(1, -1, 0).Unit, 0.97 }, { V(-1, -1, 0).Unit, 0.97 },
		}, V(1.25, 1.1, 0.16), V(0, -0.55, 0), k % 2 == 0 and P.verde or P.crema)
		table.insert(lista, G.mover(f, C(-4.375 + k * 1.25, 0, 0)))
	end
	return G.unir(lista)
end)

------------------------------------------------------------------ EMBLEMA DE LA LOSA DE APARICIÓN
-- Remolino de dos brazos, aro y dos estrellas; 9.4 de diámetro y 0.12 de grueso.
receta("emblema", 0, function()
	local lista = { G.restar(G.prisma(24, 4.7, 4.7, 0, 0.12, 0, P.oro), { G.prisma(24, 4.34, 4.34, -1, 1, 0, P.oro) }) }
	for k = 0, 1 do
		local pts, anc = {}, {}
		for i = 0, 15 do
			local t = i / 15
			local a = rad(200 + 330 * t) + k * pi
			local r = 0.32 + 3.2 * t ^ 0.9
			table.insert(pts, { cos(a) * r, sin(a) * r })
			table.insert(anc, max(0.06, 0.95 * sin(pi * min(1, 0.06 + t * 0.94)) ^ 0.8))
		end
		table.insert(lista, G.cinta(pts, anc, 0.12, P.oro))
	end
	return G.unir(lista)
end)
receta("estrella4", 0, function() -- 2 x 2, para el suelo
	local lista = {}
	for k = 0, 1 do
		local planos = {}
		for sx = -1, 1, 2 do
			for sz = -1, 1, 2 do
				table.insert(planos, plano(V(sx, 0, sz * 0.24), V(0, 0, sz * 1)))
			end
		end
		table.insert(lista, G.mover(G.casco(planos, V(2.2, 0.12, 2.2), V(0, 0.06, 0), P.oro), A(0, k * pi / 2, 0)))
	end
	return G.unir(lista)
end)
------------------------------------------------------------------ PIEZAS DE NAVIDAD
-- Goterón de nieve: una U plana con el canto de abajo redondeado. Cuelga de y = 0 y mide a de ancho por l de largo.
local function goteron(a, l, g)
	return G.casco({
		{ V(0.55, -1, 0).Unit, (l - a * 0.2) * 0.876 }, { V(-0.55, -1, 0).Unit, (l - a * 0.2) * 0.876 }, { V(0, -1, 0), l * 0.94 },
		plano(V(1.3, 0, -1), V(a / 2, 0, -g * 0.2)), plano(V(-1.3, 0, -1), V(-a / 2, 0, -g * 0.2)), plano(V(0, -0.8, -1), V(0, -l * 0.6, -g / 2)),
	}, V(a, l + 0.3, g), V(0, -l / 2 + 0.15, 0), P.nieve)
end
local function alero(gotas) -- 10 de ancho y 1.7 de fondo; el borde colgante mira a -Z
	local lista = { G.casco({
		plano(V(0, 1, -0.9), V(0, 0.3, -0.95)), plano(V(0, 1, -0.3), V(0, 0.5, -0.55)), plano(V(0, 1, 0.5), V(0, 0.46, 0.5)),
		plano(V(1, 0.5, 0), V(5.05, 0.2, 0)), plano(V(-1, 0.5, 0), V(-5.05, 0.2, 0)), plano(V(1, 0, -1), V(4.8, 0, -0.95)), plano(V(-1, 0, -1), V(-4.8, 0, -0.95)),
	}, V(10.2, 0.6, 1.9), V(0, 0.26, 0), P.nieve) }
	for _, e in gotas do
		table.insert(lista, G.mover(goteron(e[2], e[3], 0.42), C(e[1], 0.16, -0.86)))
	end
	return G.unir(lista)
end
receta("nieve_alero", 62, function()
	return alero({ { -4.1, 1.5, 0.75 }, { -2.5, 1.2, 1.15 }, { -0.7, 1.9, 0.7 }, { 1.2, 1.3, 1.3 }, { 2.9, 1.4, 0.8 }, { 4.4, 1, 1.05 } })
end)
receta("nieve_alero_b", 62, function()
	return alero({ { -4.3, 1.1, 1.2 }, { -2.8, 1.9, 0.65 }, { -0.9, 1.3, 0.95 }, { 0.8, 1.7, 0.7 }, { 2.6, 1.2, 1.35 }, { 4.2, 1.4, 0.75 } })
end)
receta("nieve_lomo", 62, function() -- lomo de 10 x 2 para cumbreras, vigas y tablas
	local function lomo(l, a, h, x)
		return G.mover(G.casco({
			plano(V(0, 1, 0.55), V(0, h, a * 0.16)), plano(V(0, 1, -0.55), V(0, h, -a * 0.16)), plano(V(0, 0.45, 1), V(0, h * 0.3, a / 2)), plano(V(0, 0.45, -1), V(0, h * 0.3, -a / 2)),
			plano(V(0.5, 1, 0), V(l / 2 - 0.9, h, 0)), plano(V(-0.5, 1, 0), V(-l / 2 + 0.9, h, 0)),
			plano(V(1, 0.2, 0.7), V(l / 2 - 0.1, 0, a * 0.2)), plano(V(1, 0.2, -0.7), V(l / 2 - 0.1, 0, -a * 0.2)), plano(V(-1, 0.2, 0.7), V(-l / 2 + 0.1, 0, a * 0.2)), plano(V(-1, 0.2, -0.7), V(-l / 2 + 0.1, 0, -a * 0.2)),
		}, V(l, h, a), V(0, h / 2, 0), P.nieve), C(x, 0, 0))
	end
	return G.unir({ lomo(6.4, 2, 0.62, -1.8), lomo(4.6, 1.7, 0.5, 2.7), lomo(3, 2.2, 0.42, 0.6) })
end)
receta("nieve_gorro", 62, function() -- remate cuadrado de 2 x 2
	return G.unir({ G.losa(2, 0.46, 2, 0.45, 0.42, 0.32, P.nieve), G.mover(goteron(0.9, 0.6, 0.3), C(-0.35, 0.12, -0.9)), G.mover(goteron(0.7, 0.42, 0.3), C(0.45, 0.12, -0.9)) })
end)
receta("nieve_monton", 70, function() -- montón de 7 x 1.5 x 4.6
	local function bulto(rx, ry, rz, x, z, giro)
		local planos = {}
		for i = 0, 6 do
			local a = giro + i * 2 * pi / 7
			for _, lat in { 22, 56 } do
				local d = V(cos(a) * cos(rad(lat)), sin(rad(lat)), sin(a) * cos(rad(lat)))
				table.insert(planos, { d, sqrt((d.X * rx) ^ 2 + (d.Y * ry) ^ 2 + (d.Z * rz) ^ 2) * 0.97 })
			end
		end
		return G.mover(G.casco(planos, V(rx * 2, ry, rz * 2), V(0, ry / 2, 0), P.nieve), C(x, 0, z))
	end
	return G.unir({ bulto(2.5, 1.5, 2.1, 0, 0, 0.2), bulto(1.7, 0.95, 1.5, -2.1, 0.5, 0.7), bulto(1.5, 0.75, 1.3, 2.1, -0.3, 0) })
end)
receta("carambanos", 0, function() -- 10 de ancho, cuelgan de y = 0
	local R = Random.new(4)
	local lista = {}
	for i = 0, 9 do
		local l = R:NextNumber(0.35, 1.05)
		table.insert(lista, G.mover(G.prisma(5, 0.02, 0.13 + l * 0.05, 0, l, 0, HEX("d6ecff"), i), C(-4.6 + i * 1.02 + R:NextNumber(-0.25, 0.25), -l, R:NextNumber(-0.1, 0.1))))
	end
	return G.unir(lista)
end)

-- Guirnalda fina de abeto entre (-3, 0) y (3, 0), con 0.9 de caída: conos cortos encadenados. Las luces van aparte.
local function curva(t)
	return V(-3 + 6 * t, -0.9 * sin(pi * t), 0)
end
receta("guirnalda", 0, function()
	local lista, n = { G.caja(0.12, 0.12, 0.12, C(curva(0.5)), P.pino[1]) }, 13 -- la primera va recta: marca los ejes
	for i = 0, n - 1 do
		local a, b = curva(i / n), curva((i + 1) / n)
		local cf = CFrame.lookAt(a, b) * A(-pi / 2, 0, 0)
		table.insert(lista, G.mover(G.prisma(6, 0.27, 0.13, 0, (b - a).Magnitude + 0.1, 0, P.pino[i % 3 + 1], i * 0.5), cf))
	end
	for _, t in { 0.16, 0.42, 0.63, 0.86 } do
		table.insert(lista, G.mover(G.prisma(6, 0.13, 0.13, -0.12, 0.12, 0.05, P.rojo, 0, true), C(curva(t) + V(0, 0.06, -0.24))))
	end
	return G.unir(lista)
end)
receta("luces", 0, function()
	local lista = {}
	for i = 0, 6 do
		table.insert(lista, G.caja(0.2, 0.26, 0.2, C(curva(0.07 + i * 0.143) + V(0, -0.3, -0.12)) * A(0, i, i > 0 and 0.3 or 0), P.luz))
	end
	return G.unir(lista)
end)
receta("lazo", 25, function() -- lazo mirando a -Z, 2.3 de ancho
	local lista = { G.mover(G.losa(0.5, 0.42, 0.5, 0.12, 0.09, 0.09, P.rojoOsc, true), C(0, 0.25, -0.12) * A(-pi / 2, 0, 0)) }
	for s = -1, 1, 2 do
		local ala = G.casco({
			plano(V(-s * 0.46, 1, 0), V(0, 0.13, 0)), plano(V(-s * 0.32, -1, 0), V(0, -0.13, 0)), plano(V(s, 0.4, 0), V(s * 1.08, 0.3, 0)), plano(V(s, -0.4, 0), V(s * 1.08, -0.2, 0)),
			plano(V(s * 0.3, 0, -1), V(0, 0, -0.28)), { V(-s, 0, 0), 0 },
		}, V(2.4, 1.6, 0.5), nil, P.rojo)
		table.insert(lista, G.mover(ala, C(0, 0.27, 0) * A(0, 0, s * 0.2)))
		local cola = G.casco({
			plano(V(s, 0.25, 0), V(s * 0.3, 0, 0)), plano(V(-s, 0.05, 0), V(-s * 0.08, 0, 0)), plano(V(s * 0.6, -1, 0), V(s * 0.24, -1.2, 0)),
		}, V(2, 2.6, 0.18), V(0, -0.15, 0), P.rojo)
		table.insert(lista, G.mover(cola, A(0, 0, s * 0.24)))
	end
	return G.unir(lista)
end)
receta("acebo", 0, function() -- tres hojas y tres bayas, 2 de ancho, apoyado en y = 0
	local lista = {}
	for k, a in { 20, 140, 260 } do
		local h = G.casco({
			plano(V(1, 0, 1.7), V(1.15, 0, 0)), plano(V(1, 0, -1.7), V(1.15, 0, 0)), plano(V(-1, 0, 0.8), V(0, 0, 0)), plano(V(-1, 0, -0.8), V(0, 0, 0)), plano(V(0, 1, 0.5), V(0, 0.1, 0)), plano(V(0, 1, -0.5), V(0, 0.1, 0)),
		}, V(2.4, 0.26, 1.4), nil, P.pino[k])
		table.insert(lista, G.mover(h, C(0, 0.16, 0) * A(0, rad(a), 0) * A(0, 0, rad(16))))
		table.insert(lista, G.mover(G.prisma(6, 0.19, 0.19, 0, 0.36, 0.08, P.rojo, 0, true), C(cos(k * 2.1) * 0.23, 0.16, sin(k * 2.1) * 0.23)))
	end
	return G.unir(lista)
end)
-- Adornos del oficio, con su hilo; cuelgan de y = 0.
receta("adorno_engranaje", 0, function()
	local lista = { G.caja(0.06, 0.7, 0.06, C(0, -0.35, 0), P.oroOsc) }
	local centro = C(0, -1.2, 0)
	for k = 0, 3 do
		table.insert(lista, G.mover(G.caja(0.3, 1.16, 0.18, nil, P.oro), centro * A(0, 0, k * pi / 4)))
	end
	table.insert(lista, G.mover(G.prisma(8, 0.46, 0.46, -0.12, 0.12, 0.04, P.oro, pi / 8, true), centro * A(-pi / 2, 0, 0)))
	table.insert(lista, G.mover(G.prisma(8, 0.2, 0.2, -0.17, 0.17, 0.04, P.marino, pi / 8, true), centro * A(-pi / 2, 0, 0)))
	return G.unir(lista)
end)
receta("adorno_gema", 0, function()
	local planos = {}
	for i = 0, 5 do
		local a = i * pi / 3
		local d = V(cos(a), 0, sin(a))
		table.insert(planos, plano(V(d.X, 0.75, d.Z), V(0, -0.72, 0) + d * 0.22))
		table.insert(planos, plano(V(d.X * 1.2, -0.62, d.Z * 1.2), V(0, -1.95, 0)))
	end
	return G.unir({ G.casco(planos, V(1.3, 1.3, 1.3), V(0, -1.35, 0), P.cian), G.caja(0.06, 0.6, 0.06, C(0, -0.3, 0), P.oroOsc), G.prisma(6, 0.24, 0.16, -0.78, -0.56, 0, P.oro) })
end)
------------------------------------------------------------------ TABLA DE COLOR Y MATERIAL
-- Cada entrada son 12 cifras: color de antes (siempre en SmoothPlastic) y color de ahora. La relación es uno a uno,
-- así que se deshace exacta sin guardar nada en las piezas.
local TABLA = {
	ClayRoofTiles = "8a543eb25540 965f46c2634b 7c4a38a24a38 6b4130843d2d",
	Grass = "7a9c54679f46 86a35a75a64b 71934f5f9641 91ac7c779e63 89a8786e9b5f 82a17568945d",
	Ground = "84684c795a43 8a6f547f614b",
	Limestone = "807d779a909c 8e8a82a89daa 9b968db5a9b7 ac8e66af9a94 8c8478a69ba8 7e766c988e9a d0bb8ecab7b1 a48058bba7a4 d8c496d0bdb7 b08c62c8b4af \z
		9c9891b6aab8 4a4845655e66 9d8261a4918c a48866a99591 d8c397d0bdb8 96918ab0a5b2 6f6b6489818b 8d8983a79ca9 92846a9b8f8b 7470698e8590 \z
		8c8984a79ba8 73706b8d848f 67635d817983 a19c93bbafbd 7a756e948b96 a5a098bfb3c1 64605b7e7680 6a665f847c86 8b877ea59ba7 a0835ea6918c \z
		7f7c75998f9b 99958eb3a7b5 6b6963857d87 7c7972968d98 96928cb1a5b2 726c628c838e 77736c918893 4c4a47676068 a5a29dc0b3c1",
	Metal = "4a4a503a415d 7c7c815b6693 65656a4b5579 5f5f65485174 60606a4c5579 77777b57628c 76767e59648f 5a5a62464e71 7777805a6592 72727956608a \z
		606066495175 848b65c2831e 986855c4851c 6f7d86c3841d",
	Neon = "424a54dc9f4c",
	Plaster = "e0d3baefe0c6",
	Slate = "88837b8b8497 7e7972807a8b 908373868197 817c74837d8f 9296938d879f 8c908d878197 9ca09e9992ac 9691879a93a8 8d887f90899d 8a857d8d8799 \z
		87827a8a8396 89847c8c8598 868179898295 8b867e8f889b 858078888193 8f8a82938c9f 8c877f90899c 8b8f8d857f96 847f77878092 7f7a73817b8c \z
		8e918f878299 837e76857f91 9b9f9d9891ab 7d78717f798a 807b74827c8d 5c6c764d628f 9498958f89a2 8c908e868297 8e929089839a 9397948e88a0 \z
		7d797180798a 9195928c869e 827d75847e90 817c75847d8f 959996918ba3 8d918f888299 9094918b859c 827d76857e90 8f93908a849b 747c5045835f \z
		a8a296aea5bd 7e7a72817a8b 9c968ba098af 8e928f8a839a 7f7b73827b8c 9396948e879f 807b73827b8d 8c877e8f889c 817d75857d8f 8f93918b849b \z
		8b867d8e879b 837e77867f91 807c74837c8d 9497958f88a0 9598969089a2 7f7a72817a8c 827e76867e90 918c85968fa2 9295938d869e 9194928c859c \z
		8d918e878399 969997928ba3 969996918ca3 847f78878192 9094928b869c 848078888192 837f77877f91 86817a898395 8d877f91899d 52606a425580 \z
		6870483a7453 80895a52936c 8c867e90889c 6878825b73a3 908b84958ea1 908c84968ea1 969a97928ca4 8a857c8d8699 928d869790a3 8b857d8f879b \z
		2e363b26304f 8d8880918a9d 9195938c879e 8f8a83948d9f 452a1f5c2a20 9598958f8aa2 938e879891a4 3a3e281e4633 8d8881918b9d 858079888293 \z
		928e879791a3 858179898293 8c888091899c 8e8981928b9e 9093918a859b 8e8982928c9e 8d908e868198 8f929089849a 8a847c8e8699 8c8780908a9c \z
		938f879991a4 7e797180798b 89837b8d8598 928e869890a3 89847b8c8698 86827a8a8395 8c8f8d867f96 938f889992a4 8f8b83958d9f 908b83948da1 \z
		918d85978fa2 8b867f90889b 8d8981928b9d 8a867e8e8799 89847d8d8698 89857d8e8698 9296948d889f 5a603e285f45 8a857e8f8799 47545c38497a \z
		88847c8c8597",
	SmoothPlastic = "678445568438 89a76677a759 7a9c52669c43 3d5d442a6145 38543e27573f 5172583e7759 39563f285940 5c7b634b8065 466a4e306e4f 3c5b43295f44 \z
		3a5941275d41 56775d437c5f 4b6e53367254 65846654896a 446346326748 5f80614c8565 5074523b7955 557857417d5a 415f432f6345 5a7c5c47815f \z
		436144316547 466648336a4b 405c41306044 496952366d52 4f6e583d7259 34503c23533c 36543f24573f 3e6048296448 35523d24553d 314c39214f39 \z
		55735d44785e 43644d2f684d 324e3b21513a 709254609549 8ca77680aa6e 64834b558641 62864851893d 80964c70993e 567a42467c38 6b8d525b9048 \z
		7094505e9744 879c56799f49 5c78454f7a3c 67864d588943 6e8a56618d4d 78985e699b54 60814d528444 789a5a689d4f 52703c447233 708a54638d4b \z
		6b7e3f5e8133 768e4e689143 4866373b682f 5e7c434f7e39 587840497a36 445d32385f2a 5a7b424b7d38 71925a629550 5969354e6b2b 738744658a38 \z
		8ca05d7ea351 758a45668d38 678849578b3e 4e6738426930 7e9e616fa156 64854854883d 3c552e315727 4f703c407233 4d6d3b3f6f32 62884e528b44 \z
		668754588a4b 548c40438f39 5974434c763a 487c3a377e33 629c484f9f40 80b0566ab448 56864943893e 70a8505bab45 497b383a7d32 709a4b5d9d3f \z
		56893f458c38 6293464f963c 6ea35657a648 7bae5e64b150 8ab66375ba54 61954f4b9842 3f6d33306f2c 5c80464c833c 6e92505d9544",
	Wood = "60442e593a26 926a46916039 845e3e835432 9e754f9c6a42 6048365e4130 513d2d4f3728 6c523e6b4b36 c6a87ac29d6f 735a4772533f 6c503a6a4833 \z
		79614f785b48 6a503a684933 7a543e794b34 5a4431583e2b b09064ac8559 4e3725492f1f 8165487e5d40 56402e543a28 5c44315a3d2b 60422a593822 \z
		765e4b755843 3d2a1f39241a 967654936c4b 493523442d1d 865e4685543b 6e4c396d4430 4f382549301f 7050386e4830 9c7e5e997555 6f56426e4f3a \z
		7a563a794d2f ab8867a97e5b 5c412b563723 6e50386c4831 805d3d7f5432 8b66458a5c39 74523673492c 5139274b3120 a78260a57854 503a264a321f \z
		563d29503422 957459946b4f a17e5f9f7554 a98564a77b58 543c2a523624 77887e4d8794 888f6a6aa583 937965a8574a 7e63467b5b3e 694f3a684832 \z
		5f4130583728 ac8969aa805d 89685588604c 96683e955e32 5c422e563927 b08048ae753b 664a31654328 6074682f6673 765437754b2c 80624a8c3b30 \z
		a27b57a0714a 5f48345d412e 75584173503a a8684aa6593a 966046955339 6b52346a4b2b 6e4e326d4628 b0775cae6a4e 925324915731 874c2186502d \z
		58432b523a24 745438734c2e 9e59279c5d35 5c3e28563421 896943886037",
}
------------------------------------------------------------------ LO QUE NO SE TOCA
-- Rocas jugables, geodas, personajes, robots y taladros expuestos, caja fuerte, portales y zonas de juego.
local CS = game:GetService("CollectionService")
local MAPA = workspace:WaitForChild("Map")
local INTOCABLE = {}
local function marcarIntocables()
	table.clear(INTOCABLE)
	for _, t in { "QuestNpc", "GachaMachine", "RobotExpo", "Rock", "Spin", "LegacyAltar", "FieldBarrier", "PveCamp", "PveSafeSpawn", "BrainbotTaller", "PuertaViaje" } do
		for _, d in CS:GetTagged(t) do
			INTOCABLE[d] = true
		end
	end
	for _, d in MAPA:GetDescendants() do
		if d:IsA("Humanoid") then
			INTOCABLE[d.Parent] = true
		elseif d.Name == "CajaFuerte" or d.Name == "Expo" or d.Name == "SellPad" then
			INTOCABLE[d] = true
		end
	end
	for _, n in { "MapaOpus", "NavidadOpus" } do
		local g = MAPA:FindFirstChild(n)
		if g then
			INTOCABLE[g] = true
		end
	end
end
-- Recorre las piezas de una zona sin entrar en lo intocable.
local function cadaPieza(raiz, fn)
	if INTOCABLE[raiz] then
		return
	end
	if raiz:IsA("BasePart") then
		fn(raiz)
	end
	for _, h in raiz:GetChildren() do
		cadaPieza(h, fn)
	end
end

------------------------------------------------------------------ PALETA
local LISO = M.SmoothPlastic
local IDA, VUELTA = {}, {}
for mat, txt in TABLA do
	for a, b in txt:gmatch("(%x%x%x%x%x%x)(%x%x%x%x%x%x)") do
		IDA[a] = { HEX(b), M[mat] }
		VUELTA[mat .. b] = HEX(a)
	end
end
local function pintar(raiz)
	local n = 0
	cadaPieza(raiz, function(p)
		if p.Material == LISO then
			local q = IDA[p.Color:ToHex()]
			if q then
				p.Color, p.Material = q[1], q[2]
				n += 1
			end
		end
	end)
	return n
end
local function despintar(raiz)
	local n = 0
	cadaPieza(raiz, function(p)
		local c = VUELTA[p.Material.Name .. p.Color:ToHex()]
		if c then
			p.Color, p.Material = c, LISO
			n += 1
		end
	end)
	return n
end
------------------------------------------------------------------ RETOQUES REVERSIBLES Y GRUPOS
-- Cambio suelto en una pieza que ya existe: guarda lo que había en un atributo propio (MO_...) y se puede deshacer.
local PROPIO = { Color = "MO_Color", Material = "MO_Material", Reflectance = "MO_Reflejo" }
local function retocar(p, cambios)
	for k, v in cambios do
		if p:GetAttribute(PROPIO[k]) == nil then
			local antes = p[k]
			p:SetAttribute(PROPIO[k], if typeof(antes) == "EnumItem" then antes.Name else antes)
		end
		p[k] = v
	end
end
local function desretocar(raiz)
	local n = 0
	for _, p in raiz:GetDescendants() do
		if p:IsA("SurfaceGui") and p:GetAttribute("MO_Densidad") then
			p.PixelsPerStud = p:GetAttribute("MO_Densidad")
			p:SetAttribute("MO_Densidad", nil)
			n += 1
		elseif p:IsA("BasePart") and next(p:GetAttributes()) then
			for k, a in PROPIO do
				local v = p:GetAttribute(a)
				if v ~= nil then
					p[k] = if k == "Material" then M[v] else v
					p:SetAttribute(a, nil)
					n += 1
				end
			end
		end
	end
	return n
end
-- Grupo propio vacío: workspace.Map.<raiz>.<zona>. Si ya estaba, se quita y se hace de nuevo.
local function grupo(raiz, zona, crear)
	local g = MAPA:FindFirstChild(raiz)
	if not g and crear then
		g = Instance.new("Folder")
		g.Name = raiz
		g.Parent = MAPA
	end
	if not g then
		return nil
	end
	local z = g:FindFirstChild(zona)
	if z then
		z:Destroy()
	end
	if not crear then
		if #g:GetChildren() == 0 then
			g:Destroy()
		end
		return nil
	end
	z = Instance.new("Folder")
	z.Name = zona
	z.Parent = g
	return z
end

------------------------------------------------------------------ CARTELES
local ORO = { Color = P.oro, Material = M.Metal }
local function cerca(a, b, t)
	return abs(a - b) <= (t or 0.06)
end
-- Roblox no dibuja letra de más de 100 px: en las tablas grandes el texto se quedaba pequeño. Se baja la densidad del
-- rótulo para que la misma etiqueta, con el mismo texto, llene su tabla y se lea de más lejos.
local TS = game:GetService("TextService")
local function letraGrande(cara)
	for _, g in cara:GetChildren() do
		local l = g:IsA("SurfaceGui") and g.SizingMode == Enum.SurfaceGuiSizingMode.PixelsPerStud and g:FindFirstChildWhichIsA("TextLabel")
		if l and l.TextScaled and l.Text ~= "" then
			local d = g.PixelsPerStud
			local b = TS:GetTextSize(l.Text, 100, l.Font, Vector2.new(1e5, 1e5))
			local k = min(cara.Size.X * d * l.Size.X.Scale * 0.88 / b.X, cara.Size.Y * d * l.Size.Y.Scale * 0.86 / b.Y)
			if k > 1.12 then
				g:SetAttribute("MO_Densidad", d)
				g.PixelsPerStud = d / k
			end
		end
	end
end
-- Medallón de oficio. cf mira a -Z.
local function medallon(cf, r, nombre, padre)
	pon("aro", cf, r, nil, M.Metal, padre)
	pon("medalla_" .. nombre, cf, r, nil, nil, padre)
end
-- Marco pendiente de tallar: se apuntan todas las medidas antes de preparar el juego de piezas.
local function marcoCartel(cara, o)
	local w, h = cara.Size.X, cara.Size.Y
	return marcoDe(w + (o.mas or -0.1), h + (o.mas or -0.1), o.fondo or 1.16, o.banda or math.clamp(h * 0.11, 0.2, 0.5))
end
-- Placa de esmalte: la tabla y su texto se quedan; cambia el color y se le pega el marco.
local function placa(cara, o, padre)
	retocar(cara, { Color = o.esmalte, Material = M.SmoothPlastic, Reflectance = 0.04 })
	letraGrande(cara)
	local w, h = cara.Size.X, cara.Size.Y
	for _, d in cara.Parent:GetChildren() do -- listones de madera y herrajes que ya rodean la tabla
		if d ~= cara and d:IsA("BasePart") and (d.Position - cara.Position).Magnitude < w then
			local q, s = cara.CFrame:PointToObjectSpace(d.Position), d.Size
			if abs(q.X) < 0.1 and cerca(abs(q.Y), h / 2 + 0.05, 0.2) and cerca(s.X, w + 0.2, 0.3) and s.Y < 0.7 then
				retocar(d, { Color = P.maderaOsc, Material = M.Wood })
			elseif cerca(abs(q.X), w / 2 + 0.1) and abs(q.Y) < 0.1 and cerca(s.Y, h + 1, 0.1) and s.X < 0.8 then
				retocar(d, { Color = P.maderaOsc, Material = M.Wood })
			elseif cerca(abs(q.X), w / 2 + 0.1) and cerca(abs(q.Y), h / 2 - 0.3) and s.X < 0.5 then
				retocar(d, ORO)
			end
		end
	end
	pon(marcoCartel(cara, o), cara.CFrame, 1, nil, M.Metal, padre)
	if o.medalla then
		local r = o.radio or 1.3
		medallon(cara.CFrame * C(0, h / 2 + (o.sube or 0.5) + r * 0.62, -(o.sale or 0.6)), r, o.medalla, padre)
		if o.dosCaras then
			medallon(cara.CFrame * A(0, pi, 0) * C(0, h / 2 + (o.sube or 0.5) + r * 0.62, -(o.sale or 0.6)), r, o.medalla, padre)
		end
	end
end
-- Abrazadera dorada para un poste cuadrado de lado l. cf: centro del poste a la altura de la base de la abrazadera.
local function abrazadera(cf, l, alto, padre)
	pon("collar", cf, V(l + 0.34, alto / 0.4, l + 0.34), nil, M.Metal, padre)
end

------------------------------------------------------------------ NAVIDAD COLOCADA
-- Nieve en el borde de un tejado. cf: marco de la casa; de x0 a x1; y, cara de arriba de la teja; z, borde (hacia -Z).
local function nieveAlero(cf, x0, x1, y, z, padre, semilla)
	local ancho = x1 - x0
	local n = max(1, math.round(ancho / 7.4))
	for i = 1, n do
		local w = ancho / n
		pon((i + (semilla or 0)) % 2 == 0 and "nieve_alero" or "nieve_alero_b", cf * C(x0 + w * (i - 0.5), y, z + 0.72), V(w / 10, 0.9 + 0.12 * ((i + (semilla or 0)) % 3), 0.86), nil, M.Snow, padre)
	end
end
-- Lomo de nieve de largo l y fondo f sobre una cara plana (cf en el centro de la cara, X a lo largo).
local function nieveLomo(cf, l, f, padre, alto)
	pon("nieve_lomo", cf, V(l / 10, alto or 0.7, f / 2.2), nil, M.Snow, padre)
end
-- Guirnalda fina de a a b, con las bolas hacia el lado que se mira.
local function tender(a, b, frente, padre, caida, luces)
	local x = (b - a).Unit
	local z = x:Cross(V(0, 1, 0)).Unit
	if z:Dot(frente) > 0 then
		x, z = -x, -z
	end
	local cf = CFrame.fromMatrix((a + b) / 2, x, z:Cross(x), z)
	local e = V((b - a).Magnitude / 6, (caida or 0.9) / 0.9, 1)
	pon("guirnalda", cf, e, nil, nil, padre)
	if luces then
		pon("luces", cf, e, nil, M.Neon, padre)
	end
end
-- Casa de la plaza: cornisas nevadas, copete de la chimenea, alféizares y dos adornos de taller en las esquinas.
local function casaNevada(c, padre, semilla)
	local e, cf = c.e, c.cf
	local W, D, h = e.w + 3.24, e.d + 4.8, e.h
	local borde, hueco = -(D / 2 + 0.72), e.alto and 5.6 or 1.75
	for s = 0, 1 do -- por delante se deja libre el rótulo o el medallón
		local x0, x1 = s == 0 and -W / 2 + 0.05 or hueco, s == 0 and -hueco or W / 2 - 0.05
		nieveAlero(cf, x0, x1, h + 2.4, borde, padre, semilla + s)
	end
	nieveAlero(cf * A(0, pi, 0), -W / 2 + 0.05, W / 2 - 0.05, h + 2.4, borde, padre, semilla + 1)
	-- Manchas sueltas en las hiladas de arriba.
	local capas = max(3, math.round(D / 2 / 2.4))
	local paso = (D / 2 + 0.6 - 2.8) / capas
	for i, m in { { 2, -0.3, 6.4 }, { 2, 0.34, 4.2 }, { 3, 0.12, 5.2 } } do
		for _, giro in { 0, pi } do
			nieveLomo(cf * A(0, giro, 0) * C(W * m[2] * (semilla % 2 == 0 and 1 or -1), h + 2.42 + (m[1] - 1) * 1.5, -(D / 2 + 0.6 - (m[1] - 1) * paso) + 0.75), m[3], 1.5, padre, 0.62)
		end
	end
	for _, s in { -1, 1 } do
		pon(s < 0 and "adorno_engranaje" or "adorno_gema", cf * C(s * (W / 2 - 0.9), h + 0.82, -(D / 2 - 0.1)), 0.95, nil, nil, padre)
	end
	for _, p in c.modelo:GetDescendants() do
		if p:IsA("BasePart") then
			local z = p.Size
			if cerca(z.X, 4.8) and cerca(z.Y, 0.5) and cerca(z.Z, 1.6) then -- alféizar
				nieveLomo(p.CFrame * C(0, 0.24, -0.1), 4.4, 1.2, padre, 0.6)
				pon("acebo", p.CFrame * C(0.9, 0.5, -0.35), 0.62, nil, nil, padre)
			elseif cerca(z.X, 4) and cerca(z.Y, 0.7) and cerca(z.Z, 3.8) then -- remate de la chimenea
				pon("nieve_gorro", p.CFrame * C(0, 0.34, 0), V(2.02, 1, 1.92), nil, M.Snow, padre)
			end
		end
	end
end
-- De las cuatro caras de un poste, la que mira hacia un punto. Devuelve un marco con esa cara en -Z.
local function caraHacia(cf, punto)
	local mejor, giro = -2, 0
	local d = (punto - cf.Position) * V(1, 0, 1)
	for k = 0, 3 do
		local f = (cf * A(0, k * pi / 2, 0)).LookVector:Dot(d.Unit)
		if f > mejor then
			mejor, giro = f, k * pi / 2
		end
	end
	return cf * A(0, giro, 0)
end
------------------------------------------------------------------ LLEGADA Y PLAZA
local ZONA = {}
local function hijo(raiz, ruta)
	for _, n in ruta do
		raiz = raiz and raiz:FindFirstChild(n)
	end
	return raiz
end
-- Las tres casas y el puesto de la mochila se buscan por su mostrador, como hace el decorado de Navidad del juego.
local CASAS = {
	Taladros = { w = 26, d = 18, h = 12, k = 5, esmalte = P.marino, medalla = "taladro" },
	Robots = { w = 26, d = 18, h = 12, k = 5, esmalte = P.violetaOsc, medalla = "robot" },
	Vender = { w = 22, d = 14, h = 11, k = 3.4, esmalte = P.verdeOsc, medalla = "moneda", alto = true },
}
local function casas()
	local lista = {}
	for _, d in MAPA.Plaza:GetDescendants() do
		if d:IsA("BasePart") and d.Name == "Counter" and CASAS[d.Parent.Name] then
			local e = CASAS[d.Parent.Name]
			table.insert(lista, { modelo = d.Parent, cf = d.CFrame * C(0, -2.7, e.k), e = e })
		end
	end
	return lista
end

ZONA.Plaza = {
	-- Carteles de la zona con su acabado. Sirve para tallar los marcos y para colocarlos.
	carteles = function()
		local l = {}
		local function mete(cara, o)
			if cara then
				table.insert(l, { cara, o })
			end
		end
		for _, c in casas() do
			local e = c.e
			mete(c.modelo:FindFirstChild("Sign"), { esmalte = e.esmalte, medalla = e.medalla, radio = 1.35, sale = e.alto and 0.75 or 1.75 })
			mete(hijo(c.modelo, { "PuestoMochila", "CartelMochila" }), { esmalte = P.naranjaOsc, medalla = "mochila", radio = 0.95, sube = 0.3, sale = 0.45, fondo = 0.86 })
			mete(hijo(c.modelo, { "Letrero", "Sign" }), { esmalte = P.verdeOsc, mas = 0.34, fondo = 0.74, banda = 0.17 })
		end
		mete(hijo(MAPA.Plaza, { "LetreroParcelas", "Letrero" }), { esmalte = P.turquesa, medalla = "engranaje", radio = 1.75, sube = 0.05, sale = 1.75, mas = 0.3, fondo = 1.36, banda = 0.42, dosCaras = true })
		mete(hijo(MAPA.Plaza, { "PuertaPvE", "Puerta", "Cartel" }), { esmalte = P.bosque, medalla = "hoja", radio = 1.3, sube = 0.2, sale = 0.35, mas = 0.3, fondo = 0.96 })
		return l
	end,
	acabado = function(g)
		-- Losa de aparición: piedra clara y el remolino dorado, a ras.
		local losa = MAPA.Plaza:FindFirstChild("AparicionBosque")
		if losa then
			retocar(losa, { Color = HEX("cdbab5"), Material = M.Limestone })
			pon("emblema", losa.CFrame * C(0, losa.Size.Y / 2 - 0.07, 0), 1, nil, M.Metal, g)
			for s = -1, 1, 2 do
				pon("estrella4", losa.CFrame * C(s * 3.05, losa.Size.Y / 2 - 0.07, s * 2.1), V(0.62, 1, 0.62), nil, M.Metal, g)
			end
		end
		for _, c in casas() do
			local e, cf = c.e, c.cf
			for s = -1, 1, 2 do -- abrazaderas en los dos postes de delante
				local poste = cf * C(s * (e.w / 2 - 0.7), 0.8, -(e.d / 2 - 0.7))
				abrazadera(poste * C(0, 1.28, 0), 1.5, 0.55, g)
				abrazadera(poste * C(0, e.h - 1.6, 0), 1.5, 0.4, g)
			end
			-- Filete fino bajo el dintel.
			barra(e.w - 2.4, 0.14, 0.14, cf * C(0, e.h - 0.42, -e.d / 2 - 0.12), P.oro, M.Metal, g)
			if e.alto then -- Vender: faldón verde y crema bajo el dintel
				local ancho = e.w - 2.4
				for s = -1, 1, 2 do
					pon("faldon", cf * C(s * ancho / 4, e.h - 0.3, -e.d / 2 - 0.3), V(ancho / 20, 1, 1), nil, M.Fabric, g)
				end
			end
			local puesto = c.modelo:FindFirstChild("PuestoMochila")
			if puesto then
				local suelo = cf * C(-20.5, 0.85, -3)
				for s = -1, 1, 2 do
					abrazadera(suelo * C(s * 4.2, 1.28, -3.2), 0.8, 0.4, g)
				end
			end
		end
		for _, m in MAPA.Plaza:GetChildren() do
			if m.Name == "Farola" then
				for _, p in m:GetChildren() do
					if p:IsA("BasePart") and cerca(p.Size.X, 0.9) and cerca(p.Size.Y, 9) then
						local pie = p.CFrame * C(0, -4.5, 0)
						abrazadera(pie * C(0, 0.75, 0), 0.9, 0.45, g)
						for k = 0, 2 do -- espiral dorada
							pon("banda", pie * C(0, 3.5 + k * 1.15, 0), 0.9, nil, M.Metal, g)
						end
						pon("copa", pie * C(0, 9.44, 0), 0.95, nil, M.Metal, g)
						pon("gema", pie * C(0, 9.8, 0), V(0.72, 0.72, 0.72), nil, M.Neon, g)
					end
				end
			elseif m.Name == "Valla" then -- remates de la valla de la llegada
				for _, p in m:GetChildren() do
					if p:IsA("BasePart") and cerca(p.Size.X, 1.2) and cerca(p.Size.Y, 0.35) then
						retocar(p, { Color = P.acero, Material = M.Metal })
					end
				end
			elseif m.Name == "LetreroParcelas" then
				for _, p in m:GetChildren() do
					if p:IsA("BasePart") and cerca(p.Size.X, 2.4) and p.Size.Y > 10 then
						local pie = p.CFrame * C(0, -p.Size.Y / 2, 0)
						abrazadera(pie * C(0, 1.38, 0), 2.4, 0.6, g)
						abrazadera(pie * C(0, p.Size.Y - 1.1, 0), 2.4, 0.45, g)
					end
				end
			end
		end
	end,
	navidad = function(g)
		local llegada = V(0, 3, 90)
		for i, c in casas() do
			casaNevada(c, g, i)
			if c.e.alto then
				local s = c.modelo:FindFirstChild("Sign")
				nieveLomo(s.CFrame * C(0, s.Size.Y / 2 + 0.3, 0), s.Size.X + 0.6, 1.15, g, 0.75)
			end
			local m = hijo(c.modelo, { "PuestoMochila", "CartelMochila" })
			if m then
				nieveLomo(m.CFrame * C(0, m.Size.Y / 2 + 0.3, 0), m.Size.X + 0.4, 0.95, g, 0.6)
			end
		end
		for _, m in MAPA.Plaza:GetChildren() do
			if m.Name == "Farola" then
				for _, p in m:GetChildren() do
					if p:IsA("BasePart") and cerca(p.Size.X, 0.9) and cerca(p.Size.Y, 9) then
						pon("lazo", caraHacia(p.CFrame, llegada) * C(0, 3.05, -0.56), 0.72, nil, nil, g)
					end
				end
			elseif m.Name == "Valla" then -- guirnalda con luces entre los postes de la llegada
				local postes = {}
				for _, p in m:GetChildren() do
					if p:IsA("BasePart") and cerca(p.Size.X, 0.9) and p.Size.Y > 6 then
						table.insert(postes, p.Position)
					end
				end
				table.sort(postes, function(a, b)
					return a.X + a.Z * 0.01 < b.X + b.Z * 0.01
				end)
				for i = 2, #postes do
					local y = postes[1].Y + 2.35
					tender(V(postes[i - 1].X, y, postes[i - 1].Z), V(postes[i].X, y, postes[i].Z), V(0, 0, 1), g, 0.95, true)
				end
			elseif m.Name == "LetreroParcelas" then
				for _, p in m:GetChildren() do
					if p:IsA("BasePart") and cerca(p.Size.X, 32) then
						for k = -1, 1 do
							nieveLomo(p.CFrame * C(k * 10.4, 0.58, 0), 10.6, 2.6, g, 0.85)
						end
						for _, lado in { 0, pi } do
							local cf = p.CFrame * A(0, lado, 0)
							for _, s in { -1, 1 } do
								for t = 0, 1 do
									tender((cf * C(s * (2 + t * 6.8), 0.3, -1.62)).Position, (cf * C(s * (8.8 + t * 6.8), 0.3, -1.62)).Position, cf.LookVector, g, 0.95, true)
								end
								pon(s < 0 and "adorno_engranaje" or "adorno_gema", cf * C(s * 8.8, 0.2, -1.7), 1.05, nil, nil, g)
							end
						end
					end
				end
			elseif m.Name == "PuertaPvE" then
				local cartel = hijo(m, { "Puerta", "Cartel" })
				if cartel then
					nieveLomo(cartel.CFrame * C(0, cartel.Size.Y / 2 + 0.28, 0), cartel.Size.X + 0.5, 1.1, g, 0.75)
					for _, p in m.Puerta:GetChildren() do
						if p:IsA("BasePart") and cerca(p.Size.X, 2.9) and cerca(p.Size.Y, 2.2) then
							pon("nieve_gorro", p.CFrame * C(0, 1.06, 0), V(1.3, 0.85, 1.2), nil, M.Snow, g)
						end
					end
					for _, lado in { 0, pi } do
						local cf = cartel.CFrame * A(0, lado, 0) * C(0, -4.7, 0)
						tender((cf * C(-5.6, 0, -1.55)).Position, (cf * C(5.6, 0, -1.55)).Position, cf.LookVector, g, 1.5, true)
					end
				end
			end
		end
	end,
}
------------------------------------------------------------------ COMPROBACIÓN
-- Resumen de sitio, tamaño, colisión, etiquetas y atributos de todo lo que ya estaba en el mapa.
-- Se calcula antes y después: si cambia, algo que no es acabado se ha movido.
local function huella()
	local total, n = 0, 0
	local function mira(o)
		for _, d in o:GetChildren() do
			if d.Parent == MAPA and (d.Name == "MapaOpus" or d.Name == "NavidadOpus") then
				continue
			end
			n += 1
			local a = {}
			for k, v in d:GetAttributes() do
				if k:sub(1, 3) ~= "MO_" then
					table.insert(a, k .. "=" .. tostring(v))
				end
			end
			table.sort(a)
			local t = CS:GetTags(d)
			table.sort(t)
			local s = d.ClassName .. d.Name .. table.concat(a, ",") .. "#" .. table.concat(t, ",")
			if d:IsA("BasePart") then
				local c, z = d.CFrame, d.Size
				s ..= string.format("%.3f %.3f %.3f %.3f %.3f %.3f %.3f %.3f %.3f", c.X, c.Y, c.Z, c.LookVector.X, c.LookVector.Y, c.UpVector.X, z.X, z.Y, z.Z) .. tostring(d.CanCollide) .. tostring(d.CanQuery) .. tostring(d.CanTouch) .. tostring(d.Anchored) .. d.Transparency
			elseif d:IsA("TextLabel") then
				s ..= d.Text
			end
			local h = 5381
			for i = 1, #s do
				h = (h * 33 + s:byte(i)) % 4294967296
			end
			total = (total + h) % 9007199254740992
			mira(d)
		end
	end
	mira(MAPA)
	return total, n
end
local function recuento(raiz, z)
	local g = MAPA:FindFirstChild(raiz)
	g = g and g:FindFirstChild(z)
	local n, t = 0, 0
	for _, p in g and g:GetDescendants() or {} do
		if p:IsA("BasePart") then
			n += 1
			t += p:IsA("PartOperation") and p.TriangleCount or 12
		end
	end
	return n, t
end
local function resumen(z)
	local raiz = MAPA:FindFirstChild(z)
	if not raiz then
		return z .. ": no está en este mapa"
	end
	local r, s = 0, 0
	cadaPieza(raiz, function(p)
		if VUELTA[p.Material.Name .. p.Color:ToHex()] then
			r += 1
		elseif next(p:GetAttributes()) and (p:GetAttribute("MO_Color") or p:GetAttribute("MO_Material")) then
			s += 1
		end
	end)
	local a, ta = recuento("MapaOpus", z)
	local b, tb = recuento("NavidadOpus", z)
	return string.format("%s: %d piezas con paleta, %d retocadas a mano · MapaOpus %d piezas y %d triángulos · NavidadOpus %d piezas y %d triángulos", z, r, s, a, ta, b, tb)
end

------------------------------------------------------------------ EJECUCIÓN
local function ejecutar()
	marcarIntocables()
	local t0, res = os.clock(), {}
	local antes, cuantas = huella()
	local function cierre()
		local despues, n = huella()
		table.insert(res, (despues == antes and n == cuantas) and string.format("Sitio, tamaño, colisión, etiquetas, atributos y textos de las %d piezas y objetos del mapa: IGUALES", n) or "OJO: ha cambiado algo que no es acabado")
		return "\n" .. table.concat(res, "\n") .. string.format("\n%.1f s", os.clock() - t0)
	end
	if ACCION == "revisar" then
		for _, z in ZONAS do
			table.insert(res, resumen(z))
		end
		return cierre()
	end
	-- Siempre se parte del mapa sin tocar: deshace lo que hubiera y, si toca, lo vuelve a poner.
	for _, z in ZONAS do
		local raiz = MAPA:FindFirstChild(z)
		grupo("MapaOpus", z, false)
		grupo("NavidadOpus", z, false)
		if raiz then
			local r = desretocar(raiz)
			local c = despintar(raiz)
			if ACCION == "deshacer" then
				table.insert(res, string.format("%s: devueltos %d retoques y %d colores", z, r, c))
			end
		end
	end
	if ACCION == "deshacer" then
		local k = SS:FindFirstChild("MapaOpus_Kit")
		if k then
			k:Destroy()
		end
		return cierre()
	end
	local pendientes = {}
	for _, z in ZONAS do
		if MAPA:FindFirstChild(z) and ZONA[z] and ZONA[z].carteles then
			pendientes[z] = ZONA[z].carteles()
			for _, e in pendientes[z] do
				marcoCartel(e[1], e[2])
			end
		end
	end
	local fallos, nuevas = Kit.preparar(VERSION, FORZAR)
	if #fallos > 0 then
		return "NO SE HA PODIDO TALLAR: " .. table.concat(fallos, " | ")
	end
	for _, z in ZONAS do
		local raiz, e = MAPA:FindFirstChild(z), ZONA[z]
		if raiz then
			pintar(raiz)
			if e then
				local g = grupo("MapaOpus", z, true)
				for _, c in pendientes[z] or {} do
					placa(c[1], c[2], g)
				end
				if e.acabado then
					e.acabado(g)
				end
				if NAVIDAD and e.navidad then
					e.navidad(grupo("NavidadOpus", z, true))
				end
			end
			table.insert(res, resumen(z))
		end
	end
	if LIMPIAR then -- los moldes solo hacen falta mientras se coloca
		SS.MapaOpus_Kit:Destroy()
	end
	table.insert(res, string.format("Talladas %d piezas distintas", nuevas))
	return cierre()
end
local resultado = ejecutar()
print(resultado)
return resultado
