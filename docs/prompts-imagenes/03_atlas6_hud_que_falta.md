# Hoja 6 · Iconos del HUD que faltan o se comparten (Atlas6.png)

**Prioridad: alta.** Son botones y marcas que hoy salen como un carácter de texto o que usan el dibujo de otra cosa. Lo peor: las misiones y el renacer (Legado) usan los dos la estrella (`Icons.lua:86`, alias `quest = "star"` y `rebirth = "star"`), así que un niño no los distingue.

## Qué hay en cada celda

| Celda | Archivo | Qué sustituye | Dónde está hoy |
|---|---|---|---|
| 0 | `quests.png` | La estrella que hacen servir las misiones | `Icons.lua:86` alias `quest` |
| 1 | `legacy.png` | La estrella que hace servir el Legado (renacer) | `Icons.lua:86` alias `rebirth` |
| 2 | `back.png` | Volver atrás (hoy no hay: los paneles solo se cierran con la X) | Para cuando un panel tenga subpáginas |
| 3 | `next.png` | El «▶» de pasar la frase de la Jefa Bujía | `BujiaDialogue.lua:225` |
| 4 | `plus.png` | El «+» de subir el volumen, y añadir un hueco | `AudioSettings.lua:141` |
| 5 | `mystery.png` | El «?» de la tarjeta antes de revelar un tesoro | `RevealController.lua:86` |
| 6 | `questAvailable.png` | El «!» sobre la cabeza de los NPC con encargo | `server/Services/QuestNpcs.lua:782` |
| 7 | `questReady.png` | Encargo listo para cobrar (mismo cartel, verde) | `QuestNpcs.lua` |
| 8 | `questProgress.png` | Encargo en curso (mismo cartel, azul) | `QuestNpcs.lua` |
| 9 | `streak.png` | La racha de rocas seguidas (hoy solo se oye) | `SoundController.lua:322`, `RockWearController.lua:28` |
| 10 | `friendBoost.png` | +10 % de experiencia con un amigo en el servidor | `Formulas.lua:40` (`FRIEND_XP`) |
| 11 | `weakSpot.png` | Punto débil de la roca | `RockWearController.lua:28` |
| 12 | `discover.png` | El «?» de veta descubierta | `server/Services/VeinService.lua:114` |
| 13 | `maxBadge.png` | El texto «MÁXIMO» de las mejoras al tope | `DrillShop.lua:784` |
| 14 | `newBadge.png` | Marca de «nuevo» en un objeto o una pestaña | Inventario, robots, álbum |
| 15 | `equip.png` | Equipar o ponerse un taladro o un robot | `DrillShop.lua`, `RobotShop.lua` |

Las tres marcas de NPC (6, 7 y 8) son el mismo cartel en tres colores, como en Adopt Me, que pone las necesidades encima de la cabeza de la mascota en lugar de en un panel ([nota de Uplift Games](https://www.playadopt.me/news/pet-needs-revamp)). Así el niño sabe a quién ir sin abrir nada.

## Prompt para pegar en ChatGPT

Adjunta las cuatro referencias de `01_estilo_comun.md` y pega esto:

```
I need a 4x4 sprite sheet of HUD icons for a kids' Roblox mining game called DRILLVERSE. The attached images are the icons the game already has: the new ones must look like the same pack.

STYLE (must match the attached reference icon sheets exactly): glossy cartoon toy look for a kids' Roblox mining game (players aged 5+). Thick dark navy outline (#1B2340), the same thickness on every icon (about 8 px at 256 px). Saturated, cheerful colors with a soft gradient, a white highlight at the top-left and a short shadow at the bottom-right. Light always comes from the top-left. Three-quarter toy volume. Theme: classic blocky cube mining: rocks and minerals are chunky beveled cubes, plus drills, mine carts, helmets and friendly mining robots. Friendly shapes only: no skulls, no blood, no real weapons, no scary faces. Fully transparent background (real alpha channel, no checkerboard, no white, no ground shadow). Absolutely no text, letters, numbers or currency symbols. Each icon must read clearly at 32x32 pixels: one bold silhouette, few fine details. No logos, no Robux symbol, no characters from other games.

LAYOUT: one square image, 1024x1024 px, a 4x4 sprite sheet of 16 equal cells of 256x256 px. Exactly one icon per cell, centered, with at least 12 px of empty space to every cell edge. Nothing may cross into a neighbour cell. Do NOT draw grid lines, cell borders, labels or numbers. Same scale, outline thickness and light direction in all 16 cells. Fill the cells left to right, top to bottom, in the order listed.

1. Quests: a chunky clipboard in warm wood with a white sheet showing three thick check boxes (only shapes, no writing), the top box ticked in green.
2. Legacy / rebirth: a golden mining helmet with a lamp, surrounded by a thick circular arrow loop in purple (#9654ED), meaning "start again stronger".
3. Back: a thick rounded arrow pointing left in glossy blue (#328CFF).
4. Next: a fat rounded triangle "play" shape pointing right in golden yellow (#FFCA38), like a "continue" button.
5. Plus: a bold rounded plus sign in bright green (#45CE70) inside a soft round green badge.
6. Mystery: a chunky beveled stone cube with a big glowing white question mark carved into its front face (the question mark is a symbol, not a letter) and two small sparkles.
7. Quest available marker: a rounded golden yellow sign board on a short post with a huge thick white exclamation mark, to float above a character's head.
8. Quest ready marker: the same sign board shape but bright green (#45CE70) with a thick white check mark.
9. Quest in progress marker: the same sign board shape but blue (#328CFF) with a small white clock face.
10. Streak: a stack of three small blocky rocks with a cheerful orange and yellow cartoon flame on top, meaning "many in a row".
11. Friend boost: two round friendly faces side by side (one blue, one orange, simple smiles) with a small green up arrow between them.
12. Weak spot: a round red and white target bullseye with four small yellow crack lines coming out of it, like a spot to hit on a rock.
13. Discover: a chunky magnifying glass with a gold frame, its lens showing a glowing cyan crystal.
14. Max level: a golden crown sitting on top of a thick upward arrow, very shiny.
15. New badge: a bright pink-red (#FF4678) round starburst badge with a white sparkle in the centre, no letters.
16. Equip: a cartoon hand in a yellow work glove holding a small orange drill, with a small green check sparkle.
```

## Si sale mal

- Las tres marcas de NPC (7, 8 y 9) tienen que ser el mismo cartel en tres colores. Si salen distintas, pídelas juntas: «Make cells 7, 8 and 9 the exact same sign board shape, only the color and the white symbol change.»
- Si el signo de interrogación o la exclamación sale con tipografía rara, pide: «Draw the symbol as a thick rounded shape, not as a font character.»
