# Estado DRILLVERSE · registro de sesiones de Claude


> **En cola:** 1) premios y progresión (te toca ya: Studio libre). 2) Navidad.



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
