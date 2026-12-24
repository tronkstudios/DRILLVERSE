-- Intro de arranque (logos de LDF y Tronkstudios), como la de TheFog.
-- Primero LDF con un fundido lento; luego un taladro cruza la pantalla de izquierda a derecha y va formando
-- el logo de Tronkstudios a su paso. Cuando el taladro sale, suena el afilado y un destello recorre el logo.
-- Se puede saltar con cualquier tecla, clic, toque o el botón «Saltar».
--
-- IMÁGENES: sube los PNG de assets/intro en Studio (Asset Manager > Import) y pega aquí el ID de cada imagen
-- (clic derecho > Copy Asset ID). Mientras un ID sea 0 se dibuja una versión de texto del logo.
-- SONIDOS: con un ID propio en `id` suena solo ese audio. Con 0 suenan las notas de `notes`, hechas con las tomas
-- autorizadas que ya usa el juego (Config/Assets.Takes), o el sonido incorporado de `fallback`, o nada.
local Assets = require(script.Parent.Assets)

local Intro = {}

Intro.Enabled = true
Intro.PlayInStudio = true -- ponlo a false para no ver la intro cada vez que pruebas en Studio

Intro.Images = {
	tronk = 0, -- assets/intro/tronkstudios.png (648 x 112)
	tronkSilhouette = 0, -- assets/intro/tronkstudios_silueta.png (el mismo logo en blanco: brillo y metal caliente)
	ldf = 0, -- assets/intro/ldf.png (294 x 432, ya recortado)
}
Intro.ImageAspect = { tronk = 648 / 112, ldf = 294 / 432 }

Intro.Text = {
	participation = "with the participation of",
	skip = "Saltar",
}

-- Arranque breve mientras se cargan el avatar y la mina. Cualquier acción
-- sigue permitiendo saltar al juego sin ver el resto de la secuencia.
Intro.Times = {
	negroInicial = .02,
	ldfEntrada = .12,
	ldfQuieto = .37,
	ldfSalida = .12,
	entrePantallas = .035,
	taladroEntra = .092,
	taladroTalla = .42,
	taladroSale = .094,
	destello = .22,
	tronkQuieto = .38,
	tronkSalida = .135,
	negroFinal = .02,
	fundidoJuego = .19,
	saltar = .085,
}

-- Tamaños, en altos de pantalla.
Intro.Layout = {
	altoLdf = 0.42,
	anchoTronk = 0.78, -- se limita a 0.86 del ancho en pantallas estrechas
	colaCaliente = 0.75, -- qué parte del logo sigue al rojo detrás de la punta
	altoTaladro = 1.2, -- alto del taladro respecto al alto del logo
}

local LAND = "rbxasset://sounds/action_jump_land.mp3"
local T = Assets.Takes
local CRISTAL, CAMPANA, METAL, DESTELLO = T.CLINK[1], T.DING[1], T.CLANG[1], T.SHIMMER[1]

-- id = ID del audio subido. Mientras sea 0: notes = { toma, velocidad, segundo en que entra, volumen, s antes de
-- fundirse }, o fallback = sonido incorporado de Roblox.
-- LDF (24-12, josemi: fuera el golpe tipo trueno; «corto, amable y cristalino»): tres cristales que suben (do, sol,
-- do) mientras aparece el logo y una campanita al final. Sin graves. NO subir aquí el antiguo intro_ldf.ogg.
-- swoosh.wav y electronicpingshort.wav ya no vienen con Studio (24-12-2026): el filo y el brillo no sonaban.
Intro.Sounds = {
	ldf = { id = 0, volume = 0.5, notes = {
		{ CRISTAL, 1.05, 0.2, 0.26, 0.45 },
		{ CRISTAL, 1.05 * 1.5, 0.38, 0.28, 0.45 },
		{ CRISTAL, 1.05 * 2, 0.56, 0.3, 0.6 },
		{ CAMPANA, 2, 0.56, 0.16, 0.7 },
	} },
	whoosh = { id = 0, volume = 0.6 }, -- intro_whoosh.ogg (entra el taladro)
	bite = { id = 0, volume = 0.65, fallback = LAND, fallbackSpeed = 1.7, fallbackVolume = 0.6 }, -- intro_bite.ogg (la broca muerde el logo)
	drill = { id = 0, volume = 0.45 }, -- intro_drill.ogg (bucle; el tono sube al acercarse y baja al irse)
	grind = { id = 0, volume = 0.4 }, -- intro_grind.ogg (bucle mientras corta el logo)
	sharpen = { id = 0, volume = 0.75, notes = { { METAL, 1.9, 0, 0.16, 0.35 } } }, -- intro_sharpen.ogg
	shine = { id = 0, volume = 0.55, notes = { { CAMPANA, 1.5, 0, 0.2, 0.6 }, { DESTELLO, 1.5, 0, 0.25, 0.7 } } }, -- intro_shine.ogg
}

if game:GetService("RunService"):IsStudio() then
	local clips = require(script.Parent.Parent.AudioTaller)
	Intro.Sounds.ldf = { id=0, fallback=clips[2] or "rbxasset://sounds/volume_slider.ogg", fallbackVolume=if clips[2] then 0.63 else 0.18 }
end

return Intro
