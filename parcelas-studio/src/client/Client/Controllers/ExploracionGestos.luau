-- Los gestos de los doce hitos y de los doce secretos (las piezas: Shared/ExploracionPiezas).
-- Todo pasa en este cliente y solo en el que tienes más cerca: el servidor no mueve nada.
--   m   = Gestos.prepara(modelo)       piezas por nombre, con su sitio de reposo
--   ctx = { cerca, ojo, texto, sigue, aqui, suena(nombre, pos, tono, volumen), fx(nombre, pos, opciones), quieto }
-- Cada gesto es función del tiempo: si se salta un fotograma, no se descoloca nada.
local ExploracionGestos = {}

local V, C = Vector3.new, CFrame.new
local BLANCO = Color3.new(1, 1, 1)
local sin, rad = math.sin, math.rad

local function g(x: number, y: number?, z: number?): CFrame
	return CFrame.Angles(rad(x), rad(y or 0), rad(z or 0))
end
local function gira(punto: Vector3, giro: CFrame): CFrame
	return C(punto) * giro * C(-punto)
end
local function suave(x: number): number
	x = math.clamp(x, 0, 1)
	return x * x * (3 - 2 * x)
end
-- 0 fuera de [desde, desde + dura] dentro de un ciclo; en medio sube, se queda y baja.
local function pulso(t: number, ciclo: number, desde: number, dura: number, borde: number): number
	local x = t % ciclo - desde
	return if x < 0 or x > dura then 0 else suave(math.min(x, dura - x) / borde)
end

function ExploracionGestos.prepara(model: Model)
	local base = model:GetPivot()
	local m = { model = model, base = base, piezas = {}, todas = {}, desde = os.clock(), veces = {}, movido = false }
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			local pieza = { part = part, rest = base:ToObjectSpace(part.CFrame), color = part.Color, tr = part.Transparency }
			m.piezas[part.Name] = m.piezas[part.Name] or {}
			table.insert(m.piezas[part.Name], pieza)
			table.insert(m.todas, pieza)
		end
	end
	return m
end

-- Todo a su sitio: al alejarse o con «Reducir movimiento».
function ExploracionGestos.reposo(m)
	if m.movido then
		m.movido = false
		for _, pieza in m.todas do
			pieza.part.CFrame, pieza.part.Color, pieza.part.Transparency = m.base * pieza.rest, pieza.color, pieza.tr
		end
	end
end

local function mueve(m, nombre: string, cf: CFrame)
	for _, pieza in m.piezas[nombre] or {} do
		pieza.part.CFrame = m.base * cf * pieza.rest
	end
end
local function varias(m, nombres: { string }, cf: CFrame)
	for _, nombre in nombres do
		mueve(m, nombre, cf)
	end
end
local function brilla(m, nombre: string, k: number) -- 0 su color, 1 blanco
	for _, pieza in m.piezas[nombre] or {} do
		pieza.part.Color = pieza.color:Lerp(BLANCO, k)
	end
end
local function ve(m, nombre: string, tr: number?) -- transparencia; sin número, la suya
	for _, pieza in m.piezas[nombre] or {} do
		pieza.part.Transparency = tr or pieza.tr
	end
end
local function mundo(m, x: number, y: number, z: number): Vector3
	return m.base * V(x, y, z)
end
-- true una sola vez por vuelta: para sonidos y chispas.
local function vuelta(m, clave: string, t: number, ciclo: number, desde: number): boolean
	local n = math.floor((t - desde) / ciclo)
	if n >= 0 and m.veces[clave] ~= n then
		m.veces[clave] = n
		return true
	end
	return false
end

local HITO, SECRETO = {}, {}

------------------------------------------------------------------ HITOS
local NOTAS = { 1.68, 1.5, 1.26, 1.12, 1 } -- de la piedra pequeña a la grande
HITO[1] = function(m, t, ctx) -- cantan por turno
	local paso = 0.55
	local turno, f = math.floor(t / paso) % 9 + 1, t / paso % 1
	for i = 1, 5 do
		local salta = if i == turno then sin(f * math.pi) else 0
		varias(m, { "Piedra" .. i, "Parpado" .. i }, C(0, salta * 0.45, 0))
		mueve(m, "Boca" .. i, C(0, salta * 0.62, 0))
	end
	if turno <= 5 and vuelta(m, "nota", t, paso, 0) then
		local pieza = m.piezas["Boca" .. turno]
		ctx.suena("piedra_canta", pieza and pieza[1].part.Position or m.base.Position, NOTAS[turno], 0.5)
	end
end
HITO[2] = function(m, t, ctx) -- respira, parpadea y saluda con el sombrero
	local saludo = pulso(t, 9, 0.6, 2.2, 0.6)
	local cf = gira(V(0, 7.3, 0), g(saludo * 7, 0, sin(t * 1.3) * 1.6)) * C(0, sin(t * 1.3) * 0.1, 0)
	varias(m, { "Sombrero", "Lunar", "Mono", "Aguja" }, cf)
	ve(m, "Ojo", if t % 4.3 < 0.13 then 1 else nil)
	for i, pieza in m.piezas.NietaSombrero or {} do
		pieza.part.CFrame = m.base * C(0, math.abs(sin(t * 3 + i * 1.6)) * 0.28, 0) * pieza.rest
	end
	if vuelta(m, "esporas", t, 9, 1.4) then
		ctx.fx("esporas", mundo(m, 0, 13, 0), { talla = 1.6 })
	end
end
HITO[3] = function(m, t, ctx) -- la boca late como las olas y suelta burbujas
	brilla(m, "Boca", 0.22 + 0.22 * sin(t * 1.1))
	if vuelta(m, "burbujas", t, 4.5, 1) then
		ctx.fx("burbujas", mundo(m, -3, 3.5, -4.5), { talla = 1.3 })
		ctx.suena("caracola_mar", mundo(m, -3, 3.5, -3), 1, 0.7)
	end
end
HITO[4] = function(m, t, ctx) -- el ojo hecho te sigue y la ceja se levanta
	local G = V(2.9, 8.7, -2.9)
	local d = if ctx.ojo then m.base:PointToObjectSpace(ctx.ojo) - G else V(0, 0, -1)
	d = V(math.clamp(d.X / math.max(-d.Z, 1), -0.85, 0.85), math.clamp(d.Y / math.max(-d.Z, 1), -0.6, 0.45), -1)
	m.mira = if m.mira then m.mira:Lerp(d, 0.18) else d
	mueve(m, "Ojo", CFrame.lookAt(G, G + m.mira) * C(-G))
	mueve(m, "Ceja", C(0, 0.4 * suave((22 - ctx.cerca) / 8), 0))
	ve(m, "Ojo", if t % 5.2 < 0.12 then 1 else nil)
end
HITO[5] = function(m, t, ctx) -- flota, gira y los siete colores se encienden uno tras otro
	varias(m, { "Cristal", "Corazon" }, C(0, sin(t * 0.9) * 0.45, 0) * gira(V(0, 7.2, 0), g(0, t * 22 % 360)))
	for i = 1, 7 do
		ve(m, "Color" .. i, 0.62 - 0.6 * pulso(t, 4.2, (i - 1) * 0.42, 1.5, 0.6))
	end
	if vuelta(m, "luz", t, 4.2, 0) then
		ctx.fx("brillo", mundo(m, 0, 7.2, -2), { talla = 1.2 })
	end
end
HITO[6] = function(m, t, ctx) -- el farol se mece y el mineral guiña
	local cf = gira(V(-4.7, 9, 1.6), g(sin(t * 1.5) * 6, 0, sin(t * 1.1 + 1) * 8))
	varias(m, { "Farol", "FarolTapa", "FarolPie" }, cf)
	brilla(m, "Farol", 0.25 + 0.12 * sin(t * 7) * sin(t * 3.1))
	for i = 1, 3 do
		brilla(m, "Mena" .. i, 0.7 * pulso(t, 4, i * 0.9, 0.5, 0.2))
	end
end
HITO[7] = function(m, t, ctx) -- levanta la trompa y sopla copos
	local a = pulso(t, 8, 0.8, 2.8, 0.8)
	local una = gira(V(0, 7.7, -6.3), g(a * 34))
	local dos = una * gira(V(0, 5.7, -7.2), g(a * 38))
	mueve(m, "Trompa1", una)
	mueve(m, "Trompa2", dos)
	mueve(m, "Trompa3", dos * gira(V(0, 4.3, -8.4), g(a * 42)))
	for i, pieza in m.piezas.Oreja or {} do
		local lado = if pieza.rest.X < 0 then -1 else 1
		pieza.part.CFrame = m.base * gira(V(lado * 2.9, 8, -4.2), g(0, lado * (6 * sin(t * 1.7) - 14 * a))) * pieza.rest
	end
	mueve(m, "Cola", gira(V(0, 7.3, 6.8), g(0, 0, sin(t * 2.2) * 14)))
	ve(m, "Ojo", if t % 4.7 < 0.13 then 1 else nil)
	if vuelta(m, "sopla", t, 8, 1.8) then
		ctx.fx("copos", mundo(m, 0, 9.5, -12), { talla = 2 })
		ctx.suena("mamut_hielo", mundo(m, 0, 8, -9), 1, 0.8)
	end
end
HITO[8] = function(m, t, ctx) -- ronca, echa humo y, si te arrimas, abre un ojo
	local aire = sin(t * 1.15)
	varias(m, { "Cabeza", "Hocico", "Nariz", "Parpado", "Ceja", "Cuerno", "ParpadoDer", "OjoAbierto" }, gira(V(0, 1.4, 3), g(aire * 1.7)) * C(0, 0.05 * aire, 0))
	if ctx.cerca < 21 and not m.despierto and t > (m.duerme or 0) then
		m.despierto = t
	elseif m.despierto and t - m.despierto > 3 then
		m.despierto, m.duerme = nil, t + 6 -- vuelve a dormirse
	end
	ve(m, "OjoAbierto", if m.despierto then 0 else 1)
	ve(m, "ParpadoDer", if m.despierto then 1 else 0)
	if vuelta(m, "ronca", t, 2 * math.pi / 1.15, 3.9) then
		for _, x in { -1.15, 1.15 } do
			ctx.fx("vapor", mundo(m, x, 2.7, -9.2), { direccion = m.base:VectorToWorldSpace(V(x * 0.3, 0.8, -1)), talla = 1.1 })
		end
	end
end
HITO[9] = function(m, t, ctx) -- doce piedras: encendidas las de los biomas completos; la aguja busca el siguiente
	for b = 1, 12 do
		local n = ctx.cuenta(b)
		for _, pieza in m.piezas["Hora" .. b] or {} do
			local viva = ctx.acento(b)
			pieza.part.Color = if n == 3 then viva:Lerp(BLANCO, 0.12 + 0.12 * sin(t * 1.6 + b)) else pieza.color:Lerp(viva, n * 0.22)
			pieza.part.Material = if n == 3 then Enum.Material.Neon else Enum.Material.SmoothPlastic
		end
	end
	local meta = -30 * (ctx.sigue or 12)
	m.aguja = m.aguja or meta
	m.aguja += ((meta - m.aguja + 180) % 360 - 180) * 0.05
	mueve(m, "Aguja", g(0, m.aguja + (if ctx.quieto then 0 else sin(t * 2.4) * 1.2)))
end
HITO[10] = function(m, t, ctx) -- sube, tira del amarre y vuelve a bajar
	local y = 0.45 + 0.45 * sin(t * 0.75)
	local cf = C(0, y, 0) * gira(V(2, 2, -2), g(sin(t * 0.6) * 1.1, 0, sin(t * 0.5) * 1.4))
	varias(m, { "Globo", "Boca", "Remiendo", "Cesta", "Borde", "Quemador", "Saco", "Cuerda" }, cf)
	mueve(m, "Amarre", gira(V(5.2, 0.4, -4.8), g(-y * 5, 0, -y * 5)))
	local fuego = pulso(t, 6, 0, 1.6, 0.3)
	mueve(m, "Llama", cf * C(0, fuego * 0.5, 0))
	brilla(m, "Llama", 0.25 + 0.2 * sin(t * 13))
	if vuelta(m, "quema", t, 6, 0.2) then
		ctx.fx("brasas", mundo(m, 0, 8, 0), { talla = 0.7 })
	end
end
HITO[11] = function(m, t, ctx) -- riega, ladea la cabeza y la flor se estira
	local riega = pulso(t, 7, 1, 3.2, 0.7)
	varias(m, { "BrazoRiego", "Regadera", "Cano", "Asa" }, gira(V(2.5, 6.4, 0.8), g(-riega * 9 + sin(t) * 1.2)))
	local cabeza = gira(V(0, 7.6, 0.6), g(-riega * 9, -riega * 12, sin(t * 0.9) * 4))
	varias(m, { "Cabeza", "OjoRobot", "Boca", "Cesped", "Tallo", "Petalos", "Boton" }, cabeza)
	varias(m, { "Flor", "TalloMaceta" }, C(0, 0.35 * pulso(t, 7, 2.2, 4, 1), 0))
	brilla(m, "Corazon", 0.3 + 0.3 * sin(t * 3.4))
	ve(m, "OjoRobot", if t % 3.9 < 0.12 then 1 else nil)
	if vuelta(m, "agua", t, 7, 2) then
		ctx.fx("salpica", mundo(m, 2.4, 3.2, -6.6), { tipo = "agua", talla = 0.6 })
	end
end
HITO[12] = function(m, t, ctx) -- suena al llegar y se va quedando quieta
	if ctx.aqui and not m.toca then
		m.toca = t
		ctx.suena("campana_trueno", mundo(m, 0, 5, 0), 0.5, 1)
		ctx.fx("onda", mundo(m, 0, 4, 0), { talla = 1.6 })
	elseif not ctx.aqui and m.toca and t - m.toca > 6 then
		m.toca = nil
	end
	local e = if m.toca then t - m.toca else math.huge
	local a = 2.2 * sin(t * 1.4) + (if e < 14 then 17 * math.exp(-e * 0.32) * sin(e * 3.3) else 0)
	varias(m, { "Campana", "Yugo" }, gira(V(0, 9.9, 0), g(a)))
	mueve(m, "Badajo", gira(V(0, 9.6, 0), g(-a * 0.7)))
	brilla(m, "Punta", 0.4 + 0.4 * sin(t * 2.6))
	brilla(m, "Runa", 0.2 + 0.2 * sin(t * 1.4))
end

------------------------------------------------------------------ SECRETOS
SECRETO[1] = function(m, t, ctx) -- pían y dan saltitos
	for i = 1, 3 do
		mueve(m, "Cria" .. i, C(0, math.abs(sin(t * 6 + i * 1.3)) * 0.32 * pulso(t, 3.6, i * 0.7, 1.4, 0.3), 0))
	end
	if vuelta(m, "pio", t, 3.6, 1) then
		ctx.suena("pickup", m.base.Position, 1.9, 0.35)
	end
end
SECRETO[2] = function(m, t) -- bailan en corro
	for i = 1, 5 do
		mueve(m, "Seta" .. i, g(0, t * 26 % 360) * C(0, math.abs(sin(t * 3.4 + i * 0.63)) * 0.42, 0))
	end
	brilla(m, "Corro", 0.25 + 0.25 * sin(t * 3.4))
end
SECRETO[3] = function(m, t) -- se balancea como en la orilla
	varias(m, { "Botella", "Corcho", "Mensaje", "Lazo" }, gira(V(0, 0.9, 0), g(sin(t * 1.1) * 3, 0, sin(t * 0.9) * 6)))
end
SECRETO[4] = function(m, t, ctx) -- gira despacio sobre su peana
	mueve(m, "Broca", C(0, 0.15 * sin(t * 1.4), 0) * g(0, t * 45 % 360))
	if vuelta(m, "brillo", t, 3.4, 1) then
		ctx.fx("brillo", mundo(m, 0.6, 4.6, -1), { talla = 0.8 })
	end
end
SECRETO[5] = function(m, t, ctx) -- se abre cuando te acercas, si no corres
	m.abre = (m.abre or 0) + ((if ctx.cerca < 9 then 1 else 0.25) - (m.abre or 0)) * 0.06
	local a = suave(m.abre)
	mueve(m, "MitadIzq", C(-a * 1.1, 0, 0) * gira(V(-1.1, 0.4, 0), g(0, 0, a * 26)))
	mueve(m, "MitadDer", C(a * 1.1, 0, 0) * gira(V(1.1, 0.4, 0), g(0, 0, -a * 26)))
	varias(m, { "Luz", "Punta" }, C(0, a * 0.5 + sin(t * 1.6) * 0.08, 0))
	brilla(m, "Luz", 0.35 + 0.25 * sin(t * 2.2))
end
SECRETO[6] = function(m, t) -- la llama tiembla y una hoja se levanta
	mueve(m, "Llama", C(sin(t * 9) * 0.03, math.abs(sin(t * 5.3)) * 0.09, 0))
	brilla(m, "Llama", 0.3 + 0.2 * sin(t * 11) * sin(t * 4))
	mueve(m, "HojaDer", gira(V(-0.2, 2.45, -0.1), g(0, 0, 16 * pulso(t, 6, 1, 1.6, 0.7))))
end
SECRETO[7] = function(m, t, ctx) -- te mira y, si te acercas, se esconde un momento
	local tapa = ctx.cerca < 6.5 and t % 5 < 1.6 or t % 3.7 < 0.13
	ve(m, "OjoIglu", if tapa then 1 else nil)
	mueve(m, "OjoIglu", C(sin(t * 0.8) * 0.12, 0, 0))
	mueve(m, "Bandera", gira(V(0.2, 4.6, 0.6), g(0, sin(t * 2.6) * 12)))
end
SECRETO[8] = function(m, t) -- el pato flota y las burbujas suben
	mueve(m, "Pato", C(0, 0.12 * sin(t * 1.9), 0) * g(sin(t * 1.3) * 3, sin(t * 0.4) * 40, 0))
	for i = 1, 3 do
		local f = (t * 0.32 + i * 0.37) % 1
		mueve(m, "Burbuja" .. i, C(sin(t * 1.7 + i) * 0.16, f * 2.4, 0))
		ve(m, "Burbuja" .. i, 0.45 + 0.55 * f * f)
	end
end
SECRETO[9] = function(m, t) -- mueve la cola y entorna los ojos
	mueve(m, "Cola", gira(V(1, 1.2, 0.5), g(0, sin(t * 1.8) * 16)))
	ve(m, "OjoGato", if t % 4.4 < 0.16 then 1 else nil)
end
SECRETO[10] = function(m, t) -- respira dormida
	mueve(m, "Estrella", C(0, 0.16 * sin(t * 1.2), 0) * gira(V(0, 2.5, 0.2), g(0, 0, 5 * sin(t * 0.6))))
	for i, pieza in m.piezas.Nube or {} do
		pieza.part.CFrame = m.base * C(0, 0.07 * sin(t * 1.2 + i), 0) * pieza.rest
	end
end
SECRETO[11] = function(m, t, ctx) -- los brazos dan los últimos toques
	mueve(m, "BrazoIzq", gira(V(-2, 2.3, 0.6), g(0, sin(t * 2.7) * 9, sin(t * 3.9) * 7)))
	mueve(m, "BrazoDer", gira(V(2, 2.3, 0.6), g(0, sin(t * 2.1 + 1) * 9, sin(t * 3.1) * 7)))
	ve(m, "OjoRobotin", if t % 3 < 0.12 then 1 else nil)
	if vuelta(m, "chispa", t, 2.6, 0.8) then
		ctx.fx("chispas", mundo(m, 0.6, 3.3, -0.1), { talla = 0.5 })
	end
end
SECRETO[12] = function(m, t) -- el rayo da vueltas en su frasco
	mueve(m, "RayoA", C(0, 0.1 * sin(t * 3), 0) * g(0, t * 90 % 360))
	brilla(m, "RayoA", 0.35 + 0.3 * sin(t * 5))
end

-- Mueve un modelo. Con «Reducir movimiento» se queda quieto, salvo lo que da información (el reloj de sol).
function ExploracionGestos.anima(m, tipo: string, bioma: number, ctx)
	if ctx.quieto and not (tipo == "hito" and bioma == 9) then
		ExploracionGestos.reposo(m)
		return
	end
	m.movido = true;
	(if tipo == "hito" then HITO else SECRETO)[bioma](m, os.clock() - m.desde, ctx)
end

return ExploracionGestos
