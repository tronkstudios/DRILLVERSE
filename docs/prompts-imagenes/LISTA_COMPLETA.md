# Lista completa de imágenes de DRILLVERSE

19-12-2026. Generado con `py tools/lista_iconos.py` (no lo edites a mano: si cambia algo, se vuelve a generar).

**En total: 347 imágenes nuevas y 157 versiones de Navidad.** Las 146 que ya existen se listan al final para que sepas que no hay que repetirlas.

## Cómo hacerlo

1. **Formato de cada imagen:** PNG cuadrado de 1024 × 1024 px (salvo los marcos de la sección B7, que tienen su tamaño), **fondo transparente de verdad**, un solo dibujo centrado con aire alrededor y **sin texto ni números**.
2. **Dónde dejarlas:** las normales en `qa-clasica/assets/icons/chatgpt/normal/` y las de Navidad en `qa-clasica/assets/icons/chatgpt/navidad/`, **con el mismo nombre de archivo exacto** de la tabla (respeta mayúsculas). Sin subcarpetas.
3. **Chat nuevo por sección.** Pega primero el BLOQUE DE ESTILO de abajo y adjunta las referencias. Después pide las imágenes de una en una pegando su prompt. Una por mensaje sale mucho mejor que una hoja de 16.
4. **Navidad:** en un chat nuevo pega el BLOQUE DE NAVIDAD, adjunta el PNG normal del icono (la columna «Adjunta» dice cuál) y pega su prompt. Si el normal aún no existe, hazlo primero.
5. **Si el fondo no sale transparente:** pide «Return the same image as a real RGBA PNG with a fully transparent background. Do not change the drawing.» Si sigue mal, pídelo sobre magenta plano (#FF00FF) y yo lo quito.
6. **Avísame cuando dejes un lote.** No hace falta acabar todo.

## Qué hago yo con ellas

- Ejecuto `py tools/iconos_entrantes.py`: comprueba nombre, tamaño, transparencia y márgenes (avisa si el dibujo toca un borde), quita el magenta si lo hay, recorta y centra cada dibujo con 12 px de aire a 256 px (`assets/icons/chatgpt/listos/`) y monta atlas de 4 × 4 (`AtlasExtra<n>.png`, `AtlasNavidad<n>.png`).
- El mismo script escribe las copias que el juego pinta sin subir nada: `IconExtra` (64 px, nítidas) y, para los iconos nuevos, `IconSprites` (24 px, por si el juego no permite EditableImage). Las de Navidad van a un juego aparte que `Icons` usa solo mientras `NavidadActiva` esté encendido (fechas en `navidad/Config_Navidad`). En enero vuelven las normales sin tocar nada.
- Conecto cada clave donde toca (la columna «Uso») y paso las pruebas `qa_iconos`.
- **No subo nada a Roblox.** Para verlas a 256 px en el juego, el dueño del juego sube los atlas con su cuenta y pega los números en `Icons.ATLAS_EXTRA` y `Icons.ATLAS_NAVIDAD`, en orden. Hasta entonces se ven las copias de 64 px.

## Referencias que hay que adjuntar

- Siempre: `qa-clasica/assets/icons/pack/Pack/Atlas1.png`, `Atlas2.png`, `qa-clasica/assets/icons/hud3/Atlas3.png` y `qa-clasica/assets/icons/generados/Atlas4.png`.
- Minerales prismáticos: además `qa-clasica/assets/icons/minerales/Minerales1.png` (estilo de los minerales).
- Avisos: además `qa-clasica/assets/icons/notices/Notificaciones.png`.
- Retrato de Bujía: una captura de Bujía en el juego.

## BLOQUE DE ESTILO (pegar una vez al empezar cada chat)

```
I will ask you for game UI icons one by one. Every icon must follow this STYLE and match the attached reference icon sheets exactly.
STYLE: glossy cartoon toy look for a kids' Roblox mining game (players aged 5+). Thick dark navy outline (#1B2340), the same thickness on every icon (about 8 px at 256 px). Saturated, cheerful colours with a soft gradient, a white highlight at the top-left and a short shadow at the bottom-right. Light always from the top-left. Three-quarter toy volume. Theme: classic blocky cube mining (chunky beveled cubes, drills, mine carts, helmets, friendly robots). Friendly shapes only: no skulls, no blood, no real weapons, no scary faces. No logos, no Robux symbol, no characters from other games.
FORMAT: one square 1024x1024 PNG per icon, ONE single object centred with generous empty margin, fully transparent background (real alpha channel: no checkerboard, no white, no ground shadow). Absolutely no text, letters or numbers. It must read clearly at 32x32 pixels: one bold silhouette, few fine details.
Reply to each request with only the image.
```

## BLOQUE DE NAVIDAD (pegar una vez al empezar el chat de Navidad)

```
I will attach existing game icons one by one and ask for their Christmas version. Rules for every one: keep EXACTLY the same object, silhouette, pose, colours, outline thickness, size and position as the attached icon; only add the small decoration I name. The decoration must be at most a fifth of the icon, must not cover the symbol in the middle, and must use the same glossy toy style, thick navy outline (#1B2340) and top-left light. Square 1024x1024 PNG, fully transparent background, no text. Reply with only the image.
```

Adornos (el prompt de cada icono dice cuál): **nieve** = a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it; **gorro** = a small red Santa hat with a white pom-pom tilted on the top-left corner; **acebo** = a small sprig of green holly with two red berries tucked at the bottom-right, plus a thin snow cap on top; **lazo** = a small glossy red ribbon bow tied at the top, plus a few tiny snowflakes; **baston** = a thin candy-cane red and white stripe band wrapped around it, plus a thin snow cap on top; **luces** = a short string of tiny round Christmas lights (red, green, gold) draped across the top.

## A. Interfaz que ya existe: solo falta la versión de Navidad

La versión normal ya está en el juego. Pide solo la de Navidad: adjunta el archivo de «Adjunta» y pega el prompt.

| Archivo de Navidad | Qué es | Adjunta | Prompt (pegar tras el bloque de Navidad) |
|---|---|---|---|
| `navidad/coin.png` | Moneda: el dinero del juego (HUD, precios, venta) | `qa-clasica/assets/icons/pack/Pack/PNG/coin.png` | Christmas version of the attached icon; add a small red Santa hat with a white pom-pom tilted on the top-left corner. |
| `navidad/bag.png` | Mochila roja (HUD, inventario) | `qa-clasica/assets/icons/pack/Pack/PNG/bag.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/power.png` | Rayo: potencia del taladro | `qa-clasica/assets/icons/pack/Pack/PNG/power.png` | Christmas version of the attached icon; add a short string of tiny round Christmas lights (red, green, gold) draped across the top. |
| — | Copo de nieve (ya es navideño) (snow.png) | — | ya lleva nieve: no hace falta versión de Navidad |
| `navidad/drill.png` | Taladro naranja: botón TALADROS y tienda | `qa-clasica/assets/icons/pack/Pack/PNG/drill.png` | Christmas version of the attached icon; add a small glossy red ribbon bow tied at the top, plus a few tiny snowflakes. |
| `navidad/robot.png` | Cabeza de robot: botón Robots | `qa-clasica/assets/icons/pack/Pack/PNG/robot.png` | Christmas version of the attached icon; add a small red Santa hat with a white pom-pom tilted on the top-left corner. |
| `navidad/mine.png` | Pico con cristales: Mi mina, picar | `qa-clasica/assets/icons/pack/Pack/PNG/mine.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/star.png` | Portapapeles con estrella: misiones y premios | `qa-clasica/assets/icons/pack/Pack/PNG/star.png` | Christmas version of the attached icon; add a small sprig of green holly with two red berries tucked at the bottom-right, plus a thin snow cap on top. |
| — | Tienda con tejado nevado (ya es navideña) (shop.png) | — | ya lleva nieve: no hace falta versión de Navidad |
| `navidad/inventory.png` | Caja de madera: almacén e inventario | `qa-clasica/assets/icons/pack/Pack/PNG/inventory.png` | Christmas version of the attached icon; add a small glossy red ribbon bow tied at the top, plus a few tiny snowflakes. |
| `navidad/squad.png` | Dos robots: tu cuadrilla | `qa-clasica/assets/icons/pack/Pack/PNG/squad.png` | Christmas version of the attached icon; add a small red Santa hat with a white pom-pom tilted on the top-left corner. |
| `navidad/capsule.png` | Cápsula de robot (huevo) | `qa-clasica/assets/icons/pack/Pack/PNG/capsule.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/xp.png` | Estrella morada con cinta: experiencia | `qa-clasica/assets/icons/pack/Pack/PNG/xp.png` | Christmas version of the attached icon; add a small sprig of green holly with two red berries tucked at the bottom-right, plus a thin snow cap on top. |
| `navidad/chest.png` | Cofre del tesoro con monedas | `qa-clasica/assets/icons/pack/Pack/PNG/chest.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/map.png` | Mapa con chincheta | `qa-clasica/assets/icons/pack/Pack/PNG/map.png` | Christmas version of the attached icon; add a small sprig of green holly with two red berries tucked at the bottom-right, plus a thin snow cap on top. |
| `navidad/sell.png` | Fajo de billetes verdes: VENDER | `qa-clasica/assets/icons/pack/Pack/PNG/sell.png` | Christmas version of the attached icon; add a small glossy red ribbon bow tied at the top, plus a few tiny snowflakes. |
| `navidad/lock.png` | Candado amarillo cerrado: bloqueado | `qa-clasica/assets/icons/pack/Pack/PNG/lock.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/up.png` | Doble flecha verde: mejorar | `qa-clasica/assets/icons/pack/Pack/PNG/up.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| — | Casa nevada (ya es navideña) (home.png) | — | ya lleva nieve: no hace falta versión de Navidad |
| `navidad/gem.png` | Diamante azul: tienda especial | `qa-clasica/assets/icons/pack/Pack/PNG/gem.png` | Christmas version of the attached icon; add a short string of tiny round Christmas lights (red, green, gold) draped across the top. |
| `navidad/sword.png` | Dos taladros cruzados: combate | `qa-clasica/assets/icons/pack/Pack/PNG/sword.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/gift.png` | Regalo rojo con lazo dorado | `qa-clasica/assets/icons/pack/Pack/PNG/gift.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/trophy.png` | Copa dorada: clasificación | `qa-clasica/assets/icons/pack/Pack/PNG/trophy.png` | Christmas version of the attached icon; add a small glossy red ribbon bow tied at the top, plus a few tiny snowflakes. |
| `navidad/trade.png` | Flechas de cambio | `qa-clasica/assets/icons/pack/Pack/PNG/trade.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/ticket.png` | Vale morado con estrella | `qa-clasica/assets/icons/pack/Pack/PNG/ticket.png` | Christmas version of the attached icon; add a small sprig of green holly with two red berries tucked at the bottom-right, plus a thin snow cap on top. |
| `navidad/clock.png` | Despertador azul | `qa-clasica/assets/icons/pack/Pack/PNG/clock.png` | Christmas version of the attached icon; add a small red Santa hat with a white pom-pom tilted on the top-left corner. |
| `navidad/settings.png` | Engranaje: ajustes | `qa-clasica/assets/icons/pack/Pack/PNG/settings.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/music.png` | Nota musical azul | `qa-clasica/assets/icons/pack/Pack/PNG/music.png` | Christmas version of the attached icon; add a small red Santa hat with a white pom-pom tilted on the top-left corner. |
| `navidad/cart.png` | Vagoneta con gemas | `qa-clasica/assets/icons/pack/Pack/PNG/cart.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/heart.png` | Corazón rojo | `qa-clasica/assets/icons/pack/Pack/PNG/heart.png` | Christmas version of the attached icon; add a small sprig of green holly with two red berries tucked at the bottom-right, plus a thin snow cap on top. |
| `navidad/ore.png` | Roca con cristales morados | `qa-clasica/assets/icons/pack/Pack/PNG/ore.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/coins.png` | Montón de monedas | `qa-clasica/assets/icons/pack/Pack/PNG/coins.png` | Christmas version of the attached icon; add a small red Santa hat with a white pom-pom tilted on the top-left corner. |
| `navidad/close.png` | X roja: cerrar ventanas | `qa-clasica/assets/icons/hud3/close.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/arrow.png` | Flecha amarilla: hacia dónde ir | `qa-clasica/assets/icons/hud3/arrow.png` | Christmas version of the attached icon; add a thin candy-cane red and white stripe band wrapped around it, plus a thin snow cap on top. |
| `navidad/route.png` | Banderín y camino: ver ruta | `qa-clasica/assets/icons/hud3/route.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/menu.png` | Caja de herramientas: menú del móvil | `qa-clasica/assets/icons/hud3/menu.png` | Christmas version of the attached icon; add a small glossy red ribbon bow tied at the top, plus a few tiny snowflakes. |
| `navidad/alert.png` | Triángulo rojo: problema | `qa-clasica/assets/icons/hud3/alert.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/info.png` | Bocadillo azul con interrogación: ayuda | `qa-clasica/assets/icons/hud3/info.png` | Christmas version of the attached icon; add a small red Santa hat with a white pom-pom tilted on the top-left corner. |
| `navidad/level.png` | Escudo con estrella: nivel | `qa-clasica/assets/icons/hud3/level.png` | Christmas version of the attached icon; add a small sprig of green holly with two red berries tucked at the bottom-right, plus a thin snow cap on top. |
| `navidad/luck.png` | Trébol: mejora Suerte | `qa-clasica/assets/icons/hud3/luck.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/speed.png` | Broca con estela: mejora Velocidad | `qa-clasica/assets/icons/hud3/speed.png` | Christmas version of the attached icon; add a short string of tiny round Christmas lights (red, green, gold) draped across the top. |
| `navidad/boost.png` | Moneda x2: bonus activo | `qa-clasica/assets/icons/hud3/boost.png` | Christmas version of the attached icon; add a small red Santa hat with a white pom-pom tilted on the top-left corner. |
| `navidad/follow.png` | Robot con corazón: te acompaña | `qa-clasica/assets/icons/hud3/follow.png` | Christmas version of the attached icon; add a small red Santa hat with a white pom-pom tilted on the top-left corner. |
| `navidad/storage.png` | Estantería de robots: almacén | `qa-clasica/assets/icons/hud3/storage.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/scrap.png` | Llave y martillo: desguazar | `qa-clasica/assets/icons/hud3/scrap.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/vault.png` | Caja fuerte con luna: mina sin conexión | `qa-clasica/assets/icons/hud3/vault.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/megavein.png` | Roca gigante con cristales: Megaveta | `qa-clasica/assets/icons/hud3/megavein.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/portal.png` | Arco de piedra con remolino: portal | `qa-clasica/assets/icons/hud3/portal.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/talk.png` | Bocadillo con puntos: hablar con Bujía | `qa-clasica/assets/icons/generados/talk.png` | Christmas version of the attached icon; add a small red Santa hat with a white pom-pom tilted on the top-left corner. |
| `navidad/sound.png` | Altavoz: sonido encendido | `qa-clasica/assets/icons/generados/sound.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/unlock.png` | Candado verde abierto: desbloqueado | `qa-clasica/assets/icons/generados/unlock.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/zone.png` | Entrada de mina con flecha: botón MINAS | `qa-clasica/assets/icons/generados/zone.png` | Christmas version of the attached icon; add a short string of tiny round Christmas lights (red, green, gold) draped across the top. |
| `navidad/tap.png` | Guante tocando: «toca aquí» | `qa-clasica/assets/icons/generados/tap.png` | Christmas version of the attached icon; add a small red Santa hat with a white pom-pom tilted on the top-left corner. |
| `navidad/comfort.png` | Mano azul: opciones de comodidad | `qa-clasica/assets/icons/Nuevos/comfort.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/soundOff.png` | Nota tachada: sonido apagado | `qa-clasica/assets/icons/Nuevos/sound_off.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/noticeBag.png` | Aviso de mochila llena | `qa-clasica/assets/icons/notices/noticeBag.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| — | Aviso de premio o compra (noticeGift.png) | — | un regalo ya es navideño |
| `navidad/noticeBell.png` | Aviso de información (campana) | `qa-clasica/assets/icons/notices/noticeBell.png` | Christmas version of the attached icon; add a small sprig of green holly with two red berries tucked at the bottom-right, plus a thin snow cap on top. |
| `navidad/noticeWarning.png` | Aviso de problema | `qa-clasica/assets/icons/notices/noticeWarning.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| `navidad/nut.png` | Tuerca: segunda moneda (robots) | `qa-clasica/assets/icons/caramelo/nut.png` | Christmas version of the attached icon; add a small red Santa hat with a white pom-pom tilted on the top-left corner. |
| `navidad/check.png` | Visto bueno verde: hecho | `qa-clasica/assets/icons/caramelo/check.png` | Christmas version of the attached icon; add a soft white snow cap resting on the top edge, with two or three tiny snowflakes around it. |
| — | Calendario de adviento (advent.png) | — | ya es navideño; falta solo meterlo en el juego (lo hago yo) |
| — | Casilla cerrada (advent_closed.png) | — | ya es navideño; falta solo meterlo en el juego (lo hago yo) |
| — | Casilla de hoy (advent_today.png) | — | ya es navideño; falta solo meterlo en el juego (lo hago yo) |
| — | Casilla abierta (advent_open.png) | — | ya es navideño; falta solo meterlo en el juego (lo hago yo) |
| — | Premio gordo del último día (advent_big.png) | — | ya es navideño; falta solo meterlo en el juego (lo hago yo) |

## B1 Habilidades

Prioridad: alta. Las descripciones vienen de las hojas `0X_*.md` de esta carpeta; aquí van una a una.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `skillSismo.png` | Golpe Sísmico (taladro) | 1024 × 1024 | no | Icon: Seismic slam: a chunky orange drill hitting the ground from above, with a round shockwave ring and blocky rock chunks jumping up around it. |
| `skillCarga.png` | Embestida (taladro) | 1024 × 1024 | no | Icon: Charge: a chunky orange drill flying forward to the right with three bold yellow speed streaks behind it. |
| `skillRayo.png` | Cadena Eléctrica | 1024 × 1024 | no | Icon: Chain lightning: a zig-zag electric yellow bolt that jumps between three small blocky rocks, linking them. |
| `skillGiro.png` | Torbellino | 1024 × 1024 | no | Icon: Whirlwind: a drill seen from above spinning inside a round orange swirl of motion lines, like a small tornado. |
| `skillLaser.png` | Rayo Perforador | 1024 × 1024 | no | Icon: Drilling laser: a drill tip firing a thick straight beam to the right, hot pink and yellow, with a bright round glow at the tip. |
| `skillGiga.png` | Giga Taladro y Giga Taladro del Fin | 1024 × 1024 | no | Icon: Giga drill: one enormous golden drill bit pointing up-right, covered in sparkles, clearly bigger and more powerful than the others. |
| `skillEmbestida.png` | Embestida de Chatarra (mecha) | 1024 × 1024 | no | Icon: Scrap ram: a purple robot shoulder made of bolted metal plates and a few loose nuts, rushing forward with speed lines. |
| `skillPisoton.png` | Pisotón Sísmico (mecha) | 1024 × 1024 | no | Icon: Mech stomp: a big purple robot foot stamping down on cracked blocky ground, with a round shockwave. |
| `skillLanza.png` | Lanza Espiral (mecha) | 1024 × 1024 | no | Icon: Spiral lance: a long purple drill spear with a cyan spiral of energy wrapped around it, pointing up-right. |
| `skillErupcion.png` | Erupción (mecha) | 1024 × 1024 | no | Icon: Eruption: a blocky rock opening at the top and shooting up a fountain of friendly orange magma blobs, cartoon style. |
| `skillSalva.png` | Salva de Cañones (mecha) | 1024 × 1024 | no | Icon: Cannon volley: a round cute toy cannon on the arm of a purple robot firing three glowing cyan energy balls in an arc. |
| `skillHelice.png` | Doble Hélice (mecha) | 1024 × 1024 | no | Icon: Double helix: two purple drill bits twisting around each other in a DNA-like spiral with cyan glow. |
| `skillVortice.png` | Agujero Negro (mecha) | 1024 × 1024 | no | Icon: Black hole vortex: a round purple and dark blue swirl with a bright cyan ring, small blocky rocks being pulled into the centre. Not scary, more like a cosmic whirlpool. |
| `skillFusion.png` | Habilidad de la fusión de mechas | 1024 × 1024 | no | Icon: Fusion: two small mech heads (one purple, one blue) merging into one, with a bright star burst where they join. |
| `skillLocked.png` | Habilidad aún bloqueada | 1024 × 1024 | no | Icon: Locked ability: a grey rounded square ability slot with a chunky gold padlock on it, closed. |
| `skillReady.png` | Destello de «lista otra vez» al acabar la recarga | 1024 × 1024 | no | Icon: Ability ready: a bright golden four-point star burst with a round white flash, the "ready again" flash for a button. |

## B2 HUD que falta

Prioridad: alta. Las descripciones vienen de las hojas `0X_*.md` de esta carpeta; aquí van una a una.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `quests.png` | La estrella que hacen servir las misiones | 1024 × 1024 | sí: `navidad/quests.png`, nieve | Icon: Quests: a chunky clipboard in warm wood with a white sheet showing three thick check boxes (only shapes, no writing), the top box ticked in green. |
| `legacy.png` | La estrella que hace servir el Legado (renacer) | 1024 × 1024 | sí: `navidad/legacy.png`, gorro | Icon: Legacy / rebirth: a golden mining helmet with a lamp, surrounded by a thick circular arrow loop in purple (#9654ED), meaning "start again stronger". |
| `back.png` | Volver atrás (hoy no hay: los paneles solo se cierran con la X) | 1024 × 1024 | sí: `navidad/back.png`, acebo | Icon: Back: a thick rounded arrow pointing left in glossy blue (#328CFF). |
| `next.png` | El «▶» de pasar la frase de la Jefa Bujía | 1024 × 1024 | sí: `navidad/next.png`, lazo | Icon: Next: a fat rounded triangle "play" shape pointing right in golden yellow (#FFCA38), like a "continue" button. |
| `plus.png` | El «+» de subir el volumen, y añadir un hueco | 1024 × 1024 | sí: `navidad/plus.png`, luces | Icon: Plus: a bold rounded plus sign in bright green (#45CE70) inside a soft round green badge. |
| `mystery.png` | El «?» de la tarjeta antes de revelar un tesoro | 1024 × 1024 | sí: `navidad/mystery.png`, nieve | Icon: Mystery: a chunky beveled stone cube with a big glowing white question mark carved into its front face (the question mark is a symbol, not a letter) and two small sparkles. |
| `questAvailable.png` | El «!» sobre la cabeza de los NPC con encargo | 1024 × 1024 | sí: `navidad/questAvailable.png`, gorro | Icon: Quest available marker: a rounded golden yellow sign board on a short post with a huge thick white exclamation mark, to float above a character's head. |
| `questReady.png` | Encargo listo para cobrar (mismo cartel, verde) | 1024 × 1024 | sí: `navidad/questReady.png`, acebo | Icon: Quest ready marker: the same sign board shape but bright green (#45CE70) with a thick white check mark. |
| `questProgress.png` | Encargo en curso (mismo cartel, azul) | 1024 × 1024 | sí: `navidad/questProgress.png`, lazo | Icon: Quest in progress marker: the same sign board shape but blue (#328CFF) with a small white clock face. |
| `streak.png` | La racha de rocas seguidas (hoy solo se oye) | 1024 × 1024 | sí: `navidad/streak.png`, luces | Icon: Streak: a stack of three small blocky rocks with a cheerful orange and yellow cartoon flame on top, meaning "many in a row". |
| `friendBoost.png` | +10 % de experiencia con un amigo en el servidor | 1024 × 1024 | sí: `navidad/friendBoost.png`, nieve | Icon: Friend boost: two round friendly faces side by side (one blue, one orange, simple smiles) with a small green up arrow between them. |
| `weakSpot.png` | Punto débil de la roca | 1024 × 1024 | sí: `navidad/weakSpot.png`, gorro | Icon: Weak spot: a round red and white target bullseye with four small yellow crack lines coming out of it, like a spot to hit on a rock. |
| `discover.png` | El «?» de veta descubierta | 1024 × 1024 | sí: `navidad/discover.png`, acebo | Icon: Discover: a chunky magnifying glass with a gold frame, its lens showing a glowing cyan crystal. |
| `maxBadge.png` | El texto «MÁXIMO» de las mejoras al tope | 1024 × 1024 | sí: `navidad/maxBadge.png`, lazo | Icon: Max level: a golden crown sitting on top of a thick upward arrow, very shiny. |
| `newBadge.png` | Marca de «nuevo» en un objeto o una pestaña | 1024 × 1024 | sí: `navidad/newBadge.png`, luces | Icon: New badge: a bright pink-red (#FF4678) round starburst badge with a white sparkle in the centre, no letters. |
| `equip.png` | Equipar o ponerse un taladro o un robot | 1024 × 1024 | sí: `navidad/equip.png`, nieve | Icon: Equip: a cartoon hand in a yellow work glove holding a small orange drill, with a small green check sparkle. |

Versión de Navidad de esta sección: chat de Navidad, adjunta el PNG normal y pega «Christmas version of the attached icon; add <adorno>.» con el adorno de la columna Navidad.

## B3 Robots y rareza

Prioridad: media. Las descripciones vienen de las hojas `0X_*.md` de esta carpeta; aquí van una a una.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `rolePicador.png` | Oficio Picador: pica más que nadie | 1024 × 1024 | no | Icon: Digger job: the robot holding a big chunky pickaxe up high. |
| `roleAcarreador.png` | Oficio Acarreador: más valor en tu mina | 1024 × 1024 | no | Icon: Carrier job: the robot pushing a small mine cart full of colorful blocky gems. |
| `roleBuscador.png` | Oficio Buscador: más suerte si te acompaña | 1024 × 1024 | no | Icon: Seeker job: the robot with a small antenna on its head and a glowing green four-leaf clover floating beside it. |
| `roleMecanico.png` | Oficio Mecánico: mejora tu taladro | 1024 × 1024 | no | Icon: Mechanic job: the robot holding a big wrench, with a golden gear behind it. |
| `roleEspecialista.png` | Oficio Especialista: triple daño en la mecánica de su zona | 1024 × 1024 | no | Icon: Specialist job: the robot with a red and white target badge on its chest and a small drill on one arm. |
| `roleGuardian.png` | Oficio Guardián: doble daño en combate | 1024 × 1024 | no | Icon: Guardian job: the robot holding a big round toy shield in front of it, the shield gold with a blue star. |
| `mutationGold.png` | Mutación Dorado (×2) | 1024 × 1024 | no | Icon: Gold mutation: a small golden robot head that shines like polished gold, with two white sparkles. |
| `mutationRainbow.png` | Mutación Arcoíris (×5) | 1024 × 1024 | no | Icon: Rainbow mutation: the same small robot head with smooth rainbow stripes and sparkles. |
| `rarity1.png` | Piedra de rareza Común | 1024 × 1024 | no | Icon: Common: a plain small grey cube (#AAB0BE) with a simple bevel. |
| `rarity2.png` | Poco común | 1024 × 1024 | no | Icon: Uncommon: a green cube (#5AC86E) with cut corners, a little shinier. |
| `rarity3.png` | Raro | 1024 × 1024 | no | Icon: Rare: a blue (#4696FF) faceted gem, like a cut diamond seen in three-quarter view. |
| `rarity4.png` | Épico | 1024 × 1024 | no | Icon: Epic: a purple (#AF5FF0) tall crystal with two smaller crystals at its sides and one sparkle. |
| `rarity5.png` | Legendario | 1024 × 1024 | no | Icon: Legendary: a golden (#FFBE28) crystal cluster with a small crown shape on top and sparkles. |
| `rarity6.png` | Mítico | 1024 × 1024 | no | Icon: Mythic: a pink (#FF4678) star-shaped crystal with a bright glowing ring around it and many sparkles. |
| `robotLevelUp.png` | Subir de nivel un robot con tuercas | 1024 × 1024 | no | Icon: Robot level up: the same blue robot head with a thick green up arrow and two small grey steel hex nuts. |
| `robotSlotEmpty.png` | Hueco de robot vacío | 1024 × 1024 | no | Icon: Empty robot slot: a rounded square slot drawn with a thick dashed light-blue outline and a soft robot head silhouette in the centre, very faint, meaning "empty". |

## B4 Zonas y mapa

Prioridad: media. Las descripciones vienen de las hojas `0X_*.md` de esta carpeta; aquí van una a una.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `zone01.png` | Pradera Pedrusca | 1024 × 1024 | no | Icon: Pebble meadow: green grass hill with round blocky grey pebbles and a small yellow flower. |
| `zone02.png` | Bosque de Setas | 1024 × 1024 | no | Icon: Mushroom forest: two big red and white spotted mushrooms and a purple glowing small one. |
| `zone03.png` | Playa de Coral | 1024 × 1024 | no | Icon: Coral beach: turquoise water, sand, and a pink coral branch with a seashell. |
| `zone04.png` | Cantera Vieja | 1024 × 1024 | no | Icon: Old quarry: stepped orange-brown rock terraces with a small wooden crane. |
| `zone05.png` | Cueva de Cristal | 1024 × 1024 | no | Icon: Crystal cave: a dark cave with big glowing cyan and purple crystals. |
| `zone06.png` | Mina Abandonada | 1024 × 1024 | no | Icon: Abandoned mine: a wooden mine entrance with rails and a small mine cart. |
| `zone07.png` | Gruta Helada | 1024 × 1024 | no | Icon: Frozen grotto: icy blue blocks, icicles and a snowflake sparkle. |
| `zone08.png` | Volcán Burbujeante | 1024 × 1024 | no | Icon: Bubbling volcano: a cute blocky volcano with friendly orange lava bubbles on top. |
| `zone09.png` | Desierto de Ruinas | 1024 × 1024 | no | Icon: Desert ruins: sand dunes and a broken sandstone pillar with a small pyramid behind. |
| `zone10.png` | Islas Flotantes | 1024 × 1024 | no | Icon: Floating islands: two small grassy cube islands floating in the sky with a little cloud and a waterfall. |
| `zone11.png` | Chatarrería de Robots | 1024 × 1024 | no | Icon: Robot scrapyard: a pile of grey metal plates, gears and a friendly broken robot head. |
| `zone12.png` | Cumbre de la Tormenta | 1024 × 1024 | no | Icon: Storm summit: a snowy blocky mountain peak with a dark cloud and a yellow lightning bolt. |
| `zoneLocked.png` | Insignia de zona aún cerrada | 1024 × 1024 | no | Icon: Locked zone: the same badge shape, all grey and desaturated, with a big gold padlock in the centre. |
| `pinYou.png` | Chincheta «estás aquí» | 1024 × 1024 | no | Icon: You are here pin: a round blue (#328CFF) map pin with a small white mining helmet inside. |
| `pinGoal.png` | Chincheta del objetivo | 1024 × 1024 | no | Icon: Goal pin: a round golden yellow (#FFCA38) map pin with a white star inside. |
| `zoneNew.png` | Zona recién abierta (para el aviso) | 1024 × 1024 | no | Icon: New zone: the same badge shape, empty landscape replaced by a bright golden starburst and sparkles, meaning "a new zone just opened". |

## B5 Premios y colección

Prioridad: media. Las descripciones vienen de las hojas `0X_*.md` de esta carpeta; aquí van una a una.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `capsuleSurface.png` | Cápsula Superficie (zonas 1-4) | 1024 × 1024 | sí: `navidad/capsuleSurface.png`, nieve | Icon: Surface capsule: green bottom half, a tiny grey pebble and a green leaf visible inside. |
| `capsuleUnder.png` | Cápsula Subsuelo (zonas 5-8) | 1024 × 1024 | sí: `navidad/capsuleUnder.png`, gorro | Icon: Underground capsule: deep blue bottom half, a tiny glowing cyan crystal visible inside. |
| `capsuleHigh.png` | Cápsula Alturas (zonas 9-12) | 1024 × 1024 | sí: `navidad/capsuleHigh.png`, acebo | Icon: Heights capsule: golden bottom half, a tiny white cloud and a yellow lightning bolt visible inside. |
| `capsuleOpen.png` | Cápsula abriéndose, para el momento de la revelación | 1024 × 1024 | sí: `navidad/capsuleOpen.png`, lazo | Icon: Opening capsule: the same capsule with the top half popping off upwards and bright golden light rays and sparkles coming out. |
| `santaHat.png` | Premio «Gorro de Navidad» (hoy 🎅) | 1024 × 1024 | no | Icon: Santa hat: a fluffy red Christmas hat with a white pompom and white fur trim, slightly bent, cute. |
| `snowTrail.png` | Premio «Estela de copos» (hoy ❄) | 1024 × 1024 | no | Icon: Snow trail: a curved sweeping trail of white and light-blue snowflakes and sparkles, like a magic trail behind a runner. |
| `mineralUnknown.png` | Silueta de mineral que aún no tienes (álbum) | 1024 × 1024 | sí: `navidad/mineralUnknown.png`, gorro | Icon: Unknown mineral: a chunky beveled mineral cube drawn as a flat dark navy silhouette with a soft lighter edge and a small white question mark shape in the centre. |
| `treasureUnknown.png` | Silueta de tesoro que aún no tienes (álbum) | 1024 × 1024 | sí: `navidad/treasureUnknown.png`, acebo | Icon: Unknown treasure: a treasure chest drawn as the same kind of flat dark silhouette with a small white question mark shape. |
| `medalBronze.png` | Medalla de región al 1/3 del álbum | 1024 × 1024 | sí: `navidad/medalBronze.png`, lazo | Icon: Bronze medal: a round bronze medal with a beveled cube gem in the centre and a short blue ribbon. |
| `medalSilver.png` | Medalla al 2/3 | 1024 × 1024 | sí: `navidad/medalSilver.png`, luces | Icon: Silver medal: the same medal in silver with a red ribbon. |
| `medalGold.png` | Medalla al álbum completo | 1024 × 1024 | sí: `navidad/medalGold.png`, nieve | Icon: Gold medal: the same medal in shiny gold with a purple ribbon and two sparkles. |
| `chestOpen.png` | Cofre abierto con luz (revelar un tesoro) | 1024 × 1024 | sí: `navidad/chestOpen.png`, gorro | Icon: Open treasure chest: a wooden chest with gold trim, lid open, bright golden light and sparkles coming out, a few colorful blocky gems peeking. |
| `coinPile.png` | Montón de monedas (premio grande) | 1024 × 1024 | sí: `navidad/coinPile.png`, acebo | Icon: Coin pile: a big pile of shiny gold coins (no symbols on the coins), a few coins on top standing up. |
| `nutPile.png` | Montón de tuercas (premio grande) | 1024 × 1024 | sí: `navidad/nutPile.png`, lazo | Icon: Nut pile: a pile of chunky grey-blue steel hex nuts, shiny, with one golden nut on top. |
| `ticketStack.png` | Varios vales de cápsula | 1024 × 1024 | sí: `navidad/ticketStack.png`, luces | Icon: Ticket stack: three colorful paper tickets fanned out (pink, yellow, blue), each with a small star punched hole, no writing. |
| `podium.png` | podium.png | 1024 × 1024 | sí: `navidad/podium.png`, nieve | Icon: Podium: a three-step winner's podium in gold, silver and bronze colors with a small star above the tallest step, no numbers. |

Versión de Navidad de esta sección: chat de Navidad, adjunta el PNG normal y pega «Christmas version of the attached icon; add <adorno>.» con el adorno de la columna Navidad.

## B6 Efectos de celebración

Prioridad: media. Las descripciones vienen de las hojas `0X_*.md` de esta carpeta; aquí van una a una.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `fxSunburst.png` | Rayos de sol detrás del premio (gira despacio) *forma blanca sobre transparente: el juego la tiñe* | 1024 × 1024 | no | Icon: Sunburst: 12 wide straight rays coming out of an empty centre, evenly spaced, filling the cell as a circle. |
| `fxRayFan.png` | Medio abanico de rayos que sale de abajo de una tarjeta *forma blanca sobre transparente: el juego la tiñe* | 1024 × 1024 | no | Icon: Ray fan: a half sunburst, 7 rays fanning upwards from the bottom centre of the cell. |
| `fxSparkle4.png` | Destello de 4 puntas *forma blanca sobre transparente: el juego la tiñe* | 1024 × 1024 | no | Icon: Four-point sparkle: a classic cartoon twinkle with four long curved points. |
| `fxSparkle8.png` | Destello de 8 puntas, para lo más raro *forma blanca sobre transparente: el juego la tiñe* | 1024 × 1024 | no | Icon: Eight-point sparkle: a bigger twinkle with four long points and four short diagonal points. |
| `fxRing.png` | Anillo grueso que se expande al revelar *forma blanca sobre transparente: el juego la tiñe* | 1024 × 1024 | no | Icon: Thick ring: a perfect circle outline, very thick and even. |
| `fxRingDashed.png` | Anillo de trazos, para la recarga de una habilidad *forma blanca sobre transparente: el juego la tiñe* | 1024 × 1024 | no | Icon: Dashed ring: a circle made of 12 thick rounded dashes with small even gaps. |
| `fxStarBurst.png` | Estallido de estrella al subir de nivel *forma blanca sobre transparente: el juego la tiñe* | 1024 × 1024 | no | Icon: Star burst: a fat rounded five-point star with short spikes around it, like a level-up pop. |
| `fxImpact.png` | Estrella de golpe al picar (cómic) *forma blanca sobre transparente: el juego la tiñe* | 1024 × 1024 | no | Icon: Impact star: a jagged comic "pow" burst with 8 uneven points (this one has the dark outline). |
| `fxConfetti.png` | Grupo de confeti (formas sueltas) *forma blanca sobre transparente: el juego la tiñe* | 1024 × 1024 | no | Icon: Confetti: a loose cluster of about 12 small confetti pieces: rectangles, tiny circles and squiggles, scattered. |
| `fxShine.png` | Franja diagonal de brillo que cruza un botón *forma blanca sobre transparente: el juego la tiñe* | 1024 × 1024 | no | Icon: Shine streak: one wide diagonal band and one thin band next to it, both going from bottom-left to top-right, like light sliding across glass. |
| `fxSpeedLines.png` | Líneas de velocidad *forma blanca sobre transparente: el juego la tiñe* | 1024 × 1024 | no | Icon: Speed lines: five horizontal rounded lines of different lengths, aligned to the right. |
| `fxPuff.png` | Nube de polvo de dibujos al romper una roca *forma blanca sobre transparente: el juego la tiñe* | 1024 × 1024 | no | Icon: Dust puff: a cartoon cloud of three round puffs with two tiny pebbles (this one has the dark outline). |
| `fxTapRipple.png` | Ondas de «toca aquí» *forma blanca sobre transparente: el juego la tiñe* | 1024 × 1024 | no | Icon: Tap ripple: three concentric thin circles getting lighter outwards, with a small solid dot in the centre. |
| `fxChevron.png` | fxChevron.png *forma blanca sobre transparente: el juego la tiñe* | 1024 × 1024 | no | Icon: Bouncing chevron: a thick rounded V-shaped chevron pointing down. |
| `fxBolt.png` | Rayo de energía (habilidades, potencia) *forma blanca sobre transparente: el juego la tiñe* | 1024 × 1024 | no | Icon: Energy bolt: a chunky cartoon lightning bolt. |
| `fxHeartPop.png` | Corazón que sale cuando un robot empieza a acompañarte *forma blanca sobre transparente: el juego la tiñe* | 1024 × 1024 | no | Icon: Heart pop: one round cartoon heart with two small hearts beside it. |

## B7 Marcos y botones

Prioridad: baja. Las descripciones vienen de las hojas `0X_*.md` de esta carpeta; aquí van una a una.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `panel.png` | Fondo de ventana | 512 × 512 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `panelHeader.png` | Cinta del título de la ventana | 768 × 160 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `rowCard.png` | Fila de una lista (mejoras, misiones) | 512 × 160 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `well.png` | Hueco hundido (cifras, huecos de inventario) | 256 × 256 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `buttonGreen.png` | Botón de comprar o aceptar | 384 × 160 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `buttonOrange.png` | Botón de acción principal | 384 × 160 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `buttonBlue.png` | Botón de navegación | 384 × 160 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `buttonRed.png` | Botón de cerrar o cancelar | 384 × 160 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `buttonGrey.png` | Botón desactivado | 384 × 160 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `pill.png` | Píldora de monedas, tuercas y copos | 384 × 112 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `barFrame.png` | Marco de barra de progreso | 512 × 96 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `barFill.png` | Relleno de barra, en blanco para teñir | 512 × 96 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `toast.png` | Fondo de aviso | 640 × 160 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `cardRarity1.png` | Marco de tarjeta por rareza, de común a mítico | 256 × 320 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `cardRarity2.png` | Marco de tarjeta por rareza, de común a mítico | 256 × 320 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `cardRarity3.png` | Marco de tarjeta por rareza, de común a mítico | 256 × 320 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `cardRarity4.png` | Marco de tarjeta por rareza, de común a mítico | 256 × 320 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `cardRarity5.png` | Marco de tarjeta por rareza, de común a mítico | 256 × 320 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `cardRarity6.png` | Marco de tarjeta por rareza, de común a mítico | 256 × 320 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `tabOff.png` | Pestaña normal y seleccionada | 256 × 112 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |
| `tabOn.png` | Pestaña normal y seleccionada | 256 × 112 | no | Ver el prompt de su grupo en 08_marcos_botones_fondos.md. |

## C1 Viajes y botones grandes

Prioridad: alta, media.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `travelDrills.png` | Botón TALADROS: viajar a la tienda de taladros | 1024 × 1024 | sí: `navidad/travelDrills.png`, lazo | Icon: a chunky orange cordless drill flying forward with a short swirl of blue teleport sparkles behind it. |
| `travelSell.png` | Botón VENDER: viajar al puesto de venta | 1024 × 1024 | sí: `navidad/travelSell.png`, nieve | Icon: a green market stall awning over a pile of gold coins, with a short swirl of blue teleport sparkles. |
| `travelMines.png` | Botón MINAS: ir a tu mina | 1024 × 1024 | sí: `navidad/travelMines.png`, luces | Icon: a wooden mine entrance in a rocky mountain with a small mine cart rolling in, plus a short swirl of blue teleport sparkles. |
| `travelHome.png` | Volver a la plaza | 1024 × 1024 | sí: `navidad/travelHome.png`, nieve | Icon: a small blocky plaza fountain with a short swirl of blue teleport sparkles. |
| `teleport.png` | Teletransporte (efecto del viaje) | 1024 × 1024 | no | Icon: a round swirl of glowing cyan and white teleport sparkles shaped like a ring with motion streaks. |

Versión de Navidad de esta sección: chat de Navidad, adjunta el PNG normal y pega «Christmas version of the attached icon; add <adorno>.» con el adorno de la columna Navidad.

## C2 Minas dentro de la montaña

Prioridad: alta, media.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `floor01.png` | Insignia de la planta 1: Galería Pedrusca | 1024 × 1024 | no | Icon: a round dark stone medallion (badge for underground mine floor 1) showing grey pebbles and green moss; a chunky arrow pointing down is engraved on the rim. No numbers. |
| `floor02.png` | Insignia de la planta 2: Cueva de Setas | 1024 × 1024 | no | Icon: a round dark stone medallion (badge for underground mine floor 2) showing red spotted mushrooms; a chunky arrow pointing down is engraved on the rim. No numbers. |
| `floor03.png` | Insignia de la planta 3: Gruta de Coral | 1024 × 1024 | no | Icon: a round dark stone medallion (badge for underground mine floor 3) showing pink coral and shells; a chunky arrow pointing down is engraved on the rim. No numbers. |
| `floor04.png` | Insignia de la planta 4: Cantera Honda | 1024 × 1024 | no | Icon: a round dark stone medallion (badge for underground mine floor 4) showing stacked granite blocks and a pickaxe; a chunky arrow pointing down is engraved on the rim. No numbers. |
| `floor05.png` | Insignia de la planta 5: Caverna de Cristal | 1024 × 1024 | no | Icon: a round dark stone medallion (badge for underground mine floor 5) showing purple and cyan crystals; a chunky arrow pointing down is engraved on the rim. No numbers. |
| `floor06.png` | Insignia de la planta 6: Mina Abandonada | 1024 × 1024 | no | Icon: a round dark stone medallion (badge for underground mine floor 6) showing old wooden beams and a lantern; a chunky arrow pointing down is engraved on the rim. No numbers. |
| `floor07.png` | Insignia de la planta 7: Gruta Helada | 1024 × 1024 | no | Icon: a round dark stone medallion (badge for underground mine floor 7) showing ice blocks and icicles; a chunky arrow pointing down is engraved on the rim. No numbers. |
| `floor08.png` | Insignia de la planta 8: Cámara de Magma | 1024 × 1024 | no | Icon: a round dark stone medallion (badge for underground mine floor 8) showing glowing orange lava cracks; a chunky arrow pointing down is engraved on the rim. No numbers. |
| `floor09.png` | Insignia de la planta 9: Tumba del Faraón | 1024 × 1024 | no | Icon: a round dark stone medallion (badge for underground mine floor 9) showing sandstone blocks and a golden scarab; a chunky arrow pointing down is engraved on the rim. No numbers. |
| `floor10.png` | Insignia de la planta 10: Cielo Hueco | 1024 × 1024 | no | Icon: a round dark stone medallion (badge for underground mine floor 10) showing little clouds and a floating rock; a chunky arrow pointing down is engraved on the rim. No numbers. |
| `floor11.png` | Insignia de la planta 11: Fábrica Enterrada | 1024 × 1024 | no | Icon: a round dark stone medallion (badge for underground mine floor 11) showing gears and green circuit boards; a chunky arrow pointing down is engraved on the rim. No numbers. |
| `floor12.png` | Insignia de la planta 12: Núcleo de la Tormenta | 1024 × 1024 | no | Icon: a round dark stone medallion (badge for underground mine floor 12) showing dark storm cloud and a yellow lightning bolt; a chunky arrow pointing down is engraved on the rim. No numbers. |
| `elevator.png` | Montacargas (viajar entre plantas) | 1024 × 1024 | sí: `navidad/elevator.png`, luces | Icon: a sturdy yellow mine elevator cage hanging from a thick cable, with a small up arrow and a small down arrow on its side panel. |
| `floorDown.png` | Bajar a la planta siguiente | 1024 × 1024 | sí: `navidad/floorDown.png`, nieve | Icon: a big glossy green arrow pointing down into a square hole in blocky rock. |
| `floorUp.png` | Subir al vestíbulo | 1024 × 1024 | sí: `navidad/floorUp.png`, nieve | Icon: a big glossy blue arrow pointing up out of a square hole in blocky rock. |
| `floorLocked.png` | Planta cerrada (falta potencia) | 1024 × 1024 | sí: `navidad/floorLocked.png`, nieve | Icon: a heavy wooden mine door with iron bands and the yellow padlock of the pack hanging on it. |
| `floorDone.png` | Planta terminada | 1024 × 1024 | no | Icon: a round dark stone medallion with a big green check mark and three small gold sparkles. |
| `rowComplete.png` | ¡Fila completa! (6 rocas seguidas de una fila) | 1024 × 1024 | no | Icon: a neat row of five small blocky rocks with a golden ribbon banner running across them and sparkles. |
| `lobby.png` | Vestíbulo de tu mina | 1024 × 1024 | sí: `navidad/lobby.png`, luces | Icon: a cosy mine lobby: a wooden arch with a hanging lantern and a small mine cart, warm light. |

Versión de Navidad de esta sección: chat de Navidad, adjunta el PNG normal y pega «Christmas version of the attached icon; add <adorno>.» con el adorno de la columna Navidad.

## C3 Renacer

Prioridad: alta, media.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `rebirth.png` | Renacer (botón y aviso) | 1024 × 1024 | sí: `navidad/rebirth.png`, gorro | Icon: a shiny orange drill bit inside a thick circular purple (#9654ED) arrow loop, with small gold sparkles, meaning 'start again stronger'. |
| `rebirthPoint.png` | Punto de renacer (moneda del Taller del Renacer) | 1024 × 1024 | sí: `navidad/rebirthPoint.png`, gorro | Icon: a glowing purple hexagonal gem coin with a small circular arrow engraved on it. |
| `rebirthBadge.png` | Rótulo «Renacido ×N» | 1024 × 1024 | no | Icon: a purple and gold shield badge with a circular arrow on it and a tiny crown on top; leave the centre plain so the game can write the number. |
| `rbDrillSpeed.png` | Taladro veloz (+golpes por segundo) | 1024 × 1024 | sí: `navidad/rbDrillSpeed.png`, nieve | Icon: an orange drill with three thick speed lines and a small purple circular arrow badge in the corner. |
| `rbStrongArm.png` | Brazo fuerte (+daño) | 1024 × 1024 | sí: `navidad/rbStrongArm.png`, nieve | Icon: a chunky blocky arm flexing a bicep while holding a small drill, with a small purple circular arrow badge in the corner. |
| `rbBigBag.png` | Mochila grande (+capacidad) | 1024 × 1024 | sí: `navidad/rbBigBag.png`, nieve | Icon: the red backpack of the pack, bigger and overflowing with gems, with a small purple circular arrow badge in the corner. |
| `rbSeller.png` | Buen vendedor (+al vender) | 1024 × 1024 | sí: `navidad/rbSeller.png`, nieve | Icon: a stack of gold coins with a green up arrow, with a small purple circular arrow badge in the corner. |
| `rbLuckNose.png` | Olfato de la suerte (+Bloques de la Suerte) | 1024 × 1024 | sí: `navidad/rbLuckNose.png`, nieve | Icon: a small rainbow lucky cube with a four-leaf clover on its face, with a small purple circular arrow badge in the corner. |
| `sellBonus.png` | Bonificación al vender por renacer | 1024 × 1024 | sí: `navidad/sellBonus.png`, nieve | Icon: a gold coin with a small purple circular arrow and a plus sign sparkle. |

Versión de Navidad de esta sección: chat de Navidad, adjunta el PNG normal y pega «Christmas version of the attached icon; add <adorno>.» con el adorno de la columna Navidad.

## C4 Bloque de la Suerte

Prioridad: alta, media.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `luckyBlock.png` | Bloque de la Suerte | 1024 × 1024 | sí: `navidad/luckyBlock.png`, lazo | Icon: a glowing rainbow-striped cube block with a big white question mark symbol on its front face (a symbol, not a letter) and sparkles around it. |
| `luckyBlockOpen.png` | Bloque de la Suerte abriéndose | 1024 × 1024 | no | Icon: the rainbow lucky cube split open with bright light and confetti bursting out of the top. |
| `luckyOdds.png` | Premios y probabilidades | 1024 × 1024 | no | Icon: a small rainbow lucky cube next to a short white list card with three coloured bars of different lengths (no writing). |
| `luckyPity.png` | Seguro del Bloque (a las 500 rocas) | 1024 × 1024 | no | Icon: a small rainbow lucky cube protected by a round blue shield with a check mark. |
| `lbCoinSack.png` | Premio: saco de monedas | 1024 × 1024 | no | Icon: a fat brown cloth sack tied with rope, overflowing with gold coins. |
| `lbOreRain.png` | Premio: lluvia de menas | 1024 × 1024 | no | Icon: several small colourful blocky gems falling like rain from a little cloud. |
| `lbTurbo.png` | Premio: turbo de picar (3 min) | 1024 × 1024 | no | Icon: an orange drill with flames behind it and a small stopwatch. |
| `lbNutsTicket.png` | Premio: tuercas y vale | 1024 × 1024 | no | Icon: three steel hex nuts next to a purple ticket with a star. |
| `prism01.png` | Mineral prismático de la planta 1 *mismo estilo de pixel-arte que los minerales (Minerales1.png como referencia)* | 1024 × 1024 | no | Icon: a crystal-clear prism-shaped blocky mineral with rainbow light inside, in the colour family of mine floor 1 (1 grey-green, 2 mushroom red, 3 coral pink, 4 granite grey, 5 amethyst purple, 6 rusty brown, 7 ice blue, 8 lava orange, 9 sand gold, 10 sky white, 11 metal green, 12 storm violet), with a white sparkle. |
| `prism02.png` | Mineral prismático de la planta 2 *mismo estilo de pixel-arte que los minerales (Minerales1.png como referencia)* | 1024 × 1024 | no | Icon: a crystal-clear prism-shaped blocky mineral with rainbow light inside, in the colour family of mine floor 2 (1 grey-green, 2 mushroom red, 3 coral pink, 4 granite grey, 5 amethyst purple, 6 rusty brown, 7 ice blue, 8 lava orange, 9 sand gold, 10 sky white, 11 metal green, 12 storm violet), with a white sparkle. |
| `prism03.png` | Mineral prismático de la planta 3 *mismo estilo de pixel-arte que los minerales (Minerales1.png como referencia)* | 1024 × 1024 | no | Icon: a crystal-clear prism-shaped blocky mineral with rainbow light inside, in the colour family of mine floor 3 (1 grey-green, 2 mushroom red, 3 coral pink, 4 granite grey, 5 amethyst purple, 6 rusty brown, 7 ice blue, 8 lava orange, 9 sand gold, 10 sky white, 11 metal green, 12 storm violet), with a white sparkle. |
| `prism04.png` | Mineral prismático de la planta 4 *mismo estilo de pixel-arte que los minerales (Minerales1.png como referencia)* | 1024 × 1024 | no | Icon: a crystal-clear prism-shaped blocky mineral with rainbow light inside, in the colour family of mine floor 4 (1 grey-green, 2 mushroom red, 3 coral pink, 4 granite grey, 5 amethyst purple, 6 rusty brown, 7 ice blue, 8 lava orange, 9 sand gold, 10 sky white, 11 metal green, 12 storm violet), with a white sparkle. |
| `prism05.png` | Mineral prismático de la planta 5 *mismo estilo de pixel-arte que los minerales (Minerales1.png como referencia)* | 1024 × 1024 | no | Icon: a crystal-clear prism-shaped blocky mineral with rainbow light inside, in the colour family of mine floor 5 (1 grey-green, 2 mushroom red, 3 coral pink, 4 granite grey, 5 amethyst purple, 6 rusty brown, 7 ice blue, 8 lava orange, 9 sand gold, 10 sky white, 11 metal green, 12 storm violet), with a white sparkle. |
| `prism06.png` | Mineral prismático de la planta 6 *mismo estilo de pixel-arte que los minerales (Minerales1.png como referencia)* | 1024 × 1024 | no | Icon: a crystal-clear prism-shaped blocky mineral with rainbow light inside, in the colour family of mine floor 6 (1 grey-green, 2 mushroom red, 3 coral pink, 4 granite grey, 5 amethyst purple, 6 rusty brown, 7 ice blue, 8 lava orange, 9 sand gold, 10 sky white, 11 metal green, 12 storm violet), with a white sparkle. |
| `prism07.png` | Mineral prismático de la planta 7 *mismo estilo de pixel-arte que los minerales (Minerales1.png como referencia)* | 1024 × 1024 | no | Icon: a crystal-clear prism-shaped blocky mineral with rainbow light inside, in the colour family of mine floor 7 (1 grey-green, 2 mushroom red, 3 coral pink, 4 granite grey, 5 amethyst purple, 6 rusty brown, 7 ice blue, 8 lava orange, 9 sand gold, 10 sky white, 11 metal green, 12 storm violet), with a white sparkle. |
| `prism08.png` | Mineral prismático de la planta 8 *mismo estilo de pixel-arte que los minerales (Minerales1.png como referencia)* | 1024 × 1024 | no | Icon: a crystal-clear prism-shaped blocky mineral with rainbow light inside, in the colour family of mine floor 8 (1 grey-green, 2 mushroom red, 3 coral pink, 4 granite grey, 5 amethyst purple, 6 rusty brown, 7 ice blue, 8 lava orange, 9 sand gold, 10 sky white, 11 metal green, 12 storm violet), with a white sparkle. |
| `prism09.png` | Mineral prismático de la planta 9 *mismo estilo de pixel-arte que los minerales (Minerales1.png como referencia)* | 1024 × 1024 | no | Icon: a crystal-clear prism-shaped blocky mineral with rainbow light inside, in the colour family of mine floor 9 (1 grey-green, 2 mushroom red, 3 coral pink, 4 granite grey, 5 amethyst purple, 6 rusty brown, 7 ice blue, 8 lava orange, 9 sand gold, 10 sky white, 11 metal green, 12 storm violet), with a white sparkle. |
| `prism10.png` | Mineral prismático de la planta 10 *mismo estilo de pixel-arte que los minerales (Minerales1.png como referencia)* | 1024 × 1024 | no | Icon: a crystal-clear prism-shaped blocky mineral with rainbow light inside, in the colour family of mine floor 10 (1 grey-green, 2 mushroom red, 3 coral pink, 4 granite grey, 5 amethyst purple, 6 rusty brown, 7 ice blue, 8 lava orange, 9 sand gold, 10 sky white, 11 metal green, 12 storm violet), with a white sparkle. |
| `prism11.png` | Mineral prismático de la planta 11 *mismo estilo de pixel-arte que los minerales (Minerales1.png como referencia)* | 1024 × 1024 | no | Icon: a crystal-clear prism-shaped blocky mineral with rainbow light inside, in the colour family of mine floor 11 (1 grey-green, 2 mushroom red, 3 coral pink, 4 granite grey, 5 amethyst purple, 6 rusty brown, 7 ice blue, 8 lava orange, 9 sand gold, 10 sky white, 11 metal green, 12 storm violet), with a white sparkle. |
| `prism12.png` | Mineral prismático de la planta 12 *mismo estilo de pixel-arte que los minerales (Minerales1.png como referencia)* | 1024 × 1024 | no | Icon: a crystal-clear prism-shaped blocky mineral with rainbow light inside, in the colour family of mine floor 12 (1 grey-green, 2 mushroom red, 3 coral pink, 4 granite grey, 5 amethyst purple, 6 rusty brown, 7 ice blue, 8 lava orange, 9 sand gold, 10 sky white, 11 metal green, 12 storm violet), with a white sparkle. |
| `tipRainbow1.png` | Broca exclusiva de arcoíris, tramo Superficie (plantas 1-4) | 1024 × 1024 | no | Icon: a shiny drill bit tip with rainbow stripes, variant 1 of 3 (1 pastel rainbow, 2 deep rainbow, 3 neon rainbow on dark metal). |
| `tipRainbow2.png` | Broca exclusiva de arcoíris, tramo Subsuelo (plantas 5-8) | 1024 × 1024 | no | Icon: a shiny drill bit tip with rainbow stripes, variant 2 of 3 (1 pastel rainbow, 2 deep rainbow, 3 neon rainbow on dark metal). |
| `tipRainbow3.png` | Broca exclusiva de arcoíris, tramo Abismo (plantas 9-12) | 1024 × 1024 | no | Icon: a shiny drill bit tip with rainbow stripes, variant 3 of 3 (1 pastel rainbow, 2 deep rainbow, 3 neon rainbow on dark metal). |
| `prismDrill.png` | Taladro exclusivo «Prisma» | 1024 × 1024 | no | Icon: a premium cordless drill made of clear rainbow crystal with a glowing prism bit. |

Versión de Navidad de esta sección: chat de Navidad, adjunta el PNG normal y pega «Christmas version of the attached icon; add <adorno>.» con el adorno de la columna Navidad.

## C5 Robots de combate, PvE y PvP

Prioridad: alta, media.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `bbPumpumPiston.png` | Brainbot: Pumpum Pistón (retrato) *propuesta sin aprobar (docs/combate-robots)* | 1024 × 1024 | sí: `navidad/bbPumpumPiston.png`, gorro | Icon: portrait icon of an original funny robot character: a tall blocky piston robot with stick legs holding a wooden mallet, jumping. Friendly face, not scary. |
| `bbCangrejoMartillejo.png` | Brainbot: Cangrejo Martillejo (retrato) *propuesta sin aprobar (docs/combate-robots)* | 1024 × 1024 | sí: `navidad/bbCangrejoMartillejo.png`, gorro | Icon: portrait icon of an original funny robot character: a square crab robot with two hammer claws and eyes on antennae. Friendly face, not scary. |
| `bbTostadoraVoladora.png` | Brainbot: Tostadora Voladora (retrato) *propuesta sin aprobar (docs/combate-robots)* | 1024 × 1024 | sí: `navidad/bbTostadoraVoladora.png`, gorro | Icon: portrait icon of an original funny robot character: a toaster with seagull wings and bird feet, a slice of toast popping out. Friendly face, not scary. |
| `bbCapibarraHierro.png` | Brainbot: Capibarra de Hierro (retrato) *propuesta sin aprobar (docs/combate-robots)* | 1024 × 1024 | sí: `navidad/bbCapibarraHierro.png`, gorro | Icon: portrait icon of an original funny robot character: a calm blocky capybara with an iron bar on its shoulder and an orange on its head. Friendly face, not scary. |
| `bbBrocodriloBarrenero.png` | Brainbot: Brocodrilo Barrenero (retrato) *propuesta sin aprobar (docs/combate-robots)* | 1024 × 1024 | sí: `navidad/bbBrocodriloBarrenero.png`, gorro | Icon: portrait icon of an original funny robot character: a blocky crocodile whose snout is a drill bit, wearing a miner helmet. Friendly face, not scary. |
| `bbSaxofanteTurbina.png` | Brainbot: Saxofante Turbina (retrato) *propuesta sin aprobar (docs/combate-robots)* | 1024 × 1024 | sí: `navidad/bbSaxofanteTurbina.png`, gorro | Icon: portrait icon of an original funny robot character: a blocky elephant whose trunk is a saxophone-turbine. Friendly face, not scary. |
| `bbPinguinoTaladrino.png` | Brainbot: Pingüino Taladrino (retrato) *propuesta sin aprobar (docs/combate-robots)* | 1024 × 1024 | sí: `navidad/bbPinguinoTaladrino.png`, gorro | Icon: portrait icon of an original funny robot character: a blocky penguin with a drill on its beak, sliding on ice. Friendly face, not scary. |
| `bbGalloBobinon.png` | Brainbot: Gallo Bobinón Galáctico (retrato) *propuesta sin aprobar (docs/combate-robots)* | 1024 × 1024 | sí: `navidad/bbGalloBobinon.png`, gorro | Icon: portrait icon of an original funny robot character: a blocky rooster made of a Tesla coil wearing an astronaut helmet, small sparks. Friendly face, not scary. |
| `bbPizzapulpo.png` | Brainbot: Pizzapulpo Supremo (retrato) *propuesta sin aprobar (docs/combate-robots)* | 1024 × 1024 | sí: `navidad/bbPizzapulpo.png`, gorro | Icon: portrait icon of an original funny robot character: a blocky octopus with pizza-cutter arms wearing a pizza as a cape. Friendly face, not scary. |
| `foeCangrejito.png` | Bicho: Cangrejito Tuerca *propuesta sin aprobar* | 1024 × 1024 | no | Icon: portrait icon of a grumpy cube creature (to calm down, not to kill): a tiny square crab with a hex nut on its back, jumping. |
| `foeJabali.png` | Bicho: Jabalí Tostador *propuesta sin aprobar* | 1024 × 1024 | no | Icon: portrait icon of a grumpy cube creature (to calm down, not to kill): a blocky boar with a toaster for a nose, charging. |
| `foeAbejorro.png` | Bicho: Abejorro Remache *propuesta sin aprobar* | 1024 × 1024 | no | Icon: portrait icon of a grumpy cube creature (to calm down, not to kill): a round bumblebee robot shooting a small screw. |
| `foeTortuga.png` | Bicho: Tortuga Yunque *propuesta sin aprobar* | 1024 × 1024 | no | Icon: portrait icon of a grumpy cube creature (to calm down, not to kill): a blocky turtle whose shell is an anvil. |
| `foeTopo.png` | Bicho: Topo Chispas *propuesta sin aprobar* | 1024 × 1024 | no | Icon: portrait icon of a grumpy cube creature (to calm down, not to kill): a blocky mole popping out of a hole with tiny sparks. |
| `foeSeta.png` | Bicho: Seta Petardo *propuesta sin aprobar* | 1024 × 1024 | no | Icon: portrait icon of a grumpy cube creature (to calm down, not to kill): a running mushroom with a little fuse on its cap, cartoon, not scary. |
| `foeGallina.png` | Bicho: Gallina Bobina *propuesta sin aprobar* | 1024 × 1024 | no | Icon: portrait icon of a grumpy cube creature (to calm down, not to kill): a blocky hen with a small coil on her head sending a blue shield beam. |
| `foeReyPinzon.png` | Bicho: Rey Pinzón (jefe) *propuesta sin aprobar* | 1024 × 1024 | no | Icon: portrait icon of a grumpy cube creature (to calm down, not to kill): a giant square crab with a crown made of hex nuts, big but friendly-grumpy. |
| `modeMelee.png` | Modo cerca (choque) *propuesta sin aprobar* | 1024 × 1024 | sí: `navidad/modeMelee.png`, nieve | Icon: a chunky boxing glove made of metal plates with impact lines. |
| `modeRanged.png` | Modo lejos *propuesta sin aprobar* | 1024 × 1024 | sí: `navidad/modeRanged.png`, nieve | Icon: a toy target with a small bolt flying towards its centre. |
| `modeShield.png` | Modo escudo *propuesta sin aprobar* | 1024 × 1024 | sí: `navidad/modeShield.png`, nieve | Icon: a round blue metal shield with a bright rim. |
| `pilot.png` | Pilotar el robot *propuesta sin aprobar* | 1024 × 1024 | sí: `navidad/pilot.png`, nieve | Icon: a small seat with a joystick inside a robot cockpit window. |
| `attack.png` | Golpe *propuesta sin aprobar* | 1024 × 1024 | no | Icon: a small drill bit hitting with a star-shaped impact. |
| `dodge.png` | Esquivar *propuesta sin aprobar* | 1024 × 1024 | no | Icon: a curved arrow swooshing sideways with motion lines. |
| `guard.png` | Guardia *propuesta sin aprobar* | 1024 × 1024 | no | Icon: two small arms crossed in front of a shield shape. |
| `pvpOn.png` | PvP activado (voluntario) *propuesta sin aprobar* | 1024 × 1024 | no | Icon: two small drill bits crossed over a red round badge. |
| `pvpOff.png` | PvP apagado (pacífico) *propuesta sin aprobar* | 1024 × 1024 | no | Icon: a white dove-shaped badge over a soft green round badge. |
| `extraction.png` | Punto de extracción *propuesta sin aprobar* | 1024 × 1024 | no | Icon: a glowing green beam of light going up from a round pad with an up arrow. |
| `celestialPiece.png` | Pieza celestial *propuesta sin aprobar* | 1024 × 1024 | no | Icon: a glowing gold and cyan robot gear part with a tiny star. |
| `celestialMerchant.png` | Mercader Celestial *propuesta sin aprobar* | 1024 × 1024 | no | Icon: a small floating market stall made of clouds with a gold star sign. |
| `hologram.png` | Holograma del robot *propuesta sin aprobar* | 1024 × 1024 | no | Icon: a translucent cyan robot head made of scan lines. |
| `silo.png` | Silo de minerales (robots de granja) *propuesta sin aprobar* | 1024 × 1024 | no | Icon: a small round farm silo filled with colourful blocky gems. |
| `forgive.png` | Perdonar *propuesta sin aprobar* | 1024 × 1024 | no | Icon: two hands shaking, with a small heart. |
| `loot.png` | Saquear la mochila *propuesta sin aprobar* | 1024 × 1024 | no | Icon: an open red backpack with gems falling out and a small hand grabbing one. |
| `pveScrap.png` | Chatarra salvaje (botín del PvE, para mejorar Brainbots) *PvE implementado en archivos, sin probar en Studio* | 1024 × 1024 | no | Icon: a small pile of bent metal plates, springs and bolts with a sparkle. |
| `pveCore.png` | Núcleo de criatura (élites y jefes; mejora final del Brainbot) *PvE implementado en archivos, sin probar en Studio* | 1024 × 1024 | no | Icon: a glowing orange hexagonal energy core inside a little metal cage. |
| `pveTrophy.png` | Trofeo de bicho (álbum: +2 % de daño por especie) *PvE implementado en archivos, sin probar en Studio* | 1024 × 1024 | no | Icon: a small bronze cup with a cube crab silhouette on it. |
| `pveTrophyShiny.png` | Trofeo brillante (bicho brillante, 2 %) *PvE implementado en archivos, sin probar en Studio* | 1024 × 1024 | no | Icon: a small gold cup with a cube crab silhouette and rainbow sparkles. |
| `pveElite.png` | Bicho élite (marca sobre el nombre) *PvE implementado en archivos, sin probar en Studio* | 1024 × 1024 | no | Icon: a bold gold star badge with a tiny angry eyebrow. |
| `pveBoss.png` | Jefe del campamento (aviso y mapa) *PvE implementado en archivos, sin probar en Studio* | 1024 × 1024 | no | Icon: a red round badge with a small gold crown on a crab claw. |
| `pveHunt.png` | Cacería: oleadas en el campamento *PvE implementado en archivos, sin probar en Studio* | 1024 × 1024 | no | Icon: a horn instrument blowing with three small wave lines. |
| `pveShieldBuff.png` | Escudo de la Gallina Bobina sobre un aliado *PvE implementado en archivos, sin probar en Studio* | 1024 × 1024 | no | Icon: a cyan bubble shield with a small coil spark on top. |
| `pveSafe.png` | Punto seguro: vuelves aquí al caer, sin perder nada *PvE implementado en archivos, sin probar en Studio* | 1024 × 1024 | no | Icon: a green round pad with a small heart and an up arrow. |
| `bbWorkshop.png` | Taller de Brainbots (cartel y botón de la tienda) *PvE implementado en archivos, sin probar en Studio* | 1024 × 1024 | sí: `navidad/bbWorkshop.png`, nieve | Icon: a small workshop with a wrench sign and a cube robot head in the window. |
| `bbSpecial.png` | Especial del Brainbot (botón R / Y) *PvE implementado en archivos, sin probar en Studio* | 1024 × 1024 | sí: `navidad/bbSpecial.png`, nieve | Icon: a cube robot fist glowing with a purple star burst. |
| `bbUpgrade.png` | Mejorar Brainbot *PvE implementado en archivos, sin probar en Studio* | 1024 × 1024 | no | Icon: a cube robot head with a green up arrow and a small bolt. |
| `bbPaint.png` | Pintura de Brainbot (premio del jefe) *PvE implementado en archivos, sin probar en Studio* | 1024 × 1024 | no | Icon: a paint bucket with a crab-shell pattern drip. |
| `pinPveCamp.png` | Chincheta del mapa: campamento de bichos *PvE implementado en archivos, sin probar en Studio* | 1024 × 1024 | no | Icon: a round orange map pin with a small cube crab inside. |

Versión de Navidad de esta sección: chat de Navidad, adjunta el PNG normal y pega «Christmas version of the attached icon; add <adorno>.» con el adorno de la columna Navidad.

## C6 Historia y personajes

Prioridad: alta, media.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `charBujia.png` | Retrato: Jefa Bujía *Bujía ya existe en 3D: copia su aspecto del juego; el resto es propuesta sin aprobar (docs/historia)* | 1024 × 1024 | sí: `navidad/charBujia.png`, gorro | Icon: head-and-shoulders portrait icon inside a round frame: a cheerful blocky mechanic woman with a spark-plug shaped hat and goggles, big grin. |
| `charChispa.png` | Retrato: Chispa (aprendiz) *Bujía ya existe en 3D: copia su aspecto del juego; el resto es propuesta sin aprobar (docs/historia)* | 1024 × 1024 | sí: `navidad/charChispa.png`, gorro | Icon: head-and-shoulders portrait icon inside a round frame: a small blocky apprentice kid with a yellow helmet and a tiny spark floating above. |
| `charAzadon.png` | Retrato: Abuelo Azadón *Bujía ya existe en 3D: copia su aspecto del juego; el resto es propuesta sin aprobar (docs/historia)* | 1024 × 1024 | sí: `navidad/charAzadon.png`, gorro | Icon: head-and-shoulders portrait icon inside a round frame: a kind old blocky miner with a white beard, a miner helmet with a lamp and a pickaxe. |
| `charNubarron.png` | Retrato: Nubarrón (Señor de la Tormenta) *Bujía ya existe en 3D: copia su aspecto del juego; el resto es propuesta sin aprobar (docs/historia)* | 1024 × 1024 | sí: `navidad/charNubarron.png`, gorro | Icon: head-and-shoulders portrait icon inside a round frame: a sad but kind robot shaped like a dark storm cloud with blue eyes and a tiny lightning bolt. |
| `charCandil.png` | Retrato: Tío Candil *Bujía ya existe en 3D: copia su aspecto del juego; el resto es propuesta sin aprobar (docs/historia)* | 1024 × 1024 | sí: `navidad/charCandil.png`, gorro | Icon: head-and-shoulders portrait icon inside a round frame: a blocky old cart driver with a big moustache and a lantern. |
| `charCubo.png` | Retrato: Cubo gruñón *Bujía ya existe en 3D: copia su aspecto del juego; el resto es propuesta sin aprobar (docs/historia)* | 1024 × 1024 | sí: `navidad/charCubo.png`, gorro | Icon: head-and-shoulders portrait icon inside a round frame: a grumpy stone cube creature with eyebrows, cute, not scary. |
| `storyCart.png` | La vagoneta de Tío Candil | 1024 × 1024 | sí: `navidad/storyCart.png`, nieve | Icon: a wooden mine cart with a lantern hanging at the front, on a short piece of rail. |
| `storyCompass.png` | Diario o misión de historia | 1024 × 1024 | sí: `navidad/storyCompass.png`, acebo | Icon: a leather journal with a compass on the cover. |

Versión de Navidad de esta sección: chat de Navidad, adjunta el PNG normal y pega «Christmas version of the attached icon; add <adorno>.» con el adorno de la columna Navidad.

## C7 Taladros (los 14)

Prioridad: media.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `drill01.png` | Taladro 1: Taladrito | 1024 × 1024 | sí: `navidad/drill01.png`, lazo | Icon: a tiny yellow toy hand drill, seen in three-quarter view, bit pointing up-right. |
| `drill02.png` | Taladro 2: Taladro de mano | 1024 × 1024 | sí: `navidad/drill02.png`, lazo | Icon: a small orange cordless drill, seen in three-quarter view, bit pointing up-right. |
| `drill03.png` | Taladro 3: Taladro eléctrico | 1024 × 1024 | sí: `navidad/drill03.png`, lazo | Icon: a blue electric drill with a cable, seen in three-quarter view, bit pointing up-right. |
| `drill04.png` | Taladro 4: Taladro marino | 1024 × 1024 | sí: `navidad/drill04.png`, lazo | Icon: a teal drill with a little anchor decal and bubbles, seen in three-quarter view, bit pointing up-right. |
| `drill05.png` | Taladro 5: Perforadora | 1024 × 1024 | no | Icon: a heavy red rotary hammer drill, seen in three-quarter view, bit pointing up-right. |
| `drill06.png` | Taladro 6: Taladro de cuarzo | 1024 × 1024 | no | Icon: a drill with a pink quartz crystal bit, seen in three-quarter view, bit pointing up-right. |
| `drill07.png` | Taladro 7: Taladro de vapor | 1024 × 1024 | no | Icon: a brass steampunk drill puffing steam, seen in three-quarter view, bit pointing up-right. |
| `drill08.png` | Taladro 8: Rompehielos | 1024 × 1024 | no | Icon: an ice-blue drill with a frost bit, seen in three-quarter view, bit pointing up-right. |
| `drill09.png` | Taladro 9: Taladro de magma | 1024 × 1024 | no | Icon: a black drill with glowing lava cracks, seen in three-quarter view, bit pointing up-right. |
| `drill10.png` | Taladro 10: Barrena del faraón | 1024 × 1024 | no | Icon: a gold and turquoise Egyptian-style drill, seen in three-quarter view, bit pointing up-right. |
| `drill11.png` | Taladro 11: Taladro láser | 1024 × 1024 | no | Icon: a white sci-fi drill firing a red laser beam, seen in three-quarter view, bit pointing up-right. |
| `drill12.png` | Taladro 12: Barrena Titán | 1024 × 1024 | no | Icon: a huge grey titan drill with rivets, seen in three-quarter view, bit pointing up-right. |
| `drill13.png` | Taladro 13: Taladro de tormenta | 1024 × 1024 | no | Icon: a violet drill crackling with lightning, seen in three-quarter view, bit pointing up-right. |
| `drill14.png` | Taladro 14: Barrena Infinita | 1024 × 1024 | no | Icon: a legendary rainbow drill with a glowing star core, seen in three-quarter view, bit pointing up-right. |

Versión de Navidad de esta sección: chat de Navidad, adjunta el PNG normal y pega «Christmas version of the attached icon; add <adorno>.» con el adorno de la columna Navidad.

## C8 La Estirpe (rasgos, talentos y mutadores)

Prioridad: baja.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `traitGolpeDoble.png` | Broca Gemela | 1024 × 1024 | no | Icon: two drill bits side by side spinning. |
| `traitCadena.png` | Eslabón Saltarín | 1024 × 1024 | no | Icon: a chain link jumping between two rocks. |
| `traitOnda.png` | Núcleo Sísmico | 1024 × 1024 | no | Icon: a round core sending out a shock wave ring. |
| `traitIman.png` | Imán de Menas | 1024 × 1024 | no | Icon: a red horseshoe magnet pulling small gems. |
| `traitTurbo.png` | Motor Turbo | 1024 × 1024 | no | Icon: a small engine with a turbo fan and flame. |
| `traitBrujula.png` | Brújula de la Suerte | 1024 × 1024 | no | Icon: a gold compass with a four-leaf clover needle. |
| `traitTuercaOro.png` | Tuerca de Oro | 1024 × 1024 | no | Icon: a shiny gold hex nut. |
| `traitCritico.png` | Punta de Diamante | 1024 × 1024 | no | Icon: a drill bit with a diamond tip and a star impact. |
| `talentFuerte.png` | Brazo de Hierro | 1024 × 1024 | no | Icon: an iron blocky arm flexing. |
| `talentVeloz.png` | Manos Rápidas | 1024 × 1024 | no | Icon: two blocky hands with speed lines. |
| `talentSuertudo.png` | Nacido con Estrella | 1024 × 1024 | no | Icon: a baby star with a clover. |
| `talentCapataz.png` | Jefe de Cuadrilla | 1024 × 1024 | no | Icon: a foreman helmet over two small robots. |
| `talentMercader.png` | Ojo de Mercader | 1024 × 1024 | no | Icon: a monocle in front of a gold coin. |
| `talentSabio.png` | Aprendiz Aplicado | 1024 × 1024 | no | Icon: an open book with a lightbulb. |
| `talentMochilero.png` | Espalda de Mula | 1024 × 1024 | no | Icon: a huge backpack on a little cart. |
| `mutGigantes.png` | Menas gigantes | 1024 × 1024 | no | Icon: one giant gem next to a tiny one. |
| `mutDorada.png` | Niebla dorada | 1024 × 1024 | no | Icon: golden fog with sparkles around a gem. |
| `mutDura.png` | Roca vieja | 1024 × 1024 | no | Icon: an old cracked mossy rock block. |
| `mutFiebre.png` | Fiebre de cápsulas | 1024 × 1024 | no | Icon: a capsule with a thermometer and a down price arrow. |
| `mutEco.png` | Eco de los antepasados | 1024 × 1024 | no | Icon: a faded old miner helmet with echo rings. |

## C9 Avisos nuevos

Prioridad: alta, media.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `noticeLevel.png` | Subes de nivel *adjunta también qa-clasica/assets/icons/notices/Notificaciones.png como referencia* | 1024 × 1024 | sí: `navidad/noticeLevel.png`, nieve | Icon: notification badge icon: a purple shield with a gold star and a big up arrow, on a round soft-coloured backing like the attached notice icons. |
| `noticeZone.png` | Zona o planta abierta *adjunta también qa-clasica/assets/icons/notices/Notificaciones.png como referencia* | 1024 × 1024 | sí: `navidad/noticeZone.png`, nieve | Icon: notification badge icon: a mine entrance with its door swinging open and light coming out, on a round soft-coloured backing like the attached notice icons. |
| `noticeBagHalf.png` | Mochila casi llena *adjunta también qa-clasica/assets/icons/notices/Notificaciones.png como referencia* | 1024 × 1024 | sí: `navidad/noticeBagHalf.png`, nieve | Icon: notification badge icon: the red backpack half full with a small yellow warning dot, on a round soft-coloured backing like the attached notice icons. |
| `noticeRobot.png` | Robot nuevo *adjunta también qa-clasica/assets/icons/notices/Notificaciones.png como referencia* | 1024 × 1024 | sí: `navidad/noticeRobot.png`, nieve | Icon: notification badge icon: a blue robot head popping out of an opened capsule, on a round soft-coloured backing like the attached notice icons. |
| `noticeRare.png` | Mineral raro encontrado *adjunta también qa-clasica/assets/icons/notices/Notificaciones.png como referencia* | 1024 × 1024 | sí: `navidad/noticeRare.png`, nieve | Icon: notification badge icon: a glowing gem with a burst of rays behind it, on a round soft-coloured backing like the attached notice icons. |
| `noticeQuest.png` | Encargo cumplido *adjunta también qa-clasica/assets/icons/notices/Notificaciones.png como referencia* | 1024 × 1024 | sí: `navidad/noticeQuest.png`, nieve | Icon: notification badge icon: a clipboard with a big green check, on a round soft-coloured backing like the attached notice icons. |
| `noticeDaily.png` | Premio del día listo *adjunta también qa-clasica/assets/icons/notices/Notificaciones.png como referencia* | 1024 × 1024 | sí: `navidad/noticeDaily.png`, nieve | Icon: notification badge icon: a small advent calendar door glowing, on a round soft-coloured backing like the attached notice icons. |
| `noticeFriend.png` | Ha entrado un amigo *adjunta también qa-clasica/assets/icons/notices/Notificaciones.png como referencia* | 1024 × 1024 | sí: `navidad/noticeFriend.png`, nieve | Icon: notification badge icon: two smiling round faces with a small heart, on a round soft-coloured backing like the attached notice icons. |
| `noticeEvent.png` | Empieza un evento *adjunta también qa-clasica/assets/icons/notices/Notificaciones.png como referencia* | 1024 × 1024 | sí: `navidad/noticeEvent.png`, nieve | Icon: notification badge icon: a trumpet with confetti, on a round soft-coloured backing like the attached notice icons. |
| `noticeLucky.png` | ¡Bloque de la Suerte! *adjunta también qa-clasica/assets/icons/notices/Notificaciones.png como referencia* | 1024 × 1024 | sí: `navidad/noticeLucky.png`, nieve | Icon: notification badge icon: the rainbow lucky cube with sparkles, on a round soft-coloured backing like the attached notice icons. |

Versión de Navidad de esta sección: chat de Navidad, adjunta el PNG normal y pega «Christmas version of the attached icon; add <adorno>.» con el adorno de la columna Navidad.

## C10 Logros

Prioridad: baja.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `achFirstRock.png` | Logro: Primera roca *si se usan como insignias de Roblox, el juego las sube aparte a 512 × 512* | 1024 × 1024 | no | Icon: round achievement medal: a small rock cracked in two with a star, golden rim. |
| `achFirstSale.png` | Logro: Primera venta *si se usan como insignias de Roblox, el juego las sube aparte a 512 × 512* | 1024 × 1024 | no | Icon: round achievement medal: a single gold coin going into a hand, golden rim. |
| `achFirstDrill.png` | Logro: Primer taladro comprado *si se usan como insignias de Roblox, el juego las sube aparte a 512 × 512* | 1024 × 1024 | no | Icon: round achievement medal: a small drill with a ribbon, golden rim. |
| `achRocks100.png` | Logro: 100 rocas *si se usan como insignias de Roblox, el juego las sube aparte a 512 × 512* | 1024 × 1024 | no | Icon: round achievement medal: a pile of small rocks with a bronze ribbon, golden rim. |
| `achRocks1000.png` | Logro: 1000 rocas *si se usan como insignias de Roblox, el juego las sube aparte a 512 × 512* | 1024 × 1024 | no | Icon: round achievement medal: a mountain of rocks with a silver ribbon, golden rim. |
| `achRocks10000.png` | Logro: 10 000 rocas *si se usan como insignias de Roblox, el juego las sube aparte a 512 × 512* | 1024 × 1024 | no | Icon: round achievement medal: a huge mountain of rocks with a gold ribbon, golden rim. |
| `achZone4.png` | Logro: Llegar a la planta 4 *si se usan como insignias de Roblox, el juego las sube aparte a 512 × 512* | 1024 × 1024 | no | Icon: round achievement medal: a mine entrance with a bronze star, golden rim. |
| `achZone8.png` | Logro: Llegar a la planta 8 *si se usan como insignias de Roblox, el juego las sube aparte a 512 × 512* | 1024 × 1024 | no | Icon: round achievement medal: a lava mine entrance with a silver star, golden rim. |
| `achZone12.png` | Logro: Llegar a la planta 12 *si se usan como insignias de Roblox, el juego las sube aparte a 512 × 512* | 1024 × 1024 | no | Icon: round achievement medal: a storm mine entrance with a gold star, golden rim. |
| `achFirstRobot.png` | Logro: Primer robot *si se usan como insignias de Roblox, el juego las sube aparte a 512 × 512* | 1024 × 1024 | no | Icon: round achievement medal: a robot head with a ribbon, golden rim. |
| `achFirstRebirth.png` | Logro: Primer renacer *si se usan como insignias de Roblox, el juego las sube aparte a 512 × 512* | 1024 × 1024 | no | Icon: round achievement medal: the purple circular arrow with a ribbon, golden rim. |
| `achLucky.png` | Logro: Primer Bloque de la Suerte *si se usan como insignias de Roblox, el juego las sube aparte a 512 × 512* | 1024 × 1024 | no | Icon: round achievement medal: the rainbow cube with a ribbon, golden rim. |
| `achAlbum.png` | Logro: Álbum completo *si se usan como insignias de Roblox, el juego las sube aparte a 512 × 512* | 1024 × 1024 | no | Icon: round achievement medal: an open album book with a gold crown, golden rim. |
| `achFriend.png` | Logro: Jugar con un amigo *si se usan como insignias de Roblox, el juego las sube aparte a 512 × 512* | 1024 × 1024 | no | Icon: round achievement medal: two robot heads side by side with a heart, golden rim. |

## C11 Mejoras con dibujo propio

Prioridad: alta, baja.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `upPower.png` | Mejora Potencia del taladro | 1024 × 1024 | sí: `navidad/upPower.png`, nieve | Icon: the yellow lightning bolt over a drill bit with a small green up arrow. |
| `upSpeed.png` | Mejora Velocidad | 1024 × 1024 | sí: `navidad/upSpeed.png`, nieve | Icon: a drill bit with speed lines and a small green up arrow. |
| `upBag.png` | Mejora Mochila | 1024 × 1024 | sí: `navidad/upBag.png`, nieve | Icon: the red backpack with a small green up arrow. |
| `upLuck.png` | Mejora Suerte | 1024 × 1024 | sí: `navidad/upLuck.png`, nieve | Icon: a four-leaf clover with a small green up arrow. |
| `mineLevel.png` | Mi mina: nivel | 1024 × 1024 | sí: `navidad/mineLevel.png`, nieve | Icon: a pickaxe over a rock with a small green up arrow. |
| `mineSlots.png` | Mi mina: huecos de robots | 1024 × 1024 | sí: `navidad/mineSlots.png`, nieve | Icon: three empty robot docking pads, one with a robot. |
| `mineRespawn.png` | Mi mina: rocas más rápidas | 1024 × 1024 | sí: `navidad/mineRespawn.png`, nieve | Icon: a rock with a clock and a circular arrow. |
| `mineEscort.png` | Mi mina: acompañantes | 1024 × 1024 | sí: `navidad/mineEscort.png`, nieve | Icon: a robot following a small footprint trail with a heart. |
| `skinNeon.png` | Broca Neón *aspectos de pago: solo si se aprueba la tienda* | 1024 × 1024 | no | Icon: a drill bit glowing cyan neon. |
| `skinPionera.png` | Broca Pionera *aspectos de pago: solo si se aprueba la tienda* | 1024 × 1024 | no | Icon: a golden pioneer drill bit with a tiny flag. |

Versión de Navidad de esta sección: chat de Navidad, adjunta el PNG normal y pega «Christmas version of the attached icon; add <adorno>.» con el adorno de la columna Navidad.

## C12 Regiones, mapa y Caja Fuerte

Prioridad: alta, baja, media.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `regionBosque.png` | Insignia de la región 1: Bosque Pedrusco (mapa del mundo) *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: a round region badge showing a cosy green forest of blocky oak and pine trees with a giant old oak in the middle and a grey rocky mountain behind it with a small mine entrance. |
| `regionSetas.png` | Insignia de la región 2: Valle de las Setas Gigantes *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: a round region badge showing a valley of giant glowing blue and pink mushrooms as tall as houses, with a small purple crystal mountain and a smoking blocky volcano behind. |
| `regionTormenta.png` | Insignia de la región 3: Tierras de la Tormenta *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: a round region badge showing sand dunes with a broken sandstone pillar, a small floating rock island above, and a dark purple storm cloud with a yellow lightning bolt over a peak. |
| `regionDone.png` | Región terminada *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: the same round region badge shape with a big green check mark, a small gold crown on top and gold sparkles. |
| `regionBook.png` | Libro de la región (objetivos para pasar a la siguiente) *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | sí: `navidad/regionBook.png`, acebo | Icon: a thick green leather adventure book with a small gold leaf emblem on the cover, a red ribbon bookmark and a tiny pickaxe tucked in its strap. |
| `pinMine.png` | Chincheta del mapa: boca de mina *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: a round brown map pin with a small wooden mine entrance in a grey mountain inside. |
| `pinCamp.png` | Chincheta del mapa: campamento de la región *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: a round green map pin with a small campfire and a tent inside. |
| `pinSeller.png` | Chincheta del mapa: vendedor *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: a round green map pin with a small gold coin and a market stall awning inside. |
| `pinVault.png` | Chincheta del mapa: Caja Fuerte *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: a round dark blue map pin with a small round steel vault door with a gold handle inside. |
| `pinRobots.png` | Chincheta del mapa: tus robots trabajando en esa mina *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: a round light blue map pin with a small friendly robot head wearing a mining helmet inside. |
| `pinNpc.png` | Chincheta del mapa: personaje con misión *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: a round orange map pin with a big bold white exclamation mark inside. |
| `pinBoss.png` | Chincheta del mapa: jefe de la región *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: a round red map pin with a small grumpy stone cube face with a tiny crown inside. |
| `pinPve.png` | Chincheta del mapa: zona de bichos (PvE) *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: a round purple map pin with two small crossed wooden swords and a paw print inside. |
| `waypoint.png` | Poste de viaje descubierto (viajar desde el mapa) *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | sí: `navidad/waypoint.png`, luces | Icon: a wooden signpost with a glowing cyan crystal on top and a short swirl of blue teleport sparkles. |
| `waypointOff.png` | Poste de viaje sin descubrir *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: the same wooden signpost with a dull grey crystal on top, no sparkles, slightly desaturated. |
| `travelBack.png` | Botón «Volver» después de vender *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | sí: `navidad/travelBack.png`, nieve | Icon: a big glossy blue curved arrow turning back towards a small mine entrance, with a short swirl of blue teleport sparkles. |
| `vaultOres.png` | La Caja Fuerte de minerales (reserva de los robots) *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | sí: `navidad/vaultOres.png`, lazo | Icon: a huge chunky steel safe with a round vault door half open, a gold wheel handle, and glowing colourful gems and ore chunks spilling out. |
| `vaultDeposit.png` | Aviso: un robot ha guardado minerales en la Caja Fuerte *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: a small mine cart full of colourful gems rolling into a round steel vault door, with a green plus sparkle. |
| `vaultFull.png` | Aviso: Caja Fuerte llena *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: the chunky steel safe so full of gems that the door bulges, with a small yellow warning dot. |
| `robotAssign.png` | Dejar un robot trabajando en esta mina *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: a friendly blue robot with a mining helmet walking into a wooden mine entrance, with a small green arrow pointing in. |
| `charBellota.png` | Retrato: Don Bellota (vendedor del Bosque) *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: portrait bust of a short cheerful shopkeeper wearing a big acorn-shaped hat and a green apron, holding a gold coin, squirrel-like bushy eyebrows. |
| `charChampi.png` | Retrato: Champi (vendedor del Valle) *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: portrait bust of a small friendly mushroom person with a wide blue glowing spotted cap and a tiny shop counter, sleepy smile. |
| `charPila.png` | Retrato: Pila (vendedora de las Tierras de la Tormenta) *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: portrait bust of a small cute robot shaped like a yellow and black battery, with a little lightning bolt on the chest and big round eyes. |
| `charTrufa.png` | Retrato: Doña Trufa (Monte Seta) *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: portrait bust of a kind old lady with a red spotted mushroom hat and a little basket of glowing spores. |
| `charPercebe.png` | Retrato: Capitán Percebe (Cascada del Lago) *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: portrait bust of a jolly lake captain with a blue sailor cap, a big moustache and a pearl in his hand. |
| `charBarreno.png` | Retrato: Barreno (Cantera del Roble) *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: portrait bust of a strong quarry worker with an orange hard hat, a half-burnt rolled map under the arm and a big drill on the shoulder. |
| `bossCantero.png` | Jefe del Bosque: Gran Cantero *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: a huge grumpy blocky stone golem made of mossy granite cubes, with glowing amber eyes and small trees growing on its shoulders. |
| `bossMagma.png` | Jefe del Valle: Rey Magma *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: a big grumpy blocky golem of black obsidian with glowing orange lava cracks and a small lava crown. |
| `heartPiece.png` | Trozo del corazón de Nubarrón (premio de cada jefe) *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: a glowing light blue heart-shaped gem piece with a jagged edge and tiny storm cloud swirls inside. |
| `diaryPage.png` | Página del diario de Azadón (coleccionable) *propuesta sin aprobar (docs/regiones/PLAN.md)* | 1024 × 1024 | no | Icon: an old torn yellowed paper page with a tiny drawing of a pickaxe and a robot cloud, rolled at one corner. |

Versión de Navidad de esta sección: chat de Navidad, adjunta el PNG normal y pega «Christmas version of the attached icon; add <adorno>.» con el adorno de la columna Navidad.

## C13 Recompensas, diálogos y avisos que salían sin dibujo

Prioridad: alta, media.

| Archivo | Qué es / uso | Tamaño | Navidad | Prompt (pegar tras el bloque de estilo) |
|---|---|---|---|---|
| `charLumi.png` | Retrato: Lumi (cuevas de amatista) | 1024 × 1024 | no | Icon: portrait bust inside a round golden medallion frame, exactly like the other character portraits (charBujia, charAzadon), blocky toy character: a smiling young scientist with long purple hair, brass goggles on the forehead, a white lab coat over a dark purple shirt, holding a glowing violet crystal. |
| `charNilo.png` | Retrato: Nilo (glaciar) | 1024 × 1024 | no | Icon: portrait bust inside a round golden medallion frame, exactly like the other character portraits (charBujia, charAzadon), blocky toy character: a cheerful mountain guide with blond hair under a red and white wool beanie, a light blue puffy jacket, a red scarf and a small snowflake pin. |
| `charFragua.png` | Retrato: Fragua (volcán) | 1024 × 1024 | no | Icon: portrait bust inside a round golden medallion frame, exactly like the other character portraits (charBujia, charAzadon), blocky toy character: a strong friendly blacksmith with reddish-brown hair, a big moustache, dark goggles on the forehead, a brown leather apron, holding a chunky toy hammer. |
| `charDuna.png` | Retrato: Arqueóloga Duna (desierto) | 1024 × 1024 | no | Icon: portrait bust inside a round golden medallion frame, exactly like the other character portraits (charBujia, charAzadon), blocky toy character: an archaeologist with dark brown hair, a sand-coloured explorer hat, a khaki vest, a teal scarf, holding a rolled treasure map. |
| `charBrisa.png` | Retrato: Pilota Brisa (islas del cielo) | 1024 × 1024 | no | Icon: portrait bust inside a round golden medallion frame, exactly like the other character portraits (charBujia, charAzadon), blocky toy character: a happy aviator with long golden hair, a brown leather pilot cap with goggles, a pink jacket, a white flying scarf and a little paper pinwheel. |
| `charChatarron.png` | Retrato: Chatarrón (chatarrería) | 1024 × 1024 | no | Icon: portrait bust inside a round golden medallion frame, exactly like the other character portraits (charBujia, charAzadon), blocky toy character: a big chunky friendly robot made of green and grey scrap panels, a single antenna, round glowing green eyes, holding a wrench. |
| `charVoltio.png` | Retrato: Voltio (tormenta) | 1024 × 1024 | no | Icon: portrait bust inside a round golden medallion frame, exactly like the other character portraits (charBujia, charAzadon), blocky toy character: an eccentric inventor with spiky electric light-blue hair, round glasses, a dark navy coat, holding a small glowing copper coil with tiny sparks. |
| `crateChatarra.png` | Caja de robot: Caja de Chatarra | 1024 × 1024 | sí: `navidad/crateChatarra.png`, lazo | Icon: a closed chunky square crate made of riveted rusty orange-brown metal plates, a golden band across the middle and a small robot-head emblem on the front. |
| `crateEngranajes.png` | Caja de robot: Caja de Engranajes | 1024 × 1024 | sí: `navidad/crateEngranajes.png`, lazo | Icon: a closed chunky square crate made of polished steel-blue metal, golden gears on the corners, a golden band across the middle and a gear emblem on the front. |
| `crateEstelar.png` | Caja de robot: Caja Estelar | 1024 × 1024 | sí: `navidad/crateEstelar.png`, lazo | Icon: a closed chunky square crate in deep violet-blue with tiny star speckles, golden corners, a golden band across the middle and a bright star emblem on the front. |
| `ecoEra.png` | Eco de la Era: moneda de La Estirpe | 1024 × 1024 | no | Icon: a round turquoise glowing crystal token with a spiral shell shape carved in the middle and one soft ring of light around it, golden rim. |
| `lbRobots.png` | Premio del Bloque de la Suerte: Robots a tope (x2) | 1024 × 1024 | no | Icon: two happy little robot heads side by side in a burst of yellow energy, with one big green arrow pointing up behind them. |
| `bossDown.png` | Aviso: jefe derrotado | 1024 × 1024 | no | Icon: a big golden crown with red gems resting on a pile of grey stone cubes, with golden sparkles. |
| `comboX3.png` | Aviso: combo de minerales iguales | 1024 × 1024 | no | Icon: three identical bright blue gems in a triangle joined by a golden curved ribbon of light, with small sparkles. |
| `chargedRock.png` | Aviso: roca cargada y veta misteriosa | 1024 × 1024 | no | Icon: a chunky grey cube rock with glowing electric yellow cracks and two small lightning bolts coming out of it. |
| `meteorRain.png` | Evento: lluvia de meteoritos | 1024 × 1024 | no | Icon: one big round purple-brown meteor with an orange and yellow flame tail falling diagonally, with two tiny meteors behind it. |
| `mechaReady.png` | Aviso: tu mecha está listo | 1024 × 1024 | no | Icon: bust of a friendly chunky yellow and orange mining mecha like a toy excavator, big round miner helmet with a headlamp, one large cyan visor and a drill arm. |
| `mutLluvia.png` | Mutador de la Era: Lluvia de meteoritos | 1024 × 1024 | no | Icon: three golden star coins falling like shooting stars with short orange tails. |
| `mutCosecha.png` | Mutador de la Era: Buena cosecha | 1024 × 1024 | no | Icon: a small wooden basket overflowing with colourful blocky gems, like a vegetable harvest, with one green leaf. |
| `mutIngravidez.png` | Mutador de la Era: Gravedad baja | 1024 × 1024 | no | Icon: a yellow miner boot with a small white wing floating above a little moon rock, with two light-blue curved lines under it. |

Versión de Navidad de esta sección: chat de Navidad, adjunta el PNG normal y pega «Christmas version of the attached icon; add <adorno>.» con el adorno de la columna Navidad.

## D. Minerales, tesoros y premios: ya existen (no repetir)

Las 80 existen en `qa-clasica/assets/icons/minerales/Minerales1-5.png` (estilo pixel-arte) y se ven en el juego. Las rocas en 3D las está mejorando otro hilo. No hace falta versión de Navidad. Solo si quieres rehacerlas todas, avísame y preparo sus prompts.

Piedra, Arcilla, Carbón, Cobre, Oro, Musgorita, Corteza, Esporita, Jade, Seta lunar, Concha, Coral rosa, Aguamarina, Ámbar, Perla gigante, Granito, Hierro, Plata, Malaquita, Diamante, Amatista, Fluorita, Cuarzo, Zafiro, Ópalo, Estaño, Plomo, Pirita, Granate, Oro antiguo, Escarcha, Cobalto, Topacio azul, Platino, Corazón helado, Obsidiana, Azufre, Rubí, Magmita, Corazón de lava, Arenisca, Turquesa, Lapislázuli, Cornalina, Ojo del faraón, Nubita, Peridoto, Cuarzo rosa, Celestita, Pluma solar, Chatarra, Circuitos, Acero negro, Titanio, Chip cuántico, Pizarra, Galvanita, Electrum, Cristal de rayo, Ojo del huracán, regalo, regaloAbierto, rocaEstrella, vale, Engranaje antiguo, Reloj de minero, Fósil de dragón, Corona enterrada, Estrella enterrada, tuerca, completado, brillante, mineralx1, mineralx2, mineralx4, valeTesoro, cofreRobot, calendario, xp, album.

## Resumen por sección

| Sección | Nuevas | De Navidad |
|---|---|---|
| A. Interfaz que ya existe: solo falta la versión de Navidad | 0 | 57 |
| B1 Habilidades | 16 | 0 |
| B2 HUD que falta | 16 | 16 |
| B3 Robots y rareza | 16 | 0 |
| B4 Zonas y mapa | 16 | 0 |
| B5 Premios y colección | 16 | 14 |
| B6 Efectos de celebración | 16 | 0 |
| B7 Marcos y botones | 21 | 0 |
| C1 Viajes y botones grandes | 5 | 4 |
| C2 Minas dentro de la montaña | 19 | 5 |
| C3 Renacer | 9 | 8 |
| C4 Bloque de la Suerte | 24 | 1 |
| C5 Robots de combate, PvE y PvP | 47 | 15 |
| C6 Historia y personajes | 8 | 8 |
| C7 Taladros (los 14) | 14 | 4 |
| C8 La Estirpe (rasgos, talentos y mutadores) | 20 | 0 |
| C9 Avisos nuevos | 10 | 10 |
| C10 Logros | 14 | 0 |
| C11 Mejoras con dibujo propio | 10 | 8 |
| C12 Regiones, mapa y Caja Fuerte | 30 | 4 |
| C13 Recompensas, diálogos y avisos que salían sin dibujo | 20 | 3 |
| D. Minerales, tesoros y premios: ya existen (no repetir) | 0 | 0 |
| **Total** | **347** | **157** |
