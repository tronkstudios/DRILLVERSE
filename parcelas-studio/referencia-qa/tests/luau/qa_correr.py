"""Ejecuta las pruebas QA del servidor (tests/luau/qa_*.luau) con Luau suelto, sin Studio.

Uso, desde la raíz de qa-pr3:
    py tests/luau/qa_correr.py            # todas, incluido el prototipo
    py tests/luau/qa_correr.py --jugable  # solo módulos incluidos en la copia
    py tests/luau/qa_correr.py ventas     # solo las que tengan «ventas» en el nombre

Cada prueba se monta así: SOURCES (todo studio/src/shared y studio/src/server como texto) +
tests/luau/qa_roblox.luau (el doble de Roblox) + la prueba. Así se ejecuta el código real de
GameService, DataService, TutorialService... sobre un mundo de mentira.
Devuelve 0 solo si todas pasan. No instala nada: usa el `luau` que ya haya en el PATH.
"""
import os
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
# QA_SRC=otra/carpeta/src prueba otra copia (p. ej. la versión anterior para comparar).
SRC = pathlib.Path(os.environ["QA_SRC"]).resolve() if os.environ.get("QA_SRC") else ROOT / "studio" / "src"
HERE = ROOT / "tests" / "luau"
LUAU = shutil.which("luau") or shutil.which("luau", path="/tmp/bin")


def long_string(text: str) -> str:
    level = 0
    while ("]" + "=" * level + "]") in text:
        level += 1
    eq = "=" * level
    return f"[{eq}[\n{text}]{eq}]"


def sources_table() -> str:
    rows = []
    for folder in ("shared", "server"):
        for path in sorted((SRC / folder).rglob("*.lua")) + sorted((SRC / folder).rglob("*.luau")):
            rel = path.relative_to(SRC).with_suffix("").as_posix()
            if rel.endswith("/init") or rel.endswith(".server") or rel.endswith(".client"):
                continue
            rows.append(f'["{rel}"] = ' + long_string(path.read_text(encoding="utf-8")) + ",")
    return "local SOURCES = {\n" + "\n".join(rows) + "\n}\n"


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    if not LUAU:
        print("No encuentro `luau` en el PATH. Instálalo (o usa el de DrillverseTools) y repite.")
        return 2
    wanted = sys.argv[1] if len(sys.argv) > 1 else ""
    jugable = wanted == "--jugable"
    if jugable:
        wanted = ""
    tests = [p for p in sorted(HERE.glob("qa_*.luau")) if p.name != "qa_roblox.luau" and wanted in p.stem]
    # TutorialService no se instala en el juego. Conservar su prueba separada hasta que
    # el prototipo se conecte a Onboarding. La guía actual se prueba en qa_bujia_activa.
    if jugable and any(p.name == "qa_tutorial.luau" for p in tests):
        print("Prototipo excluido del place. Ejecutar aparte con qa_correr.py tutorial (listener pendiente).")
        tests = [p for p in tests if p.name != "qa_tutorial.luau"]
    if not tests:
        print("No hay pruebas que coincidan con", repr(wanted))
        return 2
    print("Código probado:", SRC)
    prelude = sources_table() + (HERE / "qa_roblox.luau").read_text(encoding="utf-8")
    failed = []
    with tempfile.TemporaryDirectory() as folder:
        for test in tests:
            program = prelude + "\n-- ==== " + test.name + "\n" + test.read_text(encoding="utf-8")
            path = pathlib.Path(folder) / test.name
            path.write_text(program, encoding="utf-8")
            print(f"\n=== {test.name}")
            done = subprocess.run([LUAU, str(path)], capture_output=True, text=True, encoding="utf-8", timeout=600)
            print(done.stdout.rstrip())
            if done.returncode != 0:
                print(done.stderr.rstrip())
                failed.append(test.name)
    print("\nResumen:", "todo bien" if not failed else "fallan " + ", ".join(failed))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
