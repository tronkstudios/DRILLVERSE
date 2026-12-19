# 10 ideas de juegos de atrapar y criar animales en Roblox, aplicadas a DRILLVERSE

19-12-2026. Investigación en la web, sin jugar a ninguno de estos juegos y sin abrir Studio. Las fuentes son guías, wikis de fans y notas de los propios estudios, así que los detalles de cada juego pueden haber cambiado con sus actualizaciones. Lo que digo de DRILLVERSE sale de leer `qa-clasica/studio/src`.

Juegos mirados: **Catch and Tame** y **Raise Animals** (atrapar con lazo y domar), **Pet Simulator 99** (huevos y rarezas), **Fisch** (pescar, que es «atrapar» con minijuego y bestiario), **Adopt Me** (cuidar mascotas, juego muy de niños pequeños), **Bee Swarm Simulator** (abejas que te siguen y misiones de NPC) y **Steal an Egg** (índice con premio).

Todas las ideas respetan las reglas del proyecto: nada se vende como suerte, nada se pierde por faltar y el servidor decide premios y probabilidades.

---

## Interfaz y HUD

### 1. Lo que necesita algo se marca encima de su cabeza, no en un panel

**Qué hacen:** Adopt Me movió las necesidades de la mascota a un icono encima de su cabeza, y así quitó paneles de la pantalla ([Uplift Games](https://www.playadopt.me/news/pet-needs-revamp)).

**En DRILLVERSE:** los NPC con encargo ya tienen una marca encima, pero es el carácter «!» (`server/Services/QuestNpcs.lua:782`), y las vetas usan «?» (`VeinService.lua:114`). La propuesta es un mismo cartel en tres colores: amarillo con «!» (hay encargo), azul con reloj (en curso) y verde con visto bueno (listo para cobrar). Lo mismo valdría para un robot con la mochila llena. Iconos en `03_atlas6_hud_que_falta.md`, celdas 6 a 8.

### 2. Colores vivos solo para lo importante, y cada botón con su dibujo

**Qué hacen:** la guía de Roblox recomienda reservar los colores llamativos para los botones y textos clave ([UI y UX, Roblox](https://create.roblox.com/docs/production/game-design/ui-ux-design)). En los foros de simuladores se repite el consejo de dar a Tienda y a Renacer colores distintos para que no se confundan, y de ordenar los filtros de rareza en su orden de degradado ([DevForum](https://devforum.roblox.com/t/feedback-on-my-simulator-ui/1553479)).

**En DRILLVERSE:** Misiones y Legado comparten la estrella (`Icons.lua:86`). Hay que darles icono propio (portapapeles y casco con flecha circular) y, en listas de robots o minerales, ordenar siempre de común a mítico con los colores de `Config/Minerals.lua`. Iconos en `03`, celdas 0 y 1.

---

## Iconos y tiendas

### 3. Que la herramienta enseñe qué rareza alcanza

**Qué hacen:** en Catch and Tame cada lazo atrapa hasta una rareza (básico para común y poco común, mejorado para raro…), y para los divinos hace falta uno especial ([Earnaldo](https://earnaldo.com/blog/catch-and-tame-beginner-guide), [Pro Game Guides](https://progameguides.com/roblox/how-to-get-all-divine-pets-in-catch-and-tame/)). En Raise Animals el lazo tiene alcance y potencia como estadísticas ([Pro Game Guides](https://progameguides.com/roblox/roblox-raise-animals-lasso-tier-list/)).

**En DRILLVERSE:** el taladro ya hace ese papel: cada zona pide una potencia (`Config/Fields.lua`, `requiredPower`). Lo que falta es que se vea: en la tarjeta de cada taladro de la tienda, poner la insignia de la zona que abre (`05_atlas8_zonas.md`), y en la roca que aún no puedes picar, la insignia del taladro que necesitas. Un niño entiende «con este llego al volcán» antes que «potencia 850».

### 4. Las probabilidades, a la vista y con dibujos

**Qué hacen:** las guías de Pet Simulator listan la probabilidad de cada mascota de cada huevo ([Pro Game Guides, Pet Simulator X](https://progameguides.com/roblox/all-pets-and-eggs-in-roblox-pet-simulator-x/), [Propel, Pet Simulator 99](https://www.propelrc.com/all-eggs-in-pet-simulator-99/)).

**En DRILLVERSE:** las cápsulas se abren con vales que se ganan jugando, y el texto de probabilidades ya se calcula (`Config/Enganche.lua:89-91`). La mejora es enseñarlo con las piedras de rareza de `04_atlas7_robots_rareza.md` en vez de solo texto, y que cada cápsula tenga su propio dibujo (`06_atlas9_premios_coleccion.md`, celdas 0 a 2). Si algún día una cápsula se pudiera comprar con Robux, esto deja de ser opcional: lo exigen las normas de Roblox para objetos aleatorios de pago, y además el proyecto no los quiere.

---

## Avisos

### 5. El tablero de tareas que guarda las del día, con aspecto de evento

**Qué hacen:** el tablero de tareas de Adopt Me da una tarea al día, guarda hasta siete sin perderlas y cambia de aspecto con cada evento ([ayuda de Adopt Me](https://upliftgames.helpshift.com/hc/en/3-adopt-me/faq/83-what-is-the-task-board-for)).

**En DRILLVERSE:** las misiones diarias y el calendario ya no se pierden por faltar (`Config/Enganche.lua`, cabecera). Se puede llevar más lejos: que el aviso de «tienes misiones nuevas» se acumule en un solo aviso con un contador en vez de varios, y que en Navidad el panel lleve nieve y el gorro (`06`, celda 4) sin cambiar las reglas.

---

## Premios

### 6. Una celebración especial solo para lo rarísimo

**Qué hacen:** Pet Simulator 99 tiene una animación de eclosión propia para su rareza más alta ([Sportskeeda](https://sportskeeda.com/roblox-news/pet-simulator-99-how-hatch-gargantuan-pet-winter-world)); las rarezas normales salen con la animación de siempre.

**En DRILLVERSE:** ya existe la revelación por rareza (`RevealController.lua`, sonidos `reveal_1` a `reveal_5`) y el aviso a todo el servidor desde la rareza 5 (`Treasures.ANNOUNCE`). Lo que propongo es escalonar la fiesta con las formas blancas de `07_atlas10_celebracion.md`: común solo un destello, raro con anillo, épico con rayos, legendario con rayos dorados y confeti, y la Estrella enterrada (1 entre 25.000) con pantalla propia. Si todo celebra igual de fuerte, lo raro deja de sentirse raro.

### 7. La variante brillante tiene que verse y oírse distinta

**Qué hacen:** en Fisch la versión brillante de un pez secreto tiene sonido y aspecto propios, y por eso se reconoce al instante ([Dot Esports](https://dotesports.com/roblox/news/all-secret-fish-in-fisch)).

**En DRILLVERSE:** hay minerales brillantes (`brillante` en `Minerales5.png`) y robots con mutación Dorado (×2) y Arcoíris (×5) (`Config/Miners.lua`). Cada uno debería tener su marca (`04`, celdas 6 y 7) y su sonido corto propio, distinto del de rareza, para que el niño note «¡este es especial!» aunque sea común.

---

## Sonido

### 8. Que el sonido avise antes de enseñar

**Qué hacen:** en Fisch, el sonido cuando pica un pez depende de la rareza de lo que vas a sacar, antes de verlo ([wiki de Roblox](https://roblox.fandom.com/wiki/Fisching/Fisch)). Es la anticipación lo que engancha.

**En DRILLVERSE:** el sonido ya está muy trabajado (crujidos por etapa, notas que suben con la racha en `SoundController.lua:373-396`), pero el aviso de rareza llega después de romper la roca. Propuesta: cuando el servidor sabe que la roca trae un tesoro, que mande ya la rareza y el último crujido suene más brillante (un tintineo encima del crujido). El servidor sigue decidiendo; el cliente solo elige qué sonido poner.

---

## Jugabilidad y colección

### 9. Un álbum con premio por cada hallazgo nuevo

**Qué hacen:** en Fisch el bestiario apunta cada pez y completarlo da premios (al 70 % se abre la compra de una caña y al 100 % un objeto especial) ([VCGamers](https://www.vcgamers.com/news/en/?p=229056), [Destructoid](https://www.destructoid.com/fisch-roblox-beginners-guide/)). En Steal an Egg cada entrada nueva del índice se cobra una vez con un botón ([AllThings.How](https://allthings.how/steal-an-egg-how-to-get-rewards-from-the-pet-index/)).

**En DRILLVERSE:** el servidor ya guarda los raros encontrados (`data.album`, `GameService.lua:322`) y existe el icono `album`, pero en el cliente no he encontrado ningún panel que lo enseñe. Es la idea que más jugabilidad añade con lo que ya hay: una página por región, siluetas de lo que falta (`06`, celdas 6 y 7), medalla al completar un tercio, dos tercios y entero (`06`, celdas 8 a 10), y un premio pequeño de tuercas o vales por cada entrada nueva. Para niños de 5 años funciona como un álbum de cromos.

### 10. Un minijuego de un toque para lo raro, que nunca castiga

**Qué hacen:** en Catch and Tame, tras echar el lazo, se toca la pantalla hasta llenar una barra ([Earnaldo](https://earnaldo.com/blog/catch-and-tame-beginner-guide)). En Fisch hay que mantener una barra dentro de una zona que se mueve ([wiki de Roblox](https://roblox.fandom.com/wiki/Fisching/Fisch)). En Raise Animals, chocar contra un obstáculo reinicia todo el progreso de la doma ([AllThings.How](https://allthings.how/how-to-catch-and-tame-animals-in-raise-animals-roblox)).

**En DRILLVERSE:** solo para las rocas con tesoro, un «¡extrae!» de 2 o 3 segundos tocando rápido para llenar la barra, con el botón grande `tap` que ya existe. Con dos condiciones para niños pequeños: no se puede fallar (si paras, la barra espera; nunca baja a cero como en Raise Animals) y se puede saltar con «menos movimiento». El combate ya tiene algo parecido («¡MACHACA!», `client/Combat/Clash.lua:773`), así que se puede reutilizar.

---

## Lo que descarté y por qué

- **Criar y cruzar animales (Catch and Tame):** da mucho juego, pero para niños de 5 años la combinación de padres, mutaciones y tiempos de espera es demasiado. DRILLVERSE ya tiene la fusión de mechas como versión sencilla.
- **Gacha de herramientas (Raise Animals mejora el lazo tirando en una tienda de gacha):** choca con la regla de no vender suerte ni mejoras al azar.
- **Mascotas que te siguen (Bee Swarm):** ya está, los robots te acompañan (`follow`).

## Fuentes

- Catch and Tame: [Earnaldo, guía de inicio](https://earnaldo.com/blog/catch-and-tame-beginner-guide) · [Pro Game Guides, mascotas divinas](https://progameguides.com/roblox/how-to-get-all-divine-pets-in-catch-and-tame/) · [Blox Informer](https://bloxinformer.com/wikis/catch-and-tame/)
- Raise Animals: [AllThings.How](https://allthings.how/how-to-catch-and-tame-animals-in-raise-animals-roblox) · [Pro Game Guides, lazos](https://progameguides.com/roblox/roblox-raise-animals-lasso-tier-list/)
- Pet Simulator: [Sportskeeda, Gargantuan](https://sportskeeda.com/roblox-news/pet-simulator-99-how-hatch-gargantuan-pet-winter-world) · [Propel, huevos de PS99](https://www.propelrc.com/all-eggs-in-pet-simulator-99/) · [Pro Game Guides, Pet Simulator X](https://progameguides.com/roblox/all-pets-and-eggs-in-roblox-pet-simulator-x/)
- Fisch: [wiki de Roblox](https://roblox.fandom.com/wiki/Fisching/Fisch) · [Dot Esports](https://dotesports.com/roblox/news/all-secret-fish-in-fisch) · [Destructoid](https://www.destructoid.com/fisch-roblox-beginners-guide/) · [VCGamers](https://www.vcgamers.com/news/en/?p=229056) · [DevForum, Creator Spotlight](https://devforum.roblox.com/t/creator-spotlight-woozynate-makes-a-splash-with-fisch/3269481)
- Adopt Me: [nota de necesidades](https://www.playadopt.me/news/pet-needs-revamp) · [ayuda del tablero de tareas](https://upliftgames.helpshift.com/hc/en/3-adopt-me/faq/83-what-is-the-task-board-for)
- Bee Swarm Simulator: [wiki, abejas](https://bee-swarm-simulator.fandom.com/wiki/Bees)
- Steal an Egg: [AllThings.How, índice](https://allthings.how/steal-an-egg-how-to-get-rewards-from-the-pet-index/)
- Roblox: [UI y UX](https://create.roblox.com/docs/production/game-design/ui-ux-design) · [9-slice](https://create.roblox.com/docs/ui/9-slice) · [DevForum, interfaz de simulador](https://devforum.roblox.com/t/feedback-on-my-simulator-ui/1553479)
- ChatGPT y transparencia: [ayuda de OpenAI](https://help.openai.com/en/articles/11084440-image-generation-in-chatgpt) · [comunidad de OpenAI](https://community.openai.com/t/having-trouble-getting-transparent-backgrounds-in-chatgpt-images/1380143)
