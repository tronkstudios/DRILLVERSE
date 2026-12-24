"""Aspecto de los minerales sin Studio: construye las 60 rocas y sus iconos 3D con el código real
de studio/src (Models.rock, MineralModels.build, MineralLooks) sobre un Roblox simulado con giros de
verdad (minerales_roblox.luau), comprueba la escalera de rareza y el presupuesto, y opcionalmente
dibuja las piezas con las formas talladas del GemKit (studio/docs/herramientas/minerales_kit.py).

Uso, desde la raíz de qa-clasica:
    py tests/luau/minerales_aspecto.py                  # solo comprobaciones (devuelve 0 si pasan)
    py tests/luau/minerales_aspecto.py --antes CARPETA  # compara con otra copia de studio/src/shared
    py tests/luau/minerales_aspecto.py --dibujar SALIDA # además, hojas PNG (con --antes, comparativas)

El dibujo es una simulación: formas, colores, materiales y piezas son los del juego, pero la luz,
el neón, las partículas y la columna de luz se pintan aparte para que se vean en una imagen fija.
No mide fotogramas: eso solo se puede medir en Play (Studio o móvil real).
"""
import argparse
import math
import pathlib
import shutil
import subprocess
import sys
import tempfile

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[2]
HERE = ROOT / "tests" / "luau"
SHARED = ROOT / "studio" / "src" / "shared"
KIT_DIR = ROOT / "studio" / "docs" / "herramientas"
LUAU = shutil.which("luau")
MODULES = ["Config/Parcelas", "Config/Fields", "Config/Minerals", "Config/Treasures", "MineralLooks", "MineralModels", "Models"]
STUBS = """
stub("Settle", { fix = function() return 0 end, check = function() return 0, {} end })
stub("DrillModels", {})
stub("Config/Drills", {})
"""
WEIGHT = [42, 24, 18, 12, 4]  # Config/Fields: peso de cada rareza al salir una roca
ROCKS_PER_FIELD = 20  # MapBuilder: rocas por zona

sys.path.insert(0, str(KIT_DIR))
import minerales_kit as kit  # noqa: E402  (formas del GemKit como uniones de poliedros)


def long_string(text):
    level = 0
    while ("]" + "=" * level + "]") in text:
        level += 1
    eq = "=" * level
    return f"[{eq}[\n{text}]{eq}]"


def kit_boxes():
    out = {}
    for name, ops in kit.K.items():
        lo, hi = kit.bbox(ops)
        out[name] = (lo, hi)
    return out


DUMP = r"""
local Fields = require(shared.Config.Fields)
local Looks = require(shared.MineralLooks)
local MineralModels = require(shared.MineralModels)
local Models = require(shared.Models)
local Treasures = require(shared.Config.Treasures)

local function f(x) return string.format("%.4f", x) end
local function dump(scene, root)
	local parts = 0
	local list = { root }
	for _, d in root:GetDescendants() do table.insert(list, d) end
	for _, d in list do
		if d:IsA("BasePart") then
			parts += 1
			local c = d.CFrame
			local comps = { c:GetComponents() }
			for i, v in comps do comps[i] = f(v) end
			print(table.concat({ "PART", scene, d:GetAttribute("Kit") or "", d.ClassName, d.Shape and d.Shape.Name or "",
				f(d.Size.X) .. "," .. f(d.Size.Y) .. "," .. f(d.Size.Z), table.concat(comps, ","),
				f(d.Color.R) .. "," .. f(d.Color.G) .. "," .. f(d.Color.B), d.Material.Name, f(d.Transparency), f(d.Reflectance or 0),
				d.Name, tostring(d:GetAttribute("Gem") == true) }, "\t"))
		elseif d.ClassName == "ParticleEmitter" then
			local size = 0
			for _, k in d.Size.Keypoints do size = math.max(size, k.Value) end
			local col = d.Color.Keypoints[#d.Color.Keypoints]
			print(table.concat({ "EMIT", scene, f(d.Rate), f(size), f(col.R) .. "," .. f(col.G) .. "," .. f(col.B) }, "\t"))
		elseif d.ClassName == "PointLight" then
			print(table.concat({ "LIGHT", scene, f(d.Range), f(d.Brightness), f(d.Color.R) .. "," .. f(d.Color.G) .. "," .. f(d.Color.B) }, "\t"))
		elseif d.ClassName == "Beam" then
			local a, b = d.Attachment0.WorldPosition, d.Attachment1.WorldPosition
			local col = d.Color.Keypoints[1]
			print(table.concat({ "BEAM", scene, f(a.Y), f(b.Y), f(d.Width0), f(col.R) .. "," .. f(col.G) .. "," .. f(col.B) }, "\t"))
		end
	end
	return parts
end

for fieldId, field in Fields do
	for tier, def in field.rocks do
		math.randomseed(1000 + fieldId * 10 + tier)
		local rock = Models.rock(def, fieldId, Vector3.new(0, 0, 0))
		local parts = dump("rock:" .. def.id, rock)
		print(table.concat({ "INFO", "rock:" .. def.id, def.id, tostring(fieldId), tostring(tier), tostring(Looks.finish(def.id)), f(rock:GetAttribute("Height")), tostring(parts) }, "\t"))
		local icon = MineralModels.build(def)
		parts = dump("icon:" .. def.id, icon)
		print(table.concat({ "INFO", "icon:" .. def.id, def.id, tostring(fieldId), tostring(tier), tostring(Looks.finish(def.id)), "0", tostring(parts) }, "\t"))
	end
end
for _, item in Treasures.LIST do
	local icon = MineralModels.build(item)
	local parts = dump("icon:" .. item.id, icon)
	print(table.concat({ "INFO", "icon:" .. item.id, item.id, "0", tostring(item.rarity), tostring(Looks.finish(item.id)), "0", tostring(parts) }, "\t"))
end
"""


def run(shared_dir):
    boxes = kit_boxes()
    gem = "local GEMKIT = {\n" + "\n".join(
        f'["{n}"] = {{ {hi[0]-lo[0]:.5f}, {hi[1]-lo[1]:.5f}, {hi[2]-lo[2]:.5f} }},' for n, (lo, hi) in boxes.items() if n != "perla"
    ) + "\n}\n"
    rows = []
    for mod in MODULES:
        path = shared_dir / (mod + ".lua")
        rows.append(f'["{mod}"] = ' + long_string(path.read_text(encoding="utf-8")) + ",")
    sources = "local SOURCES = {\n" + "\n".join(rows) + "\n}\n"
    script = gem + sources + (HERE / "minerales_roblox.luau").read_text(encoding="utf-8") + STUBS + DUMP
    with tempfile.TemporaryDirectory() as tmp:
        target = pathlib.Path(tmp) / "minerales.luau"
        target.write_text(script, encoding="utf-8")
        result = subprocess.run([LUAU, str(target)], capture_output=True, text=True, encoding="utf-8")
    if result.returncode != 0:
        print(result.stdout[-2000:])
        print(result.stderr[-4000:])
        raise SystemExit("La construcción en Luau ha fallado")
    scenes = {}
    for line in result.stdout.splitlines():
        cols = line.split("\t")
        kind = cols[0]
        if kind not in ("PART", "EMIT", "LIGHT", "BEAM", "INFO"):
            continue
        sc = scenes.setdefault(cols[1], {"parts": [], "emit": [], "light": [], "beam": [], "info": None})
        if kind == "PART":
            nums = [float(x) for x in cols[6].split(",")]
            sc["parts"].append({
                "kit": cols[2], "cls": cols[3], "shape": cols[4],
                "size": np.array([float(x) for x in cols[5].split(",")]),
                "pos": np.array(nums[:3]), "rot": np.array(nums[3:]).reshape(3, 3),
                "color": np.array([float(x) for x in cols[7].split(",")]),
                "mat": cols[8], "transp": float(cols[9]), "refl": float(cols[10]), "name": cols[11], "gem": cols[12] == "true",
            })
        elif kind == "EMIT":
            sc["emit"].append({"rate": float(cols[2]), "size": float(cols[3]), "color": np.array([float(x) for x in cols[4].split(",")])})
        elif kind == "LIGHT":
            sc["light"].append({"range": float(cols[2]), "bright": float(cols[3])})
        elif kind == "BEAM":
            sc["beam"].append({"y0": float(cols[2]), "y1": float(cols[3]), "w": float(cols[4]), "color": np.array([float(x) for x in cols[5].split(",")])})
        else:
            sc["info"] = {"id": cols[2], "field": int(cols[3]), "tier": int(cols[4]), "finish": int(cols[5]), "height": float(cols[6]), "count": int(cols[7])}
    return scenes


# ----------------------------------------------------------------- ESCALERA DE RAREZA
def signals(sc):
    """Lo que se ve de una roca o icono, para comparar rarezas: cuántas cosas brillan, etc."""
    parts = sc["parts"]
    return {
        "minerales": sum(1 for p in parts if p["name"] == "Gema"),
        "destellos": sum(1 for p in parts if p["name"] == "Destello"),
        "neon": sum(1 for p in parts if p["mat"] == "Neon"),
        "aro": sum(1 for p in parts if p["name"] == "Aro"),
        "particulas": sum(e["rate"] for e in sc["emit"]),
        "luz": len(sc["light"]),
        "columna": len(sc["beam"]),
        "piezas": len(parts),
    }


def score(sig):
    # Lo que hace que un niño vea "esta es mejor": más minerales, brillo, aro, chispas, luz.
    return sig["minerales"] + 2 * sig["destellos"] + 3 * min(sig["aro"], 1) + sig["aro"] + sig["particulas"] + 4 * sig["luz"] + 4 * sig["columna"]


def check(scenes):
    fails = []
    by_field = {}
    for name, sc in scenes.items():
        info = sc["info"]
        if name.startswith("rock:"):
            by_field.setdefault(info["field"], []).append((info["tier"], name, sc))
    weighted = 0.0
    budget = []
    for field, rows in sorted(by_field.items()):
        rows.sort()
        last = None
        expected = 0.0
        for tier, name, sc in rows:
            sig = signals(sc)
            info = sc["info"]
            if info["finish"] < tier:
                fails.append(f"{name}: acabado {info['finish']} por debajo de su rareza {tier}")
            if tier < 5 and (sig["luz"] or sig["columna"]):
                fails.append(f"{name}: luz o columna en una rareza {tier} (solo legendarios)")
            s = score(sig)
            if last is not None and s <= last:
                fails.append(f"{name}: no se ve más especial que la rareza anterior ({s} <= {last})")
            last = s
            weighted += WEIGHT[tier - 1] / 100 * sig["piezas"]
            expected += WEIGHT[tier - 1] / 100 * sig["particulas"]
        budget.append(expected * ROCKS_PER_FIELD)
    for name, sc in scenes.items():
        if name.startswith("icon:") and sc["info"]["field"] > 0:
            pass
    icons = {}
    for name, sc in scenes.items():
        if name.startswith("icon:") and sc["info"]["field"] > 0:
            icons.setdefault(sc["info"]["field"], []).append((sc["info"]["tier"], name, sc))
    for field, rows in icons.items():
        rows.sort()
        last = None
        for tier, name, sc in rows:
            s = score(signals(sc))
            if last is not None and s <= last:
                fails.append(f"{name}: icono no más especial que la rareza anterior ({s} <= {last})")
            last = s
    return fails, weighted / len(by_field), max(budget)


def summary(scenes, title):
    print(f"\n== {title} ==")
    per_tier = {t: [] for t in range(1, 6)}
    for name, sc in scenes.items():
        if name.startswith("rock:"):
            per_tier[sc["info"]["tier"]].append(signals(sc))
    print("rareza  minerales destellos aro particulas/s luz columna piezas")
    for t, rows in per_tier.items():
        avg = lambda k: sum(r[k] for r in rows) / len(rows)  # noqa: E731
        print(f"  {t}      {avg('minerales'):5.1f}    {avg('destellos'):4.1f}    {avg('aro'):3.1f}   {avg('particulas'):5.1f}       {avg('luz'):3.1f}  {avg('columna'):3.1f}    {avg('piezas'):5.1f}")


# ----------------------------------------------------------------- DIBUJO
SKY_TOP, SKY_LOW = np.array([120, 175, 235.]), np.array([205, 228, 250.])
GROUND = np.array([104, 168, 84.])
LIGHT = kit.unit((-0.45, 0.85, 0.55))
_ops_cache = {}


def ops_of(p):
    """Poliedros de una pieza en su espacio de kit, y el paso de coordenadas de la pieza al kit."""
    if p["kit"] and p["kit"] in kit.K:
        ops = kit.K[p["kit"]]
        if p["kit"] not in _ops_cache:
            _ops_cache[p["kit"]] = kit.bbox(ops)
        lo, hi = _ops_cache[p["kit"]]
        return ops, (hi - lo) / p["size"], (lo + hi) / 2
    if p["shape"] == "Ball":
        d = p["size"].min()
        return kit.K["perla"], np.full(3, 1.1 / d), np.zeros(3)
    return [("+", kit.box(*p["size"]))], np.ones(3), np.zeros(3)


def shade(p, n, view):
    col = p["color"] * 255
    if p["mat"] == "Neon":
        return np.clip(col * 1.05 + 40, 0, 255) * np.ones((len(n), 1))
    nd = np.clip(n @ LIGHT, 0, 1)[:, None]
    refl = view - 2 * (view * n).sum(1, keepdims=True) * n
    spec = (np.clip(refl @ LIGHT, 0, 1) ** 24)[:, None]
    sky = np.clip(refl[:, 1] * 0.5 + 0.5, 0, 1)[:, None]
    k = {"Slate": (0.48, 0.55, 0.0), "CorrodedMetal": (0.45, 0.55, 0.05), "SmoothPlastic": (0.5, 0.6, 0.15),
         "Metal": (0.42, 0.62, 0.45), "Foil": (0.4, 0.62, 0.8), "Glass": (0.55, 0.55, 0.9)}.get(p["mat"], (0.5, 0.6, 0.15))
    base = col * (k[0] + k[1] * nd)
    r = max(p["refl"], 0.04) + (0.12 if p["mat"] in ("Glass", "Foil") else 0)
    out = base * (1 - r) + r * sky * np.array([235, 245, 255.]) + spec * 255 * k[2]
    if p["mat"] == "Glass":
        out = out * 0.85 + col * 0.25  # algo de luz que atraviesa el cristal
    return np.clip(out, 0, 255)


def bounds(sc):
    parts = sc["parts"]
    lo = np.min([p["pos"] - np.abs(p["rot"]) @ (p["size"] / 2) for p in parts], 0)
    hi = np.max([p["pos"] + np.abs(p["rot"]) @ (p["size"] / 2) for p in parts], 0)
    for b in sc["beam"]:
        hi[1] = max(hi[1], lo[1] + (hi[1] - lo[1]) * 1.25)
    lo[1] -= (hi[1] - lo[1]) * 0.12  # aire por debajo: la etiqueta tapa el borde de abajo
    return lo, hi


def render_scene(sc, px=220, yaw=32, pitch=22, frame=None, ground=True, bg=None):
    parts = sc["parts"]
    lo, hi = bounds(sc) if frame is None else frame
    center = (lo + hi) / 2
    radius = np.linalg.norm(hi - lo) / 2 * 1.05
    M = kit.rot(0, yaw, 0) @ kit.rot(-pitch, 0, 0)
    fwd, right, up = M @ np.array([0, 0, 1.]), M @ np.array([1., 0, 0]), M @ np.array([0, 1., 0])
    u = np.linspace(-radius, radius, px)
    X, Y = np.meshgrid(u, -u)
    O = (center + X[..., None] * right + Y[..., None] * up + fwd * 6 * radius).reshape(-1, 3)
    D = np.tile(-fwd, (len(O), 1))
    t_best = np.full(len(O), np.inf)
    img = np.zeros((len(O), 3))
    vy = (Y.reshape(-1) / radius + 1) / 2
    img[:] = (SKY_LOW + (SKY_TOP - SKY_LOW) * vy[:, None]) if bg is None else bg
    gy = 0.0
    if ground:
        with np.errstate(divide="ignore", invalid="ignore"):
            tg = (gy - O[:, 1]) / D[:, 1]
        hitg = (tg > 0) & np.isfinite(tg)
        hp = O + D * tg[:, None]
        g = GROUND * (0.92 + 0.08 * ((np.floor(hp[:, 0] / 2) + np.floor(hp[:, 2] / 2)) % 2))[:, None]
        img[hitg] = g[hitg]
        t_best[hitg] = tg[hitg]
    # Aros y luz en el suelo: halo suave alrededor (se pinta antes que las piezas).
    for light in sc["light"]:
        hp = O + D * np.where(np.isfinite(t_best), t_best, 0)[:, None]
        d = np.linalg.norm((hp - center)[:, [0, 2]], axis=1)
        glow = np.clip(1 - d / (light["range"] * 0.55), 0, 1) ** 2 * 0.55
        img = img * (1 - glow[:, None]) + glow[:, None] * np.array([255, 236, 170.])
    for p in parts:
        ops, scale, kc = ops_of(p)
        R = p["rot"]
        Ol = ((O - p["pos"]) @ R) * scale + kc
        Dl = (D @ R) * scale
        t, n = kit.trace(ops, Ol, Dl)
        hit = np.isfinite(t) & (t < t_best) & (t > 0)
        if not hit.any():
            continue
        nw = (n[hit] * scale) @ R.T
        nw /= np.linalg.norm(nw, axis=1, keepdims=True) + 1e-9
        col = shade(p, nw, D[hit])
        a = 1 - p["transp"] * 0.6
        img[hit] = col * a + img[hit] * (1 - a)
        t_best[hit] = t[hit]
    img = img.reshape(px, px, 3)
    # Columna de luz (Beam): franja vertical que se aclara hacia arriba.
    for b in sc["beam"]:
        cx = px / 2
        w = b["w"] / (2 * radius) * px
        ys = np.arange(px)
        world_y = center[1] + radius - ys / px * 2 * radius
        k = np.clip((world_y - b["y0"]) / max(b["y1"] - b["y0"], 1e-6), 0, 1)
        alpha = (0.26 * (1 - k))[:, None] * np.clip(1 - np.abs(np.arange(px)[None, :] - cx) / (w / 2 * (1 - 0.8 * k[:, None]) + 1), 0, 1)
        img = img * (1 - alpha[..., None]) + alpha[..., None] * (b["color"] * 255)
    # Partículas: una muestra fija de chispas en forma de estrella, tantas como salen por segundo.
    rate = sum(e["rate"] for e in sc["emit"])
    if rate > 0:
        e = sc["emit"][0]
        g = np.random.RandomState(7)
        n = int(round(rate * 1.4))
        for _ in range(n):
            q = center + np.array([g.uniform(-1, 1), g.uniform(0.1, 1.1), g.uniform(-1, 1)]) * (hi - lo) / 2 * np.array([1.2, 1, 1.2])
            rel = q - (center + fwd * 6 * radius)
            sx = int((rel @ right / radius + 1) / 2 * px)
            sy = int((1 - rel @ up / radius) / 2 * px)
            r = max(2, int(e["size"] / (2 * radius) * px * 0.9))
            colr = np.clip(e["color"] * 255 * 0.5 + 140, 0, 255)
            for d in range(-r, r + 1):
                fade = 1 - abs(d) / (r + 1)
                for yy, xx in ((sy + d, sx), (sy, sx + d)):
                    if 0 <= yy < px and 0 <= xx < px:
                        img[yy, xx] = img[yy, xx] * (1 - fade) + colr * fade
    return np.clip(img, 0, 255).astype(np.uint8)


def label(img, text, color=(255, 255, 255)):
    from PIL import Image, ImageDraw, ImageFont
    im = Image.fromarray(img)
    dr = ImageDraw.Draw(im)
    try:
        font = ImageFont.truetype("arialbd.ttf", 15)
    except OSError:
        try:
            font = ImageFont.truetype("DejaVuSans-Bold.ttf", 15)
        except OSError:
            font = ImageFont.load_default()
    w = dr.textlength(text, font=font)
    dr.rectangle([0, im.height - 22, im.width, im.height], fill=(30, 34, 48))
    dr.text(((im.width - w) / 2, im.height - 20), text, fill=color, font=font)
    return np.array(im)


RARITY = [((170, 176, 190), "Común"), ((90, 200, 110), "Poco común"), ((70, 150, 255), "Raro"), ((175, 95, 240), "Épico"), ((255, 190, 40), "Legendario")]


def sheet(scenes, names, cols, px, path, kind, frames=None):
    from PIL import Image
    rows = -(-len(names) // cols)
    out = np.full((rows * (px + 4), cols * (px + 4), 3), 24, np.uint8)
    for i, name in enumerate(names):
        sc = scenes.get(name)
        if not sc:
            continue
        frame = frames.get(name) if frames else None
        tile = render_scene(sc, px, frame=frame, ground=(kind == "rock"), bg=None if kind == "rock" else np.array([52, 60, 84.]))
        tier = sc["info"]["tier"]
        tile = label(tile, sc["info"]["id"], RARITY[min(tier, 5) - 1][0])
        y, x = divmod(i, cols)
        out[y * (px + 4):y * (px + 4) + px, x * (px + 4):x * (px + 4) + px] = tile
    Image.fromarray(out).save(path)
    return out


def compare(before, after, names, px, path, kind, title):
    from PIL import Image, ImageDraw, ImageFont
    cols = len(names)
    frames = {}  # el mismo encuadre antes y ahora, para comparar tamaños de verdad
    for n in names:
        (la, ha), (lb, hb) = bounds(before[n]), bounds(after[n])
        frames[n] = (np.minimum(la, lb), np.maximum(ha, hb))
    a = sheet(before, names, cols, px, path.with_suffix(".antes.png"), kind, frames)
    b = sheet(after, names, cols, px, path.with_suffix(".despues.png"), kind, frames)
    head = 34
    out = np.full((head + a.shape[0] + b.shape[0] + 2 * head, a.shape[1] + 110, 3), 24, np.uint8)
    out[head:head + a.shape[0], 110:] = a
    out[2 * head + a.shape[0]:2 * head + a.shape[0] + b.shape[0], 110:] = b
    im = Image.fromarray(out)
    dr = ImageDraw.Draw(im)
    try:
        font = ImageFont.truetype("arialbd.ttf", 18)
    except OSError:
        try:
            font = ImageFont.truetype("DejaVuSans-Bold.ttf", 18)
        except OSError:
            font = ImageFont.load_default()
    dr.text((10, 8), title, fill=(255, 255, 255), font=font)
    dr.text((10, head + a.shape[0] // 2 - 10), "ANTES", fill=(255, 140, 140), font=font)
    dr.text((10, 2 * head + a.shape[0] + b.shape[0] // 2 - 10), "AHORA", fill=(140, 255, 160), font=font)
    for i, (color, name) in enumerate(RARITY[:cols]):
        dr.text((110 + i * (px + 4) + 8, head + a.shape[0] + 8), name, fill=color, font=font)
    im.save(path)
    path.with_suffix(".antes.png").unlink()
    path.with_suffix(".despues.png").unlink()


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser()
    ap.add_argument("--antes", type=pathlib.Path, help="otra copia de studio/src/shared para comparar")
    ap.add_argument("--dibujar", type=pathlib.Path, help="carpeta donde dejar las hojas PNG")
    ap.add_argument("--px", type=int, default=200)
    args = ap.parse_args()
    if not LUAU:
        print("No encuentro `luau` en el PATH.")
        return 2
    after = run(SHARED)
    summary(after, "ahora")
    fails, parts, particles = check(after)
    print(f"\nPiezas por roca (media según lo que sale): {parts:.1f}")
    print(f"Partículas por segundo en la zona peor (20 rocas): {particles:.0f}")
    before = None
    if args.antes:
        before = run(args.antes)
        summary(before, "antes")
        _, parts_b, particles_b = check(before)
        print(f"\nAntes: {parts_b:.1f} piezas por roca, {particles_b:.0f} partículas/s en la zona peor")
        if parts > parts_b * 1.15:
            fails.append(f"Más del 15 % de piezas por roca que antes ({parts:.1f} frente a {parts_b:.1f})")
    if particles > 60:
        fails.append(f"Demasiadas partículas por zona ({particles:.0f}/s; tope 60)")
    if args.dibujar:
        args.dibujar.mkdir(parents=True, exist_ok=True)
        fields = {}
        for name, sc in after.items():
            if name.startswith("rock:"):
                fields.setdefault(sc["info"]["field"], []).append((sc["info"]["tier"], sc["info"]["id"]))
        for fid in sorted(fields):
            fields[fid].sort()
        if before:
            for fid in (1, 5, 8, 12):
                ids = [i for _, i in fields[fid]]
                compare(before, after, ["rock:" + i for i in ids], args.px, args.dibujar / f"rocas_zona{fid:02d}.png", "rock", f"Zona {fid}: rocas de común a legendario")
                compare(before, after, ["icon:" + i for i in ids], args.px - 40, args.dibujar / f"iconos_zona{fid:02d}.png", "icon", f"Zona {fid}: iconos de la mochila")
        names = ["rock:" + i for fid in sorted(fields) for _, i in fields[fid]]
        sheet(after, names, 5, args.px - 40, args.dibujar / "rocas_todas.png", "rock")
        print(f"\nHojas en {args.dibujar}")
    print()
    for f in fails:
        print("FALLA:", f)
    print("OK" if not fails else f"{len(fails)} fallos")
    return 0 if not fails else 1


if __name__ == "__main__":
    raise SystemExit(main())
