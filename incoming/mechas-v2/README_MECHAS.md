# Drillverse · Fase de mechas

Módulos nuevos (no se modifica ningún fichero existente salvo las 4 líneas de arranque).

```
src/shared/Mecha/MechaConfig.lua          equilibrio: mechas, 8 zonas, reglas de combate
src/shared/Mecha/MechaModels.lua          modelos vóxel hechos por código
src/server/Services/MechaService.lua      toda la lógica (servidor autoritativo)
src/server/Services/MechaWorld.lua        terreno gigante, tienda de robots, peana, puertas y colosos
src/client/Controllers/MechaController.lua botón, quick time, cámara y efectos
```

## Integración (4 líneas)

`src/server/init.server.lua`, después de `MonetizationService.start()`:

```lua
local MechaService = require(Services.MechaService)
MechaService.start()
```

`src/client/init.client.lua`, al final:

```lua
local MechaController = require(Controllers.MechaController)
MechaController.start()
```

Depende de lo que ya existe: `DataService.get`, `GameService.addCoins / sync / notify`,
`Formulas.power`, `Config/Drills`, `NumberFormat`. El progreso se guarda en `data.mecha`
(`tier`, `kills`, `broken`, `equipped`, `paint`), que se crea solo: no hay que tocar `DataService`.

## Antes de probar: 3 números en MechaConfig.lua

| Campo | Qué es |
|---|---|
| `UNLOCK_DRILL` | id del taladro que desbloquea los mechas |
| `ENTRY_DRILL_POWER` | potencia base de ese taladro. De aquí sale TODA la vida y las recompensas |
| `MOUNTAIN_ORIGIN` | CFrame del centro del borde de entrada de la parcela, a ras de suelo, mirando hacia dentro |

La parcela de tierra mide 960 de ancho x 1120 de fondo: 160 de base (hangar, taller y
lanzamiento) y detrás las 4 zonas de montaña de 480x480 en cuadrícula 2x2.
`BUILD_GROUND = false` si el mapa ya trae ese suelo. Los 4 asteroides del espacio van
a `SPACE_HEIGHT` (1800) por encima y no necesitan terreno.

## Cómo se juega

1. Con el taladro de entrada tienes gratis el primer mecha. En la **Base de Mechas**, el botón
   **"Llamar al mecha"** (tecla F, Y en mando, o tocar) hace caer tu mecha del cielo y te subes.
2. **Montañas (zonas 101 a 104)**: mantén pulsado sobre una montaña para taladrarla. 1 moneda por
   punto de vida, directa a monedas.
3. **Espacio (201 a 204)**: en la plataforma de lanzamiento, "Llamar al mecha" te sube y despega.
   Cada asteroide tiene plataformas para volver a tierra y para ir al sector siguiente o anterior.
4. El **Taller** (consola junto al hangar) vende el siguiente mecha; cada zona pide el suyo.

### Mechas: diseños y tamaños

Cada mecha combina piezas distintas (`design` en `MechaConfig.lua`): torso fino, normal o ancho;
piernas finas o pesadas; 5 cabezas (aleta, cuernos, corona, ojo único, mentón); 4 hombros
(bloque, pinchos, hombreras anchas, cañones); 4 espaldas (propulsores, alas, aro de neón,
depósitos) y 4 taladros (cono, lanza, giga y doble). Los enemigos usan las mismas piezas con
otras combinaciones, así que hay 8 mechas de jugador y 24 de enemigo, todos diferentes.

| Mecha | Escala | Altura aprox. | Estilo |
|---|---|---|---|
| Chatarrero | 0.45 | 11 studs | pequeño, cabina abierta |
| Rompepiedras | 0.6 | 15 | piernas pesadas, depósitos |
| Titán Carmesí | 0.8 | 20 | cuernos y lanza |
| Coloso Volcánico | 1.1 | 28 | ancho, taladro giga |
| Rompecielos | 1.5 | 38 | alas y cañones |
| Cometa Blanco | 2.1 | 53 | alas, doble taladro |
| Devoraestrellas | 3.0 | 75 | corona, aro de neón, giga |
| Taladro del Fin | 4.2 | 105 | el más grande, doble taladro |

Con el tamaño crecen solos el alcance, la velocidad, el salto y la distancia de cámara. En un
choque entre tamaños distintos, el pequeño salta con los propulsores hasta el taladro del grande.
Los jefes llegan a escala 5 (125 studs). Los objetivos del espacio también son más grandes.

### Habilidades de mecha

Cada mecha tiene la suya (`Config.Abilities`): tecla **R**, **L2** en mando o el botón morado de
la pantalla, que muestra la recarga. Apunta hacia donde mira la cámara. También rompen montañas y
trozos de cielo, y sus medidas crecen con el tamaño del mecha.

| Mecha | Habilidad | Qué hace | Recarga |
|---|---|---|---|
| Chatarrero | 💥 Embestida de Chatarra | carga en línea (x3) | 8 s |
| Rompepiedras | 🌋 Pisotón Sísmico | onda alrededor (x3,5) que aturde | 9 s |
| Titán Carmesí | 🔱 Lanza Espiral | línea larga y fina que lo atraviesa todo (x5) | 9 s |
| Coloso Volcánico | 🔥 Erupción | 4 estallidos alrededor (x2 cada uno) | 11 s |
| Rompecielos | 🎯 Salva de Cañones | dispara a los 6 enemigos más cercanos (x3) | 10 s |
| Cometa Blanco | 🧬 Doble Hélice | embestida ancha que golpea dos veces (x4) | 10 s |
| Devoraestrellas | 🕳️ Agujero Negro | atrae a los enemigos y estalla (x8) | 14 s |
| Taladro del Fin | 🌌 Giga Taladro del Fin | taladro de energía gigante (x12) | 15 s |

Contra un enemigo con 3 veces tu poder solo hacen el 10 % del daño y no lo aturden. No provocan
choque. Si `CombatService` (combate a pie) está en el juego, se enlaza solo: el combate a pie se
apaga mientras vas en el mecha (`setEnabled`) y cada habilidad lanza también su equivalente a pie
(`useAbility`, campo `hook`) con el poder del mecha, para los enemigos pequeños que pille.

### Animaciones y efectos

El cuerpo del mecha ahora gira en la cintura (motor `Waist`): respira en reposo, se balancea al
andar, embiste con el hombro del taladro al golpear, se dobla al recibir y los enemigos se echan
atrás mientras cargan su golpe. Los mechas grandes levantan polvo y hacen temblar la cámara a cada
paso. Golpes con destello, ondas expansivas cuadradas al aterrizar y al romper objetivos, y
explosión en tres tiempos al destruir un mecha.

### Zonas

| Id | Zona | Objetivos | Evento propio |
|---|---|---|---|
| 101 | Cordillera de Titanes | montañas | Montaña de Oro temporal (x6) |
| 102 | Desguace de Gigantes | torres de chatarra | llueve chatarra: esquiva el marco rojo y taladra el satélite |
| 103 | Agujas de Cristal | agujas de cristal | Cristal Arcoíris de 30 s (x9) |
| 104 | Caldera del Fin | volcanes | bombas de lava |
| 201 | Cielo Perforado | trozos de cielo | grieta en el cielo (x6) |
| 202 | Cinturón de Asteroides | planetoides | lluvia de meteoritos |
| 203 | Nebulosa Arcoíris | estrellas | Supernova de 25 s (x12) |
| 204 | Borde del Universo | mezcla | se rompe la realidad |

Cada zona tiene 3 tipos de enemigo, el último un **jefe** (corona, x4 de recompensa, vuelve a los
2 minutos), su color de suelo y, en el espacio, su gravedad y su luz.

### Combate mecha contra mecha (mismas reglas que a pie)

- Clic sobre un mecha enemigo: golpe normal.
- El enemigo avisa antes de golpear: su taladro se pone rojo y, en los últimos 0,35 s, blanco.
  Si atacas en ese momento **los dos atacáis a la vez** y hay **choque con quick time**:
  la cámara hace una pequeña animación hasta la vista de perfil con las dos puntas tocándose y
  entonces empieza. Espacio, A del mando o tocar la pantalla. Cuanto más fuerte es el enemigo,
  más pulsaciones en los mismos 5 s (`Config.clashPresses`).
- Si el enemigo tiene **3 veces tu poder o más**: la cámara no se mueve, 2 s de choque, tu taladro
  se rompe en pedazos, tu mecha revienta y sales eyectado (`Ride.PLAYER_EJECTS = false` para morir).
- Al matar, con golpe normal o con quick time, **atraviesas al enemigo**.
- Mecha enemigo destruido: **asiento eyectable** con cohetes, paracaídas de bloques, cae, y el
  **piloto sale y te sigue atacando a pie**.

## Para otros sistemas

- Remotes propios: `ReplicatedStorage.MechaRemotes.Action` (cliente a servidor) y `.Event`.
- Tags: `Mecha` (todo lo que anda), `MechaEnemy`, `MechaPilot`, `MechaTarget`, `MechaPad`.
- Objetivos: tag `MechaTarget` (no `Rock`, para que ni el taladro a pie ni los mineros AFK los
  piquen) con atributos `FieldId` (id de zona), `RockId`, `HP`, `MaxHP`.
- Piloto eyectado: Model con Humanoid, tag `MechaPilot`, atributos `Power`, `Reward`,
  `OwnerUserId`. Si el combate a pie quiere gestionarlo, que ponga `CombatManaged = true`
  y la IA mínima de aquí lo suelta.
- Señales del servidor: `MechaService.PilotSpawned` (modelo, jugador) y
  `MechaService.MechaDestroyed` (jugador, idEnemigo).
- Nombres de piezas a respetar si se cambian los modelos por otros de Blender: `Base`,
  motores `HipL`, `HipR`, `Waist`, `DrillSpin`, attachment `DrillTip`, submodelo `Drill`.

## Base de mechas, tienda y terreno gigante

`MechaWorld.lua` usa el `MapRelief` del mapa para levantar el terreno de toda la parcela
(960 x 1120) al estilo de la Pradera, pero a escala de mecha: llanuras de 400 studs por
zona, cordilleras escalonadas de 8 en 8 studs entre zonas, pasos de 60 a 68 studs de ancho
con una puerta colosal de 96 de alto en cada uno, pinos de 20 a 36 studs, rocas, chatarra,
cristales y chimeneas de lava. El terreno va 1 stud por encima de la losa de arena de
`MapBuilder` (`GROUND_LIFT = 1`): la losa debe seguir ahí.

- **Tienda de robots**: los 8 mechas a tamaño real en fila, cada uno con cartel y consola
  (ProximityPrompt). Si lo tienes, lo equipa. Si es el siguiente, lo compra (pulsar dos veces).
  El octavo (105 studs) no cabe y está de pie sobre una roca en el mar, fuera de la parcela.
- **Peana "TU MECHA"** justo enfrente: ahí está siempre tu mecha equipado, con tu pintura,
  respirando y girando el taladro. Lo dibuja cada cliente, así cada uno ve el suyo.
- **Embarque**: botón "Subir a tu mecha" en la peana. Un rayo te sube a la cabina mientras la
  cámara rodea al mecha desde el suelo, destello en el pecho, plano corto, propulsores y golpe.
- **Cabina de pintura**: 8 pinturas (`Config.Paints`), gratis, se guardan.
- **Colosos de fondo** (fuera de la parcela, sobre el mar): taladro ancestral de 280 studs,
  un mecha caído a escala 9, agujas de cristal y un supervolcán.

### Cómo se consigue la escala de galaxias

Roblox no deja hacer un robot del tamaño de una galaxia de verdad, así que el robot crece
hasta 105 studs y **lo que encoge es el mundo**: en los sectores 203 y 204 el suelo es
cristal sobre el vacío, lo que taladras son planetas, estrellas, sistemas solares, galaxias
y universos burbuja en miniatura, la cámara abre el campo de visión (80 y 86) y cada sector
lo enmarcan cuatro pilares de 400 studs y un anillo de bloques (`MechaWorld.skyFrame`).

## Vuelo (solo en el mundo abierto)

Un mecha solo puede volar si el jugador tiene `player:SetAttribute("OpenWorld", true)` (la misma
marca que usa el PvP del combate a pie) o si `MechaService.flightCheck(player)` devuelve `true`.

- En el place del mundo abierto se arranca con `MechaService.startOpenWorld()` en vez de `start()`:
  mismos remotos y reglas, pero sin construir la base ni las zonas. El cliente es el mismo
  (`MechaController.start()`).
- Botón 🤖 `[H]`: llama al mecha donde estés (cae del cielo) o lo guarda. Botón 🚀 `[G]` / L1: despegar y aterrizar.
- Controles en el aire: vas hacia donde mira la cámara. W/S, A/D, Espacio sube, Ctrl o C baja, Mayús turbo.
- Efectos: fuego de cubos por las toberas (más largo cuanto más rápido), estelas de luz, piernas hacia
  atrás, el cuerpo se inclina y alabea, la cámara abre el campo de visión, líneas de velocidad y un
  anillo de choque al meter el turbo. Lo ven todos los jugadores (atributo `Flying` del modelo).
- Ajustes: `Ride.FLY_SPEED` y `Ride.FLY_BOOST` en `MechaConfig.lua`.

## Fusión de mechas (dos jugadores)

Con dos mechas cerca aparece el botón 🤝 `[B]` / R1. Uno invita, el otro acepta con el mismo botón.

- El mecha del segundo despega, cae en picado sobre el del primero y aparece uno nuevo más grande
  (x1,25 sobre el mayor, tope 5,2): cuerpo del más fuerte, colores y piezas del otro, doble taladro,
  halo y aura en espiral. Vale con cualquier pareja de tamaños.
- **El dueño del mecha más fuerte mueve (y vuela). El otro lleva los ataques y la habilidad.** En el
  choque de taladros pueden pulsar los dos.
- Poder: la suma de los dos x1,15 (`Config.Fusion`). Las monedas de lo que rompáis las cobran los dos.
- El mismo botón (✂️) separa. Si el mecha cae, los dos salen. Si el artillero muere o se va, el piloto
  vuelve a su mecha normal.
- Contra jugadores a pie usa `CombatService.canPvp` / `pvpKill` si existen.

El mecha definitivo (Taladro del Fin) lleva también el aura de doble espiral (`aura = true`).
Todos los diseños son originales.

## Estado

Compila limpio con `luau-compile` y `luau-lsp analyze` (definiciones de Roblox). **No se ha
ejecutado en Studio**: falta la prueba en vivo, sobre todo alturas (cabina, HipHeight con
avatares R6 y con los mechas más grandes, que usan un HipHeight muy alto), la alineación de los taladros en el choque y el ritmo de precios.

## Subir al mecha (trepar, sentarse y girar la llave)

- El servidor ancla al piloto, lanza `Climb` a todos los clientes y espera `climb + key` segundos
  (entre 4,7 y 6,5 según el tamaño del mecha) antes de montar el mecha de verdad.
- Cada cliente mueve al piloto en su pantalla (`events.Climb` en MechaController): corre al pie,
  trepa por pierna y pecho mano sobre mano, entra por la boca abierta (motor `Jaw`), la
  mandíbula se cierra, se sienta y gira la llave; se encienden ojos, pecho y rodillas. Las articulaciones van por `Motor6D.Transform`, sin animaciones subidas a Roblox.
  Con cuerpo R6 solo se mueve el recorrido.
- Mientras trepa hay un mecha parado local (`MechaEsperando`); se borra al llegar el de verdad.
- La cámara sigue al piloto, se acerca a la boca y pasa al interior de la cabina. Efectos:
  vapor, chispas, polvo y temblor; sonidos en `MechaConfig.Sounds` (id 0 = sonido incorporado).

## Caras a ras y emojis

- `MechaModels.mecha` pasa `Settle.fix` antes de soldar y `MechaWorld.settle(carpeta)` lo pasa
  por el escenario (lo llaman `preview()` y `MechaService` al construir el mundo).
- No hay emojis en textos ni botones: iconos de `Shared.Icons` (robot, candado) o palabras.

## Formas de montaña

`STYLES.mountain` admite `shape` o `shapes = { ... }` con: hill, mountain, peak, ridge, mesa, arch.

## Cabina con cara

La cabina es la cabeza del mecha: frente macizo con ojos (`Eye`), dientes y mandíbula
articulada (`Jaw`). A los lados solo hay una rendija de cristal y dentro una luz de consola.

## Combinaciones

- `Config.fusedDef(cuerpo, compañero)`: 64 parejas. La mitad izquierda del modelo es del
  compañero (colores, hombrera y su taladro), más su adorno de cabeza y un emblema.
- Nombre: `Config.fusionName`. Forma de juntarse: `Config.fusionStyle` (backpack, twins, dive),
  según la diferencia de tamaño; servidor y cliente cambian recorrido y efectos.
- Habilidad propia `F<cuerpo>_<compañero>`: el golpe del cuerpo y, medio segundo después, el
  del compañero. El poder es la suma de los dos por `Fusion.POWER_BONUS`.
- El piloto del cuerpo mueve; el compañero lleva taladro, ataque y habilidad.

## Enemigos de la fase de mechas

- Pilotos: bestias propias (`MechaModels.beastHead`, especie por zona en `Config.PilotCrews`):
  jabalí, topo, búho, toro, murciélago, lagarto, lobo y dragón. Se ven por el visor del mecha
  enemigo y, al destruirlo, saltan y siguen peleando a pie. No usan los robots de a pie.
- Piezas solo de enemigos: cabezas tusks / ears / beak, hombros claw / saw, espalda spines,
  taladros fang / maul / needle y cola articulada (`tail = true`).
- Fusión enemiga (`enemyFusion = true` en las zonas 104, 202, 203 y 204; reglas en
  `Config.EnemyFusion`): un mecha con poca vida llama a otro, son invulnerables durante la
  animación (2,6 s + 1 s de pose) y el combinado suma poder y recompensa. Al morir saltan los
  dos pilotos y reaparecen los dos mechas originales.

## Articulaciones

Motor6D por mecha: Waist, HipL/R, KneeL/R, AnkleL/R, ShoulderL/R, ElbowL/R, DrillSpin(2),
WingL/R, Jaw, LeverL/R y, con cola, Tail y TailTip. El cliente las anima por C0.

## Espacio

- Cada sector tiene `size` propio (960, 1280, 1600, 2000) y van en fila con 900 de vacío.
- `MechaWorld.skySector`: suelo en mosaico, borde irregular, estrellas en esfera completa,
  cinturón de rocas y un fondo distinto por sector (planeta azul debajo, gigante con anillos,
  nebulosa con dos soles, agujero negro). `Config.zoneDensity` sube objetivos y enemigos.
- Planetas taladrables: esfera por capas con cinco tipos (rocky, banded, ringed, ice, cratered).

## Rótulos y objetivos con detalle

- `MechaModels.billboard` ya no crea BillboardGui: pinta el texto con SurfaceGui sobre el
  tablero (offset cero) o levanta un cartel con patas apoyado en la pieza. Los BillboardGui
  quedan solo para barras de vida.
- `STYLES.scrap` y `STYLES.volcano` se construyen con `tower` + `facePlate` + `ledges`:
  paneles, rejillas, tuberías, franjas, cajas, bidones y grúa en la chatarra; ríos de lava,
  grietas, rocas, cráter con borde y humo en los volcanes. Comprobado en simulador: 1280
  modelos, 0 solapes y 0 piezas flotando (unas 120 piezas de media).

## Tallas, tienda, obra y peana en tu parcela

- Tallas: Chatarrero XS, Rompepiedras S, Titán Carmesí M, Coloso Volcánico L, Rompecielos y Cometa Blanco XL, Devoraestrellas y Taladro del Fin XXL (`Config.Mechas[i].size`, `Config.SIZES`).
- Solo XL y XXL vuelan (`Config.FLY_SIZES`), en el mundo abierto y dentro de los sectores del espacio, y solo ellos pueden despegar hacia el espacio. Los pequeños van por el suelo y en el mundo abierto se siguen llamando con "Llamar al mecha".
- Tienda: `MechaController.openShop()` abre el escaparate (8 mechas en 3D, talla, poder, precio, Comprar / Equipar / En obra). Las naves de la base de mechas también la abren. Remoto: `MechaRemotes.Action:FireServer("Buy", id)` o `("Equip", id)`.
- Compra con obra: `MechaService.purchase(player, id) -> ok, mensaje` cobra y guarda `data.mechaBuild = { id, start, finish }` (os.time). Una obra a la vez. Duración `Config.BUILD_SECONDS[talla]`: XS 30 s, S 60, M 120, L 240, XL 420, XXL 600. `MechaService.finishBuild(player) -> bool` la termina si ya toca (se llama sola cada 5 s y se puede llamar más veces). Señales: `MechaService.MechaPurchased (player, id, segundos)` y `MechaService.MechaBuilt (player, id)`. Al acabar el mecha es tuyo y se equipa desde la tienda (solo se equipa solo si no tenías ninguno). Solo uno equipado a la vez. `id` es el índice en `Config.Mechas`.
- Peana en tu parcela: `MechaService.setDock(player, cframe)` (pies en el suelo de la parcela) pone ahí tu mecha equipado, que ven todos los jugadores; desde ahí te subes con la animación de trepar, sentarte y girar la llave. `MechaService.clearDock(player)` la quita (obra o salida). Solo el dueño puede usar su peana. Nada de farmeo AFK: solo farmeas conduciendo.
- En los sectores del espacio los mechas enemigos van volando (flotan con las toberas encendidas y pose de vuelo).
- Tienda en la base de mechas: un mostrador "TIENDA DE MECHAS" que abre el menú. Se han quitado las naves con mechas expuestos, el mecha gigante del mar y el coloso caído: ya no se ven robots desde el mapa de farmeo.
- En las parcelas no se dibuja el mecha (los grandes no caben): la peana es invisible y desde ahí te subes. `SHOW_PARCEL_MECHAS` en MechaController lo vuelve a activar.
- XL y XXL: al subirte desde tu parcela, al acabar la animación despegan solos al espacio (`MechaService.launchToSpace`). Destino: `MechaService.spaceDestination(player) -> CFrame` si quien gestiona el mundo abierto lo registra; si no, el primer sector del espacio de este place; si no hay, se queda volando. Señal `MechaService.LaunchedToSpace (player)`.
- Mercado de mechas (`MechaWorld.market`): alrededor del mostrador hay cuatro talleres abiertos (Taller de taladros, Piezas, Motores y blindaje, Hangar de montaje con andamio vacío), una grúa con contenedor, piezas sueltas (brocas, manos, motores, engranajes, palés de blindaje), carros, cajas, bidones, farolas y seis mecánicos de cubos. Ningún mecha expuesto. Comprobado con un simulador: 0 solapes y 0 piezas flotando.

## Espacio mejorado

- Superficie de cada sector (`sectorSurface` en MechaWorld): cráteres con anillo de rocas y fondo brillante, vetas de luz en escalera, campos de cristales, antenas con baliza que parpadea (tag `SpaceBlink`), restos de una estación espacial y rocas flotando encima (tag `SpaceDrift`). Crece con el sector. Devuelve las huellas y los objetivos y enemigos no aparecen encima (margen 50). Simulado en los 4 sectores: 0 solapes.
- Ambiente en el cliente al entrar en un sector: bloom y tinte del sector, polvo estelar alrededor de la cámara, estrellas fugaces cada 1,5 a 4,5 s, balizas parpadeando y rocas flotantes meciéndose. Se quita todo al salir.

## Animación más viva (MechaController.stepRigs)

- Todas las articulaciones van con muelles amortiguados (`spring`): persiguen su pose con inercia y un pequeño rebote; los mechas grandes van más lentos y pesados.
- Al andar: dos bajadas de cuerpo por zancada, carga de peso de pierna a pierna (balanceo lateral), torsión contraria a la zancada y codos que se balancean con retraso.
- Inclinación al acelerar y frenar, y en las curvas el cuerpo se inclina y gira con retraso; la cola se abre hacia fuera.
- Reposo: rodillas algo dobladas, respiración más marcada, cambio de peso lento y soplidos de vapor por las toberas cada pocos segundos.
- Golpe con anticipación, embestida y rebote al volver; aterrizaje con flexión de rodillas.

## Espacio abierto: vuelo libre (sustituye a "Espacio mejorado")

- Los sectores del espacio ya no tienen suelo, borde, plataformas ni decorado de suelo: son espacio abierto con estrellas, planetas de fondo, cinturón de rocas, asteroides sueltos a distintas alturas (tag `SpaceDrift`) y, en los dos últimos, una galaxia muy abajo.
- Se llega volando (`travel(..., airborne = true)` deja el mecha con vuelo libre activo) a la entrada del sector (`padByKey[idDeZona]`, un punto en el aire). En el espacio no se puede dejar de volar; el botón grande pasa a "Volver a tierra" (acción `Return`). Entre sectores se va volando (`Config.inSpace`).
- Si entras en un sector que pide un mecha mejor, te lleva volando a la entrada del último que puedes visitar.
- Planetas a taladrar y enemigos repartidos también en altura. Los enemigos del espacio vuelan en 3D (anclados y movidos por el servidor con tweens cortos), persiguen a tu altura y se inclinan al avanzar. Sus pilotos no saltan en el espacio. Si destrozan tu mecha en el espacio, tras el asiento eyectable vuelves a la base.
- `launchToSpace` deja el mecha volando en el punto de `spaceDestination` (mundo abierto).
- Animación: codos casi estirados (solo se doblan un poco al bracear o cargar), brazo libre que bracea desde el hombro; en vuelo rápido brazo del taladro al frente, el otro atrás y piernas atrás (una recogida); parado en el aire brazos abiertos y piernas colgando que se mecen; alabeo en las curvas y el cuerpo mira hacia donde sube o baja.
- Otros places: `Config.SPACE_MIN_Y` fija desde qué altura es espacio; `MechaService.groundDestination(player) -> CFrame` (pies) es el destino de "Volver a tierra". En el espacio se puede aterrizar y guardar el mecha si hay suelo debajo (una estación), aunque sea zona segura.

## Proporciones y paso

- Mechas pequeños menos cabezones: la cabina tiene que caber el jugador, así que ahora crece el cuerpo. Escalas: Chatarrero 0,8, Rompepiedras 0,9, Titán Carmesí 1,0, Coloso Volcánico 1,2 (los grandes igual). La cabina de los mechas del jugador mide como mínimo 0,92. Los enemigos llevan cabina a la escala de su cuerpo (su piloto bestia crece con él).
- Paso sin pedalear ni patinar: cadencia ligada a la velocidad con tope (más lenta en los grandes) y, a partir de ahí, zancada más larga (amplitud según lo que avanza por ciclo y la longitud de pierna).

## Vista desde tierra y montañas de fondo

- El fondo de cada sector del espacio (estrellas, planetas gigantes, nebulosas, galaxias) va en `FondoDelEspacio` (tag `SpaceBackdrop`); los sectores llevan tag `SkySector` y el cliente los guarda en `ReplicatedStorage.EspacioOculto` mientras no estás en el espacio (`Config.inSpace`). La vista previa de edición no construye el fondo.
- Borde exterior de las zonas de montaña: ladera ancha de altura variable en vez de muro liso; los escalones de roca alternan dos tonos (estratos).
- Montañas gigantes de fondo (`giantPeak`): 11 capas que se estrechan desplazadas, estratos, rocas en las repisas, cima nevada; el supervolcán lleva la lava bajando por las repisas (se quitó la barra de lava vertical que flotaba). Apoyadas en el agua (medio stud bajo el nivel del mar).
