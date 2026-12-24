"""Construcción y comparación local. Python 3.10+ y Rojo 7.7.1."""
import argparse
import collections
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = {"Script", "LocalScript", "ModuleScript"}


def inventory(path):
    scripts, ids, classes = {}, set(), collections.Counter()

    def visit(item, parent):
        kind = item.attrib["class"]
        classes[kind] += 1
        name = item.findtext("Properties/*[@name='Name']", kind)
        key = parent + "/" + name.replace("/", "%2F")
        props = item.find("Properties")
        if props is not None:
            for prop in props:
                if prop.get("name") != "Source":
                    ids.update(re.findall(r"rbxassetid://(\d+)", "".join(prop.itertext())))
        if kind in SCRIPT:
            source = item.findtext("Properties/*[@name='Source']")
            if source is None:
                digest = None
            else:
                digest = hashlib.sha256(source.replace("\r\n", "\n").encode()).hexdigest()
                ids.update(re.findall(r"rbxassetid://(\d+)", source))
            scripts.setdefault(key, []).append((kind, digest))
        for child in item.findall("Item"):
            visit(child, key)

    tree = ET.parse(path)
    if tree.getroot().tag != "roblox":
        raise ValueError("Se necesita un lugar XML de Roblox (.rbxlx)")
    for item in tree.findall("Item"):
        visit(item, "")
    return scripts, sorted(ids), dict(classes)


def compare(reference, export):
    a, _, _ = inventory(reference)
    b, ids, counts = inventory(export)
    common = a.keys() & b.keys()
    uncertain = {k for k in common if len(a[k]) != 1 or len(b[k]) != 1
                 or any(value is None for _, value in a[k] + b[k])}
    changed = {k for k in common - uncertain if a[k] != b[k]}
    return {"solo_exportacion": sorted(b.keys() - a.keys()),
            "solo_compilacion": sorted(a.keys() - b.keys()),
            "distintos": sorted(changed), "revisar": sorted(uncertain),
            "iguales": len(common - changed - uncertain),
            "clases_exportacion": counts, "ids_literales": ids}


def build(project):
    out = ROOT / "builds" / (project + ".rbxlx")
    out.parent.mkdir(exist_ok=True)
    subprocess.run(["rojo", "build", project + ".project.json", "-o", str(out)],
                   cwd=ROOT, check=True)
    scripts = inventory(out)[0]
    for key in ("/ServerScriptService/Server", "/StarterPlayer/StarterPlayerScripts/Client"):
        if key not in scripts:
            raise ValueError("Falta arranque " + key)
    print(project, len(scripts), "rutas de scripts")
    return out


def preview(export):
    with tempfile.TemporaryDirectory() as temp:
        folder = Path(temp)
        config = "syncback.project.json"
        shutil.copyfile(ROOT / config, folder / config)
        for group in ("server", "client", "shared"):
            (folder / ".syncback" / group).mkdir(parents=True)
        for group in ("server", "client"):
            (folder / ".syncback" / group / f"init.{group}.lua").touch()
        subprocess.run(["rojo", "syncback", config, "--input", str(export),
                        "--dry-run", "--list"], cwd=folder, check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compare", type=Path, help="Exportación de Studio en XML")
    parser.add_argument("--project", choices=["default", "world"], default="default")
    parser.add_argument("--preview", action="store_true", help="Previsualizar Syncback")
    args = parser.parse_args()
    if args.preview and not args.compare:
        parser.error("--preview requiere --compare")
    if not args.compare:
        for name in ("default", "world"):
            build(name)
        return
    export = args.compare.resolve(strict=True)
    if export.suffix.lower() != ".rbxlx" or (ROOT / "builds").resolve() in export.parents:
        parser.error("Guarda el original .rbxlx fuera de builds/ antes de comparar")
    report = compare(build(args.project), export)
    output = ROOT / "reports" / (args.project + ".json")
    output.parent.mkdir(exist_ok=True)
    output.write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    print(output)
    if args.preview:
        preview(export)


if __name__ == "__main__":
    main()
