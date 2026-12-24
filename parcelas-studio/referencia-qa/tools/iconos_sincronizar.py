"""Copia los PNG nuevos que Josemi va generando a assets/icons/chatgpt/{normal,navidad}/.

Reglas (no se pierde nada):
  - Solo nombres que estén en docs/prompts-imagenes/lista_iconos.json para esa carpeta
    (normal = iconos nuevos; navidad = los que llevan versión navideña). Lo demás se ignora y se avisa.
  - Nunca borra nada, ni en el origen ni en el destino.
  - Si el destino ya existe con los mismos bytes, no hace nada.
  - Si existe y es DISTINTO (p. ej. un Sismo repetido), no lo sobrescribe: deja el nuevo en
    assets/icons/chatgpt/pendientes/<carpeta>/<nombre> para revisarlo a mano.
  - Excepción: si el que hay está marcado como DUDOSO en docs/prompts-imagenes/revision.json, el nuevo
    es la versión regenerada que se esperaba: entra, y el dudoso se guarda en anteriores/<carpeta>/.
  - Ignora archivos que aún se estén escribiendo (modificados hace menos de 15 s) o que no se puedan abrir.

Uso:  py tools/iconos_sincronizar.py [origen]      (origen por defecto: la carpeta de Codex de Josemi)
Sale con código 0 y escribe en la última línea «copiados: N».
"""
import filecmp
import json
import shutil
import sys
import time
from pathlib import Path

from PIL import Image

REPO = Path(__file__).resolve().parents[1]
DEST = REPO / "assets" / "icons" / "chatgpt"
LISTA = REPO / "docs" / "prompts-imagenes" / "lista_iconos.json"
REVISION = REPO / "docs" / "prompts-imagenes" / "revision.json"
DEFAULT = Path.home() / "Documents" / "Codex" / "2026-12-19" / "new-chat" / "outputs"
SETTLE = 15  # s


def sha(path: Path) -> str:
    import hashlib
    return hashlib.sha256(path.read_bytes()).hexdigest()[:16]


def wanted() -> dict[str, set[str]]:
    items = json.loads(LISTA.read_text(encoding="utf-8"))["items"]
    normal = {i["file"] for i in items if not i["exists"] and not i["section"].startswith("D")}
    navidad = {i["file"] for i in items if i.get("xmas") and not i["section"].startswith("D")}
    return {"normal": normal, "navidad": navidad}


def main():
    src = Path(sys.argv[1]) if len(sys.argv) > 1 else DEFAULT
    want = wanted()
    hold = json.loads(REVISION.read_text(encoding="utf-8")) if REVISION.exists() else {}
    copied, same, pending, ignored, busy = [], 0, [], [], []
    now = time.time()
    for folder in ("normal", "navidad"):
        for path in sorted((src / folder).glob("*.png")) if (src / folder).exists() else []:
            if path.name not in want[folder]:
                ignored.append(f"{folder}/{path.name}")
                continue
            if now - path.stat().st_mtime < SETTLE:
                busy.append(f"{folder}/{path.name}")
                continue
            try:
                with Image.open(path) as im:
                    im.verify()
            except Exception:  # noqa: BLE001  (a medio escribir o dañado)
                busy.append(f"{folder}/{path.name}")
                continue
            target = DEST / folder / path.name
            mark = hold.get(f"{folder}/{path.name}")
            if target.exists() and mark and mark["sha"] == sha(target) and not filecmp.cmp(path, target, shallow=False):
                keep = DEST / "anteriores" / folder / f"{path.stem}-{time.strftime('%H%M%S')}.png"
                keep.parent.mkdir(parents=True, exist_ok=True)
                shutil.move(target, keep)
                shutil.copy2(path, target)
                copied.append(f"{folder}/{path.name} (regenerado; el dudoso, en anteriores/)")
                continue
            if target.exists():
                if filecmp.cmp(path, target, shallow=False):
                    same += 1
                    continue
                spare = DEST / "pendientes" / folder / path.name
                if not (spare.exists() and filecmp.cmp(path, spare, shallow=False)):
                    spare.parent.mkdir(parents=True, exist_ok=True)
                    shutil.copy2(path, spare)
                    pending.append(f"{folder}/{path.name}")
                continue
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(path, target)
            copied.append(f"{folder}/{path.name}")
    for label, names in (("nuevos", copied), ("distintos, a pendientes/", pending),
                         ("fuera de la lista, ignorados", ignored), ("aún escribiéndose", busy)):
        if names:
            print(f"{label}: " + ", ".join(names))
    print(f"iguales: {same}")
    print(f"copiados: {len(copied)}")


if __name__ == "__main__":
    main()
