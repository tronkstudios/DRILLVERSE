# Intro de arranque (LDF + Tronkstudios)

La misma secuencia que el `ArranqueLogos` de TheFog: negro, el logo de LDF con un fundido lento, y luego
Tronkstudios con «with the participation of» encima. El cambio: en vez de formarse en la niebla, el logo de
Tronkstudios lo va tallando un taladro que cruza la pantalla de izquierda a derecha. Detrás de la broca el metal
queda al rojo y se enfría, saltan chispas y virutas y la pantalla tiembla. Cuando el taladro ha salido por la
derecha suena un afilado de metal y un destello recorre el logo, que acaba con una chispa en la esquina.

Se puede saltar en cualquier momento: cualquier tecla, clic, toque, botón del mando o el botón «Saltar».

## Archivos

| Archivo | Qué es |
| --- | --- |
| `src/client/Controllers/IntroController.lua` | La intro (todo el dibujo, el taladro, las chispas y los sonidos) |
| `src/shared/Config/Intro.lua` | IDs de imágenes y sonidos, tiempos y tamaños |
| `assets/intro/*.png` | Los logos para subir: `tronkstudios.png`, `tronkstudios_silueta.png` y `ldf.png` |
| `assets/sounds/intro_*.ogg` | Los 7 sonidos de la intro |
| `tools/make_intro_sounds.py` | Regenera los sonidos (`python tools/make_intro_sounds.py`, necesita numpy y ffmpeg) |

## Cómo se engancha

Lo primero en `src/client/init.client.lua`, antes de arrancar los demás controladores, para que tape la carga:

```lua
local IntroController = require(Controllers:WaitForChild("IntroController"))
IntroController.start()
```

`start()` no bloquea: el juego carga detrás del negro. Si quieres esperar a que acabe, usa
`IntroController.play()` (devuelve `true` si el jugador la saltó) o escucha `IntroController.Finished`.
Para no verla cada vez que pruebas en Studio: `PlayInStudio = false` en `Config/Intro.lua`.

## Subir imágenes y sonidos

Roblox no deja usar archivos sueltos: hay que subirlos y pegar su ID.

1. En Studio: **View > Asset Manager**, botón **Bulk Import**, y elige los 3 PNG de `assets/intro` y los 7 OGG
   de `assets/sounds/intro_*.ogg`.
2. Cuando terminen de revisarse, en el Asset Manager: clic derecho sobre cada uno > **Copy Asset ID**.
3. Pega cada número en `src/shared/Config/Intro.lua` (`Intro.Images` y `Intro.Sounds`).

Mientras un ID sea `0`, la intro funciona igual: los logos salen en una versión de texto y los sonidos que tienen
un equivalente de Roblox usan ese (el taladro y el corte se quedan en silencio hasta que subas los suyos).
