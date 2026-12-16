# Estado DRILLVERSE · registro de sesiones de Claude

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
