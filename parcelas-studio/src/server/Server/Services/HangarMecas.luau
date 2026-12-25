-- HANGAR DE MECAS: el edificio de la plaza donde se ven, se compran y se pintan los mecas.
-- Por fuera es un superrobot asomado al taller: dos pilares con hombreras, un rostro con visor sobre la puerta y
-- una broca enorme en lo alto. Por dentro, una plataforma redonda a cielo abierto, dos brazos que montan, la
-- grúa puente, el tablón del ahorro, ocho estandartes, el rincón de pintura y la mesa de planos.
--
--   HangarMecas.construir(padre, cframe, { nieve = false? }?) -> Model
--     cframe: centro del suelo, a ras de la plaza, mirando hacia donde mira la fachada. Ocupa 44 x 36 y una
--     explanada delante. Se puede llamar las veces que haga falta: cada una da un modelo nuevo y entero.
--   HangarMecas.SITIO        dónde va en la plaza
--   HangarMecas.asegurar()   lo pone en workspace.Map si no está o si el guardado es de una versión anterior
--
-- Etiquetas (DISENO.md): MecaPlataforma, MecaCatalogo, MecaTablon, MecaPintura, MecaSalida, MecaEstandarte x8,
-- MecaBrazo x2 y PuntoGuia. Todo anclado, también los brazos: el cliente que los mueva suelta en su copia todas
-- las piezas del brazo menos Base (van soldadas a los motores Hombro y Codo).
-- Solo chocan el suelo, la plataforma, los pilares y los muros: ni los muebles ni el tejado empujan la cámara.
-- En coordenadas del edificio, +X es la izquierda de quien mira la fachada.
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HangarMecas = {}
HangarMecas.NOMBRE = "HangarMecas"
HangarMecas.GENERADOR = "mecas-2512"
HangarMecas.VERSION = 2 -- súbela cada vez que cambie el edificio: así se renueva el que esté guardado en el lugar
-- El solar de la antigua tienda de taladros: mira al centro de la plaza y el camino de siempre entra por la puerta.
HangarMecas.SITIO = CFrame.lookAt(Vector3.new(-52, 2, -62), Vector3.new(0, 2, 0))

local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local PI = math.pi
local M = Enum.Material
local F = 0.4 -- altura del suelo del hangar sobre la plaza
local EJE = 0.5 -- z del centro de la plataforma

type Tinte = { any }
local T: { [string]: Tinte } = {
	rojo = { RGB(208, 44, 56), M.SmoothPlastic, 0.08 },
	rojoOsc = { RGB(140, 28, 44), M.SmoothPlastic, 0.05 },
	cobalto = { RGB(44, 84, 196), M.SmoothPlastic, 0.08 },
	cobaltoOsc = { RGB(30, 50, 126), M.SmoothPlastic, 0.05 },
	crema = { RGB(246, 236, 214), M.SmoothPlastic, 0.04 },
	visor = { RGB(20, 26, 54), M.SmoothPlastic, 0.18 },
	amarillo = { RGB(255, 190, 60), M.SmoothPlastic, 0.05 },
	oro = { RGB(242, 180, 48), M.Metal, 0.1 },
	oroOsc = { RGB(196, 133, 28), M.Metal, 0 },
	acero = { RGB(108, 118, 142), M.Metal, 0.05 },
	aceroOsc = { RGB(58, 65, 93), M.Metal, 0 },
	chapon = { RGB(74, 82, 112), M.DiamondPlate, 0 },
	piedra = { RGB(168, 157, 170), M.Limestone },
	piedraClara = { RGB(188, 177, 190), M.Limestone },
	madera = { RGB(131, 84, 50), M.Wood },
	maderaOsc = { RGB(89, 58, 38), M.Wood },
	tabla = { RGB(156, 106, 66), M.WoodPlanks },
	revoco = { RGB(239, 224, 198), M.Plaster },
	teja1 = { RGB(111, 82, 192), M.ClayRoofTiles },
	teja2 = { RGB(127, 98, 210), M.ClayRoofTiles },
	teja3 = { RGB(94, 67, 168), M.ClayRoofTiles },
	suelo = { RGB(125, 118, 148), M.Slate },
	sueloOsc = { RGB(76, 74, 102), M.Slate },
	camino = { RGB(200, 180, 175), M.Limestone },
	caminoOsc = { RGB(166, 146, 150), M.Limestone },
	plano = { RGB(38, 78, 158), M.SmoothPlastic },
	tela = { RGB(120, 112, 150), M.Fabric },
	cian = { RGB(88, 230, 255), M.Neon },
	ambar = { RGB(255, 186, 72), M.Neon },
	luz = { RGB(255, 214, 140), M.Neon },
	nieve = { RGB(244, 248, 255), M.Snow },
}

------------------------------------------------------------------ PIEZAS
local origen = CFrame.new() -- el edificio que se está levantando (construir no cede a mitad)
local Forja: any, Broca: any = nil, nil

-- modo: "muro" choca y da sombra; "sombra" solo da sombra; nada = adorno.
local function poner(p: BasePart, grupo: Instance, nombre: string, cf: CFrame, tinte: Tinte, modo: string?): BasePart
	local solido = modo == "muro"
	p.Name = nombre
	p.Anchored = true
	p.CanCollide, p.CanQuery, p.CanTouch = solido, solido, false
	p.CastShadow = solido or modo == "sombra"
	p.Color, p.Material, p.Reflectance = tinte[1], tinte[2], tinte[3] or 0
	p.CFrame = origen * cf
	p.Parent = grupo
	return p
end
local function nueva(clase: string, size: Vector3): any
	local p: any = Instance.new(clase)
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Size = size
	return p
end
local function caja(g: Instance, nombre: string, cf: CFrame, size: Vector3, tinte: Tinte, modo: string?): BasePart
	return poner(nueva("Part", size), g, nombre, cf, tinte, modo)
end
-- Cuña: baja en -Z y alta en +Z.
local function cuna(g: Instance, nombre: string, cf: CFrame, size: Vector3, tinte: Tinte, modo: string?): BasePart
	return poner(nueva("WedgePart", size), g, nombre, cf, tinte, modo)
end
local function cilindro(g: Instance, nombre: string, cf: CFrame, largo: number, d: number, tinte: Tinte, modo: string?): BasePart
	local p = nueva("Part", V(largo, d, d))
	p.Shape = Enum.PartType.Cylinder
	return poner(p, g, nombre, cf, tinte, modo)
end
-- De pie (eje = Y de cf), de cara (eje = Z) o entre dos puntos.
local function tubo(g: Instance, nombre: string, cf: CFrame, alto: number, d: number, tinte: Tinte, modo: string?): BasePart
	return cilindro(g, nombre, cf * A(0, 0, PI / 2), alto, d, tinte, modo)
end
local function disco(g: Instance, nombre: string, cf: CFrame, grueso: number, d: number, tinte: Tinte, modo: string?): BasePart
	return cilindro(g, nombre, cf * A(0, PI / 2, 0), grueso, d, tinte, modo)
end
local function entre(a: Vector3, b: Vector3): (CFrame, number)
	local d = b - a
	return CFrame.lookAt((a + b) / 2, b, if math.abs(d.Unit.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis), d.Magnitude
end
local function barra(g: Instance, nombre: string, a: Vector3, b: Vector3, d: number, tinte: Tinte, modo: string?): BasePart
	local cf, largo = entre(a, b)
	return cilindro(g, nombre, cf * A(0, PI / 2, 0), largo, d, tinte, modo)
end
local function viga(g: Instance, nombre: string, a: Vector3, b: Vector3, ancho: number, alto: number, tinte: Tinte, modo: string?): BasePart
	local cf, largo = entre(a, b)
	return caja(g, nombre, cf, V(ancho, alto, largo), tinte, modo)
end
local function bola(g: Instance, nombre: string, cf: CFrame, d: number, tinte: Tinte): BasePart
	local p = nueva("Part", V(d, d, d))
	p.Shape = Enum.PartType.Ball
	return poner(p, g, nombre, cf, tinte)
end
-- Chapa tallada de la forja de los mecas (con chaflanes). lado = -1: la del lado -X.
local function chapa(g: Instance, nombre: string, forma: string, cf: CFrame, size: Vector3, tinte: Tinte, modo: string?, lado: number?): BasePart
	local p: BasePart
	if Forja then
		p = Forja.pieza(forma, size, cf, lado == -1)
	else
		p = nueva(if forma == "punta" or forma == "hoja" then "WedgePart" else "Part", size)
		p.CFrame = cf
	end
	return poner(p, g, nombre, p.CFrame, tinte, modo)
end
-- Rueda dentada de cara: cada barra que la cruza hace dos dientes.
local function engranaje(g: Instance, cf: CFrame, d: number, grueso: number, barras: number, tinte: Tinte, buje: Tinte)
	disco(g, "Rueda", cf, grueso, d, tinte)
	for i = 1, barras do
		caja(g, "Dientes", cf * A(0, 0, (i - 1) * PI / barras), V(d * 1.2, d * 0.15, grueso * 0.8), tinte)
	end
	disco(g, "Buje", cf, grueso * 1.4, d * 0.42, buje)
end
local function foco(p: BasePart, color: Color3, brillo: number, alcance: number)
	local l = Instance.new("PointLight")
	l.Color, l.Brightness, l.Range, l.Shadows = color, brillo, alcance, false
	l.Parent = p
end
local function modelo(padre: Instance, nombre: string): Model
	local m = Instance.new("Model")
	m.Name = nombre
	m.Parent = padre
	return m
end
local function lienzo(p: BasePart, puntos: number): SurfaceGui
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = puntos
	gui.LightInfluence = 0
	gui.Parent = p
	return gui
end
local function texto(p: BasePart, puntos: number, palabras: string, color: Color3, borde: Color3)
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.AnchorPoint = Vector2.new(0.5, 0.5)
	t.Position, t.Size = UDim2.fromScale(0.5, 0.5), UDim2.fromScale(0.94, 0.9)
	t.Font = Enum.Font.FredokaOne
	t.TextScaled = true
	t.Text, t.TextColor3 = palabras, color
	local linea = Instance.new("UIStroke")
	linea.Thickness, linea.Color = 3, borde
	linea.Parent = t
	t.Parent = lienzo(p, puntos)
end

------------------------------------------------------------------ SUELO Y PLATAFORMA
local function suelo(m: Model)
	local g = modelo(m, "Suelo")
	caja(g, "Bordillo", C(0, -0.38, 0.3), V(44, 1.2, 35.4), T.sueloOsc, "muro")
	caja(g, "Losa", C(0, F - 0.6, 0.4), V(42.8, 1.2, 34), T.suelo, "muro")
	caja(g, "Explanada", C(0, -0.42, -22.2), V(33, 1.2, 9.6), T.caminoOsc, "muro")
	caja(g, "ExplanadaCentro", C(0, -0.35, -21.9), V(31.4, 1.2, 8.8), T.camino, "muro")
	-- La pista por la que entran y salen, con sus flechas hacia la plataforma.
	caja(g, "Pista", C(0, F + 0.02, -12.6), V(11, 0.1, 8.2), T.chapon)
	for _, s in { 1, -1 } do
		caja(g, "Carril", C(s * 5.6, F + 0.05, -12.6), V(0.35, 0.2, 8.4), T.oro)
		for i = 0, 1 do
			caja(g, "Flecha", C(s * 1.35, F + 0.06, -14.4 + i * 3) * A(0, s * 0.588, 0), V(3.3, 0.1, 0.7), T.ambar)
		end
	end
end

local function plataforma(m: Model)
	local g = modelo(m, "Plataforma")
	local eje = C(0, 0, EJE)
	tubo(g, "Base", eje * C(0, 0.3, 0), 0.6, 17.2, T.sueloOsc, "muro")
	tubo(g, "AroOro", eje * C(0, 0.4, 0), 0.8, 16, T.oro, "muro")
	tubo(g, "AroLuz", eje * C(0, 0.435, 0), 0.87, 14.75, T.cian, "muro")
	local losa = tubo(g, "Losa", eje * C(0, 0.5, 0), 1, 14.2, T.chapon, "muro")
	losa:AddTag("MecaPlataforma")
	local centro = Instance.new("Attachment")
	centro.Name = "Centro"
	centro.CFrame = losa.CFrame:ToObjectSpace(origen * eje * C(0, 1, 0))
	centro.Parent = losa
	foco(losa, T.cian[1], 0.9, 16)
	for i = 0, 11 do
		if i % 3 ~= 0 then
			caja(g, "Piloto", eje * A(0, i * PI / 6 + PI / 4, 0) * C(0, 0.8, -7.7), V(1.5, 0.16, 0.3), T.ambar)
		else
			chapa(g, "Garra", "bloque", eje * A(0, i * PI / 6 + PI / 4, 0) * C(0, 0.72, -8), V(2.4, 0.9, 1.9), T.rojo)
		end
	end
end

------------------------------------------------------------------ FACHADA
local function pilar(m: Model, s: number)
	local g = modelo(m, "Pilar")
	local x = s * 16
	caja(g, "Zocalo", C(x, 1.5, -14.2), V(8.4, 3.8, 6.6), T.piedra, "muro")
	caja(g, "Cornisa", C(x, 3.6, -14.2), V(8.8, 0.5, 7), T.piedraClara, "sombra")
	chapa(g, "Cuerpo", "bloque", C(x, 9, -14.2), V(7.4, 10.6, 5.6), T.cobalto, "muro")
	chapa(g, "RibeteEscudo", "rodillera", C(x, 9.6, -17), V(5, 7.8, 1), T.oro)
	chapa(g, "Escudo", "rodillera", C(x, 9.75, -17.2), V(4.1, 6.6, 1.1), T.rojo)
	caja(g, "Piloto", C(x, 4.9, -17.02), V(2.8, 0.5, 0.3), T.cian)
	for _, k in { 1, -1 } do
		caja(g, "Poste", C(x + k * 3.4, 8.9, -16.8), V(1.1, 10.4, 1.1), T.madera, "sombra")
		caja(g, "Abrazadera", C(x + k * 3.4, 5, -16.8), V(1.4, 0.6, 1.4), T.oro)
		caja(g, "Abrazadera", C(x + k * 3.4, 12.6, -16.8), V(1.4, 0.6, 1.4), T.oro)
	end
	-- Hombrera: esmalte rojo, ribete de oro, una gema de frente y una aleta hacia fuera.
	chapa(g, "Hombrera", "hombrera", C(s * 17.1, 18.6, -13.6), V(9.4, 8, 8.4), T.rojo, "sombra", s)
	chapa(g, "RibeteHombrera", "hombrera", C(s * 17.1, 15, -13.6), V(9.8, 1.5, 8.8), T.oro, "sombra", s)
	chapa(g, "MarcoGema", "placa", C(s * 16.2, 18.7, -17.6), V(4.4, 4.4, 1), T.oro)
	chapa(g, "FondoGema", "placa", C(s * 16.2, 18.7, -17.85), V(3.4, 3.4, 0.9), T.cobaltoOsc)
	chapa(g, "Gema", "rodillera", C(s * 16.2, 18.6, -18.1), V(1.8, 2.6, 0.8), T.cian)
	chapa(g, "Aleta", "hoja", C(s * 19.4, 23.6, -13) * A(0, 0, -s * 0.12), V(4, 6.6, 1.5), T.oro, "sombra", s)
	chapa(g, "Pincho", "punta", C(s * 15.4, 23.6, -13) * A(0, 0, -s * 0.2), V(1.8, 3.2, 1.8), T.oro)
end

-- Farol de la plaza, colgado. LuminariaService lo reconoce por el vidrio y lo cambia por el tallado.
local function farol(m: Model, pie: CFrame)
	local g = modelo(m, "Farol")
	caja(g, "Base", pie * C(0, 0.15, 0), V(1.3, 0.3, 1.3), T.maderaOsc)
	local vidrio = caja(g, "Vidrio", pie * C(0, 0.9, 0), V(0.9, 1.2, 0.9), { RGB(255, 222, 158), M.Neon })
	caja(g, "Tapa", pie * C(0, 1.65, 0), V(1.5, 0.35, 1.5), T.maderaOsc)
	caja(g, "Remate", pie * C(0, 2, 0), V(0.8, 0.4, 0.8), T.oro)
	caja(g, "Cadena", pie * C(0, 2.7, 0), V(0.2, 1.2, 0.2), T.aceroOsc)
	foco(vidrio, RGB(255, 205, 130), 1.4, 20)
end

local function portada(m: Model)
	local g = modelo(m, "Portada")
	chapa(g, "Dintel", "bloque", C(0, 18.3, -14.4), V(25, 2.4, 5), T.cobaltoOsc, "sombra")
	caja(g, "Ribete", C(0, 17.25, -14.4), V(24.6, 0.4, 5.3), T.oro, "sombra")
	for _, s in { 1, -1 } do
		farol(g, C(s * 10.4, 13.8, -15.2))
	end
	-- El letrero hace de barbilla del robot.
	chapa(g, "MarcoLetrero", "placa", C(0, 19.4, -17.1), V(14.8, 4.6, 1.3), T.oro, "sombra")
	chapa(g, "FondoLetrero", "placa", C(0, 19.4, -17.45), V(13.8, 3.7, 1.2), T.visor)
	local letras = caja(g, "Letrero", C(0, 19.4, -18.05), V(11.6, 2.9, 0.12), T.visor)
	texto(letras, 30, "MECAS", RGB(255, 226, 140), RGB(120, 60, 16))
	foco(letras, RGB(255, 205, 130), 1.2, 16)
	for _, s in { 1, -1 } do
		for i = 0, 2 do
			bola(g, "Bombilla", C(s * (2 + i * 2.1), 21.35, -17.5), 0.55, T.luz)
		end
	end
end

local function cabeza(m: Model)
	local g = modelo(m, "Cabeza")
	chapa(g, "Casco", "casco", C(0, 26.4, -13.2), V(15, 9.4, 8.6), T.cobalto, "sombra")
	chapa(g, "Mandibula", "pecho", C(0, 22.6, -14.4), V(12.6, 4.2, 5.4), T.rojo, "sombra")
	chapa(g, "Boca", "placa", C(0, 22, -17), V(6.6, 1.7, 1), T.crema)
	for i = -1, 1 do
		caja(g, "Rejilla", C(i * 1.5, 22, -17.5), V(0.4, 1.1, 0.2), T.visor)
	end
	chapa(g, "Visor", "placa", C(0, 24.8, -17), V(12.8, 3.5, 1.6), T.visor)
	for _, s in { 1, -1 } do
		chapa(g, "Ojo", "ojo", C(s * 3.05, 24.7, -17.8), V(4.8, 1.8, 0.6), T.cian, nil, s)
		chapa(g, "Ceja", "hombrera", C(s * 3.7, 26.7, -17.2) * A(0, 0, s * 0.24), V(7.6, 1.4, 2.3), T.oro, "sombra", s)
		chapa(g, "Mejilla", "rodillera", C(s * 5.6, 22.6, -16.8), V(2.8, 3.4, 1.6), T.crema)
		cilindro(g, "Oreja", C(s * 7.7, 25.2, -13), 1.4, 4.8, T.oro, "sombra")
		cilindro(g, "OrejaFondo", C(s * 7.85, 25.2, -13), 1.5, 3.4, T.rojo)
		cilindro(g, "OrejaLuz", C(s * 8, 25.2, -13), 1.5, 1.6, T.cian)
		chapa(g, "Antena", "hoja", C(s * 8.6, 29.6, -13) * A(0, 0, -s * 0.1), V(2.4, 6.4, 1.6), T.oro, "sombra", s)
		chapa(g, "Cuerno", "punta", C(s * 3.4, 30.2, -16.6) * A(0, 0, -s * 0.8), V(1.7, 7.6, 1.5), T.oro, "sombra")
	end
	chapa(g, "Frente", "rodillera", C(0, 27.4, -17.6), V(2.8, 3.8, 1.4), T.oro)
	chapa(g, "GemaFrente", "rodillera", C(0, 27.5, -18.1), V(1.5, 2.3, 0.9), T.cian)
	local ojos = g:FindFirstChild("GemaFrente") :: BasePart
	foco(ojos, T.cian[1], 1.6, 18)
	-- La broca: se ve desde toda la plaza.
	tubo(g, "CuelloBroca", C(0, 30.9, -13), 1.2, 7.6, T.oro, "sombra")
	tubo(g, "CollarBroca", C(0, 31.6, -13), 0.9, 6.6, T.aceroOsc)
	if Broca then
		Broca.poner(g, origen * C(0, 31.6, -13) * A(PI / 2, 0, 0), 9.4, 6.2, {
			cuerpo = RGB(255, 190, 60), helice = RGB(96, 52, 24), punta = RGB(255, 232, 170), aro = RGB(255, 205, 90),
		}, { aro = false })
	else
		chapa(g, "Broca", "punta", C(0, 36.3, -13), V(6, 9.4, 6), T.oro, "sombra")
	end
end

------------------------------------------------------------------ MUROS Y TEJADO
local function ventana(g: Instance, cf: CFrame, ancho: number, alto: number)
	caja(g, "Marco", cf, V(ancho + 0.9, alto + 0.9, 1), T.maderaOsc)
	caja(g, "Cristal", cf, V(ancho, alto, 1.1), T.luz)
	caja(g, "Cruceta", cf, V(0.3, alto + 0.2, 1.2), T.maderaOsc)
end

local function muros(m: Model)
	local g = modelo(m, "Muros")
	for _, s in { 1, -1 } do
		local x = s * 20.1
		caja(g, "Zocalo", C(x, 1.3, 1.6), V(1.4, 3.4, 31.6), T.piedra, "muro")
		caja(g, "Revoco", C(x, 8, 1.6), V(0.8, 10, 31.6), T.revoco, "muro")
		caja(g, "Carrera", C(x, 13, 1.6), V(1.2, 0.8, 31.7), T.madera)
		for _, z in { -13.8, -4, 6.6, 16.7 } do
			caja(g, "Pie", C(x, 7.8, z), V(1.3, 9.6, 1.3), T.madera)
		end
		for _, z in { 1.3, 11.6 } do
			ventana(g, C(x, 9.6, z) * A(0, PI / 2, 0), 4, 3.4)
		end
	end
	caja(g, "Zocalo", C(0, 1.3, 16.9), V(41.6, 3.4, 1.4), T.piedra, "muro")
	caja(g, "Revoco", C(0, 8, 16.9), V(41, 10, 0.8), T.revoco, "muro")
	caja(g, "RevocoAlto", C(0, 15.1, 16.9), V(26.4, 4.2, 0.8), T.revoco, "muro")
	caja(g, "Carrera", C(0, 17.5, 16.9), V(27, 0.8, 1.3), T.madera, "sombra")
	for _, s in { 1, -1 } do
		cuna(g, "Hastial", C(s * 16.9, 15.05, 16.9) * A(0, -s * PI / 2, 0), V(0.8, 4.1, 7.4), T.revoco, "muro")
		caja(g, "Pie", C(s * 6.6, 10.2, 16.9), V(1.3, 14.6, 1.3), T.madera)
		-- La nave de delante se cierra con un triángulo de tabla hasta su alero de atrás.
		cuna(g, "HastialNave", C(s * 14.2, 20.2, -9) * A(0, PI, 0), V(0.7, 5.6, 6.2), T.tabla)
	end
end

local function tejado(m: Model)
	local g = modelo(m, "Tejado")
	local tejas = { T.teja3, T.teja1, T.teja2, T.teja1 }
	-- Nave de delante, a dos aguas: detrás de la cabeza y entre las hombreras.
	local caida = math.atan2(4, 5)
	for i = 1, 3 do
		local t, corte = (i - 0.5) / 3, (i % 2) * 0.16
		caja(g, "Tejas", C(0, 19.3 + 4 * t, -17 + 5 * t) * A(-(caida - 0.07), 0, 0), V(29.2 - corte, 0.5, 2.4), tejas[i], "sombra")
		caja(g, "Tejas", C(0, 19 + 4.3 * t, -6.9 - 5.1 * t) * A(caida, 0, 0), V(29.04 + corte, 0.5, 2.45), tejas[i], "sombra")
	end
	caja(g, "Cumbrera", C(0, 23.6, -12), V(29.6, 0.7, 1.1), T.oroOsc, "sombra")
	-- Dos alas a un agua. El centro queda abierto: sobre la plataforma no hay techo.
	local giro = math.atan2(4.6, 8.7)
	for _, s in { 1, -1 } do
		for i = 1, 4 do
			local t = (i - 0.5) / 4
			caja(g, "Tejas", C(s * (21.9 - 8.7 * t), 13 + 4.6 * t, 4.1) * A(0, 0, -s * (giro - 0.06)), V(2.75, 0.5, 27.6 - (i % 2) * 0.16), tejas[i], "sombra")
		end
		caja(g, "Forro", C(s * 17.2, 14.85, 4.1) * A(0, 0, -s * giro), V(8.6, 0.2, 26.6), T.tabla)
		caja(g, "Alero", C(s * 21.75, 12.6, 4.1), V(0.5, 0.9, 27.8), T.maderaOsc)
		caja(g, "Cumbre", C(s * 13.2, 17.7, 4.1), V(0.7, 1, 27.8), T.oroOsc)
	end
	for _, s in { 1, -1 } do
		for _, z in { -4, 6.6, 15.9 } do
			viga(g, "Par", V(s * 13, 16.55, z), V(s * 20, 12.85, z), 0.7, 0.8, T.madera)
			if z < 15 then -- al fondo no: taparía la esquina del tablón
				viga(g, "Tornapunta", V(s * 15.6, 14.8, z), V(s * 19.6, 9.6, z), 0.6, 0.6, T.madera)
			end
		end
	end
	-- Escapes a los lados de la cabeza, como los de un meca.
	for _, s in { 1, -1 } do
		local pie = C(s * 11, 21, -9.6) * A(0, 0, -s * 0.12)
		tubo(g, "Escape", pie * C(0, 3.4, 0), 7.4, 1.9, T.aceroOsc, "sombra")
		tubo(g, "AroEscape", pie * C(0, 5.6, 0), 0.6, 2.4, T.oro)
		tubo(g, "BocaEscape", pie * C(0, 7, 0), 0.9, 2.5, T.oroOsc)
		tubo(g, "Brasa", pie * C(0, 7.42, 0), 0.2, 1.7, T.ambar)
	end
end

local function nieve(m: Model)
	local g = modelo(m, "Nieve")
	for _, s in { 1, -1 } do
		chapa(g, "Nieve", "bloque", C(s * 21.3, 13.75, 4.1) * A(0, 0, -s * 0.44), V(1.7, 0.6, 27.2), T.nieve)
		chapa(g, "Nieve", "bloque", C(s * 16.6, 22.7, -12.6), V(5, 0.8, 4.6), T.nieve)
		chapa(g, "Nieve", "bloque", C(s * 9.9, 19.72, -17) * A(-0.62, 0, 0), V(5, 0.42, 1.1), T.nieve)
	end
	chapa(g, "Nieve", "bloque", C(0, 18.1, 16.9), V(24, 0.6, 1.7), T.nieve)
end

------------------------------------------------------------------ TALLER
local function grua(m: Model)
	local g = modelo(m, "Grua")
	-- Cercha detrás del dintel.
	viga(g, "Cercha", V(-13, 17.35, -8.2), V(13, 17.35, -8.2), 0.6, 0.6, T.aceroOsc)
	viga(g, "Cercha", V(-13, 19.4, -8.2), V(13, 19.4, -8.2), 0.5, 0.5, T.aceroOsc)
	for i = 0, 5 do
		local x = -12.6 + i * 4.2
		local sube = i % 2 == 0
		viga(g, "Celosia", V(x, if sube then 17.4 else 19.4, -8.2), V(x + 4.2, if sube then 19.4 else 17.4, -8.2), 0.35, 0.35, T.acero)
	end
	for _, s in { 1, -1 } do
		caja(g, "Rail", C(s * 12.7, 16.9, 3.8), V(0.8, 1, 25.4), T.acero)
		caja(g, "Puente", C(0, 18.7, 13.4 + s * 0.75), V(27, 1.1, 0.5), T.amarillo, "sombra")
		caja(g, "Testero", C(s * 12.7, 17.95, 13.4), V(1.5, 1.1, 3), T.aceroOsc)
	end
	-- Carro con una hombrera colgando de la cadena.
	local x, z = 11.4, 13.4
	chapa(g, "Carro", "bloque", C(x, 19.7, z), V(3, 1.5, 2.8), T.rojo, "sombra")
	bola(g, "Aviso", C(x, 20.7, z), 0.8, T.ambar)
	barra(g, "Cadena", V(x, 18.9, z), V(x, 13.4, z), 0.26, T.acero)
	for i = 0, 2 do
		caja(g, "Eslabon", C(x, 14.4 + i * 1.5, z) * A(0, i * PI / 2, 0), V(0.55, 0.8, 0.2), T.aceroOsc)
	end
	chapa(g, "Gancho", "bloque", C(x, 12.9, z), V(1.3, 1.4, 1.1), T.amarillo)
	for _, k in { 1, -1 } do
		barra(g, "Eslinga", V(x, 12.4, z), V(x + k * 1.3, 11, z), 0.16, T.aceroOsc)
	end
	chapa(g, "PiezaMeca", "hombrera", C(x, 9.8, z), V(3.8, 3, 3.6), T.cobalto, "sombra", 1)
	chapa(g, "PiezaRibete", "hombrera", C(x, 8.5, z), V(4.1, 0.7, 3.9), T.oro, nil, 1)
end

local function estandartes(m: Model)
	local g = modelo(m, "Estandartes")
	for i = 1, 8 do
		-- 1 a 4 a la derecha de quien entra (junto a la consola); 5 a 8, enfrente. De la puerta al fondo.
		local s = if i <= 4 then -1 else 1
		local z = -7 + ((i - 1) % 4) * 6
		barra(g, "Barra", V(s * 9.8, 16.3, z), V(s * 13.4, 16.3, z), 0.3, T.oro)
		local tela = caja(g, "Tela", C(s * 11.5, 13.5, z), V(3, 5.4, 0.16), T.tela)
		tela:SetAttribute("Meca", i)
		tela:AddTag("MecaEstandarte")
		caja(g, "Fleco", C(s * 11.5, 10.7, z), V(3.2, 0.4, 0.34), T.oro)
		chapa(g, "Emblema", "rodillera", C(s * 11.5, 14.7, z - 0.12), V(1.7, 2.1, 0.3), T.oro)
		texto(caja(g, "Numero", C(s * 11.5, 12.4, z - 0.12), V(1.5, 1.5, 0.12), T.visor), 40, tostring(i), RGB(250, 240, 218), RGB(30, 26, 44))
	end
end

local function soldar(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = a, b
	w.Parent = b
end
local function motor(nombre: string, a: BasePart, b: BasePart, eje: CFrame)
	local j = Instance.new("Motor6D")
	j.Name = nombre
	j.Part0, j.Part1 = a, b
	j.C0, j.C1 = a.CFrame:ToObjectSpace(eje), b.CFrame:ToObjectSpace(eje)
	j.Parent = a
end
-- Brazo de montaje. Hombro sube y baja el brazo y Codo el antebrazo, los dos girando en X; -Z mira a la plataforma.
local function brazo(m: Model, s: number)
	local g = modelo(m, "Brazo")
	g:AddTag("MecaBrazo")
	g:SetAttribute("Lado", s)
	local hombro, codo, mano = V(s * 6.8, 4.4, 9.4), V(s * 9.2, 9.6, 10.4), V(s * 8.8, 11.6, 6.2)
	local mira = CFrame.lookAt(hombro, V(0, hombro.Y, EJE)).Rotation
	local base = tubo(g, "Base", C(hombro.X, F + 0.45, hombro.Z), 0.9, 3.8, T.sueloOsc)
	local fijo = {
		chapa(g, "Torreta", "bloque", C(hombro.X, F + 2, hombro.Z) * mira, V(2.6, 2.8, 2.6), T.cobalto, "sombra"),
		tubo(g, "AroBase", C(hombro.X, F + 0.95, hombro.Z), 0.35, 3.2, T.oro),
	}
	local cfBrazo, largoBrazo = entre(hombro, codo)
	local alto = chapa(g, "Brazo", "bloque", cfBrazo, V(1.5, 1.7, largoBrazo + 0.8), T.rojo, "sombra")
	local cfAnte, largoAnte = entre(codo, mano)
	local ante = chapa(g, "Antebrazo", "bloque", cfAnte, V(1.3, 1.4, largoAnte + 0.6), T.cobalto, "sombra")
	for _, p in fijo do
		soldar(base, p)
	end
	soldar(alto, cilindro(g, "Eje", C(hombro) * mira, 2.2, 1.9, T.oro))
	soldar(ante, cilindro(g, "Eje", C(codo) * mira, 2, 1.7, T.oro))
	soldar(alto, barra(g, "Piston", hombro + V(0, 0.2, 1.3), codo + V(0, -0.9, 0.7), 0.5, T.acero))
	local pico = CFrame.lookAt(mano, V(s * 4.5, 9, 1.6))
	soldar(ante, chapa(g, "Muneca", "bloque", pico, V(1.7, 1.7, 1.5), T.aceroOsc))
	soldar(ante, cilindro(g, "Soplete", pico * C(0, 0, -1.4) * A(0, PI / 2, 0), 1.8, 0.8, T.oro))
	soldar(ante, bola(g, "Chispa", pico * C(0, 0, -2.4), 0.55, T.cian))
	motor("Hombro", base, alto, origen * C(hombro) * mira)
	motor("Codo", alto, ante, origen * C(codo) * mira)
end

local function aviso(p: BasePart, nombre: string, accion: string, objeto: string)
	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = nombre
	prompt.ActionText, prompt.ObjectText = accion, objeto
	prompt.HoldDuration = 0
	prompt.MaxActivationDistance = 13
	prompt.RequiresLineOfSight = false
	prompt.Parent = p
end

local function consola(m: Model)
	local g = modelo(m, "Consola")
	local pie = C(-10.7, F, -9.6) * A(0, -0.45, 0)
	chapa(g, "Pie", "bloque", pie * C(0, 0.3, 0), V(4.4, 0.7, 2.8), T.aceroOsc)
	chapa(g, "Columna", "bota", pie * C(0, 1.7, 0.1), V(3.2, 2.6, 2.2), T.cobalto, "sombra")
	chapa(g, "Ribete", "bloque", pie * C(0, 3.05, 0), V(4.5, 0.4, 2.7), T.oro)
	local mesa = cuna(g, "Consola", pie * C(0, 3.95, 0), V(4.3, 1.4, 2.5), T.rojo, "sombra")
	local cara = pie * C(0, 3.95, 0) * A(-math.atan2(1.4, 2.5), 0, 0)
	caja(g, "Marco", cara * C(0, 0.06, 0), V(3.7, 0.14, 2.3), T.oro)
	caja(g, "Pantalla", cara * C(0, 0.12, 0), V(3.3, 0.14, 1.9), T.visor)
	for i = -1, 1 do
		caja(g, "Tecla", cara * C(i * 1.02, 0.2, -0.1), V(0.8, 0.12, 1.2), if i == 0 then T.ambar else T.cian)
	end
	-- Un meca de luz encima: se entiende sin leer y deja ver el tablón del fondo.
	tubo(g, "Emisor", pie * C(0, 4.7, 0.7), 0.24, 1.5, T.oro)
	local luz = pie * C(0, 4.9, 0.7)
	for _, h in {
		{ "bota", 0.36, 0.45, 0.6, 0.9, 0.75 }, { "bota", -0.36, 0.45, 0.6, 0.9, 0.75 }, { "pecho", 0, 1.35, 1.35, 1, 0.9 },
		{ "hombrera", 0.95, 1.6, 0.75, 0.75, 0.9 }, { "hombrera", -0.95, 1.6, 0.75, 0.75, 0.9 }, { "casco", 0, 2.15, 0.7, 0.6, 0.7 },
	} :: { { any } } do
		local p = chapa(g, "Holograma", h[1], luz * C(h[2], h[3], 0), V(h[4], h[5], h[6]), T.cian, nil, if h[2] < 0 then -1 else 1)
		p.Transparency = 0.3
	end
	mesa:AddTag("MecaCatalogo")
	mesa:SetAttribute("Llegada", (origen * C(-8.6, F + 3, -13.4)).Position)
	aviso(mesa, "Consola", "Ver mecas", "Hangar de mecas")
	local punto = caja(m, "PuntoGuia", C(-8.6, F + 0.1, -13.4), V(2, 0.2, 2), T.cian)
	punto.Transparency = 1
	punto:SetAttribute("Punto", "hangar")
	punto:AddTag("PuntoGuia")
end

local function tablon(m: Model)
	local g = modelo(m, "Tablon")
	local cx, cy = -13.2, 7.4
	caja(g, "Tablon", C(cx, cy, 16.05), V(12, 6, 0.3), T.visor):AddTag("MecaTablon")
	for _, k in { 1, -1 } do
		caja(g, "Larguero", C(cx, cy + k * 3.3, 16.05), V(13.4, 0.7, 0.6), T.oro)
		caja(g, "Montante", C(cx + k * 6.35, cy, 16.05), V(0.7, 6, 0.6), T.oro)
	end
	chapa(g, "Remate", "rodillera", C(cx, cy + 3.7, 15.8), V(2.4, 2.4, 0.8), T.rojo)
	chapa(g, "Gema", "rodillera", C(cx, cy + 3.8, 15.5), V(1.2, 1.4, 0.5), T.cian)
end

-- Rueda de oro con halo: queda justo detrás del meca de la plataforma.
local function halo(m: Model)
	local g = modelo(m, "Halo")
	local cf = C(0, 9.4, 16)
	engranaje(g, cf * C(0, 0, 0.1), 10.4, 0.6, 6, T.oro, T.oroOsc)
	local aro = disco(g, "Aro", cf, 0.9, 8.6, T.ambar)
	disco(g, "Fondo", cf, 1, 7.8, T.cobaltoOsc)
	chapa(g, "Estrella", "estrella", cf * C(0, 0, -0.5), V(6, 6, 0.9), T.oro)
	foco(aro, T.ambar[1], 1.1, 18)
end

local COLORES = { RGB(224, 52, 60), RGB(60, 120, 240), RGB(255, 196, 60), RGB(70, 200, 130), RGB(246, 140, 60), RGB(170, 96, 230) }
local function pintura(m: Model)
	local g = modelo(m, "Pintura")
	-- Consola pequeña con la paleta.
	local pie = C(13.6, F, -7.2) * A(0, 0.75, 0)
	chapa(g, "Pie", "bota", pie * C(0, 1.4, 0), V(2.2, 2.8, 1.7), T.crema, "sombra")
	local mesa = cuna(g, "Mesa", pie * C(0, 3.3, 0), V(3, 1, 2), T.rojo, "sombra")
	mesa:AddTag("MecaPintura")
	aviso(mesa, "Pintar", "Pintar", "Taller de pintura")
	local cara = pie * C(0, 3.3, 0) * A(-math.atan2(1, 2), 0, 0)
	disco(g, "Paleta", cara * C(0, 0.1, 0) * A(PI / 2, 0, 0), 0.2, 1.9, T.madera)
	for i = 0, 2 do
		local a = i * PI * 2 / 3
		disco(g, "Color", cara * C(math.cos(a) * 0.55, 0.2, math.sin(a) * 0.55) * A(PI / 2, 0, 0), 0.12, 0.55, { COLORES[i + 1], M.SmoothPlastic, 0.1 })
	end
	-- Estante con botes y brochas.
	for i, y in { 3.4, 6 } do
		caja(g, "Balda", C(18.5, y, -5.4), V(2, 0.3, 6.6), T.tabla, "sombra")
	end
	for i, color in COLORES do
		local y = if i <= 3 then 3.55 else 6.15
		local z = -7.6 + ((i - 1) % 3) * 2.1
		tubo(g, "Bote", C(18.4, y + 0.75, z), 1.5, 1.4, T.acero, "sombra")
		tubo(g, "Pintura", C(18.4, y + 1.52, z), 0.24, 1.55, { color, M.SmoothPlastic, 0.12 })
	end
	for _, k in { 1, -1 } do
		local cf = C(if k == 1 then 19.5 else 19.2, 10.2, -8) * A(k * 0.75, 0, 0)
		caja(g, "Mango", cf * C(0, -0.8, 0), V(0.2, 3, 0.5), T.madera)
		caja(g, "Virola", cf * C(0, 0.95, 0), V(0.38, 0.6, 1.3), T.oro)
		caja(g, "Cerdas", cf * C(0, 1.75, 0), V(0.26, 1.1, 1.2), { COLORES[if k == 1 then 1 else 2], M.SmoothPlastic })
	end
end

-- Plano azul en la pared del lado +X con el dibujo de un meca hecho con marcos.
local TRAZOS = {
	{ 0.36, 0.1, 0.28, 0.2 }, { 0.3, 0.32, 0.4, 0.26 }, { 0.12, 0.3, 0.15, 0.2 }, { 0.73, 0.3, 0.15, 0.2 },
	{ 0.32, 0.62, 0.14, 0.26 }, { 0.54, 0.62, 0.14, 0.26 }, { 0.42, 0.17, 0.16, 0.05 },
}
local function plano(g: Instance, cf: CFrame, size: Vector3)
	local p = caja(g, "Plano", cf, size, T.plano)
	local gui = lienzo(p, 40)
	for _, t in TRAZOS do
		local f = Instance.new("Frame")
		f.BackgroundTransparency = 1
		f.Position, f.Size = UDim2.fromScale(t[1], t[2]), UDim2.fromScale(t[3], t[4])
		local linea = Instance.new("UIStroke")
		linea.Thickness, linea.Color = 3, RGB(200, 226, 255)
		linea.Parent = f
		f.Parent = gui
	end
end

local function mesaPlanos(m: Model)
	local g = modelo(m, "MesaPlanos")
	local pie = C(17.6, F, 6.6)
	caja(g, "Tablero", pie * C(0, 2.9, 0), V(3.4, 0.4, 6.4), T.tabla, "sombra")
	for _, k in { 1, -1 } do
		caja(g, "Pata", pie * C(0, 1.35, k * 2.5), V(2.8, 2.7, 0.5), T.madera)
	end
	plano(g, pie * C(-0.1, 3.14, 0.4) * A(0, PI / 2, 0) * A(PI / 2, 0, 0), V(3.6, 2.6, 0.08))
	tubo(g, "Rollo", pie * C(0.9, 3.35, -2) * A(PI / 2, 0, 0.3), 2.4, 0.45, T.crema)
	plano(g, C(19.62, 8.6, 6.6) * A(0, PI / 2, 0), V(4.6, 3.6, 0.12))
	plano(g, C(16.4, 8.4, 16.4), V(5.4, 4.2, 0.12))
	plano(g, C(10.4, 8.4, 16.4), V(4.4, 4.2, 0.12))
	-- Flexo
	barra(g, "Flexo", pie * V(1.2, 3.1, 2.4), pie * V(1, 5, 2), 0.2, T.aceroOsc)
	barra(g, "Flexo", pie * V(1, 5, 2), pie * V(-0.4, 5.6, 1.2), 0.2, T.aceroOsc)
	bola(g, "Bombilla", pie * C(-0.5, 5.4, 1.1), 0.7, T.luz)
end

local function lampara(m: Model, s: number, z: number)
	local g = modelo(m, "Lampara")
	barra(g, "Cable", V(s * 16.4, 14.6, z), V(s * 16.4, 12.3, z), 0.14, T.aceroOsc)
	tubo(g, "Pantalla", C(s * 16.4, 12.1, z), 0.7, 2.4, T.rojo)
	foco(tubo(g, "Bombilla", C(s * 16.4, 11.7, z), 0.3, 1.8, T.luz), RGB(255, 212, 150), 1.3, 22)
end

local function trastos(m: Model)
	local g = modelo(m, "Almacen")
	-- Estantería con piezas de meca, a la derecha de quien entra.
	for _, z in { -8.6, -3.4, 1.8 } do
		caja(g, "Costado", C(-18.6, 4, z), V(1.9, 7.2, 0.3), T.maderaOsc)
	end
	for _, y in { 1.6, 4.2, 6.8 } do
		caja(g, "Balda", C(-18.6, y, -3.4), V(2, 0.3, 10.6), T.tabla, "sombra")
	end
	chapa(g, "Pieza", "casco", C(-18.5, 5.35, -6) * A(0, -PI / 2, 0), V(2.4, 2, 1.8), T.rojo)
	chapa(g, "Pieza", "bota", C(-18.5, 5.35, -1) * A(0, -PI / 2, 0), V(2, 2, 1.7), T.cobalto)
	chapa(g, "Pieza", "hombrera", C(-18.5, 7.9, -6.4) * A(0, -PI / 2, 0), V(2.8, 1.9, 1.7), T.cobalto)
	chapa(g, "Pieza", "estrella", C(-18.6, 8.1, -0.6) * A(0, -PI / 2, 0) * A(-0.2, 0, 0), V(2.2, 2.2, 0.7), T.oro)
	chapa(g, "Caja", "bloque", C(-18.5, 2.75, -6.2), V(1.7, 1.9, 2.6), T.madera)
	chapa(g, "Caja", "bloque", C(-18.5, 2.5, -1.4), V(1.7, 1.5, 2.2), T.amarillo)
	engranaje(g, C(-17.4, 1.9, 4.6) * A(0, -PI / 2, 0) * A(-0.25, 0, 0), 2.6, 0.5, 4, T.acero, T.oro)
	-- Bidones al fondo y bombonas de soldar.
	for i, p in { V(17.9, F, 14.4), V(15, F, 14.7), V(16.2, F, 12.2) } do
		local tinte = if i == 1 then T.rojo elseif i == 2 then T.cobalto else T.amarillo
		tubo(g, "Bidon", C(p + V(0, 1.5, 0)), 3, 2.3, tinte, "sombra")
		tubo(g, "AroBidon", C(p + V(0, 1.5, 0)), 0.4, 2.45, T.aceroOsc)
	end
	for i = 0, 1 do
		local p = V(-18.6, F, 8.4 + i * 1.7)
		tubo(g, "Bombona", C(p + V(0, 2, 0)), 4, 1.4, if i == 0 then T.crema else T.rojo, "sombra")
		bola(g, "Cupula", C(p + V(0, 4, 0)), 1.38, if i == 0 then T.crema else T.rojo)
		tubo(g, "Valvula", C(p + V(0, 4.9, 0)), 0.5, 0.5, T.oro)
	end
end

local function traseras(m: Model)
	local g = modelo(m, "Traseras")
	engranaje(g, C(0, 9.6, 17.55), 7.6, 0.5, 5, T.oro, T.rojo)
	for _, s in { 1, -1 } do
		local cf = C(s * 13.2, 8.6, 17.4) * A(0.12, 0, 0)
		chapa(g, "Placa", "placa", cf * A(0, PI, 0), V(9, 8, 0.8), T.cobalto, "sombra")
		disco(g, "AroTobera", cf * C(0, 0, 0.6), 0.7, 6.4, T.oro)
		disco(g, "Tobera", cf * C(0, 0, 0.9), 1, 5.6, T.aceroOsc, "sombra")
		disco(g, "Brasa", cf * C(0, 0, 1), 1, 4.2, T.ambar)
		disco(g, "Turbina", cf * C(0, 0, 1.1), 1, 2, T.rojoOsc)
		barra(g, "Tubo", V(s * 3.4, 12.4, 17.5), V(s * 9.4, 11, 17.5), 0.9, T.acero)
		barra(g, "Tubo", V(s * 3.4, 6.8, 17.5), V(s * 9.4, 6.8, 17.5), 0.9, T.acero)
	end
end

------------------------------------------------------------------ MONTAJE
local function modulo(...: string): any?
	local n: Instance? = ReplicatedStorage:FindFirstChild("Shared")
	for _, nombre in { ... } do
		n = n and n:FindFirstChild(nombre)
	end
	if not n then
		return nil
	end
	local bien, que = pcall(require, n :: any)
	return if bien then que else nil
end
-- Las chapas y la broca se tallan una vez por servidor. Si otro las está tallando ya, se espera a que acabe.
function HangarMecas.tallar()
	Forja, Broca = modulo("Mecha", "MecaForja"), modulo("BrocaHelicoidal")
	for almacen, taller in { PiezasMeca = Forja, BrocasTalladas = Broca } do
		local bien, listo = pcall(taller.publicar)
		if bien and not listo then
			ReplicatedStorage:WaitForChild(almacen, 20)
		end
	end
end

export type Opciones = { nieve: boolean? }
function HangarMecas.construir(padre: Instance?, cframe: CFrame, opciones: Opciones?): Model
	local o: Opciones = opciones or {}
	HangarMecas.tallar()
	origen = cframe
	local m = Instance.new("Model")
	m.Name = HangarMecas.NOMBRE
	suelo(m)
	plataforma(m)
	pilar(m, 1)
	pilar(m, -1)
	portada(m)
	cabeza(m)
	muros(m)
	tejado(m)
	if o.nieve ~= false then
		nieve(m)
	end
	grua(m)
	estandartes(m)
	brazo(m, 1)
	brazo(m, -1)
	consola(m)
	tablon(m)
	halo(m)
	pintura(m)
	mesaPlanos(m)
	lampara(m, 1, 1.3)
	lampara(m, -1, 11.6)
	trastos(m)
	traseras(m)
	-- Aquí sales montado, mirando a la plaza.
	local salida = caja(m, "Salida", C(0, 0.35, -27), V(6, 0.2, 6), T.cian)
	salida.Transparency = 1
	salida:AddTag("MecaSalida")

	local piezas = 0
	for _, d in m:GetDescendants() do
		if d:IsA("BasePart") then
			piezas += 1
		end
	end
	m.WorldPivot = cframe
	m.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	m:SetAttribute("Generador", HangarMecas.GENERADOR)
	m:SetAttribute("Version", HangarMecas.VERSION)
	m:SetAttribute("Piezas", piezas)
	m.Parent = padre
	return m
end

-- ¿Se queda el que ya está? Sí, si es de esta versión o más nuevo, o si no lo hizo este módulo.
function HangarMecas.vale(puesto: Instance): boolean
	local version = puesto:GetAttribute("Version")
	return puesto:GetAttribute("Generador") ~= HangarMecas.GENERADOR or (type(version) == "number" and version >= HangarMecas.VERSION)
end

function HangarMecas.asegurar(): Model?
	local mapa = workspace:FindFirstChild("Map")
	if not mapa then
		return nil
	end
	local puesto = mapa:FindFirstChild(HangarMecas.NOMBRE)
	if puesto and HangarMecas.vale(puesto) then
		return puesto :: Model
	end
	local nuevo = HangarMecas.construir(nil, HangarMecas.SITIO) -- entero antes de quitar el viejo
	if puesto then
		puesto:Destroy()
	end
	nuevo.Parent = mapa
	return nuevo
end

return HangarMecas
