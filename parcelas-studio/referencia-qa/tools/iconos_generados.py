"""Prepara los iconos nuevos de la interfaz y los respaldos de hud3 (sin subir nada a Roblox).

Entrada:
  assets/icons/generados/originales/<nombre>_<variante>.png  originales de 1024 px generados con IA
                                                             (Higgsfield, estilo del pack como referencia)
  assets/icons/hud3/*.png                                    los 16 iconos de hud3 (Atlas3)
  assets/icons/Nuevos/comfort.png, sound_off.png             dos iconos del pack que no estaban en el juego

Salida:
  assets/icons/generados/<nombre>.png      256x256 con 12 px de aire, igual que el pack (para subir)
  assets/icons/generados/Atlas4.png        4x4 celdas de 256 px; su ID va en Icons.ATLAS[4] (ahora 0)
  assets/icons/generados/revision.png      hoja para revisar a ojo a 256, 48, 32 y 24 px
  studio/src/shared/IconSprites.lua        bloque «iconos_generados» al final: sprites de 24x24 de los 16
                                           de hud3 y de los de Atlas4, para pintar sin imagen subida.

Uso, desde la raíz del repo:  py tools/iconos_generados.py [--check]
--check no escribe: comprueba que cada icono tiene original, que el fondo es transparente y que el
bloque de IconSprites está al día.
"""
import string
import sys
from pathlib import Path

from PIL import Image

REPO = Path(__file__).resolve().parents[1]
ICONS = REPO / "assets" / "icons"
OUT = ICONS / "generados"
LUA = REPO / "studio" / "src" / "shared" / "IconSprites.lua"
SIZE, PAD, SPRITE, ALPHA_CUT = 256, 12, 24, 110
BEGIN = "\t-- >>> iconos_generados.py: no editar a mano (py tools/iconos_generados.py)"
END = "\t-- <<< iconos_generados.py"

# Orden fijo de Atlas4 (celda = posición). El nombre es la clave de Icons.
ATLAS4 = [
    ("talk", OUT / "originales" / "talk_a.png"),        # hablar con Bujía, cobrar encargo
    ("sound", OUT / "originales" / "sound_d.png"),      # sonido encendido / efectos
    ("unlock", OUT / "originales" / "unlock_b.png"),    # zona o mejora desbloqueada
    ("zone", OUT / "originales" / "zone_b.png"),        # ir a la siguiente zona / entrada de mina
    ("tap", OUT / "originales" / "tap_b.png"),          # «toca aquí» para la guía de niños
    ("comfort", ICONS / "Nuevos" / "comfort.png"),      # opciones de comodidad
    ("soundOff", ICONS / "Nuevos" / "sound_off.png"),   # sonido apagado
]
HUD3 = ["close", "arrow", "route", "menu", "alert", "info", "level", "luck",
        "speed", "boost", "follow", "storage", "scrap", "vault", "megavein", "portal"]


def framed(path: Path) -> Image.Image:
    """Recorta por los píxeles opacos y centra en 256 px con PAD de aire, sin deformar."""
    im = Image.open(path).convert("RGBA")
    alpha = im.split()[3].point(lambda a: 255 if a > 8 else 0)
    box = alpha.getbbox()
    assert box, f"{path.name}: vacío"
    im = im.crop(box)
    side = SIZE - 2 * PAD
    scale = side / max(im.size)
    im = im.resize((max(1, round(im.width * scale)), max(1, round(im.height * scale))), Image.LANCZOS)
    cell = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    cell.alpha_composite(im, ((SIZE - im.width) // 2, (SIZE - im.height) // 2))
    return cell


def sprite(im: Image.Image, n: int = SPRITE):
    """Igual que assets/icons/caramelo/sprites.py: 16 colores, «.» transparente."""
    small = im.resize((n, n), Image.LANCZOS)
    alpha = small.split()[3]
    rgb = Image.new("RGB", small.size, (0, 0, 0))
    rgb.paste(small, mask=alpha)
    q = rgb.quantize(colors=16, method=Image.Quantize.MEDIANCUT)
    pal, px, a = q.getpalette(), q.load(), alpha.load()
    letters, used, rows = string.ascii_letters, {}, []
    for y in range(n):
        row = ""
        for x in range(n):
            if a[x, y] < ALPHA_CUT:
                row += "."
                continue
            i = px[x, y]
            used.setdefault(i, letters[len(used)])
            row += used[i]
        rows.append(row)
    palette = ", ".join(f"{used[i]} = Color3.fromRGB({pal[3 * i]}, {pal[3 * i + 1]}, {pal[3 * i + 2]})" for i in used)
    return palette, rows


def lua_block(cells: dict) -> str:
    out = [BEGIN, "\t-- Respaldos de 24x24 de hud3 (Atlas3) y de los iconos nuevos (assets/icons/generados, Atlas4)."]
    for name, im in cells.items():
        palette, rows = sprite(im)
        out.append(f"\t{name} = {{\n\t\tpalette = {{ {palette} }},\n\t\trows = {{")
        out += [f'\t\t\t"{r}",' for r in rows]
        out.append("\t\t},\n\t},")
    out.append(END)
    return "\n".join(out)


def with_block(text: str, block: str) -> str:
    if BEGIN in text:
        start = text.index(BEGIN)
        stop = text.index(END) + len(END)
        return text[:start] + block + text[stop:]
    tail = text.rstrip()
    assert tail.endswith("}"), "IconSprites.lua: se esperaba «return { ... }»"
    return tail[:-1].rstrip() + "\n" + block + "\n}\n"


def main():
    check = "--check" in sys.argv
    problems = []
    cells = {}
    for name, path in ATLAS4:
        if not path.exists():
            problems.append(f"falta el original de {name}: {path.relative_to(REPO)}")
            continue
        im = Image.open(path).convert("RGBA")
        corners = [im.getpixel(p)[3] for p in ((0, 0), (im.width - 1, 0), (0, im.height - 1), (im.width - 1, im.height - 1))]
        if max(corners) > 0:
            problems.append(f"{name}: el fondo no es transparente en las esquinas")
        cells[name] = framed(path)
    hud = {name: Image.open(ICONS / "hud3" / f"{name}.png").convert("RGBA") for name in HUD3}
    if problems:
        print("\n".join(problems))
        sys.exit(1)
    block = lua_block({**hud, **cells})
    text = LUA.read_text(encoding="utf-8")
    updated = with_block(text, block)
    if check:
        ok = updated == text
        print("IconSprites al día" if ok else "IconSprites desactualizado: ejecuta sin --check")
        sys.exit(0 if ok else 1)

    OUT.mkdir(exist_ok=True)
    atlas = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
    for i, (name, im) in enumerate(cells.items()):
        im.save(OUT / f"{name}.png")
        atlas.alpha_composite(im, (i % 4 * SIZE, i // 4 * SIZE))
    atlas.save(OUT / "Atlas4.png")
    LUA.write_text(updated, encoding="utf-8", newline="\n")

    # Hoja de revisión: cada icono a 256/48/32/24 px sobre fondo de panel y sobre blanco.
    every = {**cells, **hud}
    sheet = Image.new("RGBA", (len(every) * 120, 300), (58, 66, 88, 255))
    sheet.paste((235, 238, 242, 255), (0, 220, sheet.width, 300))
    for i, im in enumerate(every.values()):
        x = i * 120
        sheet.alpha_composite(im.resize((96, 96), Image.LANCZOS), (x + 12, 8))
        sheet.alpha_composite(im.resize((48, 48), Image.LANCZOS), (x + 36, 112))
        sheet.alpha_composite(im.resize((32, 32), Image.LANCZOS), (x + 14, 172))
        palette, rows = sprite(im)
        sheet.alpha_composite(im.resize((24, 24), Image.LANCZOS), (x + 60, 176))
        sheet.alpha_composite(im.resize((32, 32), Image.LANCZOS), (x + 14, 240))
        # el sprite de respaldo tal como lo pinta el juego (cuadraditos), ampliado x2
        spr = Image.new("RGBA", (SPRITE, SPRITE), (0, 0, 0, 0))
        small = im.resize((SPRITE, SPRITE), Image.LANCZOS)
        for y, row in enumerate(rows):
            for xx, ch in enumerate(row):
                if ch != ".":
                    r, g, b, _ = small.getpixel((xx, y))
                    spr.putpixel((xx, y), (r, g, b, 255))
        sheet.alpha_composite(spr.resize((48, 48), Image.NEAREST), (x + 60, 232))
    sheet.convert("RGB").save(OUT / "revision.png")
    print(f"{len(cells)} iconos en Atlas4, {len(every)} sprites de respaldo en IconSprites")


if __name__ == "__main__":
    main()
