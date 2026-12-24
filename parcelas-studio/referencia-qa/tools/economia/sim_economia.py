"""Simulador de ritmo de DRILLVERSE (tiempo activo hasta cada taladro y hasta agotar mejoras).

Modelo (valores esperados, un jugador que pica en la zona de su taladro):
  * Cada roca da de media su vida en monedas (tabla de Fields: vida = valor x 4 minerales).
  * Ciclo por roca = tiempo de romperla + ir a la siguiente + parte del viaje a vender.
  * Compra una mejora si se amortiza antes de la mitad del tiempo que falta para el taladro.
  * Al abrir cada zona cobra los tres encargos de nivel 1 y el cofre.
  * suerte = multiplicador de los ingresos por vetas, brillantes y tesoros (1 = media).
Uso: python tools/economia/sim_economia.py
"""
import math

HP = [4, 8, 14, 30, 80]


def avg_hp(weights):
    return sum(h * w for h, w in zip(HP, weights)) / sum(weights)
ZONE_POWER = [1, 3, 8, 20, 50, 130, 330, 850, 2200, 5600, 14500, 37000]
DRILL_POWER = [1, 3, 8, 20, 50, 130, 330, 850, 2200, 5600, 14500, 37000, 95000, 240000]

ANTES = dict(
    nombre="ANTES",
    prices=[0, 60, 500, 3000, 15000, 60000, 220000, 750000, 2400000, 7500000, 22000000, 70000000, 200000000, 600000000],
    up=dict(Power=(0.10, 0.10, 1.15), Speed=(0.08, 0.10, 1.15), Backpack=(0.05, 10, 1.15), Luck=(0.12, 0.004, 1.15)),
    up_floor=20, max_level=20, base_hits=4,
    board=lambda z, prices: ZONE_POWER[z] * 120 * 3, chest=lambda z, prices: ZONE_POWER[z] * 150,
    ores=4.0, shiny=0.01, vein_rate=0.10, vein_coins=28.75,
    weights=[42, 24, 18, 12, 4],
    treasure=3.6,  # monedas medias por roca en tesoros, x potencia de la zona (Config/Treasures)
)


def cap_for(cfg, kind, drill):
    step = cfg.get("per_drill", {}).get(kind)
    return min(cfg["max_level"], step * drill) if step else cfg["max_level"]


def next_levels(cfg, levels):
    return {k: v if k in cfg.get("per_drill", {}) else 0 for k, v in levels.items()}


def simulate(cfg, luck=1.0, skill=1.0, log=False):
    prices, up = cfg["prices"], cfg["up"]
    t, coins, spent_up = 0.0, 0.0, 0.0
    times = {1: 0.0}
    maxed = {}
    drill = 1
    lv = dict(Power=0, Speed=0, Backpack=0, Luck=0)

    def income(lv, drill):
        z = min(drill, 12) - 1
        power = DRILL_POWER[drill - 1] * (1 + up["Power"][1] * lv["Power"])
        hits = cfg["base_hits"] + up["Speed"][1] * lv["Speed"]
        cap = 25 + up["Backpack"][1] * lv["Backpack"]
        hp = avg_hp(cfg["weights"]) * ZONE_POWER[z]
        t_break = hp / (power * hits)
        rocks_per_trip = cap / cfg["ores"]
        cycle = t_break + 2.5 / skill + 14.0 / skill / rocks_per_trip
        shiny = cfg["shiny"] + up["Luck"][1] * lv["Luck"]
        per_rock = hp * cfg["ores"] / 4 * (1 + 4 * shiny * luck) + (cfg["vein_rate"] * cfg["vein_coins"] + cfg["treasure"]) * ZONE_POWER[z] * luck
        return per_rock / cycle

    def cost(kind, drill, level):
        pct, _, growth = up[kind]
        return math.floor(max(prices[drill - 1], cfg["up_floor"]) * pct * growth ** level)

    while True:
        inc = income(lv, drill)
        nxt = prices[drill] if drill < 14 else None
        # ¿mejora que compense?
        best = None
        for kind in lv:
            if lv[kind] >= cap_for(cfg, kind, drill):
                continue
            c = cost(kind, drill, lv[kind])
            trial = dict(lv); trial[kind] += 1
            gain = income(trial, drill) - inc
            if gain <= 0:
                continue
            payback = c / gain
            if nxt is not None:
                remaining = max(nxt - coins, 0) / inc
                ok = payback < remaining * 0.5
            else:
                ok = True
            if ok and (best is None or payback < best[0]):
                best = (payback, kind, c)
        if best:
            _, kind, c = best
            if coins < c:
                t += (c - coins) / inc
                coins = c
            coins -= c
            spent_up += c
            lv[kind] += 1
            continue
        if nxt is None:
            # último taladro: agotar las mejoras que quedan (Mochila/Suerte incluidas)
            rest = [(cost(k, drill, lv[k]), k) for k in lv if lv[k] < cap_for(cfg, k, drill)]
            if not rest:
                maxed[drill] = t
                break
            c, kind = min(rest)
            if coins < c:
                t += (c - coins) / inc
                coins = c
            coins -= c; lv[kind] += 1
            continue
        if coins < nxt:
            t += (nxt - coins) / inc
            coins = nxt
        coins -= nxt
        drill += 1
        times[drill] = t
        lv = next_levels(cfg, lv)
        if drill <= 12:  # abre la zona nueva: encargos de la anterior y cofre
            z = drill - 2
            coins += cfg["board"](z, prices) + cfg["chest"](z, prices) * luck
    return times, maxed


def full_upgrades_cost(cfg, drill):
    total = 0
    for kind, (pct, _, growth) in cfg["up"].items():
        for n in range(cap_for(cfg, kind, drill)):
            total += math.floor(max(cfg["prices"][drill - 1], cfg["up_floor"]) * pct * growth ** n)
    return total


def report(cfg):
    print(f"\n=== {cfg['nombre']} ===")
    perfiles = [("normal", 1.0, 1.0), ("con suerte (x3)", 3.0, 1.0), ("principiante", 0.7, 0.7), ("experto y suerte", 3.0, 1.3)]
    res = {n: simulate(cfg, l, s) for n, l, s in perfiles}
    print("taladro  precio        mejoras al máx.  " + "  ".join(f"{n:>17}" for n, _, _ in perfiles))
    for d in range(2, 15):
        row = f"{d:>5}  {cfg['prices'][d-1]:>12,}  {full_upgrades_cost(cfg, d):>14,}  "
        row += "  ".join(f"{res[n][0][d]/60:>13.1f} min" for n, _, _ in perfiles)
        print(row)
    print("todo al máximo:  " + "  ".join(f"{n}: {res[n][1][14]/3600:.1f} h" for n, _, _ in perfiles))
    return res


if __name__ == "__main__":
    report(ANTES)
    try:
        from nuevo import NUEVO
        report(NUEVO)
    except ImportError:
        pass
