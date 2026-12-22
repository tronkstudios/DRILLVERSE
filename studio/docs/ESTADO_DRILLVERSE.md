# Estado DRILLVERSE · registro de sesiones de Claude

> 22-12 · **Subida a GitHub y al place.** El place de Roblox (105066796348766, versión 176, privado) seguía con el juego del 17-18-12: el modo parcelas solo vivía en `parcelas-studio/Parcelas-Studio.rbxl`. Se cargó en esa copia el código de qa-clasica (incluye «Menas: vuelven las de antes»), se horneó y se probó en Play en PC: arranca sin errores (solo el aviso de espera de `ReplicatedStorage.Navidad`, que aparece luego). IDs de productos a cero. Copia previa: `parcelas-studio/Parcelas-2026-12-22_antes-de-publicar.rbxl`. Código en la rama `claude/subida-22-dic`.

> 20-12 · **Plaza del principio, guía de pantalla, detalle del mapa y PvE juntados en modo parcelas. Cargado en `parcelas-studio/Parcelas-Studio.rbxl`; en Play solo se ha mirado la llegada y el tutorial** (hilo del mapa).
> - Se empieza en la plaza antigua (`ParcelasHorno.plaza` trae tiendas, Caja Fuerte, gachapón y Bujía), sin menú JUGAR ni portales a otras regiones; queda solo la puerta del mundo PvE. Camino y flecha a la parcela 1.
> - Bujía enseña la pantalla con un círculo que parpadea (`Config/Tutorial`, `BujiaGuia`, `Spotlight`). Renacer, apagado.
> - Arreglado tras verlo en Play: losas de nieve de `Montanas.Horizonte` en la plaza (111 fuera) y cabezas de Bujía y Chispa separadas.
> - SIN cargar aún en el place: menas de antes (josemi: con las de trozos cuesta picar), camino de tierra por `Parcelas.CAMINO` (la flecha se metía entre pinos en z -216) y el contorno amarillo de todo el mapa (`GuideController`). Hay que sincronizar y hornear otra vez.
> - SIN probar: picar, vender y PvE con esta versión, móvil, FPS, mando, dos jugadores y guardado real.
> - Cargar: `py tools/studio_sync/servir_src.py 34902` y `tools/studio_sync/sincronizar_y_hornear_parcelas.luau` en Edit. Informes: `docs/parcelas/`.
> - Bóveda: no consultada; el diseño lo pidió josemi en el hilo.

> 20-12 · **Modo parcelas montado en Studio, en copia aparte** (`DRILLVERSE/parcelas-studio`, hilo del mapa). Servidor probado; sin capturas ni móvil porque la pantalla del PC estaba apagada. Detalle y fallos corregidos: `parcelas-studio/INFORME.md`.

> 19-12 · **Una mina grande por plantas en cada zona (1 a 4), venta dentro de la mina y cartel de la Pradera. Instalado en `snapshots/Bosque-Studio.rbxl` y jugado en PC** (hilo del mapa).
> - Tres plantas con rampa; abajo salen más los minerales valiosos (`Zonas.PLANTAS`); un puesto por planta que vende desde toda ella (`Alcance`). Detalle, pruebas y lo que falta: `docs/BITACORA.md`.
> - Instalados también los minerales fieles y el arreglo de picar. Faltan por probar: perlas de la Playa, móvil real, mando, dos jugadores y guardado real.
> - Bóveda: *Genre Playbook - Simulators* (aplicado: ver lo valioso antes de llegar, menos paseo; descartado: candados entre plantas).

> 19-12 · **Hub navideño: un solo abeto gigante, senderos de verdad, cuatro entradas con «Viajar» y el puesto de la mochila. En archivos, SIN instalar y SIN probar en Play** (hilo de la plaza navideña, no usó Studio).
> - Hecho en `Services.MapProps`: `Props.sendero(padre, puntos, ancho)` (curva suave, borde de tierra irregular, centro pisado y losas; sin colisión ni sombra); `Props.entrada(padre, cf, id)` para las zonas 1 a 4: pedrusco enorme con musgo y un pico clavado, colina de musgo con cueva y setas gigantes, acantilado de arena con palmeras y coral, cantera en gradas de sillares con su grúa. Cada una lleva el portal «Viaje» con «Viajar» (sin línea de vista), el nombre en dos líneas en la tabla «CartelEntrada» y encima la tabla 3:2 «CartelDibujo» (etiqueta CartelDibujado, Dibujo = minaPedrusco, minaSeta, zonaPlaya o zonaCantera). Para otra zona devuelve nil y sale el arco del mapa. Puesto de la Mochila junto al Taller (`Props.backpackStand`): mostrador «MostradorMochila» con Shop = "Drills" y AbrirEn = "Upgrade" y aviso «Mejorar mochila»; la economía no cambia.
> - Hecho en `navidad/Decorado`: solo el gran abeto (tronco grande, luces y adornos) con regalos al pie, escarcha, luces bajo los carteles de las entradas y el toldo de la mochila, y lo navideño de las tiendas. Fuera bastones, muñeco, montones de nieve, cartel suelto y el decorado de la plaza antigua.
> - Para instalar: `ServerScriptService.Server.Services.MapProps` y `ServerScriptService.Navidad.Decorado`, y volver a hornear el campamento (`BosqueBuilder` ya llama a `Props.entrada` y `Props.sendero`). Para que el puesto abra la pestaña de mejoras falta un enganche en el cliente (lo lleva el hilo de interfaces). Copias de antes en `qa-clasica/docs/plaza-navidad/` (`MapProps.antes.lua` y `Decorado.antes.lua`).
> - Bóveda: *World Composition and Set Dressing* (aplicado: el abeto es el único protagonista y las entradas lo enmarcan; delante de cada portal no hay nada; nada flota), *Lobby and Hub Design* (aplicado: las salidas se ven desde la aparición y no quedan detrás del abeto; el decorado de Navidad va en su carpeta y no tapa avisos) y *Shape Language and Silhouette Testing* (aplicado: cada entrada tiene una silueta distinta: cúpula, colina con setas, acantilado con palmeras y gradas con grúa).
> - Probado sin Studio: el campamento se construye con el código real del disco y un Roblox simulado (5.301 piezas, sin avisos; las entradas son 698, los senderos 582 y el abeto 1.075). Revisado por programa: 0 piezas flotando en entradas, senderos, abeto, luces y puesto, y ninguna cara que parpadee a la vista. Vistas renderizadas en `qa-clasica/docs/plaza-navidad/` (aparición, desde arriba, entradas y puesto).
> - Falta: instalar y hornear cuando josemi pare de jugar, mirar en Play que el texto de los carteles se lee desde el cruce, entrar por cada portal, y medir en móvil (el campamento pasa de los 4.531 de la nota de referencia).

> 19-12 · **Firmas sonoras: cada mineral, tesoro, premio, robot y zona con su melodía. En archivos, SIN instalar y SIN oír en Play** (hilo de menú y música).
> - Para instalar juntos: `Shared.Firmas` (nuevo), `Shared.Config.Assets`, `Controllers.{SoundController, RevealController, CrateOpening}` y `StarterPlayerScripts.Audio`. `RevealController` y `CrateOpening` necesitan además `Shared.IconosTexto`.
> - El espectáculo va de 1 a 8 = rareza + región. Un mineral nuevo en `Config/Fields` recibe su melodía solo. `Assets.Propios.instrumentos` está a 0: con los ID del dueño cambian todas a la vez.
> - Bóveda: *Sound Design for Games* (más capas, no solo más volumen; capas en alturas distintas; voces limitadas). Descartado: un archivo de audio por mineral (60 subidas) y cambiar tonos al azar, porque dejaría de reconocerse.
> - En Play hay que oír: si la melodía se distingue con las tomas de metal y cristal, el volumen de las de rango 7 y 8, y si cansa la de romper épicos.

> 19-12 · **Las cuatro zonas de la región 1 son paisaje abierto: Pradera Pedrusca, Bosque de Setas, Playa de Coral y Cantera Vieja. Horneadas en `Bosque-Studio.rbxl`; probado en PC solo: cueva 1, barrera 2 y 60 fps en el campamento** (hilo de mapa).
> - Nuevos: `Services.SetasGigantes`, `Services.Paisajes`, `Controllers.ZonaAmbiente`. Cambian además de lo de la entrada siguiente: `Services.MapThemes`, `Controllers.BosqueController`. Todo se instala junto; después, en Edit, `BosqueBuilder.build()`.
> - Zona n = `Fields[n].area` (ver `Shared/Zonas`: si se pisan, gana la de número más alto). Las cuatro minas son cuevas a las que se entra andando; la 2, la 3 y la 4 llevan una barrera que se quita solo para quien tiene la zona. Las parcelas cuadradas 1 a 4 se jubilan con un paso a la zona de verdad. Las zonas 5 a 12 siguen igual.
> - Pradera: 13 lomas, 26 mantos de flores y 18 corros. Setas: cuatro formas, 154 setas (una de 92 studs de ancho en la cima), esporas, 34 focos de luciérnagas y luz violeta solo en la pantalla de quien entra. Playa: cascada del monte al lago, faro, barco, palmeras y corales; la marea sube alrededor del lago. Cantera: gradas, grúa, caseta y bloques.
> - `py tools/regiones/vista_region.py docs/regiones/previas` ejecuta el BosqueBuilder real sin Studio y dibuja la región. Da unas 28.000 piezas en total (antes 15.834). Es una vista para revisar formas: ni la luz ni los sitios al azar son los de Studio.
> - Bóveda: *Level of Detail and Model Streaming* (solo lo que orienta va siempre cargado: relieve, bocas, faro, grúa y la seta de la cima). Descartado: cambiar la hora del día en las Setas, porque el mecha guarda y repone esa hora.
> - Falta: fps en móvil con casi el doble de piezas, colisiones de las cuevas, barreras, marea y temblor en las zonas nuevas.

> 19-12 · **Pradera Pedrusca abierta, cueva de la mina 1 y rocas enteras: escritas en archivos, SIN hornear y SIN probar en Play** (hilo de mapa).
> - Para instalar juntos: `Shared.Zonas` (nuevo), `Shared.Config.Fields`, `Shared.Models`, `Shared.MineralLooks`, `Shared.MineralModels`, `Services.{MapService, BosqueBuilder, BosqueService, PraderaPedrusca, MechanicsService, TravelService, MapBuilder}`, `Controllers.ZoneController`. Después, en Edit, `BosqueBuilder.build()` y `tests/studio/bosque_play_check.luau` en Play.
> - La zona 1 es `Fields[1].area` (sin el campamento ni el Bosque Salvaje). Las zonas 2 a 4: ver la entrada anterior.
> - Bóveda: *Level of Detail and Model Streaming* (detalle por trozos, relieve siempre cargado). Descartado: repartir rocas sueltas al azar; van en corros para que siempre haya otra al lado.
> - Falta: verla en Studio, fps en móvil, camino de la guía y colisiones de la cueva.

> 19-12 · **Apertura de las cajas de robot rehecha: escrita en archivos, SIN instalar en Studio y SIN probar en Play** (hilo de menú y música, no usó Studio).
> - Hecho: `Controllers/CrateOpening` (nuevo) sustituye a la sección CAJAS de `QuestController`. Caja 3D distinta por tipo (con nieve y lazo en Navidad) que cae y tiembla; la luz sube solo por las rarezas posibles de esa caja hasta la real; tapa volando, destello, rayos, confeti, sonido y vibración; robot en peana con estrellas, «Pica como N Minibots» (misma cuenta que `Formulas`), lo que hace y dónde está. Tocar salta el suspense y luego cierra. Versión pequeña con `GuiaNino` y sin movimiento con ReducedMotion.
> - Servidor: `MissionService.grantRobot` manda `where` e `isNew` en `RobotGot` y `CrateOpened`, y el robot de una caja ya no sale en un aviso de texto antes de abrirse. `Audio.client` ya no toca `reveal_n` al llegar el remoto: suena al abrirse. Probabilidades y premios sin cambios.
> - Para instalar juntos: `Controllers.CrateOpening` (nuevo), `Controllers.QuestController`, `StarterPlayerScripts.Audio`, `Services.MissionService` y `Shared.IconosTexto` (hilo de arte; CrateOpening lo usa).
> - Bóveda: *Reward Moments and Celebrations* (cada rareza añade capas, oscurecer solo en legendario y mítico, la luz dice la verdad, tocar para saltar) y *UI Motion Language and Timing* (salida 0,14 s sin rebote). Descartado: 0,3-0,5 s para la común (aquí 1,4 s hasta abrirse: las cajas son pocas y Josemi pide que se sienta valiosa) y ruleta de premios.
> - Probado sin Studio: `cajas_apertura` 74, `qa_cajas_robot` 2, regresiones bien; `qa_tutorial` con su fallo viejo. Falta: Play, móvil, vibración real, oírlo y FPS.

> 19-12 · **Región 1, Bosque Pedrusco: horneado en `qa-clasica/snapshots/Bosque-Studio.rbxl` (copia aislada), SIN probar en Play** (hilo de mapa). Studio no arranca Play desde la herramienta desde las 05:30 (ni tras cerrar y abrir el place); probablemente hay una ventana abierta en Studio. Copias con fecha: `snapshots/Bosque-2026-12-19_0534…0554-*.rbxl`.
> - Hecho (`BosqueBuilder`, `BosqueService`, `BosqueController`; cambios en MapService, GameService, TravelService, StarterQuarry, QuestNpcs, GuideController, FirstView, init de cliente y servidor, `navidad/Decorado`): bosque de 1.024 × 1.024 al este del mapa, relieve de cubos (suelo, 4 montañas en columnas con nieve, sierra, lago, caminos), campamento con Taller de Bujía, robots, Don Bellota (VENDER lleva a él), Caja Fuerte, taller de Brainbots y cantera de bienvenida; aparición en un enlosado con el MAPA DEL BOSQUE; 4 bocas (entrar lleva a la zona de siempre; salida «AL BOSQUE» en cada zona), candado en las cerradas; 2 túneles cerrados a las regiones 2 y 3; Bosque salvaje al sur con PveCamp ×4, PveSafeSpawn y BrainbotTaller; Navidad en el bosque. 14.809 piezas, 2.467 siempre cargadas (relieve).
> - Bóveda: *Level of Detail and Model Streaming* (solo lo imprescindible Persistent): el relieve es Persistent para que el horizonte no quede vacío con radio 256; caminos y detalle fino van por trozos de 128 y se cargan por zonas; hierba fusionada en tiras y sin suelo bajo las montañas. Descartado: terreno liso (no pegaba con los cubos) y SLIM (beta, necesita place publicado).
> - Ojo: `MapBuilder.build` borra `Map.Bosque`; después hay que llamar a `BosqueBuilder.build()`. `servir_src.py` no sirve BujiaDialogue, Spotlight ni Config/Tutorial (CajaController los necesita): se copiaron a mano.
> - Probado sin Play: regresiones (`qa_correr` todo bien salvo el fallo viejo de `qa_tutorial`; `tiendas_ui` 368/368; `partida.py` normal), bocas despejadas por rayos, capturas en Edit. Falta todo lo de Play: guion en `qa-clasica/docs/regiones/PRUEBAS_BOSQUE.md` y comprobación `qa-clasica/tests/studio/bosque_play_check.luau`.

> 19-12 · **Menú principal y música de menú y por región: escrito en archivos, SIN instalar en Studio y SIN probar en Play** (hilo de menú y música, no usó Studio). Detalle: `qa-clasica/docs/musica/MENU_Y_NAVIDAD.md`.
> - Hecho: tras los logos, menú con Bujía en el mundo, título, JUGAR que late, botones de música y efectos, mano de ayuda a los 7 s; esconde HUD, controles táctiles y movimiento hasta JUGAR. Tutorial, guía, premios y primera cámara esperan (`IntroController.isRunning`). Música: escena «menu» > jefe > zona > región (Bosque) > plaza, con pistas que ya estaban. Sonido de renacer y cascabeles en renacer y minas nuevas. Huecos `Assets.Propios` para audio propio.
> - Para instalar: `Controllers.MainMenu` (nuevo), `Shared.Config.Menu` (nuevo) y cambios en `IntroController`, `FirstView`, `MusicController`, `AudioSettings`, `Shared.Config.Assets` y `StarterPlayerScripts.Audio`. Pruebas automáticas en Studio: `ReplicatedStorage:SetAttribute("SaltarMenu", true)` antes de Play.
> - Bóveda: *Discovery and the Algorithm* y *Case Study - Fast Join and Deferred Loading* (menú sobre el mundo, HUD escondido hasta JUGAR, sin más pantallas). Descartado el silencio de 0-2 s entre pistas que propuso ChatGPT (choca con *Music and Adaptive Audio*).
> - Probado sin Studio: `menu_principal` 47, `audio_cliente` 152, regresiones de HUD y tiendas bien; `qa_tutorial` con su fallo viejo. Falta: Play, plano real de Bujía, móvil, mando y oírlo.

> 19-12 · **PvE del Bosque y Brainbots pilotables: escrito en archivos, SIN instalar en Studio y SIN probar en Play** (hilo de combate, no usó Studio). Detalle: `qa-clasica/docs/combate-robots/IMPLEMENTACION.md`.
> - Hecho: 7 bichos y el jefe Rey Pinzón en 4 campamentos (`Config/Pve`, `PveService`), 9 Brainbots con 3 modos y mejoras (`Config/Brainbots`, `BrainbotService`, `BrainbotController`), explosivo, apoyo y 3 atacantes como mucho en `CombatService`. Al caer no se pierde nada. PvP sin tocar. El almacén maestro se lee por `Brainbots.ALMACEN` (si no está, las mejoras no piden minerales).
> - Para el mapa: etiquetas `PveCamp` (atributo `Camp`), `PveSafeSpawn` (atributo `Region` = `bosque`) y `BrainbotTaller`.
> - Bóveda: *Enemy Archetype Kit* (añadidos explosivo y apoyo; descartados francotirador e invocador), *Squad AI - Attack Tokens* (3 fichas; descartado el flanqueo coordinado por CPU en móvil), *Drop Tables Rarity and Pity Systems* (botín en tablas y seguro de núcleo a las 40 élites).
> - Probado sin Studio: `qa_brainbots` 14, `qa_pve` 10 y `qa_combate_pve` 6 bien; suite completa solo con el fallo viejo de `qa_tutorial`. `tools/economia/sim_pve.py`: cazar paga el 38 % de picar. Falta: Play, móvil, mando, dos jugadores y guardado real.

> 19-12 · **Arte: iconos nítidos sin subir nada y lista completa de imágenes** (hilo de arte, sin Studio ni créditos).
> - Por qué se veían pixelados: con `Icons.ATLAS` a 0 se pintaban los sprites de 24x24 (avisos 20x20) ampliados a 36-72 px. Nuevo `Shared/IconHD` (`tools/iconos_hd.py`): copia de 64x64 con alfa suave de 61 iconos (atlas 1-4, avisos, tuerca, visto bueno), 299 KB. `Icons.new` la pinta con EditableImage antes que los sprites; si el juego no tiene «Allow Mesh / Image APIs», lo intenta una vez y sigue con los sprites. Comparación en `assets/icons/generados/nitidez_antes_despues.png`.
> - Navidad: solo 3 de 61 iconos de interfaz la llevan (copo, tienda, casa). Josemi generará él las imágenes: `docs/prompts-imagenes/LISTA_COMPLETA.md` (`tools/lista_iconos.py`, también en JSON) con 283 imágenes nuevas y 148 versiones de Navidad, un prompt por imagen y carpetas `assets/icons/chatgpt/normal` y `navidad`.
> - Probado sin Studio: `qa_iconos` pasa (61 iconos de 64 px descodificados con esquinas transparentes; sin EditableImage se usan los sprites). Sin probar en Play: falta ver que el juego tiene activado EditableImage y el coste de 61 imágenes de 64x64 (unos 1 MB) en móvil.

> 19-12 · **Cierre de la versión clásica, probado en Play con ratón y teclado en PC, y en móvil simulado** (hilo de mapa). Copia final `DRILLVERSE/DRILLVERSE-Clasica-Mejorada.rbxl` (sha 1995c99d9a40), igual a `snapshots/Bolera-Studio.rbxl`. Informe: `DRILLVERSE/DRILLVERSE-Clasica-Mejorada-informe.md`. Capturas: `capturas/bolera/52` a `61`.
> - Decisiones de Josemi: VENDER con la mochila vacía también lleva al puesto (`TravelService`, prueba nueva en `tiendas_ui`). Con la mochila llena no se pica: `GameService.onDrill` rechaza el golpe y avisa cada 2,5 s; `DrillController` no anima el golpe y solo pregunta al servidor. `qa_mochila` está reescrita: tuercas y vales ya no caen con la mochila llena.
> - La cámara tras un viaje (botones, rescate) se pone detrás del jugador. Lo detecta un salto de más de 40 studs en `FirstView`. En móvil hace falta un fotograma en Scriptable, porque si no la cámara táctil recupera su giro.
> - Las 236 rocas horneadas están rehechas con `Models.rock` nuevo (rareza): conservan vida, valor y SpawnPos, sin solapes; 11 luces en las legendarias. Se mantienen 60 fps.
> - Probado: la partida completa en PC (llenar la mochila, aviso, VENDER, vender con E, TALADROS, comprar, MINAS, volver, VENDER con la mochila vacía). Además, los viajes en iPhone 7 en vertical y horizontal; la consola queda sin errores; regresiones y tiendas 310/310. Falla solo «Onboarding avisa al tutorial», que ya fallaba antes.
> - Sin probar: móvil real, mando, dos jugadores reales y el sonido a oído. Nota consultada: ninguna nueva (son arreglos de reglas ya decididas).

> 19-12 · **Minerales: la rareza se ve sin leer, SIN Studio y SIN probar en Play** (hilo de minerales). Escalera nueva en `Shared.MineralLooks` (`Looks.RUNG`), aplicada en `Models.rock` y `MineralModels.build`: común 2 minerales; poco común 3; raro 4 y una estrella blanca; épico 5, dos estrellas, chispas y aro morado de neón en el suelo; legendario corona de 3 gemas, tres estrellas, aro dorado en estrella de ocho puntas, luz y columna. Los iconos de la mochila siguen la misma escalera (peana del color de la rareza). El acabado ya no puede quedar por debajo de la rareza: Arcilla, Carbón y Cobre (épico) dejan de verse peor que el anterior. `VeinService.dress` ignora el aro al buscar la superficie. Prueba sin Studio: `py tests/luau/minerales_aspecto.py --antes CARPETA --dibujar CARPETA` construye las 60 rocas y sus iconos con el código real, comprueba que cada rareza se ve más especial que la anterior y el presupuesto, y dibuja antes/ahora (`capturas/minerales-rareza`). Medido: 9,5 piezas por roca de media (antes 10,6), 17 chispas/s en la zona peor (antes 25), luz solo en legendarios. El legendario sube de 19,8 a 27,8 piezas. Notas: *Voxel Chibi Heroes - Class Roster and Rarity Ladder* (aplicado: subir detalle, brillo y un extra por rareza, no solo tamaño; brillo reservado arriba) y *Juice on a Budget - Mobile and Low-End* (aplicado: chispas pocas y pequeñas, sin luces nuevas; descartado el gobernador de efectos, no hace falta con 17/s). **Pendiente del hilo de mapa:** las 236 rocas guardadas en `Workspace.Map` hay que rehacerlas para que salgan con el aspecto nuevo (las que reaparecen ya lo llevan); mirar en Play, móvil real y calidad gráfica baja.

> 19-12 · **Propuesta de minas interiores, renacer y Bloque de la Suerte, SIN APROBAR** (hilo de minas interiores, sin Studio ni código del juego). Documento: `qa-clasica/docs/minas-interiores/PROPUESTA.md`. Planta n = zona n (mismos 60 minerales); renacer como capa corta bajo la Estirpe; Bloque de la Suerte sobre VeinService. Simulado con `partida.py` (base) y una copia temporal de `studio/src` (3 renaceres). Notas: *Rebirth and Prestige System End to End*, *Genre Playbook - Simulators*, *Drop Tables Rarity and Pity Systems*, *Paid Random Items and Odds Disclosure in Practice*, *Instance Streaming*, *Juice on a Budget*, *Data Schema Design and Migrations*. Nada instalado: espera 3 decisiones de josemi.

> 19-12 · **Economía revisada con el código real, SIN Studio** (hilo de economía). Informe: `qa-clasica/docs/ECONOMIA_2026-12-19.md`.
> - Primer bucle: 5 Piedras y una venta pagan el Taladro de mano en 300 cuentas nuevas y con la peor suerte posible (75 monedas para 60), porque Bujía paga 60 al vender. Las «+47» del hilo de mapa son solo la venta: las 60 llegan a la vez.
> - Tablones: metas x2,5 por nivel, premio fijo (antes x1,5 y x1,3), +1 de meta como mínimo por nivel y caja cada 2 niveles. Daban el 65-76 % de las monedas; ahora el 33-36 %, y vender pasa a ser lo que más paga (50-58 %).
> - Encargos de mineral x2/3 (Cobre 3, Jade 5...): la zona 3 abre en 12 min en vez de 15 (perfil medio). El taladro 14 llega a las 7,7 h en vez de 5,5.
> - Fallo arreglado: las maestrías de Chatarrón y Voltio pedían zonas 13 y 14, así que no se abrían (el Coloso no se podía ganar) y `MissionService.talk` daba un error. Ahora `Quests.masteryZone` las abre con la zona 12.
> - Notas de la bóveda: *Economy Inflation Sinks and Faucets Math* (tiempo hasta la compra y crecimiento de precio frente a ingreso; aplicado) y *Pricing Curves and Upgrade Costs* (premio fijo con meta que crece; aplicado). Descartado: bajar los robots a 3,588 minerales por roca (son menos del 1 % de las monedas y bajaría los depósitos).
> - Sin probar en Studio, móvil, mando ni con guardado real. Las mecánicas de zona del simulador son un modelo.

> 19-12 · **Segunda pasada del inicio, probada en Play** (hilo de mapa, `Bolera-Studio.rbxl`). Studio en Stop desde las 01:42.
> - Primera cámara (`client/Controllers/FirstView.lua`, nuevo): solo en la primera aparición de la sesión, detrás del jugador a 20 studs y 19° hacia abajo, mirando a la roca marcada (atributo `Mira` del SpawnLocation). Después la cámara es la normal: no se bloquea ni se repite al reaparecer. Medido: PC 1096x452, roca al 50 % de ancho y 38 % de alto, por encima de la cabeza (47 %); móvil horizontal igual y visible. **Móvil vertical: la roca queda bajo la tarjeta de guía** (la tarjeta ocupa del 22 al 40 % de alto); es del HUD, avisado.
> - Puestos (`server/Services/PuestosDecor.lua`, nuevo, 300 piezas, sin luces ni sombras, sin colisión salvo las vagonetas): tablón y «Písame para vender» en verde (antes madera y naranja), TALADROS en naranja, emblemas de moneda y de taladro, banderines del color del puesto, nieve en el tejado y en el borde del alero, vagoneta con mena junto a cada puesto (busca hueco libre).
> - Camino: bordillo bajo de piedra clara, una baldosa sí y otra no (`StarterQuarryDecor.path`).
> - Descartado: estandartes en las puertas de Pradera y Setas. Sus arcos ya las identifican (hierba con picos / seta) y los estandartes quedaban detrás de los abetos: eran un duplicado.
> - Probado en Play (PC): romper la roca marcada con clic mantenido (6/25), pisar VENDER y cobrar (21 monedas), ver TALADROS, entrar en la Pradera. Consola sin errores. Sin móvil real ni mando.
> - Visto, no es mío: en la Pradera el botón «Golpe Sísmico» se monta sobre el contador de copos 0/15; de lejos, la barra superior del HUD tapa el tablón de los puestos.
> - Regla de Studio: esta vez no apunté «probando desde» antes de Play.
> - Después (pedido por interfaces): la barra superior del HUD tapa el tablón colgado de los puestos mientras te acercas (medido de 40 a 10 studs: el tablón cae entre y=109 e y=154 en 1096x452). Bajar el tablón no basta y tapaba el mostrador, así que cada puesto tiene ahora un caballete bajo VENDER / TALADROS junto a la plataforma, a la altura de la cabeza: se lee por debajo de la barra. Fondo pintado en la etiqueta (sin luz) para que no se oscurezca a contraluz, emblema al lado, patas sin choque (junto al camino de vuelta).
> - Móvil vertical con la tarjeta de guía nueva (sincronizados GuideController, HudLayout y ZoneController): la roca marcada al 38 % de alto, sin ninguna GUI encima. Probado en Play.
> - Capturas: `DRILLVERSE/capturas/bolera/41` a `51`.

> 19-12 · **Zonas 3 a 12 revisadas en Play** (hilo de mapa, `Bolera-Studio.rbxl`, streaming 96/256).
> - Las 12 zonas ya tenían decorado propio de `MapThemes` (playa con faro y palmeras, cueva lila de cristales, mina con raíles, gruta de hielo, volcán con géiseres, pirámide, islas con puentes, chatarrería, cumbre con pararrayos) y, con la nieve por zona, cada una conserva su paleta. No he añadido piezas: el camino Pradera → Playa ya tiene 42 farolas y postes con flechas.
> - Rocas: 237 comprobadas con PathfindingService desde la puerta de cada zona (con la barrera abierta, porque se abre por jugador): todas alcanzables.
> - 6 rocas metidas en el decorado: la esquina del volcán (zona 8), la de la pirámide (zona 9) y 4 en las Islas Flotantes, dentro del tronco de un árbol. Movidas de 3 a 5 studs en el mapa horneado del rbxl (`SpawnPos` incluido, para que reaparezcan bien). En el código, para el próximo horneado: `MapBuilder.placeRocks` recibe los huecos reservados del decorado y no pone rocas dentro, y en `MapThemes.islands` los árboles pasan al borde de cada isla, entre dos rocas. Ojo: el mapa se hornea en edición; volver a hornearlo cambia la colocación aleatoria de todas las zonas.
> - Comprobado tras el cambio: 0 rocas solapadas.
> - Capturas: `DRILLVERSE/capturas/bolera/30` a `40`.

> 19-12 · **Mapa: biomas, rutas a las zonas y carga por cercanía, probado en Play** (hilo de mapa). Copia: `qa-clasica/snapshots/Bolera-Studio.rbxl`, con los 157 scripts del disco sincronizados.
> - La nieve de Navidad (`navidad/Navidad.client.lua`) pintaba de blanco el suelo de las 12 zonas: la playa, las setas y la pradera se veían iguales. Nuevo `Navidad.SNOW_BY_ZONE` en `navidad/Config_Navidad.lua`: cuánta nieve cuaja en cada zona (plaza, valle y montañas como antes; pradera 0,45, setas 0,3, playa, cuevas, desierto y volcán 0; gruta helada 1). Cada bioma recupera su paleta.
> - Nuevo `server/Services/MapSenderos.lua` (desde `StarterQuarry.start`, con pcall): 9 farolas de cubos a lo largo del camino de arena plaza → cruce de zonas, colocadas solo donde no hay nada, y un poste a la salida sur de la plaza con un tablón por zona (PRADERA verde con pico, SETAS morado con seta). El cruce ya tenía poste con nombres: no se duplica. 61 piezas, sin luces ni sombras.
> - La aparición mira a la primera roca marcada (`Senderos.orientSpawn`). El cartel «¡Feliz Navidad!» (`navidad/Decorado.lua`) tapaba la cantera desde la aparición: pasa a (16, 78), detrás a la derecha.
> - Carga por cercanía (pedido del usuario): StreamingEnabled ya estaba activo, pero con radio de 1024 studs cargaba casi todo. Ahora `StreamingMinRadius` 96 y `StreamingTargetRadius` 256 (propiedades de Workspace guardadas en el rbxl; no van en studio/src porque no se pueden cambiar por script). Piezas en el cliente al aparecer: 57.834 → 26.548 (−54 %); el servidor tiene 102.143. Nada se ha vuelto Persistent. Probado: vagoneta Plaza → Superficie (el destino se carga al llegar), minar y vender en Pradera Pedrusca, guía y consola sin errores. SLIM (siluetas lejanas) descartado: necesita place publicado con Team Create.
> - Fallo corregido en `RailsService.finish`: tras la vagoneta el taladro quedaba guardado y el jugador nuevo picaba sin herramienta. Ahora vuelve a la mano al llegar, como en la carretilla. Probado.
> - Regresiones `tests/luau/qa_correr.py`: todo bien salvo qa_tutorial «Onboarding avisa al tutorial», que ya fallaba.
> - Límites: no he redecorado las zonas 3 a 12 (solo su paleta sin nieve) ni revisado una a una sus rocas. Sin móvil real. Visto en Pradera: el panel de misiones se monta bajo la tarjeta de objetivo (es del HUD, avisado). Capturas: `DRILLVERSE/capturas/bolera/21` a `29`.

> 19-12 · **Arte: iconos nuevos y respaldos de hud3** (hilo de arte, sin Studio). Sin tocar HUD, guía, avisos, tiendas ni economía.
> - Notas: «HUD Design» (navegación agrupada, misma forma para lo mismo) y «Colour-Blind Safe Design» (cada color con un segundo canal: el candado abierto se distingue por la forma, no solo por el verde).
> - Auditoría: los 16 iconos de hud3 no tenían sprite y, con Atlas3 sin subir, salía otro dibujo (cerrar = candado, info = estrella, alert = mochila, portal = mapa) o un carácter de texto sin EditableImage. La tienda de taladros pedía `"Coin"` con mayúscula y pintaba una estrella. Minerales, tesoros, regalo al picar, premios y avisos ya tenían arte completo y propio.
> - Generados con IA (Higgsfield, fondo transparente, referencia de estilo = atlas del pack) 5 iconos que faltaban: `talk` (hablar con Bujía), `sound` (sonido), `unlock` (desbloqueado), `zone` (siguiente zona), `tap` (toca aquí). Con `comfort` y `soundOff` del pack forman `assets/icons/generados/Atlas4.png` (ID 0 en `Icons.ATLAS[4]`). Originales, prompts y propuestas de uso en `assets/icons/generados/LEEME.md`.
> - `tools/iconos_generados.py` añade al final de `IconSprites` 23 sprites de 24x24 (hud3 + Atlas4). `Icons`: Atlas4 en SLOTS, alias en español y nombres desconocidos probados en minúsculas.
> - Probado sin Studio: `qa_iconos` pasa (23 iconos con sprite propio, alias). `qa_tutorial` ya fallaba antes de este cambio (Onboarding). Sin probar en Play, móvil ni mando.

> 19-12 · **Cantera de inicio de cubos probada en Play** (hilo de mapa). Copia: `qa-clasica/snapshots/Bolera-Studio.rbxl`, hecha de `Notis-Studio.rbxl` (sin tocar), con los 156 scripts de `qa-clasica/studio/src` sincronizados (también los cambios a medias de tiendas y audio que había en el disco a las 01:40). Sin publicar ni guardar en la nube.
> - Notas: «Teaching Through Level Design» (una señal, un significado; mundo antes que interfaz; el objetivo como único faro) y «Lobby and Hub Design» (la aparición mira a la acción, primer puesto a menos de 15 s, la tienda en el camino de vuelta, sin estorbos). «Map Layout Rules» está bloqueada (VIP). Descartado: carteles con texto largo y flechas extra en la interfaz (ya hay guía de Bujía y tarjeta de objetivo).
> - Nuevo `server/Services/StarterQuarryDecor.lua`, llamado desde `StarterQuarry.start()` con pcall (si falla, la cantera sigue sin decorado). Recinto de 34x38 studs junto a Bujía, abierto hacia la aparición: suelo de losas 4x4, muro de piedra de 3 studs con nieve al oeste, norte y sur, 4 farolas, cartel «⛏ CANTERA» con menas de muestra, vagoneta con raíles y cajas. Aro de 10 cubos dorados con chispas en la primera roca. Camino verde de baldosas dobles hasta el mostrador de VENDER y naranja hasta TALADROS, más uno naranja de vuelta de VENDER a TALADROS. Dos postes con flecha («VENDER», «TALADROS»). Quita 10 matas y hierbas que había dentro del recinto o sobre los caminos.
> - `StarterQuarry.SPOTS` movidos dentro del recinto: antes una roca salía pegada a una farola y una maceta de la plaza. La primera (-34, 2, 40) está a 40 studs de la aparición. Misma tabla de rocas, mismo reaparecer: no cambia la economía ni el guardado.
> - Fallo de ventas corregido en `GameService.sellNotice`: al salir de la alfombra de VENDER justo después de vender salía «Tu mochila está vacía». Ahora calla 4 s tras una venta (`AFTER_SALE_QUIET`). Lo cubre `tests/luau/qa_ventas.luau` (16/16).
> - Probado en Play con ratón y teclado reales, PC 1096x452: aparición → primera roca 2 s, mochila llena 25/25 a los 78 s, venta (+47) a los 18 s de llenarla, compra del Taladro de mano a los 36 s de vender (139 s desde la aparición, 60 monedas descontadas por el servidor), vuelta a la cantera y a picar con potencia 3. iPhone 7 simulado vertical y horizontal: picar con el dedo, vender en la alfombra y sin aviso de mochila vacía al volver a pisarla. El poste de VENDER tapaba la cámara en vertical junto a la primera roca: movido al sur del arranque y comprobado. Consola sin errores.
> - Rendimiento: 333 piezas de decorado (0,3 % de las 101.928 del workspace), 21 con sombra, sin luces, 1 emisor de partículas. Pruebas sin Studio: qa_cantera y qa_ventas pasan; qa_tutorial falla en «Onboarding avisa al tutorial» (TutorialService y Onboarding, que este cambio no toca).
> - Límites: sin móvil real, mando, dos jugadores ni guardado real. Mientras probaba, UiKit.lua del disco no tenía `UiKit.new` (la barra de herramientas fallaba) y usé la versión del último commit; al final ya estaba arreglado en el disco y la copia guardada lleva la del disco. Capturas: `DRILLVERSE/capturas/bolera/01` a `20`.

> 19-12 · **Avisos del HUD probados en Play** (hilo de mapa). Copia: `qa-clasica/snapshots/Notis-Studio.rbxl`, hecha de `HUD-Studio.rbxl`, con los 155 scripts de `qa-clasica/studio/src` sincronizados (también IconSprites, Icons y HudPixels de Codex) y sin pruebas temporales. Studio libre desde las 01:00.
> - Nota: «Notification and Toast Systems» (y «HUD Design»). Aplicado en `Toasts.lua`: un aviso a la vez en el carril de la columna derecha; icono de 38 px por tipo (problema también con ⚠️, «no se pudo», «ha fallado», «falta poner» y «Acércate») (noticeBag mochila llena, noticeWarning problema, noticeBell información, noticeGift premio y compra) sobre su color; texto fijo de 16 px en hasta 6 líneas, sin encoger; prioridad problema > compra/información > premio, y un problema interrumpe un premio; repetidos agrupados solo si el texto es idéntico (x2; «+5» y «+7» son dos avisos y nunca se mezclan compras ni niveles), y un repetido en cola renueva su hora; las compras no caducan ni se pierden con la cola llena; con la bandeja del menú abierta el aviso se oculta y su tiempo se para. `HudLayout`: `setToast`, `columnLimit`, `toastCovers` y `toastWidth`; en compacto (móvil) el aviso ocupa temporalmente el hueco de la tarjeta del objetivo, con su ancho (GuideController la oculta mientras dura y la recupera al terminar), y también el de los eventos, para dejar libres la cabeza del personaje y el centro y nunca baja hasta el botón de saltar (si no cabe, menos líneas). Al girar o moverse el carril se vuelve a medir el aviso activo (una vez por fotograma, sin reentrar) y va alineado a la derecha.
> - Probado con avisos reales del servidor (Notify): PC 1366x768, iPhone 7 vertical y horizontal. 0 solapes, ningún texto cortado en el medidor, texto mínimo 12 px y botones táctiles de 44 px. Repetido tras la revisión: +5/+7 separados, +7 x2, ⚠️ y «Acércate» en rojo interrumpen un premio, y al girar de vertical a horizontal el aviso sigue pegado al borde derecho. En vertical y horizontal (iPhone 7) el aviso largo ocupa 240x130 en el sitio de la tarjeta, sin tocar las herramientas laterales, y al acabar la tarjeta vuelve; en PC la tarjeta se queda. Capturas 12-18 en `DRILLVERSE/capturas/hud-clasica`.
> - Límites: sin móvil real, mando ni dos jugadores. Si en una pantalla muy baja solo caben 2 líneas, el resto del texto se corta al final. El tipo se deduce del texto del aviso (el servidor no manda tipo).

> 19-12 · **HUD adaptable probado en Play** (hilo de mapa). Copia: `qa-clasica/snapshots/HUD-Studio.rbxl`, hecha de `DRILLVERSE-Clasica.rbxl` (sin tocar), con todo `qa-clasica/studio/src` sincronizado (155 de 155 scripts, también Reveal, Drops y Hotbar de Codex) y sin pruebas temporales. Studio libre desde las 00:35.
> - Notas: «HUD Design», «Responsive UI for Phone Tablet Console and PC» y «Safe Areas and Insets». Aplicado: ocultar en vez de encoger (escala del HUD nunca menor que 1), arriba el estado y el centro libre, nada en la zona del joystick ni del botón de saltar, ScreenInsets explícito (CoreUISafeInsets) en DrillverseHUD, DrillverseHudDerecha y Guia, y `PreferredInput` en vez de TouchEnabled.
> - Cambios (HudLayout, HudController, GuideController; la API de HudLayout se conserva y se añaden `profile`, `bandWidth`, `cardWidth`, `menuOpen`, `joystickTop` y `setBand`): en táctil el HUD es compacto y el Menú va arriba a la izquierda; la banda se coloca en el hueco entre Menú y tarjeta y se estrecha hasta 220 px; en vertical la tarjeta baja bajo la banda; la bandeja del Menú en horizontal es una fila arriba con el nivel al lado; los eventos se apartan si llegarían al botón de saltar; la meta se quita si llegaría al joystick; botón Ruta de 44 px con el dedo; al taladrar en compacto la tarjeta queda en título y barra (fila de 14 px) y el bocadillo de Bujía calla; las ventanas grandes usan una escala que las hace caber (0,6-0,7 en móvil en vez de 0,5).
> - Medido con el simulador de dispositivos en 11 pantallas (PC 1920x1080 y 1366x768, iPad horizontal y vertical, iPhone 17 Pro, iPhone 7, Galaxy A06, 568x320 y verticales de 317, 359 y 374 px de ancho): 0 solapes entre piezas del HUD en reposo, minando y con el Menú abierto, ningún texto del HUD cortado, texto mínimo 12 px y botones táctiles de 44 px o más. Minado real con ratón en PC y en el Galaxy A06 simulado; tienda de taladros abierta en el iPad: se apartan tarjeta, eventos, meta y Menú. Consola sin errores. Capturas en `DRILLVERSE/capturas/hud-clasica` (01 antes, 02-10 después). Medidor: `tests/studio/qa_hud_medir.luau`.
> - Límites: no probado en móvil real, mando ni dos jugadores. El simulador no reproduce muescas reales. Resuelto después: en vertical táctil las herramientas (HotbarController de Codex) van bajo el Menú y se ocultan con el menú abierto; probado en Play en iPhone 7 vertical, menú abierto y giro a horizontal y vuelta, 0 solapes (captura 11). La nota del nivel («0 / 100 XP», QuestController) mide 11 px. Las demás ventanas que usan `Ui.scaled` siguen a 0,5 en móvil (fuera de estos tres archivos).

> **18-12 · Versión clásica probada en Play (hilo de mapa) · copia local, sin publicar.** Studio libre desde las 23:58. Copia probada: `qa-clasica/snapshots/Clasica-Studio.rbxl` (de `Clasica-prueba.rbxl`, que no se toca), con todo `qa-clasica/studio/src` sincronizado y sin pruebas temporales. Probado en PC con cuenta nueva: intro y HUD a cero; mantener pulsada la roca desde la aparición (se acerca y la rompe en 2,2 s); seis rocas rotas a la vez vuelven en 3,1 s, una por sitio; venta en el VENDER de la plaza (tres E, un pago); Taladro de mano en TALADROS (127 → 67). Ajustes: GuideController sin aviso central de primera roca y sin conteo en el bocadillo; StarterQuarry no repone una roca con un jugador a menos de 6 studs (se quedaba atrapado dentro). Capturas en `capturas/clasica`. Sin probar: móvil real, mando, dos jugadores.

> **18-12 · Inicio de partida y copia integrada (hilo de mapa y onboarding) · PROBADO EN PLAY en copia local, sin publicar.** Studio libre desde las 23:25. Copia jugable: `qa-pr3/snapshots/integrada/drillverse-integrada-2026-12-18-final.rbxl` (SHA256 FEA351E6…55BC); punto de control previo `…-2310-control1.rbxl`; antes de sincronizar `antes-sync-2026-12-18.rbxl`. El original `DRILLVERSE/drillverse.rbxl` no se ha tocado (SHA256 0255C617…A048). Se sincronizó todo `studio/src` (manifiesto de `tools/studio_sync/servir_src.py`, por localhost) menos el prototipo TutorialService/TutorialController/BujiaDialogue/Spotlight/Config.Tutorial.
> - Hecho: patio de inicio (StarterQuarry: cantera con la primera roca en el eje, VENDER verde, TALLER naranja, aros y postes a la altura de un niño en los 36 puestos), Bujía al lado de la roca, Chispa y cápsulas fuera del eje; guía de Bujía de una orden cada vez con contorno del destino, bocadillo de 4 s tras la intro, solo la etiqueta de la roca objetivo, premio compacto; arreglo del HUD vacío al entrar (`State` "ready").
> - Medido (cuenta nueva, ritmo real del taladro, sin pausas): primera roca 2,1 s, primera venta 12,7 s (un solo pago exacto), taladro de mano 31,5 s. Distribución elegida B (plaza compacta, 103 studs, 0 giros, todo a la vista) frente a A (152 studs) y la actual (299 studs).
> - QA en Studio: prueba_venta_servidor 18/18; qa_venta_tutorial_cliente 5/5 (con «Sell» en vez de «Noop», que no existe); reconexión 18/18 al repetir con contadores por clave (17/18 en la primera ejecución con contador global, sin causa confirmada). En el último caso se conservaron los datos y hubo cero escrituras en total; barrido nuevo de 37 puestos `tests/studio/qa_puestos_venta_servidor.luau`: todos venden una vez y exacto, la segunda pulsación nunca cobra; los 12 avisos son del alcance mínimo de 26 studs (un aro cercano también vende) o de puntos sobre tejados. Sin probar: dos jugadores (necesita Clientes y servidores), móvil real, mando y guardado real.
> - Notas de la bóveda: «Level Design Principles - Flow Sightlines and Landmarks» (línea de visión desde la aparición, hitos con silueta, caminos cortos), «Tutorial Step Design Patterns - Teach by Doing» (una orden, el servidor confirma, no obligar a leer), «Onboarding Accessibility and Cross-Device Prompts» (texto de control según el dispositivo). «Map Layout Rules» está bloqueada (VIP). Descartado: un tutorial nuevo (ya había GuideController) y AlwaysOnTop en el bocadillo (la captura de Studio no lo muestra).

> **Actualización general (17-12, hilo de rendimiento, HUD y economía):** NO instalada en el place todavía. Código en la rama `claude/project-thread-sp2trn`; detalle, pruebas y lo que falta por probar en `docs/BITACORA.md`. Notas de la bóveda: no se abrió ninguna en esta tanda (se trabajó desde el código y la simulación), así que los criterios de HUD y de ritmo están sin contrastar con ella.

> **Studio en uso:** desde 12:21 (hilo de enganche: guarda tres scripts en Edit y prueba en Play, unos 20 min). Después: 1) interfaz. 2) onboarding y fallos. **Interfaz:** el botón y la pastilla estarán en `DrillversePremios.Boton` y `DrillversePremios.Megaveta`.


> **Audio ha terminado (03:15):** Studio libre y en Stop; pasa enganche.


> **Robots ha terminado (03:06):** Studio libre y en Stop; pasa enganche.


> **Demo de hoy (hilo de integración y control de calidad).** **La prueba completa de las 06:30 NO se hizo** (la sesión se cortó a las 04:10): sigue pendiente y necesita turno de Studio. Para entonces, por favor: cambios guardados en el place en modo Edit, Studio en Stop y, en tu sección, qué ha quedado sin probar. Después de esa hora, avisa aquí antes de tocar el place. Los fallos que encuentre irán en «Fallos de la demo», con el hilo dueño. Nuevo en el place: `ServerScriptService.DemoPreparada` (comando de chat `/demo`, solo en Studio y sin guardado: pone Minibot, Tractorón y Robot Dorado en la mina). SIN PROBAR hasta las 06:30; se quita borrando el script. Guion: https://claude.ai/artifact/Kam6bVUVQB6tNs7QRcc1xZ



> **En cola:** Navidad ha terminado: Studio libre, pasa el 2. 2) enganche (premios del día, mina sin conexión y Megaveta; guardo mis scripts en Edit en cuanto pueda). (Minerales ha terminado: Studio libre, pasa enganche.) 4) robots: primero modo Edit (RobotModels, RobotAnimator y retoques en Models.miner, MinerService y Decorado.robotHat), después Play de 10 min.


> **Interfaz (rediseño del HUD, encargo de josemi) · peticiones a otros hilos.** Cuando el usuario deje de jugar, necesito Studio ~20 min (Edit para guardar y Play para capturas antes/después).
> - **Navidad:** el HUD nuevo deja **un solo remate de nieve**, en la banda de recursos (Frame con atributo `RemateNieve = true` en `DrillverseHUD`). Por favor, que `cap()` ponga nieve solo ahí y no en los botones del carril. La pastilla de Copos la meto en la columna derecha (fila de eventos, bajo la tarjeta de objetivo); `place()` puede seguir igual: su posición deja de contar. Su `UIScale` sigue existiendo, fijo en 1.
>   - **Respuesta de Navidad (12:10):** parche escrito en `src/navidad/Navidad.client.lua`, SIN instalar ni probar: el usuario tiene Play abierto. Si existe `RemateNieve`, la nieve va solo ahí; si no, sigue como hasta ahora, así que da igual qué se instale antes. Interfaz: pégalo entero en `StarterPlayerScripts.Navidad` en tu turno de Edit (el resto es idéntico al del place) y comprueba que sale un solo remate y que se va con `Modo = off`.
> - **Picar:** añado una línea en `DrillController` (RenderStepped): `player:SetAttribute("Taladrando", drilling or nil)` solo cuando cambia. El HUD pliega lo secundario mientras taladras. No toca ritmo ni daño.
> - **Enganche:** el botón Premios pasa al carril de accesos de la izquierda y la pastilla de Megaveta a la fila de eventos de la derecha. Su lógica de visibilidad no cambia.

> **Onboarding (tutorial de Bujía) · código escrito en `src/`, SIN instalar ni probar. Espero mi turno detrás de interfaz (unos 10 min de Edit y 25 de Play).**
> - **Interfaz:** el tutorial ilumina y va descubriendo botones del HUD. Para no depender de nombres, pon el atributo `Tutorial` en estos elementos: `bag` (marcador de mochila), `coins` (monedas), `drills`, `shopRobots`, `mine`, `inventory` (accesos Taladros, Robots, Mina y Mochila), `robots` (Mis robots), `quests` (Misiones). En la tienda: `tabBuy` (pestaña Comprar), `buy` (botón del Taladro de mano) y `close`. Si falta alguno, lo busco como hasta ahora y, si no aparece, no se ilumina.
> - **Interfaz:** los subtítulos van abajo en el centro, justo encima de la barra de herramientas, y se apartan con `VentanaCentro`, `OpenPanel` o una caja abierta. He cambiado `GuideController` (contorno, aro en el suelo, textos por mando): si mueves su tarjeta, dime cómo queda y lo junto yo, no pegues la versión antigua.
> - **Cambios míos en scripts compartidos (pequeños, los aplicaré como parches sobre lo que haya en el place):** `DrillShop` (atributo `AbrirEn` en el marco: con valor `Buy`, la tienda se abre en Comprar), `QuestController` (cerrar Misiones con la X suelta `OpenPanel`; nuevo atributo `DialogoNpc`), `MissionService` (dos avisos callados durante el tutorial), `Quests`, `Onboarding`, `Server` y `Client` (una línea). Mando: uso la cruceta derecha.
> - **Todos:** la misión 2 de Bujía pasa de 40 a 15 monedas, para que la primera venta siempre la cumpla y nadie se quede sin dinero para el primer taladro.

## 17-12-2026 · Robots · rediseño de los 87 y animaciones (probado en Play, guardado, sin publicar)

**Para los demás hilos.** `Models.miner(id)`, `Models.minerDisplay`, `MINER_HEIGHT` e `isFlyer` siguen igual por fuera; datos, ids y partidas no cambian. La raíz (`Root`) ahora es invisible. El gorro de Navidad va en la pieza `HatMount` (3 líneas en `Navidad.Decorado.robotHat`) y tapa los adornos llamados `Tocado`.

**Modificado.**
- `Shared.RobotModels` (catálogo, altura y lo que suma cada rareza), con `RobotParts`, `RobotKinds` (7 cuerpos, caras y herramientas) y `RobotExtras` (un adorno por robot) nuevos. Los 5 clásicos también salen de aquí.
- `Shared.Models`: solo la sección de robots. Cada robot se construye una vez y se copia; ya no pasa por `Settle`.
- `StarterPlayerScripts.Robots` (nuevo): suaviza el movimiento y anima (idle, andar, picar, celebrar, mirar el choque, parpadeo). Máximo 18 robots a la vez, 8 si bajan los FPS. Respeta «menos movimiento» y «menos destellos».
- `MinerService`: escribe en el modelo `Estado`, `Golpes`, `Rotas` y `Polvo`; usa el alcance real de la broca; los que pican la misma roca se reparten alrededor. Daño, intervalos y monedas, sin tocar.
- Mapa: los 3 robots de la tienda, cambiados por los nuevos.

**Probado en Play (un jugador, PC).** 10 robots a la vez (958 piezas): 60 FPS, peor fotograma 19 ms. Pican, rompen, celebran y siguen al jugador sin saltos. Gorros al encender y apagar Navidad. Tienda de robots. Los 87, con Dorado y Arcoíris, se construyen sin errores. Consola sin errores nuevos. Las capturas sí salen con 3D.

**Pendiente.** Móvil real, varios jugadores, robots en combate y en el choque, y ver de cerca los Dorado y Arcoíris. Para la prueba se metieron 10 robots a mano; una mina normal tiene 3 huecos al empezar.

**Revertir.** Originales en `ServerStorage.Copia_robots_2026_12_17` (Models, RobotModels, MinerService, Decorado): devolver cada `Source` y borrar `StarterPlayerScripts.Robots`. Ojo: de `Models`, copiar solo la sección de robots.

Capturas: `docs/capturas/robots_*`.

## 17-12-2026 · Interfaz · HUD animado, iconos que siempre se ven y móvil en horizontal (PROBADO EN PLAY)

- **Iconos sin dibujo:** las 16 imágenes de caramelo las subió la cuenta 12207783674 y el juego es de la cuenta 11664993212, así que Roblox las niega en Play («Requester does not have permission»). No se pudo dar el permiso desde aquí (la API responde 401). Solución: `Shared/IconSprites` se regenera desde las mismas imágenes (`iconos/sprites.py`) y `Icons` solo usa la imagen si carga de verdad; si no, pinta el sprite. Probado: todos los iconos salen en PC y móvil. Para verlas en alta, el dueño del juego tiene que subir `iconos/*.png` con su cuenta o darle permiso de uso al juego en el Creator Hub.
- **Animación:** ventanas con atributo `AnimarEntrada` entran con rebote (PanelNav); los iconos de la columna izquierda dan un meneo cada pocos segundos (respetan Reducir movimiento).
- **Móvil en horizontal (pantallas de menos de 500 px de alto):** la columna izquierda pasa a 2×2 arriba, la derecha sube para no quedar bajo el botón de saltar, y la barra de herramientas se aparta con ventanas centradas abiertas.
- **Paleta:** algún guardado había vuelto a dejar la paleta morada en Ui, HudController, UiKit y DrillShop; recuperada otra vez. Por favor, no pegar copias antiguas de esos módulos.
- Capturas: `capturas/hud_pc.png`, `capturas/hud_movil.png`, `capturas/tienda_movil.png`.

## 17-12-2026 · Enganche · premios del día, mina sin conexión y Megaveta (ESCRITO, SIN INSTALAR EN STUDIO Y SIN PROBAR)

Informe: https://claude.ai/artifact/8fE1w5Tufuah4NEU5Wr3LL. El código solo está en esta carpeta; el place no se ha tocado. Cedo el turno de Studio.

**Para instalarlo (en Edit).** Crear cuatro ModuleScript con estos archivos:
- `src/shared/Config/Enganche.lua` -> `ReplicatedStorage.Shared.Config.Enganche`
- `src/server/Services/PremiosService.lua` y `MegavetaService.lua` -> `ServerScriptService.Server.Services`
- `src/client/Controllers/PremiosController.lua` -> `StarterPlayerScripts.Client.Controllers`

Después, en `ServerScriptService.Server`, tras `LegacyService.start(GameService)` (encadena `MissionService.onFeed`): `require(Services.PremiosService).start(GameService)` y `require(Services.MegavetaService).start(GameService)`. En `Client`, antes de `HudController.start`: `require(Controllers:WaitForChild("PremiosController")).start()`.

**Por probar en Play.** Cobrar dos veces el mismo día (debe pagar una); faltar días (`PremiosService.now` adelanta el reloj); cambio de día con misiones a medias; ausencias de 4 min, 1 h y 20 h; Megaveta con uno y dos jugadores, tiempo agotado, Ir y Volver; botón y ventana en móvil. Revisar que la interfaz nueva no choque con el botón Premios (debajo de Misiones).

**Comprobado.** Solo el cálculo del depósito, con las tablas reales: se llena en 4 a 11 horas según el taladro.

## 17-12-2026 · Navidad · evento con interruptor (instalado en el place, sin publicar)

**Interruptor.** Atributo `Modo` de `ServerScriptService.Navidad`: `auto` (16-12 a 6-1), `on` u `off`. Fechas y premios en `Shared.Config.Navidad`. Publicado, manda la clave de Configs `navidad_modo` si existe.

**Nuevos (nada ajeno editado).** `Shared.Config.Navidad`, `ServerScriptService.Navidad` (+ `Decorado`) y `StarterPlayerScripts.Navidad`. Envuelven en marcha `VeinService.rockBroken` y `MapService.onRespawn`, y la música ya es solo de `MusicController` (hilo de audio). Datos en `data.navidad`. Copia en `src/navidad/`.

**Mundo.** Plaza (árbol, muñeco, cartel, guirnaldas), avenida, caminos, las puertas de 11 zonas y las 12 zonas por dentro (4 abetos, regalos y nieve en cada una, también en Islas Flotantes). 3.417 piezas, sin sombra.

**Probado en Play (17-12, 02:50).** Encendido solo; apagado con `Modo = off`: suelo 0 de 8.571 piezas nevadas, sin decorado ni gorros. Entrega de los 4 premios (con metas bajadas solo para la prueba; ya están en 15/50/120/250), poner y quitar gorro, gorro en el robot, ventana de copos en PC y en móvil simulado. 60 FPS en la plaza en el PC. Sin errores de Navidad en la consola.

**Sin probar.** Móvil de verdad (FPS), dos jugadores y guardado real de `data.navidad`. El hilo de robots va a retocar `Decorado.robotHat`.

**Revertir.** `Modo = off`, o borrar los scripts nuevos.

## 17-12-2026 · Audio navideño (probado en Play, guardado en el place, sin publicar)

Con `ReplicatedStorage.NavidadActiva` encendido suenan los villancicos de `Assets.MusicNavidad` (plaza, 12 zonas y jefe); al apagarlo vuelve `Assets.Music`. `MusicController` ya no necesita que `StarterPlayerScripts.Navidad` cambie `Assets.Music.hub`: ese cambio ahora no tiene efecto y se puede dejar. Nuevos también: ambiente de fondo por zona (`Assets.Ambience`, grupo Ambiente dentro de Efectos), cascabeles en venta, nivel, rarezas y racha (`Assets.SoundsNavidad`) y el sonido `flake` al sumar copos. Todo de APM y Pro Sound Effects; 38 músicas, 11 ambientes y 9 cascabeles cargan y están medidos. Revertir: vaciar `MusicNavidad`, `SoundsNavidad` y `Ambience`.

**Probado en Play (un jugador).** Villancico y ambiente en la plaza y las 12 zonas, jefe y vuelta, `Modo` off (vuelve la música normal) y on, paso a la pista siguiente tras unos 6 s de silencio, cascabeles en venta y nivel, copos y silenciar todo. Sin errores de audio.

**Sin probar.** Oído humano, móvil, mando y volumen guardado con DataStore real. Aviso a interfaz: 15 iconos dan «Requester does not have permission for Asset».

## 17-12-2026 · Audio · música por zona y sonido por capas (probado en Play, sin publicar)

**Para los demás hilos.** `SoundController.play(nombre, posición?, tono?, ganancia?)` sigue igual. Nombres disponibles en `Assets.Sounds`: `click`, `error`, `buy`, `sell`, `bag_full`, `reward`, `level_up`, `reveal_1` a `reveal_5`, `streak_big`. No hace falta poner sonido a LevelUp, CrateOpened, RobotGot, GachaResult ni Notify: ya lo hace `StarterPlayerScripts.Audio`. Todo sonido nuevo sin SoundGroup entra solo en Efectos.

**Modificado (en el place, sin publicar).**
- `Controllers.SoundController`: motor por capas con tomas que no se repiten, voces reutilizadas, mezcla Música/Efectos y bajada de música en premios. `hit` sube de tono según se rompe la roca, `stage` y `collect` son los ganchos del hilo de picar y la racha sube por escala pentatónica.
- `Shared.Config.Assets`: ids, mezcla y música de las 12 zonas, la plaza y el jefe.
- `Shared.Config.Combat`: solo la tabla `Sounds` (estaba vacía).
- Nuevos: `Controllers.MusicController`, `Controllers.AudioSettings` (botón de nota en la barra superior), `StarterPlayerScripts.Audio` y `ServerScriptService.AudioAjustes` (guarda `data.audio`).

**Comprobado.** 29 pistas (APM) y 58 efectos (Pro Sound Effects y Roblox) cargan en el cliente de Play. Los volúmenes salen de medir PlaybackLoudness. Copia en `src/`.

**Probado en Play (un jugador, ratón).** Música de la plaza tras la intro; las 12 zonas, el margen del borde, la vuelta a la plaza y el jefe. Picar roca real: golpe, crujido creciente, etapas, rotura, racha y gemas. Rotura de cristal, hielo, lava, metal y cósmico, venta, subida de nivel, mochila llena (no se repite), error y cápsulas, lanzados con los remotos. Panel: bajar música, silenciar y guardar; los datos malos se rechazan. Ningún sonido se queda fuera de la mezcla y no hay errores de audio en la consola.

**Pendiente.** Oírlo con oído humano (la elección sale del título, la ficha y la medición), móvil y mando, y comprobar que el volumen se conserva al volver a entrar con DataStore real.

**Revertir.** Borrar los 4 scripts nuevos y volver a las versiones de `SoundController` y `Assets` del primer commit.

## 16-12-2026 · Fase 3 (primera entrega) · del primer golpe al primer robot

**Dónde se trabaja.** Place de Studio «Drillverse» (placeId 105066796348766, universo 10787554223), abierto desde Proyectos compartidos. El repo tronkstudios/DRILLVERSE (main, 1f668ac) está muy por detrás del place: no tiene GuideController, Gacha, Legacy, Mecha, Rails… y le faltan otros cambios. Esta carpeta (`studio/`) es una instantánea en texto del place (primer commit = place sin tocar) para ver diferencias.

**Observado (ruta real hasta el taladro de mano).**
- Aparición en (0, 2.5, 62). Bujía en (-13, 6, 46). La roca más cercana de la Pradera está a unos 391 studs (unos 25 s andando). Hay un puesto de VENDER junto a la Pradera (-64, 8, -300). La tienda de taladros está en la plaza (-54, 5, -61).
- La cadena de Bujía solo contaba progreso con el estado «active». Las rocas rotas antes de hablar con ella no contaban. Las ventas hechas antes de volver a cobrar el Minibot tampoco contaban para «vender 40». Cada premio obligaba a volver a la plaza: unas 3 idas y vueltas de 391 studs.
- Una mochila de piedra (25 de valor 1) da 25 monedas. Con el contador las ventas se acumulan, así que hacen falta dos ventas y no hay bloqueo duro.
- La compra anticipada del taladro ya se reconocía (misión de estado).

**Modificado (en el place, sin publicar).**
- `ReplicatedStorage.Shared.Config.Quests`: las misiones 1-3 de Bujía llevan `auto = true`. Texto de la 2: «Gana %d monedas vendiendo en un puesto de VENDER», que coincide con la condición real. Nuevo `Quests.GUIDE_NPC = "Bujia"`.
- `ServerScriptService.Server.Services.MissionService`: `autoAdvance` cobra y avanza solo las misiones `auto`. El paso sube antes del premio, así que no hay doble cobro. Se llama desde `feed`, `tryUnlock` y `playerLoaded`. `playerLoaded` empieza la cadena de Bujía si no existía. El aviso «ven a por tu premio» ya no sale en las misiones automáticas.
- `ServerScriptService.Server.Services.Onboarding` (nuevo): hitos `joined`, `first_rock`, `first_robot`, `first_sale`, `first_drill`, `active_5m` y `zone_2`. Usa `AnalyticsService:LogCustomEvent`, una vez por cuenta nueva y versión. Se guarda en `data.onboarding`.
- `GameService`: llama a Onboarding en la primera roca, la primera venta con valor y el taladro 2.

**Probado (Play en Studio, servidor, `docs/prueba_bujia_auto.luau`): 21/21 OK.** La cadena empieza sola. La quinta roca da el Minibot una vez. Las ventas de 25 y 30 se acumulan y el premio se cobra una vez. La compra del taladro avanza al paso 4. La compra anticipada se reconoce. Recargar tras la 5.ª roca o tras comprar no duplica nada. Una veterana con el paso 2 cumplido cobra una vez al entrar. Una veterana en el paso 6 no se toca. En el cliente, la guía muestra «Rompe 5 rocas (0/5)» nada más entrar, sin pasar por «Habla con Bujía». No hay errores nuevos en la consola.

**Pendiente.** Dos jugadores en la misma roca, móvil y mando, y partidas reales con DataStore (en Studio las API están desactivadas). Ver los eventos en el panel de Analytics tras publicar. La distancia de 391 studs hasta la primera roca sigue ahí: es la siguiente fricción, y la bóveda la señala como fallo típico de los simuladores.

**Revertir.** Quitar `auto = true` de las 3 misiones de Bujía y lo que queda se desactiva solo. Para volver al texto original, las instantáneas están en el primer commit de esta carpeta.

## 16-12-2026 · Monetización · revisión y propuesta (PENDIENTE de visto bueno del usuario)

Solo lectura: no se ha cambiado nada en el place, no se ha usado Play y todos los IDs de Robux siguen a cero.

**Observado.**
- `Products.lua` ya define 9 productos (MechaDorado, MineLevel, MineSlot, Tickets3/10/30, Luck15/60, Starter), 5 pases (DoubleCoins, Luck, TripleOpen, AutoOpen, Vip) y la suscripción Club.
- Tickets*, Luck* (producto y pase) y Starter son objetos aleatorios de pago o modificadores de probabilidad según Roblox. Chocan con la sección 7 de DRILLVERSE.md.
- `processReceipt` ignora el resultado de `DataService.save`: si el guardado falla, confirma la compra igualmente y se puede perder.
- El comentario «si devuelve false, Roblox devuelve el dinero» es incorrecto: la referencia de MarketplaceService dice que las compras sin resolver no se reembolsan. Afecta a MineLevel y MineSlot al máximo, al segundo Starter y a jugadores restringidos.
- `DataService` usa SetAsync sin bloqueo de sesión.
- Los pases se guardan en `data` y no se retiran nunca (reembolsos y pruebas gratuitas de pases).
- Vip promete vale diario y etiqueta, pero el código solo da los 2 huecos. Club solo aplica la suerte: faltan el vale diario y la skin.
- El tablón de monedas usa `lifetimeEarned`, que ya incluye el x2 de pago.
- MechaDorado suma `ExtraSlots` sin respetar MAX_EXTRA_SLOTS.
- MineLevel costaría los mismos Robux en el nivel 1 (100 monedas) que en los últimos.
- Con ID 0, los botones enseñan al jugador «Configura el ID…».

**Propuesta.** Ola 1: aspecto de broca (pase 49), hueco de robot (producto 79, máx. 4), pack de inicio de contenido fijo (pase 99). Ola 2: mochila x1,5 (pase 99), Robot Dorado (producto 199, máx. 3), producción x2 15 min (producto 19). Ola 3: monedas x2 (pase 199), VIP (pase 299), impulso de servidor 15 min (producto 49). Retirar de la venta: vales, pociones, pase de suerte, abrir x3, auto-abrir, nivel de mina y Club.

**Siguiente paso si se aprueba.** Primero arreglar recibos, guardado y pases con pruebas; después la ola 1, con IDs a cero.

## 17-12-2026 · Interfaz al estilo de la bóveda (Ink and Candy)

**Modificado (en el place, sin publicar).**
- Paleta de la guía en Ui, HudController, UiKit, DrillShop y FloatingNumbers: carbón #172333, naranja #FF8A1F y azul/cian.
- `Toasts` (nuevo): avisos en cola arriba a la derecha. Hay 3 visibles como máximo y los repetidos se juntan con «x2». Tienen tres tipos (premio, problema e información) y su duración depende de lo que tardas en leerlos. En pantallas estrechas bajan por debajo del marcador. `HudController.toast` ahora los usa.
- `Ui.candy`: esquinas redondas, degradado con labio oscuro y hundimiento al pulsar (crece al seleccionarlo con mando). Se aplica a los botones laterales, al marcador de monedas y mochila, a todos los `Ui.button` y a los botones de la tienda.
- `DrillShop`: esquinas redondas, cabecera naranja incrustada y una sola acción verde (lo que puedes pagar ya). Lo que no puedes pagar dice «Faltan N» en gris y tiembla al pulsarlo, sin movimiento si «reducir movimiento» está activo.
- `QuestController`: el panel de Nivel sube por encima de la columna derecha y ya no tapa «Mis robots».
- `GuideController`: la tarjeta de objetivo se esconde mientras hay una ventana grande abierta (etiqueta `PanelGrande`, o el atributo `OpenPanel`).
- `GachaController`: el banner empieza oculto y ya no deja una barra negra arriba.

**Probado (Play en Studio).** Los avisos se apilan y fusionan, y en una ventana de 812×663 ya no tapan el marcador ni la tarjeta de misión. La tienda abierta no tiene solapes y muestra «Faltan N». La consola no da errores nuevos. En la última pasada, Studio no pintaba el 3D (mundo y escaparates en negro, con todos los ViewportFrame llenos). Parece que la vista de juego no estaba en primer plano: hay que volver a mirarlo.

**Coordinación.** Hay varios hilos en el mismo place. Antes de Play, anota «Studio en uso: probando desde HH:MM» al principio de este archivo y bórralo al terminar. El hilo de audio es el dueño de SoundController, Config/Assets (la parte de sonidos) y MusicController.

## 17-12-2026 · Monetización · recortes, recibos y ola 1 (instalado en el place, IDs a cero, sin publicar)

**Origen.** El usuario pidió quitar lo propuesto. La ola 1 y los arreglos los encargó el coordinador. FALTA el visto bueno expreso del usuario a catálogo y precios antes de poner ningún ID real.

**Quitado.** Vales, pociones, pase de suerte, abrir x3, auto-abrir, nivel de mina por Robux y Club: de `Products`, `Gacha`, `GachaService`, `GachaController`, `Formulas` y `HudController`. Las cápsulas siguen, solo con monedas y vales ganados (x1 y x10). El Robot Dorado y las monedas x2 no se enseñan mientras su ID sea 0.

**Modificado.**
- `DataService`: UpdateAsync con bloqueo de sesión (`data.session`). Un servidor que ya no es dueño no puede pisar la partida. El guardado final espera hasta 25 s al cerrar.
- `MonetizationService`: solo confirma la compra si premio y recibo están guardados juntos; espera a que cargue la partida; entrega siempre lo pagado (los topes se miran al ofrecer). Los pases se comprueban en cada sesión y cada minuto, y se retiran si dejan de ser del jugador.
- Nuevos: `Config/Skins`, `Models.applySkin`, petición `SetSkin`, `Controllers/RobuxShop`. Botón Tienda en el HUD desde el segundo taladro; en el juego publicado no aparece mientras todos los IDs sean 0.
- `Formulas.mineSlots` suma los 2 huecos VIP (ya no van en `questSlots`).

**Probado en Play.** `docs/prueba_monetizacion.luau`, con DataStore de mentira. Primera pasada: 28 de 32. Los 4 fallos eran la misma causa (marca `released` sin limpiar al recargar al mismo jugador); corregida, y repetidos los 8 casos de recibos: 8/8. El archivo completo no se ha vuelto a pasar tras el arreglo. En el cliente: la tienda abre con clic y muestra comprado y máximo; el servidor rechaza un aspecto sin pase; vale diario y tirada x1 funcionan y x3 se rechaza.

**Pendiente.** DataStore real (API desactivada en Studio), compra de prueba con IDs reales, móvil y mando, y ver los aspectos en 3D: las capturas de Studio salían sin 3D. Si hay otro place en el universo que guarde partidas, necesita este mismo `DataService`. La instantánea `src/` NO está actualizada con estos cambios: manda el place.

**Revertir.** Con los IDs a cero no hay venta posible. El código anterior de estos módulos está en `src/`.

## 17-12-2026 · Cómo se siente picar (probado en Play, sin publicar)

**Modificado.**
- `Controllers.RockFeel` (nuevo): comodidad, calidad según FPS (3 niveles), receta de efectos por material (piedra, metal, cristal, hielo, lava, cósmico) y ritmo (rocas seguidas con menos de 3,5 s sin golpear).
- `Controllers.Effects`: emisores, fragmentos y gemas de reservas con tope, sin física del motor. Los efectos de otros se reducen o no salen de lejos.
- `Controllers.DrillAnimator`: freno de broca en cada golpe, retroceso por material, pausa de 50-80 ms en las etapas 2 y 3 y al romper (máximo 140 ms cada 0,6 s), temblor de cámara suave.
- `Controllers.RockWearController` y `Shared.RockWear`: 75 % grietas, 50 % se desprende lo alto, 25 % mineral a la vista; la roca se sacude con cada golpe. La flecha de racha, el punto débil y la capa de hielo ya no se cortan con la roca.
- `Controllers.FloatingNumbers`: un número por roca que suma hasta el total; contador «+N mineral» junto al jugador. Con la mochila llena ya no sale un «+1» falso ni vuelan gemas.
- `Controllers.DrillController`: ganchos de sonido `stage` y `collect`.
- `Controllers.ComfortButton` y `ServerScriptService.ComodidadAjustes` (nuevos): engranaje arriba con menos movimiento, menos destellos y vibración. Se guarda en `data.comfort`.
- `Formulas.BASE_HITS_PER_SECOND`: de 3 a 4. **Cambia la progresión:** +33 % de golpes por segundo al empezar; como las mejoras de velocidad se suman a la base, el aumento relativo baja después. Quien ajuste precios o tiempos debe contar con ello (`sim_ritmo.luau` hay que repetirlo).

**Probado.** 4 golpes/s reales, etapas, rotura, gemas, contador, ritmo x3 y x6, mochila llena, modo reducido (0 temblor, 0 pausas, 0 inclinación) y guardado de opciones dentro de la sesión. 16,7 ms de media en este PC, peor fotograma 36 ms. Los seis materiales se ejecutan sin errores.

**Pendiente.** Ver el 3D en pantalla (las capturas de Studio salen sin 3D; la forma de las etapas se revisó dibujando sus piezas aparte), móvil real, mando y vibración, dos jugadores en la misma roca y guardado con DataStore.

**Revertir.** Versión anterior de cada script en el historial de esta carpeta.

## 17-12-2026 · Premios sorpresa, tesoros y progresión

**Modificado (en el place, sin publicar).**
- `Config/Veins` y `Services/VeinService` (nuevos): vetas misteriosas (cristales cian y «?») en el 8 % de las rocas de zona. Dan monedas, tuercas o un vale según la rareza, las rompa el jugador o su robot. Primera sorpresa como tarde en la roca 8, veta escondida tras 22 rocas sin ninguna, raro o mejor en 8 vetas y legendario en 60.
- `Config/Treasures` (nuevo): factor suerte. Cada roca de zona que rompe el jugador puede dar un tesoro vendible: 1 de cada 25, 100, 400, 1.500 y 10.000. Seguro: raro a las 150 rocas y legendario a las 2.500. Va a la mochila sin ocupar sitio. La mina privada no cuenta. No se vende suerte ni tiradas.
- `RevealController` (nuevo): tarjeta de revelación por rareza, en cola y sin capturar clics. Usa los sonidos `reveal_1` a `reveal_6` si existen en `Assets.Sounds`; si no, «buy» con otro tono. Respeta «reducir movimiento».
- `LuckPanel` (nuevo): panel de Tesoros con probabilidades, valor y seguro. Se abre desde la Mochila (`Inventory`).
- `Upgrades`, `Formulas.upgradeCost`, `GameService` y `DrillShop`: Mochila y Suerte se conservan al cambiar de taladro, con tope de 4 niveles por taladro. Potencia y Velocidad se siguen reiniciando.
- `Minerals` (rareza Mítico) y `MineralModels` (figuras de los tesoros). `GameService`: llamadas a VeinService en `damageRock` y `collect`, y `luck` en el estado.
- Datos nuevos: `data.veins` y `data.luck`, dentro de la partida. Se guardan con el `UpdateAsync` de DataService y se crean solos en partidas antiguas.

**Ritmo simulado** (200 partidas por perfil, tablas reales, sin contar robots ni dudas de un jugador real; medianas). Segunda zona: 2,1 min experimentado y 3,3 principiante. Taladro 3: 2,8 y 3,0. Zona 3: 4,9 y 8,1. El mayor hueco sin nada nuevo en 20 min baja de 1,9 a 1,3 min y de 2,6 a 1,5. La simulación no incluye los tesoros. Es más rápido que los 10-20 min de la guía para la segunda zona; no se ha frenado porque el usuario quiere un juego ágil. `docs/sim_ritmo.luau` es una versión retocada de la que se ejecutó: falta volver a pasarla.

**Probado (Play en Studio).** Cuenta nueva con los remotos reales: 5 rocas, un Minibot, venta, premio de 60, compra del taladro, una caja y paso 4. Salieron una veta escondida y dos tesoros. Compra del taladro 3 con la Mochila en nivel 3 conservada y la Potencia a 0. Contadores, seguros, recarga y partida veterana: 13/13 en prueba aislada (antes de añadir los tesoros). Tesoros: 2 millones de tiradas, ningún tramo peor que lo declarado salvo el Fósil (1/410 frente a 1/400, ruido); el Reloj y la Corona salen algo más por el seguro. La consola no da errores nuevos.

**Pendiente.** Ver las vetas y figuras en 3D (Studio no pintaba el 3D en las capturas), móvil y mando, dos jugadores, y guardar con DataStore real. Tras la prueba solo se cambiaron textos del panel de Tesoros (compila, sin volver a abrirlo). No se ha repetido `prueba_bujia_auto.luau`. `src/` no tiene aún los últimos cambios de estos archivos: manda el place.

**Repaso de las vetas (madrugada, hecho en Edit).** En rocas estrechas algunos cristales quedaban flotando. `VeinService.dress` los pega ahora a la superficie real de cada roca. Comprobado fuera del mapa con los 60 minerales (1.080 cristales): ninguno flota y uno queda tapado. **Sin probar en Play después del cambio.** Para la demo: mirar una roca con «?» en la Pradera y en Cueva de Cristal.

**Revertir.** `Veins.ENABLED = false` quita las vetas. Para quitar los tesoros, vaciar `Treasures.LIST`. Quitar `keep` y `perDrill` de `Upgrades` devuelve el reinicio de antes.

## 17-12-2026 · Monetización · tienda oculta para la demo

`Products.PREVIEW = false` (variable local al principio del módulo): con todos los IDs a cero, el botón Tienda no sale tampoco en Studio. Probado en Play con una cuenta nueva: el botón no existe, los otros cuatro sí, y ningún texto pide Robux. Para revisar la tienda, PREVIEW = true. Sin cobros, sin IDs y sin publicar. Móvil y mando: no probados.

## 17-12-2026 · Minerales con forma y acabado propios (PROBADO EN PLAY, sin publicar)

**Qué hay.** 60 minerales con forma tallada en vez de cubos y 5 acabados según su rareza: pedrusco mate, limpio, pulido, gema o metal brillante, y joya con luz dentro, destellos y columna de luz. El cobre es basto a propósito. La misma forma sale en la roca, en la gema que vuela, en el contador «+5 Oro» y en los iconos 3D de la mochila.

**Modificado.**
- `Shared.GemKit` (nuevo): 26 piezas talladas (UnionOperation). **No borrar.** Si falta una, sale un bloque. Se rehacen con `docs/herramientas/minerales_buildkit.py`.
- `Shared.MineralLooks` (nuevo): qué forma y acabado lleva cada mineral. Para cambiar uno, tocar su línea en `LOOKS`.
- `Shared.Models`: solo `Models.rock` y sus puntos de anclaje. `Shared.MineralModels`, `Shared.RockWear`, `RockWearController`, `Effects`, `FloatingNumbers`, `DrillAnimator` y `DrillController`.
- `Workspace.Map`: las 236 rocas guardadas en el mapa se han rehecho con el aspecto nuevo (mismo mineral, sitio, vida y valor). **Si alguien cambia Models.rock hay que rehacerlas**, porque el mapa va guardado.

**Probado.** 248 de 248 rocas con su mineral, 0 errores, 60 minerales rotos uno tras otro, desgaste por etapas. De 15,9 a 11 piezas por roca (4.628 a 3.562 instancias). 16,7 ms de media en la Cueva de Cristal en este PC, peor fotograma 39 ms.

**Pendiente.** Móvil real (el cristal de las gemas de acabado 4 y 5 es lo más caro; si va justo, poner SmoothPlastic en `dress`).

## Registro de fallos (hilo de fallos, abierto el 17-12-2026)

Fallos que cuenta el usuario al jugar. Si uno cae en la zona de otro hilo, se apunta aquí con su dueño y lo arregla él.

**Abiertos.**
1. **Vagoneta: al bajar, la cámara se queda lejos y alta** (lo cuenta el usuario, 17-12, con captura). Dueño: hilo de fallos. SIN reproducir y sin causa confirmada. Lo que se sabe: en la captura la cámara sigue centrada en el personaje, pero a unos 60 studs (estimado). `RailsController` y `RailsService` no tocan zoom ni inclinación, solo FOV, y lo devuelven. Con la partida abierta, ya pasado el fallo: cámara `Custom`, sigue al Humanoid, FOV 70, zoom 19. Por comprobar: si el zoom cambia durante el viaje (rueda del ratón) o ya venía de antes (al bajar de un mecha, `applyRideCamera` devuelve los límites, pero no el zoom). Arreglo candidato: guardar distancia e inclinación al subir y devolverlas al llegar. Studio se cerró mientras se medía.
2. **Vagoneta: un enemigo fuerte puede matar al pasajero durante el viaje** (encontrado leyendo el código, SIN reproducir). Dueño: hilo de fallos. `RailsService` protege con un ForceField, que solo frena `TakeDamage`; si el golpe quita toda la vida, `CombatService.killPlayer` y `pvpFinish` ponen `Health = 0` directamente. `CombatService` no mira `OnRails`. Arreglo previsto: que `canHit` y `canPvp` descarten a quien lleve `OnRails`.

**Revisado leyendo, sin fallos claros (falta jugarlo).** DataService, GameService, PlotService, CartService, PortalService, ZoneController, CartController.

**Vistos en consola, no son de este hilo.** Las 16 imágenes de `Shared.Icons` siguen dando «Requester does not have permission»; ya está en la sección de Interfaz.

**Arreglados.** Ninguno todavía.

## 17-12-2026 · Puestos de venta en las minas (puestos en el mapa; SIN PROBAR EN PLAY)

**Qué hay.** 32 puestos «VENDER» (toldo verde y moneda) en `Workspace.Map`: dos por zona, uno a cada lado, y uno junto al camino de cada mina privada. En las Islas, fuera, junto al puente.

**Cómo.** `Services/MineStalls` (nuevo) los construye en Edit: `MineStalls.build(workspace.Map)` los rehace y `MineStalls.clear(workspace.Map)` los quita. El mostrador lleva `Shop = "Sell"`, así que `MapService.link` los encuentra y cobran con el mismo `GameService.sell`. No hay código nuevo de venta ni de precios. 27 piezas por puesto.

**Nota consultada.** Genre Playbook - Simulators: andar debe ser menos de un cuarto del ciclo, o poner venta en cada zona. Aplicado. Economy Inflation Sinks and Faucets Math: medir en tiempo hasta la siguiente compra. Aplicado con `sim_ritmo`. Descartado pagar menos en las minas: los puestos que ya había fuera de la plaza pagan completo, y dos precios confunden.

**Ritmo simulado** (120 partidas por perfil; supone que ir a vender baja de 16 a 8 s y de 10 a 5 s). Segunda zona: de 3,1 a 2,7 min el principiante y de 1,9 a 1,8 el experimentado. Zona 7: de 43,6 a 38,5 y de 34,5 a 32,8. Entre un 5 y un 15 % más rápido. Estas cifras ya cuentan con 4 golpes por segundo.

### Iconos entregados por Josemi: primer lote (19-12-2026, hilo de arte, sin Studio)

**Qué hay.** `assets/icons/chatgpt/normal/skillSismo.png`, `navidad/bag.png` y `navidad/coin.png`, copiados tal cual desde la carpeta de Josemi. `tools/iconos_entrantes.py` (nuevo) los valida, quita el magenta si lo traen, los centra a 256 px en `assets/icons/chatgpt/listos/`, monta `AtlasExtra1.png` y `AtlasNavidad1.png` y escribe `Shared/IconExtra.lua` (copia de 64x64) y, para los iconos nuevos, un bloque propio en `IconSprites`.
**Icons.** `Icons.navidad()` lee `ReplicatedStorage.NavidadActiva`. Con Navidad activa, `Icons.new` pinta la versión navideña (atributo `Navidad = true`) si existe; si no, la de siempre. `Icons.ATLAS_EXTRA` y `Icons.ATLAS_NAVIDAD` vacíos hasta que la cuenta dueña suba los atlas. Los iconos ya pintados no cambian en el momento en que empieza o acaba la Navidad. `skillSismo` aún no lo usa ninguna pantalla.
**Aviso.** El Sismo toca el borde superior del PNG: las estelas salen cortadas. Se integra igual; conviene repetirlo con más margen.
**Pruebas.** `py tests/luau/qa_correr.py iconos` pasa (con un doble de EditableImage: la navideña solo con NavidadActiva, una imagen compartida por icono). Suite completa: solo falla `qa_tutorial`, que ya fallaba antes. `--check` de los tres generadores al día. No probado en Play, móvil ni mando.
**Lote 2 (19-12, 03:20).** 23 iconos nuevos más: 15 habilidades (skillCarga… skillVortice, skillLocked, skillReady) y back, next, plus, legacy, mystery, quests, questAvailable, questReady. Ninguno toca el borde; todos con transparencia. `tools/iconos_sincronizar.py` (nuevo) copia solo los PNG de la lista que aún no están; si llega uno distinto con el mismo nombre lo deja en `assets/icons/chatgpt/pendientes/` sin sobrescribir. Una sincronización temporal (cada 2 min, se apaga sola en como mucho 3 h) va copiando e integrando las tandas. Riesgo: con los 431 iconos `IconExtra.lua` pesará unos 2,4 MB; si Studio lo lleva mal, se parte en varios módulos.
**Nitidez a 128 px (19-12, 04:30).** Josemi no quiere iconos borrosos. Los iconos del HUD miden 26-86 puntos y en el móvil cada punto son 2-3 píxeles, así que la copia de 64 px se ampliaba. `IconHD` e `IconExtra` pasan a 128x128, en formato base64(zstd(paleta de 256 colores + índices)) que abre `EncodingService` (Base64Decode + DecompressBuffer Zstd), y ocupan lo mismo que antes a 64 px (unos 7 KB por icono). Reducción con alfa premultiplicado (sin halos), Lanczos desde el PNG de 1024 px y un enfoque suave solo del color. Comparación en `assets/icons/chatgpt/listos/nitidez_64_vs_128.png` y hoja de contacto en `hoja_contacto.png`. Los datos reales los comprueban los `--check` de Python, porque el doble de Luau no sabe zstd. Sigue haciendo falta «Allow Mesh / Image APIs»; sin eso, sprites de 24 px. Lo único nítido a cualquier tamaño son los atlas subidos.
**Revisión visual (19-12, 05:30).** Ahora solo entra en el juego lo que he revisado a ojo. `py tools/iconos_hoja.py --nuevos` saca la hoja de lo no revisado y `py tools/iconos_entrantes.py --marcar-vistos` marca como revisado solo lo que salió en esa hoja (`docs/prompts-imagenes/vistos.json`). Los dudosos van en `revision.json` → `REVISION.md`, con el motivo y qué pedir al regenerarlos, y no entran hasta que llegue otro PNG con el mismo nombre; el sincronizador cambia el dudoso por el nuevo y guarda el viejo en `anteriores/`. Primera pasada: 6 dudosos (floor08, fxTapRipple, next de Navidad, buttonGreen, cardRarity4, toast). El botón rojo y el panel regenerados por Josemi se aceptan. Comprobación automática nueva: velo semitransparente (más del 15 % del PNG con alfa entre 1 y 40, salvo efectos). Los marcos 9-slice (B7) van a `listos/marcos/` a su tamaño, fuera de IconExtra. Arreglo: un icono entregado con nombre de alias antiguo (`rebirth`) gana al alias. La sincronización ahora solo copia y se para cada 30 copiados para revisarlos.

## 19-12-2026 · Renacer, plantas, Caja Fuerte y Bloque de la Suerte (ESCRITO Y PROBADO SIN STUDIO, sin instalar en el place)

En `qa-clasica`: renacer al terminar cada región con Taller del Renacer, Caja Fuerte de los robots con tutorial, Bloque de la Suerte gratis. Medido con `partida.py`: un bloque cada 10-20 min, adelanta la partida un 3-10 %; primer renacer a los 36 min (perfil medio). Pruebas Luau y de interfaz pasan; sin Play, sin móvil real, sin dos jugadores ni guardado real. Detalle: `docs/minas-interiores/IMPLEMENTACION.md`.
Notas de la bóveda: «Rebirth and Prestige System End to End» (comprobar y reiniciar sin ceder el turno, guardar al momento), «Tutorial Step Design Patterns - Teach by Doing» (pasos por hechos, los cierra el servidor), «Drop Tables Rarity and Pity Systems» (tabla como dato, valor esperado probado, sin repetidos). Descartado: premios de tiempo que bajan sin jugar (urgencia falsa).
**Estado a las 08:40 (19-12).** La generación se ha parado: 1 h sin PNG nuevos. En el juego hay 256 iconos nuevos y 90 de Navidad, todos revisados a ojo, y 18 marcos en `listos/marcos/`, que todavía no usa ninguna pantalla. Hay 10 apartados en `REVISION.md`: floor08, fxTapRipple, drill08, achZone4/8/12, next de Navidad, buttonGreen, cardRarity4 y toast. Faltan por generar 44 normales (pin*, pve*, region*, char* secundarios, vault*, waypoint…) y 63 navideños (de los iconos nuevos). Resumen visual en `assets/icons/chatgpt/listos/resumen.png`; hojas detalladas en `hoja_1..9.png` y `hoja_marcos.png`. Peso: `IconExtra.lua` ~2,7 MB y `IconSprites.lua` ha crecido con un sprite de 24 px por icono nuevo. Hay que comprobar en Studio que se abre y replica sin tirones; si no, se parte en módulos. Pendiente de mirar: que `charBujia` se parezca a la Bujía del juego. Sin probar en Play.

**Iconos para todo (19-12, hilo de arte; escrito en archivos, SIN instalar en Studio y SIN probar en Play).**
- Causa de los huecos: los dibujos existían, pero las pantallas no los pedían. Módulo nuevo `Shared/IconosTexto` (texto, tabla de premio, caja o personaje → icono, con segunda opción si el dibujo aún no ha llegado).
- Conectado: avisos (`Toasts`: cada premio con su dibujo; problemas y mochila llena conservan el suyo), revelación de premios, calendario y misiones del día, lista de misiones (cara de quien la da y premio), diálogos (si el personaje 3D está lejos sale su cara dibujada en vez de un hueco; también Bujía), cajas de robot, tabla y premios del Bloque de la Suerte, Renacer y su taller, Caja Fuerte, Brainbots, La Estirpe, cápsulas, estreno de taladro, Navidad y candado de las minas del Bosque.
- Instalar a la vez: `shared/IconosTexto`, `shared/IconExtra`, `shared/Icons`, `shared/IconHD`, `shared/IconSprites` y los controladores BosqueController, BrainbotController, BujiaDialogue, CajaController, GachaController, LegacyController, PremiosController, QuestController, RenacerController, RevealController, Spotlight, SuerteController, Toasts, TutorialController y `navidad/Navidad.client`.
- Faltaban por dibujar 20 (sección C13 de `LISTA_COMPLETA.md`): 7 caras, 3 cajas, eco de la Era y 9 avisos o mutadores. Cola para ChatGPT: `Documents/Codex/2026-12-19/claude-lote/queue_extra.json` (20 nuevos, 3 navideños y 10 por repetir).
- Queda un emoji: el regalo que flota sobre las rocas navideñas (`navidad/Decorado`, lo crea el servidor).
- Pruebas: `qa_iconos` comprueba que 45 premios y avisos tienen dibujo; `hud_avisos`, `tiendas_ui` 368/368, `menu_principal` 47/47. `qa_tutorial` sigue con su fallo de antes. Falta mirar en Play y en móvil que los huecos nuevos no pisan texto.

**Carteles con ilustración y botones sin capa blanca (19-12, hilo de arte; en archivos, SIN instalar en Studio y SIN probar en Play).**
- Botones del HUD: quitada la nieve blanca que `Navidad.client` ponía encima (`NieveHud`). El adorno va solo en el icono. `Icons` cambia al momento los iconos ya pintados cuando cambia `NavidadActiva` (antes solo salían navideños los creados después).
- Carteles: `client/Controllers/CartelController` (arranca en `init.client`) pinta una imagen en cualquier pieza con la etiqueta `CartelDibujado` y los atributos `Dibujo`, `Cara`, `Titulo` y `Pines`. Imágenes en `assets/carteles` → `py tools/carteles.py` → `Shared/CartelesImagen` (sin subir nada; hoy vacío, faltan las imágenes).
- Mapa del bosque: pieza 14.4 x 9.6 con `Dibujo = "mapaBosque"` y `Pines = "pinMine,0.609,0.609;pinMine,0.672,0.291;pinMine,0.256,0.486;pinMine,0.398,0.211;pinCamp,0.5,0.547" (norte arriba, como pidió el hilo de mapa)`. Si se mueven las minas, la guía del dibujo es `docs/prompts-imagenes/guia_mapa_bosque.png` y hay que rehacerla.
- Encargadas 18 ilustraciones (mapa, 4 minas, bosque salvaje, 2 puertas cerradas, cantera, vender, taladros, Brainbots, Caja Fuerte, misiones, cápsulas, mechas, Estirpe y Navidad) en `claude-lote/queue_extra.json`, que suma 51 con los iconos.
- Pruebas: `tests/luau/carteles.py` (nueva), `qa_iconos` (cambio en vivo), `hud_avisos`, `hud_superior`, `tiendas_ui` 368/368, `menu_principal` 47/47.

**Ventana MINAS y barra de temblor (19-12, captura de josemi; en archivos, SIN instalar y SIN probar en Play).** `TravelController`: cada fila lleva el dibujo de su mina (`zone01` a `zone12`, ya entregados y en `IconExtra`) a 50 px, en vez del mismo icono para todas. `CombatController`: la barra «Temblor» se esconde mientras haya una ventana abierta (`VentanaCentro`); antes se pintaba sobre el título. Instalar `TravelController` y `CombatController` con `Icons` e `IconExtra`. Pruebas: `tiendas_ui` 368/368, `hud_superior`.
`CombatController` también esconde «Temblor» con el menú del móvil abierto (`HudLayout.menuOpen`). No se ha movido a la columna derecha: allí compite en alto con los encargos de la zona; decidir al verlo en Play.

**Peso de los iconos, cartel del mapa y más iconos conectados (19-12, 14:40, hilo de arte; en archivos, SIN instalar y SIN probar en Play).**
- `IconExtra` baja de 3 MB a 1,6 MB e `IconSprites` de 375 a unos 215 KB sin tocar la nitidez: `tools/iconos_entrantes.py` solo mete los dibujos que el código pide (nombre entre comillas o prefijo como `"talent" .. tostring(id)`). El resto sigue en `assets/icons/chatgpt` en reserva. Al usar un icono nuevo en el código hay que volver a ejecutar `py tools/iconos_entrantes.py`; `--check` avisa si falta. La solución definitiva es que la cuenta dueña suba los atlas.
- Conectados además: mejoras de la tienda de taladros (`upPower`...), botones táctiles de atacar, esquivar y cubrirse, cápsulas (pestañas, rarezas, vales, cerrar) y modo del Brainbot.
- Mapa: `assets/carteles/mapaBosque.png` ya está en `Shared/CartelesImagen` (245 KB). Es anterior a la playa, la cantera y las setas; la versión con esas zonas es `carteles/mapaRegion.png`, primera de `queue_extra.json`, y la sustituirá con el mismo nombre de `Dibujo`. La imagen ya dibuja las bocas de mina: `Pines = "pinYou,0.5,0.547"` basta («estás aquí»).
- 15:00: el cartel del mapa ya usa la versión con playa, cantera y setas (`assets/carteles/mapaBosque.png`, mismo nombre de `Dibujo`; 245 KB). Entran otros 30 iconos normales (chinchetas, regiones, caja fuerte, Trufa, Pila, Champi, Bellota...) y el taller de Brainbots lleva su dibujo. IconExtra: unos 1,9 MB. Sin instalar ni probar en Play.
- 15:50: entra el resto del lote de ChatGPT (cajas de Navidad, `mutIngravidez` y los 10 dibujos repetidos). Apartados por parecerse a un robot de marca: `mechaReady` y el cartel `mechas`. `tools/carteles.py` solo mete en `CartelesImagen` los carteles cuyo nombre sale entre comillas en el código: al poner un cartel nuevo en el mapa hay que volver a ejecutarlo. `mapaBosque` es anterior a los mapas separados (campamento + una zona por mapa); en `queue_extra2.json` van `mapaMundo`, `zonaPlaya`, `zonaCantera` y los dos de la mecha.
