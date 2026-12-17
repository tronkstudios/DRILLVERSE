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
