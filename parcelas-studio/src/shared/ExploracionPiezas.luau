-- Las piezas de la exploración: los doce hitos, los doce secretos de detrás de la cascada, la torre de los
-- miradores con su catalejo y el mojón que se enciende al descubrir (qué es cada sitio: Config/Exploracion).
-- Cada receta es una lista de piezas en su propio sitio: el suelo en y = 0 y el frente hacia -Z. No crea nada
-- por su cuenta: `monta` las pone en el mundo con las tallas de siempre (TallasDrillverse), sin mallas ni
-- texturas nuevas, sin sombras y sin luces.
--   { forma, nombre, tamaño, sitio, color, solido, neon, tr }
-- El nombre es lo que mueve ExploracionController («Ojo», «Badajo»...). Si cambia aquí, cambia allí.
local CollectionService = game:GetService("CollectionService")

local Talla = require(script.Parent.Talla)
local Fields = require(script.Parent.Config.Fields)

local ExploracionPiezas = {}

local V, C, RGB = Vector3.new, CFrame.new, Color3.fromRGB
local SOLIDO, NEON = { solido = true }, { neon = true }

local function g(x: number, y: number?, z: number?): CFrame
	return CFrame.Angles(math.rad(x), math.rad(y or 0), math.rad(z or 0))
end
local TUMBADO = g(0, 0, 90) -- ruedas y cilindros con el eje hacia arriba
local ACOSTADO = g(90) -- aros a ras de suelo

local function p(forma: string, nombre: string, size: Vector3, cf: CFrame, color: Color3, extra: any?)
	extra = extra or {}
	return { forma = forma, nombre = nombre, size = size, cf = cf, color = color, solido = extra.solido, neon = extra.neon, tr = extra.tr }
end

-- Palo redondo entre dos puntos.
local function palo(nombre: string, a: Vector3, b: Vector3, grueso: number, color: Color3, extra: any?)
	local d = b - a
	local up = if math.abs(d.Unit.Y) > 0.95 then Vector3.xAxis else Vector3.yAxis
	return p("Cilindro", nombre, V(d.Magnitude, grueso, grueso), CFrame.lookAt((a + b) / 2, b, up) * g(0, 90), color, extra)
end

-- Disco ovalado que mira al frente. Las esferas de Roblox no se estiran (salen redondas, con su lado menor):
-- ojos, bocas y lunares se hacen con esto y las «Bola» llevan los tres lados iguales.
local function disco(nombre: string, ancho: number, alto: number, grueso: number, cf: CFrame, color: Color3, extra: any?)
	return p("Rueda", nombre, V(grueso, alto, ancho), cf * g(0, 90), color, extra)
end

local function acento(bioma: number): Color3
	return Fields[bioma].accent
end

local CREMA, NOCHE, ORO, MADERA = RGB(255, 240, 214), RGB(34, 36, 52), RGB(255, 200, 70), RGB(150, 100, 60)

------------------------------------------------------------------ HITOS
local HITO: { [number]: () -> { any } } = {}

-- 1 · Pradera: cinco piedras que cantan, de la más baja a la más alta. Cada una da su nota.
HITO[1] = function()
	local list = {}
	local tonos = { RGB(178, 176, 182), RGB(162, 166, 178), RGB(186, 180, 172), RGB(154, 160, 174), RGB(170, 172, 180) }
	for i = 1, 5 do
		local a = -96 + (i - 1) * 48
		local alto = 3.6 + i * 1.15
		local at = g(0, -a) * C(0, 0, 7) -- en arco, mirando al centro
		local ancho = 2.7 + i * 0.12
		table.insert(list, p("Suave", "Piedra" .. i, V(ancho, alto, 2.4), at * C(0, alto / 2 - 0.3, 0) * g(0, 0, (i % 2) * 6 - 3), tonos[i], SOLIDO))
		local cara = at * C(0, alto * 0.66, -1.22)
		table.insert(list, p("Sonrisa", "Parpado" .. i, V(0.62, 0.34, 0.16), cara * C(-0.6, 0.5, 0), NOCHE))
		table.insert(list, p("Sonrisa", "Parpado" .. i, V(0.62, 0.34, 0.16), cara * C(0.6, 0.5, 0), NOCHE))
		table.insert(list, disco("Boca" .. i, 0.75, 0.62, 0.26, cara * C(0, -0.3, 0), RGB(120, 46, 58)))
		if i % 2 == 1 then
			table.insert(list, p("Domo", "Piedra" .. i, V(ancho * 0.92, 0.75, 2.1), at * C(0, alto - 0.42, 0) * g(0, 0, (i % 2) * 6 - 3), RGB(104, 196, 74)))
		end
	end
	return list
end

-- 2 · Bosque: una seta enorme con moño, gafas y bufanda, y dos nietas al lado.
HITO[2] = function()
	local roja, piel = RGB(232, 72, 94), RGB(250, 232, 206)
	local list = {
		p("Cono", "Pie", V(6, 7.4, 6), C(0, 3.6, 0), piel, SOLIDO),
		p("Rueda", "Laminas", V(0.9, 13.4, 13.4), C(0, 7.3, 0) * TUMBADO, RGB(244, 208, 178)),
		p("Cono", "Sombrero", V(15.4, 3.6, 15.4), C(0, 9.2, 0), roja, SOLIDO),
		p("Domo", "Sombrero", V(11.3, 4.8, 11.3), C(0, 11.4, 0), roja),
		p("Bola", "Mono", V(3, 3, 3), C(0, 14.6, 0.4), CREMA),
		palo("Aguja", V(-2.5, 15.6, 0.6), V(2.4, 14.2, 0.2), 0.26, ORO),
		p("Aro", "Gafa", V(1.95, 1.95, 0.26), C(-1.05, 4.9, -2.66) * g(6), ORO),
		p("Aro", "Gafa", V(1.95, 1.95, 0.26), C(1.05, 4.9, -2.66) * g(6), ORO),
		disco("Ojo", 0.78, 0.95, 0.24, C(-1.05, 4.9, -2.58) * g(6), NOCHE),
		disco("Ojo", 0.78, 0.95, 0.24, C(1.05, 4.9, -2.58) * g(6), NOCHE),
		disco("Mejilla", 0.95, 0.62, 0.22, C(-1.95, 3.9, -2.2) * g(6, 38), RGB(255, 158, 156)),
		disco("Mejilla", 0.95, 0.62, 0.22, C(1.95, 3.9, -2.2) * g(6, -38), RGB(255, 158, 156)),
		p("Sonrisa", "Boca", V(1.3, 0.6, 0.26), C(0, 3.7, -2.74) * g(6, 0, 180), RGB(140, 52, 62)),
		p("Aro", "Bufanda", V(6.5, 6.5, 1.3), C(0, 2.2, 0) * ACOSTADO, RGB(112, 92, 200)),
		p("Bisel", "Bufanda", V(1.3, 2.4, 0.5), C(1.5, 1, -3) * g(0, 0, -8), RGB(112, 92, 200)),
	}
	-- Lunares: { grados alrededor, altura, tamaño } sobre la falda del sombrero.
	for _, s in { { -8, 9.1, 2.6 }, { 42, 9.6, 1.8 }, { -52, 9.4, 2.1 }, { 88, 9, 2.4 }, { -102, 9.5, 1.9 }, { 150, 9.2, 2.5 } } do
		local r = 7.72 - (s[2] - 7.4) * 0.62
		table.insert(list, disco("Lunar", s[3], s[3] * 0.92, 0.3, g(0, -s[1]) * C(0, s[2], -r) * g(33), CREMA))
	end
	for _, n in { { -6.4, -4, 1 }, { 6.6, -3, 0.72 } } do
		table.insert(list, p("Cono", "Nieta", V(1.5, 2, 1.5) * n[3], C(n[1], n[3], n[2]), piel))
		table.insert(list, p("Domo", "NietaSombrero", V(3.4, 1.7, 3.4) * n[3], C(n[1], 2.6 * n[3], n[2]), RGB(255, 150, 92)))
	end
	return list
end

-- 3 · Playa: una caracola en espiral, a rayas, varada con la boca abierta. Dentro suena el mar.
HITO[3] = function()
	local coral, crema = RGB(255, 142, 122), RGB(255, 228, 198)
	local eje = C(-1.6, 4.3, 0.6) * g(0, 0, -62) -- de la boca (abajo) a la punta (arriba a la derecha)
	local list = {
		p("Suave", "Vuelta1", V(7.8, 5, 7.4), eje * C(0, -0.4, 0), crema, SOLIDO),
		p("Broca", "Canal", V(5.4, 4.6, 5), eje * C(0, -4.6, 0) * g(180), coral, SOLIDO),
		p("Broca", "Punta", V(1.5, 2.2, 1.5), eje * C(0, 8.6, 0), coral),
		p("Aro", "Labio", V(5, 6.6, 1.2), eje * C(-0.2, -1.3, -3.5) * g(-6), RGB(255, 244, 230)),
		disco("Boca", 3.9, 5.3, 0.9, eje * C(-0.2, -1.3, -3.4) * g(-6), RGB(255, 96, 124), NEON),
		p("Diamante", "Estrella", V(1.7, 0.6, 1.7), C(6.4, 0.3, -5) * g(0, 20), RGB(255, 176, 60)),
	}
	for i, w in { { 2.6, 6.1, 2 }, { 4.3, 4.6, 1.8 }, { 5.8, 3.3, 1.6 }, { 7.1, 2.2, 1.4 } } do
		table.insert(list, p("Rueda", "Vuelta" .. i + 1, V(w[3], w[2], w[2]), eje * C(0, w[1], 0) * g(0, 0, 97), if i % 2 == 1 then coral else crema, if i < 3 then SOLIDO else nil))
	end
	for i = 0, 5 do -- púas del hombro
		table.insert(list, p("Broca", "Pua", V(1.1, 2, 1.1), eje * g(0, i * 60 + 30) * C(0, 1.7, -3.5) * g(-52), coral))
	end
	return list
end

-- 4 · Cantera: la cabeza de un gigante a medio tallar. Un ojo está hecho y te sigue; el otro, a tiza.
HITO[4] = function()
	local piedra, clara, tiza = RGB(196, 178, 146), RGB(222, 206, 174), RGB(255, 252, 240)
	return {
		p("Bisel", "Bloque", V(12, 3.4, 9), C(0, 1.6, 0.4), piedra, SOLIDO),
		p("Suave", "Cabeza", V(9.4, 9.6, 8), C(1, 7.6, 0.4), clara, SOLIDO),
		p("Bisel", "Bruto", V(5.4, 11, 8.8), C(-3.1, 7.8, 0.4), piedra, SOLIDO),
		p("Bola", "Globo", V(2.6, 2.6, 2.6), C(2.9, 8.7, -2.9), RGB(255, 255, 250)),
		disco("Ojo", 1.3, 1.3, 0.3, C(2.9, 8.7, -4.12), RGB(66, 92, 120)),
		p("Suave", "Ceja", V(3.1, 0.9, 1.3), C(2.9, 10.5, -3.6) * g(0, 0, 7), clara),
		p("Suave", "Nariz", V(1.9, 3.1, 2.3), C(0.5, 7, -4.1) * g(10), clara),
		p("Suave", "Labio", V(3.4, 0.7, 1), C(2, 4.5, -3.6) * g(0, 0, 8), RGB(206, 150, 128)),
		p("Suave", "Oreja", V(1, 2.6, 1.8), C(5.9, 7.8, 0.4), clara),
		p("Aro", "Tiza", V(2.4, 2.4, 0.14), C(-3, 8.7, -4.03), tiza),
		p("Bisel", "Tiza", V(0.18, 3.6, 0.1), C(-3, 8.7, -4.03), tiza),
		p("Bisel", "Tiza", V(3.6, 0.18, 0.1), C(-3, 8.7, -4.03), tiza),
		palo("Andamio", V(-6.6, 0, -5.4), V(-6.6, 12, -5.4), 0.42, MADERA),
		palo("Andamio", V(-0.9, 0, -5.4), V(-0.9, 6, -5.4), 0.42, MADERA),
		palo("Andamio", V(-6.6, 0, -7.8), V(-6.6, 6, -7.8), 0.42, MADERA),
		palo("Andamio", V(-0.9, 0, -7.8), V(-0.9, 6, -7.8), 0.42, MADERA),
		p("Bisel", "Tablon", V(7, 0.4, 3), C(-3.75, 5.6, -6.6), RGB(186, 130, 80), SOLIDO),
		p("Cono", "Cubo", V(1.3, 1.3, 1.3), C(-5.6, 6.4, -6.4) * g(180), RGB(120, 140, 160)),
		palo("Mazo", V(-2.4, 6, -7.2), V(-1.7, 7.5, -6.4), 0.24, MADERA),
		p("Bisel", "Mazo", V(1.5, 0.9, 0.9), C(-1.65, 7.6, -6.35) * g(-28, 0, -25), RGB(110, 118, 134)),
		p("Roca", "Lasca", V(1.7, 1.2, 1.5), C(-2.6, 0.5, -6), piedra),
		p("Roca", "Lasca", V(1, 0.8, 1.1), C(-4.4, 0.35, -6.8) * g(0, 50), clara),
	}
end

-- 5 · Cueva de Cristal: un cristal en el aire que abre la luz en siete colores sobre el suelo.
HITO[5] = function()
	local list = {
		p("Rueda", "Peana", V(1, 7.4, 7.4), C(0, 0.4, 0) * TUMBADO, RGB(92, 70, 132), SOLIDO),
		p("Rueda", "Peana", V(0.9, 5, 5), C(0, 1.3, 0) * TUMBADO, RGB(124, 96, 172), SOLIDO),
		p("Cristal", "Cristal", V(4, 8.6, 4), C(0, 7.2, 0), RGB(206, 240, 255), { tr = 0.25 }),
		p("Cristal", "Corazon", V(1.7, 5.4, 1.7), C(0, 7, 0) * g(0, 40), RGB(255, 255, 255), NEON),
		p("Cristal", "Brote", V(1.6, 3.4, 1.6), C(-3.6, 1.6, 2) * g(12, 20, 14), acento(5)),
		p("Cristal", "Brote", V(1.9, 4.4, 1.9), C(3.5, 2, 2.4) * g(14, 70, -12), RGB(150, 110, 255)),
		p("Cristal", "Brote", V(1.2, 2.4, 1.2), C(4.4, 1.1, -0.4) * g(-6, 10, -20), acento(5)),
	}
	for i, color in { RGB(255, 82, 92), RGB(255, 150, 62), RGB(255, 222, 74), RGB(104, 222, 112), RGB(76, 208, 240), RGB(92, 124, 255), RGB(190, 104, 255) } do
		table.insert(list, p("Bisel", "Color" .. i, V(0.95, 0.16, 7), g(0, (4 - i) * 13) * C(0, 0.1, -7.4), color, NEON))
	end
	return list
end

-- 6 · Mina: una vagoneta que se salió de la vía hace mucho, aún cargada, con su farol.
HITO[6] = function()
	local hierro, oxido = RGB(98, 100, 118), RGB(176, 100, 66)
	local cuerpo = C(0, 2.5, 0.4) * g(-9, 24, 13)
	local list = {
		p("Bisel", "Caja", V(6, 2.9, 3.9), cuerpo, oxido, SOLIDO),
		p("Bisel", "Borde", V(6.7, 0.6, 4.6), cuerpo * C(0, 1.5, 0), hierro),
		p("Roca", "Carga", V(5.2, 1.7, 3.3), cuerpo * C(0, 1.8, 0), RGB(84, 74, 92)),
		p("Cristal", "Mena1", V(1.1, 2.2, 1.1), cuerpo * C(-1.4, 2.7, 0.2) * g(8, 0, 18), acento(6), NEON),
		p("Cristal", "Mena2", V(1.3, 2.7, 1.3), cuerpo * C(0.3, 2.9, -0.3) * g(-8, 40, -6), acento(6), NEON),
		p("Cristal", "Mena3", V(0.9, 1.8, 0.9), cuerpo * C(1.7, 2.6, 0.5) * g(10, 0, -24), acento(6), NEON),
		palo("Poste", V(-7.4, 0, 3), V(-7, 9.4, 3), 0.6, MADERA),
		palo("Brazo", V(-7.1, 8.6, 3), V(-4.6, 9.1, 1.6), 0.42, MADERA),
		p("Cono", "FarolTapa", V(1.8, 0.8, 1.8), C(-4.8, 8.2, 1.7), hierro),
		p("Rueda", "Farol", V(1.5, 1.2, 1.2), C(-4.8, 7.1, 1.7) * TUMBADO, RGB(255, 196, 92), NEON),
		p("Cono", "FarolPie", V(1.7, 0.5, 1.7), C(-4.8, 6.2, 1.7), hierro),
	}
	for _, w in { { -1.9, -2.1 }, { 1.9, -2.1 }, { -1.9, 2.1 }, { 1.9, 2.1 } } do
		table.insert(list, p("Rueda", "Rueda", V(0.6, 1.9, 1.9), cuerpo * C(w[1], -1.7, w[2]) * g(0, 90), hierro))
	end
	for _, x in { -1.3, 1.3 } do -- la vía se corta aquí
		table.insert(list, p("Bisel", "Via", V(0.35, 0.35, 7.6), C(5.6, 0.45, -3.4) * g(0, -52) * C(x, 0, 0), hierro))
	end
	for i = -1, 1 do
		table.insert(list, p("Bisel", "Traviesa", V(4.2, 0.35, 0.9), C(5.6, 0.15, -3.4) * g(0, -52) * C(0, 0, i * 2.5), MADERA))
	end
	return list
end

-- 7 · Gruta: un mamut de hielo azul que levanta la trompa y sopla copos.
HITO[7] = function()
	local hielo, hondo, claro, marfil = RGB(134, 196, 236), RGB(84, 140, 204), RGB(188, 226, 246), RGB(250, 236, 208)
	local list = {
		p("Suave", "Cuerpo", V(7.4, 6.4, 9.4), C(0, 6, 2.2), hielo, SOLIDO),
		p("Domo", "Lomo", V(6, 2.6, 6.4), C(0, 9.5, 0.8), hondo),
		p("Suave", "Cabeza", V(5.6, 5.4, 4.8), C(0, 8, -4.2), hielo, SOLIDO),
		p("Domo", "Flequillo", V(4.2, 2.2, 3.8), C(0, 11, -4.2), hondo),
		p("Suave", "Oreja", V(0.7, 3.2, 2.6), C(-3.1, 7.9, -3.2) * g(0, 22, 8), hondo),
		p("Suave", "Oreja", V(0.7, 3.2, 2.6), C(3.1, 7.9, -3.2) * g(0, -22, -8), hondo),
		disco("Ojo", 0.8, 1.05, 0.26, C(-1.65, 8.7, -6.58), NOCHE),
		disco("Ojo", 0.8, 1.05, 0.26, C(1.65, 8.7, -6.58), NOCHE),
		p("Suave", "Trompa1", V(1.9, 2.5, 1.9), C(0, 6.6, -6.9) * g(24), hielo),
		p("Suave", "Trompa2", V(1.6, 2.3, 1.6), C(0, 5, -7.8) * g(38), hielo),
		p("Suave", "Trompa3", V(1.3, 2.1, 1.3), C(0, 3.8, -9.2) * g(66), claro),
		p("Suave", "Cola", V(0.7, 2.6, 0.7), C(0, 6, 7.2) * g(-18), hondo),
	}
	for _, s in { -1, 1 } do
		table.insert(list, palo("Colmillo", V(s * 1.75, 6.5, -6.2), V(s * 2.6, 4.4, -8), 0.86, marfil))
		table.insert(list, palo("Colmillo", V(s * 2.6, 4.5, -7.9), V(s * 2.3, 4, -10.2), 0.68, marfil))
		table.insert(list, p("Broca", "Colmillo", V(0.62, 1.9, 0.62), C(s * 2.05, 4.7, -11) * g(-52, 0, -s * 8), marfil))
		for _, z in { -0.8, 5 } do
			table.insert(list, p("Cono", "Pata", V(2.7, 4, 2.7), C(s * 2.2, 1.8, z), hondo, SOLIDO))
		end
	end
	return list
end

-- 8 · Volcán: un dragón que duerme con la cabeza fuera de la roca. Ronca humo y a veces abre un ojo.
HITO[8] = function()
	local rojo, oscuro, panza, cuerno = RGB(190, 66, 58), RGB(126, 42, 56), RGB(255, 168, 96), RGB(255, 214, 140)
	local list = {
		p("Suave", "Cabeza", V(6.6, 4.6, 6.4), C(0, 2.7, -2), rojo, SOLIDO),
		p("Suave", "Hocico", V(4.9, 2.9, 4.8), C(0, 1.8, -6.4), rojo, SOLIDO),
		p("Suave", "Mandibula", V(5.2, 1.1, 8.6), C(0, 0.55, -4.6), panza),
		disco("Nariz", 0.9, 0.7, 0.3, C(-1.15, 2.45, -8.76), RGB(255, 132, 48), NEON),
		disco("Nariz", 0.9, 0.7, 0.3, C(1.15, 2.45, -8.76), RGB(255, 132, 48), NEON),
		disco("OjoAbierto", 1.5, 1.1, 0.3, C(2.15, 3.5, -5.2) * g(0, -24), RGB(255, 208, 70), { neon = true, tr = 1 }),
		p("Sonrisa", "Parpado", V(1.7, 0.75, 0.4), C(-2.15, 3.4, -5.15) * g(0, 24, 180), NOCHE),
		p("Sonrisa", "ParpadoDer", V(1.7, 0.75, 0.4), C(2.15, 3.4, -5.15) * g(0, -24, 180), NOCHE),
		p("Suave", "Ceja", V(2.3, 0.7, 1.1), C(-2.1, 4.5, -4.5) * g(0, 24, -12), oscuro),
		p("Suave", "Ceja", V(2.3, 0.7, 1.1), C(2.1, 4.5, -4.5) * g(0, -24, 12), oscuro),
		p("Suave", "Cuello", V(5.8, 5.4, 6), C(0.3, 3, 3.2) * g(-6, 6), rojo, SOLIDO),
		p("Suave", "Cuello", V(6.4, 6.4, 6), C(0.9, 4.2, 7.6) * g(-16, 10), rojo, SOLIDO),
		p("Suave", "Zarpa", V(3, 1.9, 4.4), C(-5.4, 0.9, -1.6) * g(0, 12), rojo, SOLIDO),
	}
	for _, s in { -1, 1 } do
		table.insert(list, p("Cono", "Cuerno", V(1.5, 2.6, 1.5), C(s * 2.2, 5.6, 0.2) * g(48, 0, -s * 14), oscuro))
		table.insert(list, p("Broca", "Cuerno", V(1.15, 3.4, 1.15), C(s * 2.7, 7.5, 2.4) * g(36, 0, -s * 14), cuerno))
	end
	for i, s in { { 6, 1, 1.5 }, { 6.9, 3.6, 1.9 }, { 8.2, 6.4, 2.2 } } do
		table.insert(list, p("Broca", "Espina" .. i, V(1.1, s[3], 1.7), C(0.2 * i, s[1], s[2]) * g(18), panza))
	end
	for i = -1, 1 do
		table.insert(list, p("Broca", "Una", V(0.7, 1.5, 0.7), C(-5.7 + i * 0.95, 0.5, -4.2) * g(-90, 12), cuerno))
	end
	return list
end

-- 9 · Desierto: un reloj de sol con doce piedras, una por bioma. Se encienden al completarlo y la aguja de luz
-- señala el siguiente. Hora1 a Hora12 van en círculo; Aguja sale del centro.
HITO[9] = function()
	local arena, clara = RGB(222, 184, 122), RGB(244, 216, 158)
	local list = {
		p("Rueda", "Disco", V(0.9, 17, 17), C(0, 0.35, 0) * TUMBADO, arena, SOLIDO),
		p("Aro", "Cerco", V(17.6, 17.6, 1.3), C(0, 0.45, 0) * ACOSTADO, clara),
		p("Rueda", "Centro", V(0.5, 4.2, 4.2), C(0, 0.9, 0) * TUMBADO, clara),
		p("Cuña", "Gnomon", V(0.8, 6.6, 6), C(0, 4.1, 0.6), ORO, SOLIDO),
		p("Bola", "Remate", V(1.3, 1.3, 1.3), C(0, 7.6, 3.4), RGB(255, 150, 60)),
		p("Bisel", "Aguja", V(0.5, 0.18, 4.6), C(0, 0.92, -3.6), RGB(255, 232, 140), NEON),
	}
	for i = 1, 12 do
		table.insert(list, p("Bisel", "Hora" .. i, V(1.35, 0.7, 1.9), g(0, 180 - i * 30) * C(0, 1, 6.7), acento(i):Lerp(arena, 0.55)))
	end
	return list
end

-- 10 · Islas: un globo aerostático remendado, amarrado al borde. Sube y baja con el aire.
HITO[10] = function()
	local coral, vela, mimbre = RGB(255, 112, 104), RGB(255, 238, 206), RGB(196, 142, 82)
	local list = {
		p("Domo", "Globo", V(11.4, 6.4, 11.4), C(0, 17, 0), coral),
		p("Rueda", "Globo", V(2.6, 11.7, 11.7), C(0, 13.4, 0) * TUMBADO, vela),
		p("Cono", "Globo", V(11.2, 5, 11.2), C(0, 9.8, 0) * g(180), coral),
		p("Aro", "Boca", V(6.4, 6.4, 0.7), C(0, 7.3, 0) * ACOSTADO, vela),
		p("Bisel", "Remiendo", V(2.2, 2.2, 0.3), C(2.7, 13.4, -5.35) * g(0, -26, 12), RGB(94, 176, 236)),
		disco("Remiendo", 0.9, 0.9, 0.3, C(2.77, 13.4, -5.6) * g(0, -26, 0), vela),
		p("Bisel", "Cesta", V(4, 2.5, 4), C(0, 2.6, 0), mimbre, SOLIDO),
		p("Bisel", "Borde", V(4.5, 0.6, 4.5), C(0, 3.9, 0), RGB(150, 98, 56)),
		p("Cilindro", "Quemador", V(1, 0.9, 0.9), C(0, 6, 0) * TUMBADO, RGB(120, 130, 150)),
		p("Broca", "Llama", V(0.9, 1.9, 0.9), C(0, 7.4, 0), RGB(255, 186, 60), NEON),
		p("Suave", "Saco", V(0.9, 1.3, 0.8), C(-1.2, 2.6, -2.3), vela),
		p("Suave", "Saco", V(0.9, 1.3, 0.8), C(1.2, 2.5, -2.3), vela),
		palo("Amarre", V(2, 1.8, -1.8), V(5.2, 0.4, -4.8), 0.2, vela),
		p("Broca", "Estaca", V(0.7, 1.6, 0.7), C(5.3, 0.5, -4.9) * g(160, 0, 14), MADERA),
	}
	for _, s in { { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } } do
		table.insert(list, palo("Cuerda", V(s[1] * 1.9, 4, s[2] * 1.9), V(s[1] * 2.1, 7.3, s[2] * 2.1), 0.18, vela))
	end
	return list
end

-- 11 · Chatarrería: un robot viejo que cuida flores, también las que le han salido en la cabeza.
HITO[11] = function()
	local verde, oxido, gris = RGB(98, 166, 150), RGB(206, 122, 72), RGB(120, 130, 146)
	local list = {
		p("Bisel", "Cajon", V(5, 2.6, 4), C(0, 1.3, 1.2), MADERA, SOLIDO),
		p("Bisel", "Cuerpo", V(4.6, 4.8, 3.7), C(0, 4.9, 1), verde, SOLIDO),
		p("Visor", "Pecho", V(2.7, 2, 0.4), C(0, 5.2, -0.95), RGB(232, 222, 190)),
		disco("Corazon", 0.9, 0.9, 0.24, C(0.6, 5.3, -1.2), RGB(255, 110, 120), NEON),
		p("Bisel", "Cabeza", V(4, 3, 3.4), C(0, 9, 0.6), verde, SOLIDO),
		disco("OjoRobot", 1.05, 1.2, 0.26, C(-0.95, 9.1, -1.2), RGB(255, 236, 150), NEON),
		disco("OjoRobot", 1.05, 1.2, 0.26, C(0.95, 9.1, -1.2), RGB(255, 236, 150), NEON),
		p("Sonrisa", "Boca", V(1.3, 0.5, 0.3), C(0, 8.15, -1.12) * g(0, 0, 180), NOCHE),
		p("Domo", "Cesped", V(3.7, 1.1, 3.1), C(0, 10.8, 0.6), RGB(110, 200, 86)),
		palo("Brazo", V(-2.5, 6.4, 0.8), V(-3.5, 3.9, -0.6), 0.95, gris),
		palo("BrazoRiego", V(2.5, 6.4, 0.8), V(3.6, 5.4, -2.4), 0.95, gris),
		p("Rueda", "Regadera", V(1.9, 1.9, 1.9), C(3.6, 4.6, -3.4) * TUMBADO, oxido),
		palo("Cano", V(3.4, 4.5, -4.2), V(2.7, 5.5, -5.7), 0.5, oxido),
		p("Aro", "Asa", V(1.5, 1.5, 0.3), C(3.7, 5.7, -3.2) * g(0, 80), oxido),
		p("Bisel", "Pie", V(1.7, 1, 2.8), C(-1.3, 0.5, -2), gris, SOLIDO),
		p("Bisel", "Pie", V(1.7, 1, 2.8), C(1.3, 0.5, -2), gris, SOLIDO),
		p("Cono", "Maceta", V(1.9, 1.6, 1.9), C(2.3, 0.7, -6.9) * g(180), RGB(222, 120, 84)),
		palo("TalloMaceta", V(2.3, 1.4, -6.9), V(2.3, 3.1, -6.9), 0.26, RGB(84, 176, 80)),
		p("Suave", "Flor", V(1, 1.1, 1), C(2.3, 3.4, -6.9), RGB(255, 140, 190)),
	}
	for _, f in { { -1.1, 0.9, 12.6, RGB(255, 208, 74) }, { 0.9, 0.2, 13.1, RGB(255, 128, 176) } } do
		table.insert(list, palo("Tallo", V(f[1], 11.1, f[2]), V(f[1] * 1.15, f[3], f[2]), 0.24, RGB(84, 176, 80)))
		table.insert(list, p("Rueda", "Petalos", V(0.35, 1.7, 1.7), C(f[1] * 1.15, f[3], f[2] - 0.1) * g(0, 90, 20), f[4]))
		table.insert(list, p("Bola", "Boton", V(0.7, 0.7, 0.7), C(f[1] * 1.15, f[3], f[2] - 0.2), RGB(255, 246, 214)))
	end
	return list
end

-- 12 · Cumbre: una campana de bronce bajo un arco, con pararrayos. Al llegar, suena.
HITO[12] = function()
	local pizarra, bronce, brillo = RGB(92, 98, 128), RGB(206, 144, 70), RGB(240, 190, 104)
	return {
		p("Bisel", "Pilar", V(2.4, 10.6, 3), C(-5, 5.2, 0), pizarra, SOLIDO),
		p("Bisel", "Pilar", V(2.4, 10.6, 3), C(5, 5.2, 0), pizarra, SOLIDO),
		p("Bisel", "Viga", V(13, 1.6, 3.4), C(0, 11, 0), RGB(74, 80, 108), SOLIDO),
		p("Sello", "Tejado", V(13.6, 3, 4.4), C(0, 13, 0), RGB(110, 90, 190), SOLIDO),
		p("Bisel", "Runa", V(0.5, 4.6, 0.2), C(-5, 5.6, -1.5), acento(12), NEON),
		p("Bisel", "Runa", V(0.5, 4.6, 0.2), C(5, 5.6, -1.5), acento(12), NEON),
		p("Cilindro", "Yugo", V(5.2, 0.8, 0.8), C(0, 9.9, 0), pizarra),
		p("Domo", "Campana", V(4, 3, 4), C(0, 8.2, 0), bronce),
		p("Cono", "Campana", V(5.4, 3.2, 5.4), C(0, 5.4, 0), bronce),
		p("Aro", "Campana", V(6.2, 6.2, 0.8), C(0, 3.9, 0) * ACOSTADO, brillo),
		palo("Badajo", V(0, 6.6, 0), V(0, 3.4, 0), 0.36, pizarra),
		p("Bola", "Badajo", V(1.4, 1.4, 1.4), C(0, 3.1, 0), brillo),
		palo("Pararrayos", V(0, 14, 0), V(0, 19, 0), 0.4, brillo),
		p("Bola", "Punta", V(1, 1, 1), C(0, 19.2, 0), RGB(190, 236, 255), NEON),
		p("Aro", "Bobina", V(1.7, 1.7, 0.35), C(0, 16.4, 0) * ACOSTADO, bronce),
		p("Aro", "Bobina", V(1.3, 1.3, 0.35), C(0, 17.5, 0) * ACOSTADO, bronce),
	}
end

------------------------------------------------------------------ SECRETOS
-- Caben en un hueco de 9 de ancho, 8 de alto y 8 de fondo. Solo los monta el cliente, de uno en uno.
local SECRETO: { [number]: () -> { any } } = {}

SECRETO[1] = function() -- tres pedruscos recién nacidos asoman del nido
	local list = {
		p("Aro", "Nido", V(5.6, 5.6, 1.1), C(0, 0.5, 0) * ACOSTADO, RGB(222, 178, 96)),
		p("Rueda", "Nido", V(0.6, 4.2, 4.2), C(0, 0.3, 0) * TUMBADO, RGB(190, 140, 72)),
	}
	for i, x in { -1.25, 0.1, 1.3 } do
		local at = C(x, 1.35 + (i % 2) * 0.2, if i == 2 then -0.7 else 0.5)
		table.insert(list, p("Roca", "Cria" .. i, V(1.7, 1.6, 1.6), at * g(0, i * 40), RGB(168 + i * 8, 170 + i * 5, 184)))
		table.insert(list, disco("Cria" .. i, 0.34, 0.46, 0.14, at * C(-0.3, 0.12, -0.8), NOCHE))
		table.insert(list, disco("Cria" .. i, 0.34, 0.46, 0.14, at * C(0.3, 0.12, -0.8), NOCHE))
	end
	return list
end
SECRETO[2] = function() -- cinco setas diminutas bailan en corro
	local list = { p("Rueda", "Corro", V(0.2, 5.6, 5.6), C(0, 0.1, 0) * TUMBADO, RGB(120, 235, 200), { neon = true, tr = 0.55 }) }
	for i, color in { RGB(240, 70, 90), RGB(255, 168, 70), RGB(120, 220, 255), RGB(190, 120, 255), RGB(130, 230, 120) } do
		local at = g(0, i * 72) * C(0, 0, 1.9)
		table.insert(list, p("Cono", "Seta" .. i, V(0.6, 0.9, 0.6), at * C(0, 0.6, 0), CREMA))
		table.insert(list, p("Domo", "Seta" .. i, V(1.4, 0.8, 1.4), at * C(0, 1.35, 0), color))
	end
	return list
end
SECRETO[3] = function() -- una botella varada con un mensaje dentro
	local eje = C(0, 1.5, 0) * g(0, 24, 16)
	return {
		p("Domo", "Arena", V(6, 1.2, 4.6), C(0, 0.4, 0), RGB(255, 222, 150)),
		p("Cilindro", "Mensaje", V(2, 0.8, 0.8), eje * C(0.1, 0, 0), CREMA),
		p("Aro", "Lazo", V(0.95, 0.95, 0.3), eje * g(0, 90), RGB(240, 80, 96)),
		p("Suave", "Botella", V(3.2, 1.7, 1.7), eje, RGB(120, 226, 200), { tr = 0.55 }),
		p("Cilindro", "Botella", V(1.3, 0.75, 0.75), eje * C(2.1, 0, 0), RGB(120, 226, 200), { tr = 0.45 }),
		p("Cilindro", "Corcho", V(0.6, 0.6, 0.6), eje * C(2.9, 0, 0), RGB(196, 142, 82)),
		p("Diamante", "Estrella", V(1.2, 0.4, 1.2), C(-1.9, 1, -1.3) * g(0, 30), RGB(255, 140, 90)),
	}
end
SECRETO[4] = function() -- la primera broca de la cantera, en su peana
	return {
		p("Bisel", "Peana", V(3.4, 1.1, 3.4), C(0, 0.5, 0), RGB(150, 136, 112)),
		p("Bisel", "Peana", V(2.5, 0.7, 2.5), C(0, 1.4, 0), RGB(188, 172, 142)),
		p("Bisel", "Placa", V(1.6, 0.5, 0.2), C(0, 0.6, -1.75), ORO),
		p("Broca", "Broca", V(2, 3.9, 2), C(0, 4, 0), RGB(176, 188, 206)),
		p("Aro", "Broca", V(1.9, 1.9, 0.4), C(0, 2.7, 0) * ACOSTADO * g(8), ORO),
		p("Aro", "Broca", V(1.45, 1.45, 0.36), C(0, 3.6, 0) * ACOSTADO * g(8), ORO),
		p("Aro", "Broca", V(1, 1, 0.3), C(0, 4.5, 0) * ACOSTADO * g(8), ORO),
	}
end
SECRETO[5] = function() -- una geoda que se abre cuando te acercas
	local noche = RGB(74, 48, 112)
	return {
		p("Domo", "MitadIzq", V(3.6, 2.2, 3.4), C(-1.1, 1.8, 0) * g(0, 0, 90), noche),
		p("Domo", "MitadDer", V(3.6, 2.2, 3.4), C(1.1, 1.8, 0) * g(0, 0, -90), noche),
		p("Bola", "Luz", V(1.5, 1.5, 1.5), C(0, 1.8, 0), RGB(255, 150, 240), NEON),
		p("Cristal", "Punta", V(0.7, 1.9, 0.7), C(0, 2.6, 0), acento(5), NEON),
		p("Cristal", "Punta", V(0.6, 1.5, 0.6), C(0, 2.1, -0.8) * g(-58), RGB(170, 130, 255), NEON),
		p("Cristal", "Punta", V(0.6, 1.5, 0.6), C(0, 2.1, 0.8) * g(58), RGB(120, 220, 255), NEON),
	}
end
SECRETO[6] = function() -- el diario de un minero, abierto junto a su vela
	return {
		p("Bisel", "Cajon", V(4, 2.2, 2.8), C(0, 1.1, 0.3), MADERA),
		p("Bisel", "Tapas", V(2.3, 0.2, 1.7), C(-0.2, 2.3, -0.1) * g(0, 8), RGB(140, 62, 58)),
		p("Bisel", "HojaIzq", V(1.05, 0.2, 1.5), C(-0.75, 2.5, -0.17) * g(0, 8, -8), CREMA),
		p("Bisel", "HojaDer", V(1.05, 0.2, 1.5), C(0.35, 2.5, -0.02) * g(0, 8, 8), CREMA),
		p("Cilindro", "Vela", V(1.1, 0.5, 0.5), C(1.5, 2.8, 0.7) * TUMBADO, CREMA),
		p("Suave", "Llama", V(0.36, 0.7, 0.36), C(1.5, 3.65, 0.7), RGB(255, 190, 80), NEON),
		p("Domo", "Casco", V(2, 1.3, 2.2), C(-2.9, 0.75, -1), RGB(255, 196, 50)),
		p("Rueda", "Casco", V(0.2, 2.5, 2.7), C(-2.9, 0.2, -1.1) * TUMBADO, RGB(236, 168, 36)),
		disco("Casco", 0.7, 0.7, 0.3, C(-2.9, 0.95, -2.1), RGB(255, 246, 200), NEON),
	}
end
SECRETO[7] = function() -- un iglú de juguete con alguien dentro
	return {
		p("Domo", "Iglu", V(4.8, 3.5, 4.8), C(0, 1.6, 0.6), RGB(176, 218, 242)),
		p("Sonrisa", "Puerta", V(2.4, 1.8, 1.7), C(0, 0.9, -2), RGB(140, 194, 230)),
		disco("Dentro", 1.7, 1.9, 0.4, C(0, 0.75, -1.75), RGB(30, 40, 74)),
		disco("OjoIglu", 0.32, 0.44, 0.12, C(-0.32, 0.95, -2.02), RGB(255, 246, 170), NEON),
		disco("OjoIglu", 0.32, 0.44, 0.12, C(0.32, 0.95, -2.02), RGB(255, 246, 170), NEON),
		palo("Mastil", V(0.2, 3, 0.6), V(0.2, 5, 0.6), 0.16, MADERA),
		p("Cuña", "Bandera", V(0.12, 0.9, 1.4), C(0.2, 4.6, 1.3) * g(90, 0, 0), RGB(255, 96, 110)),
	}
end
SECRETO[8] = function() -- una bañera de burbujas con su patito
	local amarillo = RGB(255, 212, 64)
	return {
		p("Aro", "Banera", V(6, 6, 2.6), C(0, 1.1, 0) * ACOSTADO, RGB(112, 76, 96)),
		p("Rueda", "Agua", V(0.4, 4.6, 4.6), C(0, 1.6, 0) * TUMBADO, RGB(255, 142, 112), { neon = true, tr = 0.3 }),
		p("Suave", "Pato", V(1.4, 1, 1.9), C(0, 2.1, 0), amarillo),
		p("Bola", "Pato", V(1.05, 1.05, 1.05), C(0, 3, -0.6), amarillo),
		p("Broca", "Pato", V(0.5, 0.7, 0.36), C(0, 2.95, -1.3) * g(-90), RGB(255, 130, 50)),
		p("Bola", "Pato", V(0.2, 0.2, 0.2), C(-0.26, 3.15, -1.04), NOCHE),
		p("Bola", "Pato", V(0.2, 0.2, 0.2), C(0.26, 3.15, -1.04), NOCHE),
		p("Bola", "Burbuja1", V(0.9, 0.9, 0.9), C(-1.5, 2.3, 0.6), RGB(255, 226, 240), { tr = 0.45 }),
		p("Bola", "Burbuja2", V(0.6, 0.6, 0.6), C(1.4, 2.2, 1), RGB(255, 226, 240), { tr = 0.45 }),
		p("Bola", "Burbuja3", V(0.75, 0.75, 0.75), C(1.2, 2.3, -1.2), RGB(255, 226, 240), { tr = 0.45 }),
	}
end
SECRETO[9] = function() -- un gato de oro que mueve la cola
	local sombra = RGB(222, 158, 44)
	return {
		p("Bisel", "Peana", V(3.6, 0.9, 3.6), C(0, 0.4, 0), RGB(66, 96, 170)),
		p("Cono", "Cuerpo", V(2.4, 2.6, 2.2), C(0, 2.1, 0.2), ORO),
		p("Suave", "Cabeza", V(1.9, 1.6, 1.6), C(0, 3.9, -0.2), ORO),
		p("Broca", "Cabeza", V(0.7, 0.9, 0.5), C(-0.6, 4.9, -0.1) * g(0, 0, 10), sombra),
		p("Broca", "Cabeza", V(0.7, 0.9, 0.5), C(0.6, 4.9, -0.1) * g(0, 0, -10), sombra),
		disco("OjoGato", 0.34, 0.52, 0.12, C(-0.42, 4, -1.02), RGB(90, 236, 200), NEON),
		disco("OjoGato", 0.34, 0.52, 0.12, C(0.42, 4, -1.02), RGB(90, 236, 200), NEON),
		p("Aro", "Collar", V(1.75, 1.75, 0.4), C(0, 3.1, 0.05) * ACOSTADO, RGB(80, 190, 210)),
		p("Suave", "Pata", V(0.6, 0.6, 1.1), C(-0.55, 1.1, -1), sombra),
		p("Suave", "Pata", V(0.6, 0.6, 1.1), C(0.55, 1.1, -1), sombra),
		p("Suave", "Cola", V(0.5, 0.5, 1.7), C(1.3, 1.2, 0.8) * g(0, -30), ORO),
		p("Suave", "Cola", V(0.46, 1.5, 0.46), C(1.75, 1.9, 1.45), sombra),
	}
end
SECRETO[10] = function() -- una estrella duerme en un nido de nubes
	local luz = RGB(255, 226, 110)
	return {
		p("Suave", "Nube", V(4.4, 1.6, 3), C(0, 0.9, 0.3), RGB(238, 242, 255)),
		p("Suave", "Nube", V(2.4, 1.9, 2.2), C(-1.9, 1.3, 0.3), RGB(255, 226, 240)),
		p("Suave", "Nube", V(2.6, 2.1, 2.3), C(1.9, 1.4, 0.5), RGB(222, 232, 255)),
		p("Suave", "Nube", V(2, 1.3, 1.6), C(0.3, 1, -1.3), RGB(246, 238, 255)),
		p("Diamante", "Estrella", V(1.9, 1.9, 1.3), C(0, 2.5, 0.2) * g(180), luz, NEON),
		p("Sonrisa", "Estrella", V(0.42, 0.22, 0.14), C(-0.34, 2.75, -0.5) * g(0, 0, 180), NOCHE),
		p("Sonrisa", "Estrella", V(0.42, 0.22, 0.14), C(0.34, 2.75, -0.5) * g(0, 0, 180), NOCHE),
	}
end
SECRETO[11] = function() -- dos brazos mecánicos montan un robot diminuto
	local gris = RGB(120, 130, 146)
	return {
		p("Bisel", "Mesa", V(5, 0.6, 2.8), C(0, 2, 0.4), RGB(206, 122, 72)),
		p("Bisel", "Mesa", V(0.6, 1.8, 2.4), C(-1.9, 0.9, 0.4), gris),
		p("Bisel", "Mesa", V(0.6, 1.8, 2.4), C(1.9, 0.9, 0.4), gris),
		p("Bisel", "Robotin", V(0.95, 1, 0.8), C(0, 2.85, 0), RGB(94, 200, 180)),
		p("Bisel", "Robotin", V(0.85, 0.7, 0.75), C(0, 3.75, 0), RGB(94, 200, 180)),
		disco("OjoRobotin", 0.24, 0.3, 0.1, C(-0.2, 3.8, -0.4), RGB(255, 240, 150), NEON),
		disco("OjoRobotin", 0.24, 0.3, 0.1, C(0.2, 3.8, -0.4), RGB(255, 240, 150), NEON),
		palo("BrazoIzq", V(-2, 2.3, 0.6), V(-0.75, 3.7, 0.1), 0.34, ORO),
		palo("BrazoDer", V(2, 2.3, 0.6), V(0.75, 3.2, 0.1), 0.34, ORO),
		palo("Flexo", V(2.2, 2.3, 1.4), V(1.5, 5.2, 0.8), 0.2, gris),
		p("Cono", "Flexo", V(1.3, 0.9, 1.3), C(1.3, 5.1, 0.5) * g(20, 0, 14), RGB(255, 196, 60)),
		p("Bola", "Bombilla", V(0.6, 0.6, 0.6), C(1.2, 4.7, 0.35), RGB(255, 244, 196), NEON),
	}
end
SECRETO[12] = function() -- un rayo guardado en un frasco
	local rayo = RGB(255, 236, 110)
	return {
		p("Bisel", "Peana", V(3.4, 0.8, 3.4), C(0, 0.4, 0), RGB(74, 80, 108)),
		p("Bisel", "RayoA", V(0.34, 1.5, 0.34), C(0.2, 3.7, 0) * g(0, 0, -24), rayo, NEON),
		p("Bisel", "RayoA", V(0.95, 0.32, 0.32), C(0.05, 2.95, 0) * g(0, 0, 12), rayo, NEON),
		p("Bisel", "RayoA", V(0.34, 1.5, 0.34), C(-0.1, 2.2, 0) * g(0, 0, -24), rayo, NEON),
		p("Rueda", "Frasco", V(3.6, 2.7, 2.7), C(0, 2.8, 0) * TUMBADO, RGB(170, 226, 255), { tr = 0.62 }),
		p("Rueda", "Tapa", V(0.7, 2, 2), C(0, 4.9, 0) * TUMBADO, ORO),
		p("Bola", "Tapa", V(0.8, 0.8, 0.8), C(0, 5.5, 0), ORO),
	}
end

------------------------------------------------------------------ MOJÓN Y CATALEJO
-- Montoncito de piedras con un cristal. «Cristal» se enciende cuando has descubierto el sitio.
function ExploracionPiezas.mojon(bioma: number): { any }
	return {
		p("Roca", "Base", V(2, 1.1, 1.8), C(0, 0.4, 0), RGB(150, 150, 164)),
		p("Roca", "Base", V(1.4, 0.8, 1.3), C(0.1, 1.2, 0) * g(0, 60), RGB(176, 176, 188)),
		p("Cristal", "Cristal", V(0.7, 1.7, 0.7), C(0, 2.3, 0) * g(4, 20, -4), acento(bioma)),
	}
end

-- Torre del mirador: tablero de 10 x 10 con el suelo de arriba en y = 0 y el terreno 9 studs más abajo. La rampa baja
-- hacia +X si `lado` es 1 y hacia -X si es -1. Los postes entran en el suelo, aunque no sea llano.
function ExploracionPiezas.mirador(bioma: number, lado: number): { any }
	local clara, oscura = RGB(196, 142, 84), RGB(132, 86, 52)
	local l = lado
	return {
		p("Bisel", "Tablero", V(10, 0.7, 10), C(0, -0.35, 0), clara, SOLIDO),
		palo("Poste", V(-4.5, -13, -4.5), V(-4.5, 3.2, -4.5), 0.75, oscura, SOLIDO),
		palo("Poste", V(4.5, -13, -4.5), V(4.5, 3.2, -4.5), 0.75, oscura, SOLIDO),
		palo("Poste", V(-4.5, -13, 4.5), V(-4.5, 3.2, 4.5), 0.75, oscura, SOLIDO),
		palo("Poste", V(4.5, -13, 4.5), V(4.5, 3.2, 4.5), 0.75, oscura, SOLIDO),
		palo("Tirante", V(-4.4, -1.4, -4.5), V(4.4, -8, -4.5), 0.42, oscura),
		palo("Barandilla", V(-4.8, 2.7, -4.5), V(4.8, 2.7, -4.5), 0.5, clara, SOLIDO),
		palo("Barandilla", V(-4.8, 2.7, 4.5), V(4.8, 2.7, 4.5), 0.5, clara, SOLIDO),
		palo("Barandilla", V(-4.5 * l, 2.7, -4.8), V(-4.5 * l, 2.7, 4.8), 0.5, clara, SOLIDO),
		p("Bisel", "Rampa", V(20.8, 0.6, 5), C(14.05 * l, -4.75, 0) * g(0, 0, -25.9 * l), clara, SOLIDO),
		palo("Pasamanos", V(4.6 * l, 2.5, -2.5), V(22.6 * l, -6.4, -2.5), 0.36, oscura),
		palo("Pasamanos", V(4.6 * l, 2.5, 2.5), V(22.6 * l, -6.4, 2.5), 0.36, oscura),
		palo("Mastil", V(-4.5 * l, 3, 4.5), V(-4.5 * l, 9.4, 4.5), 0.32, oscura),
		p("Cuña", "Bandera", V(0.2, 1.7, 2.9), C(-4.5 * l, 8.4, 6.1) * g(0, 0, 0), acento(bioma)),
	}
end

function ExploracionPiezas.catalejo(): { any }
	local eje = C(0, 3.7, 0) * g(6)
	return {
		palo("Trípode", V(0, 3.4, 0), V(-1.1, 0, -0.7), 0.24, MADERA),
		palo("Trípode", V(0, 3.4, 0), V(1.1, 0, -0.7), 0.24, MADERA),
		palo("Trípode", V(0, 3.4, 0), V(0, 0, 1.2), 0.24, MADERA),
		p("Cilindro", "Tubo", V(1.9, 0.72, 0.72), eje * C(0, 0, 0.5) * g(0, 90), RGB(214, 150, 74)),
		p("Cilindro", "Tubo", V(1.5, 0.95, 0.95), eje * C(0, 0, -1) * g(0, 90), RGB(214, 150, 74)),
		p("Aro", "Tubo", V(1.2, 1.2, 0.34), eje * C(0, 0, -1.75), ORO),
		disco("Lente", 0.9, 0.9, 0.24, eje * C(0, 0, -1.74), RGB(170, 230, 255), NEON),
	}
end

-- La luciérnaga que guía. Las alas son «Ala1» y «Ala2»; «Luz» es la barriga encendida.
function ExploracionPiezas.luciernaga(color: Color3): { any }
	return {
		p("Bola", "Luz", V(1.05, 1.05, 1.05), C(0, 0, 0.32), color, NEON),
		p("Bola", "Cuerpo", V(0.72, 0.72, 0.72), C(0, 0.1, -0.42), NOCHE),
		p("Bola", "Cuerpo", V(0.22, 0.22, 0.22), C(-0.2, 0.22, -0.74), CREMA),
		p("Bola", "Cuerpo", V(0.22, 0.22, 0.22), C(0.2, 0.22, -0.74), CREMA),
		disco("Ala1", 1.5, 0.72, 0.07, C(-0.85, 0.5, 0.1) * g(70, 0, 0), CREMA, { tr = 0.35 }),
		disco("Ala2", 1.5, 0.72, 0.07, C(0.85, 0.5, 0.1) * g(70, 0, 0), CREMA, { tr = 0.35 }),
	}
end

function ExploracionPiezas.hito(bioma: number): { any }
	return HITO[bioma]()
end
function ExploracionPiezas.secreto(bioma: number): { any }
	return SECRETO[bioma]()
end

------------------------------------------------------------------ PONERLAS EN EL MUNDO
-- Devuelve el modelo con sus piezas ancladas; el pivote queda en `cf` (suelo, mirando al frente).
function ExploracionPiezas.monta(nombre: string, list: { any }, cf: CFrame): Model
	local model = Instance.new("Model")
	model.Name = nombre
	for _, d in list do
		local part
		if d.forma == "Cuña" then
			part = Instance.new("WedgePart")
			part.TopSurface, part.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
			part.Size, part.CFrame = d.size, cf * d.cf
		else
			part = Talla.make(d.forma)
			Talla.fit(part, d.size, cf * d.cf)
		end
		part.Name = d.nombre
		part.Anchored = true
		part.CanCollide, part.CanQuery, part.CanTouch = d.solido == true, d.solido == true, false
		part.Material = if d.neon then Enum.Material.Neon else Enum.Material.SmoothPlastic
		part.Color = d.color
		part.Transparency = d.tr or 0
		part.CastShadow = false
		if part:IsA("PartOperation") then
			part.UsePartColor = true
		end
		part.Parent = model
	end
	model.WorldPivot = cf
	return model
end

-- Etiquetas de lo que ya está puesto en el mapa: por ellas lo encuentra ExploracionController.
ExploracionPiezas.HITO, ExploracionPiezas.MOJON = "HitoExplora", "MojonExplora"
function ExploracionPiezas.etiqueta(model: Model, bioma: number, etiqueta: string)
	model:SetAttribute("Bioma", bioma)
	CollectionService:AddTag(model, etiqueta)
end

return ExploracionPiezas
