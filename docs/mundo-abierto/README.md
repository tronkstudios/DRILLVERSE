# Mundo abierto de DRILLVERSE

Place aparte dentro de la misma experiencia. Se entra por la puerta **MUNDO ABIERTO** al principio del valle de las minas.

## Qué hay
- **9 biomas** con sus niveles: Prado Salvaje (1-10), Bosque Profundo (6-16), Pantano Brumoso (10-20), Playa Turquesa (14-24), Bosque de Setas Gigantes (18-28), Cañón Ocre (22-32), Picos Helados (28-40), Tierras de Lava (36-48) y Valle de Cristal (44-58).
- Lago con isla, río con puentes y cascada, laguna, mar al este, volcán con cráter de lava, cuevas de jefe y un campamento seguro con tienda de venta.
- **Cielo por capas:** suelo, nubes (620-700), islas del cielo (900-1180) y espacio (desde 1500). Cada capa tiene su luz, niebla y color. Hay 6 islas flotantes con vetas que dan x2,5, y una corriente de aire para subir a pie.
- Enemigos errantes y jefes por bioma, más enemigos del cielo (niveles 46-60).
- PvP activo fuera del campamento. Los mechas vuelan y suben al espacio (sistema del hilo de mechas).

## Pasos en Roblox
1. En el Creator Dashboard, crea un place nuevo en la misma experiencia.
2. En `src/shared/Config/World.lua`, pon `PLACE_ID` (el place del mundo) y `MAIN_PLACE_ID` (el place principal).
3. Compila con `rojo build world.project.json -o mundo.rbxlx`, ábrelo en Studio y publícalo en el place nuevo. `StreamingEnabled` ya viene activado.
4. Servidores: pon un máximo de 50-60 jugadores en el place del mundo. Roblox permite hasta 100, y hasta 700 en beta.
5. Los teleports no funcionan en Studio. Hay que probarlos en el juego publicado.

## Cambios en el place principal
`parches-main.diff` está hecho sobre los archivos del PC del 15/12 a las 13:15 (v0.2 en curso). Se aplica desde la carpeta del repo con `git apply docs/mundo-abierto/parches-main.diff` o a mano. Las copias ya parcheadas están en `main-parcheados/` con las mismas rutas que `src/`.
- DataService: guardado seguro al teletransportarse (`saveId`, `prepareTeleport`, `cancelTeleport`)
- MapMines: camino hasta la puerta
- MapBuilder: construye la puerta (`WorldGate.build(map)`)
- MapService: versión 16
- MinerService: los robots se quedan en la mina cuando vas en mecha
- init del servidor: `PortalService.start()` después de GameService
- init del cliente: `PortalController.start()` después de MechaController

## Dependencias
El mundo necesita el combate nuevo de `/mnt/project-files/combate-a-pie/` (tipos de enemigo, `groundAt`, zona PvP por atributo `OpenWorld`). Con el combate anterior arranca, pero sin tipos de enemigo ni zona PvP.

`mapa-mundo.png` es una vista cenital del terreno.
