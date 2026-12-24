"""Iconos nítidos sin subir nada: copia de 128x128 con alfa suave de cada icono de la interfaz.

Por qué: mientras los atlas de 256 px (Atlas1-4) no estén subidos con la cuenta dueña del juego,
Icons pintaba los sprites de 24x24 (o 20x20) de IconSprites ampliados a 36-72 px: se veían
pixelados. Este script saca de los mismos atlas una versión de 128x128 que Icons pinta con
EditableImage (una imagen compartida por icono). 128 px: los iconos del HUD miden 26-86 puntos y en
un móvil cada punto son 2-3 píxeles de pantalla; con 64 px se veían borrosos. Si el juego no tiene
activado «Allow Mesh / Image APIs», Icons sigue con los sprites de siempre.

Formato de studio/src/shared/IconHD.lua (generado, no editar a mano):
  size = 128, format = "zstd"
  icons[nombre] = base64(zstd(paleta de 256 colores RGBA = 1024 bytes, luego un índice por píxel))
Icons lo abre con EncodingService:Base64Decode y :DecompressBuffer(…, Enum.CompressionAlgorithm.Zstd).
Reducción: alfa premultiplicado (sin halos), Lanczos, enfoque suave solo del color, 256 colores.

Uso, desde la raíz del repo:  py tools/iconos_hd.py [--check]
"""
import base64
import re
import sys
from compression import zstd
from pathlib import Path

from PIL import Image, ImageFilter

REPO = Path(__file__).resolve().parents[1]
ICONS = REPO / "assets" / "icons"
SRC = REPO / "studio" / "src" / "shared"
LUA = SRC / "IconHD.lua"
N = 128
PAD = 12 / 256  # aire alrededor del dibujo, como los atlas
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


def framed(im: Image.Image) -> Image.Image:
    """Recorta por lo opaco y lo centra en un cuadrado con PAD de aire, a la resolución original."""
    box = im.split()[3].point(lambda a: 255 if a > 8 else 0).getbbox()
    im = im.crop(box)
    side = max(im.size)
    full = round(side / (1 - 2 * PAD))
    sq = Image.new("RGBA", (full, full), (0, 0, 0, 0))
    sq.alpha_composite(im, ((full - im.width) // 2, (full - im.height) // 2))
    return sq


def reduce(im: Image.Image) -> Image.Image:
    """A N px sin halos (alfa premultiplicado), con un enfoque suave del color y sin restos bajo el transparente."""
    small = im.convert("RGBa").resize((N, N), Image.LANCZOS, reducing_gap=3.0).convert("RGBA")
    r, g, b, a = small.split()
    rgb = Image.merge("RGB", (r, g, b)).filter(ImageFilter.UnsharpMask(radius=0.7, percent=45, threshold=2))
    small = Image.merge("RGBA", (*rgb.split(), a))
    clean = Image.new("RGBA", small.size, (0, 0, 0, 0))
    clean.paste(small, mask=a.point(lambda v: 255 if v >= 4 else 0))
    return clean


def encode(im: Image.Image) -> str:
    """im ya reducida a N px (reduce) o una celda de 256 px de los atlas, que se reduce aquí."""
    small = im if im.size == (N, N) else reduce(im)
    q = small.quantize(colors=256, method=Image.Quantize.FASTOCTREE)
    palette = bytes(q.getpalette(rawmode="RGBA")[:1024]).ljust(1024, b"\0")
    return base64.b64encode(zstd.compress(palette + q.tobytes(), level=19)).decode()


def decode(text: str) -> Image.Image:
    """El mismo algoritmo que Icons.lua, para la hoja de revisión y --check."""
    raw = zstd.decompress(base64.b64decode(text))
    assert len(raw) == 1024 + N * N, "tamaño descomprimido"
    pal, idx = raw[:1024], raw[1024:]
    px = b"".join(pal[i * 4: i * 4 + 4] for i in idx)
    return Image.frombytes("RGBA", (N, N), px)


def verify(name: str, text: str, min_solid: float = 0.2) -> list[str]:
    """Lo que antes comprobaba la prueba de Luau: esquinas transparentes y algo de dibujo opaco."""
    im = decode(text)
    a = im.split()[3]
    problems = []
    if max(a.getpixel(p) for p in ((0, 0), (N - 1, 0), (0, N - 1), (N - 1, N - 1))) > 0:
        problems.append(f"{name}: esquina opaca")
    if sum(1 for v in a.tobytes() if v > 200) < N * N * min_solid:
        problems.append(f"{name}: casi vacío")
    return problems


def render(icons: dict[str, Image.Image]) -> str:
    lines = [
        "-- GENERADO por tools/iconos_hd.py a partir de los atlas de 256 px: no editar a mano.",
        f"-- Copia de {N}x{N} de cada icono de la interfaz, para pintarlo nítido con EditableImage",
        "-- mientras los atlas no estén subidos. base64(zstd(paleta RGBA de 256 colores + un índice por píxel)).",
        "return {",
        f"\tsize = {N},",
        '\tformat = "zstd",',
        "\ticons = {",
    ]
    for name, im in icons.items():
        lines.append(f'\t\t{name} = "{encode(im)}",')
    lines += ["\t},", "}", ""]
    return "\n".join(lines)


def main():
    icons = sources()
    text = render(icons)
    problems = [m for name, s in re.findall(r'\t\t(\w+) = "([^"]+)"', text) for m in verify(name, s)]
    if problems:
        print("\n".join(problems))
        sys.exit(1)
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
        entry = re.search(rf'\t\t{name} = "([^"]+)"', text)
        sheet.alpha_composite(decode(entry[1]).resize((56, 56), Image.LANCZOS), (x + 60, y + 30))
    out = ICONS / "generados" / "nitidez_antes_despues.png"
    sheet.convert("RGB").save(out)
    print(f"{len(icons)} iconos a {N}x{N}, {len(text) // 1024} KB de Lua; revisión en {out.relative_to(REPO)}")


if __name__ == "__main__":
    main()
