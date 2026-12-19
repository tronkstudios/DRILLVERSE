# Auditoría: qué arte de interfaz hay y qué falta (19-12-2026)

Revisado leyendo `qa-clasica/studio/src` (sobre todo `shared/Icons.lua`, `shared/IconSprites.lua`, `shared/MineralSprites.lua`, `shared/HudPixels.lua` y los controladores de `client/Controllers`) y las carpetas de `qa-clasica/assets/icons`. Sin abrir Studio y sin jugar: el place real puede tener cambios que esta copia no tiene.

## Lo más importante: casi nada se ve en alta resolución

`Icons.ATLAS = { 0, 0, 0, 0 }` y `Icons.ART = { 0, 0, 0, 0, 0 }` (`Icons.lua:23` y `:41`). Ningún atlas está subido a Roblox, así que en el juego **todos los iconos se pintan con su versión de cuadraditos** de 24 o 32 px (`IconSprites`, `MineralSprites`). Generar más imágenes no cambia eso: para verlas bien, el dueño del juego tiene que subir los atlas con su cuenta y pegar los números en esas dos tablas. Es lo primero que más se notaría en pantalla.

## Lo que ya existe (no se pide otra vez)

| Qué | Dónde | Cuántos |
|---|---|---|
| Pack base (moneda, mochila, potencia, taladro, robot, mina, estrella, tienda…) | `assets/icons/pack/Pack/Atlas1.png`, `Atlas2.png` | 32 |
| Tuerca y visto bueno | `Icons.IMAGES` (`nut`, `check`) y `assets/icons/caramelo` | 2 |
| HUD 3 (cerrar, flecha, ruta, menú, aviso, info, nivel, suerte, velocidad, bonus, acompañar, almacén, desguace, depósito, megaveta, portal) | `assets/icons/hud3/Atlas3.png` | 16 |
| Generados (hablar, sonido, desbloquear, zona, tocar, comodidad, sonido apagado) | `assets/icons/generados/Atlas4.png` | 7 |
| Avisos (mochila, regalo, campana, peligro) | `assets/icons/notices` | 4 |
| Minerales de las 12 zonas, tesoros y premios (regalo, vale, tuerca, cofre de robot, calendario, XP, álbum…) | `assets/icons/minerales/Minerales1-5.png` | 80 |
| Calendario de Premios (botón, casilla cerrada, de hoy, abierta, premio gordo) | `assets/icons/Nuevos/advent*.png` | 5 |

Los prompts de todo esto están en `DRILLVERSE/ICONOS_PARA_CHATGPT.md` (es igual que `qa-clasica/docs/ICONOS_PARA_CHATGPT.md`) y en `assets/icons/generados/LEEME.md`.

## Lo que falta de verdad (lo cubren las hojas de esta carpeta)

| Hueco | Prueba en el código | Hoja |
|---|---|---|
| Las 14 habilidades de taladro y mecha salen como palabras (`SISMO`, `ERUPCIÓN`…) | `Config/Combat.lua:352-357`, `Mecha/MechaConfig.lua:134-141`, `MechaController.lua:370` | 02 |
| Misiones y Legado comparten la estrella | `Icons.lua:86` (`quest = "star"`, `rebirth = "star"`) | 03 |
| Marcas de NPC y de veta son caracteres «!» y «?» | `server/Services/QuestNpcs.lua:782`, `VeinService.lua:114` | 03 |
| «?» del tesoro sin revelar, «▶» del diálogo, «MÁXIMO» en texto | `RevealController.lua:86`, `BujiaDialogue.lua:225`, `DrillShop.lua:784` | 03 |
| Racha, punto débil y bonus de amigo sin icono | `RockWearController.lua:28`, `Formulas.lua:40` | 03 |
| Todos los robots usan el mismo icono; las rarezas son «★» | `Config/Miners.lua:28-51`, `GachaController.lua:204` | 04 |
| Las 12 zonas no tienen insignia propia | `Config/Fields.lua:25-170` | 05 |
| Tres cápsulas con un solo icono | `Config/Gacha.lua:28-30` | 06 |
| Premios de Navidad con emojis (🎅 ❄) | `navidad/Config_Navidad.lua:24-27` | 06 |
| El álbum se guarda (`data.album`) pero no he encontrado panel que lo enseñe | `server/Services/GameService.lua:322`; en `client` no aparece «album» | 06 |
| Efectos de celebración y el «▲» del foco | `Spotlight.lua:288`, `Juice.lua` | 07 |
| Ventanas, botones y tarjetas con arte de juguete (opcional) | `Theme.lua`, `UiKit.lua` | 08 |

## Lo que no necesita imagen nueva, solo conectarlo en el código

El arte ya existe; falta cambiar el carácter de texto por `Icons.new(...)`. No lo he tocado (son archivos de otros hilos), pero lo dejo apuntado:

| Sitio | Hoy | Icono que ya existe |
|---|---|---|
| `AudioSettings.lua:103` | «♪» | `sound` / `soundOff` |
| `ComfortButton.lua:45` | «⚙» | `comfort` |
| `GuideController.lua:378` | «➤» | `arrow` |
| `GachaController.lua:199` | «✓» | `check` |
| `PremiosController.lua:84` y `:170` | `mine` y `gem` en la página de Premios | `advent*` de `assets/icons/Nuevos` (aún sin atlas ni sprite) |
| `navidad/Config_Navidad.lua:25-26` | 🔩 y 🎁 | `nut` y `gift` |

(La lista de `generados/LEEME.md` añade `QuestController` «✕» → `close`, `PortalController` «🌀» → `portal`, `LuckPanel` → `luck` y la Escolta del HUD → `follow`.)

## Nota para quien monte los atlas

`SLOTS` de `Icons.lua` numera las claves seguidas y cada 16 forman un atlas. `Atlas4` solo usa 7 celdas (de la 48 a la 54), así que si se añaden claves nuevas al final de la lista caerán primero en las 9 celdas libres de `Atlas4`. O se rellenan esas 9 celdas, o se dejan 9 claves de relleno antes de las de `Atlas5`.
