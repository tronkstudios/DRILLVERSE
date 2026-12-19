# Música de DRILLVERSE · investigación y propuestas (19-12-2026)

Rama `rediseno/ninos-hud-minas-rebirth`. Documento de investigación: no toca código, Studio ni datos.
No incluye IDs de audio nuevos ni se ha subido nada.

## Resumen

- La base ya es buena: hay música por zona con dos platos y fundido cruzado, pistas que recuerdan
  por dónde iban, un ambiente por zona, villancicos por zona en Navidad, la música baja sola en los
  premios y los avisos de recompensa suben por una escala pentatónica.
- Lo que más cansa hoy es el **ritmo de repetición**. Solo hay 5 s de silencio entre pistas, y una
  zona tiene 2 o 3 pistas, así que en una sesión de 30 minutos cada pista vuelve muchas veces. Lo
  más barato y eficaz es alargar los silencios y alternar la Navidad con la música normal.
- Para un niño de 5 años **manda el tempo, no el modo**. Hasta los 6 a 8 años los niños no leen
  «mayor = alegre, menor = triste», pero el tempo rápido sí lo entienden como alegre. Para el
  público de 5 a 15 años conviene una música rápida (110 a 130 BPM), luminosa y nada amenazante en
  las primeras zonas.
- El «enganche» no sale de una nota mágica, sino de la **relación entre la acción y el sonido**:
  respuesta inmediata, escalas que suben con la racha y celebraciones que **crecen y varían**
  (la sorpresa pesa más que la repetición).
- Con los recursos actuales se pueden hacer seis de las diez recomendaciones. Las otras cuatro
  necesitan música propia (un tema de DRILLVERSE y sus variantes). Al final hay prompts listos.

## Qué hay hoy (revisado en el código)

| Pieza | Dónde | Estado |
|---|---|---|
| Música por zona: 13 temas + jefe, 2 o 3 pistas APM por zona | `Assets.Music` | Funciona. Ganancias medidas pista a pista |
| Dos platos, fundido de 2,5 s, 1 s con jefe, margen al cruzar zonas | `MusicController` | Funciona |
| Silencio entre pistas | `Assets.MUSIC_SILENCE = 5` | Corto para sesiones largas |
| Villancicos por zona mientras `NavidadActiva` | `Assets.MusicNavidad` | Suenan **siempre** que el evento está encendido |
| Ambiente por zona (pájaros, goteo, lava...) | `Assets.Ambience` | Funciona, va bajo |
| La música baja en premios (reveal 3-5, subir de nivel, zona abierta) | `SoundController.duck` | Funciona; bajadas encadenadas ya no se pisan |
| Racha al romper: notas de pentatónica mayor que suben, remate cada 10 | `SoundController.rockBroken` | Funciona; ventana de 9 s |
| Gemas: arpegio que sube; mejoras seguidas suben de nota | `collect`, `purchased` | Funciona |
| Ajustes de música, efectos y silenciar, guardados | `AudioSettings`, `AudioAjustes` | Funciona; con música a 0 la pista se pausa |
| Música de tienda o de menú | — | No existe: la tienda suena con la música de la zona |
| Tema propio de DRILLVERSE / leitmotiv | — | No existe: todo es biblioteca APM |
| Sonidos de la intro (sintetizados, originales) | `tools/make_intro_sounds.py`, `Config/Intro.lua` | Sin subir (`id = 0`), suenan los de respaldo |

## Lo que dice la investigación

### Edades y emoción
- Un estudio con niños de 3 a 8 años (Dalla Bella y otros, *Cognition*, 2001) encontró que a los
  5 años solo el **tempo** cambia si la música les parece alegre o triste; a los 6 a 8 ya cuentan
  tempo y modo. Los de 3 a 4 apenas distinguían. Otros trabajos coinciden: el modo se aprende tarde.
  → Para los más pequeños, alegría = tempo vivo. Para los mayores, el modo mayor también ayuda.
- En adultos, el modo mayor se asocia a emoción positiva y el tempo a la activación.

### Repetición y fatiga
- Los jugadores toleran la música repetida, pero acaban **sobreexpuestos** y disfrutan menos
  (Dutta, Huddersfield, 2020). La **variación expresiva** cambia cómo se percibe la repetición,
  aunque durante el juego se note menos que escuchando aparte (Worrall, York, 2025).
- La fatiga del oyente es la caída del gusto al crecer la exposición (Berlyne, citado por Worrall
  2024). Con canciones conocidas el gusto sigue una **U invertida**: sube y luego cae. Por eso la
  música navideña en bucle cansa (psicóloga Linda Blair; casi una cuarta parte de los encuestados
  por Consumer Reports en 2011 decía temerla). Es sobre todo opinión experta, no ensayos
  controlados, pero va en la misma línea.
- La bóveda (*Music and Adaptive Audio*) recomienda una lista de varias pistas, **silencios de 30 a
  90 s** entre ellas y música baja, poco por encima del ambiente.
- Animal Crossing evita el cansancio con muchas pistas cortas (una por hora) que **comparten
  motivo y paleta de instrumentos**, y variantes por tiempo que conservan la melodía y cambian la
  instrumentación.

### Música que responde al juego
- **Capas verticales**: la misma pieza en pistas sincronizadas (base, percusión, melodía) que
  entran y salen según la intensidad; se nota al instante. **Resecuenciado horizontal**: trozos que
  se encadenan en los límites de compás; más trabajo y trocea la composición. Se pueden
  combinar los dos, como en Sackboy (GDC 2021).
- La bóveda: para un juego pequeño, casi todo el valor sale de **cambiar de contexto** (tienda,
  jefe) y de los **stingers** (golpes musicales cortos en los eventos). La adaptación por capas es
  cara de componer.
- Koji Kondo (Mario) compone sobre el **ritmo de la acción**: el movimiento, las animaciones y la
  cadencia de botones del jugador. La música debe ser parte del juego.

### Recompensas
- Los sonidos de recompensa suelen usar **tono que sube, intervalos consonantes y una resolución**.
  En los pinballs la racha se marca con efectos que suben de tono.
- La base científica más sólida es el **error de predicción** de la dopamina (Schultz): lo
  inesperado enseña más. Por eso conviene que las celebraciones **escalen y varíen** en vez de
  repetir siempre la misma fanfarria. Nada respalda que una nota concreta «suelte dopamina».
- Se distingue el sonido de **recogida** (moneda, anillo: confirma la acción) del de **premio**
  (momento especial). DRILLVERSE ya los separa: `pickup` frente a `reveal_*` y `level_up`.

### Volumen
- Referencias de la industria: −24 LUFS integrados en consola (Sony, GANG IESD), −18 LUFS en
  portátiles (Sony, ITU) y −16 LUFS en móvil según GANG. No hay un estándar único para móvil.
  En Roblox no se masteriza el juego entero, pero sirve como guía para preparar archivos nuevos.

### Plataforma
- Roblox tiene licencia de APM Music para sus usuarios y música de Monstercat y Epidemic Sound en
  la Creator Store. Hay que comprobar los términos vigentes antes de cambiar de biblioteca.
- Para subir música propia hay que tener los derechos, estar verificado con ID y aceptar los
  términos de audio. Las subidas pasan moderación. Cupos: 2.000 audios gratis cada 30 días con ID
  verificado y 100 sin verificar (docs). Los efectos de sonido públicos van aparte y duran menos
  de 10 s.
- La API nueva de audio (`AudioPlayer`) sí tiene `Play(atTime)` sincronizado con
  `SoundService:GetMixerTime()`, y `LoopRegion` y `PlaybackRegion`. Es lo que permite capas
  sincronizadas. Hoy el juego usa `Sound` clásico, que vale para lo que hace ahora.
- Música hecha con IA: en Suno, lo creado con el plan gratuito **no** se puede usar de forma
  comercial; con un plan de pago sí, solo para lo descargado mientras el plan estaba activo. Un
  juego con Robux cuenta como uso comercial. Revisar los términos el día que se genere.

## 10 recomendaciones, por prioridad

Leyenda: **Hoy** = se puede hacer con los recursos de audio que ya tiene el juego. **Música nueva**
= hace falta componer o generar pistas y que el usuario las suba.

1. **Silencios largos y variables entre pistas (Hoy, 1 línea).** Cambiar `MUSIC_SILENCE` de 5 s a
   un valor aleatorio entre 25 y 50 s, con el ambiente de la zona sonando durante el silencio.
   El jefe sigue sin silencio. Es lo que más reduce la fatiga en sesiones largas.

2. **Navidad como acento, no como bucle (Hoy).** Con `NavidadActiva`, alternar: una pista navideña
   y luego una normal de la zona, en vez de solo villancicos. Recorta la sobreexposición (la U
   invertida) y mantiene la sensación de evento. Mejor aún: un interruptor «Villancicos sí/no» en
   el panel de sonido, con «sí» por defecto en diciembre.

3. **Música de tienda con pausa y vuelta (Hoy).** Al abrir Taladros, Robots o Mejoras: la música de
   zona se pausa en 1 s y entra una pista alegre de las que ya hay (por ejemplo *Playful Twist* del
   hub). Al cerrar, vuelve la de zona por donde iba. Le da a la compra su propio momento. Necesita
   que `PanelNav` avise a `MusicController`, que se coordinaría con el hilo de interfaces, y una
   pila de prioridades: escena > jefe > tienda > zona.

4. **Celebraciones que escalan y a veces sorprenden (Hoy).** Ya hay escalera de notas. Falta
   variedad: en una de cada 12 o 15 roturas, al azar, sumar la capa de destello (`SHIMMER`) o una
   nota de octava. También conviene marcar los hitos 5, 10 y 25 de la racha con remates distintos
   y cada vez más grandes. Siempre con tomas que ya existen. Así se usa el efecto de lo inesperado
   sin cajas de pago ni engaños.

5. **Intensidad barata sin capas (Hoy).** Mientras la racha está alta (5 o más), subir la música un
   10 % y abrir un poco el motor del taladro. Tras 60 s sin picar, bajar la música al 70 % y dejar
   el ambiente delante. El jugador nota que el juego «se enciende» cuando juega, y la música no
   agobia cuando no hace nada. Suavizar los cambios en 2 a 3 s para que no parpadee.

6. **Los primeros 60 segundos (Hoy).** En el tutorial, mantener la música algo más baja (unos 0,6)
   para que el golpe, la rotura y la voz de Bujía se oigan claros. Hacer que la primera rotura
   suene a celebración (nota de racha más el remate pequeño) para fijar la relación entre acción y
   premio. Elegir para el hub la pista más reconocible y alegre. Por la intro la música ya entra
   tarde, y conviene subir los sonidos sintetizados de la intro (hoy suenan los de respaldo).

7. **Un tema propio de DRILLVERSE (Música nueva).** Un motivo de 4 a 6 notas en pentatónica mayor,
   fácil de tararear (por ejemplo do-re-mi-sol-la-sol). Va en la pantalla de título, en el tema de
   Bujía, en el stinger de subir de nivel y en una variante por zona. Es la identidad que hoy no
   tiene el juego y lo que un niño reconoce y repite. Si la música propia está en una sola
   tonalidad (do mayor o su relativa), los avisos de racha y gemas se pueden afinar a esa tonalidad.

8. **Variantes por zona del mismo tema (Música nueva).** Como en Animal Crossing: la misma melodía
   con instrumentos de cada zona (ukelele en la pradera, marimba en el coral, celesta y campanas en
   el cristal, percusión metálica en la mina, tambores en el volcán, sintes en la tormenta). Así
   hay variedad sin perder la unidad. Primeras zonas a 110-130 BPM y luminosas; zonas profundas
   misteriosas (lidio o dórico), nunca de miedo.

9. **Tempo al ritmo del taladro (Música nueva).** Kondo compone sobre el ritmo de la acción. El
   golpe base va a 3 por segundo: pistas a 90 o 120 BPM encajan con esa cadencia (180 golpes por
   minuto es el doble de 90). Con las mejoras de velocidad el ritmo cambia, así que no hace falta
   cuadrarlo exacto. Basta con que el pulso no choque.

10. **Capas sincronizadas con la API nueva (Música nueva + código).** Cuando haya pistas propias,
    pedirlas en tres capas (base, percusión, melodía) del mismo largo. Migrar la música a
    `AudioPlayer` y arrancar las capas a la vez con `Play(atTime)` sobre `GetMixerTime()`. La
    percusión entra al picar y la melodía al encadenar racha. Es lo más caro: dejarlo para cuando
    lo anterior esté hecho y medido.

## Prompts para generar música nueva

Valen para un compositor o para un generador con licencia comercial (ver Plataforma).
Pedir siempre: **sin voz, sin letra, bucle perfecto** (que el final empalme con el principio en el
mismo compás), **sin parecido con canciones conocidas** y un archivo de 1:30 a 3 min.
Para el tema principal y sus variantes, usar la **misma tonalidad y el mismo motivo** en todas.

1. **Tema principal (título y hub).** «Instrumental, family friendly, cheerful adventure theme for
   a kids mining game. 120 BPM, C major, bright marimba and glockenspiel lead, plucky bass, light
   claps, warm pads. Simple catchy 5-note hook in major pentatonic, repeated and developed. Playful,
   optimistic, not childish. No vocals. Seamless loop, 2 minutes.»
2. **Pradera.** «Same melody as the main theme, acoustic ukulele and whistling, soft shaker, 115 BPM,
   C major, sunny and relaxed. No vocals. Seamless loop.»
3. **Cueva de cristal.** «Same melody, celesta, music box and soft bells, gentle shimmering pads,
   100 BPM, C lydian, magical and curious, never scary. No vocals. Seamless loop.»
4. **Mina abandonada.** «Same melody, steel percussion, plucked synth, light industrial rhythm like
   happy machines, 110 BPM, A dorian, adventurous. No vocals. Seamless loop.»
5. **Volcán.** «Same melody, taiko and tom drums, brass stabs, 125 BPM, A minor but energetic and
   heroic, not dark. No vocals. Seamless loop.»
6. **Tienda.** «Upbeat shop music, bouncy bass, pizzicato strings and vibraphone, 128 BPM, F major,
   fun and light, short phrases. No vocals. Seamless loop, 90 seconds.»
7. **Jefe.** «Exciting kid-friendly boss battle, driving drums, bold brass playing the main
   theme's 5-note hook in minor, 140 BPM, A minor, epic but not frightening. No vocals. Seamless
   loop.»
8. **Navidad (variante del tema).** «Main theme arranged for Christmas: sleigh bells, celesta,
   pizzicato strings, soft choir pad with no words, 120 BPM, C major, cozy and festive. No vocals.
   Seamless loop.» Así la Navidad suena a DRILLVERSE y no a otro villancico más.
9. **Stingers (pistas cortas, de 1 a 4 s, sin bucle).** «Short victory jingle using the main
   theme's 5-note hook, ascending, ending on the tonic with a sparkle. Three versions: small (1 s),
   medium (2 s), big (4 s, with drum roll and cymbal).» Para subir de nivel, zona abierta y
   legendario.
10. **Capas (cuando se haga la recomendación 10).** «Export the main theme as three separate stems
    of identical length and tempo: (1) pads and bass, (2) drums and percussion, (3) lead melody.
    Each stem must loop seamlessly and play together in sync.»

Al preparar los archivos: normalizarlos a un volumen parecido entre sí (como referencia, unos
−18 LUFS para móvil), dejar 1 dB de margen sobre el pico y medirlos luego en Play con
`PlaybackLoudness`, como se hizo con las pistas actuales.

## Qué no se recomienda

- Música que «aprieta» con urgencia falsa, cuentas atrás o tensión constante: choca con las reglas
  del proyecto y con un público de 5 años.
- Usar canciones comerciales o memes musicales sin derechos: Roblox las modera y pone en riesgo la
  cuenta.
- Subir el volumen de la música para «animar»: tapa el golpe y el premio, que son el bucle del juego.

## Fuentes

- Bóveda: *Music and Adaptive Audio*, *Sound Design for Games*, *Spatial Audio and Mixing*.
- Dalla Bella y otros (2001), tempo y modo en niños: https://pubmed.ncbi.nlm.nih.gov/11274986/
- Distinción alegre y triste en niños: https://pubmed.ncbi.nlm.nih.gov/11458861/
- Tempo, modo y palabras emocionales en adultos: https://pmc.ncbi.nlm.nih.gov/articles/PMC6467386
- Dutta (2020), repetición de la música de juegos: https://eprints.hud.ac.uk/id/eprint/35234/
- Worrall (2025), variación expresiva y fatiga: https://etheses.whiterose.ac.uk/id/eprint/38684/
- Worrall (2024), Final Fantasy VII y fatiga del oyente: https://research.edgehill.ac.uk/en/publications/final-fantasy-vii-music-redesign-for-evolved-expectations-across-/
- McNamara y Arthur, bucles cortos y largos y flujo: https://ccml.gtcmt.gatech.edu/projects/McNamara_Flow_2022.html
- *Rethinking the audio loop in games*: https://gamedeveloper.com/audio/rethinking-the-audio-loop-in-games
- Capas y resecuenciado, GDC 2021 (Sackboy): https://www.gamedeveloper.com/game-platforms/hybrid-horizontal-vertical-structure-for-game-music-composers-from-spyder-to-sackboy-gdc-2021-
- Composición horizontal (Epic): https://dev.epicgames.com/documentation/fortnite/horizontal-composition
- Música adaptativa: https://en.wikipedia.org/wiki/Adaptive_music
- Koji Kondo, GDC 2007: https://www.gamedeveloper.com/game-platforms/gdc-koji-kondo-s-interactive-musical-landscapes
- Iwata Asks, *Music Follows Function*: https://www.nintendo.co.uk/Iwata-Asks/Iwata-Asks-Super-Mario-All-Stars/Vol-1-Super-Mario-History-Soundtrack-CD/3-Music-Follows-Function/3-Music-Follows-Function-219931.html
- Música por horas de Animal Crossing: https://scalar.usc.edu/works/video-game-music-transcription/animal-crossing-music-an-introduction y https://kotaku.com/animal-crossing-new-horizons-hourly-themes-ranked-1842712733
- Sonidos de recompensa: https://giantbomb.com/wiki/Concepts/Reward_Sound y https://www.psu.com/news/why-winning-feels-so-good-reward-design-from-arcades-to-balatro/
- Música navideña y fatiga: https://www.weforum.org/stories/2017/12/science-says-holiday-music-is-bad-for-your-mental-health/ y https://www.npr.org/transcripts/562721366
- Volumen de referencia: https://audiokinetic.com/en/mastering-a-game-with-wwise-part1 y https://www.itu.int/dms_pub/itu-r/opb/rep/R-REP-BS.2434-2018-PDF-E.pdf y https://designingsound.org/2013/02/different-loudness-ranges-for-console-and-mobile-games/
- Música con licencia en Roblox: https://en.help.roblox.com/hc/articles/360000927163 y https://devforum.roblox.com/t/roblox-monstercat-3/688452
- Audio en Roblox (docs): https://create.roblox.com/docs/audio/assets, https://create.roblox.com/docs/reference/engine/classes/AudioPlayer.md y https://create.roblox.com/docs/reference/engine/classes/SoundService.md
- Derechos de la música de Suno: https://help.suno.com/en/articles/2416769 y https://about.suno.com/blog/suno-updates-tos

Limitaciones: varios estudios se han leído por su resumen, no completos. Los de edades son de
laboratorio y con pocos niños. Las cifras de retención por música en juegos concretos no aparecen
en fuentes fiables, así que no se dan. Ninguna propuesta se ha probado en Play.
