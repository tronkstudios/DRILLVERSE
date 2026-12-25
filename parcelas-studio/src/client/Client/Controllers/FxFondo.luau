-- El fondo común de los efectos (solo cliente): reservas fijas y un presupuesto para todos.
--   emite(capa, posicion, direccion, color, cuantas, clase, talla, ritmo, abre) -> partículas soltadas
--   haz / deja        líneas de luz (Beam) prestadas            columna, rayo   dibujos hechos con ellas
--   luz               un punto de luz que se apaga solo          suelo          altura del suelo bajo un punto
--   luego, anima      «dentro de t segundos» y «durante t segundos», sin crear hilos
--   cada              una función por fotograma (el bucle es uno solo para todos los efectos)
-- Nada se crea por golpe: los emisores, haces y luces salen de una reserva con tope. Cuando no queda nada libre
-- o se acaba el presupuesto del segundo, el efecto se dibuja más pequeño o no se dibuja; el juego nunca espera.
-- Un emisor cambia de color todas sus partículas vivas a la vez (así funciona Roblox): por eso cada uno guarda
-- su color y su talla hasta que se queda vacío, y no se usa dos veces en un fotograma en sitios distintos.
local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local FxPaleta = require(script.Parent.FxPaleta)
local RockFeel = require(script.Parent.RockFeel)

local FxFondo = {}

-- De quién es el efecto: lo tuyo va primero y el ambiente se queda con lo que sobra.
FxFondo.MIO, FxFondo.OTROS, FxFondo.AMBIENTE = 1, 2, 3

-- Por calidad (RockFeel.tier). total y ambiente: partículas nuevas por segundo. haces y luces: a la vez.
FxFondo.CUPO = {
	{ total = 90, ambiente = 30, haces = 14, luces = 1 },
	{ total = 220, ambiente = 80, haces = 34, luces = 2 },
	{ total = 420, ambiente = 160, haces = 60, luces = 4 },
}
local GUARDA = 0.35 -- parte del presupuesto que solo pueden gastar tus golpes y tus premios
local CERCA = 14 -- studs: más cerca que esto siempre se dibuja, aunque quede a la espalda
local ALCANCE = 150 -- studs a los que llega lo tuyo
local FUERA = CFrame.new(0, 2000, 0)
local TALLAS = { 0.5, 0.7, 1, 1.4, 2, 2.8, 4 }
local BLANCO = Color3.new(1, 1, 1)

local azar = Random.new()
local cuadro, ahora = 0, 0

local function cupo()
	return FxFondo.CUPO[RockFeel.tier()]
end

------------------------------------------------------------------ PRESUPUESTO
local saldo, saldoAmbiente = 90, 30

-- Marco en `posicion` que mira hacia `hacia` (unitario), también si es justo arriba o abajo.
function FxFondo.mira(posicion: Vector3, hacia: Vector3): CFrame
	return CFrame.lookAt(posicion, posicion + hacia, if math.abs(hacia.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis)
end

-- Cuántas de `n` partículas se pueden soltar ahora. Las descuenta.
function FxFondo.pide(n: number, clase: number?): number
	local c = cupo()
	local da: number
	if clase == FxFondo.AMBIENTE then
		da = math.min(n, saldoAmbiente, saldo - c.total * GUARDA)
	elseif clase == FxFondo.OTROS then
		da = math.min(n, saldo - c.total * GUARDA)
	else
		da = math.min(n, math.max(saldo, 1)) -- lo tuyo siempre deja algo a la vista
	end
	da = math.max(math.floor(da), 0)
	saldo -= da
	if clase == FxFondo.AMBIENTE then
		saldoAmbiente -= da
	end
	return da
end

local function rellena(dt: number)
	local c = cupo()
	saldo = math.min(saldo + c.total * dt, c.total)
	saldoAmbiente = math.min(saldoAmbiente + c.ambiente * dt, c.ambiente)
end

-- ¿Se vería algo aquí? Ni lejos ni a la espalda de la cámara.
function FxFondo.seVe(posicion: Vector3, clase: number?, alcance: number?): boolean
	local camara = workspace.CurrentCamera
	if not camara then
		return true
	end
	local cf = camara.CFrame
	local d = posicion - cf.Position
	local lejos = d.Magnitude
	if lejos > (alcance or if clase == FxFondo.MIO or clase == nil then ALCANCE else RockFeel.limits().others) then
		return false
	end
	return lejos < CERCA or d:Dot(cf.LookVector) > -4
end

function FxFondo.distancia(posicion: Vector3): number
	local camara = workspace.CurrentCamera
	return if camara then (camara.CFrame.Position - posicion).Magnitude else 0
end

------------------------------------------------------------------ PARTÍCULAS
type Surtidor = { at: Attachment, emisor: ParticleEmitter, clave: number, libre: number, cuadro: number, sitio: Vector3?, ritmo: number, abre: number }
-- sitio = resumen de dónde, hacia dónde y cómo sale. Lo que se pide a un emisor sale al dibujar el fotograma: si se
-- moviera dos veces en el mismo, las dos tandas saldrían del último sitio.
local fondos: { [string]: { Surtidor } } = {}

local function secuencia(pares: { number }, por: number): NumberSequence
	local puntos = {}
	for i = 1, #pares, 2 do
		table.insert(puntos, NumberSequenceKeypoint.new(pares[i], pares[i + 1] * por))
	end
	return NumberSequence.new(puntos)
end

-- Un emisor de esa capa, apagado (Rate = 0). Lo usan también las auras y el agua, que lo dejan encendido.
function FxFondo.emisor(nombre: string, padre: Instance): ParticleEmitter
	local capa = FxPaleta.CAPAS[nombre]
	local e = Instance.new("ParticleEmitter")
	e.Name = nombre
	e.Rate = 0
	e.Texture = capa.Texture
	e.LightEmission = capa.LightEmission or 0
	e.LightInfluence = capa.LightInfluence or 0
	e.Brightness = capa.Brightness or 1
	e.Drag = capa.Drag or 0
	e.Acceleration = capa.Acceleration or Vector3.zero
	e.ZOffset = capa.ZOffset or 0
	e.Transparency = secuencia(capa.alfa, 1)
	e.Lifetime = NumberRange.new(capa.vida[1], capa.vida[2])
	e.Speed = NumberRange.new(capa.ritmo[1], capa.ritmo[2])
	e.SpreadAngle = Vector2.new(capa.abre, capa.abre)
	e.EmissionDirection = Enum.NormalId.Front
	if capa.traza then
		e.Orientation = Enum.ParticleOrientation.VelocityParallel
		e.Squash = secuencia(capa.aplasta, 1)
	elseif capa.plana then
		e.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	end
	if capa.vueltas then
		e.Rotation = NumberRange.new(0, 360)
	elseif capa.giro then
		e.Rotation = NumberRange.new(-22, 22)
	end
	if capa.giro then
		e.RotSpeed = NumberRange.new(if capa.sola then capa.giro * 0.5 else -capa.giro, capa.giro)
	end
	e.Parent = padre
	return e
end

-- Color y talla de un emisor. Solo se llama cuando no le quedan partículas vivas.
function FxFondo.viste(e: ParticleEmitter, nombre: string, color: Color3, talla: number)
	local capa = FxPaleta.CAPAS[nombre]
	e.Color = if capa.nace then ColorSequence.new(color:Lerp(BLANCO, capa.nace), color) else ColorSequence.new(color)
	e.Size = secuencia(capa.tamano, talla)
end

local function nuevo(nombre: string): Surtidor
	local at = Instance.new("Attachment")
	at.Name = "Fx"
	at.Parent = workspace.Terrain
	local capa = FxPaleta.CAPAS[nombre]
	return { at = at, emisor = FxFondo.emisor(nombre, at), clave = -1, libre = 0, cuadro = -1, sitio = nil, ritmo = 1, abre = capa.abre }
end

local function indiceTalla(talla: number): number
	local mejor, falta = 3, math.huge
	for i, t in TALLAS do
		local d = math.abs(t - talla)
		if d < falta then
			mejor, falta = i, d
		end
	end
	return mejor
end

local function claveDe(color: Color3, talla: number): number
	return ((math.floor(color.R * 31 + 0.5) * 32 + math.floor(color.G * 31 + 0.5)) * 32 + math.floor(color.B * 31 + 0.5)) * 8 + talla
end

local function coge(nombre: string, clave: number, sitio: Vector3, clase: number?): Surtidor?
	local lista = fondos[nombre]
	if not lista then
		lista = {}
		fondos[nombre] = lista
	end
	local vacio: Surtidor?, viejo: Surtidor? = nil, nil
	for i, s in lista do
		if not s.at.Parent then -- alguien lo ha borrado: se repone
			s = nuevo(nombre)
			lista[i] = s
		end
		local usado = s.cuadro == cuadro and s.sitio ~= nil and (s.sitio - sitio).Magnitude > 0.05
		if not usado then
			if s.clave == clave then
				return s
			elseif s.libre <= ahora then
				vacio = vacio or s
			elseif not viejo or s.libre < viejo.libre then
				viejo = s
			end
		end
	end
	if vacio then
		return vacio
	elseif #lista < FxPaleta.CAPAS[nombre].copias then
		local s = nuevo(nombre)
		table.insert(lista, s)
		return s
	elseif viejo and clase ~= FxFondo.AMBIENTE and viejo.libre - ahora < FxPaleta.CAPAS[nombre].vida[2] * (if clase == FxFondo.OTROS then 0.2 else 0.45) then
		return viejo -- casi vacío: lo que le queda cambia de color ya apagándose
	end
	return nil
end

-- Suelta un puñado. `direccion` es hacia dónde sale (nil = arriba); en las capas planas, hacia dónde mira.
-- `cuantas` se escala con la calidad; las capas de un solo dibujo sueltan siempre uno.
function FxFondo.emite(nombre: string, posicion: Vector3, direccion: Vector3?, color: Color3, cuantas: number, clase: number?, talla: number?, ritmo: number?, abre: number?): number
	local capa = FxPaleta.CAPAS[nombre]
	if capa and capa.suave and RockFeel.reducedFlashes() then -- lo que da un golpe de luz tiene su versión tranquila
		nombre = capa.suave
		capa = FxPaleta.CAPAS[nombre]
	end
	if not capa or cuantas <= 0 or not FxFondo.seVe(posicion, clase) or capa.barre and RockFeel.reducedMotion() then
		return 0
	end
	local t = indiceTalla(talla or 1)
	local clave = claveDe(color, t)
	local empuje = (ritmo or 1) * (if capa.plana then 1 else math.sqrt(TALLAS[t]))
	local cono = abre or capa.abre
	local hacia = if direccion and direccion.Magnitude > 0.01 then direccion.Unit else Vector3.yAxis
	local sitio = posicion + hacia * 0.5 + Vector3.new(empuje * 0.3, cono * 0.003, 0)
	local s = coge(nombre, clave, sitio, clase)
	if not s then
		return 0
	end
	local n = FxFondo.pide(if capa.sola then 1 else RockFeel.count(cuantas), clase)
	if n <= 0 then
		return 0
	end
	local e = s.emisor
	if s.clave ~= clave then
		s.clave = clave
		FxFondo.viste(e, nombre, color, TALLAS[t])
	end
	if math.abs(s.ritmo - empuje) > 0.01 then
		s.ritmo = empuje
		e.Speed = NumberRange.new(capa.ritmo[1] * empuje, capa.ritmo[2] * empuje)
	end
	if s.abre ~= cono then
		s.abre = cono
		e.SpreadAngle = Vector2.new(cono, cono)
	end
	s.at.WorldCFrame = FxFondo.mira(posicion, hacia)
	s.cuadro, s.sitio = cuadro, sitio
	s.libre = ahora + capa.vida[2]
	e:Emit(n)
	return n
end

------------------------------------------------------------------ HACES
export type Haz = { a: Attachment, b: Attachment, haz: Beam, puesto: boolean }
local haces: { Haz } = {}
local puestos = 0

local function hazNuevo(): Haz
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Name, b.Name = "FxA", "FxB"
	a.Parent, b.Parent = workspace.Terrain, workspace.Terrain
	local haz = Instance.new("Beam")
	haz.Name = "Fx"
	haz.Enabled = false
	haz.Attachment0, haz.Attachment1 = a, b
	haz.Parent = a
	return { a = a, b = b, haz = haz, puesto = false }
end

-- Presta un haz recién lavado, o nil si no queda ninguno. Siempre mira a la cámara. Hay que devolverlo (deja).
function FxFondo.haz(clase: number?): Haz?
	local tope = cupo().haces
	if puestos >= (if clase == FxFondo.MIO or clase == nil then tope else tope * 0.6) then
		return nil
	end
	local elegido: Haz? = nil
	for i, h in haces do
		if not h.puesto then
			if not h.a.Parent or not h.b.Parent then
				h = hazNuevo()
				haces[i] = h
			end
			elegido = h
			break
		end
	end
	if not elegido then
		elegido = hazNuevo()
		table.insert(haces, elegido :: Haz)
	end
	local h = elegido :: Haz
	local haz = h.haz
	h.puesto = true
	puestos += 1
	haz.FaceCamera = true
	haz.Segments = 1
	haz.CurveSize0, haz.CurveSize1 = 0, 0
	haz.LightInfluence, haz.LightEmission, haz.Brightness = 0, 1, 1
	haz.Texture, haz.TextureSpeed, haz.ZOffset = "", 0, 0.2
	haz.Transparency = NumberSequence.new(0)
	haz.Enabled = true
	return h
end

function FxFondo.deja(h: Haz)
	if h.puesto then
		h.puesto = false
		puestos -= 1
		h.haz.Enabled = false
	end
end

------------------------------------------------------------------ TIEMPO
type Turno = { cuando: number, fn: (...any) -> (), datos: { any } }
type Paso = { nace: number, dura: number, fn: (number, number) -> (), fin: (() -> ())? }
local turnos: { Turno } = {}
local pasos: { Paso } = {}
local bucles: { { nombre: string, fn: (number, number) -> () } } = {}
local avisados: { [any]: boolean } = {}

-- Un efecto que falla no puede parar a los demás: se avisa una vez y se sigue.
local function prueba(fn: any, ...)
	local bien, problema = pcall(fn, ...)
	if not bien and not avisados[fn] then
		avisados[fn] = true
		warn("[Fx]", problema)
	end
	return bien
end

function FxFondo.luego(espera: number, fn: (...any) -> (), ...)
	table.insert(turnos, { cuando = ahora + espera, fn = fn, datos = { ... } })
end

-- fn(u, dt) en cada fotograma, con u de 0 a 1 durante `dura` segundos; al acabar, fin().
function FxFondo.anima(dura: number, fn: (number, number) -> (), fin: (() -> ())?)
	table.insert(pasos, { nace = ahora, dura = math.max(dura, 0.01), fn = fn, fin = fin })
end

function FxFondo.cada(nombre: string, fn: (number, number) -> ())
	table.insert(bucles, { nombre = nombre, fn = fn })
end

function FxFondo.ahora(): number
	return ahora
end

------------------------------------------------------------------ LUCES
type Foco = { at: Attachment, luz: PointLight, nace: number, dura: number, brillo: number }
local focos: { Foco } = {}

function FxFondo.luz(posicion: Vector3, color: Color3, brillo: number, radio: number, dura: number)
	if RockFeel.reducedFlashes() or not FxFondo.seVe(posicion, FxFondo.MIO, 90) then
		return
	end
	local elegido: Foco? = nil
	for i = 1, cupo().luces do
		local f = focos[i]
		if not f or not f.at.Parent then
			local at = Instance.new("Attachment")
			at.Name = "FxLuz"
			at.Parent = workspace.Terrain
			local luz = Instance.new("PointLight")
			luz.Shadows = false
			luz.Enabled = false
			luz.Parent = at
			f = { at = at, luz = luz, nace = -10, dura = 1, brillo = 0 }
			focos[i] = f
		end
		if not elegido or f.nace + f.dura < elegido.nace + elegido.dura then
			elegido = f
		end
	end
	local f = elegido :: Foco
	f.at.WorldPosition = posicion
	f.nace, f.dura, f.brillo = ahora, dura, brillo
	f.luz.Color, f.luz.Range, f.luz.Brightness = color, math.min(radio, 26), brillo
	f.luz.Enabled = true
end

local function apagaLuces()
	for _, f in focos do
		if f.luz.Enabled then
			local u = (ahora - f.nace) / f.dura
			if u >= 1 then
				f.luz.Enabled = false
			else
				f.luz.Brightness = f.brillo * (1 - u) ^ 2
			end
		end
	end
end

------------------------------------------------------------------ DIBUJOS CON HACES
-- Columna de luz: se abre de golpe, aguanta y se cierra afinándose.
function FxFondo.columna(pie: Vector3, color: Color3, alto: number, ancho: number, dura: number, clase: number?)
	if not FxFondo.seVe(pie, clase, 200) then
		return
	end
	local fuera, dentro = FxFondo.haz(clase), FxFondo.haz(clase)
	local suave = RockFeel.reducedFlashes()
	for i, h in { fuera, dentro } do
		h.a.WorldPosition = pie - Vector3.yAxis * alto * 0.3 -- el corazón de la luz queda a ras de suelo
		h.b.WorldPosition = pie + Vector3.yAxis * alto
		h.haz.Texture = FxPaleta.TEXTURAS.luz
		h.haz.TextureMode = Enum.TextureMode.Stretch
		h.haz.TextureLength = 1
		h.haz.Color = ColorSequence.new(if i == 1 then color else color:Lerp(BLANCO, 0.6))
		h.haz.Brightness = if suave then 0.7 elseif i == 1 then 1.6 else 2.4
		h.haz.Transparency = NumberSequence.new(if suave then 0.45 elseif i == 1 then 0.2 else 0)
		h.haz.Width0, h.haz.Width1 = 0, 0
	end
	FxFondo.anima(dura, function(u)
		local abre = math.min(u / (if suave then 0.3 else 0.1), 1)
		local cierra = math.clamp((1 - u) / 0.55, 0, 1)
		local w = ancho * (1 - (1 - abre) ^ 3) * cierra * cierra
		if fuera then
			fuera.haz.Width0, fuera.haz.Width1 = w * 2.4, w * 1.5
		end
		if dentro then
			dentro.haz.Width0, dentro.haz.Width1 = w * 0.8, w * 0.35
		end
	end, function()
		for _, h in { fuera, dentro } do
			FxFondo.deja(h)
		end
	end)
end

-- Arco eléctrico entre dos puntos. Tiembla dos veces y se afina; con «reducir destellos», un trazo quieto y tenue.
function FxFondo.rayo(desde: Vector3, hasta: Vector3, color: Color3, ancho: number?, dura: number?, clase: number?)
	if not FxFondo.seVe((desde + hasta) / 2, clase, 160) then
		return
	end
	local suave = RockFeel.reducedFlashes()
	local tramos = if RockFeel.tier() == 1 then 3 else 5
	local lista = {}
	for _ = 1, tramos do
		local h = FxFondo.haz(clase)
		if not h then
			break
		end
		h.haz.Color = ColorSequence.new(color:Lerp(BLANCO, if suave then 0.1 else 0.55))
		h.haz.Brightness = if suave then 0.8 else 2.6
		table.insert(lista, h)
	end
	if #lista == 0 then
		return
	end
	local largo = (hasta - desde).Magnitude
	local grueso, visto = ancho or 0.22, -1
	FxFondo.anima(dura or 0.2, function(u)
		local fase = if suave then 0 else math.floor(u * 3)
		if fase ~= visto then
			visto = fase
			local previo = desde
			for i, h in lista do
				local punto = desde:Lerp(hasta, i / #lista)
				if i < #lista then
					punto += azar:NextUnitVector() * largo * 0.09
				end
				h.a.WorldPosition, h.b.WorldPosition = previo, punto
				previo = punto
			end
		end
		local w = grueso * (1 - u) ^ 0.7
		for _, h in lista do
			h.haz.Width0, h.haz.Width1 = w, w
		end
	end, function()
		for _, h in lista do
			FxFondo.deja(h)
		end
	end)
end

------------------------------------------------------------------ SUELO
local filtro = RaycastParams.new()
filtro.FilterType = Enum.RaycastFilterType.Exclude
filtro.RespectCanCollide = true
local filtroAt = -10

-- Altura del suelo bajo un punto, sin contar rocas ni personajes. Sale de medio stud por encima: no choca con el techo.
function FxFondo.suelo(posicion: Vector3, falta: number?): number
	if os.clock() - filtroAt > 1 then -- la lista de rocas se rehace como mucho una vez por segundo
		filtroAt = os.clock()
		local fuera: { Instance } = CollectionService:GetTagged("Rock")
		for _, otro in Players:GetPlayers() do
			if otro.Character then
				table.insert(fuera, otro.Character)
			end
		end
		filtro.FilterDescendantsInstances = fuera
	end
	local toca = workspace:Raycast(posicion + Vector3.new(0, 0.5, 0), Vector3.new(0, -26, 0), filtro)
	return if toca then toca.Position.Y else posicion.Y - (falta or 4)
end

------------------------------------------------------------------ PIEZAS SUELTAS
local carpeta: Folder? = nil
function FxFondo.carpeta(): Folder
	if not carpeta or not carpeta.Parent then
		local nueva = Instance.new("Folder")
		nueva.Name = "MineFx"
		nueva.Parent = workspace
		carpeta = nueva
	end
	return carpeta :: Folder
end

-- Deja una pieza lista para dibujar: ni choca, ni se clica, ni da sombra.
function FxFondo.pieza(p: BasePart): BasePart
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = false, false, false
	p.CastShadow = false
	p.CFrame = FUERA
	p.Parent = FxFondo.carpeta()
	return p
end
FxFondo.FUERA = FUERA

------------------------------------------------------------------ BUCLE
local function paso(dt: number)
	debug.profilebegin("Fx")
	dt = math.min(dt, 0.1)
	cuadro += 1
	ahora += dt
	rellena(dt)
	if #turnos > 0 then
		-- Se sacan antes de llamar: un turno puede pedir otro.
		local tocan: { Turno }? = nil
		for i = #turnos, 1, -1 do
			if turnos[i].cuando <= ahora then
				tocan = tocan or {}
				table.insert(tocan :: { Turno }, table.remove(turnos, i) :: Turno)
			end
		end
		if tocan then
			table.sort(tocan, function(a, b)
				return a.cuando < b.cuando
			end)
			for _, t in tocan do
				prueba(t.fn, table.unpack(t.datos))
			end
		end
	end
	for i = #pasos, 1, -1 do
		local p = pasos[i]
		local u = math.min((ahora - p.nace) / p.dura, 1)
		local bien = prueba(p.fn, u, dt)
		if u >= 1 or not bien then
			table.remove(pasos, i)
			if p.fin then
				prueba(p.fin)
			end
		end
	end
	for _, b in bucles do
		prueba(b.fn, dt, ahora)
	end
	apagaLuces()
	debug.profileend()
end
FxFondo.paso = paso

-- Lo que hay en uso (para las pruebas y para mirar el gasto en Studio).
function FxFondo.gasto()
	local emisores = 0
	for _, lista in fondos do
		emisores += #lista
	end
	return { emisores = emisores, haces = #haces, hacesPuestos = puestos, luces = #focos, turnos = #turnos, pasos = #pasos, saldo = saldo, saldoAmbiente = saldoAmbiente }
end

local empezado = false
function FxFondo.start()
	if empezado then
		return
	end
	empezado = true
	RunService.RenderStepped:Connect(paso)
	-- Las reservas se llenan poco a poco mientras carga el juego: el primer golpe ya las encuentra hechas.
	task.spawn(function()
		for nombre, capa in FxPaleta.CAPAS do
			fondos[nombre] = fondos[nombre] or {}
			for _ = #fondos[nombre] + 1, capa.copias do
				table.insert(fondos[nombre], nuevo(nombre))
			end
			task.wait()
		end
		for _ = #haces + 1, FxFondo.CUPO[1].haces do
			table.insert(haces, hazNuevo())
		end
	end)
end

return FxFondo
