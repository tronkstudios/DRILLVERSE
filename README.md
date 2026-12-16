# Drillverse

Juego incremental de Roblox: taladra rocas, vende los minerales, compra mejores
taladros, abre zonas nuevas y monta tu propia mina con robots que pican solos.

## Estado

En desarrollo, sin publicar. Las miniversiones v0.1.N van sumando piezas hasta la **v0.2**; la **v1.0** será
la que se lance al público. Qué trae cada una y qué falta por comprobar: `CHANGELOG.md`.

Pendiente: llevar el estilo natural del mapa a las otras 11 zonas (hechas: plaza, Pradera y minas privadas), subir los sonidos y logos propios,
iconos de minerales, probar en móvil y mando, y dar de alta los productos de Robux.

## Contenido

- Plaza de 280 x 280 con tiendas, puesto de venta, tablones de clasificación y calle de minas privadas.
- 3 regiones a pie con 12 zonas. Cada una tiene 5 minerales (uno raro), una mecánica propia,
  un personaje con misiones, un tablón con 3 encargos que suben de nivel y, desde la segunda, enemigos (menos en Islas Flotantes). La siguiente se abre con potencia y con los encargos hechos.
- 14 taladros, 4 mejoras y álbum de minerales raros (+5 % de monedas cada uno). No hay renacimientos.
- Misiones que dan robots, cajas y tuercas. Los robots tienen rareza, función y nivel.
- Combate: temblores, enemigos por zona, habilidad de cada taladro, choque de taladros y PvP opcional.
- Carretillas para correr más y mechas en la última fase (`docs/README_MECHAS.md`).
- Mina privada mejorable. Los robots pican en ella; con "Mis robots" eliges cuáles te acompañan.
- Clasificaciones globales: monedas ganadas, rocas rotas y enemigos derrotados.
- Premio diario con racha, misiones del día, panel «Top» (servidor, semana y siempre), comercio entre jugadores, códigos y premio por el grupo. Eventos y jefes hechos pero apagados (`docs/RETENCION.md`).
- Robux: robot dorado, nivel de mina, hueco extra y pase x2. Los IDs van en `src/shared/Config/Products.lua`.

Todos los modelos se hacen con piezas desde código (`src/shared/Models.lua`).

## Cómo probarlo

El lugar de trabajo es el place de Roblox Studio; `src/` es su copia en texto.
`Drillverse.rbxlx` es de la versión inicial: está anticuado.
`tools\construir_lugar.ps1` lo regenera desde `src/` (y lo sobrescribe).

- Máximo de jugadores por servidor: 8 (hay 8 minas).
- Para guardar y ver clasificaciones en Studio: Game Settings > Security > Enable Studio Access to API Services.
- El mapa se rehace solo si cambia `MapService.VERSION`.

## Para conectar otros módulos

`MinerService` (robots acompañantes en el combate):

- `getFollowers(player)` -> `{ { id, model, power }, ... }`
- `followerDps(player)` -> daño por segundo de todos los acompañantes
- `setCombatTarget(player, model, onHit)`: van a por ese modelo. `onHit(id, power, model)` es
  opcional y se llama en cada golpe. MinerService no reparte daño. Con `nil`, terminan.
- `setSpectating(player, true, posición)`: semicírculo mirando el choque. `false` para volver.

`GameService`: `damageRock(rock, damage, player)` devuelve `def, value` si la roca se rompe;
`collect`, `addCoins(player, data, amount)`, `sync(player)`, `notify(player, texto)`, `remotes`.

`MapService.MOUNTAIN_ORIGIN`: borde de entrada de la parcela de 960 x 1120, a la altura del suelo
y mirando hacia dentro. El penúltimo taladro es el 13 (potencia 95000).

Rocas: etiqueta `Rock`; atributos `FieldId`, `RockId`, `HP`, `MaxHP`, `Value`, `OwnerId` (mina privada),
`Spot`, `SpawnPos`, `OreColor`, `Height`, `Radius`, `Ice`, `Temp`.
Marcador de Roblox (leaderstats): `Monedas` y `Potencia`. Para el combate: `data.enemiesBeaten`.

## Dónde equilibrar

`src/shared/Config/` y `src/shared/Formulas.lua`.
