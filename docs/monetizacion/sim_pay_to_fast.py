"""Cuánto acelera cada compra de PLAN_PAY_TO_FAST.md, con el código real del juego.

Reutiliza tools/economia/partida.luau (GameService, MissionService, Formulas... reales sobre el
doble de Roblox) y le inyecta el efecto de cada compra. No toca el juego ni usa Studio.

  py docs/monetizacion/sim_pay_to_fast.py [--runs 8] [--hours 10]
"""
import argparse, pathlib, statistics, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tests" / "luau"))
import qa_correr  # noqa: E402

ANCHOR = "local rng = Random.new(seed * 31 + 7)"
# Efecto de cada compra, en Luau, dentro de simulate() (data, profile y Formulas ya existen).
EFECTOS = {
    "x2": "data.doubleCoins = true",
    "mochila": "local cap0 = Formulas.backpackCapacity; Formulas.backpackCapacity = function(d) return math.floor(cap0(d) * 1.5) end",
    "vendedor": "profile = table.clone(profile); profile.trip = 3",
    "huecos": "data.mine.ExtraSlots = 4",
    "turbo": "local hps0 = Formulas.hitsPerSecond; Formulas.hitsPerSecond = function(d) return hps0(d) * 1.25 end",
}
VARIANTES = {
    "gratis": [],
    "monedas x2": ["x2"],
    "mochila x1,5": ["mochila"],
    "vendedor de bolsillo": ["vendedor"],
    "4 huecos de robot": ["huecos"],
    "taladro +25 % (referencia)": ["turbo"],
    "mochila + vendedor": ["mochila", "vendedor"],
    "todo (x2 + mochila + vendedor + huecos)": ["x2", "mochila", "vendedor", "huecos"],
}
HITOS = [("zona 2", "zones2"), ("zona 4", "zones4"), ("zona 8", "zones8"), ("zona 12", "zones12"), ("taladro 14", "drills14")]


def run(efectos, perfil, runs, hours):
    luau = (ROOT / "tools/economia/partida.luau").read_text(encoding="utf-8")
    assert ANCHOR in luau
    # Los envoltorios de Formulas se deshacen al acabar la partida: cada partida crea su mundo (H.server).
    luau = luau.replace(ANCHOR, ANCHOR + "\n\t" + "\n\t".join(EFECTOS[e] for e in efectos), 1)
    cfg = f'SIM_CFG = {{ runs = {runs}, hours = {hours}, lucky = true, rebirth = false, only = "{perfil}" }}\n'
    program = qa_correr.sources_table() + (ROOT / "tests/luau/qa_roblox.luau").read_text(encoding="utf-8") + "\n" + cfg + luau
    with tempfile.TemporaryDirectory() as folder:
        path = pathlib.Path(folder) / "p.luau"
        path.write_text(program, encoding="utf-8")
        done = subprocess.run([qa_correr.LUAU, str(path)], capture_output=True, text=True, encoding="utf-8", timeout=3600)
    if done.returncode != 0:
        raise SystemExit(done.stdout[-2000:] + done.stderr[-2000:])
    rows = []
    for line in done.stdout.splitlines():
        if line.startswith("SIM "):
            row = {}
            for part in line[4:].split():
                k, v = part.split("=", 1)
                try:
                    row[k] = float(v)
                except ValueError:
                    row[k] = v
            rows.append(row)
    return rows


def med(rows, key, hours):
    vals = [r.get(key) for r in rows]
    if sum(v is None for v in vals) * 2 > len(vals):
        return None  # más de la mitad no llega
    return statistics.median([v if v is not None else hours * 3600 for v in vals])


def fmt(s):
    if s is None:
        return "no llega"
    return f"{s/60:.1f} min" if s < 7200 else f"{s/3600:.1f} h"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--runs", type=int, default=8)
    ap.add_argument("--hours", type=float, default=10)
    a = ap.parse_args()
    jobs = [(p, n) for p in ("nuevo", "medio") for n in VARIANTES]
    with ThreadPoolExecutor(6) as pool:
        res = list(pool.map(lambda j: run(VARIANTES[j[1]], j[0], a.runs, a.hours), jobs))
    data = dict(zip(jobs, res))
    for perfil in ("nuevo", "medio"):
        print(f"\n## Perfil {perfil} ({a.runs} partidas, {a.hours:g} h; mediana y cuánto ahorra frente a gratis)\n")
        print("| Compra | " + " | ".join(h for h, _ in HITOS) + " |")
        print("|---|" + "---|" * len(HITOS))
        base = {k: med(data[(perfil, "gratis")], k, a.hours) for _, k in HITOS}
        for name in VARIANTES:
            cells = []
            for _, k in HITOS:
                m = med(data[(perfil, name)], k, a.hours)
                cell = fmt(m)
                if name != "gratis" and m and base[k]:
                    cell += f" ({(1 - m / base[k]) * 100:+.0f} %)".replace("+", "−").replace("−-", "+")
                cells.append(cell)
            print(f"| {name} | " + " | ".join(cells) + " |")


main()
