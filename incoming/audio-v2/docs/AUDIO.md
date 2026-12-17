# Audio de Drillverse

Todo el audio es original y se genera con los scripts de `tools/` (síntesis por código, sin samples de nadie).
Para regenerarlo hace falta Python con numpy y scipy (`pip install numpy scipy`) y ffmpeg.

| Script | Genera |
| --- | --- |
| `tools/make_sounds.py` | Efectos: golpes y roturas por material, venta, compra, clic, mochila llena, renacer, motor del taladro y los 5 del combate |
| `tools/make_babble.py` | Voces de balbuceo de los NPC (`babble_<voz>.ogg`) |
| `tools/make_music.py` | Música: `music_lobby.ogg` («Pradera») y `music_combat.ogg` («Frenesí») |
| `tools/make_intro_sounds.py` | Sonidos de la intro (ver `docs/INTRO.md`) |

## Efectos (versión 2)

Cada efecto va por capas: ataque, cuerpo resonante del material (modos inarmónicos un poco desafinados entre sí,
que es lo que quita el sonido «de ordenador») y cola de escombros con una sala corta, todo en estéreo.
Los nombres no cambian, así que basta con subir los OGG nuevos y pegar los IDs en `Config/Assets.lua`.

Los 5 del combate a pie estaban vacíos en `Config/Combat.lua > Sounds`. Ahora tienen archivo:

| Clave en Combat.Sounds | Archivo |
| --- | --- |
| Hit | `combat_hit.ogg` |
| Clash | `combat_clash.ogg` |
| Finisher | `combat_finisher.ogg` |
| Shatter | `combat_shatter.ogg` |
| Quake | `combat_quake.ogg` |

Ahí se pegan como texto: `Hit = "rbxassetid://123456"`.

## Balbuceo de los NPC

`src/client/Controllers/Babble.lua`. La caja de diálogo llama a `Babble.char(voz, letra)` en cada letra y a
`Babble.stop()` al cerrar. Suena una sílaba cada 3 letras (nunca con espacios ni signos). Hay 6 voces:
`grave`, `medio`, `agudo`, `anciano` (con temblor y más aire), `nina` y `robot` (tono en escalones y metálico).
Cada voz es un solo audio con 12 sílabas, y el módulo toca una al azar con `PlaybackRegion`.
IDs en `src/shared/Config/Audio.lua > Babble`. Con ID 0 suena un pitido corto de Roblox.

## Música

`src/client/Controllers/MusicController.lua`. Suena «Pradera» y pasa sola a «Frenesí» cuando golpeas a un
enemigo, te golpean o entras en un choque. Vuelve a la tranquila tras 9 s sin golpes. Espera a que acabe la intro.
Otros sistemas pueden forzarla con `MusicController.setCombat(true)` o `setCombat(nil)` para volver a lo
automático, o llamar a `MusicController.pulse()` para contar un golpe (por ejemplo, en los combates de mechas).
IDs y volúmenes en `Config/Audio.lua > Music`.

La música sintetizada queda bien como base, pero no suena como una banda sonora hecha por un músico.
Si quieres algo más pulido, la biblioteca gratuita de Roblox tiene miles de pistas con licencia para usar
en juegos: en Studio abre **Toolbox > Audio** (o el Creator Store en la web), filtra por **Music** y busca
por ejemplo «lofi», «chill» o «ambient» para el lobby, y «action», «battle» o «electronic» para el combate.
Copia el ID de la pista y pégalo en `Audio.Music`; no hace falta tocar código.

## Subir los archivos

1. Studio: **View > Asset Manager > Bulk Import**, y elige los OGG de `assets/sounds` y `assets/music`.
2. Clic derecho sobre cada uno > **Copy Asset ID**.
3. Pega los IDs: efectos en `Config/Assets.lua`, combate en `Config/Combat.lua`, voces y música en `Config/Audio.lua`.
