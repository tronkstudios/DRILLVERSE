-- Intro de arranque (logos de LDF y Tronkstudios), como la de TheFog.
-- Primero LDF con un fundido lento; luego un taladro cruza la pantalla de izquierda a derecha y va formando
-- el logo de Tronkstudios a su paso. Cuando el taladro sale, suena el afilado y un destello recorre el logo.
-- Se puede saltar con cualquier tecla, clic, toque o el botón «Saltar».
--
-- IMÁGENES: sube los PNG de assets/intro en Studio (Asset Manager > Import) y pega aquí el ID de cada imagen
-- (clic derecho > Copy Asset ID). Mientras un ID sea 0 se dibuja una versión de texto del logo.
-- SONIDOS: sube los 7 OGG de assets/sounds/intro_*.ogg igual y pega los IDs. Con 0 suena un sonido de Roblox
-- parecido (o nada, si no hay uno que encaje).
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

-- Tiempos en segundos (los mismos nombres y valores que escritorio.arranque en el menu.json de TheFog).
Intro.Times = {
	negroInicial = 1.0,
	ldfEntrada = 1.1,
	ldfQuieto = 1.5,
	ldfSalida = 1.1,
	entrePantallas = 0.7,
	taladroEntra = 0.35, -- de fuera de la pantalla hasta tocar el logo (rápido)
	taladroTalla = 1.7, -- cruzando el logo mientras lo forma (más lento, como si mordiera el metal)
	taladroSale = 0.5, -- del final del logo hasta salir entero por la derecha (acelera)
	destello = 0.85, -- lo que tarda el brillo en recorrer el logo
	tronkQuieto = 1.4, -- logo limpio después del destello
	tronkSalida = 0.8,
	negroFinal = 0.4,
	fundidoJuego = 0.7, -- el negro se abre y aparece el juego
	saltar = 0.35, -- fundido rápido al saltar
}

-- Tamaños, en altos de pantalla.
Intro.Layout = {
	altoLdf = 0.42,
	anchoTronk = 0.78, -- se limita a 0.86 del ancho en pantallas estrechas
	colaCaliente = 0.75, -- qué parte del logo sigue al rojo detrás de la punta
	altoTaladro = 1.2, -- alto del taladro respecto al alto del logo
}

local SWOOSH = "rbxasset://sounds/swoosh.wav"
local PING = "rbxasset://sounds/electronicpingshort.wav"
local BOOM = "rbxasset://sounds/impact_explosion_03.mp3"
local LAND = "rbxasset://sounds/action_jump_land.mp3"

-- id = ID del audio subido. fallback = sonido incorporado mientras id sea 0.
Intro.Sounds = {
	ldf = { id = 0, volume = 0.6, fallback = BOOM, fallbackSpeed = 0.45, fallbackVolume = 0.25 }, -- intro_ldf.ogg
	whoosh = { id = 0, volume = 0.6, fallback = SWOOSH, fallbackSpeed = 0.8, fallbackVolume = 0.5 }, -- intro_whoosh.ogg (entra el taladro)
	bite = { id = 0, volume = 0.65, fallback = LAND, fallbackSpeed = 1.7, fallbackVolume = 0.6 }, -- intro_bite.ogg (la broca muerde el logo)
	drill = { id = 0, volume = 0.45 }, -- intro_drill.ogg (bucle; el tono sube al acercarse y baja al irse)
	grind = { id = 0, volume = 0.4 }, -- intro_grind.ogg (bucle mientras corta el logo)
	sharpen = { id = 0, volume = 0.75, fallback = SWOOSH, fallbackSpeed = 1.6, fallbackVolume = 0.6 }, -- intro_sharpen.ogg
	shine = { id = 0, volume = 0.55, fallback = PING, fallbackSpeed = 1.5, fallbackVolume = 0.35 }, -- intro_shine.ogg
}

return Intro
