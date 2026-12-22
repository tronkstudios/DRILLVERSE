# Arquitectura de DRILLVERSE

Estado a 22-12-2026, commit 0a397d6 de `main`. Describe el juego actual («modo parcelas», `Config/Parcelas.ON = true`), cuyo código está en `studio/src`. La carpeta `src/` de la raíz es la versión anterior (v0.1.9) y no se describe aquí.

## Piezas

```
Git (studio/src)  ──servir_src.py──▶  Studio (lugar .rbxl o experiencia DRILLVERSE)  ──Publicar──▶  Roblox
                                       mundo: mapa, terreno, piezas
                                       código: scripts copiados de Git
```

- **Código**: archivos `.lua` (Luau) en `studio/src`. Es la única fuente del código del juego.
- **Mundo**: mapa, terreno y piezas guardados en el archivo de lugar. Parte del mapa la construyen scripts «horneadores» (`ParcelasHorno`, `DetalleHorno`, `BosqueBuilder`), que se ejecutan en modo Edit y dejan las piezas guardadas en el lugar.
- **Datos de jugadores**: DataStore de Roblox. No hay base de datos propia ni servidor propio.

## Dónde va cada carpeta dentro del juego

La tabla la aplica `tools/studio_sync/servir_src.py`.

| En Git | En Studio | Qué es |
|---|---|---|
| `shared/` | `ReplicatedStorage.Shared` | Módulos que usan servidor y cliente: `Config/*`, `Formulas`, modelos hechos con piezas (`Models`, `DrillModels`, `RobotModels`…), iconos |
| `server/init.server.lua` | `ServerScriptService.Server` | Arranque del servidor: inicia los servicios en orden |
| `server/Services/` | `ServerScriptService.Server.Services` | Un módulo por sistema (62) |
| `client/init.client.lua` | `StarterPlayerScripts.Client` | Arranque del cliente: intro, menús y controladores |
| `client/Controllers/`, `client/Combat/` | `StarterPlayerScripts.Client.*` | Interfaz, entrada, efectos y sonido (65 controladores) |
| `audio/`, `navidad/`, `robots/` | Scripts sueltos en `ServerScriptService` y `StarterPlayerScripts` | Ajustes de audio, evento de Navidad, robots del jugador |

`TutorialController` y `TutorialService` no se copian: el tutorial vigente es la guía de Bujía (`BujiaGuia` + `GuiaService` + `Config/Tutorial`).

## Servidor

`server/init.server.lua` arranca los servicios en este orden. El orden importa porque cada uno usa los anteriores.

1. `DataService`: carga y guarda la partida.
2. `GuiaService`: recuerda si la guía de Bujía se terminó o se saltó.
3. `MapService`: construye o recoge el mapa (parcelas, plaza, rocas).
4. `CartService`, `MinerService` (robots), `GameService` (picar, vender, comprar).
5. Sistemas que cuelgan de `GameService`: `VeinService` (vetas), `StarterQuarry`, `GachaService`, `LegacyService`, `RebirthService` (apagado en modo parcelas), `PremiosService`, `MegavetaService`, `TravelService` (botones TALADROS, VENDER y MINAS), `BosqueService`, `CajaFuerteService`.
6. Combate: `PortalService`, `RailsService`, `CombatService`, `BrainbotService`, `PveService`, `MechaService`.
7. `MonetizationService` (tienda oculta, IDs a cero), `LeaderboardService`, `QuestNpcs`.

Si `MapService`, `GuiaService` o `BosqueService` fallan, el servidor avisa y sigue para que existan los remotos.

### El servidor decide

Regla del proyecto: el servidor decide golpes, premios, precios y probabilidades; el cliente solo pide y dibuja.

- Remotos de `GameService` (carpeta `ReplicatedStorage.Remotes`): `Drill` (golpe a una roca), `Request` (función para comprar, vender, equipar…), y del servidor al cliente `State`, `Notify`, `Sold`, `RockBroken`, `OpenShop`, `LegacyFx` y `Drops`.
- El servidor comprueba distancia y ritmo de golpe, que la zona esté abierta, el dinero y el hueco en la mochila. Lo cubren `tests/luau/qa_ventas`, `qa_saldo`, `qa_mochila` y `qa_dos_jugadores`.

## Datos guardados

- `DataService` guarda una tabla `data` por jugador en un DataStore con la clave `player_<UserId>`. Así funciona el borrado automático de datos que pide Roblox.
- Bloqueo de sesión: si otra sesión sigue viva (menos de 180 s sin guardar), espera antes de cargar, para no pisar la partida desde dos servidores. Lo prueba `qa_reconexion`.
- Los campos nuevos llevan valor por defecto, para no romper partidas viejas (por ejemplo `rebirth`, `lucky`, `boosts`, `silo`).
- En Studio sin publicar no se guarda nada. **Pendiente:** probar el guardado real en la experiencia publicada.

## Cliente

`client/init.client.lua` arranca primero `IntroController` (logos y menú), después los controladores de taladro, HUD, tiendas, robots, combate, música, etc. Piezas clave del recorrido:

- `DrillController`, `RockFeel`, `Juice`, `FloatingNumbers`: picar y su respuesta (sonido, temblor, números).
- `HudController`, `HudLayout`, `UiKit`, `Toasts`: monedas, mochila, potencia y botones.
- `DrillShop`, `RobotShop`, `GachaController`: tiendas con monedas. `RobuxShop` está oculta.
- `BujiaGuia`, `Spotlight`, `GuideController`: la guía que señala cada cosa de la pantalla y la flecha amarilla.
- `TravelController`: botones para ir a la plaza, a vender y a las parcelas.

## Configuración y equilibrio

Todo lo que se ajusta está en `shared/Config/`: `Parcelas` (modo y caminos), `Fields` (parcelas, potencia necesaria, minerales), `Drills`, `Upgrades`, `Miners` (robots), `Drops`, `Veins`, `Treasures`, `LuckyBlock`, `Gacha`, `Tutorial`, `Products` (tienda de Robux, IDs a cero). Las fórmulas comunes están en `shared/Formulas.lua`. El ritmo se mide con `tools/economia/partida.py`.

## Pruebas

| Tipo | Dónde | Qué cubre |
|---|---|---|
| Servidor simulado | `tests/luau/qa_*.luau` (`py tests/luau/qa_correr.py`) | Ventas, saldo, mochila, dos jugadores, reconexión, parcelas, Caja Fuerte, robots |
| Interfaz simulada | `tests/luau/*.py` | HUD sin solapes, tiendas, guía de Bujía, audio |
| Dentro de Studio | `tests/studio/*.luau` | Guiones para Play: venta, puestos, dos jugadores, medir el recorrido |
| Herramientas | `tests/test_*.py` (`py -m unittest discover -s tests`) | Herramientas de Python del repositorio |

No hay prueba automática en GitHub Actions: Roblox no se puede ejecutar allí. Algunas pruebas simuladas aún esperan el mapa de antes del modo parcelas (`docs/parcelas/INFORME-montaje.md`).

## Límites conocidos

- El mundo no está en Git: solo se puede abrir desde la experiencia o desde un `.rbxl` del equipo.
- `Config/Version` sigue diciendo «v0.1.9».
- Sin probar: móvil real, mando, dos jugadores en servidor real y guardado real.
