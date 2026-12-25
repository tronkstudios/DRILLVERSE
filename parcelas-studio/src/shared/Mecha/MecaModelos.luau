-- MECAS DE MINA: los ocho del hangar y los que salen de las geodas, a tamaño de mina (unos 11 studs de alto).
-- Diseños propios con aire de superrobot: hombros potentes, cintura estrecha, un rostro en el pecho con
-- visor y ojos decididos, esmalte rojo y cobalto con ribetes de metal dorado, y un taladro cónico con rosca
-- que nace del antebrazo en lugar de la mano. El avatar del jugador va sentado en la cabina del pecho, a la
-- vista: el casco solo está puesto cuando no lo conduce nadie (hangar, catálogo, geodas).
--
--   MecaModelos.construir(quien, { pintura = n?, escala = k?, casco = false? }) -> Model
--     quien: 1 a 8, o una definición de MechaConfig o de GeodaMecas ({ id, base, name, main, accent, glow, geoda }).
--     Mira a -Z y se apoya en y = 0. PrimaryPart = Base (invisible, a ras de suelo).
--   MecaModelos.postura(modelo, "guardia" | "revienta" | "reposo", t)
--
-- Los motores se llaman como en los mechas gigantes (MechaModels), así que los anima el mismo código:
--   Waist, HipL/R, KneeL/R, AnkleL/R, ShoulderL/R, ElbowL/R, DrillSpin (y DrillSpin2), Jaw, LeverL/R,
--   WingL/R, Tail, TailTip.
-- Atributos: Meca, Modo, Scale, Height, PilotoY, CockpitFloor, Codo, Codo2, Broca, BrocaBase, Piston,
--   ArmOffset, DrillReach, DrillY, Range. Cada pieza lleva Grupo (orden de montaje en el hangar).
local Shared = script.Parent.Parent
local Config = require(script.Parent.MechaConfig)
local Catalogo = require(script.Parent.MecaCatalogo)
local Forja = require(script.Parent.MecaForja)
local Broca = require(Shared.BrocaHelicoidal)

local MecaModelos = {}

local C, A, V, RGB = CFrame.new, CFrame.Angles, Vector3.new, Color3.fromRGB
local NEON, LISO = Enum.Material.Neon, Enum.Material.SmoothPlastic

-- Medidas comunes (studs, a escala 1).
local CODO = V(4.55, 5.45, 0.1) -- el eje de la broca pasa justo por el codo
local BOCA = 3 -- z de la base de la broca (hacia delante)
local PILOTO_Y = 8.05 -- centro del HumanoidRootPart, sentado
MecaModelos.PILOTO_Y = PILOTO_Y

local ORO = RGB(255, 190, 60)
local ORO_CLARO = RGB(255, 205, 90)
local RANURA = RGB(96, 52, 24)
local ARMAZON = RGB(40, 44, 62)
local MARFIL = RGB(240, 228, 204)

-- Orden en el que se montan a la vista en el hangar.
MecaModelos.GRUPOS = { "piernas", "cuerpo", "espalda", "brazos", "taladro", "cabeza" }

-- Lo que distingue a cada uno. rojo / azul: los dos esmaltes; el resto cambia la silueta.
local DISENOS = {
	-- 1 · Chatarrero: chapas de distinto padre, un ojo de soldador y una antena torcida.
	{ main = RGB(196, 62, 40), accent = RGB(56, 84, 142), glow = RGB(255, 196, 80), oro = RGB(214, 160, 78),
		cara = "soldador", cresta = "antena", boca = "rejilla", hombros = "rueda", espalda = "tubos", piernas = 0.92, remiendos = true },
	-- 2 · Rompepiedras: bajo, ancho y con una mandíbula que parte roca.
	{ main = RGB(34, 82, 200), accent = RGB(206, 44, 44), glow = RGB(120, 240, 255),
		cara = "visor", cresta = "ceja", boca = "mandibula", hombros = "mazo", espalda = "depositos", piernas = 1.12 },
	-- 3 · Titán Carmesí: cuernos en V, hombros de púa y una lanza por broca.
	{ main = RGB(208, 26, 42), accent = RGB(36, 44, 86), glow = RGB(255, 226, 90),
		cara = "visor", cresta = "cuernos", boca = "dientes", hombros = "puas", espalda = "toberas", piernas = 1 },
	-- 4 · Coloso Volcánico: un solo ojo, chimeneas y lava entre las chapas.
	{ main = RGB(118, 26, 30), accent = RGB(48, 46, 58), glow = RGB(255, 112, 36), oro = RGB(255, 168, 56),
		cara = "ciclope", cresta = "corona", boca = "rejilla", hombros = "chimeneas", espalda = "depositos", piernas = 1.16 },
	-- 5 · Rompecielos: cobalto y marfil, aleta en la frente, cañones y alas.
	{ main = RGB(26, 92, 226), accent = RGB(238, 240, 248), glow = RGB(90, 255, 214),
		cara = "visor", cresta = "aleta", boca = "barbilla", hombros = "canones", espalda = "alas", piernas = 0.98 },
	-- 6 · Cometa Blanco: dos brocas, cola y una estrella en la frente.
	{ main = RGB(240, 243, 252), accent = RGB(34, 92, 220), glow = RGB(255, 96, 150),
		cara = "visor", cresta = "estrella", boca = "barbilla", hombros = "aletas", espalda = "estela", piernas = 0.98, cola = true, dos = true },
	-- 7 · Devoraestrellas: noche morada, fauces abiertas y un aro de luz a la espalda.
	{ main = RGB(54, 38, 132), accent = RGB(196, 30, 64), glow = RGB(255, 110, 224),
		cara = "fiera", cresta = "corona", boca = "fauces", hombros = "puas", espalda = "aro", piernas = 1.12 },
	-- 8 · Taladro del Fin: rojo, cobalto y más oro que nadie; taladros hasta en los hombros.
	{ main = RGB(214, 24, 40), accent = RGB(24, 62, 190), glow = RGB(190, 255, 220),
		cara = "fiera", cresta = "taladro", boca = "fauces", hombros = "taladros", espalda = "aro", piernas = 1.1, dos = true, regio = true },
}
MecaModelos.DISENOS = DISENOS

-- quien -> definición y diseño. Los de geoda heredan la silueta de su meca base, con cristales y estrella.
local function resolver(quien: any)
	local def = quien
	if type(quien) == "number" then
		def = Config.Mechas[quien]
	elseif type(quien) == "string" then
		local modulo = Shared.Config:FindFirstChild("GeodaMecas")
		def = modulo and (require(modulo) :: any).def(quien)
	end
	assert(type(def) == "table", "meca desconocido: " .. tostring(quien))
	local numero = if type(def.base) == "number" then def.base elseif type(def.id) == "number" then def.id else 1
	local d = table.clone(DISENOS[numero] or DISENOS[1])
	if type(quien) ~= "number" then
		d.main, d.accent, d.glow = def.main or d.main, def.accent or d.accent, def.glow or d.glow
	end
	d.geoda = def.geoda == true or type(def.id) == "string"
	if d.geoda then
		d.cresta = "estrella"
	end
	return def, d, numero
end

local function motor(nombre: string, padre: BasePart, hija: BasePart, union: CFrame): Motor6D
	local m = Instance.new("Motor6D")
	m.Name = nombre
	m.Part0, m.Part1 = padre, hija
	m.C0 = padre.CFrame:ToObjectSpace(union)
	m.C1 = hija.CFrame:ToObjectSpace(union)
	m.Parent = padre
	return m
end

local function soldar(a: BasePart, b: BasePart)
	local w = Instance.new("WeldConstraint")
	w.Part0, w.Part1 = a, b
	w.Parent = b
end

function MecaModelos.construir(quien: any, opciones: { pintura: number?, escala: number?, casco: boolean? }?): Model
	local o = opciones or {}
	local e = o.escala or 1
	local def, d, numero = resolver(quien)
	local ficha = Catalogo.LISTA[numero]
	local pintura = Config.Paints[o.pintura or 1]
	local rojo, azul, luz = d.main, d.accent, d.glow
	if pintura and pintura.main then
		rojo, azul, luz = pintura.main, pintura.accent, pintura.glow
	end
	local oro = d.oro or ORO

	local model = Instance.new("Model")
	model.Name = def.name or def.nombre or "Meca"
	local TINTES = {
		main = { rojo, LISO, 0.1 }, accent = { azul, LISO, 0.1 }, oro = { oro, LISO, 0.18 }, armazon = { ARMAZON, LISO, 0.04 },
		marfil = { MARFIL, LISO, 0.05 }, luz = { luz, NEON, 0 }, sombra = { rojo:Lerp(Color3.new(0, 0, 0), 0.38), LISO, 0.04 },
		goma = { RGB(24, 26, 36), LISO, 0 }, cuero = { RGB(120, 44, 40), LISO, 0 }, acero = { RGB(188, 196, 212), LISO, 0.16 },
	}

	-- Cada grupo se mueve junto. La primera pieza de la lista es la que cuelga del motor.
	type Lista = { BasePart }
	local montaje = "cuerpo"
	local function acaba(p: BasePart, lista: Lista, tinte: string): BasePart
		local t = TINTES[tinte]
		p.Color, p.Material, p.Reflectance = t[1], t[2], t[3]
		p.Anchored = true
		p.CanCollide, p.CanTouch, p.CanQuery = false, false, false
		p.CastShadow = tinte ~= "luz"
		p:SetAttribute("Grupo", montaje)
		p.Parent = model
		table.insert(lista, p)
		return p
	end
	-- lado = 1 derecha (x positiva), -1 izquierda. Todo se escribe para la derecha y el otro sale en espejo.
	local function sitio(lado: number, x: number, y: number, z: number, rx: number?, ry: number?, rz: number?): CFrame
		return C(x * lado * e, y * e, z * e) * A(rx or 0, (ry or 0) * lado, (rz or 0) * lado)
	end
	local function chapa(lista: Lista, tinte: string, forma: string, lado: number, size: Vector3, x, y, z, rx: number?, ry: number?, rz: number?): BasePart
		return acaba(Forja.pieza(forma, size * e, sitio(lado, x, y, z, rx, ry, rz), lado < 0), lista, tinte)
	end
	-- Cilindro y bola de los de siempre. eje = "x", "y" o "z".
	local EJES = { x = A(0, 0, 0), y = A(0, 0, math.pi / 2), z = A(0, math.pi / 2, 0) }
	local function tubo(lista: Lista, tinte: string, lado: number, eje: string, largo: number, ancho: number, x, y, z, rx: number?, ry: number?, rz: number?): BasePart
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Cylinder
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Name = "Chapa"
		p.Size = V(largo, ancho, ancho) * e
		p.CFrame = sitio(lado, x, y, z, rx, ry, rz) * EJES[eje]
		return acaba(p, lista, tinte)
	end
	local function bola(lista: Lista, tinte: string, lado: number, ancho: number, x, y, z): BasePart
		local p = Instance.new("Part")
		p.Shape = Enum.PartType.Ball
		p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
		p.Name = "Chapa"
		p.Size = V(ancho, ancho, ancho) * e
		p.CFrame = sitio(lado, x, y, z)
		return acaba(p, lista, tinte)
	end
	local grupos: { { nombre: string, piezas: Lista, padre: BasePart, union: CFrame } } = {}
	local function cuelga(nombre: string, piezas: Lista, padre: BasePart, x, y, z)
		table.insert(grupos, { nombre = nombre, piezas = piezas, padre = padre, union = C(x * e, y * e, z * e) })
	end

	local base = Instance.new("Part")
	base.Name = "Base"
	base.Size = V(3, 0.4, 3) * e
	base.CFrame = C(0, 0.2 * e, 0)
	base.Transparency = 1
	base.Anchored, base.CanCollide, base.CanQuery, base.CanTouch, base.CastShadow = true, false, false, false, false
	base.Parent = model
	model.PrimaryPart = base
	local fijo: Lista = {} -- lo que va soldado a la base: la cadera

	------------------------------------------------------------ piernas
	montaje = "piernas"
	local gorda = d.piernas or 1
	chapa(fijo, "armazon", "bloque", 1, V(2.5, 1.2, 1.9), 0, 4.35, 0.1)
	chapa(fijo, "oro", "rodillera", 1, V(1.5, 1.7, 0.8), 0, 4.15, -1)
	chapa(fijo, "luz", "rodillera", 1, V(0.5, 0.6, 0.4), 0, 4.45, -1.4)
	for _, lado in { -1, 1 } do
		local letra = if lado < 0 then "L" else "R"
		local muslo: Lista, espinilla: Lista, pie: Lista = {}, {}, {}
		chapa(muslo, "marfil", "bloque", lado, V(1.35 * gorda, 1.7, 1.5), 1.55, 3.4, 0.05)
		bola(muslo, "armazon", lado, 1.5, 1.5, 4.1, 0.1)
		chapa(muslo, "accent", "hombrera", lado, V(1.05, 1.9, 2), 2.45, 3.95, 0.1, 0, 0, 0.12) -- faldón de la cadera
		chapa(muslo, "oro", "bloque", lado, V(1.1, 0.28, 2.1), 2.6, 3.05, 0.1, 0, 0, 0.12)
		cuelga("Hip" .. letra, muslo, base, 1.5 * lado, 4.1, 0.1)
		chapa(espinilla, "main", "bota", lado, V(2.35 * gorda, 2.35, 2.6), 1.72, 1.72, 0.1)
		chapa(espinilla, "oro", "rodillera", lado, V(1.6 * gorda, 1.7, 0.95), 1.62, 2.75, -1.05, -0.12)
		chapa(espinilla, "oro", "bloque", lado, V(2.5 * gorda, 0.38, 2.75), 1.72, 0.82, 0.1)
		chapa(espinilla, "luz", "placa", lado, V(0.8, 0.34, 0.2), 1.72, 1.45, -1.28, -0.1)
		chapa(espinilla, "armazon", "bloque", lado, V(1.2 * gorda, 1.5, 0.7), 1.72, 1.9, 1.35) -- gemelo
		cuelga("Knee" .. letra, espinilla, muslo[1], 1.6 * lado, 2.8, 0.05)
		chapa(pie, "accent", "pie", lado, V(2.3 * gorda, 0.95, 3.5), 1.72, 0.55, -0.4)
		chapa(pie, "oro", "bloque", lado, V(2.45 * gorda, 0.24, 3.6), 1.72, 0.12, -0.4)
		cuelga("Ankle" .. letra, pie, espinilla[1], 1.72 * lado, 0.85, 0.2)
	end

	------------------------------------------------------------ cuerpo y cabina
	montaje = "cuerpo"
	local torso: Lista = {}
	local nucleo = chapa(torso, "armazon", "bloque", 1, V(2.7, 1.6, 2.3), 0, 5.5, 0.1)
	nucleo.Name = "Torso"
	tubo(torso, "armazon", 1, "y", 1.1, 2, 0, 4.85, 0.1)
	chapa(torso, "marfil", "placa", 1, V(1.7, 0.8, 0.5), 0, 5.25, -1.15)
	chapa(torso, "main", "pecho", 1, V(5.3, 2, 4.3), 0, 5.95, -0.35) -- barriga de la bañera
	chapa(torso, "main", "placa", 1, V(6.2, 1.9, 1.2), 0, 7.45, -2.3) -- frontal: aquí va la cara
	for _, lado in { -1, 1 } do
		chapa(torso, "main", "bloque", lado, V(0.75, 1.7, 3.7), 2.65, 7.3, -0.2)
		chapa(torso, "oro", "bloque", lado, V(0.9, 0.26, 3.8), 2.65, 8.2, -0.2) -- borde de la bañera
		chapa(torso, "accent", "placa", lado, V(1.5, 1.5, 0.6), 2.35, 6.75, -2.65, 0, -0.35) -- pómulos
		chapa(torso, "oro", "punta", lado, V(0.5, 1.5, 0.4), 2.55, 6.2, -2.75, 0.2, -0.3, math.pi - 0.35)
	end
	chapa(torso, "accent", "bloque", 1, V(5.4, 2.5, 0.8), 0, 7.65, 1.75) -- respaldo de la cabina
	chapa(torso, "oro", "bloque", 1, V(5.5, 0.28, 0.95), 0, 8.95, 1.75)
	chapa(torso, "goma", "bloque", 1, V(4.7, 0.3, 3.4), 0, 6.75, -0.15) -- suelo
	chapa(torso, "cuero", "bloque", 1, V(2.1, 0.45, 1.8), 0, 6.72, 0.35) -- asiento
	chapa(torso, "cuero", "bloque", 1, V(2, 2.1, 0.4), 0, 7.75, 1.3, -0.08)
	for _, lado in { -1, 1 } do
		local palanca: Lista = {}
		tubo(palanca, "acero", lado, "y", 1.1, 0.2, 1.55, 7.3, -1.35)
		bola(palanca, "luz", lado, 0.45, 1.55, 7.85, -1.35)
		cuelga(if lado < 0 then "LeverL" else "LeverR", palanca, nucleo, 1.55 * lado, 6.9, -1.35)
	end

	------------------------------------------------------------ rostro del pecho
	montaje = "cabeza"
	local quijada: Lista = {}
	chapa(torso, "goma", "placa", 1, V(4.7, 1.2, 0.5), 0, 7.5, -2.95) -- visor
	if d.cara == "ciclope" then
		tubo(torso, "oro", 1, "z", 0.35, 1.25, 0, 7.5, -3.15)
		tubo(torso, "luz", 1, "z", 0.35, 0.85, 0, 7.5, -3.25)
		for _, lado in { -1, 1 } do
			chapa(torso, "luz", "ojo", lado, V(1.1, 0.24, 0.2), 1.5, 7.52, -3.18)
		end
	elseif d.cara == "soldador" then
		chapa(torso, "luz", "ojo", 1, V(1.7, 0.62, 0.24), 1.1, 7.52, -3.18)
		tubo(torso, "acero", -1, "z", 0.4, 1.1, 1.15, 7.52, -3.12) -- lente de repuesto
		tubo(torso, "luz", -1, "z", 0.4, 0.62, 1.15, 7.52, -3.2)
	else
		for _, lado in { -1, 1 } do
			local grande = if d.cara == "fiera" then 1.16 else 1
			chapa(torso, "luz", "ojo", lado, V(1.75 * grande, 0.66 * grande, 0.24), 1.12, 7.5, -3.18)
			if d.cara == "fiera" then
				chapa(torso, "luz", "ojo", lado, V(0.8, 0.26, 0.24), 1.75, 6.98, -3.1)
			end
		end
	end
	for _, lado in { -1, 1 } do
		chapa(torso, "oro", "hombrera", lado, V(2.75, 0.5, 0.85), 1.35, 8.16, -3, 0, 0, 0.24) -- ceño en V
	end
	chapa(torso, "oro", "rodillera", 1, V(0.95, 1.35, 0.7), 0, 7.95, -3.2)
	chapa(torso, "luz", "rodillera", 1, V(0.42, 0.62, 0.4), 0, 8.02, -3.5)

	-- La boca va con la mandíbula, que se abre al cargar el golpe.
	if d.boca == "mandibula" or d.boca == "fauces" then
		local ancha = if d.boca == "fauces" then 3.9 else 3.7
		chapa(quijada, "accent", "pecho", 1, V(ancha, 1.25, 1.7), 0, 5.95, -2.55)
		chapa(quijada, "oro", "bloque", 1, V(ancha * 0.96, 0.24, 1.6), 0, 6.62, -2.6)
		local dientes = if d.boca == "fauces" then 5 else 4
		for i = 1, dientes do
			local x = (i - (dientes + 1) / 2) * ancha * 0.8 / dientes
			chapa(quijada, "marfil", "punta", 1, V(0.5, 0.62, 0.42), x, 6.98, -3.12)
			if d.boca == "fauces" then
				chapa(torso, "marfil", "punta", 1, V(0.42, 0.5, 0.36), x * 0.92, 6.72, -3.02, 0, 0, math.pi)
			end
		end
		if d.boca == "mandibula" then
			for _, lado in { -1, 1 } do
				chapa(quijada, "marfil", "punta", lado, V(0.55, 1.25, 0.5), 1.62, 7.15, -3.05, 0.1, 0, -0.18) -- colmillos
			end
		end
	elseif d.boca == "dientes" then
		chapa(quijada, "accent", "pecho", 1, V(3, 1.15, 1.45), 0, 6.05, -2.5)
		for i = -1.5, 1.5 do
			chapa(quijada, "marfil", "rodillera", 1, V(0.52, 0.62, 0.3), i * 0.6, 6.55, -3.18)
		end
	elseif d.boca == "rejilla" then
		chapa(quijada, "armazon", "pecho", 1, V(2.9, 1.2, 1.4), 0, 6.1, -2.5)
		for i = -1.5, 1.5 do
			chapa(quijada, if d.cara == "ciclope" then "luz" else "oro", "bloque", 1, V(0.26, 0.8, 0.3), i * 0.56, 6.25, -3.12)
		end
	else -- barbilla
		chapa(quijada, "marfil", "pecho", 1, V(2.7, 1.2, 1.5), 0, 6.1, -2.5)
		chapa(quijada, "oro", "rodillera", 1, V(1, 1.1, 0.6), 0, 5.95, -3.1)
	end
	cuelga("Jaw", quijada, nucleo, 0, 6.5, -1.9)

	-- Cresta: lo que remata el pecho por delante de la cabina. Deja libre el centro para que se vea al piloto.
	if d.cresta == "cuernos" then
		for _, lado in { -1, 1 } do
			chapa(torso, "oro", "punta", lado, V(0.75, 3.2, 0.6), 1.95, 9.35, -2.95, 0.12, 0, -0.62)
			chapa(torso, "oro", "bloque", lado, V(0.9, 0.7, 0.8), 1.15, 8.45, -2.95, 0, 0, -0.62)
		end
	elseif d.cresta == "ceja" then
		for _, lado in { -1, 1 } do
			chapa(torso, "accent", "hombrera", lado, V(2.5, 0.8, 1.1), 1.7, 8.55, -2.75, 0, 0, 0.16)
			chapa(torso, "oro", "punta", lado, V(0.6, 1.1, 0.6), 2.75, 9.1, -2.7, 0, 0, -0.35)
		end
	elseif d.cresta == "corona" then
		for _, lado in { -1, 1 } do
			for i = 1, 3 do
				chapa(torso, if i == 2 then "luz" else "oro", "punta", lado, V(0.55, 1.9 - i * 0.28, 0.5), 0.55 + i * 0.72, 9.0 - i * 0.12, -2.85, 0.06, 0, -0.12 - i * 0.14)
			end
		end
	elseif d.cresta == "aleta" then
		for _, lado in { -1, 1 } do
			chapa(torso, "accent", "hoja", lado, V(2.2, 1.7, 0.4), 2.1, 9.05, -2.85, 0, 0.15, 0.3)
			chapa(torso, "oro", "punta", lado, V(0.5, 2.2, 0.45), 1.15, 9.25, -2.95, 0.1, 0, -0.4)
		end
	elseif d.cresta == "estrella" then
		for _, lado in { -1, 1 } do
			chapa(torso, "oro", "punta", lado, V(0.5, 1.9, 0.45), 1.5, 9, -2.95, 0.1, 0, -0.95)
		end
		chapa(torso, "oro", "estrella", 1, V(1.7, 1.7, 0.6), 0, 8.55, -3.3)
	elseif d.cresta == "taladro" then
		for _, lado in { -1, 1 } do
			chapa(torso, "oro", "punta", lado, V(0.8, 3.4, 0.65), 2.05, 9.45, -2.95, 0.12, 0, -0.66)
			chapa(torso, "luz", "punta", lado, V(0.45, 1.9, 0.4), 1.3, 8.95, -3.05, 0.12, 0, -0.42)
		end
		local cuerno = Broca.poner(model, C(0, 7.95 * e, -3.45 * e) * A(0.5, 0, 0), 1.9 * e, 1 * e, { cuerpo = ORO, helice = RANURA, punta = luz, aro = ORO_CLARO })
		for _, p in cuerno do
			p:SetAttribute("Grupo", montaje)
			table.insert(torso, p)
		end
	else -- antena
		tubo(torso, "acero", -1, "y", 2.4, 0.16, 2.3, 9.35, -2.4, 0, 0, 0.18)
		bola(torso, "luz", -1, 0.42, 2.08, 10.55, -2.4)
		chapa(torso, "oro", "punta", 1, V(0.6, 1.5, 0.5), 1.9, 8.85, -2.9, 0, 0, -0.5)
	end

	-- Casco: cierra la cabina cuando no lo conduce nadie.
	if o.casco ~= false then
		chapa(torso, "main", "casco", 1, V(3.2, 2.6, 3.2), 0, 9.55, -0.35).Name = "Casco"
		chapa(torso, "goma", "placa", 1, V(2.6, 1, 0.5), 0, 9.35, -1.85)
		chapa(torso, "marfil", "pecho", 1, V(1.7, 0.8, 0.9), 0, 8.62, -1.7)
		chapa(torso, "oro", "rodillera", 1, V(0.6, 1.5, 0.6), 0, 10.3, -1.75, -0.25)
		for _, lado in { -1, 1 } do
			chapa(torso, "luz", "ojo", lado, V(0.92, 0.42, 0.2), 0.62, 9.38, -2.08)
			tubo(torso, "oro", lado, "x", 0.4, 1.2, 1.65, 9.35, -0.3)
			chapa(torso, "oro", "hoja", lado, V(0.35, 1.7, 0.9), 1.95, 10.25, 0, 0, 0, 0)
		end
	end

	------------------------------------------------------------ espalda: mochila que se llena y toberas
	montaje = "espalda"
	chapa(torso, "armazon", "bloque", 1, V(4, 0.5, 2.4), 0, 5.55, 3.2)
	for _, lado in { -1, 1 } do
		chapa(torso, "accent", "bloque", lado, V(0.45, 2.5, 2.5), 1.95, 6.8, 3.2)
		chapa(torso, "oro", "bloque", lado, V(0.58, 0.26, 2.62), 1.95, 8.12, 3.2)
	end
	chapa(torso, "accent", "bloque", 1, V(4.2, 2.1, 0.45), 0, 6.55, 4.4)
	chapa(torso, "oro", "bloque", 1, V(4.35, 0.26, 0.6), 0, 7.68, 4.4)
	chapa(torso, "oro", "rodillera", 1, V(1.5, 1.3, 0.35), 0, 6.55, 4.72, 0, math.pi)
	local tolva = Instance.new("Model")
	tolva.Name = "Tolva"
	tolva.Parent = model
	-- El mineral: en tres pisos, para que se vea cuánto llevas sin mirar ningún número.
	local MONTON = {
		{ -1.05, 6.2, 2.6, 1.15 }, { 0.1, 6.15, 3.4, 1.3 }, { 1.1, 6.2, 2.7, 1.1 }, { -0.95, 6.85, 3.5, 1.2 }, { 0.95, 6.9, 3.6, 1.15 },
		{ 0, 7.1, 2.7, 1.25 }, { -0.75, 7.75, 3, 1.15 }, { 0.85, 7.75, 3, 1.1 }, { 0.05, 8.25, 3.4, 1.15 },
	}
	for i, m in MONTON do
		local mena = chapa(torso, if i % 3 == 0 then "oro" elseif i % 3 == 1 then "acero" else "luz", if i % 2 == 0 then "cristal" else "bloque", 1,
			V(m[4], m[4] * 0.95, m[4]), m[1], m[2], m[3], i * 0.7, i * 1.3, i * 0.4)
		mena.Name = "Mena"
		mena.Material, mena.Reflectance = LISO, 0.1
		mena.Transparency = 1
		mena:SetAttribute("Desde", (i - 0.5) / #MONTON)
		mena:SetAttribute("Grupo", nil)
		mena.Parent = tolva
	end
	for _, lado in { -1, 1 } do
		tubo(torso, "armazon", lado, "y", 1, 1.15, 1.15, 5.05, 3.5, -0.2)
		local tobera = tubo(torso, "luz", lado, "y", 0.3, 0.85, 1.15, 4.5, 3.6, -0.2)
		tobera.Name = "Nozzle"
	end
	if d.espalda == "tubos" then
		for _, lado in { -1, 1 } do
			tubo(torso, "acero", lado, "y", 3.6 - (1 - lado) * 0.5, 0.6, 2.75, 8.2, 2.9, -0.18, 0, -0.14)
			tubo(torso, "goma", lado, "y", 0.4, 0.7, 3.02, 10 - (1 - lado) * 0.5, 3.24, -0.18, 0, -0.14)
		end
	elseif d.espalda == "depositos" then
		for _, lado in { -1, 1 } do
			tubo(torso, "main", lado, "y", 3.1, 1.4, 2.95, 6.9, 3.3)
			bola(torso, "main", lado, 1.4, 2.95, 8.45, 3.3)
			tubo(torso, "oro", lado, "y", 0.3, 1.55, 2.95, 7.5, 3.3)
			tubo(torso, "luz", lado, "y", 0.25, 1.48, 2.95, 6.3, 3.3)
		end
	elseif d.espalda == "alas" or d.espalda == "estela" then
		for _, lado in { -1, 1 } do
			local ala: Lista = {}
			local fina = d.espalda == "estela"
			chapa(ala, "armazon", "bloque", lado, V(1, 0.7, 0.7), 2.6, 8, 3.6)
			chapa(ala, "accent", "hoja", lado, V(4.2, if fina then 1.8 else 2.6, 0.35), 4.9, 9.3, 3.8, 0, 0.35, 0.34)
			chapa(ala, "main", "hoja", lado, V(3.2, if fina then 1.3 else 1.9, 0.35), 4.5, 7.9, 3.9, 0, 0.45, 0.1)
			chapa(ala, "luz", "hoja", lado, V(2.6, 0.5, 0.25), 4.6, 8.8, 3.6, 0, 0.35, 0.3)
			cuelga(if lado < 0 then "WingL" else "WingR", ala, nucleo, 2.4 * lado, 8, 3.6)
		end
	elseif d.espalda == "aro" then
		local n = 12
		for i = 0, n - 1 do
			local a = i / n * math.pi * 2
			chapa(torso, if i % 3 == 0 then "luz" else "oro", "bloque", 1, V(1.75, 0.42, 0.42), math.cos(a) * 3.1, 9.7 + math.sin(a) * 3.1, 4.9, 0, 0, a + math.pi / 2)
			if i % 3 == 0 then
				chapa(torso, "oro", "punta", 1, V(0.6, 1.3, 0.4), math.cos(a) * 3.85, 9.7 + math.sin(a) * 3.85, 4.9, 0, 0, a - math.pi / 2)
			end
		end
		chapa(torso, "armazon", "bloque", 1, V(0.8, 1.6, 0.6), 0, 7.4, 4.8)
	else -- toberas
		for _, lado in { -1, 1 } do
			chapa(torso, "main", "hombrera", lado, V(1.3, 2.4, 1.5), 2.8, 7.2, 3.3, 0.2)
			tubo(torso, "oro", lado, "y", 0.5, 1.2, 2.85, 5.85, 3.1, 0.2)
			tubo(torso, "luz", lado, "y", 0.3, 0.85, 2.85, 5.6, 3.05, 0.2)
		end
	end
	if d.cola then
		local cola: Lista, punta: Lista = {}, {}
		chapa(cola, "accent", "bloque", 1, V(0.8, 0.8, 1.9), 0, 4.75, 2)
		chapa(cola, "oro", "bloque", 1, V(0.95, 0.95, 0.35), 0, 4.75, 2.9)
		chapa(punta, "main", "punta", 1, V(1.1, 3, 0.7), 0, 4.75, 4.5, math.pi / 2)
		chapa(punta, "luz", "punta", 1, V(0.5, 2, 0.75), 0, 4.75, 4.1, math.pi / 2)
		cuelga("Tail", cola, nucleo, 0, 4.75, 1.1)
		cuelga("TailTip", punta, cola[1], 0, 4.75, 3)
	end

	------------------------------------------------------------ hombros y brazos
	local taladros = 0
	for _, lado in { -1, 1 } do
		local letra = if lado < 0 then "L" else "R"
		montaje = "brazos"
		local hombro: Lista, antebrazo: Lista = {}, {}
		chapa(hombro, "armazon", "bloque", lado, V(1.35, 2.4, 1.4), 4.5, 6.55, 0.1) -- brazo
		tubo(hombro, "armazon", lado, "x", 1.8, 1.6, 3.4, 7.6, 0.1)
		local tinte = if d.remiendos and lado < 0 then "main" else "accent"
		local alto = if d.hombros == "mazo" then 3.3 else 2.9
		chapa(hombro, tinte, "hombrera", lado, V(3.2, alto, 3.9), 4.8, 8.25, 0.1)
		chapa(hombro, "oro", "hombrera", lado, V(3.4, 0.62, 4.1), 4.82, 7.02, 0.1) -- ribete
		chapa(hombro, "oro", "placa", lado, V(1.5, 1.2, 0.35), 4.65, 7.95, -1.95)
		chapa(hombro, "luz", "rodillera", lado, V(0.6, 0.75, 0.3), 4.65, 7.95, -2.12)
		if d.hombros == "rueda" then
			tubo(hombro, "acero", lado, "x", 0.45, 2.3, 6.35, 8, 0.1)
			tubo(hombro, "oro", lado, "x", 0.5, 1, 6.4, 8, 0.1)
			for i = 0, 5 do
				local a = i * math.pi / 3
				chapa(hombro, "acero", "bloque", lado, V(0.42, 0.55, 0.55), 6.35, 8 + math.sin(a) * 1.2, 0.1 + math.cos(a) * 1.2, -a)
			end
		elseif d.hombros == "mazo" then
			chapa(hombro, "main", "placa", lado, V(2.6, 2.2, 0.6), 4.8, 8.35, -2.05)
			tubo(hombro, "oro", lado, "x", 0.5, 1.7, 6.3, 8.1, 0.1)
		elseif d.hombros == "puas" then
			for i = -1, 1 do
				chapa(hombro, "oro", "punta", lado, V(0.8, 1.9 - math.abs(i) * 0.4, 0.8), 5.1 + (1 - math.abs(i)) * 0.3, 9.95 - math.abs(i) * 0.15, 0.1 + i * 1.15, i * 0.25, 0, -0.42)
			end
		elseif d.hombros == "chimeneas" then
			for _, z in { -0.75, 0.95 } do
				tubo(hombro, "armazon", lado, "y", 1.8, 1.05, 4.7, 10, z, 0, 0, -0.12)
				tubo(hombro, "luz", lado, "y", 0.2, 0.78, 4.82, 10.86, z, 0, 0, -0.12)
				tubo(hombro, "oro", lado, "y", 0.3, 1.22, 4.78, 10.55, z, 0, 0, -0.12)
			end
		elseif d.hombros == "canones" then
			tubo(hombro, "armazon", lado, "z", 4, 1, 4.6, 10.05, -0.5)
			tubo(hombro, "oro", lado, "z", 0.5, 1.25, 4.6, 10.05, -2.3)
			tubo(hombro, "luz", lado, "z", 0.2, 0.7, 4.6, 10.05, -2.6)
			chapa(hombro, "main", "bloque", lado, V(1.35, 0.9, 1.9), 4.6, 9.9, 0.5)
		elseif d.hombros == "aletas" then
			chapa(hombro, "main", "hoja", lado, V(2.6, 2.4, 0.5), 5.4, 10, 0.6, 0, 0.1, 0.25)
			chapa(hombro, "oro", "hoja", lado, V(1.8, 1.5, 0.45), 5.3, 9.7, -0.5, 0, 0.1, 0.25)
		elseif d.hombros == "taladros" then
			local cono = Broca.poner(model, sitio(lado, 5.2, 9.45, 0.1, 0, 0, -0.5) * A(math.pi / 2, 0, 0), 2.6 * e, 1.7 * e,
				{ cuerpo = ORO, helice = RANURA, punta = luz, aro = ORO_CLARO }, { zurda = lado < 0 })
			for _, p in cono do
				p:SetAttribute("Grupo", montaje)
				table.insert(hombro, p)
			end
		end
		if d.geoda then
			for i = 1, 3 do
				local c = chapa(hombro, "luz", "cristal", lado, V(0.75, 2.5 - i * 0.45, 0.75), 4.2 + i * 0.62, 10 - i * 0.18, 0.9 - i * 0.55, 0.12 * i, i, -0.2 * i)
				c.Transparency = 0.12
			end
		end
		cuelga("Shoulder" .. letra, hombro, nucleo, 3.6 * lado, 7.7, 0.1)

		if lado > 0 or d.dos then
			-- El antebrazo ES el taladro: guantelete, collar y broca, sin mano.
			local fino = chapa(antebrazo, "main", "bloque", lado, V(2.45, 2.45, 2.7), CODO.X, CODO.Y, -0.85)
			fino.Name = "Forearm"
			chapa(antebrazo, "marfil", "bloque", lado, V(1.7, 1.7, 1.3), CODO.X, CODO.Y, 0.55)
			tubo(antebrazo, "oro", lado, "z", 0.55, ficha.broca[2] + 0.35, CODO.X, CODO.Y, -2.35)
			tubo(antebrazo, "armazon", lado, "z", 0.7, ficha.broca[2] - 0.1, CODO.X, CODO.Y, -2.75)
			chapa(antebrazo, "oro", "hombrera", lado, V(0.55, 1.7, 2.2), CODO.X + 1.3, CODO.Y + 0.15, -0.85) -- blindaje de fuera
			chapa(antebrazo, "accent", "bloque", lado, V(1.3, 0.5, 2.3), CODO.X, CODO.Y + 1.35, -0.85)
			chapa(antebrazo, "luz", "bloque", lado, V(0.36, 0.2, 1.5), CODO.X, CODO.Y + 1.62, -0.85)
			cuelga("Elbow" .. letra, antebrazo, hombro[1], CODO.X * lado, CODO.Y, CODO.Z)
			montaje = "taladro"
			taladros += 1
			local caja = Instance.new("Model")
			caja.Name = if lado > 0 then "Drill" else "Drill2"
			caja.Parent = model
			local broca, largo = Broca.poner(caja, C(CODO.X * lado * e, CODO.Y * e, -BOCA * e), ficha.broca[1] * e, ficha.broca[2] * e,
				{ cuerpo = oro, helice = if d.regio or d.geoda then luz else RANURA, punta = RGB(255, 236, 184), aro = ORO_CLARO }, { zurda = lado < 0, neon = d.regio or d.geoda })
			for _, p in broca do
				p:SetAttribute("Grupo", montaje)
			end
			-- El vástago del pistón: metido en el guantelete en reposo, a la vista cuando la broca sale hacia la roca.
			local sale, grueso = ficha.piston + 0.3, ficha.broca[2] * 0.42
			tubo(broca, "acero", lado, "z", sale, grueso, CODO.X, CODO.Y, sale / 2 - BOCA - 0.1)
			for i = 1, 2 do
				tubo(broca, "armazon", lado, "z", 0.24, grueso * 1.28, CODO.X, CODO.Y, sale * 0.33 * i - BOCA)
			end
			local tip = Instance.new("Part")
			tip.Name = "Tip"
			tip.Size = V(0.2, 0.2, 0.2) * e
			tip.CFrame = C(CODO.X * lado * e, CODO.Y * e, -BOCA * e - largo)
			tip.Transparency = 1
			tip.Anchored, tip.CanCollide, tip.CanTouch, tip.CanQuery, tip.CastShadow = true, false, false, false, false
			tip.Parent = caja
			local punta = Instance.new("Attachment")
			punta.Name = "DrillTip"
			punta.Parent = tip
			table.insert(broca, tip)
			cuelga(if lado > 0 then "DrillSpin" else "DrillSpin2", broca, antebrazo[1], CODO.X * lado, CODO.Y, -BOCA)
		else
			-- El otro brazo: guantelete y puño.
			chapa(antebrazo, "marfil", "bloque", lado, V(1.35, 1.2, 1.4), 4.55, 5.15, 0.05)
			chapa(antebrazo, "main", "bota", lado, V(2.3, 2, 2.4), 4.6, 4.05, 0)
			chapa(antebrazo, "oro", "bloque", lado, V(2.45, 0.36, 2.55), 4.6, 3.2, 0)
			chapa(antebrazo, "goma", "bloque", lado, V(1.6, 1.35, 1.7), 4.6, 2.45, -0.05)
			chapa(antebrazo, "oro", "placa", lado, V(1.45, 0.7, 0.4), 4.6, 2.65, -0.98)
			chapa(antebrazo, "goma", "bloque", lado, V(0.55, 0.85, 0.7), 3.75, 2.55, -0.5)
			cuelga("ElbowL", antebrazo, hombro[1], -4.55, 5.5, 0.1)
		end
	end

	------------------------------------------------------------ juntas, luz y atributos
	for _, p in fijo do
		soldar(base, p)
	end
	local colgadas = {}
	for _, g in grupos do
		for i, p in g.piezas do
			colgadas[p] = true
			if i > 1 then
				soldar(g.piezas[1], p)
			end
		end
	end
	for _, p in torso do
		if p ~= nucleo then
			soldar(nucleo, p)
		end
	end
	for _, g in grupos do
		motor(g.nombre, g.padre, g.piezas[1], g.union)
	end
	motor("Waist", base, nucleo, C(0, 4.9 * e, 0.1 * e))
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Massless = true
		end
	end
	local farol = Instance.new("PointLight")
	farol.Color, farol.Range, farol.Brightness, farol.Shadows = luz, 14 * e, 0.9, false
	farol.Parent = nucleo

	local largo, ancho = ficha.broca[1], ficha.broca[2]
	model:SetAttribute("Meca", def.id or numero)
	model:SetAttribute("Modo", "mina")
	model:SetAttribute("Scale", 0.5 * e)
	model:SetAttribute("Height", 11.5 * e)
	model:SetAttribute("PilotoY", PILOTO_Y * e)
	model:SetAttribute("CockpitFloor", 6.9 * e)
	model:SetAttribute("Codo", CODO * e)
	if d.dos then
		model:SetAttribute("Codo2", V(-CODO.X, CODO.Y, CODO.Z) * e)
	end
	model:SetAttribute("Broca", largo * e)
	model:SetAttribute("BrocaBase", (BOCA + CODO.Z) * e)
	model:SetAttribute("BrocaAncho", ancho * e)
	model:SetAttribute("Piston", ficha.piston * e)
	model:SetAttribute("ArmOffset", CODO.X * e)
	model:SetAttribute("DrillReach", (BOCA + largo) * e)
	model:SetAttribute("DrillY", CODO.Y * e)
	model:SetAttribute("Range", Catalogo.ALCANCE * e)
	model:SetAttribute("Luz", luz)
	return model
end

-- Suelta las piezas para que las lleve la física (servidor, al montar) o deja anclada solo la base (cliente,
-- para animarlo sin moverse del sitio).
function MecaModelos.soltar(model: Model, baseAnclada: boolean?)
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then
			p.Anchored = baseAnclada == true and p == model.PrimaryPart
		end
	end
end

------------------------------------------------------------------ posturas
-- Giros de cada motor, en radianes (x, y, z). Las posturas van de una clave a la siguiente según t.
local POSTURAS = {
	reposo = { { t = 0, giros = {} } },
	guardia = { { t = 0, giros = {
		Waist = { -0.05, 0.25, 0 }, ShoulderR = { 0.35, 0, 0.06 }, ElbowR = { 0.12, 0, 0 }, ShoulderL = { -0.25, 0, -0.22 }, ElbowL = { 1.1, 0, 0 },
		HipL = { 0.3, 0, 0 }, KneeL = { -0.38, 0, 0 }, AnkleL = { 0.08, 0, 0 }, HipR = { -0.22, 0, 0 }, KneeR = { -0.18, 0, 0 }, AnkleR = { 0.4, 0, 0 },
	} } },
	-- Dentro de la roca, encogido; estira el brazo de la broca hacia arriba y rompe; cae de pie en guardia.
	revienta = {
		{ t = 0, giros = { Waist = { -0.75, 0, 0 }, ShoulderR = { 0.5, 0, 0 }, ElbowR = { 0.5, 0, 0 }, ShoulderL = { 0.7, 0, 0 }, ElbowL = { 1.5, 0, 0 },
			HipL = { 1.2, 0, 0 }, KneeL = { -1.7, 0, 0 }, AnkleL = { 0.5, 0, 0 }, HipR = { 1.2, 0, 0 }, KneeR = { -1.7, 0, 0 }, AnkleR = { 0.5, 0, 0 } } },
		{ t = 0.35, giros = { Waist = { -0.3, -0.3, 0 }, ShoulderR = { 1, 0, 0 }, ElbowR = { 0.4, 0, 0 }, ShoulderL = { 0.3, 0, -0.3 }, ElbowL = { 1.2, 0, 0 },
			HipL = { 0.8, 0, 0 }, KneeL = { -1.1, 0, 0 }, AnkleL = { 0.3, 0, 0 }, HipR = { 0.6, 0, 0 }, KneeR = { -1, 0, 0 }, AnkleR = { 0.4, 0, 0 } } },
		{ t = 0.6, giros = { Waist = { 0.18, 0.3, 0.05 }, ShoulderR = { 1.75, 0, 0.12 }, ElbowR = { 0.12, 0, 0 }, ShoulderL = { -0.5, 0, -0.55 }, ElbowL = { 0.5, 0, 0 },
			HipL = { 0.25, 0, 0 }, KneeL = { -0.5, 0, 0 }, AnkleL = { 0.25, 0, 0 }, HipR = { -0.35, 0, 0 }, KneeR = { -0.25, 0, 0 }, AnkleR = { 0.6, 0, 0 } } },
		{ t = 0.78, giros = { Waist = { 0.08, 0.35, 0.03 }, ShoulderR = { 1.62, 0, 0.1 }, ElbowR = { 0.15, 0, 0 }, ShoulderL = { -0.3, 0, -0.4 }, ElbowL = { 0.8, 0, 0 },
			HipL = { 0.32, 0, 0 }, KneeL = { -0.4, 0, 0 }, AnkleL = { 0.08, 0, 0 }, HipR = { -0.25, 0, 0 }, KneeR = { -0.2, 0, 0 }, AnkleR = { 0.45, 0, 0 } } },
		{ t = 1, giros = "guardia" },
	},
}
MecaModelos.POSTURAS = POSTURAS

local function claves(nombre: string)
	local lista = POSTURAS[nombre]
	return lista or POSTURAS.reposo
end
local function giros(clave): { [string]: { number } }
	return if type(clave.giros) == "string" then (POSTURAS :: any)[clave.giros][1].giros else clave.giros
end

-- Coloca el modelo en una postura (t de 0 a 1). Sirve en el servidor, en el cliente y dentro de un ViewportFrame.
-- anclado: mueve también las piezas a mano, para modelos anclados o en un visor sin física.
function MecaModelos.postura(model: Model, nombre: string, t: number?, anclado: boolean?)
	local lista = claves(nombre)
	local cuando = math.clamp(t or 0, 0, 1)
	local a, b = lista[1], lista[1]
	for i, clave in lista do
		if clave.t <= cuando then
			a, b = clave, lista[i + 1] or clave
		end
	end
	local parte = if b.t > a.t then (cuando - a.t) / (b.t - a.t) else 0
	parte = parte * parte * (3 - 2 * parte)
	local ga, gb = giros(a), giros(b)
	local motores = {}
	for _, m in model:GetDescendants() do
		if m:IsA("Motor6D") then
			local reposo = m:GetAttribute("Reposo")
			if not reposo then
				reposo = m.C0
				m:SetAttribute("Reposo", reposo)
			end
			local x, y = ga[m.Name] or { 0, 0, 0 }, gb[m.Name] or { 0, 0, 0 }
			m.C0 = reposo * A(x[1] + (y[1] - x[1]) * parte, x[2] + (y[2] - x[2]) * parte, x[3] + (y[3] - x[3]) * parte)
			table.insert(motores, m)
		end
	end
	if anclado then
		MecaModelos.asentar(model, motores)
	end
end

-- Recoloca las piezas ancladas según sus motores (lo que haría la física si estuvieran sueltas).
function MecaModelos.asentar(model: Model, motores: { Motor6D }?)
	local base = model.PrimaryPart
	if not base then
		return
	end
	local lista: { Motor6D } = motores or {}
	if not motores then
		for _, m in model:GetDescendants() do
			if m:IsA("Motor6D") then
				table.insert(lista, m)
			end
		end
	end
	local hijas: { [Instance]: { Motor6D } } = {}
	for _, m in lista do
		local padre = m.Part0 :: BasePart
		hijas[padre] = hijas[padre] or {}
		table.insert(hijas[padre], m)
	end
	local soldadas: { [Instance]: { BasePart } } = {}
	for _, w in model:GetDescendants() do
		if w:IsA("WeldConstraint") and w.Part0 and w.Part1 then
			soldadas[w.Part0] = soldadas[w.Part0] or {}
			table.insert(soldadas[w.Part0], w.Part1)
		end
	end
	local function mueve(pieza: BasePart, nuevo: CFrame)
		local viejo = pieza.CFrame
		for _, p in soldadas[pieza] or {} do
			p.CFrame = nuevo * viejo:ToObjectSpace(p.CFrame)
		end
		pieza.CFrame = nuevo
		for _, m in hijas[pieza] or {} do
			local hija = m.Part1 :: BasePart
			mueve(hija, nuevo * m.C0 * m.C1:Inverse())
		end
	end
	mueve(base, base.CFrame)
end

return MecaModelos
