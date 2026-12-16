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
