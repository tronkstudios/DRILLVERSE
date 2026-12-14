# Drillverse

Juego incremental de Roblox: taladra rocas en los campos del mapa, vende los
minerales, compra mejores taladros y contrata mineros AFK que te siguen y pican solos.

## Contenido actual

- Mapa con plaza central (tiendas de Taladros, Mineros y Vender) y 5 campos alrededor:
  Pradera Pedrusca, Cueva de Cristal, Volcán Burbujeante, Cráter Lunar y Grieta Cósmica.
- 6 taladros: Pico de madera, Taladro de mano, Taladro eléctrico, Perforadora, Taladro láser y Brazo de Mecha.
- Mejoras: Potencia, Velocidad, Mochila y Suerte.
- Mineros AFK (Minibot, Topo Mecánico, Dron Perforador, Mini Excavadora y Mecha Dorado de Robux), con mejoras.
- Renacimiento con Núcleos (+10 % de monedas cada uno).
- Robux: Mecha Dorado (producto) y pase x2 monedas. Pon los IDs en `src/shared/Config/Products.lua`.

Todos los modelos están hechos con piezas desde código (`src/shared/Models.lua`), así que se pueden
sustituir más adelante por modelos de verdad sin tocar la lógica.

## Cómo probarlo

Sin Rojo: abre `Drillverse.rbxlx` en Roblox Studio y dale a Play. Si cambias algo en `src/`, cierra el lugar y
vuelve a generarlo con `powershell -ExecutionPolicy Bypass -File tools\construir_lugar.ps1` (sobrescribe el .rbxlx).

Con Rojo: `rojo serve` en esta carpeta, conecta el plugin de Rojo en Studio y dale a Play.
Para guardar el progreso en Studio: Game Settings > Security > Enable Studio Access to API Services.

## Dónde equilibrar

`src/shared/Config/` (taladros, campos, mejoras, mineros) y `src/shared/Formulas.lua`.
