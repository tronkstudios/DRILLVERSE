"""Pruebas locales de Parcelas. Python 3 y luau en el PATH, sin acceso a Roblox."""
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

HERE = Path(__file__).resolve().parent
SRC = HERE.parent / "src"
sys.path.insert(0, str(HERE.parents[1] / "tests" / "luau"))
import qa_correr as qa


def main():
    if not qa.LUAU:
        raise SystemExit("Falta luau en el PATH")
    suites = sorted(HERE.glob("qa_*.luau"))
    if sys.argv[1:]:
        suites = [p for p in suites if any(f in p.stem for f in sys.argv[1:])]
    if not suites:
        raise SystemExit("No hay suites que coincidan")
    failed = []
    with tempfile.TemporaryDirectory() as work:
        root = Path(work)
        qa.SRC = root
        for source, dest in (("shared", "shared"), ("server/Server", "server")):
            shutil.copytree(SRC / source, root / dest)
        prelude = qa.sources_table() + (qa.HERE / "qa_roblox.luau").read_text(encoding="utf-8")
        for test in suites:
            file = root / test.name
            file.write_text(prelude + "\n" + test.read_text(encoding="utf-8"), encoding="utf-8")
            print("==", test.name, flush=True)
            if subprocess.run([qa.LUAU, str(file)], timeout=600).returncode:
                failed.append(test.name)
    if failed:
        print("Fallo en", ", ".join(failed))
    print("Suites correctas", len(suites) - len(failed), "de", len(suites))
    return int(bool(failed))


if __name__ == "__main__":
    raise SystemExit(main())
