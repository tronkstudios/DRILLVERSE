# PvE y Brainbots · lo que está hecho (19-12-2026)

Implementa la parte PvE de [PROPUESTA.md](PROPUESTA.md) con las respuestas de josemi (7: parodias del estilo brainrot con nombres y diseños propios; 9: PvE primero; 10: PvP nada de momento). **PvP: no se ha tocado.** Escrito en archivos y probado con el doble de Roblox. **No probado en Studio, Play, móvil ni mando.**

## Qué hay

| Pieza | Archivo | Qué hace |
|---|---|---|
| Datos de bichos y campamentos | `studio/src/shared/Config/Pve.lua` | 7 especies (Cangrejito Tuerca, Jabalí Tostador, Abejorro Remache, Tortuga Yunque, Topo Chispas, Seta Petardo, Gallina Bobina), jefe Rey Pinzón, 4 campamentos del Bosque, límites, botín y monedas |
| Brainbots | `studio/src/shared/Config/Brainbots.lua` | 9 robots pilotables (Común a Mítico), 3 modos (Choque, Lejos, Escudo), mejoras 1-5, enganche al almacén |
| Fórmulas | `studio/src/shared/PveFormulas.lua` | guardado por defecto, costes, potencia, monedas por baja, oleadas, botín con seguro |
| Modelos | `studio/src/shared/BrainbotModels.lua`, `EnemyModels.lua` (adornos por especie) | robots de cubos (10-19 piezas, tope 24); bichos con su adorno |
| Servidor | `server/Services/BrainbotService.lua`, `server/Services/PveService.lua` | tienda, pilotar, modos; campamentos que despiertan, cacerías, jefe, botín, volver al punto seguro |
| Combate | `server/Services/CombatService.lua`, `shared/Config/Combat.lua` | explosivo (Fuse), apoyo (escudo a un aliado), como mucho 3 atacantes a la vez, modificador de daño de los Brainbots, especial del Brainbot en R, `despawnEnemy`, evento `BossPhase` |
| Cliente | `client/Controllers/BrainbotController.lua`, `client/Combat/Abilities.lua` | Taller (comprar, mejorar, pilotar), botón MODO (T o cruceta arriba), avisos de botín; la especial usa el efecto de su habilidad base (`fx`) |
| Arranque | `server/init.server.lua`, `client/init.client.lua` | arrancan los dos servicios y el controlador |

## Decisiones

- **Sin perder nada al caer.** Si te derriba un bicho, reapareces en el punto seguro de la región (etiqueta `PveSafeSpawn`) con todo.
- **Nombres propios.** Ningún nombre ni diseño de los brainrot originales: Pumpum Pistón, Cangrejo Martillejo, Tostadora Voladora, Capibarra de Hierro, Brocodrilo Barrenero, Saxofante Turbina, Pingüino Taladrino, Gallo Bobinón Galáctico y Pizzapulpo Supremo. Se parecen en el tono (absurdo, objeto + animal), no en la forma.
- **Nada de pago.** Los Brainbots se compran con monedas; la chatarra y los núcleos solo salen cazando. Sin cajas ni suerte de pago. Las probabilidades del botín se enseñan en el Taller.
- **Picar sigue pagando más.** Cazar a 6 bajas por minuto da el 37-38 % de lo que da picar en cada zona (`py tools/economia/sim_pve.py`).
- **Móvil.** Como mucho 12 bichos despiertos por jugador y 40 por servidor; un campamento solo despierta con alguien a menos de 250 studs y se duerme 30 s después de quedarse solo. 3 atacantes a la vez como mucho.
- **Almacén maestro (otro hilo).** No se toca. `Brainbots.ALMACEN` dice qué módulo y funciones busca (`AlmacenService.countZone` y `takeZone`). Si no existen, las mejoras no piden minerales.

## Para el hilo del mapa (Studio)

- Campamento: pieza o modelo con etiqueta `PveCamp` y atributo `Camp` = `charca`, `madriguera`, `colmena` o `claro` (opcional `Radius`).
- Punto seguro: etiqueta `PveSafeSpawn` y atributo `Region` = `bosque`.
- Taller: pieza con etiqueta `BrainbotTaller` (si no lleva ProximityPrompt, se le crea uno).
- Sin estas piezas no aparece nada y no da error.

## Economía (sim_pve.py, 19-12-2026)

- Una hora cazando: unas 770 de chatarra y 1 núcleo (de 0 a 2).
- Comprar cada Brainbot cuesta de 2 a 7 minutos de picar en su zona; subirlo al máximo, de 3 a 10 minutos de picar, 450 de chatarra (unos 35 min de caza) y 1 núcleo (élite con seguro de 40, o el jefe).
- Comprar y subir los nueve suma unas 1,7 h de picar. Llegar al taladro 14 cuesta 7,9 h en el perfil medio, así que el retraso es de un 20 % como mucho, y solo si lo compras todo.

## Bóveda consultada

- *Enemy Archetype Kit - Fodder, Tank, Ranged, Support and Exploder*: añadidos el explosivo y el apoyo. No aplicados el francotirador ni el invocador, que piden más IA.
- *Squad AI - Attack Tokens, Flanking and Attacker Limits*: fichas de ataque, 3 a la vez; los demás rondan. Descartado el flanqueo coordinado, que cuesta CPU en móvil.
- *Drop Tables Rarity and Pity Systems*: botín en tablas, probabilidades separadas y seguro de núcleo a las 40 élites.

## Pruebas (ejecutadas sin Studio)

- `py tests/luau/qa_correr.py brainbots`: 14 bien (guardado viejo, compra con fuzz, límite de peticiones, mejoras, almacén sí y no, pilotar, modos, mecha y vagoneta, reaparecer, trofeos, guardado entre servidores, 1.500 peticiones al azar, modelos, precios, Taller).
- `py tests/luau/qa_correr.py pve`: 10 bien en `qa_pve` y 6 bien en `qa_combate_pve` (el combate real: el explosivo explota y no paga, si lo derribas antes paga; 3 atacantes como mucho; el escudo del apoyo quita el 60 %; el modificador multiplica y, si falla, no rompe nada; R lanza la especial). Esta prueba encontró un fallo: la Seta Petardo se paraba antes de su alcance y nunca explotaba. Arreglado (`Fuse.range` 7,5).
- Suite completa: solo falla `qa_tutorial`, que ya fallaba antes.

## Falta (en Studio)

1. Poner los campamentos, el punto seguro y el Taller en el Bosque (hilo del mapa).
2. Probar en Play: perseguir, golpes, explosión, escudo, jefe con refuerzos, botín, pilotar y modos.
3. Móvil real y mando: botón MODO, especial, Taller.
4. Ver cómo quedan los modelos de cubos y ajustar la altura al pilotar (`CoreY`).
5. Animar el puñetazo del Brainbot (pieza `Arm`) y el bote al andar: aún no está.
6. Iconos: sección C5 de `docs/prompts-imagenes/LISTA_COMPLETA.md`.
