# DRILLVERSE · Parcelas P25

**[Descargar el lugar jugable](DRILLVERSE-Parcelas.rbxl)** · [Cómo jugar](JUGAR.md) · [Instalar el sonido local](recursos/sonidos/README.md) · [Pruebas y límites conocidos](../docs/BITACORA.md)

## Jugar desde una copia

1. Clona `https://github.com/tronkstudios/DRILLVERSE.git` y usa la rama `main`. Si tienes otra versión con cambios, consérvala por separado.
2. En Roblox Studio abre una copia de `parcelas-studio/DRILLVERSE-Parcelas.rbxl` y pulsa F5. El archivo incluye la Plaza, el mapa y los modelos. Las partidas de este archivo local se mantienen en memoria.
3. Sigue a Bujía hasta la primera venta. Compra el taladro de mano por 60, entra en Pradera y reúne 44 monedas para el Minibot. Comprueba que vende su carga por sí solo.
4. Si necesitas sincronizar el código usa únicamente `rojo serve parcelas-studio/default.project.json --address 127.0.0.1 --port 34872` con una copia de P25. El proyecto de Rojo contiene los scripts. El mapa completo está en el archivo de Studio.

## Controles principales

| Acción | PC | Xbox | PlayStation | Móvil |
| --- | --- | --- | --- | --- |
| Picar | Clic o botón Picar | RT | R2 | Tocar piedra o Picar |
| Usar un puesto | E | X | □ | Tocar la interacción |
| Elegir y volver | Clic y cierre | A y B | × y ○ | Tocar y cerrar |
| Recorrer botones | Ratón | Cruceta, LB y RB | Cruceta, L1 y R1 | Tocar y deslizar |
| Atacar | F | X | □ | Golpe |
| Defenderse | Mantener C | LT | L2 | Mantener Guardia |
| Esquivar | Q | B | ○ | Esquiva |
| Especial | R | Y | △ | Sismo |

El combate usa los controles de la fila correspondiente cuando el personaje está en una zona de lucha. Cerca de una interacción, el puesto tiene prioridad.

## Qué verificar

El lugar de esta entrega tiene 394 scripts activos y 33 de respaldo. SHA-256 del archivo jugable antes de modificarlo

`27b8294588b78ec96be0998b7b78eada46bc35af5cb85787b7d149c327739907`

Desde la raíz del repositorio usa Python 3.14 o Python 3.10–3.13 con `zstandard`, Rojo, Node.js y Luau en el PATH. Los lanzadores de P25 admiten `LUAU` para indicar la ruta del ejecutable.

```sh
python parcelas-studio/tests/verificar.py
rojo build parcelas-studio/default.project.json -o parcelas-solo-scripts.rbxl
node parcelas-studio/pruebas/correr.js
node parcelas-studio/pruebas/correr_cliente.js
node parcelas-studio/pruebas/audio/correr.js
node parcelas-studio/pruebas/practica/correr.js
node parcelas-studio/pruebas/fx/correr_fx.js
node parcelas-studio/pruebas/exploracion_cliente.js
```

`src/` contiene las fuentes activas, `mapa/` las recetas del escenario ya aplicado y `pruebas/` los ensayos de P25. Algunas utilidades de comparación y entrega requieren otras copias del entorno original en `DRILLVERSE_ENTORNO`. La carpeta `tests/` conserva el verificador binario y las cinco pruebas de las reglas del 24 de diciembre. Las diferencias con P25 se recogen en la [bitácora](../docs/BITACORA.md).

## Primera prueba en Roblox

- Crea una experiencia de prueba separada y conserva la original. Comprueba quién es el propietario antes de guardar. Usa [testers tempranos](https://create.roblox.com/docs/es-es/production/publishing/publish-games-and-places#invite-early-testers).
- Con dos cuentas entra en la misma mina. Que cada jugador venda, adquiera un robot y vuelva a entrar tras salir. Compara los saldos, las plazas y el inventario de cada cuenta. Repite con una geoda para detectar cobros duplicados.
- Comprueba en un móvil y un PC el paso de Pradera a Setas, los botones del hangar y los sonidos al picar, vender y comprar. El catálogo local de Studio requiere configuración adicional para reproducirse en Roblox.
- Antes de ampliar el acceso revisa la [clasificación de contenido y los requisitos de audiencia](https://create.roblox.com/docs/es-es/production/publishing/kids-and-select).
