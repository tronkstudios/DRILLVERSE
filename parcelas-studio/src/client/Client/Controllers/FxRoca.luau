-- Picar, visto: el golpe, la etapa y la rotura de una roca (solo dibujo; qué da la roca lo dice el servidor).
-- Tres cosas se leen a la vez y cada una manda en algo distinto:
--   el material dice la FORMA de lo que salta (FxPaleta.MATERIAL) y de la grieta (FxPaleta.GRIETA)
--   la profundidad dice CÓMO se rompe: las seis firmas de aquí abajo, distintas también sin color
--   la rareza dice CUÁNTO se celebra, con el color del mineral (escala de celebración de PicarEventos)
-- Todo recibe la ficha «info» de PicarEventos. Si falta (código antiguo), FxRoca.ficha la compone.
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Looks = require(Shared.MineralLooks)
local FxFondo = require(script.Parent.FxFondo)
local FxGrietas = require(script.Parent.FxGrietas)
local FxPaleta = require(script.Parent.FxPaleta)
local FxTrozos = require(script.Parent.FxTrozos)
local RockFeel = require(script.Parent.RockFeel)

local FxRoca = {}

local ARRIBA = Vector3.yAxis
local COLOR = FxPaleta.COLOR
local LEJOS = 60 -- studs: lo de los demás, a partir de aquí, al mínimo
-- Cuánto crece o encoge todo en las rocas que no son una más: { talla, cantidad }.
local ESPECIAL = {
	gigante = { 1.7, 1.5 },
	megaveta = { 1.7, 1.5 },
	prisma = { 1.3, 1.2 },
	mini = { 0.7, 0.5 },
}
local azar = Random.new()

local function derecha(): Vector3
	local camara = workspace.CurrentCamera
	return if camara then camara.CFrame.RightVector else Vector3.xAxis
end

-- Lo que comparten las tres: de quién es, cuánto se dibuja y con qué colores.
local function prepara(info: any): any?
	local clase = if info.mio then FxFondo.MIO else FxFondo.OTROS
	if not FxFondo.seVe(info.posicion, clase) then
		return nil
	end
	local otro = ESPECIAL[info.especial]
	local talla = math.clamp((info.radio or 3) / 3, 0.75, 1.6)
	local lejos = FxFondo.distancia(info.posicion) > LEJOS
	local parte = if info.mio then 1 elseif lejos then 0.35 else 0.55
	if RockFeel.reducedMotion() then
		parte *= 0.5
	end
	if otro then
		talla, parte = talla * otro[1], parte * otro[2]
	end
	local color = info.color
	if info.especial == "prisma" then -- el Prisma no tiene un color: cada golpe saca el siguiente
		color = Color3.fromHSV((info.golpe or azar:NextInteger(0, 7)) * 0.13 % 1, 0.75, 1)
	end
	return {
		clase = clase, talla = talla, parte = parte, mio = info.mio == true, lejos = lejos,
		material = FxPaleta.MATERIAL[info.material] or FxPaleta.MATERIAL.stone,
		nivel = math.clamp(info.nivel or 1, 1, 6),
		color = color, energia = FxPaleta.energia(color),
		tintas = { color = color, piedra = info.piedra, nivel = info.nivel },
	}
end

local function filas(lista: any, c: any, donde: Vector3, hacia: Vector3?, cuanto: number, talla: number)
	for _, f in lista do
		FxFondo.emite(f[1], donde, hacia, FxPaleta.tinta(f[3], c.tintas), f[2] * cuanto, c.clase, (f[4] or 1) * talla, f[5], f[6])
	end
end

------------------------------------------------------------------ FICHA DE RESERVA
-- Para quien llama a Effects como antes, sin la ficha de PicarEventos.
function FxRoca.ficha(datos: any): any
	local rareza = if datos.mineral then math.clamp(Looks.finish(datos.mineral), 1, 5) else 1
	local info = {
		mio = true, fuente = "mano", rareza = rareza, grado = rareza, nivel = 1, material = "stone", normal = ARRIBA, fuerza = 1,
		radio = 3, alto = 4, calor = RockFeel.heat(), golpe = 0, vida = 0.6,
	}
	for clave, valor in datos do
		info[clave] = valor
	end
	return info
end

-- La misma ficha con un campo más. La original es de todos los oyentes: no se toca.
function FxRoca.con(info: any, campo: string, valor: any): any
	local copia = table.clone(info)
	copia[campo] = valor
	return copia
end

------------------------------------------------------------------ GOLPE
-- El golpe de un meca llega dos veces con la misma ficha (por Effects.impact y por el aviso «impacto»): se dibuja una.
local dibujada: any = nil
function FxRoca.golpe(info: any)
	if info == dibujada then
		return
	end
	dibujada = info
	local c = prepara(info)
	if not c then
		return
	end
	local fuerza = info.fuerza or 1
	local donde, normal = info.posicion, info.normal
	local n = info.golpe or 0
	-- El chorro se tuerce hacia un lado distinto cada vez: diez golpes seguidos no parecen el mismo.
	local lado = normal:Cross(ARRIBA)
	lado = if lado.Magnitude > 0.1 then lado.Unit else derecha()
	local chorro = normal + lado * (if n % 2 == 0 then 1 else -1) * azar:NextNumber(0.1, 0.5) + ARRIBA * azar:NextNumber(0.1, 0.45)
	local cuanto = fuerza * c.parte * (1 + (info.calor or 0) * 0.5) * (if info.primero then 1.5 else 1)
	filas(c.material.golpe, c, donde, chorro, cuanto, 1)
	if not c.mio then
		return
	end
	FxFondo.emite("contacto", donde, nil, FxPaleta.tinta(c.material.punto, c.tintas), 1, c.clase, if fuerza > 1.4 then 1.4 else 1)
	FxTrozos.suelta({
		posicion = donde, piedra = info.piedra, mineral = c.color, trozo = c.material.trozo, cuantos = 3 * cuanto, fuerza = 8 + 3 * fuerza,
		talla = 0.2 + 0.1 * fuerza, hacia = normal, suelo = info.suelo or donde.Y - 4, vida = 0.8,
	})
	if info.roca then
		FxGrietas.golpe(info)
	end
	-- El aliento de la hondura, en golpes sueltos: gema en el aire desde la 3, ascuas desde la 5.
	if c.nivel >= 3 and n % 2 == 0 then
		FxFondo.emite("mota", donde, normal, c.energia, 2, c.clase, 0.7, 0.6)
	end
	if c.nivel >= 5 and n % 3 == 0 then
		FxFondo.emite("brasa", donde, ARRIBA, COLOR.calor, 2, c.clase, 0.7)
	end
	if info.especial == "perla" then
		FxFondo.emite("burbuja", donde, ARRIBA, COLOR.hielo, 2, c.clase, 0.7)
	elseif info.especial == "cargada" and n % 3 == 1 then
		local salta = donde + (lado * azar:NextNumber(-1, 1) + ARRIBA * 0.8).Unit * (info.radio or 3) * 1.2
		FxFondo.rayo(donde, salta, COLOR.rayo, 0.16, 0.18, c.clase)
	end
	if info.debil then -- el punto débil: dorado y con su propia forma
		FxFondo.emite("destello", donde, nil, COLOR.oro, 1, c.clase, 1.4)
		FxFondo.emite("aro", donde, nil, COLOR.oro, 1, c.clase, 0.7)
		FxFondo.emite("chispa", donde, chorro, COLOR.oro, 7, c.clase, 1.4, 1.2, 70)
	elseif info.primero then
		FxFondo.emite("aro", donde, nil, c.energia, 1, c.clase, 0.7)
	end
	if info.ultimo then
		FxGrietas.aviva(info.roca)
	end
end

------------------------------------------------------------------ ETAPA
-- Se desprende el borde: lo que cae sale de alrededor, no del centro.
function FxRoca.etapa(info: any)
	local c = prepara(info)
	if not c then
		return
	end
	local n = info.etapa or 1
	local donde, suelo = info.posicion, info.suelo or info.posicion.Y - 4
	filas(c.material.rotura, c, donde, ARRIBA, (0.22 + 0.1 * n) * c.parte, if c.talla > 1.3 then 1.4 else 1)
	FxTrozos.suelta({
		posicion = donde, piedra = info.piedra, mineral = c.color, trozo = c.material.trozo, cuantos = (5 + 3 * n) * c.parte, fuerza = 11 + 2 * n,
		talla = (0.4 + 0.09 * n) * math.min(c.talla, 1.4), radio = (info.radio or 3) * 0.6, suelo = suelo,
	})
	if n == 3 then -- asoma el mineral
		FxFondo.emite("guino", donde, nil, c.energia, 1, c.clase, 1.4)
		FxFondo.emite("mota", donde, ARRIBA, c.energia, 7 * c.parte, c.clase, 1, 0.8)
	end
	if c.nivel >= 5 then
		FxFondo.emite("brasa", donde, ARRIBA, COLOR.calor, (2 + 2 * n) * c.parte, c.clase, 1)
	end
	if info.especial == "perla" then
		FxFondo.emite("burbuja", donde, ARRIBA, COLOR.hielo, 4, c.clase, 1)
	end
	if c.mio then
		FxGrietas.aviva(info.roca)
	end
end

------------------------------------------------------------------ LAS SEIS FIRMAS
-- c lleva además: centro (de la roca), piso (punto en el suelo), polvo (color).
local FIRMA = {}

-- 1. Cascarón: un aro de polvo que barre el suelo.
FIRMA[1] = function(c: any)
	FxFondo.emite("onda_polvo", c.piso, nil, c.polvo, if c.lejos then 1 else 3, c.clase, c.talla) -- tres iguales, encima: más denso
end

-- 2. Veta: se parte en dos y la veta sale en dos chorros, a izquierda y derecha.
FIRMA[2] = function(c: any)
	FIRMA[1](c)
	local lado = derecha()
	for _, s in { 1, -1 } do
		FxFondo.emite("fuente", c.centro, lado * s + ARRIBA * 0.5, c.energia, 9 * c.parte, c.clase, 1.4, 1, 13)
	end
end

-- 3. Gruta: el polvo de gema se queda flotando donde estaba la roca.
FIRMA[3] = function(c: any)
	FxFondo.emite("halo", c.centro, nil, c.energia, 1, c.clase, c.talla)
	FxFondo.emite("mota", c.centro, nil, c.energia, 14 * c.parte, c.clase, 1.4, 1.2)
	FIRMA[1](c)
end

-- 4. Drusa: una corona de púas que se abre hacia arriba y un destello doble.
FIRMA[4] = function(c: any)
	FxTrozos.suelta({
		posicion = c.piso + ARRIBA * 0.4, piedra = c.energia, mineral = c.energia, trozo = FxPaleta.DRUSA, cuantos = 9 * c.parte, fuerza = 15,
		talla = 0.62 * c.talla, corona = true, radio = c.radio * 0.4, suelo = c.piso.Y, vida = 0.75,
	})
	FxFondo.emite("destello", c.centro, nil, c.energia, 1, c.clase, 1.4)
	FxFondo.luego(0.09, FxFondo.emite, "destello", c.centro + (derecha() * 1.1 + ARRIBA * 0.8) * c.talla, nil, c.energia, 1, c.clase, 1)
	FIRMA[1](c)
end

-- 5. Fragua: el suelo se raja en estrella, asoma la luz de abajo y suben las ascuas.
FIRMA[5] = function(c: any)
	local fuego = COLOR.calor -- siempre fuego: mezclado con el color del mineral se vuelve gris
	if not c.lejos then
		FxGrietas.raja(c.piso + ARRIBA * 0.06, c.radio * 2, fuego, 0.95, c.clase, 5)
	end
	FxFondo.emite("brasa", c.piso, ARRIBA, fuego, 14 * c.parte, c.clase, 1.4, 1.3, 40)
	FxFondo.emite("polvo_lento", c.piso, ARRIBA, c.polvo, 4 * c.parte, c.clase, 1)
end

-- 6. Corazón: la luz ya ha entrado y se ha parado (FxRoca.rotura); ahora sale en dos ondas y se eleva.
FIRMA[6] = function(c: any)
	FxFondo.emite("onda", c.piso, nil, c.energia, 1, c.clase, c.talla)
	FxFondo.luego(0.12, FxFondo.emite, "onda", c.piso, nil, c.energia, 1, c.clase, c.talla * 0.7)
	FxFondo.emite("mota", c.centro, ARRIBA, c.energia, 16 * c.parte, c.clase, 1.4, 1.6, 60)
	FxFondo.emite("brasa", c.piso, ARRIBA, c.energia, 8 * c.parte, c.clase, 1, 1.5, 25)
	FxFondo.emite("destello", c.centro, nil, c.energia, 1, c.clase, 2)
end
FxRoca.FIRMA = FIRMA

------------------------------------------------------------------ ROTURA
-- El mismo trozo, pero solo de mineral: lo que se añade cuando la roca ya salta en sus propias piezas.
local soloMineral: { [any]: any } = {}
local function esquirla(trozo: any): any
	local receta = soloMineral[trozo]
	if not receta then
		receta = table.clone(trozo)
		receta.mineral = 1
		soloMineral[trozo] = receta
	end
	return receta
end

local function estalla(info: any, c: any)
	local grado = math.clamp(info.grado or info.rareza or 1, 1, 6)
	local calor = info.calor or 0
	local cuanto = c.parte * (1 + calor * 0.35)
	local t = if c.talla > 1.3 then 1.4 else 1
	filas(c.material.rotura, c, c.centro, ARRIBA, cuanto, t)
	-- Si la roca ya salta en sus propias piezas (RockWearDespiece), aquí solo van unas esquirlas del mineral que llevaba.
	local suya = info.despiece == true
	FxTrozos.suelta({
		posicion = c.centro, piedra = info.piedra, mineral = c.color, trozo = if suya then esquirla(c.material.trozo) else c.material.trozo,
		cuantos = (if suya then 6 else 17) * cuanto, fuerza = 20,
		talla = (if suya then 0.42 else 0.6) * FxPaleta.NIVEL[c.nivel].trozos * math.min(c.talla, 1.5), suelo = c.piso.Y,
	})
	FIRMA[c.nivel](c)
	if calor > 0.1 and c.mio then -- rocas seguidas: cada vez más al rojo
		FxFondo.emite("chispa", c.centro, ARRIBA, COLOR.calor, 9 * calor, c.clase, 1.4, 1.3, 100)
	end
	if info.misteriosa then
		FxFondo.emite("copo", c.centro, ARRIBA, COLOR.oro, 8 * c.parte, c.clase, 1.4, 1.5, 180)
	end
	local especial = info.especial
	if especial == "perla" then
		FxFondo.emite("burbuja", c.centro, ARRIBA, COLOR.hielo, 10 * c.parte, c.clase, 1.4, 1.4)
	elseif especial == "cargada" then
		for i = 1, 3 do
			local a = i * 2.1 + azar:NextNumber(0, 1)
			FxFondo.rayo(c.centro, c.piso + Vector3.new(math.cos(a), 0.05, math.sin(a)) * c.radio * 1.8, COLOR.rayo, 0.24, 0.24, c.clase)
		end
	elseif especial == "dinamita" then
		FxFondo.emite("humo", c.centro, ARRIBA, COLOR.noche, 6 * c.parte, c.clase, 2)
		FxFondo.emite("brasa", c.centro, ARRIBA, COLOR.ascua, 12 * c.parte, c.clase, 1.4, 1.6, 120)
	end

	-- La celebración, por escalones.
	if grado >= 2 then
		FxFondo.emite("chispa", c.centro, ARRIBA, c.energia, (4 + 2 * grado) * c.parte, c.clase, 1.4, 1.1, 90)
	end
	if grado >= 3 then
		FxFondo.emite("destello", c.centro + ARRIBA * 0.3, nil, c.energia, 1, c.clase, 1.4 * t)
		if c.mio and (RockFeel.reducedFlashes() or RockFeel.tryFlash()) then
			FxFondo.emite("fogonazo", c.centro, nil, c.energia, 1, c.clase, if grado >= 4 then 1.4 else 1)
			FxFondo.luz(c.centro, c.energia, 2 + grado * 0.4, 12 + grado * 2, 0.35 + grado * 0.08)
		end
	end
	local fiesta = c.energia:Lerp(Looks.rarityColor(info.mineral or ""), 0.4)
	if grado >= 4 then
		FxFondo.emite("onda", c.piso, nil, fiesta, 1, c.clase, 1.4)
		FxFondo.emite("copo", c.centro, ARRIBA, fiesta, 7 * c.parte, c.clase, 1.4, 1.6, 150)
	end
	if grado >= 5 and not c.lejos then
		FxFondo.columna(c.piso, fiesta, 15, 1.7, 1.6, c.clase)
		FxFondo.emite("brasa", c.piso, ARRIBA, fiesta, 12 * c.parte, c.clase, 1.4, 1.8, 14)
	end
end

function FxRoca.rotura(info: any)
	local c = prepara(info)
	if info.roca then
		FxGrietas.suelta(info.roca)
	end
	if not c then
		return
	end
	c.centro = info.posicion
	c.radio = info.radio or 3
	c.piso = Vector3.new(info.posicion.X, (info.suelo or FxFondo.suelo(info.posicion)) + 0.12, info.posicion.Z)
	c.polvo = FxPaleta.polvo(info.piedra, c.nivel)
	local espera = FxPaleta.NIVEL[c.nivel].espera
	if espera > 0 and c.mio and not RockFeel.reducedMotion() then
		FxFondo.emite("junta", c.centro, nil, c.energia, 1, c.clase, 1.4)
		FxFondo.emite("onda_dentro", c.piso, nil, c.energia, 1, c.clase, 0.7)
		FxFondo.luego(espera, estalla, info, c)
	else
		estalla(info, c)
	end
end

return FxRoca
