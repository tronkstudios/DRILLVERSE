# Estilo común para todas las imágenes

Este bloque ya va incluido dentro de cada prompt de las hojas (02 a 08), así que no hace falta pegarlo aparte. Está aquí para que, si un icono sale raro, sepas qué regla ha roto y puedas pedir el arreglo.

## Imágenes de referencia que hay que adjuntar en ChatGPT

Adjunta siempre estas cuatro junto al prompt. Son los atlas que ya están en el juego, y la IA tiene que copiar su estilo:

1. `qa-clasica/assets/icons/pack/Pack/Atlas1.png`
2. `qa-clasica/assets/icons/pack/Pack/Atlas2.png`
3. `qa-clasica/assets/icons/hud3/Atlas3.png`
4. `qa-clasica/assets/icons/generados/Atlas4.png`

Para la hoja de zonas (05) y la de premios (06) adjunta también `qa-clasica/assets/icons/minerales/Minerales1.png`, que tiene el estilo de las rocas y los minerales.

## Las reglas, en castellano

- **Público:** niños desde 5 años. Formas grandes y amables, sin calaveras, sin sangre, sin armas reales y sin caras que den miedo.
- **Estilo:** juguete de plástico brillante con volumen en vista de tres cuartos, colores vivos y saturados, un degradado suave, un brillo blanco arriba a la izquierda y una sombra corta abajo a la derecha.
- **Contorno:** azul marino casi negro (#1B2340), grueso, de unos 8 px en una celda de 256 px, igual en todos los iconos.
- **Luz:** siempre desde arriba a la izquierda. Si en una hoja un icono tiene la luz por otro lado, se nota que no es del mismo pack.
- **Tema:** minería clásica de cubos. Rocas y minerales con caras planas y aristas biseladas (como bloques), taladros, vagonetas, cascos, robots mineros.
- **Fondo:** transparente de verdad (PNG con canal alfa). Nada de cuadros grises dibujados, ni blanco, ni sombra de suelo.
- **Texto:** ninguno. Sin letras, sin números y sin símbolos de moneda reales. El juego escribe los textos aparte.
- **Legibilidad:** se tiene que entender a 32 × 32 px. Una sola silueta clara, poco detalle fino.
- **Colores por función** (los mismos del pack):
  - premios y monedas: amarillo dorado #FFCA38
  - navegación e información: azul #328CFF
  - hecho, disponible, comprar: verde #45CE70
  - energía, poder y mechas: morado #9654ED
  - peligro o error: rojo #EF4758
- **Colores de rareza** (los de `Config/Minerals.lua` y `Config/Miners.lua`): común gris #AAB0BE, poco común verde #5AC86E, raro azul #4696FF, épico morado #AF5FF0, legendario dorado #FFBE28, mítico rosa #FF4678.
- **Prohibido:** logotipos, el símbolo de Robux, personajes o mascotas de otros juegos.

## El mismo bloque en inglés (es el que va dentro de cada prompt)

Los prompts están en inglés porque el generador de imágenes sigue mejor las instrucciones técnicas (tamaños, rejilla, transparencia) en ese idioma. Los iconos que ya funcionaron (`generados/LEEME.md`) se pidieron así.

```
STYLE (must match the attached reference icon sheets exactly): glossy cartoon toy look for a kids' Roblox mining game (players aged 5+). Thick dark navy outline (#1B2340), the same thickness on every icon (about 8 px at 256 px). Saturated, cheerful colors with a soft gradient, a white highlight at the top-left and a short shadow at the bottom-right. Light always comes from the top-left. Three-quarter toy volume. Theme: classic blocky cube mining: rocks and minerals are chunky beveled cubes, plus drills, mine carts, helmets and friendly mining robots. Friendly shapes only: no skulls, no blood, no real weapons, no scary faces. Fully transparent background (real alpha channel, no checkerboard, no white, no ground shadow). Absolutely no text, letters, numbers or currency symbols. Each icon must read clearly at 32x32 pixels: one bold silhouette, few fine details. No logos, no Robux symbol, no characters from other games.
```

## Bloque de rejilla para las hojas 4 × 4

```
LAYOUT: one square image, 1024x1024 px, a 4x4 sprite sheet of 16 equal cells of 256x256 px. Exactly one icon per cell, centered, with at least 12 px of empty space to every cell edge. Nothing may cross into a neighbour cell. Do NOT draw grid lines, cell borders, labels or numbers. Same scale, outline thickness and light direction in all 16 cells. Fill the cells left to right, top to bottom, in the order listed.
```

## Bloque para un icono suelto

Si la hoja sale desordenada (pasa a menudo: la IA mezcla celdas o se salta una), pide los que fallen de uno en uno con esto delante de la descripción del icono:

```
Create ONE single game UI icon, 1024x1024 px, centered with generous margin, using the STYLE below and the attached reference sheets. Icon: <pega aquí la descripción en inglés del icono>
```

## Si el fondo no sale transparente

ChatGPT no siempre entrega un PNG con transparencia real, aunque en la vista previa lo parezca ([ayuda de OpenAI](https://help.openai.com/en/articles/11084440-image-generation-in-chatgpt), [hilo de la comunidad](https://community.openai.com/t/having-trouble-getting-transparent-backgrounds-in-chatgpt-images/1380143)). Por orden:

1. Responde en el mismo chat: «Return the same image as a real RGBA PNG with a fully transparent background. Do not change the drawing.»
2. Si sigue saliendo con cuadros o blanco, pide: «Same image on a flat solid magenta background (#FF00FF), no gradient, no shadow on the background.» El magenta se quita después sin tocar el dibujo, porque ningún icono usa ese color.
3. No retoques tú los bordes: deja el PNG en la carpeta y el que monte los atlas lo limpia.
