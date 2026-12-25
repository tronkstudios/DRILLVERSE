-- Los mecas, vistos: el hangar que los monta, la llegada, los pasos, el golpe que alcanza a varias rocas y las ocho
-- habilidades. Escucha Shared/Mecha/MecaEventos (lote de mecas) y no decide nada: ni daño ni alcance ni recarga.
--   Pesan: cada pisada levanta polvo y cada llegada raja el suelo. Son máquina: vapor blanco y chispa larga naranja.
--   Cada habilidad tiene su dibujo y se reconoce sin color (HABILIDAD, más abajo).
-- El golpe suelto llega también por PicarEventos con fuente = "meca" (lo pinta FxRoca): aquí solo se dibuja si no llega.
-- Los de otros jugadores cuentan como FxFondo.OTROS: salen más pequeños y nunca te quitan presupuesto.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local FxFondo = require(script.Parent.FxFondo)
local FxGrietas = require(script.Parent.FxGrietas)
local FxPaleta = require(script.Parent.FxPaleta)
local FxRoca = require(script.Parent.FxRoca)
local FxTrozos = require(script.Parent.FxTrozos)
local FxVuelos = require(script.Parent.FxVuelos)
local RockFeel = require(script.Parent.RockFeel)

local FxMecas = {}

local ARRIBA = Vector3.yAxis
local COLOR = FxPaleta.COLOR
local MIO, OTROS = FxFondo.MIO, FxFondo.OTROS
local TIERRA = Color3.fromRGB(228, 216, 198) -- clara: la nube de Roblox es muy transparente
local METAL = Color3.fromRGB(255, 172, 62)
local VIOLETA = Color3.fromRGB(150, 96, 255)
local PASOS = 60 -- studs: más lejos no se ven las pisadas
local azar = Random.new()
local yo = Players.LocalPlayer
local emite, luego = FxFondo.emite, FxFondo.luego

local function v3(x: any): Vector3?
	return if typeof(x) == "Vector3" then x else nil
end

local function raiz(jugador: any): BasePart?
	local cuerpo = (jugador or yo).Character
	local r = cuerpo and cuerpo:FindFirstChild("HumanoidRootPart")
	return if r and r:IsA("BasePart") then r else nil
end

-- La plataforma del hangar que tienes cerca: compra y pintura no siempre dicen dónde.
local function plataforma(): Vector3?
	for _, pieza in CollectionService:GetTagged("MecaPlataforma") do
		if pieza:IsA("BasePart") and FxFondo.distancia(pieza.Position) < 90 then
			return pieza.Position + ARRIBA * pieza.Size.Y / 2
		end
	end
	return nil
end

local pinturas: { any } = {} -- MechaConfig.Paints

-- Lo común a todos: dónde, a ras de suelo, de quién y cómo de grande. nil = no se ve desde aquí.
local function lee(info: any, sinSuelo: boolean?): any?
	local mio = info.mio ~= false
	local r = raiz(info.jugador)
	local p = v3(info.posicion) or v3(info.origen) or (r and r.Position)
	local clase = if mio then MIO else OTROS
	if not p or not FxFondo.seVe(p, clase) then
		return nil
	end
	return {
		p = p, suelo = if sinSuelo then p else Vector3.new(p.X, FxFondo.suelo(p + ARRIBA * 1.5, 1.5) + 0.12, p.Z),
		clase = clase, mio = mio, t = math.clamp(tonumber(info.escala) or 1, 0.7, 2.8), r = r,
	}
end

local function cascotes(donde: Vector3, cuantos: number, fuerza: number, talla: number, radio: number?)
	FxTrozos.suelta({
		posicion = donde + ARRIBA * 0.4, piedra = Color3.fromRGB(134, 124, 116), mineral = TIERRA, trozo = FxPaleta.MATERIAL.stone.trozo, cuantos = cuantos, fuerza = fuerza,
		talla = talla, suelo = donde.Y, radio = radio,
	})
end

-- Chorros de vapor a los lados: la máquina suelta presión.
local function presion(donde: Vector3, clase: number, talla: number, chorros: number)
	local gira = azar:NextNumber(0, 6.28)
	for i = 1, chorros do
		local a = gira + i / chorros * 6.28
		luego(0.03 * i, emite, "vapor", donde, Vector3.new(math.cos(a), 0.18, math.sin(a)), COLOR.vapor, 5, clase, talla)
	end
end

-- Líneas de velocidad: trazos rectos que adelantan al meca y se afinan.
local function lineas(c: any, cuantas: number, dura: number)
	if RockFeel.reducedMotion() then
		return
	end
	local lado = c.hacia:Cross(ARRIBA)
	for _ = 1, cuantas do
		local h = FxFondo.haz(c.clase)
		if not h then
			break
		end
		h.haz.Color = ColorSequence.new(METAL)
		h.haz.Brightness, h.haz.Transparency = 1.8, NumberSequence.new(0.15)
		h.haz.Width0, h.haz.Width1 = 0, 0
		local nace = c.suelo + lado * azar:NextNumber(-4.5, 4.5) * c.t + ARRIBA * azar:NextNumber(0.6, 9.5) * c.t - c.hacia * 3
		local va, cola = c.largo * azar:NextNumber(0.85, 1.25) + 3, azar:NextNumber(6, 11)
		FxFondo.anima(dura * azar:NextNumber(0.75, 1.2), function(u)
			local cabeza = nace + c.hacia * va * (1 - (1 - u) ^ 2)
			h.a.WorldPosition, h.b.WorldPosition = cabeza - c.hacia * cola * math.min(u * 4, 1), cabeza
			h.haz.Width1 = 0.62 * c.t * (1 - u)
		end, function()
			FxFondo.deja(h)
		end)
	end
end

-- Brazos de luz que giran mientras el radio va de r0 a r1: hacia fuera es una hélice; hacia dentro, un remolino.
local function espiral(centro: Vector3, r0: number, r1: number, color: Color3, vueltas: number, dura: number, clase: number, ancho: number)
	if RockFeel.reducedMotion() then
		return
	end
	local calidad = RockFeel.tier()
	local brazos, tramos = if calidad == 1 then 2 else 3, if calidad == 3 then 6 else 4
	local lista = {}
	for i = 1, brazos * tramos do
		local h = FxFondo.haz(clase)
		if not h then
			break
		end
		h.haz.Color = ColorSequence.new(color)
		h.haz.Brightness = if RockFeel.reducedFlashes() then 0.8 else 1.3
		h.haz.Width0, h.haz.Width1 = 0, 0
		lista[i] = h
	end
	FxFondo.anima(dura, function(u)
		local r = r0 + (r1 - r0) * (1 - (1 - u) ^ 2)
		local w = ancho * math.sin(math.pi * math.min(u * 0.9 + 0.1, 1))
		for i, h in lista do
			local brazo, tramo = (i - 1) // tramos, (i - 1) % tramos
			local base = vueltas * 6.28 * u + brazo / brazos * 6.28
			local q, q2 = tramo / tramos, (tramo + 1) / tramos
			local a, a2 = base - q * 2.4 * math.sign(vueltas), base - q2 * 2.4 * math.sign(vueltas)
			h.a.WorldPosition = centro + Vector3.new(math.cos(a), 0, math.sin(a)) * r * (0.15 + 0.85 * q)
			h.b.WorldPosition = centro + Vector3.new(math.cos(a2), 0, math.sin(a2)) * r * (0.15 + 0.85 * q2)
			h.haz.Width0, h.haz.Width1 = w * (1 - q * 0.75), w * (1 - q2 * 0.95)
		end
	end, function()
		for _, h in lista do
			FxFondo.deja(h)
		end
	end)
end

------------------------------------------------------------------ HABILIDADES
-- c = { p, suelo, clase, mio, t, hacia (unitario, plano), largo, rocas (lista de Vector3), fin }
local HABILIDAD: { [string]: (any) -> () } = {
	Embestida = function(c) -- va en línea: trazos rectos, polvareda que avanza y un choque al final
		lineas(c, 4 + 3 * RockFeel.tier(), 0.42)
		for i = 0, 3 do
			luego(i * 0.07, function()
				local donde = c.suelo + c.hacia * c.largo * i / 3
				emite("polvo", donde, ARRIBA - c.hacia, TIERRA, 9, c.clase, 2.8, 1.2, 70)
				emite("chispa_larga", donde + ARRIBA, ARRIBA - c.hacia, METAL, 6, c.clase, 2, 0.6, 60)
			end)
		end
		luego(0.26, function()
			emite("aro", c.fin + ARRIBA * 4, nil, METAL, 1, c.clase, 4)
			emite("destello", c.fin + ARRIBA * 4, nil, METAL, 1, c.clase, 4)
			emite("chispa_larga", c.fin + ARRIBA * 3, ARRIBA + c.hacia, METAL, 20, c.clase, 2.8, 0.9, 95)
			cascotes(c.fin, 11, 24, 1.1)
		end)
	end,
	Pisoton = function(c) -- redondo: el suelo se raja en estrella y la onda llega hasta donde alcanza
		FxGrietas.raja(c.suelo, math.min(c.largo, 16), COLOR.calor, 1.1, c.clase, 7)
		emite("onda_polvo", c.suelo, nil, TIERRA, 1, c.clase, 2.8)
		emite("polvo", c.suelo, ARRIBA, TIERRA, 16, c.clase, 2.8, 1.7, 86)
		luego(0.08, emite, "onda", c.suelo, nil, METAL, 1, c.clase, 2)
		luego(0.1, emite, "chispa_larga", c.suelo, ARRIBA, METAL, 12, c.clase, 2, 0.8, 80)
		cascotes(c.suelo, 14, 21, 1, 4 * c.t)
	end,
	Lanza = function(c) -- recta y fina: una lanza de luz con tres aros ensartados
		local desde = c.suelo + ARRIBA * 5.4 * c.t -- a la altura de su broca
		local hasta = desde + c.hacia * (c.largo + 4)
		local fuera, dentro = FxFondo.haz(c.clase), FxFondo.haz(c.clase)
		for i, h in { fuera, dentro } do
			h.a.WorldPosition, h.b.WorldPosition = desde, desde
			h.haz.Color = ColorSequence.new(if i == 1 then COLOR.rayo else COLOR.blanco)
			h.haz.Brightness = if RockFeel.reducedFlashes() then 0.7 else 2.2
			h.haz.Transparency = NumberSequence.new(if i == 1 then 0.35 else 0)
			h.haz.Width0, h.haz.Width1 = 0, 0
		end
		FxFondo.anima(0.42, function(u)
			local llega = desde:Lerp(hasta, math.min(u / 0.22, 1))
			local w = math.min(u / 0.12, 1) * (1 - math.clamp((u - 0.45) / 0.55, 0, 1)) ^ 2
			for i, h in { fuera, dentro } do
				h.b.WorldPosition = llega
				local ancho = (if i == 1 then 3.4 else 1.3) * w * c.t
				h.haz.Width0, h.haz.Width1 = ancho, ancho * 0.6
			end
		end, function()
			for _, h in { fuera, dentro } do
				FxFondo.deja(h)
			end
		end)
		for i = 1, 3 do
			luego(i * 0.045, emite, "onda", desde:Lerp(hasta, i / 3.4), c.hacia, COLOR.rayo, 1, c.clase, 0.7)
		end
		luego(0.1, function()
			emite("destello", hasta, nil, COLOR.rayo, 1, c.clase, 4)
			emite("astilla", hasta, -c.hacia, COLOR.rayo, 16, c.clase, 2.8, 1, 120)
		end)
	end,
	Erupcion = function(c) -- sube: chorros de lava de cerca a lejos
		for i = 1, 5 do
			luego(i * 0.09, function()
				local lado = c.hacia:Cross(ARRIBA) * (if i % 2 == 0 then 1 else -1) * c.largo * 0.16
				local donde = c.suelo + c.hacia * c.largo * i / 5.5 + lado
				emite("fuente", donde, ARRIBA, COLOR.ascua, 10, c.clase, 2.8, 1.1, 13)
				emite("brasa", donde, ARRIBA, COLOR.calor, 7, c.clase, 2, 1.6, 34)
				emite("humo", donde, ARRIBA, Color3.fromRGB(96, 82, 80), 2, c.clase, 2.8, 1.4)
				if i % 2 == 1 then
					FxFondo.columna(donde, COLOR.ascua, 15 * c.t, 2.8, 0.8, c.clase)
				end
			end)
		end
		FxGrietas.raja(c.suelo + c.hacia * c.largo * 0.45, math.min(c.largo * 0.6, 14), COLOR.calor, 1.2, c.clase, 5)
	end,
	Salva = function(c) -- muchas: una luz a cada roca y un estallido pequeño donde cae
		local blancos = if #c.rocas > 0 then c.rocas else { c.fin, c.fin + c.hacia:Cross(ARRIBA) * 5, c.fin - c.hacia:Cross(ARRIBA) * 5 }
		for i = 1, math.min(#blancos, 3 + 2 * RockFeel.tier()) do
			FxVuelos.lanza({
				forma = "luz", color = METAL, desde = c.p + ARRIBA * 5 * c.t, hasta = blancos[i], cuantas = 1, salto = 11, alto = 40, espera = 0.26 + 0.05 * i, talla = 4, clase = c.clase,
				alLlegar = function(_, donde)
					emite("contacto", donde, nil, METAL, 1, c.clase, 4)
					emite("aro", donde, nil, METAL, 1, c.clase, 2)
					emite("chispa_larga", donde, ARRIBA, METAL, 9, c.clase, 2, 0.8, 100)
					emite("polvo", donde, ARRIBA, TIERRA, 5, c.clase, 2.8, 1, 120)
				end,
			})
		end
		emite("vapor", c.p + ARRIBA * 6 * c.t, ARRIBA - c.hacia, COLOR.vapor, 9, c.clase, 2.8)
	end,
	Helice = function(c) -- gira: una espiral de chispas que se abre alrededor del meca
		local siguiente = 0
		espiral(c.suelo + ARRIBA * 3.6 * c.t, 3, c.largo * 0.85, METAL, 1.7, 0.75, c.clase, 1.5 * c.t)
		FxFondo.anima(0.7, function(u)
			if u >= siguiente then
				siguiente += if RockFeel.tier() == 1 then 0.16 else 0.09
				local a = u * 15
				local fuera = Vector3.new(math.cos(a), 0, math.sin(a))
				emite("chispa_larga", c.p + fuera * c.largo * (0.25 + 0.6 * u) + ARRIBA * 1.5, Vector3.new(-fuera.Z, 0.25, fuera.X), METAL, 6, c.clase, 2, 0.6, 14)
			end
		end)
		emite("sello", c.suelo, nil, METAL, 1, c.clase, 1.4)
		luego(0.3, function()
			emite("onda_polvo", c.suelo, nil, TIERRA, 1, c.clase, 2.8)
			emite("polvo", c.suelo, ARRIBA, TIERRA, 10, c.clase, 2.8, 1.8, 86)
		end)
	end,
	AgujeroNegro = function(c) -- hacia dentro: aros que se cierran, y al final todo sale
		for i = 0, 2 do
			luego(i * 0.2, emite, "onda_dentro", c.fin + ARRIBA * 0.3, nil, VIOLETA, 1, c.clase, 2.8 - i * 0.7)
			luego(i * 0.2 + 0.1, emite, "junta", c.fin + ARRIBA * 5, nil, VIOLETA, 1, c.clase, 2.8)
		end
		-- El corazón es negro de verdad: se reconoce sin color.
		emite("bruma", c.fin + ARRIBA * 5, nil, COLOR.noche, 12, c.clase, 1, 0.2, 180)
		espiral(c.fin + ARRIBA * 5, 12, 1, VIOLETA, -1.8, 0.78, c.clase, 1.3)
		emite("sello", c.fin + ARRIBA * 0.2, nil, VIOLETA, 1, c.clase, 2)
		luego(0.76, function()
			emite("destello", c.fin + ARRIBA * 5, nil, VIOLETA, 1, c.clase, 4)
			emite("onda", c.fin + ARRIBA * 0.3, nil, VIOLETA, 1, c.clase, 2.8)
			emite("mota", c.fin + ARRIBA * 5, nil, VIOLETA, 24, c.clase, 2, 1.8)
			emite("aro", c.fin + ARRIBA * 5, nil, VIOLETA, 1, c.clase, 4)
		end)
	end,
	GigaFin = function(c) -- la última: aviso, columna enorme y dos ondas
		emite("junta", c.p + ARRIBA * 3, nil, COLOR.oro, 1, c.clase, 2)
		luego(0.18, function()
			if c.mio and (RockFeel.reducedFlashes() or RockFeel.tryFlash()) then
				emite("fogonazo", c.p + ARRIBA * 3, nil, COLOR.oro, 1, c.clase, 2)
				FxFondo.luz(c.p + ARRIBA * 3, COLOR.oro, 5, 26, 0.7)
			end
			FxFondo.columna(c.suelo, COLOR.oro, 30, 4 * c.t, 1.4, c.clase)
			FxGrietas.raja(c.suelo, math.min(c.largo, 18), COLOR.oro, 1.4, c.clase, 8)
			emite("onda", c.suelo, nil, COLOR.oro, 1, c.clase, 2.8)
			luego(0.16, emite, "onda_polvo", c.suelo, nil, TIERRA, 1, c.clase, 2.8)
			emite("polvo", c.suelo, ARRIBA, TIERRA, 16, c.clase, 2.8, 2, 86)
			emite("chispa_larga", c.p + ARRIBA * 2, ARRIBA, METAL, 20, c.clase, 2.8, 1, 110)
			cascotes(c.suelo, 16, 26, 1.2, 4 * c.t)
		end)
	end,
}
FxMecas.HABILIDAD = HABILIDAD

local function habilidad(info: any)
	local c = lee(info)
	if not c then
		return
	end
	local hacia = v3(info.direccion)
	if not hacia or Vector3.new(hacia.X, 0, hacia.Z).Magnitude < 0.05 then
		hacia = if c.r then c.r.CFrame.LookVector else Vector3.zAxis
	end
	local plano = Vector3.new((hacia :: Vector3).X, 0, (hacia :: Vector3).Z)
	c.hacia = if plano.Magnitude > 0.05 then plano.Unit else Vector3.zAxis
	c.largo = math.clamp(tonumber(info.alcance) or 14, 6, 60)
	c.fin = c.suelo + c.hacia * c.largo
	c.rocas = {}
	for _, roca in if type(info.rocas) == "table" then info.rocas else {} do
		local p = if typeof(roca) == "Vector3" then roca elseif typeof(roca) == "Instance" and roca:IsA("BasePart") then roca.Position else nil
		if p then
			table.insert(c.rocas, p)
		end
	end
	(HABILIDAD[info.clave] or HABILIDAD.Pisoton)(c)
end

------------------------------------------------------------------ EVENTOS
local ultimoGolpe = -10 -- último «impacto» de un meca que ha pintado FxRoca

FxMecas.EVENTOS = {
	-- Hangar
	hangar_compra = function(info: any)
		local c = lee({ posicion = v3(info.posicion) or plataforma() })
		if not c then
			return
		end
		local r = raiz()
		if r then -- lo ahorrado va de ti a la plataforma
			FxVuelos.lanza({ forma = "moneda", color = COLOR.moneda, desde = r.Position + ARRIBA, hasta = c.p, cuantas = 14, salto = 7, alto = 24, espera = 0.4, entre = 0.04, clase = MIO })
		end
		emite("onda_dentro", c.suelo, nil, COLOR.oro, 1, MIO, 1.4)
		luego(0.55, function()
			emite("sello", c.suelo, nil, COLOR.oro, 1, MIO, 2)
			emite("onda", c.suelo, nil, COLOR.oro, 1, MIO, 2)
			emite("fuente", c.suelo, ARRIBA, COLOR.oro, 14, MIO, 1.4, 1.1, 40)
		end)
	end,
	montaje_pieza = function(info: any)
		local c = lee(info, true)
		if not c then
			return
		end
		-- Soldadura: dos chorros cortos y la luz donde encaja.
		emite("contacto", c.p, nil, METAL, 1, c.clase, 2)
		emite("chispa_larga", c.p, ARRIBA, METAL, 12, c.clase, 1, 0.7, 110)
		luego(0.1, emite, "chispa_larga", c.p, -ARRIBA, METAL, 8, c.clase, 1, 0.5, 80)
		luego(0.05, emite, "aro", c.p, nil, COLOR.rayo, 1, c.clase, 0.7)
		emite("vapor", c.p, Vector3.new(azar:NextNumber(-1, 1), 0.4, azar:NextNumber(-1, 1)), COLOR.vapor, 3, c.clase, 1)
	end,
	montaje_listo = function(info: any)
		local c = lee(info)
		if not c then
			return
		end
		presion(c.suelo + ARRIBA, c.clase, 1.4, 5)
		emite("onda_polvo", c.suelo, nil, TIERRA, 1, c.clase, 2)
		luego(0.25, function()
			FxFondo.columna(c.suelo, COLOR.oro, 26, 3.4, 1.8, c.clase)
			emite("sello", c.suelo, nil, COLOR.oro, 1, c.clase, 2)
			emite("destello", c.p + ARRIBA * 9 * c.t, nil, COLOR.oro, 1, c.clase, 2.8)
			for _, color in { COLOR.oro, COLOR.rayo, COLOR.bien, COLOR.ascua } do
				FxTrozos.suelta({ posicion = c.p + ARRIBA * 6 * c.t, piedra = color, mineral = color, trozo = FxPaleta.PAPEL, cuantos = 6, fuerza = 24, talla = 0.42, hacia = ARRIBA, suelo = c.suelo.Y, vida = 1.8 })
			end
		end)
	end,
	meca_equipar = function(info: any)
		local c = lee(info, true)
		if c then
			emite("aro", c.p, nil, COLOR.oro, 1, c.clase, 1)
			emite("guino", c.p + ARRIBA * 2, nil, COLOR.oro, 1, c.clase, 1.4)
		end
	end,
	meca_pintar = function(info: any)
		local c = lee({ posicion = v3(info.posicion) or plataforma() }, true)
		if not c then
			return
		end
		local botes = pinturas[info.pintura]
		local color = botes and botes.main or COLOR.rayo -- la de fábrica no trae color: brilla en azul
		for i = 0, 2 do -- tres pasadas de pistola, de abajo arriba
			luego(i * 0.12, emite, "vapor", c.p + ARRIBA * (1 + 2.5 * i), Vector3.new(if i % 2 == 0 then 1 else -1, 0.1, 0), color, 6, c.clase, 1.4)
		end
		luego(0.4, emite, "guino", c.p + ARRIBA * 5, nil, color, 1, c.clase, 2)
	end,

	-- Montado
	meca_llegada = function(info: any)
		local c = lee(info)
		if not c then
			return
		end
		emite("onda_polvo", c.suelo, nil, TIERRA, 1, c.clase, 2.4 * c.t)
		emite("polvo", c.suelo, ARRIBA, TIERRA, 16, c.clase, 2.4 * c.t, 1.6, 85)
		emite("bruma", c.suelo, ARRIBA, TIERRA, 6, c.clase, c.t, 1.6, 86)
		cascotes(c.suelo, 11, 19, 0.85 * c.t, 3.4 * c.t)
		if c.mio then
			FxGrietas.raja(c.suelo, 9 * c.t, COLOR.rayo, 0.8, c.clase, 6)
		end
		luego(0.22, presion, c.suelo + ARRIBA * 2 * c.t, c.clase, 1.4, 4)
	end,
	meca_arranque = function(info: any)
		local c = lee(info, true)
		if not c then
			return
		end
		emite("destello", c.p + ARRIBA * 5 * c.t, nil, COLOR.rayo, 1, c.clase, 1.4 * c.t)
		emite("brasa", c.p, ARRIBA, METAL, 10, c.clase, 1.4, 1.4, 60)
		presion(c.p, c.clase, 1.4, 2)
	end,
	meca_guardar = function(info: any)
		local c = lee(info)
		if not c then
			return
		end
		emite("junta", c.p + ARRIBA * 4 * c.t, nil, COLOR.rayo, 1, c.clase, 2)
		emite("fuente", c.suelo, ARRIBA, COLOR.rayo, 14, c.clase, 1.4, 1.3, 12)
		luego(0.12, emite, "onda", c.suelo, nil, COLOR.rayo, 1, c.clase, 1.4)
	end,
	meca_paso = function(info: any)
		local p = v3(info.posicion)
		if not p or FxFondo.distancia(p) > PASOS then
			return
		end
		local mio = info.mio ~= false
		local clase = if mio then MIO else OTROS
		local t = math.clamp(tonumber(info.escala) or 1, 0.7, 2.8)
		emite("polvo", p, ARRIBA, TIERRA, if mio then 4 else 2, clase, 1.6 * t, 1, 82)
		if mio and RockFeel.tier() > 1 then
			emite("onda_polvo", p + ARRIBA * 0.15, nil, TIERRA, 1, clase, 0.7 * t)
		end
	end,

	-- Picando
	meca_golpe = function(info: any)
		luego(0.03, function() -- si en estos dos fotogramas ha llegado el «impacto», ya está pintado
			if FxFondo.ahora() - ultimoGolpe > 0.12 and v3(info.posicion) then
				FxRoca.golpe(FxRoca.ficha({
					posicion = info.posicion, piedra = if typeof(info.roca) == "Instance" and info.roca:IsA("BasePart") then info.roca.Color else TIERRA,
					color = if typeof(info.color) == "Color3" then info.color else METAL, normal = v3(info.normal) or ARRIBA, fuerza = 1.7,
					mio = info.mio ~= false, fuente = "meca", vida = info.vida, rareza = info.rareza,
				}))
			end
		end)
	end,
	meca_onda = function(info: any)
		local c = lee(info)
		if not c then
			return
		end
		local radio = math.clamp(tonumber(info.radio) or 10, 4, 40)
		emite("onda", c.suelo, nil, METAL, 1, c.clase, radio / 6.5)
		emite("onda_polvo", c.suelo, nil, TIERRA, 1, c.clase, radio / 5.2)
		-- La onda toca cada roca cuando le llega.
		for i, roca in if type(info.rocas) == "table" then info.rocas else {} do
			if i > 3 + 3 * RockFeel.tier() then
				break
			elseif typeof(roca) == "Vector3" then
				luego(math.min((roca - c.p).Magnitude / radio, 1) * 0.16, emite, "chispa_larga", roca, ARRIBA, METAL, 5, c.clase, 1, 0.7, 90)
			end
		end
	end,
	meca_rotura = function(info: any) -- la roca que se rompe ya la dibuja FxRoca: aquí, el esfuerzo de la máquina
		local c = lee(info, true)
		if c and c.mio then
			emite("vapor", c.p + ARRIBA * 2, ARRIBA, COLOR.vapor, 3, c.clase, 1.4, 0.6, 40)
		end
	end,
	meca_habilidad = habilidad,
	meca_habilidad_lista = function(_info: any)
		local r = raiz()
		if r then
			emite("aro", r.Position + ARRIBA * 2, nil, COLOR.rayo, 1, MIO, 1)
			emite("guino", r.Position + ARRIBA * 4, nil, COLOR.rayo, 1, MIO, 1.4)
		end
	end,
	meca_mochila_llena = function(_info: any)
		local r = raiz()
		if r then
			local donde = r.Position + ARRIBA * 3
			emite("aro", donde, nil, COLOR.oro, 1, MIO, 1.4)
			emite("fuente", donde, ARRIBA, COLOR.oro, 9, MIO, 1, 0.8, 34)
		end
	end,
}

function FxMecas.start()
	local carpeta = Shared:FindFirstChild("Mecha")
	local modulo = carpeta and carpeta:FindFirstChild("MecaEventos")
	if not modulo then
		return
	end
	pcall(function()
		pinturas = (require((carpeta :: any).MechaConfig) :: any).Paints or {}
	end)
	local picar = Shared:FindFirstChild("PicarEventos")
	if picar then
		(require(picar) :: any).conectar("impacto", function(info: any)
			if info.fuente == "meca" then
				ultimoGolpe = FxFondo.ahora()
			end
		end)
	end
	local MecaEventos = require(modulo) :: any
	local mios = {}
	for nombre, fn in FxMecas.EVENTOS do
		table.insert(mios, nombre)
		MecaEventos.conectar(nombre, fn)
	end
	MecaEventos.atender("efectos", mios)
end

return FxMecas
