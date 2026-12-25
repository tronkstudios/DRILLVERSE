-- La pantalla en la que se taladra la Geoda Mecánica. La llama GachaController (contrato en INTERFAZ.md, apartado 4):
--   local e = Escena.abrir(capa, { coleccion, corta, recuperado, alVer, alCerrar })
--   e.resultado(recibo, estado)  e.fallo(texto)  e.espera(texto)  e.saltar()  e.viva()  e.destruir()
-- Empieza antes de saber el premio: hasta que llega la respuesta solo se taladra. Nada se inventa ni se insinúa.
--
--   1. El taladro del jugador entra y se clava en la roca.
--   2. Se encienden las grietas, siempre al mismo ritmo. Cuántas aguanta sale del premio DE VERDAD (tabla GRIETAS):
--      si tarda más, es mejor. No hay grietas de adorno ni amagos.
--   3. Dos golpes sordos contestan desde dentro y el taladro se retira.
--   4. La broca dorada asoma por la boca de amatista, la roca se abre en dos y sale saltando el robot.
--   5. Meca (excepcional): se apaga todo, dos ojos, tres golpes que hinchan la roca y revienta entera.
--   6. La tarjeta del premio (GeodaCarta).
-- Todo lo que se ve en 3D lo coloca Montaje:colocar(a, b), solo con el tiempo: a = s desde que empieza, b = s desde que
-- se sabe el premio. Así pruebas/visor/apertura.js dibuja cualquier momento con el mismo código.
-- Con movimiento reducido pasan las mismas cosas, con fundidos: sin temblor, sin saltos de cámara y sin fogonazo.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Geo = require(Shared.GeodaModelo)
local Talla = require(Shared.Talla)
local Controles = require(script.Parent.Controles)
local EscenaRobot = require(script.Parent.EscenaRobot)
local GeodaCarta = require(script.Parent.GeodaCarta)
local GeodaLuz = require(script.Parent.GeodaLuz)
local GeodaSound = require(script.Parent.GeodaSound)
local RockFeel = require(script.Parent.RockFeel)
local UiKit = require(script.Parent.UiKit)

local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local sin, cos, clamp, PI = math.sin, math.cos, math.clamp, math.pi
local WHITE = Color3.new(1, 1, 1)
local ORO, ORO2 = RGB(255, 200, 66), RGB(255, 236, 150)

local Escena = {}

------------------------------------------------------------------ AJUSTES
-- Grietas que aguanta la piedra, de menos a más según lo que vale el premio. robot: por orden de rareza.
local GRIETAS = { mejora = 2, guardado = 2, luchador = 6, meca = 6, robot = { 3, 3, 3, 4, 5, 5 } }
local GUARDA = 0.35 -- s sin hacer caso a SALTAR: el toque que abrió la geoda no se la salta
local DOBLE = 0.45 -- s entre dos toques para que cuenten como saltar
local FOV = 36
local TAN = math.tan(math.rad(FOV / 2))
local SUELO = -(Geo.ASIENTO or Geo.RADIUS) -- lo alto del pedestal; el centro de la roca es el origen
local LEJOS = C(0, -900, 0) -- donde esperan las piezas que ahora no se ven: así ya están cargadas
local ROBOT, LUCHADOR, MECA = 4.6, 5, 0.74 -- studs y, para el meca, escala
local RUMBO = V(-0.85, -0.2, 0.49).Unit -- hacia dónde empuja el taladro del jugador: entra por la izquierda de quien mira

-- Cuánto dura cada parte, en segundos: { primera vez, versión corta }
local DURA = {
	entra = { 0.45, 0.3 }, clava = { 0.15, 0 }, grieta = { 0.3, 0.12 },
	dentro = { 0.75, 0.3 }, punta = { 0.9, 0.45 }, abre = { 0.45, 0.3 }, cae = { GeodaSound.REMATE, GeodaSound.REMATE },
	ojos = { 0.9, 0.45 }, golpe = { 0.45, 0.25 }, calla = { 0.15, 0.05 }, alza = { GeodaSound.PASOS[2], GeodaSound.PASOS[2] },
	carta = { 0.2, 0.1 },
}

-- La línea de tiempo de una apertura. entra y contacto se cuentan desde el principio; el resto, desde que se sabe el premio.
function Escena.tiempos(datos, corta: boolean?)
	local function d(nombre)
		return DURA[nombre][if corta then 2 else 1]
	end
	local n = GRIETAS[datos.tipo] or 2
	if type(n) == "table" then
		n = n[datos.orden] or 3
	end
	local p = { grietas = n, paso = d("grieta"), entra = d("entra"), contacto = d("entra") + d("clava"), revienta = datos.tipo == "meca" }
	p.dentro = n * p.paso
	if p.revienta then
		p.ojos = p.dentro
		p.golpes, p.golpe = {}, d("golpe")
		for i = 1, 3 do
			p.golpes[i] = p.ojos + d("ojos") + (i - 1) * p.golpe
		end
		p.abre = p.golpes[3] + p.golpe + d("calla")
		p.cae = p.abre + d("alza")
	else
		p.punta = p.dentro + d("dentro")
		p.abre = p.punta + d("punta")
		p.abierta = p.abre + d("abre")
		p.cae = p.abre + d("cae")
	end
	p.carta = p.cae + d("carta")
	return p
end

------------------------------------------------------------------ CURVAS
local function tramo(t, desde, hasta) -- 0 antes de `desde`, 1 después de `hasta`
	return clamp((t - desde) / math.max(hasta - desde, 1e-3), 0, 1)
end
local function suave(u)
	u = clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end
local function rebote(u) -- llega, se pasa un poco y vuelve
	u = clamp(u, 0, 1) - 1
	return 1 + 2.7 * u * u * u + 1.7 * u * u
end
local function azar(i, semilla) -- siempre el mismo número para la misma pieza
	local x = sin(i * 127.1 + (semilla or 0) * 311.7) * 43758.5453
	return x - math.floor(x)
end

------------------------------------------------------------------ CÁMARA
-- Dónde ponerse para que quepan `ancho` x `alto` studs alrededor de `centro` en el hueco libre de la pantalla
-- (hueco = { x, y, w, h } de 0 a 1). El campo de visión de Roblox es vertical: en un móvil de pie hay que alejarse.
function Escena.toma(centro, ancho: number, alto: number, pantalla, hueco, giro: number, picado: number): CFrame
	local aspecto = pantalla.X / math.max(pantalla.Y, 1)
	local mitad = math.max(alto / (2 * hueco.h), ancho / (2 * hueco.w * aspecto))
	local desde = V(sin(giro) * cos(picado), sin(picado), -cos(giro) * cos(picado))
	local dx = (hueco.x + hueco.w / 2 - 0.5) * 2 * mitad * aspecto
	local dy = (0.5 - hueco.y - hueco.h / 2) * 2 * mitad
	return CFrame.lookAt(centro + desde * (mitad / TAN), centro) * C(-dx, -dy, 0)
end

local TODO = { x = 0.02, y = 0.1, w = 0.96, h = 0.74 } -- arriba va el título y abajo SALTAR
-- El hueco que deja la tarjeta.
function Escena.hueco(pantalla, dos: boolean?)
	local s = GeodaCarta.sitio(pantalla.X, pantalla.Y, dos)
	if s.lado == "derecha" then
		return { x = 0.01, y = 0.05, w = math.max(0.3, s.x / pantalla.X - 0.02), h = 0.9 }
	end
	return { x = 0.03, y = 0.04, w = 0.94, h = math.max(0.3, s.y / pantalla.Y - 0.06) }
end

------------------------------------------------------------------ EL MONTAJE EN 3D
local Montaje = {}
Montaje.__index = Montaje

-- Punto de la roca que toca una recta que viene de fuera. Las tallas no llegan a las esquinas de su caja.
local function toque(geoda, desde, rumbo)
	local cerca = math.huge
	for _, p in geoda:GetDescendants() do
		if p:IsA("BasePart") and p.Name == "Roca" then
			local o, d, h = p.CFrame:PointToObjectSpace(desde), p.CFrame:VectorToObjectSpace(rumbo), p.Size * 0.44
			local entra, sale = -math.huge, math.huge
			for _, eje in { "X", "Y", "Z" } do
				if math.abs(d[eje]) > 1e-6 then
					local x, y = (-h[eje] - o[eje]) / d[eje], (h[eje] - o[eje]) / d[eje]
					entra, sale = math.max(entra, math.min(x, y)), math.min(sale, math.max(x, y))
				elseif math.abs(o[eje]) > h[eje] then
					sale = -math.huge
				end
			end
			if sale > entra and entra > 0 then
				cerca = math.min(cerca, entra)
			end
		end
	end
	return desde + rumbo * (if cerca < math.huge then cerca else math.max(0, desde.Magnitude - 2))
end

local CINTAS, TRAMOS, ASTILLAS, TROZOS, RAYOS = 3, 10, 10, 16, 11

function Escena.montar(vista, coleccion: number, calma: boolean?)
	local self = setmetatable({ vista = vista, coleccion = coleccion, calma = calma == true, pantalla = Vector2.new(1280, 720), giro = 0 }, Montaje)
	self.camara = Instance.new("Camera")
	self.camara.FieldOfView = FOV
	self.camara.Parent = vista
	vista.CurrentCamera = self.camara

	self.pedestal = Geo.pedestal(coleccion)
	self.pedestal:PivotTo(C(0, SUELO - (Geo.ALTO_PEDESTAL or 0), 0))
	self.pedestal.Parent = vista
	self.geoda = Geo.geoda(coleccion)
	Geo.poner(self.geoda, C())
	self.geoda.Parent = vista
	self.punto = toque(self.geoda, V(0.75, 0.25, -1.15) - RUMBO * 12, RUMBO)
	self.ataque, self.dorada = Geo.broca("ataque"), Geo.broca("dorada")
	Geo.girar(self.ataque, LEJOS, 0)
	Geo.girar(self.dorada, LEJOS, 0)
	self.ataque.Parent, self.dorada.Parent = vista, vista

	-- Piezas que se usan una y otra vez; ninguna se crea mientras se mueve.
	local function suelta(nombre, estilo, talla, color, neon)
		return Talla.shape(vista, nombre, estilo, talla, LEJOS, color, if neon then Enum.Material.Neon else nil)
	end
	self.astillas, self.trozos = Geo.esquirlas(coleccion, ASTILLAS), Geo.esquirlas(coleccion, TROZOS)
	for i, p in self.astillas do
		p.Size *= 0.42
		p.CFrame = LEJOS
		p.Parent = vista
	end
	for _, p in self.trozos do
		p.CFrame = LEJOS
		p.Parent = vista
	end
	self.cintas = {}
	for c = 1, CINTAS do
		self.cintas[c] = {}
		for i = 1, TRAMOS do
			self.cintas[c][i] = Geo.part(vista, "Cinta", V(0.3, 0.06, 0.8), LEJOS, ORO:Lerp(ORO2, (i % 3) / 3), true)
		end
	end
	self.estrellas = {}
	for i = 1, 2 do -- cuatro puntas: dos diamantes finos cruzados
		self.estrellas[i] = { suelta("Estrella", "Diamante", V(0.3, 1.7, 0.16), ORO2, true), suelta("Estrella", "Diamante", V(0.3, 1.7, 0.16), ORO2, true) }
	end
	self.rayos = {}
	for i = 1, RAYOS do -- astillas de luz: saltan alrededor de la broca dorada y luego arden al pie del premio
		self.rayos[i] = suelta("Rayo", "Diamante", V(0.2, 1, 0.08), ORO:Lerp(ORO2, azar(i, 9)), true)
	end
	local dentro = self.geoda:FindFirstChild("Dentro")
	self.nucleo, self.cian = dentro and dentro:FindFirstChild("Nucleo"), dentro and dentro:FindFirstChild("Broca")
	self:mirar(Vector2.new(1280, 720))
	return self
end

-- Cambia el tamaño de pantalla: se recalculan las tomas de cámara.
function Montaje:mirar(pantalla)
	self.pantalla = pantalla
	local tumbada = pantalla.X > pantalla.Y * 1.15
	local dos = self.datos and self.datos.accion ~= nil
	local libre = Escena.hueco(pantalla, dos)
	local meca = self.datos and self.datos.tipo == "meca"
	self.tomas = {
		lejos = Escena.toma(V(0.5, -0.75, 0), if tumbada then 9.5 else 7.2, 8.2, pantalla, TODO, 0.12, 0.14),
		cerca = Escena.toma(V(0, -0.3, 0), if tumbada then 7 else 6, 6.6, pantalla, TODO, 0.05, 0.1),
		abierta = if meca then Escena.toma(V(0, 1.4, 0), if tumbada then 13 else 9, 11.5, pantalla, TODO, 0.1, 0.05)
			else Escena.toma(V(0, 0.2, 0), if tumbada then 10 else 7, 8.8, pantalla, TODO, -0.06, 0.12),
		premio = if meca then Escena.toma(V(0, 1.2, 0), if tumbada then 9.6 else 8.6, 10.2, pantalla, libre, 0.12, 0.04)
			else Escena.toma(V(0, 0.15, 0), if tumbada then 7.2 else 6.2, 7, pantalla, libre, -0.05, 0.08),
	}
end

-- Ya se sabe el premio: se monta lo que sale (lejos, para que esté cargado cuando haga falta).
function Montaje:premio(datos, plan)
	self.datos, self.plan = datos, plan
	self.tinte = datos.tinte or ORO
	self:mirar(self.pantalla)
	if datos.tipo == "meca" then
		local ficha, modelos = nil, nil
		pcall(function()
			ficha = require(Shared.Config.GeodaMecas).def(datos.meca)
			modelos = require(Shared.Mecha.MecaModelos)
		end)
		if ficha and modelos then
			self.meca = modelos.construir(ficha, { escala = MECA })
			self.posturas = modelos
			modelos.postura(self.meca, "revienta", 0, true)
		elseif ficha then
			self.meca = require(Shared.MechaModels).mecha(ficha, MECA)
		end
		if self.meca then
			self.meca:PivotTo(LEJOS)
			self.meca.Parent = self.vista
		end
		self.tono, self.tono2 = datos.tinte or ORO, ficha and ficha.main or RGB(200, 60, 90)
		-- Dos ojos en la boca de la roca: los hay porque el meca está dentro de verdad.
		self.ojos = {}
		for _, lado in { -1, 1 } do
			local ojo = Talla.shape(self.vista, "Ojo", "Bisel", V(0.62, 0.26, 0.16), LEJOS, self.tono:Lerp(WHITE, 0.35), Enum.Material.Neon)
			self.ojos[lado] = ojo
		end
		return
	end
	self.tono, self.tono2 = ORO, self.tinte
	for c, tramos in self.cintas do -- la rareza de verdad da el color de una de las tres cintas
		if c == 2 then
			for i, p in tramos do
				p.Color = self.tinte:Lerp(WHITE, 0.15 + (i % 3) * 0.12)
			end
		end
	end
	local actor
	if datos.tipo == "robot" then
		actor = EscenaRobot.new(datos.robot, ROBOT)
	elseif datos.tipo == "luchador" then
		local Brainbots, Modelos = require(Shared.Config.Brainbots), require(Shared.BrainbotModels)
		actor = EscenaRobot.new(Modelos.build(Brainbots.byId[datos.luchador], false, true), LUCHADOR)
	else
		self.objeto = self:cosa(datos)
		self.objeto:PivotTo(LEJOS)
		self.objeto.Parent = self.vista
		return
	end
	self.actor = actor
	actor:place(LEJOS, {}, 0)
	actor.model.Parent = self.vista
end

-- Recibos antiguos: una mejora de 60 s o unas tuercas. Y si el premio no se conoce, un cristal.
function Montaje:cosa(datos)
	local m = Instance.new("Model")
	m.WorldPivot = C()
	local r = datos.mejora
	if r and r.nuts then
		Talla.shape(m, "Tuerca", "Aro", V(3.2, 3.2, 1.15), C(), ORO)
		for j = 0, 5 do
			Talla.shape(m, "Reborde", "Bisel", V(1.58, 0.63, 1.19), A(0, 0, j * PI / 3) * C(0, 1.26, 0), RGB(239, 151, 35))
		end
	elseif r and r.id == "speed" then
		local b = Geo.broca("dorada")
		b:PivotTo(C(0, 1.7, 0) * A(PI / 2, 0, 0))
		b.Parent = m
	else
		for i, s in { { 0, 0.2, 2.5, 0 }, { -0.75, -0.25, 1.7, 0.45 }, { 0.75, -0.2, 1.8, -0.42 } } do
			Talla.shape(m, "Cristal", "Cristal", V(0.97, s[3] * 1.18, 0.99), C(s[1], s[2], 0) * A(0, i, s[4]), ({ RGB(80, 230, 255), RGB(180, 120, 255), RGB(120, 240, 150) })[i])
		end
		Talla.shape(m, "Roca", "Roca", V(2.8, 0.91, 1.9), C(0, -1.25, 0), RGB(84, 66, 130))
	end
	return m
end

------------------------------------------------ piezas sueltas
-- Astillas del contacto: cada una sale, cae y vuelve a salir mientras la broca muerda.
function Montaje:soltarAstillas(t, viva)
	for i, p in self.astillas do
		local edad = t * 2.3 + i / ASTILLAS
		if not viva or edad < 1 then
			p.CFrame = LEJOS
			continue
		end
		local vuelta, u = math.floor(edad), edad % 1
		local s = u * 0.43
		local sale = V(0.9 + azar(i, vuelta) * 1.4, azar(i, vuelta + 7) * 2 - 0.5, -0.9 - azar(i, vuelta + 3)) * (3.2 + azar(i, vuelta + 1) * 2.6)
		p.CFrame = C(self.punto + sale * s - V(0, 11 * s * s, 0)) * A(edad * 9, edad * 7 + i, 0)
	end
end

-- Trozos grandes al abrirse: salen del centro hacia arriba y a los lados, y caen fuera de la vista.
function Montaje:soltarTrozos(s)
	for i, p in self.trozos do
		if s <= 0 or s > 1.5 then
			p.CFrame = LEJOS
			continue
		end
		local a = i / TROZOS * PI * 2 + azar(i) * 0.5
		local v = 6 + azar(i, 2) * 6
		p.CFrame = C(sin(a) * (0.8 + v * s), 0.2 + (3.4 + azar(i, 3) * 6) * s - 9 * s * s, -0.6 + cos(a) * v * s * 0.35) * A(s * (5 + i % 4), s * 6 + i, s * 3)
	end
end

-- Tres medias lunas de luz, como en el dibujo de referencia: una por los pies, otra que sube por la izquierda y rodea la
-- espalda, y otra alrededor del taladro en alto. Ninguna cruza la cara. k: cuánto se ha dibujado; alto: tamaño del premio.
local FORMA = { -- centro x, altura (de 0 a 1 del premio), radio, inclinación, ángulo donde empieza, lo que recorre, ancho
	{ 0, 0.1, 3.1, 0.35, -1.3, 2.5, 0.4 },
	{ 0, 0.52, 2.9, 0.75, 1.0, 2.7, 0.42 },
	{ -1.15, 1.02, 1.35, 0.3, -2.6, 3.6, 0.34 },
}
function Montaje:rizarCintas(k, t, alto)
	for c, tramos in self.cintas do
		local f = FORMA[c]
		local vaiven = if self.calma then 0 else 0.16 * sin(t * 0.9 + c * 2) - 2.2 * (1 - k) ^ 2
		local function punto(u)
			local a = f[5] + f[6] * u + vaiven
			local radio = f[3] * alto ^ 0.8
			return V(f[1] * alto + sin(a) * radio, SUELO + (f[2] * 4.7 - f[4] * cos(a)) * alto, -cos(a) * radio * 0.8)
		end
		for i, p in tramos do
			local u0, u1 = (i - 1) / TRAMOS, i / TRAMOS
			if u0 >= k then
				p.CFrame = LEJOS
				continue
			end
			local de, a = punto(u0), punto(math.min(u1, k))
			local medio = (de + a) / 2
			p.Size = V(0.04 + f[7] * alto ^ 0.4 * sin(PI * (u0 + u1) / 2) ^ 1.3, 0.05, (a - de).Magnitude + 0.08)
			p.CFrame = CFrame.lookAt(medio, a, V(medio.X - f[1] * alto, 0, medio.Z))
		end
	end
end

function Montaje:encenderEstrellas(k, t, alto)
	for i, par in self.estrellas do
		local late = if self.calma then 1 else 0.82 + 0.18 * sin(t * (3.1 + i) + i * 2)
		local s = math.max(0, k * late * (if i == 1 then 1 else 0.62))
		local at = if s > 0.02 then self.tomas.premio.Rotation + V(if i == 1 then -2.7 else -3.5, SUELO + (if i == 1 then 5.1 else 3.9) * alto, -0.9) else LEJOS
		for j, p in par do
			if s > 0.02 then
				p.Size = V(0.34 * s, 1.9 * s, 0.14 * s)
			end
			p.CFrame = at * A(0, 0, (j - 1) * PI / 2)
		end
	end
end

-- Chispas largas que salen de la boca con la broca dorada.
function Montaje:chispear(k, t)
	local boca = Geo.BOCA.Position
	for i, p in self.rayos do
		local u = (t * 2.6 + azar(i, 4)) % 1
		local largo = 1.5 * sin(PI * u) * k * (0.6 + azar(i, 5) * 0.7)
		if largo < 0.08 then
			p.CFrame = LEJOS
			continue
		end
		local giro = i / RAYOS * PI * 2 + azar(i, 6) * 0.4
		p.Size = V(0.07 + 0.09 * largo, largo, 0.06)
		p.CFrame = C(boca + V(-sin(giro), cos(giro), 0) * (0.75 + 1.7 * u) + V(0, 0, -0.9)) * A(0, 0, giro)
	end
end

-- Llamas de luz que nacen al pie del premio, por detrás: en abanico y de largos distintos.
function Montaje:arder(k, t, alto)
	for i, p in self.rayos do
		local largo = (1.5 + 1.9 * azar(i, 7)) * k * alto * (if self.calma then 1 else 0.88 + 0.12 * sin(t * (4 + i % 3) + i * 1.7))
		if largo < 0.08 then
			p.CFrame = LEJOS
			continue
		end
		local giro = ((i - 1) / (RAYOS - 1) - 0.5) * 2.5
		p.Size = V((0.2 + 0.16 * azar(i, 8)) * alto, largo, 0.08)
		p.CFrame = C(V(-sin(giro), cos(giro), 0) * (0.5 * alto + largo * 0.42) + V(0, SUELO + 0.1, 0.75)) * A(0, 0, giro)
	end
end

-- Las piezas de la roca, cada una con su sitio, para hincharla y reventarla. Se toma con la roca cerrada.
function Montaje:despiezar()
	if self.piezas then
		return
	end
	Geo.poner(self.geoda, C())
	self.piezas = {}
	for _, p in self.geoda:GetDescendants() do
		if p:IsA("BasePart") and not (p.Parent and p.Parent.Name == "Broca") and p.Name ~= "Nucleo" then
			local at = p.CFrame.Position
			local fuera = at - V(0, -1.2, 0.6)
			fuera = if fuera.Magnitude > 0.1 then fuera.Unit else V(0, 1, 0)
			table.insert(self.piezas, { p = p, cf = p.CFrame, fuera = V(fuera.X, fuera.Y, math.max(fuera.Z, -0.35)) })
		end
	end
	self:vaciar()
end

-- Se lleva la broca cian y su luz: donde estaban, está el premio.
function Montaje:vaciar()
	local dentro = self.geoda:FindFirstChild("Dentro")
	if dentro and dentro:GetPivot().Position.Y > -500 then
		dentro:PivotTo(LEJOS)
	end
end

------------------------------------------------ un instante
local PENUMBRA = { RGB(112, 110, 158), RGB(206, 198, 226) }
local CLARA = { RGB(150, 146, 182), RGB(255, 242, 220) }
local DORADA = { RGB(182, 168, 160), RGB(255, 236, 200) }
local APAGADA = { RGB(30, 27, 52), RGB(44, 38, 74) }

function Montaje:luces(de, a, k)
	self.vista.Ambient = de[1]:Lerp(a[1], k)
	self.vista.LightColor = de[2]:Lerp(a[2], k)
end

-- Coloca todo lo que se ve para el momento (a, b). dt solo mueve lo que gira por dentro del robot.
-- Devuelve lo que necesita la luz de la sala: tono, tono2, fuerza (0..1) y noche (0..1).
function Montaje:colocar(a: number, b: number?, dt: number, tranquila: number?)
	local plan, calma = self.plan, self.calma
	dt = dt or 0
	self.vista.LightDirection = V(0.5, -1.1, 0.8)
	if b and plan and plan.revienta then
		return self:colocarMeca(a, b, dt)
	end
	-- 1 y 2. El taladro se clava y la roca se agrieta.
	local entra = if plan then plan.entra else self.entra or 0.45
	local abre = if b and plan then b - plan.abre else -1
	local retira = if b and plan then tramo(b, plan.dentro, plan.dentro + 0.4) else suave(tranquila or 0)
	local llega = tramo(a, 0, entra)
	local clavado = llega >= 1 and retira <= 0
	local muerde = if clavado and not calma then 1 else 0
	local n, k, tiron = 0, 0, 0
	if b and plan then
		local g = b / plan.paso
		n = math.min(math.floor(g), plan.grietas)
		k = if n < plan.grietas then suave((g - n) * 1.7) else 0
		if n < plan.grietas and not calma then
			tiron = math.exp(-(g - n) * plan.paso * 13)
		end
	end
	local golpe = 0 -- lo de dentro contesta
	if b and plan and not calma then
		for i = 0, 1 do
			local s = b - plan.dentro - i * GeodaSound.DENTRO
			if s >= 0 then
				golpe += math.exp(-s * 12)
			end
		end
	end
	if abre < 0 or (calma and abre < 0) then
		local temblor = muerde * 0.016 + tiron * 0.05
		Geo.poner(self.geoda, C(sin(a * 71) * temblor - tiron * 0.05, golpe * 0.09, 0) * A(0, 0, sin(a * 59) * temblor * 0.5))
		Geo.grietas(self.geoda, n, k)
		local punta = if b and plan then tramo(b, plan.punta, plan.abre) else 0
		Geo.brillo(self.geoda, 0.8 + 0.12 * (n + k) + golpe * 0.9 + math.min(1, punta * 4) * 1.6)
		if punta <= 0 then
			Geo.girarDentro(self.geoda, a * 2.4)
		elseif self.cian then
			self.cian:PivotTo(LEJOS)
		end
		if self.nucleo then
			self.nucleo.Color = Geo.LIGHT:Lerp(ORO, math.min(1, punta * 5))
		end
	end
	local hunde = 0.2 + 0.08 * (n + k)
	local lejos = if llega < 1 then 7.5 * (1 - llega * llega) else 8.5 * suave(retira) - hunde * (1 - retira)
	if (a <= 0 and llega < 1) or retira >= 1 then
		Geo.girar(self.ataque, LEJOS, 0)
	else
		local at = self.punto - RUMBO * lejos + V(sin(a * 83), cos(a * 67), 0) * 0.022 * muerde
		Geo.girar(self.ataque, CFrame.lookAt(at, at + RUMBO), a * (if calma then 5 else 21))
	end
	self:soltarAstillas(a - entra, clavado and not calma)

	-- 3 y 4. La broca dorada asoma por la boca y la roca se abre.
	local t = self.tomas
	if not (b and plan) then
		self.camara.CFrame = t.lejos
		self:luces(PENUMBRA, CLARA, llega * 0.6)
		return ORO, Geo.LIGHT, 0.12 * llega, 0
	end
	local asoma = tramo(b, plan.punta, plan.abre)
	if asoma > 0 and abre < 0.5 then
		local sale = -0.5 + 2.5 * rebote(asoma * 1.25) + (if abre > 0 then abre * 26 else 0)
		Geo.girar(self.dorada, Geo.BOCA * C(0, 0, -sale), if calma then 0 else b * 24)
	else
		Geo.girar(self.dorada, LEJOS, 0)
	end
	local abierta = if abre < 0 then 0 elseif calma then 1 else rebote(abre / math.max(plan.abierta - plan.abre, 0.01))
	if abre >= 0 and (not self.quieta or abierta ~= self.quieta) then
		self.quieta = abierta
		Geo.grietas(self.geoda, 6, 0)
		Geo.brillo(self.geoda, 2.4)
		Geo.poner(self.geoda, C())
		Geo.abrir(self.geoda, clamp(abierta, 0, 1))
	end
	if abre >= 0 then
		self:vaciar()
	end
	if not calma then
		self:soltarTrozos(abre)
	end
	self:sacar(b, dt)

	-- Cintas, estrellas y luz del centro.
	local fiesta = if abre < 0 then 0 else suave(abre / 0.5)
	local queda = 1 - 0.45 * suave((b - plan.carta) / 1.2)
	self:rizarCintas(if calma then fiesta else suave(abre / 0.7), b, 1)
	self:encenderEstrellas(tramo(abre, 0.15, 0.45), b, 1)
	if abre >= 0 then
		self:arder(fiesta, b, 1)
	else
		self:chispear(if calma then 0 else tramo(b, plan.punta, plan.punta + 0.15), b)
	end

	-- Cámara: se acerca al agrietarse, se aparta al abrirse y acaba dejando sitio a la tarjeta.
	if calma then
		self.camara.CFrame = if abre < 0 then t.lejos else t.premio
	else
		local cam = t.lejos:Lerp(t.cerca, suave(b / math.max(plan.punta, 0.01)))
		cam = cam:Lerp(t.abierta, suave(tramo(b, plan.abre - 0.06, plan.abre + 0.3)))
		cam = cam:Lerp(t.premio, suave(tramo(b, plan.cae - 0.12, plan.cae + 0.5)))
		self.camara.CFrame = cam * C(0, golpe * 0.05 - tiron * 0.03, 0)
	end
	if abre < 0 then
		self:luces(PENUMBRA, CLARA, 0.6 + 0.4 * tramo(b, 0, plan.punta))
	else
		self:luces(CLARA, DORADA, fiesta)
	end
	return ORO, if abre < 0 then Geo.LIGHT else self.tinte, 0.15 + 0.1 * (n + k) / 6 + 0.75 * fiesta * queda, 0
end

-- El robot (o lo que sea) sale saltando con el taladro en alto, aterriza en el pedestal y celebra.
function Montaje:sacar(b, dt)
	local plan, calma = self.plan, self.calma
	local s = b - plan.abre
	if s < 0 then
		return
	end
	local dura = plan.cae - plan.abre
	local u = if calma then 1 else clamp(s / dura, 0, 1)
	local arco = 4 * u * (1 - u)
	local tras = math.max(0, b - plan.cae)
	local vaiven = if calma then 0 else sin(tras * 1.3) * 0.16 * suave(tras / 1.5)
	if self.objeto then
		self.objeto:PivotTo(C(0, SUELO + 2.4 + 1.5 * arco + (if calma then 0 else sin(tras * 2) * 0.12), -0.5) * A(0, (1 - u) * 4 + (if calma then 0.3 else tras * 0.9), 0))
		return
	end
	local actor = self.actor
	if not actor then
		return
	end
	local cae = if calma then 0 else math.exp(-tras * 9) * (if u >= 1 then 1 else 0) -- aplasta al tocar suelo
	actor:light(if calma then 1 else 0.3 + 0.7 * suave(s / 0.3))
	actor:eyes(if u >= 1 and tras < 1.8 then "happy" else "on")
	local cara = -0.26 + vaiven
	actor:place(C(0, SUELO + (if actor.flyer then 0.45 else 0.02) + 2.5 * arco + 0.35 * (1 - u), -0.5 - 0.7 * u) * A(0, cara + (1 - u) ^ 2 * 1.1, 0), {
		-- joy es lo que levanta el brazo: el taladro se queda en alto, como en la referencia.
		joy = u * (if calma then 0.75 else 0.76 + 0.08 * sin(tras * 2.3)), tuck = arco * 0.8, fold = clamp(1 - u * 3.5, 0, 1), squash = cae * 0.9,
		drill = if calma then 0 elseif u < 1 then 1 else 0.12 + 0.6 * (1 - suave((tras - 0.3) / 0.9)),
	}, if calma then 0 else dt)
end

-- El meca: apagón, ojos, tres golpes y revienta. La roca no se abre: se deshace.
function Montaje:colocarMeca(a, b, dt)
	local plan, calma, t = self.plan, self.calma, self.tomas
	local s = b - plan.abre
	local noche = suave(tramo(b, plan.ojos, plan.ojos + 0.3)) * (1 - suave(s / 0.25))
	local n = math.min(math.floor(b / plan.paso), plan.grietas)
	local k = if n < plan.grietas then suave((b / plan.paso - n) * 1.7) else 0
	local retira = tramo(b, plan.ojos, plan.ojos + 0.35)
	local tiron = if n < plan.grietas and not calma then math.exp(-(b % plan.paso) * 13) else 0

	-- El taladro del jugador, como siempre, hasta que se apaga la luz.
	if retira < 1 and s < 0 then
		local at = self.punto - RUMBO * (8.5 * suave(retira) - (0.2 + 0.08 * (n + k)) * (1 - retira))
		if not calma then
			at += V(sin(a * 83), cos(a * 67), 0) * 0.022
		end
		Geo.girar(self.ataque, CFrame.lookAt(at, at + RUMBO), a * (if calma then 5 else 21))
	else
		Geo.girar(self.ataque, LEJOS, 0)
	end
	self:soltarAstillas(a - plan.entra, retira <= 0 and s < 0 and not calma)

	local hincha, sacude = 0, 0
	for i, at in plan.golpes do
		local d = b - at
		if d >= 0 then
			hincha += (0.04 + 0.09 * i) * suave(d / 0.09)
			sacude += (0.5 + 0.25 * i) * math.exp(-d * 11)
		end
	end
	if calma then
		sacude = 0
	end
	if s < 0 then
		if b < plan.ojos then
			local temblor = if calma then 0 else 0.016 + tiron * 0.05
			Geo.poner(self.geoda, C(sin(a * 71) * temblor, 0, 0) * A(0, 0, sin(a * 59) * temblor * 0.5))
			Geo.girarDentro(self.geoda, a * 2.4)
			Geo.brillo(self.geoda, 0.8 + 0.12 * (n + k))
		else
			self:despiezar()
			self:vaciar()
			if self.nucleo then
				self.nucleo.Size = V(4.3, 4.3, 4.3)
				self.nucleo.CFrame = C(-0.1, -0.2, 1.15)
				self.nucleo.Color = self.tono
				self.nucleo.Transparency = 1 - (if calma then 0.5 * math.min(1, hincha) else math.min(0.85, 0.12 * hincha + 0.6 * sacude))
			end
			local golpe = C(0.1 * sacude * sin(b * 47), 0.1 * sacude, 0) * A(0, 0, 0.03 * sacude * sin(b * 39))
			for _, item in self.piezas do
				item.p.CFrame = golpe * (item.cf + item.fuera * hincha)
			end
		end
		Geo.grietas(self.geoda, n, k)
	else
		self:despiezar()
		self:vaciar()
		for i, item in self.piezas do -- cada trozo vuela, gira y cae
			if s > 1.3 or calma then
				item.p.CFrame = LEJOS
			else
				local v = 9 + 9 * azar(i, 5)
				local va = item.fuera * (hincha + v * s) + V(0, 3.5 * s - 10 * s * s, 0)
				item.p.CFrame = C(item.cf.Position + va) * A(s * (4 + i % 5), s * (3 + i % 3), s * (i % 4)) * item.cf.Rotation
			end
		end
	end

	-- Los ojos se encienden, parpadean una vez y crecen con cada golpe.
	local mira = tramo(b, plan.ojos + 0.28, plan.ojos + 0.42)
	local cierra = tramo(b, plan.golpes[1] - 0.2, plan.golpes[1] - 0.06)
	local abiertos = mira * (if calma then 1 else 1 - sin(PI * cierra) * 0.9)
	for lado, ojo in self.ojos do
		if s >= 0 or abiertos <= 0.02 then
			ojo.CFrame = LEJOS
		else
			ojo.Size = V(0.74, 0.32 * abiertos, 0.18)
			ojo.CFrame = C(-0.42 - lado * 0.44 + 0.05 * sacude, -0.32 + 0.06 * sacude, -1.5 - hincha) * A(0, 0, lado * 0.3)
		end
	end

	-- Sale de dentro: se levanta con un golpe de pie (0,62 s) y se planta en guardia (2,06 s).
	local alza = if calma then 1 else tramo(s, 0.05, plan.cae - plan.abre)
	if self.meca then
		if s < 0 then
			self.meca:PivotTo(LEJOS)
		else
			local bota = if calma then 0 else math.exp(-math.abs(s - GeodaSound.PASOS[1]) * 9) * 0.12
			local respira = if calma then 0 else sin(math.max(0, b - plan.cae) * 1.7) * 0.05
			self.meca:PivotTo(C(0, SUELO + 0.02 - bota + respira * 0.3, 0) * A(0, -0.22 + 0.5 * (1 - suave(alza)) + respira, 0))
		end
		if self.posturas and (s >= 0) then
			self.posturas.postura(self.meca, "revienta", suave(alza), true)
		end
	end
	if not calma then
		self:soltarTrozos(if s > 0 then s * 0.9 else -1)
	end
	local fiesta = if s < 0 then 0 else suave(s / 0.5)
	local queda = 1 - 0.35 * suave((b - plan.carta) / 1.5)
	self:rizarCintas(if s < 0 then 0 elseif calma then 1 else suave(s / 0.9), b, 1.5)
	self:encenderEstrellas(tramo(s, 0.4, 0.8) * 1.4, b, 1.6)
	self:arder(fiesta, b, 1.7)
	Geo.girar(self.dorada, LEJOS, 0)

	if calma then
		self.camara.CFrame = if s < 0 then t.lejos else t.premio
	else
		local cam = t.lejos:Lerp(t.cerca, suave(b / math.max(plan.golpes[1], 0.01)))
		cam = cam:Lerp(t.abierta, suave(tramo(s, -0.04, 0.16)))
		cam = cam:Lerp(t.premio, suave(tramo(b, plan.cae - 0.5, plan.cae + 0.2)))
		local choque = if s >= 0 then math.exp(-s * 5) else sacude * 0.35
		self.camara.CFrame = cam * C(sin(b * 61) * 0.12 * choque, cos(b * 53) * 0.12 * choque, 0)
	end
	-- La paleta de toda la sala pasa a ser la del meca.
	if s < 0 then
		self:luces(CLARA, APAGADA, noche)
		return ORO:Lerp(self.tono2, noche), Geo.LIGHT:Lerp(self.tono, noche), 0.2 + 0.1 * sacude, noche * (1 - 0.35 * math.min(1, sacude))
	end
	self:luces({ APAGADA[1], self.tono }, { RGB(176, 168, 186):Lerp(self.tono, 0.12), RGB(255, 240, 224):Lerp(self.tono, 0.12) }, suave(s / 0.4))
	return self.tono, self.tono2, 0.35 + 0.65 * fiesta * queda, 0
end

------------------------------------------------------------------ LA APERTURA
function Escena.abrir(capa, opciones)
	opciones = opciones or {}
	local calma = RockFeel.reducedMotion()
	local corta = opciones.corta == true
	local e = {}
	local viva, avisado, visto = true, false, false
	local conexiones, teclas = {}, {}
	local a, b, reloj = 0, nil, 0
	local recibo, datos, plan, sucesos = nil, nil, nil, {}
	local saltado, cantado, rota = false, false, false
	local fallando, tranquila = nil, 0
	local carta = nil
	local voz = GeodaSound.nueva(corta)

	------------------------------------------------ lo que se ve
	local marco = UiKit.new("Frame", { Name = "Escena", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0 }, capa)
	local luz = GeodaLuz.nueva(marco)
	local vista = UiKit.new("ViewportFrame", {
		Name = "Vista", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ZIndex = 3, LightDirection = V(0.5, -1.1, 0.8),
	}, marco)
	local montaje = Escena.montar(vista, opciones.coleccion or 1, calma)
	montaje.entra = DURA.entra[if corta then 2 else 1]
	-- Tocar dos veces en cualquier sitio también salta.
	local tapa = UiKit.new("TextButton", { Name = "Tapa", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Selectable = false, ZIndex = 4 }, marco)
	local titulo = UiKit.label(marco, { Name = "Titulo", AnchorPoint = Vector2.new(0.5, 0), ZIndex = 6, TextXAlignment = Enum.TextXAlignment.Center })
	local aviso = UiKit.label(marco, { Name = "Aviso", AnchorPoint = Vector2.new(0.5, 1), ZIndex = 6, TextXAlignment = Enum.TextXAlignment.Center, TextWrapped = true, Visible = false })
	local saltar
	saltar = UiKit.button(marco, { Name = "Saltar", AnchorPoint = Vector2.new(1, 1), Size = UDim2.fromOffset(150, 48), ZIndex = 7 }, "SALTAR", UiKit.COLORS.grey, nil, function()
		e.saltar()
	end)

	local function encuadrar()
		local x, y = marco.AbsoluteSize.X, marco.AbsoluteSize.Y
		if x < 50 or y < 50 then
			return
		end
		local escala = clamp(math.min(x / 1000, y / 600), 1, 1.7)
		montaje:mirar(Vector2.new(x, y))
		titulo.Position, titulo.Size = UDim2.new(0.5, 0, 0, math.floor(y * 0.03)), UDim2.fromOffset(math.floor(x * 0.9), math.floor(34 * escala))
		local alto = math.floor(48 * escala)
		saltar.frame.Size = UDim2.fromOffset(math.floor(150 * escala), alto)
		saltar.frame.Position = UDim2.new(1, -math.floor(12 * escala), 1, -math.floor(12 * escala))
		aviso.Size = UDim2.fromOffset(math.floor(math.min(x - 24, 560 * escala)), math.floor(44 * escala))
		aviso.Position = UDim2.new(0.5, 0, 1, -alto - math.floor(18 * escala))
		if carta then
			carta.colocar(x, y)
		end
	end
	local function decir(texto)
		titulo.Text = texto
		titulo.Visible = texto ~= ""
	end
	local function avisar(texto)
		aviso.Text = texto or ""
		aviso.Visible = aviso.Text ~= ""
	end

	------------------------------------------------ recoger
	local function recoger()
		if not viva then
			return false
		end
		viva = false
		for _, c in conexiones do
			c:Disconnect()
		end
		table.clear(conexiones)
		for _, t in teclas do
			t:Destroy()
		end
		table.clear(teclas)
		voz.parar()
		if carta then
			carta.quitar()
			carta = nil
		end
		local elegido = GuiService.SelectedObject
		if elegido and elegido:IsDescendantOf(marco) then
			GuiService.SelectedObject = nil
		end
		marco:Destroy()
		return true
	end
	local function terminar(accion)
		if recoger() and not avisado then
			avisado = true
			if opciones.alCerrar then
				task.spawn(opciones.alCerrar, accion)
			end
		end
	end

	------------------------------------------------ el premio
	-- Lo que suena y brilla al salir el premio. Una sola vez, se salte o no.
	local function cantar(falta)
		if cantado then
			return
		end
		cantado = true
		if datos.tipo == "robot" then
			voz.robot(datos.robot, falta)
		elseif datos.tipo == "meca" then
			voz.meca()
		else
			voz.mejora(falta)
		end
	end
	local function ensenar()
		if carta or not viva then
			return
		end
		saltar.frame.Visible = false
		tapa.Visible = false
		decir("")
		avisar(nil)
		carta = GeodaCarta.nueva(marco, datos, terminar)
		if not visto then
			visto = true
			if opciones.alVer then
				task.spawn(opciones.alVer, recibo)
			end
		end
	end
	-- Directo al premio: se ha saltado, viene de otra sesión o el 3D ha fallado.
	local function rematar()
		voz.motor(false)
		if not cantado then
			voz.callar()
			cantar(nil)
		end
		b = math.max(b or 0, plan.cae + 0.02)
		a = math.max(a, plan.contacto)
		table.clear(sucesos)
		ensenar()
	end

	-- Qué pasa y cuándo, en segundos desde que se sabe el premio.
	local function preparar()
		local lista = {}
		local function en(t, hacer)
			table.insert(lista, { t = t, hacer = hacer })
		end
		for i = 1, plan.grietas do
			en((i - 1) * plan.paso, function()
				voz.motor(true)
				voz.grieta(i)
				RockFeel.haptic("hit")
			end)
		end
		if plan.revienta then
			en(plan.ojos, function()
				voz.motor(false)
				decir("")
			end)
			en(plan.ojos + 0.28, function()
				voz.ojos()
				decir("¡Algo ENORME empuja desde dentro!")
			end)
			for i, t in plan.golpes do
				en(t, function()
					voz.golpe(i)
					RockFeel.haptic("hit")
				end)
			end
			en(plan.abre, function()
				cantar()
				decir("")
				RockFeel.haptic("break")
				luz.destello()
				if not calma then
					luz.onda(montaje.tono:Lerp(WHITE, 0.4), 2.6, 0.7)
				end
			end)
			en(plan.abre + GeodaSound.PASOS[1], function()
				RockFeel.haptic("hit")
				if not calma then
					luz.onda(montaje.tono, 1.7, 0.5)
				end
			end)
		else
			en(plan.dentro, function()
				voz.motor(false)
				voz.dentro(1)
				decir("¡Algo contesta desde dentro!")
				RockFeel.haptic("hit")
			end)
			en(plan.dentro + GeodaSound.DENTRO, function()
				voz.dentro(2)
			end)
			en(plan.punta, function()
				voz.punta()
			end)
			en(plan.abre - GeodaSound.ANTES, function()
				cantar(GeodaSound.ANTES)
			end)
			en(plan.abre, function()
				decir("")
				RockFeel.haptic("break")
				luz.destello()
				if not calma then
					luz.onda(ORO2, 1.8, 0.5)
				end
			end)
			en(plan.cae, function()
				RockFeel.haptic("hit")
			end)
		end
		en(plan.carta, ensenar)
		table.sort(lista, function(x, y)
			return x.t < y.t
		end)
		sucesos = lista
	end

	------------------------------------------------ el único bucle
	local renueva, toca = 0, 0
	local function paso(dt)
		dt = math.min(dt, 0.1)
		reloj += dt
		if fallando then
			fallando -= dt
			tranquila = math.min(1, tranquila + dt * 2.2)
			if fallando <= 0 then
				terminar("fallo")
				return
			end
		elseif saltado and not carta then
			tranquila = math.min(1, tranquila + dt * 2.2)
		end
		a += dt
		if b then
			b += dt
		elseif datos and not fallando and a >= plan.contacto then
			b = a - plan.contacto
			b = math.min(b, dt)
			preparar()
		end
		-- El taladro muerde mientras se espera: el motor se renueva y la broca golpea.
		local entrado = a >= montaje.entra and not saltado and not fallando
		if entrado and (not b or b < plan.dentro) then
			renueva -= dt
			if renueva <= 0 then
				renueva = 2
				voz.motor(true)
			end
			toca -= dt
			if toca <= 0 then
				voz.contacto(if b then math.floor(b / plan.paso) else 0, toca <= -50)
				toca = 0.19
			end
		end
		while b and sucesos[1] and b >= sucesos[1].t do
			local s = table.remove(sucesos, 1)
			s.hacer()
			if not viva then
				return
			end
		end
		if not rota then
			local ok, tono, tono2, fuerza, noche = pcall(montaje.colocar, montaje, a, b, dt, tranquila)
			if ok then
				luz.colocar(tono, tono2, fuerza, noche)
			else -- sin 3D el premio se enseña igual: ya está guardado
				warn("[GeodaEscena]", tono)
				rota = true
				if datos then
					rematar()
				end
			end
		end
		if calma then
			-- Los cambios de escena, con un fundido.
			local f = math.min(1, reloj / 0.35)
			if b and plan then
				local s = b - plan.abre
				f = math.min(f, if s < 0 then clamp(-s / 0.25, 0, 1) else clamp(s / 0.4, 0, 1))
			end
			vista.ImageTransparency = 1 - f
		end
		local x, y = marco.AbsoluteSize.X, marco.AbsoluteSize.Y
		local cx, cy = x * 0.5, y * 0.47
		if b and plan then -- el resplandor sigue al premio cuando la cámara deja sitio a la tarjeta
			local hueco = Escena.hueco(Vector2.new(x, y), datos.accion ~= nil)
			local k = suave(tramo(b, plan.cae - 0.12, plan.cae + 0.5))
			cx += ((hueco.x + hueco.w / 2) * x - cx) * k
			cy += ((hueco.y + hueco.h / 2) * y - cy) * k
		end
		luz.centro(cx, cy, math.min(y * 0.8, x * 0.95))
		luz.paso(dt, calma)
	end

	------------------------------------------------ lo que se llama
	local function preparado(nuevo)
		recibo = nuevo
		datos = GeodaCarta.datos(nuevo)
		plan = Escena.tiempos(datos, corta)
		local ok, falla = pcall(montaje.premio, montaje, datos, plan)
		if not ok then
			warn("[GeodaEscena]", falla)
			rota = true
		end
	end
	function e.resultado(nuevo, _estado)
		if not viva or datos or fallando then
			return
		end
		preparado(nuevo)
		avisar(nil)
		if saltado or opciones.recuperado or rota then
			rematar()
		end
	end
	function e.fallo(texto)
		if not viva or datos or fallando then
			return
		end
		voz.motor(false)
		decir("")
		avisar(texto or "No se ha podido abrir. No has gastado nada.")
		fallando = clamp(1.6 + #aviso.Text * 0.03, 2, 4)
	end
	function e.espera(texto)
		if viva and not carta and not fallando and not b then
			avisar(texto)
		end
	end
	function e.saltar()
		if not viva then
			return
		elseif carta then
			carta.pulsar("seguir")
		elseif fallando then
			terminar("fallo")
		elseif not saltado and reloj >= GUARDA then
			saltado = true
			voz.motor(false)
			saltar.frame.Visible = false
			if datos then
				rematar()
			else
				voz.callar()
				decir("")
				if not aviso.Visible then
					avisar("Guardando tu geoda…")
				end
			end
		end
	end
	function e.viva()
		return viva
	end
	function e.destruir()
		avisado = true
		recoger()
	end

	------------------------------------------------ en marcha
	toca = -100
	if opciones.recuperado then
		decir("¡Te esperaba un premio!")
		a = 1
		saltado = true -- sin taladrar: en cuanto llega el recibo, se enseña
		tranquila = 1
		saltar.frame.Visible = false
	else
		decir("TALADRANDO")
		if Controles.pad() then -- saltar, con el botón ya elegido o con el de volver
			saltar.setText("SALTAR  " .. Controles.label(Enum.KeyCode.ButtonB))
			GuiService.SelectedObject = saltar.frame
		end
	end
	encuadrar()
	table.insert(conexiones, marco:GetPropertyChangedSignal("AbsoluteSize"):Connect(encuadrar))
	local ultimo = -math.huge
	table.insert(conexiones, tapa.Activated:Connect(function()
		local ahora = os.clock()
		if ahora - ultimo < DOBLE then
			e.saltar()
		end
		ultimo = ahora
	end))
	table.insert(conexiones, capa.Destroying:Connect(function()
		e.destruir()
	end))
	table.insert(teclas, Controles.bind("SaltarGeoda", Enum.KeyCode.Space, function()
		if not carta then
			e.saltar()
		end
	end))
	paso(0)
	table.insert(conexiones, RunService.PreRender:Connect(paso))
	return e
end

return Escena
