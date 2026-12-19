# Minerales fieles a los dibujos (19-12, noche)

**Hecho sin Studio, sin Play, sin commits.** Copia de lo anterior en `docs/minerales-fieles/antes/`.

## Qué cambia
- Referencia: los dibujos de `arte-minerales-64` (zonas01-04, 05-08, 09-12 y raros-premios), 60 minerales. No hacen falta imágenes nuevas de ChatGPT.
- `Shared.MineralLooks`: cada mineral tiene ahora el color de su dibujo (`color`, no toca `Fields.lua`), la silueta de su dibujo (`rock`: pedrusco, montón, capas o el propio mineral como roca), la forma de pieza que toca (p. ej. Cobre = cubos, Fluorita = cubo de cristal, Plomo/Platino/Electrum/Acero negro = lingotes, Escarcha/Cuarzo/Celestita/Titanio = racimo, Nubita = nube de bolas) y el detalle del dibujo (`detail`): motas (Granito, Lapislázuli dorado, Ópalo de colores, Cobalto, Hierro con óxido), vetas (Jade, Malaquita, Turquesa, Cornalina), grietas (Magmita, Galvanita, Corazón de lava; neón solo épico o mejor), musgo (Musgorita), nieve (Escarcha, Corazón helado).
- Gemas talladas que en el dibujo se ven de frente (Zafiro, Granate, Peridoto, Topacio azul) se ponen de pie; Diamante y Rubí de lado.
- `Shared.Models` (solo `Models.rock`): dos siluetas nuevas, `lump` y `heap`; usa la silueta y el color del dibujo; `OreColor` = color del dibujo.
- `Shared.MineralModels`: los iconos 3D usan la misma silueta.
- Formas nuevas `cubo` y `bola`: piezas normales de Roblox. **No hace falta rehacer el GemKit.**

## Prueba (sin Studio)
`py tests/luau/minerales_aspecto.py --antes docs/minerales-fieles/antes` construye las 60 rocas y sus iconos con el código real: **OK**. Escalera de rareza intacta (2/3/4/5 minerales, estrellas, aro, luz y columna solo en legendarios). Piezas por roca 8,2 de media (antes 9,0). Chispas 17/s en la zona peor (igual).
Hoja `comparativa_dibujo_ahora_antes.png`: dibujo | ahora | antes, de los 60.

## Pendiente (hilo del mapa, con Studio)
- Instalar `MineralLooks`, `MineralModels` y `Models` juntos.
- Rehacer las rocas guardadas en `Workspace.Map` (salen con el aspecto viejo hasta que se rehagan; las que reaparecen ya salen nuevas).
- Mirar en Play, móvil y calidad baja. El dibujo de la prueba es una simulación: la luz real de Roblox aclara algo los colores.

Bóveda: no la he abierto en esta tarea (cambio de color y forma). Se respetan las reglas ya apuntadas en ESTADO con *Voxel Chibi Heroes - Class Roster and Rarity Ladder* (escalera de rareza) y *Juice on a Budget* (sin subir piezas ni chispas); la prueba lo comprueba.
