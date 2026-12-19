# La historia de DRILLVERSE · propuesta (fase 1, sin implementar)

19-12-2026 · Hilo de historia. No he tocado el código, el place ni Studio. Todo lo de aquí es una propuesta para que josemi decida.

**Lo he sacado de:** `src/shared/Config/Quests.lua` y `Legacy.lua` de esta rama, `studio/src` (la copia jugable: `Quests.lua`, `GuideController.lua`, `StarterQuarry.lua`), `Combat.lua`, `docs/COMBATE.md`, `docs/RETENCION.md`, `docs/INTRO.md`, `docs/BITACORA.md` y la sección de Bujía de ESTADO. No he podido leer el place «Drillverse» porque en Studio estaba abierto otro archivo (Bolera) en modo Play y, por la regla del proyecto, no lo he tocado. Cuando se pueda, conviene comprobar en el place los textos de Bujía antes de cambiarlos.

**Notas de la bóveda que he leído:** «Writing Dialogue for Roblox Players», «Lore Delivery Without Walls of Text», «Quest Writing and Hooks» (solo el TL;DR) y «Onboarding by Genre - The First Five Minutes» (la parte de simuladores). Ninguna estaba bloqueada.

---

## 1. Respuesta corta: ¿funciona Bujía?

**Sí, con tres cambios.** El personaje es bueno: nombre divertido de decir («bu-JÍ-a»), color naranja que se ve de lejos y ya está pegada a la aparición. Hoy falla en tres cosas:

1. **No quiere nada.** Su saludo dice «Ayúdame y te doy robots», pero no explica para qué. Un personaje que solo reparte encargos es un tablón con cara. Necesita un deseo que se entienda con 5 años: *quiere llegar a la Cumbre de la Tormenta*.
2. **No tiene un defecto.** Sin defecto no hay humor ni cariño. Propongo que sea **impaciente y acelerada**: habla con frases de 3 a 6 palabras porque no puede estarse quieta. Así el texto corto no es una limitación, sino su forma de ser. Para un chaval de 15 años, eso es gracioso; para uno de 5, es fácil de seguir.
3. **Habla demasiado y repite la tarjeta.** El bocadillo de Bujía dice lo mismo que la tarjeta de la guía (`GuideController.lua`, línea 452 de la copia jugable). Si dice lo mismo, sobra uno. El bocadillo debe sonar a Bujía («¡Esa roca brilla!»). La tarjeta lleva la instrucción con icono («¡Pica aquí!»).

**Para 5 años:** muchos todavía no leen. Roblox dice que los juegos con calificación Mínima o Leve entran en Roblox Kids (5 a 8 años). Su guía de onboarding recomienda señales visuales, flechas, brillos y carteles antes que texto, y añade que eso ayuda a los que aún aprenden a leer. Por eso cada frase del guion de abajo tiene un **gesto y una señal en el mundo** que la sustituyen. Un niño que no lee nada tiene que saber qué hacer viendo a Bujía señalar y la roca brillar.

**Para 15 años y adultos:** les engancha el misterio, no la explicación. Necesitan una pregunta sin respuesta que les haga volver («¿quién manda la vagoneta?»), humor que no sea infantil y que nadie les trate como a bebés. Bujía nunca dice «¡muy bien, campeón!»; dice «¡Chispas, qué brazo!».

---

## 2. Lo que dice la investigación (y cómo lo aplico)

| Idea | De dónde | Cómo la aplico |
|---|---|---|
| En un simulador, el tutorial es el propio bucle: primer objeto que recoger a uno o dos pasos de la aparición; la primera venta paga la primera mejora. Riesgo típico: un paseo largo hasta lo primero. | Bóveda, «Onboarding by Genre» | Primera roca a la vista y a pocos pasos. Ya está así en la cantera de inicio. |
| Cada palabra cuesta alrededor de medio segundo de atención. Una pantalla de diálogo: 12 a 18 palabras. Una frase: menos de 12. Un comentario de paso: 3 a 8. Como mucho 3 pantallas antes de que el jugador actúe. | Bóveda, «Writing Dialogue for Roblox Players» | Ninguna línea de los primeros 60 s pasa de 8 palabras. Ninguna exige pulsar «Siguiente». |
| Saltarse el texto no es un fallo: si el jugador salta todo, tiene que saber qué hacer por la flecha, el brillo y la tarjeta. Una intro de 27 s en el primer minuto se hizo saltable y luego se quitó. | Bóveda, misma nota | La instrucción va siempre en la tarjeta y en el mundo. La intro de logos hoy dura unos 12 s (sumando `Config/Intro.lua`). |
| Pistas por tiempo: solo a quien se atasca, y solo la primera vez. Ejemplo oficial: casi todos encuentran el botón antes de 10 s, así que la ayuda sale a los 11 s. | [Roblox, Onboarding techniques](https://create.roblox.com/docs/production/game-design/onboarding-techniques) | Si a los 11 s no ha dado el primer golpe, sale una mano animada sobre la roca. |
| La historia en tres capas: lo que ve todo el mundo (nombres, sitios, diseño de enemigos, música), lo que encuentra el curioso (frases de NPC opcionales, carteles) y lo que buscan los obsesionados (secretos). Mejor una pregunta que una explicación. | Bóveda, «Lore Delivery Without Walls of Text» | Para el niño, la historia cabe en una frase. Para el de 15, el misterio de la vagoneta se reparte por las zonas. |
| Objetivo de misión: verbo, cantidad, objeto y lugar, en menos de 40 caracteres. El mismo nombre en la tarjeta, el cartel y el personaje. | Bóveda, «Quest Writing and Hooks» | Lista de nombres que no coinciden en la sección 6. |
| El primer minuto no sirve para enseñar todo el juego: sirve para dar un «¡hala!» y dejar ganas de más. | [Sostav, sobre el primer contacto en juegos móviles](https://www.sostav.ru/blogs/161815/66414) | El «¡hala!» es ver a Bujía montar tu primer robot con tus minerales. |
| Esqueleto de historia: «Había una vez… Cada día… Un día… Por eso… Hasta que por fin…». | [Story Spine, de Kenn Adams, popularizado por Pixar](https://www.tckpublishing.com/story-spine/) | La historia base de la sección 3 sigue ese esqueleto. |
| Mínima: violencia leve ocasional. Leve: violencia leve repetida, miedo leve, humor un poco grosero. Las dos entran en Roblox Kids (5 a 8) y Roblox Select (9 a 15). | [Roblox, Content ratings](https://create.roblox.com/docs/production/promotion/content-ratings) | El combate futuro debe quedarse en Leve: criaturas de piedra que «se calman» y sueltan minerales, sin sangre ni «remates» que atraviesen. |
| Los niños que aún no leen se manejan mejor con voz y símbolos sencillos de alto contraste; hay que tener cuidado con iconos abstractos. | [Estudio de símbolos en apps para preescolares](https://faculty.washington.edu/alexisr/HiddenSymbols.pdf), [Adobe, interfaz sin texto](https://blog.adobe.com/en/publish/2019/10/29/text-free-ui-kit-accessible-voice-ar-design) | Iconos concretos (una roca, una moneda, una mano), no abstractos. Propongo una voz de balbuceo por personaje (decisión 3). |

---

## 3. La historia base

### En una frase (lo que tiene que entender un niño de 5 años)

> **En Drillverse la piedra crece como las plantas. Ayuda a Bujía a construir robots y sube hasta la Cumbre de la Tormenta.**

### Con el esqueleto completo (para el de 10, el de 15 y los padres)

- **Había una vez** un mundo, Drillverse, donde la piedra crece como las plantas. Cada roca que rompes vuelve a brotar y suelta minerales. Por eso nunca se acaba la mina.
- **Cada día** los mineros pican, venden en el puesto verde y llevan piezas al **Taller de Bujía**, donde ella monta robots que pican con ellos.
- **Un día**, hace muchos años, la vieja cuadrilla del **Abuelo Azadón** subió hasta la Cumbre con su mejor robot, **Nubarrón**. Se levantó una tormenta enorme y la cuadrilla tuvo que bajar corriendo. Nubarrón se quedó arriba, solo.
- **Por eso** la Cumbre está siempre cubierta de rayos, y algunas piedras se despiertan de mal humor: son los **cubos gruñones**, que solo se calman al taladrarlos.
- **Por eso también**, cada día baja de la Cumbre una vagoneta vacía que da vueltas por la Mina Abandonada. Nadie sabe quién la manda. (El Tío Candil dice: «Ni preguntes».)
- **Hasta que por fin** llegas tú. Con cada zona, Bujía te construye robots mejores, y tú descubres pistas de lo que pasó arriba.
- **Y desde entonces…** cuando llegas a la Cumbre descubres que el **Señor de la Tormenta** es Nubarrón. No es malo: está triste porque se quedó solo, y la vagoneta era su forma de pedir compañía. Lo calmas, baja contigo a la plaza y te entrega la **Barrena Infinita** (el taladro 14, el que ya existe en `Drills.lua`). Con ella puedes hacer el **relevo** (La Estirpe, el rebirth que ya está escrito en `Legacy.lua`).

### Los personajes

| Personaje | Qué quiere | Su defecto | Cómo habla | Gesto propio |
|---|---|---|---|---|
| **Tú, el minero nuevo** | Picar, tener robots y subir | Ninguno: es el jugador, no se le pone voz | No habla | — |
| **Bujía**, jefa del Taller | Llegar a la Cumbre y traer de vuelta a Nubarrón, el robot que montó su abuelo | Impaciente y acelerada; sus inventos a veces estornudan chispas | Frases de 3 a 6 palabras. Muletilla: «¡Chispas!» | Da saltitos, señala con la llave inglesa, se frota las manos |
| **Abuelo Azadón**, Pradera | Que alguien termine lo que su cuadrilla dejó a medias | Fanfarrón cariñoso: exagera sus hazañas y esconde que le da pena haber dejado solo a Nubarrón | Lento, con refranes inventados | Se apoya en el pico y se ríe |
| **Chispa**, aprendiz de Bujía | Que nunca haya un rato aburrido | Hace mil cosas a la vez | Rápida, con preguntas | Gira sobre sí misma |
| **Nubarrón** (el Señor de la Tormenta) | Compañía | Cuando está triste, truena | Solo truenos y pitidos hasta que lo calmas | Se le ilumina la cara |
| **Personajes de zona** | Cada uno quiere una cosa de su zona (ver sección 5) | Uno cada uno, ya insinuado en su saludo actual | Lo que ya tienen en `Quests.lua` funciona; solo cambio cinco frases | — |

**Por qué Bujía es nieta de Azadón** (decisión 1): une a los dos personajes que josemi ya tiene. Da a Bujía un motivo personal, explica por qué el Abuelo está en la primera zona y encaja con La Estirpe, que ya trata de abuelos, herederos y nietos. Es un lazo familiar que entienden un niño de 5 años y un adulto.

### Por qué esto conecta todo lo que ya existe

- **Las zonas** son el camino hacia la Cumbre, en el orden que ya tienen (`Fields.lua`).
- **Los robots** los monta Bujía con tus piezas; las cajas ya se llaman «Caja de Chatarra», «de Engranajes» y «Estelar». Que los robots traigan minerales y no monedas, como propone el hilo de combate, encaja: pican contigo y llevan lo que sacan al Taller.
- **Las rocas que reaparecen** dejan de ser una regla del juego y pasan a ser la regla del mundo. Doña Trufa ya lo insinúa («donde caen esporas brota piedra»).
- **Los enemigos** (cubos gruñones, `Combat.lua`) y **los jefes** (Gran Cantero, Rey Magma, Señor de la Tormenta) son piedra y tormenta despertadas de mal humor. Al vencerlos se calman y sueltan minerales. Sin sangre y sin muertes.
- **El rebirth (La Estirpe)**: la Barrena Infinita es justo el taladro que pide `Legacy.REQUIRED_DRILL = 14`. Al pasarla a tu heredero, tu minero se queda como estatua en la plaza y el mundo pasa de Era. La piedra crece más vieja y dura cada Era, y por eso aguanta más y vale más, que es lo que ya hacen `ERA_HARDNESS` y `ERA_VALUE`. Los personajes pasan a ser sus nietos (Bujía II), como ya hace `Legacy.descendant`.
- **La Navidad** es una capa de temporada y no cambia la historia: el Taller se decora, las rocas sueltan copos y Bujía lleva gorro. Una frase basta: «¡Chispas, hasta la piedra nieva!».
- **El PvP futuro (OPCIONAL, depende del hilo de combate):** «Las Grietas», sitios donde se escapa energía de la tormenta y salen piezas que solo existen allí. Para que no choque con un público de 5 años y con las normas de Roblox, tendría que ser voluntario, avisado y con pérdidas pequeñas: nunca perder lo farmeado en la mina ni que otro te lo quite. La historia no depende de él.

---

## 4. Guion: de entrar a la primera roca, y del primer minuto

**Meta:** el jugador da su primer golpe **antes de 5 s** después de tener el control y rompe su primera roca antes de 15 s. Nadie tiene que leer para hacerlo. Ningún texto pide pulsar «Siguiente».

**Antes de jugar: la intro de logos.** Hoy dura unos 12 s (sumando `Intro.Times`) y se puede saltar. Propongo que la primera vez dure como mucho lo que tarde en cargar el juego, y que a partir de la segunda visita se salte sola. Lo decide el hilo de interfaz o el de rendimiento; aquí solo lo apunto porque esos 12 s cuentan dentro del primer minuto.

El segundo 0 es cuando el jugador ya puede moverse. Bujía está en (-5, 47) mirando a la aparición, como hoy. «Nuevo» marca lo que todavía no existe.

| Momento | Bujía dice (bocadillo, máximo 8 palabras) | Gesto o acción | En la pantalla y en el mundo (para quien no lee) |
|---|---|---|---|
| 0 s | **«¡Por fin! ¡Un minero nuevo!»** (5) | Saluda con la mano (`Pose = "wave"`, ya existe) y da un saltito (nuevo) | Cámara mirando a Bujía y a la roca brillante detrás. Sonido de chispazo. |
| 1,5 s | **«¡Pica esa roca que brilla!»** (5) | Señala la roca con la llave inglesa (gesto nuevo) | Contorno brillante en la roca, flecha encima y tarjeta «¡Pica aquí!» con icono de taladro y «Mantén el dedo sobre la roca» (texto que ya existe según el aparato). |
| 11 s, solo si no ha golpeado | (nada) | Bujía vuelve a señalar | Mano animada sobre la roca que «mantiene pulsado» (nuevo). Solo la primera vez. |
| Primer golpe | (nada: que se oiga el taladro) | Bujía aprieta los puños, emocionada | Chispas, número que sale y vibración, como ya hace la sensación al picar. |
| Primera roca rota | **«¡Chispas! ¡Menudo brazo!»** (3) | Aplaude | Salen los minerales y vuelan a la mochila. Tarjeta: «¡Sigue picando! 1/5». |
| 2.ª roca | **«¡Otra! ¡Otra!»** (2) | Saltito | Flecha a la siguiente roca. |
| 3.ª roca | **«¿Ves? La piedra vuelve a crecer.»** (6) | Señala la primera roca | La primera roca vuelve a brotar delante del jugador, despacio y con un «plop» (efecto nuevo; hoy reaparece sin más). **Aquí se enseña la regla del mundo sin explicarla.** |
| 4.ª roca | **«¡Una más y te sorprendo!»** (5) | Se frota las manos | Tarjeta 4/5. |
| 5.ª roca (unos 40–45 s) | **«¡Con tus piedras, un robot!»** (5) | Corre hacia ti, da vueltas con la llave, nube de chispas (nuevo) | Aparece el Minibot (premio que ya existe), pita y saluda. Celebración de premio. |
| +3 s | **«Se llama Minibot. ¡Pica contigo!»** (5) | Bujía le da una palmadita | El Minibot empieza a picar a tu lado. |
| Unos 50 s | **«¡Ahora, a vender al puesto verde!»** (6) | Señala el puesto | Flecha y contorno en el puesto verde. Tarjeta «¡Vende aquí!». |
| Primera venta (unos 60–70 s) | **«¡Monedas! Ya casi tienes taladro.»** (5) | Saltito | Monedas que vuelan al marcador. Tarjeta con el precio del Taladro de mano. |
| Después de la primera venta | **«¿Oyes eso? Luego te cuento.»** (5) | Mira hacia la Cumbre, preocupada | Trueno lejano y un destello en el cielo, hacia la Cumbre (nuevo). **Primer gancho de misterio.** |

**Total de lectura en el primer minuto:** unas 45 palabras repartidas en 10 bocadillos que no paran el juego. Equivale a lo que la bóveda pone como máximo para la primera conversación con un personaje (30 a 50 palabras), pero aquí nunca hay que pararse a leer.

**Comentarios de paso de Bujía** (para cuando vuelves a la plaza; 3 a 6 palabras, uno al azar):
«¡Chispas, qué rápido vuelves!» · «¿Ya tienes otro robot?» · «Mi abuelo picaba más lento.» · «Huelo a mineral del bueno.» · «¡No te pares, no te pares!».

**Primer saludo nuevo de Bujía** (sustituye a `hello` cuando se habla con ella en el panel; máximo 2 pantallas):
1. «¡Hola! Soy Bujía, jefa del Taller.» (6)
2. «Monto robots. ¡Juntos subiremos a la Cumbre!» (7)

---

## 5. Un arco por zona (una frase cada una)

El orden y los nombres son los de `Fields.lua`. Lo que se cuenta en cada zona es una pista del misterio; el niño que no lee se queda con el personaje y el sitio.

| Zona | Personaje | El arco en una frase |
|---|---|---|
| Plaza | Bujía y Chispa | Bujía te recibe, te monta el primer robot y te promete llevarte a la Cumbre. |
| 1. Pradera Pedrusca | Abuelo Azadón | Azadón presume de haber picado la pradera entera («¡y ha vuelto a crecer!») y, al final de su cadena, confiesa que su cuadrilla dejó solo a Nubarrón. |
| 2. Bosque de Setas | Doña Trufa | Las esporas hacen brotar piedra, pero los truenos de la Cumbre las alborotan: la tormenta afecta a todo Drillverse. |
| 3. Playa de Coral | Capitán Percebe | La marea trae perlas y también piezas viejas de robot caídas de muy arriba. |
| 4. Cantera Vieja | Barreno | Aquí paró la vieja cuadrilla; Barreno guarda su mapa medio chamuscado y el Gran Cantero despierta gruñón. |
| 5. Cueva de Cristal | Lumi | Los cristales cantan siempre la misma melodía triste: es la canción de Nubarrón (idea para el hilo de música: un tema propio de Nubarrón). |
| 6. Mina Abandonada | Tío Candil | Sigues la vagoneta que da vueltas sola y descubres que baja de la Cumbre con una notita: «¿Hola?». |
| 7. Gruta Helada | Nilo | Bajo el hielo hay robots de la vieja cuadrilla congelados que Bujía puede reparar. |
| 8. Volcán Burbujeante | Fragua | Fragua forja las piezas para aguantar la tormenta y el Rey Magma se calma al taladrarlo. |
| 9. Desierto de Ruinas | Arqueóloga Duna | Los murales de las ruinas muestran un robot nube que ayudaba a mineros de hace siglos: Nubarrón es muy antiguo. |
| 10. Islas Flotantes | Pilota Brisa | Desde el avión de Brisa se ve que la tormenta tiene forma de cara triste. |
| 11. Chatarrería de Robots | Chatarrón | Entre la chatarra aparece el viejo casco de Nubarrón con una foto de la cuadrilla de Azadón. |
| 12. Cumbre de la Tormenta | Voltio | El Señor de la Tormenta es Nubarrón: lo calmas, baja a la plaza y te entrega la Barrena Infinita para tu relevo. |

**Cómo se entrega sin muros de texto** (capas de la bóveda):
- **Todos:** el nombre de la zona con una frase al entrar (ya hay carteles), el trueno y el brillo de la Cumbre visibles desde la plaza, y la vagoneta pasando de vez en cuando.
- **Curiosos:** una frase extra de cada personaje al terminar su camino (las 3 primeras misiones), y un cartel por zona (por ejemplo, «SE BUSCA MINERO» en la plaza, con dibujos).
- **Obsesionados:** 12 páginas del diario de Azadón, una por zona, escondidas en rocas raras. Coleccionarlas todas desbloquea un sombrero, nunca poder.

---

## 6. Incoherencias del texto actual y cómo las arreglaría

Rutas relativas a `qa-clasica/`. «Rama» es `src/`; «copia jugable» es `studio/src/`.

| # | Qué pasa | Dónde | Arreglo |
|---|---|---|---|
| 1 | Bujía saluda «Ayúdame y te doy robots» sin decir para qué. Suena a trato, no a historia. | `Quests.lua` (rama, línea 61; copia jugable, línea 71) | Saludo nuevo de la sección 4. |
| 2 | La misión 2 de Bujía existe en **tres versiones**: vender 40 «en un puesto de VENDER» (rama), vender 1 «en el puesto verde» (copia jugable) y 15 monedas (según ESTADO). | `Quests.lua` y ESTADO | Elegir una. Para la historia vale cualquiera, pero el texto debe ser «Vende en el puesto verde». |
| 3 | El puesto de venta tiene tres nombres: «puesto de VENDER», «puesto verde» y «Vender». | `Quests.lua`, `GuideController.lua` | Un solo nombre en tarjeta, cartel y diálogo: **puesto verde** (el niño lo encuentra por el color) con el icono de moneda. |
| 4 | La tienda de taladros se llama «Taller» en la copia jugable y «tienda de Taladros de la plaza» en la rama. | `GuideController.lua` (copia jugable, línea 216; rama, línea 130) | Que sea **el Taller de Bujía** en los dos sitios. Así, comprar un taladro es ir a ver a Bujía. |
| 5 | La guía de la rama aún puede decir «Habla con la Jefa Bujía: te dará tu primera misión», aunque en la copia jugable la cadena ya empieza sola. | `GuideController.lua` (rama, línea 105; copia jugable, línea 183) | Que ese texto no salga nunca al entrar por primera vez. Al pasar la rama a la copia jugable, comprobarlo. |
| 6 | El Abuelo Azadón dice que ha picado la pradera entera, piedra a piedra, pero está llena de rocas. | `Quests.lua`, `ZONE_NPCS` | «Esta pradera la he picado entera… ¡y ha vuelto a crecer!». Se convierte en la regla del mundo. |
| 7 | La cadena de Bujía acaba en «Llega a la Cumbre de la Tormenta» y no pasa nada al llegar. | `Quests.lua`, último paso | Añadir un último paso de historia: calmar al Señor de la Tormenta y recibir la Barrena Infinita (cuando exista el combate). |
| 8 | Hay **dos listas de jefes**: Gusano Gigante, Gólem de Magma, Coloso de Cristal y Devorador Estelar (eventos), y Gran Cantero, Rey Magma y Señor de la Tormenta (combate). | `docs/RETENCION.md`, `Combat.lua` | Uno por región, el de combate. Los de eventos pasan a ser «visitantes», o se quitan. |
| 9 | Nombres repetidos: robot «Golem» y jefe «Gólem de Magma»; robot «Coloso» y jefe «Coloso de Cristal»; personaje «Chispa» y heredero «Chispa»; heredero «Coral» y Playa de Coral. | `Quests.lua`, `Legacy.lua` (`HEIR_NAMES`), `RETENCION.md` | Cambiar los nombres de los jefes de eventos y quitar «Chispa» y «Coral» de `HEIR_NAMES` (hay 20 y sobran). |
| 10 | Los enemigos son «cubos con brazo-taladro» sin motivo en el mundo, y el remate «atraviesa al enemigo». Para un público de 5 años y una calificación Leve, «atravesar» sobra. | `Combat.lua`, `docs/COMBATE.md` (Finisher) | Son **cubos gruñones**, piedra que la tormenta despierta de mal humor. El remate los hace estallar en confeti de minerales y se oye un suspiro de alivio. Que el hilo de combate lo tenga en cuenta. |
| 11 | La lección del mentor «A mí ese grandullón me rompió dos brocas. Devuélveselas» se entiende al revés (¿devolverle las brocas rotas?). | `Legacy.lua`, `LESSONS[6]` | «Ese grandullón me rompió dos brocas. ¡Que no te pase!». |
| 12 | «Lo de ahí abajo muerde» asusta un poco más de la cuenta para 5 años. | `Legacy.lua`, `LESSONS[4]` | «Lo de ahí abajo gruñe. ¡Ve con tus robots!». |
| 13 | Los descendientes conservan el tratamiento: «Abuelo Azadón II», «Tío Candil III», «Doña Trufa II». Un nieto que se llama «Abuelo» no tiene sentido. | `Legacy.descendant` | Quitar «Abuelo», «Tío», «Doña», «Capitán», «Pilota» y «Arqueóloga» al añadir el número: «Azadón II». |
| 14 | El bocadillo de Bujía repite la tarjeta, así que se lee lo mismo dos veces. | `GuideController.lua` (copia jugable, línea 452) | Bocadillo con la voz de Bujía y tarjeta con la instrucción (guion de la sección 4). |
| 15 | La vagoneta de Tío Candil («Ni preguntes») es el mejor gancho que hay, y nunca se resuelve. | `Quests.lua`, `ZONE_NPCS` | Es el misterio principal (secciones 3 y 5). |
| 16 | Chispa aparece en la plaza sin relación con nadie. | `Quests.lua` | Es la aprendiz de Bujía; el nombre ya lo dice («bujía» → «chispa»). |
| 17 | «Jefa Bujía»: jefa de qué. | `Quests.lua` | **Bujía, jefa del Taller.** En el bocadillo basta «Bujía». |
| 18 | La intro de logos dura unos 12 s antes de poder jugar. | `Config/Intro.lua` | Sección 4: que se salte sola desde la segunda visita. |

Lo que **está bien y no tocaría:** los nombres de las zonas, de los personajes de zona y de los taladros (cuentan una historia por sí solos, como pide la bóveda); los saludos de Trufa, Percebe, Lumi, Candil, Brisa, Chatarrón y Voltio; y que la cadena de Bujía empiece sola y se cobre sola en las dos primeras misiones.

**Riesgo de memes:** nada de la historia usa nombres de memes que ya existen. Si los robots de combate se inspiran en los brainrot, los nombres tienen que ser propios (el hilo de combate ya lo tiene en cuenta).

---

## 7. Tres decisiones para josemi

1. **¿Bujía es nieta del Abuelo Azadón?** Recomiendo que sí: les da un motivo a los dos, une la primera zona con la plaza y encaja con La Estirpe. Si no, Bujía puede ser solo la antigua aprendiz de la cuadrilla.
2. **¿Quién es el Señor de la Tormenta?** Recomiendo que sea **Nubarrón, el viejo robot que se quedó solo**: no se le derrota, se le calma, y se hace tu amigo. Es lo más familiar y le da a la historia un final con emoción. La otra opción es un villano gracioso (por ejemplo, un barón de la chatarra que quiere todos los robots para él), más fácil de entender, pero más plano.
3. **¿Cómo «hablan» los personajes?** Recomiendo un **balbuceo propio por personaje** (sílabas sin palabras con un tono distinto para cada uno, mientras sale el bocadillo) más el texto corto. Así un niño que no lee nota que Bujía le habla, y no hay que traducir ni grabar a nadie. Las otras opciones son solo texto, como hoy, o voz grabada en español (más cara y solo en un idioma). Si se elige el balbuceo, lo haría el hilo de audio.

---

## 8. Cómo encaja con las otras propuestas del 19-12

Hoy hay otras dos propuestas sin aprobar en esta rama, y la historia sirve con las dos:

- **Minas interiores** (`docs/minas-interiores/PROPUESTA.md`): si las zonas pasan a ser plantas dentro de la montaña, el camino deja de «subir a la Cumbre» y pasa a «bajar hasta la última planta». La historia no cambia: Nubarrón está en la última planta, la tormenta retumba desde abajo y la vagoneta sube por el montacargas. Solo cambian dos verbos en los textos («sube» por «baja»). El renacer corto de esa propuesta puede contarse igual que La Estirpe, como un «turno nuevo» en el Taller.
- **Brainbots y combate** (`docs/combate-robots/PROPUESTA.md`): los robots de combate también los monta Bujía en el Taller, y sus nombres propios encajan con su forma de ser (a Bujía le gustan los nombres ruidosos). Los bichos de la zona salvaje pueden ser criaturas que la tormenta ha alborotado, como los cubos gruñones. Si hay PvP, en la historia es un torneo amistoso entre cuadrillas, no una guerra.

## 9. Si se aprueba: qué habría que tocar (para una fase 2)

Sin orden de prioridad y sin hacer nada todavía:

- `Quests.lua`: saludo de Bujía, textos de las misiones 2 y 3, frase de Azadón, Chispa como aprendiz y un último paso de la cadena (cuando haya combate).
- `GuideController.lua`: bocadillos por momento (sección 4) separados de la tarjeta, y la mano animada a los 11 s.
- `NpcAnimator.lua`: gestos nuevos de Bujía (señalar, saltito, frotarse las manos, aplaudir).
- Efecto de «rebrote» de la roca y trueno lejano hacia la Cumbre: un detalle visual cada uno.
- `Legacy.lua`: dos lecciones, `HEIR_NAMES` y tratamientos de los descendientes.
- Coordinarse con los hilos de combate (jefes, cubos gruñones, remate) y de música (tema de Nubarrón y balbuceo).
- Medirlo con los hitos de Onboarding que ya existen (`joined`, `first_rock`, `first_robot`, `first_sale`): si el texto nuevo funciona, `first_rock` no debería tardar más que hoy.
