"""Compara el lugar binario de Parcelas con los scripts distribuidos.

Requiere Python 3.14 o zstandard. En versiones antiguas de Studio se usa el
lector LZ4 que incluye el repositorio. Solo lectura, sin iniciar Roblox.
"""
from pathlib import Path
import hashlib
import re
import struct
import sys

try:
    from compression import zstd
except ImportError:
    import zstandard as zstd

ROOT = Path(__file__).resolve().parents[1]
SCRIPT = {"Script", "LocalScript", "ModuleScript"}


def blocks(path):
    with path.open("rb") as f:
        header = f.read(32)
        assert header[:8] == b"<roblox!", "Se esperaba un lugar binario"
        while True:
            kind, c, u, _ = struct.unpack("<4sIII", f.read(16))
            b = f.read(c or u)
            if c:
                if b[:4] == b"\x28\xb5\x2f\xfd":
                    b = zstd.decompress(b)
                else:
                    sys.path.insert(0, str(ROOT.parent / "tools/vista_place"))
                    from rbxl_piezas import lz4
                    b = lz4(b, u)
            assert len(b) == u
            yield kind, b
            if kind == b"END\0":
                break


def references(b, n):
    acc = 0
    values = []
    for i in range(n):
        v = (b[i] << 24) | (b[n+i] << 16) | (b[2*n+i] << 8) | b[3*n+i]
        acc += (v >> 1) ^ -(v & 1)
        values.append(acc)
    return values


def strings(b, n):
    p = 0
    for _ in range(n):
        size, = struct.unpack_from("<I", b, p)
        p += 4
        yield b[p:p+size]
        p += size
    assert p == len(b), "Longitud inesperada en una propiedad"


def normalized(b):
    return b.removeprefix(b"\xef\xbb\xbf").replace(b"\r\n", b"\n")


def scripts(path):
    classes, kinds, parents, names, sources, links = {}, {}, {}, {}, {}, {}
    for kind, b in blocks(path):
        if kind in (b"INST", b"PROP"):
            idx, k = struct.unpack_from("<II", b)
            title = b[8:8+k].decode()
            typ = b[8+k]
            q = b[9+k:]
            if kind == b"INST":
                n, = struct.unpack_from("<I", q)
                refs = references(q[4:], n)
                classes[idx] = refs
                for ref in refs:
                    kinds[ref] = title
            elif title in ("Name", "Source", "LinkedSource") and typ == 1:
                group = classes[idx]
                d = {"Name": names, "Source": sources, "LinkedSource": links}[title]
                d.update(zip(group, strings(q, len(group))))
        elif kind == b"PRNT":
            n, = struct.unpack_from("<I", b, 1)
            parents.update(zip(references(b[5:], n), references(b[5+4*n:], n)))

    def location(ref):
        chain = []
        while ref >= 0:
            chain.append(names.get(ref, kinds[ref].encode()).decode("utf-8"))
            ref = parents[ref]
            assert len(chain) < 128, "Ciclo en el árbol"
        return "/".join(reversed(chain))

    out, archived = {}, {}
    for ref, cls in kinds.items():
        if cls not in SCRIPT:
            continue
        name = location(ref)
        dest = archived if name.startswith(("ServerStorage/Copia_scripts_2026_12_14/", "ServerStorage/Copia_mapa_v10/", "ServerStorage/Copia_robots_2026_12_17/")) else out
        assert name not in dest and not links.get(ref), "Ruta duplicada o enlazada " + name
        dest[name] = (cls, normalized(sources[ref]))
    return out, archived


def files():
    out = {}
    base = ROOT / "src"
    for path in base.rglob("*.luau"):
        parts = list(path.relative_to(base).parts)
        root = {"server": "ServerScriptService", "client": "StarterPlayer/StarterPlayerScripts",
                "shared": "ReplicatedStorage/Shared"}[parts.pop(0)]
        filename = parts.pop()
        cls = "Script" if filename.endswith(".server.luau") else (
            "LocalScript" if filename.endswith(".client.luau") else "ModuleScript")
        name = re.sub(r"(\.(server|client))?\.luau$", "", filename)
        if name != "init":
            parts.append(name)
        location = "/".join([root] + parts)
        assert location not in out
        out[location] = cls, normalized(path.read_bytes())
    return out


if __name__ == "__main__":
    place = Path(sys.argv[1]) if len(sys.argv) > 1 else ROOT / "DRILLVERSE-Parcelas.rbxl"
    live, backup = scripts(place)
    expected = files()
    bad = [name for name in sorted(set(live) | set(expected)) if live.get(name) != expected.get(name)]
    print("Scripts del juego", len(live), "fuentes", len(expected), "históricos sin ejecutar", len(backup))
    print("Diferencias", len(bad))
    for name in bad[:15]:
        print(name, "en Studio" if name in live else "falta en Studio",
              "en src" if name in expected else "falta en src")
    print("SHA-256", hashlib.sha256(place.read_bytes()).hexdigest())
    raise SystemExit(int(bool(bad)))
