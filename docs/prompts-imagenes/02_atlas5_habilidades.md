# Hoja 5 · Habilidades de taladro y de mecha (Atlas5.png)

**Prioridad: alta.** Hoy el botón de habilidad del mecha y el de combate enseñan una palabra en mayúsculas en vez de un dibujo (`SISMO`, `CARGA`, `RAYO`, `GIRO`, `LÁSER`, `GIGA`…). Un niño de 5 años no lee esas palabras, y en un botón de 104 px una palabra larga como `ERUPCIÓN` sale diminuta.

De dónde salen: `shared/Config/Combat.lua:351-358` (habilidades del taladro), `shared/Mecha/MechaConfig.lua:134-141` y `:243` (habilidades del mecha y la fusión). Se pintan como texto en `client/Controllers/MechaController.lua:370` (`abilityIcon` es un `TextLabel`).

## Qué hay en cada celda

| Celda | Archivo | Clave que hoy sale como texto | Habilidad |
|---|---|---|---|
| 0 | `skillSismo.png` | `SISMO` | Golpe Sísmico (taladro) |
| 1 | `skillCarga.png` | `CARGA` | Embestida (taladro) |
| 2 | `skillRayo.png` | `RAYO` | Cadena Eléctrica |
| 3 | `skillGiro.png` | `GIRO` | Torbellino |
| 4 | `skillLaser.png` | `LÁSER` | Rayo Perforador |
| 5 | `skillGiga.png` | `GIGA` | Giga Taladro y Giga Taladro del Fin |
| 6 | `skillEmbestida.png` | `EMBESTIDA` | Embestida de Chatarra (mecha) |
| 7 | `skillPisoton.png` | `PISOTÓN` | Pisotón Sísmico (mecha) |
| 8 | `skillLanza.png` | `LANZA` | Lanza Espiral (mecha) |
| 9 | `skillErupcion.png` | `ERUPCIÓN` | Erupción (mecha) |
| 10 | `skillSalva.png` | `SALVA` | Salva de Cañones (mecha) |
| 11 | `skillHelice.png` | `HÉLICE` | Doble Hélice (mecha) |
| 12 | `skillVortice.png` | `VÓRTICE` | Agujero Negro (mecha) |
| 13 | `skillFusion.png` | `FUSIÓN` | Habilidad de la fusión de mechas |
| 14 | `skillLocked.png` | (nuevo) | Habilidad aún bloqueada |
| 15 | `skillReady.png` | (nuevo) | Destello de «lista otra vez» al acabar la recarga |

Las de taladro van en naranja y amarillo; las de mecha en morado (#9654ED), el color de energía del pack, para que se distingan de un vistazo.

## Prompt para pegar en ChatGPT

Adjunta las cuatro referencias de `01_estilo_comun.md` y pega esto:

```
I need a 4x4 sprite sheet of ability button icons for a kids' Roblox mining game called DRILLVERSE. The attached images are the icons the game already has: the new ones must look like the same pack.

STYLE (must match the attached reference icon sheets exactly): glossy cartoon toy look for a kids' Roblox mining game (players aged 5+). Thick dark navy outline (#1B2340), the same thickness on every icon (about 8 px at 256 px). Saturated, cheerful colors with a soft gradient, a white highlight at the top-left and a short shadow at the bottom-right. Light always comes from the top-left. Three-quarter toy volume. Theme: classic blocky cube mining: rocks and minerals are chunky beveled cubes, plus drills, mine carts, helmets and friendly mining robots. Friendly shapes only: no skulls, no blood, no real weapons, no scary faces. Fully transparent background (real alpha channel, no checkerboard, no white, no ground shadow). Absolutely no text, letters, numbers or currency symbols. Each icon must read clearly at 32x32 pixels: one bold silhouette, few fine details. No logos, no Robux symbol, no characters from other games.

LAYOUT: one square image, 1024x1024 px, a 4x4 sprite sheet of 16 equal cells of 256x256 px. Exactly one icon per cell, centered, with at least 12 px of empty space to every cell edge. Nothing may cross into a neighbour cell. Do NOT draw grid lines, cell borders, labels or numbers. Same scale, outline thickness and light direction in all 16 cells. Fill the cells left to right, top to bottom, in the order listed.

These are special powers, shown inside square ability buttons. Cells 1-6 are hand-drill powers in warm orange and golden yellow. Cells 7-14 are giant robot mech powers in glossy purple (#9654ED) with cyan energy accents.

1. Seismic slam: a chunky orange drill hitting the ground from above, with a round shockwave ring and blocky rock chunks jumping up around it.
2. Charge: a chunky orange drill flying forward to the right with three bold yellow speed streaks behind it.
3. Chain lightning: a zig-zag electric yellow bolt that jumps between three small blocky rocks, linking them.
4. Whirlwind: a drill seen from above spinning inside a round orange swirl of motion lines, like a small tornado.
5. Drilling laser: a drill tip firing a thick straight beam to the right, hot pink and yellow, with a bright round glow at the tip.
6. Giga drill: one enormous golden drill bit pointing up-right, covered in sparkles, clearly bigger and more powerful than the others.
7. Scrap ram: a purple robot shoulder made of bolted metal plates and a few loose nuts, rushing forward with speed lines.
8. Mech stomp: a big purple robot foot stamping down on cracked blocky ground, with a round shockwave.
9. Spiral lance: a long purple drill spear with a cyan spiral of energy wrapped around it, pointing up-right.
10. Eruption: a blocky rock opening at the top and shooting up a fountain of friendly orange magma blobs, cartoon style.
11. Cannon volley: a round cute toy cannon on the arm of a purple robot firing three glowing cyan energy balls in an arc.
12. Double helix: two purple drill bits twisting around each other in a DNA-like spiral with cyan glow.
13. Black hole vortex: a round purple and dark blue swirl with a bright cyan ring, small blocky rocks being pulled into the centre. Not scary, more like a cosmic whirlpool.
14. Fusion: two small mech heads (one purple, one blue) merging into one, with a bright star burst where they join.
15. Locked ability: a grey rounded square ability slot with a chunky gold padlock on it, closed.
16. Ability ready: a bright golden four-point star burst with a round white flash, the "ready again" flash for a button.
```

## Si sale mal

- Si mezcla celdas o repite una, pide de uno en uno con el bloque de icono suelto de `01_estilo_comun.md` y la línea en inglés de la lista.
- Si los mechas salen con aspecto de arma de verdad (cañones realistas, puntas afiladas), añade: «Make it look like a plastic toy, rounded tips, no realistic weapons.»
