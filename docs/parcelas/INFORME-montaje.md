# Modo parcelas montado en Studio (20-12-2026, 00:40)

Copia aislada: `parcelas-studio/Parcelas-Studio.rbxl` (código en `studio/src`). No toca qa-clasica ni el place de josemi. Sin publicar y sin commits.

## Hecho
- `parcelas.diff` entra limpio sobre la qa-clasica actual (con los arreglos del HUD).
- Horneado en Studio: 12 parcelas, 20 rocas nuevas en cada una de las parcelas 1 a 4, dos puestos de VENDER por parcela, tablones y placas.

## Fallos encontrados y corregidos (cambios-mapa.diff)
1. `BosqueBuilder` no cargaba en modo parcelas (pedía el mapa aparte de la Pradera). Eso paraba el gachapón y el decorado de Navidad.
2. El horno no encontraba las parcelas 1 a 4: el portal guardado no lleva el atributo «Zona».
3. El gachapón no cabía detrás del abeto. Ahora son 3 máquinas delante del abeto, de cara a la aparición, con los faroles algo más abiertos.
4. Los robots se iban a la mina privada del valle antiguo. En modo parcelas ya no se reparte mina privada.
5. Los robots caían encima del decorado o al vacío (Islas Flotantes). Ahora solo se ponen donde el suelo está llano y libre (`Parcelas.robotSpots`), y pican un montoncito de mineral.

## Probado jugando en Studio (PC, perfil nuevo, órdenes reales al servidor)
- Parcela 1: 7 rocas hasta llenar la mochila en 31 s (3,8 s por roca, 0,6 s de paseo entre rocas) y venta por 166 monedas.
- Los robots trabajan al fondo en las parcelas 1 a 11; en la 1, la roca más cercana queda a 17 studs.
- Botas: de 30 a 42 en 6 niveles. Piden ir comprando taladros, 2 niveles por taladro.
- Viajes: HUB, TALADROS, Caja Fuerte y parcelas 1, 2, 3, 4, 5, 7, 10 y 11. Las cerradas no dejan entrar.
- Gachapón: tirada con vale y con monedas.

## Sin probar
- Nada visual en Studio: con la pantalla del PC apagada no dibuja, así que no hay capturas, ni móvil simulado (fila Botas), ni FPS. Las fotos 03 a 06 son vistas previas dibujadas con las piezas del mapa guardado, no capturas.
- Los clics y el dedo, la guía de Bujía en pantalla, la parcela 12, móvil real, mando, dos jugadores y guardado real.

## Para decidir o vigilar
- Balance: el paseo real entre rocas (0,6 s) es menor que los 2,5 s con que se calibró. El camino al puesto salió en 14,8 s, pero lo andaba un script con rodeos: no sirve como medida.
- Distancia de la llegada al puesto más cercano: de 16 studs (parcela 2) a 105 (parcela 7).
- La primera mejora de Potencia cuesta 1 moneda (`qa_saldo` falla por eso).
- Aparece un aviso en consola: el cliente de Navidad espera más de 5 s a su carpeta. La carpeta acaba llegando.

## Pruebas sin Studio
- Bien: `qa_parcelas` 7, `guia_bujia_parcelas` 35, `hud_solapes` 260, robots 10, Caja Fuerte 12.
- Fallan porque esperan el modo de antes: `qa_cantera`, 2 casos de `qa_combate_ninos`, `qa_saldo` (precio nuevo), 1 caso de `tiendas_ui` (falta juntar la línea del HUD) y `audio_cliente` (no carga el módulo Parcelas). `qa_tutorial` ya fallaba.
- Bóveda: no consultada; el diseño venía decidido en parcelas-farmeo/INFORME.md.
