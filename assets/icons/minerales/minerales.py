"""Prepara el arte de minerales y premios para el juego (sin subir nada a Roblox).

Entrada (fuera del repo, en la carpeta DRILLVERSE): los cinco atlas originales de 4x4 celdas.
  arte-minerales-64/zonas01-04.png  fila = zona 1..4,  columnas = minerales 1-4 de la zona (orden de Config/Fields)
  arte-minerales-64/zonas05-08.png  zonas 5..8
  arte-minerales-64/zonas09-12.png  zonas 9..12
  arte-minerales-64/raros-premios.png  celdas 1-12 = quinto mineral de cada zona; 13 regalo cerrado,
                                       14 regalo abierto, 15 roca estrella, 16 vale
  tesoros-premios.png  celdas 1-5 = Config/Treasures.LIST en orden; 6 tuerca, 7 completado,
                       8 brillante, 9-11 mineral x1/x2/x4, 12 vale, 13 cofre de robot,
                       14 calendario, 15 XP, 16 álbum

Salida:
  assets/icons/minerales/Minerales1..5.png  los mismos atlas a 1024 px (celdas exactas de 256), listos
                                            para que el dueño del juego los suba; sus IDs van en Icons.ART.
  studio/src/shared/MineralSprites.lua      celda de cada icono y su versión de 32x32 en cuadraditos,
                                            la que se pinta mientras los atlas no estén subidos.
  assets/icons/minerales/revision_32px.png  hoja para revisar a ojo los 80 iconos a 32 px.

Los dibujos no se recortan por la cuadrícula: cada uno se separa por sus píxeles opacos y se
recoloca centrado con PAD px de aire (en los originales algunos tocan o pisan el borde de la celda). Uso, desde la raíz del repo:
  python assets/icons/minerales/minerales.py [--arte CARPETA_DRILLVERSE] [--check]
--check no escribe nada: solo mide márgenes y comprueba que cada mineral y tesoro tiene icono.
"""
import argparse
import re
import string
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

REPO = Path(__file__).resolve().parents[3]
OUT = REPO / "assets" / "icons" / "minerales"
LUA = REPO / "studio" / "src" / "shared" / "MineralSprites.lua"
GRID, CELL, SPRITE = 4, 256, 32
PAD = 8  # px de aire mínimo entre cada dibujo y el borde de su celda en los atlas nuevos
ALPHA_CUT = 110  # igual que iconos/sprites.py: lo más transparente no se pinta

PREMIOS = ["regalo", "regaloAbierto", "rocaEstrella", "vale"]
EXTRAS = ["tuerca", "completado", "brillante", "mineralx1", "mineralx2", "mineralx4",
          "valeTesoro", "cofreRobot", "calendario", "xp", "album"]


def fields_rocks(src):
    text = (src / "shared" / "Config" / "Fields.lua").read_text(encoding="utf-8")
    zones, current = [], None
    for line in text.splitlines():
        if "requiredPower =" in line:
            current = []
            zones.append(current)
        match = re.search(r'\{ id = "([^"]+)"', line)
        if match and current is not None and "shape" in line:
            current.append(match.group(1))
    assert len(zones) == 12 and all(len(z) == 5 for z in zones), "Fields: se esperaban 12 zonas de 5 minerales"
    return zones


def treasures(src):
    text = (src / "shared" / "Config" / "Treasures.lua").read_text(encoding="utf-8")
    text = text[text.index("Treasures.LIST"):text.index("Treasures.PITY")]
    ids = re.findall(r'\{ id = "([^"]+)"', text)
    assert len(ids) == 5, "Treasures.LIST: se esperaban 5 tesoros"
    return ids


def layout(src):
    """[(fichero de entrada, [16 claves])] en el orden de Minerales1..5."""
    zones = fields_rocks(src)
    atlases = []
    for first, name in ((0, "zonas01-04"), (4, "zonas05-08"), (8, "zonas09-12")):
        keys = [zones[first + row][col] for row in range(4) for col in range(4)]
        atlases.append((f"arte-minerales-64/{name}.png", keys))
    atlases.append(("arte-minerales-64/raros-premios.png", [z[4] for z in zones] + PREMIOS))
    atlases.append(("tesoros-premios.png", treasures(src) + EXTRAS))
    return atlases


def components(image):
    """Etiqueta cada dibujo del atlas (zonas opacas conectadas) y lo asigna a la celda de su centro.
    Devuelve (etiquetas, {celda: [etiquetas]}). Así un dibujo que se sale un poco de su celda no
    se corta, y el trozo que invade la celda vecina no aparece en el icono de al lado."""
    w, h = image.size
    alpha = np.array(image.getchannel("A"))
    labels_img = Image.fromarray(np.where(alpha > 16, -1, 0).astype(np.int32), mode="I")
    draw = ImageDraw.Draw(labels_img)
    count = 0
    while True:
        arr = np.array(labels_img)
        flat = np.flatnonzero(arr == -1)
        if flat.size == 0:
            break
        count += 1
        y, x = divmod(int(flat[0]), w)
        ImageDraw.floodfill(labels_img, (x, y), count, thresh=0)
    labels = np.array(labels_img)
    ys, xs = np.indices(labels.shape)
    n = np.bincount(labels.ravel(), minlength=count + 1)
    cx = np.bincount(labels.ravel(), weights=xs.ravel(), minlength=count + 1) / np.maximum(n, 1)
    cy = np.bincount(labels.ravel(), weights=ys.ravel(), minlength=count + 1) / np.maximum(n, 1)
    owner = {slot: [] for slot in range(GRID * GRID)}
    for label in range(1, count + 1):
        col = min(int(cx[label] * GRID / w), GRID - 1)
        row = min(int(cy[label] * GRID / h), GRID - 1)
        owner[row * GRID + col].append(label)
    return labels, owner


def margins(image):
    """Margen (px originales) entre cada dibujo y el borde de su celda en la cuadrícula original."""
    w, h = image.size
    alpha = image.getchannel("A")
    out = []
    for slot in range(GRID * GRID):
        x0, y0 = round(slot % GRID * w / GRID), round(slot // GRID * h / GRID)
        x1, y1 = round((slot % GRID + 1) * w / GRID), round((slot // GRID + 1) * h / GRID)
        box = alpha.crop((x0, y0, x1, y1)).point(lambda a: 255 if a > 16 else 0).getbbox()
        out.append(None if box is None else min(box[0], box[1], (x1 - x0) - box[2], (y1 - y0) - box[3]))
    return out


def repack(image):
    """Atlas nuevo de 4x4 celdas de CELL px: cada dibujo entero, centrado y con PAD px de aire."""
    w, h = image.size
    labels, owner = components(image)
    rgba = np.array(image)
    scale = CELL * GRID / w  # misma escala para todos: los tamaños relativos se conservan
    atlas = Image.new("RGBA", (CELL * GRID, CELL * GRID), (0, 0, 0, 0))
    shrunk = []
    for slot in range(GRID * GRID):
        if not owner[slot]:
            continue
        mask = np.isin(labels, owner[slot])
        ys, xs = np.nonzero(mask)
        x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
        piece = rgba[y0:y1, x0:x1].copy()
        piece[..., 3] = np.where(mask[y0:y1, x0:x1], piece[..., 3], 0)
        piece = Image.fromarray(piece, "RGBA")
        s = min(scale, (CELL - 2 * PAD) / max(x1 - x0, y1 - y0))
        if s < scale:
            shrunk.append(slot)
        size = (max(1, round((x1 - x0) * s)), max(1, round((y1 - y0) * s)))
        piece = piece.resize(size, Image.LANCZOS)
        atlas.alpha_composite(piece, (slot % GRID * CELL + (CELL - size[0]) // 2, slot // GRID * CELL + (CELL - size[1]) // 2))
    return atlas, owner, shrunk


def sprite(cell):
    small = cell.resize((SPRITE, SPRITE), Image.LANCZOS)
    alpha = small.getchannel("A")
    rgb = Image.new("RGB", small.size, (0, 0, 0))
    rgb.paste(small, mask=alpha)
    quant = rgb.quantize(colors=16, method=Image.Quantize.MEDIANCUT)
    pal, px, a = quant.getpalette(), quant.load(), alpha.load()
    used, rows = {}, []
    for y in range(SPRITE):
        row = ""
        for x in range(SPRITE):
            if a[x, y] < ALPHA_CUT:
                row += "."
                continue
            i = px[x, y]
            used.setdefault(i, string.ascii_letters[len(used)])
            row += used[i]
        rows.append(row)
    palette = ", ".join(f"{used[i]} = Color3.fromRGB({pal[3 * i]}, {pal[3 * i + 1]}, {pal[3 * i + 2]})" for i in used)
    return palette, rows


def lua_key(key):
    return key if re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", key) else f'["{key}"]'


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--arte", type=Path, default=REPO.parent, help="carpeta DRILLVERSE con los atlas originales")
    parser.add_argument("--check", action="store_true", help="solo comprobar, sin escribir")
    args = parser.parse_args()
    src = REPO / "studio" / "src"
    atlases = layout(src)
    problems, cells, sprites = [], [], []
    for index, (rel, keys) in enumerate(atlases, 1):
        image = Image.open(args.arte / rel).convert("RGBA")
        if image.size[0] != image.size[1]:
            problems.append(f"{rel}: no es cuadrado {image.size}")
        touching = [f"{slot + 1} {keys[slot]} ({m} px)" for slot, m in enumerate(margins(image)) if m is not None and m < PAD]
        atlas, owner, shrunk = repack(image)
        for slot in range(GRID * GRID):
            if not owner[slot]:
                problems.append(f"{rel} celda {slot + 1} ({keys[slot]}): vacía")
        print(f"{rel}: {sum(len(v) for v in owner.values())} trozos."
              + (f" Pegados al borde en el original, corregidos: {', '.join(touching)}." if touching else " Márgenes bien.")
              + (f" Reducidos para caber: {', '.join(keys[s] for s in shrunk)}." if shrunk else ""))
        if not args.check:
            atlas.save(OUT / f"Minerales{index}.png")
        for slot, key in enumerate(keys):
            cell = atlas.crop((slot % GRID * CELL, slot // GRID * CELL, (slot % GRID + 1) * CELL, (slot // GRID + 1) * CELL))
            box = cell.getchannel("A").getbbox()
            if box and min(box[0], box[1], CELL - box[2], CELL - box[3]) < PAD - 1:
                problems.append(f"{rel} celda {slot + 1} ({key}): sigue sin margen tras recolocar")
            cells.append((key, index, slot))
            sprites.append((key, *sprite(cell), cell))
    keys = [k for k, _, _ in cells]
    if len(set(keys)) != len(keys):
        problems.append("claves repetidas: " + ", ".join(sorted({k for k in keys if keys.count(k) > 1})))
    if problems:
        print("\n".join(problems))
        sys.exit(1)
    if args.check:
        print(f"OK: {len(keys)} iconos, todos con margen")
        return
    lines = [
        "-- GENERADO por assets/icons/minerales/minerales.py a partir de los atlas originales: no editar a mano.",
        "-- cells[clave] = { atlas, celda }: atlas = índice en Icons.ART (Minerales1..5.png, 4x4 de 256 px),",
        "-- celda de 0 a 15 por filas. sprites[clave] = el mismo icono a 32x32 en cuadraditos (\".\" = transparente),",
        "-- que se pinta mientras los atlas no estén subidos con la cuenta dueña del juego.",
        "-- Claves: id de cada mineral (Config/Fields), id de cada tesoro (Config/Treasures) y",
        "-- " + ", ".join(PREMIOS + EXTRAS) + ".",
        "local cells = {",
    ]
    lines += [f"\t{lua_key(k)} = {{ {a}, {s} }}," for k, a, s in cells]
    lines += ["}", "", "local sprites = {"]
    for key, palette, rows, _ in sprites:
        lines.append(f"\t{lua_key(key)} = {{\n\t\tpalette = {{ {palette} }},\n\t\trows = {{")
        lines += [f'\t\t\t"{r}",' for r in rows]
        lines.append("\t\t},\n\t},")
    lines += ["}", "", "return { cells = cells, sprites = sprites }", ""]
    LUA.write_text("\n".join(lines), encoding="utf-8", newline="\n")
    # Hoja de revisión: cada icono a 32 px tal cual se pintará (cuadraditos) sobre el fondo de la tarjeta.
    sheet = Image.new("RGB", (16 * 40 + 8, 5 * 40 + 8), (44, 47, 64))
    for n, (key, palette, rows, _) in enumerate(sprites):
        colors = dict((m.group(1), tuple(int(v) for v in m.group(2, 3, 4)))
                      for m in re.finditer(r"(\w) = Color3\.fromRGB\((\d+), (\d+), (\d+)\)", palette))
        tile = Image.new("RGBA", (SPRITE, SPRITE), (0, 0, 0, 0))
        draw = ImageDraw.Draw(tile)
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch != ".":
                    draw.point((x, y), fill=colors[ch] + (255,))
        sheet.paste(tile, (8 + n % 16 * 40, 8 + n // 16 * 40), tile)
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(OUT / "revision_32px.png")
    print(f"{len(keys)} iconos -> {LUA.relative_to(REPO)} y {OUT.relative_to(REPO)}")


if __name__ == "__main__":
    main()
