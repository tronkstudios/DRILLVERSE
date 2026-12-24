# Drillverse · Parcelas

**[Descargar el lugar jugable](DRILLVERSE-Parcelas.rbxl)** · [Sonido local de Studio](recursos/sonidos/README.md) · [Bitácora de pruebas](../docs/BITACORA.md)

## Jugar desde esta rama

1. Descarga el archivo binario enlazado arriba, o clona esta rama con `git clone --branch codex/arte-economia-2412 https://github.com/tronkstudios/DRILLVERSE.git`.
2. Abre una copia de `parcelas-studio/DRILLVERSE-Parcelas.rbxl` en [Roblox Studio](https://create.roblox.com/) y pulsa **Play**. La plaza y los modelos ya están en el archivo. Para oír las 32 pistas de desarrollo sigue la [guía del banco de sonido](recursos/sonidos/README.md).
3. Elige **Picar** o apunta a una piedra del comienzo. Sigue la guía de Bujía hasta vender la primera carga. Con las monedas del encargo y la venta puedes comprar el primer taladro de mano.
4. En los puestos de la plaza, abre una geoda con un vale o monedas del juego. Comprueba los porcentajes antes de elegir **Taladrar**. Hay un vale gratuito cada 20 horas y otro por cada 15 minutos de juego.
5. Los ayudantes de la mina cargan sus mochilas, van al puesto y regresan. Las ventas se abonan al entregar la carga. El primer robot especial disponible puede trabajar en la mina mientras sigues controlando tu avatar.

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

## Geodas y recompensas

En una tirada normal con un robot especial disponible, hay un 32 % de turbo, un 30 % de minerales extra, un 37 % de minirrobot y un 1 % de robot especial. Sin candidato especial, el minirrobot pasa al 38 %. Las garantías de rareza alteran ese reparto. El panel calcula los porcentajes para la región y el progreso de cada jugador.

## Verificar la entrega

Desde la raíz del repositorio, con el ejecutable de Luau en el PATH y Python 3.14 o Python 3.10–3.13 con `zstandard` instalado, ejecuta las comprobaciones de Parcelas.

```sh
python parcelas-studio/tests/verificar.py
python parcelas-studio/tests/probar.py
rojo build parcelas-studio/default.project.json -o parcelas-solo-scripts.rbxl
```

- El verificador compara el nombre, ubicación, clase y contenido de los scripts del archivo completo con los de `src/`. Acepta las diferencias de fin de línea entre sistemas.
- Las pruebas locales cubren geodas, ayudantes, mochilas, ventas, precios y avisos. Se ejecutan sin conectarse a una partida.
- El archivo de salida de Rojo sirve para comprobar que compila. Para jugar se necesita el lugar completo del primer enlace.
- El servidor de prueba local de Studio con `PlaceId == 0` mantiene los datos de esa sesión aislados. No se ha realizado una prueba de compras, persistencia de producción o carga con varios jugadores. Las pruebas de móvil y consola se han hecho con los simuladores de Studio.

## Rojo y MCP

- Instala [Rojo 7.7.1](https://github.com/rojo-rbx/rojo/releases/tag/v7.7.1) para tu sistema y su plugin (`rojo plugin install` si falta).
- Desde la raíz del repositorio: `rojo serve parcelas-studio/default.project.json --address 127.0.0.1 --port 34872`.
- En **una copia de trabajo de Parcelas**, detén Play, pulsa Plugins → Rojo → Connect, usa 127.0.0.1:34872. Comprueba que se llama DRILLVERSE-Parcelas y revisa los cambios. Cancela si propone borrar o modificar elementos inesperados. Guarda la copia y desconecta al terminar.
- El proyecto Rojo solo administra scripts. Conserva los demás objetos del archivo original. Los builds de este proyecto contienen solo scripts: **no los abras para jugar**. No conectes el proyecto raíz `default.project.json` ni `world.project.json` a Parcelas.
- En Studio, Assistant → Settings → MCP Servers → Enable Studio as MCP server. Usa Quick Connect para tu cliente. La configuración de Claude Code en `.mcp.json` corresponde a Windows y usa el servidor oficial local; en otros sistemas sigue la [documentación de Roblox](https://create.roblox.com/docs/studio/mcp). No compartas tokens ni ajustes de cuenta. Pide a la IA identificar el archivo correcto antes de editarlo.

## Archivos de esta versión

- El lugar completo incluye 292 scripts activos que corresponden a `src/` y 33 scripts de respaldo anteriores.
- La huella SHA-256 del lugar jugable es `5938544820797afaac36ceb9eb7073fb18ce684f69f26e1be026132903250d96`.
- [Acabados del mapa](../maps/AcabadosParcelas.luau) contiene la receta de Studio para la decoración y los materiales. El archivo jugable ya los incluye. Para comparar, usa una copia detenida en Edit y selecciona la acción de revisión al inicio del script.
- Las carpetas de referencia y los modelos extraídos del respaldo corresponden a la recuperación original. El código de juego vigente se encuentra en `src/`.

Los puestos conservan sus posiciones. Los rótulos de la plaza incorporan esmalte y medallones de oficio, la losa de llegada lleva una espiral dorada y los adornos navideños se guardan por separado.

Las cabeceras, los diales y los botones del taller, los robots y el inventario comparten el acabado de esmalte. La guía recoloca sus avisos cuando hay otros controles cerca. En móvil aparecen **Abrir taller** y **Vender ahora** al llegar desde el menú.
