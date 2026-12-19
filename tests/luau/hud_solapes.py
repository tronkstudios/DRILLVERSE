"""Mide solapes entre TODAS las piezas del HUD a la vez, sin abrir Studio.

Uso, desde la raíz de qa-clasica:
    py tests/luau/hud_solapes.py            (resumen)
    py tests/luau/hud_solapes.py --todo     (también las medidas de cada pieza)

Las pruebas de tiendas_ui.py miran cada ventana por separado. Esta monta a la vez el código real
de los módulos que ponen algo en pantalla (HudController y sus tiendas, HudLayout, GuideController,
Toasts, QuestController, ZoneController, HotbarController, DropsController, Abilities y los botones
táctiles de CombatController, Renacer, Bloque de la Suerte, Premios, copos de Navidad y Bujía) y,
en PC y en 4 móviles, comprueba que ninguna pieza visible pisa a otra ni se sale de la pantalla,
en los estados de juego que más se ven (normal, picando, mochila llena, premio de tiempo activo,
Renacer listo, cerca de un enemigo, bandeja del menú abierta, Bujía hablando).

Usa el doble de Roblox de tiendas_ui.luau (todo lo anterior a la sección DRILLSHOP) y el `luau`
del PATH. Devuelve 0 solo si no hay solapes. No instala nada.
"""
import pathlib
import shutil
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import tiendas_ui  # noqa: E402  (reutiliza cómo se montan SOURCES e ICON_NAMES)

SRC = tiendas_ui.SRC
MARK = "------------------------------------------------------------------ DRILLSHOP"

# Ganchos solo para la prueba: exportan la función local que pinta los botones táctiles.
HOOKS = {
    "client/Controllers/CombatController": ("\nreturn CombatController", "\nCombatController.__buildUi = buildUi\nreturn CombatController"),
}


def sources() -> str:
    rows = []
    seen = set()

    def add(rel: str, path: pathlib.Path) -> None:
        if rel in seen:
            return
        seen.add(rel)
        text = path.read_text(encoding="utf-8")
        if rel in HOOKS:
            old, new = HOOKS[rel]
            index = text.rindex(old)
            text = text[:index] + new + text[index + len(old):]
        rows.append(f'["{rel}"] = ' + tiendas_ui.long_string(text) + ",")

    for path in sorted((SRC / "shared").rglob("*.lua")):
        add(path.relative_to(SRC).with_suffix("").as_posix(), path)
    for folder in ("client/Controllers", "client/Combat"):
        for path in sorted((SRC / folder).glob("*.lua")):
            add(f"{folder}/{path.stem}", path)
    for name in ("navidad/Navidad.client",):
        path = SRC / f"{name}.lua"
        if path.exists():
            add(name, path)
    return "SOURCES = {\n" + "\n".join(rows) + "\n}\n"


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    luau = shutil.which("luau")
    if not luau:
        print("No encuentro `luau` en el PATH (DrillverseTools).")
        return 2
    double = (HERE / "tiendas_ui.luau").read_text(encoding="utf-8")
    double = double[: double.index(MARK)]
    body = sources() + tiendas_ui.icon_names() + double + (HERE / "hud_solapes.luau").read_text(encoding="utf-8")
    env_all = "1" if "--todo" in sys.argv else "0"
    dump = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--dump=")), None)
    screen = next((a.split("=", 1)[1] for a in sys.argv if a.startswith("--pantalla=")), "PC 1280x720")
    body = (
        f"HUD_TODO = {env_all} == 1\nHUD_DUMP = {('\"' + dump + '\"') if dump else 'nil'}\n"
        f"HUD_DUMP_SCREEN = \"{screen}\"\n" + body
    )
    with tempfile.TemporaryDirectory() as folder:
        script = pathlib.Path(folder) / "hud_solapes_run.luau"
        script.write_text(body, encoding="utf-8")
        result = subprocess.run([luau, str(script)], capture_output=True, text=True, encoding="utf-8")
    print(result.stdout, end="")
    if result.returncode != 0:
        print(result.stderr, end="")
    return result.returncode


if __name__ == "__main__":
    raise SystemExit(main())
