"""Extrae código y GemKit del lugar principal a snapshots/ sin escribir en src/."""
import argparse
import json
from pathlib import Path
import shutil
import subprocess
import tempfile

from places import ROOT, build, compare


def extract(place):
    place = place.resolve(strict=True)
    if place.suffix.lower() not in {".rbxl", ".rbxlx"}:
        raise ValueError("Se necesita una copia .rbxl o .rbxlx del lugar principal")
    reference = build("default")
    folder = ROOT / "snapshots"
    folder.mkdir(exist_ok=True)
    target = Path(tempfile.mkdtemp(prefix="revision-", dir=folder))
    print("Copia local de revisión:", target, flush=True)
    config = target / "actual.project.json"
    shutil.copyfile(ROOT / "extraccion.project.json", config)
    for name in ("shared", "server", "client"):
        (target / "src" / name).mkdir(parents=True)
    command = ["rojo", "syncback", config.name, "--input", str(place)]
    subprocess.run(command + ["--dry-run", "--list"], cwd=target, check=True)
    print("Revisa la lista. Solo se debe escribir en la nueva copia local.", flush=True)
    subprocess.run(command, cwd=target, check=True)
    if not any((target / "src").rglob("*.luau")):
        raise SystemExit("Sin scripts extraídos. Comprueba si se canceló la operación.")
    result = target / "codigo.rbxlx"
    subprocess.run(["rojo", "build", config.name, "-o", result.name], cwd=target, check=True)
    report = compare(reference, result)
    (target / "comparacion.json").write_text(
        json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print("Comparación limitada a las raíces extraídas. El mapa queda en el original.")
    for key in ("solo_exportacion", "solo_compilacion", "distintos", "revisar", "iguales"):
        value = report[key]
        print(key, len(value) if isinstance(value, list) else value)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("place", type=Path)
    extract(parser.parse_args().place)
