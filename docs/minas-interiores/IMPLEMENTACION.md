# Renacer, plantas, Caja Fuerte y Bloque de la Suerte · implementación (19-12-2026)

Código en `qa-clasica` (rama local `rediseno/ninos-hud-minas-rebirth`), sin commits, sin Studio y sin publicar. Sigue `PROPUESTA.md` de esta carpeta, `docs/regiones/PLAN.md` y las respuestas 1, 3, 6 y 8 de josemi. Todo es dato configurable: nada depende del mapa físico.

## 1. Qué hay

| Pieza | Archivos | Qué hace |
|---|---|---|
| Plantas y regiones | `shared/Config/Plantas.lua` | Planta n = zona n (mismos minerales, encargos y puerta). 3 regiones de 4 minas (Bosque Pedrusco, Valle de las Setas Gigantes, Tierras de la Tormenta), nombre de la montaña (`mina`), de la planta (`name`) y `sitio` = nil para que el mapa ponga su pieza. |
| Renacer | `shared/Config/Rebirth.lua`, `server/Services/RebirthService.lua`, `client/Controllers/RenacerController.lua` | Al terminar cada región (plantas 4, 8 y 12; luego siempre 12). Reinicia monedas, taladro, mejoras, plantas abiertas, encargos y mochila. Conserva robots, mina, nivel, Robodéx, vales, tuercas, álbum, tesoros, premios únicos, Estirpe, compras y la Caja Fuerte. Da +50 % al vender por renacer (sumado: x1,5, x2…), puntos del Taller (el renacer k da k) y «Ya conoces la planta»: el nivel 1 de los encargos de una planta ya terminada pide la mitad. Taller: Taladro veloz, Brazo fuerte, Mochila grande, Buen vendedor, Olfato de la suerte. Pantalla «ahora / después» con lo que se pierde en rojo y lo que se queda en verde, y doble toque para confirmar. |
| Caja Fuerte | `shared/Config/CajaFuerte.lua`, `server/Services/CajaFuerteService.lua`, `client/Controllers/CajaController.lua` | Los robots (mina y escolta) guardan aquí lo que pican, con el valor que antes pagaban. Capacidad: 30 min de lo que pican tus robots, nunca menos de 500 x (1 + nivel de mina). Llena, no guardan más (no se pierde nada) y avisa una vez por minuto. Se vende junto a una puerta de la Caja o junto a cualquier vendedor. Tutorial de 6 pasos (PLAN §5.3) que cierra siempre el servidor. |
| Bloque de la Suerte | `shared/Config/LuckyBlock.lua`, `server/Services/LuckyService.lua`, `client/Controllers/SuerteController.lua` | Solo se gana picando, nunca con Robux. Sale al romper rocas tuyas de las minas, con probabilidad a la vista y seguro. El cliente lo pinta de arcoíris con «¡Rómpelo!» y enseña la tabla y los premios de tiempo activos. |

Cambios en lo que ya había: `Formulas` (potencia, golpes, mochila, venta y encargos con renacer y premios), `GameService` (bloque al picar, venta x renacer, estado con `rebirth`, `sellBonus`, `rebirthReady`, `boosts`, `lucky`, `luckyOneIn`, `caja`; expone `nearSellSpot`), `MinerService` (los robots guardan en la Caja), `DataService` (campos nuevos con valor por defecto), `TravelService` (viaje «Caja»), `LegacyService` (la Estirpe vacía la Caja, porque reinicia las monedas), `MissionService` y `ZoneController` (encargos a la mitad), `Skins` (4 aspectos del bloque), `server/init.server.lua` y `client/init.client.lua`.

## 2. Guardado

Clave `DrillversePlayerData_v2`, sin migración: los campos nuevos entran con `reconcile` y una partida vieja no cambia sus saldos (probado con partidas sin ninguno de los campos).

```
rebirth = { count, points, best, at, perks = { Speed, Power, Backpack, Sell, Lucky } }  -- todo 0
lucky   = { since, opened, waiting, owned = {}, found = {} }
boosts  = {}                  -- [ores|speed|robots] = segundos que quedan (solo bajan jugando)
silo    = { ores = {}, count = 0, sold = 0, tuto = 0 }   -- la Caja Fuerte (nombre de PLAN §9)
```

## 3. Bloque de la Suerte: premios y por qué

Cada cuánto sale: 1 de cada 200 rocas en la planta 1, 7 menos por planta (1 de cada 123 en la 12, nunca menos de 100); el Olfato de la suerte lo hace hasta un 25 % más fácil. Seguro: a las 500 rocas sin bloque sale sí o sí. Uno cada vez. Si sales con uno sin romper, vuelve en la primera roca al entrar (sin pérdida por faltar). Aguanta como el mineral épico de su planta y se rompe aunque la mochila esté llena.

| Premio | Probabilidad | Qué da |
|---|---|---|
| Saco de monedas | 35 % | potencia de la planta x 150 monedas (con tu multiplicador) |
| Lluvia de minerales | 22 % | +50 % de minerales al picar, 20 min jugados |
| Taladro turbo | 15 % | +50 % de golpes por segundo, 10 min jugados |
| Robots a tope | 12 % | tus robots guardan el doble en la Caja Fuerte, 20 min jugados |
| Tuercas y vale | 8 % | 25 tuercas y 1 vale de cápsula |
| Mineral prismático | 6 % | vale 10 veces el legendario de la planta; a la mochila sin ocupar sitio |
| Broca arcoíris | 1,5 % | aspecto único de la región (uno por región) |
| Taladro Prisma | 0,5 % | +10 % de potencia para siempre, también tras renacer |

Un premio único que ya tienes pasa su parte al mineral prismático (la tabla que se ve cambia con él). Los premios de tiempo se suman hasta 60 minutos como mucho y solo cuentan mientras juegas: no hay prisa ni pérdida por irse.

**Cómo lo medí.** `tools/economia/partida.py` con el código real (ahora rompe el bloque en cuanto sale y cuenta sus premios), 20 partidas de 8 h por perfil, con y sin bloque (`--sin-suerte`):

| Perfil | Bloques por hora | Taladro 8, sin → con | Zona 12, sin → con | Monedas directas del bloque |
|---|---|---|---|---|
| nuevo | 2,8 | 5,6 h → 5,3 h (−5 %) | no llega | 1 % |
| medio | 4,2 | 103 → 100 min (−3 %) | 4,0 → 3,9 h (−3 %) | 2 % |
| avanzado | 5,9 | 71 → 68 min (−3 %) | 2,6 → 2,5 h (−4 %); taladro 14: 5,0 → 4,6 h (−8 %) | 1 % |
| mala suerte | 4,2 | 2,1 h → 113 min (−10 %) | 5,0 → 4,5 h (−10 %) | 2 % |

Lectura: un bloque cada 10 a 20 minutos, que se nota (la «Lluvia de minerales» está activa un 23-42 % del tiempo de juego) sin mandar sobre la economía: adelanta la partida entre un 3 y un 10 %. Ayuda más a quien tiene mala suerte con las tiradas, que es lo justo. El objetivo que me puse (6-10 % de los ingresos) se cumple contando los premios de tiempo; solo en monedas directas es 1-2 %. «Robots a tope» apenas se ve en el simulador porque sus jugadores casi no compran robots; con la Caja Fuerte los robots pesan más y este premio valdrá más (vigilar en Play).

## 4. Cadena de renaceres medida

`partida.py --renacer --hours 12`: renace en cuanto puede y gasta los puntos en Buen vendedor, Taladro veloz, Brazo fuerte, Mochila grande y Olfato. Medianas de 20 partidas:

| Perfil | 1.º | 2.º | 3.º | 4.º | 5.º | 6.º |
|---|---|---|---|---|---|---|
| nuevo | 50 min | 4,9 h | — | | | |
| medio | 36 min | 2,2 h | 4,9 h | 7,0 h | 8,9 h | 10,4 h |
| avanzado | 25 min | 91 min | 3,4 h | 4,8 h | 6,0 h | 7,0 h |
| mala suerte | 36 min | 2,4 h | 5,6 h | 7,9 h | 10,1 h | 11,7 h |

Duración de cada vida (medio): 36 min, 1,6 h, 2,7 h y luego 2,1, 1,9, 1,5 y 1,3 h. La propuesta preveía 38 min, 1,9 h, 3,1 h y 2,8 h: cuadra. Desde la cuarta vida cada una es algo más corta (la venta crece en línea); hacia el renacer 10 las plantas saldrán en minutos y ahí entra la Estirpe. Antes de publicar conviene simular hasta el renacer 10 y decidir si el +50 % baja.

## 5. Ganchos para el hilo del mapa

* `CajaFuerteService.bindDoor(pieza, región)`: una por campamento; si la pieza lleva ProximityPrompt, la abre. Sin puertas, usa el mostrador de la parcela del jugador.
* Vender la Caja: junto a una puerta o junto a cualquier puesto ya enlazado con `GameService.bindSellPoint`. La pestaña «Caja Fuerte» del vendedor abre `CajaController.open()`.
* El mapa, al abrirse, llama a `CajaController.mapOpened()` (paso 5 del tutorial; si no, se cierra solo a los 10 s).
* El renacer lleva al jugador a `MapService.spawnCFrame` (campamento del Bosque).
* Viaje nuevo: `Remotes.Viajar` con kind `"Caja"`.
* `Plantas.LIST[n].sitio`: nombre de la pieza o carpeta de cada montaña cuando exista.
* Remotos nuevos: `Renacer` (RF), `Renacido` (RE), `CajaFuerte` (RF), `CajaFuerteTuto` (RE). Carpeta `workspace.BloquesSuerte`.

## 6. Pruebas

* `py tests/luau/qa_correr.py renacer` 9/9, `suerte` 14/14, `caja` 12/12 (nuevas).
* `py tests/luau/qa_correr.py` y `--jugable`: sin fallos nuevos. Fallan `qa_tutorial` (ya fallaba) y `qa_combate_pve` (del hilo de combate, en curso, no toca estos archivos).
* `py tests/luau/tiendas_ui.py` 342/342: las tres ventanas nuevas abren, piden lo que toca, el renacer pide doble toque y todos los botones miden 44 px reales o más en los móviles de la prueba.
* No probado en Play, ni en móvil real, ni con mando, ni con dos jugadores reales, ni con guardado real.

## 7. Decisiones, riesgos y pendientes

* **La Caja se conserva al renacer** (PLAN §9). Riesgo: llevar valor a la vida nueva. Si se nota, `CajaFuerte.KEEP_ON_REBIRTH = false` la vacía al renacer.
* La mina sin conexión (`PremiosService`) sigue pagando monedas; PLAN §5 quiere que también vaya a la Caja. Pendiente.
* Premios de tiempo: solo bajan jugando (sin urgencia falsa). El bloque es gratis, sus probabilidades se ven y el servidor tira.
* Iconos usados que ya existen: `star`, `chestOpen`, `gem`, `coin`, `ore`, `speed`, `robot`, `bag`, `power`, `luck`. Iconos propios que harían falta (lista para generar): bloque de la suerte, Caja Fuerte (puerta), renacer (espiral), Taller del Renacer, Lluvia de minerales, Taladro turbo, Robots a tope, mineral prismático, Broca arcoíris y Taladro Prisma.

## 8. Notas de la bóveda consultadas

* *Rebirth and Prestige System End to End*: un solo módulo de fórmulas para servidor y cliente, comprobar y reiniciar sin ceder el turno y guardar al momento. Aplicado.
* *Tutorial Step Design Patterns - Teach by Doing*: pasos que empiezan cuando pasa algo, los cierra el servidor, objetivos de menos de 8 palabras y un solo foco. Aplicado en la Caja.
* *Drop Tables Rarity and Pity Systems*: tabla como dato, valor esperado medido en pruebas, protección contra repetidos. Aplicado (los únicos que tienes pasan su parte al prisma, prueba estadística de 20.000 tiradas).
