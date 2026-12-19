# Robots: tienda nueva y robots en las minas (19-12-2026)

Hecho en archivos de qa-clasica, sin Studio, sin commits ni publicar. Se deshace con
`docs/robots-tienda/robots_tienda_2026-12-19.diff` (al revés) o copiando `antes/` de
/mnt/project-files/robots-tienda/.

## Qué fallaba
- Sin la parcela «Mi mina» los robots no aparecían ni trabajaban (MinerService salía sin hacer nada).
- En la tienda solo el robot común de cada zona se compraba con monedas; el raro y el épico salían con
  candado y «Abre la zona N» aunque la zona estuviera abierta (eran de misiones).
- Mejorar costaba tuercas, que casi no se ganan.

## Qué cambia
- **Los 3 robots de cada zona se compran con monedas** (común x1, raro x3, épico x8 del precio
  base). Legendarios y míticos siguen saliendo de misiones y cajas. `Config/Miners.lua`, `Formulas.minerPrice`.
- **Mejorar con monedas** en la tienda (`RobotWork.upgradeCost`: la mitad del valor del robot y +35 %
  por nivel). El Inventario sigue mejorando con tuercas (no lo he tocado).
- **Los robots trabajan en las minas de las zonas abiertas** (en la boca de las minas de cada zona,
  o junto a la zona si es una de cuadrado) y lo que pican va a la Caja Fuerte. Si la Caja está llena,
  paran. Cada robot se puede mandar a cualquier mina abierta o llevar contigo. Queda preparado el sitio
  `"privada"` para las minas privadas del plan (`RobotWork.PRIVATE`). `data.robotMine` es opcional:
  las partidas viejas siguen igual.
- **Tienda nueva para peques** (`RobotShop.lua`):
  - ROBOTS: tarjeta con un solo botón. Si no lo tienes, COMPRAR (verde, con el precio). Si lo tienes,
    MEJORAR (naranja). Gris con «Faltan N» si no llega, y tiembla al tocarlo. La ficha dice dónde
    trabaja con flechas `[<] Contigo / Pradera Pedrusca [>]`. Sin sitio, el botón compra «+1 SITIO».
  - MINAS: robots trabajando (x de y), botón «+1 SITIO», los que te acompañan, aviso de Caja Fuerte
    llena y cada mina con sus robots y monedas por minuto.
  - Versión de móvil propia, como la de taladros.
- `Enganche.mineRate` usa la misma cuenta que los robots de verdad (`shared/RobotWork.lua`).

## Pruebas (sin Studio)
- `tests/luau/qa_robots.luau` (nueva): 10 casos, todos bien (sin parcela aparecen y depositan, ritmo,
  Caja llena, compra de los 3, mejora con monedas, dónde trabaja, tope de acompañantes, almacén,
  RobotState/State, peticiones con basura).
- `qa_correr.py` entero: igual que antes; solo falla `qa_tutorial` (ya fallaba antes de tocar nada).
- `tiendas_ui.py`: 391 bien, 0 mal. La parte de robots está reescrita: PC y 4 móviles, sin solapes,
  botones de 44 px, textos de 11 px o más, y cada botón pide lo que toca.
- Economía (`tools/economia/partida.py`, 6 partidas, 4 h): el ritmo de zonas casi no cambia (medio llega a
  la zona 5 en 44,8 min, antes 46,8). Lo que ganan los robots sube del 0-2 % al 2-6 %. La simulación no
  compra raros/épicos ni mejora, así que en juego real será algo más; el plan pide un 10-20 %.

## Falta o decide josemi
- Probarlo jugando en Studio: dónde se colocan los robots en la boca de cada mina no se ha visto.
- ¿Quitar las tuercas para mejorar robots en el Inventario o dejar las dos formas?
- El botón «Mi mina» del HUD y el aviso «ya trabaja en tu mina» al comprar siguen como estaban
  (HudController/GameService son de otros hilos).
- Bóveda: no he consultado notas; seguí el plan de regiones §5 y el estilo de las tiendas que ya hay (UiKit).
