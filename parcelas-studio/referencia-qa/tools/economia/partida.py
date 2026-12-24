"""Simula partidas de DRILLVERSE con el código real de studio/src (tools/economia/partida.luau).

Monta, como tests/luau/qa_correr.py: SOURCES (studio/src/shared y server) + el doble de Roblox
(tests/luau/qa_roblox.luau) + partida.luau, y lo ejecuta con el `luau` del PATH. No usa Studio.

Uso:
  py tools/economia/partida.py                    4 perfiles, 20 partidas, 8 h de juego activo
  py tools/economia/partida.py --runs 40 --hours 4
  py tools/economia/partida.py --src C:/otra/src  otra copia del código (para comparar antes/después)
  py tools/economia/partida.py --guardar fichero.txt   guarda las líneas SIM en bruto
  py tools/economia/partida.py --sin-suerte      sin Bloque de la Suerte (para medir lo que aporta)
  py tools/economia/partida.py --renacer --hours 16   renace en cuanto puede y sigue jugando
"""
import argparse
import os
import pathlib
import statistics
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tests" / "luau"))


PERFILES = ["nuevo", "medio", "avanzado", "malasuerte"]


LUCKY = True
REBIRTH = False


def run_all(src, runs, hours, only=None):
    """Un proceso por perfil, a la vez (cada partida deja tareas vivas en el doble: así va lineal)."""
    from concurrent.futures import ThreadPoolExecutor
    perfiles = [only] if only else PERFILES
    with ThreadPoolExecutor(len(perfiles)) as pool:
        parts = list(pool.map(lambda p: run(src, runs, hours, p), perfiles))
    rows = [r for part in parts for r in part[0]]
    return rows, "\n".join(part[1] for part in parts)


def run(src, runs, hours, only=None):
    import qa_correr
    qa_correr.SRC = pathlib.Path(src).resolve()
    cfg = f"SIM_CFG = {{ runs = {runs}, hours = {hours}, lucky = {'true' if LUCKY else 'false'}, rebirth = {'true' if REBIRTH else 'false'}{', only = %r' % only if only else ''} }}\n".replace("'", '"')
    program = qa_correr.sources_table() + (ROOT / "tests/luau/qa_roblox.luau").read_text(encoding="utf-8")
    program += "\n" + cfg + (ROOT / "tools/economia/partida.luau").read_text(encoding="utf-8")
    with tempfile.TemporaryDirectory() as folder:
        path = pathlib.Path(folder) / "partida.luau"
        path.write_text(program, encoding="utf-8")
        done = subprocess.run([qa_correr.LUAU, str(path)], capture_output=True, text=True, encoding="utf-8", timeout=3600)
    if done.returncode != 0:
        print(done.stdout[-3000:])
        print(done.stderr[-3000:])
        raise SystemExit("La simulación ha fallado")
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
    return rows, done.stdout


def q(values, p):
    values = sorted(v for v in values if v is not None)
    if not values:
        return None
    return values[min(len(values) - 1, max(0, int(round(p * (len(values) - 1)))))]


def fmt_t(s):
    if s is None:
        return "  —  "
    if s < 120:
        return f"{s:4.0f} s"
    if s < 7200:
        return f"{s/60:4.1f} min"
    return f"{s/3600:4.1f} h"


def summary(rows, title):
    print(f"\n######## {title}")
    perfiles = []
    for r in rows:
        if r["perfil"] not in perfiles:
            perfiles.append(r["perfil"])
    for perfil in perfiles:
        rs = [r for r in rows if r["perfil"] == perfil]
        print(f"\n== {perfil} ({len(rs)} partidas). Mediana [P90 = el 10 % más lento]")
        def line(label, key):
            vals = [r.get(key) for r in rs]
            got = [v for v in vals if v is not None]
            miss = len(vals) - len(got)
            extra = f"  ({miss} no llegan)" if miss else ""
            print(f"  {label:<26} {fmt_t(q(got, .5))}  [{fmt_t(q(got, .9))}]{extra}")
        line("primera venta", "firstSale")
        line("taladro 2 (de mano)", "drills2")
        line("primera mejora", "firstUpgrade")
        line("primer robot comprado", "first_robots")
        for d in range(3, 15):
            if any(f"drills{d}" in r for r in rs):
                line(f"taladro {d}", f"drills{d}")
        for z in range(2, 13):
            if any(f"zones{z}" in r for r in rs):
                line(f"zona {z}", f"zones{z}")
        for n in range(1, 10):
            if any(f"renacer{n}" in r for r in rs):
                line(f"renacer {n}", f"renacer{n}")
        med = [q([r.get(f"drills{d}") for r in rs if r.get(f"drills{d}") is not None], .5) for d in range(2, 15)]
        gaps = [(d + 3, b - a) for d, (a, b) in enumerate(zip(med, med[1:])) if a is not None and b is not None]
        if gaps:
            bajadas = [f"{d}" for (d, g), (_, prev) in zip(gaps[1:], gaps) if g < prev * 0.8]
            print("  minutos de un taladro al siguiente (medianas): " + ", ".join(f"{d}: {g/60:.0f}" for d, g in gaps)
                  + (f"   <- se acorta en {', '.join(bajadas)}" if bajadas else "   (siempre igual o más largo)"))
        v1 = [r for r in rs if "venta1_llega" in r]
        if v1:
            llega = sum(r["venta1_llega"] for r in v1)
            print(f"  1.ª venta: alcanza el taladro 2 en {int(llega)}/{len(v1)}; monedas tras ella min {min(r['venta1_monedas'] for r in v1):.0f}, mediana {q([r['venta1_monedas'] for r in v1], .5):.0f}; cobro de la venta+Bujía min {min(r['venta1_cobro'] for r in v1):.0f}; rocas min {min(r['venta1_rocas'] for r in v1):.0f}")
        mpm = []
        for z in range(1, 13):
            vals = [r.get(f"mpm{z}") for r in rs if r.get(f"mpm{z}")]
            if vals:
                mpm.append(f"z{z} {q(vals, .5):,.0f}")
        print("  monedas/min por zona (mediana): " + ", ".join(mpm))
        tot = {k: statistics.mean(r.get(k, 0) for r in rs) for k in rs[0] if k.startswith("src_") or k.startswith("gasto_")}
        ganado = sum(v for k, v in tot.items() if k.startswith("src_")) or 1
        print("  de dónde salen las monedas: " + ", ".join(f"{k[4:]} {v/ganado:.0%}" for k, v in tot.items() if k.startswith("src_")))
        gasto = sum(v for k, v in tot.items() if k.startswith("gasto_")) or 1
        print("  en qué se gastan: " + ", ".join(f"{k[6:]} {v/gasto:.0%}" for k, v in tot.items() if k.startswith("gasto_")))
        if any(r.get("bloques") for r in rs):
            horas = statistics.mean(r["t"] for r in rs) / 3600 or 1
            premios = sorted({k for r in rs for k in r if k.startswith("premio_")})
            print(f"  Bloque de la Suerte: {statistics.mean(r.get('bloques', 0) for r in rs) / horas:.1f} por hora; "
                  + ", ".join(f"{k[7:]} {statistics.mean(r.get(k, 0) for r in rs):.1f}" for k in premios))
            print("  premios de tiempo activos: " + ", ".join(
                f"{k[7:]} {statistics.mean(r.get(k, 0) for r in rs) / statistics.mean(r['t'] for r in rs):.1%}"
                for k in ("tiempo_ores", "tiempo_speed", "tiempo_robots")))
        if any("av_regalo" in r for r in rs):
            rocas = sum(r["rocas"] for r in rs) or 1
            segundos = sum(r["t"] for r in rs) or 1
            def cada(key):
                n = sum(r.get(key, 0) for r in rs)
                return f"1 de cada {rocas / n:.0f} rocas (cada {segundos / n:.0f} s)" if n else "nunca"
            grandes = sum(r.get(k, 0) for r in rs for k in ("av_veta", "av_tesoro", "av_brillante", "av_nuevo", "av_bloque")) or 1
            ganado = sum(r.get("ganado", 0) for r in rs) or 1
            print("  premios al picar:")
            print(f"    regalo de la franja      {cada('av_regalo')}")
            for label, key in (("veta", "av_veta"), ("tesoro", "av_tesoro"), ("brillante", "av_brillante"), ("mineral nuevo", "av_nuevo"), ("Bloque de la Suerte", "av_bloque")):
                print(f"    {label:<24} {cada(key)}")
            print(f"    tarjeta grande (todas)   1 de cada {rocas / grandes:.0f} rocas (cada {segundos / grandes:.0f} s); en pantalla el {sum(r.get('av_segundos', 0) for r in rs) / segundos:.1%} del tiempo")
            print(f"    minerales por roca       {sum(r.get('av_minerales', 0) for r in rs) / rocas:.2f}")
            print(f"    de todas las monedas: vetas {sum(r.get('src_vetas', 0) for r in rs) / ganado:.1%}, tesoros {sum(r.get('tesoros_valor', 0) for r in rs) / ganado:.1%}, Bloque (monedas directas) {sum(r.get('src_suerte', 0) for r in rs) / ganado:.1%}")
        mejoras = sorted({k for r in rs for k in r if k.startswith("mejora_")})
        if mejoras:
            print("  mejoras al acabar (mediana): " + ", ".join(f"{k[7:]} {q([r.get(k, 0) for r in rs], .5):.0f}" for k in mejoras))
        print(f"  al acabar: taladro {q([r['taladro'] for r in rs], .5):.0f}, zona {q([r['zonas'] for r in rs], .5):.0f}, tiempo {fmt_t(q([r['t'] for r in rs], .5))}, rocas {q([r['rocas'] for r in rs], .5):.0f}")


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser()
    ap.add_argument("--src", default=str(ROOT / "studio" / "src"))
    ap.add_argument("--runs", type=int, default=20)
    ap.add_argument("--hours", type=float, default=8)
    ap.add_argument("--perfil")
    ap.add_argument("--guardar")
    ap.add_argument("--titulo", default="")
    ap.add_argument("--sin-suerte", action="store_true")
    ap.add_argument("--renacer", action="store_true")
    a = ap.parse_args()
    global LUCKY, REBIRTH
    LUCKY = not a.sin_suerte
    REBIRTH = a.renacer
    rows, raw = run_all(a.src, a.runs, a.hours, a.perfil)
    if a.guardar:
        pathlib.Path(a.guardar).write_text("\n".join(l for l in raw.splitlines() if l.startswith("SIM ")), encoding="utf-8")
    summary(rows, a.titulo or a.src)


if __name__ == "__main__":
    main()
