# Regiones de verdad: el Bosque y lo que viene después · PLAN

19-12-2026 · Solo diseño. No he tocado el código del juego, el place ni Studio. **Aprobado por josemi el 19-12 a las 04:19 (UTC): las 4 decisiones del §11, tal como se recomiendan.** Nada está construido todavía. Lo que dice «medido» viene de `tools/economia/partida.py` o de una propuesta anterior que lo midió; lo que dice «estimado» es una cuenta mía sin simular.

**En una frase.** Las 12 zonas cuadradas pasan a ser **12 minas metidas dentro de montañas**, repartidas en **3 regiones grandes y ambientadas** (Bosque Pedrusco, Valle de las Setas Gigantes y Tierras de la Tormenta). Cada región tiene su campamento, su vendedor, su Caja Fuerte, sus personajes, su jefe y un libro de objetivos que hay que cumplir para pasar a la siguiente. En el mapa se ven las tres, pero al principio solo está abierta el Bosque.

Se apoya en `docs/minas-interiores/PROPUESTA.md` (plantas, renacer y Bloque de la Suerte), `docs/historia/PROPUESTA.md` (Bujía, Azadón, Nubarrón) y `docs/combate-robots/PROPUESTA.md` (silo, PvE y bichos). Lo que josemi ya aprobó el 19-12 se respeta: renacer a las 4, 8 y 12 plantas; Bujía nieta de Azadón; Nubarrón triste al que se calma; balbuceo con texto corto; PvE primero y PvP más adelante; VENDER lleva al vendedor aunque la mochila esté vacía.

---

## 0. Cómo encajan las 12 zonas, las plantas y las regiones

Hoy el juego ya tiene las 12 zonas agrupadas en 3 regiones de 4 (campo `region` de `Config/Fields.lua`) y la propuesta de minas, ya aprobada, convierte cada zona en una planta. La idea nueva solo cambia **dónde está cada planta**: en vez de apilarse en un pozo, cada una vive dentro de una montaña del paisaje.

| Región (nueva) | Minas (montañas) | Zona y planta de hoy | Minerales (común → legendario) | Personaje de la mina |
|---|---|---|---|---|
| **1. Bosque Pedrusco** | Monte Pedrusco | 1 · Pradera Pedrusca / Galería Pedrusca | Piedra, Arcilla, Carbón, **Cobre**, **Oro** | Abuelo Azadón |
| | Monte Seta | 2 · Bosque de Setas / Cueva de Setas | Musgorita, Corteza, Esporita, Jade, Seta lunar | Doña Trufa |
| | Cascada del Lago | 3 · Playa de Coral / Gruta del Lago | Concha, Coral rosa, Aguamarina, Ámbar, Perla gigante | Capitán Percebe |
| | Cantera del Roble | 4 · Cantera Vieja / Cantera Honda | Granito, Hierro, **Plata**, Malaquita, **Diamante** | Barreno |
| **2. Valle de las Setas Gigantes** | Monte Cristal | 5 · Cueva de Cristal | Amatista, Fluorita, Cuarzo, Zafiro, Ópalo | Lumi |
| | Mina del Candil | 6 · Mina Abandonada | Estaño, Plomo, Pirita, Granate, Oro antiguo | Tío Candil |
| | Pico Escarcha | 7 · Gruta Helada | Escarcha, Cobalto, Topacio azul, Platino, Corazón helado | Nilo |
| | Volcán Burbujeante | 8 · Volcán / Cámara de Magma | Obsidiana, Azufre, **Rubí**, Magmita, Corazón de lava | Fragua |
| **3. Tierras de la Tormenta** | Ruinas del Faraón | 9 · Desierto de Ruinas | Arenisca, Turquesa, Lapislázuli, Cornalina, Ojo del faraón | Arqueóloga Duna |
| | Islas Colgantes | 10 · Islas Flotantes | Nubita, Peridoto, Cuarzo rosa, Celestita, Pluma solar | Pilota Brisa |
| | Fábrica Enterrada | 11 · Chatarrería de Robots | Chatarra, Circuitos, Acero negro, Titanio, Chip cuántico | Chatarrón |
| | Cumbre de la Tormenta | 12 · Cumbre / Núcleo de la Tormenta | Pizarra, Galvanita, Electrum, Cristal de rayo, Ojo del huracán | Voltio |

**Por qué así y no de otra forma:**

* **Minerales del Bosque.** Con 4 minas, el Bosque ya tiene cobre, plata, oro y diamante, como pidió josemi, sin crear minerales nuevos ni tocar sus números. El rubí está en la Cámara de Magma (mina 8): moverlo al Bosque rompería su valor (vale unas 40 veces más que el oro de la mina 1). Queda como uno de los premios de la región 2.
* **Renacer.** El primer renacer llega al terminar la planta 4, el segundo a la 8 y el tercero a la 12. Con este reparto eso es **terminar el Bosque, terminar el Valle y terminar el mundo**. Se entiende solo: «has conquistado el Bosque, ¿quieres renacer más fuerte?».
* **Partidas guardadas.** La planta n sigue siendo la zona n, con sus minerales, sus 3 encargos (`missions["n"]`, `boardLevels["n"]`) y su puerta (`Formulas.fieldUnlocked`). Ninguna clave cambia (§9).
* **Las setas.** Las setas pequeñas salen ya en el Bosque (Monte Seta) y anuncian lo que viene: la región 2 es un **valle de setas gigantes**, del tamaño de árboles, que brillan de noche. Crecen tan grandes porque las calienta el volcán y las riega el glaciar. Así las cuatro minas del Valle (cristal, mina vieja, hielo y lava) tienen sentido dentro de un mundo de setas.
* **Descartado: 12 regiones, una por zona.** Sería lo más literal, pero cada región tendría 5 minerales y duraría minutos (hoy la segunda zona se abre a los 2,7 min, según ESTADO del 17-12), y habría que construir 12 mundos grandes. Con 3 regiones, cada una dura de verdad y se pueden construir bien. Si el juego crece, las regiones 4 y siguientes serían zonas 13 en adelante, sin tocar nada de lo anterior.

---

## 1. Región 1: el Bosque Pedrusco

### 1.1 Qué se ve al llegar

Un bosque grande de robles y pinos con cuatro montañas alrededor, un río que baja de una cascada a un lago y, en el centro, el **Roble Abuelo**, un árbol enorme que se ve desde cualquier punto. Debajo del Roble está el campamento: el Taller de Bujía, el puesto de Don Bellota y la Caja Fuerte. Desde ahí salen cuatro caminos de tierra, uno a la boca de cada mina.

### 1.2 Plano (vista de arriba, sin escala exacta)

```
                    N
        ┌───────────────────────────────────────┐
        │  ▲▲▲ CANTERA DEL ROBLE (mina 4)        │
        │  ▲▲   jefe: Gran Cantero  ▲▲▲          │
        │ ~~~ La Espesura (PvE) ▲ MONTE SETA ▲▲  │
        │ ~ bichos, sin perder ~  ▲ (mina 2) ▲   │
        │      ·                      ·         │
        │       ·     ROBLE ABUELO   ·          │
        │ CASCADA ·   [campamento]  ·           │
        │ DEL LAGO ══ Taller · Bellota · Caja   │
        │ (mina 3) ≈≈≈ lago          ·          │
        │   ≈≈≈≈≈≈≈≈                MONTE       │
        │                          PEDRUSCO ▲▲  │
        │        túnel cerrado →   (mina 1) ▲▲▲ │
        │        (al Valle)          ◉ aparición │
        └───────────────────────────────────────┘
   ▲ montaña   ≈ agua   · camino   ◉ donde apareces la primera vez
```

* **Tamaño:** unos **1.024 × 1.024 studs**. Andando a 16 studs/s (velocidad por defecto de Roblox), cruzarlo de lado a lado lleva unos 64 s. Es un bosque de verdad, no un cuadradito, pero cabe en una partida de móvil.
* **Paseos medidos sobre el plano (estimado):** aparición → Monte Pedrusco, 120 studs (8 s); campamento → Monte Seta, 300 studs (19 s); → Cascada del Lago, 380 studs (24 s); → Cantera del Roble, 520 studs (33 s). La bóveda cuenta que un juego acortó de 460 a 227 studs su primer paseo porque aburría (nota *Level Design for Roblox*). Por eso: la primera mina está a 8 s de la aparición; ningún tramo de camino pasa de unos 250 studs sin algo que hacer (vetas del camino, un cofre, un personaje o bichos); y cada boca de mina tiene un **poste de viaje** que, una vez descubierto, permite volver con un toque desde el mapa.
* **Bordes:** las montañas, el lago y un muro de pinos muy juntos cierran la región. Nada de paredes invisibles a la vista. Hay un punto de rescate en cada camino por si alguien cae al agua o por un barranco.

### 1.3 Las montañas y sus minas

* Cada montaña tiene una **boca de mina** en su base, con vigas de madera, un farol y un cartel con el icono de la mina. La boca se ve desde el campamento y tiene luz propia (la cosa más brillante de su zona, como pide la nota de la bóveda).
* La boca es compartida: ahí se juntan los jugadores. Al entrar, cada jugador pasa a **su propia copia** de la mina por dentro (la planta de la propuesta de minas: sala de unos 72 × 72 studs, 24 rocas en 4 filas, su mecánica, el tablón con sus 3 encargos y la puerta de la siguiente). Así las rocas y los robots son tuyos, como hoy en la mina privada.
* **Si la mina está cerrada**, la boca tiene una puerta de madera con candado y el cartel dice qué falta, con iconos: el taladro que hace falta y los 3 encargos de la mina anterior. Es la misma regla de hoy.
* **Fuera de las minas** quedan las **vetas del camino**: grupos de 3 o 4 rocas con los minerales comunes de la mina más cercana, a la vista de todos. Sirven para picar con amigos y para que los caminos no estén vacíos. Las rocas de las minas por dentro son las que hacen avanzar.

### 1.4 La Espesura (PvE del Bosque)

La zona salvaje del noroeste. Allí viven los bichos de la propuesta de combate que pegan con un bosque: Jabalí Tostador, Abejorro Remache, Topo Chispas, Seta Petardo y Gallina Bobina. Se entra con tu Brainbot. **Caer no quita nada:** vuelves al campamento con todo lo tuyo. Los bichos sueltan chatarra y núcleos, que se usan en las mejoras de Brainbot. El diseño de los bichos y del combate es del hilo de combate; aquí solo se reserva el sitio, con el borde de la zona bien marcado (cambio de suelo y luz a la vez, y un arco de troncos) para que nadie entre sin querer.

El **jefe de la región es el Gran Cantero** (ya existe en `Combat.lua`), que vive en la Cantera del Roble. No se le mata: se le calma taladrándolo y suelta minerales.

### 1.5 Progresión y libro del Bosque

Hoy se pasa de zona en zona muy deprisa. En el Bosque, para abrir el Valle hay que completar el **Libro del Bosque**, una página con objetivos que se abre desde el mapa:

| Objetivo | Obligatorio | Cómo se ve |
|---|---|---|
| Abre las 4 minas del Bosque | sí | Las 4 bocas con su icono en verde |
| Cumple los 12 encargos de los tablones (3 por mina) | sí (ya hace falta hoy para abrir cada mina) | Tablón de cada mina |
| Calma al Gran Cantero | sí | Jefe de la Cantera |
| Termina el camino del Abuelo Azadón (5 misiones) | sí | Su última misión abre el túnel al Valle |
| Descubre los 6 postes de viaje | no: premio de tuercas | Chinchetas en el mapa |
| Pon un robot a trabajar en cada mina | no: premio de vale de cápsula | Contador en cada boca |
| Encuentra las 4 páginas del diario de Azadón | no: sombrero «Gorra de la Cuadrilla» (solo aspecto) | Escondidas en rocas raras del Bosque |
| Consigue los 4 legendarios del Bosque (Oro, Seta lunar, Perla gigante, Diamante) | no: aspecto de broca «Broca de Roble» | Álbum de raros |

* Los objetivos de minerales ya los dan los encargos de hoy («consigue N de cobre», «rompe N rocas»), cada uno con su sitio y su cantidad. El libro solo los reúne en una página para que el jugador sepa qué le falta.
* **Ritmo (estimado, sin simular):** las 4 primeras zonas llevan hoy unos 37-38 min al perfil medio (medido en la propuesta de minas). El jefe, el camino de Azadón y los paseos entre montañas añaden unos 10-20 min. Objetivo: **terminar el Bosque en 45-60 min** la primera vez, y bastante menos tras renacer («Ya conoces la planta»). Hay que medirlo con `partida.py` añadiendo el paseo real y el jefe antes de construir la región 2.
* Lo que se gana en los objetivos opcionales nunca da poder de pago ni prisa: no hay temporizadores ni ofertas.

### 1.6 Presupuesto para móvil

Radios de carga del place hoy: `StreamingMinRadius` 96 y `StreamingTargetRadius` 256 (ESTADO). Al aparecer hoy el cliente carga 26.548 piezas y el servidor tiene 102.143.

| Concepto | Tope propuesto para el Bosque |
|---|---|
| Suelo, montañas, río y lago | **Terreno** de Roblox, no piezas: pesa menos y se sigue viendo de lejos aunque no esté cargado |
| Piezas del exterior en total | 15.000 |
| Piezas cargadas a la vez (radio 256) | 6.000 |
| Árboles | 6 modelos distintos repetidos (unas 250 copias); colisión solo en el tronco; las ramas sin consultas ni sombras |
| Matorrales y flores | Sin colisión ni sombra; unos 300 |
| Luces puntuales | 12 como mucho (faroles del campamento y bocas de mina), sin sombras |
| Partículas de ambiente | Una por zona (hojas en el campamento, luciérnagas en las bocas), 10 por segundo como mucho |
| Bichos a la vez | 10 en la Espesura |
| Minas por dentro | Solo existe la que tienes delante (§1.7) |

* **El Roble Abuelo y las cimas de las montañas** tienen que verse desde lejos aunque estén fuera del radio de 256. Opción recomendada: ponerles `LevelOfDetail = SLIM` (documentación oficial: deja una versión ligera visible cuando el modelo no está cargado). Pide que el place esté guardado en Roblox y con Team Create activado, y solo vale para modelos anclados que no cambian. Si no se puede, un doble de pocas piezas que siempre esté cargado.
* **Luz por región en el cliente** (nota *Zone and Biome Art Direction*): al entrar en el Bosque, tinte verde cálido, niebla suave y un solo color de acento (verde musgo). Al entrar en una mina, el perfil de esa mina, como ya propone la propuesta de minas.
* Medir en Studio con el simulador de dispositivos y, sobre todo, en un móvil real, antes del arte final.

### 1.7 Dónde viven las minas por dentro (corrección importante)

La propuesta de minas ponía los pozos a **Y ≈ −800**. La documentación de Roblox dice que todo lo que cae por debajo de `Workspace.FallenPartsDestroyHeight` desaparece, y la nota de la bóveda *Instanced Interiors* recuerda que su valor por defecto es −500: **un jugador que entrase a −800 desaparecería.** Propuesta: las copias de las minas van en una rejilla **por encima** del mapa (por ejemplo Y ≈ +2.000), con 600 studs entre una copia y otra (más que el radio de carga más el tamaño de la sala) y a menos de 10.000 studs del centro del mundo, para que no tiemblen los personajes. El resto de esa propuesta no cambia: plantilla hecha en Edit, `RequestStreamAroundAsync` antes de mover al jugador, sala anclada y espera en la entrada si tarda en cargar.

---

## 2. Regiones 2 y 3

Mismo esquema que el Bosque: campamento con Taller, vendedor y Caja Fuerte, 4 montañas con minas, zona de PvE, jefe, libro de la región y un túnel o paso cerrado hacia la siguiente.

### 2.1 Valle de las Setas Gigantes (minas 5 a 8)

* **Qué se ve:** un valle de setas del tamaño de casas, con sombreros que brillan en azul y rosa, rodeado de un monte de cristal, una mina vieja con raíles, un pico helado y un volcán que humea. Hay puentes de tallos y casas dentro de setas. Acento: violeta.
* **Silueta propia:** sombreros redondos y anchos frente a los picos del Bosque. La nota de la bóveda pide cambiar la forma y no solo el color.
* **Jefe:** el Rey Magma, en el Volcán (ya existe en `Combat.lua`).
* **PvE:** la Hondonada de las Esporas, con bichos nuevos que diseñe el hilo de combate.
* **Rubí:** aparece aquí, en la Cámara de Magma.

### 2.2 Tierras de la Tormenta (minas 9 a 12)

* **Qué se ve:** una meseta de arena y ruinas bajo un cielo de nubes moradas, con islas de roca colgando en el aire, una chatarrería de robots gigantes y, al fondo, la Cumbre con rayos. Acento: amarillo eléctrico.
* **Jefe final:** el Señor de la Tormenta, que es Nubarrón. Se le calma, baja contigo al campamento y te da la Barrena Infinita (el taladro 14 que ya existe).

### 2.3 Mientras no estén construidas

Las regiones se construyen de una en una. **Mientras el Valle y las Tierras no existan, las zonas 5 a 12 siguen como hoy**, con sus cuadrados, puestos de venta y personajes. El túnel del Bosque lleva a ellas. Nadie se queda sin juego entre fase y fase.

### 2.4 El mundo abierto que ya está diseñado

En `docs/mundo-abierto/` hay un place aparte con 9 biomas y PvP activo, sin instalar. No encaja con este plan tal cual: tiene PvP en todas partes y otros biomas. Propuesta: dejarlo parado y usarlo más adelante como base del PvP voluntario (cuando josemi lo pida), reaprovechando su terreno si sirve. Los parches de guardado al teletransportarse que trae (`prepareTeleport`) sí serán útiles si alguna región acaba en un place aparte.

### 2.5 ¿Todo en el mismo place?

Recomiendo empezar con el Bosque **en el mismo place**, construido en terreno libre a más de 600 studs de lo que ya existe para no romper nada mientras se hace. Cuando esté probado, la aparición se muda allí y se retiran las 4 zonas cuadradas de la región 1. Para el Valle y las Tierras se decide con números: si el servidor y el móvil aguantan, mismo place; si no, un place por región con teletransporte (la nota *Instanced Interiors* aconseja un place aparte para lo grande y largo; cuesta una pantalla de carga al viajar).

---

## 3. El mapa

* **Botón MAPA** en el HUD (el icono `map` ya existe en el pack). También con la tecla M y un botón del mando.
* **Vista del mundo:** las 3 regiones como islas ilustradas. La que tienes abierta, a todo color y con tu chincheta. Las otras, en gris con un candado y lo que falta, con iconos: «Termina el Libro del Bosque». Más allá, niebla: no se promete nada que no exista.
* **Vista de la región:** al tocar una región abierta. Se ven las 4 minas (abierta, cerrada o terminada), el campamento, el vendedor, la Caja Fuerte, los personajes con misión (con «!»), la zona de PvE, el jefe, los postes de viaje descubiertos y cuántos robots tienes en cada mina.
* **Viajar:** al tocar un poste descubierto o una boca de mina abierta sale «Viajar». El servidor comprueba que está descubierto y que no estás en combate, y te lleva. Botones de 44 px como mínimo, como el montacargas de la propuesta de minas.
* **Dibujo del mapa:** se saca de Studio cuando el Bosque esté hecho, con una cámara ortográfica cenital (Roblox la recomienda en sus buenas prácticas para vistas desde arriba) y luego se pinta encima. Así coincide con el sitio real. ChatGPT solo hace los iconos de las chinchetas y las insignias (§8).
* **Para quien no lee:** cada sitio con su icono, tu chincheta azul y una línea brillante en el suelo hacia el objetivo actual.

---

## 4. Vender: un vendedor por región

* **VENDER** (botón del HUD) te lleva al puesto del vendedor de **la región en la que estás**, aunque la mochila esté vacía (decisión aprobada). Si estás dentro de una mina, al de su región.
* Al llegar se abre su panel con dos pestañas: **Mochila** y **Caja Fuerte**. «Vender todo» en grande; por mineral, en pequeño. Los precios los pone el servidor y son los mismos en todos los vendedores.
* Después de vender aparece **«Volver»** durante 60 s: te devuelve a donde estabas (la mina o el camino). Ir y volver son dos toques. Así se cumple la regla del género que ya se aplicó el 17-12 (andar para vender debe ser menos de un cuarto del ciclo).
* Los 32 puestos verdes de las zonas de hoy se quedan donde siguen las zonas y desaparecen con los cuadrados cuando llegue cada región.

| Región | Vendedor | Cómo es | Balbuceo | Frases (máximo 8 palabras) |
|---|---|---|---|---|
| Bosque | **Don Bellota** | Tendero bajito con gorro de bellota y delantal; guarda todo en un tronco hueco | Rápido y agudo, como una ardilla | «¡Minerales! ¡Los compro todos!» · «Pago bien. Bueno… pago.» · «¡Vuelve pronto, que me aburro!» |
| Valle | **Champi** | Una seta con patas y mostrador en su propio sombrero | Lento y blandito, con «plop» | «Plop. ¿Qué me traes hoy?» · «Brillan bonito. Te los compro.» |
| Tormenta | **Pila** | Robot pequeño en forma de pila que se recarga con minerales | Pitidos y chispazos | «¡Bip! Minerales igual a energía.» · «¡Carga completa! Gracias, minero.» |

---

## 5. Robots que farmean y la Caja Fuerte

### 5.1 Cómo funciona

* Cada robot se puede **dejar trabajando en cualquier mina abierta**. Pica los minerales de esa mina y los guarda en la **Caja Fuerte**, la gran reserva de minerales del jugador.
* La Caja Fuerte es **una sola por jugador** y tiene una puerta en el campamento de cada región, como un banco con oficinas. Desde ella se vende a través del vendedor de al lado.
* Al salir de una montaña donde tienes robots, cada pocos segundos sale una **vagoneta cargada** de la boca y rueda hacia el campamento (solo es un efecto del cliente). Así se ve que tus robots trabajan.
* **Mina sin conexión:** lo que hoy produce la mina mientras no juegas (Enganche, con su tope del 25 %) también va a la Caja Fuerte. El icono `vault` que ya existe (caja fuerte con luna) encaja.
* **Capacidad:** crece con el nivel de mina que ya existe (`mine.Level`). Si se llena, los robots paran y la Caja dice «¡Llena! Ven a vender». No se pierde nada.
* **Economía:** la propuesta de combate pide que los robots den entre el 10 y el 20 % de lo que pica el jugador. Hay que simularlo con `partida.py` antes de fijar números. Con 12 minas, un robot en una mina más honda produce minerales más valiosos, así que la producción debe depender de la mina **y** del nivel del robot.

### 5.2 Nombre

«Almacén» ya se usa para los robots que no caben en la mina (`data.stored`), y la propuesta de combate lo llama «silo». Para no liar a nadie propongo **la Caja Fuerte** (se entiende con 5 años y es lo que dijo josemi: «una súper gran caja fuerte»). Por dentro se guarda en el mismo campo que proponía el hilo de combate, `data.silo`, para no tener dos reservas.

### 5.3 Tutorial de la Caja Fuerte

Se dispara la primera vez que un robot guarda algo, y se hace jugando. Cada paso tiene un gesto y una señal para quien no lee (como en la propuesta de historia).

| Paso | Qué dice (balbuceo + texto) | Qué se ve | Termina cuando |
|---|---|---|---|
| 1 | Bujía: «¡Tu robot ha guardado minerales!» | Aviso con el icono de la Caja; tu robot saluda | Al momento |
| 2 | Bujía: «Están en la Caja Fuerte. ¡Ven!» | Línea brillante en el suelo hasta la Caja del campamento; botón «Llévame» por si está lejos | Llegas a la Caja |
| 3 | (nada) | La puerta redonda gira y se abre con sonido de cerrojo; dentro, montones de minerales que brillan | Se abre sola al acercarte |
| 4 | Don Bellota: «¡Eso lo compro yo!» | Flecha al botón «Vender todo» de la pestaña Caja Fuerte | Vendes por primera vez desde la Caja |
| 5 | Bujía: «Pon más robots en más minas.» | Flecha al botón MAPA; en el mapa, las minas abiertas parpadean una vez | Abres el mapa o pasan 10 s |
| 6 | Bujía: «Y VENDER te trae aquí.» | El botón VENDER se ilumina una vez | Al momento |

* Ningún paso pide pulsar «Siguiente». Si el jugador hace otra cosa, el paso espera; si ya sabe hacerlo, se salta.
* Se guarda en `regions.tips.vault` para que no se repita.
* Encaja después del primer robot de Bujía (quinto golpe del tutorial de hoy) y de la primera venta. No cambia los primeros 2 minutos.

---

## 6. Historia, personajes y lore por región

### 6.1 Cómo habla todo el mundo

Balbuceo propio de cada personaje mientras sale el bocadillo, más texto corto y directo: **3 a 8 palabras por bocadillo**, como mucho 2 bocadillos seguidos, y nunca un botón «Siguiente» para poder jugar. Lo importante va siempre también en un icono y en el mundo.

### 6.2 La pregunta de cada región

Cada región responde una pregunta y deja otra abierta. Así el que tiene 15 años quiere ver la siguiente, y el de 5 se queda con el personaje y el sitio.

| Región | Pregunta que abre | Lo que se descubre al final | Pista que lleva a la siguiente |
|---|---|---|---|
| Bosque | ¿Por qué se fue la vieja cuadrilla de Azadón? | La tormenta les asustó y dejaron solo a Nubarrón. El Gran Cantero guardaba el túnel desde entonces. | El mapa chamuscado de Barreno marca el Valle |
| Valle | ¿Quién manda la vagoneta vacía? | Baja de la Cumbre con una nota: «¿Hola?». | El Rey Magma, ya calmado, señala el humo de la Tormenta |
| Tormenta | ¿Qué es la tormenta? | Es Nubarrón, triste porque se quedó solo. | La Barrena Infinita y el relevo de La Estirpe |

### 6.3 Personajes por región

| Región | Quién | Qué quiere | Frase de saludo (máximo 8 palabras) |
|---|---|---|---|
| Bosque · campamento | **Bujía**, jefa del Taller (nieta de Azadón) | Llegar a la Cumbre y traer a Nubarrón | «¡Chispas! ¡Al bosque, que hay prisa!» |
| Bosque · campamento | **Chispa**, su aprendiz | Que nunca haya un rato aburrido | «¿Picamos? ¿Corremos? ¿Las dos cosas?» |
| Bosque · Monte Pedrusco | **Abuelo Azadón** | Terminar lo que su cuadrilla dejó a medias | «La he picado entera… ¡y vuelve a crecer!» |
| Bosque · Monte Seta | **Doña Trufa** | Que las esporas no se alboroten con los truenos | «Donde caen esporas, brota piedra.» |
| Bosque · Cascada del Lago | **Capitán Percebe** (en su balsa) | Las perlas del lago… y las piezas de robot que trae la cascada | «¡Ah del taladro! El lago trae tesoros.» |
| Bosque · Cantera del Roble | **Barreno** | Que alguien calme al Gran Cantero | «El grandullón gruñe. ¡Ve con tus robots!» |
| Bosque · campamento | **Don Bellota**, vendedor | Comprarlo todo | «¡Minerales! ¡Los compro todos!» |
| Valle | Lumi, Tío Candil, Nilo, Fragua, Champi | Lo que ya tienen en `Quests.lua` y la propuesta de historia | Sin cambios, salvo que la vagoneta de Candil es el misterio central |
| Tormenta | Duna, Brisa, Chatarrón, Voltio, Pila, Nubarrón | Ídem | Nubarrón solo hace truenos y pitidos hasta que lo calmas |

### 6.4 Qué mejoraría de la historia (punto 4 de josemi, como narrador)

1. **Una pregunta por región** (tabla 6.2). Es lo que hace volver: el jugador quiere saber la respuesta, no leer una explicación.
2. **Que el abuelo viaje.** Azadón aparece en el campamento de cada región con una sola frase nueva. Al final pide perdón a Nubarrón. Abuelo, nieta y robot juntos: ese es el momento que emociona a niños y a padres.
3. **Que el defecto de Bujía tenga consecuencias.** Por las prisas, en el Valle monta un robot que estornuda chispas y quema el puente de tallos. Tiene que esperar a que lo arregles. Al final, la que antes no sabía esperar es la que espera con paciencia a que Nubarrón se atreva a bajar.
4. **Jefes guardianes, no villanos.** Cada jefe calmado (Gran Cantero, Rey Magma) entrega un trozo del **corazón de Nubarrón**. Con los dos trozos y lo que encuentras en la Cumbre se arma el final. Así cada región prepara la última.
5. **El mundo cuenta la historia sin texto.** Restos de la vieja cuadrilla en cada región (un pico clavado en el Bosque, un casco en el Valle, una foto en la Chatarrería), el trueno lejano y la vagoneta que pasa de vez en cuando.

---

## 7. Encaje con lo que ya hay y con otros hilos

* **Minas interiores:** se mantiene todo (plantas, «¡Fila completa!», renacer, Bloque de la Suerte), salvo dos cosas: no hay vestíbulo en la parcela (cada mina tiene su boca en la montaña) y las copias van por encima del mapa (§1.7). El montacargas pasa a ser la entrada de cada mina; el panel para cambiar de planta lo hace el mapa.
* **Mina privada de hoy (8 parcelas del valle):** sus mejoras (nivel, huecos, rocas más rápidas, acompañantes) pasan a valer para todas las minas. Los huecos son el total de robots que puedes dejar trabajando.
* **Combate:** el hilo de combate diseña los bichos y los jefes. Este plan solo reserva la Espesura en el Bosque y una zona de PvE por región, sin pérdidas al caer. PvP, nada por ahora.
* **Interfaz:** botones MAPA y «Volver»; pestañas del vendedor; Libro de la región.
* **Audio:** música y ambiente por región, y el balbuceo de cada personaje (con la Audio API nueva: `AudioPlayer` y `AudioEmitter`, según las buenas prácticas de Roblox de 2026).
* **Tutorial de Bujía:** los 2 primeros minutos no cambian. Cambia el destino: en vez de «Ve a la Pradera», «¡Al Monte Pedrusco!», con la boca a 8 s.

---

## 8. Iconos nuevos

Añadidos a `docs/prompts-imagenes/LISTA_COMPLETA.md` como sección **C12 Regiones, mapa y Caja Fuerte**, con su prompt y el mismo bloque de estilo. Ninguno repite un mineral ni un icono que ya esté en la lista. Se reutilizan: `map` (botón MAPA), `vault` (mina sin conexión), `zone01` a `zone12` (insignias de cada mina en el mapa), `zoneLocked`, `pinYou`, `pinGoal`, `travelSell`, `travelMines`, los retratos de Bujía, Chispa, Azadón, Nubarrón y Candil, y los bichos de la propuesta de combate.

| Archivo | Qué es | Prioridad |
|---|---|---|
| `regionBosque.png` | Insignia de la región 1 en el mapa del mundo | alta |
| `regionSetas.png` | Insignia de la región 2 | alta |
| `regionTormenta.png` | Insignia de la región 3 | alta |
| `regionDone.png` | Región terminada | media |
| `regionBook.png` | Libro de la región (objetivos) | alta |
| `pinMine.png` | Chincheta: boca de mina | alta |
| `pinCamp.png` | Chincheta: campamento | alta |
| `pinSeller.png` | Chincheta: vendedor | alta |
| `pinVault.png` | Chincheta: Caja Fuerte | alta |
| `pinRobots.png` | Chincheta: tus robots trabajando | media |
| `pinNpc.png` | Chincheta: personaje con misión | media |
| `pinBoss.png` | Chincheta: jefe de la región | media |
| `pinPve.png` | Chincheta: zona de bichos | media |
| `waypoint.png` | Poste de viaje descubierto | alta |
| `waypointOff.png` | Poste de viaje sin descubrir | media |
| `travelBack.png` | Botón «Volver» después de vender | alta |
| `vaultOres.png` | La Caja Fuerte de minerales | alta |
| `vaultDeposit.png` | Aviso: un robot ha guardado minerales | alta |
| `vaultFull.png` | Aviso: Caja Fuerte llena | media |
| `robotAssign.png` | Dejar un robot trabajando en esta mina | alta |
| `charBellota.png` | Retrato: Don Bellota | media |
| `charChampi.png` | Retrato: Champi | baja |
| `charPila.png` | Retrato: Pila | baja |
| `charTrufa.png` | Retrato: Doña Trufa | media |
| `charPercebe.png` | Retrato: Capitán Percebe | media |
| `charBarreno.png` | Retrato: Barreno | media |
| `bossCantero.png` | Jefe: Gran Cantero | media |
| `bossMagma.png` | Jefe: Rey Magma | baja |
| `heartPiece.png` | Trozo del corazón de Nubarrón | baja |
| `diaryPage.png` | Página del diario de Azadón | baja |

Si se aprueba la Caja Fuerte, `vaultOres.png` sustituye al `silo.png` de la propuesta de combate. El dibujo grande de cada mapa no es un icono: se saca de Studio (§3).

---

## 9. Partidas guardadas

Nada se renombra ni se borra. Campos nuevos en `DataService.defaultData`, que `reconcile` rellena solo en las partidas viejas:

```lua
regions = {
	gate = {},    -- [r] = true cuando el libro de la región r está completo (abre la r+1)
	book = {},    -- [r] = { [objetivo] = true } objetivos opcionales cobrados
	posts = {},   -- [idPoste] = true postes de viaje descubiertos
	seen = {},    -- [r] = true primera visita (cartel grande y música)
	tips = {},    -- tutoriales hechos: vault = true, map = true
},
robotMine = {},   -- [robot] = mina (1-12) donde trabaja; si falta, la más honda abierta
-- silo = {}      -- la Caja Fuerte: el campo que ya propone el hilo de combate, no uno nuevo
```

* `zones` sigue siendo «la mina más honda abierta». Una región está abierta si tienes abierta su primera mina y el libro de la anterior está completo.
* **Nadie pierde nada:** al cargar, una partida vieja con `zones` ≥ 5 recibe `gate[1] = true`, y con `zones` ≥ 9, `gate[2] = true`, aunque no haya visto al jefe. Lo que tenía abierto lo sigue teniendo.
* Los robots que hoy están en la mina privada pasan a la mina más honda que tengas abierta. Los del almacén siguen en el almacén.
* Minerales en la mochila, álbum, tesoros y tablones no cambian: están guardados por mineral y por número de zona.
* Si el renacer se aprueba como en su propuesta, al renacer se vuelve a cerrar `gate` (vuelves al Bosque), pero los postes descubiertos, el libro cobrado y la Caja Fuerte se conservan.

---

## 10. Fases de construcción

| Fase | Qué | Cómo se prueba | Riesgo |
|---|---|---|---|
| 0 | Este plan y las decisiones de josemi | — | — |
| 1 | **Bosque en gris** en terreno libre del place, en una copia local: terreno, montañas, caminos, campamento, 4 bocas de mina, postes y bordes. Sin arte | Medir los paseos con un cronómetro (la nota *Level Design for Roblox* trae un script que los imprime). Que alguien nuevo encuentre la primera mina sin ayuda. Contar piezas | Turno de Studio con el hilo de mapa |
| 2 | **Minas por dentro** (plantas 1 a 4 en copias por encima del mapa) y entrar y salir por la boca | Dos jugadores con Clientes y servidores: cada uno ve su copia; nadie cae al entrar; móvil simulado | Copia que tarda en cargar: espera en la entrada |
| 3 | **Vendedor, Caja Fuerte, robots en minas, VENDER y Volver, tutorial de la Caja** | `partida.py` con robots a la Caja (objetivo 10-20 %). Prueba de guardado con partidas viejas (zonas 1, 5 y 12) | Economía de robots; doble cobro al vender: una sola venta en el servidor |
| 4 | **Mapa** (mundo y región), viajes y Libro del Bosque | En PC, móvil simulado y mando. El servidor rechaza viajes a postes sin descubrir | Dibujo del mapa desfasado si cambia el Bosque |
| 5 | **Arte del Bosque**, luz por región, SLIM, música, Espesura y Gran Cantero (con el hilo de combate), camino de Azadón | Móvil real: piezas, memoria y FPS frente a los topes del §1.6 | Memoria en móvil; SLIM pide Team Create |
| 6 | **Se muda la aparición al Bosque** y se retiran las zonas cuadradas 1 a 4 y sus 8 puestos | Embudo de analítica por mina y por región; primera hora de 5 jugadores nuevos | Pruebas de hoy que esperan las zonas cuadradas |
| 7 y 8 | **Valle** y **Tierras**, con la misma receta | Ídem; decidir mismo place o place aparte con los números de la fase 6 | Tamaño del place |

El renacer y el Bloque de la Suerte de la propuesta de minas pueden entrar a partir de la fase 3: no dependen del arte.

### Riesgos principales

1. **Tamaño del trabajo.** Tres regiones grandes son mucho. Por eso se construye una, se prueba con jugadores y se repite.
2. **Paseos aburridos.** Un bosque grande puede ser un bosque vacío. Se mide cada paseo y se rellena o se acorta.
3. **Móvil.** Terreno grande y muchos árboles. Topes del §1.6 y prueba en un móvil real antes del arte final.
4. **Minas debajo del mapa.** Corregido: por encima (§1.7).
5. **Economía.** El jefe y el libro alargan la región; los robots a la Caja cambian de dónde salen las monedas. Hay que simularlo antes de la región 2.
6. **Dos «mundos abiertos».** El de `docs/mundo-abierto` y este. Hay que decidir (decisión 4).

---

## 11. Decisiones de josemi (aprobadas el 19-12)

1. **¿3 regiones grandes de 4 minas?** Recomiendo que sí: Bosque Pedrusco (minas 1-4, con cobre, plata, oro y diamante), Valle de las Setas Gigantes (5-8, con el rubí) y Tierras de la Tormenta (9-12). El renacer coincide con terminar cada región. La otra opción, 12 regiones (una por zona), da regiones de minutos y 12 mundos que construir.
2. **¿Cómo se llama la reserva de minerales?** Recomiendo **la Caja Fuerte**. Otras: Almacén Maestro, Gran Cofre.
3. **¿Dónde se aparece?** Recomiendo en el campamento del Bosque, bajo el Roble Abuelo: la plaza de hoy se muda allí y Bujía tiene su Taller en cada campamento. La otra opción es dejar la plaza como centro con portales a cada región (un paseo más antes de picar).
4. **¿Qué hacemos con el mundo abierto de 9 biomas?** Recomiendo dejarlo parado y usarlo más adelante para el PvP voluntario.

**Respuesta de josemi (19-12, 04:19 UTC): «Sí, lo acepto».** Quedan aprobadas las 4 opciones recomendadas: 3 regiones de 4 minas, la Caja Fuerte, aparecer en el campamento del Bosque y guardar el mundo abierto para el PvP de más adelante.

---

## 12. Fuentes consultadas

* **Código** (`qa-clasica/studio/src`): `Config/Fields.lua` (12 zonas en 3 regiones), `Config/Quests.lua` (personajes de zona), `DataService.lua` (`zones`, `missions`, `boardLevels`, `stored`, `mine`).
* **Propuestas del 19-12:** minas interiores, historia y combate. **ESTADO** del 17-12: puestos de venta y ritmo; radios de carga y piezas.
* **Bóveda:** *Map Layout Rules* está **bloqueada** (nota VIP); en su lugar, *Level Design Principles - Flow Sightlines and Landmarks* (señales en orden luz, movimiento, silueta, aberturas y texto; camino principal que el 80 % encuentra solo; puntos de referencia de 3 a 5 grados; umbrales con dos cambios a la vez → aplicado en el Roble Abuelo, las bocas iluminadas y el borde de la Espesura), *Level Design for Roblox* (16 studs/s; un paseo de 460 studs que aburría → primera mina a 8 s y postes de viaje), *Zone and Biome Art Direction* (un acento por zona, forma distinta y luz por zona en el cliente → acentos verde, violeta y amarillo, y setas redondas frente a picos), *Instanced Interiors - Pooled House and Room Copies for Many Players* (copias por encima del mapa, separación mayor que el radio de carga, menos de 10.000 studs del centro, place aparte para lo grande → corrección del §1.7 y §2.5).
* **Documentación oficial** (19-12-2026): *Instance streaming* (modelos atómicos, `RequestStreamAroundAsync`, nivel de detalle), *SLIM* (requisitos: place guardado en Roblox, Team Create, modelos anclados) y `Workspace.FallenPartsDestroyHeight`. Buenas prácticas de Roblox de diciembre de 2026: cámara ortográfica para vistas cenitales, SLIM para modelos lejanos y Audio API.
* **Descartado:** 12 regiones de una zona; minerales nuevos para el Bosque (se perderían los 60 iconos ya hechos y la economía medida); mover el rubí al Bosque; minas debajo del mapa; precios distintos por vendedor (obligarían a explicar otra regla).
