"""Diagnóstico local de inicio. No instala, sincroniza ni publica nada."""
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]


def exports(root):
    folders = [root, root / "snapshots"]
    if root.parent.name.casefold() == "drillverse":
        folders.append(root.parent)
    for folder in folders:
        if folder.is_dir():
            for path in sorted(folder.iterdir()):
                if path.is_file() and path.suffix.lower() in {".rbxlx", ".rbxl"}:
                    yield path


def version(program):
    if not shutil.which(program):
        return ""
    try:
        result = subprocess.run([program, "--version"], capture_output=True,
                                text=True, timeout=10)
        return result.stdout.strip() if result.returncode == 0 else ""
    except (OSError, subprocess.TimeoutExpired):
        return ""


def main():
    print("DRILLVERSE | Preparación local · docs/INICIO.md")
    git = version("git")
    rojo = version("rojo")
    print("Python", sys.version.split()[0])
    print(git or "Falta Git. Consulta el paso 1.")
    print(rojo or "Falta Rojo en PATH. Consulta el paso 2.")
    if sys.version_info < (3, 10):
        print("Instala Python 3.10 o posterior.")
    if rojo and not re.fullmatch(r"rojo 7\.7\.1", rojo, re.I):
        print("Versión distinta de la probada (7.7.1). Revisa el paso 2.")
    if git:
        subprocess.run(["git", "status", "--short", "--branch"], cwd=ROOT, check=False)
    files = list(exports(ROOT))
    if files:
        print("Posibles copias locales. Confirma su origen antes de comparar.")
        for path in files:
            print(path.name, "-", path.stat().st_size, "bytes")
            if path.suffix.lower() == ".rbxl":
                print(f'Si es el principal: py tools/extraer.py "{path}"')
    else:
        print("Sin exportaciones en las carpetas de entrada comprobadas.")
    print("Comprueba en Studio si aparece Plugins > Rojo. Usa una copia local.")
    print("Siguiente paso: sigue docs/INICIO.md para compilar y conectar.")


if __name__ == "__main__":
    main()
