# Picar y mochila llena (19-12-2026, noche)

Hilo «Arreglar picar y mochila llena». Archivos de `qa-clasica`, sin Studio, sin commits ni publicar.
Se deshace con `docs/picar-mochila/picar-mochila.diff` (o copiando `docs/picar-mochila/antes/`).

## 1. Rocas y perlas que se quedan «a 2 de vida»

**Causa (deducida leyendo el código, sin reproducir en Studio).** 2 de 8 es el 25 %, justo cuando
`RockWearController` pasa la roca a su último desgaste y la corta al 36 % de su altura. Desde ahí
`DrillController` apunta muy abajo. Si el rayo que busca la cara de la roca no la encuentra a esa
altura, el punto de golpe se queda en el **centro** de la roca, que siempre está más lejos que el
brazo. El personaje se pone a «acercarse», choca con la roca (sus piezas invisibles siguen
chocando) y **no manda ni un golpe** al servidor: la vida se congela. Pasa «a veces» porque solo
ocurre con las rocas que caen en el último desgaste sin romperse de un golpe (perlas de 24 con
potencia 11: 24 → 13 → 2).

**Arreglo**
- `shared/DrillReach.lua` (nuevo, cuentas puras): busca la cara de la roca más cercana al
  personaje. Si el punto del rayo queda lejos y la cara está al alcance, golpea en la cara. Si el
  personaje lleva 0,6 s sin poder acercarse más y está pegado a la roca (hasta 2,5 studs más que
  el brazo), golpea desde donde está. Una roca lejos de verdad sigue sin golpearse.
- `DrillController`: usa DrillReach; manda el golpe al servidor **antes** de los efectos y los
  efectos van protegidos (si uno falla, el golpe ya ha contado).
- `GameService.damageRock`: la vida que queda por debajo de 0,001 cuenta como cero (con daño con
  decimales una roca podía enseñar «1» y pedir otro golpe).
- Para comprobarlo en Studio sin adivinar: el jugador lleva el atributo `PicarEspera`
  («acercando», «girando», «mochila» o nada) y `PicarAtascos` cuenta los golpes dados desde donde
  estaba. Si una roca vuelve a quedarse quieta, `PicarEspera` dice por qué.

## 2. Mochila llena que «no deja picar»

- Con la mochila llena el personaje ya **no camina** hasta la roca: suena el «no» al momento y sale
  el aviso. Antes andaba hasta ella, se giraba y solo entonces no pasaba nada.
- El **Bloque de la Suerte** se puede picar con la mochila llena (el servidor ya lo dejaba, pero el
  cliente lo bloqueaba y solo entraba un golpe cada 2,5 s, sin animación).
- El servidor contesta a cada pregunta del cliente (aviso cada 2 s como mucho; antes 2,5 s y, con
  la red, se perdía una de cada dos).

## 3. Sonido de error

- `bag_full` (el «no» de mochila llena, que ya existía) suena **en el momento de pulsar**, sin
  esperar al servidor, en cada pulsación nueva y cada 2,5 s si se mantiene. `gap` de 2,5 s a 1 s
  para que una pulsación nueva suene; el aviso del servidor que llega justo detrás no lo repite.
- Zona cerrada o mina de otro: ya sonaba `error` con el aviso del servidor («cerrada», «es de otro»).
- No he cambiado los audios (IDs): si en Studio `bag_full` no se oye, el problema es el audio y
  habría que elegir otro en `Config/Assets`.

## Pruebas (ejecutadas en la nube con Luau sobre el doble de Roblox, sin Studio)

- `tests/luau/qa_picar.luau` (nueva, 8): cara más cercana al alcance aunque el centro no; el caso
  del fallo (punto en el centro, personaje sin poder avanzar) golpea a los 0,6 s y no antes; quien
  se sigue acercando no golpea en el aire; roca lejana nunca; piezas que cuentan; una roca de
  8 PV baja en cada golpe hasta romperse pasando por el 25 %; vida con decimales; aviso de mochila
  por cada pregunta; Bloque de la Suerte con la mochila llena. Con el código anterior fallan las 2
  de servidor que tocan lo cambiado.
- `qa_correr.py --jugable`: todo bien (Mochila 9, Ventas 16, Saldo 7, Dos jugadores 7,
  Reconexión 14, Economía 7, Suerte 14...). `qa_tutorial` falla igual que antes (prototipo).
- `audio_cliente.py`: 1.086 bien. `controles_taladro.py`: OK (añadido el contador de pulsaciones).
- **Sin probar**: en Studio/Play, móvil y mando. La causa del punto 1 es la más probable leyendo
  el código, no está reproducida. Hay que mirarlo en Play con una perla o una roca a 2.

## Bóveda consultada

- *Input Responsiveness Buffering and Coyote Time* (TL;DR y apartado 1): «cada pulsación da una
  respuesta visible o audible en el mismo fotograma» y «nada espera al servidor para dar la
  respuesta local»; un ataque que no se puede hacer «suena a "no"». Aplicado al «no» de mochila.
- *Feedback Timing - Sound Visual and Haptic Sync* (TL;DR): sonidos precargados y nunca antes que
  lo que se ve. El «no» suena con la pulsación (no hay imagen de golpe que adelantar).
- Descartado: cambiar los audios sin poder oírlos.

## Archivos

`studio/src/shared/DrillReach.lua` (nuevo), `studio/src/client/Controllers/DrillController.lua`,
`studio/src/server/Services/GameService.lua` (solo `damageRock` y el aviso de mochila),
`studio/src/shared/Config/Assets.lua` (solo `bag_full`), `tests/luau/qa_picar.luau` (nuevo),
`tests/luau/controles_taladro.py`. Sin tocar robots, misiones, arte, precios ni `data`.
Para instalar en Studio: copiar esos cuatro de `studio/src` (DrillReach va en ReplicatedStorage.Shared).
