# Minas dentro de la montaña, renacer y Bloque de la Suerte · PROPUESTA

19-12-2026 · Fase 1: solo diseño. No se ha tocado el código del juego, el place ni Studio. Todo lo que dice «medido» sale de `tools/economia/partida.py` (código real de `qa-clasica/studio/src`) o de una copia modificada en una carpeta temporal; lo que dice «propuesta» está por construir y por aprobar.

**En una frase.** Cada jugador entra por la boca de su parcela a su mina, baja en montacargas por 12 plantas (una por cada zona actual, con sus mismos 60 minerales, cada vez más raros y más brillantes), al terminar un tramo de plantas puede **renacer** con mejoras permanentes que crecen en cada renacer, y en cualquier planta puede salirle un **Bloque de la Suerte** con premios a la vista y sus probabilidades publicadas.

---

## 0. Lo que ya existe (auditoría)

| Sistema | Dónde | Qué hace hoy | Qué aprovecho |
|---|---|---|---|
| 12 zonas a cielo abierto | `shared/Config/Fields.lua`, `MapZonesSurface`, `MapCaves`, `MapThemes` | 3 regiones de 4 zonas (Superficie, Subsuelo a Y −38, Alturas a Y 42). Cada zona: 5 minerales (pesos 48/27/15/8/2 %), vida = potencia × {4, 8, 14, 30, 80}, valor = vida / 4 (+10 % el legendario), una mecánica propia y 3 encargos. Se abre con la potencia del taladro y los 3 tablones de la anterior (`Formulas.fieldUnlocked`). | **Planta n = zona n.** Mismos minerales, vidas, valores, puertas y tablones. Así la economía medida sigue valiendo y las partidas guardadas no cambian. |
| Mina privada por parcela | `Config/Mine.lua`, `PlotService`, `MapMines` | 8 parcelas en el valle al sur de la plaza; cada una es «una boca de mina excavada en la roca» con un patio de 48 × 48, hasta 14 rocas con `OwnerId` y una galería al fondo. Los robots pican allí (`MinerService`, `Enganche.mineRate`). Mejoras: Nivel, Huecos, Rocas más rápidas, Acompañantes. | La boca de la parcela es la **entrada a la montaña** y el patio pasa a ser el **vestíbulo/taller de robots**. La galería del fondo lleva al montacargas. Las rocas privadas ya tienen dueño (`OwnerId`): la misma regla sirve en las plantas. |
| «Renacer» actual: La Estirpe | `Config/Legacy.lua`, `LegacyService`, `LegacyScene` | Pide el taladro 14 (mediana **7,9 h** de juego activo, perfil medio; **9,6 h** con mala suerte; medido hoy con `partida.py`). Reinicia monedas, taladro, mejoras, zonas, encargos, misiones, mina y robots (salvo uno). Da heredero con rasgo, pieza de taladro, Era más dura (+20 % de dureza, +15 % de valor) y 2 mutadores. | Es una capa de **prestigio** muy buena, pero llega tarde y es compleja. El renacer nuevo va **debajo**: más corto, más frecuente, con mejoras simples. La Estirpe se queda como segunda capa (ver §3.6). |
| Premios al azar gratis | `Config/Drops`, `Config/Veins`, `Config/Treasures`, `VeinService`, `RevealController` | 3 tiradas por roca; vetas misteriosas con «?» (5 % de rocas, seguros de raro y legendario); tesoros con probabilidad fija enseñada en el panel. | El Bloque de la Suerte se monta **sobre VeinService** (misma revelación, mismos seguros guardados), no como sistema aparte. |
| Guardado | `DataService` (clave `player_<UserId>`, bloqueo de sesión, `reconcile` con `defaultData`) | Los campos nuevos de `defaultData` se rellenan solos en partidas viejas. | Solo hay que **añadir** campos con valor por defecto. Nada se renombra ni se borra. |
| Carga por cercanía | Propiedades de Workspace en el rbxl: `StreamingMinRadius` 96, `StreamingTargetRadius` 256 | Cliente al aparecer: 26.548 piezas (servidor 102.143). | Cada planta vive lejos del resto del mapa y de las plantas de los demás, así que solo se carga la tuya. Antes de mover al jugador, `RequestStreamAroundAsync`. |

---

## 1. Arquitectura de la mina interior

### 1.1 Recorrido del jugador

```
Plaza (Bujía, primera roca, VENDER, TALADROS)
  └─ valle de las minas → boca de TU parcela (cartel «Mina de <nombre>»)
       └─ VESTÍBULO (el patio de hoy): robots picando, puesto de mejoras de mina, VENDER, TALADROS
            └─ galería del fondo → MONTACARGAS
                 ├─ Planta 1  · Galería Pedrusca
                 ├─ Planta 2  · Cueva de Setas
                 ├─ …
                 └─ Planta 12 · Núcleo de la Tormenta
```

* **Entrar:** al pisar la galería del fondo del vestíbulo, o con el botón MINAS del HUD, el servidor te baja en el montacargas a la planta que elijas (solo plantas abiertas).
* **Bajar de planta:** cada planta tiene un **rellano** con el montacargas, un puesto VENDER, el tablón de sus 3 encargos y la puerta de la planta siguiente. La puerta se abre con la misma regla de hoy: potencia del taladro y los 3 encargos de esta planta (`Formulas.fieldUnlocked`). Al abrirse, la jaula del montacargas se ilumina y se puede bajar.
* **Viajar entre plantas abiertas:** el montacargas tiene un panel con las plantas abiertas (botones de 44 px como mínimo, cruceta en mando). Así nadie tiene que volver a pie: importante en móvil.
* **Salir:** botón «Subir» del montacargas o MINAS → vestíbulo. Morir o caer te deja en el rellano de tu planta (`MapService.rescueCFrame` como hoy, con un punto de rescate por planta).

### 1.2 Dónde está cada planta (instancia por jugador)

* Las plantas **no se apilan** de verdad bajo el valle: si estuvieran a 60 studs una de otra, con radio 256 se cargarían varias a la vez y las de tus vecinos. Propuesta: cada parcela tiene su **pozo** lejos del mapa, por ejemplo en una rejilla bajo el terreno (Y ≈ −800), con **600 studs entre parcelas** (más que 2 × 256). La sensación de bajar la da el montacargas, no la distancia real.
* **Solo existe tu planta actual.** Al bajar, el servidor clona la plantilla de esa planta (12 plantillas guardadas en `ServerStorage`, hechas una vez en modo Edit) en el sitio de tu pozo y pone las rocas; al irte, la destruye o la guarda en una reserva para reutilizarla. Con 8 jugadores hay como mucho 8 plantas vivas en el servidor.
* **Movimiento seguro:** el montacargas cierra la jaula (1,5 s de animación), el servidor llama a `player:RequestStreamAroundAsync(destino, 5)` (documentación oficial: pide cargar la zona antes de mover al jugador; sin ella puede haber una pausa de carga), luego `PivotTo` al rellano anclado. Los robots que te acompañan viajan contigo (`MinerService` ya los recoloca). Si la carga tarda más de 5 s, el jugador espera en la jaula, nunca cae al vacío.
* **Plantillas:** la carcasa de cada planta (paredes, techo, columnas, decorado) se monta en Edit con **ProceduralModel** (recomendado por Roblox desde 2026 para piezas repetibles: se regenera al cambiar tamaño o atributos), se hornea a una plantilla normal y se guarda. En el juego solo se clona, nunca se genera.
* **Streaming:** la carcasa de la planta es un Model `Atomic` (llega entera de una vez, documentación oficial); las rocas van en una carpeta aparte, normales, porque cambian.

### 1.3 La planta por dentro

* Sala de unos **72 × 72 studs** con techo bajo (16–20 studs), el rellano en un lado y la puerta a la planta siguiente en el opuesto.
* Las rocas salen en **filas de veta**: 4 filas de 6 sitios (24 rocas, algo más que las ~20 de cada zona de hoy). Reaparecen como en las zonas.
* **¡Fila completa!** (propuesta, para dar sentido a la palabra «fila»): si rompes las 6 rocas de una fila antes de que vuelva a salir ninguna, salta un aviso, un sonido y un pequeño premio (10 % del valor de esa fila en monedas, y cuenta como 5 rocas para el seguro del Bloque de la Suerte; ver §4). Barato, se entiende en un segundo y anima a picar en orden.
* **Mecánica de la zona → mecánica de la planta.** Ocho se pueden llevar tal cual porque viven en la roca: racha (1), esporas (2), dinamita (4), punto débil (5), hielo (7), tormenta de arena (9), combos (11) y rayo (12). Cuatro dependen del terreno abierto y hay que rehacerlas: marea (3) → «filtraciones» que dejan perlas en el suelo; vagoneta (6) → una vagoneta que cruza la planta por raíles; géiseres (8) → fumarolas; roca gigante compartida (10) → geoda gigante que puedes romper solo o con amigos invitados (fase 5). Mientras no estén, su tercer encargo pasa a «Completa N filas».

### 1.4 Encaje con lo que hacen otros hilos

* **Botones TALADROS / MINAS / VENDER (hilo de interfaces):** no los toco. La propuesta solo pide que el servidor tenga un punto de entrada, por ejemplo `MineService.travel(player, destino)`, con destinos `"vestibulo"`, `"planta", n` y `"vender"`; el servidor valida (planta abierta, no está en combate ni en un viaje) y mueve. Dentro de la mina, VENDER lleva al puesto del rellano de tu planta (está a pocos pasos) y TALADROS al quiosco del vestíbulo o a la plaza.
* **Mapa (hilo de mapa):** el valle y las 8 bocas ya existen. Habría que reservar la rejilla de pozos bajo el mapa y añadir el montacargas al fondo de cada galería. Nada de esto se toca hasta aprobar.
* **Tutorial de Bujía:** sin cambios en los primeros 2 minutos (cantera de la plaza, primera venta, Taladro de mano, ver §5.3).

---

## 2. Plantas, minerales, rareza y estilo

### 2.1 Tabla de plantas

Las plantas reutilizan los 60 minerales y sus números (vida, valor, pesos) de `Fields.lua`; solo cambia el nombre del sitio. Rareza por roca: común 48 %, poco común 27 %, raro 15 %, épico 8 %, legendario 2 %. Valor = monedas por mineral antes de multiplicadores (común a legendario).

| Planta | Nombre propuesto (zona de origen) | Potencia | Comunes y poco comunes | Épico | Legendario | Valor | Mecánica |
|---|---|---|---|---|---|---|---|
| 1 | Galería Pedrusca (Pradera Pedrusca) | 1 | Piedra, Arcilla, Carbón | Cobre | **Oro** | 1 a 22 | racha |
| 2 | Cueva de Setas (Bosque de Setas) | 3 | Musgorita, Corteza, Esporita | Jade | **Seta lunar** | 3 a 66 | esporas |
| 3 | Gruta de Coral (Playa de Coral) | 8 | Concha, Coral rosa, Aguamarina | Ámbar | **Perla gigante** | 8 a 176 | filtraciones |
| 4 | Cantera Honda (Cantera Vieja) | 20 | Granito, Hierro, Plata | Malaquita | **Diamante** | 20 a 440 | dinamita |
| 5 | Caverna de Cristal (Cueva de Cristal) | 50 | Amatista, Fluorita, Cuarzo | Zafiro | **Ópalo** | 50 a 1,1 k | punto débil |
| 6 | Mina Abandonada | 130 | Estaño, Plomo, Pirita | Granate | **Oro antiguo** | 130 a 2,9 k | vagoneta |
| 7 | Gruta Helada | 330 | Escarcha, Cobalto, Topacio azul | Platino | **Corazón helado** | 330 a 7,3 k | hielo |
| 8 | Cámara de Magma (Volcán Burbujeante) | 850 | Obsidiana, Azufre, Rubí | Magmita | **Corazón de lava** | 850 a 18,7 k | fumarolas |
| 9 | Tumba del Faraón (Desierto de Ruinas) | 2.200 | Arenisca, Turquesa, Lapislázuli | Cornalina | **Ojo del faraón** | 2,2 k a 48,4 k | tormenta de arena |
| 10 | Cielo Hueco (Islas Flotantes) | 5.600 | Nubita, Peridoto, Cuarzo rosa | Celestita | **Pluma solar** | 5,6 k a 123 k | geoda gigante |
| 11 | Fábrica Enterrada (Chatarrería) | 14.500 | Chatarra, Circuitos, Acero negro | Titanio | **Chip cuántico** | 14,5 k a 319 k | combos |
| 12 | Núcleo de la Tormenta (Cumbre) | 37.000 | Pizarra, Galvanita, Electrum | Cristal de rayo | **Ojo del huracán** | 37 k a 814 k | rayo |

«Más raro al bajar» se consigue con tres cosas que no cambian la economía: cada planta tiene minerales nuevos que valen unas 2,6 veces más; desde la planta 5 los épicos y legendarios brillan; y el Bloque de la Suerte sale algo más a menudo cuanto más hondo (§4). No propongo subir el 2 % de legendarios en plantas hondas: los encargos «ore» y el ritmo medido dependen de esos pesos.

### 2.2 Estilo visual por tramo y por planta

Tres tramos de cuatro plantas, como las tres regiones de hoy. Cada tramo cambia la luz; cada planta, la paleta (la de su zona en `Fields.lua`: `ground`, `accent`, `stone`), una silueta que se reconoce de lejos y una sola partícula de ambiente.

| Tramo | Plantas | Luz y ambiente | Exclusividad |
|---|---|---|---|
| **Galerías** | 1–4 | Cálida y clara: haces de luz que bajan por grietas (piezas Neon semitransparentes, sin luces reales), niebla suave beige. | Solo el legendario brilla (material Neon en la mena). |
| **Cavernas** | 5–8 | Oscura y saturada: la luz sale de los minerales y del decorado (cristales, lava, hielo). Niebla de color. | Épicos y legendarios con mena Neon; el legendario con una luz puntual de alcance 8 y un pulso lento. |
| **Abismo** | 9–12 | Casi negra con neones: oro de tumba, cielo de nubes bajo el suelo, circuitos, rayos. | Raros, épicos y legendarios brillan; el legendario tiene silueta propia (aro flotante) y partículas propias; destello de rayo en la planta 12. |

| Planta | Silueta reconocible | Partícula de ambiente (una por planta) |
|---|---|---|
| 1 Galería Pedrusca | Vigas de madera y carretillas, luz de día entrando por un pozo | Polvo dorado en los haces |
| 2 Cueva de Setas | Setas gigantes que salen de las paredes | Esporas rosas flotando |
| 3 Gruta de Coral | Charcas de agua turquesa y corales en el techo | Burbujas subiendo |
| 4 Cantera Honda | Grúa de madera y bloques cortados en escalera | Chispas al picar cerca de la grúa |
| 5 Caverna de Cristal | Racimos de cristal lila que dan la luz | Destellos lilas |
| 6 Mina Abandonada | Raíles, farolillos colgados y una vagoneta | Polvo cayendo del techo |
| 7 Gruta Helada | Estalactitas de hielo y suelo que refleja | Copos lentos |
| 8 Cámara de Magma | Río de lava (losa Neon) bajo pasarelas | Ascuas subiendo |
| 9 Tumba del Faraón | Columnas con jeroglíficos y sarcófago dorado | Arena en remolino |
| 10 Cielo Hueco | Islas de roca colgando sobre un mar de nubes | Plumas de luz |
| 11 Fábrica Enterrada | Robots desguazados y cintas transportadoras | Chispas verdes de circuitos |
| 12 Núcleo de la Tormenta | Pararrayos y una esfera de tormenta en el centro | Pequeños rayos (cada 8–12 s) |

Al entrar en una planta, el cliente cambia su ambiente local (tinte, niebla, luz ambiental), igual que hoy hace el ambiente por región en el mundo abierto. La primera vez que llegas a una planta: cartel grande con su nombre, música de la planta y un «¡Nueva planta!» en el chat del servidor.

### 2.3 Presupuesto para móvil (por planta)

| Concepto | Tope propuesto |
|---|---|
| Piezas de la carcasa y el decorado | 1.500 |
| Rocas | 24 × unas 15 piezas = ~360 |
| Luces puntuales | 6 como mucho, sin sombras; el resto del brillo, con material Neon |
| Partículas | 1 emisor de ambiente (≤ 10 por segundo) + el Bloque de la Suerte (≤ 6 por segundo) + los golpes que ya existen |
| Highlight | ninguno fijo (Roblox enseña como mucho 255 a la vez y cuenta también los apagados) |
| Sombras | solo las rocas y el jugador |

Como solo se carga tu planta, el cliente tendría unas 2.000 piezas de mina frente a las 26.548 de hoy al aparecer en la plaza. El servidor, con 8 plantas vivas, unas 15.000 más (hoy tiene 102.143). Hay que medirlo en Studio en la fase 2 con el simulador de dispositivos y, sobre todo, en un móvil real.

---

## 3. Renacer

### 3.1 Qué es «toda una fila» (decisión 1)

El mensaje admite tres lecturas. Las pongo con números:

| Lectura | Primer renacer (perfil medio, medido) | Problema |
|---|---|---|
| **A. Un tramo de plantas** (recomendada): el primer renacer al terminar la planta 4, el segundo al terminar la 8 y del tercero en adelante al terminar la 12. Cada renacer pide un tramo más. | **38 min** | Ninguno grave. Es el ritmo habitual del género (requisito que crece en cada renacer). |
| B. La mina entera (las 12 plantas) cada vez | **4 a 5 h** (planta 12 a las 4,0 h; taladro 13 a las 4,9 h) | El primer renacer llega tarde: muchos jugadores lo dejan antes de verlo. |
| C. Una fila de rocas dentro de una planta | segundos | Sería un renacer cada pocos minutos: reinicio sin sentido y economía rota. Por eso propongo «¡Fila completa!» como premio pequeño (§1.3), no como renacer. |

### 3.2 Qué se reinicia y qué se conserva

| Se reinicia | Se conserva |
|---|---|
| Monedas | Robots y sus niveles, almacén |
| Taladro (vuelves al Taladrito) | Nivel de jugador y experiencia (+2 % de potencia por nivel) |
| Mejoras del taladro (Potencia, Velocidad, Mochila, Suerte) | Robodéx, vales, tuercas |
| Plantas abiertas (`zones` vuelve a 1) | Álbum de raros, tesoros encontrados, cofres ya abiertos |
| Encargos de los tablones de cada planta (se vuelven a cobrar) | Misiones de personajes y cadena de Bujía (el tutorial no se repite) |
| | Mejoras de la mina (nivel, huecos, rocas más rápidas, acompañantes) |
| | Pases, compras con Robux, aspectos de broca |
| | Todo lo del Bloque de la Suerte y su seguro; la Estirpe entera |

La mochila no se pierde: el botón de renacer pide venderla antes («Vende tu mochila antes de renacer») y no deja seguir si no está vacía.

### 3.3 Mejoras que da cada renacer

Tres partes, para que cada renacer se note más que el anterior sin disparar los números (la tercera sale de la simulación del §5.1):

1. **Bonificación automática al vender: +50 % por renacer**, sumada (renacer 1 = ×1,5; 2 = ×2; 3 = ×2,5; 10 = ×6). Solo en la venta, no en los tablones ni en los robots: así la mitad de los ingresos queda fuera y la inflación es más lenta. Es la misma forma que recomienda la bóveda (+0,5 por renacer).
2. **Puntos de renacer: el renacer k da k puntos** (1, 2, 3, 4…; acumulados 1, 3, 6, 10…). Se gastan en el **Taller del Renacer** del vestíbulo, 1 punto por nivel:

| Mejora | Efecto por nivel | Tope | Nota |
|---|---|---|---|
| Taladro veloz | +15 % golpes por segundo | 10 | Lo que más se nota: «pico más rápido» |
| Brazo fuerte | +10 % de daño por golpe | 10 | No abre plantas: las puertas miran la potencia del taladro sin ayudas (`basePower`) |
| Mochila grande | +25 % de capacidad | 8 | Menos viajes a vender |
| Buen vendedor | +10 % al vender | 10 | Se suma a la bonificación automática |
| Olfato de la suerte | Bloques de la Suerte un 5 % más frecuentes | 5 | Solo se gana jugando; ningún pase lo toca |

3. **«Ya conoces la planta»:** en las plantas que ya terminaste en una vida anterior, el primer nivel de sus 3 encargos pide la mitad. Es lo que hace que la segunda vida vaya de verdad más rápido (§5.1). Se guarda en `rebirth.best` (planta más honda terminada alguna vez).

Además, recompensas que se ven: rótulo «Renacido ×N» sobre la cabeza (junto al linaje de la Estirpe), y un aspecto de broca en los renaceres 1, 3, 5 y 10.

Reglas del género que aplico (nota de la bóveda *Rebirth and Prestige System End to End* y *Genre Playbook - Simulators*): las fórmulas en un solo módulo compartido por servidor y cliente (`Config/Rebirth`), pantalla de «ahora / después» antes de confirmar (lo que se pierde en rojo), reinicio sin pausas entre la comprobación y el cambio, guardado inmediato después, y un momento visible (efecto y sonido para todo el servidor).

### 3.4 Coste

Sin coste en monedas: el requisito es el tramo de plantas. Las monedas se pierden de todas formas, así que cobrar no añade nada y obliga a explicar otra cifra.

### 3.5 Partidas guardadas

Campos nuevos en `DataService.defaultData` (los rellena `reconcile` en las partidas viejas, sin tocar lo demás):

```lua
rebirth = { count = 0, points = 0, perks = { Speed = 0, Power = 0, Backpack = 0, Sell = 0, Lucky = 0 }, best = 0, at = 0 },
lucky = { since = 0, opened = 0, owned = {}, pending = {} }, -- Bloque de la Suerte (§4)
```

* `zones` sigue siendo «la planta más honda abierta»: una partida con 7 zonas abiertas entra con las plantas 1 a 7 abiertas y sus tablones como estaban. **Nadie pierde nada.**
* Una partida vieja que ya pasó de la planta 4 puede renacer en cuanto entre (cumple el requisito del primero).
* La Estirpe no cambia: quien esté en la Era 2 sigue en la Era 2.
* Propuesta de la nota *Data Schema Design and Migrations*: añadir `schema = 2` y un paso de migración vacío, para tener dónde colgar cambios futuros. La clave del DataStore (`player_<UserId>`) no cambia.

### 3.6 Renacer y Estirpe

Propuesta (si no dices nada, se hace así): el renacer es la capa corta y la Estirpe la larga. La Estirpe sigue pidiendo el taladro 14 y se enseña a partir del renacer 3. Al pasar el relevo se conservan los renaceres y sus mejoras. La dureza de cada Era (+20 %) compensa la bonificación de venta acumulada, que en renaceres altos haría triviales las primeras plantas. No toco el código de la Estirpe en esta propuesta.

---

## 4. Bloque de la Suerte

Un mineral especial que **puede** salir al picar en cualquier planta. No está asegurado, el jugador sabe que existe y ve qué puede tocarle.

### 4.1 Cómo sale y cómo se ve

* **Probabilidad por roca nueva:** 1 de cada `200 − 7 × (planta − 1)`: 1/200 en la planta 1, 1/165 en la 6, 1/123 en la 12. Con el Olfato de la suerte al 5, un 25 % más a menudo.
* **Seguro:** si llevas 500 rocas sin ninguno, la siguiente roca que aparezca en tu planta lo es. El contador (`lucky.since`) se guarda con la partida.
* **Cómo se ve:** cubo con un «?» en cada cara que **cambia de color** poco a poco (arcoíris), con una luz puntual que cambia con él y chispas (6 por segundo). La animación es del cliente; el servidor solo marca la roca. Más grande que una roca normal y con un sonido propio al aparecer.
* **Aviso:** al aparecer en tu planta, «¡Ha salido un Bloque de la Suerte!» y una flecha en el borde de la pantalla si no lo ves.
* **Lo rompe solo el jugador** (los robots lo rodean). Aguanta como un épico de esa planta.
* En el rellano, un cartel «Bloque de la Suerte: 1 de cada 165 rocas en esta planta · seguro a las 500» y un botón **«Premios y probabilidades»** con todos los premios y su % exacto, que suman 100 %.

### 4.2 Tabla de premios (configurable; decisión 3)

Se lee de un único `Config/LuckyBlock.lua`: el servidor tira con esa tabla y la pantalla enseña esa misma tabla. Propuesta para empezar:

| Premio | Probabilidad | Qué da |
|---|---|---|
| Saco de monedas | 40 % | 1 minuto de ingreso medio de esa planta (potencia de la planta × 100 × tu multiplicador; la misma medida que usan los tesoros: ~1,7 × potencia por segundo) |
| Lluvia de menas | 25 % | 10 minerales raros o épicos de esa planta a la mochila (sin ocupar sitio) |
| Turbo de picar | 15 % | +50 % de golpes por segundo durante 3 minutos (ganado jugando) |
| Tuercas y vale | 10 % | 20 tuercas y 1 vale de cápsula |
| **Mineral prismático** | 7 % | Mineral exclusivo de esa planta, uno por planta (12 en total), que vale 10 veces su legendario y abre un álbum nuevo, «Prismas» |
| **Broca exclusiva** | 2,5 % | Aspecto de broca de arcoíris de ese tramo (3 en total) |
| **Taladro exclusivo «Prisma»** | 0,5 % | Taladro con aspecto propio que da **+10 % de potencia para siempre** sobre el taladro que lleves y no se pierde al renacer |

* **Sin repetidos inútiles:** si ya tienes esa broca o el Taladro Prisma, el premio se cambia por un Mineral prismático y la tabla que ves se actualiza para ti (lo pide Roblox en premios de pago de un solo uso; aquí no es obligatorio, pero es honesto).
* **Sin cobro doble:** cada bloque lleva un id; el premio se apunta en `lucky.pending[id]` y se entrega en el mismo paso, sin pausas. Si algo falla, queda pendiente y se entrega al volver. El mineral que llevas en la mochila no se toca nunca.
* **Nada de pago:** el bloque no se compra, no se venden tiradas ni suerte, y ningún pase cambia su probabilidad (x2 monedas solo dobla las monedas del saco, como cualquier moneda). Según la página oficial de Roblox sobre artículos aleatorios de pago, un premio aleatorio que se gana sin Robux queda fuera de esa norma; aun así se enseñan las probabilidades.
* **Con el renacer:** todo lo que se gana en el bloque se conserva al renacer, y el Olfato de la suerte es una mejora de renacer. Cada «¡Fila completa!» cuenta como 5 rocas para el seguro de 500.
* **Economía (cuenta a mano, sin simular):** el perfil medio rompe unas 9 rocas por minuto (medido en `partida.py`), así que le sale un bloque cada 17 minutos. De media el bloque vale algo más de medio minuto de ingreso: **un 4 % de las monedas**, parecido a las vetas (7 %). Se simula en la fase 4. El Taladro Prisma (1 de cada ~33.000 rocas) es el único que cambia la potencia, y solo +10 %.

---

## 5. Impacto

### 5.1 Economía (medido con el código real)

Base de hoy, `py tools/economia/partida.py --runs 6 --hours 10` (sin cambios en el código):

| Perfil | Planta/zona 5 | Planta/zona 9 | Planta/zona 12 | Taladro 13 | Taladro 14 |
|---|---|---|---|---|---|
| Medio | 37 min | 2,2 h | 4,0 h | 4,9 h | 7,9 h |
| Avanzado | 25 min | 1,5 h | 2,6 h | 3,0 h | 5,1 h |
| Mala suerte | 39 min | 2,7 h | 4,6 h | 5,4 h | 9,6 h |

Para el renacer hice una copia de `studio/src` en una carpeta temporal con el modelo de mejoras (en `Formulas.hitsPerSecond`, `backpackCapacity`, `power` y en la venta de `GameService`) y encadené 4 partidas por perfil, 8 partidas cada una: sin renacer hasta abrir la planta 5; renacer 1 hasta la 9; renacer 2 hasta el taladro 13; renacer 3 hasta el taladro 13 otra vez. El nivel de jugador pasa de una partida a la siguiente. Puntos gastados: renacer 1 = Taladro veloz 1; renacer 2 = veloz 2 + Buen vendedor 1; renacer 3 = veloz 3 + vendedor 2 + mochila 1.

Probé tres versiones del renacer. Perfil medio, minutos hasta abrir la planta 5 en cada vida y duración de cada vida:

| Versión | Planta 5 en la vida 1 / 2 / 3 / 4 | Vida 2 (hasta planta 9) | Vida 3 (hasta taladro 13) | Vida 4 (taladro 13 otra vez) |
|---|---|---|---|---|
| Suave: +10 % de venta por renacer, +10 % de golpes por punto | 38 / 37 / 35 / 34 min | 2,1 h | 4,0 h | 3,5 h |
| Fuerte: +50 % de venta por renacer, +15 % de golpes por punto | 38 / 36 / 34 / 33 min | 1,9 h | 3,1 h | 2,8 h |
| **Fuerte + «Ya conoces la planta»** (la propuesta) | **38 / 25 / 24 / 21 min** | **1,8 h** | **3,0 h** | **2,4 h** |

**Lo que enseña la simulación:** subir el dinero al vender casi no acelera las primeras plantas, porque lo que las abre son los encargos (romper N rocas, conseguir N de un mineral, la mecánica), no las monedas. Por eso la propuesta añade una tercera mejora a cada renacer:

* **«Ya conoces la planta»:** el primer nivel de los 3 encargos de una planta que ya terminaste en una vida anterior pide la mitad. Con eso, repetir lo conocido se nota mucho más rápido (la planta 5 pasa de 38 a 25 minutos en la segunda vida) y lo nuevo cuesta lo normal.

Las cuatro vidas seguidas con la propuesta (8 partidas por perfil, mediana):

| Perfil | Vida 1: planta 5 | Vida 2: planta 9 | Vida 3: taladro 13 | Vida 4: taladro 13 | Total hasta el renacer 3 | Sin renacer hoy: taladro 13 desde cero |
|---|---|---|---|---|---|---|
| Nuevo | 72 min | 6,0 h | 11,3 h | 9,3 h | 18,8 h | no llega en 10 h |
| Medio | 38 min | 1,8 h | 3,0 h | 2,4 h | 5,4 h | 4,9 h |
| Avanzado | 26 min | 70 min | 1,9 h | 1,5 h | 3,5 h | 3,0 h |
| Mala suerte | 39 min | 2,1 h | 3,5 h | 2,9 h | 6,2 h | 5,4 h |

Comparación directa: en la vida 3 el perfil medio llega al taladro 13 en 3,0 h; sin renacer tarda 4,9 h desde cero. Cada vida pide más que la anterior y dura más, salvo la cuarta, que repite la mina entera con más mejoras y tarda un 20 % menos que la tercera: el jugador nota que pica más rápido sin que la mina se vuelva trivial. El perfil «nuevo» (anda despacio y compra sin pensar) es lento ya sin renacer; si se confirma con datos reales, el arreglo es de ritmo general, no del renacer.

**Inflación.** La venta crece en línea (×1,5, ×2, ×2,5…), no se multiplica sobre sí misma, y solo afecta a la mitad de los ingresos (la venta es el 50-58 % de las monedas; los tablones y lo demás no se tocan). En renaceres altos (10 o más) las primeras plantas se harán en minutos; ahí entra la Estirpe con su dureza por Era. Antes de publicar habría que simular hasta el renacer 10.

Archivos de la simulación (temporales, fuera del repositorio): `C:\Users\josem\AppData\Local\Temp\claude\s\775067750793\scratchpad\rb_driver.py` y `rb_C.txt`.

Supuestos y límites: la simulación usa las zonas de hoy (mismos números que las plantas) y el tiempo de andar de cada perfil; en la mina se anda menos (rellano con VENDER a pocos pasos), así que los tiempos reales serán algo más cortos. No modela los robots que se conservan ni el Bloque de la Suerte (un 4 % de las monedas, §4.2). Las misiones de Bujía se repiten en la simulación (en el juego no), lo que adelanta unos segundos el principio. Sin Studio, móvil ni guardado real.

### 5.2 Rendimiento en móvil

Ver §2.3. Riesgo principal: el viaje en montacargas a una planta sin cargar. Se cubre con `RequestStreamAroundAsync` antes de mover, rellano anclado y espera en la jaula. Riesgo secundario: 8 plantas vivas en el servidor; se mide en la fase 2 con 8 jugadores de prueba (Clientes y servidores en Studio).

### 5.3 Tutorial de Bujía

Los primeros 2 minutos no cambian: cantera de la plaza, primera venta (Bujía paga 60), Taladro de mano. Cambia el paso siguiente: en vez de «Ve a la Pradera», Bujía dice «Tu mina te espera» y la guía marca la boca de tu parcela, luego el montacargas y la planta 1. Se cambian textos y destinos de `GuideController`/`Config/Quests`, no la economía. Hay que repetir la medición de la primera vuelta (hoy 139 s hasta el Taladro de mano) y revisar la prueba «Onboarding avisa al tutorial», que ya fallaba antes y es del prototipo excluido.

---

## 6. Plan por fases

| Fase | Qué | Cómo se prueba | Riesgos |
|---|---|---|---|
| 0 | Esta propuesta y tus 3 decisiones | — | — |
| 1 | **Prototipo de la planta 1** en una copia local: rejilla de pozos, plantilla de la planta 1, montacargas (vestíbulo ↔ planta 1), rocas privadas con `OwnerId`, VENDER y tablón en el rellano, viaje validado en el servidor | Pruebas Luau sin Studio (entrar sin planta abierta, vender en el rellano, dos jugadores no ven ni pican la mina del otro). En Studio: Play en PC y móvil simulado, y 2 jugadores con Clientes y servidores | Pelea por el turno de Studio con el hilo de mapa; caída al llegar si no carga |
| 2 | **Las 12 plantas**: plantillas por tramo, estilo, ocho mecánicas llevadas tal cual y cuatro rehechas (o su encargo cambiado por «Completa N filas»), Bujía apunta a la mina, «¡Fila completa!» | `partida.py` con el paseo de la mina; medidor de piezas por planta; móvil real | Las 4 mecánicas rehechas; tamaño de las plantillas en el rbxl |
| 3 | **Renacer**: `Config/Rebirth`, servicio, Taller del Renacer, pantalla de ahora/después, guardado inmediato | Prueba de migración con partidas viejas (zonas 1, 5, 12, Era 2) sin perder campos; reconexión durante un renacer; `partida.py` con 3 renaceres | Un reinicio a medias si el servidor se cae: el cambio se hace sin pausas y se guarda en el acto |
| 4 | **Bloque de la Suerte**: aparición, animación, revelación, panel de premios, pendientes | Prueba estadística (100.000 tiradas frente a la tabla publicada); prueba de que un fallo de entrega deja el premio pendiente y no cobra dos veces | Tabla que enseña algo distinto a lo que se tira: se evita con una sola fuente |
| 5 | Qué hacer con las zonas abiertas y la Estirpe; analítica (embudo por planta, primer renacer) | Datos de juego real | — |

---

## 7. Las 3 decisiones de josemi

1. **¿Qué es «toda una fila»?** (cuándo se puede renacer)
   * **A (recomendada):** un tramo de 4 plantas que crece en cada renacer: 1.º al terminar la planta 4 (unos 38 min), 2.º la 8, del 3.º en adelante la 12.
   * B: la mina entera cada vez (primer renacer hacia las 4-5 h).
   * C: una fila de rocas (descartada como renacer; queda como premio «¡Fila completa!»).
2. **¿Qué pasa con las 12 zonas a cielo abierto?**
   * **A (recomendada):** se quedan abiertas como **exteriores compartidos** (personajes, combate, mecánicas con más gente) y se abren a la vez que su planta; la progresión principal pasa a la mina. Se decide quitarlas o no con datos de juego.
   * B: se retiran cuando la mina esté lista (menos mapa y menos memoria, pero hay que mover personajes, enemigos y vagonetas).
3. **¿Qué premios lleva el Bloque de la Suerte?** La tabla del §4.2 es una propuesta (monedas, menas, turbo, tuercas y vale, mineral prismático, broca exclusiva y Taladro Prisma +10 %). Dime qué quitas, qué añades y si el taladro exclusivo debe dar potencia o ser solo aspecto.

---

## 8. Fuentes consultadas

* Código: `qa-clasica/studio/src` (Fields, Mine, Minerals, Drops, Veins, Treasures, Legacy, Drills, Upgrades, Products, Skins, Formulas, DataService, PlotService, MapMines, LegacyService, MinerService, Enganche, GameService, SellLogic).
* ESTADO (`studio/docs/ESTADO_DRILLVERSE.md`): radio de carga 96/256 y piezas del cliente.
* Bóveda: *Rebirth and Prestige System End to End* (+0,5 por renacer, módulo de fórmulas compartido, pantalla ahora/después, guardar en el acto, segunda capa), *Genre Playbook - Simulators* (requisito que crece, guardar colecciones, «tokens» para elegir mejoras), *Drop Tables Rarity and Pity Systems* (tablas como datos, una sola fuente), *Paid Random Items and Odds Disclosure in Practice* (porcentajes que suman 100, actualizados por jugador), *Instance Streaming* (Atomic para lo que se toca, `RequestStreamAroundAsync` antes de mover), *Juice on a Budget - Mobile and Low-End*, *Data Schema Design and Migrations* (campo `schema`). Ninguna de las consultadas estaba bloqueada.
* Documentación oficial (19-12-2026): `Player:RequestStreamAroundAsync`, *Instance streaming* (Atomic, radios), `Highlight` (límite de 255), *Paid random items* (los premios ganados sin Robux quedan fuera) y las buenas prácticas de Roblox de diciembre de 2026 (ProceduralModel para piezas repetibles).
* Descartado: subir la rareza de los legendarios en plantas hondas (rompe encargos y ritmo medido), apilar las plantas de verdad bajo el valle (se cargarían varias a la vez), generar plantas en el juego (se clonan plantillas hechas en Edit), cobrar monedas por renacer.
