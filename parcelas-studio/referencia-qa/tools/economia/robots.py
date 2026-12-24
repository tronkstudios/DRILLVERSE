"""Retorno de los robots de la mina y del depósito sin conexión de DRILLVERSE.

Reproduce, con los números de studio/src, lo que ganan los robots que se quedan en la mina
privada y lo que guarda el depósito mientras no juegas. Hace dos cálculos:
  * analítico: la misma fórmula que Enganche.mineRate (studio/src/shared/Config/Enganche.lua).
  * por eventos: una mina con sus rocas, su reaparición y robots que golpean cada interval
    segundos (como MinerService.workAtMine), con semilla fija: mismo resultado en cada ejecución.

Supuestos (los que el código no fija y hay que elegir):
  * Sin Estirpe, sin pases, sin álbum y sin lluvia: Formulas.coinMultiplier = 1, hardness = 1.
  * Robots al nivel 0, sin mutación, todos en la mina (ninguno acompaña al jugador).
  * Ir de una roca a otra cuesta WALK_SECONDS = 2 s (el mismo supuesto que Enganche).
  * Los acarreadores suben el valor de la mina (Formulas.mineRock); los buscadores y mecánicos
    solo actúan si acompañan, así que en la mina únicamente pican.
  * MinerService paga valor x ORES_PER_ROCK (4) por roca y GameService.addCoins redondea hacia
    abajo con un mínimo de 1. Se enseña también qué pasaría con la media real de Config/Drops
    (3 tiradas, 3,588 minerales por roca en la mina).
  * Perfiles de jugador (PERFILES) inventados para cubrir el juego de principio a fin: robots
    comunes de la tienda de las zonas abiertas y mejoras de mina razonables para ese punto.

Además (sección PREMIOS DEL DÍA, 18-12-2026) compara lo que dan al día calendario, misiones y
depósito con lo que se gana jugando (modelo de tools/economia/sim_economia.py, configuración
NUEVO), para varios topes y partes del depósito, y ejecuta el código Luau real de Enganche y
PremiosService con un Roblox de mentira (--luau) para comprobar que el cambio de tope no quita
nada guardado y que el calendario fijado se cobra igual.

Uso:
  python tools/economia/robots.py            informe de todos los perfiles
  python tools/economia/robots.py --diario   premios del día frente a jugar (topes 15/25/50 %)
  python tools/economia/robots.py --luau     ejecuta Enganche y PremiosService reales con luau
  python tools/economia/robots.py --test     pruebas (incluye comparar las constantes con studio/src)
  python tools/economia/robots.py --src RUTA studio/src en otra carpeta
"""
import argparse
import math
import random
import re
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import sim_economia  # noqa: E402  (mismo directorio)
from nuevo import NUEVO  # noqa: E402

SRC = Path(__file__).resolve().parents[2] / "studio" / "src"

# ---------------------------------------------------------------- constantes de studio/src
DRILL_PRICES = [0, 60, 1500, 10000, 48000, 180000, 720000, 2400000, 8000000, 26000000,
                80000000, 240000000, 750000000, 1800000000]                 # Config/Drills
ZONE_POWER = [1, 3, 8, 20, 50, 130, 330, 850, 2200, 5600, 14500, 37000]      # Config/Fields requiredPower
ROCK_HP = [4, 8, 14, 30, 80]                                                 # Config/Fields HP
ROCK_WEIGHT = [48, 27, 15, 8, 2]                                             # Config/Fields WEIGHT
RARITY_MULT = dict(C=0.04, PC=0.056, R=0.08, E=0.12, L=0.20, M=0.40)         # Config/Miners RARITY
ROLE_POWER = dict(picador=1.0, acarreador=0.7, buscador=0.7, mecanico=0.6, especialista=0.8, guardian=0.7)
CARRY_BONUS = dict(C=2, PC=3, R=4, E=6, L=10, M=15)                          # acarreador, en puntos de %
SHOP_PRICE, SHOP_BASE = 0.5, 40                                              # Config/Miners
MINE = dict(BASE_ROCKS=5, MAX_ROCKS=14, BASE_SLOTS=3, BASE_RESPAWN=6, LEVELS_PER_TIER=2,
            VALUE_BONUS=0.10, ROCK_HP=0.25, ROCK_VALUE=0.2, MAX_ROLE_BONUS=1.0,
            RESPAWN_PER_LEVEL=0.45)                                          # Config/Mine
OFFLINE = dict(SHARE=0.25, MAX_SECONDS=8 * 3600, MIN_SECONDS=5 * 60, TANK=0.25, TANK_ANTES=0.5)  # Config/Enganche
ORES_PER_ROCK = 4                                                            # MinerService y Enganche
WALK_SECONDS = 2                                                             # Enganche
DROPS_ORES_MINE = 3 * (1 - (1100 + 300 + 40) / 10000) + 3 * (0.11 * 2 + 0.03 * 4)  # Config/Drops en la mina

# Robots de la tienda (currency = "coins"): id -> (zona, rareza, función, interval)
SHOP = {
    "Minibot": (1, "C", "picador", 1.2), "Champibot": (2, "C", "picador", 1.1),
    "Cangrebot": (3, "C", "acarreador", 1.1), "Dron": (4, "C", "picador", 0.8),
    "Prismabot": (5, "C", "buscador", 1.0), "Vagonetin": (6, "C", "acarreador", 1.1),
    "Pinguibot": (7, "C", "picador", 1.0), "Salamandron": (8, "C", "picador", 0.9),
    "Escarabot": (9, "C", "buscador", 1.0), "Globot": (10, "C", "acarreador", 1.1),
    "Chatarrin": (11, "C", "picador", 1.0), "Pararrayos": (12, "C", "especialista", 1.0),
}

# taladro, zonas abiertas, mejoras de mina (Level, Slots, Respawn) y robots en la mina
PERFILES = [
    dict(nombre="inicio (taladro 2)", drill=2, zones=2, Level=1, Slots=0, Respawn=0, robots={"Minibot": 2}),
    dict(nombre="taladro 4", drill=4, zones=4, Level=5, Slots=1, Respawn=2, robots={"Dron": 3, "Cangrebot": 1}),
    dict(nombre="taladro 6", drill=6, zones=6, Level=9, Slots=2, Respawn=4, robots={"Dron": 3, "Vagonetin": 2}),
    dict(nombre="taladro 9", drill=9, zones=9, Level=15, Slots=3, Respawn=6, robots={"Salamandron": 4, "Vagonetin": 2}),
    dict(nombre="taladro 12", drill=12, zones=12, Level=23, Slots=5, Respawn=10, robots={"Chatarrin": 6, "Globot": 2}),
]


# ---------------------------------------------------------------- fórmulas (como Formulas.lua)
def mine_tier(p):
    return min(p["Level"] // MINE["LEVELS_PER_TIER"] + 1, p["zones"], 12)


def mine_rocks(p):
    return min(MINE["BASE_ROCKS"] + p["Level"], MINE["MAX_ROCKS"])


def mine_respawn(p):
    return MINE["BASE_RESPAWN"] - MINE["RESPAWN_PER_LEVEL"] * p["Respawn"]


def carry(p):
    pts = sum(CARRY_BONUS[SHOP[r][1]] * n for r, n in p["robots"].items() if SHOP[r][2] == "acarreador")
    return min(pts / 100, MINE["MAX_ROLE_BONUS"])


def rock_table(p):
    """[(hp, valor por mineral, peso)] de las rocas de la mina (Formulas.mineRock)."""
    zp = ZONE_POWER[mine_tier(p) - 1]
    out = []
    for i, (h, w) in enumerate(zip(ROCK_HP, ROCK_WEIGHT)):
        hp = zp * h
        value = hp / 4 * (1.1 if i == 4 else 1)
        worth = value * MINE["ROCK_VALUE"] * (1 + MINE["VALUE_BONUS"] * p["Level"]) * (1 + carry(p))
        out.append((math.ceil(hp * MINE["ROCK_HP"]), worth, w))
    return out


def miner_power(p, robot):
    _, rarity, role, _ = SHOP[robot]
    return ZONE_POWER[min(p["zones"], 12) - 1] * RARITY_MULT[rarity] * ROLE_POWER[role]


def mine_rate(p, ores=ORES_PER_ROCK):
    """Monedas por segundo con el jugador dentro (Enganche.mineRate) y rocas por segundo."""
    rocks = rock_table(p)
    total = sum(w for _, _, w in rocks)
    value = sum(worth * w for _, worth, w in rocks) / total
    per_second = 0.0
    for robot, count in p["robots"].items():
        damage, interval = miner_power(p, robot), SHOP[robot][3]
        seconds = sum((math.ceil(hp / damage) * interval + WALK_SECONDS) * w / total for hp, _, w in rocks)
        per_second += count / seconds
    per_second = min(per_second, mine_rocks(p) / mine_respawn(p))
    return per_second * value * ores, per_second


def next_price(p):
    return DRILL_PRICES[min(p["drill"] + 1, len(DRILL_PRICES)) - 1]


def tank(p, frac=None):
    return math.floor(next_price(p) * (OFFLINE["TANK"] if frac is None else frac))


def offline(p, away):
    """Monedas que suma una ausencia de away segundos (Enganche.offline), sin el tope del depósito."""
    if away < OFFLINE["MIN_SECONDS"] or p["drill"] < 2:
        return 0
    return math.floor(mine_rate(p)[0] * OFFLINE["SHARE"] * min(away, OFFLINE["MAX_SECONDS"]))


# ---------------------------------------------------------------- simulación por eventos
def simulate(p, seconds=1800, seed=20261218, dt=0.05):
    """Mina por pasos de dt: rocas que reaparecen, robots que buscan roca libre (o ayudan en una
    ocupada), andan WALK_SECONDS y golpean cada interval. Cobro como MinerService + addCoins."""
    rng = random.Random(seed)
    rocks = rock_table(p)
    weights = [w for _, _, w in rocks]

    def new_rock():
        hp, worth, _ = rng.choices(rocks, weights=weights)[0]
        return {"hp": hp, "worth": worth, "wait": 0.0}

    spots = [new_rock() for _ in range(mine_rocks(p))]
    bots = []
    for robot, count in p["robots"].items():
        for _ in range(count):
            bots.append({"dmg": miner_power(p, robot), "interval": SHOP[robot][3], "target": None,
                         "walk": 0.0, "next": 0.0})
    coins, broken, t = 0, 0, 0.0
    steps = int(seconds / dt)
    for step in range(steps):
        t = step * dt
        for s in spots:
            if s["hp"] <= 0:
                s["wait"] -= dt
                if s["wait"] <= 0:
                    s.update(new_rock())
        for b in bots:
            if b["target"] is None or spots[b["target"]]["hp"] <= 0:
                alive = [i for i, s in enumerate(spots) if s["hp"] > 0]
                if not alive:
                    continue
                taken = {o["target"] for o in bots if o is not b}
                free = [i for i in alive if i not in taken]
                b["target"] = rng.choice(free or alive)
                b["walk"] = WALK_SECONDS
            if b["walk"] > 0:
                b["walk"] -= dt
                continue
            if t >= b["next"]:
                b["next"] = t + b["interval"]
                s = spots[b["target"]]
                s["hp"] -= b["dmg"]
                if s["hp"] <= 0:
                    coins += max(math.floor(s["worth"] * ORES_PER_ROCK), 1)  # GameService.addCoins
                    broken += 1
                    s["wait"] = mine_respawn(p)
                    b["target"] = None
    return coins / seconds, broken / seconds


# ---------------------------------------------------------------- informe
def report(p):
    rate, rps = mine_rate(p)
    rate_drops, _ = mine_rate(p, DROPS_ORES_MINE)
    sim_rate, sim_rps = simulate(p)
    eight = offline(p, OFFLINE["MAX_SECONDS"])
    t = tank(p)
    fill_h = t / (rate * OFFLINE["SHARE"]) / 3600 if rate > 0 else math.inf
    print(f"\n=== {p['nombre']} · mina nivel {p['Level']} (campo {mine_tier(p)}), {mine_rocks(p)} rocas, "
          f"reaparecen en {mine_respawn(p):.2f} s, robots {p['robots']}")
    print(f"  rocas/s       analítico {rps:8.3f}   simulado {sim_rps:8.3f}   tope {mine_rocks(p) / mine_respawn(p):.3f}")
    print(f"  monedas/s     analítico {rate:12,.1f}   simulado {sim_rate:12,.1f}   con Drops (3,588) {rate_drops:12,.1f}")
    print(f"  sin conexión  8 h = {eight:,} monedas · depósito tope {t:,} ({OFFLINE['TANK'] * 100:.0f} % del taladro {min(p['drill'] + 1, 14)}: {next_price(p):,})")
    print(f"  8 h llenan el {min(eight / t, 1) * 100 if t else 0:5.1f} % del depósito · llenarlo cuesta {fill_h:6.1f} h · "
          f"8 h fuera dan el {min(eight, t) / next_price(p) * 100:4.1f} % del taladro siguiente")
    for robot in p["robots"]:
        price = math.floor(DRILL_PRICES[SHOP[robot][0] - 1] * SHOP_PRICE + SHOP_BASE)
        more = dict(p, robots=dict(p["robots"], **{robot: p["robots"][robot] + 1}))
        gain = mine_rate(more)[0] - rate
        payback = price / gain / 60 if gain > 0 else math.inf
        print(f"  un {robot} más: cuesta {price:,}, suma {gain:,.1f} monedas/s, se paga en {payback:,.1f} min "
              f"({'sin efecto: la mina ya no da más rocas' if gain <= 0 else 'jugando'})")


# ---------------------------------------------------------------- PREMIOS DEL DÍA (Config/Enganche)
# Supuestos de esta sección:
#   * Jugar = modelo de sim_economia.simulate con NUEVO (mismas fórmulas: romper, andar, vender).
#     Mejoras a media: Potencia y Velocidad en 10 de 20, Mochila y Suerte en la mitad de su tope
#     por taladro (2 x taladro). Se comprueba contra el precio del taladro / minutos del simulador.
#   * Los robots de la mina siguen pagando mientras juegas: ingreso activo = jugar + mina.
#   * El calendario se reparte en 7 días: se cuenta su media diaria. Las misiones, con meta fija.
#   * «minutos» = cuántos minutos de juego activo equivalen esas monedas en ese punto.
CALENDAR_COINS = [0.05, 0, 0, 0.08, 0, 0.05, 0]       # Enganche.CALENDAR (parte del taladro)
MISSION_COINS = [0.03, 0.05, 0.08]                    # Enganche.MISSION_REWARDS
REWARD_FLOOR = 600                                    # Enganche.resolve: 600 x potencia de la zona
GOALS = {"break": (35, 80, 160), "sell": (300, 800, 1800), "shiny": (0.5, 1, 2)}  # Enganche.MISSIONS
SHINY_ANTES = (2, 4, 8)  # fijos, sin escala
SHINY_PER_ROLL, LUCK_PER_LEVEL, ROLLS = 0.004, 0.001, 3  # Formulas.BASE_SHINY_CHANCE, Upgrades.Luck, Drops.ROLLS
TOPES = (0.15, 0.25, 0.50)
PARTES = (0.15, 0.25, 0.50)


def levels(p, luck=None):
    half = min(2 * p["drill"], 20)
    return dict(Power=10, Speed=10, Backpack=half, Luck=half if luck is None else luck)


def active_rate(p, luck=None):
    """Monedas/s y rocas/s jugando (la función income de sim_economia.simulate, NUEVO)."""
    cfg, up, lv, drill = NUEVO, NUEVO["up"], levels(p, luck), p["drill"]
    z = min(drill, 12) - 1
    power = sim_economia.DRILL_POWER[drill - 1] * (1 + up["Power"][1] * lv["Power"])
    hits = cfg["base_hits"] + up["Speed"][1] * lv["Speed"]
    cap = 25 + up["Backpack"][1] * lv["Backpack"]
    hp = sim_economia.avg_hp(cfg["weights"]) * sim_economia.ZONE_POWER[z]
    cycle = hp / (power * hits) + 2.5 + 14.0 / (cap / cfg["ores"])
    shiny = cfg["shiny"] + up["Luck"][1] * lv["Luck"]
    per_rock = hp * cfg["ores"] / 4 * (1 + 4 * shiny) + (cfg["vein_rate"] * cfg["vein_coins"] + cfg["treasure"]) * sim_economia.ZONE_POWER[z]
    return per_rock / cycle, 1 / cycle


def drill_minutes():
    """Minutos de juego activo de cada taladro al siguiente (perfil normal del simulador)."""
    times, _ = sim_economia.simulate(NUEVO)
    return {d: (times[d + 1] - times[d]) / 60 for d in range(1, 14)}


def reward_base(p):
    return max(next_price(p), REWARD_FLOOR * ZONE_POWER[min(p["zones"], 12) - 1])


def deposit(p, share, tope, away_h):
    """Monedas del depósito tras away_h horas fuera, con parte share y tope tope."""
    if away_h * 3600 < OFFLINE["MIN_SECONDS"]:
        return 0
    coins = math.floor(mine_rate(p)[0] * share * min(away_h * 3600, OFFLINE["MAX_SECONDS"]))
    return min(coins, tank(p, tope))


def daily(p, share=None, tope=None, away=(16,), missions=3):
    """Monedas de un día de premios: media del calendario, misiones y depósito (una entrada por
    ausencia de away horas). Devuelve dict con monedas, % del taladro siguiente y minutos."""
    share = OFFLINE["SHARE"] if share is None else share
    tope = OFFLINE["TANK"] if tope is None else tope
    base = reward_base(p)
    cal = math.floor(base * sum(CALENDAR_COINS) / len(CALENDAR_COINS))
    mis = sum(math.floor(base * c) for c in MISSION_COINS[:missions])
    dep = sum(deposit(p, share, tope, h) for h in away)
    total = cal + mis + dep
    per_min = (active_rate(p)[0] + mine_rate(p)[0]) * 60
    return dict(calendario=cal, misiones=mis, deposito=dep, total=total,
                pct=total / next_price(p) * 100, dep_pct=dep / next_price(p) * 100,
                minutos=total / per_min, dep_minutos=dep / per_min)


def passive_ratio(p, share=None):
    """Monedas por minuto fuera / monedas por minuto jugando (la bóveda: que nunca gane a jugar)."""
    share = OFFLINE["SHARE"] if share is None else share
    mine = mine_rate(p)[0]
    return mine * share / (active_rate(p)[0] + mine)


def fill_hours(p, share=None, tope=None):
    share = OFFLINE["SHARE"] if share is None else share
    rate = mine_rate(p)[0] * share
    return tank(p, OFFLINE["TANK"] if tope is None else tope) / rate / 3600 if rate > 0 else math.inf


def shiny_chance(p, luck=None):
    return SHINY_PER_ROLL + LUCK_PER_LEVEL * levels(p, luck)["Luck"]


def mission_goal(p, kind, goal, luck=None, scaled=True):
    """Meta que reparte Enganche.deal: max(floor(meta x escala), 1)."""
    if kind == "sell":
        return max(math.floor(goal * ZONE_POWER[min(p["zones"], 12) - 1]), 1)
    if kind == "shiny" and scaled:
        scale = max(math.floor(shiny_chance(p, luck) / SHINY_PER_ROLL * 100 + 0.5) / 100, 1)
        return max(math.floor(goal * scale), 1)
    return max(math.floor(goal), 1)


def mission_minutes(p, kind, goal, luck=None, scaled=True):
    coins, rocks = active_rate(p, luck)
    real = mission_goal(p, kind, goal, luck, scaled)
    if kind == "break":
        return real / rocks / 60
    if kind == "sell":
        return real / coins / 60
    return real / (rocks * ROLLS * shiny_chance(p, luck)) / 60


PERFILES_DIA = [  # (nombre, ausencias del día en horas, misiones hechas)
    ("casual: 1 visita, 1 misión", (20,), 1),
    ("normal: 1 visita, 3 misiones", (16,), 3),
    ("vuelve 3 veces (5 h)", (5, 5, 5), 3),
]


def report_diario():
    minutes = drill_minutes()
    print("PREMIOS DEL DÍA frente a jugar. Tope = depósito lleno en partes del taladro siguiente;")
    print("parte = lo que guarda la mina fuera respecto a lo que gana contigo dentro.")
    print(f"Actual en studio/src: parte {OFFLINE['SHARE']:.2f}, tope {OFFLINE['TANK']:.2f} (antes {OFFLINE['TANK_ANTES']:.2f}).")
    for p in PERFILES:
        a, rps = active_rate(p)
        m = mine_rate(p)[0]
        print(f"\n=== {p['nombre']}: jugando {a * 60:,.0f}/min + mina {m * 60:,.0f}/min · {rps * 60:.1f} rocas/min · "
              f"taladro siguiente {next_price(p):,} en {minutes[p['drill']]:.1f} min (simulador)")
        print("  depósito tras 8 h fuera (% del taladro siguiente / horas para llenarlo) · fuera/jugando")
        print("            " + "".join(f"     tope {t * 100:2.0f} %   " for t in TOPES))
        for s in PARTES:
            cells = "".join(f"  {deposit(p, s, t, 8) / next_price(p) * 100:5.1f} % {fill_hours(p, s, t):5.1f} h  " for t in TOPES)
            print(f"  parte {s * 100:2.0f} % {cells}  {passive_ratio(p, s) * 100:4.1f} %")
        for name, away, n in PERFILES_DIA:
            row = "  ".join(f"tope {t * 100:2.0f} %: {d['pct']:5.1f} % = {d['minutos']:5.1f} min"
                            for t in TOPES for d in [daily(p, tope=t, away=away, missions=n)])
            print(f"  día {name:<29} {row}")
        print("  misiones, meta y minutos de juego (Suerte 0 | Suerte a media):")
        for kind in ("break", "sell", "shiny"):
            print(f"    {kind:<6}" + " · ".join(
                f"{mission_goal(p, kind, g, 0):,} en {mission_minutes(p, kind, g, 0):4.1f} | {mission_goal(p, kind, g):,} en {mission_minutes(p, kind, g):4.1f}"
                for g in GOALS[kind]))
        print("    antes " + " · ".join(
            f"{g} en {mission_minutes(p, 'shiny', g, 0, False):4.1f} | {g} en {mission_minutes(p, 'shiny', g, None, False):4.1f}" for g in SHINY_ANTES))
    print("\nDispersión del depósito tras 8 h entre perfiles (máx. - mín., en % del taladro), parte actual:")
    for t in TOPES:
        values = [deposit(p, OFFLINE["SHARE"], t, 8) / next_price(p) * 100 for p in PERFILES]
        print(f"  tope {t * 100:2.0f} %: de {min(values):4.1f} % a {max(values):4.1f} %  (dispersión {max(values) - min(values):4.1f} puntos)")


# ---------------------------------------------------------------- Luau real con Roblox de mentira
LUAU_HARNESS = r"""
local SOURCES = __SOURCES__
local nodes, loaded, overrides = {}, {}, {}
local function node(path, parent)
	if nodes[path] then return nodes[path] end
	local n = { __path = path, Parent = parent }
	function n:WaitForChild(name) return self[name] end
	function n:FindFirstChild(name) return rawget(self, name) end
	setmetatable(n, { __index = function(t, k)
		local child = (path == "" and k or path .. "/" .. k)
		if overrides[child] then
			local c = node(child, t)
			rawset(t, k, c)
			return c
		end
		for key in SOURCES do
			if key == child or string.sub(key, 1, #child + 1) == child .. "/" then
				local c = node(child, t)
				rawset(t, k, c)
				return c
			end
		end
		return nil
	end })
	nodes[path] = n
	return n
end
local root = node("", nil)
local function inst() return setmetatable({}, { __index = function() return function() end end }) end
local signal = { Connect = function() end }
local players = { list = {} }
local game = { GetService = function(_, name)
	if name == "Players" then
		return { PlayerAdded = signal, PlayerRemoving = signal, GetPlayers = function() return players.list end }
	elseif name == "ReplicatedStorage" then
		local rs = { Shared = root.shared, Remotes = { FindFirstChild = function() return nil end } }
		function rs:WaitForChild(k) return self[k] end
		rs.Remotes.WaitForChild = function() return rs.Remotes end
		return rs
	end
	return inst()
end }
local queue = {}
local task = {
	wait = function() if coroutine.isyieldable() then coroutine.yield() end end,
	spawn = function(f, ...) local co = coroutine.create(f); table.insert(queue, co); coroutine.resume(co, ...) end,
	delay = function() end,
}
local function step() for _, co in queue do if coroutine.status(co) == "suspended" then local ok, err = coroutine.resume(co); assert(ok, err) end end end
local Random = { new = function(seed)
	local s = seed % 2147483647
	return { NextInteger = function(_, a, b) s = (s * 48271) % 2147483647; return a + s % (b - a + 1) end }
end }
local env
local function req(n)
	if overrides[n.__path] then return overrides[n.__path] end
	if loaded[n.__path] == nil then
		local f = assert(loadstring(assert(SOURCES[n.__path], n.__path), n.__path))
		setfenv(f, setmetatable({ script = n }, { __index = env }))
		loaded[n.__path] = f()
	end
	return loaded[n.__path]
end
env = setmetatable({ require = req, game = game, task = task, Random = Random, warn = print,
	Vector3 = { new = function(...) return { ... } end }, Color3 = { fromRGB = function(...) return { ... } end },
	Instance = { new = function() return inst() end } }, { __index = getfenv() })

-- servicios de los que PremiosService depende, de mentira
local DATA
overrides["server/Services/DataService"] = { get = function() return DATA end, save = function() end }
overrides["server/Services/MissionService"] = { addXp = function() end, openCrate = function() end, sync = function() end }
local GameStub = { notify = function() end, sync = function() end }

local E = req(root.shared.Config.Enganche)
local P = req(root.server.Services.PremiosService)
local NOW = 20000 * 86400 + 3600
P.now = function() return NOW end

local function newData(drill)
	return { drill = drill, zones = drill, coins = 0, lifetimeEarned = 0, tuercas = 0, tickets = 0,
		miners = { Dron = 3, Vagonetin = 2 }, followers = {}, minerLevels = {}, album = {}, upgrades = { Power = 0, Speed = 0, Backpack = 0, Luck = 0 },
		mine = { Level = 9, Slots = 2, Respawn = 4, ExtraSlots = 0 }, stored = {}, enemiesBeaten = 0 }
end
local fails, count = 0, 0
local function check(cond, msg) count += 1; if not cond then fails += 1; print("FALLA: " .. msg) end end

-- 1. Tope nuevo y protegido (taladro 6: el siguiente vale 720.000)
local d = newData(6)
check(E.OFFLINE.TANK == 0.25 and E.OFFLINE.TANK_ANTES == 0.5, "constantes del tope")
check(E.tank(d) == 180000, "tope nuevo = 25 % del taladro 7")
check(E.tank(d, 0.5) == 360000, "tope prometido 50 %")
local st, pr = E.fillTank(d, 300000, 0.5, 50000)
check(st == 300000 and pr == 0.5, "lo guardado con el tope de antes no baja ni crece por encima del nuevo")
st, pr = E.fillTank(d, 100000, 0.25, 200000)
check(st == 180000 and pr == 0.25, "lo nuevo llena hasta el tope nuevo")
local d1 = newData(1)
st, pr = E.fillTank(d1, 300000, 0.5, 1000)
check(st == math.floor(60 * 0.5), "tras un relevo sigue mandando el tope del taladro de ahora: " .. st)

-- 2. Partidas guardadas: tope de antes solo si ya había depósito
check(P.stateOf({ premios = { deposito = 300000 } }).tope == 0.5, "partida vieja con depósito: 50 %")
check(P.stateOf({ premios = { deposito = 0 } }).tope == 0.25, "partida vieja sin depósito: 25 %")
check(P.stateOf({}).tope == 0.25, "partida nueva: 25 %")

-- 3. Llegada con depósito viejo: no se recorta
DATA = newData(6)
DATA.premios = { deposito = 300000, segundos = 3600, visto = NOW - 4 * 3600, cobrados = 0, ultimo = 0 }
P.arrive({ UserId = 1 }, DATA)
check(DATA.premios.deposito == 300000 and DATA.premios.tope == 0.5, "la llegada no recorta lo guardado: " .. DATA.premios.deposito)

-- 4. Cobros reales por el remoto (con jugador listo)
local player = { UserId = 77, Parent = true, attrs = {} }
function player:GetAttribute(k) return self.attrs[k] end
function player:SetAttribute(k, v) self.attrs[k] = v end
players.list = { player }
P.start(GameStub)
for _ = 1, 4 do step() end
local before = DATA.coins
check(P.request(player, "Deposito") == true, "cobrar el depósito")
check(DATA.coins - before == 300000, "paga entero lo guardado con el tope de antes: " .. (DATA.coins - before))
check(DATA.premios.deposito == 0 and DATA.premios.tope == 0.25, "tras cobrar vuelve al tope nuevo")
check(P.request(player, "Deposito") == false, "no se cobra dos veces")

-- 5. Calendario fijado: día 4, cotización del primer acceso; comprar taladro no la cambia
DATA.premios.cobrados, DATA.premios.ultimo = 3, E.today(NOW) - 1
DATA.premios.dia = 0
step()
P.request(player, "Estado")
local quote = DATA.premios.calendarCoins
check(quote and quote.index == 4 and quote.day == E.today(NOW), "cotización del día 4 fijada")
local fixed = quote and quote.amount
DATA.drill += 1
before = DATA.coins
check(P.request(player, "Cobrar") == true, "cobrar el día 4")
check(DATA.coins - before == fixed, "paga lo fijado aunque el taladro haya cambiado: " .. (DATA.coins - before) .. " frente a " .. tostring(fixed))
check(P.request(player, "Cobrar") == false, "el calendario no se cobra dos veces el mismo día")

-- 6. Misiones: brillantes 1/2/4 al repartir; una ya repartida conserva su meta
local function shinyGoals(data)
	local seen = {}
	for seed = 1, 400 do
		for tier, m in E.deal(data, seed) do
			if m.kind == "shiny" then seen[tier] = m.goal end
		end
	end
	return seen
end
local g0 = shinyGoals(newData(6))
check(g0[1] == 1 and g0[2] == 1 and g0[3] == 2, "brillantes sin Suerte: 1, 1 y 2")
local lucky = newData(6)
lucky.upgrades.Luck = 20 -- 0,4 % + 2 % = 0,024 por tirada: x6
local g6 = shinyGoals(lucky)
check(g6[1] == 3 and g6[2] == 6 and g6[3] == 12, "brillantes con Suerte 20: 3, 6 y 12 (" .. tostring(g6[1]) .. ", " .. tostring(g6[2]) .. ", " .. tostring(g6[3]) .. ")")
DATA.premios.lista = { { kind = "shiny", goal = 8, progress = 7, done = false, text = "Consigue 8 minerales brillantes", reward = { coins = 5 } } }
P.feed(player, DATA, "shiny", 1)
check(DATA.premios.lista[1].done == true and DATA.premios.lista[1].goal == 8, "la misión guardada con meta 8 sigue con 8 y se completa")

print(string.format("luau: %d comprobaciones, %d fallos", count, fails))
if fails > 0 then error("fallos") end
"""


def luau_check(src=None):
    """Ejecuta el código real de studio/src (shared y PremiosService) con luau. (ok, salida)."""
    src = src or SRC
    exe = shutil.which("luau")
    if not exe:
        return None, "luau no está instalado"
    files = sorted(src.glob("shared/**/*.lua")) + [src / "server/Services/PremiosService.lua"]
    parts = []
    for f in files:
        key = f.relative_to(src).with_suffix("").as_posix()
        body = f.read_text(encoding="utf-8")
        eq = "=" * 8
        while f"]{eq}]" in body:
            eq += "="
        parts.append(f'["{key}"] = [{eq}[{body}]{eq}]')
    script = LUAU_HARNESS.replace("__SOURCES__", "{\n" + ",\n".join(parts) + "\n}")
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "premios_real.luau"
        path.write_text(script, encoding="utf-8")
        out = subprocess.run([exe, str(path)], capture_output=True, text=True, encoding="utf-8", errors="replace", timeout=120)
    return out.returncode == 0, (out.stdout + out.stderr).strip()


# ---------------------------------------------------------------- pruebas
def lua(path):
    return (SRC / path).read_text(encoding="utf-8")


def num(text, pattern):
    match = re.search(pattern, text)
    assert match, f"no encuentro {pattern!r}"
    return float(match.group(1))


class Pruebas(unittest.TestCase):
    def test_constantes_iguales_que_studio_src(self):
        drills = lua("shared/Config/Drills.lua")
        self.assertEqual([int(x) for x in re.findall(r"price = (\d+)", drills)], DRILL_PRICES)
        fields = lua("shared/Config/Fields.lua")
        self.assertEqual([int(x) for x in re.findall(r"requiredPower = (\d+)", fields)], ZONE_POWER)
        self.assertEqual(re.search(r"local HP = \{ ([\d, ]+) \}", fields).group(1).replace(" ", ""), ",".join(map(str, ROCK_HP)))
        self.assertEqual(re.search(r"local WEIGHT = \{ ([\d, ]+) \}", fields).group(1).replace(" ", ""), ",".join(map(str, ROCK_WEIGHT)))
        miners = lua("shared/Config/Miners.lua")
        for r, m in RARITY_MULT.items():
            self.assertAlmostEqual(num(miners, rf"\n\t{r}\s+= {{ name = [^}}]*mult = ([\d.]+)"), m)
        for role, pw in ROLE_POWER.items():
            self.assertAlmostEqual(num(miners, rf"\t{role}\s+= {{ name = [^}}]*power = ([\d.]+)"), pw)
        self.assertAlmostEqual(num(miners, r"SHOP_PRICE = ([\d.]+)"), SHOP_PRICE)
        self.assertAlmostEqual(num(miners, r"SHOP_BASE = ([\d.]+)"), SHOP_BASE)
        for robot, (zone, rarity, role, interval) in SHOP.items():
            line = re.search(rf'id = "{robot}",[^\n]*', miners).group(0)
            self.assertIn(f"zone = {zone},", line.replace("  ", " "))
            self.assertIn(f'rarity = "{rarity}"', line)
            self.assertIn(f'role = "{role}"', line)
            self.assertAlmostEqual(num(line, r"interval = ([\d.]+)"), interval)
        mine = lua("shared/Config/Mine.lua")
        for key in ("BASE_ROCKS", "MAX_ROCKS", "BASE_SLOTS", "BASE_RESPAWN", "LEVELS_PER_TIER", "VALUE_BONUS", "ROCK_HP", "ROCK_VALUE", "MAX_ROLE_BONUS"):
            self.assertAlmostEqual(num(mine, rf"{key} = ([\d.]+)"), MINE[key], msg=key)
        self.assertAlmostEqual(num(mine, r"Respawn = {[^}]*perLevel = ([\d.]+)"), MINE["RESPAWN_PER_LEVEL"])
        enganche = lua("shared/Config/Enganche.lua")
        self.assertAlmostEqual(num(enganche, r"SHARE = ([\d.]+)"), OFFLINE["SHARE"])
        self.assertAlmostEqual(num(enganche, r"\tTANK = ([\d.]+)"), OFFLINE["TANK"])
        self.assertAlmostEqual(num(enganche, r"TANK_ANTES = ([\d.]+)"), OFFLINE["TANK_ANTES"])
        self.assertEqual(num(enganche, r"MAX_SECONDS = (\d+) \* 3600"), OFFLINE["MAX_SECONDS"] / 3600)
        self.assertEqual(num(enganche, r"MIN_SECONDS = (\d+) \* 60"), OFFLINE["MIN_SECONDS"] / 60)
        self.assertEqual(num(enganche, r"ORES_PER_ROCK = (\d+)"), ORES_PER_ROCK)
        self.assertEqual(num(enganche, r"WALK_SECONDS = (\d+)"), WALK_SECONDS)
        self.assertEqual(num(lua("server/Services/MinerService.lua"), r"ORES_PER_ROCK = (\d+)"), ORES_PER_ROCK)

    def test_drops_en_la_mina(self):
        self.assertAlmostEqual(DROPS_ORES_MINE, 3.588, places=3)

    def test_perfiles_caben_en_la_mina(self):
        for p in PERFILES:
            self.assertLessEqual(sum(p["robots"].values()), MINE["BASE_SLOTS"] + p["Slots"], p["nombre"])
            self.assertLessEqual(p["Respawn"], 10)
            self.assertLessEqual(p["Level"], 23)

    def test_ausencias(self):
        p = PERFILES[2]
        self.assertEqual(offline(p, 4 * 60), 0)                       # menos de 5 min no cuenta
        self.assertGreater(offline(p, 3600), 0)
        self.assertEqual(offline(p, 20 * 3600), offline(p, 8 * 3600))  # tope de 8 h
        self.assertEqual(offline(dict(p, drill=1), 3600), 0)           # sin acabar la intro
        self.assertEqual(tank(p), math.floor(DRILL_PRICES[6] * OFFLINE["TANK"]))

    def test_tope_de_rocas(self):
        p = dict(PERFILES[0], robots={"Minibot": 3}, Level=0, Respawn=0, zones=12)  # robots fuertes, rocas débiles
        _, rps = mine_rate(p)
        self.assertAlmostEqual(rps, mine_rocks(p) / mine_respawn(p))
        _, sim_rps = simulate(p, seconds=600)
        self.assertLessEqual(sim_rps, mine_rocks(p) / mine_respawn(p) * 1.02)

    def test_simulacion_reproducible_y_cerca_del_analitico(self):
        for p in PERFILES:
            a = simulate(p, seconds=600)
            self.assertEqual(a, simulate(p, seconds=600))
            rate, _ = mine_rate(p)
            # el analítico no redondea cada cobro ni cuenta robots que comparten roca
            self.assertLess(abs(a[0] - rate) / rate, 0.25, p["nombre"])

    # ---- premios del día
    def test_premios_iguales_que_enganche(self):
        enganche = lua("shared/Config/Enganche.lua")
        cal = re.search(r"Enganche.CALENDAR = \{(.*?)\n\}", enganche, re.S).group(1)
        days = re.findall(r"\{([^}]*)\}", cal)
        self.assertEqual(len(days), len(CALENDAR_COINS))
        for day, coins in zip(days, CALENDAR_COINS):
            found = re.search(r"coins = ([\d.]+)", day)
            self.assertAlmostEqual(float(found.group(1)) if found else 0, coins)
        rewards = re.search(r"Enganche.MISSION_REWARDS = \{(.*?)\n\}", enganche, re.S).group(1)
        self.assertEqual([float(x) for x in re.findall(r"coins = ([\d.]+)", rewards)], MISSION_COINS)
        self.assertEqual(num(enganche, r"math.max\(Enganche.nextDrillPrice\(data\) \* def.coins, (\d+) \*"), REWARD_FLOOR)
        for kind, goals in GOALS.items():
            line = re.search(rf'kind = "{kind}", goals = \{{ ([\d., ]+) \}}', enganche).group(1)
            self.assertEqual(tuple(float(x) for x in line.split(",")), goals, kind)
        self.assertAlmostEqual(num(lua("shared/Formulas.lua"), r"BASE_SHINY_CHANCE = ([\d.]+)"), SHINY_PER_ROLL)
        self.assertAlmostEqual(num(lua("shared/Config/Upgrades.lua"), r"Luck\s+= \{[^}]*perLevel = ([\d.]+)"), LUCK_PER_LEVEL)

    def test_jugar_cerca_del_simulador(self):
        minutes = drill_minutes()
        for p in PERFILES:
            model = active_rate(p)[0] * 60
            sim = next_price(p) / minutes[p["drill"]]  # sin contar lo que se gasta en mejoras
            self.assertLess(abs(model - sim) / sim, 0.3, p["nombre"])

    def test_fuera_nunca_gana_a_jugar(self):
        # Bóveda (Retention and Return Hooks): el depósito nunca debe superar a jugar; su ejemplo
        # guarda un 15 % de lo que se gana jugando. Aquí hasta con parte 0,5 queda muy por debajo.
        for p in PERFILES:
            self.assertLess(passive_ratio(p), 0.15, p["nombre"])
            self.assertLess(passive_ratio(p, 0.5), 0.15, p["nombre"])

    def test_tope_candidato_igual_en_todo_el_juego(self):
        spread = {}
        for t in TOPES:
            values = [deposit(p, OFFLINE["SHARE"], t, 8) / next_price(p) for p in PERFILES]
            spread[t] = max(values) - min(values)
        self.assertLess(spread[OFFLINE["TANK"]], spread[OFFLINE["TANK_ANTES"]])
        for p in PERFILES:
            self.assertLessEqual(fill_hours(p), OFFLINE["MAX_SECONDS"] / 3600, p["nombre"])  # una noche lo llena
            self.assertAlmostEqual(deposit(p, OFFLINE["SHARE"], OFFLINE["TANK"], 8), tank(p), delta=1)
            # el premio del día no pasa de la mitad del taladro siguiente en ningún perfil
            self.assertLess(daily(p)["pct"], 50, p["nombre"])

    def test_misiones_de_duracion_parecida(self):
        # Mismo nivel de dificultad = parecido tiempo de juego, con o sin Suerte. Un brillante sin
        # Suerte son 84 rocas: la fácil no puede bajar de ahí (2,4 veces «Rompe 35»).
        for p in PERFILES:
            for tier in range(3):
                for luck in (0, None):
                    ref = mission_minutes(p, "break", GOALS["break"][tier], luck)
                    for kind in ("sell", "shiny"):
                        ratio = mission_minutes(p, kind, GOALS[kind][tier], luck) / ref
                        self.assertLess(ratio, 2.5, f"{p['nombre']} {kind} {tier + 1} suerte {luck}")
                        self.assertGreater(ratio, 0.4, f"{p['nombre']} {kind} {tier + 1} suerte {luck}")
            # antes: la difícil de brillantes iba de más de 3 veces a menos de 1 vez «Rompe 160»
            hard = mission_minutes(p, "break", GOALS["break"][2], 0)
            self.assertGreater(mission_minutes(p, "shiny", SHINY_ANTES[2], 0, False) / hard, 3)

    def test_luau_real(self):
        ok, out = luau_check()
        if ok is None:
            self.skipTest(out)
        self.assertTrue(ok, out)
        self.assertIn("0 fallos", out)


def main():
    global SRC
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--src", type=Path, default=SRC, help="carpeta studio/src")
    parser.add_argument("--test", action="store_true", help="ejecuta las pruebas")
    parser.add_argument("--diario", action="store_true", help="premios del día frente a jugar")
    parser.add_argument("--luau", action="store_true", help="ejecuta Enganche y PremiosService reales")
    args = parser.parse_args()
    SRC = args.src
    if hasattr(sys.stdout, "reconfigure"):
        sys.stdout.reconfigure(encoding="utf-8")
    if args.diario:
        report_diario()
        return
    if args.luau:
        ok, out = luau_check()
        print(out)
        sys.exit(0 if ok else 1)
    if args.test:
        result = unittest.main(argv=[sys.argv[0]], exit=False, verbosity=2).result
        sys.exit(0 if result.wasSuccessful() else 1)
    for p in PERFILES:
        report(p)


if __name__ == "__main__":
    main()
