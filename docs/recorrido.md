# Recorrido principal

Es el camino que tiene que funcionar en vivo en la demo. Sigue la guía de Bujía del modo parcelas (`studio/src/shared/Config/Tutorial.lua`, bloque `Parcelas.ON`). Todo se hace con monedas del juego: no hay nada de pago.

| # | El jugador… | Qué tiene que pasar | Quién lo decide | Probado |
|---|---|---|---|---|
| 1 | Entra al juego | Logos y aparición en la plaza (árbol, tiendas, gachapón, Bujía) | Cliente: `IntroController`; mapa: `ParcelasHorno.plaza` | Play en PC, 20-12 y 22-12 |
| 2 | Escucha a Bujía | Un círculo que parpadea señala monedas, mochila, potencia, TALADROS, VENDER, ROBOTS, PARCELAS y plaza | `BujiaGuia`, `Spotlight` | Play en PC, 20-12 (solo llegada y tutorial) |
| 3 | Sigue la flecha amarilla hasta la parcela 1 | Camino de tierra de la plaza a la parcela 1 | `GuideController`, `Parcelas.CAMINO` | **Pendiente** de mirarlo en Play con el camino nuevo |
| 4 | Pica rocas | La roca pierde vida, suena, se rompe y el mineral va a la mochila | Servidor: `GameService` (remoto `Drill`) | Partida guiada por órdenes al servidor, 20-12: 7 rocas en 31 s |
| 5 | Vende | Con la mochila llena, toca VENDER o va a un puesto y cobra monedas | Servidor: `GameService`, `SellLogic` | Partida guiada, 20-12: venta por 166 monedas |
| 6 | Compra un taladro mejor | TALADROS → comprar; sube la potencia | Servidor: `GameService` (remoto `Request`) | Pruebas simuladas (`qa_saldo`) |
| 7 | Compra botas o mochila | TALADROS → Mejorar; corre más o lleva más | Servidor | Partida guiada, 20-12: botas de 30 a 42 en 6 niveles |
| 8 | Compra un robot | ROBOTS → comprar; el robot pica solo y guarda en la Caja Fuerte | Servidor: `MinerService`, `CajaFuerteService` | Pruebas simuladas (robots 10, Caja Fuerte 12) |
| 9 | Abre la parcela 2 | Con potencia suficiente se puede entrar; si no, sale cuánta falta | Servidor: `Config/Fields.requiredPower` | Viajes a parcelas abiertas y cerradas, 20-12 |
| 10 | Sale y vuelve | Conserva monedas, taladro, robots y mochila | Servidor: `DataService` | Simulado (`qa_reconexion`). **Pendiente**: guardado real publicado |

## Tiempos medidos

- Parcela 1: 3,8 s por roca y 0,6 s de paseo entre rocas (partida guiada por órdenes al servidor en Studio, 20-12, `parcelas-studio/INFORME.md`).
- **Pendiente:** cronometrar el recorrido entero con una persona jugando, de la aparición a abrir la parcela 2.

## Fuera del recorrido de la demo

Existen, pero no hacen falta para enseñar el bucle: gachapón con monedas, Bloque de la Suerte, mundo PvE con Brainbots, vagonetas, mechas y evento de Navidad. Renacer y PvP están apagados ([decisiones](decisiones.md)).
