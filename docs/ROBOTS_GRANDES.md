# Taller de mechas (mundo abierto)

Plataforma de 250 x 320 al este de la zona de llegada del mundo abierto (x 75 a 325, z 770 a 1090) con la tienda de mechas (nave con mostrador) y 60 parcelas de 26 x 26, una por jugador, enfrente de la tienda.

- `src/shared/Config/RobotSizes.lua`: sitio y medidas del taller (`YARD`, `PARCEL_ROWS`). `WorldLayout.inYard` lo lee para no poner plantas, rocas ni enemigos ahí.
- `src/world/services/RobotYardService.lua`: monta el taller al arrancar, enseña la obra en la parcela y hace de peana del mecha equipado.
- `src/client/Controllers/RobotYardController.lua`: el mostrador y los carteles de las parcelas abren `MechaController.openShop()`.

Las tallas (XS a XXL), precios, tiempos de obra, equipar y el vuelo (solo XL y XXL) son del sistema de mechas (`Shared.Mecha.MechaConfig`, `MechaService`).

## Flujo

1. Compras un mecha en la tienda (`MechaService.purchase`): se cobra y se guarda `data.mechaBuild = { id, start, finish }`. Una obra a la vez.
2. En tu parcela se ve la obra (va con la hora real): cimientos con varillas, pila de chapas que se gasta, grúa que gira hacia cada pieza, andamio que sube y las piezas de una maqueta a escala del mecha (como mucho 22 de alto: los grandes son del tamaño de un planeta) cayendo de abajo arriba en metal pelado; al final se pintan. Encima, barra con el porcentaje y el tiempo que falta.
3. Al acabar, `MechaService.finishBuild` entrega el mecha (también si no estás en el mundo abierto). Lo equipas en el menú de la tienda: solo uno equipado a la vez.
4. Sin obra, la parcela es tu peana: `MechaService.setDock(player, cframe)` pone ahí el aviso para subirte al mecha equipado y la animación, sin estatua (los mechas grandes no cabrían). No farmean solos: se farmea conduciéndolos.
