# Robots grandes por tallas (mundo abierto)

Taller de robots junto a la zona de llegada del mundo abierto. Archivos:

- `src/shared/Config/RobotSizes.lua`: tallas XS, S, M, L, XL y XXL (precio, tiempo de obra, monedas por segundo, velocidad) y el catálogo (un robot por talla). Aquí se equilibra todo.
- `src/shared/BigRobotModels.lua`: modelos hechos con piezas (rover, andador y volador) que se agrandan con `ScaleTo` según la talla.
- `src/world/services/RobotYardService.lua`: monta el taller al arrancar (plataforma de 180 x 480 al este de la llegada, tienda con mostrador, 60 parcelas de obra en 4 columnas con 2 pasillos y campo de vetas alrededor), las obras y el trabajo de los robots.
- `src/client/Controllers/RobotYardController.lua`: menú de la tienda (estilo UiKit, como las demás tiendas) con pestañas COMPRAR y MIS ROBOTS.

## Cómo funciona

1. En el mostrador del TALLER DE ROBOTS eliges talla y compras. Cada jugador tiene una parcela (60 por servidor, una por jugador) y una obra a la vez; máximo 8 robots grandes. El cartel de cada parcela también abre la tienda.
2. La obra va con la hora real (sigue aunque salgas): cimientos con varillas, pila de chapas que se gasta, grúa que gira hacia cada pieza, andamio que sube, piezas que caen de abajo arriba en metal pelado, y al final se pintan y se encienden las luces. Encima, una barra con el porcentaje y el tiempo que falta.
3. Al terminar, el robot sale de la parcela:
   - XS, S, M y L pican las vetas de robot del campo que rodea el taller (las M y L van a las vetas grandes).
   - XL y XXL despegan en vertical hasta `World.Space.FLOOR` (1600), vuelan a uno de los planetas de `World.Space.PLANETS` y lo destrozan con el láser: rompen de verdad sus bloques (etiqueta `PlanetBlock`) con `GameService.damageRock`, uno cada 1,6 s el XL y cada 0,7 s el XXL, empezando por los más cercanos. Si llegan al núcleo, el planeta estalla. Los planetas se rehacen solos (SpaceService). Cada 4 tandas, o si el planeta ya no tiene bloques, cambian de planeta.
4. Cada tanda de trabajo suma monedas (con tus multiplicadores) mientras estés en el mundo abierto.

Datos guardados: `data.bigRobots = { list = { { uid, id } }, build = { id, start, finish } o nil, nextUid }`.
Remotos: `ReplicatedStorage.RobotYard` con `State`, `Open` y `Request` ("Buy", "State").

Para probar rápido en Studio (barra de comandos, servidor, con Play):
`local d = require(game.ServerScriptService.Server.Services.DataService).get(game.Players:GetPlayers()[1]); d.coins += 2e9; if d.bigRobots and d.bigRobots.build then d.bigRobots.build.finish = os.time() + 20 end`
