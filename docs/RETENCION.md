# Funciones para que la gente vuelva

Todo se reparte en módulos nuevos; los archivos que ya había solo tienen enganches de una o dos líneas.

| Qué | Servidor | Cliente | Dónde se ajusta |
|---|---|---|---|
| Premio diario con racha | `RetentionService` | `RetentionController` (botón «Diario») | `Config/Retention.lua` → `DAILY` |
| Misiones del día | `RetentionService` | `RetentionController` (botón «Diario») | `Config/Retention.lua` → `QUEST_POOL` |
| Clasificación | `RetentionService` | `RetentionController` (botón «Top») | `Config/Retention.lua` |
| Comercio entre jugadores | `TradeService` | `TradeController` (botón «Comerciar») | `Config/Retention.lua` → `TRADE` |
| Códigos | `RetentionService` | `RetentionController` (botón «Códigos») | `src/server/Codes.lua` |
| Premio por unirse al grupo | `RetentionService` | `RetentionController` (botón «Códigos») | `Config/Retention.lua` → `GROUP_ID` |
| Eventos y jefes (APAGADOS) | `EventService` | aviso arriba en `RetentionController` | `Config/Events.lua` |

Los cuatro botones van en fila arriba a la izquierda, debajo de los de Roblox. El de «Diario» lleva un «!» rojo cuando hay algo que cobrar, y el panel se abre solo al entrar si toca premio.

## Premio diario
- Un premio por día de calendario (hora UTC, en España es la 1:00 en invierno). Si pasa un día entero sin cobrar, la racha vuelve a 1.
- Siete casillas; el día 7 trae una caja de robot de tu región. A partir del día 8 se repite, con +25 % de monedas por cada semana de racha (hasta +100 %).
- Las monedas van en «veces la potencia de tu zona más alta», como las misiones: el premio sirve igual al principio que al final.

## Misiones del día
- Cada jugador tiene tres al día, sacadas de `QUEST_POOL` (romper rocas, rocas de tu zona, mineral raro, brillantes, vender, mecánica de zona, robots en tu mina y enemigos a partir de la zona 2). Las metas suben con la región.
- Cada una se cobra con su botón y, al cobrar las tres, hay un premio extra con caja.
- Cuentan los mismos avisos que las misiones de los personajes (`MissionService.listeners`).

## Clasificación (panel «Top»)
- **Servidor**: los que están ahora, por monedas ganadas esta semana.
- **Semana**: los 10 mejores de todos los servidores esta semana (`TopSemanaMonedas_<semana>`, empieza el lunes 00:00 UTC).
- **Siempre**: lee la misma lista que el tablón de monedas de la plaza (`TopMonedas_v1`).
- Se refresca cada 60 s. En Studio sin API Services solo funciona «Servidor».

## Comercio
- Se cambian robots, monedas y tuercas con alguien del mismo servidor. Los taladros no se cambian: cada uno pide haber tenido el anterior, así que son progreso y no objetos.
- Hay que tener abierta la zona 2. Los míticos no se pueden dar. Máximo 6 tipos de robot por oferta.
- Cualquier cambio en una oferta quita el «Listo» de los dos; con los dos listos hay una cuenta atrás de 3 s. Antes de cambiar se vuelve a comprobar todo, se quita a los dos y después se da, y se guarda al momento. Cada cambio queda en la salida del servidor con `[Trade]`.
- Los robots que recibes van a la mina si caben y si no al almacén. Los niveles son por tipo de robot, así que no viajan.

## Códigos y grupo
- Los códigos están en `src/server/Codes.lua` (el cliente no los puede leer). Sin distinguir mayúsculas, uno por jugador, con fecha de caducidad opcional. Hay tres de ejemplo: `LANZAMIENTO`, `TRONKSTUDIOS` y `TALADRO`.
- **Falta poner el ID del grupo** en `Config/Retention.lua` → `GROUP_ID`. Mientras valga 0, el botón avisa. Premio una vez y +10 % de monedas mientras sigas en el grupo.

## Eventos y jefes: apagados para el lanzamiento
`Config/Events.lua` → `ENABLED = false`. Así no sale nada y el servicio no engancha nada.

- **Eventos** (cada 20 min con 2 jugadores o más): lluvia de meteoritos (rocas raras x8 en todas las zonas), fiebre del oro (x2 monedas), hora brillante (x3 brillo) y chaparrón de tuercas.
- **Jefes** (uno de cada tres): Gusano Gigante, Gólem de Magma, Coloso de Cristal y Devorador Estelar. Salen en la plaza (`BOSS_POSITION`) y se taladran entre todos como una roca. Su vida se calcula con la potencia de los que están. El premio es la mitad para todos y la otra mitad según el daño; el que más daño hace se lleva una caja. Si no cae a tiempo, se escapa.
- Para probarlos en Studio sin encenderlos: `TEST_IN_STUDIO = true` (salen cada 45 s), o desde la barra de comandos con el servidor en marcha:
  `require(game.ServerScriptService.Server.Services.EventService).run("Gusano")`. Esto solo funciona si `ENABLED` o `TEST_IN_STUDIO` están a `true`.

## Enganches en archivos que ya había
- `DataService`: campos nuevos `daily`, `dailyQuests`, `weekly`, `codesUsed` y `groupReward`. Los datos viejos los reciben solos.
- `GameService`: `coinBoosts`, `coinListeners` y `shinyBoost` en `addCoins` y `collect`, y los golpes a jefes en `onDrill`.
- `MissionService`: `listeners` en `feed` y `giveReward` público.
- `RockWearController`: los jefes no se desmoronan como las rocas.
- `Icons`: iconos `gift`, `trophy`, `trade` y `ticket`.

## Sin probar todavía en Play
Nada de esto se ha probado en Studio: el código compila con Luau, pero falta jugarlo. Lo primero: cobrar el diario, una misión del día, un código, el panel Top y un comercio con dos jugadores (Test > Clients and Servers con 2).
