"""Hojas de contacto de los iconos de ChatGPT ya integrados (para la revisión visual y para Josemi).

Lee los PNG de assets/icons/chatgpt/{normal,navidad} y los reduce igual que el juego (128 px).
Escribe assets/icons/chatgpt/listos/hoja_<n>.png (40 iconos por hoja: 128 px y, debajo, 36 y 24 puntos)
y hoja_marcos.png. Marco rojo = Navidad; naranja = DUDOSO (revision.json, no entra); azul = sin revisar.

Uso:  py tools/iconos_hoja.py            todo
      py tools/iconos_hoja.py --nuevos   solo lo que aún no se ha revisado a ojo (hojas nuevos_<n>.png)
"""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).resolve().parent))
import iconos_entrantes as ent  # noqa: E402
import iconos_hd as hd  # noqa: E402

REPO = Path(__file__).resolve().parents[1]
OUT = REPO / "assets" / "icons" / "chatgpt" / "listos"
COLS, ROWS, CW, CH = 8, 5, 200, 250


def font(size, bold=False):
    try:
        return ImageFont.truetype(f"C:/Windows/Fonts/segoeui{'b' if bold else ''}.ttf", size)
    except OSError:
        return ImageFont.load_default()


def main():
    only_new = "--nuevos" in sys.argv
    prefix = "nuevos" if only_new else "hoja"
    lista = json.loads(ent.LISTA.read_text(encoding="utf-8"))["items"]
    frames_names = {i["file"] for i in lista if i["section"].startswith("B7")}
    hold, looked = ent.held(), ent.seen()
    every, frame_paths = [], []
    for s in ("normal", "navidad"):
        for path in sorted((ent.IN / s).glob("*.png")):
            key = f"{s}/{path.name}"
            new = looked.get(key) != ent.sha(path)
            if only_new and not new:
                continue
            if path.name in frames_names:
                frame_paths.append((path, key in hold and hold[key]["sha"] == ent.sha(path), new))
                continue
            flag = "dudoso" if key in hold and hold[key]["sha"] == ent.sha(path) else "nuevo" if new else ""
            every.append((s, path.stem, hd.reduce(hd.framed(ent.load(path)[0])), flag))
    if only_new:  # lo que enseña esta hoja es lo único que --marcar-vistos dará por revisado
        shown = [f"{s}/{n}.png" for s, n, _, _ in every] + [f"{p.parent.name}/{p.name}" for p, _, _ in frame_paths]
        (OUT / "nuevos.json").write_text(json.dumps({k: ent.sha(ent.IN / k) for k in shown}, indent=1) + "\n",
                                         encoding="utf-8")
    for old in OUT.glob(f"{prefix}_*.png"):
        old.unlink()
    per = COLS * ROWS
    pages = (len(every) + per - 1) // per
    big, small = font(22, True), font(15)
    for page in range(pages):
        chunk = every[page * per:(page + 1) * per]
        rows = (len(chunk) + COLS - 1) // COLS
        sheet = Image.new("RGB", (COLS * CW, rows * CH + 60), (30, 32, 42))
        d = ImageDraw.Draw(sheet)
        n_new = sum(1 for s, _, _, _ in every if s == "normal")
        d.text((16, 14), f"{'Sin revisar' if only_new else 'Hoja'} {page + 1} de {pages} · {n_new} normales y "
                         f"{len(every) - n_new} de Navidad (marco rojo) · naranja = dudoso · grande = 128 px; abajo 36 y 24 puntos",
               fill=(255, 255, 255), font=big)
        for k, (s, name, icon, flag) in enumerate(chunk):
            x, y = k % COLS * CW, 60 + k // COLS * CH
            edge = ((230, 140, 30) if flag == "dudoso" else (60, 140, 240) if flag == "nuevo" and not only_new
                    else (150, 40, 50) if s == "navidad" else (58, 66, 88))
            sheet.paste(edge, (x + 4, y + 4, x + CW - 4, y + CH - 4))
            sheet.paste((70, 78, 102) if s == "normal" else (90, 48, 56), (x + 8, y + 8, x + CW - 8, y + CH - 8))
            sheet.paste(icon, (x + 36, y + 12), icon)
            for size, dx, dy in ((36, 60, 150), (24, 112, 156)):
                im = icon.resize((size, size), Image.LANCZOS)
                sheet.paste(im, (x + dx, y + dy), im)
            d.text((x + 14, y + 200), f"{page * per + k + 1}. {name}", fill=(235, 235, 240), font=small)
        sheet.save(OUT / f"{prefix}_{page + 1}.png")

    frames = frame_paths
    if frames:
        sheet = Image.new("RGB", (4 * 420, ((len(frames) + 3) // 4) * 380 + 60), (30, 32, 42))
        d = ImageDraw.Draw(sheet)
        d.text((16, 14), f"Marcos 9-slice: {len(frames)} (tamaño pedido, reducidos para verlos)", fill=(255, 255, 255), font=big)
        for k, (path, dudoso, new) in enumerate(frames):
            x, y = k % 4 * 420, 60 + k // 4 * 380
            edge = (230, 140, 30) if dudoso else (60, 140, 240) if new and not only_new else (30, 32, 42)
            sheet.paste(edge, (x + 2, y + 2, x + 418, y + 378))
            sheet.paste((70, 78, 102), (x + 8, y + 8, x + 412, y + 372))
            im = Image.open(path).convert("RGBA")
            im.thumbnail((380, 300), Image.LANCZOS)
            sheet.paste(im, (x + 20 + (380 - im.width) // 2, y + 20 + (300 - im.height) // 2), im)
            d.text((x + 16, y + 340), f"{path.stem} ({Image.open(path).width}x{Image.open(path).height})",
                   fill=(235, 235, 240), font=small)
        sheet.save(OUT / f"{prefix}_marcos.png")
    print(f"{len(every)} iconos en {pages} hojas y {len(frames)} marcos ({prefix}_*.png) en {OUT.relative_to(REPO)}")


if __name__ == "__main__":
    main()
