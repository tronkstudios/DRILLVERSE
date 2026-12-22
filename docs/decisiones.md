# Decisiones y recortes

Cada fila dice qué se decidió, cuándo, quién y por qué. La fuente está en la [bitácora](BITACORA.md) y en `studio/docs/ESTADO_DRILLVERSE.md`. Si no consta el motivo, se dice.

| Fecha | Decisión | Quién | Motivo |
|---|---|---|---|
| 17-12-2026 | Quitar de la venta los vales de cápsula, las pociones, el pase de suerte, abrir x3, auto-abrir, el nivel de mina por Robux y la suscripción Club | josemi | El juego se sentía soso y con cosas que sobraban, y el azar de pago choca con las normas del proyecto |
| 17-12-2026 | Tienda de Robux oculta y todos los IDs a cero hasta aprobar catálogo y precios | Equipo | No cobrar nada sin decidir antes qué se vende y a qué precio |
| 19-12-2026 | Premios al picar más raros, mochila más cara y taladros 5 a 14 más caros | josemi | Salían premios en 1 de cada 2 rocas, la mochila daba demasiada ventaja y el juego se terminaba en unas horas |
| 19-12-2026 | Combate: primero PvE, sin perder nada al caer. PvP aplazado | josemi | Juego para niños pequeños; el PvP, «más adelante» |
| 19-12-2026 (noche) | **Modo parcelas** en lugar de regiones con minas por plantas: 12 parcelas, la siguiente se abre con potencia, robots que pican solos | josemi | Quiere un juego simple que entienda un niño de 5 años |
| 20-12-2026 | Se empieza en la plaza antigua, junto a las parcelas, sin menú JUGAR y sin portales a otras regiones (solo la puerta del mundo PvE) | josemi | «Esto quiero que sea la plaza» |
| 20-12-2026 | Bujía enseña la pantalla señalando cada botón con un círculo | josemi | Que nadie tenga que investigar qué hace cada botón |
| 20-12-2026 | Renacer apagado en modo parcelas | Equipo | No consta el motivo |
| 20-12-2026 | El tutorial ya no regala un robot: después de picar, toca vender | Equipo | No consta el motivo |
| 20-12-2026 | Vuelven las rocas de antes en lugar de las de trozos sueltos | josemi | Con las de trozos quedaban huecos y costaba apuntar |
| 22-12-2026 | El mundo (archivo `.rbxl`) no se sube a Git | Equipo | El repositorio es público y las exportaciones completas se revisan antes de publicarlas (`AGENTS.md`) |
| 22-12-2026 | `main` se puso al día de una vez, sin PR, con todo el trabajo desde el 19-12 | josemi | Llevar a `main` la versión con la que sigue el equipo. **Excepción**: a partir de aquí todo entra por PR revisada |

## Pendiente de decidir

- **Publicar en Roblox.** La experiencia es de la cuenta TronkStudios. Hay que publicar `Parcelas-Studio.rbxl` desde esa cuenta, o pasar el contenido a la experiencia compartida.
- **Modelo de ingresos.** Qué se vende (sin azar de pago), precios y cuántos jugadores hacen falta para cubrir los costes. Sin decidir.
- **Proteger `main`** en GitHub para que solo entre por PR revisada.

## Primer paso del siguiente sprint

**Propuesta, pendiente de que la apruebe el equipo:** publicar la versión de `main` en la experiencia, probar el guardado real y el móvil, y hacer la primera prueba con un jugador de fuera ([plantilla](entrevistas/plantilla.md)).
