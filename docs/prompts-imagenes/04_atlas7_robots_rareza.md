# Hoja 7 · Oficios de robot, mutaciones y rarezas (Atlas7.png)

**Prioridad: media-alta.** Todos los robots salen con el mismo icono `robot`, sea cual sea su oficio. En los juegos de mascotas el niño reconoce de un vistazo lo que hace cada una y lo rara que es (en Catch and Tame cada rareza pide un lazo distinto y se ve en la ficha, [guía de Earnaldo](https://earnaldo.com/blog/catch-and-tame-beginner-guide)). Aquí se hace con un dibujo por oficio y una piedra de color por rareza.

De dónde salen: `shared/Config/Miners.lua:28-51` (rarezas, mutaciones y oficios). Las estrellas de rareza de las cápsulas hoy son el carácter «★» en `client/Controllers/GachaController.lua:204`.

## Qué hay en cada celda

| Celda | Archivo | Qué es |
|---|---|---|
| 0 | `rolePicador.png` | Oficio Picador: pica más que nadie |
| 1 | `roleAcarreador.png` | Oficio Acarreador: más valor en tu mina |
| 2 | `roleBuscador.png` | Oficio Buscador: más suerte si te acompaña |
| 3 | `roleMecanico.png` | Oficio Mecánico: mejora tu taladro |
| 4 | `roleEspecialista.png` | Oficio Especialista: triple daño en la mecánica de su zona |
| 5 | `roleGuardian.png` | Oficio Guardián: doble daño en combate |
| 6 | `mutationGold.png` | Mutación Dorado (×2) |
| 7 | `mutationRainbow.png` | Mutación Arcoíris (×5) |
| 8 | `rarity1.png` | Piedra de rareza Común |
| 9 | `rarity2.png` | Poco común |
| 10 | `rarity3.png` | Raro |
| 11 | `rarity4.png` | Épico |
| 12 | `rarity5.png` | Legendario |
| 13 | `rarity6.png` | Mítico |
| 14 | `robotLevelUp.png` | Subir de nivel un robot con tuercas |
| 15 | `robotSlotEmpty.png` | Hueco de robot vacío |

Las piedras de rareza cambian de **forma** además de color (de un cubo sencillo a un cristal con estrella), para que también las distinga un niño daltónico.

## Prompt para pegar en ChatGPT

Adjunta las cuatro referencias de `01_estilo_comun.md` y pega esto:

```
I need a 4x4 sprite sheet of icons about mining robots and rarity for a kids' Roblox mining game called DRILLVERSE. The attached images are the icons the game already has: the new ones must look like the same pack.

STYLE (must match the attached reference icon sheets exactly): glossy cartoon toy look for a kids' Roblox mining game (players aged 5+). Thick dark navy outline (#1B2340), the same thickness on every icon (about 8 px at 256 px). Saturated, cheerful colors with a soft gradient, a white highlight at the top-left and a short shadow at the bottom-right. Light always comes from the top-left. Three-quarter toy volume. Theme: classic blocky cube mining: rocks and minerals are chunky beveled cubes, plus drills, mine carts, helmets and friendly mining robots. Friendly shapes only: no skulls, no blood, no real weapons, no scary faces. Fully transparent background (real alpha channel, no checkerboard, no white, no ground shadow). Absolutely no text, letters, numbers or currency symbols. Each icon must read clearly at 32x32 pixels: one bold silhouette, few fine details. No logos, no Robux symbol, no characters from other games.

LAYOUT: one square image, 1024x1024 px, a 4x4 sprite sheet of 16 equal cells of 256x256 px. Exactly one icon per cell, centered, with at least 12 px of empty space to every cell edge. Nothing may cross into a neighbour cell. Do NOT draw grid lines, cell borders, labels or numbers. Same scale, outline thickness and light direction in all 16 cells. Fill the cells left to right, top to bottom, in the order listed.

Cells 1-6 are job badges for small friendly mining robots. Use the same round-headed blue robot (#328CFF, one big friendly eye screen) in all six, and change only the tool it holds.
1. Digger job: the robot holding a big chunky pickaxe up high.
2. Carrier job: the robot pushing a small mine cart full of colorful blocky gems.
3. Seeker job: the robot with a small antenna on its head and a glowing green four-leaf clover floating beside it.
4. Mechanic job: the robot holding a big wrench, with a golden gear behind it.
5. Specialist job: the robot with a red and white target badge on its chest and a small drill on one arm.
6. Guardian job: the robot holding a big round toy shield in front of it, the shield gold with a blue star.
7. Gold mutation: a small golden robot head that shines like polished gold, with two white sparkles.
8. Rainbow mutation: the same small robot head with smooth rainbow stripes and sparkles.
Cells 9-14 are rarity gems that grow in shape and shine step by step. Same size, same angle.
9. Common: a plain small grey cube (#AAB0BE) with a simple bevel.
10. Uncommon: a green cube (#5AC86E) with cut corners, a little shinier.
11. Rare: a blue (#4696FF) faceted gem, like a cut diamond seen in three-quarter view.
12. Epic: a purple (#AF5FF0) tall crystal with two smaller crystals at its sides and one sparkle.
13. Legendary: a golden (#FFBE28) crystal cluster with a small crown shape on top and sparkles.
14. Mythic: a pink (#FF4678) star-shaped crystal with a bright glowing ring around it and many sparkles.
15. Robot level up: the same blue robot head with a thick green up arrow and two small grey steel hex nuts.
16. Empty robot slot: a rounded square slot drawn with a thick dashed light-blue outline and a soft robot head silhouette in the centre, very faint, meaning "empty".
```

## Si sale mal

- Si los seis robots salen distintos entre sí, pide: «Use exactly the same robot body in cells 1 to 6; only the held object changes.»
- Si las piedras de rareza salen todas con la misma forma, insiste en que cada una tiene que ser más compleja que la anterior.
