# Misiones, robots y marcos de puertas

Diseño: https://claude.ai/artifact/WrEw4U17x9tYDsWsK5twnD

Todo está hecho sobre la copia de `src/` del PC de las 17:30 del 14 de diciembre. Las rutas
de aquí son las mismas que en `src/`. Compila con `luau-compile` y la lógica de misiones pasa
43 pruebas (`test/`), pero **no se ha ejecutado en Studio**.

## Archivos nuevos (copiar tal cual)

| Archivo | Qué es |
| --- | --- |
| `shared/Config/Quests.lua` | 14 personajes y sus cadenas, Chispa, cajas y tablones por niveles |
| `shared/RobotModels.lua` | 37 modelos de robot nuevos |
| `server/Services/ZoneGates.lua` | Los 12 marcos de puerta, uno por tema |
| `server/Services/QuestNpcs.lua` | Modelo de cada personaje y su ProximityPrompt |
| `client/Controllers/QuestController.lua` | Panel de misiones, diálogos, marcas ! y ?, apertura de cajas |

## Archivos que sustituyen a los de `src/` (revisar si han cambiado desde las 17:30)

| Archivo | Cambio |
| --- | --- |
| `shared/Config/Miners.lua` | 42 robots con zona, rareza y función. Ya no hay `price` ni `power` fijos |
| `shared/Config/Mine.lua` | `TIER_SOFTNESS`/`TIER_VALUE` pasan a `ROCK_HP = 0.25`, `ROCK_VALUE = 0.2` |
| `shared/Formulas.lua` | `basePower` (la que piden las puertas), potencia relativa de robots, tablón por niveles, bonos de función, huecos de misiones |
| `server/Services/DataService.lua` | Campos nuevos: `boardLevels`, `tuercas`, `stored`, `questSlots`, `quests`, `chispa`, `mythics` |
| `server/Services/MissionService.lua` | Reescrito entero |
| `server/Services/GameService.lua` | `tuercas` en el estado; aviso de brillantes y de venta; tienda con `minerPrice`; fuera `UpgradeMiner` (ahora con tuercas); `MissionService.playerLoaded` al entrar |
| `server/Services/MinerService.lua` | Voladores taladran desde arriba; especialistas x3 en su zona; aviso `mine`; guardianes x2 en combate |
| `shared/Models.lua` | `Models.miner` y `MINER_HEIGHT` tiran de `RobotModels` para los nuevos; `Models.isFlyer` |
| `shared/Icons.lua` | Icono `star` |
| `client/Controllers/ZoneController.lua` | Carteles de encargos: tarea exacta, nivel, barra, premio |
| `client/Controllers/SquadController.lua` | Rareza, función, subir con tuercas, almacén y desguace |
| `client/Controllers/HudController.lua` | La tienda solo enseña el común de cada zona abierta y el Robot Dorado |
| `server/init.server.lua`, `client/init.client.lua` | Arrancan `QuestNpcs` y `QuestController` |

## Lo que falta en el mapa (lo hace quien edita el place)

1. **Marcos de puerta.** En `MapBuilder.buildField`, cambiar el bloque "Arco de entrada" (pilares, dintel y cartel) por
   `local title = ZoneGates.build(model, gate, field)` y dejar la barrera igual. En `MapNatural.buildField`, cambiar
   `Props.gate(model, out, 23, field.name)` por `ZoneGates.build(model, out, field)`. El hueco libre es de 22 x 16,6.
2. **Personajes.** Uno por zona junto a su tablón, por ejemplo
   `QuestNpcs.build(model, CFrame.lookAt(P(60, 0, 18), P(70, 0, 18)), id)`, donde `id` es el del personaje cuyo `place`
   es esa zona en `Quests.NPCS`. En la plaza, `Bujia` cerca del punto de aparición y `Chispa` al lado.
3. Subir `MapService.VERSION`.
4. **Combate.** Cuando se derrote un enemigo: `MissionService.event(player, data, "enemies", { amount = 1 })`.

## Números para retocar

- Duración del juego: `Quests.BOARD` (metas y premios) y `Miners.RARITY[*].mult`.
- Cajas: `Quests.CRATES[*].odds`.
- Coste de niveles de robot: `Miners.UPGRADE_BASE` y `UPGRADE_GROWTH`.
- Simulación: `sim/sim2.py`.

## Fase 2: personajes vivos y caja de diálogo

- `src/server/Services/QuestNpcs.lua`: personajes rehechos (85-140 bloques). Cada uno se divide en grupos
  (`LegL`, `LegR`, `Torso`, `Head`, `ArmL`, `ArmR`, `Static`) con el atributo `Pivot`, y el modelo lleva `Root` y `Pose`.
  La API no cambia. Hay que subir `MapService.VERSION` para que el mapa se reconstruya con los nuevos.
- `src/client/Controllers/NpcAnimator.lua` (nuevo): respiran, parpadean, se giran hacia ti, saludan y gesticulan al hablar.
  Se arranca en `init.client.lua` con `NpcAnimator.start()`.
- `src/client/Controllers/QuestController.lua`: caja de diálogo abajo con retrato 3D, pestaña con el nombre, texto letra a letra
  y páginas (clic, toque o Enter). Llama a `Babble.char(voz, letra)` y `Babble.stop()` si existe `Controllers/Babble` (hilo de audio).
- Jefes (hilo de combate): al caer llaman a `MissionService.event(player, data, "boss", { zone = fieldId })`.

## Fase 2: gacha, Robodéx, nivel, monetización y La Estirpe

Todo compila con `luau-compile` y pasan 80 pruebas de lógica (`test/`: `python3 build.py && luau bundle.luau`).
Nada de esto se ha probado dentro de Studio.

### Archivos nuevos (copiar tal cual)

- `src/shared/Tidy.lua`: separa lo justo las caras que parpadean dentro de un modelo. La usan los personajes, las máquinas y el altar.
- `src/shared/Config/Gacha.lua`, `src/server/Services/GachaService.lua`, `src/server/Services/GachaMachines.lua`,
  `src/client/Controllers/GachaController.lua`: cápsulas de robotillos y Robodéx.
- `src/shared/Config/Legacy.lua`, `src/server/Services/LegacyService.lua`, `src/server/Services/LegacyAltar.lua`,
  `src/client/Controllers/LegacyController.lua`: La Estirpe (relevo del taladro).

### Archivos que sustituyen a los de `src/` (son copias de la base con cambios: revisar si la base ha cambiado)

`Config/Miners.lua` (87 robots, rareza PC, mutaciones), `Config/Products.lua`, `RobotModels.lua`, `Models.lua`, `Formulas.lua`,
`DataService.lua` (campos nuevos, se rellenan solos en datos viejos), `MissionService.lua`, `GameService.lua`, `MinerService.lua`,
`MonetizationService.lua`, `SquadController.lua`, `init.server.lua` e `init.client.lua`.

### Lo que falta en el mapa

1. **Máquinas de cápsulas.** `GachaMachines.build(model, cf, capsuleId)` con `capsuleId` 1, 2 y 3. Ocupan 7 x 10,5 x 7.
   La 1 en la plaza; la 2 y la 3 a la entrada de las zonas 5 y 9, o las tres juntas en la plaza.
2. **Altar de la Estirpe.** `LegacyAltar.build(model, cf)` en la plaza. Ocupa 14 x 12,4 x 9, con sitio libre delante.
   La estatua del mentor la pone cada cliente en la peana (solo la ve su dueño), así que los verificadores no la ven.
3. Subir `MapService.VERSION`.
4. Máquinas, altar y personajes pasan mi copia de los dos verificadores (0 flotantes, 0 caras que parpadean) y llevan `Objeto = true`.
   `ZoneGates` y los 45 robots nuevos de `RobotModels` no los he pasado por ellos: si dan avisos, basta llamar a `Tidy.fix(modelo)`.

### Antes de publicar

- Rellenar los ids de `Config/Products.lua` (están a 0): vales x3/x10/x30, pociones de suerte, lote de bienvenida y los pases
  `Luck`, `TripleOpen`, `AutoOpen`, `Vip`, más la suscripción `Club`.
- Normas de objetos aleatorios de pago: los % exactos ya salen en la máquina y en la pantalla antes de tirar. A quien tenga
  `ArePaidRandomItemsRestricted` no se le venden vales ni pociones (si no se puede comprobar, se trata como restringido).
  Hay que marcarlo en el cuestionario de madurez de la experiencia.
- Nunca se venden monedas por Robux.

### Cómo se enlaza

- `init.server.lua`: `GachaService.start(GameService)` y `LegacyService.start(GameService)` después de `GameService.start()`.
- `init.client.lua`: `GachaController.start()` y `LegacyController.start()`.
- `LegacyService.onPassed = function(player, data) ... end` (opcional) por si hay que refrescar la parcela al dar el relevo.
  El servicio ya avisa a `MinersChanged`, sincroniza y recarga el personaje 6 s después (lo que dura la escena).
- Remotes nuevos: `Gacha` (función), `GachaResult`, `GachaAnnounce`, `Legacy` (función), `LegacyPassed`, `LegacyAnnounce`, `LegacyFx`.

### Qué hace el relevo (`LegacyService.reset`)

- Reinicia: monedas, taladro, mejoras, mochila, zonas, encargos, misiones, cofres, álbum, mina y robots.
- Conserva: nivel y experiencia, Robodéx, vales, tuercas, pases, huecos comprados, robots de Robux, el robot del lote de
  bienvenida y un robot reliquia a elegir con su nivel.
- Cada Era: los golpes rinden 1 / (1 + 0,2 x Era), las menas valen +15 % x Era y salen 2 mutadores. No hay tope de Eras.

### Números para retocar

- Gacha: `Gacha.ODDS`, `Gacha.PITY`, `Gacha.PRICE`, `Gacha.LUCK`. Simulación del ritmo: `sim/sim3.py`.
- Nivel: `Formulas.XP_PER_LEVEL`, `LEVEL_BONUS` y `FRIEND_XP` (10 % con un amigo en el servidor).
- Estirpe: `Legacy.ERA_HARDNESS`, `Legacy.ERA_VALUE`, `Legacy.PIECES`, `Legacy.TRAITS`, `Legacy.MUTATORS`.

## Fase 2, añadido del 15 de diciembre: escena del relevo y lo que faltaba de La Estirpe

- `src/client/Controllers/LegacyScene.lua` (nuevo): la escena del relevo, en 3D junto al altar más cercano, en cinco pasos
  con rótulo y puntos de avance (el relevo, el mentor, el equipaje, la pieza, la nueva Era). Se puede saltar. Si no hay altar
  en el mapa se ve sobre fondo oscuro. Al fundir a negro dispara `LegacyReady` y el servidor hace `LoadCharacter`.
- `LegacyService` manda ahora en `LegacyPassed` lo que se pierde (`lost`) y lo que se conserva (`kept`).
- **La sombra del mentor:** `legacy.marks` guarda en qué segundo jugado abriste cada zona. Al dar el relevo, esas marcas pasan
  al antepasado y el heredero cobra `Legacy.raceReward(zona)` por cada zona que abra antes. `MissionService.tryUnlock` llama a
  `MissionService.onZoneOpened`, que pone `LegacyService.start`.
- **Ecos de la Era:** desde la Era 1, 1 de cada 120 rocas da un eco (`Legacy.ECHO_CHANCE`, en `GameService.collect`). En la
  pestaña Linaje se gastan en subir una pieza (`Legacy.echoCost`, acción `Forge`).
- **Rótulo de linaje:** desde la generación 2, todos ven sobre tu cabeza "Nombre · Generación N / Heredero de X".
- Recomendación de mapa: poner el altar en la cumbre de la última zona en vez de en la plaza, como decía el diseño.
- Sin hacer todavía del diseño: misiones propias del mentor, personajes descendientes con cadenas nuevas por Era y comprobar
  con simulación que cada generación dura menos que la anterior.
- 86 pruebas de lógica pasan. La escena no se ha visto en Studio.

## La Estirpe completa según el documento (15 de diciembre, tarde)

- `src/shared/Figures.lua` (nuevo): muñecos de bloques del héroe, el heredero y las estatuas. Lo usan `LegacyScene`,
  `LegacyController` y `LegacyService`.
- **Escena:** el paso 1 ahora es clavar el taladro en la roca, subirse las gafas y lanzárselo al heredero (unos 21 s en total).
- **Paseo de los mentores:** `LegacyService.refreshMentors()` pone en `workspace.Mentores`, a los lados del altar, una estatua
  por cada jugador conectado que ya ha dado un relevo (hasta 16). La ven todos. Necesita unos 35 studs de suelo llano a cada
  lado del altar. El propio jugador ve la suya en la peana del altar.
- **Lecciones del mentor:** `Legacy.LESSONS` (7 por generación) y `Legacy.lessonReward`. Avanzan con `MissionService.onFeed`
  y se ven en la pestaña Linaje.
- **Descendientes:** desde la Era 1 los personajes se llaman "Bujía II", saludan nombrando a tu antepasado, piden un 25 % más
  por Era en lo que se cuenta (`MissionService.goalOf`) y pagan un 50 % más de tuercas por Era.
- **Gravedad baja:** mutador nuevo (`Ingravidez`), lo aplica `LegacyService` al aparecer el personaje.
- **Duración de cada generación** (`sim/sim4.py`, minutos simulados hasta el último taladro, mediana): 229, 184, 158, 143, 130,
  122, 116, 110 en las 8 primeras, y se estabiliza en torno a 80 hacia la generación 30. Los números de Era no han hecho
  falta cambiarlos (`ERA_HARDNESS` 0,2 y `ERA_VALUE` 0,15).
- 100 pruebas de lógica pasan. Nada de La Estirpe se ha visto en Studio.
