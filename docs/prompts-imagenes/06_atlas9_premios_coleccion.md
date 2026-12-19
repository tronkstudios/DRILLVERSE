# Hoja 9 · Cápsulas, Navidad, álbum y premios grandes (Atlas9.png)

**Prioridad: media.** Junta lo que falta en tres sitios:

- **Cápsulas:** hay tres (`shared/Config/Gacha.lua:28-30`: Superficie, Subsuelo y Alturas) y un solo icono `capsule` para todas.
- **Navidad:** los premios de copos de nieve se enseñan con emojis (`navidad/Config_Navidad.lua:24-27`: 🎅 🔩 🎁 ❄). La tuerca y el regalo ya existen en el pack; el gorro y la estela de copos no.
- **Álbum:** el servidor guarda qué minerales raros has encontrado (`data.album`, `server/Services/GameService.lua:322`), pero en el cliente no he encontrado ningún panel que lo enseñe. En Fisch el bestiario y su premio al completarlo son uno de los motivos para seguir pescando ([wiki de Roblox](https://roblox.fandom.com/wiki/Fisching/Fisch)). Para montarlo hacen falta la silueta de «aún no lo tienes» y las medallas.

El icono `album` ya existe en `Minerales5.png` (celda 15); el calendario de Premios ya tiene sus cinco casillas en `assets/icons/Nuevos/advent*.png`, así que no se repiten aquí.

## Qué hay en cada celda

| Celda | Archivo | Qué es |
|---|---|---|
| 0 | `capsuleSurface.png` | Cápsula Superficie (zonas 1-4) |
| 1 | `capsuleUnder.png` | Cápsula Subsuelo (zonas 5-8) |
| 2 | `capsuleHigh.png` | Cápsula Alturas (zonas 9-12) |
| 3 | `capsuleOpen.png` | Cápsula abriéndose, para el momento de la revelación |
| 4 | `santaHat.png` | Premio «Gorro de Navidad» (hoy 🎅) |
| 5 | `snowTrail.png` | Premio «Estela de copos» (hoy ❄) |
| 6 | `mineralUnknown.png` | Silueta de mineral que aún no tienes (álbum) |
| 7 | `treasureUnknown.png` | Silueta de tesoro que aún no tienes (álbum) |
| 8 | `medalBronze.png` | Medalla de región al 1/3 del álbum |
| 9 | `medalSilver.png` | Medalla al 2/3 |
| 10 | `medalGold.png` | Medalla al álbum completo |
| 11 | `chestOpen.png` | Cofre abierto con luz (revelar un tesoro) |
| 12 | `coinPile.png` | Montón de monedas (premio grande) |
| 13 | `nutPile.png` | Montón de tuercas (premio grande) |
| 14 | `ticketStack.png` | Varios vales de cápsula |
| 15 | `podium.png` | Clasificación (`server/Services/LeaderboardService.lua`) |

Los montones (12, 13 y 14) sirven para que el premio grande se vea más grande que el pequeño sin tener que leer el número, como hacen los simuladores de mascotas con sus premios por cantidades.

## Prompt para pegar en ChatGPT

Adjunta las cuatro referencias de `01_estilo_comun.md` y también `assets/icons/minerales/Minerales5.png`, y pega esto:

```
I need a 4x4 sprite sheet of reward and collection icons for a kids' Roblox mining game called DRILLVERSE. The attached images are the icons the game already has: the new ones must look like the same pack.

STYLE (must match the attached reference icon sheets exactly): glossy cartoon toy look for a kids' Roblox mining game (players aged 5+). Thick dark navy outline (#1B2340), the same thickness on every icon (about 8 px at 256 px). Saturated, cheerful colors with a soft gradient, a white highlight at the top-left and a short shadow at the bottom-right. Light always comes from the top-left. Three-quarter toy volume. Theme: classic blocky cube mining: rocks and minerals are chunky beveled cubes, plus drills, mine carts, helmets and friendly mining robots. Friendly shapes only: no skulls, no blood, no real weapons, no scary faces. Fully transparent background (real alpha channel, no checkerboard, no white, no ground shadow). Absolutely no text, letters, numbers or currency symbols. Each icon must read clearly at 32x32 pixels: one bold silhouette, few fine details. No logos, no Robux symbol, no characters from other games.

LAYOUT: one square image, 1024x1024 px, a 4x4 sprite sheet of 16 equal cells of 256x256 px. Exactly one icon per cell, centered, with at least 12 px of empty space to every cell edge. Nothing may cross into a neighbour cell. Do NOT draw grid lines, cell borders, labels or numbers. Same scale, outline thickness and light direction in all 16 cells. Fill the cells left to right, top to bottom, in the order listed.

Cells 1-3 are the SAME round toy capsule (like a gashapon ball: clear top half, colored bottom half, a band in the middle). Only the color and the small thing visible inside change.
1. Surface capsule: green bottom half, a tiny grey pebble and a green leaf visible inside.
2. Underground capsule: deep blue bottom half, a tiny glowing cyan crystal visible inside.
3. Heights capsule: golden bottom half, a tiny white cloud and a yellow lightning bolt visible inside.
4. Opening capsule: the same capsule with the top half popping off upwards and bright golden light rays and sparkles coming out.
5. Santa hat: a fluffy red Christmas hat with a white pompom and white fur trim, slightly bent, cute.
6. Snow trail: a curved sweeping trail of white and light-blue snowflakes and sparkles, like a magic trail behind a runner.
7. Unknown mineral: a chunky beveled mineral cube drawn as a flat dark navy silhouette with a soft lighter edge and a small white question mark shape in the centre.
8. Unknown treasure: a treasure chest drawn as the same kind of flat dark silhouette with a small white question mark shape.
9. Bronze medal: a round bronze medal with a beveled cube gem in the centre and a short blue ribbon.
10. Silver medal: the same medal in silver with a red ribbon.
11. Gold medal: the same medal in shiny gold with a purple ribbon and two sparkles.
12. Open treasure chest: a wooden chest with gold trim, lid open, bright golden light and sparkles coming out, a few colorful blocky gems peeking.
13. Coin pile: a big pile of shiny gold coins (no symbols on the coins), a few coins on top standing up.
14. Nut pile: a pile of chunky grey-blue steel hex nuts, shiny, with one golden nut on top.
15. Ticket stack: three colorful paper tickets fanned out (pink, yellow, blue), each with a small star punched hole, no writing.
16. Podium: a three-step winner's podium in gold, silver and bronze colors with a small star above the tallest step, no numbers.
```

## Si sale mal

- Las tres cápsulas tienen que ser idénticas salvo el color. Si no, pide: «Cells 1, 2 and 3 must be the exact same capsule shape; only the bottom color and the small object inside change.»
- Si las siluetas del álbum salen con detalle de color, pide: «Flat single-color dark silhouette, only the outline shape is visible.»
