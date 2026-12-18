# Pruebas QA de servidor (18-12-2026)

Ventas, saldo, mochila, dos jugadores, reconexión y tutorial. Ejecutan el código **real** de
`studio/src` (GameService, DataService, TutorialService, Onboarding, Formulas, Config/*) sobre un
doble de Roblox, sin Studio. Lo que necesita el motor de verdad va en `tests/studio/qa_*.luau`.

## Cómo ejecutarlas

Desde la raíz de `qa-pr3`:

```powershell
py tests/luau/qa_correr.py
```

```powershell
py tests/luau/qa_correr.py ventas
```

Usa el `luau` que ya está en el PATH (DrillverseTools); no instala nada. Tarda unos 2 s.
Devuelve 0 solo si todo pasa. Para comparar con otra copia del código:
`$env:QA_SRC = "C:\ruta\a\otra\src"; py tests/luau/qa_correr.py`.

| Archivo | Casos | Qué mira |
|---|---|---|
| `qa_ventas.luau` | 14 (+1 del hilo de ventas) | Prompt, alfombra y botón Request; doble pulsación; pulsar a los 0,1 s; multiplicadores; fallo de misión, de pago y de historial; mochila con NaN; muerto o sin personaje; datos sin cargar; fuzz de Request y Drill |
| `qa_saldo.luau` | 7 | Taladro sin dinero y con el precio exacto; coste de mejoras; robots; State y leaderstats; paseo aleatorio de 3.000 acciones en el que cada moneda nueva sale de una venta |
| `qa_mochila.luau` | 9 | Lo que entra al picar; 2.000 rocas sin pasar del tope; hueco reservado para brillantes; tuercas y vales con la mochila llena; partida por encima del tope; mejora Mochila; ritmo y alcance de golpes; zona cerrada |
| `qa_dos_jugadores.luau` | 7 | Partidas separadas; venta de uno sin tocar al otro; ventas a la vez; mina ajena; la misma roca a la vez; State solo a quien toca; salida de uno |
| `qa_reconexion.luau` | 14 | Salir y volver (mismo y otro servidor); mochila conservada; partidas viejas; sesión viva en otro servidor; servidor caído; sesión robada; viaje entre places; fallos del DataStore (Studio y publicado); autoguardado y cierre |
| `qa_tutorial.luau` | 7 | `stepOf` y `eligible`; bucle completo con embudo 1..6 una vez; el cliente no adelanta pasos; reconexión a mitad; saltar; veterano y repetición |

Las pruebas detectan fallos de verdad: con la versión anterior de GameService (commit HEAD) fallan
6 de ventas y 2 de mochila; quitando el bloqueo de sesión de DataService fallan 3 de reconexión.

## Copia jugable y prototipo

Ejecuta `py tests/luau/qa_correr.py --jugable` para comprobar los módulos instalados.
Las 52 pruebas de ventas, saldo, mochila, dos jugadores y reconexión pasan.
También pasan tres pruebas de integración adicionales.

- `qa_bujia_activa.luau` usa MissionService y Quests. Comprueba los cinco golpes sobre rocas de prueba, el progreso al reconectar tras dos rocas, la venta, la mejora y una segunda reconexión sin repetir el premio.
- `qa_arranque.luau` comprueba la respuesta completa al aviso de inicio del HUD, con misiones, sin duplicados y conservando la caché de robots.
- `qa_iconos.luau` realiza 160 cambios de icono sin atlas ni EditableImage y comprueba la visibilidad y el límite de copias.

La ejecución sin argumentos también comprueba el prototipo TutorialService. De sus siete pruebas pasan seis. Falla la que espera Onboarding.listener porque la copia jugable utiliza MissionService y GuideController. El manifiesto de sincronización excluye los cinco scripts del prototipo para evitar dos tutoriales.

## Guiones de Studio (los ejecuta el hilo del mapa)

| Archivo | Dónde | Requisitos |
|---|---|---|
| `tests/studio/qa_dos_jugadores_servidor.luau` | Servidor | Clientes y servidores, 2 jugadores. Restaura monedas, mochila y posiciones |
| `tests/studio/qa_reconexion_servidor.luau` | Servidor | Play solo con API Services desactivado (si no, se para solo). Unos 30 s. Stop al acabar |
| `tests/studio/qa_venta_tutorial_cliente.luau` | Cliente | Play solo, cuenta nueva (API Services desactivado). 1-2 min. Informa del HUD de monedas, mochila y VENDER |

No duplican `prueba_venta_servidor.luau` (venta en servidor) ni `prueba_primer_bucle_cliente.luau`.

## Límites

- El doble no tiene física, red real, streaming, cliente ni pantalla. Las ventas se disparan
  llamando a las señales `Triggered` y `Touched`, no pulsando de verdad.
- Mapa, misiones, mecánicas, vetas, parcelas y modelos son dobles: no se prueba su lógica.
- `UpdateAsync` cancelado devuelve `nil` en el doble; la documentación no dice qué devuelve.
- Se prueba `qa-pr3/studio/src`, que es una copia del place: lo que difiera en el place no se ve.
- Nada de esto se ha ejecutado en Studio, en móvil, con mando ni con guardado real.

## Notas de la bóveda consultadas

- *Testing Your Own Remotes - Fuzzing and Abuse Tests*: fuzz directo de los handlers con NaN,
  infinito, tablas profundas y tipos raros; buscar estados a medias tras un error. Aplicado en
  ventas y tutorial. Descartado el arnés dentro del juego: estas pruebas van fuera del place.
- *Session Locking and Profile Libraries*: lease dentro del mismo UpdateAsync, «lost» deja de
  escribir, autoguardado (60 s) más corto que la sesión (180 s). Aplicado en reconexión.
- *QA Checklists Before Release* (secciones B, C y D): casos de cero, lleno, pulsación repetida,
  dos clientes, salir a mitad y reconexión rápida a otro servidor.
