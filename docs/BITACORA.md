# Bitácora técnica de DRILLVERSE

## 25-12-2026 · Parcelas P25

[Guía del jugador](../parcelas-studio/JUGAR.md) · [Pruebas reproducibles](../parcelas-studio/README.md) · [Economía](../parcelas-studio/economia-p25/Criterios.md)

La entrega consolidada P25 actualiza el archivo de Studio y sus fuentes sobre `dd71011`. Las once cuevas tienen seis capas cada una. Islas Flotantes conserva su recorrido de plataformas. Cambian las mochilas, la venta automática, las minas privadas, las geodas, el hangar y la sala de práctica. Se mantienen los enemigos del mapa en pausa. El banco de Studio incorpora 437 efectos y pistas OGG. Los 31 ambientes opcionales siguen separados.

### Comprobaciones al integrar

- El lugar conserva la huella de P25. El verificador encontró los 394 scripts activos en sus rutas y 33 scripts de respaldo. Ninguna diferencia tras normalizar saltos de línea. Compilación de Luau y Rojo correcta.
- En la carpeta `pruebas/` pasaron 41 de 41 grupos de servidor, 7 de 7 de cliente, 10 de 10 de audio, 14 de 14 de práctica y 11 de 11 de efectos. Exploración del cliente pasó 23 de 23 comprobaciones. Se sustituyeron rutas privadas por configuración local en utilidades de prueba. Los ensayos se ejecutaron fuera de Studio.
- Las cinco baterías anteriores de `parcelas-studio/tests/probar.py` pasan en `dd71011` y fallan con P25. Revisar las diferencias de geodas, ayudantes, mochilas, avisos y precios. Entre otras cosas, el diseño nuevo retira los vales automáticos diarios y por tiempo. Se conservan las expectativas anteriores para contrastarlas.
- Los dos proyectos históricos de la raíz compilan. De sus 14 pruebas, se repiten en ambas versiones los fallos `test_persistent_levels` y `test_progress`, con otras dos omitidas.

### Antes de ampliar el acceso

El ensayo ampliado de guardado de la entrega registró 191 casos correctos de 197 en un almacén simulado. Revisar una sobreocupación heredada, cuatro avisos tardíos y un caso antiguo de la prima de ausencia. Verificar el guardado real al reconectar dos cuentas en una experiencia de prueba separada. Quedan por validar la cooperación simultánea, el rendimiento en móvil, la navegación a la mina del robot y los botones en ventanas bajas. Los sonidos propios necesitan identificadores y permisos de Roblox para el cliente público. Esta integración no publica en Roblox ni toca partidas.

## 24-12-2026 · Geodas, ayudantes e interfaces de Parcelas

El lugar completo y las fuentes de Parcelas se entregan juntos. Se conserva el trazado de las 22 zonas del mapa. La caja fuerte se retira de la plaza, los ayudantes venden sus propias cargas y los datos de lotes anteriores se recuperan al migrar. Los recursos de sonido para Studio tienen una [guía local](../parcelas-studio/recursos/sonidos/README.md).

Los puestos conservan sus posiciones. Los rótulos de la plaza incorporan esmalte y medallones de oficio, la losa de llegada lleva una espiral dorada y los adornos navideños se guardan por separado.

Las cabeceras, los diales y los botones del taller, los robots y el inventario comparten el acabado de esmalte. La guía recoloca sus avisos cuando hay otros controles cerca. En móvil aparecen **Abrir taller** y **Vender ahora** al llegar desde el menú.

La comparación con el plano de referencia conserva la posición, dimensiones, orientación, contacto y colisiones de 78.385 piezas, además de 62 puntos de interacción. Esta fase añade 59 adornos fijos y 119 de temporada, todos anclados sin colisión. Se comprobó que la receta permite recuperar la paleta de origen y volver a aplicarla.

Al combinar las interfaces con la plaza se conservó la restauración de materiales tras el evento. Se ajustó la separación entre el título de Ayudantes y las monedas en vertical. En el Galaxy A06 simulado se probó un toque en Picar, el acceso directo al taller y la venta de siete unidades. La selección de la tienda respondió a cruceta, botón superior, confirmación y vuelta en los emuladores de PS5 y Xbox.

La entrega del entorno se limita a la fase de llegada y plaza, con una primera pasada de materiales en los alrededores. Los rótulos y adornos restantes de Superficie, valle, montañas y biomas quedan fuera de esta versión. En teléfono algunas ventanas secundarias todavía requieren desplazarse lateralmente. El acceso táctil al llegar evita depender del aviso nativo del mostrador en vertical.

Las comparaciones de interfaz con los dobles históricos dieron 22 fallos en tiendas, 4 en solapes y 2 en la guía de Bujía, iguales a la base previa a esta integración. Se conserva el [doble de interfaz ampliado](../parcelas-studio/referencia-qa/interfaz/tiendas_ui.luau) como material de referencia para esos ensayos. Parte de sus expectativas todavía utiliza el diseño anterior. Esos ensayos se contabilizan aparte de las cinco suites de Parcelas.

Las cinco suites locales de Parcelas pasan 41 comprobaciones. Se verificaron los 10.000 intervalos de probabilidad de una apertura normal, los premios garantizados, el cobro de vales y monedas, los reintentos, la reconexión con una revelación pendiente y las ventas de los ayudantes. Se aislaron los datos de las partidas de prueba.

En Studio se comprobó el arranque en PC con el avatar de la cuenta. Cinco piedras dieron 19 unidades y la venta permitió comprar el taladro de mano por 60 monedas. En otra sesión se usó una semilla de prueba para ver la salida de Pumpum con el emulador de PS5. Se gastó un solo vale, el avatar siguió siendo R15 y el ayudante trabajó y vendió por separado. La semilla y las herramientas de prueba temporales quedaron fuera del juego.

El evento de invierno se probó en Play con la plaza, activado, apagado y de nuevo en automático. Al apagarlo, los 119 adornos de esa fase pasaron al almacén del servidor y 2.469 piezas recuperaron la hierba en el valle y las montañas. Las pruebas de entrada en móvil y consola se realizaron con los simuladores de Studio.

Las compilaciones históricas de la raíz siguen funcionando. Sus pruebas de Python conservan dos fallos de balance en `test_persistent_levels` y `test_progress` y dos pruebas omitidas. Los directorios históricos de código y pruebas siguen intactos. Las comprobaciones de esta rama se ejecutan según la [guía de Parcelas](../parcelas-studio/README.md).

No se han publicado cambios en Roblox ni se han activado cobros. Quedan fuera de esta comprobación las partidas de producción, la carga multijugador y las pruebas con dispositivos físicos.

## 24-12-2026 — Recuperación de Parcelas desde el USB

Se conserva la versión completa del Studio del 22/12 con sus 209 scripts activos extraídos y 26 modelos auxiliares, arte adicional y guías de IA. Los recursos que coinciden con main y las versiones anteriores se conservan en su sitio. Validación: identidad SHA-256, comparación de los scripts con el lugar binario, compilación Luau y Rojo. Play del archivo original comprobado el 23/12 (plaza, Bujía, HUD y ruta a parcelas). Sin cambios sobre partidas ni publicación en Roblox. La suite anterior mantiene 2 fallos de balance y 2 pruebas omitidas por falta de Pillow. Los dos builds históricos compilan. Ver [guía](../parcelas-studio/README.md).

## 20 de diciembre de 2026 · Plaza del principio, guía de pantalla, detalle y PvE (archivos, sin Studio)

Hilo del mapa, con las entregas de los hilos de detalle y de PvE. Informes en `docs/parcelas/`.

- Motivo: josemi: «esto quiero que sea la plaza», sin portales a otras zonas y con camino que guíe; explicar cada cosa de la pantalla; jefes, robots de combate y recompensas equilibrados.
- Pruebas sin Studio: `qa_parcelas` 7, `guia_bujia_parcelas` 36, `hud_solapes` 260, `tiendas_ui` 388, `qa_pve` 10, `qa_pve_parcelas` 8, `qa_pve_balance` 4, `detalle_horno` y `minerales_aspecto` bien.
- Fallan `qa_cantera`, `qa_combate_ninos` (2 casos de zonas 2 a 4), `qa_renacer` (renacer está apagado) y `qa_saldo` (Potencia cuesta 1 moneda). Las cuatro fallaban antes de juntar.
- Visto en Play (PC): llegada a la plaza, tutorial con círculos y NPC enteros. Arreglos: losas del horizonte, ancla `Root` de los NPC, aro de rareza más suave y texto de Bujía por encima de la sombra.
- Menas: vuelven las de antes (`Models`, `MineralLooks`, `MineralModels`), con su bloque grande para apuntar. Motivo: josemi: «me gustaba mas las menas de ates porque ahora cuesta picar». Las de trozos quedan en el commit d32ec72. Falta rehacer las rocas guardadas con `DetalleHorno`.
- Escrito y sin cargar en el place: camino por `Parcelas.CAMINO` y contorno amarillo que pintaba el mundo entero.
- Sin probar: picar, vender y PvE con esta versión, móvil, FPS, mando, dos jugadores y guardado real.

## 20 de diciembre de 2026 · Modo parcelas montado en Studio (copia aparte)

Hilo del mapa. Todo vive en `DRILLVERSE/parcelas-studio`; en qa-clasica solo cambian esta nota y ESTADO. Detalle: `parcelas-studio/INFORME.md`; cambios propios: `parcelas-studio/cambios-mapa.diff`.

- Motivo: josemi eligió el mapa de parcelas de farmeo.
- Corregido: `BosqueBuilder` no cargaba en modo parcelas, el horno no encontraba las parcelas 1 a 4, el gachapón no cabía y los robots se iban al valle antiguo o encima del decorado.
- Probado en Play (PC, órdenes al servidor): picar, llenar, vender, robots en las parcelas 1 a 11, botas, viajes y gachapón.
- Sin probar: todo lo visual, móvil, FPS, mando, dos jugadores y guardado real.

## 19 de diciembre de 2026 · HUD sin solapes en PC, tableta y móvil (archivos, sin Studio)

Hilo «Arreglar solapes del HUD». Detalle: `docs/hud-solapes/INFORME.md`; se deshace con `docs/hud-solapes/hud-solapes.diff`.

- Motivo: josemi: «arregla el HUD también, porque he visto que a veces se solapan cosas. Míralo con exactitud».
- Prueba nueva `tests/luau/hud_solapes.py`: el HUD entero con los módulos reales en 9 pantallas y 14 situaciones. Antes 52 solapes; ahora 0.
- Cambios: `RenacerController` y `SuerteController` (Renacer y premios de tiempo a la fila de eventos de `HudLayout`; antes tapaban la meta, los copos y los encargos). `HudLayout` (`toastSpace`; la columna se aparta también de los botones de combate y del Brainbot). `ZoneController` (los encargos dejan sitio al aviso). `CombatController` (`layoutButtons`: ATQ, DEF y ESQ alrededor de saltar según la pantalla). `BujiaDialogue.place` (por encima de las cartas de recompensa y apartada de los botones de la derecha). `tiendas_ui.luau`: una línea.
- Pruebas (nube, código real): `hud_solapes` 260 bien, `tiendas_ui` 391, `hud_inferior` 162, `hud_superior` 1008, `hud_avisos` OK; `hud_saldo` ya fallaba antes. Sin probar en Play, móvil real ni mando.
- Bóveda: «Phone and Tablet UI» y «UI Layouts» (VIP bloqueadas: solo el índice; mandos táctiles libres y listas en vez de posiciones a mano).

## 19 de diciembre de 2026 · Sonidos y música con más variedad (archivos, sin Studio)

Hilo «Mejorar música y sonidos al picar». Detalle: `docs/sonidos-variados/INFORME.md`; se deshace con `docs/sonidos-variados/sonidos-variados.diff`.

- Motivo: josemi (23:33): «mejora la música y cuando piques minerales o te pase algo mete soniditos, porque siento que todo es igual».
- Causa: el golpe solo dependía del material (región 1: casi todo piedra o metal) y no de la rareza; nivel, premio, racha y zona usaban el mismo «tarán»; la venta sonaba igual siempre; en Navidad solo villancicos; nada al viajar, entrar en la mina o bajar de planta.
- Cambios: `Config/Assets` (`RockSound` con material y tono por mineral, materiales de sonido `soft`, `wood`, `shell` y `coal`, `shine_3..5`, `sell_more`, `sell_big`, `quest_new`, `bag_almost`, `travel`, `mine_enter`, `planta_down`; `level_up`, `reward` y `streak_big` rehechos; música y ambiente `cueva`; `NAVIDAD_MEZCLA`). `SoundController` (tono y rareza por mineral, `sold(amount)`, la etapa usa el material de sonido). `MusicController` (mina: cueva, golpe al entrar, nota por planta). `Firmas.forBreak` desde poco común. `Audio.client` (misión nueva, encargo, mochila al 80 %, `Viajando`). `TravelController` y `HudController`: una línea cada uno. Sin IDs nuevos; lo visual no cambia.
- Pruebas (nube, código real): `audio_cliente` 1.533 bien (antes 1.086), `tiendas_ui` 391, `cajas_apertura` 74. Sin oír en Play, móvil ni con Navidad.
- Bóveda: «Sound Design for Games» (capas, variación por tono, más capas y no más volumen en lo grande).

## 19 de diciembre de 2026 · Una mina grande por plantas en cada zona, venta dentro y cartel (instalado y jugado en PC)

- Motivo: josemi (16:05): una sola mina grande por bioma en la que bajar de planta con materiales más valiosos y que se regenere; vender sin ir y volver del puesto; la Pradera como pradera, con menos cosas; un cartel de la Pradera «bugueado».
- Cambios: `Fields[1..4].area.mines` pasa de tres minas a una. `Shared/Zonas`: `MINA`, `PLANTAS` (reparto de minerales por planta) y `planta(id, posición)`. `Services/MinaGrande` (nuevo): tres plantas de 92x92, rampas, un puesto por planta con el atributo `Alcance` (78) y cofre en la última. `MapService`: atributo `Planta` en la roca, se conserva al reaparecer, y no sale encima de un jugador. `GameService.spotReach` y `TravelService` respetan `Alcance`. `MechanicsService`, `CombatService` y `GuideController` distinguen plantas. `Paisajes.arco`: el cartel flotaba entre peñascos que le tapaban las puntas y por detrás estaba en blanco; ahora cuelga de dos postes y se lee por los dos lados. `Paisajes.lomas`: molino, vallas y paja; `BosqueBuilder`: menos árboles, rocas y peñascos. `Navidad.client`: no nieva dentro de la mina. `Combat/Abilities`: en móvil pequeño «Golpe Sísmico» va junto a saltar (tapaba el contador).
- Instalado a la vez: minerales fieles (`MineralLooks`, `MineralModels`, `Models`) y el arreglo de picar (`DrillReach`, `DrillController`, `GameService`).
- Probado en Play, PC (perfil nuevo): entrar andando, bajar a las plantas 2 y 3 (unos 3 s por rampa), romper Arcilla, Carbón y Cobre hasta el final sin atascos, reaparición, y VENDER a 62 studs del puesto sin moverse. Hub, TALADROS y vuelta a la Pradera bien. Sin errores en la consola. Simulador de iPhone 7: entrar a la mina y HUD sin solapes, 60 fps medidos en este PC.
- Sin Studio: `tiendas_ui` 391, `guia_bujia` 68, `qa_correr` bien salvo `qa_tutorial` (igual que antes).
- Sin probar: perlas de la Playa, móvil real, mando, dos jugadores, guardado real, y la venta con el dedo. Las minas de las zonas 2 a 4 solo se han mirado por dentro, sin jugarlas.
- Efecto en el ritmo: vender sin caminar sube lo que se gana por hora y el simulador de economía no lo cuenta todavía. Lo valora el hilo de misiones y ritmo.
- Bóveda: «Genre Playbook - Simulators» (aplicado: lo nuevo y valioso se ve antes de llegar, y menos tiempo andando; descartado: puertas con candado entre plantas, porque la vida de la roca ya frena). «Map Layout Rules» está bloqueada.
- Copias: `snapshots/Bosque-2026-12-19_2313-mina-grande.rbxl` y `DRILLVERSE-Clasica-Mejorada-2026-12-19-mina-grande.rbxl`. Fotos en `docs/regiones/fotos-mina-grande/`.

## 19 de diciembre de 2026 · Picar: rocas «a 2 de vida» y mochila llena (archivos, sin Studio)

Hilo «Arreglar picar y mochila llena». Detalle: `docs/picar-mochila/INFORME.md`; se deshace con `docs/picar-mochila/picar-mochila.diff`.

- Motivo: josemi (16:05): las perlas de la Playa y otros minerales se quedan a 2 de vida y no se dejan picar; a veces no deja picar con la mochila llena; falta un sonido de error al no poder picar.
- Causa probable (leyendo el código, sin reproducir): en el último desgaste (25 %) el cliente apunta muy abajo; si el rayo no encuentra la cara de la roca, el punto de golpe se queda en su centro, siempre fuera del alcance, y el personaje se queda «acercándose» sin mandar golpes.
- Cambios: `shared/DrillReach.lua` (nuevo): cara más cercana y golpe desde donde está si lleva 0,6 s sin poder acercarse. `DrillController`: usa DrillReach, manda el golpe antes de los efectos (protegidos con pcall), con la mochila llena no camina hasta la roca y suena `bag_full` al pulsar, el Bloque de la Suerte se puede picar con la mochila llena, atributos `PicarEspera` y `PicarAtascos` para probar en Studio. `GameService`: vida por debajo de 0,001 = rota; aviso de mochila cada 2 s (antes 2,5 y se perdía uno de cada dos). `Config/Assets`: `bag_full` con `gap` 1.
- Sin tocar precios, vidas, premios, robots, misiones, arte ni `data`.
- Pruebas: `qa_picar` (nueva) 8 bien; `qa_correr --jugable` todo bien (`qa_tutorial` falla igual que antes); `audio_cliente` 1.086 bien; `controles_taladro` OK. Bóveda: «Input Responsiveness Buffering and Coyote Time» y «Feedback Timing - Sound Visual and Haptic Sync» (TL;DR). Sin probar en Studio, Play, móvil ni mando.

## 19 de diciembre de 2026 · Un solo hub y cada zona en su mapa

Hilo del mapa.

- Motivo: josemi pidió un solo hub, muy básico, solo para ir a los sitios (árbol gigante, Bujía, Chispa, tiendas y senderos), con entradas pequeñas ambientadas y «Viajar» (E). Pradera, Setas, Playa y Cantera debían ser mapas aparte, grandes y con varias minas. «No pongas todo aquí en el hub porque queda muy mal».
- Cambios: `Config/Mapas` (nuevo) lista los seis mapas (campamento, zonas 1 a 4 y Bosque Salvaje), en el mismo mundo a 1.400 studs. `Fields[n].area` trae el cuadrado de cada zona y sus tres minas; `Zonas.mines` las coloca. `BosqueBuilder` construye todos con la misma tubería (`useMap`). `BosqueService` atiende las puertas (etiqueta `PuertaViaje`) y deja cargado a cada jugador solo el relieve de su mapa (`PersistentPerPlayer`). `TravelService` llega a la pieza «Llegada», vende en el puesto de la zona y pone el atributo `Viajando`; `BosqueController` pinta candados y el cartel «Viajando a...». La guía y Bujía mandan primero a la Pradera. Brainbots y PvE pasan al Bosque Salvaje, al que se entra desde las Setas.
- Quitado: plaza antigua, cantera de bienvenida del hub (sus rocas están en la llegada a la Pradera), hoguera, tiendas de lona, poste de flechas, parterres y túneles cerrados.
- Simplificado después (josemi: «que entiendan bien que hay que hacer y farmear»), con una revisión de la distribución hecha por Fable: hub de 320 de lado con las tiendas a los lados del árbol, llegada a cada zona 56 studs más cerca de las minas, rocas junto al sendero, la Playa con mar al oeste y la Cantera sin cumbres verdes. De 40.931 a 29.298 piezas en total. Pradera (6.974) y Setas (8.202) siguen por encima de las 5.000 que proponía la revisión.
- La tarjeta de guía (`GuideController`) ya no se vacía al acabar los pasos de Bujía: «Mochila llena», «¡Taladro nuevo!» si llega el dinero, o «¡A picar!» en el hub.
- Integradas las entradas y los senderos del hilo de la plaza (`MapProps.entrada` y `sendero`). Cada entrada lleva su dibujo. El puesto de la Mochila abre la tienda en «Mejorar» (`AbrirEn` viaja en `OpenShop`), y la guía señala ese puesto; el botón TALADROS sigue yendo al taller.
- Horneado en `snapshots/Bosque-Studio.rbxl` a las 16:10 (32.674 piezas; la plaza antigua ya no está) y guardado. En Play (PC): la comprobación de mapas da OK (puertas, llegadas, rocas y relieve por jugador) y se ha ido andando a la Pradera, pulsado E y llegado. Sin probar aún con este mapa: picar, vender, mochila, vuelta, móvil, mando, dos jugadores y guardado real.
- Pendiente de instalar (en archivos): candado de las puertas cerradas por delante de la luz del portal, y la lista de encargos de la zona oculta hasta el paso 4 de la guía, para que haya una sola orden a la vez.
- Sin tocar precios, vidas, premios, probabilidades ni `data`.
- Pruebas sin Studio: `tiendas_ui` 377, `guia_bujia` 68, `audio_cliente` 1.086, `cajas_apertura` 74 y `menu_principal` 47, sin fallos; `qa_correr` bien salvo `qa_tutorial`, que falla igual que antes. Vistas con `tools/regiones/vista_region.py`. En Studio: `tests/studio/bosque_play_check.luau` está reescrito para estos mapas, sin ejecutar.

## 19 de diciembre de 2026 · Bujía enseña a jugar a los peques

Hilo del tutorial de Bujía, sin Studio. Sin probar en Play.

- Motivo: josemi quiere que, al empezar, Bujía guíe y explique lo muy básico para niños de 5 años (qué hay, qué es una mina, picar, vender y mejorar la mochila) y que se pueda saltar.
- Cambios: `BujiaGuia` (nuevo, cliente) comenta la cadena de misiones de Bujía con frases de 2 a 6 palabras, un dibujo grande en cada frase y un aro sobre el botón que toca (mochila, VENDER, TALADROS, mejora Mochila). Paso nuevo «¡Mochila más grande!» tras la primera venta, deducido de `upgrades.Backpack` (la mejora que ya había en TALADROS → MEJORAR); la tarjeta de `GuideController` lo enseña con un gancho (`GuideController.extra`, clave `paso3m`) y calla su bocadillo mientras Bujía habla abajo. Explica la mina al llegar al paso 4 y se despide al entrar en la cueva o al abrir la segunda zona. `BujiaDialogue` admite un dibujo por frase y letra más grande. `DrillShop` marca el botón de la mejora Mochila (`Tutorial = "mochila"`). `GuiaService` (nuevo, servidor) guarda `data.guia.estado` («nueva», «saltada», «hecha»; sin el campo cuenta como nueva, o hecha si la partida ya pasó la zona 2) y pone el atributo `GuiaBujia`. Saltar: botón de la caja (dos toques) o fila del menú del engranaje, que también deja volver a verla. Frases en `Config/Tutorial.GUIA`.
- `tools/studio_sync/servir_src.py` ya copia `BujiaDialogue`, `Spotlight` y `Config/Tutorial`; `TutorialController` y `TutorialService` siguen fuera (una sola guía).
- Sin tocar misiones, premios, precios ni la cadena de Bujía: las partidas a medias siguen donde iban.
- Pruebas: `tests/luau/guia_bujia.py` (nuevo) 65 bien: recorrido completo, saltar, volver a mitad, partida avanzada, primera venta de menos de 15 monedas (precio nuevo de la mochila: Bujía sigue con el taladro y la propone al llegar), reglas de la mochila, caja con dibujo, marca de la tienda en PC y móvil, y GuiaService. `tiendas_ui` 353 bien con el mismo fallo previo de `ZoneController`; `menu_principal` 47 bien. Bóveda consultada: «First-Time User Experience and Onboarding» (TL;DR y apartados 4 y 8). Aplicado: una frase, un destino y un señalador cada vez; dibujos antes que texto; el recordatorio sale una sola vez; saltar con confirmación sin perder premios; quien vuelve a mitad sigue donde iba. Descartado: esconder botones del HUD hasta su paso (la nota avisa de los problemas con quien salta o vuelve).

## 19 de diciembre de 2026 · Firmas sonoras: cada cosa que te toca suena distinto

Hilo de menú y música, sin Studio. Para oírlas: `docs/musica/firmas.html`.

- Motivo: josemi notó que descubrir carbón sonaba igual que descubrir algo exclusivo. Solo había cinco sonidos de premio para todo el juego.
- Cambios: `Shared/Firmas` (nuevo) compone una melodía propia para cada uno de los 60 minerales, sus brillantes, los 5 tesoros, las vetas, los premios del Bloque de la Suerte, los premios del día, los robots y las 12 zonas. Los instrumentos son tomas que ya estaban en `Assets`. `RevealController`, `CrateOpening`, `Audio.client` y `SoundController` las piden. Romper un épico o un legendario toca además el final de su melodía.
- `tools/make_firmas.py` crea 14 instrumentos propios en `assets/audio/instrumentos` (sin subir) y la página de escucha.
- Sin tocar servidor, probabilidades, premios ni `data`.
- Pruebas: `audio_cliente` (1.084), `cajas_apertura` (74), menú, tiendas, ajustes y HUD bien. `qa_correr` bien salvo `qa_tutorial`, que falla igual que antes. Sin probar en Play: falta oír la mezcla con las tomas de Roblox.

## 19 de diciembre de 2026 · La Pradera Pedrusca, prado abierto con cueva

Hilo del mapa, solo en archivos. Sin hornear y sin probar en Play.

- Motivo: josemi jugó y vio que la Pradera seguía siendo el mismo cuadrado con decorado, que se llegaba por teletransporte y que las rocas eran un bloque pardo con el mineral por encima. El tablón de encargos pintaba un texto antiguo sobre las tarjetas.
- Cambios: `Shared/Zonas` (nuevo) dice en qué zona está una posición y `Fields[1].area` es el prado de la región 1. `BosqueBuilder`: 18 corros de rocas, cueva de la mina 1 a la que se entra andando, tablón, Abuelo Azadón y puesto de VENDER en su boca, menos árboles, mapa como lámina para `CartelController`, y la parcela antigua se jubila con un paso a la Pradera. `Models.rock` y `MineralLooks.body`: roca entera de su mineral, sin ribete. `MapService` borra el texto provisional del tablón y `ZoneController` lo apaga si llega tarde. `MechanicsService`: la roca marcada sale cerca de un jugador.
- Sin tocar vidas, valores, pesos de rareza ni `data`.
- Pruebas: `minerales_aspecto` (60 rocas dibujadas) y `tiendas_ui` bien; `qa_correr` bien salvo `qa_tutorial`, que falla igual que antes. Copia previa en `snapshots/src-antes-pradera`.

## 19 de diciembre de 2026 · Iconos para todo, carteles ilustrados y botones sin capa blanca

Hilo de arte, sin Studio. Detalle en `studio/docs/ESTADO_DRILLVERSE.md`.

- Motivo: josemi veía recompensas y diálogos sin icono, un mapa hecho con cubos y una capa blanca sobrante en los botones de Navidad.
- Cambios: `Shared/IconosTexto` (qué dibujo toca a cada premio, aviso o personaje) conectado en 14 controladores; `CartelController`, `Shared/CartelesImagen` y `tools/carteles.py`; `Icons` cambia en vivo a la versión navideña; fuera `NieveHud`. Lista C13 con 20 dibujos nuevos.
- Pruebas: `qa_iconos`, `carteles.py`, `hud_avisos`, `hud_superior`, `tiendas_ui`, `menu_principal` bien. `qa_tutorial` falla igual que antes. Sin probar en Play ni en móvil.

## 19 de diciembre de 2026 · Apertura de las cajas de robot

Hilo de menú y música, sin Studio. Imagen simulada con las piezas reales en `docs/cajas/previa-apertura.png`.

- Motivo: Josemi pidió mejorar mucho la animación de las Cajas de Chatarra para que parezca que toca algo con valor. Antes era un cuadrado que giraba, sin sonido a tiempo, partículas ni cierre, y un aviso de texto decía el robot antes de abrirse.
- Cambios: `Controllers/CrateOpening.lua` (nuevo, tiempos y cantidades en la tabla `FX`), `QuestController` lo llama, `Audio.client` deja el sonido al momento de abrirse, `MissionService` manda dónde queda el robot y si es nuevo y no avisa por texto del robot de una caja.
- Sin tocar probabilidades, premios ni el formato de `data`.
- Pruebas: `py tests/luau/cajas_apertura.py` (74) y `py tests/luau/qa_correr.py cajas_robot` (2), nuevas. Regresiones de audio, menú, tiendas y HUD bien. Sin probar en Studio.

## 19 de diciembre de 2026 · Economía: tablones, encargos de mineral y maestrías

Hilo de economía, sin Studio. Detalle, métricas antes/después y límites en `docs/ECONOMIA_2026-12-19.md`; diff en `docs/economia_2026-12-19.diff`.

- Motivo: con el código real los tablones daban el 65-76 % de las monedas y en las zonas finales un taladro llegaba antes que el anterior. Los encargos de mineral pedían un 50 % más de rocas desde que el épico bajó del 12 % al 8 %. Las maestrías de las zonas 11 y 12 no se abrían nunca y `talk` fallaba.
- Cambios: `Quests.BOARD` (metas x2,5, premio fijo por nivel, caja cada 2 niveles), `Formulas.boardGoal` (+1 como mínimo por nivel), metas «ore» x2/3 en `Fields`, `Quests.masteryZone` en `MissionService`.
- Pruebas: `tests/luau/qa_economia.luau` (nueva, 6 casos) y `qa_correr.py --jugable` todo bien; `robots.py --test` bien. Simulador nuevo `tools/economia/partida.py` con el código real.
- Sin tocar saldos ni el formato de `data`. Sin probar en Studio.

## 18 de diciembre de 2026 · Inicio de la partida en la copia local

La fuente de la copia jugable es `studio/src`. El mapa, las piezas y el resto de objetos se conservan en el archivo de Studio. La cantera y los puestos de inicio se montan al pulsar Play. La guía usa MissionService y GuideController. El prototipo TutorialService queda fuera para evitar dos guías.

En una partida nueva controlada en Play se rompió la primera roca a los 2,1 s. La venta a los 12,7 s pasó de 6 a 28 monedas y de 18 a 0 minerales, sin repetir el pago en 3 s sobre el aro. La compra a los 31,5 s pasó de 123 a 63 monedas y dejó la potencia en 3,1. Son tiempos de una prueba dirigida. Las capturas 06 a 09 están en `../capturas/revision-bujia-venta`.

La guía indexa los puestos para evitar recorrer todo el mapa cada 0,25 segundos. El HUD solicita una foto inicial cuando ya escucha eventos. Los iconos de minerales y premios tienen versiones locales de 32 píxeles. La caché sin EditableImage guarda hasta ocho plantillas de arte y tres copias por hueco. Los atlas de alta resolución están en `assets/icons/minerales` y no se han publicado.

### Verificación reproducible

```powershell
python tests/luau/qa_correr.py --jugable
luau tests/luau/test_sell_logic.luau
luau tests/luau/test_drops.luau
luau tests/luau/bench_drops.luau
python tools/economia/robots.py --test
python -m unittest discover -s tests
```

Para comprobar un archivo guardado, ejecutar `python tools/extraer.py RUTA.rbxl` y después `python tools/instalador/verificar.py snapshots/revision-XXXX` con la carpeta que acaba de generar la extracción. Verifica rutas, clases y código y compila los scripts. Las pruebas sin motor usan un doble local y no escriben datos de jugadores. La prueba del prototipo desactivado se documenta en `tests/luau/QA_LEEME.md`.

La entrega `../DRILLVERSE-Jugable.rbxl` y la copia final de Studio comparten SHA-256 `FEA351E6410B5BD2C92CCF7B6E9EF45FC4E213D7517ABD0C86312CA956A655BC`. Rojo extrajo 155 scripts, verificados y compilados. La captura 13 muestra el inicio corregido.

### Mapa y onboarding · cierre en Studio (hilo de mapa, 23:25)

- Copia final: `snapshots/integrada/drillverse-integrada-2026-12-18-final.rbxl`. Sincronizada desde `studio/src` con `tools/studio_sync/servir_src.py` (servidor en localhost; Studio no deja usar 127.0.0.1, sí `localhost`).
- Arreglo del HUD vacío: el primer `State` llegaba antes de que escucharan todos los controladores y solo lo recibía DrillController. `client/init.client.lua` envía `State:FireServer("ready")` al final y GameService responde una vez por jugador con `syncNow` y `MissionService.syncNow`.
- Guía: `GuideController` indexa los puestos (sin `GetDescendants` en cada refresco), oculta las barras de las rocas que no son el objetivo ni están golpeadas, sube la flecha por encima de la barra, oculta el cartel de Bujía mientras habla, espera a que acabe la intro y muestra el bocadillo 4 s a la izquierda de Bujía. Pone `GuiaNino` para que `QuestController` saque el premio compacto (a la derecha, 1,6 s).
- `StarterQuarry`: Bujía en (-5, 47) mirando a la aparición y la roca alta que tapaba el bocadillo movida a (-17, 47). `moveNpc` conserva los pivotes locales de las articulaciones para que la cabeza no se separe del cuerpo.
- Pruebas en Studio: venta en servidor 18/18; venta desde el cliente 5/5; reconexión 18/18 al repetir con contadores por clave (17/18 en la primera ejecución con contador global, sin causa confirmada). En el último caso se conservaron los datos y hubo cero escrituras en total; barrido de 37 puestos (`tests/studio/qa_puestos_venta_servidor.luau`), donde todos venden una vez y exacto y los 12 avisos son del alcance mínimo de 26 studs o de puntos sobre tejados. No se pudo lanzar la prueba de dos jugadores desde aquí.
- Capturas 04 a 13 en `../capturas/revision-bujia-venta`.
## 17 de diciembre de 2026 · Organización del proyecto

**Motivo.** Integrar las ramas en main conserva el historial, pero el código del repositorio y las ediciones de Studio pueden divergir. Separar originales, fuentes, pruebas y resultados permite revisar cambios y reconstruir versiones sin sobrescribir el mundo de trabajo.

**Decisiones.** Se mantiene src/ para las fuentes de Rojo. El archivo antiguo pasa a places/historico/ y las compilaciones se escriben en builds/. Se unifican los nombres de audio e iconos. Las pruebas de Studio van en tests/studio/. Los directorios maps/, models/ y assets/animations/ quedan preparados para exportaciones revisadas. Los modelos que se generan con código permanecen en sus módulos.

**Mundo abierto.** Se incorporaron a src/world/ los cinco módulos de mechas del paquete mechas-v2, incluidos el controlador y los módulos compartidos. Se quitó del proyecto del mundo la ruta inexistente a GachaService porque sus scripts de arranque no la usan. Las implementaciones de cápsulas siguen disponibles en los paquetes de referencia. Se conservan las versiones anteriores para comparar.

**Validación.** Rojo 7.7.1 generó los dos lugares con 82 rutas de scripts en el principal y 79 en el mundo abierto. La prueba de comparación contra una copia del principal dio 82 coincidencias. Se ejecutaron la vista previa de Syncback y la prueba de diferencias con scripts duplicados. Compilar no demuestra que los módulos funcionen juntos en Play.

**Siguiente comprobación.** Exportar los lugares actuales y seguir la [guía de recuperación](../places/README.md). Validar el recorrido en Studio antes de cambiar la referencia del juego. No se modificó ni publicó ninguna experiencia de Roblox.

## 17 de diciembre de 2026 · Inicio en cada equipo

Para evitar que un colaborador dependa de la instalación de otro, README, AGENTS y CLAUDE enlazan una [guía común](INICIO.md). El diagnóstico consulta las versiones locales y busca copias en la raíz, snapshots/ y, si se llama DRILLVERSE, la carpeta superior. No abre los mundos ni instala herramientas. El complemento y la conexión se comprueban en Studio.

Se probaron la detección de copias, el diagnóstico con y sin Rojo en PATH y la compilación local con Rojo 7.7.1. Falta validar la conexión desde cada equipo y comparar la exportación actual. Esta entrada solo afecta al arranque del entorno y se puede revertir sin tocar los scripts del juego.

## 17 de diciembre de 2026 · Comparación de copias binarias

La vista previa anterior cubría solo los contenedores principales y omitía scripts vecinos. El nuevo comando tools/extraer.py amplía la extracción a los servicios de scripts y admite .rbxl directamente. Genera un proyecto independiente bajo snapshots/ para que Syncback nunca modifique la configuración de trabajo. Se probaron dos extracciones locales y se compararon rutas y contenidos. Mantener el archivo fuente intacto ante advertencias de compatibilidad del terreno. El resultado contiene código y modelos compartidos, sin sustituir el mapa original.

## 17 de diciembre de 2026 · Versión definitiva y actualización general

**Motivo.** Había tres versiones distintas del juego (el place de Studio, GitHub y el clon del PC) y se pidió una sola, con la actualización general encima: rendimiento, HUD, tres recompensas por roca, economía, vías, tipografía y cápsulas.

**Versión definitiva.** Manda la copia del place exportada el 17-12 a las 16:24 (`snapshots/drillverse.rbxl`, fuera de Git): era la más nueva (43 scripts por delante de GitHub y 6 que solo estaban allí). Está volcada en `studio/src` (commit 5a7c5dc). El trabajo local del PC (rama `backup/pc-local-2026-12-17`) se fusionó entero en `src/`, `incoming_previo_2026-12-15/`, `docs/` y `assets/`; donde chocaba con main gana main. Sus scripts de juego eran anteriores al place (aún vendían suerte y vales, que el place ya quitó), así que no lo sustituyen; se portaron las piezas que solo añadían: `MapCheck.holes/fillHoles`, `Relief.railBed` y las mayúsculas con tilde de `Abilities`.

**Rendimiento (causas encontradas leyendo el código).** 1) Cada icono eran de 130 a 390 Frames creados de uno en uno: una venta creaba más de 5.000 instancias. Ahora `Icons` usa una sola imagen por icono (EditableImage) o, si la experiencia no lo permite, una plantilla ya fusionada que se clona. 2) Cada roca rota mandaba el estado completo (87 robots) y dos veces el de encargos, y el cliente repintaba todo: `GameService.sync` y `MissionService.sync` agrupan a 5 envíos por segundo como mucho y el HUD pinta solo lo que cambia. 3) El servidor reescribía la etiqueta de vida de la roca en cada golpe: ahora la pinta el cliente (`RockLabels`) y solo a menos de 70 studs. 4) Bucles por fotograma de `AmbienceController` y `WaveController` recortados. 5) `DrillShop` no se pinta cerrada.

**Recompensas.** `Config/Drops`: exactamente tres tiradas independientes por roca, tabla normalizada al 100 %, decididas en `GameService.collect`. Brillante 1 de cada 84 rocas (antes 1 de cada 25), tuercas 1 de 556, vale 1 de 3.334. `DropsController` enseña las tres en una franja fija con rareza, cantidad y valor.

**Economía.** Precios de taladros por tiempo de juego (`Config/Drills`), mejoras con tope por taladro (`Upgrades`, `Formulas`), y derivados (tablones, robots, cápsulas, mina) atados al precio del taladro siguiente. Simulación (`tools/economia/`): antes, taladro 6 a los 10,7 min (5 min con suerte); ahora taladro 4 a los 12 min, taladro 6 a los 53 min, último a las 15,3 h; con suerte x3, un 35 a 40 % más rápido. No se tocó nada de Robux ni las probabilidades de las cápsulas. Servidor e interfaz leen los mismos módulos.

**Vías.** De la Plaza en adelante la vía va por un viaducto de 11 studs (`Rails.VIADUCT`): cinco de los seis caminos pasan por debajo con 8,5 studs libres; queda un paso a nivel dentro del llano de la estación de Superficie. Como el mapa está horneado, el viaducto solo se activa si la vía guardada se rehízo con él (atributo `ViaductoVias` en workspace); `MapRails.rebuild()` rehace solo la vía. `CombatService` ya no golpea a quien viaja.

**Tipografía y cápsulas.** `Theme` define seis papeles de texto, colores, rarezas y márgenes; `Ui.text` y `UiKit.label` limitan su tamaño al papel que toca. HUD con cifras de tamaño fijo y barra de meta del siguiente taladro. Cápsulas: botones con estado (abriendo, cerrada, cuánto falta) y resumen de resultados; las probabilidades ya se veían antes de tirar y no cambian.

**Pruebas ejecutadas (todas en la nube, sin Roblox).** `luau-compile` de todos los scripts de `studio/src` y `src`: sin errores. `tests/luau/test_drops.luau` con 2 millones de rocas: tres resultados por roca, tabla al 100 %, frecuencias medidas iguales a las declaradas. `tests/test_rails.py`: estaciones, túnel y tramo Minas-Plaza sin cambios, pendiente máxima 0,55 por stud, altura libre en cada camino. `python3 -m unittest discover -s tests`: 3 pruebas bien. Simulador de economía.

**Sin probar.** Nada se ha ejecutado en Studio: ni PC, ni móvil real, ni mando, ni dos jugadores, ni guardado real. En particular faltan por ver en Play: FPS antes y después, aspecto del HUD y de la franja en pantalla pequeña, EditableImage en la experiencia publicada, la vía rehecha y sus caballetes, y que ningún texto quede pequeño con el tope por papel. Quedan sin unificar los carteles del mundo (`QuestNpcs`, `ZoneController`) y el decorado de Navidad sigue creando unas 3.400 piezas al arrancar.

**Instalar en Studio.** `python3 tools/instalador/construir.py snapshots/revision-XXXX salida.rbxm` genera un modelo con los 32 scripts que cambian. En Studio parado: arrastrarlo a ServerStorage y, en la barra de comandos, `require(game.ServerStorage.ActualizacionDrillverse.Instalar).instalar()` y luego `.vias()`. No pisa scripts que hayan cambiado en el place después de la exportación (los lista como saltados).

**Cómo revertir.** En Studio, `.deshacer()` devuelve scripts y vía desde `ServerStorage.RespaldoActualizacion` (o Ctrl+Z). En Git, cada bloque es un commit de la rama `claude/project-thread-sp2trn`.

## Para futuras entradas

Indica fecha, motivo, decisión, rutas afectadas, pruebas ejecutadas, pendientes y cómo revertir. Para recuperar la estructura previa consulta el commit 812e72f en una carpeta separada.

## 18 diciembre 2026 · Codex · Auditoría inicial del PR #3

Rama local codex/qa-drillverse sobre 2fa6395. La base incluye main 9144b41 y los 11 commits del PR abierto. El repo previo c128f38 está limpio y ya forma parte de main. Esta rama sirve para comprobar el candidato, no para sincronizarlo. En studio/src frente a la carpeta externa del PC hay 105 archivos idénticos al normalizar saltos de línea, 44 modificados y 9 añadidos. El lugar activo sigue sin verificarse. No sustituir src por studio/src. Antes de integrar comprobar la exportación y la ruta de destino del instalador en una copia.

Claude Desktop usa Sonnet 5.5 para coordinar con esfuerzo fijo y Opus 5.5 Alto en los dos hilos de auditoría. Diseño, arquitectura, UI y arte en espera. No activar hilos redundantes. Conservar borradores. Sin cambios de versión publicada.

- python tools/economia/sim_economia.py da 24,8 y 49,8 horas para maximizar mejoras del perfil normal en ANTES y NUEVO. Son configuraciones internas, no mediciones de main y Studio.
- python tools/economia/mochila.py lee Drops y Formulas del candidato. 20 000 viajes independientes, semilla 318, mochila inicial, zona pública sin suerte, legado ni rocas especiales. 7,341 rocas por venta (P10/50/90 de 6/7/8), frente a 6,948 al dividir capacidad por media. Un 5,384 % de las unidades no cabe. No equivale al porcentaje de monedas perdidas. GameService limita el almacenamiento por tirada. DropsController ya avisa.
- Enganche.resolve usa el mayor entre el precio y 600 veces la potencia de zona. Con taladro 2, zona 2 y próximo precio 1500, la base es 1800. Tres misiones (288), calendario día 4 (144) y depósito lleno (750) sumarían 1182 (78,8 %). Escenario condicional, no un promedio ni un techo universal. Comprobar robots activos, tiempo fuera y estado al generar misiones antes de cambiar cifras.
- python -m unittest discover -s tests ejecutó cuatro pruebas correctas incluyendo tests/test_mochila.py y omitió viaducto por falta de Luau. tools/places.py no compiló por falta de Rojo. Sigue pendiente validar en Studio sin datos de producción.
- Inventario local en inventario-drillverse.csv fuera de Git. 149 archivos, 94 hashes únicos, incluye capturas. Atlas sin ID en studio/src. Pendientes revisión visual y validación de carga. No publicar.
- Próximo paso: contrastar resultados de Claude, validar lugar y revisar ventas, guardado y reconexión antes de ajustar economía. Para deshacer esta iteración basta con dejar de usar esta rama aislada.

## 18 diciembre 2026 · Codex y revisión de Claude · Candidato local sobre 86187b8

Los hilos de economía y QA inspeccionaron el candidato. Los cambios se guardan en codex/qa-drillverse. No se conectó Rojo ni se publicó el lugar. Mantener juntos los cambios de guardado de ambos lugares. Antes de probar, comparar una exportación reciente de cada uno. La copia de studio/src solo se aplica al candidato del instalador. Los proyectos Rojo apuntan a src, con una interfaz distinta.

### Economía y experiencia

- PremiosService fija las monedas de la casilla disponible al primer acceso elegible del día UTC. Verificar día 4 con taladro 4 y zona 4. Debe mostrar 3840 antes y después de comprar el siguiente taladro, pagar una vez e impedir otro cobro. Verificar reconexión y cambio de día. No se han reducido las monedas pasivas sin calibración.
- tools/economia respeta topes de Mochila y Suerte por taladro y conserva ambas al comprar. El perfil normal NUEVO llega al 14 en 872,1 minutos y al máximo en 48,5 h. El modelo anterior estimaba 49,8 h al máximo. Se corrige la estimación, no es una medición de juego. Aún faltan perfiles diarios, calibración y medición de tiempos reales.
- DrillShop usa bonificaciones de Upgrades, topes del servidor y precisión de centésimas. HudController limita animaciones y trabajo repetido, muestra VENDER al llenar y limita la barra de progreso. Verificar en pantalla estrecha y PC.
- assets/icons/hud3 contiene Atlas3.png y 16 casillas RGBA. Registro en Icons.lua. Menú, velocidad y suerte incluyen versiones locales de 40 px generadas por tools/hud3.ps1 en HudPixels.lua. Probar EditableImage y alternativa sin permisos. Otros 13 diseños registrados para futuras pantallas. Sin subida ni IDs nuevos.

### Red y guardado

- GameService y HudController acuerdan cacheMinersV1 tras recibir el primer estado completo. Se omiten filas solo cuando la tabla entera coincide. Forzar reenvío en el siguiente estado tras 5 segundos. Verificar altas, bajas, mutaciones, seguidores y reconexión. Medir tráfico y CPU antes y después. No hay medición de FPS todavía.
- DataService de src adopta el bloqueo del candidato de Studio. En ambos, una sesión viva impide sobrescritura y tras 12 s de espera se rechaza la entrada. Una sesión huérfana expira a los 180 s. RetentionService usa dailyStreak para evitar mezclar racha con la fecha de cápsula. El servidor sin PremiosService actualiza visto al guardar para no contar la visita al mundo abierto como ausencia. Validar viajes de ida y vuelta, cancelación, reconexión y partida antigua con almacén simulado. No probar con partidas reales.
- python -m unittest discover -s tests comprueba simulador, recursos y estructura. Ocho correctas y viaducto omitido sin Luau. Se amplió tests/studio/prueba_monetizacion.luau, pendiente de ejecutar en una copia de Studio con almacén falso. Verificar tutorial de Bujía antes de integrar. Volver a 86187b8 en otra carpeta para comparar sin alterar la rama.

## 19 de diciembre de 2026 · Iconos nuevos y respaldos de hud3

Motivo: sin los atlas subidos, los 16 iconos de hud3 se pintaban con el dibujo de otro icono (la X de cerrar salía como candado) y la tienda de taladros pedía `"Coin"` y salía una estrella. Faltaban dibujos para hablar con Bujía, sonido, desbloqueado, siguiente zona y «toca aquí».

Cambio: cinco iconos generados con IA en el estilo del pack (`assets/icons/generados`, con originales y prompts en su LEEME), Atlas4 con ID 0, `tools/iconos_generados.py` que añade 23 sprites de 24x24 a `IconSprites`, y en `Icons` el Atlas4, alias en español y prueba en minúsculas de los nombres desconocidos.

Pruebas: `py tests/luau/qa_correr.py iconos` pasa; `py tools/iconos_generados.py --check` dice que IconSprites está al día. `qa_tutorial` fallaba ya antes con el código anterior. No probado en Play.

## 19 de diciembre de 2026 · Minerales: la rareza se ve sin leer

Motivo: josemi pidió minerales mejor hechos y que los raros se vean más exclusivos, para que lo entienda un niño de 5 años. Medido con el código anterior: común, poco común y raro llevaban los mismos 5 minerales y casi ninguna señal; el Cobre (épico) y el Carbón (raro) tenían un acabado peor que el de su rareza.

Cambio: `Looks.RUNG` en `studio/src/shared/MineralLooks.lua` (minerales, estrellas, aro en el suelo, corona, chispas y luz por rareza), aplicado en `Models.rock` y `MineralModels.build`. El acabado nunca baja de la rareza. `VeinService.dress` no cuenta el aro como roca.

Pruebas: `py tests/luau/minerales_aspecto.py` (nuevo, con `minerales_roblox.luau`) construye las 60 rocas y 65 iconos sin Studio y pasa: cada rareza suma señales, 9,5 piezas por roca de media (antes 10,6), 17 chispas/s por zona como mucho, luz solo en legendarios. `py tests/luau/qa_correr.py`: solo falla `qa_tutorial`, que ya fallaba. No probado en Play ni en móvil. Las rocas guardadas en el mapa hay que rehacerlas en Studio.

## 19 de diciembre de 2026 · Iconos nítidos sin atlas y lista de imágenes

Motivo: josemi vio los iconos pixelados y sin Navidad. Con los atlas sin subir, el juego ampliaba sprites de 24 px.

Cambio: `tools/iconos_hd.py` genera `studio/src/shared/IconHD.lua` (61 iconos a 64x64, paleta RGBA y RLE en base64) e `Icons.new` los pinta con EditableImage cuando el juego lo permite; si no, sprites como antes. `tools/lista_iconos.py` genera `docs/prompts-imagenes/LISTA_COMPLETA.md` y `lista_iconos.json` con todas las imágenes que faltan, su versión de Navidad, prompt y carpeta.

Pruebas: `py tests/luau/qa_correr.py iconos` pasa; `py tools/iconos_hd.py --check` al día. No probado en Play.

## 19-12-2026 · Primer lote de iconos de Josemi (arte)

Cambio: `tools/iconos_entrantes.py` integra los PNG de `assets/icons/chatgpt/{normal,navidad}` en `Shared/IconExtra.lua` (64 px) y en `IconSprites` (24 px, solo iconos nuevos); `Icons` pinta la versión navideña solo con `NavidadActiva`. `qa_roblox` expone `W.G` para poder poner dobles de globales (Content, Vector2) en una prueba.
Motivo: Josemi genera las imágenes él mismo (sin gastar créditos) y quiere las de Navidad aparte, activas solo durante el evento.
Pruebas: `qa_iconos` pasa; suite completa sin fallos nuevos (`qa_tutorial` ya fallaba). No probado en Play.

## 19-12-2026 · Plan de regiones (diseño)

Cambio: `docs/regiones/PLAN.md` (nuevo) y sección C12 «Regiones, mapa y Caja Fuerte» en `tools/lista_iconos.py`; regenerados `docs/prompts-imagenes/LISTA_COMPLETA.md` y `lista_iconos.json` (30 iconos nuevos, 4 de Navidad).
Motivo: josemi quiere regiones grandes y ambientadas con minas dentro de montañas, robots que farmean, vendedor por región, mapa y lore.
Pruebas: `py tools/lista_iconos.py` sin errores; el diff de la lista solo cambia la sección C12 y los totales. No hay código de juego.

## 19-12-2026 · PvE del Bosque y Brainbots pilotables (archivos, sin Studio)

Cambio: bichos del Bosque en campamentos que despiertan al acercarte (7 especies y el jefe Rey Pinzón), cacerías con oleadas, botín de chatarra y núcleos con seguro, trofeos por especie, y 9 Brainbots que se compran con monedas, se mejoran y se pilotan con 3 modos. Nuevos `Config/Pve`, `Config/Brainbots`, `PveFormulas`, `BrainbotModels`, `PveService`, `BrainbotService`, `BrainbotController`; cambios en `CombatService`, `Config/Combat`, `EnemyModels`, `Combat/Abilities` y los dos `init`. Detalle en `docs/combate-robots/IMPLEMENTACION.md`. PvP sin tocar.
Motivo: josemi aprobó el PvE primero, sin perder nada al caer, y Brainbots con nombres y diseños propios (puntos 7, 9 y 10 de la propuesta).
Pruebas: `qa_brainbots` 14 bien, `qa_pve` 10 bien, `qa_combate_pve` 6 bien (encontró que la Seta Petardo nunca llegaba a explotar; arreglado). Suite completa: solo falla `qa_tutorial`, que ya fallaba. `py tools/economia/sim_pve.py`: cazar paga el 38 % de picar; una hora de caza da unas 770 de chatarra y 1 núcleo. `qa_roblox`: `Color3:Lerp` y `GetPivot` tras `PivotTo`. 14 iconos nuevos en la sección C5 de la lista. No probado en Studio, Play, móvil ni mando.

## 19-12-2026 · Menú principal, música de menú y por región, sonido de renacer (archivos, sin Studio)

Cambio: nuevo menú principal (`Controllers/MainMenu`, `Config/Menu`) que sale tras los logos y espera a JUGAR; `IntroController.play` hace logos y menú y mantiene `isRunning` hasta JUGAR (nuevos `inLogos` y `started`); `FirstView` espera al menú; `MusicController.setScene` y región Bosque (`Assets.MusicRegions`) con prioridad escena > jefe > zona > región > plaza; `Assets.Music.menu` y `.bosque` (y en Navidad) con pistas que ya estaban; `AudioSettings.toggle/isOn/Changed` para los botones del menú; sonido `rebirth` (lo lanza `Audio.client` con `Renacido`); cascabeles en `rebirth` y `unlock`; huecos `Assets.Propios` para IDs del dueño. Detalle y decisiones en `docs/musica/MENU_Y_NAVIDAD.md`.
Motivo: josemi pidió menú principal (no existía) y música de verdad, pensado para un niño de 5 años, con ambiente navideño, consultando a ChatGPT.
Pruebas: nuevo `tests/luau/menu_principal.py` 47 bien; `audio_cliente` 152 bien (antes 107); `tiendas_ui` 342, `paneles_audio`, `hud_superior`, `hud_inferior`, `hud_avisos` bien; `qa_correr` solo con el fallo viejo de `qa_tutorial`; selene sin avisos en los archivos tocados. No probado en Studio, Play, móvil ni mando.


## 19-12-2026 · Renacer, plantas, Caja Fuerte y Bloque de la Suerte (código, sin Studio)

Cambio: plantas por región (`Config/Plantas`), renacer con Taller (`Config/Rebirth`, `RebirthService`, `RenacerController`), Caja Fuerte donde guardan los robots y se vende junto a una puerta o un vendedor, con tutorial de 6 pasos (`Config/CajaFuerte`, `CajaFuerteService`, `CajaController`) y Bloque de la Suerte gratis con probabilidades a la vista (`Config/LuckyBlock`, `LuckyService`, `SuerteController`). Datos nuevos con valor por defecto: `rebirth`, `lucky`, `boosts`, `silo`. `partida.py` mide el bloque (`--sin-suerte`) y la cadena de renaceres (`--renacer`), y limpia el doble entre partidas (antes se quedaba sin memoria). Detalle, medidas y ganchos para el mapa: `docs/minas-interiores/IMPLEMENTACION.md`.
Motivo: respuestas 1, 3, 6 y 8 de josemi y `docs/regiones/PLAN.md`.
Pruebas: `qa_renacer` 9/9, `qa_suerte` 14/14, `qa_caja` 12/12, `tiendas_ui` 342/342; suite completa sin fallos nuevos (`qa_tutorial` ya fallaba; `qa_combate_pve` es del hilo de combate). No probado en Play.

## 19-12-2026 · Las cuatro zonas de la región 1, paisaje abierto (archivos, sin Studio)

Cambio: `Fields[2..4].area`, `Shared/Zonas` (esquinas redondas y orden), `BosqueBuilder` (cuevas 2 a 4, suelos, corros, lomas, jubilar parcelas), `SetasGigantes`, `Paisajes` y `ZonaAmbiente` (nuevos), `MechanicsService` (perlas junto al jugador y marea en el lago), `MapThemes.props`, `BosqueController`, `BosqueService`, `ZoneController` y `tools/regiones/vista_region.py` (nuevo).
Motivo: josemi (13:21 y 13:29): la Pradera y el Bosque de Setas tienen que ser un mapa de verdad donde entras en las minas y las explotas, con setas distintas y luciérnagas de colores, «y eso con todos».
Pruebas: todo compila; la región completa se construye con el código real sobre el Roblox simulado (304 rocas, 48 corros, 28.080 piezas) y se han mirado sus vistas; `tiendas_ui` y `qa_correr` sin fallos nuevos (`qa_tutorial` ya fallaba). No horneado en Studio ni probado en Play.

## 19-12-2026 · Premios al picar, mochila y ritmo de regiones (archivos, sin Studio)

Cambio: el regalo de la franja solo sale desde «Veta rica» (`Drops.GIFT_TIER = 3`, lo lee `DropsController`); vetas a la mitad (`Veins.CHANCE` 0,025, seca a 60); tesoros más raros (1 de cada 100 a 10.000, seguros a 600 y 12.000); Bloque de la Suerte 1 de cada 300 (190 en la planta 12), seguro a 750 y premios de tiempo que se rellenan hasta 20 min sin bajar lo que quedaba (`LuckyService`); rocas de Navidad 1 de cada 30 con 7 copos; mochila al 10 % del taladro por nivel y 2 niveles por taladro (`Upgrades.Backpack`); taladros 5 a 14 más caros (`Config/Drills`). `partida.py` cuenta los avisos de premio, el valor de los tesoros y las mejoras compradas. Detalle y medidas en `docs/ECONOMIA_PREMIOS_Y_RITMO_2026-12-19.md`; se deshace con `docs/economia_premios_ritmo_2026-12-19.diff`.
Motivo: josemi: los premios al picar salen muchísimos y dan ventaja, la mochila no puede estar chetada y en 2 horas no se puede pasar el juego. Medido: premio en 1 de cada 2 rocas con Navidad, mochila de 105 huecos por 20 monedas y las 12 zonas en 4 h.
Pruebas: `qa_economia` 7 (nueva «presupuesto de premios al picar»), `qa_suerte` 14, suite completa sin fallos nuevos (`qa_tutorial` y `qa_iconos` ya fallaban), `test_drops` OK. `partida.py` 12 partidas de 16 h: jugador medio, región 2 a los 47 min, región 3 a las 4,1 h, 12 zonas a las 7,9 h. Ejecutado en la nube con una copia de `studio/src`. No probado en Studio, Play ni móvil. Sin tocar saldos guardados.

## 19-12-2026 · Región 1 nueva instalada en Studio y primera prueba (copia Bosque-Studio)

Cambio: sincronizado todo `studio/src` (mapa, combate, sonidos, iconos, guía de Bujía y economía) y horneado `BosqueBuilder.build()`. `SNOW_BY_ZONE["Bosque"] = 0.08`, luz violeta más suave, cartel de las minas 2 a 4 sin «¡Entra y pica!» y `DialogoNpc` en `QuestController` (este último en archivos, sin instalar). `tools/studio_sync/sincronizar.luau` guarda el guion de copia.
Motivo: josemi pidió parar la partida e instalar; la Navidad pintaba de blanco toda la región y la caja de Bujía se montaba con la de Chispa.
Pruebas en Play (PC): 304 rocas, ninguna fuera de su zona; se entra y se sale andando de la cueva 1; la barrera de la mina 2 no deja pasar; 60 fps en el campamento; consola sin errores. Sin probar: móvil, minas 3 y 4, combate, sonidos, economía, mando a fondo, dos jugadores y guardado real.
