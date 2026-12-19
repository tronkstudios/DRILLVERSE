"""Iconos nítidos sin subir nada: copia de 64x64 con alfa suave de cada icono de la interfaz.

Por qué: mientras los atlas de 256 px (Atlas1-4) no estén subidos con la cuenta dueña del juego,
Icons pintaba los sprites de 24x24 (o 20x20) de IconSprites ampliados a 36-72 px: se veían
pixelados. Este script saca de los mismos atlas una versión de 64x64 que Icons pinta con
EditableImage (una imagen compartida por icono). Si el juego no tiene activado «Allow Mesh / Image
APIs», Icons sigue con los sprites de siempre.

Formato de studio/src/shared/IconHD.lua (generado, no editar a mano):
  size = 64
  icons[nombre] = { p = base64(paleta RGBA, 4 bytes por color), d = base64(RLE: pares cuenta, índice) }

Uso, desde la raíz del repo:  py tools/iconos_hd.py [--check]
"""
import base64
import re
import sys
from pathlib import Path

from PIL import Image

REPO = Path(__file__).resolve().parents[1]
ICONS = REPO / "assets" / "icons"
SRC = REPO / "studio" / "src" / "shared"
LUA = SRC / "IconHD.lua"
N = 64
CELL = 256


def slots() -> list[str]:
    """El orden de celdas de los atlas, tal como lo usa Icons.lua."""
    text = (SRC / "Icons.lua").read_text(encoding="utf-8")
    start = text.index("for i, key in {")
    block = text[start:text.index("} do", start)]
    block = "\n".join(line.split("--")[0] for line in block.splitlines())
    return re.findall(r'"(\w+)"', block)


def sources() -> dict[str, Image.Image]:
    atlases = [ICONS / "pack" / "Pack" / "Atlas1.png", ICONS / "pack" / "Pack" / "Atlas2.png",
               ICONS / "hud3" / "Atlas3.png", ICONS / "generados" / "Atlas4.png"]
    opened = [Image.open(p).convert("RGBA") for p in atlases]
    out = {}
    for i, name in enumerate(slots()):
        atlas = opened[i // 16]
        c = i % 16
        cell = atlas.crop((c % 4 * CELL, c // 4 * CELL, c % 4 * CELL + CELL, c // 4 * CELL + CELL))
        if cell.getbbox():
            out[name] = cell
    for name in ("noticeBag", "noticeGift", "noticeBell", "noticeWarning"):
        out[name] = Image.open(ICONS / "notices" / f"{name}.png").convert("RGBA")
    for name in ("nut", "check"):  # Icons.IMAGES: no están en los atlas
        out[name] = Image.open(ICONS / "caramelo" / f"{name}.png").convert("RGBA")
    return out


def encode(im: Image.Image) -> tuple[str, str]:
    small = im.resize((N, N), Image.LANCZOS)
    # Sin color bajo los píxeles transparentes: comprime mejor y no deja bordes sucios.
    clean = Image.new("RGBA", small.size, (0, 0, 0, 0))
    clean.paste(small, mask=small.split()[3].point(lambda a: 255 if a >= 4 else 0))
    q = clean.quantize(colors=200, method=Image.Quantize.FASTOCTREE)
    used = max(q.tobytes()) + 1
    palette = bytes(q.getpalette(rawmode="RGBA")[: used * 4])
    idx = q.tobytes()
    rle = bytearray()
    i = 0
    while i < len(idx):
        j = i
        while j < len(idx) and idx[j] == idx[i] and j - i < 255:
            j += 1
        rle += bytes([j - i, idx[i]])
        i = j
    return base64.b64encode(palette).decode(), base64.b64encode(bytes(rle)).decode()


def decode(p: str, d: str) -> Image.Image:
    """El mismo algoritmo que Icons.lua, para la hoja de revisión y --check."""
    pal, rle = base64.b64decode(p), base64.b64decode(d)
    px = bytearray()
    for k in range(0, len(rle), 2):
        px += pal[rle[k + 1] * 4: rle[k + 1] * 4 + 4] * rle[k]
    assert len(px) == N * N * 4
    return Image.frombytes("RGBA", (N, N), bytes(px))


def render(icons: dict[str, Image.Image]) -> str:
    lines = [
        "-- GENERADO por tools/iconos_hd.py a partir de los atlas de 256 px: no editar a mano.",
        "-- Copia de 64x64 de cada icono de la interfaz, para pintarlo nítido con EditableImage",
        "-- mientras los atlas no estén subidos. p = paleta RGBA en base64; d = RLE (cuenta, índice) en base64.",
        "return {",
        f"\tsize = {N},",
        "\ticons = {",
    ]
    for name, im in icons.items():
        p, d = encode(im)
        lines.append(f'\t\t{name} = {{ p = "{p}", d = "{d}" }},')
    lines += ["\t},", "}", ""]
    return "\n".join(lines)


def main():
    icons = sources()
    text = render(icons)
    if "--check" in sys.argv:
        ok = LUA.exists() and LUA.read_text(encoding="utf-8") == text
        print("IconHD al día" if ok else "IconHD desactualizado: ejecuta sin --check")
        sys.exit(0 if ok else 1)
    LUA.write_text(text, encoding="utf-8", newline="\n")

    # Hoja de revisión: arriba el sprite de 24 px que se veía, abajo la copia de 64 px, ambos a 48 px.
    names = list(icons)
    cols = 16
    rows = (len(names) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * 120, rows * 120), (58, 66, 88, 255))
    for k, name in enumerate(names):
        x, y = k % cols * 120, k // cols * 120
        old = icons[name].resize((24, 24), Image.LANCZOS)
        old = Image.merge("RGBA", (*old.split()[:3], old.split()[3].point(lambda a: 255 if a >= 110 else 0)))
        sheet.alpha_composite(old.resize((56, 56), Image.NEAREST), (x + 4, y + 30))
        entry = re.search(rf'\t\t{name} = {{ p = "([^"]+)", d = "([^"]+)" }}', text)
        sheet.alpha_composite(decode(entry[1], entry[2]).resize((56, 56), Image.LANCZOS), (x + 60, y + 30))
    out = ICONS / "generados" / "nitidez_antes_despues.png"
    sheet.convert("RGB").save(out)
    print(f"{len(icons)} iconos a {N}x{N}, {len(text) // 1024} KB de Lua; revisión en {out.relative_to(REPO)}")


if __name__ == "__main__":
    main()
