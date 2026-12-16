# Versiones de Drillverse

Cada miniversión (v0.1.N) es una pieza integrada y probada en Play. Con todo lo planeado
dentro será la v0.2; la v1.0 será la que se lance al público.

## Próxima: funciones para que la gente vuelva (sin probar en Play)
- Premio diario con racha de 7 días (el séptimo trae caja) y tres misiones del día con premio extra por hacerlas todas.
- Panel «Top»: los del servidor, los mejores de la semana y los de siempre.
- Comercio de robots, monedas y tuercas entre jugadores del mismo servidor, con «Listo» de los dos y cuenta atrás.
- Códigos promocionales y premio por unirse al grupo de TronkStudios (falta poner el ID del grupo).
- Cuatro eventos de servidor y cuatro jefes cooperativos, apagados para el lanzamiento (`Config/Events.lua`).
- Detalles: `docs/RETENCION.md`.

## v0.1.9: valle de las minas privadas
- Las ocho minas están ahora en un valle con relieve: cada una es una boca excavada en la roca, con entibado, raíles, vagoneta y montones de mineral, y un patio llano delante.
- El cartel del dueño cuelga de cadenas en la entrada y «Mejorar mina» es un puesto de madera con su yunque. Camino de tierra, faroles, vallas, bosque y playa alrededor.
- Los islotes del mar usan la paleta natural.
- Verificador de mapa (`MapCheck`): busca objetos solapados, piezas flotando y piezas hundidas. Encontró y se corrigieron 937 piezas sueltas, sobre todo en las Islas Flotantes, tejadillos, faroles, bancos y vallas.
- Las plantas solo se colocan donde hay sitio libre.
- Solapes: 0 · Flotantes: 0 · Excepciones: 131 (nubes, nubarrones y bases de las Islas Flotantes, que flotan a propósito).

## v0.1.8: misiones, robots y encargos
- Catorce personajes con misiones: la Jefa Bujía y Chispa en la plaza y uno en cada zona. Dan monedas, tuercas, robots y cajas.
- Los robots tienen rareza y función, se guardan en un almacén y suben de nivel con tuercas. Al conseguir uno sale girando en pantalla.
- Los tablones de encargos enseñan el encargo exacto, el nivel, el progreso y el premio. Son siempre los mismos tres y cada nivel pide más y paga más.
- Paneles «Misiones» y «Mis robots»; el de la zona ocupa menos. Los robots que te siguen pelean a tu lado.
- Sin comprobar todavía: misiones a partir de la cuarta de la Jefa Bujía, las de Chispa y las de cada zona, robots legendarios y míticos por misión, móvil y mando.

## v0.1.7: combate
- Las zonas tiemblan al picar (todas menos la Pradera y las Islas Flotantes) y, al llenarse la barra, brotan enemigos con su tema.
- Se ataca con clic o F, se esquiva con Q y cada taladro tiene su habilidad con R.
- Si golpeáis a la vez hay choque de taladros: se machaca la tecla para ganarlo, con cámara de lado, sin paneles y sin rocas tapando.
- Los robots que te siguen te ayudan. El PvP es opcional y empieza apagado.
- Sin comprobar todavía: PvP, robots peleando, daño de cada habilidad, móvil y mando.

## v0.1.6: intro de LDF y Tronkstudios
- Al entrar sale el logo de LDF y luego un taladro cruza la pantalla tallando el de Tronkstudios, con destello final.
- Se salta con cualquier tecla, clic, toque o el botón «Saltar».
- Pendiente: los logos son de texto y faltan sus sonidos hasta subir a Roblox `assets/intro` y `assets/sounds/intro_*.ogg`.

## v0.1.5: carretillas
- Carretillas en la plaza y junto a las puertas de las zonas (menos en Islas Flotantes): se cogen con E y corres 2,2 veces más rápido.
- Saltar o sacar el taladro te baja, y la carretilla vuelve a su sitio.

## v0.1.4: mapa natural (muestra) y puertas temáticas
- La superficie ya no es plana: terrazas, bosque, arroyo y caminos entre la plaza y las cuatro primeras zonas.
- La plaza y la Pradera Pedrusca tienen el estilo nuevo; las otras once zonas siguen con el de antes.
- Cada zona tiene una puerta con su tema: troncos y flores, setas gigantes, coral...
- Fuera los cofres que quedaban a la vista: de momento solo hay uno, escondido junto a la Pradera.

## v0.1.3: golpes, rocas que se rompen y números
- El personaje mueve brazo, tronco y piernas al picar, se acerca solo a la roca y apunta a lo que queda de ella.
- Funciona con los avatares actuales de Roblox (AnimationConstraint) y con los de antes.
- El pico da un golpe por clic; con los taladros basta con mantener pulsado.
- Las rocas se rompen desde arriba en tres etapas, con cascotes.
- Números de daño en rocas y jugadores y de lo conseguido al romper una roca.

## v0.1.2: tienda nueva, efectos y sonidos
- Tienda de taladros con dos pestañas (mejorar y comprar) y los modelos girando en 3D.
- Efectos y sonidos de golpe, rotura, compra, venta y mochila llena.
- El panel de la zona ya no tapa la mochila y la versión se ve en una esquina.
- Pendiente: los sonidos propios (`assets/sounds/*.ogg`) no suenan hasta subirlos a Roblox y poner
  sus IDs en `src/shared/Config/Assets.lua`; mientras tanto suenan los incorporados.

## v0.1.1: taladros en espiral
- Todos los taladros son un guantelete con broca cónica en espiral, sin piezas sueltas; el primero sigue siendo el pico.

## v0.1: mundo y robots
- 12 zonas en 3 regiones, encargos, cofres, álbum, minas privadas y robots que acompañan.
