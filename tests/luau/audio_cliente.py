"""Prueba el sonido y la música del cliente sin abrir Studio.

Uso, desde la raíz del repositorio:
    py tests/luau/audio_cliente.py

Monta SRC (el código real de studio/src) + tests/luau/audio_cliente.luau (doble de Roblox y
pruebas) y lo ejecuta con el `luau` del PATH. Devuelve 0 solo si pasan todas.
"""
from pathlib import Path
import subprocess
import sys
import tempfile

here = Path(__file__).resolve().parent
src = here.parents[1] / "studio" / "src"
FILES = {
    "sound": "client/Controllers/SoundController.lua",
    "music": "client/Controllers/MusicController.lua",
    "settings": "client/Controllers/AudioSettings.lua",
    "ajustes": "audio/AudioAjustes.server.lua",
    "audioclient": "audio/Audio.client.lua",
    "assets": "shared/Config/Assets.lua",
    "fields": "shared/Config/Fields.lua",
    "zonas": "shared/Zonas.lua",
    "firmas": "shared/Firmas.lua",
    "treasures": "shared/Config/Treasures.lua",
    "lucky": "shared/Config/LuckyBlock.lua",
    "miners": "shared/Config/Miners.lua",
}


def long_string(text: str) -> str:
    level = 1
    while ("]" + "=" * level + "]") in text:
        level += 1
    eq = "=" * level
    return f"[{eq}[{text}]{eq}]"


def main() -> int:
    sys.stdout.reconfigure(encoding="utf-8")
    parts = ["SRC = {}"]
    for key, rel in FILES.items():
        parts.append(f"SRC[{key!r}] = {long_string((src / rel).read_text(encoding='utf-8'))}")
    parts.append((here / "audio_cliente.luau").read_text(encoding="utf-8"))
    with tempfile.TemporaryDirectory() as tmp:
        path = Path(tmp) / "audio_cliente.luau"
        path.write_text("\n".join(parts), encoding="utf-8")
        return subprocess.run(["luau", str(path)]).returncode


if __name__ == "__main__":
    sys.exit(main())
