# Guion de la demo (5 minutos)

Borrador. **Pendiente:** repartir quién habla en cada parte y ensayarlo con cronómetro.

## Antes de empezar

- La versión de `main` publicada en la experiencia DRILLVERSE. **Pendiente**: hoy aún no lo está.
- Una cuenta de prueba **nueva**, para que salga la guía de Bujía desde el principio.
- Plan B abierto en otro portátil: Studio con `Parcelas-Studio.rbxl` y Play listo (ver abajo).

## Guion

| Minuto | Quién | Qué se dice o se hace |
|---|---|---|
| 0:00–0:45 | Pendiente | **Problema y jugador.** DRILLVERSE es un simulador de minería para niños de unos 5 años: picar, vender, mejorar. Todo se entiende sin leer: Bujía señala cada botón. |
| 0:45–3:15 | Pendiente | **Demo en vivo**, siguiendo el [recorrido](recorrido.md): entrar → Bujía enseña la pantalla → flecha a la parcela 1 → picar hasta llenar la mochila → vender → comprar taladro → comprar un robot → abrir la parcela 2. |
| 3:15–4:15 | Pendiente | **Qué es real y qué falta** (tabla de abajo). Lo simulado se dice en voz alta. |
| 4:15–5:00 | Pendiente | **Siguiente paso** ([decisiones](decisiones.md)) y números del modelo de ingresos (**pendiente**). |

## Hecho, simulado o pendiente

Las tres funciones del producto mínimo son una propuesta: **pendiente** de que la confirme el equipo.

| Función | Estado | Detalle |
|---|---|---|
| Picar y vender | Hecho | Probado en Play en PC (20-12 y 22-12). Sin probar en móvil real ni con mando. |
| Mejorar: taladros, botas, mochila y robots | Hecho | Botas y viajes probados en Studio. Taladros y robots, solo en pruebas simuladas. |
| Abrir parcelas nuevas con potencia | Hecho | Viajes a parcelas abiertas y cerradas probados en Studio el 20-12. La parcela 12 no se ha probado. |
| Guardar la partida | Pendiente | Probado solo en simulación (`qa_reconexion`). En Studio sin publicar no se guarda. |
| Tienda de Robux | Simulado | Oculta, IDs a cero: no cobra. |
| Dos jugadores a la vez | Pendiente | Solo en simulación (`qa_dos_jugadores`). |

## Plan B si falla la red o Roblox

1. En el portátil de reserva, abre `Parcelas-Studio.rbxl` en Studio, sin conexión a la experiencia.
2. Pulsa Probar (Play). El juego entero funciona en local; solo no se guarda la partida.
3. Dilo en voz alta: «esto es la copia local; la partida no se guarda».

**Pendiente:** comprobar que Studio abre el archivo sin internet, porque pide iniciar sesión.
