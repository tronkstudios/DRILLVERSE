"""Prueba el menú principal (MainMenu) y su arranque desde IntroController sin abrir Studio.

Uso, desde la raíz de qa-clasica:
    py tests/luau/menu_principal.py

Reutiliza el doble de interfaz de tests/luau/tiendas_ui.luau (todo lo que va antes de sus
pruebas de tiendas) y le añade tests/luau/menu_principal.luau. Ejecuta el código real de
studio/src con el `luau` del PATH. Devuelve 0 solo si todo pasa.
Qué NO comprueba: el dibujo, la cámara de verdad (el doble de CFrame no gira), el sonido real ni
la entrada táctil.
"""
import pathlib
import subprocess
import sys
import tempfile

HERE = pathlib.Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import tiendas_ui  # noqa: E402  (mismo montaje de SOURCES e ICON_NAMES)

MARKER = 'local Drills = load("shared/Config/Drills")'
CLIENT = ["MainMenu", "IntroController", "Ui", "Theme"]


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    if not tiendas_ui.LUAU:
        print("No encuentro `luau` en el PATH (DrillverseTools).")
        return 2
    tiendas_ui.CLIENT = CLIENT
    tiendas_ui.SERVER = []
    double = (HERE / "tiendas_ui.luau").read_text(encoding="utf-8")
    cut = double.find(MARKER)
    if cut < 0:
        print("tiendas_ui.luau ha cambiado: no encuentro el final del doble (" + MARKER + ")")
        return 2
    body = tiendas_ui.sources() + tiendas_ui.icon_names() + double[:cut] + (HERE / "menu_principal.luau").read_text(encoding="utf-8")
    with tempfile.TemporaryDirectory() as folder:
        script = pathlib.Path(folder) / "menu_principal_run.luau"
        script.write_text(body, encoding="utf-8")
        result = subprocess.run([tiendas_ui.LUAU, str(script)], capture_output=True, text=True, encoding="utf-8")
    print(result.stdout, end="")
    if result.returncode != 0:
        print(result.stderr, end="")
    return result.returncode


if __name__ == "__main__":
    sys.exit(main())
