# Premios al picar, mochila y ritmo de regiones · 19-12-2026 (sin Studio)

Hecho en `qa-clasica` sobre `studio/src`, sin abrir Studio, sin commits y sin tocar saldos ni el formato de las partidas. Todo lo que hay aquí son números de configuración: se deshace con `docs/economia_premios_ritmo_2026-12-19.diff` (`git apply -R`).

Pedido de josemi: «las recompensas que te dan por picar salen muchísimas y dan bastantes ventajas», «la mejora de mochila, que no esté tan chetada» y «que no sea tan fácil pasar de una región a otra; alguien que juegue 2 horas no se puede pasar el juego».

## 1. Qué salía al picar (medido con el código real)

`py tools/economia/partida.py` ahora cuenta los avisos de premio que el servidor manda al jugador. 20 partidas de 8 h por perfil, jugador medio:

| Al picar | Antes | Ahora |
|---|---|---|
| Regalo de la franja de tres tarjetas | 1 de cada 3 rocas (cada 17 s) | 1 de cada 11 (cada 68 s) |
| Veta misteriosa | 1 de cada 16 rocas | 1 de cada 30 |
| Tesoro | 1 de cada 30 rocas | 1 de cada 66 |
| Roca de Navidad (no está en el simulador: cálculo) | 1 de cada 12 (1 de cada 6 en la cantera) | 1 de cada 30 (1 de cada 12) |
| Bloque de la Suerte | 4,2 por hora | 2,7 por hora |
| «Lluvia de minerales» encendida | el 30 % del tiempo (42 % el jugador rápido) | el 17 % (23 %) |
| Tarjeta grande de premio, con Navidad | 1 de cada 5 rocas | 1 de cada 10 |
| Monedas que dan vetas + tesoros | 15 % de todas | 7 % |

Con la Navidad encendida, casi una de cada dos rocas hacía fiesta (regalo o tarjeta grande). Ahora, una de cada cinco.

### Cambios

| Archivo | Antes | Ahora |
|---|---|---|
| `Config/Drops` + `DropsController` | El regalo se abría con cualquier «Doble» (x2) | `Drops.GIFT_TIER = 3`: solo desde «Veta rica» (x4), brillante, tuercas o vale. La tabla de tiradas no cambia: 3,59 minerales por roca, igual que antes |
| `Config/Veins` | `CHANCE` 0,05 y veta escondida a las 30 rocas | 0,025 y 60. Los premios de cada veta no cambian. La primera sorpresa de una cuenta nueva sigue llegando en la roca 8 |
| `Config/Treasures` | 1 de cada 40 / 200 / 1.000 / 5.000 / 25.000, valores 15 / 80 / 400 / 1.500 / 5.000, seguros a 300 y 8.000 rocas | 1 de cada 100 / 500 / 2.500 / 10.000 / 25.000, valores 20 / 100 / 400 / 1.500 / 5.000, seguros a 600 y 12.000 |
| `Config/LuckyBlock` | 1 de cada 200 rocas (123 en la planta 12), seguro a 500, premios de tiempo acumulables hasta 60 min | 1 de cada 300 (190 en la planta 12), seguro a 750, se rellenan hasta 20 min. Los premios son los mismos (+50 % de minerales 20 min, como pidió josemi) |
| `LuckyService` | — | Un premio de tiempo nunca baja lo que ya quedaba (partidas con más de 20 min guardados) |
| `navidad/Config_Navidad` | Roca de Navidad 1 de cada 12 (cantera 1 de cada 6), 3 copos (1) | 1 de cada 30 (1 de cada 12), 7 copos (2). La misión de copos va al mismo ritmo: unos 35 copos cada 100 rocas |

Solo con esto el ritmo casi no cambia (jugador medio: región 2 a los 36 → 37 min, 12 zonas a las 4,0 → 4,1 h).

## 2. Mochila

La mejora ya existía (TALADROS → MEJORAR → Mochila), pero casi regalada: el primer nivel costaba 1 moneda y con el Taladro de mano y unas 20 monedas se pasaba de 25 a 105 huecos. Por eso no se notaba como una compra.

| `Config/Upgrades.Backpack` | Antes | Ahora |
|---|---|---|
| Coste de cada nivel | 0,8 % del taladro que llevas, +20 % por nivel | 10 % del taladro, +5 % por nivel |
| Primer nivel | 1 moneda | 15 monedas (lo que sobra, como poco, tras la primera venta y el taladro) |
| Niveles por taladro | 4 | 2 |
| Huecos en la primera zona | hasta 105 | hasta 65 |
| Máximo | 225 huecos con el taladro 5 | 225 con el taladro 10 |

Cada nivel sigue dando +10 huecos y quien ya tenga niveles comprados conserva su mochila. Cada nivel cuesta desde unos 5 segundos de juego en la zona 1 hasta unos 10 minutos en las últimas (estimación con los ingresos medidos). **Falta que se vea**: es de interfaz y de tutorial (que Bujía mande a comprar el primer nivel con las 15 monedas que sobran).

## 3. Regiones más largas

Con los precios de antes el jugador medio veía las 12 zonas en 4 h y el rápido en 2,6 h: la mitad de lo que decían los objetivos de `Config/Drills`. Los taladros 2 a 4 no cambian (el principio sigue igual). Suben los de las regiones 2 y 3, y más los que abren región (5 y 9):

| Taladro | 5 | 6 | 7 | 8 | 9 | 10 | 11 | 12 | 13 | 14 |
|---|---|---|---|---|---|---|---|---|---|---|
| Antes | 48 mil | 180 mil | 720 mil | 2,4 M | 8 M | 26 M | 80 M | 240 M | 750 M | 1.800 M |
| Ahora | 100 mil | 350 mil | 1,4 M | 4,5 M | 24 M | 80 M | 230 M | 950 M | 1.700 M | 2.600 M |

Medianas de 12 partidas de 16 h (con los cambios de 1 y 2 incluidos), antes → ahora:

| | niño (compra a lo loco) | medio | rápido |
|---|---|---|---|
| Zona 2 | 7 → 8 min | 4,9 → 5,2 min | 3,1 → 3,3 min |
| Zona 4 | 34 → 38 min | 24 → 27 min | 16 → 19 min |
| Región 2 (zona 5) | 74 → 95 min | 36 → 47 min | 25 → 33 min |
| Zona 7 | 3,7 → 7,0 h | 75 min → 2,0 h | 52 → 78 min |
| Región 3 (zona 9) | 7,4 → 14,9 h | 2,2 → 4,1 h | 84 min → 2,6 h |
| Zona 12 | no llega | 4,0 → 7,9 h | 2,6 → 4,9 h |
| Último taladro | no llega | 7,2 → 13,7 h | 4,6 → 8,1 h |
| A las 2 horas va por | zona 5 → zona 5 | zona 8 → zona 7 | zona 10 → zona 8 |

De un taladro al siguiente (medio, minutos): 8, 12, 26, 33, 42, 51, 73, 66, 78, 83, 67 y 282. Siempre igual o más largo.

Renacer (`--renacer`, medio): 1.º a los 39 → 42 min, 2.º a las 2,2 → 3,0 h, 3.º a las 4,9 → 8,2 h, 4.º a las 7,0 → 12,1 h.

## 4. Partidas guardadas

No cambia ningún saldo ni ningún campo. Los tesoros que ya están en una mochila conservan su valor, los niveles de mochila comprados se quedan, los premios de tiempo que queden no bajan y los contadores de los seguros siguen (solo tardan más en llegar).

## 5. Pruebas

- `py tests/luau/qa_correr.py`: Economía 7 (una nueva: «presupuesto de premios al picar», que falla si alguien vuelve a subirlos), Bloque de la Suerte 14 (adaptadas a 300, 750 y 20 min, y la de «lo que ya quedaba no baja»), Ventas 16, Saldo 7, Mochila 9, Reconexión 14, Renacer 9, Caja 12, Dos jugadores 7, PvE, Brainbots y combate bien. Fallan `qa_tutorial` y `qa_iconos`, igual que antes de tocar nada.
- `luau tests/luau/test_drops.luau`: OK.
- Ejecutado en la nube con una copia de `studio/src` y Luau suelto. **No probado en Studio, en Play, en móvil ni con guardado real.** Las pruebas de interfaz en Python (`hud_inferior`, `tiendas_ui`) no se han pasado: `DropsController` solo cambia una constante.

## 6. Sugerencias sin aplicar (para que decida josemi)

1. **Puerta de región con renacer.** Ahora la región siguiente se abre solo con el taladro y los encargos. Si se quiere que cambiar de región sea un hito, pedir 1 renacer para entrar en la región 2 y 2 para la región 3. Hace falta tocar puertas e interfaz.
2. **Robots.** Dan el 0-2 % de las monedas. Con la Caja Fuerte como pieza central deberían pesar un 10-15 % para quien invierte en ellos: habría que multiplicar por 4 o 5 lo que pican.
3. **Renacer +50 % sumado.** Desde la cuarta vida cada una es más corta. Opción: +50 %, +40 %, +30 %… con un mínimo de +20 %.
4. **Tablones.** Pagan un 6 % del taladro siguiente, así que al subir precios pasan del 36 % al 50 % de las monedas del jugador medio. Probado bajarlos al 4 %: las 12 zonas se van a 10,9 h. Si se quiere que vender mande más, 5 % y volver a medir.
5. **Niño de 5 años.** El perfil que compra mejoras a lo loco tarda 4,2 h en llegar a la zona 6 y 15 h a la región 3. Si es demasiado, bajar el coste de Potencia y Velocidad o que Bujía enseñe a ahorrar para el taladro.
6. **Racha de la Pradera** (roca marcada, hasta x4 de valor): no se ha tocado; el simulador no la modela.

## Notas de la bóveda

- *Reward Moments and Celebrations*: la intensidad es un presupuesto; reservar la celebración para lo raro y medir cuánto tiempo hay un premio en pantalla. Aplicado: el regalo solo desde «Veta rica» y recuento de avisos por partida (antes 3-5 % del tiempo con tarjeta grande, ahora 2-3 %).
- *Rarity Ladders and Drop Pacing Math*: fijar la espera mediana de cada peldaño y el seguro, no la media. Aplicado a los tesoros (escalera x5 de 100 a 10.000, seguros a 600 y 12.000 rocas).
- *Pricing Curves and Upgrade Costs*: coste medido en tiempo hasta la compra. Aplicado a la mochila y a los precios de los taladros.
