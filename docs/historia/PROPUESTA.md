# La historia de DRILLVERSE · versión final (aprobada, sin implementar)

19-12-2026 · Hilo de historia. **josemi aprobó todo lo pendiente del lore el 19-12 a las 04:12 UTC** («acepta todo lo que esté pendiente del lore… mañana te sigo si algo no me mola»). Solo diseño: no he tocado el código, el place ni Studio. Los textos listos para meter en el juego están en [`Dialogos.lua`](Dialogos.lua), en esta misma carpeta. Esta versión se ajusta al plan de regiones (`docs/regiones/PLAN.md`): **3 regiones grandes de 4 minas cada una** (Bosque Pedrusco, Valle de las Setas Gigantes y Tierras de la Tormenta), **un vendedor por región** (Don Bellota, Champi y Pila) y **la Caja Fuerte** como reserva de minerales.

**Reparto con el plan de regiones.** El plan manda en el mapa, las minas, los minerales, la Caja Fuerte y su tutorial (§5.3 del plan), y ya trae un resumen de la historia (§6 del plan). Este documento manda en la historia: la regla del mundo, los personajes, el guion del primer minuto, los diálogos y el lore de cada mina. Donde los dos decían cosas distintas, lo he resuelto en la sección 8 y lo marco con «(ajuste al plan)».

**Fuentes:** `src/shared/Config/Quests.lua`, `Legacy.lua`, `Drills.lua` y `Combat.lua` de esta rama; `studio/src` (la copia jugable: `Quests.lua`, `GuideController.lua`, `StarterQuarry.lua`); `docs/COMBATE.md`, `RETENCION.md` e `INTRO.md`; las propuestas `docs/regiones/PLAN.md`, `docs/minas-interiores/PROPUESTA.md` y `docs/combate-robots/PROPUESTA.md`; la sección de Bujía de ESTADO. Notas de la bóveda (ninguna bloqueada): «Writing Dialogue for Roblox Players», «Lore Delivery Without Walls of Text», «Quest Writing and Hooks» y «Onboarding by Genre - The First Five Minutes».

---

## 0. Qué entra en el juego y qué no (lo último que ha dicho josemi)

josemi, 19-12 a las 04:13 UTC: «no metamos mucha historia… lo que quiero es que entiendan el juego y lo jueguen más». Así que este documento se divide en dos:

- **Entra en el juego:** solo lo que está en [`Dialogos.lua`](Dialogos.lua). Son 33 frases de 2 a 6 palabras, y todas dicen qué hacer: pica, vende, compra un taladro, ve a la mina, abre la Caja Fuerte. A eso se suman el saludo corto de cada personaje (más corto que el de hoy), una frase por vendedor y las correcciones de textos que ya existen. El balbuceo acompaña a cada bocadillo.
- **Se queda como documento de lore, sin integrar:** todo lo demás (Nubarrón, la vagoneta vieja y sus notas, los trozos del corazón, Azadón en cada campamento, el final, el diario). Sirve para que el arte, la música y los nombres sean coherentes. Si algún día se quiere más historia, ya está escrita.
- **Lo único de lore que ayuda a jugar** y por eso sí entra: la tercera roca vuelve a brotar delante del jugador con «¡Mira! La piedra vuelve.», y así entiende que las rocas reaparecen.

En el guion de la sección 5.1, los bocadillos que no dicen qué hacer («¡Otra! ¡Otra!», «¿Oyes eso?…») quedan fuera; los momentos se mantienen con gestos y sonidos.

## 1. Lo que ya está decidido

| Tema | Decisión | Quién |
|---|---|---|
| Bujía y Azadón | **Bujía es la nieta del Abuelo Azadón.** | josemi, 19-12 |
| Cómo hablan | **Balbuceo propio por personaje y texto corto, directo y al grano.** | josemi, 19-12 |
| El Señor de la Tormenta | Nubarrón, el robot triste al que se calma y que se hace tu amigo. | josemi, 19-12 |
| El mundo | 3 regiones grandes de 4 minas metidas en montañas. | Plan de regiones, aceptado por josemi el 19-12 |
| La reserva | **La Caja Fuerte**: una por jugador, con una puerta en el campamento de cada región. | Plan de regiones, aceptado el 19-12 |
| Vendedores | Don Bellota (Bosque), Champi (Valle) y Pila (Tormenta). Los mismos precios en los tres. | Plan de regiones, aceptado el 19-12 |
| Combate | Primero PvE, sin perder nada al caer. El PvP, de momento nada. | josemi, 19-12 |

**Regla de texto:** cada bocadillo tiene **entre 2 y 6 palabras, y nunca más de 8**; como mucho dos bocadillos seguidos y nunca un botón «Siguiente». El plan de regiones pone de 3 a 8; el tope es el mismo, solo apunto más bajo. Lo importante va siempre también en un icono y en el mundo.

---

## 2. Qué mejoraría de la historia, como storyteller

Las cinco primeras mejoras son las que hacen que enganche; las demás la pulen. El plan de regiones ya recoge varias (§6.4 del plan), y las uno aquí para que estén en un solo sitio.

1. **Una regla que lo explique todo: «la piedra crece de lo que tiene alrededor».** Entre raíces crece cobre; bajo las setas, esporita; en el lago, conchas y aguamarina; en el volcán, obsidiana. Explica por qué cada mina tiene sus minerales, por qué las rocas vuelven a salir, por qué lo mejor está dentro de las montañas (son piedra que lleva siglos creciendo) y por qué existe el renacer: la piedra vuelve a crecer sobre tus minas y las deja más ricas. Un niño de 5 años lo entiende viéndolo y un adulto lo reconoce como coherente.
2. **Que se vea desde el minuto 1 lo que quiere Bujía.** En su Taller hay una plataforma de robot vacía con la silueta de Nubarrón pintada en la pared. No hace falta decir nada. Al final, Nubarrón ocupa ese hueco.
3. **Una pregunta y una respuesta por región** (tabla del plan, §6.2, que adopto en la sección 6). Cada región se cierra y deja otra pregunta, como los capítulos de una serie.
4. **Nubarrón se ve desde el principio:** al fondo del cielo, hacia las Tierras de la Tormenta, hay una nube con dos luces como ojos que a veces parpadean. Se ve desde el campamento del Bosque. Nadie la explica.
5. **Que los protagonistas cambien.** Bujía, impaciente, aprende a esperar: al final es ella quien espera a que Nubarrón se atreva a bajar. Azadón, fanfarrón, aprende a decir la verdad: viaja contigo de región en región, con una frase nueva en cada campamento, y al final pide perdón a Nubarrón. Abuelo, nieta y robot juntos es el momento que emociona a niños y a padres.
6. **Jefes guardianes, no villanos** (idea del plan). El Gran Cantero y el Rey Magma, ya calmados, te dan cada uno un trozo del corazón de Nubarrón. Con los dos y lo que encuentras en la Cumbre se arma el final. Así cada región prepara la última.
7. **Un chiste que se repite:** el Minibot estornuda chispas cuando está contento. Los robots de Bujía, cuanto más nuevos, más fuerte estornudan.
8. **Que el jugador ponga algo suyo:** el nombre de su Minibot. *Ojo:* cualquier texto escrito por el jugador tiene que pasar por el filtro de texto de Roblox (`TextService`), como los nombres de mascotas.
9. **Volver mañana sin urgencia falsa:** cada día la vagoneta vieja trae una nota corta de Nubarrón («¿Hay alguien?», «Hoy llueve. Como siempre.»). Si faltas un día, la nota te espera; no se pierde nada.
10. **El mundo cuenta la historia sin texto** (idea del plan): un pico clavado en el Bosque, un casco en el Valle, una foto en la Fábrica Enterrada. Y los nombres de la vieja cuadrilla tallados en el Roble Abuelo (sección 6).

---

## 3. La historia base

### En una frase (para un niño de 5 años)

> **En Drillverse la piedra crece como las plantas. Ayuda a Bujía a construir robots y llega hasta la Cumbre de la Tormenta.**

### Completa (para el de 10, el de 15 y los padres)

- **Había una vez** un mundo, Drillverse, donde la piedra crece como las plantas, y crece de lo que tiene alrededor. Por eso cada mina tiene sus minerales, y las montañas guardan los mejores dentro.
- **Cada día** los mineros pican, venden a los vendedores de cada campamento y llevan piezas al **Taller de Bujía**, donde ella monta robots. Los robots se quedan picando en las minas y guardan lo que sacan en la **Caja Fuerte**.
- **Un día**, hace muchos años, el **Abuelo Azadón** y su cuadrilla cruzaron el Bosque y el Valle y subieron a la Cumbre con su mejor robot, **Nubarrón**. Se levantó una tormenta enorme, se asustaron y bajaron corriendo. Nubarrón se quedó arriba, solo.
- **Por eso** la Cumbre está siempre llena de rayos, y los truenos alborotan la piedra y a los bichos de todo Drillverse: los cubos gruñones, los jefes y la fauna de cada zona salvaje. Al taladrarlos se calman y sueltan minerales.
- **Y por eso** cada día baja de la Cumbre una vagoneta vieja con una nota. Nadie sabe quién la manda.
- **Hasta que llegas tú.** Bujía, la nieta de Azadón, lleva toda la vida queriendo traer de vuelta al robot de su abuelo. Contigo por fin tiene a alguien que pica lo bastante para llegar.
- **Y al final** descubres que el Señor de la Tormenta es Nubarrón. No es malo: está triste porque se quedó solo, y la vagoneta era su forma de pedir compañía. Con los trozos de su corazón lo calmas, Azadón le pide perdón, baja contigo al campamento, ocupa su plataforma en el Taller y te da la **Barrena Infinita** (el taladro 14, que ya existe). Con ella se hace el relevo de La Estirpe.

### Cómo encajan los sistemas

- **Regiones y minas:** la regla de la piedra. Los minerales los fija el plan (§0) sin tocar sus números.
- **Robots:** Bujía los monta con tus piezas; las cajas «de Chatarra», «de Engranajes» y «Estelar» son sacos de piezas. Picando dentro de las minas, llenan tu Caja Fuerte.
- **La Caja Fuerte, una por jugador con una puerta en cada campamento:** Bujía la conectó con tubos que recorren todo Drillverse. Por eso lo que guardan tus robots en el Bosque lo puedes vender en el Valle.
- **Renacer** (al terminar cada región, aprobado en el hilo de minas): la piedra vuelve a crecer sobre tus minas. Empiezas de nuevo con más experiencia (las mejoras permanentes) y la montaña es más rica. Bujía: «¡Ha vuelto a crecer! Y mejor.»
- **La Estirpe** (`Legacy.lua`): al pasar la Barrena Infinita a tu heredero, tu minero se queda como estatua y el mundo pasa de Era. La piedra se hace más vieja, más dura y más valiosa, que es justo lo que hacen `ERA_HARDNESS` y `ERA_VALUE`. Los personajes pasan a ser sus nietos (Bujía II).
- **Brainbots:** los inventos más locos de Bujía, robots de broma montados con lo primero que encuentra. Nombres y diseños, en el hilo de combate.
- **Navidad:** solo es una capa de temporada. Bujía lleva gorro: «¡Chispas, hasta la piedra nieva!».
- **PvP:** aparcado.

---

## 4. Los personajes

| Personaje | Qué quiere | Su defecto | Cómo cambia | Balbuceo |
|---|---|---|---|---|
| **Tú, el minero nuevo** | Picar, tener robots y llegar arriba | — | — | No habla |
| **Bujía**, jefa del Taller, nieta de Azadón | Traer de vuelta a Nubarrón | Impaciente: monta tan rápido que los robots estornudan chispas | Aprende a esperar | Agudo y rápido. Muletilla: «¡Chispas!» |
| **Abuelo Azadón** | Terminar lo que su cuadrilla dejó a medias | Fanfarrón: exagera y esconde que le da pena | Confiesa y pide perdón | Grave y lento, con risa |
| **Chispa**, aprendiz de Bujía | Que nunca haya un rato aburrido | Hace mil cosas a la vez | — (alivio cómico) | Saltarín |
| **Nubarrón**, el Señor de la Tormenta | Compañía | Cuando está triste, truena | De tormenta a amigo | Solo truenos y pitidos hasta que se calma |
| **Personaje de cada mina** (los 12 de hoy) | Algo de su mina (sección 6) | Uno cada uno | Cierra una pista | El tono de su región |
| **Don Bellota, Champi y Pila**, vendedores | Comprarte minerales | Una manía cada uno (sección 6) | — | Ardilla, «plop» y pitidos (plan §4) |

**Bujía, primer saludo** (sustituye a `hello`): «¡Hola! Soy Bujía, jefa del Taller.» · «¡Juntos llegaremos a la Cumbre!»
**Azadón, primer encuentro:** «¿Te manda mi nieta? ¡Entonces vales!» · «Piqué este monte entero… ¡y creció!»

**Azadón de viaje** (una frase nueva en cada campamento, la primera vez que llegas):
- Bosque: «Aquí empezó mi cuadrilla.»
- Valle: «Aquí ya teníamos miedo.»
- Tormenta: «Aquí le dejamos solo.»

---

## 5. El primer minuto y la Caja Fuerte

### 5.1 Guion: de entrar a la primera roca

**Meta:** primer golpe antes de 5 s con el control en la mano; primera roca antes de 15 s. Nadie tiene que leer.

**La intro de logos** dura hoy unos 12 s (`Intro.Times`). Propongo que la primera vez dure como mucho lo que tarde en cargar y que desde la segunda visita se salte sola.

El segundo 0 es cuando el jugador puede moverse. El plan de regiones mantiene los 2 primeros minutos y recomienda aparecer en el campamento del Bosque, bajo el Roble Abuelo. El guion sirve igual allí que en la cantera de la plaza de hoy. «Nuevo» marca lo que aún no existe.

| Momento | Quién dice qué (balbuceo y texto) | Gesto | Para quien no lee |
|---|---|---|---|
| 0 s | Bujía: **«¡Por fin! ¡Un minero!»** | Saluda (`Pose = "wave"`, ya existe) y da un saltito (nuevo) | Cámara mirando a Bujía y a la roca que brilla detrás. Chispazo. |
| 1,5 s | Bujía: **«¡Pica esa roca!»** | Señala con la llave inglesa (nuevo) | Contorno y flecha en la roca; tarjeta «¡Pica aquí!» con «Mantén el dedo sobre la roca» (ya existe). |
| 11 s, solo si no ha golpeado | — | Vuelve a señalar | Mano animada sobre la roca (nuevo), solo la primera vez. |
| Primer golpe | — (que se oiga el taladro) | Aprieta los puños | Chispas, número y vibración (ya existe). |
| Primera roca | **«¡Chispas! ¡Qué brazo!»** | Aplaude | Minerales a la mochila. Tarjeta 1/5. |
| 2.ª roca | **«¡Otra! ¡Otra!»** | Saltito | Flecha a la siguiente. |
| 3.ª roca | **«¡Mira! La piedra crece.»** | Señala la primera roca | La primera roca vuelve a brotar despacio, con un «plop» (nuevo). **Se enseña la regla del mundo sin explicarla.** |
| 4.ª roca | **«¡Una más!»** | Se frota las manos | Tarjeta 4/5. |
| 5.ª roca (unos 40 s) | **«¡Con esto, un robot!»** | Corre hacia ti y da vueltas con la llave; nube de chispas (nuevo) | Aparece el Minibot (ya existe), pita y estornuda chispas. |
| +3 s | **«¡Minibot! Pica contigo.»** | Palmadita al robot | El Minibot pica a tu lado. |
| Unos 50 s | **«¡Ahora, a vender!»** | Señala a Don Bellota | Flecha a Don Bellota; el botón VENDER se ilumina. |
| Primera venta | Don Bellota: **«¡Minerales! ¡Los compro todos!»** | Los mete en su tronco hueco | Monedas al marcador; tarjeta con el precio del Taladro de mano. |
| Después | Bujía: **«¿Oyes eso? Luego te cuento.»** | Mira al cielo | Trueno lejano; los ojos de la nube parpadean (nuevo). **Primer gancho.** |

Después, como dice el plan (§7): «¡Al Monte Pedrusco!», con la boca de la mina a 8 s.

### 5.2 Tutorial de la Caja Fuerte

El tutorial es el del plan de regiones (§5.3): sale la primera vez que un robot guarda algo, tiene 6 pasos y ninguno pide «Siguiente». Lo doy por bueno y solo propongo tres retoques de texto para que suene a cada personaje y quepa en 6 palabras:

| Paso del plan | Texto del plan | Propuesta |
|---|---|---|
| 1 | «¡Tu robot ha guardado minerales!» | Bujía: **«¡Tu robot guardó minerales!»** |
| 2 | «Están en la Caja Fuerte. ¡Ven!» | Igual. |
| 4 | Don Bellota: «¡Eso lo compro yo!» | Igual. |
| 5 | «Pon más robots en más minas.» | Bujía: **«¡Más robots, más minas!»** |
| 6 | «Y VENDER te trae aquí.» | Bujía: **«VENDER te trae aquí.»** |

Y un detalle de historia para el paso 3: cuando la puerta redonda se abre, se ve un tubo de Bujía escupiendo minerales dentro. Así se entiende sin texto que la Caja está conectada con las minas.

---

## 6. Lore por región y por mina

Los nombres de las regiones, las minas, los minerales y los vendedores son los del plan de regiones (§0 y §4). Lo nuevo de aquí: la identidad de cada sitio en una frase, el porqué de sus minerales (la regla de la piedra), el papel de cada personaje en la historia y las frases extra de los vendedores.

### 6.1 Región 1 · Bosque Pedrusco (minas 1 a 4)

**Al entrar por primera vez:** «Bosque Pedrusco. Aquí empezó todo.»
**Pregunta que abre:** ¿por qué se fue la vieja cuadrilla de Azadón? **Respuesta:** la tormenta les asustó y dejaron solo a Nubarrón. **Pista a la siguiente:** el mapa chamuscado de Barreno marca el Valle.

| Mina | Por qué esos minerales | Personaje y su papel | Saludo (2 a 6 palabras) |
|---|---|---|---|
| **Monte Pedrusco** (1) | La piedra crece entre raíces viejas: arcilla, carbón, cobre y, en lo hondo, oro. | **Abuelo Azadón**, fanfarrón. Presume; al final de su camino, confiesa. | «¿Te manda mi nieta? ¡Entonces vales!» |
| **Monte Seta** (2) | Donde caen esporas brota piedra blanda: musgorita, esporita y jade. Las setas pequeñas anuncian el Valle. | **Doña Trufa**: los truenos le alborotan las esporas. Primera prueba de que la tormenta llega a todo Drillverse. | «Donde caen esporas, brota piedra.» |
| **Cascada del Lago** (3) | La piedra crece con el agua: conchas, coral rosa, aguamarina y perlas. | **Capitán Percebe**, en su balsa (ajuste al plan: ya no hay playa). La cascada trae piezas de robot caídas de muy arriba. | «¡Ah del taladro! El lago trae tesoros.» |
| **Cantera del Roble** (4) | Piedra dura y antigua: granito, hierro, plata, malaquita y diamante. | **Barreno** guarda el mapa chamuscado. Jefe: **el Gran Cantero**, guardián del túnel al Valle; calmado, te da el **primer trozo del corazón de Nubarrón**. | «El grandullón gruñe. ¡Ve con robots!» |

**El Roble Abuelo** (el árbol del campamento): en su tronco están tallados los nombres de la vieja cuadrilla y un dibujo de Nubarrón con un corazón. Propongo que el nombre del árbol venga de ahí: fue el campamento de Azadón cuando era joven.

**El túnel cerrado al Valle** (pista del primer día): de vez en cuando, por debajo de la puerta del túnel asoma la vagoneta vieja y vuelve a irse. Desde el primer día se sabe que algo viene de más allá.

**Vendedor: Don Bellota.** Tendero bajito con gorro de bellota que lo guarda todo en un tronco hueco. Su manía: lo sacude todo junto a la oreja antes de pagar. Frases del plan: «¡Minerales! ¡Los compro todos!» · «Pago bien. Bueno… pago.» · «¡Vuelve pronto, que me aburro!». Propongo una más para cuando vendes un mineral legendario: **«¡Uy! Esto suena a tesoro.»**

### 6.2 Región 2 · Valle de las Setas Gigantes (minas 5 a 8)

**Al entrar por primera vez:** «Valle de las Setas Gigantes. Aquí todo brilla.»
**Pregunta que abre:** ¿quién manda la vagoneta? **Respuesta:** baja de la Cumbre con una nota que dice «¿Hola?». **Pista a la siguiente:** el Rey Magma, ya calmado, señala el humo de la Tormenta.

Las setas crecen tan grandes porque las calienta el volcán y las riega el glaciar (lo dice el plan). Con la regla de la piedra, cada mina del Valle crece de una cosa distinta.

| Mina | Por qué esos minerales | Personaje y su papel | Saludo |
|---|---|---|---|
| **Monte Cristal** (5) | La piedra crece del eco y se vuelve cristal: amatista, cuarzo y ópalo. | **Lumi**: los cristales cantan siempre la misma melodía triste. Nadie sabe de quién es (se descubre en la región 3). | «Los cristales cantan. ¡Escucha!» |
| **Mina del Candil** (6) | Vetas viejas y abandonadas: estaño, plomo, pirita y oro antiguo. | **Tío Candil**. Aquí da vueltas la vagoneta vieja: la sigues y encuentras la nota «¿Hola?». **Es el centro del misterio.** | «Esa vagoneta va sola. Ni preguntes.» |
| **Pico Escarcha** (7) | La piedra crece muy despacio en el frío: escarcha, cobalto, platino. | **Nilo**: bajo el hielo hay robots congelados de la vieja cuadrilla. Bujía repara uno para ti. | «Brrr. Lo bueno está bajo el hielo.» |
| **Volcán Burbujeante** (8) | La piedra crece del fuego: obsidiana, azufre y rubí. | **Fragua** forja piezas para aguantar la tormenta. Jefe: **el Rey Magma**; calmado, te da el **segundo trozo del corazón**. | «Con este calor, mejores robots.» |

**El fallo de Bujía en el Valle** (idea del plan, suavizada): por las prisas monta un robot que estornuda tantas chispas que **llena de humo el puente de tallos** y nadie puede cruzar hasta que lo arreglas. El plan decía «quema»; con «humo» se mantiene la consecuencia sin fuego destructivo.

**Vendedor: Champi.** Una seta con patas que tiene el mostrador en su propio sombrero. Su manía: se queda dormido entre frase y frase. Frases del plan: «Plop. ¿Qué me traes hoy?» · «Brillan bonito. Te los compro.». Propongo una más para el mineral legendario: **«Plop… ¡plop! ¡Qué maravilla!»**

### 6.3 Región 3 · Tierras de la Tormenta (minas 9 a 12)

**Al entrar por primera vez:** «Tierras de la Tormenta. Aquí se quedó.»
**Pregunta que abre:** ¿qué es la tormenta? **Respuesta:** es Nubarrón, triste porque se quedó solo. **Final:** la Barrena Infinita y el relevo de La Estirpe.

| Mina | Por qué esos minerales | Personaje y su papel | Saludo |
|---|---|---|---|
| **Ruinas del Faraón** (9) | La piedra crece enterrada en arena: turquesa, lapislázuli y el Ojo del faraón. | **Arqueóloga Duna**: los murales muestran un robot nube que ayudaba a mineros de hace siglos. Responde a la canción del Monte Cristal: era la de Nubarrón. | «Estas ruinas eran una mina.» |
| **Islas Colgantes** (10) | La piedra crece ligera y sube: nubita, celestita, pluma solar. | **Pilota Brisa**: desde su avión se ve que la tormenta tiene forma de cara triste. | «Desde aquí se ve todo.» |
| **Fábrica Enterrada** (11) | La piedra crece sobre metal viejo: chatarra, circuitos y titanio. | **Chatarrón**: entre la chatarra aparece el viejo casco de Nubarrón con una foto de la cuadrilla. Bujía se emociona. | «Aquí todo fue un robot.» |
| **Cumbre de la Tormenta** (12) | La piedra crece de los rayos: galvanita, electrum y Ojo del huracán. | **Voltio** te lleva hasta Nubarrón. Con los dos trozos del corazón y el tercero que está en la Cumbre, lo calmas. Azadón le pide perdón. | «Cada rayo deja energía.» |

**El final** (cuatro bocadillos como mucho, sin pulsar nada; el resto lo cuentan las imágenes):
1. Nubarrón truena y se le iluminan los ojos.
2. Azadón: **«Perdona, amigo. Volvimos tarde.»**
3. Nubarrón pita, contento, y deja de llover por primera vez.
4. Bujía, despacio: **«Ya estamos aquí. Vamos a casa.»**

Después Nubarrón baja con vosotros al campamento, ocupa su plataforma del Taller y te da la Barrena Infinita.

**Vendedor: Pila.** Robot pequeño en forma de pila que se recarga con minerales. Su manía: cuando está contento se le encienden las rayitas de carga. Frases del plan: «¡Bip! Minerales igual a energía.» · «¡Carga completa! Gracias, minero.». Propongo una más para el mineral legendario: **«¡Bip bip! ¡Sobrecarga de alegría!»**

### 6.4 Cómo llega todo esto al jugador

- **Todos:** el cartel de región con una frase, la nube con ojos en el cielo, la vagoneta vieja y los restos de la cuadrilla.
- **Curiosos:** la frase de Azadón en cada campamento y la nota diaria de la vagoneta.
- **Obsesionados:** las páginas del diario de Azadón (cuatro por región, en rocas raras, como dice el Libro del Bosque del plan). Completarlas da un sombrero, nunca poder.

---

## 7. Lo que dice la investigación

| Idea | Fuente | Cómo la aplico |
|---|---|---|
| En un simulador el tutorial es el propio bucle: lo primero, a uno o dos pasos; la primera venta paga la primera mejora; el riesgo es un paseo largo al principio. | Bóveda, «Onboarding by Genre» | La primera roca a la vista; la boca de la primera mina a 8 s (plan §1.2). |
| Cada palabra cuesta medio segundo de atención; un comentario de paso tiene de 3 a 8 palabras; como mucho 3 pantallas antes de actuar; quien salta todo debe saber qué hacer. | Bóveda, «Writing Dialogue for Roblox Players» | Bocadillos de 2 a 6 palabras que no paran el juego; la instrucción va en la tarjeta y en el mundo. |
| Señales visuales antes que texto, también para quien aprende a leer. Pistas por tiempo solo a quien se atasca (ejemplo: a los 11 s). Tutoriales contextuales al usar algo por primera vez. | [Roblox, Onboarding techniques](https://create.roblox.com/docs/production/game-design/onboarding-techniques) | Mano a los 11 s; tutorial de la Caja Fuerte solo cuando llega el primer mineral. |
| La historia en capas (todos, curiosos, obsesionados). Mejor una pregunta que una explicación. | Bóveda, «Lore Delivery Without Walls of Text» | Pregunta y respuesta por región; diario de Azadón. |
| Objetivos con verbo, cantidad, objeto y lugar; el mismo nombre en tarjeta, cartel y personaje. | Bóveda, «Quest Writing and Hooks» | Un solo nombre por cosa (sección 8). |
| El primer minuto busca un «¡hala!», no enseñar todo. | [Sostav, el primer contacto en juegos móviles](https://www.sostav.ru/blogs/161815/66414) | El «¡hala!» es ver a Bujía montar tu robot. |
| Esqueleto de historia: «Había una vez… Cada día… Un día… Por eso… Hasta que…». | [Story Spine, de Kenn Adams](https://www.tckpublishing.com/story-spine/) | Historia base de la sección 3. |
| Las calificaciones Mínima y Leve entran en Roblox Kids (5 a 8) y Roblox Select (9 a 15). | [Roblox, Content ratings](https://create.roblox.com/docs/production/promotion/content-ratings) | Bichos y jefes que se calman y sueltan minerales; sin sangre ni remates que atraviesen. |
| Los niños que aún no leen se manejan mejor con voz y con símbolos concretos. | [Símbolos en apps para preescolares](https://faculty.washington.edu/alexisr/HiddenSymbols.pdf), [Adobe, interfaz sin texto](https://blog.adobe.com/en/publish/2019/10/29/text-free-ui-kit-accessible-voice-ar-design) | Balbuceo por personaje e iconos concretos. |

---

## 8. Incoherencias y su arreglo

### 8.1 Entre el plan de regiones y la historia (nuevas)

| # | Qué pasa | Arreglo |
|---|---|---|
| A | **Dos vagonetas.** El plan pone vagonetas cargadas que salen de las minas con lo de tus robots (§5.1 del plan), y la historia tiene la vagoneta misteriosa. Un niño las confundirá. | Las de los robots son **nuevas, naranjas, del Taller**, y van llenas. La misteriosa es **vieja, oxidada, con un rayo pintado**, va vacía con una nota y hace un chirrido propio. Nunca salen a la vez en el mismo sitio. |
| B | El Valle pregunta «¿quién manda la vagoneta?», pero sin pista previa la pregunta llega tarde. | La vagoneta asoma bajo la puerta del túnel del Bosque (sección 6.1). |
| C | «Roble Abuelo» y «Abuelo Azadón»: dos «abuelos» sin relación. | Que tenga relación: fue el campamento de su cuadrilla y lleva sus nombres tallados. |
| D | Percebe saluda con «La marea trae perlas», pero en el plan su mina es una cascada en un lago. | «¡Ah del taladro! El lago trae tesoros.» (ya en el plan, §6.3). |
| E | En el plan, el robot de Bujía «quema el puente de tallos». | «Lo llena de humo» (sección 6.2). |
| F | En la versión 2 de esta propuesta, Champi era un niño con gorro de seta; en el plan es una seta con patas. | Gana el plan. |
| G | El plan pone «Monte Seta» en el Bosque y «Valle de las Setas Gigantes» después. | Es coherente: las setas pequeñas anuncian las gigantes. Solo hay que cuidar que el icono de Monte Seta sea pequeño y verde, y el del Valle, gigante y violeta. |

### 8.2 En el texto actual del juego (de las versiones anteriores)

Rutas relativas a `qa-clasica/`. «Rama» es `src/`; «copia jugable» es `studio/src/`.

| # | Qué pasa | Dónde | Arreglo |
|---|---|---|---|
| 1 | Bujía saluda «Ayúdame y te doy robots» sin decir para qué. | `Quests.lua` (rama 61; copia jugable 71) | Saludo de la sección 4. |
| 2 | La misión 2 de Bujía tiene tres versiones: vender 40 (rama), vender 1 «en el puesto verde» (copia jugable) y 15 monedas (ESTADO). | `Quests.lua`, ESTADO | Elegir una. Texto: «Vende a Don Bellota». |
| 3 | El sitio de venta tiene tres nombres: «puesto de VENDER», «puesto verde» y «Vender». | `Quests.lua`, `GuideController.lua` | Botón VENDER y vendedor con nombre. Los 32 puestos verdes desaparecen con las zonas cuadradas (plan §4). |
| 4 | La tienda de taladros se llama «Taller» en la copia jugable y «tienda de Taladros de la plaza» en la rama. | `GuideController.lua` (copia jugable 216; rama 130) | **Taller de Bujía**, que hay en cada campamento (plan, decisión 3). |
| 5 | La guía de la rama aún puede decir «Habla con la Jefa Bujía: te dará tu primera misión», aunque en la copia jugable la cadena empieza sola. | `GuideController.lua` (rama 105; copia jugable 183) | Que no salga al entrar. |
| 6 | Azadón dice que ha picado la pradera entera, y está llena de rocas. | `Quests.lua` | En el juego, el saludo corto de `Dialogos.lua` («¡Hola! Pica y te premio.»); la frase de lore «Piqué este monte entero… ¡y creció!» queda sin integrar. |
| 7 | La cadena de Bujía acaba en «Llega a la Cumbre» y no pasa nada al llegar. | `Quests.lua` | El final de la sección 6.3. |
| 8 | Hay dos listas de jefes: la de eventos (Gusano Gigante, Gólem de Magma, Coloso de Cristal, Devorador Estelar) y la de combate (Gran Cantero, Rey Magma, Señor de la Tormenta). | `docs/RETENCION.md`, `Combat.lua` | Uno por región, el de combate (como el plan). Los de eventos se rebautizan o se quitan. |
| 9 | Nombres repetidos: robot «Golem» y «Gólem de Magma»; robot «Coloso» y «Coloso de Cristal»; personaje «Chispa» y heredero «Chispa»; heredero «Coral» y mina de coral. | `Quests.lua`, `Legacy.lua` (`HEIR_NAMES`), `RETENCION.md` | Rebautizar los jefes de eventos y quitar «Chispa» y «Coral» de `HEIR_NAMES`. |
| 10 | Los enemigos son cubos con brazo-taladro sin motivo, y el remate «atraviesa al enemigo». | `Combat.lua`, `docs/COMBATE.md` | Cubos gruñones alborotados por los truenos; el remate los hace estallar en confeti de minerales. |
| 11 | «Ese grandullón me rompió dos brocas. Devuélveselas» se entiende al revés. | `Legacy.lua`, `LESSONS[6]` | «Ese jefe es duro. ¡Tú puedes!» (en `Dialogos.lua`) |
| 12 | «Lo de ahí abajo muerde» asusta de más para 5 años. | `Legacy.lua`, `LESSONS[4]` | «Hay bichos. ¡Ve con robots!» (en `Dialogos.lua`) |
| 13 | Los descendientes conservan el tratamiento: «Abuelo Azadón II». | `Legacy.descendant` | Quitar Abuelo, Tío, Doña, Capitán, Pilota, Arqueóloga y Don al poner el número. |
| 14 | El bocadillo de Bujía repite lo que dice la tarjeta. | `GuideController.lua` (copia jugable 452) | El bocadillo con la voz de Bujía y la tarjeta con la instrucción. |
| 15 | La vagoneta de Candil («Ni preguntes») nunca se explica. | `Quests.lua` | Es el misterio central (sección 6). |
| 16 | Chispa no tiene relación con nadie. | `Quests.lua` | Aprendiz de Bujía. |
| 17 | «Jefa Bujía»: jefa de qué. | `Quests.lua` | Jefa del Taller. |
| 18 | La intro de logos dura unos 12 s. | `Config/Intro.lua` | Que se salte sola desde la segunda visita. |
| 19 | Las misiones que nombran zonas («Rompe N rocas en Pradera Pedrusca») tendrán que nombrar la mina. | `Quests.lua` | El nombre de la mina del plan, igual en tarjeta, cartel y personaje. |
| 20 | Las lecciones del mentor hablan de «la pradera» y de «la zona 3, 8 y 12». | `Legacy.lua`, `LESSONS` | «Yo tardé en salir del Bosque.» y metas por mina o región. |

**Está bien y no lo tocaría:** los nombres de los personajes de mina y de los taladros, y los saludos de Trufa, Lumi, Candil, Brisa, Chatarrón y Voltio, que solo se acortan.

---

## 9. Encaje con los otros hilos

- **Regiones:** este documento sigue sus nombres. Lo que pido al plan: la nube con ojos visible desde los tres campamentos; la vagoneta vieja (con su aspecto propio, A) asomando bajo la puerta del túnel; los nombres tallados en el Roble Abuelo; y la plataforma vacía en el Taller de cada campamento.
- **Minas y renacer:** el renacer se cuenta como «la piedra volvió a crecer».
- **Combate y PvE:** jefes guardianes que dan trozos del corazón; cubos gruñones; los Brainbots son inventos de Bujía.
- **Música:** un tema propio de Nubarrón, que suena distorsionado en el Monte Cristal y entero en el final; y el balbuceo de cada personaje (el plan propone la Audio API nueva).
- **Iconos:** el plan ya pide `heartPiece`, `diaryPage`, los retratos de los vendedores y las insignias de las regiones. La historia solo añade dos: la **nota de la vagoneta** (`noteCart.png`) y la **vagoneta vieja con el rayo** (`cartOld.png`), para el aviso diario.

## 10. Para una fase 2 (si se aprueba)

- `Quests.lua`: los saludos nuevos, Chispa como aprendiz, las misiones 2 y 3, el final de la cadena y las frases de Azadón en cada campamento.
- `GuideController.lua`: los bocadillos por momento (5.1) separados de la tarjeta y la mano a los 11 s.
- `NpcAnimator.lua`: gestos nuevos (señalar, saltito, frotarse las manos, aplaudir).
- Vendedores: la frase de mineral legendario de cada uno.
- Efectos: el rebrote de la roca, el trueno lejano, la nube con ojos y la vagoneta vieja.
- `Legacy.lua`: las lecciones, `HEIR_NAMES` y los tratamientos.
- Medirlo con los hitos de Onboarding que ya existen (`first_rock`, `first_robot`, `first_sale`).

## 11. Estado

- **Aprobado por josemi el 19-12:** todo lo de este documento, incluidos los 7 arreglos de la sección 8.1 (vagonetas de los robots nuevas y naranjas; la misteriosa, vieja, oxidada y con un rayo pintado), la Caja Fuerte, los nombres del plan de regiones y las recomendaciones de la sección 2. Ha dicho que mañana avisará si algo no le convence.
- **Textos para el juego:** [`Dialogos.lua`](Dialogos.lua), reducido a lo mínimo (sección 0). Es un módulo de datos que no está conectado a nada y que compila con `luau-analyze`. Cada parte lleva un comentario que dice qué texto del juego sustituye.
- **Lore de fondo:** las secciones 2, 3, 4 y 6, sin integrar.
- **Nada implementado.** Lo que necesita código nuevo (gestos, rebrote de la roca, nube con ojos, vagoneta vieja, balbuceo) está en la sección 10.
