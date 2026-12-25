-- Grietas que se abren desde el punto donde pega la broca (solo dibujo). Cada material se raja a su manera
-- (FxPaleta.GRIETA) y crecen con lo que le falta a la roca: se ve cuánto queda sin mirar la barra.
--   golpe(info)     nace o se aviva la grieta de ese punto (info de PicarEventos.impacto)
--   aviva(roca)     todas las de la roca, de golpe (cambia de etapa o está a punto de romperse)
--   suelta(roca)    la roca se ha roto o cambiado: se abren y desaparecen
--   raja(centro, radio, color, dura, piedra)   el suelo se raja en estrella (bajada de capa, dinamita)
-- Son haces (Beam) prestados por FxFondo, pegados a la piedra con unos pocos rayos al nacer; después solo cambia
-- el ancho, que no cuesta nada. Dos segundos sin golpes y se cierran solas.
local FxFondo = require(script.Parent.FxFondo)
local FxPaleta = require(script.Parent.FxPaleta)
local RockFeel = require(script.Parent.RockFeel)

local FxGrietas = {}

local AGUANTA = 1.7 -- s sin golpes antes de empezar a cerrarse
local CIERRA = 0.4 -- s que tarda en cerrarse
local SUELTA = 0.16 -- s que tarda en abrirse del todo al romperse
local CERCA = 1.6 -- studs: un golpe a menos de esto aviva la misma grieta
local SEPARA = 0.05 -- studs por encima de la piedra
local BLANCO = Color3.new(1, 1, 1)
-- Por calidad: grietas a la vez, parte de las ramas que se dibujan.
local TOPE = { { 1, 0.6 }, { 2, 0.8 }, { 3, 1 } }

local azar = Random.new()

type Tramo = { h: FxFondo.Haz, a: Vector3, b: Vector3, desde: number, hasta: number, w0: number, w1: number }
type Grieta = {
	roca: Instance?, centro: Vector3, estilo: any, tramos: { Tramo }, largo: number, meta: number, energia: number, toque: number,
	suelta: number?, claro: Color3, calma: Color3?, tibia: boolean, escala: number,
}
local vivas: { Grieta } = {}

------------------------------------------------------------------ FORMA (sin pantalla: se prueba)
-- Dos ejes que tocan la roca en ese punto.
function FxGrietas.ejes(normal: Vector3): (Vector3, Vector3)
	local arriba = if math.abs(normal.Y) > 0.92 then Vector3.xAxis else Vector3.yAxis
	local u = arriba:Cross(normal).Unit
	return u, normal:Cross(u)
end

-- Puntos de una estrella: ramas[i] = { punto, punto, ... } desde el centro. pega(p) ajusta cada punto a la piedra.
function FxGrietas.estrella(centro: Vector3, normal: Vector3, radio: number, estilo: any, ramas: number, largo: number, pega: ((Vector3) -> Vector3)?): { { Vector3 } }
	local u, v = FxGrietas.ejes(normal)
	local base = azar:NextNumber(0, 360)
	local lista = {}
	for i = 1, ramas do
		local paso = if estilo.reparte >= 360 then 360 / ramas else estilo.reparte / math.max(ramas - 1, 1)
		local angulo = math.rad(base + (i - 1) * paso + azar:NextNumber(-0.22, 0.22) * paso)
		if estilo.reparte < 360 and i % 2 == 0 then
			angulo += math.pi -- la muesca del metal cruza el golpe de lado a lado
		end
		local puntos = { centro + normal * SEPARA }
		local anda, tuerce = 0, 0
		local x, y = 0, 0
		for t = 1, estilo.tramos do
			local d = largo / estilo.tramos * azar:NextNumber(0.75, 1.2) * (if t == 1 then 1 else 0.85)
			tuerce += math.rad(estilo.quiebra) * azar:NextNumber(0.5, 1) * (if (i + t) % 2 == 0 then 1 else -1) * (if t == 1 then 0.35 else 1)
			x += math.cos(angulo + tuerce) * d
			y += math.sin(angulo + tuerce) * d
			anda = math.sqrt(x * x + y * y)
			-- La roca se dobla hacia atrás: se acompaña como si fuera una bola de su tamaño.
			local punto = centro + u * x + v * y - normal * (anda * anda / (2 * radio))
			table.insert(puntos, if pega then pega(punto) else punto + normal * SEPARA)
		end
		table.insert(lista, puntos)
	end
	return lista
end

local filtro = RaycastParams.new()
filtro.FilterType = Enum.RaycastFilterType.Include

local function pegador(roca: Instance?, normal: Vector3): ((Vector3) -> Vector3)?
	if not roca or not roca.Parent then
		return nil
	end
	filtro.FilterDescendantsInstances = { roca }
	return function(p: Vector3): Vector3
		local toca = workspace:Raycast(p + normal * 1.8, normal * -4, filtro)
		return if toca then toca.Position + toca.Normal * SEPARA else p + normal * SEPARA
	end
end

local function monta(ramas: { { Vector3 } }, estilo: any, claro: Color3, escala: number, clase: number): { Tramo }
	local tramos = {}
	for _, puntos in ramas do
		local n = #puntos - 1
		for t = 1, n do
			local h = FxFondo.haz(clase)
			if not h then
				return tramos
			end
			local a, b = puntos[t], puntos[t + 1]
			if estilo.hueco then
				a = a:Lerp(b, estilo.hueco * 0.5)
			end
			local haz = h.haz
			haz.LightEmission = estilo.brilla
			haz.Brightness = 1
			haz.ZOffset = 0.28
			haz.Color = ColorSequence.new(if estilo.brilla > 0.6 and t == 1 then claro:Lerp(BLANCO, 0.35) else claro, claro)
			haz.Width0, haz.Width1 = 0, 0
			h.a.WorldPosition, h.b.WorldPosition = a, a
			table.insert(tramos, {
				h = h, a = a, b = b, desde = (t - 1) / n, hasta = t / n,
				w0 = estilo.ancho * escala * (1 - (t - 1) / n * 0.55), w1 = estilo.ancho * escala * (1 - t / n * 0.88),
			})
		end
	end
	return tramos
end

local function quita(i: number)
	for _, t in vivas[i].tramos do
		FxFondo.deja(t.h)
	end
	table.remove(vivas, i)
end

------------------------------------------------------------------ EN LA ROCA
local function colores(estilo: any, info: any): (Color3, Color3?)
	if estilo.mineral then
		return FxPaleta.energia(info.color):Lerp(BLANCO, estilo.mineral), nil
	elseif estilo.claro and FxPaleta.luz(info.piedra) < 0.27 then
		return estilo.claro, nil -- en una roca oscura, la raja mate se ve clara
	end
	return estilo.color, estilo.calma
end

function FxGrietas.golpe(info: any)
	local estilo = FxPaleta.GRIETA[info.material] or FxPaleta.GRIETA.stone
	local largo = 0.3 + 0.7 * (1 - math.clamp(info.vida or 0.7, 0, 1))
	local ahora = FxFondo.ahora()
	for _, g in vivas do
		if not g.suelta and g.roca == info.roca and (g.centro - info.posicion).Magnitude < CERCA then
			g.meta = math.max(g.meta, largo)
			g.energia, g.toque = 1, ahora
			return
		end
	end
	local tope = TOPE[RockFeel.tier()]
	if #vivas >= tope[1] then
		local vieja, i = math.huge, 1
		for n, g in vivas do
			if not g.suelta and g.toque < vieja then
				vieja, i = g.toque, n
			end
		end
		quita(i)
	end
	local radio = math.clamp(info.radio or 3, 1.2, 9)
	local escala = math.clamp(radio / 3, 0.75, 1.9)
	local ramas = math.max(math.floor(estilo.ramas * tope[2] + 0.5), 2)
	local claro, calma = colores(estilo, info)
	local forma = FxGrietas.estrella(info.posicion, info.normal, radio, estilo, ramas, estilo.largo * escala, pegador(info.roca, info.normal))
	local tramos = monta(forma, estilo, claro, escala, FxFondo.MIO)
	if #tramos > 0 then
		table.insert(vivas, {
			roca = info.roca, centro = info.posicion, estilo = estilo, tramos = tramos, largo = 0.12, meta = largo, energia = 1,
			toque = ahora, claro = claro, calma = calma, tibia = false, escala = escala,
		})
	end
end

function FxGrietas.aviva(roca: Instance?)
	for _, g in vivas do
		if g.roca == roca and not g.suelta then
			g.energia, g.meta, g.toque = 1.8, 1, FxFondo.ahora()
		end
	end
end

function FxGrietas.suelta(roca: Instance?)
	for _, g in vivas do
		if g.roca == roca and not g.suelta then
			g.suelta, g.meta = FxFondo.ahora(), 1.15
		end
	end
end

function FxGrietas.limpia()
	for i = #vivas, 1, -1 do
		quita(i)
	end
end

------------------------------------------------------------------ EN EL SUELO
-- El suelo se raja en estrella desde el centro. La raja es oscura y la luz de abajo asoma por dentro.
function FxGrietas.raja(centro: Vector3, radio: number, color: Color3, dura: number, clase: number?, ramas: number?)
	local quienes = clase or FxFondo.MIO
	local cuantas = ramas or ({ 4, 6, 8 })[RockFeel.tier()]
	local estilo = { ramas = cuantas, tramos = if RockFeel.tier() == 1 then 2 else 3, ancho = math.clamp(radio * 0.05, 0.42, 1.2), quiebra = 38, reparte = 360, brilla = 0 }
	local forma = FxGrietas.estrella(centro, Vector3.yAxis, 1e5, estilo, cuantas, radio, nil)
	local negra = monta(forma, estilo, FxPaleta.COLOR.noche:Lerp(Color3.new(0, 0, 0), 0.5), 1, quienes)
	local luz = { ramas = cuantas, tramos = estilo.tramos, ancho = estilo.ancho * 0.55, brilla = 1 }
	local viva = monta(forma, luz, FxPaleta.energia(color), 1, quienes)
	for _, t in viva do
		t.h.haz.ZOffset = 0.5
	end
	local suave = RockFeel.reducedFlashes()
	local crece = math.min(dura * 0.55, 0.6)
	FxFondo.anima(dura, function(u)
		local s = u * dura
		local largo = if suave then 1 else 1 - (1 - math.clamp(s / crece, 0, 1)) ^ 2.2
		local cierra = math.clamp((dura - s) / 0.28, 0, 1)
		for n, lista in { negra, viva } do
			local fuerza = if n == 1 then 1 elseif suave then 0.6 else 0.35 + 0.9 * u
			for _, t in lista do
				local k = math.clamp((largo - t.desde) / (t.hasta - t.desde), 0, 1)
				t.h.b.WorldPosition = t.a:Lerp(t.b, k)
				local w = fuerza * cierra * (if k > 0 then 1 else 0)
				t.h.haz.Width0, t.h.haz.Width1 = t.w0 * w, t.w1 * w
			end
		end
	end, function()
		for _, lista in { negra, viva } do
			for _, t in lista do
				FxFondo.deja(t.h)
			end
		end
	end)
end

------------------------------------------------------------------ BUCLE
local function mueve(dt: number, ahora: number)
	local suave = RockFeel.reducedFlashes()
	for i = #vivas, 1, -1 do
		local g = vivas[i]
		local e = g.estilo
		local quieta = ahora - g.toque
		local cierra = 1
		if g.suelta then
			cierra = 1 - (ahora - g.suelta) / SUELTA
		elseif quieta > AGUANTA then
			cierra = 1 - (quieta - AGUANTA) / CIERRA
		end
		if cierra <= 0 or g.roca and not g.roca.Parent and not g.suelta then
			quita(i)
			continue
		end
		g.energia = math.max(g.energia - dt * 3.2, 0)
		g.largo += (g.meta - g.largo) * math.min(dt * 16, 1)
		local ancho = (0.72 + 0.4 * math.min(g.energia, 1.5)) * (if g.suelta then 1 + (1 - cierra) * 1.4 else 1) * cierra
		if e.brilla > 0 and not suave then
			local late = if e.late then 0.25 * math.sin(ahora * e.late) else 0
			local fuerza = 0.8 + 1.5 * g.energia + late
			for _, t in g.tramos do
				t.h.haz.Brightness = fuerza
			end
		end
		-- El metal y la lava se enfrían cuando dejas de picar; un golpe los vuelve a encender.
		if g.calma and (quieta > 0.45) ~= g.tibia then
			g.tibia = not g.tibia
			local color = ColorSequence.new(if g.tibia then g.claro:Lerp(g.calma :: Color3, 0.75) else g.claro)
			for _, t in g.tramos do
				t.h.haz.Color = color
			end
		end
		for _, t in g.tramos do
			local k = math.clamp((g.largo - t.desde) / (t.hasta - t.desde), 0, 1)
			t.h.b.WorldPosition = t.a:Lerp(t.b, k)
			t.h.haz.Width0 = if k > 0 then t.w0 * ancho else 0
			t.h.haz.Width1 = if k > 0 then t.w1 * ancho else 0
		end
	end
end
FxGrietas.paso = mueve

function FxGrietas.vivas(): number
	return #vivas
end

local empezado = false
function FxGrietas.start()
	if not empezado then
		empezado = true
		FxFondo.cada("Grietas", mueve)
	end
end

return FxGrietas
