-- Animaciones propias del personaje, hechas por código (sin assets).
--
-- Cada animación es una lista de fotogramas clave con giros en grados por
-- articulación del cuerpo R15. Se SUMAN a la animación normal de Roblox
-- (andar, sujetar el taladro...) retocando Motor6D.Transform en cada paso de
-- físicas, así que no hay que subir nada a Roblox y se pueden pulir aquí.
--
-- Articulaciones: Root (todo el cuerpo), Waist (torso), Neck, RightShoulder,
-- LeftShoulder, RightElbow, LeftElbow, RightHip, LeftHip, RightKnee, LeftKnee.
-- Campos de cada articulación (todos opcionales):
--   x = cabeceo (+ hacia atrás / en hombro, + sube el brazo hacia delante)
--   y = giro (+ hacia la izquierda)      z = ladeo
--   s = desliza la pieza a lo largo de sí misma (− estira el brazo: estocada)
--   h = sube o baja (solo tiene sentido en Root: agacharse)
-- Los giros se aplican en el espacio del cuerpo, no en el de la pieza.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Poses = {}

local RAD = math.rad

------------------------------------------------------------------ ANIMACIONES
-- { length = segundos, keys = { { tiempo, pose }, ... } }
-- hold = true: la última pose se mantiene hasta que se suelta con Poses.hold(false).
--
-- Cómo están hechas para que parezcan de una persona y no de un robot:
--   1. Anticipación: antes de golpear, el cuerpo se recoge hacia el lado contrario.
--   2. El golpe sale de las piernas y la cadera, luego el torso y al final el brazo.
--   3. Inercia: el golpe se pasa un poco de largo y vuelve (no frena en seco).
--   4. El brazo libre, la cabeza y las rodillas compensan el peso.
-- Entre fotogramas se interpola con curvas (sin parones en cada clave), las
-- animaciones se funden unas con otras y todo pasa por un suavizado final.
local ANIMS = {
	-- Combo 1: estocada recta. Pie izquierdo delante, empuja la cadera.
	Thrust = { length = 0.4, keys = {
		{ 0, {} },
		{ 0.08, { Root = { x = 5, h = -0.2, y = -8 }, Waist = { y = -34, x = 4 }, Neck = { y = 26 }, RightShoulder = { s = 0.45, x = -14 }, RightElbow = { x = 38 }, LeftShoulder = { x = 42, y = -14 }, LeftElbow = { x = 30 }, RightKnee = { x = -16 }, LeftKnee = { x = -12 } } },
		{ 0.15, { Root = { x = -17, h = -0.12, y = 10 }, Waist = { y = 36, x = -6 }, Neck = { y = -22, x = 6 }, RightShoulder = { s = -1.0, x = 8 }, RightElbow = { x = -4 }, LeftShoulder = { x = -58, y = 16 }, LeftElbow = { x = 24 }, RightHip = { x = -24 }, LeftHip = { x = 28 }, LeftKnee = { x = -28 }, RightKnee = { x = -6 } } },
		{ 0.22, { Root = { x = -13, h = -0.1, y = 8 }, Waist = { y = 30, x = -4 }, Neck = { y = -18 }, RightShoulder = { s = -0.82, x = 5 }, LeftShoulder = { x = -46, y = 12 }, LeftElbow = { x = 30 }, RightHip = { x = -18 }, LeftHip = { x = 22 }, LeftKnee = { x = -22 } } },
		{ 0.31, { Root = { x = -4, h = -0.05 }, Waist = { y = 10 }, RightShoulder = { s = -0.25 }, RightElbow = { x = 14 }, LeftShoulder = { x = -12 }, LeftHip = { x = 6 } } },
		{ 0.4, {} },
	} },
	-- Combo 2: revés horizontal. Aprovecha el giro que dejó la estocada.
	Slash = { length = 0.44, keys = {
		{ 0, {} },
		{ 0.09, { Root = { y = 22, z = 5, h = -0.15 }, Waist = { y = 52, x = 4 }, Neck = { y = -38 }, RightShoulder = { y = 34, x = 18, s = 0.15 }, RightElbow = { x = 46 }, LeftShoulder = { x = 20, y = 24 }, LeftElbow = { x = 20 }, RightKnee = { x = -14 }, LeftKnee = { x = -14 } } },
		{ 0.18, { Root = { y = -30, x = -9, z = -8, h = -0.2 }, Waist = { y = -62, x = -4 }, Neck = { y = 40 }, RightShoulder = { y = -30, x = 14, s = -0.7 }, RightElbow = { x = 4 }, LeftShoulder = { x = -34, y = 38 }, LeftElbow = { x = 34 }, RightHip = { x = 16 }, LeftHip = { x = -14 }, RightKnee = { x = -24 } } },
		{ 0.26, { Root = { y = -38, x = -7, z = -6, h = -0.16 }, Waist = { y = -70 }, Neck = { y = 44 }, RightShoulder = { y = -48, x = 8, s = -0.5 }, RightElbow = { x = 16 }, LeftShoulder = { x = -26, y = 30 }, RightHip = { x = 12 }, RightKnee = { x = -18 } } },
		{ 0.35, { Root = { y = -14, x = -2 }, Waist = { y = -26 }, Neck = { y = 16 }, RightShoulder = { y = -16, s = -0.15 }, RightElbow = { x = 20 }, LeftShoulder = { x = -8 } } },
		{ 0.44, {} },
	} },
	-- Combo 3: se agacha, gira sobre sí mismo y clava el taladro con todo el peso.
	Heavy = { length = 0.62, keys = {
		{ 0, {} },
		{ 0.1, { Root = { y = 55, h = -0.55, x = 8 }, Waist = { y = 30, x = 6 }, Neck = { y = -50 }, RightShoulder = { s = 0.45, x = -18 }, RightElbow = { x = 50 }, LeftShoulder = { x = 30, y = 30 }, LeftElbow = { x = 40 }, RightHip = { x = 28 }, LeftHip = { x = 24 }, RightKnee = { x = -42 }, LeftKnee = { x = -38 } } },
		{ 0.22, { Root = { y = -170, h = 0.25, x = 2 }, Waist = { y = -24 }, Neck = { y = -30 }, RightShoulder = { s = -0.3, y = -30, x = 20 }, RightElbow = { x = 30 }, LeftShoulder = { x = -30, y = 50 }, LeftElbow = { x = 20 }, RightHip = { x = 10 }, LeftHip = { x = -10 }, RightKnee = { x = -20 }, LeftKnee = { x = -30 } } },
		{ 0.31, { Root = { y = -330, h = 0.1, x = -8 }, Waist = { y = -10 }, Neck = { y = 20 }, RightShoulder = { s = 0.2, x = 0 }, RightElbow = { x = 40 }, LeftShoulder = { x = -50, y = 30 } } },
		{ 0.38, { Root = { y = -360, x = -26, h = -0.35 }, Waist = { y = 30, x = -8 }, Neck = { x = 14, y = -20 }, RightShoulder = { s = -1.25, x = 10 }, RightElbow = { x = -6 }, LeftShoulder = { x = -78, y = 12 }, LeftElbow = { x = 16 }, RightHip = { x = -32 }, LeftHip = { x = 38 }, LeftKnee = { x = -46 }, RightKnee = { x = -8 } } },
		{ 0.47, { Root = { y = -360, x = -19, h = -0.3 }, Waist = { y = 24, x = -6 }, Neck = { x = 10, y = -16 }, RightShoulder = { s = -1.02, x = 6 }, LeftShoulder = { x = -60, y = 10 }, LeftElbow = { x = 26 }, RightHip = { x = -24 }, LeftHip = { x = 30 }, LeftKnee = { x = -38 } } },
		{ 0.56, { Root = { y = -360, x = -5, h = -0.1 }, Waist = { y = 8 }, RightShoulder = { s = -0.3 }, RightElbow = { x = 16 }, LeftShoulder = { x = -16 }, LeftHip = { x = 8 }, LeftKnee = { x = -10 } } },
		{ 0.62, { Root = { y = -360 } } },
	} },
	-- Cargando la Perforación: recogido como un muelle, el taladro atrás.
	ChargeHold = { length = 0.3, hold = true, shake = 1.1, keys = {
		{ 0, {} },
		{ 0.3, { Root = { h = -0.6, x = -6, y = -14 }, Waist = { y = -44, x = -8 }, Neck = { y = 40, x = 6 }, RightShoulder = { s = 0.55, x = -24 }, RightElbow = { x = 58 }, LeftShoulder = { x = 72, y = -22 }, LeftElbow = { x = 22 }, RightHip = { x = 4 }, LeftHip = { x = 34 }, RightKnee = { x = -46 }, LeftKnee = { x = -44 } } },
	} },
	-- Perforación: sale disparado con el cuerpo en línea tras el taladro.
	Pierce = { length = 0.5, keys = {
		{ 0, { Root = { h = -0.6, x = -6 }, Waist = { y = -44 }, RightShoulder = { s = 0.55, x = -24 }, RightElbow = { x = 58 }, LeftShoulder = { x = 72 }, RightKnee = { x = -46 }, LeftKnee = { x = -44 } } },
		{ 0.07, { Root = { x = -44, h = -0.25 }, Waist = { y = 30, x = -8 }, Neck = { x = 34 }, RightShoulder = { s = -1.3, x = 14 }, LeftShoulder = { x = -88, y = 14 }, LeftElbow = { x = 10 }, RightHip = { x = -48 }, LeftHip = { x = 30 }, LeftKnee = { x = -62 }, RightKnee = { x = -6 } } },
		{ 0.28, { Root = { x = -40, h = -0.2 }, Waist = { y = 26, x = -6 }, Neck = { x = 30 }, RightShoulder = { s = -1.2, x = 12 }, LeftShoulder = { x = -82, y = 12 }, RightHip = { x = -42 }, LeftHip = { x = 34 }, LeftKnee = { x = -54 } } },
		{ 0.38, { Root = { x = -14, h = -0.4 }, Waist = { y = 10 }, Neck = { x = 10 }, RightShoulder = { s = -0.5 }, RightElbow = { x = 12 }, LeftShoulder = { x = -20 }, RightHip = { x = 10 }, LeftHip = { x = 30 }, RightKnee = { x = -40 }, LeftKnee = { x = -44 } } },
		{ 0.5, {} },
	} },
	-- Sacacorchos: se hunde y sube en espiral con el taladro hacia el cielo.
	Launcher = { length = 0.62, keys = {
		{ 0, {} },
		{ 0.1, { Root = { h = -0.8, x = -14, y = -20 }, Waist = { y = -36, x = -12 }, Neck = { x = 16, y = 30 }, RightShoulder = { x = -40, s = 0.2 }, RightElbow = { x = 40 }, LeftShoulder = { x = 30, y = -20 }, RightHip = { x = 46 }, LeftHip = { x = 40 }, RightKnee = { x = -70 }, LeftKnee = { x = -64 } } },
		{ 0.2, { Root = { h = 0.5, x = 12, y = 120 }, Waist = { y = 30, x = 12 }, Neck = { x = -22 }, RightShoulder = { x = 150, s = -0.8 }, RightElbow = { x = 0 }, LeftShoulder = { x = -40, y = 40 }, LeftElbow = { x = 30 }, RightHip = { x = -14 }, LeftHip = { x = 20 }, LeftKnee = { x = -30 } } },
		{ 0.3, { Root = { h = 0.7, x = 14, y = 320 }, Waist = { y = 12, x = 10 }, Neck = { x = -26 }, RightShoulder = { x = 172, s = -0.95 }, LeftShoulder = { x = -30, y = 50 }, LeftElbow = { x = 20 }, RightHip = { x = -10 }, LeftHip = { x = 30 }, LeftKnee = { x = -46 } } },
		{ 0.42, { Root = { h = 0.2, x = 6, y = 360 }, Waist = { x = 4 }, Neck = { x = -12 }, RightShoulder = { x = 120, s = -0.5 }, RightElbow = { x = 20 }, LeftShoulder = { x = 10 }, RightKnee = { x = -16 }, LeftKnee = { x = -16 } } },
		{ 0.52, { Root = { h = -0.25, y = 360 }, RightShoulder = { x = 30 }, RightElbow = { x = 24 }, RightKnee = { x = -24 }, LeftKnee = { x = -24 } } },
		{ 0.62, { Root = { y = 360 } } },
	} },
	-- Barrido desde la guardia: giro bajo con el taladro extendido.
	Sweep = { length = 0.56, keys = {
		{ 0, {} },
		{ 0.08, { Root = { h = -0.6, y = 40, x = -6 }, Waist = { y = 40 }, Neck = { y = -40 }, RightShoulder = { y = 40, x = 20, s = 0.1 }, RightElbow = { x = 40 }, LeftShoulder = { x = 50, y = 40 }, RightHip = { x = 30 }, LeftHip = { x = 30 }, RightKnee = { x = -50 }, LeftKnee = { x = -50 } } },
		{ 0.22, { Root = { h = -0.7, y = -150, x = -10, z = -6 }, Waist = { y = -40 }, Neck = { y = 30 }, RightShoulder = { y = -50, x = 6, s = -0.9 }, RightElbow = { x = 0 }, LeftShoulder = { x = 40, y = 70 }, LeftElbow = { x = 10 }, RightHip = { x = 40 }, LeftHip = { x = -6 }, RightKnee = { x = -64 }, LeftKnee = { x = -20 } } },
		{ 0.36, { Root = { h = -0.6, y = -345, x = -8 }, Waist = { y = -30 }, Neck = { y = 20 }, RightShoulder = { y = -40, x = 6, s = -0.85 }, LeftShoulder = { x = 40, y = 60 }, RightHip = { x = 36 }, LeftHip = { x = 4 }, RightKnee = { x = -56 }, LeftKnee = { x = -30 } } },
		{ 0.46, { Root = { h = -0.3, y = -360, x = -3 }, Waist = { y = -10 }, RightShoulder = { y = -12, s = -0.3 }, RightElbow = { x = 16 }, LeftShoulder = { x = 20, y = 14 }, RightKnee = { x = -26 }, LeftKnee = { x = -24 } } },
		{ 0.56, { Root = { y = -360 } } },
	} },
	-- Caída en barrena: de cabeza con el taladro por delante.
	PlungeHold = { length = 0.16, hold = true, shake = 0.8, keys = {
		{ 0, {} },
		{ 0.16, { Root = { x = -62, h = 0.1 }, Waist = { x = -14, y = 16 }, Neck = { x = 40 }, RightShoulder = { x = 40, s = -1.1 }, LeftShoulder = { x = -70, y = 24 }, LeftElbow = { x = 20 }, RightHip = { x = -30 }, LeftHip = { x = 10 }, RightKnee = { x = -30 }, LeftKnee = { x = -70 } } },
	} },
	-- Aterrizaje de la caída: rodilla al suelo, absorbe el golpe y se levanta.
	PlungeLand = { length = 0.6, keys = {
		{ 0, { Root = { x = -50, h = -0.3 }, RightShoulder = { x = 20, s = -1.0 }, Neck = { x = 30 } } },
		{ 0.07, { Root = { x = -36, h = -1.15 }, Waist = { x = -22 }, Neck = { x = 34 }, RightShoulder = { x = -50, s = -0.6 }, RightElbow = { x = 10 }, LeftShoulder = { x = 20, y = 30 }, LeftElbow = { x = 40 }, RightHip = { x = 74 }, LeftHip = { x = 20 }, RightKnee = { x = -100 }, LeftKnee = { x = -84 } } },
		{ 0.2, { Root = { x = -30, h = -1.0 }, Waist = { x = -16 }, Neck = { x = 24 }, RightShoulder = { x = -46, s = -0.5 }, LeftShoulder = { x = 16, y = 24 }, LeftElbow = { x = 36 }, RightHip = { x = 66 }, LeftHip = { x = 18 }, RightKnee = { x = -90 }, LeftKnee = { x = -76 } } },
		{ 0.42, { Root = { x = -10, h = -0.4 }, Waist = { x = -4 }, Neck = { x = 6 }, RightShoulder = { x = -10 }, RightHip = { x = 26 }, LeftHip = { x = 14 }, RightKnee = { x = -40 }, LeftKnee = { x = -36 } } },
		{ 0.6, {} },
	} },
	-- Contraestocada tras esquivar: rasante, casi tumbado.
	DashStrike = { length = 0.42, keys = {
		{ 0, { Root = { h = -0.7, x = -24 }, RightHip = { x = 30 }, LeftHip = { x = 46 }, RightKnee = { x = -50 }, LeftKnee = { x = -60 } } },
		{ 0.08, { Root = { h = -0.75, x = -36, y = 12 }, Waist = { y = 38, x = -6 }, Neck = { x = 30, y = -24 }, RightShoulder = { s = -1.15, x = -6 }, LeftShoulder = { x = -70, y = 30 }, LeftElbow = { x = 20 }, RightHip = { x = -36 }, LeftHip = { x = 60 }, RightKnee = { x = -10 }, LeftKnee = { x = -84 } } },
		{ 0.2, { Root = { h = -0.65, x = -30, y = 10 }, Waist = { y = 30 }, Neck = { x = 24, y = -18 }, RightShoulder = { s = -0.95 }, LeftShoulder = { x = -56, y = 24 }, RightHip = { x = -28 }, LeftHip = { x = 52 }, LeftKnee = { x = -74 } } },
		{ 0.32, { Root = { h = -0.3, x = -10 }, Waist = { y = 8 }, RightShoulder = { s = -0.3 }, RightElbow = { x = 14 }, LeftHip = { x = 20 }, LeftKnee = { x = -30 }, RightKnee = { x = -16 } } },
		{ 0.42, {} },
	} },
	-- Esquiva: se agacha, se lanza y sale rodando sobre el hombro.
	Dodge = { length = 0.42, keys = {
		{ 0, {} },
		{ 0.07, { Root = { h = -0.9, x = -34 }, Waist = { x = -20, y = 10 }, Neck = { x = 24 }, RightShoulder = { x = -20 }, RightElbow = { x = 40 }, LeftShoulder = { x = -64, y = 10 }, LeftElbow = { x = 30 }, RightHip = { x = 58 }, LeftHip = { x = 30 }, RightKnee = { x = -76 }, LeftKnee = { x = -52 } } },
		{ 0.2, { Root = { h = -0.8, x = -26, z = 6 }, Waist = { x = -14 }, Neck = { x = 16 }, RightShoulder = { x = -10 }, RightElbow = { x = 30 }, LeftShoulder = { x = -44 }, RightHip = { x = 26 }, LeftHip = { x = 52 }, RightKnee = { x = -46 }, LeftKnee = { x = -66 } } },
		{ 0.32, { Root = { h = -0.35, x = -10 }, Waist = { x = -4 }, LeftShoulder = { x = -14 }, RightHip = { x = 14 }, LeftHip = { x = 20 }, RightKnee = { x = -30 }, LeftKnee = { x = -30 } } },
		{ 0.42, {} },
	} },
	-- Guardia: el taladro cruzado delante del pecho, rodillas flexionadas.
	Block = { length = 0.14, hold = true, keys = {
		{ 0, {} },
		{ 0.14, { Root = { h = -0.38, x = -7 }, Waist = { y = -16, x = -3 }, RightShoulder = { x = 22, y = 58, s = 0.25 }, RightElbow = { x = 28 }, LeftShoulder = { x = 78, y = -32 }, LeftElbow = { x = 42 }, RightHip = { x = 16 }, LeftHip = { x = 12 }, RightKnee = { x = -26 }, LeftKnee = { x = -22 }, Neck = { x = -6, y = 12 } } },
	} },
	-- Parada: aparta el golpe hacia fuera con un latigazo de muñeca y hombro.
	Parry = { length = 0.36, keys = {
		{ 0, {} },
		{ 0.06, { Root = { x = -7, y = -16, h = -0.1 }, Waist = { y = -46 }, Neck = { y = 34 }, RightShoulder = { x = 34, y = -52, s = -0.4 }, RightElbow = { x = 10 }, LeftShoulder = { x = 44, y = -20 }, LeftElbow = { x = 30 } } },
		{ 0.15, { Root = { y = -11, x = -4 }, Waist = { y = -36 }, Neck = { y = 26 }, RightShoulder = { x = 28, y = -42, s = -0.25 }, RightElbow = { x = 16 }, LeftShoulder = { x = 30, y = -14 } } },
		{ 0.27, { Waist = { y = -10 }, RightShoulder = { x = 10, y = -12 }, RightElbow = { x = 10 } } },
		{ 0.36, {} },
	} },
	-- Recibir un golpe: el cuerpo cede y se recompone.
	Hit = { length = 0.4, keys = {
		{ 0, {} },
		{ 0.06, { Root = { x = 22, h = -0.18, z = 6 }, Waist = { x = 16, y = 14 }, Neck = { x = 26, z = -10 }, RightShoulder = { x = -30 }, RightElbow = { x = 20 }, LeftShoulder = { x = -36, y = 20 }, LeftElbow = { x = 26 }, RightKnee = { x = -18 }, LeftKnee = { x = -10 } } },
		{ 0.18, { Root = { x = 10, h = -0.12, z = -3 }, Waist = { x = 6, y = -6 }, Neck = { x = 8, z = 6 }, RightShoulder = { x = -12 }, LeftShoulder = { x = -14 }, RightKnee = { x = -12 } } },
		{ 0.4, {} },
	} },
	-- Guardia rota o golpe parado: te quedas vendido, tambaleándote.
	Stun = { length = 0.9, keys = {
		{ 0, {} },
		{ 0.1, { Root = { x = 22, z = 10, h = -0.2 }, Waist = { x = 12, y = -20 }, Neck = { x = 25, z = -14 }, RightShoulder = { x = -60, y = -30 }, RightElbow = { x = 20 }, LeftShoulder = { x = -40, y = 30 }, LeftElbow = { x = 30 }, RightKnee = { x = -20 }, LeftKnee = { x = -8 } } },
		{ 0.4, { Root = { x = 12, z = -10, h = -0.3 }, Waist = { x = 6, y = 14 }, Neck = { x = 10, z = 14 }, RightShoulder = { x = -50, y = -20 }, RightElbow = { x = 30 }, LeftShoulder = { x = -30, y = 20 }, RightKnee = { x = -10 }, LeftKnee = { x = -24 } } },
		{ 0.7, { Root = { x = 6, z = 6, h = -0.2 }, Neck = { z = -8 }, RightShoulder = { x = -30 }, RightKnee = { x = -14 }, LeftKnee = { x = -14 } } },
		{ 0.9, {} },
	} },
	-- Choque de taladros: empuja con todo el cuerpo.
	Brace = { length = 0.2, hold = true, shake = 1.6, keys = {
		{ 0, {} },
		{ 0.2, { Root = { x = -18, h = -0.4 }, Waist = { y = 14, x = -6 }, RightShoulder = { s = -0.5, x = 4 }, RightElbow = { x = 14 }, LeftShoulder = { x = 82, y = -28 }, LeftElbow = { x = 20 }, RightHip = { x = -30 }, LeftHip = { x = 35 }, RightKnee = { x = -12 }, LeftKnee = { x = -40 }, Neck = { x = 10 } } },
	} },
	-- Embestida / remate: cuerpo lanzado con el taladro por delante.
	Lunge = { length = 0.12, hold = true, shake = 0.5, keys = {
		{ 0, {} },
		{ 0.12, { Root = { x = -34, h = -0.2 }, Waist = { y = 22 }, RightShoulder = { s = -1.1, x = 10 }, LeftShoulder = { x = -75, y = 20 }, RightHip = { x = -40 }, LeftHip = { x = 45 }, LeftKnee = { x = -50 }, Neck = { x = 24 } } },
	} },
	-- Golpe Sísmico: taladro arriba y contra el suelo.
	Slam = { length = 0.6, keys = {
		{ 0, {} },
		{ 0.14, { Root = { x = 12, h = 0.5 }, Waist = { x = 12 }, RightShoulder = { x = 80 }, RightElbow = { x = 30 }, LeftShoulder = { x = 150 }, LeftElbow = { x = 20 }, Neck = { x = -14 }, RightKnee = { x = -10 }, LeftKnee = { x = -10 } } },
		{ 0.24, { Root = { x = -38, h = -1.0 }, Waist = { x = -20 }, RightShoulder = { x = -55, s = -0.5 }, LeftShoulder = { x = 30 }, LeftElbow = { x = 30 }, RightHip = { x = 60 }, LeftHip = { x = 40 }, RightKnee = { x = -80 }, LeftKnee = { x = -70 }, Neck = { x = 25 } } },
		{ 0.4, { Root = { x = -30, h = -0.9 }, Waist = { x = -14 }, RightShoulder = { x = -50, s = -0.4 }, LeftShoulder = { x = 20 }, RightHip = { x = 55 }, LeftHip = { x = 35 }, RightKnee = { x = -70 }, LeftKnee = { x = -60 }, Neck = { x = 14 } } },
		{ 0.52, { Root = { x = -8, h = -0.3 }, RightShoulder = { x = -10 }, RightHip = { x = 16 }, LeftHip = { x = 12 }, RightKnee = { x = -26 }, LeftKnee = { x = -24 } } },
		{ 0.6, {} },
	} },
	-- Rayo / cadena: apunta y aguanta el retroceso.
	Point = { length = 0.5, keys = {
		{ 0, {} },
		{ 0.08, { Waist = { y = 26 }, RightShoulder = { s = -0.9 }, LeftShoulder = { x = 80, y = -30 }, LeftElbow = { x = 14 }, Root = { x = -8, h = -0.15 }, LeftHip = { x = 20 }, RightHip = { x = -15 }, LeftKnee = { x = -18 } } },
		{ 0.14, { Waist = { y = 20, x = 8 }, RightShoulder = { s = -0.4, x = 14 }, RightElbow = { x = 16 }, LeftShoulder = { x = 76, y = -30 }, Root = { x = 8, h = -0.1 }, Neck = { x = -8 } } },
		{ 0.36, { Waist = { y = 22 }, RightShoulder = { s = -0.7 }, LeftShoulder = { x = 78, y = -30 }, Root = { x = -4, h = -0.12 }, LeftKnee = { x = -12 } } },
		{ 0.5, {} },
	} },
	-- Torbellino: se recoge hacia un lado, arranca a girar inclinado con el
	-- taladro fuera y frena con un pequeño rebote al acabar la tercera vuelta.
	Whirl = { length = 1.15, keys = {
		{ 0, {} },
		{ 0.12, { Root = { y = 50, h = -0.45, x = 4 }, Waist = { y = 40, x = 6 }, Neck = { y = -30 }, RightShoulder = { y = 40, x = 20, s = 0.2 }, RightElbow = { x = 40 }, LeftShoulder = { x = 40, y = 20 }, LeftElbow = { x = 30 }, RightKnee = { x = -40 }, LeftKnee = { x = -36 }, RightHip = { x = 20 }, LeftHip = { x = 18 } } },
		{ 0.26, { Root = { y = -150, h = -0.35, z = -6 }, Waist = { y = -20 }, Neck = { y = 16 }, RightShoulder = { y = -80, x = 10, s = -0.7 }, RightElbow = { x = 4 }, LeftShoulder = { x = 90, y = 80 }, LeftElbow = { x = 10 }, RightKnee = { x = -30 }, LeftKnee = { x = -30 }, RightHip = { x = 14 }, LeftHip = { x = 14 } } },
		{ 0.6, { Root = { y = -600, h = -0.28, z = -8 }, Waist = { y = -24 }, Neck = { y = 18 }, RightShoulder = { y = -84, x = 12, s = -0.75 }, LeftShoulder = { x = 92, y = 84 }, RightKnee = { x = -26 }, LeftKnee = { x = -26 }, RightHip = { x = 12 }, LeftHip = { x = 12 } } },
		{ 0.95, { Root = { y = -1050, h = -0.32, z = -6 }, Waist = { y = -20 }, Neck = { y = 16 }, RightShoulder = { y = -78, x = 10, s = -0.7 }, LeftShoulder = { x = 88, y = 78 }, RightKnee = { x = -30 }, LeftKnee = { x = -30 }, RightHip = { x = 14 }, LeftHip = { x = 14 } } },
		{ 1.05, { Root = { y = -1088, h = -0.4, x = 4 }, Waist = { y = 8 }, Neck = { y = -6 }, RightShoulder = { y = -20, x = 14, s = -0.3 }, RightElbow = { x = 16 }, LeftShoulder = { x = 30, y = 20 }, LeftElbow = { x = 30 }, RightKnee = { x = -34 }, LeftKnee = { x = -30 }, RightHip = { x = 16 }, LeftHip = { x = 14 } } },
		{ 1.15, { Root = { y = -1080 } } },
	} },
	-- Golpe Sísmico: se agacha, salta con el taladro a dos manos por encima de
	-- la cabeza y lo clava en el suelo; aguanta el impacto y se levanta.
	AbilitySlam = { length = 0.75, keys = {
		{ 0, {} },
		{ 0.1, { Root = { h = -0.5, x = 6 }, Waist = { x = 8 }, Neck = { x = -6 }, RightShoulder = { x = -24 }, RightElbow = { x = 30 }, LeftShoulder = { x = -20 }, LeftElbow = { x = 30 }, RightHip = { x = 40 }, LeftHip = { x = 36 }, RightKnee = { x = -56 }, LeftKnee = { x = -50 } } },
		{ 0.22, { Root = { h = 0.65, x = 16 }, Waist = { x = 12 }, Neck = { x = -18 }, RightShoulder = { x = 168, s = 0.1 }, RightElbow = { x = 18 }, LeftShoulder = { x = 160 }, LeftElbow = { x = 16 }, RightHip = { x = -6 }, LeftHip = { x = 20 }, RightKnee = { x = -8 }, LeftKnee = { x = -30 } } },
		{ 0.3, { Root = { x = -40, h = -1.05 }, Waist = { x = -22 }, Neck = { x = 28 }, RightShoulder = { x = -44, s = -0.6 }, RightElbow = { x = 4 }, LeftShoulder = { x = -30 }, LeftElbow = { x = 20 }, RightHip = { x = 62 }, LeftHip = { x = 42 }, RightKnee = { x = -84 }, LeftKnee = { x = -72 } } },
		{ 0.36, { Root = { x = -45, h = -1.14 }, Waist = { x = -25 }, Neck = { x = 30 }, RightShoulder = { x = -50, s = -0.62 }, LeftShoulder = { x = -34 }, LeftElbow = { x = 24 }, RightHip = { x = 66 }, LeftHip = { x = 46 }, RightKnee = { x = -90 }, LeftKnee = { x = -78 } } },
		{ 0.52, { Root = { x = -32, h = -0.95 }, Waist = { x = -16 }, Neck = { x = 18 }, RightShoulder = { x = -44, s = -0.5 }, LeftShoulder = { x = -10 }, LeftElbow = { x = 30 }, RightHip = { x = 56 }, LeftHip = { x = 36 }, RightKnee = { x = -74 }, LeftKnee = { x = -62 } } },
		{ 0.64, { Root = { x = -8, h = -0.3 }, Waist = { x = -4 }, RightShoulder = { x = -10, s = -0.1 }, RightElbow = { x = 14 }, RightHip = { x = 16 }, LeftHip = { x = 12 }, RightKnee = { x = -26 }, LeftKnee = { x = -24 } } },
		{ 0.75, {} },
	} },
	-- Embestida: un respingo hacia atrás, sale lanzado con el taladro por
	-- delante y frena derrapando con el brazo libre para equilibrarse.
	Rush = { length = 0.62, keys = {
		{ 0, {} },
		{ 0.05, { Root = { h = -0.35, x = -10 }, Waist = { y = -20 }, Neck = { y = 16 }, RightShoulder = { s = 0.4, x = -10 }, RightElbow = { x = 40 }, LeftShoulder = { x = 30 }, RightKnee = { x = -30 }, LeftKnee = { x = -30 }, RightHip = { x = 16 }, LeftHip = { x = 20 } } },
		{ 0.12, { Root = { x = -38, h = -0.25 }, Waist = { y = 24 }, Neck = { x = 26 }, RightShoulder = { s = -1.15, x = 10 }, LeftShoulder = { x = -80, y = 20 }, LeftElbow = { x = 10 }, RightHip = { x = -42 }, LeftHip = { x = 48 }, LeftKnee = { x = -54 }, RightKnee = { x = -6 } } },
		{ 0.3, { Root = { x = -36, h = -0.22 }, Waist = { y = 22 }, Neck = { x = 24 }, RightShoulder = { s = -1.1, x = 10 }, LeftShoulder = { x = -76, y = 20 }, RightHip = { x = -40 }, LeftHip = { x = 44 }, LeftKnee = { x = -50 } } },
		{ 0.42, { Root = { x = 12, h = -0.55, z = 4 }, Waist = { y = 10, x = 6 }, Neck = { x = -6 }, RightShoulder = { s = -0.4, x = 20 }, RightElbow = { x = 16 }, LeftShoulder = { x = 40, y = 40 }, LeftElbow = { x = 10 }, RightHip = { x = 30 }, LeftHip = { x = -10 }, RightKnee = { x = -50 }, LeftKnee = { x = -20 } } },
		{ 0.52, { Root = { x = 4, h = -0.3 }, Waist = { y = 4 }, RightShoulder = { s = -0.1, x = 8 }, RightElbow = { x = 16 }, LeftShoulder = { x = 16, y = 14 }, RightHip = { x = 14 }, RightKnee = { x = -24 }, LeftKnee = { x = -14 } } },
		{ 0.62, {} },
	} },
	-- Giga Taladro: se recoge como un muelle apuntando con la mano libre,
	-- sale disparado en línea con el taladro y frena con todo el peso.
	GigaRush = { length = 0.95, keys = {
		{ 0, {} },
		{ 0.16, { Root = { h = -0.7, x = 4, y = -20 }, Waist = { y = -50, x = -10 }, Neck = { y = 44, x = 6 }, RightShoulder = { s = 0.6, x = -30 }, RightElbow = { x = 64 }, LeftShoulder = { x = 80, y = -30 }, LeftElbow = { x = 6 }, RightHip = { x = 8 }, LeftHip = { x = 36 }, RightKnee = { x = -56 }, LeftKnee = { x = -50 } } },
		{ 0.24, { Root = { x = -48, h = -0.3 }, Waist = { y = 30, x = -8 }, Neck = { x = 36 }, RightShoulder = { s = -1.35, x = 14 }, RightElbow = { x = -4 }, LeftShoulder = { x = -90, y = 14 }, LeftElbow = { x = 10 }, RightHip = { x = -50 }, LeftHip = { x = 34 }, LeftKnee = { x = -64 }, RightKnee = { x = -6 } } },
		{ 0.5, { Root = { x = -44, h = -0.26 }, Waist = { y = 28, x = -6 }, Neck = { x = 32 }, RightShoulder = { s = -1.3, x = 12 }, LeftShoulder = { x = -86, y = 12 }, RightHip = { x = -46 }, LeftHip = { x = 34 }, LeftKnee = { x = -58 } } },
		{ 0.64, { Root = { x = 16, h = -0.7, z = 5 }, Waist = { y = 12, x = 8 }, Neck = { x = -8 }, RightShoulder = { s = -0.6, x = 24 }, RightElbow = { x = 10 }, LeftShoulder = { x = 50, y = 46 }, LeftElbow = { x = 10 }, RightHip = { x = 40 }, LeftHip = { x = -10 }, RightKnee = { x = -64 }, LeftKnee = { x = -24 } } },
		{ 0.8, { Root = { x = 4, h = -0.4 }, Waist = { y = 4 }, RightShoulder = { s = -0.2, x = 10 }, RightElbow = { x = 16 }, LeftShoulder = { x = 20, y = 16 }, RightHip = { x = 18 }, RightKnee = { x = -30 }, LeftKnee = { x = -16 } } },
		{ 0.95, {} },
	} },
	-- Cadena Eléctrica: alza el taladro al cielo para cargarlo y lo baja
	-- apuntando; el retroceso del rayo le echa hacia atrás.
	Cast = { length = 0.72, keys = {
		{ 0, {} },
		{ 0.14, { Root = { h = 0.12, x = 8 }, Waist = { x = 10, y = -10 }, Neck = { x = -20 }, RightShoulder = { x = 170, s = -0.3 }, RightElbow = { x = 6 }, LeftShoulder = { x = 40, y = -20 }, LeftElbow = { x = 40 }, RightKnee = { x = -10 }, LeftKnee = { x = -14 } } },
		{ 0.24, { Root = { x = -12, h = -0.22 }, Waist = { y = 26 }, Neck = { x = 6 }, RightShoulder = { x = 10, s = -1.0 }, RightElbow = { x = 0 }, LeftShoulder = { x = 80, y = -30 }, LeftElbow = { x = 14 }, LeftHip = { x = 24 }, RightHip = { x = -16 }, LeftKnee = { x = -24 } } },
		{ 0.32, { Root = { x = 5, h = -0.16 }, Waist = { y = 22, x = 6 }, Neck = { x = -6 }, RightShoulder = { x = 22, s = -0.6 }, RightElbow = { x = 14 }, LeftShoulder = { x = 76, y = -30 }, LeftHip = { x = 18 }, LeftKnee = { x = -16 } } },
		{ 0.55, { Root = { x = -4, h = -0.14 }, Waist = { y = 22 }, RightShoulder = { x = 12, s = -0.8 }, LeftShoulder = { x = 78, y = -30 }, LeftKnee = { x = -12 } } },
		{ 0.72, {} },
	} },
	-- Rayo Perforador: planta los pies, carga con el taladro a dos manos y el
	-- haz le empuja hacia atrás mientras dura.
	Beam = { length = 0.85, keys = {
		{ 0, {} },
		{ 0.1, { Root = { h = -0.4, x = 6 }, Waist = { y = -30 }, Neck = { y = 24 }, RightShoulder = { s = 0.4, x = -10 }, RightElbow = { x = 50 }, LeftShoulder = { x = 60, y = -40 }, LeftElbow = { x = 30 }, RightKnee = { x = -40 }, LeftKnee = { x = -40 }, RightHip = { x = 20 }, LeftHip = { x = 24 } } },
		{ 0.18, { Root = { x = -6, h = -0.45 }, Waist = { y = 24 }, Neck = { y = -6 }, RightShoulder = { s = -0.9, x = 6 }, RightElbow = { x = 0 }, LeftShoulder = { x = 82, y = -34 }, LeftElbow = { x = 20 }, LeftHip = { x = 32 }, RightHip = { x = -24 }, LeftKnee = { x = -40 }, RightKnee = { x = -14 } } },
		{ 0.25, { Root = { x = 14, h = -0.5 }, Waist = { y = 24, x = 8 }, Neck = { x = -10 }, RightShoulder = { s = -0.5, x = 18 }, RightElbow = { x = 10 }, LeftShoulder = { x = 84, y = -30 }, LeftElbow = { x = 22 }, LeftHip = { x = 34 }, RightHip = { x = -20 }, LeftKnee = { x = -44 }, RightKnee = { x = -18 } } },
		{ 0.52, { Root = { x = 8, h = -0.46 }, Waist = { y = 24, x = 5 }, Neck = { x = -6 }, RightShoulder = { s = -0.65, x = 12 }, LeftShoulder = { x = 82, y = -32 }, LeftElbow = { x = 20 }, LeftHip = { x = 32 }, RightHip = { x = -22 }, LeftKnee = { x = -42 }, RightKnee = { x = -16 } } },
		{ 0.68, { Root = { x = 0, h = -0.2 }, Waist = { y = 8 }, RightShoulder = { s = -0.2 }, RightElbow = { x = 14 }, LeftShoulder = { x = 20 }, LeftKnee = { x = -16 } } },
		{ 0.85, {} },
	} },
}

-- Postura de combate (se mezcla sola cuando hay pelea cerca): rodillas
-- flexionadas, cuerpo de medio lado y la mano libre arriba. Respira.
local STANCE = {
	Root = { h = -0.16, x = -3 }, Waist = { y = -12 }, Neck = { y = 12 },
	RightShoulder = { x = 10 }, RightElbow = { x = 14 },
	LeftShoulder = { x = 34, y = -10 }, LeftElbow = { x = 40 },
	RightHip = { x = 8 }, LeftHip = { x = 6 }, RightKnee = { x = -14 }, LeftKnee = { x = -12 },
}

local JOINT_PARTS = {
	Root = "LowerTorso", Waist = "UpperTorso", Neck = "Head",
	RightShoulder = "RightUpperArm", LeftShoulder = "LeftUpperArm",
	RightElbow = "RightLowerArm", LeftElbow = "LeftLowerArm",
	RightHip = "RightUpperLeg", LeftHip = "LeftUpperLeg",
	RightKnee = "RightLowerLeg", LeftKnee = "LeftLowerLeg",
}
local FIELDS = { "x", "y", "z", "s", "h" }

local rigs = {} -- [Model] = { joints = { [nombre] = { motor, base, written } }, active = { ... } }

-- Los avatares R15 de ahora usan AnimationConstraint (sin C0 ni C1, con dos Attachment); los de antes, Motor6D.
-- Devuelve los giros de los dos lados de la articulación, o nil si no es ninguna de las dos.
local function turnsOf(joint: Instance?): (CFrame?, CFrame?)
	if joint and joint:IsA("Motor6D") then
		return joint.C0.Rotation, joint.C1.Rotation
	elseif joint and joint:IsA("AnimationConstraint") and joint.Attachment0 and joint.Attachment1 then
		return joint.Attachment0.CFrame.Rotation, joint.Attachment1.CFrame.Rotation
	end
	return nil, nil
end
-- nil si la articulación no está girada (lo normal en R15): así no se hacen cuentas de más.
local function tilted(rotation: CFrame): CFrame?
	return if rotation:FuzzyEq(CFrame.identity, 1e-4) then nil else rotation
end

local function rigOf(character: Model)
	local rig = rigs[character]
	if rig then
		return rig
	end
	local joints = {}
	for name, partName in JOINT_PARTS do
		local part = character:FindFirstChild(partName)
		local motor = part and part:FindFirstChild(name)
		local r0, r1 = turnsOf(motor)
		if r0 and r1 then
			joints[name] = { motor = motor, r0 = tilted(r0), r1 = tilted(r1), base = motor.Transform, written = nil, shown = { x = 0, y = 0, z = 0, s = 0, h = 0 } }
		end
	end
	if next(joints) == nil then
		return nil -- cuerpo R6 u otro: sin animaciones propias (el resto del combate funciona igual)
	end
	rig = { joints = joints, active = {}, stance = 0, stanceGoal = 0, lookAt = nil :: Vector3?, frozen = 0 }
	rigs[character] = rig
	rig.gone = character.Destroying:Connect(function()
		rigs[character] = nil
	end)
	return rig
end

-- Valor de un campo en la clave i (0 si esa clave no lo mueve).
local function keyValue(keys, i: number, name: string, field: string): number
	local joint = keys[i][2][name]
	return joint and joint[field] or 0
end

-- Pendiente de la curva en una clave: la media de sus vecinas, salvo en los
-- extremos del movimiento (donde el cuerpo cambia de sentido) y en la primera
-- y la última clave, que entran y salen suaves.
local function tangent(keys, i: number, name: string, field: string): number
	if i <= 1 or i >= #keys then
		return 0
	end
	local before, here, after = keyValue(keys, i - 1, name, field), keyValue(keys, i, name, field), keyValue(keys, i + 1, name, field)
	if (here - before) * (after - here) <= 0 then
		return 0
	end
	return (after - before) / (keys[i + 1][1] - keys[i - 1][1])
end

-- Suma a `into` la pose de una animación en el instante t, con su peso.
-- Entre claves se interpola con una curva (Hermite): la velocidad es continua
-- y no hay parones en cada fotograma clave.
local function sample(anim, t: number, into, weight: number)
	local keys = anim.keys
	local index = #keys - 1
	for i = 1, #keys - 1 do
		if t <= keys[i + 1][1] then
			index = i
			break
		end
	end
	local a, b = keys[index], keys[index + 1]
	local span = math.max(b[1] - a[1], 1e-4)
	local u = math.clamp((t - a[1]) / span, 0, 1)
	local u2, u3 = u * u, u * u * u
	local h00, h10, h01, h11 = 2 * u3 - 3 * u2 + 1, u3 - 2 * u2 + u, -2 * u3 + 3 * u2, u3 - u2
	for name in JOINT_PARTS do
		if a[2][name] or b[2][name] then
			local target = into[name]
			if not target then
				target = { x = 0, y = 0, z = 0, s = 0, h = 0 }
				into[name] = target
			end
			for _, field in FIELDS do
				local v0, v1 = keyValue(keys, index, name, field), keyValue(keys, index + 1, name, field)
				if v0 ~= 0 or v1 ~= 0 then
					local m0, m1 = tangent(keys, index, name, field), tangent(keys, index + 1, name, field)
					target[field] += (h00 * v0 + h10 * span * m0 + h01 * v1 + h11 * span * m1) * weight
				end
			end
		end
	end
end

local FADE_IN = 0.05   -- una animación entra fundiéndose
local FADE_OUT = 0.14  -- y la anterior sale poco a poco (no se corta)
local RELEASE = 0.2    -- soltar una pose mantenida
local SMOOTH = 34      -- suavizado final (más alto = más seco)

local function step(_, dt: number)
	local now = os.clock()
	local blend = 1 - math.exp(-SMOOTH * math.min(dt, 0.1))
	for character, rig in rigs do
		if not character.Parent then
			rigs[character] = nil
			continue
		end
		-- Parón de golpe (Poses.pausa): las animaciones esperan donde están.
		if now < rig.frozen then
			for _, entry in rig.active do
				entry.startedAt += dt
				if entry.fadeAt then
					entry.fadeAt += dt
				end
			end
		end
		-- Mezcla ponderada de todas las animaciones activas.
		local pose = {}
		local shake = 0
		for i = #rig.active, 1, -1 do
			local entry = rig.active[i]
			local anim = entry.anim
			local t: number = now - entry.startedAt
			local weight = math.min(t / FADE_IN, 1)
			if entry.fadeAt then
				weight *= 1 - (now - entry.fadeAt) / entry.fadeTime
			end
			if weight <= 0 or (t >= anim.length and not anim.hold) then
				table.remove(rig.active, i)
				continue
			end
			sample(anim, math.min(t, anim.length), pose, weight)
			shake = math.max(shake, (anim.shake or 0) * weight)
		end

		-- Postura de combate: entra y sale despacio, respira y mira al rival.
		rig.stance += ((rig.stanceGoal or 0) - rig.stance) * (1 - math.exp(-4 * math.min(dt, 0.1)))
		if rig.stance > 0.01 then
			local breath = math.sin(now * 2.3) * rig.stance
			for name, values in STANCE do
				local target = pose[name]
				if not target then
					target = { x = 0, y = 0, z = 0, s = 0, h = 0 }
					pose[name] = target
				end
				for field, value in values do
					target[field] += value * rig.stance
				end
			end
			pose.Waist.x += breath * 1.6
			pose.LeftShoulder.x += breath * 2.5
			pose.Root.h += breath * 0.02
			-- Cabeza (y un poco el torso) hacia el rival.
			local lookAt = rig.lookAt
			local root = character:FindFirstChild("HumanoidRootPart")
			if lookAt and root and root:IsA("BasePart") then
				local localDir = root.CFrame:VectorToObjectSpace(lookAt - root.Position)
				local yaw = math.clamp(math.deg(math.atan2(-localDir.X, -localDir.Z)), -60, 60) * rig.stance
				pose.Neck.y += yaw * 0.6
				pose.Waist.y += yaw * 0.25
			end
		end

		for name, joint in rig.joints do
			local motor = joint.motor
			local current = motor.Transform
			-- Si Roblox ha animado la articulación este paso, esa es la nueva base. Con un poco de margen: las
			-- articulaciones nuevas no devuelven exactamente el número que se les dio.
			if not joint.written or not current:FuzzyEq(joint.written, 1e-4) then
				joint.base = current
			end
			local goal = pose[name]
			local shown = joint.shown
			local moving = false
			for _, field in FIELDS do
				local target = goal and goal[field] or 0
				local delta = target - shown[field]
				-- Una vuelta entera es la misma postura: no la deshagas girando al revés.
				if field ~= "s" and field ~= "h" and math.abs(delta) > 180 then
					shown[field] += 360 * math.round(delta / 360)
					delta = target - shown[field]
				end
				shown[field] += delta * blend
				if math.abs(shown[field]) > 0.01 then
					moving = true
				end
			end
			if moving then
				local jitter = shake > 0 and (math.random() - 0.5) * shake or 0
				local rotation = CFrame.Angles(0, RAD(shown.y), 0) * CFrame.Angles(RAD(shown.x + jitter), 0, RAD(shown.z + jitter))
				local before, after = CFrame.new(0, shown.h, 0) * rotation, CFrame.new(0, shown.s, 0)
				if joint.r0 then
					before = joint.r0:Inverse() * before * joint.r0
				end
				if joint.r1 then
					after = joint.r1:Inverse() * after * joint.r1
				end
				local result = before * joint.base * after
				motor.Transform = result
				joint.written = result
			elseif joint.written then
				motor.Transform = joint.base
				joint.written = nil
			end
		end
	end
end

local function fadeOut(entry, seconds: number)
	if not entry.fadeAt then
		entry.fadeAt = os.clock()
		entry.fadeTime = seconds
	end
end

-- Reproduce una animación de un solo uso sobre un personaje. La anterior no
-- se corta: se funde con la nueva, así los golpes encadenan.
function Poses.play(character: Model?, name: string)
	local anim = ANIMS[name]
	local rig = character and rigOf(character)
	if not anim or not rig then
		return
	end
	for _, entry in rig.active do
		if not entry.anim.hold then
			fadeOut(entry, FADE_OUT)
		end
	end
	table.insert(rig.active, { name = name, anim = anim, startedAt = os.clock() })
end

-- Mantiene (o suelta) una pose: guardia, choque, embestida, carga.
function Poses.hold(character: Model?, name: string, on: boolean)
	local anim = ANIMS[name]
	local rig = character and rigOf(character)
	if not anim or not rig then
		return
	end
	for _, entry in rig.active do
		if entry.name == name and not entry.fadeAt then
			if not on then
				fadeOut(entry, RELEASE)
			end
			return
		end
	end
	if on then
		table.insert(rig.active, { name = name, anim = anim, startedAt = os.clock() })
	end
end

-- Postura de combate: actívala cuando haya pelea cerca. lookAt = punto al que
-- mira (el rival más cercano), o nil.
function Poses.setCombat(character: Model?, on: boolean, lookAt: Vector3?)
	local rig = character and rigOf(character)
	if rig then
		rig.stanceGoal = on and 1 or 0
		rig.lookAt = lookAt
	end
end

-- Mantiene una pose durante un tiempo y la suelta sola.
function Poses.holdFor(character: Model?, name: string, seconds: number)
	Poses.hold(character, name, true)
	task.delay(seconds, Poses.hold, character, name, false)
end

-- Parón de golpe: el cuerpo se clava un instante en lo que estaba haciendo y sigue desde ahí.
function Poses.pausa(character: Model?, seconds: number)
	local rig = character and rigs[character]
	if rig then
		rig.frozen = math.max(rig.frozen, os.clock() + seconds)
	end
end

local links = nil -- conexiones mientras está en marcha

-- Devuelve true si lo ha arrancado esta llamada (false: ya estaba en marcha). Quien lo arranca puede pararlo.
function Poses.start(): boolean
	if links then
		return false
	end
	local list = {}
	links = list
	-- Stepped va después de las animaciones de Roblox y antes de las físicas.
	table.insert(list, RunService.Stepped:Connect(step))
	-- La guardia de cada jugador se ve por su atributo "Blocking".
	local function watch(other: Player)
		table.insert(list, other:GetAttributeChangedSignal("Blocking"):Connect(function()
			Poses.hold(other.Character, "Block", other:GetAttribute("Blocking") == true)
		end))
	end
	table.insert(list, Players.PlayerAdded:Connect(watch))
	for _, other in Players:GetPlayers() do
		watch(other)
	end
	return true
end

-- Para y deja cada articulación como la tenía Roblox.
function Poses.stop()
	if not links then
		return
	end
	for _, link in links do
		link:Disconnect()
	end
	links = nil
	for _, rig in rigs do
		rig.gone:Disconnect()
		for _, joint in rig.joints do
			if joint.written then
				joint.motor.Transform = joint.base
				joint.written = nil
			end
		end
	end
	table.clear(rigs)
end

Poses.ANIMS = ANIMS
return Poses
