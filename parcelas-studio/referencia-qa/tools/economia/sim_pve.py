"""Economía del PvE y de los Brainbots con el código real (tools/economia/sim_pve.luau). Sin Studio.

Uso, desde la raíz:
  py tools/economia/sim_pve.py                  6 bajas/min, 400 horas de caza simuladas
  py tools/economia/sim_pve.py --kills 4        jugador más lento
  py tools/economia/sim_pve.py --src C:/otra/src

Dice, por zona, cuánto paga cazar frente a picar (Pve.MINING_COINS_PER_MIN sale de
tools/economia/partida.py, perfil medio) y, por Brainbot, cuántos minutos de picar cuesta y
cuánta caza pide subirlo al máximo. Si cambia la economía de picar, rehaz primero esa tabla.
"""
import argparse
import pathlib
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tests" / "luau"))


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    parser = argparse.ArgumentParser()
    parser.add_argument("--kills", type=int, default=6)
    parser.add_argument("--runs", type=int, default=400)
    parser.add_argument("--src", default=str(ROOT / "studio" / "src"))
    args = parser.parse_args()
    import qa_correr
    qa_correr.SRC = pathlib.Path(args.src).resolve()
    cfg = f"SIM_CFG = {{ kills = {args.kills}, runs = {args.runs} }}\n"
    program = qa_correr.sources_table() + (ROOT / "tests/luau/qa_roblox.luau").read_text(encoding="utf-8")
    program += "\n" + cfg + (ROOT / "tools/economia/sim_pve.luau").read_text(encoding="utf-8")
    with tempfile.TemporaryDirectory() as folder:
        path = pathlib.Path(folder) / "sim_pve.luau"
        path.write_text(program, encoding="utf-8")
        done = subprocess.run([qa_correr.LUAU, str(path)], capture_output=True, text=True, encoding="utf-8", timeout=600)
    if done.returncode != 0:
        print(done.stdout[-3000:])
        print(done.stderr[-3000:])
        raise SystemExit("La simulación ha fallado")
    rows = []
    for line in done.stdout.splitlines():
        if line.startswith("SIM "):
            rows.append(dict(part.split("=", 1) for part in line[4:].split()))
    print(f"Cazar frente a picar ({args.kills} bajas por minuto):")
    for r in rows:
        if r["kind"] == "zona":
            print(f"  zona {int(r['zona']):>2}: picar {int(r['minar']):>10,} /min · cazar {int(r['cazar']):>10,} /min · {float(r['share']) * 100:4.0f} %")
    for r in rows:
        if r["kind"] == "botin":
            print(f"Botín por hora de caza (p10 / p50 / p90): chatarra {r['chatarra_p10']} / {r['chatarra_p50']} / {r['chatarra_p90']}"
                  f" · núcleos {r['nucleos_p10']} / {r['nucleos_p50']} / {r['nucleos_p90']}")
    print("Brainbots (minutos de picar en su zona; caza en minutos de caza):")
    for r in rows:
        if r["kind"] == "bot":
            print(f"  {r['id']:<12} z{int(r['zona']):>2} · comprar {float(r['min_comprar']):5.1f} min ({float(r['precio_vs_taladro']) * 100:3.0f} % del taladro siguiente)"
                  f" · mejoras {float(r['min_mejoras']):5.1f} min · chatarra {r['chatarra']} ({r['min_caza_chatarra']} min de caza)"
                  f" · núcleo {r['nucleos']} ({r['min_caza_nucleo']} min) · x{r['potencia_max']} al máximo")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
