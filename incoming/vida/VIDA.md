# Vida del mapa: plantas y NPCs

## Plantas (PlantSway, cliente)
- Archivo: src/client/Controllers/PlantSway.lua (copia aquí).
- Etiqueta CollectionService "Sway" en cada BasePart que se mece (no en el modelo).
- Atributo `Pivot` (Vector3, mundo): pie de la planta; todas las piezas de una planta comparten pivote.
- Atributo `Sway` (número): grados máximos. Valores: copa de roble 1.1, capas de pino 0.9, arbusto 2.5, brizna de hierba 7 (pivote en su propio pie), flores 6, hojas de palmera 2.4 (pivote en la copa).
- La pieza debe estar anclada y quieta: su CFrame al etiquetarla es la base.
- Ayudante de MapProps:
```lua
function Props.sway(part, pivot, degrees)
	part:SetAttribute("Pivot", pivot)
	part:SetAttribute("Sway", degrees)
	part:AddTag("Sway")
	return part
end
```
- Arranque en init.client: `require(Controllers:WaitForChild("PlantSway")).start()`.

## NPCs (NpcAnimator, del hilo de misiones)
- src/client/Controllers/NpcAnimator.lua anima modelos con la etiqueta "QuestNpc".
- El modelo necesita atributo `Root` (CFrame), `NpcId`, `Pose` opcional ("rest" o "wave") y hijos Model con atributo `Pivot` (CFrame), uno por grupo (cabeza, brazos...).
- Piezas llamadas "Lid" = párpados; grupo "Static" no se mueve.
- Los construye src/server/Services/QuestNpcs.lua.
