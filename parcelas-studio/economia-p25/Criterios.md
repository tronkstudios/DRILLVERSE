# Qué compra compensa en cada etapa

En Pradera la elección más clara es el **Minibot por 44**. La primera geoda con monedas entra en juego después de entender cómo trabajan los ayudantes. El taladro eléctrico abre la puerta a Setas al completar la mina.

## El dilema de las 420 monedas

- Si el objetivo es llegar a la playa, gastar 420 en una geoda antes del eléctrico consume casi el 47 % del precio de ese taladro. Un vale permite abrir una sin tocar ese ahorro.
- Si el objetivo es dejar mineros trabajando, la primera geoda pagada con monedas da una plaza activa permanente aunque el robot que salga sea más lento que el Minibot. El vale por sí solo no da esa plaza.
- Si el objetivo es probar combate, se puede entrar en la sala de práctica y ensayar las habilidades gratis. El primer meca normal se puede comprar en el hangar. La geoda ofrece variantes de colección sin conceder los ocho niveles.

Una geoda siempre da un robot minero o un meca de combate. Sus dos botones separan el gasto en monedas de los vales obtenidos jugando. La tarifa usa la zona más avanzada que ya has abierto. Volver a Pradera o gastar monedas antes de abrirla no la abarata.

## ¿Cuánto hay que picar para una geoda?

En cada una de las doce etapas hice 48 recorridos por perfil, 1.728 en total. El reloj comienza con saldo cero y el taladro de esa etapa. Se toma la mediana del tiempo transcurrido hasta la primera venta que permite pagar la geoda. La mochila usada para la estimación es de 25 en la primera zona y de 65 en las demás. El escenario base excluye premios diarios, eventos, ayudas de pago, encargos y bloques de suerte. La última columna añade el rendimiento esperado del equipo hasta el momento de la venta.

| Zona | Monedas | Nuevo | Medio | Ágil | Medio con equipo |
|---|---:|---:|---:|---:|---:|
| Pradera Pedrusca | 420 | 7,22 min | 4,94 min | 3,29 min | 4,69 min |
| Bosque de Setas | 4.000 | 9,75 min | 7,27 min | 5,52 min | 7,02 min |
| Playa de Coral | 11.500 | 10,01 min | 7,57 min | 5,77 min | 7,18 min |
| Cantera Vieja | 32.000 | 9,94 min | 7,52 min | 5,77 min | 7,27 min |
| Cueva de Cristal | 90.000 | 9,84 min | 7,40 min | 5,63 min | 7,29 min |
| Mina Abandonada | 255.000 | 9,85 min | 7,34 min | 5,54 min | 7,24 min |
| Gruta Helada | 700.000 | 9,81 min | 7,35 min | 5,57 min | 7,22 min |
| Volcán Burbujeante | 1.800.000 | 9,62 min | 7,13 min | 5,35 min | 6,93 min |
| Desierto de Ruinas | 5.000.000 | 9,63 min | 7,18 min | 5,38 min | 7,00 min |
| Islas Flotantes | 14.000.000 | 9,47 min | 7,04 min | 5,27 min | 6,88 min |
| Chatarrería de Robots | 40.000.000 | 9,96 min | 7,44 min | 5,59 min | 7,09 min |
| Cumbre de la Tormenta | 110.000.000 | 11,91 min | 8,64 min | 6,29 min | 7,07 min |


Los tiempos de compra se miden por zona. Para ver cuándo llega el jugador a cada una desde el principio usa [las medianas acumuladas](medianas.md). Esa segunda prueba simula ocho comienzos de perfil medio y dieciocho rutas completas, seis por perfil. Incluye la mejora de equipo y las ventas de los robots. Supone cinco segundos de viaje al puesto de venta y no ejecuta la física de Studio. Excluye gastos en geodas y habilidades, premios diarios, ausencias, escoltas picando, envíos voluntarios a la privada y multijugador. Las compras opcionales pueden retrasar la siguiente puerta.

## Qué significa el 1 % de meca

En una colección con variantes por conseguir, la posibilidad normal es del 1 % por intento que admite meca. El intento 50 lo garantiza si no apareció antes. El contador de intentos se detiene durante una apertura reservada a un robot épico o legendario. Desbloquear otra colección no borra el contador de meca. En una colección agotada todas las aperturas dan mineros.

Con contadores a cero, colección sin completar, suerte base y sin otros sorteos intermedios, la probabilidad acumulada de conseguir ya el primer meca es del **9,56 % en diez intentos**, del **22,22 % en veinticinco** y del **38,89 % en cuarenta y nueve**. El 61,11 % restante depende de la garantía. Son cálculos de la regla publicada en la propia interfaz. No indican cuántas personas reales lo conseguirán.

Hay un caso en el que hacen falta 51 aperturas para el primer meca. Si las primeras 49 geodas dan mineros de rareza inferior a épico, la apertura 50 se reserva al robot épico o mejor y la 51 concede el meca. Con suerte base y los supuestos anteriores la probabilidad de esa secuencia es (0,99 × 0,94) elevado a 49, aproximadamente **2,95 %**. La tienda descuenta un intento solo cuando puede salir un meca.

## Qué medir al probar con jugadores

Conviene observar la proporción que abandona antes de la primera venta, el primer pago autónomo, la llegada a Setas y el cambio a Coral. Compararía por separado a quienes compraron una geoda antes del eléctrico y a quienes guardaron las monedas. La prueba con el avatar ya muestra que completar seis capas puede dejar al jugador por debajo del precio de la siguiente broca. El sexto piso se repone para que siga jugando.

Los CSV adjuntos conservan los cobros, los tiempos y la distribución de los recorridos. La ventana estimada de ausencia se calcula con límites del juego. Las cantidades pasivas por minuto se refieren a robots que están trabajando durante la partida.
