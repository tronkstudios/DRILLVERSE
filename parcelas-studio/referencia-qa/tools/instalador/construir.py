"""Construye el instalador de Studio: un modelo .rbxm con los scripts que cambian respecto a una
copia del place y un módulo que los instala con respaldo (ver Instalar.lua).

    python3 tools/instalador/construir.py snapshots/revision-XXXX salida.rbxm [--rojo ruta/rojo]

`snapshots/revision-XXXX` es la carpeta que deja tools/extraer.py al leer el .rbxl del place.
Solo entran los scripts de studio/src que son distintos de los del place (o que no existen en él).
"""
import argparse
import json
import pathlib
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = ROOT / "studio" / "src"


# Módulos que esta actualización AÑADE al place. Cualquier otro archivo que no exista en el
# place se deja fuera a propósito.
NUEVOS = {
    "StarterPlayer/StarterPlayerScripts/Client/Controllers/DropsController",
    "StarterPlayer/StarterPlayerScripts/Client/Controllers/RockLabels",
    "StarterPlayer/StarterPlayerScripts/Client/Controllers/Theme",
    "ReplicatedStorage/Shared/Config/Drops",
    "ReplicatedStorage/Shared/HudPixels",
    "ReplicatedStorage/Shared/MineralSprites",
    "ServerScriptService/Server/Services/SellLogic",
}


def place_path(rel: pathlib.PurePosixPath):
    """Ruta en el place y archivo de la extracción para un archivo de studio/src."""
    parts = rel.with_suffix("").parts
    if rel.as_posix() == "client/init.client.lua":
        return "StarterPlayer/StarterPlayerScripts/Client", "client/Client/init.client.luau"
    if rel.as_posix() == "server/init.server.lua":
        return "ServerScriptService/Server", "server/Server/init.server.luau"
    if parts[0] == "client" and parts[1] in ("Controllers", "Combat"):
        return "StarterPlayer/StarterPlayerScripts/Client/" + "/".join(parts[1:]), "client/Client/" + "/".join(parts[1:]) + ".luau"
    if parts[0] == "server" and parts[1] == "Services":
        return "ServerScriptService/Server/" + "/".join(parts[1:]), "server/Server/" + "/".join(parts[1:]) + ".luau"
    if parts[0] == "shared":
        return "ReplicatedStorage/Shared/" + "/".join(parts[1:]), "shared/" + "/".join(parts[1:]) + ".luau"
    return None, None  # navidad/, robots/, audio/: no los toca esta actualización


def checksum(text: str):
    data = text.replace("\r", "").rstrip().encode("utf-8")  # igual que Instalar.lua
    total = 0
    for byte in data:
        total = (total * 31 + byte) % 2147483647
    return [total, len(data)]


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("revision")
    parser.add_argument("salida")
    parser.add_argument("--rojo", default=shutil.which("rojo") or "rojo")
    parser.add_argument("--version", default="2026-12-17")
    args = parser.parse_args()
    snapshot = pathlib.Path(args.revision) / "src"
    files = []
    with tempfile.TemporaryDirectory() as folder:
        work = pathlib.Path(folder)
        (work / "Codigo").mkdir()
        for path in sorted(SRC.rglob("*.lua")):
            rel = pathlib.PurePosixPath(path.relative_to(SRC).as_posix())
            target, extracted = place_path(rel)
            if not target:
                continue
            new = path.read_text(encoding="utf-8")
            old_file = snapshot / extracted
            base = None
            if not old_file.exists() and target not in NUEVOS:
                continue  # está en GitHub pero el place lo quitó (tutorial antiguo): no se reinstala
            if old_file.exists():
                old = old_file.read_text(encoding="utf-8")
                if old.replace("\r", "").rstrip() == new.replace("\r", "").rstrip():
                    continue
                base = checksum(old)
            ident = "S%03d" % (len(files) + 1)
            (work / "Codigo" / (ident + ".lua")).write_text(new, encoding="utf-8")
            files.append({"id": ident, "path": target, "base": base})
        lines = ["-- Generado por tools/instalador/construir.py. No editar.", "return {", '\tversion = "%s",' % args.version, "\tfiles = {"]
        for item in files:
            base = "{ %d, %d }" % tuple(item["base"]) if item["base"] else "nil"
            lines.append('\t\t{ id = "%s", path = "%s", base = %s },' % (item["id"], item["path"], base))
        lines += ["\t},", "}", ""]
        (work / "Manifiesto.lua").write_text("\n".join(lines), encoding="utf-8")
        shutil.copy(ROOT / "tools" / "instalador" / "Instalar.lua", work / "Instalar.lua")
        (work / "default.project.json").write_text(json.dumps({
            "name": "ActualizacionDrillverse",
            "tree": {"$className": "Folder", "Instalar": {"$path": "Instalar.lua"}, "Manifiesto": {"$path": "Manifiesto.lua"}, "Codigo": {"$path": "Codigo"}},
        }), encoding="utf-8")
        done = subprocess.run([args.rojo, "build", str(work), "-o", str(pathlib.Path(args.salida).resolve())], capture_output=True, text=True)
        if done.returncode != 0:
            sys.exit(done.stdout + done.stderr)
    for item in files:
        print(("cambia " if item["base"] else "nuevo  ") + item["path"])
    print("%d scripts -> %s" % (len(files), args.salida))


if __name__ == "__main__":
    main()
