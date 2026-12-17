# Vida del mapa: plantas que se mecen, NPC y ambiente

Todo lo que se mueve "porque sí" (brisa, bichos, hojas, agua) se hace **en el cliente** y solo
cerca de la cámara. En edición no se mueve nada ni existe nada extra, así que el mapa horneado y
los verificadores (MapCheck, Settle) no cambian.

## 1. Plantas que se mecen: `PlantSway`

Archivo: `src/client/Controllers/PlantSway.lua`.

Cada pieza que se mece lleva:

| Qué | Tipo | Para qué |
| --- | --- | --- |
| Etiqueta `Sway` (CollectionService) | en la BasePart, no en el modelo | PlantSway la encuentra |
| Atributo `Pivot` | Vector3 en el mundo | el punto alrededor del que gira: el pie de la planta (o la copa en las palmeras) |
| Atributo `Sway` | número | grados máximos de inclinación |

Todas las piezas de una misma planta llevan el **mismo** `Pivot`, así la copa se mueve entera y
no se despega del tronco. El tronco no se etiqueta. La pieza tiene que estar anclada: su CFrame
en el momento de etiquetarla es la posición de reposo.

Ayudante en el servidor (`MapProps.lua`):

```lua
function Props.sway(part, pivot, degrees)
	part:SetAttribute("Pivot", pivot)
	part:SetAttribute("Sway", degrees)
	part:AddTag("Sway")
	return part
end
```

Valores que usamos: copa de roble 1.1, capas de pino 0.9, arbusto 2.5, hojas de palmera 2.4
(pivote en la copa), briznas de hierba 7 (cada una con el pivote en su pie), flores 6.

Arranque en `src/client/init.client.lua`:

```lua
local PlantSway = require(Controllers:WaitForChild("PlantSway"))
PlantSway.start()
```

Coste: rejilla de 64 studs; solo se mueven las piezas a menos de 120 studs de la cámara, 30
veces por segundo, con `workspace:BulkMoveTo`. Las que se quedan lejos vuelven a su sitio.

**Mundo abierto:** copiar `PlantSway.lua` tal cual, etiquetar las piezas de plantas con
`Props.sway` (o las tres líneas equivalentes) al construir, y llamar a `PlantSway.start()` en el
cliente. Si las plantas se crean después de arrancar, también las coge (escucha la etiqueta).

## 2. NPC: `NpcAnimator` (de misiones)

Archivo: `src/client/Controllers/NpcAnimator.lua`; los NPC los construye
`src/server/Services/QuestNpcs.lua`. Anima los modelos con la etiqueta `QuestNpc`: respiran,
se balancean, parpadean (piezas `Lid`), se giran hacia ti y te siguen con la cabeza, saludan
(`Pose = "wave"`) y gesticulan al hablar.

El modelo necesita el atributo `Root` (CFrame), `NpcId`, `Pose` opcional y un hijo Model por
grupo móvil con atributo `Pivot` (CFrame); el grupo `Static` no se mueve.

En el place Drillverse hay 14 NPC y los 14 llevan `QuestNpc` (Bujía y Chispa en la plaza y uno
por campo). No hay tenderos ni más personajes sin animar.

## 3. Ambiente: `AmbientLife`

Archivo: `src/client/Controllers/AmbientLife.lua`, arrancado en `init.client.lua`.

- **Mariposas** (9) de día en la superficie y el valle; **luciérnagas** con una luz pequeña bajo
  tierra (cámara por debajo de y = -12) y de noche. Revolotean en ochos cerca de un punto del
  suelo y se recolocan cuando quedan a más de 46 studs.
- **Hojas que caen** de los robles cercanos (las piezas `Sway` con valor 1.1), una cada 0,45 s
  y 10 como mucho; se posan en el suelo y se desvanecen.
- **Agua que brilla**: las piezas `Water` y `Stream` cambian un poco de tono despacio.

Todo va en la carpeta `workspace.VidaCliente`, que solo existe en el cliente.

Pendiente (no hay piezas a las que ponérselo todavía): humo de chimeneas y toldos o banderas que
ondean. Si se añaden al mapa, basta con darles un nombre fijo (`Chimenea`, `Toldo`) y sumarlos a
AmbientLife.
