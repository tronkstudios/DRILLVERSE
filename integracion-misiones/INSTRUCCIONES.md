# Integración de misiones, gacha y La Estirpe (hilo de misiones y robots)

`src/` es el resultado de fusionar mis archivos con el `src\` del PC leído el 15-12 a las 15:35.
`MANIFIESTO.txt`: por cada archivo, NUEVO o FUSIONADO y el sha256 del archivo del disco contra el que se fusionó.

Reglas:
1. Antes de pisar un archivo FUSIONADO, comprobar que el sha256 del disco sigue siendo el del manifiesto.
   Si ha cambiado, no copiar encima: aplicar a mano en el disco solo mis diferencias (diff entre el disco y el mío).
2. No hacer commits ni push. No tocar MapBuilder más que para las líneas de abajo.
3. Los archivos con CRLF en el disco siguen con CRLF aquí.
4. El código llega a Studio por el MCP de Studio, script a script, siguiendo `default.project.json`
   (ReplicatedStorage.Shared = src/shared, ServerScriptService.Server = src/server,
   StarterPlayer.StarterPlayerScripts.Client = src/client). Comprobar el PlaceId antes de escribir:
   tiene que ser el place Drillverse, no "Open world".

Mapa (MapBuilder.build, junto a los QuestNpcs.build de la plaza): añadir
    GachaMachines.build(hub, cf, 1), (hub, cf, 2), (hub, cf, 3)   -- 7 x 10,5 x 7 cada una, juntas
    LegacyAltar.build(hub, cf)                                      -- 14 x 12,4 x 9, con 35 studs llanos a cada lado
con `local GachaMachines = require(script.Parent.GachaMachines)` y `local LegacyAltar = require(script.Parent.LegacyAltar)`,
en un sitio libre de la plaza (el suelo de la plaza está en y = 2; cf mira hacia quien llega), y subir `MapService.VERSION`.
Pasar después MapCheck: tiene que seguir en 0 solapes y 0 flotantes.

Prueba mínima en Play: hablar con Bujía (caja de diálogo nueva, personaje animado), abrir una cápsula en una máquina,
abrir el altar (pestañas Relevo y Linaje), y que no salgan errores en la consola.
