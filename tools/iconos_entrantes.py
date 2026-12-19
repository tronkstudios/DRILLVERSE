"""Integra los PNG que Josemi deja en assets/icons/chatgpt/{normal,navidad}/ (ver docs/prompts-imagenes/LISTA_COMPLETA.md).

Qué hace con cada archivo:
  1. Lo valida (quita el fondo magenta #FF00FF si lo trae): cuadrado, con transparencia real en las esquinas, nombre que esté en la lista. Avisa si el
     dibujo toca un borde (se verá cortado) o si es un mineral (esos los lleva otro hilo).
  2. Lo recorta por lo opaco y lo centra en 256 px con 12 px de aire: assets/icons/chatgpt/listos/<juego>/<clave>.png.
  3. Monta atlas de 4x4 celdas para subir algún día (listos/AtlasExtra<n>.png y listos/AtlasNavidad<n>.png). Sus
     números van en Icons.ATLAS_EXTRA y Icons.ATLAS_NAVIDAD; mientras estén a 0 no se usan.
  4. Escribe studio/src/shared/IconExtra.lua con la copia nítida de 64x64 (mismo formato que IconHD) y el orden
     de celdas de cada atlas.
  5. Para los iconos NUEVOS de normal/ añade un sprite de 24x24 a IconSprites (respaldo sin EditableImage).

Las versiones de navidad/ solo se ven mientras ReplicatedStorage.NavidadActiva sea true (navidad/Navidad.server.lua).

Uso, desde la raíz del repo:  py tools/iconos_entrantes.py [--check]
"""
import json
import re
import sys
from pathlib import Path

from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import iconos_generados as gen  # noqa: E402  (framed, sprite)
import iconos_hd as hd  # noqa: E402  (encode, decode, slots)

REPO = Path(__file__).resolve().parents[1]
ICONS = REPO / "assets" / "icons"
IN = ICONS / "chatgpt"
OUT = IN / "listos"
SHARED = REPO / "studio" / "src" / "shared"
LUA = SHARED / "IconExtra.lua"
SPRITES = SHARED / "IconSprites.lua"
LISTA = REPO / "docs" / "prompts-imagenes" / "lista_iconos.json"
BEGIN = "\t-- >>> iconos_entrantes.py: no editar a mano (py tools/iconos_entrantes.py)"
END = "\t-- <<< iconos_entrantes.py"
SETS = ("normal", "navidad")
EDGE = 2  # px: un dibujo a menos de esto del borde del PNG está cortado


def existing_keys() -> set[str]:
    """Claves que Icons ya sabe dibujar (atlas, IMAGES, avisos)."""
    return set(hd.slots()) | {"nut", "check", "noticeBag", "noticeGift", "noticeBell", "noticeWarning"}


def magenta(rgba) -> bool:
    r, g, b, a = rgba
    return a > 200 and r > 200 and b > 200 and g < 70


def without_magenta(im: Image.Image) -> Image.Image:
    """Quita un fondo magenta plano (#FF00FF) y su halo rosa: el borde se vuelve semitransparente y se le
    resta el magenta mezclado (color observado = k·color + (1-k)·magenta)."""
    def clamp(v: float) -> int:
        return max(0, min(255, round(v)))
    out = []
    for r, g, b, a in im.getdata():
        dist = max(255 - r, g, 255 - b)  # 0 = magenta puro
        if dist < 40:
            out.append((0, 0, 0, 0))
        elif dist < 110:
            k = max(dist - 40, 1) / 70
            out.append((clamp((r - 255 * (1 - k)) / k), clamp(g / k), clamp((b - 255 * (1 - k)) / k), clamp(a * k)))
        else:
            out.append((r, g, b, a))
    clean = Image.new("RGBA", im.size)
    clean.putdata(out)
    return clean


def load(path: Path) -> tuple[Image.Image, bool]:
    """La imagen en RGBA, sin fondo magenta si lo traía; y si lo traía."""
    im = Image.open(path).convert("RGBA")
    w, h = im.size
    if all(magenta(im.getpixel(p)) for p in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1))):
        return without_magenta(im), True
    return im, False


def frame(im: Image.Image) -> Image.Image:
    """Como iconos_generados.framed, desde una imagen: recorta por lo opaco y centra en 256 px con 12 de aire."""
    box = im.split()[3].point(lambda a: 255 if a > 8 else 0).getbbox()
    im = im.crop(box)
    side = gen.SIZE - 2 * gen.PAD
    scale = side / max(im.size)
    im = im.resize((max(1, round(im.width * scale)), max(1, round(im.height * scale))), Image.LANCZOS)
    cell = Image.new("RGBA", (gen.SIZE, gen.SIZE), (0, 0, 0, 0))
    cell.alpha_composite(im, ((gen.SIZE - im.width) // 2, (gen.SIZE - im.height) // 2))
    return cell


def inspect(path: Path) -> tuple[list[str], list[str]]:
    """(errores que impiden usarlo, avisos)."""
    errors, warnings = [], []
    im = Image.open(path)
    if im.width != im.height:
        errors.append(f"no es cuadrado ({im.width}x{im.height})")
    if im.width < 512:
        warnings.append(f"pequeño ({im.width} px); mejor 1024")
    im, keyed = load(path)
    if keyed:
        warnings.append("traía fondo magenta: quitado")
    w, h = im.size
    corners = [im.getpixel(p)[3] for p in ((0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1))]
    if max(corners) > 16:
        errors.append("el fondo no es transparente (esquinas opacas)")
    box = im.split()[3].point(lambda a: 255 if a > 8 else 0).getbbox()
    if not box:
        errors.append("está vacío")
        return errors, warnings
    sides = [("izquierdo", box[0] <= EDGE), ("superior", box[1] <= EDGE),
             ("derecho", box[2] >= w - EDGE), ("inferior", box[3] >= h - EDGE)]
    cut = [name for name, hit in sides if hit]
    if cut:
        warnings.append("el dibujo toca el borde " + " y ".join(cut) + ": se ve cortado; conviene repetirlo con más margen")
    return errors, warnings


def collect():
    lista = json.loads(LISTA.read_text(encoding="utf-8"))["items"]
    by_file = {}
    for item in lista:
        by_file.setdefault(item["file"], []).append(item)
    known = existing_keys()
    cells = {s: {} for s in SETS}
    report = []
    for s in SETS:
        folder = IN / s
        for path in sorted(folder.glob("*.png")) if folder.exists() else []:
            items = by_file.get(path.name, [])
            key = path.stem
            errors, warnings = inspect(path)
            if not items:
                errors.append("no está en LISTA_COMPLETA.md (revisa el nombre, distingue mayúsculas)")
            elif any(i["section"].startswith("D") for i in items):
                errors.append("es un mineral o tesoro: esos los dibuja otro hilo, no se integra aquí")
            elif s == "navidad" and not any(i.get("xmas") for i in items):
                errors.append("la lista no pide versión navideña de este icono")
            elif s == "normal" and key in known:
                errors.append("ya existe en el juego; de este solo se pidió la versión navideña (va en navidad/)")
            if s == "navidad" and not errors and key not in known and not (IN / "normal" / path.name).exists():
                errors.append("versión navideña de un icono nuevo cuya versión normal aún no está en normal/")
            report.append((s, path.name, errors, warnings))
            if not errors:
                cells[s][key] = frame(load(path)[0])
    return cells, report


def render(cells) -> str:
    lines = [
        "-- GENERADO por tools/iconos_entrantes.py a partir de assets/icons/chatgpt: no editar a mano.",
        "-- normal  = iconos nuevos (no están en los atlas 1-4).",
        "-- navidad = versión navideña; Icons la usa solo con ReplicatedStorage.NavidadActiva == true.",
        "-- order = celda de cada icono en listos/AtlasExtra<n>.png y listos/AtlasNavidad<n>.png (16 por atlas).",
        "-- p = paleta RGBA en base64; d = RLE (cuenta, índice) en base64; 64x64 como IconHD.",
        "return {",
        f"\tsize = {hd.N},",
    ]
    for s in SETS:
        names = list(cells[s])
        lines.append(f"\t{s} = {{")
        lines.append("\t\torder = { " + ", ".join(f'"{n}"' for n in names) + (" }," if names else "},"))
        lines.append("\t\ticons = {")
        for name in names:
            p, d = hd.encode(cells[s][name])
            lines.append(f'\t\t\t{name} = {{ p = "{p}", d = "{d}" }},')
        lines.append("\t\t},")
        lines.append("\t},")
    lines += ["}", ""]
    return "\n".join(lines)


def sprites_block(cells) -> str:
    out = [BEGIN, "\t-- Respaldos de 24x24 de los iconos nuevos de assets/icons/chatgpt/normal."]
    for name, im in cells["normal"].items():
        palette, rows = gen.sprite(im)
        out.append(f"\t{name} = {{\n\t\tpalette = {{ {palette} }},\n\t\trows = {{")
        out += [f'\t\t\t"{r}",' for r in rows]
        out.append("\t\t},\n\t},")
    out.append(END)
    return "\n".join(out)


def with_block(text: str, block: str) -> str:
    if BEGIN in text:
        return text[:text.index(BEGIN)] + block + text[text.index(END) + len(END):]
    tail = text.rstrip()
    assert tail.endswith("}"), "IconSprites.lua: se esperaba «return { ... }»"
    return tail[:-1].rstrip() + "\n" + block + "\n}\n"


def main():
    check = "--check" in sys.argv
    cells, report = collect()
    for s, name, errors, warnings in report:
        state = "NO SE USA" if errors else "ok"
        print(f"{s}/{name}: {state}" + "".join(f"\n   - {m}" for m in errors + warnings))
    text = render(cells)
    sprites_text = SPRITES.read_text(encoding="utf-8")
    sprites_new = with_block(sprites_text, sprites_block(cells))
    if check:
        ok = LUA.exists() and LUA.read_text(encoding="utf-8") == text and sprites_new == sprites_text
        print("IconExtra al día" if ok else "IconExtra desactualizado: ejecuta sin --check")
        sys.exit(0 if ok else 1)

    LUA.write_text(text, encoding="utf-8", newline="\n")
    SPRITES.write_text(sprites_new, encoding="utf-8", newline="\n")
    for s in SETS:
        folder = OUT / s
        folder.mkdir(parents=True, exist_ok=True)
        names = list(cells[s])
        for old in folder.glob("*.png"):
            if old.stem not in cells[s]:
                old.unlink()
        for name, im in cells[s].items():
            im.save(folder / f"{name}.png")
        label = "Extra" if s == "normal" else "Navidad"
        for old in OUT.glob(f"Atlas{label}*.png"):
            old.unlink()
        for k in range(0, len(names), 16):
            atlas = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
            for i, name in enumerate(names[k:k + 16]):
                atlas.alpha_composite(cells[s][name], (i % 4 * 256, i // 4 * 256))
            atlas.save(OUT / f"Atlas{label}{k // 16 + 1}.png")

    # Revisión: cada icono a 64 (lo que pinta el juego), 48 y 32 px, sobre panel oscuro y claro; 8 por fila.
    every = [(s, n) for s in SETS for n in cells[s]]
    if every:
        cols = min(8, len(every))
        rows = (len(every) + cols - 1) // cols
        sheet = Image.new("RGBA", (cols * 170, rows * 240), (30, 30, 36, 255))
        for i, (s, name) in enumerate(every):
            x0, y0 = i % cols * 170, i // cols * 240
            sheet.paste((58, 66, 88, 255), (x0 + 2, y0 + 2, x0 + 168, y0 + 118))
            sheet.paste((235, 238, 245, 255) if s == "normal" else (250, 228, 228, 255), (x0 + 2, y0 + 118, x0 + 168, y0 + 234))
            entry = re.search(rf'\t\t\t{name} = {{ p = "([^"]+)", d = "([^"]+)" }}', text[text.index(f"\t{s} = {{"):])
            small = hd.decode(entry[1], entry[2])
            for y in (y0 + 26, y0 + 142):
                x = x0 + 6
                sheet.alpha_composite(small, (x, y))
                sheet.alpha_composite(small.resize((48, 48), Image.LANCZOS), (x + 70, y + 8))
                sheet.alpha_composite(small.resize((32, 32), Image.LANCZOS), (x + 124, y + 16))
        sheet.convert("RGB").save(OUT / "revision.png")
    print(f"{len(cells['normal'])} nuevos y {len(cells['navidad'])} navideños integrados; revisión en "
          f"{(OUT / 'revision.png').relative_to(REPO)}")


if __name__ == "__main__":
    main()
