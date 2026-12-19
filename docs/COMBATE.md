# Combate de taladros a pie

Sistema autocontenido: no modifica `GameService`, `MapService` ni el HUD. Compila y pasa
`luau-lsp analyze` con las definiciones de Roblox, pero **no se ha ejecutado en Studio**.

## Ficheros

| Fichero | Qué hace |
| --- | --- |
| `src/shared/Config/Combat.lua` | Todos los números para equilibrar, aspecto de los enemigos e IDs de sonido |
| `src/shared/CombatFormulas.lua` | Nivel de combate, vida/daño/recompensa de enemigos, reglas del choque |
| `src/shared/EnemyModels.lua` | Enemigo cubo con brazo-taladro, hecho con piezas |
| `src/server/Services/CombatService.lua` | Lógica: enemigos, IA, golpes, choques, temblor, muertes |
| `src/client/Controllers/CombatController.lua` | Entrada de ataque, HUD de temblor, arranca lo demás |
| `src/client/Combat/Clash.lua` | Cámara del choque y quick time |
| `src/client/Combat/Finisher.lua` | Remate: atravesar al enemigo |
| `src/client/Combat/EnemyView.lua` | Cartel de nivel/vida, broca girando, avisos |
| `src/client/Combat/VFX.lua` | Efectos (chispas, taladro de energía, cubos, sacudidas) |

## Integración (4 líneas)

`src/server/init.server.lua`, **después** de `GameService.start()` (necesita `Remotes.Drill` y el mapa):

```lua
local CombatService = require(Services.CombatService)
CombatService.start()
```

`src/client/init.client.lua`:

```lua
local CombatController = require(Controllers.CombatController)
CombatController.start()
```

`default.project.json` no cambia: `src/client/Combat` entra solo como carpeta dentro de `Client`.

Adaptado al mapa versión 10 (12 zonas, 14 taladros). Dependencias del juego base que usa:
`DataService.get`, `GameService.addCoins/sync/notify`, `MapService.fieldAt`, `Fields[id].center`
(Y = suelo) y sus colores `stone`/`accent`, `Formulas.power`, rocas con tag `Rock` y atributos `FieldId`
y `OwnerId` (las de mina privada no cuentan), taladros `Tool` con atributo `DrillId`, y el remote
`Remotes.Drill`. `CombatService.start()` va después de `GameService.start()` y de `MinerService.start()`.

## Cómo se juega

- **Atacar**: `F`, botón `X` del mando, clic o toque sobre un enemigo, o el botón ⚔ (táctil, sale si hay
  un enemigo cerca). Hay que llevar el taladro en la mano.
- **Nivel**: sale de la potencia del taladro: `1 + floor(log(potencia) / log(1.25))`. Cada enemigo
  lleva su nivel encima, coloreado según tu nivel (verde, amarillo, rojo, morado con ☠ = imposible).
- **Golpes normales**: 8 golpes matan a un enemigo de tu nivel. El enemigo avisa en rojo 0,75 s antes
  de golpear; puedes apartarte.
- **Choque**: solo si atacáis a la vez (tu ataque cae en los últimos 0,35 s de su carga o al inicio de
  su golpe).
  - Niveles parecidos: la cámara pasa en 0,6 s a una vista lateral de las dos puntas (morado contra
    verde, destello central) y empieza el quick time de machacar (`E`/espacio/clic, `X`/`A`/`R2`, o tocar
    la pantalla). Con ventaja de nivel cada pulsación empuja más y el enemigo empuja menos.
    Ganas: lo atraviesas. Pierdes: tu taladro revienta y mueres. 7 s sin ganador: empate.
  - Enemigo 8+ niveles por encima: sin cambio de cámara, 2 s de choque, tu taladro se rompe y mueres.
  - Tú 8+ niveles por encima: lo atraviesas al instante.
- **Matar** (con golpes o con quick time) siempre es atravesarlo: cámara lenta, taladro gigante de
  energía, espiral de luz, y el enemigo revienta en cubos de los minerales del campo. Da monedas.
- **Morir** (por lo que sea) rompe el taladro en pedazos. Al reaparecer lo recuperas (lo da `GameService`).
- **Temblor**: cada campo tiene un medidor 0-100 que sube al taladrar sus rocas. Al llenarse hay
  terremoto y salen 2-4 enemigos del suelo. La plaza no es un campo, así que nunca tiembla. Para
  apagar una zona: `Combat.TREMOR.disabledFields = { [1] = true }`. Las minas privadas nunca tiemblan.
  Islas Flotantes (zona 10) viene apagada porque su suelo no es plano; actívala cuando se pruebe.
- Los enemigos solo persiguen a quien ha taladrado o atacado en los últimos 45 s, así que quien está
  AFK con mineros no muere.

## Combo, esquiva, rachas y habilidades

- **Combo**: tres ataques seguidos (menos de 1,1 s entre ellos). El tercero es un golpe fuerte: x2,2 de
  daño, empuja y aturde al enemigo (si no estaba ya atacando).
- **Esquiva**: `Q`, botón `B` del mando o el botón 💨 en móvil. Paso rápido hacia donde te mueves (o
  hacia atrás si estás quieto), 0,4 s sin poder recibir golpes, 1,2 s de recarga.
- **Racha**: cada baja antes de 12 s de la anterior da +10 % de monedas (hasta +50 %). Morir la reinicia.
  Atributo `player:GetAttribute("KillStreak")`.
- **Habilidad del taladro**: `R`, botón `Y` del mando o su botón en pantalla. Cada taladro tiene su color
  de energía (se ve en estocadas, choques y remates) y su habilidad (`Combat.DrillStyles` y `Combat.Abilities`):

| Habilidad | Qué hace | Recarga | Taladros |
| --- | --- | --- | --- |
| 🌋 Golpe Sísmico | Daño en área alrededor (x1,6) y aturde | 7 s | Pico de madera, Rompehielos, Taladro de magma |
| 💥 Embestida | Carga 20 studs en línea (x2,2) | 7 s | Taladro de mano, Perforadora, Barrena del faraón |
| ⚡ Cadena Eléctrica | Rayo que salta hasta a 4 enemigos (x1,6) y los aturde | 8 s | Taladro eléctrico, Taladro de tormenta |
| 🌀 Torbellino | 3 golpes en área (x1,1 cada uno) | 9 s | Taladro marino, Taladro de vapor |
| 🔆 Rayo Perforador | Haz de 60 studs que lo atraviesa todo (x3,2) | 9 s | Taladro de cuarzo, Taladro láser |
| 🌌 Giga Taladro | Taladro gigante que arrasa una línea ancha (x5) | 12 s | Barrena Titán, Barrena Infinita |

  Si se añaden taladros nuevos sin estilo, heredan el del anterior. Las habilidades no provocan choque;
  los enemigos que matan revientan en el sitio (sin cinemática) y dan su recompensa. En PvP pegan x0,6.
- **Para mechas u otros sistemas**: `CombatService.useAbility(player, "Giga", origen?, direccion?, potencia?)`
  lanza cualquier habilidad con una potencia propia, con su daño y sus efectos.

## Combate técnico: guardia, parada y rotura

- **Guardia**: mantener `C`, gatillo izquierdo del mando o el botón 🛡. Quita el 70 % del daño que llega
  de frente; en guardia andas despacio y no puedes atacar.
- **Parada**: si levantas la guardia como mucho 0,22 s antes del golpe, no recibes daño. Un enemigo
  parado queda aturdido 1,4 s; un jugador, 0,9 s sin poder atacar ni cubrirse. Tu siguiente golpe en
  1,6 s es un contraataque fuerte. Hay que soltar la guardia 0,45 s para poder volver a parar.
- **Rotura de guardia**: el tercer golpe del combo rompe la guardia de otro jugador: entra entero y
  le deja 1,6 s sin poder cubrirse.
- Lecturas: golpe rápido gana a quien carga el fuerte, guardia/parada gana al golpe rápido, golpe
  fuerte gana a la guardia, esquiva evita todo, y dos golpes a la vez son choque de taladros.
- Remotes nuevos: `Block` (cliente -> servidor) y `Guard` (servidor -> cliente). Atributo `Blocking`.

## Animaciones propias (`src/client/Combat/Poses.lua`)

Hechas por código, sin assets: fotogramas clave con giros por articulación del cuerpo R15 que se suman
a la animación normal de Roblox (se aplican a `Motor6D.Transform` en `RunService.Stepped`). Se ven en
todos los jugadores. Animaciones: `Thrust`, `Slash`, `Heavy` (los tres golpes del combo), `Dodge`,
`Block`, `Parry`, `Hit`, `Stun`, `Brace` (choque), `Lunge` (embestida y remate), `Slam`, `Point`,
`Whirl` (habilidades). Para pulirlas se retocan los números de la tabla `ANIMS`. Con cuerpos R6 no se
animan (el combate funciona igual).

## PvP

- **Dónde**: solo en el mundo abierto, y solo entre jugadores que tengan el PvP activado (botón PvP).
  En la plaza, las minas privadas y las zonas de farmeo no hay PvP. Quien gestione el mundo abierto
  marca a los jugadores con `player:SetAttribute("OpenWorld", true/false)`, o registra
  `CombatService.pvpZoneCheck = function(player) return ... end`.
- **Reglas**: las mismas que contra enemigos (golpes, combo, guardia, parada, choque, 8+ niveles de
  diferencia = 2 s sin cámara y el débil pierde el taladro). Quien gana atraviesa al otro.
- **Botín**: al morir pierdes parte de tus monedas y se las lleva quien te mata
  (`CombatFormulas.pvpDropFraction`): 10 % a igualdad de nivel, x1,15 por cada nivel que la víctima
  tenga de más (hasta el 30 %) y dividido igual por cada nivel de menos (mínimo 0,5 %). Un nivel 1 que
  mata a un nivel 100 se lleva el 30 %; un nivel 100 que mata a un nivel 1, el 0,5 %. Matar al mismo
  jugador dos veces en 90 s no le quita nada.
- No se puede quitar el PvP hasta 10 s después de pegar o recibir.
- Para mechas y mundo abierto: `CombatService.canPvp(atacante, víctima)`, y
  `CombatService.pvpKill(asesino, víctima, true)` registra una muerte con su botín sin la cinemática de
  atravesar (p. ej. un mecha que mata a alguien a pie). `CombatService.setEnabled(player, false)` mientras
  alguien pilota: no ataca a pie, los enemigos a pie le ignoran y sus robots no ayudan.
- `CombatService.setPvp(player, bool)`, señal `CombatService.PvpKill(asesino, víctima)`, atributo
  `player:GetAttribute("PvP")`, y se guarda `data.pvpKills`.

## Robots acompañantes (opcional)

Si `MinerService` expone estas funciones, se usan solas (si no existen, se ignoran):

- `MinerService.setCombatTarget(player, enemyModel | nil)`: se llama cuando cambia el enemigo que ha
  fijado al jugador (se revisa cada 0,5 s) y con `nil` al perderlo, morir o irse.
- `MinerService.followerDps(player) -> number`: se aplica como daño continuo a ese enemigo. Los robots
  no rematan: lo dejan como mucho al 10 % de vida (`FOLLOWER_MIN_HP`) y el golpe final es del jugador.
- `MinerService.setSpectating(player, true, posicionDelChoque)` al empezar un choque (también en PvP,
  para los dos) y `setSpectating(player, false)` al terminar.

## API del servidor (`CombatService`)

```lua
CombatService.start()
CombatService.spawnEnemy(fieldId, position?, options?) -> Model?   -- dentro de un campo
CombatService.spawnEnemyAt(position, options?) -> Model            -- en cualquier sitio
--   options = { fieldId, level, elite, look = { name, body, accent, size }, reward, target = Player, leash, rise = false }
--   y para el mundo abierto: aggro = distancia de detección, roam = radio de paseo (deambula con pausas),
--   terrain = true (por defecto sin fieldId): sigue el relieve y rodea escalones de más de 6 studs
CombatService.groundAt = function(x, z, yActual) return y end  -- yActual = altura del enemigo; nil = no cambia  -- opcional: altura del suelo barata; si no, raycast cada 0,15 s
CombatService.killEnemy(model, player?)       -- con jugador: remate y recompensa
CombatService.clearEnemies(fieldId?)
CombatService.enemyCount(fieldId?) -> number
CombatService.addTremor(fieldId, cantidad)    -- p. ej. eventos o mineros
CombatService.getTremor(fieldId) -> number
CombatService.triggerQuake(fieldId) -> number -- fuerza un terremoto; devuelve cuántos salen
CombatService.playerLevel(player) -> number
CombatService.setEnabled(player, bool)        -- apágalo mientras el jugador va en mecha

CombatService.EnemyKilled:Connect(function(player, info) end)   -- info = { model, fieldId, level, elite, reward, position }
CombatService.PlayerDefeated:Connect(function(player, enemyModel) end)
CombatService.QuakeStarted:Connect(function(fieldId, cantidad) end)

-- Añadido para el PvE y los Brainbots (19-12-2026, docs/combate-robots/IMPLEMENTACION.md):
CombatService.despawnEnemy(model)             -- lo quita sin premio ni remate (campamento que se duerme)
CombatService.setModifier(function(player, enemyModel?) return { dealt, taken, reach } end)
--   multiplica el daño que haces (dealt) y el que recibes (taken) y suma alcance (reach).
--   Lo usa BrainbotService. Si la función falla o devuelve nil, todo va como siempre.
CombatService.BossPhase:Connect(function(model, fase) end)      -- refuerzos del jefe en PvE
--   options.look.species = "crab" | "crabKing" | "boar" | "bee" | "turtle" | "mole" | "mushroom" | "hen"
--   options.look.plain = true: el nombre se pinta tal cual, sin el sufijo del tipo
--   Tipos nuevos: Exploder (ataque Fuse: explota en área y desaparece sin premio; si lo derribas antes, paga)
--   y Support (se queda atrás y pone escudo a un aliado: -60 % de daño durante 4 s).
--   Combat.MAX_ATTACKERS = 3: los demás rondan hasta que queda una ficha libre (los jefes no cuentan).
--   Atributo BrainbotAbility en el personaje: R lanza esa habilidad en vez de la del taladro.
```

### Piloto eyectado de un mecha

En vez de una IA aparte, que el piloto sea un enemigo de este sistema:

```lua
local CombatFormulas = require(ReplicatedStorage.Shared.CombatFormulas)
CombatService.spawnEnemyAt(posicionDeAterrizaje, {
	level = CombatFormulas.levelForPower(power),
	reward = reward,
	target = jugador,      -- lo persigue siempre (aunque esté "AFK")
	rise = false,          -- aparece ya en pie, sin salir del suelo
	look = { name = "Piloto", body = Color3.fromRGB(200, 60, 60), accent = Color3.fromRGB(255, 220, 90), size = 3.5 },
})
```

## Datos replicados (para HUD u otros sistemas)

- `player:GetAttribute("CombatLevel")`, `"CombatField"` (0 = fuera de campo), `"CombatDisabled"`.
- `ReplicatedStorage.CombatRemotes:GetAttribute("Tremor" .. fieldId)` (0-100).
- Enemigos: modelos en `workspace.CombatEnemies` con tag `DrillEnemy` y atributos `EnemyName`, `Level`,
  `HP`, `MaxHP`, `Elite`, `FieldId`, `State` (`Rising`, `Chase`, `Windup`, `Strike`, `Recover`,
  `Stagger`, `Clash`, `Dying`), `Size`, `Accent`.
- Se incrementa `data.enemiesBeaten` (clasificación de enemigos derrotados) y `data.pvpKills`.

## Sonidos

No lleva audio. Pega IDs en `Combat.Sounds` (`Hit`, `Clash`, `Finisher`, `Shatter`, `Quake`) y suenan solos.

## PvE variado: tipos de enemigo, avisos, élites, grupos y jefes

La fórmula (la de los PvE de Roblox que mejor funcionan: combos de 3 golpes, golpe fuerte que rompe la postura, parada que aturde, esquiva con invulnerabilidad y enemigos que **avisan** lo que van a hacer) ya estaba en el lado del jugador. Ahora los enemigos dan motivos para usarla. Todo se ajusta en `Config/Combat.lua`.

**Lectura de los avisos**: el enemigo brilla en **rojo** si el ataque se puede parar con la guardia y en **naranja** si es imparable (hay que apartarse o esquivar). Los ataques de área y de línea pintan su zona en el suelo, que se va rellenando hasta el golpe.

| Tipo (`kind`) | Estrena en zona | Qué hace | Cómo se le gana |
|---|---|---|---|
| `Grunt` | 1 | Estocada (la de siempre, se puede chocar) | Combo, parada o choque |
| `Swarm` Broquilla | 2 | Pequeños, rápidos, en grupos de 3-4, pinchazos rápidos | Habilidades de área |
| `Charger` Embestidor | 3 | Embestida larga en línea recta | Apartarse y castigarlo mientras se recupera; pararla lo frena en seco |
| `Shooter` Lanzabrocas | 4 | Mantiene la distancia y dispara brocas | Parada a tiempo = se la devuelves (30 % de su vida y aturdido) |
| `Brute` Pisón | 5 | Grande, lento, pisotón de área imparable; el golpe fuerte no lo empuja | Entrar y salir del círculo |
| `Burrower` Topo | 6 | Se entierra y sale debajo de ti (círculo naranja) | Esquivar al salir |
| `Shield` Blindado | 7 | Escudo: de frente solo entra el 20 % del daño; giro de taladro | Golpe fuerte, parada o rodearlo |

- **Varios tipos por zona** (`Rosters`): cada zona tiene entre 3 y 7 tipos desde el principio, con su mezcla propia (Pradera: Peón, Enjambre y Embestidor; Setas: Enjambre, Peón, Tirador y Excavador...). Cada terremoto saca un grupo (`Squads`) formado solo por tipos de esa zona; los del tipo habitual (el primero del roster) salen más y no se repite el grupo anterior. Se llaman "<tipo> <zona>", por ejemplo "Embestidor de la Pradera".
- **Élites ★** (`EliteMods`): ahora son +3 niveles (antes +9, eran imposibles) y llevan un modificador: Veloz, Titán o Furioso (a media vida ataca mucho más rápido). Dan x3 monedas.
- **Jefes** (`Bosses`, zonas 4, 8 y 12): salen al derrotar entre todos `BOSS.killsToSummon` (20) enemigos en la zona, o con `CombatService.spawnBoss(fieldId)`. 3 fases (a 2/3 y 1/3 ruge, es inmune 2,5 s, llama refuerzos y estrena ataques). Vida para 4-5 min a solas, +60 % por jugador extra. Ganarle un choque no lo mata: le quita el 10 % y lo aturde. Todos los que le han pegado cobran. Tras caer descansa 10 min.

```lua
CombatService.spawnBoss(fieldId)            -- -> Model?
CombatService.BossStarted:Connect(function(fieldId, model) end)
CombatService.BossDefeated:Connect(function(fieldId, participantes, model) end)
-- Si existe Services/MissionService con .event, al caer el jefe se llama por cada participante:
--   MissionService.event(player, data, "boss", { zone = fieldId })
-- spawnEnemy / spawnEnemyAt aceptan además: kind = "Charger" (etc.), mod = "Veloz" | "Titan" | "Furioso"
-- EnemyKilled ahora incluye info.kind e info.boss.
-- Atributos: modelo -> Kind, Boss, Phase, Attack, WindupTime, Enraged; CombatRemotes -> Boss<fieldId> (0-1 progreso, 2 vivo, -1 descansando)
```

Remotes nuevos (servidor -> cliente): `Telegraph`, `Projectile`, `Boss`. Cliente nuevo: `Combat/Telegraphs.lua` (avisos, brocas y barra de jefe).

## Combate con movimientos, Giro y choques variados

El botón de ataque ya no hace siempre lo mismo. Según la situación sale un movimiento distinto (todo en `Combat.Moves`):

| Cómo | Movimiento | Para qué sirve |
|---|---|---|
| Toque, toque, toque | Estocada, revés y golpe fuerte | El combo de siempre; el tercero empuja y aturde |
| Mantener el 1.er golpe y soltar | **Perforación** | Carga y sal disparado atravesando a todos en línea; rompe escudos y guardias |
| Mantener el 2.º golpe | **Sacacorchos** | Levanta al enemigo por los aires (indefenso, +30 % de daño) |
| Atacar en el aire | **Caída en barrena** | Golpe de área al aterrizar; doble daño al enemigo que está en el aire |
| Atacar justo tras esquivar | **Contraestocada** | Golpe rasante; si la esquiva fue perfecta, pega como un golpe fuerte |
| Atacar en guardia | **Barrido** | Aparta a todos los que te rodean (ideal contra enjambres) |

- **Esquiva perfecta**: esquivar justo cuando el golpe iba a darte. Llena Giro y refuerza la Contraestocada.
- **Giro** (`Combat.SPIN`, atributo `Spin` del jugador): medidor 0-100 que sube al pegar, parar y esquivar a tiempo, y baja al recibir golpes o si dejas de pelear. Da hasta +50 % de daño. Lleno, la siguiente Perforación es una **Giga Perforación** (doble daño y doble ancho) y lo gasta.
- **Choques de taladro** (`Combat.CLASH_STYLES`): cada choque contra un enemigo sale de una de tres formas: machacar, pulsar al ritmo (cuando el anillo se cierra) o revolucionar (mantener y soltar en la zona verde). En PvP siguen siendo de machacar.
- Remotes: `Attack:FireServer(movimiento?)` con "Charge", "Pierce", "Launcher", "Sweep", "Plunge", "Land" o "Dash"; `Move` (servidor -> cliente) anuncia los movimientos y la esquiva perfecta. Cliente nuevo: `Combat/Moves.lua`.

**Animaciones** (`Combat/Poses.lua`): siguen siendo propias y por código. Ahora interpolan con curvas (sin parones en cada pose), se funden unas con otras al encadenar golpes, pasan por un suavizado final y cada golpe tiene anticipación, golpe e inercia con codos, rodillas, cadera y cabeza. Con pelea cerca el personaje adopta una postura de combate, respira y mira al rival.

**Animación de los enemigos** (`EnemyView.lua`, función `animate`): todo en el cliente con `Motor6D.Transform`. El modelo sigue al Root con un suavizado, así el movimiento del servidor no se ve a saltos. Los pasos avanzan con la distancia recorrida de verdad (cada tipo tiene su zancada, bote, balanceo y braceo en `GAITS`). En reposo respiran, desplazan el peso, miran alrededor y cada pocos segundos hacen su gesto (el Peón acelera el taladro, el Bruto se golpea el pecho, el Embestidor escarba, el Tirador barre con el visor, el Excavador olfatea, el Escudero golpea el escudo, el Enjambre da saltitos). En los ataques hay anticipación (giro de cintura, agacharse, abrir las patas) y el golpe sale con un muelle que rebota. Brazos y mandíbula van montados sobre el cuerpo y lo siguen al inclinarse o girar.

**Un diseño por tipo de enemigo** (`EnemyModels.lua`): Peón cabezón con la cara en el pecho; Enjambre, un bicho bajo con un solo ojo, antenas y pinza; Embestidor, un toro con cabeza adelantada, cuernos y joroba; Tirador alto y delgado con visor, monóculo y brazo-cañón; Bruto gorila con horno en el pecho y puño gigante; Excavador topo con hocico, gafas, púas y zarpas; Escudero caballero con yelmo, capa y escudo torre; Jefe rey con fauces en el pecho, corona y torres en los hombros. Todos conservan los mismos grupos y articulaciones (Body, Jaw, LegL, LegR, Arm, Fist, Bit) y cada zona añade su tocado. Atributo nuevo `Height` (altura total), que `EnemyView` usa para colocar el cartel. `tools/verificar_enemigos.py` construye los 780 modelos posibles y comprueba que ninguna pieza se solapa ni flota; `tools/dibujar_enemigos.py` genera la lámina `enemigos.png`.
