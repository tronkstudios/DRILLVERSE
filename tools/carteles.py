"""Carteles ilustrados: de assets/carteles/<nombre>.png (o .jpg) a studio/src/shared/CartelesImagen.lua.

Cada dibujo se recorta al centro a 3:2, se reduce (mapa 768x512, el resto 384x256) y se guarda como
base64(zstd(paleta RGBA de 256 colores + un índice por píxel)), el mismo formato que IconHD.
Lo pinta client/Controllers/CartelController en las piezas con la etiqueta «CartelDibujado».

Solo viajan al jugador los dibujos cuyo nombre aparece entre comillas en studio/src; el resto queda en reserva.

Uso, desde la raíz del repo:  py tools/carteles.py [--check]
"""
import base64
import re
import sys
from compression import zstd
from pathlib import Path

from PIL import Image, ImageFilter, ImageOps

REPO = Path(__file__).resolve().parents[1]
SRC = REPO / "assets" / "carteles"
LUA = REPO / "studio" / "src" / "shared" / "CartelesImagen.lua"
BIG, SMALL = (768, 512), (384, 256)


def encode(path: Path) -> tuple[int, int, str]:
    w, h = BIG if path.stem.startswith("mapa") else SMALL
    im = ImageOps.fit(Image.open(path).convert("RGB"), (w, h), Image.LANCZOS)
    im = im.filter(ImageFilter.UnsharpMask(radius=0.7, percent=45, threshold=2)).convert("RGBA")
    q = im.quantize(colors=256, method=Image.Quantize.FASTOCTREE)
    palette = bytes(q.getpalette(rawmode="RGBA")[:1024]).ljust(1024, b"\0")
    return w, h, base64.b64encode(zstd.compress(palette + q.tobytes(), level=19)).decode()


def used() -> set[str]:
    names = set()
    for path in (REPO / "studio" / "src").rglob("*.lua"):
        if path != LUA and not path.stem.startswith("Icon"):
            names.update(n for pair in re.findall(r'[Dd]ibujo"?,? ?=?\s*"(\w+)"|"((?:mina|zona|mapa)[A-Z]\w*)"', re.sub(r"--[^\n]*", "", path.read_text(encoding="utf-8"))) for n in pair if n)
    return names


def render() -> str:
    names = used()
    lines = ["-- GENERADO por tools/carteles.py a partir de assets/carteles: no editar a mano.", "return {"]
    for path in sorted(p for p in SRC.iterdir() if p.suffix.lower() in (".png", ".jpg", ".jpeg")):
        if path.stem not in names:
            print("en reserva (ninguna pieza lo usa):", path.stem)
            continue
        w, h, data = encode(path)
        lines.append(f'\t{path.stem} = {{ w = {w}, h = {h}, data = "{data}" }},')
    return "\n".join([*lines, "}", ""])


def main():
    text = render()
    if "--check" in sys.argv:
        ok = LUA.exists() and LUA.read_text(encoding="utf-8") == text
        print("CartelesImagen al día" if ok else "CartelesImagen desactualizado: ejecuta sin --check")
        sys.exit(0 if ok else 1)
    LUA.write_text(text, encoding="utf-8", newline="\n")
    print(text.count("data ="), "carteles,", len(text) // 1024, "KB")


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    main()
