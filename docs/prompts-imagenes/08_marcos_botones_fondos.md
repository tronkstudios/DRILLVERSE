# Marcos, botones y fondos (imágenes sueltas, no atlas)

**Prioridad: baja, es acabado.** Hoy las ventanas, botones y tarjetas se dibujan con marcos, esquinas redondeadas y degradados en código (`client/Controllers/Theme.lua`, `UiKit.lua`). Funcionan y se adaptan a cualquier pantalla, así que **no hacen falta para jugar**. Estas imágenes sirven para dar el salto a «juguete»: biseles, brillo de plástico y un poco de textura de piedra.

Van **sueltas** (un PNG cada una) porque se estiran con el corte en nueve partes de Roblox (`ScaleType = Slice` y `SliceCenter`, [guía oficial de 9-slice](https://create.roblox.com/docs/ui/9-slice)): las esquinas quedan fijas y el centro se estira. Para eso las esquinas tienen que estar dentro de los márgenes que indico y el centro tiene que ser liso.

Los colores salen de `Theme.lua`: panel #172333, fila #24344A, hueco #101A28, tinta #0A101A, monedas #FFC428, tuercas y acción principal #FF8A1F, hecho #3CB955, error #E14146, información #34D9FF, desactivado #58687C.

## Normas comunes de esta hoja

- Un PNG por archivo, fondo transparente fuera de la forma.
- **El centro, liso**: sin dibujos ni texto en la zona que se estira, solo el color de relleno. El detalle (biseles, brillo, remaches) va en los bordes.
- **Margen de esquina:** lo que pone cada archivo. Es la distancia desde el borde de la imagen hasta donde termina la esquina; el que monte la imagen pondrá ese número en `SliceCenter`.
- Sin texto, sin iconos dentro: el juego los pone encima.

## Lista

| Archivo | Tamaño | Margen de esquina | Qué es |
|---|---|---|---|
| `panel.png` | 512 × 512 | 72 px | Fondo de ventana |
| `panelHeader.png` | 768 × 160 | 64 px a los lados | Cinta del título de la ventana |
| `rowCard.png` | 512 × 160 | 40 px | Fila de una lista (mejoras, misiones) |
| `well.png` | 256 × 256 | 40 px | Hueco hundido (cifras, huecos de inventario) |
| `buttonGreen.png` | 384 × 160 | 56 px | Botón de comprar o aceptar |
| `buttonOrange.png` | 384 × 160 | 56 px | Botón de acción principal |
| `buttonBlue.png` | 384 × 160 | 56 px | Botón de navegación |
| `buttonRed.png` | 384 × 160 | 56 px | Botón de cerrar o cancelar |
| `buttonGrey.png` | 384 × 160 | 56 px | Botón desactivado |
| `pill.png` | 384 × 112 | 56 px | Píldora de monedas, tuercas y copos |
| `barFrame.png` | 512 × 96 | 48 px | Marco de barra de progreso |
| `barFill.png` | 512 × 96 | 48 px | Relleno de barra, en blanco para teñir |
| `toast.png` | 640 × 160 | 64 px | Fondo de aviso |
| `cardRarity1.png` … `cardRarity6.png` | 256 × 320 | 48 px | Marco de tarjeta por rareza, de común a mítico |
| `tabOff.png` / `tabOn.png` | 256 × 112 | 40 px | Pestaña normal y seleccionada |

## Prompt 1: ventana, filas y huecos

Adjunta las cuatro referencias de `01_estilo_comun.md` y pega esto. Pide los archivos de uno en uno: en esta hoja cada imagen tiene su tamaño.

```
Create ONE stretchable user-interface frame image for a kids' Roblox mining game called DRILLVERSE, matching the glossy cartoon toy style of the attached icon sheets.

Rules for a 9-slice image: the shape fills the whole image. All the decoration (bevel, glossy highlight, rivets, outline) stays inside the border margin given below. The centre area is one flat plain fill color with no details, no texture and no text, because the game stretches it. Fully transparent outside the rounded shape. No text, no icons.

Image: panel.png, 512x512 px, border margin 72 px. A rounded-rectangle window panel, corner radius about 56 px. Fill color dark navy #172333. A thick dark outline #0A101A of about 8 px. Inside the outline, a 10 px beveled rim of chunky stone-like blocks in slightly lighter blue-grey #24344A with a soft white highlight on the top edge and a darker shade on the bottom edge. Four small round golden rivets, one in each corner.
```

Para los demás de este grupo, cambia solo la última parte («Image: …») por una de estas:

```
Image: panelHeader.png, 768x160 px, border margin 64 px on the left and right. A chunky ribbon banner for a window title in warm orange #FF8A1F, with folded ribbon tails on both ends, a glossy white highlight along the top and a thick dark outline #0A101A. The middle is a flat orange area for the title text.
```

```
Image: rowCard.png, 512x160 px, border margin 40 px. A rounded-rectangle list row, corner radius 32 px, fill #24344A, a 6 px dark outline #0A101A and a thin lighter top edge highlight.
```

```
Image: well.png, 256x256 px, border margin 40 px. A rounded square slot that looks pressed IN to the panel: fill #101A28, a darker inner shadow along the top and left inside edges, a thin light edge along the bottom and right inside edges, and a 6 px dark outline #0A101A.
```

## Prompt 2: botones

```
Create ONE stretchable button image for a kids' Roblox mining game called DRILLVERSE, matching the glossy cartoon toy style of the attached icon sheets.

Rules for a 9-slice image: the shape fills the whole image. All the decoration stays inside a 56 px border margin. The centre area is one flat plain fill color with no details and no text, because the game stretches it and writes the label on top. Fully transparent outside the shape. No text, no icons.

Image: 384x160 px. A chunky glossy toy button: a rounded rectangle with corner radius about 48 px, a thick dark outline #0A101A of about 8 px, a lighter glossy band across the top third, and a darker 14 px "thickness" lip along the bottom edge so it looks like a pressable plastic key. Color: <COLOR>.
```

Cambia `<COLOR>` y el nombre del archivo:

- `buttonGreen.png`: «bright green #3CB955»
- `buttonOrange.png`: «warm orange #FF8A1F»
- `buttonBlue.png`: «bright blue #328CFF»
- `buttonRed.png`: «friendly red #E14146»
- `buttonGrey.png`: «flat slate grey #58687C, less glossy, as a disabled button»

## Prompt 3: píldoras, barras, avisos y pestañas

Mismo encabezado que el prompt 1 y una de estas líneas al final:

```
Image: pill.png, 384x112 px, border margin 56 px. A fully rounded capsule-shaped counter, fill #101A28, 6 px dark outline #0A101A, a soft lighter highlight line along the top inside edge.
```

```
Image: barFrame.png, 512x96 px, border margin 48 px. A fully rounded capsule-shaped empty progress bar track, fill #101A28 with a light inner shadow at the top, and a thick 8 px dark outline #0A101A.
```

```
Image: barFill.png, 512x96 px, border margin 48 px. The fill of a progress bar: a fully rounded capsule shape in PURE WHITE so the game can tint it, with a slightly brighter glossy band along the top third drawn as very light grey, no outline.
```

```
Image: toast.png, 640x160 px, border margin 64 px. A rounded notification card, corner radius 40 px, fill #172333, a 6 px dark outline #0A101A and a 12 px wide colored strip on the left edge in PURE WHITE so the game can tint it by notification type.
```

```
Image: tabOff.png, 256x112 px, border margin 40 px. A tab shaped like a rounded rectangle with only the top corners rounded, fill #24344A, 6 px dark outline #0A101A.
```

```
Image: tabOn.png, 256x112 px, border margin 40 px. The same tab, fill warm orange #FF8A1F with a glossy top highlight, 6 px dark outline #0A101A, looking selected.
```

## Prompt 4: marcos de tarjeta por rareza

```
Create ONE stretchable collectible card frame for a kids' Roblox mining game called DRILLVERSE, matching the glossy cartoon toy style of the attached icon sheets.

Rules for a 9-slice image: 256x320 px, border margin 48 px. The decoration stays inside the margin. The centre is one flat fill color #172333 with no details, because the game draws the item on top. Fully transparent outside the card. No text, no icons.

Card: a rounded-rectangle card, corner radius 32 px, with a thick dark outline #0A101A and a 14 px colored frame inside it. Frame style: <RAREZA>.
```

Cambia `<RAREZA>` y el nombre del archivo. Los marcos se van complicando con la rareza, como las piedras de `04_atlas7_robots_rareza.md`:

- `cardRarity1.png`: «plain grey #AAB0BE frame, simple bevel»
- `cardRarity2.png`: «green #5AC86E frame with small cut corners»
- `cardRarity3.png`: «blue #4696FF frame with a small faceted gem in the top centre of the frame»
- `cardRarity4.png`: «purple #AF5FF0 frame with small crystal points at the four corners»
- `cardRarity5.png`: «golden #FFBE28 frame with a small crown on the top centre and sparkles on the corners»
- `cardRarity6.png`: «pink #FF4678 frame with star-shaped crystal corners and a bright double outline glow»

## Fondos de las tiendas (opcionales)

Estos no se estiran: son un dibujo de fondo que va detrás de cada tienda, sin transparencia. Tienen que ser tranquilos y oscuros en el centro para que se lean las tarjetas encima.

```
Create ONE background illustration, 1536x1024 px, landscape, for a shop window in a kids' Roblox mining game called DRILLVERSE. Glossy cartoon toy style with chunky blocky cube shapes and thick dark outlines, matching the attached icon sheets. The centre two thirds must be calm, dark and low-detail (dark navy #172333 tones), with the interesting details only near the edges, because cards are drawn on top. No characters, no text, no logos. Scene: <ESCENA>.
```

- `bgDrillShop.png`: «a cozy drill workshop wall with pegboards, chunky drills and gears hanging on the left and right edges, warm orange lamp light at the top»
- `bgRobotShop.png`: «a friendly robot factory with conveyor belts and parked blue mining robots at the edges, cool blue lights»
- `bgCapsules.png`: «a room with three big toy capsule machines at the edges (green, blue and gold), small sparkles»
- `bgPremium.png`: «a treasure vault with stacks of colorful blocky gems and gold at the edges, purple light»

## Si sale mal

- Si el generador escribe texto dentro del botón o de la cinta, responde: «Remove all text; the centre must be a flat empty color.»
- Si las esquinas salen más grandes que el margen, al estirarse se deforman: pide «make the rounded corners and the bevel smaller so they fit inside the margin».
- Si no sale a la medida exacta, no pasa nada: el que lo monte lo redimensiona y ajusta el margen.
