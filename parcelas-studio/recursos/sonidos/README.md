# Sonido de DRILLVERSE

## Banco P25

La carpeta [drillverse_2512](drillverse_2512) contiene 437 archivos OGG. Para oírlos en una instalación local de Studio, copia esa carpeta en `content/sounds/` de la versión de Studio que utilices. La ruta final de un efecto es `content/sounds/drillverse_2512/venta.ogg`. El efecto extra `denegado.mp3` va en `content/sounds/drillverse_tanda_2512/`. Conserva los archivos previos si el contenido difiere y reinicia Studio.

El [catálogo](../../src/shared/Config/SonidosArchivos.luau) contiene identificadores públicos a cero. La carpeta local no se distribuye con el lugar. Para reproducir los sonidos propios en Roblox hay que [importar recursos autorizados y conceder permisos](https://create.roblox.com/docs/es-es/audio/assets), configurar sus identificadores y comprobar el resultado desde un cliente ajeno a la instalación local.

## Banco del 24 de diciembre

Los MP3 numerados contienen las 32 pistas de la copia de desarrollo. [AudioTaller](../../src/shared/AudioTaller.luau) las busca al iniciar el cliente de Studio. En servidores normales el juego utiliza las referencias de Roblox configuradas en sus módulos de audio.

## Escucharlas en la copia local de Windows

1. Localiza la carpeta de la versión de Studio que estás utilizando. Con Studio abierto puedes usar **Abrir ubicación del archivo** en el Administrador de tareas sobre RobloxStudioBeta.exe.
2. Junto al ejecutable, entra en `content/sounds/` y crea el directorio `drillverse_arte_2412` si falta.
3. Copia ahí los MP3 numerados del 01 al 32 manteniendo los nombres exactos. Conserva cualquier otro archivo existente. Si ya hay una pista con el mismo nombre, verifica su contenido antes de sustituirla.
4. Reinicia Studio, abre la copia de Parcelas y pulsa Play. El descubrimiento de mineral, la venta y la carga de los ayudantes usan pistas distintas. Una actualización de Studio puede cambiar la carpeta de versión.

Este banco es opcional. Si falta, Studio puede avisar de recursos locales ausentes y utilizar los sonidos de respaldo disponibles. La copia de archivos no registra audio en Roblox ni concede permisos para los servidores públicos.

| Archivo | Escena o efecto |
| --- | --- |
| [01.mp3](01.mp3) | Ritmo de Pradera |
| [02.mp3](02.mp3) | Despertar de cristal |
| [03.mp3](03.mp3) | Robot legendario |
| [04.mp3](04.mp3) | Portal abierto |
| [05.mp3](05.mp3) | Cobre fracturado |
| [06.mp3](06.mp3) | Motor helicoidal |
| [07.mp3](07.mp3) | Cuarzo |
| [08.mp3](08.mp3) | Estallido de gema |
| [09.mp3](09.mp3) | Carga del robot |
| [10.mp3](10.mp3) | Panel |
| [11.mp3](11.mp3) | Hallazgo |
| [12.mp3](12.mp3) | Acelerar |
| [13.mp3](13.mp3) | Estocada |
| [14.mp3](14.mp3) | Impacto |
| [15.mp3](15.mp3) | Parada |
| [16.mp3](16.mp3) | Contra |
| [17.mp3](17.mp3) | Sismo |
| [18.mp3](18.mp3) | Alerta |
| [19.mp3](19.mp3) | La estrella de invierno |
| [20.mp3](20.mp3) | Golpe de pizarra |
| [21.mp3](21.mp3) | Capas de arcilla |
| [22.mp3](22.mp3) | Carbón quebrado |
| [23.mp3](23.mp3) | Timbre de cobre |
| [24.mp3](24.mp3) | Esquirla de cristal |
| [25.mp3](25.mp3) | Pepita de oro |
| [26.mp3](26.mp3) | Grieta a punto de abrir |
| [27.mp3](27.mp3) | Desprendimiento |
| [28.mp3](28.mp3) | Tierra deshecha |
| [29.mp3](29.mp3) | Filón de metal |
| [30.mp3](30.mp3) | Hielo de la gruta |
| [31.mp3](31.mp3) | Carga de cristales |
| [32.mp3](32.mp3) | Venta del ayudante |
