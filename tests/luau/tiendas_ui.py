"""Prueba las tiendas (DrillShop, RobotShop, RobuxShop) y PanelNav sin abrir Studio.

Uso, desde la raíz de qa-clasica:
    py tests/luau/tiendas_ui.py

Monta SOURCES (studio/src/shared y los controladores de interfaz como texto), ICON_NAMES (los
iconos que registra Shared.Icons) y tests/luau/tiendas_ui.luau, y lo ejecuta con el `luau` del
PATH. Devuelve 0 solo si todo pasa. No instala nada.
"""
import os
import pathlib
import re
import shutil
import subprocess
import sys
import tempfile

ROOT = pathlib.Path(__file__).resolve().parents[2]
SRC = pathlib.Path(os.environ["QA_SRC"]).resolve() if os.environ.get("QA_SRC") else ROOT / "studio" / "src"
HERE = ROOT / "tests" / "luau"
LUAU = shutil.which("luau")
SERVER = ["TravelService", "BosqueService"]
CLIENT = ["DrillShop", "RobotShop", "RobuxShop", "Inventory", "LuckPanel", "HudLayout", "ZoneController", "ZonaAmbiente", "TravelController", "Motion", "Juice", "RenacerFx", "UiKit", "Ui", "Theme", "PanelNav",
          "RenacerController", "CajaController", "SuerteController"]


def long_string(text: str) -> str:
    level = 0
    while ("]" + "=" * level + "]") in text:
        level += 1
    eq = "=" * level
    return f"[{eq}[\n{text}]{eq}]"


def sources() -> str:
    rows = []
    for path in sorted((SRC / "shared").rglob("*.lua")):
        rel = path.relative_to(SRC).with_suffix("").as_posix()
        rows.append(f'["{rel}"] = ' + long_string(path.read_text(encoding="utf-8")) + ",")
    for name in CLIENT:
        path = SRC / "client" / "Controllers" / f"{name}.lua"
        rows.append(f'["client/Controllers/{name}"] = ' + long_string(path.read_text(encoding="utf-8")) + ",")
    for name in SERVER:
        path = SRC / "server" / "Services" / f"{name}.lua"
        rows.append(f'["server/Services/{name}"] = ' + long_string(path.read_text(encoding="utf-8")) + ",")
    return "SOURCES = {\n" + "\n".join(rows) + "\n}\n"


def icon_names() -> str:
    text = (SRC / "shared" / "Icons.lua").read_text(encoding="utf-8")
    names = set()
    block = re.search(r"for i, key in \{(.*?)\} do", text, re.S)
    names.update(re.findall(r'"([a-zA-Z]+)"', block.group(1)))
    for table in ("ALIAS", "IMAGES"):
        found = re.search(table + r"\s*=\s*\{(.*?)\}", text, re.S)
        if found:
            names.update(re.findall(r"(\w+)\s*=", found.group(1)))
    sprites = (SRC / "shared" / "IconSprites.lua").read_text(encoding="utf-8")
    names.update(re.findall(r'^\t\[?"?(\w+)"?\]?\s*=\s*\{', sprites, re.M))
    return "ICON_NAMES = {" + ", ".join(f'["{n}"] = true' for n in sorted(names)) + "}\n"


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    if not LUAU:
        print("No encuentro `luau` en el PATH (DrillverseTools).")
        return 2
    body = sources() + icon_names() + (HERE / "tiendas_ui.luau").read_text(encoding="utf-8")
    with tempfile.TemporaryDirectory() as folder:
        script = pathlib.Path(folder) / "tiendas_ui_run.luau"
        script.write_text(body, encoding="utf-8")
        result = subprocess.run([LUAU, str(script)], capture_output=True, text=True, encoding="utf-8")
    print(result.stdout, end="")
    if result.returncode != 0:
        print(result.stderr, end="")
    return result.returncode


if __name__ == "__main__":
    raise SystemExit(main())
