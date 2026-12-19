# Robots de combate, PvE y PvP · propuesta (19-12-2026)

Fase 1: investigación y propuesta. **No se ha tocado el juego, ni Studio, ni `main`.** Archivos nuevos en `docs/combate-robots/`: este documento, `sim_brainbots.py` (precios) y `sim_resultado.txt` (su salida). Sin commit.

## Resumen

1. **Josemi tiene razón: hoy el dinero no tiene en qué gastarse.** En la partida simulada con el código real, el 100 % del gasto va a taladros, y los robots mineros dan el 0 % de las monedas. Hace falta un segundo sumidero, y el robot de combate es el ideal.
2. **Gran parte del combate ya existe y no hay que rehacerlo:** combate a pie con 7 tipos de enemigo, élites y jefes; un mundo abierto de 9 biomas (escrito, sin instalar en el place); PvP por zona; y mechas desde el taladro 13. Lo que falta es un **robot de combate desde los primeros minutos** que conecte la granja con la aventura.
3. Propuesta: los **Brainbots**, 9 robots pilotables de cubos con humor absurdo de estilo brainrot, con **nombres y diseños propios** (el meme original está en un pleito en EE. UU.). Se compran con monedas y se mejoran con monedas, **minerales de tu granja** y piezas que solo dan los bichos del PvE.
4. Los robots mineros dejan de pagar monedas y pasan a llenar un **silo de minerales**: los vendes o los gastas en tu Brainbot. Así cada mineral obliga a elegir.
5. **PvE primero** (Pradera Salvaje, cangrejitos y compañía, sin perder nada al caer). **PvP después** y voluntario, en un mundo aparte, con puntos de extracción y un Mercader Celestial. Solo se pierde lo que llevas en la mochila de expedición, nunca el robot ni el banco. Al ganar eliges **perdonar o saquear**.
6. Precios simulados: comprar **todo** el combate en cuanto se abre retrasa el taladro 14 un **+17 %** (de 7,9 a 9,3 h) sin contar lo que paga el PvE. El camino barato, un Brainbot por tramo, lo retrasa un **+4 %**.

Las 5 decisiones para josemi están al final.

---

## 1. Lo que ya hay (para ampliarlo, no duplicarlo)

| Sistema | Estado | Dónde | Qué significa para esta propuesta |
|---|---|---|---|
| Combate a pie: combo, esquiva, guardia, parada, choque, 6 habilidades, Giro | En el place (`CombatService` está en `studio/src`) | `docs/COMBATE.md` | Los Brainbots usan estas mismas reglas y habilidades (`CombatService.useAbility(player, id, origen, dir, potencia)` ya existe para eso) |
| 7 tipos de enemigo (Peón, Enjambre, Embestidor, Tirador, Bruto, Topo, Blindado), élites, jefes, terremotos | En el place | `Config/Combat.lua` (`Rosters`, `Squads`) | El PvE reutiliza la IA. Faltan 2 arquetipos de la bóveda: **explosivo** y **apoyo** |
| PvP solo con `OpenWorld = true` y el botón PvP | En el place | `CombatService.canPvp` | **Riesgo:** al morir pierdes del 0,5 al 30 % de **todas tus monedas** (`pvpDropFraction`). Choca con `DRILLVERSE.md` §4 («al morir, conserva… monedas») |
| Mundo abierto: 9 biomas (Prado Salvaje 1-10 … Valle de Cristal 44-58), campamento seguro, cielo por capas | Escrito, **sin instalar**; es un place aparte | `docs/mundo-abierto/README.md` | Es el mapa del PvE y del PvP. No hace falta otro |
| Mechas (8, de XS a XXL), fusiones, zonas de montaña y espacio | En el place; se abren con el **taladro 13** (unas 4,8 h) | `Mecha/MechaConfig.lua` | Siguen siendo el final del juego. Los Brainbots son el escalón de antes |
| 87 robots mineros, rarezas, Dorado/Arcoíris, niveles con tuercas | En el place, probado en Play | `Config/Miners.lua`, `MinerService` | **Pagan monedas directas** (`addCoins(valor × 4)`), no minerales. En la simulación aportan el **0 %** del ingreso |

Simulación de referencia (perfil medio, código real, `py tools/economia/partida.py --runs 6 --hours 8 --perfil medio`): zona 2 a los 4,9 min, zona 6 a los 51 min, zona 12 a las 4 h y taladro 14 a las 7,9 h. Monedas por minuto: zona 1 172, zona 3 1.305, zona 6 30.692, zona 9 661.748 y zona 12 11 M. Gasto: **taladros 100 %, robots 0 %, mejoras 0 %, mina 0 %.**

---

## 2. Qué funciona en otros juegos

| Juego | Qué copiar | Qué no copiar |
|---|---|---|
| **Steal a Brainrot** (récord de jugadores a la vez en Roblox) | El ingreso se enseña como ritmo («$/s»). Tienda visible para todos que convierte lo raro en una carrera. Riesgo con **temporizador visible** (candado de la base, unos 60 s, +10 s por rebirth). Rebirth que da **más seguridad**, no solo multiplicadores | Robo sin protección para novatos (la propia bóveda lo marca como motivo de abandono). Vender poder sobre otros (bates y objetos para fastidiar). **Personajes de meme sin licencia**: tuvo que quitar a Tung Tung Tung Sahur en septiembre de 2025 |
| **Pet Simulator 99** | El verbo paga en 10 s y el primer premio llega en 2 min. Una moneda a largo plazo y monedas propias por mundo. El rebirth abre funciones. El intercambio se abre tras un hito | Su tienda de suerte de pago |
| **Mining Simulator / Sell Ores** y otros de minería | Mineral, venta, mejora, mascota que multiplica. Las mascotas son a la vez sumidero e ingreso. Uno de ellos guarda **minerales exclusivos para una zona PvP** | Precios de billones sin nada que comprar entre medias |
| **Blox Fruits** | Zona segura al aparecer, con un retardo de 1 s. Servidores privados con modo pacífico o amistoso, en el que no se pierde la recompensa | El fallo de que se pueda atacar en zona segura con el combate todavía abierto |
| **Juegos de extracción** (Tarkov, extracciones de Roblox y la plantilla de LEGO en Fortnite) | Lo que llevas solo es tuyo cuando sales por un punto de extracción. El temporizador y la salida generan tensión. El seguro devuelve parte de lo perdido | La pérdida total del equipo: para un niño de 5 años es motivo para dejar el juego |
| **Idle Miner Tycoon y el diseño de incrementales** | Una segunda moneda que se cambia por una mejora del ritmo de la primera. Productores con relojes distintos para volver a distintas horas | Pagar la moneda principal directamente al productor: la economía se infla |

Conclusión: el bucle que más engancha es **producir, gastar en algo que se ve y arriesgar un poco por algo exclusivo**. A DRILLVERSE le falta el segundo paso (solo hay taladros) y el tercero existe pero está desconectado (el mundo abierto no tiene nada exclusivo que traerse).

---

## 3. El bucle nuevo

```
 PICAR ──> minerales ──┬──> VENDER ──> monedas ──┬──> taladros y mejoras (como ahora)
                       │                         ├──> BRAINBOTS (comprar)
 ROBOTS DE GRANJA ──> silo de minerales ─────────┴──> mejoras de Brainbot (monedas + minerales)
                                                                │
                      PvE: Pradera Salvaje <────────────────────┘  (sin riesgo)
                        └─> chatarra salvaje, núcleos y trofeos ──> mejoras de Brainbot y aspectos
                      PvP: Tierras Celestiales (voluntario)
                        └─> minerales ──> Mercader Celestial ──> piezas celestiales
                              └─> EXTRACCIÓN ──> en la base: piezas legendarias para la granja
```

Cada mineral hace elegir entre venderlo para ir más rápido o guardarlo para el robot. Cada salida al PvE da algo que no se puede comprar. El PvP es el único sitio de lo más exclusivo, y quien no quiera nunca está obligado a entrar.

---

## 4. Robots de granja que dan minerales, no monedas

**Hoy.** `MinerService` paga `GameService.addCoins(player, data, valor × 4)` por roca. Así el robot es otra fuente de monedas, y además casi no se nota (0 %).

**Propuesta.**
- El robot deja los minerales en un **silo de la mina** (`data.silo`, nuevo, `{}` por defecto). La capacidad crece con el nivel de la mina.
- El silo se vende en los **puestos de venta de las minas** (ya existen, probados el 17-12) o se gasta en mejoras de Brainbot. La mina sin conexión de Enganche también llenaría el silo, con el mismo tope del 25 %.
- Objetivo: que los robots den **entre el 10 y el 20 % de los minerales** del jugador activo (la bóveda pone un 15 % de ejemplo), frente al 0 % de ahora. Hay que subir su producción y medirlo con `partida.py`.
- Partidas guardadas: nadie pierde nada, porque el silo empieza vacío y el saldo no cambia.

Ventaja: se cumple lo que pide josemi (minerales, no monedas), el jugador tiene que ir a vender (vuelve a su mina) y el mineral sirve para dos cosas.

---

## 5. Brainbots: robots de combate de cubos

### Cómo se juega

- Se compran en una **nueva tienda del taller** y se pilotan: te subes y el Brainbot pasa a ser tu personaje. Se reutiliza el modo de montar de `MechaService` con una talla «XXS», del tamaño de un personaje un poco grande, para que quepa por los caminos del mapa de granja. También pueden ir **a tu lado sin montar**, ayudando con el `followerDps` que `CombatService` ya sabe leer. Esa es la decisión 1.
- Cada Brainbot tiene **3 botones** y **3 modos**, que es lo que pide josemi con «diferentes modos»:
  - Golpe (toque), Especial (recarga de 6 a 10 s) y Modo (cambia entre tres posturas).
  - Modos: **Choque** (cuerpo a cuerpo, +daño), **Lejos** (dispara, se mueve más despacio) y **Escudo** (aguanta el 60 % y para golpes). Son las mismas lecturas de `COMBATE.md`: rápido gana a carga, guardia gana a rápido y fuerte gana a guardia.
- Potencia = potencia de tu taladro × rareza (C 1,0 · PC 1,15 · R 1,3 · E 1,5 · L 1,8 · M 2,2) × (1 + 0,12 × nivel). Va ligada al taladro, como los robots mineros, para que **nunca se queden viejos**: el primero sigue sirviendo a mitad del juego, y los caros son más fuertes y más vistosos.
- En la granja, el Brainbot también pica (con un 70 % de tu taladro) y hace su especial contra las rocas. No queda como trasto de vitrina.

### Los 9 diseños

Son originales e inspirados en el **humor** brainrot: objeto + animal + nombre con rima absurda en italiano macarrónico o castellano. No copian nombre, cara ni silueta de ningún personaje concreto. Todos se hacen con piezas de cubo (`RobotParts`/`RobotKinds`, como los 87 robots), con **ojos grandes, colores vivos y tornillería** (la guía de estilo de `DRILLVERSE.md` §5: naranja de maquinaria, carbón y cian de energía).

| # | Brainbot | Rareza | Se abre | Silueta de cubos | Golpe / Especial | Modo estrella |
|---|---|---|---|---|---|---|
| 1 | **Pumpum Pistón** | Común | Zona 2 | Un pistón alto con patas de palillo y un mazo de madera; da saltitos al compás («pum, pum, pum») | Mazazo · **Redoble** (3 golpes al ritmo, el tercero aturde) | Choque |
| 2 | **Cangrejo Martillejo** | Común | Zona 3 | Cangrejo cuadrado con dos pinzas-martillo y ojos en antenas | Pinzazo · **Tenaza** (agarra y lanza) | Escudo (caparazón) |
| 3 | **Tostadora Voladora** | Poco común | Zona 4 | Tostadora con alas de gaviota y patas de pájaro | Tostada disparada · **Lluvia de tostadas** | Lejos |
| 4 | **Capibarra de Hierro** | Raro | Zona 5 | Capibara de bloques, tranquila, con una barra de hierro al hombro y una naranja en la cabeza | Barrazo · **Siesta blindada** (escudo total 2 s y contraataque) | Escudo |
| 5 | **Brocodrilo Barrenero** | Raro | Zona 6 | Cocodrilo con hocico de broca y casco de minero | Mordisco-broca · **Barrena** (embestida que perfora en línea) | Choque |
| 6 | **Saxofante Turbina** | Épico | Zona 7 | Elefante con trompa de saxofón-turbina | Soplido · **Solo de jazz** (onda de sonido en cono que empuja) | Lejos |
| 7 | **Pingüino Taladrino** | Épico | Zona 8 | Pingüino con taladro en el pico, patina | Picotazo · **Tobogán helado** (desliza y congela 1 s) | Choque |
| 8 | **Gallo Bobinón Galáctico** | Legendario | Zona 10 | Gallo-bobina de Tesla con casco de astronauta | Chispazo · **Quiquiriquí eléctrico** (cadena a 4 enemigos) | Lejos |
| 9 | **Pizzapulpo Supremo** | Mítico | Zona 12 | Pulpo con 8 brazos-cortapizzas y una pizza de capa | Cortapizza · **Pizza giratoria** (torbellino que atrae) | Las tres |

Ideas para crecer más tarde: un Brainbot de evento por temporada (por ejemplo, un turrón con patas en Navidad) y variantes **Dorado/Arcoíris** que solo cambian el aspecto, como en los robots mineros. Se ganan jugando, nunca con azar de pago.

### Propiedad intelectual y moderación

- **No usar los nombres ni las caras de los personajes reales** (Tung Tung Tung Sahur, Tralalero Tralala y compañía). Tung Tung Tung Sahur está en un pleito federal en EE. UU.: un juez desestimó las reclamaciones de marca, pero el de derechos de autor sigue abierto (diciembre de 2026). Steal a Brainrot y Brainrot Evolution tuvieron que quitarlo. La bóveda dice que, si el contenido es el meme de otro, primero hay que tener **permiso por escrito**.
- Algunos personajes brainrot originales llevan bromas que Roblox no permite (blasfemias en italiano, armas reales, aviones bombarderos). Los nuestros no deben llevar armas de fuego realistas, insultos ni nada de eso.
- Si algún día se deja **poner nombre al robot**, hay que filtrarlo con `TextService` (está en las buenas prácticas de Studio).

### Precios y mejoras (simulados)

Precio = **minutos de picar y vender en la zona donde se abre** (de 2 a 7 min, según la rareza). Las mejoras (5 niveles) cuestan el 20 % del robot y suben ×1,35 por nivel. Además piden minerales del silo y chatarra del PvE, que no se compran.

| Brainbot | Se abre | Precio | Minutos de juego | Mejora 1 → 5 (monedas) | Total con 5 mejoras | Frente al taladro de su zona |
|---|---|---|---|---|---|---|
| Pumpum Pistón | Zona 2 | 950 | 2 | 190 → 630 | 2,9 K (3 min) | 63 % |
| Cangrejo Martillejo | Zona 3 | 3,9 K | 3 | 780 → 2,6 K | 11,7 K (5 min) | 39 % |
| Tostadora Voladora | Zona 4 | 17 K | 3 | 3,4 K → 11 K | 50,6 K (6 min) | 35 % |
| Capibarra de Hierro | Zona 5 | 46 K | 4 | 9,2 K → 31 K | 138 K (7 min) | 26 % |
| Brocodrilo Barrenero | Zona 6 | 140 K | 5 | 28 K → 93 K | 419 K (8 min) | 19 % |
| Saxofante Turbina | Zona 7 | 390 K | 5 | 78 K → 260 K | 1,2 M (8 min) | 16 % |
| Pingüino Taladrino | Zona 8 | 1,7 M | 6 | 340 K → 1,1 M | 5,1 M (11 min) | 21 % |
| Gallo Bobinón Galáctico | Zona 10 | 17 M | 6 | 3,4 M → 11 M | 50,6 M (13 min) | 21 % |
| Pizzapulpo Supremo | Zona 12 | 77 M | 7 | 15 M → 51 M | 230 M (21 min) | 10 % |

Materiales de cada mejora: nivel n = monedas + **15 × n minerales** de la zona del robot + **3 × n chatarra salvaje** (PvE). El nivel 5 pide además **1 núcleo de criatura**.

**Impacto medido** (`py docs/combate-robots/sim_brainbots.py`, sobre la partida real del perfil medio):
- Comprarlo **todo** en cuanto se abre: **+81 min, un +17 %** (taladro 14 a las 9,3 h en vez de 7,9). No cuenta las monedas que paga el PvE, que lo compensan en parte. El objetivo era un +15 %: aceptable, y se ajusta con `--minutos`.
- **Camino barato** (un Brainbot por cada 3 zonas y 2 mejoras): **+20 min, un +4 %**.
- El primer Brainbot (950 monedas en la zona 2) llega unos 2 minutos después de abrir la zona 2. Es un premio temprano que se ve, como pide la bóveda: «primer premio en 2 minutos».

Límites: es un modelo de hoja de cálculo sobre las medianas de `partida.py`, no una partida con Brainbots dentro. Cuando existan, hay que meterlos en `partida.luau` y repetir.

---

## 6. PvE: la Pradera Salvaje

### El mapa inicial

Se usa el bioma **Prado Salvaje (niveles 1 a 10)** del mundo abierto, que ya está escrito, como **servidor de aventura con el PvP apagado**. Mide unos 600 × 600 studs:

```
            [Colina del Rey Pinzón]  (jefe)
                    /        \
   [Colmena de Abejorros]   [Madriguera de Jabalíes]
                \               /
          [Charca de los Cangrejitos] ── lago con isla
                      |
              [CAMPAMENTO SEGURO]  tienda, curación, teleférico a la granja
```

Ambiente: hierba que se mece (`PlantSway` ya existe), flores, mariposas (`AmbientLife`), un río con puentes y una música alegre propia. Cada claro tiene su color: arena y coral en la charca, ocre en la madriguera, amarillo miel en la colmena. Así el niño sabe dónde está sin leer nada.

### Bichos (mismos arquetipos de la bóveda; casi todos reutilizan la IA de `CombatService`)

| Bicho (cubos) | Arquetipo | Tipo de IA que ya existe | Qué pregunta al jugador |
|---|---|---|---|
| **Cangrejito Tuerca** (pequeño, en grupos de 4-6, salta) | Relleno | `Swarm` | ¿Puedes con muchos? Usa ataques de área |
| **Jabalí Tostador** (embiste con la nariz de tostadora) | Embestida | `Charger` | Apártate y castígalo |
| **Abejorro Remache** (dispara tornillos) | A distancia | `Shooter` | Párale el tornillo y se lo devuelves |
| **Tortuga Yunque** (caparazón de yunque) | Tanque | `Shield` | Rodéala: por detrás recibe ×3 |
| **Topo Chispas** | Emboscada | `Burrower` | Esquiva el círculo |
| **Seta Petardo** (corre y explota) | Explosivo, **nuevo** | Hay que hacerlo | Sal del círculo naranja; no te quedes en grupo |
| **Gallina Bobina** (pone escudos a los demás con un rayo) | Apoyo, **nuevo** | Hay que hacerlo | Encuentra y derriba primero a la que ayuda |
| **Rey Pinzón** (cangrejo gigante con corona de tuercas) | Jefe, 3 fases | Sistema de jefes que ya existe | Lee los avisos; llama a cangrejitos en cada fase |

Los otros 8 biomas del mundo abierto siguen la misma fórmula con su fauna: pantano (ranas-muelle), playa (gaviotas-dron), cañón (escorpiones-grapadora), hielo (focas-quitanieves), lava (salamandras-soldador)…

### Oleadas, daño e IA

- **Cacería**: cada 3 minutos un claro se alborota y salen 3 oleadas. Las compra un presupuesto de créditos (10 + 4 por jugador presente); la quinta cacería del claro trae al jefe. Es la misma idea que el temblor y el terremoto que ya hay.
- **Tiempos para matar** (a igual nivel): cangrejito, 2 golpes; jabalí y abejorro, 6 a 8; tortuga, 12 por delante o 4 por detrás; jefe, de 4 a 5 min a solas (como los jefes de ahora). El bicho **avisa 0,75 s** antes de atacar: rojo si se puede parar, naranja si hay que apartarse.
- **Daño al jugador**: a igual nivel hacen falta 8 a 10 golpes para derribarte. Pensado para un niño: hay margen.
- **IA sencilla**: deambular, ver, perseguir, avisar, atacar y recuperarse. Solo un máximo de 3 bichos pueden atacarte a la vez (fichas de ataque, nota *Squad AI* de la bóveda); los demás rondan. Vuelven a su claro si te alejas 80 studs.
- **Caer en el PvE no cuesta nada**: reapareces en 3 s en el campamento con todo. Se cumple `DRILLVERSE.md` §4.
- Aspecto apto para menores: al morir, el bicho se deshace en cubos y tornillos de colores. **Nada de sangre ni rojo como color de golpe** (golpes en blanco y amarillo). Con esto se queda en la etiqueta **Mínima o Leve**, que es la que deja entrar a Roblox Kids (de 5 a 8 años) y Roblox Select (de 9 a 15).

### Recompensas exclusivas

| Premio | Cómo sale | Para qué sirve |
|---|---|---|
| **Chatarra salvaje** | Cada bicho, de 1 a 3 | Mejoras de Brainbot (no se compra) |
| **Núcleo de criatura** | 1 de cada 25 bajas de élite o jefe; seguro: como mucho 40 | Nivel 5 de cada Brainbot y aspectos |
| **Trofeos** (álbum de bichos) | El primero de cada especie, más las variantes brillantes | Colección; +2 % de daño contra esa especie |
| **Pintura de criatura** | Jefe | Aspecto del Brainbot (por ejemplo, «caparazón de Rey Pinzón») |
| Monedas | Cada baja, unos 4 s del ingreso de picar en tu zona | El PvE paga **alrededor del 40 %** de lo que paga picar: picar sigue siendo lo que más monedas da y el PvE es para lo exclusivo |

Las probabilidades se muestran con números, aunque sean gratis, para que el niño aprenda a leerlas y por si algún día se vendiera algo que las cambie.

### Rendimiento en móvil

- Como mucho **12 bichos despiertos por jugador** y **40 por servidor**. Los que estén a más de 250 studs de todos se duermen.
- Bichos de **20 piezas o menos**, anclados. El servidor solo mueve el CFrame cada 0,15 a 0,25 s y el cliente suaviza y anima (es como ya funciona `EnemyView`). Sin físicas.
- Se reutilizan los modelos (una reserva por especie) en vez de crearlos y destruirlos.
- Efectos por cercanía: a más de 120 studs, ni partículas ni animación fina. Se respetan «menos movimiento» y «menos destellos», como ya hacen los robots.
- `StreamingEnabled` ya viene activado en el mundo abierto. En servidores de aventura para niños, máximo **20 a 24 jugadores** (el README pone de 50 a 60 para el mundo).
- Objetivo de `DRILLVERSE.md` §5: 30 FPS estables en un móvil modesto, medidos con 1 y con 8 jugadores.

---

## 7. PvP futuro: Tierras Celestiales

### Cómo funciona

1. Entras con tu Brainbot y una **mochila de expedición** en la que metes lo que quieras arriesgar (minerales del silo). El banco, los robots y las monedas **no entran**.
2. En el centro está el **Mercader Celestial**. Cambia minerales por **piezas celestiales**. Ejemplo: 1 pieza = 300 minerales épicos de zona 6 o más, unos 6 minutos de picar. Solo se venden aquí.
3. Para quedártelas tienes que llegar a un **punto de extracción**. Hay 4 ascensores en los bordes; te quedas quieto 10 s mientras una baliza se ve desde lejos. Cuando sales, lo que llevas pasa al banco.
4. En la granja, **5 piezas celestiales** se convierten en el **Brazo Imán Lanzacohetes**: en la granja atrae los minerales sueltos y sube un 10 % lo que producen los robots; en combate dispara cohetes. Habrá más recetas (Botas de Nube, Núcleo Estelar…).
5. Si te derriban antes de extraer, cae la mochila y el que gana elige:
   - **Perdonar**: tú te quedas la mitad de la mochila y él gana **Honor**, que da aspectos exclusivos y un título. Así perdonar compensa.
   - **Saquear**: se lleva **la mochila**, y solo la mochila.
   - Tu Brainbot queda **averiado 3 minutos** (se arregla en el taller con minerales). No se pierde.

### Por qué no «quedarse el robot del otro» tal cual

Josemi lo pide, y es el corazón de Steal a Brainrot. Pero en DRILLVERSE choca con cuatro cosas:

1. **Pérdida de progreso.** Un Brainbot con 5 mejoras son horas de juego. Que te lo quiten de verdad es el motivo de abandono que señala la bóveda, y más con un niño de 5 años.
2. **`DRILLVERSE.md` §4**: «al morir, conserva equipo, mochila, monedas, robots».
3. **Robux.** Si algún robot se consigue con Robux (el Robot Dorado está en la lista de productos), robarlo es transferir un objeto de pago. Roblox pide respetar `IsPaidItemTradingAllowed` y no deja vender poder sobre otros jugadores.
4. **Abusos y duplicados.** Mover un robot entre dos partidas guardadas es igual de delicado que un intercambio. La bóveda tiene una nota entera sobre intercambios sin duplicados, con sesiones bloqueadas, y no está hecho.

**Alternativa que da la misma emoción:** el ganador se lleva un **Holograma** del Brainbot rival, un trofeo que puede exhibir en su base con el nombre del derrotado, y saquea la mochila. El que pierde conserva su robot. Si josemi quiere el robo de verdad, se puede hacer como **duelo con apuesta aceptada por los dos**, solo con Brainbots comprados con monedas, solo para cuentas que hayan pasado la zona 8, y con un aviso muy claro. Es la decisión 4.

### Salvaguardas

| Riesgo | Salvaguarda |
|---|---|
| Un niño entra sin saber que puede perder | El PvP es **un mundo aparte, voluntario**, con una puerta que explica qué se arriesga, se abre en la **zona 6** y pide haber pasado la Pradera. Quien no entra no se pierde nada de la granja; solo las piezas celestiales, y de cada receta habrá una versión que se fabrica con núcleos de PvE, más lenta |
| Un experto abusa de un novato | **Escudo de novato** en las 3 primeras expediciones. No te puede atacar nadie con más de 8 niveles de diferencia (el sistema actual hace lo contrario: con 8 niveles más, el débil muere en el acto). La misma víctima no se puede saquear 2 veces en 10 min |
| Lo pierde todo | Solo se pierde la mochila. Tamaño máximo por expedición. **Seguro** comprado con minerales: si caes, conservas el 50 %. Las piezas nunca caen al suelo para siempre: lo que nadie recoge en 60 s vuelve al dueño |
| Pierde monedas | Cambiar `pvpDropFraction`: **nunca monedas del banco**, solo la mochila. Hoy quita hasta el 30 % de todas las monedas |
| Trampas | El servidor decide golpes, botín, distancias, extracción y temporizadores (`GetServerTimeNow`). Límite de ataques por segundo (ya está en el combate) |
| Etiqueta de edad | Mínima o Leve (sin sangre, los derribados se deshacen en cubos). Rellenar el cuestionario de madurez del place del mundo antes de publicarlo: un place sin cuestionario no se puede jugar |
| Chat | Todo el texto por `TextChatService`; Roblox ya agrupa por edades |
| Robux | Nada de pago da ventaja en el PvP. Lo de pago solo cambia el aspecto. Sin cajas de pago (Lucky Block de pago no) |
| Guardado | Campos nuevos con valor por defecto (`data.silo`, `data.brainbots`, `data.expedicion`, `data.honor`). La mochila se guarda **antes** de cada teletransporte (`DataService.prepareTeleport` ya existe en el parche del mundo abierto) y se resuelve una sola vez si alguien se desconecta en mitad de la expedición |

---

## 8. Fallos y riesgos encontrados (sin tocar nada)

1. **El PvP quita hasta el 30 % de todas las monedas** (`CombatService`, línea 1089: `victimData.coins * pvpDropFraction`). Choca con `DRILLVERSE.md` §4 y con un juego para niños. Arreglo propuesto: que caiga solo la mochila de expedición.
2. **Los robots mineros pagan monedas directas**, no minerales (`MinerService`, línea 202), y apenas cuentan (0 % del ingreso, mismo dato que en `ECONOMIA_2026-12-19.md`).
3. **El dinero solo se gasta en taladros** (100 % en la simulación). Las mejoras, la mina y los robots, al 0 %. Es justo lo que nota josemi.
4. **Hueco de 4,8 h sin combate con robots**: los mechas no llegan hasta el taladro 13. Los Brainbots lo llenan.
5. Ya estaba apuntado en ESTADO: en la vagoneta, un enemigo fuerte puede matar al pasajero (`canHit` no mira `OnRails`). Con más bichos en el mapa pasará más; conviene arreglarlo antes de la fase 2.
6. Con 8 o más niveles de diferencia, el débil muere en 2 s. En el PvE vale como aviso (el cartel morado con ☠), pero en PvP es un abuso: hace falta el escudo de novato.

---

## 9. Plan por fases

| Fase | Qué | Qué se prueba y dónde | Riesgo |
|---|---|---|---|
| **0** | Decisiones de josemi (abajo) | — | — |
| **1** | Silo de minerales: los robots de granja dan minerales; venta en los puestos | `partida.py` con el cambio (objetivo: robots entre el 10 y el 20 %) y 15 min de Play en Studio (un jugador, PC y móvil simulado) | Bajo: el saldo y las partidas no cambian |
| **2** | Taller de Brainbots y los 2 primeros (Pumpum Pistón y Cangrejo Martillejo), pilotables, con 3 modos, que pican en la granja | Studio, Play: montar, pegar a rocas, cambiar de modo, guardar y volver a entrar | Medio: tocar `MechaService` (talla nueva) |
| **3** | Pradera Salvaje en modo aventura: 5 bichos que ya existen + Seta Petardo + Gallina Bobina, cacerías, Rey Pinzón, chatarra y núcleos | Instalar el mundo abierto (aún no está en el place). Studio, Play con 12 bichos: FPS en el PC y en el móvil simulado; los teletransportes solo se prueban publicado | Medio-alto: es un place aparte |
| **4** | Los 7 Brainbots que faltan, sus mejoras y los trofeos | `sim_brainbots.py` + `partida.luau` con Brainbots | Bajo |
| **5** | Tierras Celestiales (PvP): mochila, mercader, extracción, perdonar o saquear, escudo de novato, seguro | Place de pruebas publicado y **privado**, 2 a 4 jugadores reales, desconexiones a mitad de expedición | Alto: guardado entre places, abusos |
| **6** | Pulido: sonido de combate, analítica (entrar, morir, extraer, perdonar), cuestionario de madurez | Móvil de verdad, mando, 8 jugadores | — |

Prioridad: fases 1 y 2 primero. Dan en qué gastar el dinero esta misma semana sin depender del mundo abierto.

---

## 10. Cinco decisiones para josemi

1. **¿Brainbot pilotable o compañero?** *Recomiendo pilotable* (te subes y lo llevas tú, con 3 modos), porque es lo que describes y reutiliza el sistema de mechas. La otra opción es que vaya a tu lado peleando solo, como las mascotas de Pet Simulator.
2. **¿Nombres propios o los de los memes?** *Recomiendo propios* (Pumpum Pistón, Capibarra de Hierro…), con el mismo humor. Usar Tung Tung Tung Sahur o Tralalero Tralala tal cual pide licencia: el primero está en un pleito y Steal a Brainrot tuvo que quitarlo.
3. **¿Los robots de granja dan minerales al silo en vez de monedas?** *Recomiendo sí*, subiendo su producción hasta el 10-20 % de lo que picas, porque ahora no se nota que trabajen.
4. **¿Qué se pierde en PvP?** *Recomiendo solo la mochila de expedición*, con perdonar o saquear y un holograma del robot rival como trofeo. La alternativa es quedarse el robot de verdad, solo en duelos con apuesta aceptada por los dos y desde la zona 8.
5. **¿Quién entra al PvP y cuándo?** *Recomiendo un mundo aparte y voluntario, desde la zona 6, con escudo de novato*, y la Pradera (PvE sin riesgo) abierta a todos desde la zona 2. La alternativa es PvP en todo el mundo abierto para cualquiera que active el botón, como ahora.

Además, pendiente de un sí: los precios de la tabla (se pueden escalar con `--minutos`).

---

## Fuentes

**Bóveda** (notas abiertas, ninguna bloqueada): *Case Study - Steal a Brainrot* (copiar: temporizador, ritmo de ingreso, rebirth con seguridad; no copiar: robo sin protección, memes sin licencia, poder de pago), *Case Study - Pet Simulator 99* (primer premio en 2 min, monedas por mundo), *Genre Playbook - Simulators* (multiplicadores con tope, precio en minutos), *Enemy Archetype Kit* (5 arquetipos; faltaban explosivo y apoyo), *Policy and Age Rules 2026* y *Age Checks and Safety Features* (Kids 5-8 y Select 9-15 solo con etiqueta Mínima o Leve), *Gore Policy and Kid-Friendly Hit Feedback* (sin rojo de sangre, se deshacen en cubos). Descartado: el boceto de código de las notas, porque esto es diseño.

**Web:**
- [Dexerto: los juzgados y Tung Tung Tung Sahur](https://www.dexerto.com/roblox/tung-tung-tung-sahur-is-at-the-center-of-a-bizarre-federal-custody-battle-over-brainrot-characters-3381733/) · [Dexerto: se desestima la marca](https://www.dexerto.com/gaming/brainrot-company-loses-trademark-battle-over-viral-tung-tung-sahur-meme-3435427/) · [Plagiarism Today, 10-12-2026](https://www.plagiarismtoday.com/2026/12/10/the-continued-fight-over-tung-tung-tung-sahur/) · [Dataconomy: retirada en Steal a Brainrot](https://dataconomy.com/2025/09/19/steal-a-brainrot-removes-tung-tung-tung-sahur-character-over-copyright) · [Know Your Meme](https://knowyourmeme.com/memes/events/tung-tung-tung-sahur-removed-from-steal-a-brainrot)
- [Roblox: madurez del contenido](https://create.roblox.com/docs/production/promotion/content-maturity) · [DevForum: cambios del cuestionario](https://devforum.roblox.com/t/updates-to-our-maturity-compliance-questionnaire/3860056)
- [Steal a Brainrot: robos, eventos y rebirth](https://allthings.how/steal-a-brainrot-roblox-efficient-stealing-events-and-rebirths) · [Pro Game Guides: robar y defender](https://progameguides.com/roblox/how-to-steal-and-defend-in-steal-a-brainrot-pvp-base-protection-tips/) · [Beebom: rebirth](https://beebom.com/steal-a-brainrot-rebirth-guide-levels-and-rewards/)
- [Blox Fruits: zona segura](https://blox-fruits.fandom.com/wiki/Safe_Zone) · [Blox Fruits: servidores privados](https://blox-fruits.fandom.com/wiki/Private_Servers)
- [Sell Ores, guía](https://allthings.how/sell-ores-beginner-guide-rolling-mining-and-selling-for-money/) · [Mining Simulator](https://www.roblox.com/games/5322196586/Mining-Simulator)
- [Plantilla de extracción PvP de LEGO en Fortnite](https://dev.epicgames.com/documentation/fortnite/lego-pvp-extraction-template-in-unreal-editor-for-fortnite)
- [Machinations: cómo diseñar incrementales](https://machinations.io/articles/idle-games-and-how-to-design-them) · [Game Developer: lecciones de un incremental](https://gamedeveloper.com/design/lessons-of-my-first-incremental-game) · [Eric Guan: principios de los idle](https://ericguan.substack.com/p/idle-game-design-principles)

Sin verificar: los números exactos del candado de Steal a Brainrot (las guías dicen 30 o 60 s) y cómo trata Roblox el PvP en el cuestionario (su página no lo menciona; los ejemplos de «violencia directa» son espadas, paintball y bofetadas).
