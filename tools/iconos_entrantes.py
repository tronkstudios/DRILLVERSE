"""Integra los PNG que Josemi deja en assets/icons/chatgpt/{normal,navidad}/ (ver docs/prompts-imagenes/LISTA_COMPLETA.md).

Qué hace con cada archivo:
  1. Lo valida (quita el fondo magenta #FF00FF si lo trae): cuadrado, con transparencia real en las esquinas, nombre que esté en la lista. Avisa si el
     dibujo toca un borde (se verá cortado) o si es un mineral (esos los lleva otro hilo).
  2. Lo recorta por lo opaco y lo centra en 256 px con 12 px de aire: assets/icons/chatgpt/listos/<juego>/<clave>.png.
  3. Monta atlas de 4x4 celdas para subir algún día (listos/AtlasExtra<n>.png y listos/AtlasNavidad<n>.png). Sus
     números van en Icons.ATLAS_EXTRA y Icons.ATLAS_NAVIDAD; mientras estén a 0 no se usan.
  4. Escribe studio/src/shared/IconExtra.lua con la copia nítida de 128x128 (mismo formato que IconHD, reducida
     directamente desde el PNG de 1024 px) y el orden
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
REVISION = REPO / "docs" / "prompts-imagenes" / "revision.json"
REVISION_MD = REPO / "docs" / "prompts-imagenes" / "REVISION.md"
VISTOS = REPO / "docs" / "prompts-imagenes" / "vistos.json"  # {"normal/x.png": sha}: revisados a ojo


def seen() -> dict:
    return json.loads(VISTOS.read_text(encoding="utf-8")) if VISTOS.exists() else {}


def sha(path: Path) -> str:
    import hashlib
    return hashlib.sha256(path.read_bytes()).hexdigest()[:16]


def held() -> dict:
    """Iconos dudosos en la revisión visual: {"normal/x.png": {"motivo": ..., "sha": ...}}. Se quedan fuera
    mientras el PNG sea el mismo; si Josemi lo regenera (otro sha), vuelve a entrar y se revisa otra vez."""
    return json.loads(REVISION.read_text(encoding="utf-8")) if REVISION.exists() else {}


def frame_check(path: Path, expected: str) -> tuple[list[str], list[str]]:
    """Marcos 9-slice (sección B7): no son iconos cuadrados; se comprueba su tamaño y transparencia."""
    errors, warnings = [], []
    im = Image.open(path)
    w, h = (int(v) for v in expected.replace("×", "x").split("x"))
    if im.mode != "RGBA":
        errors.append("sin canal alfa")
    if abs(im.width / im.height - w / h) > 0.03:
        errors.append(f"proporción distinta: {im.width}x{im.height}, se pidió {w}x{h}")
    elif im.size != (w, h):
        warnings.append(f"{im.width}x{im.height}; se pidió {w}x{h} (se reescala)")
    return errors, warnings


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
    raw = im.tobytes()
    for r, g, b, a in (raw[i:i + 4] for i in range(0, len(raw), 4)):
        dist = max(255 - r, g, 255 - b)  # 0 = magenta puro
        if dist < 40:
            out.append((0, 0, 0, 0))
        elif dist < 110:
            k = max(dist - 40, 1) / 70
            out.append((clamp((r - 255 * (1 - k)) / k), clamp(g / k), clamp((b - 255 * (1 - k)) / k), clamp(a * k)))
        else:
            out.append((r, g, b, a))
    clean = Image.frombytes("RGBA", im.size, bytes(v for px in out for v in px))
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


def inspect(path: Path, fx: bool = False) -> tuple[list[str], list[str]]:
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
    veil = im.split()[3].resize((256, 256)).tobytes()
    if not fx and sum(1 for v in veil if 0 < v <= 40) > len(veil) * 0.15:
        errors.append("velo semitransparente alrededor del dibujo (fondo sucio)")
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
    hold = held()
    looked = seen()
    unseen = []
    frames = {}
    cells = {s: {} for s in SETS}
    sharp = {s: {} for s in SETS}  # copia de 128 px reducida desde el original
    report = []
    for s in SETS:
        folder = IN / s
        for path in sorted(folder.glob("*.png")) if folder.exists() else []:
            items = by_file.get(path.name, [])
            key = path.stem
            mark = hold.get(f"{s}/{path.name}")
            dudoso = bool(mark and mark["sha"] == sha(path))
            if any(i["section"].startswith("B7") for i in items):
                errors, warnings = frame_check(path, items[0]["size"])
                if dudoso:
                    errors.append("DUDOSO en la revisión visual: " + mark["motivo"])
                report.append((s, path.name, errors, warnings))
                if not errors and looked.get(f"{s}/{path.name}") != sha(path):
                    unseen.append(f"{s}/{path.name}")
                elif not errors:
                    frames[path.name] = (path, items[0]["size"])
                continue
            errors, warnings = inspect(path, fx=key.startswith("fx"))
            if dudoso:
                errors.append("DUDOSO en la revisión visual: " + mark["motivo"])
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
            if not errors and looked.get(f"{s}/{path.name}") != sha(path):
                unseen.append(f"{s}/{path.name}")
                continue
            if not errors:
                im = load(path)[0]
                cells[s][key] = frame(im)
                sharp[s][key] = hd.reduce(hd.framed(im))
    return cells, sharp, frames, report, unseen


GENERATED = {"IconExtra", "IconHD", "IconSprites", "MineralSprites", "CartelesImagen"}


def in_use() -> tuple[set[str], set[str]]:
    """Nombres que el código del juego escribe entre comillas y prefijos con los que los compone
    ("talent" .. tostring(id), string.format("zone%02d", id)). Cada jugador descarga IconExtra al
    entrar, así que los dibujos que ninguna pantalla pide se quedan en assets y no viajan."""
    names, prefixes = set(), set()
    for path in sorted((REPO / "studio" / "src").rglob("*.lua")):
        if path.stem not in GENERATED:
            code = path.read_text(encoding="utf-8")
            names.update(re.findall(r'"(\w+)"', code))
            prefixes.update(re.findall(r'"([a-z]+)" \.\. tostring', code))
            names.update(re.findall(r'(\w+),0?\.\d+,0?\.\d+', code))  # chinchetas de los carteles (atributo Pines)
            prefixes.update(re.findall(r'"([a-z]+)%0\dd"', code))
    return names, prefixes


def only_used(cells, sharp):
    names, prefixes = in_use()
    reserve = []
    for s in SETS:
        for key in list(cells[s]):
            head = re.match(r"[a-z]+", key)[0]
            if key not in names and not (head in prefixes and key != head):
                del cells[s][key], sharp[s][key]
                reserve.append(f"{s}/{key}")
    return reserve


def render(cells, sharp) -> str:
    lines = [
        "-- GENERADO por tools/iconos_entrantes.py a partir de assets/icons/chatgpt: no editar a mano.",
        "-- normal  = iconos nuevos (no están en los atlas 1-4).",
        "-- navidad = versión navideña; Icons la usa solo con ReplicatedStorage.NavidadActiva == true.",
        "-- order = celda de cada icono en listos/AtlasExtra<n>.png y listos/AtlasNavidad<n>.png (16 por atlas).",
        f"-- {hd.N}x{hd.N} como IconHD: base64(zstd(paleta RGBA de 256 colores + un índice por píxel)).",
        "return {",
        f"\tsize = {hd.N},",
        '\tformat = "zstd",',
    ]
    for s in SETS:
        names = list(cells[s])
        lines.append(f"\t{s} = {{")
        lines.append("\t\torder = { " + ", ".join(f'"{n}"' for n in names) + (" }," if names else "},"))
        lines.append("\t\ticons = {")
        for name in names:
            lines.append(f'\t\t\t{name} = "{hd.encode(sharp[s][name])}",')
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


def write_revision_md():
    """REVISION.md: la lista legible de revision.json, para que Josemi sepa qué regenerar."""
    hold = held()
    lines = ["# Revisión visual de los iconos", "",
             "Generado por `py tools/iconos_entrantes.py` desde `revision.json`. Estos PNG NO están en el juego hasta que",
             "se regeneren con el mismo nombre: en cuanto llega uno distinto, vuelve a entrar y se revisa otra vez.", ""]
    if not hold:
        lines.append("Ninguno dudoso.")
    else:
        lines += ["| Archivo | Motivo | Qué pedir al regenerarlo |", "|---|---|---|"]
        for name, mark in sorted(hold.items()):
            lines.append(f"| `{name}` | {mark['motivo']} | {mark.get('pedir', '')} |")
    REVISION_MD.write_text("\n".join(lines) + "\n", encoding="utf-8", newline="\n")


def main():
    check = "--check" in sys.argv
    if "--marcar-vistos" in sys.argv:
        # Tras mirar la hoja de py tools/iconos_hoja.py --nuevos: lo que salió en ella, pasa las comprobaciones
        # y no está en revision.json queda como revisado y entra en el juego.
        cells, sharp, frames, report, unseen = collect()
        looked = seen()
        bad = {f"{s}/{n}" for s, n, errors, _ in report if errors}
        shown_file = OUT / "nuevos.json"
        shown = json.loads(shown_file.read_text(encoding="utf-8")) if shown_file.exists() else {}
        for name in unseen:
            # Solo lo que salió en la última hoja --nuevos y no ha cambiado desde entonces.
            if name not in bad and shown.get(name) == sha(IN / name):
                looked[name] = sha(IN / name)
        VISTOS.write_text(json.dumps(looked, indent=1, sort_keys=True) + "\n", encoding="utf-8")
        print(f"{sum(1 for n in unseen if looked.get(n) == sha(IN / n))} marcados como revisados")
    cells, sharp, frames, report, unseen = collect()
    if unseen:
        print(f"SIN REVISAR A OJO (aún no entran): {len(unseen)}: " + ", ".join(unseen))
    for s, name, errors, warnings in report:
        state = "NO SE USA" if errors else "sin revisar" if f"{s}/{name}" in unseen else "ok"
        print(f"{s}/{name}: {state}" + "".join(f"\n   - {m}" for m in errors + warnings))
    reserve = only_used(cells, sharp)
    print(f"EN RESERVA (dibujados, pero ninguna pantalla los pide; no viajan al jugador): {len(reserve)}: " + ", ".join(reserve))
    text = render(cells, sharp)
    problems = [m for s in SETS for name, code in re.findall(r'\t\t\t(\w+) = "([^"]+)"', text[text.index(f"\t{s} = {{"):].split("\n\t},")[0])
                for m in hd.verify(f"{s}/{name}", code, 0.01 if name.startswith("fx") else 0.2)]  # efectos: trazos finos
    if problems:
        print("\n".join(problems))
        sys.exit(1)
    sprites_text = SPRITES.read_text(encoding="utf-8")
    sprites_new = with_block(sprites_text, sprites_block(cells))
    if check:
        ok = LUA.exists() and LUA.read_text(encoding="utf-8") == text and sprites_new == sprites_text
        print("IconExtra al día" if ok else "IconExtra desactualizado: ejecuta sin --check")
        sys.exit(0 if ok else 1)

    LUA.write_text(text, encoding="utf-8", newline="\n")
    marcos = OUT / "marcos"
    marcos.mkdir(parents=True, exist_ok=True)
    for old in marcos.glob("*.png"):
        if old.name not in frames:
            old.unlink()
    for name, (path, expected) in frames.items():
        w, h = (int(v) for v in expected.replace("×", "x").split("x"))
        im = Image.open(path).convert("RGBA")
        if im.size != (w, h):
            im = im.convert("RGBa").resize((w, h), Image.LANCZOS).convert("RGBA")
        im.save(marcos / name)
    write_revision_md()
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

    # Revisión: cada icono a 64, 48 y 32 px (reducido desde la copia de 128), sobre panel oscuro y claro; 8 por fila.
    every = [(s, n) for s in SETS for n in cells[s]]
    if every:
        cols = min(8, len(every))
        rows = (len(every) + cols - 1) // cols
        sheet = Image.new("RGBA", (cols * 170, rows * 240), (30, 30, 36, 255))
        for i, (s, name) in enumerate(every):
            x0, y0 = i % cols * 170, i // cols * 240
            sheet.paste((58, 66, 88, 255), (x0 + 2, y0 + 2, x0 + 168, y0 + 118))
            sheet.paste((235, 238, 245, 255) if s == "normal" else (250, 228, 228, 255), (x0 + 2, y0 + 118, x0 + 168, y0 + 234))
            entry = re.search(rf'\t\t\t{name} = "([^"]+)"', text[text.index(f"\t{s} = {{"):])
            small = hd.decode(entry[1])
            for y in (y0 + 26, y0 + 142):
                x = x0 + 6
                sheet.alpha_composite(small.resize((64, 64), Image.LANCZOS), (x, y))
                sheet.alpha_composite(small.resize((48, 48), Image.LANCZOS), (x + 70, y + 8))
                sheet.alpha_composite(small.resize((32, 32), Image.LANCZOS), (x + 124, y + 16))
        sheet.convert("RGB").save(OUT / "revision.png")
    print(f"{len(cells['normal'])} nuevos y {len(cells['navidad'])} navideños integrados; revisión en "
          f"{(OUT / 'revision.png').relative_to(REPO)}")


if __name__ == "__main__":
    main()
