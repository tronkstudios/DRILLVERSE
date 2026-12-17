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
