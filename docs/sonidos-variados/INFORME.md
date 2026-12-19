# Más variedad en sonidos y música (19-12-2026)

Hilo «Mejorar música y sonidos al picar». Encargo de josemi: «mejora la música y, cuando piques minerales
o te pase algo, mete soniditos, porque siento que todo es igual».

Solo archivos en `qa-clasica`, sin Studio, sin commits, sin subir audio. **Ningún ID nuevo**: todo son
tomas y pistas que ya estaban en el juego (Pro Sound Effects y APM, con licencia en Roblox), mezcladas
de otra forma. Se deshace con `sonidos-variados.diff`; los originales están en `antes/`.

## Por qué sonaba todo igual (leído en el código)

- **Picar:** el sonido dependía solo del «material», y en la Pradera casi todo era piedra o metal. La
  Arcilla sonaba igual que el Oro, y la rareza no cambiaba nada (solo épicos y legendarios tenían algo).
- **Celebraciones:** subir de nivel, misión cumplida, racha de 10 y zona nueva usaban el mismo «tarán».
- **Vender:** siempre el mismo sonido, vendieras 5 monedas o 5.000.
- **Música:** con la Navidad encendida sonaban villancicos en todas partes, así que la playa sonaba igual
  que la pradera. Dentro de la mina seguía la música del prado.
- **Sin sonido:** viajar (solo un clic), entrar en la mina, bajar de planta, misión nueva y mochila casi llena.

## Qué cambia

| Momento | Ahora |
|---|---|
| Picar cada mineral | Cuatro materiales nuevos (blando, madera, concha y carbón) y un tono propio para cada mineral. En la región 1 hay 9 sonidos de material distintos (antes 3) y ninguno de una misma zona suena igual que otro (`Assets.RockSound`). |
| Picar una roca rara | Un «tin» flojito encima de cada golpe: más brillante en raro, épico y legendario. Se oye que esa roca es especial. |
| Romper una roca | Poco común y raro ya tienen su melodía corta (antes solo épico y legendario), en el tono de su zona. |
| Vender | Normal, buena (cascada de monedas) o de las mejores (ka-ching y destello). Se compara con lo que sueles vender. |
| Subir de nivel | Golpe grave, cuatro notas rápidas que suben y destello. |
| Misión cumplida o premio | Redoble de madera, monedas y nota alta. |
| Racha de 10 rocas | Escalera de cristales y golpe grave. |
| Misión nueva | Dos notas suaves que preguntan «¿vamos?». |
| Mochila al 80 % | Dos notas suaves que bajan. Avisa una vez y vuelve a avisar después de vender. |
| Viajar | Destello y «pop» (botones y entradas del campamento). |
| Entrar en la mina y bajar de planta | Golpe con eco al entrar y una nota más grave en cada planta. |
| Música dentro de la mina | Música de cueva (Vaporescence y Starbright) con goteo. Al salir vuelve la del prado por donde iba. En Navidad suenan Carol of the Bells (solo campanas) y la Danza del Hada de Azúcar. |
| Música en Navidad | Cada sitio alterna dos villancicos y una pista suya. El menú y el jefe siguen igual. Para volver a solo villancicos: `Assets.NAVIDAD_MEZCLA = false`. |

Archivos: `Config/Assets`, `SoundController`, `MusicController`, `Shared/Firmas`, `audio/Audio.client`,
`TravelController` (una línea) y `HudController` (una línea: la venta llama a `SoundController.sold`).
Lo que se ve al picar no cambia: el material visual sigue en `RockMaterial`.

## Pruebas (en la nube, con el código real y Roblox simulado)

- `audio_cliente`: **1.533 bien, 0 mal** (antes 1.086). Nuevas: cada mineral tiene golpe, crujido y rotura,
  y en su zona no hay dos iguales; el brillo sale en raros y no en comunes ni en rocas congeladas; las tres
  ventas; los 13 momentos suenan distinto entre sí; ningún ID inventado; misión nueva y encargo; música de
  cueva al entrar, golpe al entrar, nota al bajar a las plantas 2 y 3, la cima de la montaña no cuenta
  como mina, y la mezcla de Navidad.
- `tiendas_ui` 391 bien y `cajas_apertura` 74 bien (igual que antes).
- **Sin probar:** nada se ha oído. Falta escucharlo en Play (sobre todo los materiales nuevos y el volumen
  del «tin» de rareza), en móvil y con la Navidad encendida.

## Para instalar

Copiar a Studio los 7 archivos de `studio/src` cuando el hilo del mapa lo permita.

## Sonidos que harían falta (opcional, para que suene aún mejor)

No he inventado IDs. Si se suben, se pone el ID en `Assets.Propios.sounds` y ese momento pasa a sonar
con ese audio. Pedir siempre: sin voz, sin mucha reverberación, y tono alegre para niños.

| Hueco | Para buscar o generar |
|---|---|
| `sell_big` | Big cartoon coin jackpot, cascading golden coins, cheerful ka-ching chime, 1.5 s, no voice. |
| `reward` | Short happy quest complete jingle, wooden drum roll then bright bell, 1 s, no voice. |
| `level_up` | Cheerful level up jingle, four fast rising bell notes and sparkle, 1.2 s, no voice. |
| `streak_big` | Rising crystal xylophone run, magical combo sound, 1 s, no voice. |
| `travel` | Magical whoosh teleport with soft pop on arrival, cartoon, 0.8 s. |
| `mine_enter` | Deep cave entrance boom with friendly echo, 1 s, not scary. |
| `rebirth`, `reveal_5`, `sell`, `unlock` | Ya estaban en la lista de `docs/musica/MENU_Y_NAVIDAD.md`. |
| Golpes por material (sin hueco aún) | Cartoon pickaxe on soft clay, on hollow wood, on seashell, on crumbly coal; 4 variations each, 0.2 s. |
| Música propia | Tema de DRILLVERSE y su versión de cueva (prompts en `docs/musica/INVESTIGACION.md`). |

## Bóveda

*Sound Design for Games* (TL;DR): cada acción con capas (golpe, cuerpo y adorno), variación por bolsas y
tono, y «una acción más grande lleva más capas, no más volumen». Aplicado: material y tono por mineral,
adorno de rareza en capa aparte y celebraciones con más capas según su tamaño. Descartado: medir el pico
de cada toma nueva, porque solo se reutilizan tomas ya medidas.
