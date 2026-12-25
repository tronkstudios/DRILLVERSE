-- La puerta de los efectos visuales para todo el juego (solo cliente). Contrato: entregas/vfx-2512/CONTRATO.md
--   Fx.lanza("compra", sitio, { color, talla, mio, direccion, hasta, grado, tipo }) -> ¿se ha dibujado?
--   Fx.aura("portal", pieza, { color, talla }) -> { fuerza(n), color(c), quita() }
--   Etiqueta «FxAura» (atributos Fx, FxColor, FxTalla, FxFuerza)   efecto continuo sin programar nada
--   Etiqueta «FxPunto» (Fx, FxColor, FxTalla, FxPulso)             cada cambio de FxPulso lanza el efecto
-- Nunca falla y nunca espera: con un nombre desconocido, lejos o sin presupuesto, no dibuja y devuelve false.
-- Todo sale de las reservas de FxFondo; aquí no se crea nada por llamada.
-- start() enciende además los módulos que escuchan a los demás lotes (MODULOS).
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FxFondo = require(script.Parent.FxFondo)
local FxGrietas = require(script.Parent.FxGrietas)
local FxPaleta = require(script.Parent.FxPaleta)
local FxRoca = require(script.Parent.FxRoca)
local FxTrozos = require(script.Parent.FxTrozos)
local FxVuelos = require(script.Parent.FxVuelos)
local RockFeel = require(script.Parent.RockFeel)

local Fx = {}

local ARRIBA = Vector3.yAxis
local COLOR = FxPaleta.COLOR
local RGB = Color3.fromRGB
local azar = Random.new()
local emite = FxFondo.emite

-- Los que escuchan a otros lotes. Se encienden solos si están; si uno falla, los demás siguen.
local MODULOS = { "FxMinas", "FxRobots", "FxVenta", "FxHallazgos", "FxMecas", "FxAgua", "FxCuevas", "FxVehiculo" }

------------------------------------------------------------------ SITIO
-- Vector3, CFrame, BasePart, Attachment o Model -> Vector3
function Fx.sitio(donde: any): Vector3?
	local tipo = typeof(donde)
	if tipo == "Vector3" then
		return donde
	elseif tipo == "CFrame" then
		return donde.Position
	elseif tipo == "Instance" then
		if donde:IsA("BasePart") then
			return donde.Position
		elseif donde:IsA("Attachment") then
			return donde.WorldPosition
		elseif donde:IsA("Model") then
			return donde:GetPivot().Position
		end
	end
	return nil
end

------------------------------------------------------------------ SUELTOS
-- c = { p, color, t (talla), clase, mio, hacia, hasta, grado, tipo }. color puede faltar: cada uno trae el suyo.
local LIQUIDO = {
	agua = RGB(150, 214, 244), hielo = COLOR.hielo, lava = COLOR.ascua, arena = RGB(236, 206, 146), chispa = COLOR.oro, aceite = RGB(70, 60, 74),
}

local function destello(c: any, color: Color3, talla: number)
	if not c.mio or RockFeel.reducedFlashes() or RockFeel.tryFlash() then
		emite("fogonazo", c.p, nil, color, 1, c.clase, talla)
	end
end

local function papelillos(c: any, colores: { Color3 }, cada: number, fuerza: number)
	for _, color in colores do
		FxTrozos.suelta({
			posicion = c.p, piedra = color, mineral = color, trozo = FxPaleta.PAPEL, cuantos = cada, fuerza = fuerza,
			talla = 0.34 * c.t, suelo = c.p.Y - 6, hacia = c.hacia or ARRIBA, vida = 1.5,
		})
	end
end

local SUELTOS: { [string]: (any) -> () } = {
	brillo = function(c)
		emite("destello", c.p, nil, c.color or COLOR.oro, 1, c.clase, c.t)
	end,
	onda = function(c)
		emite("onda", c.p, c.hacia, c.color or COLOR.oro, 1, c.clase, c.t)
	end,
	llamada = function(c)
		local color = c.color or COLOR.oro
		emite("onda_dentro", c.p, c.hacia, color, 1, c.clase, c.t)
		FxFondo.luego(0.4, emite, "aro", c.p + ARRIBA, nil, color, 1, c.clase, c.t)
		emite("guino", c.p + ARRIBA * 1.5, nil, color, 1, c.clase, c.t)
	end,
	columna = function(c)
		FxFondo.columna(c.p, c.color or COLOR.oro, 14 * c.t, 1.6 * c.t, 1.4, c.clase)
	end,
	polvo = function(c)
		local color = c.color or RGB(206, 194, 176)
		emite("onda_polvo", c.p, nil, color, 1, c.clase, c.t)
		emite("polvo", c.p, ARRIBA, color, 8, c.clase, 1.4 * c.t, 1.1, 80)
	end,
	pisada = function(c)
		emite("polvo", c.p, ARRIBA, c.color or RGB(206, 194, 176), 2, c.clase, 0.6 * c.t, 0.6, 70)
	end,
	aterriza = function(c)
		(require(script.Parent.FxMinas) :: any).aterriza(c.p, { piedra = c.piedra or c.color, color = c.luz, fuerza = c.t, clase = c.clase })
	end,
	quiebra = function(c)
		local FxMinas = require(script.Parent.FxMinas) :: any
		local dura = c.dura or 0
		local datos = { radio = c.radio or 14, piedra = c.piedra, color = c.color, caida = c.caida, clase = c.clase }
		if dura > 0 then
			FxMinas.cruje(c.p, datos.radio, datos.piedra or RGB(126, 118, 120), FxPaleta.energia(c.color or COLOR.oro), dura, c.clase)
			FxFondo.luego(dura, FxMinas.quiebra, c.p, datos)
		else
			FxMinas.quiebra(c.p, datos)
		end
	end,
	chispas = function(c)
		emite("chispa_larga", c.p, c.hacia, c.color or RGB(255, 172, 62), 10, c.clase, c.t)
		emite("contacto", c.p, nil, c.color or RGB(255, 172, 62), 1, c.clase, c.t)
	end,
	vapor = function(c)
		emite("vapor", c.p, c.hacia, c.color or COLOR.vapor, 7, c.clase, c.t)
	end,
	monedas = function(c)
		FxVuelos.lanza({ forma = "moneda", color = COLOR.moneda, desde = c.p, hasta = c.hasta or c.p + ARRIBA * 4, cuantas = 3, clase = c.clase, talla = c.t })
		emite("guino", c.p, nil, COLOR.oro, 1, c.clase, c.t)
	end,
	venta = function(c)
		local grado = math.clamp(c.grado or 2, 1, 3)
		FxVuelos.lanza({ forma = "moneda", color = COLOR.moneda, desde = c.p, hasta = c.hasta or c.p + ARRIBA * 5, cuantas = 2 + 4 * grado, clase = c.clase, talla = c.t, alto = 18 + 3 * grado })
		emite("fuente", c.p, ARRIBA, COLOR.oro, 5 + 4 * grado, c.clase, c.t)
		emite("onda", c.p, nil, COLOR.oro, 1, c.clase, 0.7 * c.t)
		if grado >= 3 then
			FxFondo.columna(c.p, COLOR.oro, 11, 1.2, 0.9, c.clase)
		end
	end,
	compra = function(c)
		local color = c.color or COLOR.oro
		emite("onda", c.p, nil, color, 1, c.clase, c.t)
		emite("fuente", c.p, ARRIBA, color, 12, c.clase, c.t)
		FxFondo.luego(0.1, emite, "destello", c.p + ARRIBA * 2, nil, color, 1, c.clase, 1.4 * c.t)
		FxFondo.luego(0.18, emite, "copo", c.p + ARRIBA * 2, ARRIBA, color, 6, c.clase, 1, 1.3, 90)
	end,
	mejora = function(c)
		local color = c.color or COLOR.bien
		emite("sello", c.p, nil, color, 1, c.clase, c.t)
		for i = 0, 2 do -- tres anillos que suben: «un escalón más»
			FxFondo.luego(i * 0.12, emite, "onda", c.p + ARRIBA * (0.2 + i * 1.7), nil, color, 1, c.clase, (0.7 - i * 0.1) * c.t)
		end
		emite("brasa", c.p, ARRIBA, color, 12, c.clase, c.t, 1.5, 18)
	end,
	desbloqueo = function(c)
		local color = c.color or COLOR.oro
		emite("junta", c.p + ARRIBA * 2, nil, color, 1, c.clase, 1.4 * c.t)
		FxFondo.luego(0.16, function()
			destello({ p = c.p + ARRIBA * 2, mio = c.mio, clase = c.clase }, color, 1.4 * c.t)
			emite("sello", c.p, nil, color, 1, c.clase, 1.4 * c.t)
			emite("onda", c.p, nil, color, 1, c.clase, 1.4 * c.t)
			emite("copo", c.p + ARRIBA * 2, ARRIBA, color, 9, c.clase, 1.4, 1.7, 110)
			FxFondo.columna(c.p, color, 16 * c.t, 1.8 * c.t, 1.5, c.clase)
		end)
	end,
	hallazgo = function(c)
		local grado = math.clamp(c.grado or 3, 1, 6)
		local color = c.color or COLOR.oro
		emite("destello", c.p, nil, color, 1, c.clase, (0.8 + 0.2 * grado) * c.t)
		emite("copo", c.p, ARRIBA, color, 2 + 2 * grado, c.clase, 1, 1 + 0.12 * grado, 150)
		if grado >= 4 then
			emite("onda", c.p - ARRIBA * 1.5, nil, color, 1, c.clase, c.t)
		end
		if grado >= 5 then
			FxFondo.columna(c.p - ARRIBA * 2, color, 15, 1.7, 1.6, c.clase)
		end
		if grado >= 6 then
			emite("sello", c.p - ARRIBA * 1.5, nil, color, 1, c.clase, 1.4 * c.t)
			FxFondo.luego(0.25, emite, "onda", c.p - ARRIBA * 1.5, nil, color, 1, c.clase, 1.4 * c.t)
		end
	end,
	aparece = function(c)
		local color = c.color or COLOR.rayo
		emite("onda_dentro", c.p, nil, color, 1, c.clase, c.t)
		FxFondo.luego(0.3, function()
			emite("onda", c.p, nil, color, 1, c.clase, 0.7 * c.t)
			emite("brasa", c.p, ARRIBA, color, 10, c.clase, c.t, 1.5, 22)
			emite("polvo", c.p, ARRIBA, RGB(214, 206, 196), 4, c.clase, c.t, 1, 80)
		end)
	end,
	desaparece = function(c)
		local color = c.color or COLOR.rayo
		emite("junta", c.p + ARRIBA * 1.5, nil, color, 1, c.clase, c.t)
		emite("fuente", c.p, ARRIBA, color, 12, c.clase, c.t, 1.3, 9)
		emite("onda", c.p, nil, color, 1, c.clase, 0.7 * c.t)
	end,
	rastro = function(c)
		FxVuelos.lanza({ forma = "luz", color = c.color or COLOR.oro, desde = c.p, hasta = c.hasta or c.p + ARRIBA * 4, cuantas = 4, salto = 3, alto = 9, entre = 0.09, espera = 0.2, clase = c.clase, talla = c.t })
	end,
	rayo = function(c)
		local fin = FxVuelos.meta(c.hasta) or c.p + ARRIBA * 5
		FxFondo.rayo(c.p, fin, c.color or COLOR.rayo, 0.22 * c.t, 0.22, c.clase)
		emite("astilla", fin, nil, c.color or COLOR.rayo, 5, c.clase, 0.7, 1, 180)
	end,
	estallido = function(c)
		local color = c.color or COLOR.ascua
		destello(c, color, 1.4 * c.t)
		emite("onda_polvo", c.p, nil, RGB(150, 136, 128), 1, c.clase, 1.4 * c.t)
		emite("chispa_larga", c.p, ARRIBA, color, 18, c.clase, 1.4 * c.t, 0.9, 110)
		emite("brasa", c.p, ARRIBA, color, 12, c.clase, 1.4 * c.t, 1.6, 110)
		FxFondo.luego(0.07, emite, "humo", c.p, ARRIBA, RGB(84, 74, 78), 7, c.clase, 2 * c.t)
		FxTrozos.suelta({
			posicion = c.p, piedra = c.piedra or RGB(112, 104, 104), mineral = color, trozo = FxPaleta.MATERIAL.stone.trozo, cuantos = 12, fuerza = 24,
			talla = 0.6 * c.t, suelo = c.p.Y - 2,
		})
	end,
	fiesta = function(c)
		local lista = {}
		for i = 1, if c.mio then 6 else 3 do
			table.insert(lista, Color3.fromHSV((i - 1) / 6, 0.68, 1))
		end
		papelillos(c, lista, 4, 20)
		emite("destello", c.p, nil, c.color or COLOR.oro, 1, c.clase, 1.4 * c.t)
		emite("fuente", c.p, ARRIBA, c.color or COLOR.oro, 10, c.clase, c.t)
	end,
	salpica = function(c)
		local tipo = c.tipo or "agua"
		local color = c.color or LIQUIDO[tipo] or LIQUIDO.agua
		emite(if tipo == "arena" then "polvo" else "gota", c.p, ARRIBA, color, 10, c.clase, 1.4 * c.t, 1, 36)
		emite("onda", c.p, nil, color, 1, c.clase, 0.7 * c.t)
		if tipo == "lava" then
			emite("brasa", c.p, ARRIBA, color, 6, c.clase, c.t)
		elseif tipo == "hielo" then
			emite("escarcha", c.p, ARRIBA, color, 5, c.clase, c.t)
		else
			emite("vapor", c.p, ARRIBA, COLOR.vapor, 3, c.clase, c.t, 0.5, 60)
		end
	end,
	burbujas = function(c)
		emite("burbuja", c.p, ARRIBA, c.color or COLOR.hielo, 6, c.clase, c.t)
	end,
	copos = function(c)
		emite("copo", c.p, ARRIBA, c.color or COLOR.hielo, 7, c.clase, c.t)
	end,
	hojas = function(c)
		papelillos(c, { c.color or RGB(122, 196, 84) }, 6, 9)
	end,
	esporas = function(c)
		emite("mota", c.p, nil, c.color or RGB(190, 255, 150), 9, c.clase, c.t, 0.7)
	end,
	brasas = function(c)
		emite("brasa", c.p, ARRIBA, c.color or COLOR.ascua, 9, c.clase, c.t)
	end,
}
Fx.SUELTOS = SUELTOS

local fallados: { [string]: boolean } = {}
function Fx.lanza(nombre: string, donde: any, opciones: any?): boolean
	local fn = SUELTOS[nombre]
	local p = Fx.sitio(donde)
	if not fn or not p then
		return false
	end
	local o = if type(opciones) == "table" then opciones else {}
	local clase = if o.mio == false then FxFondo.OTROS else FxFondo.MIO
	if not FxFondo.seVe(p, clase, if nombre == "quiebra" then 260 else nil) then
		return false
	end
	local c = {
		p = p, color = if typeof(o.color) == "Color3" then FxPaleta.energia(o.color) else nil, t = math.clamp(tonumber(o.talla) or 1, 0.3, 3), clase = clase,
		mio = o.mio ~= false, hacia = if typeof(o.direccion) == "Vector3" and o.direccion.Magnitude > 0.01 then o.direccion.Unit else nil,
		hasta = o.hasta, grado = tonumber(o.grado), tipo = o.tipo, radio = tonumber(o.radio), piedra = o.piedra, dura = tonumber(o.dura), caida = tonumber(o.caida), luz = o.luz,
	}
	local bien, problema = pcall(fn, c)
	if not bien and not fallados[nombre] then
		fallados[nombre] = true
		warn("[Fx] «" .. nombre .. "»", problema)
	end
	return bien
end

------------------------------------------------------------------ AURAS
-- Cada aura suelta de vez en cuando un puñadito de una capa en un punto al azar de su pieza.
-- cada: segundos entre puñados a fuerza 1. n: cuántas. sube: nacen abajo. otra: función en vez de capa.
local AURAS: { [string]: any } = {
	motas = { capa = "mota", n = 1, cada = 0.4, talla = 0.7, ritmo = 0.2, color = COLOR.oro },
	brasas = { capa = "brasa", n = 1, cada = 0.32, talla = 1, ritmo = 0.4, color = COLOR.ascua, sube = true },
	chispas = { capa = "chispa", n = 4, cada = 0.9, talla = 1, color = RGB(255, 190, 90) },
	vapor = { capa = "vapor", n = 1, cada = 0.3, talla = 1, ritmo = 0.6, color = COLOR.vapor, sube = true },
	humo = { capa = "humo", n = 1, cada = 0.3, talla = 1, color = RGB(120, 112, 112), sube = true },
	burbujas = { capa = "burbuja", n = 1, cada = 0.5, talla = 1, color = COLOR.hielo, sube = true },
	copos = { capa = "copo", n = 1, cada = 0.35, talla = 0.7, ritmo = 0.3, color = COLOR.hielo },
	esporas = { capa = "mota", n = 1, cada = 0.35, talla = 0.7, ritmo = 0.25, color = RGB(190, 255, 150) },
	arena = { capa = "polvo_lento", n = 1, cada = 0.5, talla = 0.7, ritmo = 0.5, color = RGB(236, 206, 146) },
	cristal = { capa = "guino", n = 1, cada = 0.8, talla = 0.7, color = RGB(190, 230, 255) },
	tesoro = { capa = "guino", n = 1, cada = 3.6, talla = 1.4, color = COLOR.oro },
	rocio = { capa = "polvo_lento", n = 1, cada = 0.55, talla = 1, ritmo = 0.25, color = COLOR.vapor, sube = true },
	luciernagas = { capa = "mota", n = 1, cada = 0.6, talla = 1, ritmo = 0.12, color = RGB(214, 255, 130) },
	portal = { cada = 1, color = COLOR.rayo, otra = function(a: any, color: Color3)
		local pieza = a.pieza
		local mira = if pieza:IsA("BasePart") and pieza.Size.Y > math.min(pieza.Size.X, pieza.Size.Z) * 2
			then (if pieza.Size.X < pieza.Size.Z then pieza.CFrame.RightVector else pieza.CFrame.LookVector) else ARRIBA
		local p = Fx.sitio(pieza) :: Vector3
		emite("sello", p, mira, color, 1, FxFondo.AMBIENTE, a.talla)
		emite("mota", p, nil, color, 2, FxFondo.AMBIENTE, 1, 0.4)
	end },
	forja = { cada = 1.3, color = RGB(255, 172, 62), otra = function(a: any, color: Color3)
		local p = Fx.sitio(a.pieza) :: Vector3
		for i = 0, 2 do
			FxFondo.luego(i * 0.09, emite, "chispa_larga", p, ARRIBA, color, 5, FxFondo.AMBIENTE, 0.7 * a.talla, 0.6, 70)
		end
		emite("contacto", p, nil, color, 1, FxFondo.AMBIENTE, a.talla)
	end },
	foco = { cada = 1.6, color = RGB(255, 236, 190), otra = function(a: any, color: Color3)
		local p = Fx.sitio(a.pieza) :: Vector3
		local alto = if a.pieza:IsA("BasePart") then a.pieza.Size.Y else 8
		emite("halo", p, nil, color, 1, FxFondo.AMBIENTE, a.talla)
		emite("mota", p + ARRIBA * azar:NextNumber(-0.4, 0.4) * alto, nil, color, 1, FxFondo.AMBIENTE, 0.7, 0.15)
	end },
}
Fx.AURAS = AURAS
local A_LA_VEZ = { 4, 8, 14 }
local ALCANCE_AURA = { 45, 70, 95 }

type Aura = { nombre: string, pieza: Instance, tinta: Color3?, talla: number, fuerza: number, toca: number, etiqueta: boolean, viva: boolean }
local auras: { Aura } = {}
local cercanas: { Aura } = {}
local vacia = { fuerza = function() end, color = function() end, quita = function() end }

local function nueva(nombre: string, pieza: Instance, etiqueta: boolean): Aura
	local a = { nombre = nombre, pieza = pieza, tinta = nil, talla = 1, fuerza = 1, toca = FxFondo.ahora() + azar:NextNumber(0, 0.6), etiqueta = etiqueta, viva = true }
	table.insert(auras, a)
	return a
end

local function quitaAura(a: Aura)
	a.viva = false
	local i = table.find(auras, a)
	if i then
		auras[i] = auras[#auras]
		auras[#auras] = nil
	end
end

function Fx.aura(nombre: string, pieza: any, opciones: any?): any
	if not AURAS[nombre] or typeof(pieza) ~= "Instance" or not Fx.sitio(pieza) then
		return vacia
	end
	local o = if type(opciones) == "table" then opciones else {}
	local a = nueva(nombre, pieza, false)
	a.tinta = if typeof(o.color) == "Color3" then o.color else nil
	a.talla = math.clamp(tonumber(o.talla) or 1, 0.3, 4)
	return {
		fuerza = function(n: number)
			a.fuerza = math.clamp(tonumber(n) or 1, 0, 1)
		end,
		color = function(c: Color3)
			a.tinta = if typeof(c) == "Color3" then c else a.tinta
		end,
		quita = function()
			quitaAura(a)
		end,
	}
end

-- Un punto dentro de la pieza (o en su suelo, para lo que sube).
local function dentro(pieza: Instance, abajo: boolean?): Vector3
	if pieza:IsA("BasePart") then
		local s = pieza.Size
		return pieza.CFrame * Vector3.new(azar:NextNumber(-0.5, 0.5) * s.X, if abajo then -s.Y * 0.4 else azar:NextNumber(-0.5, 0.5) * s.Y, azar:NextNumber(-0.5, 0.5) * s.Z)
	end
	return Fx.sitio(pieza) :: Vector3
end

local revisa = 0
local function mueveAuras(_dt: number, ahora: number)
	if ahora >= revisa then -- quién está cerca se mira dos veces por segundo
		revisa = ahora + 0.5
		table.clear(cercanas)
		local lejos = ALCANCE_AURA[RockFeel.tier()]
		local lista = {}
		for i = #auras, 1, -1 do
			local a = auras[i]
			if not a.pieza:IsDescendantOf(workspace) then
				if not a.pieza.Parent then
					quitaAura(a)
				end
			else
				local d = FxFondo.distancia(Fx.sitio(a.pieza) :: Vector3)
				if d < lejos then
					table.insert(lista, { a = a, d = d })
				end
			end
		end
		table.sort(lista, function(x, y)
			return x.d < y.d
		end)
		for i = 1, math.min(#lista, A_LA_VEZ[RockFeel.tier()]) do
			cercanas[i] = lista[i].a
		end
	end
	for _, a in cercanas do
		if a.viva and a.toca <= ahora then
			local pieza = a.pieza
			if a.etiqueta then
				a.nombre = tostring(pieza:GetAttribute("Fx"))
				a.tinta, a.talla, a.fuerza = pieza:GetAttribute("FxColor"), tonumber(pieza:GetAttribute("FxTalla")) or 1, tonumber(pieza:GetAttribute("FxFuerza")) or 1
			end
			local receta = AURAS[a.nombre]
			if not receta or a.fuerza <= 0.02 then
				a.toca = ahora + 0.5
				continue
			end
			a.toca = ahora + receta.cada / a.fuerza * azar:NextNumber(0.7, 1.3) * (if RockFeel.reducedMotion() then 2 else 1)
			local color = FxPaleta.energia(if typeof(a.tinta) == "Color3" then a.tinta else receta.color)
			if receta.otra then
				receta.otra(a, color)
			else
				emite(receta.capa, dentro(pieza, receta.sube), ARRIBA, color, receta.n, FxFondo.AMBIENTE, receta.talla * a.talla, receta.ritmo)
			end
			break -- una por fotograma: nunca coinciden dos en el mismo emisor
		end
	end
end

function Fx.cuantasAuras(): (number, number)
	return #auras, #cercanas
end

------------------------------------------------------------------ ETIQUETAS
local puntos: { [Instance]: RBXScriptConnection } = {}

local function etiquetas()
	local mias: { [Instance]: Aura } = {}
	local function pon(pieza: Instance)
		if not mias[pieza] and Fx.sitio(pieza) then
			mias[pieza] = nueva(tostring(pieza:GetAttribute("Fx")), pieza, true)
		end
	end
	CollectionService:GetInstanceAddedSignal("FxAura"):Connect(pon)
	CollectionService:GetInstanceRemovedSignal("FxAura"):Connect(function(pieza)
		if mias[pieza] then
			quitaAura(mias[pieza])
			mias[pieza] = nil
		end
	end)
	for _, pieza in CollectionService:GetTagged("FxAura") do
		pon(pieza)
	end
	local function punto(pieza: Instance)
		if puntos[pieza] then
			return
		end
		puntos[pieza] = pieza:GetAttributeChangedSignal("FxPulso"):Connect(function()
			Fx.lanza(tostring(pieza:GetAttribute("Fx")), pieza, { color = pieza:GetAttribute("FxColor"), talla = pieza:GetAttribute("FxTalla"), mio = false })
		end)
	end
	CollectionService:GetInstanceAddedSignal("FxPunto"):Connect(punto)
	CollectionService:GetInstanceRemovedSignal("FxPunto"):Connect(function(pieza)
		if puntos[pieza] then
			puntos[pieza]:Disconnect()
			puntos[pieza] = nil
		end
	end)
	for _, pieza in CollectionService:GetTagged("FxPunto") do
		punto(pieza)
	end
end

------------------------------------------------------------------ ARRANQUE
local empezado = false
function Fx.start()
	if empezado then
		return
	end
	empezado = true
	RockFeel.start()
	FxFondo.start()
	FxTrozos.start()
	FxGrietas.start()
	FxVuelos.start()
	FxFondo.cada("Auras", mueveAuras)
	etiquetas()
	-- Quien pica sin el taladro de la mano (mecas y robots) avisa por aquí; el de la mano ya pasa por Effects.
	local picar = Shared:FindFirstChild("PicarEventos")
	if picar then
		(require(picar) :: any).conectar("impacto", function(info: any)
			if info.fuente ~= "mano" then
				FxRoca.golpe(info)
			end
		end)
	end
	for _, nombre in MODULOS do
		local modulo = script.Parent:FindFirstChild(nombre)
		if modulo then
			task.spawn(function()
				local bien, problema = pcall(function()
					(require(modulo) :: any).start()
				end)
				if not bien then
					warn("[" .. nombre .. "]", problema)
				end
			end)
		end
	end
end

return Fx
