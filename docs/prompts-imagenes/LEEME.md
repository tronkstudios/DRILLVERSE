# Prompts de imágenes para ChatGPT (HUD, menús, avisos, tiendas y premios)

> **19-12: la lista buena es [LISTA_COMPLETA.md](LISTA_COMPLETA.md)** (todas las imágenes que necesita el juego, una a una, con versión de Navidad y carpeta de destino `assets/icons/chatgpt/normal` y `assets/icons/chatgpt/navidad`). Este LEEME y las hojas 02-08 quedan como origen de las descripciones.

19-12-2026. Todo lo que le falta a la interfaz de DRILLVERSE, en prompts listos para pegar en ChatGPT. Cada hoja da 16 imágenes en una sola petición (4 × 4 celdas de 256 px), con el mismo formato que los atlas que ya tiene el juego.

## Cómo usarlo

1. Abre un chat nuevo de ChatGPT para cada hoja (así no mezcla estilos de una a otra).
2. Adjunta las imágenes de referencia que dice `01_estilo_comun.md`: los cuatro atlas actuales.
3. Copia el bloque de código de la hoja entera y pégalo.
4. Descarga el PNG y comprueba la transparencia abriéndolo sobre un fondo oscuro. Si sale con cuadros o fondo blanco, sigue los pasos de «Si el fondo no sale transparente» en `01_estilo_comun.md`.
5. Si alguna celda sale mal, pide solo esa con el bloque de icono suelto de `01_estilo_comun.md`.
6. Guarda cada hoja en `qa-clasica/assets/icons/chatgpt/` con el nombre que pone arriba de cada archivo (por ejemplo `Atlas5.png`), y los sueltos con el nombre de su tabla. Si ChatGPT te los da sueltos en vez de en hoja, también valen: se juntan después.

## Archivos, por orden de prioridad

| Archivo | Qué pide | Prioridad |
|---|---|---|
| [00_auditoria.md](00_auditoria.md) | Qué arte existe, qué falta y dónde se nota en el código | Léelo primero |
| [01_estilo_comun.md](01_estilo_comun.md) | Reglas de estilo, referencias, rejilla y qué hacer si falla la transparencia | Base de todo |
| [02_atlas5_habilidades.md](02_atlas5_habilidades.md) | 14 habilidades de taladro y mecha que hoy son palabras, más bloqueada y lista | Alta |
| [03_atlas6_hud_que_falta.md](03_atlas6_hud_que_falta.md) | Misiones, Legado, marcas de NPC, misterio, racha, amigo, máximo, nuevo… | Alta |
| [04_atlas7_robots_rareza.md](04_atlas7_robots_rareza.md) | 6 oficios de robot, 2 mutaciones, 6 piedras de rareza | Media-alta |
| [05_atlas8_zonas.md](05_atlas8_zonas.md) | Insignias de las 12 zonas y chinchetas de mapa | Media |
| [06_atlas9_premios_coleccion.md](06_atlas9_premios_coleccion.md) | Cápsulas, Navidad, álbum, medallas y premios grandes | Media |
| [07_atlas10_celebracion.md](07_atlas10_celebracion.md) | Rayos, destellos, confeti y brillos en blanco para teñir | Media |
| [08_marcos_botones_fondos.md](08_marcos_botones_fondos.md) | Ventanas, botones, barras y tarjetas estirables, y fondos de tienda | Baja, opcional |
| [INFORME_ideas_juegos_captura.md](INFORME_ideas_juegos_captura.md) | 10 ideas de juegos de atrapar animales aplicadas a DRILLVERSE, con fuentes | Para decidir |

En total son 96 iconos y formas nuevas en seis hojas, más 25 imágenes sueltas opcionales de marcos y fondos.

## Lo que no hay que pedir

Ya existen y no se repiten: el pack base de 32, tuerca y visto bueno, los 16 de `hud3`, los 7 generados, los 4 avisos, los 80 minerales, tesoros y premios, y las 5 casillas del calendario. El detalle está en `00_auditoria.md`.

## Antes de que se vean en el juego

Ningún atlas está subido a Roblox (`Icons.ATLAS` e `Icons.ART` están a 0), así que hoy el juego pinta todos los iconos en cuadraditos de 24 o 32 px. Las imágenes nuevas tampoco se verán en alta resolución hasta que el dueño del juego las suba con su cuenta y se pongan los números en `Icons.lua`. Aquí no se ha subido nada ni se ha tocado el código.
