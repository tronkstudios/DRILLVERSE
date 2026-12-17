# Créditos de audio (todo CC0, dominio público)

Todo el audio de esta carpeta es CC0 1.0 (https://creativecommons.org/publicdomain/zero/1.0/).
No hace falta dar crédito, pero lo dejamos por agradecimiento. Descargado de OpenGameArt.org el 15-12-2026
y adaptado (mezcla de capas, recorte de silencios, normalización y bucles) con `tools/build_audio_cc0.py`.

## Música

| Archivo | Pista original | Autor | Fuente |
| --- | --- | --- | --- |
| `assets/music/music_lobby.ogg` | A Chill Fever (Loopable) | Pro Sensory | https://opengameart.org/content/a-chill-fever-loopable |
| `assets/music/music_combat.ogg` | Fast fight / battle music (looped) | Ville Nousiainen (xcvg) | https://opengameart.org/content/fast-fight-battle-music-looped |

Alternativas CC0 también descargadas y comprobadas, por si se quieren probar: «Chill lofi inspired» de omfgdude
(https://opengameart.org/content/chill-lofi-inspired) y «Battle Theme A» de cynicmusic
(https://opengameart.org/content/battle-theme-a).

## Efectos

| Archivo | Hecho a partir de |
| --- | --- |
| `hit_stone` | bfh1_hit_03 + bfh1_rock_hit_01 (rubberduck) |
| `break_stone` | bfh1_rock_breaking_01 (rubberduck) |
| `hit_metal` | bfh1_metal_hit_01 (rubberduck) |
| `break_metal` | impactMetal_000 (Kenney, Sci-Fi Sounds) + bfh1_metal_falling_01 (rubberduck) |
| `hit_crystal` | bfh1_glass_hit_01 (rubberduck) |
| `break_crystal` | bfh1_glass_breaking_01 (rubberduck) |
| `hit_lava` | bfh1_hit_08 (rubberduck) + slime_000 (Kenney, Sci-Fi Sounds), más grave y apagado |
| `break_lava` | explosionCrunch_000 (Kenney, Sci-Fi Sounds) + bfh1_rock_breaking_02 (rubberduck) |
| `hit_cosmic` | forceField_001 (Kenney, Sci-Fi Sounds) + bfh1_glass_hit_02 (rubberduck) |
| `break_cosmic` | lowFrequency_explosion_001 + forceField_003 (Kenney, Sci-Fi Sounds) + bfh1_glass_breaking_02 (rubberduck) |
| `sell` | handleCoins (Kenney, RPG Sound Pack) |
| `buy` | chips-stack-1 (Kenney, Casino Audio) + confirmation_002 (Kenney, Interface Sounds) |
| `click` | click1 (Kenney, UI Sound Effects) |
| `bag_full` | error_006 (Kenney, Interface Sounds) |
| `drill_loop` | spaceEngineSmall_000 (Kenney, Sci-Fi Sounds), bucle de 2 s sin corte |
| `combat_hit` | bfh1_hit_05 + bfh1_hit_10 (rubberduck) |
| `combat_clash` | sword_clash.1 (StarNinjas) |
| `combat_finisher` | explosionCrunch_002 (Kenney, Sci-Fi Sounds) + bfh1_hit_08 (rubberduck) |
| `combat_shatter` | bfh1_glass_breaking_03 (rubberduck) |
| `combat_quake` | lowFrequency_explosion_000 (Kenney, Sci-Fi Sounds) + bfh1_rock_falling_01 (rubberduck) |

Packs de origen (todos CC0 en OpenGameArt):
- Kenney, Sci-Fi Sounds: https://opengameart.org/content/sci-fi-sounds
- Kenney, Interface Sounds: https://opengameart.org/content/interface-sounds
- Kenney, 50 RPG sound effects: https://opengameart.org/content/50-rpg-sound-effects
- Kenney, 51 UI sound effects: https://opengameart.org/content/51-ui-sound-effects-buttons-switches-and-clicks
- Kenney, 54 Casino sound effects: https://opengameart.org/content/54-casino-sound-effects-cards-dice-chips
- rubberduck, 75 CC0 breaking/falling/hit sfx: https://opengameart.org/content/75-cc0-breaking-falling-hit-sfx
- StarNinjas, 20 sword sound effects: https://opengameart.org/content/20-sword-sound-effects-attacks-and-clashes

## Lo que no cambia

`rebirth.ogg` y los balbuceos `babble_*.ogg` siguen siendo los sintetizados de `audio-drillverse`.
`Babble.lua`, `MusicController.lua` y `Config/Audio.lua` no cambian: los nombres de archivo son los mismos,
así que basta con subir los OGG nuevos a Roblox y pegar los IDs nuevos donde estaban los antiguos.

## Intro: taladro perforando roca

Archivos en `intro/`, para sustituir los de `assets/sounds/` de la intro (mismos nombres, ambos en bucle):

| Archivo | Hecho a partir de |
| --- | --- |
| `intro_drill.ogg` | «workshop - drill long» de bart, 68 Workshop Sounds (CC0): https://opengameart.org/content/68-workshop-sounds |
| `intro_grind.ogg` | el mismo taladro, más grave como si estuviera forzado, con escombros de roca encima: bfh1_rock_falling_01–05, bfh1_rock_breaking_01, bfh1_rock_hit_01 y bfh1_hit_03 de rubberduck (CC0) |

Se generan con `tools/build_intro_drill.py`.
