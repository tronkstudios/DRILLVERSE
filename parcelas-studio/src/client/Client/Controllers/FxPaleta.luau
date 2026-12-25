-- El lenguaje de los efectos en datos: qué forma, qué luz y qué movimiento tiene cada cosa. Aquí no se crea nada.
--   CAPAS      cada partícula de la casa (la dibuja FxFondo). Fijo todo menos color, talla y dirección.
--   MATERIAL   cómo se golpea y cómo se rompe cada material de RockFeel (la usa FxRoca)
--   NIVEL      el aliento propio de cada profundidad, de la 1 a la 6
--   GRIETA     cómo se abre la roca de cada material (la usa FxGrietas)
-- Reglas: la energía va viva y la materia apagada; la forma dice el material y el color dice el mineral, así se
-- entiende sin distinguir colores; la fuerza solo baja: destello, cuerpo y resto.
-- Las texturas son las que trae Roblox: ni una imagen nueva.
local RGB = Color3.fromRGB
local V = Vector3.new

local FxPaleta = {}

local T = "rbxasset://textures/particles/"
local HUMO = T .. "smoke_main.dds"
local ESTRELLA = T .. "sparkles_main.dds"
local LUZ = T .. "explosion01_implosion_main.dds"
local ANILLO = T .. "explosion01_shockwave_main.dds"
local SELLO = T .. "forcefield_vortex_main.dds"
local HEBRAS = T .. "fire_main.dds"
FxPaleta.TEXTURAS = { humo = HUMO, estrella = ESTRELLA, luz = LUZ, anillo = ANILLO, sello = SELLO, hebras = HEBRAS }

FxPaleta.COLOR = {
	blanco = Color3.new(1, 1, 1),
	oro = RGB(255, 200, 70),
	moneda = RGB(255, 206, 84),
	calor = RGB(255, 138, 31),
	ascua = RGB(255, 104, 28),
	hielo = RGB(196, 238, 255),
	noche = RGB(40, 34, 58),
	vapor = RGB(232, 240, 246),
	rayo = RGB(150, 214, 255),
	bien = RGB(126, 232, 140),
}

------------------------------------------------------------------ CAPAS
-- tamano y alfa: pares tiempo, valor. vida, ritmo: de, a. abre: grados. nace: cuánto blanco lleva al salir (0 a 1).
-- plana: tumbada en el suelo (o de cara a la dirección). copias: emisores que se guardan. giro: grados por segundo.
-- suave: la capa que la sustituye con «reducir destellos». barre: no sale con «reducir movimiento».
FxPaleta.CAPAS = {
	-- Materia: la ilumina la escena y no brilla. El humo de Roblox es muy transparente (0,33 en lo más denso), así que
	-- nace opaco: con medias tintas no se ve.
	polvo = { copias = 4, Texture = HUMO, LightInfluence = 0.9, Drag = 4.5, Acceleration = V(0, 1.4, 0), giro = 45, vueltas = true,
		tamano = { 0, 0.7, 0.25, 1.8, 1, 2.8 }, alfa = { 0, 0, 0.3, 0.2, 1, 1 }, vida = { 0.45, 0.9 }, ritmo = { 4, 10 }, abre = 30 },
	polvo_lento = { copias = 3, Texture = HUMO, LightInfluence = 0.9, Drag = 2.2, Acceleration = V(0, -0.8, 0), giro = 18, vueltas = true,
		tamano = { 0, 1.2, 0.35, 2.8, 1, 4 }, alfa = { 0, 0.2, 0.35, 0.25, 1, 1 }, vida = { 0.9, 1.6 }, ritmo = { 3, 9 }, abre = 60 },
	onda_polvo = { copias = 3, plana = true, barre = true, Texture = ANILLO, LightInfluence = 0.9, ZOffset = 0.3,
		tamano = { 0, 1.4, 0.35, 7.6, 1, 10.5 }, alfa = { 0, 0, 0.45, 0.2, 1, 1 }, vida = { 0.5, 0.5 }, ritmo = { 0.001, 0.001 }, abre = 0 },
	escarcha = { copias = 3, Texture = HUMO, LightInfluence = 0.6, LightEmission = 0.12, Drag = 3.2, Acceleration = V(0, -3.5, 0), giro = 26, vueltas = true,
		tamano = { 0, 0.5, 0.35, 1.6, 1, 2.6 }, alfa = { 0, 0.1, 0.35, 0.3, 1, 1 }, vida = { 0.6, 1.2 }, ritmo = { 2, 7 }, abre = 50 },
	humo = { copias = 3, Texture = HUMO, LightInfluence = 0.9, Drag = 2, Acceleration = V(0, 6, 0), giro = 30, vueltas = true,
		tamano = { 0, 0.6, 0.4, 1.9, 1, 3.2 }, alfa = { 0, 0, 0.4, 0.25, 1, 1 }, vida = { 0.7, 1.4 }, ritmo = { 2, 6 }, abre = 35 },
	vapor = { copias = 3, Texture = HUMO, LightInfluence = 0.5, LightEmission = 0.1, Drag = 3.4, Acceleration = V(0, 5, 0), giro = 40, vueltas = true,
		tamano = { 0, 0.4, 0.4, 1.7, 1, 2.8 }, alfa = { 0, 0.1, 0.5, 0.35, 1, 1 }, vida = { 0.45, 0.95 }, ritmo = { 9, 17 }, abre = 14 },

	-- Nube grande y lenta: la bruma de las cascadas y la polvareda de los mecas.
	bruma = { copias = 3, Texture = HUMO, LightInfluence = 0.6, LightEmission = 0.1, Drag = 1.6, Acceleration = V(0, 0.9, 0), giro = 14, vueltas = true,
		tamano = { 0, 1.6, 0.3, 4.2, 1, 6.4 }, alfa = { 0, 0.35, 0.12, 0, 0.55, 0.3, 1, 1 }, vida = { 1.3, 2.3 }, ritmo = { 3, 8 }, abre = 70 },

	-- La luz solo suma del todo en lo que quema (metal, fogonazo). Lo que lleva el color del mineral suma a medias
	-- (LightEmission baja): sumando del todo, cualquier color acaba blanco.
	-- Trazos: siguen su propia velocidad. Con Squash negativo se alargan en la dirección en que van.
	chispa = { copias = 4, traza = true, Texture = LUZ, LightEmission = 0.55, Brightness = 1.7, Drag = 1.8, Acceleration = V(0, -62, 0), ZOffset = 0.25,
		tamano = { 0, 0.55, 1, 0 }, aplasta = { 0, -1.3, 1, -0.4 }, alfa = { 0, 0, 1, 0.1 }, vida = { 0.2, 0.46 }, ritmo = { 14, 30 }, abre = 48, nace = 0.45 },
	chispa_larga = { copias = 4, traza = true, Texture = LUZ, LightEmission = 1, Brightness = 3, Drag = 1.1, Acceleration = V(0, -88, 0), ZOffset = 0.25,
		tamano = { 0, 0.5, 0.7, 0.32, 1, 0 }, aplasta = { 0, -2.4, 1, -1 }, alfa = { 0, 0, 1, 0 }, vida = { 0.28, 0.6 }, ritmo = { 30, 62 }, abre = 40, nace = 0.75 },
	astilla = { copias = 4, traza = true, Texture = LUZ, LightEmission = 0.4, Brightness = 1.5, Drag = 2.6, Acceleration = V(0, -20, 0), ZOffset = 0.25,
		tamano = { 0, 0.75, 0.6, 0.55, 1, 0 }, aplasta = { 0, -1.9, 1, -0.9 }, alfa = { 0, 0, 1, 0.1 }, vida = { 0.34, 0.78 }, ritmo = { 11, 25 }, abre = 58, nace = 0.35 },
	gota = { copias = 3, traza = true, Texture = LUZ, LightEmission = 0.25, LightInfluence = 0.3, Drag = 0.6, Acceleration = V(0, -78, 0),
		tamano = { 0, 0.34, 0.8, 0.28, 1, 0.05 }, aplasta = { 0, -0.9, 1, -0.4 }, alfa = { 0, 0.05, 1, 0.2 }, vida = { 0.4, 0.8 }, ritmo = { 10, 21 }, abre = 42, nace = 0.35 },
	fuente = { copias = 3, traza = true, Texture = LUZ, LightEmission = 0.45, Brightness = 1.6, Drag = 1.4, Acceleration = V(0, -58, 0), ZOffset = 0.25,
		tamano = { 0, 0.7, 0.6, 0.5, 1, 0 }, aplasta = { 0, -1.2, 1, -0.3 }, alfa = { 0, 0, 1, 0.1 }, vida = { 0.4, 0.75 }, ritmo = { 20, 36 }, abre = 24, nace = 0.4 },

	-- Puntos: salen deprisa y se quedan colgados.
	brasa = { copias = 4, Texture = LUZ, LightEmission = 0.5, Brightness = 1.7, Drag = 2.4, Acceleration = V(0, 13, 0),
		tamano = { 0, 0.46, 0.7, 0.32, 1, 0 }, alfa = { 0, 0, 1, 0 }, vida = { 0.6, 1.3 }, ritmo = { 5, 14 }, abre = 55, nace = 0.25 },
	mota = { copias = 4, Texture = LUZ, LightEmission = 0.4, Brightness = 1.5, Drag = 5, Acceleration = V(0, 1.2, 0),
		tamano = { 0, 0, 0.12, 0.5, 0.7, 0.36, 1, 0 }, alfa = { 0, 0, 1, 0 }, vida = { 0.8, 1.5 }, ritmo = { 8, 22 }, abre = 180, nace = 0.2 },
	copo = { copias = 6, Texture = ESTRELLA, LightEmission = 0.35, Brightness = 1.4, LightInfluence = 0.2, Drag = 3, Acceleration = V(0, -5, 0), giro = 130, vueltas = true,
		tamano = { 0, 0, 0.15, 0.7, 0.8, 0.55, 1, 0 }, alfa = { 0, 0, 1, 0.2 }, vida = { 0.7, 1.4 }, ritmo = { 3, 9 }, abre = 70, nace = 0.5 },
	burbuja = { copias = 2, Texture = ANILLO, LightEmission = 0.5, LightInfluence = 0.2, Drag = 2, Acceleration = V(0, 5, 0),
		tamano = { 0, 0.2, 0.3, 0.7, 0.92, 0.85, 1, 1.4 }, alfa = { 0, 0.1, 0.9, 0.2, 1, 1 }, vida = { 0.8, 1.7 }, ritmo = { 1.5, 5 }, abre = 40, nace = 0.5 },

	-- Un solo dibujo cada vez.
	contacto = { copias = 3, sola = true, Texture = LUZ, LightEmission = 1, Brightness = 1.6, ZOffset = 0.5,
		tamano = { 0, 0.9, 0.35, 1.15, 1, 0.5 }, alfa = { 0, 0.25, 0.5, 0.5, 1, 1 }, vida = { 0.22, 0.22 }, ritmo = { 0, 0 }, abre = 0, nace = 0.45 },
	destello = { copias = 5, sola = true, suave = "guino", Texture = ESTRELLA, LightEmission = 1, Brightness = 2.2, ZOffset = 1, giro = 50,
		tamano = { 0, 0.3, 0.22, 2, 1, 0 }, alfa = { 0, 0, 0.6, 0.1, 1, 0.6 }, vida = { 0.24, 0.32 }, ritmo = { 0, 0 }, abre = 0, nace = 0.55 },
	guino = { copias = 6, sola = true, Texture = ESTRELLA, LightEmission = 1, Brightness = 1.7, ZOffset = 0.8, giro = 40,
		tamano = { 0, 0, 0.4, 1.1, 1, 0 }, alfa = { 0, 0.1, 1, 0.3 }, vida = { 0.55, 0.8 }, ritmo = { 0, 0 }, abre = 0, nace = 0.5 },
	fogonazo = { copias = 3, sola = true, suave = "halo", Texture = LUZ, LightEmission = 1, Brightness = 2.6, ZOffset = 1,
		tamano = { 0, 2.6, 0.25, 4.4, 1, 5 }, alfa = { 0, 0.05, 0.3, 0.35, 1, 1 }, vida = { 0.12, 0.12 }, ritmo = { 0, 0 }, abre = 0, nace = 0.5 },
	halo = { copias = 3, sola = true, Texture = LUZ, LightEmission = 0.6, Brightness = 1.2, ZOffset = 0.4,
		tamano = { 0, 3, 0.3, 5, 1, 5.6 }, alfa = { 0, 0.4, 0.4, 0.6, 1, 1 }, vida = { 0.5, 0.5 }, ritmo = { 0, 0 }, abre = 0, nace = 0.1 },
	aro = { copias = 3, sola = true, barre = true, Texture = ANILLO, LightEmission = 1, Brightness = 2, ZOffset = 0.7,
		tamano = { 0, 0.8, 0.4, 3.4, 1, 4.4 }, alfa = { 0, 0.05, 0.4, 0.35, 1, 1 }, vida = { 0.24, 0.24 }, ritmo = { 0, 0 }, abre = 0, nace = 0.35 },
	onda = { copias = 4, plana = true, sola = true, barre = true, Texture = ANILLO, LightEmission = 0.75, Brightness = 2.6, ZOffset = 0.4,
		tamano = { 0, 1.6, 0.3, 9, 1, 13 }, alfa = { 0, 0.05, 0.35, 0.35, 1, 1 }, vida = { 0.46, 0.46 }, ritmo = { 0.001, 0.001 }, abre = 0, nace = 0.25 },
	junta = { copias = 2, sola = true, barre = true, Texture = LUZ, LightEmission = 1, Brightness = 1.8, ZOffset = 0.9,
		tamano = { 0, 5, 1, 0.9 }, alfa = { 0, 0.95, 0.7, 0.35, 1, 0 }, vida = { 0.15, 0.15 }, ritmo = { 0, 0 }, abre = 0, nace = 0.2 },
	onda_dentro = { copias = 2, plana = true, sola = true, barre = true, Texture = ANILLO, LightEmission = 0.9, Brightness = 1.6, ZOffset = 0.4,
		tamano = { 0, 10, 0.7, 2.6, 1, 0.4 }, alfa = { 0, 1, 0.35, 0.35, 0.85, 0.1, 1, 0.6 }, vida = { 0.42, 0.42 }, ritmo = { 0.001, 0.001 }, abre = 0, nace = 0.2 },
	sello = { copias = 2, plana = true, sola = true, Texture = SELLO, LightEmission = 1, Brightness = 2.4, ZOffset = 0.4, giro = 70,
		tamano = { 0, 2, 0.2, 7, 0.8, 7.6, 1, 8.4 }, alfa = { 0, 0.6, 0.15, 0.05, 0.7, 0.25, 1, 1 }, vida = { 1.1, 1.1 }, ritmo = { 0.001, 0.001 }, abre = 0, nace = 0.2 },
}

------------------------------------------------------------------ MATERIALES
-- Cada fila: { capa, cantidad, color, talla?, ritmo?, abre? }. Color: "mineral", "piedra", "polvo" o un Color3.
-- «polvo» es la piedra aclarada y apagada, y se oscurece con la profundidad.
-- trozo: molde de los fragmentos (Talla; nunca «Bisel», «Suave» ni «Diamante», que sueltos parecen cubos), cuánto se
-- alarga, cómo de fino es (lasca) y cómo se mueve. punto: la luz pequeña donde toca la broca.
-- roce: lo mínimo, para la broca de un robot.
FxPaleta.MATERIAL = {
	stone = { -- pesa: polvo a ras y cascotes
		punto = RGB(255, 226, 176),
		golpe = { { "polvo", 2, "polvo", 0.7 }, { "chispa", 3, RGB(255, 214, 150) } },
		roce = { "polvo", 1, "polvo", 0.5 },
		rotura = { { "polvo", 9, "polvo", 1.4, 1.3, 180 }, { "chispa", 6, RGB(255, 214, 150), 1, 1.2, 120 } },
		trozo = { molde = "Roca", alarga = 1, material = Enum.Material.Slate, cae = 95, bota = 0.3, mineral = 0.3 },
	},
	metal = { -- corta: abanico de chispas largas que caen
		punto = RGB(255, 178, 74),
		golpe = { { "chispa_larga", 9, RGB(255, 172, 62) }, { "polvo", 1, RGB(120, 120, 128), 0.5 } },
		roce = { "chispa_larga", 2, RGB(255, 172, 62), 0.7 },
		rotura = { { "chispa_larga", 22, RGB(255, 172, 62), 1.4, 1, 100 }, { "polvo", 3, RGB(120, 120, 128), 1, 1, 180 } },
		trozo = { molde = "Ala", alarga = 1.7, fino = 0.45, material = Enum.Material.Metal, cae = 110, bota = 0.5, mineral = 0.55 },
	},
	crystal = { -- canta: esquirlas y un destello de cuatro puntas
		punto = "mineral",
		golpe = { { "astilla", 5, "mineral" }, { "destello", 1, "mineral", 0.7 } },
		roce = { "astilla", 1, "mineral", 0.7 },
		rotura = { { "astilla", 14, "mineral", 1.4, 1.2, 180 }, { "copo", 5, "mineral", 1, 1.3, 180 } },
		trozo = { molde = "Cristal", alarga = 2.1, material = Enum.Material.Glass, cae = 70, bota = 0.42, mineral = 0.9, alfa = 0.15 },
	},
	ice = { -- respira: niebla baja y copos
		punto = RGB(214, 244, 255),
		golpe = { { "escarcha", 3, RGB(222, 244, 255) }, { "copo", 3, RGB(214, 244, 255) } },
		roce = { "escarcha", 1, RGB(222, 244, 255), 0.7 },
		rotura = { { "escarcha", 8, RGB(222, 244, 255), 1.4, 1.4, 180 }, { "copo", 8, RGB(214, 244, 255), 1, 1.6, 180 }, { "astilla", 5, RGB(214, 244, 255), 1, 1, 180 } },
		trozo = { molde = "Cristal", alarga = 1.6, material = Enum.Material.Ice, cae = 80, bota = 0.2, mineral = 0.12, color = RGB(176, 232, 255), alfa = 0.25 },
	},
	lava = { -- arde: brasas que suben y gotas que caen
		punto = RGB(255, 140, 48),
		golpe = { { "brasa", 5, RGB(255, 120, 34) }, { "gota", 3, RGB(255, 150, 40) }, { "humo", 1, RGB(74, 62, 60), 0.6 } },
		roce = { "brasa", 1, RGB(255, 120, 34), 0.8 },
		rotura = { { "brasa", 13, RGB(255, 120, 34), 1.4, 1.4, 180 }, { "gota", 8, RGB(255, 150, 40), 1.4, 1.2, 110 }, { "humo", 4, RGB(74, 62, 60), 1.4, 1.3, 180 } },
		trozo = { molde = "Roca", alarga = 1, material = Enum.Material.Basalt, cae = 85, bota = 0.2, mineral = 0.45, neon = true },
	},
	cosmic = { -- flota: motas que se quedan colgadas y un aro
		punto = "mineral",
		golpe = { { "mota", 6, "mineral", 0.8 }, { "astilla", 2, "mineral", 0.7 } },
		roce = { "mota", 1, "mineral", 0.7 },
		rotura = { { "mota", 18, "mineral", 1.4, 1.5 }, { "astilla", 6, "mineral", 1.4, 1.2, 180 }, { "aro", 1, "mineral", 1.4 } },
		trozo = { molde = "Cristal", alarga = 1.8, material = Enum.Material.Neon, cae = 16, bota = 0.6, mineral = 0.8 },
	},
}

-- Púas de la corona de la capa 4: siempre cristal, sea cual sea la roca.
FxPaleta.DRUSA = { molde = "Cristal", alarga = 3, material = Enum.Material.Neon, cae = 46, bota = 0, mineral = 1 }

-- Papelillos y hojas: láminas que caen despacio.
FxPaleta.PAPEL = { molde = "Ala", alarga = 1.6, fino = 0.14, material = Enum.Material.SmoothPlastic, cae = 24, bota = 0, mineral = 1 }

------------------------------------------------------------------ PROFUNDIDAD
-- Cada hondura rompe a su manera. Se distinguen por la forma del movimiento, no por la cantidad:
--   1 cascarón: un aro de polvo a ras          2 veta: dos chorros, a izquierda y derecha
--   3 gruta: polvo de gema que se queda en el aire   4 drusa: corona de púas hacia arriba
--   5 fragua: el suelo se raja y suben brasas  6 corazón: la luz entra, se para y sale
-- oscuro: cuánto se apaga el polvo. trozos: talla de los fragmentos. espera: s que tarda en abrirse.
FxPaleta.NIVEL = {
	{ nombre = "cascaron", oscuro = 0, trozos = 1, espera = 0 },
	{ nombre = "veta", oscuro = 0.12, trozos = 1.05, espera = 0 },
	{ nombre = "gruta", oscuro = 0.22, trozos = 1.1, espera = 0 },
	{ nombre = "drusa", oscuro = 0.32, trozos = 1.16, espera = 0 },
	{ nombre = "fragua", oscuro = 0.42, trozos = 1.24, espera = 0 },
	{ nombre = "corazon", oscuro = 0.5, trozos = 1.32, espera = 0.13 },
}

------------------------------------------------------------------ GRIETAS
-- ramas y tramos: cuántas líneas y de cuántos trozos. ancho: studs junto al golpe. quiebra: grados que se tuerce.
-- brilla: 0 mate, 1 luz. calma: color al que se enfría. reparte: grados que ocupan las ramas (360 = estrella).
-- hueco: parte de cada tramo que no se dibuja. late: vaivén por segundo del brillo.
FxPaleta.GRIETA = {
	stone = { ramas = 4, tramos = 2, ancho = 0.17, largo = 2.3, quiebra = 46, reparte = 360, brilla = 0, color = RGB(34, 29, 30), claro = RGB(214, 204, 190) },
	metal = { ramas = 3, tramos = 1, ancho = 0.12, largo = 2.5, quiebra = 0, reparte = 34, brilla = 1, color = RGB(255, 158, 48), calma = RGB(92, 60, 52) },
	crystal = { ramas = 5, tramos = 1, ancho = 0.085, largo = 2.7, quiebra = 8, reparte = 360, brilla = 0.9, mineral = 0.45 },
	ice = { ramas = 5, tramos = 2, ancho = 0.075, largo = 2.1, quiebra = 24, reparte = 360, brilla = 0.45, color = RGB(236, 250, 255) },
	lava = { ramas = 4, tramos = 2, ancho = 0.21, largo = 2.2, quiebra = 34, reparte = 360, brilla = 1, color = RGB(255, 168, 44), calma = RGB(188, 40, 18), late = 7 },
	cosmic = { ramas = 5, tramos = 2, ancho = 0.09, largo = 2.6, quiebra = 28, reparte = 360, brilla = 1, mineral = 0.35, hueco = 0.38 },
}

------------------------------------------------------------------ AYUDAS DE COLOR
local GRIS = RGB(150, 146, 142)
local HONDO = RGB(44, 38, 56)

function FxPaleta.luz(color: Color3): number
	return color.R * 0.299 + color.G * 0.587 + color.B * 0.114
end

-- Un mineral casi negro (carbón, obsidiana) no puede dar luz negra: su energía se aclara.
function FxPaleta.energia(color: Color3): Color3
	local l = FxPaleta.luz(color)
	return if l < 0.42 then color:Lerp(FxPaleta.COLOR.blanco, 0.42 - l) else color
end

-- Polvo de una piedra: aclarado, casi gris y más oscuro cuanto más hondo.
function FxPaleta.polvo(piedra: Color3, nivel: number?): Color3
	local n = FxPaleta.NIVEL[math.clamp(nivel or 1, 1, 6)]
	return piedra:Lerp(FxPaleta.COLOR.blanco, 0.32):Lerp(GRIS, 0.4):Lerp(HONDO, n.oscuro)
end

-- "mineral", "piedra", "polvo" o un Color3 ya puesto.
function FxPaleta.tinta(que: any, info: any): Color3
	if que == "mineral" then
		return FxPaleta.energia(info.color)
	elseif que == "piedra" then
		return info.piedra
	elseif que == "polvo" then
		return FxPaleta.polvo(info.piedra, info.nivel)
	end
	return que
end

return FxPaleta
