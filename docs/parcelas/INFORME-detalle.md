# Más detalle en el mapa (20-12) — puertas, Cantera Vieja, puestos de VENDER y minerales

Encargo de josemi: «más definición, como el taladro» en los puntos de venta, el cartel de Playa de
Coral, la Cantera Vieja (casas como 4 cuadrados mal puestos) y los minerales («quiero que sea todo
mineral, no pongas cubo»).

Hecho solo en archivos, sobre `parcelas-studio\studio\src` (copia del hilo del mapa, leída sin
tocarla). Sin Studio, sin commits y sin publicar. No toca ninguno de los archivos del hilo del mapa.

## Qué cambia

| Qué | Antes | Ahora | Archivo |
|---|---|---|---|
| Minerales (las 60 rocas) | cubo o losa de piedra gris con el mineral encima | montón hecho solo de trozos del propio mineral (núcleo + corona de trozos + piezas de la forma del mineral); los detalles del dibujo (vetas, grietas, musgo, nieve, motas) van como trozos de otro color. Sin piedra | `shared/Models.lua` (rock), `shared/MineralLooks.lua` (fill, palette, chunk) |
| Iconos 3D de la mochila | la gema sobre un pedestal cuadrado | la gema sobre dos trozos de su mineral | `shared/MineralModels.lua` |
| Puerta de Playa de Coral | marco de bloques y un tablero plano azul | columnas de piedra de arrecife con coral que trepa, abanicos, conchas y estrellas, dintel de madera de barco con clavos, cuerdas, salvavidas, ancla y gaviota; cartel colgante con marco | `server/Services/MapGates.lua` (T.coral) |
| Puerta de Cantera Vieja | marco de bloques y un tablero plano naranja | columnas de sillares, andamio con cruces, faroles, cajas de dinamita, dintel con franjas de aviso, polea con cubo, clave con picos cruzados; cartel colgante con marco | `MapGates.lua` (T.quarry) |
| Casa de Cantera Vieja | 4 cajas | caseta de obra: base de bloques, chapa ondulada, esquinas, tejado con canalón, puerta con escalones y barandilla, ventanas con barrotes, aire acondicionado, cartel OFICINA DE OBRA, banco con cascos | `server/Services/MapThemes.lua` (caseta) |
| Graderío y bloques de la cantera | escalones lisos y cubos sueltos | gradas de sillares con huecos, sillares sueltos, pico y escalera; palés con sillares atados | `MapThemes.lua` (graderio, sillares) |
| Puesto de VENDER de las parcelas | mostrador, 4 palos y un toldo | tarima, mostrador con cajones, postes, estante con tarros, toldo de 3 tramos con flecos y borde dorado, cartel VENDER con marco y cadenas, moneda, balanza, saco de monedas, caja de oro y farol. Mismo sitio, mismo botón y mismas medidas de suelo | `server/Services/MineStalls.lua` |

Piezas: puerta de Coral 51 → 176, puerta de Cantera 60 → 157, puesto 27 → 144. Las rocas bajan
de 8,3 a 7,7 piezas de media (17 partículas/s en la zona peor, igual que antes).

## Fotos (vista previa sin Studio)

`fotos/`: 1 y 2 puertas (antes/ahora), 3 caseta y graderío, 4 puesto de VENDER, 5 y 5b minerales
de común a legendario (antes/ahora), 6 las 60 rocas, 7 iconos de la mochila. Son dibujos hechos con el
código real sobre un Roblox simulado: la luz es inventada, los textos de los carteles no salen y las
piezas talladas del GemKit de las puertas salen como cajas. En Studio se verá mejor, no peor.

## Pruebas hechas (en la nube)

- `py tests/luau/minerales_aspecto.py`: OK (escalera de rareza de las 60 rocas e iconos, presupuesto
  de piezas y partículas). Necesitaba `Config/Parcelas` en su lista de módulos (Fields lo pide).
- `py tests/luau/detalle_horno.py` (nueva): monta un mapa de juguete como el guardado y corre el
  horneado dos veces: 13 de 13 comprobaciones bien (puertas cambiadas y marcos viejos fuera, barrera
  y placa a la nueva altura, Playa de Coral en su sitio movido, piezas viejas de la cantera fuera,
  puestos de las parcelas cambiados con su botón y los del Bosque sin tocar, rocas rehechas con su
  vida, valor, sitio y barra; la segunda pasada no duplica nada).
- `py tools/detalle/vista_detalle.py SALIDA --antes OTRA_studio_src`: dibuja las fotos.
- El diff entra limpio sobre la copia actual de `parcelas-studio` (comprobado el 20-12 a las 02:00 de Madrid).

Sin probar todavía (solo se puede en Studio): verlo en Play y en móvil, picar las rocas nuevas
(barra de vida, desgaste, robots), rendimiento real y que nada flote o se meta en el suelo.

## Instalar (lo hace el hilo del mapa, en su copia)

1. Copiar `studio/src/...`, `tests/...` y `tools/...` de esta carpeta encima de `parcelas-studio`
   (o aplicar `detalle.diff`). Los .lua van con LF, como los de la copia; los .py con CRLF.
2. En Studio, modo edición: `print(table.concat(require(game.ServerScriptService.Server.Services.DetalleHorno).run(), "\n"))`.
   Rehace lo ya guardado en `Workspace.Map`: puertas de Playa y Cantera, caseta/graderío/sillares,
   puestos PuestoMina de las parcelas y las rocas guardadas. Se puede repetir. No toca
   `ServerStorage.Copia_mapa_v10` ni los puestos de las minas del Bosque.
3. Play: mirar las dos puertas, la cantera, un puesto de VENDER y picar rocas de varias rarezas.
   Si algo no gusta, `antes/` tiene los archivos de antes.

## Queda para otra vez

- Las demás puertas antiguas (Cueva de Cristal, Mina Abandonada, Gruta Helada, Volcán, Ruinas,
  Islas, Chatarrería, Tormenta) siguen con el marco plano de `ZoneGates`.
- Los puestos de venta del campamento (hub) no se han tocado.
- No he consultado la bóveda de Obsidian en este encargo.
