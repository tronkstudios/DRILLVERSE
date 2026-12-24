"""Comprueba los scripts de una copia local que ya se ha leído con tools/extraer.py.

Ejemplo: python tools/instalador/verificar.py snapshots/revision-XXXX
Requiere luau-compile. No abre Studio ni escribe en la copia.
"""
import argparse
from pathlib import Path
import subprocess
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))


def verify(folder):
    from studio_sync.servir_src import ROOT, manifest

    extracted = folder / "src"
    if not extracted.is_dir():
        raise SystemExit(f"No existe {extracted}")
    paths = {}
    for script in extracted.rglob("*.luau"):
        name = script.relative_to(extracted).as_posix().removesuffix(".luau")
        name = name.removesuffix(".server").removesuffix(".client").removesuffix("/init")
        if name in paths:
            raise SystemExit(f"Ruta duplicada {name}")
        paths[name] = script
    entries = manifest()["entries"]
    problems = []
    for entry in entries:
        name = (entry["path"].replace("ReplicatedStorage/Shared/", "shared/")
                .replace("ServerScriptService/", "server/")
                .replace("StarterPlayer/StarterPlayerScripts/", "client/"))
        script = paths.pop(name, None)
        if not script:
            problems.append(f"Falta {name}")
            continue
        if entry["class"] == "Script" and not script.name.endswith(".server.luau"):
            problems.append(f"Clase de servidor incorrecta en {name}")
        if entry["class"] == "LocalScript" and not script.name.endswith(".client.luau"):
            problems.append(f"Clase de cliente incorrecta en {name}")
        if entry["class"] == "ModuleScript" and script.name.endswith((".server.luau", ".client.luau")):
            problems.append(f"Clase de módulo incorrecta en {name}")
        source = Path(ROOT) / entry["file"]
        if script.read_text(encoding="utf-8-sig").rstrip() != source.read_text(encoding="utf-8-sig").rstrip():
            problems.append(f"Difiere {entry['file']}")
    problems.extend(f"Fuera de manifiesto {key}" for key in paths)
    subprocess.run(["luau-compile", "--null", str(extracted)], check=True)
    if problems:
        raise SystemExit("\n".join(problems))
    print(f"{len(entries)} scripts comprobados. Rutas, clases y código coinciden.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    verify(parser.parse_args().folder)
