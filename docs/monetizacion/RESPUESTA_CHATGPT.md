## 1. Qué quitaría o cambiaría

| Producto | Problema | Decisión |
|---|---|---|
| Monedas ×2 permanente | Compra puestos si clasificas por monedas. El nombre puede inducir a error si solo duplica ventas. | **Eliminarlo** y retirar también el impulso de servidor para evitar presión entre amigos. |
| Pack de inicio | Un épico fijo obtenido gratis solo por azar puede tardar indefinidamente en salir. | Dar el mismo robot al llegar a la zona 2 (≈5 min). Vender solo el acabado dorado. |
| Huecos y Caja Fuerte grande | Los 4 huecos cuestan 316 R$. Si son exclusivos, elevan el máximo de producción. La caja duplica el tope del 25 % al 50 %. | Desbloquear los huecos gratis en zonas 2, 4, 6 y 8. Dar el 50 % al primer renacer. Con robots por debajo del 1 % de los ingresos, aplazar ambas ventas. |
| Mochila y vendedor | Vender desde cualquier sitio resta valor a la mochila. | Ofrecer solo el vendedor, también desbloqueable gratis. |

**Regla 4.** Ningún producto la rompe por sí solo. «Monedas ×2» sí sería engañoso si solo afecta al 53 % que viene de ventas. Con el resto constante, 100 monedas pasarían a **153**, no a 200. Mostrar precio real, alcance, duración y límite antes de confirmar. [Roblox · Monetización](https://create.roblox.com/docs/es-es/production/monetization). genui{"citation":{"ref":"turn396935372search6"}}

**Cápsulas.** Para evitar cualquier vía de pago indirecta, usar fichas gratuitas de retos con equipo fijo. Ninguna compra debe acelerar su obtención. [Roblox · Artículos aleatorios de pago](https://create.roblox.com/docs/es-es/production/monetization/paid-random-items). genui{"citation":{"ref":"turn396935372search5"}}

## 2. Clasificación

**No es compatible.** Dejar las monedas como estadística privada. Para la tabla semanal, contar la mejor partida de 3 minutos en una mina idéntica para todos, con taladro y mochila fijos, sin robots, renacimientos ni ventajas de tienda. Puntuar rocas extraídas a mano.

## 3. Tres compras únicas para probar

Precios y orden **estimados**. Medir Robux por cada 1.000 visitantes únicos de la tienda antes de decidir cuál rinde más.

| Prioridad | Producto | R$ | Qué recibe |
|---|---|---:|---|
| 1 | Broca Neón | 49 | Color animado y chispas visibles al picar con cualquier taladro. |
| 2 | Pack Dorado | 79 | Aspecto a juego para taladro, mochila y robot. Mostrar que el robot se consigue jugando. |
| 3 | Vendedor de bolsillo | 99 | Acceso inmediato y permanente. Gratis en zona 4 (≈23 min). Ocultar la compra al desbloquearlo. |

## 4. Pase de temporada

**20 niveles · 4 semanas · 149 R$** por temporada. Un nivel cada 12 minutos de juego activo, 4 horas en total. Sin rachas diarias. Permitir terminar temporadas anteriores y entregar los premios ya ganados al comprar.

| Fila | Reparto exacto |
|---|---|
| Gratis | 12 lotes fijos de materiales, 4 turbos de 15 min y 4 colores de broca. |
| De pago | 8 acabados de broca, 4 estelas, 4 diseños de robot y 4 efectos de renacer. Desbloquea los primeros 3 niveles del pase al instante y ahorra hasta 36 min. |

## 5. Qué aspectos probaría

No encontré cifras públicas fiables para afirmar qué «casi nunca» se vende en simuladores. Mi hipótesis para DRILLVERSE es que importa cuánto se ve el efecto mientras juegas.

| Potencial | Ejemplos |
|---|---|
| Alto | Brocas animadas, efectos de impacto y estelas cortas visibles en móvil. |
| Medio | Robots personalizados y animaciones de renacer. Mejor en packs porque se ven con menor frecuencia. |
| Bajo por separado | Etiquetas pequeñas, marcos de menú y cambios de color apenas perceptibles. |

## 6. Límites para aceleradores

**Lanzaría el Turbo solo como premio gratuito.** Si se vende a 19 R$, aplicaría estos límites de diseño.

| Control | Límite |
|---|---|
| Gasto por cuenta | 1 compra cada 24 h y 3 en 7 días móviles. Máximo de 57 R$ en ese periodo. |
| Acumulación | Bloquear la compra si queda un turbo activo o guardado. Sin encadenado automático. |
| Duración | 15 min de juego activo. Pausa al salir o quedar inactivo. Mostrar tiempo restante y gasto de los últimos 7 días. |
| Protección técnica | Validar límites en servidor antes de abrir la compra, desactivar ventas externas y acreditar cada recibo una sola vez con `ProcessReceipt`. [Roblox · Productos de desarrollador](https://create.roblox.com/docs/production/monetization/developer-products). genui{"citation":{"ref":"turn396935372search0"}} |

## 7. Qué añadiría

| Producto permanente | R$ estimados | Efecto exclusivamente visual |
|---|---:|---|
| Renacer Supernova | 39 | Explosión de cristales de 2 s, con vista previa y opción de desactivarla. |
| Caja Fuerte Geoda | 29 | Cristales que crecen al 25 %, 50 %, 75 % y 100 % del llenado. Indicador numérico gratis para todos. |
| Broca de las 3 regiones | 69 | Un diseño que cambia con cada región descubierta. Mostrar las 3 variantes antes de comprar. |