# HUD sin solapes (19-12-2026)

Hilo «Arreglar solapes del HUD». Encargo de josemi: «arregla el HUD también, porque he visto que a veces se solapan cosas. Míralo con exactitud».

## Cómo se ha mirado

Prueba nueva `tests/luau/hud_solapes.py`. Monta el HUD entero a la vez con los módulos reales: barra de arriba, tarjeta del objetivo, copos, premios de tiempo, Renacer, encargos de la zona, avisos, herramientas, cartas de recompensa, caja de Bujía, habilidad, botones de combate y mandos táctiles de Roblox. Lo mide en 9 pantallas y 14 situaciones y avisa si dos piezas se pisan o si algo se sale de la pantalla.

- Pantallas: PC 1280x720, PC Studio 1736x752, PC bajo 1096x452, tableta 1024x768, móviles 800x360, 667x375 y 568x320, y verticales 375x667 y 360x800.
- Situaciones: normal, picando, mochila llena con aviso, premio de tiempo (con y sin aviso), Renacer listo (solo y con premio y aviso), enemigo cerca (con y sin aviso), menú abierto, Bujía hablando, recompensas de la roca, Bujía con recompensas y Bujía con enemigo.

Antes de arreglar: 208 bien, 52 mal. Ahora: **260 bien, 0 mal**.

## Qué se solapaba y cómo se ha arreglado

1. **Botón RENACER** (`RenacerController`). Iba suelto arriba en el centro y tapaba la barra de la meta en todas las pantallas. En móvil también tapaba la tarjeta, los recursos y los avisos. Ahora va en la fila de eventos de la columna derecha, junto a los copos.
2. **Premios de tiempo del Bloque de la Suerte** (`SuerteController`). Iban fijos a la derecha y se montaban sobre los copos, la tarjeta, los encargos, los avisos y la habilidad. Ahora van en la misma fila de eventos, uno bajo otro, y solo ocupan sitio si hay alguno activo.
3. **Aviso sobre la habilidad en PC** (`HudLayout`, `ZoneController`). Con premios y Renacer a la vez, el aviso bajaba hasta el botón de «Golpe Sísmico». Ahora el panel de encargos de la zona se encoge para dejar sitio al aviso.
4. **Botones de combate táctiles** (`CombatController`). En móviles apaisados subían hasta la tarjeta del objetivo, los copos y los avisos. En tableta el de atacar tapaba el nombre de la habilidad. Ahora se colocan alrededor del botón de saltar según el tamaño de la pantalla, siempre por encima de las cartas de recompensa. Con un enemigo cerca, los copos y los avisos se apartan de ellos.
5. **Caja de Bujía** (`BujiaDialogue.place`). Tapaba las 3 cartas de recompensa en todas las pantallas, justo en el tutorial. En tableta y móvil también tapaba la habilidad, los botones de combate y los copos. Ahora siempre va por encima de las cartas. Si algo de la derecha la pisa, primero se corre a un lado o se estrecha, y si no cabe, sube. Se recoloca en cada frase y cada medio segundo mientras habla.

## Pruebas

- `hud_solapes.py`: 260 bien, 0 mal, sin avisos del doble.
- `tiendas_ui.py`: 391 bien, 0 mal, igual que antes. Se ha ajustado una línea porque la tira de premios ya no va en su propia ScreenGui.
- `hud_avisos.py`, `hud_inferior.py` (162) y `hud_superior.py` (1008): igual que antes.
- `hud_saldo.py` ya fallaba antes de este cambio con el mismo error («index nil with 'new'», línea 104), y no tiene que ver con esto.
- Todo se ha probado en la nube con el código real y un doble de Roblox. **Sin probar en Play, en móvil real ni con mando.** Hay que instalarlo en Studio cuando josemi o el hilo del mapa lo permitan.

## Bóveda

Se han consultado «06 UI/Phone and Tablet UI» y «06 UI/UI Layouts». Las dos son notas VIP bloqueadas, así que solo se ve el índice. De ahí salen dos decisiones, sin inventar el contenido: dejar libres los mandos táctiles, y colocar las piezas con listas (UIListLayout) en vez de a mano.

## Para deshacer

`docs/hud-solapes/hud-solapes.diff` tiene el cambio completo (`git apply -R`).

## Cómo repetir la prueba

`python tests/luau/hud_solapes.py`. Se necesita `luau` en el PATH.

Opciones:
- `--dump="Bujía + enemigo" --pantalla=568x320` imprime el árbol con las posiciones de esa situación.
- `--todo` lista todas las piezas medidas en cada caso.
