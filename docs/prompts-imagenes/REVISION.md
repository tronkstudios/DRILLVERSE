# Revisión visual de los iconos

Generado por `py tools/iconos_entrantes.py` desde `revision.json`. Estos PNG NO están en el juego hasta que
se regeneren con el mismo nombre: en cuanto llega uno distinto, vuelve a entrar y se revisa otra vez.

| Archivo | Motivo | Qué pedir al regenerarlo |
|---|---|---|
| `navidad/next.png` | el triángulo sale deformado (bulto arriba a la izquierda) | Same clean yellow play triangle as normal/next.png, only add the Christmas detail; keep the triangle shape exactly. |
| `normal/achZone12.png` | los tres logros de zona (4, 8 y 12) son casi iguales: no se distinguen a tamaño HUD | Same medal with the mine entrance, but with a gold ribbon and gold rim, like achRocks100/1000/10000. |
| `normal/achZone4.png` | los tres logros de zona (4, 8 y 12) son casi iguales: no se distinguen a tamaño HUD | Same medal with the mine entrance, but with a bronze ribbon and bronze rim, like achRocks100/1000/10000. |
| `normal/achZone8.png` | los tres logros de zona (4, 8 y 12) son casi iguales: no se distinguen a tamaño HUD | Same medal with the mine entrance, but with a silver ribbon and silver rim, like achRocks100/1000/10000. |
| `normal/buttonGreen.png` | quedan rayas oscuras en el centro (restos de texto borrado) | Clean glossy surface with nothing in the middle: no text, no marks, no smudges. |
| `normal/cardRarity4.png` | mancha gris dentro del marco | Inside of the frame must be a clean flat dark fill, no strokes or smudges. |
| `normal/drill08.png` | velo semitransparente gris alrededor (fondo sucio, se nota sobre fondos oscuros) | Real fully transparent background, no haze, glow or smoke around the drill. Leave at least 12% empty margin on every side. |
| `normal/floor08.png` | velo semitransparente alrededor (fondo sucio) y el dibujo toca el borde de arriba | Leave at least 12% empty margin on every side, real fully transparent background, no glow or haze around the object. |
| `normal/fxTapRipple.png` | anillos finos y grises: a tamaño HUD casi no se ven | 2 or 3 thick concentric rings in pure white, same thickness as fxRing, no grey, no glow. |
| `normal/mechaReady.png` | la cresta en V y la armadura roja, blanca y amarilla recuerdan a un robot de una marca conocida | A friendly chunky MINING mecha of our own design: rounded yellow and orange body like a toy excavator, big round miner helmet with a headlamp, one large cyan visor instead of two eyes, a drill arm. No V-shaped horns or forehead crest, no red-white-blue-yellow armour, do not resemble any known anime robot. |
| `normal/toast.png` | franja blanca cortada en el extremo izquierdo | Symmetric pill, both ends identical, highlight only on the top edge. |
