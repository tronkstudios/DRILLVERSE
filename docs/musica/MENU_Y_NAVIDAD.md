# Menú principal, música por región y sonido navideño (19-12-2026)

Rama `rediseno/ninos-hud-minas-rebirth` (worktree `qa-clasica`). Sin Studio, sin subir audio, sin IDs
nuevos: todo lo que suena son pistas y efectos que ya estaban en `Config/Assets.lua`.

## Qué había

- **Menú principal: no existía.** Tras la intro de logos (LDF y Tronkstudios) se entraba directo al juego.
- **Música: sí existía y funciona** (APM por zona, dos platos, ambiente, villancicos en Navidad, ajustes
  guardados). Faltaba música de menú, y en el Bosque nuevo (fuera de las 12 zonas) sonaba la de la plaza.
- **Renacer no tenía sonido.**

## Qué se ha hecho

| Pieza | Archivo | Qué hace |
|---|---|---|
| Menú principal | `client/Controllers/MainMenu.lua`, `shared/Config/Menu.lua` | Tras los logos: plano del mundo con Bujía saludando a la derecha, título DRILLVERSE, botón JUGAR verde enorme que late, dos botones redondos (música y efectos) con X roja si están apagados, bocadillo «¡Vamos a picar!». A los 7 s sin pulsar sale una mano que toca JUGAR. Esconde el HUD, los controles táctiles y el movimiento; al pulsar JUGAR, fundido a negro y vuelve todo. Mando: JUGAR seleccionado. Teclado: Intro. Una vez por entrada, nunca al reaparecer, sin temporizador. |
| Arranque | `client/Controllers/IntroController.lua` | `play()` hace logos y luego menú. `isRunning()` sigue en true hasta JUGAR, así que tutorial, guía de Bujía, premios del día y primera cámara esperan solos. Nuevos `inLogos()` y `started()`. Si el menú falla, se entra al juego (`MainMenu.abort`). |
| Primera cámara | `client/Controllers/FirstView.lua` | Espera a que se pulse JUGAR antes de colocar la cámara hacia la primera roca. |
| Música de menú y región | `client/Controllers/MusicController.lua`, `shared/Config/Assets.lua` | Prioridad: escena (menú) > jefe > zona > región > plaza. `setScene("menu")`. Región Bosque como caja en `Assets.MusicRegions` (copia de `BosqueBuilder.ORIGIN` y `HALF`). Menú sin ambiente y sin silencio entre vueltas; entra en 1,5 s y sale con el fundido normal de 2,5 s. |
| Pistas | `Assets.Music.menu` = Happy Whistling; `Assets.Music.bosque` = Sunny Countryside y The Magical Forest; en Navidad, menú = Santa's Sleigh y bosque = Christmas Ukulele y Jingle Bells (instrumental); ambiente del bosque = pájaros. Todas ya estaban en el juego con su ganancia medida. |
| Botones del menú | `client/Controllers/AudioSettings.lua` | `toggle("music"|"sfx")`, `isOn`, `Changed`. Apagar deja ese volumen a 0 y recuerda el anterior; se guarda como el panel. |
| Renacer | `Assets.Sounds.rebirth`, `audio/Audio.client.lua` | Tres notas que suben (+0, +4, +7 semitonos, cada 110 ms), destello y cuerpo grave; en Navidad, cascabeles. Suena solo en quien renace (remoto `Renacido`). |
| Navidad | `Assets.SoundsNavidad` | Cascabeles también en renacer y al abrir mina o zona (`unlock`). |
| Huecos para el dueño | `Assets.Propios` | IDs a 0. Con un ID, ese sonido pasa a ser ese audio (renacer, legendario, venta, mina nueva, victoria) y la música de menú lo pone primero. |
| Pruebas | `tests/luau/menu_principal.py` (+ `.luau`), `tests/luau/audio_cliente.luau` | Ver «Pruebas». |

En Studio, para pruebas automáticas: `ReplicatedStorage:SetAttribute("SaltarMenu", true)` antes de Play
salta el menú. `Config/Menu.lua`: `Enabled` y `PlayInStudio` lo apagan del todo.

## Qué dijo ChatGPT (dos consultas, chat nuevo sin sesión, sin capturas ni repositorio)

Menú:
- El plan está bien; simplificarlo aún más. JUGAR claramente lo más grande; música y sonido con estado visible
  (X o tachado). Nada de tienda, noticias ni selector de regiones.
- Menú en cada entrada, nunca al reaparecer, **sin temporizador** («el niño puede estar esperando a un
  adulto»), listo nada más acabar la intro: un toque para jugar en menos de 2 s.
- Errores típicos: restaurar `CameraType`, `CameraSubject` y campo de visión; menú en su propio ScreenGui con
  `ResetOnSpawn = false`; enfocar JUGAR con mando; Intro o Espacio para jugar; no destruir el menú hasta que
  acabe el fundido; separar «cargado» de «empezar a jugar».
- Idea extra: que Bujía señale JUGAR si el niño tarda.

Música:
- La región como fondo de respaldo, no como una zona más; la zona manda dentro.
- Fundidos: 1,5 s al entrar al menú, 2,5 s del menú al juego, 2 a 3 s entre regiones, 1 a 1,5 s al jefe.
- Silencio entre pistas de 0 a 2 s (cree que 5 s parece un fallo).

Sonido y Navidad:
- Satisfacción por ritmo, anticipación y resolución, no por subir volumen. Pocos sonidos especiales y
  reservados para momentos que se recuerden.
- Renacer distinto de subir de nivel: tres notas que suben cada 110 ms, la última a +7, cola de 600 ms.
- Navidad: 70 % villancicos y 30 % música normal; menú siempre navideño; cascabel corto en la última nota de
  la racha, en ventas grandes y al abrir mina; **nunca** cascabel en cada golpe.
- Límites: 3 recompensas a la vez como mucho, 1 sonido fuerte cada 2 s, efectos normales de 0,1 a 0,6 s,
  especiales de 1 a 3 s, bajar la música 3 a 5 dB bajo los premios, sin alarmas ni urgencia, sin castigar el
  descanso, música y efectos ajustables por separado.

## Qué decidí y por qué

- **Hecho como dijo:** menú en cada entrada, sin temporizador, JUGAR con foco de mando y tecla Intro, X roja
  en los botones, región como respaldo, fundidos de 1,5 y 2,5 s, menú navideño en Navidad, renacer con tres
  notas (+0, +4, +7 a 110 ms), cascabel en renacer y al abrir mina y ninguno en los golpes.
- **Cambiado:** en vez de que Bujía señale (NpcAnimator solo sabe «hablar»), sale una mano que toca JUGAR a los
  7 s. Bujía sí hace su gesto cada 6 s.
- **No aplicado:**
  - Silencio entre pistas de 0 a 2 s: choca con la investigación (`INVESTIGACION.md`, bóveda *Music and
    Adaptive Audio*: 30 a 90 s para no cansar). Se queda en 5 s y lo decide el dueño del audio.
  - 70/30 villancicos: Josemi ha pedido ambiente navideño; se mantienen villancicos siempre. Si cansan, es la
    recomendación 2 de `INVESTIGACION.md`.
  - Retoques en dB y semitonos de golpes, venta y legendario: sin oído humano no se pueden comprobar, y
    los volúmenes actuales están medidos en Play. Mejor probarlos en Studio con alguien escuchando.
- **Bóveda:** *Discovery and the Algorithm* (un menú «pulsa jugar» hace que se vayan; mejor el mundo de fondo y
  entrada inmediata) y *Case Study - Fast Join and Deferred Loading* (menú sobre el mundo, HUD escondido hasta
  JUGAR). Por eso el fondo es el mundo real, no una imagen, y no hay más pantallas.

## Para el dueño: audio que conviene buscar o generar

Pon los IDs en `Assets.Propios` (segunda casilla = volumen). Pide siempre: sin voz, sin reverberación excesiva,
y una versión sin cascabeles para mezclar con los del juego.

| Hueco | Texto para buscar o generar (ChatGPT) |
|---|---|
| `music.menu` | Cheerful magical cartoon game menu jingle, playful bells, warm marimba, acoustic plucks, seamless loop, no vocals, 80 seconds. |
| `music.menuNavidad` | Festive Christmas version of an original colorful mining adventure game theme, cheerful orchestral arrangement, sleigh bells, warm strings, marimba, magical forest atmosphere, seamless loop, instrumental. |
| `sounds.rebirth` | Magical game rebirth transformation sound effect, ascending sparkling tones, warm orchestral shimmer, powerful but soft finish, 2 seconds, no voice. |
| `sounds.reveal_5` | Legendary treasure discovery game sound effect, magical reveal, sparkling crystal chimes, ascending orchestral shimmer, 2 seconds. |
| `sounds.sell` | Big cartoon game shop sale reward sound, cascading golden coins, happy ascending cash register chimes, satisfying finish, 1.5 seconds. |
| `sounds.unlock` | Magical new mine unlocked game sound, stone gate opening, crystal resonance, ascending discovery chimes, friendly, 3 seconds. |
| `sounds.level_up` | Short cheerful cartoon game victory jingle, three ascending major pentatonic notes, bright bells, happy finish, 1.2 seconds, no voice. |
| (golpe crítico, aún sin hueco) | Cartoon mining drill critical hit sound effect, chunky satisfying impact, crunchy rock crack, short sparkling accent, 0.6 seconds. |

Licencias: lo generado con IA solo vale si el plan lo permite para uso comercial (ver `INVESTIGACION.md`,
Plataforma). Lo de la Creator Store, comprobar que es de uso libre en Roblox.

## Pruebas

- `py tests/luau/menu_principal.py`: 47 comprobaciones sobre el código real con el doble de interfaz de
  `tiendas_ui.luau`. Menú abierto mientras `isRunning`, HUD escondido y restaurado (también lo que otros
  scripts abren durante el menú), TouchGui sin tocar, controles, CoreGui (y la mochila de Roblox apagada al
  volver), música de menú pedida y quitada, botones con X, mano de ayuda, Espacio sobre texto no juega,
  Intro sí, cámara devuelta, menú destruido, no vuelve a salir.
- `py tests/luau/audio_cliente.py`: 152 (antes 107). Nuevas: escena de menú sin ambiente, vuelta a la zona,
  región Bosque, plaza fuera de todo, menú sin silencio, todas las pistas con ID y ganancia, botones de sí/no.
- Regresiones: `tiendas_ui` 342, `paneles_audio`, `hud_superior`, `hud_inferior`, `hud_avisos` bien;
  `qa_correr` igual que antes (solo falla «Onboarding avisa al tutorial», que ya fallaba).

**Sin probar:** nada se ha ejecutado en Studio. Falta ver en Play el plano de Bujía (el doble no gira
CFrames), la intro con el menú detrás, móvil real, mando real, y oír la música del menú y del bosque.

## Firmas sonoras (lo que te toca)

Cada hallazgo tiene su melodía en `studio/src/shared/Firmas.lua`. Escúchalas en `docs/musica/firmas.html`.
Los 14 instrumentos propios están en `assets/audio/instrumentos` (WAV de 44,1 kHz). Para usarlos, el dueño los sube
y pone cada ID en `Assets.Propios.instrumentos`. Se pueden subir de uno en uno. Se regeneran con `py tools/make_firmas.py`.
