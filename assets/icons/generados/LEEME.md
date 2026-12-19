# Iconos generados (19-12-2026)

Cinco iconos nuevos generados con IA (Higgsfield, modelo nano_banana_3, PNG con fondo transparente real,
1024 px) usando como referencia de estilo los atlas del pack (`pack/Pack/Atlas1.png`, `Atlas2.png` y
`hud3/Atlas3.png`). Además, dos iconos del pack (`Nuevos/comfort.png`, `Nuevos/sound_off.png`) que estaban
dibujados pero no entraban en el juego.

Nada se ha subido a Roblox. `Icons.ATLAS[4]` sigue a 0: hasta que el dueño del juego suba `Atlas4.png`,
cada icono se pinta con su sprite de 24x24 de `Shared/IconSprites` (bloque «iconos_generados»).

## Archivos

| Archivo | Qué es |
|---|---|
| `originales/*_a.png`, `*_b.png`... | Salidas tal cual del generador, 1024 px. Las no elegidas se guardan para comparar. |
| `<nombre>.png` | El elegido, recortado y centrado a 256 px con 12 px de aire (igual que el pack). |
| `Atlas4.png` | 4x4 celdas de 256 px en el orden de abajo. Su ID irá en `Icons.ATLAS[4]`. |
| `revision.png` | Cada icono a 96, 48, 32 y 24 px sobre panel oscuro y sobre blanco, más el sprite de respaldo ampliado. |

Se regenera todo con `py tools/iconos_generados.py`. `py tools/iconos_generados.py --check` solo comprueba.

## Atlas4 (celda, clave de Icons, original elegido)

| Celda | Clave | Alias | Original | Para qué |
|---|---|---|---|---|
| 0 | `talk` | `hablar` | `talk_a.png` | «Habla con la Jefa Bujía», «cobra el encargo»: el verbo de la tarjeta de guía. |
| 1 | `sound` | `sonido`, `sfx` | `sound_d.png` | Sonido encendido, fila «Efectos» de Audio. (`sound_a/b` salieron megáfono y se descartaron.) |
| 2 | `unlock` | `desbloquear` | `unlock_b.png` | Zona o mejora desbloqueada. Forma distinta al candado cerrado (`lock`), no solo color. |
| 3 | `zone` | `zona` | `zone_b.png` | «Abre / ve a la siguiente zona»: entrada de mina con vías y flecha. |
| 4 | `tap` | `tocar` | `tap_b.png` | «Toca aquí» para la guía de niños. |
| 5 | `comfort` | `comodidad` | `Nuevos/comfort.png` | Botón de comodidad (hoy sale como texto «⚙»). |
| 6 | `soundOff` | `sound_off`, `mute` | `Nuevos/sound_off.png` | Sonido apagado (hoy el botón de audio es el texto «♪»). |

## Prompts usados

Todos con la referencia de estilo adjunta, `background: transparent`, `output_format: png`, 1:1, 1k.
Prefijo común: «Single game UI icon in exactly the same style as the reference icon pack: glossy cartoon toy
look, thick dark navy outline, saturated colors, soft gradient, white highlight top-left, short shadow
bottom-right, three-quarter toy volume.» Sufijo común: «One object only, centered with generous margin, fully
transparent background, no text, no letters, no numbers. Must read clearly at 32x32 pixels.»

- **talk:** a chunky rounded speech bubble, warm golden yellow (#FFCA38) with three big white dots inside,
  small tail at bottom-left.
- **sound:** the classic 'volume on' symbol: a small square speaker box on the left with a trapezoid speaker
  cone opening to the right (NOT a megaphone, no handle), in glossy blue (#328CFF), plus two thick curved blue
  sound wave arcs to the right.
- **unlock:** an OPEN padlock, body bright green (#45CE70) with a keyhole, the metal shackle popped open and
  lifted to the right, three small gold sparkles around it meaning unlocked.
- **zone:** a cute mine tunnel entrance: a dark cave opening framed by chunky wooden beams, a few blocky grey
  stones around it, and a big glossy yellow (#FFCA38) arrow pointing into the entrance.
- **tap:** a chunky cartoon hand in a white glove with the index finger pointing down and tapping, with three
  short bright yellow impact lines and a small round ripple circle under the fingertip.

## Respaldos de hud3

Los 16 iconos de `hud3` (close, arrow, route, menu, alert, info, level, luck, speed, boost, follow, storage,
scrap, vault, megavein, portal) no tenían sprite: con Atlas3 sin subir, Icons pintaba otro dibujo del pack
(la X de cerrar salía como candado, «info» como estrella, «alert» como mochila, «portal» como mapa) o, sin
EditableImage, un carácter de texto («≡», «»», «%»). Ahora cada uno tiene su sprite de 24x24 sacado de su
propio PNG.

## Dónde conviene usarlos (no lo he cambiado: son archivos de otros hilos)

| Sitio | Hoy | Cambio propuesto |
|---|---|---|
| `DrillShop.lua` 883-885, botón de comprar taladro | `"Coin"` con mayúscula, salía la estrella | Ya resuelto desde Icons (alias y minúsculas); no hace falta tocar la tienda. |
| `DrillShop.lua` 75, mejora Potencia | `up` (flechas verdes) | `power` (el rayo del HUD), para que la mejora y el chip de potencia sean el mismo dibujo. |
| `QuestController.lua` 263/279, cerrar | texto «✕» | `Icons.new(boton, "close")` |
| `GuideController.lua` 378, flecha de borde | texto «➤» | `arrow`; y el verbo de la tarjeta: `talk`, `mine`, `sell`, `up`, `zone`, `tap`. |
| `PortalController.lua` 109 | texto «🌀» | `portal` |
| `ComfortButton.lua` 45 | texto «⚙» | `comfort` |
| `AudioSettings.lua` 31/103 | texto «♪» | `sound` / `soundOff` según esté silenciado; `music` para la fila Música. |
| `LuckPanel.lua` 46, ventana TESOROS | `gem` (el mismo que la tienda) | `luck` o `chest`, para no confundirla con la tienda. |
| `HudController.lua` 534, mejora Escolta de la mina | `robot` (igual que Huecos) | `follow` |

## Límites

- No probado en Play: Studio lo tenía el hilo de mapa. Probado con `py tests/luau/qa_correr.py iconos`
  (sprite propio de 24x24 para los 23, alias y mayúsculas) y revisado a ojo en `revision.png`.
- `tap` (guante blanco) se lee peor sobre fondo blanco; sobre los paneles oscuros del juego se ve bien.
  `zone` a 24 px se reconoce por la flecha amarilla más que por la mina.
- Para verlos en alta resolución, el dueño del juego tiene que subir `Atlas4.png` (y Atlas1-3) con su cuenta y
  pegar los IDs en `Icons.ATLAS`.
