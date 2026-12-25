# DRILLVERSE

**[Abrir la versión jugable de Parcelas](parcelas-studio/DRILLVERSE-Parcelas.rbxl)** · [Cómo jugar, conectar Rojo y verificar la copia](parcelas-studio/README.md) · [Banco de sonido de Studio](parcelas-studio/recursos/sonidos/README.md)

**P25 · 25 de diciembre de 2026.** La Plaza conecta con doce zonas. Pica en las cuevas por capas, vende la primera carga y contrata al Minibot. Puedes enviar robots a la mina privada, abrir geodas y ensayar habilidades de meca en la sala de práctica. Los enemigos del mapa están en pausa.

[Guía del jugador](parcelas-studio/JUGAR.md) · [Economía](parcelas-studio/economia-p25/Criterios.md) · [Pruebas y estado del guardado](docs/BITACORA.md)

> Trabaja en una copia de ese lugar. Para sincronizar scripts usa únicamente `parcelas-studio/default.project.json`. El resto de esta página documenta los proyectos históricos de la raíz, que siguen disponibles para consulta.

## Proyectos históricos

**Al retomar el proyecto, empieza por [la guía de entorno](docs/INICIO.md).** En Windows ejecuta `py tools/inicio.py` desde la raíz. En macOS usa `python3 tools/inicio.py`.

Simulador de minería de Roblox. El código de Git se compila en dos lugares. Para recuperar la edición que está en Studio hace falta comparar sus exportaciones actuales. **Evita conectar Rojo al original hasta completar esa comparación.**

[Bitácora de decisiones](docs/BITACORA.md) · [Exportar y comparar con Studio](places/README.md) · [Instrucciones para colaboradores](AGENTS.md)

## Empezar desde una copia limpia

Instala Python 3.10 o posterior y [Rojo 7.7.1](https://github.com/rojo-rbx/rojo/releases/tag/v7.7.1). Desde la raíz ejecuta los siguientes comandos. En Windows también puedes usar py.

```sh
python -m unittest discover -s tests
python tools/places.py
```

Abre localmente builds/default.rbxlx o builds/world.rbxlx en Studio y usa Play. No publiques sobre un lugar existente. Los IDs, permisos y datos persistentes de Roblox se gestionan por separado.

## Estructura de trabajo

| Ruta | Uso |
|---|---|
| src/client, src/server, src/shared | Cliente, servidor y módulos comunes |
| src/world | Lugar de mundo abierto, incluido el taller de mechas |
| default.project.json, world.project.json | Configuraciones de compilación de Rojo |
| syncback.project.json | Extracción aislada mediante la guía de places/ |
| assets/icons, assets/audio, assets/intro, assets/animations | Originales gráficos, sonoros y animaciones |
| models/robots, models/drills, models/buildings | Modelos exportados y revisados |
| maps, places | Mapas exportados y copias históricas |
| tools, tests, docs | Herramientas, pruebas y bitácora |
| studio, incoming, integracion-misiones | Referencias de integración de versiones anteriores |

Los documentos históricos pueden mencionar las rutas anteriores assets/iconos, assets/sounds y studio/docs para los ensayos. Los directorios de recursos sin exportar están reservados. La compilación solo incluye lo mapeado por cada proyecto Rojo.

## Referencia de la versión anterior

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
