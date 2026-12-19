# Hoja 10 · Formas de celebración para teñir (Atlas10.png)

**Prioridad: media.** No son iconos: son las formas que se ponen detrás o alrededor de un premio para que el momento se note (rayos de sol detrás del tesoro, confeti, destellos, el brillo que cruza un botón). Hoy esos efectos se hacen con marcos y degradados en código.

Van **en blanco puro** con el contorno oscuro solo donde se indica, porque en Roblox una imagen blanca se tiñe del color que quieras con `ImageColor3`. Con una sola hoja hay rayos grises para lo común, dorados para lo legendario y rosas para lo mítico, con el color de rareza de `Config/Minerals.lua`.

Pet Simulator 99 reserva una animación especial para la rareza más alta ([Sportskeeda](https://sportskeeda.com/roblox-news/pet-simulator-99-how-hatch-gargantuan-pet-winter-world)), y Fisch da a su variante brillante sonido y aspecto propios ([Dot Esports](https://dotesports.com/roblox/news/all-secret-fish-in-fisch)). Con estas piezas se puede escalar la fiesta según la rareza sin dibujar una celebración distinta por cada una.

## Qué hay en cada celda

| Celda | Archivo | Para qué |
|---|---|---|
| 0 | `fxSunburst.png` | Rayos de sol detrás del premio (gira despacio) |
| 1 | `fxRayFan.png` | Medio abanico de rayos que sale de abajo de una tarjeta |
| 2 | `fxSparkle4.png` | Destello de 4 puntas |
| 3 | `fxSparkle8.png` | Destello de 8 puntas, para lo más raro |
| 4 | `fxRing.png` | Anillo grueso que se expande al revelar |
| 5 | `fxRingDashed.png` | Anillo de trazos, para la recarga de una habilidad |
| 6 | `fxStarBurst.png` | Estallido de estrella al subir de nivel |
| 7 | `fxImpact.png` | Estrella de golpe al picar (cómic) |
| 8 | `fxConfetti.png` | Grupo de confeti (formas sueltas) |
| 9 | `fxShine.png` | Franja diagonal de brillo que cruza un botón |
| 10 | `fxSpeedLines.png` | Líneas de velocidad |
| 11 | `fxPuff.png` | Nube de polvo de dibujos al romper una roca |
| 12 | `fxTapRipple.png` | Ondas de «toca aquí» |
| 13 | `fxChevron.png` | Chevrón que rebota señalando hacia abajo (sustituye el «▲» de `Spotlight.lua:288`) |
| 14 | `fxBolt.png` | Rayo de energía (habilidades, potencia) |
| 15 | `fxHeartPop.png` | Corazón que sale cuando un robot empieza a acompañarte |

## Prompt para pegar en ChatGPT

Adjunta las cuatro referencias de `01_estilo_comun.md` y pega esto:

```
I need a 4x4 sprite sheet of tintable effect shapes for the user interface of a kids' Roblox mining game called DRILLVERSE. The attached images show the game's icon style.

IMPORTANT COLOR RULE: every shape is PURE WHITE (#FFFFFF) with flat fill, no gradients, no shading, no colored parts, so the game can tint it any color. Shapes are crisp and solid, cartoon style, matching the chunky friendly look of the attached icons. Only the impact star (cell 8) and the puff cloud (cell 12) have a thick dark navy outline (#1B2340); all other shapes have NO outline. Fully transparent background (real alpha channel, no checkerboard, no black, no white background). No text, letters or numbers.

LAYOUT: one square image, 1024x1024 px, a 4x4 sprite sheet of 16 equal cells of 256x256 px. Exactly one shape per cell, centered, with at least 8 px of empty space to every cell edge. Nothing may cross into a neighbour cell. Do NOT draw grid lines, cell borders, labels or numbers. Fill the cells left to right, top to bottom, in the order listed.

1. Sunburst: 12 wide straight rays coming out of an empty centre, evenly spaced, filling the cell as a circle.
2. Ray fan: a half sunburst, 7 rays fanning upwards from the bottom centre of the cell.
3. Four-point sparkle: a classic cartoon twinkle with four long curved points.
4. Eight-point sparkle: a bigger twinkle with four long points and four short diagonal points.
5. Thick ring: a perfect circle outline, very thick and even.
6. Dashed ring: a circle made of 12 thick rounded dashes with small even gaps.
7. Star burst: a fat rounded five-point star with short spikes around it, like a level-up pop.
8. Impact star: a jagged comic "pow" burst with 8 uneven points (this one has the dark outline).
9. Confetti: a loose cluster of about 12 small confetti pieces: rectangles, tiny circles and squiggles, scattered.
10. Shine streak: one wide diagonal band and one thin band next to it, both going from bottom-left to top-right, like light sliding across glass.
11. Speed lines: five horizontal rounded lines of different lengths, aligned to the right.
12. Dust puff: a cartoon cloud of three round puffs with two tiny pebbles (this one has the dark outline).
13. Tap ripple: three concentric thin circles getting lighter outwards, with a small solid dot in the centre.
14. Bouncing chevron: a thick rounded V-shaped chevron pointing down.
15. Energy bolt: a chunky cartoon lightning bolt.
16. Heart pop: one round cartoon heart with two small hearts beside it.
```

## Si sale mal

- Si salen de colores o con sombras, responde: «Make every shape flat pure white, no shading, no color. They will be tinted in the game.»
- Las formas blancas no se ven en la vista previa de ChatGPT sobre fondo claro: compruébalo abriendo el PNG sobre un fondo oscuro.
- Si el anillo de trazos o las ondas salen torcidos, pídelos de uno en uno: son formas muy simples y se pueden rehacer en código si hace falta.
