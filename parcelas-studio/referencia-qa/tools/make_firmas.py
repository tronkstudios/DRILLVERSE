"""Instrumentos propios de las firmas sonoras (studio/src/shared/Firmas.lua) y página para oírlas.

Uso, desde la raíz: py tools/make_firmas.py   (necesita numpy y `luau` en el PATH)
Salida:
  assets/audio/instrumentos/*.wav   14 instrumentos sintetizados aquí, sin muestras de terceros y todos
                                    afinados en do. Los sube el dueño y pone el ID en Assets.Propios.instrumentos.
  docs/musica/firmas.html           todas las firmas con botones. Suena con estos instrumentos, NO con las
                                    tomas de Roblox que usa el juego mientras los ID estén a 0.
Las partituras se leen del código real del juego, no están copiadas aquí.
"""
import base64
import io
import json
import pathlib
import subprocess
import sys
import tempfile
import wave

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parents[1]
SHARED = ROOT / "studio" / "src" / "shared"
OUT = ROOT / "assets" / "audio" / "instrumentos"
SR = 44100
C4 = 261.63
rng = np.random.default_rng(12)


def t(d):
    return np.arange(int(SR * d)) / SR


def bell(d, f, partials, attack=0.002):
    x = t(d)
    y = sum(a * np.sin(2 * np.pi * f * r * x) * np.exp(-x / k) for r, a, k in partials)
    return y * np.minimum(x / attack, 1)


def noise(d, lo, hi, decay, attack=0.002):
    n = int(SR * d)
    spec, f = np.fft.rfft(rng.standard_normal(n)), np.fft.rfftfreq(n, 1 / SR)
    spec[(f < lo) | (f > hi)] = 0
    y, x = np.fft.irfft(spec, n), t(d)
    return y / np.abs(y).max() * np.exp(-x / decay) * np.minimum(x / attack, 1)


def mix(d, *parts):
    y = np.zeros(int(SR * d))
    for start, sig in parts:
        i = int(SR * start)
        seg = sig[: len(y) - i]
        y[i : i + len(seg)] += seg
    return y


def brass(d, f, attack=0.04):
    """Metal de viento suave: armónicos que se abren al entrar, con un vibrato leve."""
    x = t(d)
    phase = 2 * np.pi * f * x + 0.05 * np.sin(2 * np.pi * 5.5 * x) * np.minimum(x / 0.4, 1) * 6
    y = sum(np.sin(k * phase) / k ** 1.25 * np.minimum(x / (attack * (1 + k * 0.25)), 1) for k in range(1, 9))
    return y * np.minimum(1, (d - x) / 0.25)


def semi(n, base=C4):
    return base * 2 ** (n / 12)


def instruments():
    glock = [(1, 1, 0.42), (2, 0.35, 0.3), (2.76, 0.3, 0.16), (5.4, 0.16, 0.07)]
    glass = [(1, 1, 0.3), (2.32, 0.4, 0.2), (4.25, 0.25, 0.1), (6.63, 0.12, 0.05)]
    x = t(0.9)
    drum = np.sin(2 * np.pi * np.cumsum(48 + 110 * np.exp(-x / 0.05)) / SR) * np.exp(-x / 0.24)
    glitter = [(i * 0.055 + rng.uniform(0, 0.02), bell(0.9, semi(s, C4 * 4), glass) * (1 - i / 26)) for i, s in enumerate([0, 7, 4, 12, 7, 16, 12, 19, 16, 24, 12, 19, 7, 16, 24, 19])]
    cx = t(2.4)
    swell = np.minimum(cx / 0.5, 1) * np.minimum((2.4 - cx) / 0.9, 1)
    choir = sum(np.sin(2 * np.pi * semi(s) * (1 + dt) * cx + 0.3 * np.sin(2 * np.pi * 4.6 * cx + p)) * a
                for s, a in [(0, 0.6), (7, 0.5), (12, 0.6), (16, 0.45), (19, 0.3)] for dt, p in [(-0.002, 0), (0.002, 2)]) * swell
    coins = [(i * 0.05 + rng.uniform(0, 0.03), bell(0.35, semi(s, C4 * 8), [(1, 1, 0.06), (1.51, 0.7, 0.05), (2.4, 0.4, 0.03)]) * rng.uniform(0.5, 1)) for i, s in enumerate([7, 12, 4, 16, 9, 19, 12, 7, 16, 12])]
    short = [(0, 0.13, [0, 4, 7]), (0.15, 0.13, [0, 4, 7]), (0.3, 1.5, [4, 7, 12])]
    long = [(0, 0.16, [0, 4, 7]), (0.18, 0.16, [0, 4, 7]), (0.36, 0.16, [0, 4, 7]), (0.54, 0.4, [5, 9, 12]), (0.96, 0.4, [7, 11, 14]), (1.38, 2.2, [7, 12, 16, 19])]
    fan = lambda notes: [(s, brass(d + 0.25, semi(n))) for s, d, chord in notes for n in chord + [chord[0] - 12]]
    return {
        "campana": bell(1.5, C4 * 2, glock),
        "madera": bell(0.5, C4, [(1, 1, 0.12), (3.93, 0.35, 0.045), (9.6, 0.15, 0.015)]),
        "metal": mix(0.9, (0, bell(0.9, C4 * 2, [(1, 0.8, 0.25), (1.5, 0.5, 0.2), (2.41, 0.55, 0.15), (3.93, 0.35, 0.1), (5.2, 0.25, 0.06)], 0.001)), (0, noise(0.05, 2000, 9000, 0.01) * 0.5)),
        "cristal": bell(0.9, C4 * 4, glass),
        "hielo": mix(0.9, (0, bell(0.9, C4 * 2, glass)), (0, bell(0.9, C4 * 2 * 1.006, glass) * 0.8), (0, noise(0.12, 5000, 14000, 0.03) * 0.25)),
        "tambor": mix(0.9, (0, drum), (0, noise(0.12, 100, 1800, 0.025) * 0.35)),
        "destello": mix(1.8, *glitter),
        "coro": choir,
        "chispa": mix(0.45, *[(rng.uniform(0, 0.28), noise(0.06, 2500, 12000, 0.012) * rng.uniform(0.4, 1)) for _ in range(11)]),
        "fuego": noise(0.8, 120, 2600, 0.22, 0.06),
        "estallido": mix(1.0, (0, noise(0.2, 3000, 14000, 0.04)), *[(rng.uniform(0.01, 0.3), bell(0.6, semi(s, C4 * 8), glass) * 0.35) for s in (0, 4, 7, 12, 2, 9, 14)]),
        "monedas": mix(0.9, *coins),
        "fanfarria": mix(2.1, *fan(short)),
        "fanfarriaMayor": mix(4.0, *fan(long), (1.38, np.resize(drum, int(SR * 0.9)) * 2.5)),
    }


def to_wav(y, sr=SR):
    data = io.BytesIO()
    with wave.open(data, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(sr)
        w.writeframes((np.clip(y, -1, 1) * 32767).astype("<i2").tobytes())
    return data.getvalue()


EXPORT = r"""
local function color(r, g, b) return { R = r, G = g, B = b, ToHex = function() return "" end, Lerp = function(s) return s end } end
Color3 = { fromRGB = color, new = color, fromHSV = color }
Vector3 = { new = function(x, y, z) return { X = x, Y = y, Z = z } end }
local function run(name) return loadstring(SRC[name], name)() end
local Config = {}
require = function(m) return m end
script = { Parent = Config }
for _, n in { "Assets", "Fields", "Treasures", "Miners", "Minerals", "LuckyBlock" } do Config[n] = run(n) end
script = { Parent = { Config = Config } }
local F = run("Firmas")
local groups, order = {}, {}
local function put(group, label, name)
	if not groups[group] then groups[group] = {} table.insert(order, group) end
	local notes = {}
	for _, n in F.scores[name].notes do table.insert(notes, ('["%s",%g,%.4f,%.3f]'):format(n.instrument, n.semitone, n.at, n.gain)) end
	table.insert(groups[group], ('{"label":"%s","volume":%g,"notes":[%s]}'):format(label, if name:find("^veta_%u") then 0.7 else 1, table.concat(notes, ",")))
end
local R = Config.Minerals.RARITY
for _, f in Config.Fields do
	for i, rock in f.rocks do put(f.name, rock.id .. " · " .. R[i].name, F.forOre(rock.id)) end
end
for _, id in { "Piedra", "Oro", "Diamante", "Ojo del huracán" } do put("Brillantes", id .. " brillante", F.forShiny(id)) end
for _, id in { "Cobre", "Oro", "Diamante", "Ojo del huracán" } do put("Cada vez que rompes uno raro", id, F.forBreak(id)) end
for _, it in Config.Treasures.LIST do put("Tesoros", it.id .. " · " .. R[it.rarity].name, F.forTreasure(it.id)) end
for r = 1, 5 do put("Vetas misteriosas", R[r].name, F.forVein(r)) end
for _, p in Config.LuckyBlock.PRIZES do put("Bloque de la Suerte", p.name, F.forLucky(p.id)) end
for _, r in { 2, 3, 4, 5 } do put("Premios del día y misiones", R[r].name, F.forPrize(r)) end
local done = {}
local list = {}
for id, def in pairs(Config.Miners.byId) do table.insert(list, def) end
table.sort(list, function(a, b) local x, y = Config.Miners.RARITY[a.rarity].order, Config.Miners.RARITY[b.rarity].order return x < y or (x == y and a.id < b.id) end)
for _, def in list do
	if not done[def.rarity] then
		done[def.rarity] = true
		put("Robots de caja", def.name .. " · " .. Config.Miners.RARITY[def.rarity].name, F.forRobot(def.id))
	end
end
for _, f in Config.Fields do put("Zonas nuevas", f.name, F.forZone(f.name)) end
put("Otros hallazgos", "Cofre escondido", "hallazgo_cofre")
put("Otros hallazgos", "Mena gigante", "hallazgo_mena")
put("Otros hallazgos", "Jefe derrotado", "hallazgo_jefe")
local out = {}
for _, g in order do table.insert(out, ('{"name":"%s","items":[%s]}'):format(g, table.concat(groups[g], ","))) end
local inst = {}
for n, i in F.INSTRUMENTS do table.insert(inst, ('"%s":[%g,%g]'):format(n, i[3], i[4])) end
print(('{"groups":[%s],"instruments":{%s}}'):format(table.concat(out, ","), table.concat(inst, ",")))
"""


def long_string(text):
    level = 1
    while "]" + "=" * level + "]" in text:
        level += 1
    return "[" + "=" * level + "[" + text + "]" + "=" * level + "]"


def scores():
    files = {n: SHARED / "Config" / f"{n}.lua" for n in ("Assets", "Fields", "Treasures", "LuckyBlock", "Miners", "Minerals")}
    files["Firmas"] = SHARED / "Firmas.lua"
    code = "SRC = {}\n" + "\n".join(f"SRC.{n} = {long_string(p.read_text(encoding='utf-8'))}" for n, p in files.items()) + EXPORT
    with tempfile.TemporaryDirectory() as tmp:
        path = pathlib.Path(tmp) / "firmas.luau"
        path.write_text(code, encoding="utf-8")
        run = subprocess.run(["luau", str(path)], capture_output=True, text=True, encoding="utf-8")
    if run.returncode:
        sys.exit(run.stderr + run.stdout)
    return json.loads(run.stdout)


def render(item, sounds, table):
    """Mezcla una firma como el motor del juego: velocidad, volumen y cola recortada."""
    out = np.zeros(SR * 9)
    for name, semitone, at, gain in item["notes"]:
        y, (volume, cut) = sounds[name], table[name]
        y = np.interp(np.arange(0, len(y), 2 ** (semitone / 12)), np.arange(len(y)), y)[: int(SR * (cut + 0.12))]
        fade = min(int(SR * 0.12), len(y))
        y[-fade:] = y[-fade:] * np.linspace(1, 0, fade)
        i = int(SR * at)
        out[i : i + len(y)] += y * volume * gain * item["volume"]
    return out


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    OUT.mkdir(parents=True, exist_ok=True)
    sounds = instruments()
    for name, y in sounds.items():
        y = y / np.abs(y).max() * 0.8
        fade = int(SR * 0.015)
        y[-fade:] *= np.linspace(1, 0, fade)
        sounds[name] = y
        (OUT / f"{name}.wav").write_bytes(to_wav(y))
    data = scores()
    peaks = []
    for group in data["groups"]:
        for item in group["items"]:
            y = render(item, sounds, data["instruments"])
            peaks.append((float(np.abs(y).max()), group["name"] + ": " + item["label"], float(np.sqrt((y ** 2).sum() / SR))))
    peaks.sort(reverse=True)
    print(len(sounds), "instrumentos,", len(peaks), "firmas. Picos más altos:", [(round(p, 2), n) for p, n, _ in peaks[:4]])
    energy = {n: e for _, n, e in peaks}
    for n in ("Pradera Pedrusca: Piedra · Común", "Pradera Pedrusca: Carbón · Raro", "Cantera Vieja: Diamante · Legendario", "Cumbre de la Tormenta: Ojo del huracán · Legendario"):
        print("  energía", round(energy[n], 3), n)
    data["audio"] = {n: base64.b64encode(to_wav(y)).decode() for n, y in sounds.items()}
    page = (ROOT / "tools" / "firmas_plantilla.html").read_text(encoding="utf-8")
    target = ROOT / "docs" / "musica" / "firmas.html"
    target.write_text(page.replace("/*DATOS*/null", json.dumps(data, ensure_ascii=False)), encoding="utf-8")
    print(target.relative_to(ROOT), round(target.stat().st_size / 1e6, 1), "MB")


if __name__ == "__main__":
    main()
