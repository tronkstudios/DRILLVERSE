# Hoja 8 · Insignias de las 12 zonas y chinchetas del mapa (Atlas8.png)

**Prioridad: media.** Las zonas no tienen dibujo propio ni en `Icons.lua` ni en `MineralSprites.lua`: lo más cercano son los iconos genéricos `zone` (una entrada de mina) y `map`. Pet Simulator 99 identifica cada mundo y cada zona por su tema ([lista de huevos por mundo, Propel](https://www.propelrc.com/all-eggs-in-pet-simulator-99/)), y eso ayuda a que el niño recuerde «la del volcán» sin leer el nombre.

De dónde salen: `shared/Config/Fields.lua:25-170` (nombre, región y tema de cada zona).

## Qué hay en cada celda

| Celda | Archivo | Zona | Tema en `Fields.lua` |
|---|---|---|---|
| 0 | `zone01.png` | Pradera Pedrusca | `meadow` |
| 1 | `zone02.png` | Bosque de Setas | `mushroom` |
| 2 | `zone03.png` | Playa de Coral | `coral` |
| 3 | `zone04.png` | Cantera Vieja | `quarry` |
| 4 | `zone05.png` | Cueva de Cristal | `crystal` |
| 5 | `zone06.png` | Mina Abandonada | `mine` |
| 6 | `zone07.png` | Gruta Helada | `ice` |
| 7 | `zone08.png` | Volcán Burbujeante | `volcano` |
| 8 | `zone09.png` | Desierto de Ruinas | `ruins` |
| 9 | `zone10.png` | Islas Flotantes | `islands` |
| 10 | `zone11.png` | Chatarrería de Robots | `scrapyard` |
| 11 | `zone12.png` | Cumbre de la Tormenta | `storm` |
| 12 | `zoneLocked.png` | Insignia de zona aún cerrada | |
| 13 | `pinYou.png` | Chincheta «estás aquí» | |
| 14 | `pinGoal.png` | Chincheta del objetivo | |
| 15 | `zoneNew.png` | Zona recién abierta (para el aviso) | |

Las 12 insignias comparten la misma forma (un escudo redondeado con un marco de piedra en cubos) y solo cambia el paisaje de dentro. Por eso se reconocen como «zona» y a la vez se distinguen entre sí. Las de la región 1 llevan el marco gris piedra, las de la región 2 un marco azul oscuro de cueva y las de la región 3 un marco dorado.

## Prompt para pegar en ChatGPT

Adjunta las cuatro referencias de `01_estilo_comun.md` y también `assets/icons/minerales/Minerales1.png`, y pega esto:

```
I need a 4x4 sprite sheet of world zone badges for a kids' Roblox mining game called DRILLVERSE. The attached images are the icons the game already has: the new ones must look like the same pack.

STYLE (must match the attached reference icon sheets exactly): glossy cartoon toy look for a kids' Roblox mining game (players aged 5+). Thick dark navy outline (#1B2340), the same thickness on every icon (about 8 px at 256 px). Saturated, cheerful colors with a soft gradient, a white highlight at the top-left and a short shadow at the bottom-right. Light always comes from the top-left. Three-quarter toy volume. Theme: classic blocky cube mining: rocks and minerals are chunky beveled cubes, plus drills, mine carts, helmets and friendly mining robots. Friendly shapes only: no skulls, no blood, no real weapons, no scary faces. Fully transparent background (real alpha channel, no checkerboard, no white, no ground shadow). Absolutely no text, letters, numbers or currency symbols. Each icon must read clearly at 32x32 pixels: one bold silhouette, few fine details. No logos, no Robux symbol, no characters from other games.

LAYOUT: one square image, 1024x1024 px, a 4x4 sprite sheet of 16 equal cells of 256x256 px. Exactly one icon per cell, centered, with at least 12 px of empty space to every cell edge. Nothing may cross into a neighbour cell. Do NOT draw grid lines, cell borders, labels or numbers. Same scale, outline thickness and light direction in all 16 cells. Fill the cells left to right, top to bottom, in the order listed.

Cells 1-12 are zone badges. All twelve use the SAME badge shape: a rounded shield framed by chunky beveled stone cubes. Inside each shield there is a tiny cute landscape made of blocky cube shapes, with one big clear landmark. Frame color: cells 1-4 light grey stone, cells 5-8 dark blue cave stone, cells 9-12 gold.
1. Pebble meadow: green grass hill with round blocky grey pebbles and a small yellow flower.
2. Mushroom forest: two big red and white spotted mushrooms and a purple glowing small one.
3. Coral beach: turquoise water, sand, and a pink coral branch with a seashell.
4. Old quarry: stepped orange-brown rock terraces with a small wooden crane.
5. Crystal cave: a dark cave with big glowing cyan and purple crystals.
6. Abandoned mine: a wooden mine entrance with rails and a small mine cart.
7. Frozen grotto: icy blue blocks, icicles and a snowflake sparkle.
8. Bubbling volcano: a cute blocky volcano with friendly orange lava bubbles on top.
9. Desert ruins: sand dunes and a broken sandstone pillar with a small pyramid behind.
10. Floating islands: two small grassy cube islands floating in the sky with a little cloud and a waterfall.
11. Robot scrapyard: a pile of grey metal plates, gears and a friendly broken robot head.
12. Storm summit: a snowy blocky mountain peak with a dark cloud and a yellow lightning bolt.
13. Locked zone: the same badge shape, all grey and desaturated, with a big gold padlock in the centre.
14. You are here pin: a round blue (#328CFF) map pin with a small white mining helmet inside.
15. Goal pin: a round golden yellow (#FFCA38) map pin with a white star inside.
16. New zone: the same badge shape, empty landscape replaced by a bright golden starburst and sparkles, meaning "a new zone just opened".
```

## Si sale mal

- Si cada insignia sale con una forma distinta, pide: «All 12 badges must share the identical outer shield shape and stone frame; only the landscape inside changes.»
- A 32 px el paisaje se pierde: lo que tiene que leerse es el objeto principal (la seta, el volcán, el rayo). Si sale demasiado detallado, pide «simpler landscape, one big landmark, fewer small objects».
