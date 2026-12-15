"""Sintetiza los efectos de sonido de Drillverse (versión 2: más cuerpo, estéreo y sala, menos «robótico»).
Salida: assets/sounds/*.ogg. Uso: python tools/make_sounds.py   (necesita numpy, scipy y ffmpeg)

Cada sonido se monta por capas, como se hace con los efectos de verdad: un ataque (el «clic» del golpe),
un cuerpo (la resonancia del material, con modos inarmónicos ligeramente desafinados) y una cola (escombros,
aire y una sala corta). Los nombres de archivo son los mismos que usa Shared/Config/Assets.lua.
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "audio"))
import numpy as np
from dsp import *  # noqa

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sounds")
seed(7)


def modes(d, base, table, spread=0.004):
    """Resonador modal: [(ratio, decay, amp)]. Cada modo lleva una pareja desafinada que bate un poco."""
    y = np.zeros(n_of(d))
    for ratio, dec, amp in table:
        f = base * ratio * (1 + rng.uniform(-spread, spread))
        ph = rng.uniform(0, 6.28)
        y += (sine(d, f, ph) + sine(d, f * (1 + rng.uniform(0.001, 0.004)), ph) * 0.6) * env(d, dec, 0.0008) * amp
    return y


def debris(d, lo, hi, count, size=(0.01, 0.05), decay_scale=1.0):
    """Lluvia de trocitos: granos cortos de ruido filtrado, cada vez más espaciados y flojos."""
    y = np.zeros((2, n_of(d)))
    for i in range(count):
        s = (rng.random() ** 1.7) * (d - 0.12)
        L = rng.uniform(*size)
        g = band(L, lo * rng.uniform(0.7, 1.3), hi * rng.uniform(0.6, 1)) * env(L, L / 4 * decay_scale, 0.0005)
        g *= rng.uniform(0.25, 1) * (1 - s / d) ** 1.5
        y += mix(d, (s, g, rng.uniform(-0.7, 0.7)))
    return y


def thump(d, f0, f1, decay):
    return freq_sine(glide(d, f0, f1, 0.4)) * env(d, decay, 0.001)


def click(d, lo, hi, decay):
    return band(d, lo, hi) * env(d, decay, 0.0003)


S = {}

# ------------------------------------------------------------------ golpes del taladro (cortos: suenan muchas veces por segundo)
d = 0.35
S["hit_stone"] = reverb(mix(d,
    (0, click(0.03, 1500, 9000, 0.004) * 0.7),
    (0, thump(0.2, 180, 70, 0.045) * 0.9),
    (0, lp(band(0.2, 200, 3000), 1800) * env(0.2, 0.03) * 0.6),
    (0.005, debris(0.3, 1200, 6000, 7, (0.006, 0.02)) * 0.35),
), size=0.4, wet=0.12)

S["hit_crystal"] = reverb(mix(0.7,
    (0, click(0.02, 4000, 14000, 0.003) * 0.6),
    (0, modes(0.7, 1760, [(1, 0.22, 0.5), (2.32, 0.15, 0.35), (4.25, 0.1, 0.25), (6.63, 0.07, 0.15)]) * 0.8, -0.15),
    (0.004, modes(0.5, 2637, [(1, 0.12, 0.3), (2.71, 0.08, 0.2)]) * 0.5, 0.25),
    (0, thump(0.1, 300, 150, 0.02) * 0.3),
), size=0.9, wet=0.2, bright=11000)

S["hit_metal"] = reverb(mix(0.6,
    (0, click(0.02, 2500, 12000, 0.003) * 0.7),
    (0, modes(0.6, 620, [(1, 0.12, 0.45), (2.76, 0.1, 0.4), (5.4, 0.08, 0.3), (8.93, 0.05, 0.2), (13.3, 0.035, 0.1)]) * 0.8),
    (0, thump(0.12, 220, 110, 0.03) * 0.5),
), size=0.6, wet=0.15)

S["hit_lava"] = reverb(mix(0.6,
    (0, thump(0.25, 120, 45, 0.07)),
    (0, lp(band(0.3, 80, 1500), 900) * env(0.3, 0.05) * 0.7),
    (0.01, hp(band(0.5, 3000, 12000), 4000) * env(0.5, 0.12, 0.02) * 0.3),  # siseo
    (0.02, debris(0.5, 300, 2000, 6, (0.01, 0.04)) * 0.4),  # burbujeo
), size=0.6, wet=0.15)

S["hit_cosmic"] = reverb(mix(0.7,
    (0, click(0.02, 3000, 12000, 0.003) * 0.5),
    (0, freq_sine(glide(0.5, 700, 1900, 0.6)) * env(0.5, 0.09) * 0.4, -0.3),
    (0, freq_sine(glide(0.5, 1050, 2850, 0.6)) * env(0.5, 0.07) * 0.3, 0.3),
    (0.03, modes(0.5, 3520, [(1, 0.15, 0.25), (1.5, 0.12, 0.15)]) * (1 + 0.6 * sine(0.5, 22)) * 0.5),
    (0, thump(0.15, 160, 60, 0.04) * 0.6),
), size=1.2, wet=0.25, bright=10000)

# ------------------------------------------------------------------ roca rota
S["break_stone"] = reverb(mix(1.1,
    (0, thump(0.5, 110, 38, 0.11) * 1.0),
    (0, click(0.05, 800, 8000, 0.008) * 0.8),
    (0, lp(band(0.6, 100, 4000), 2500) * env(0.6, 0.09) * 0.7),
    (0.02, debris(1.0, 800, 7000, 26, (0.008, 0.05)) * 0.6),
    (0.05, debris(1.0, 150, 1200, 9, (0.03, 0.09)) * 0.5),
), size=0.8, wet=0.18)

S["break_crystal"] = reverb(mix(1.5,
    (0, click(0.04, 3000, 15000, 0.006)),
    (0, thump(0.3, 220, 90, 0.05) * 0.5),
    (0.01, debris(1.2, 3000, 14000, 34, (0.004, 0.02)) * 0.6),
    *[(rng.uniform(0, 0.35), modes(0.9, f, [(1, 0.25, 0.35), (2.32, 0.15, 0.2)]) * rng.uniform(0.3, 0.6), rng.uniform(-0.8, 0.8))
      for f in (1568, 2093, 2349, 2637, 3136, 3951, 4699)],
), size=1.6, wet=0.28, bright=12000)

S["break_metal"] = reverb(mix(1.5,
    (0, click(0.04, 1500, 12000, 0.006)),
    (0, thump(0.4, 140, 50, 0.09) * 0.8),
    (0, modes(1.4, 280, [(1, 0.5, 0.4), (2.76, 0.4, 0.35), (5.4, 0.3, 0.3), (8.93, 0.2, 0.2), (13.3, 0.12, 0.12)]) * 0.8),
    (0.03, debris(1.0, 1500, 9000, 14, (0.01, 0.04)) * 0.5),
    *[(0.08 + rng.uniform(0, 0.5), modes(0.4, rng.uniform(1500, 3500), [(1, 0.08, 0.3), (2.76, 0.05, 0.2)]) * 0.5, rng.uniform(-0.8, 0.8)) for _ in range(6)],
), size=1.0, wet=0.2)

S["break_lava"] = reverb(mix(1.6,
    (0, thump(0.7, 90, 30, 0.16) * 1.1),
    (0, lp(band(0.7, 60, 2000), 1200) * env(0.7, 0.12) * 0.8),
    (0.04, hp(band(1.5, 2500, 13000), 3000) * adsr(1.5, 0.05, 0.4, 0.4, 0.6) * 0.35),
    (0.05, debris(1.3, 200, 1500, 18, (0.02, 0.07)) * 0.55),
), size=1.0, wet=0.2)

S["break_cosmic"] = reverb(mix(1.8,
    (0, thump(0.5, 200, 40, 0.12) * 0.8),
    (0, freq_sine(glide(1.2, 300, 2600, 0.7)) * env(1.2, 0.35, 0.01) * 0.35, -0.4),
    (0, freq_sine(glide(1.2, 2400, 180, 0.7)) * env(1.2, 0.3, 0.01) * 0.3, 0.4),
    (0, click(0.05, 2000, 12000, 0.01) * 0.6),
    *[(0.08 + i * 0.06, modes(0.6, f, [(1, 0.18, 0.3), (2, 0.1, 0.1)]) * 0.5, (-1) ** i * 0.6) for i, f in enumerate((1760, 2217, 2637, 3520, 4435))],
), size=2.0, wet=0.35, bright=12000)

# ------------------------------------------------------------------ interfaz y economía
def coin(f, d=0.6):
    y = modes(d, f, [(1, 0.16, 0.5), (2.76, 0.08, 0.25), (5.4, 0.05, 0.12)])
    tick = click(0.01, 5000, 14000, 0.002) * 0.3
    y[: len(tick)] += tick
    return y

S["sell"] = reverb(mix(1.0,
    *[(i * 0.055, coin(f) * (0.8 + i * 0.05), (-0.4, 0.2, -0.1, 0.4)[i]) for i, f in enumerate((1319, 1568, 2093, 2637))],
    (0.02, debris(0.5, 4000, 12000, 10, (0.005, 0.015)) * 0.25),
), size=0.8, wet=0.22, bright=11000)

S["buy"] = reverb(mix(0.6,
    (0, coin(784, 0.5) * 0.8, -0.2), (0.075, coin(1175, 0.5) * 0.8, 0.2),
    (0, thump(0.08, 300, 180, 0.02) * 0.3),
), size=0.6, wet=0.2)

S["click"] = mix(0.08,
    (0, modes(0.08, 1400, [(1, 0.012, 0.5), (2.4, 0.008, 0.2)])),
    (0, click(0.015, 2000, 9000, 0.002) * 0.4),
    (0, thump(0.04, 400, 200, 0.008) * 0.3),
)

S["bag_full"] = reverb(mix(0.7,
    (0, lp(saw(np.full(n_of(0.22), 330)) * adsr(0.22, 0.005, 0.08, 0.5, 0.05), 1800) * 0.5, -0.1),
    (0.17, lp(saw(np.full(n_of(0.32), 247)) * adsr(0.32, 0.005, 0.1, 0.5, 0.12), 1500) * 0.5, 0.1),
    (0, thump(0.15, 120, 70, 0.04) * 0.5),
), size=0.5, wet=0.15)

# Mejora/renacer (por si se usa: «rebirth»)
d = 2.0
rise = freq_sine(glide(1.3, 110, 1760, 1.2)) * np.linspace(0.05, 1, n_of(1.3)) ** 1.5 * 0.35
S["rebirth"] = reverb(mix(d,
    (0, rise),
    (0, hp(band(1.3, 500, 8000), 600) * np.linspace(0, 1, n_of(1.3)) ** 2 * 0.25),
    (1.28, thump(0.4, 180, 50, 0.1) * 0.8),
    *[(1.3 + i * 0.03, coin(f, 0.7) * 0.4, (-0.6, -0.3, 0, 0.3, 0.6)[i]) for i, f in enumerate((523, 659, 784, 1047, 1568))],
), size=1.6, wet=0.3)

# ------------------------------------------------------------------ motor del taladro (bucle perfecto de 0,5 s)
x = t(0.5); n = len(x)
def motor(f0, gear, shift):
    m = sum(np.sin(2 * np.pi * f0 * k * x + shift * k) / k ** 1.1 for k in range(1, 16))
    m *= 1 + 0.25 * np.sin(2 * np.pi * 30 * x + shift)
    g = np.sin(2 * np.pi * gear * x + 1.8 * np.sin(2 * np.pi * 6 * x + shift)) * 0.18
    return m / np.abs(m).max() * 0.55 + g
spec = np.fft.rfft(rng.standard_normal(n)); f = np.fft.rfftfreq(n, 1 / SR); spec[(f < 1500) | (f > 7000)] = 0
hiss = np.fft.irfft(spec, n); hiss = hiss / np.abs(hiss).max() * (0.6 + 0.4 * np.sin(2 * np.pi * 90 * x) ** 2)
S["drill_loop"] = np.stack([motor(90, 1080, 0) + hiss * 0.12, motor(92, 1086, 0.7) + np.roll(hiss, n // 3) * 0.12])

# ------------------------------------------------------------------ combate a pie (Config/Combat.lua > Sounds)
S["combat_hit"] = reverb(mix(0.6,
    (0, click(0.03, 1500, 10000, 0.004) * 0.8),
    (0, thump(0.25, 160, 55, 0.06)),
    (0, hp(band(0.15, 2000, 9000), 2500) * env(0.15, 0.03) * 0.4),  # roce del taladro
    (0.005, modes(0.4, 520, [(1, 0.07, 0.35), (2.76, 0.05, 0.25), (5.4, 0.03, 0.15)]) * 0.6),
), size=0.6, wet=0.15)

S["combat_clash"] = reverb(mix(1.6,
    (0, click(0.04, 2000, 14000, 0.006)),
    (0, modes(1.4, 740, [(1, 0.45, 0.4), (2.76, 0.35, 0.35), (5.4, 0.25, 0.25), (8.93, 0.15, 0.15)]) * 0.7, -0.3),
    (0.012, modes(1.4, 805, [(1, 0.4, 0.35), (2.76, 0.3, 0.3), (5.4, 0.2, 0.2)]) * 0.6, 0.3),
    (0, thump(0.3, 200, 70, 0.07) * 0.7),
    (0.01, debris(0.6, 4000, 14000, 16, (0.003, 0.012)) * 0.4),  # chispas
), size=1.2, wet=0.25)

d = 2.6
S["combat_finisher"] = reverb(mix(d,
    (0, hp(band(0.6, 300, 6000), 400) * np.linspace(0, 1, n_of(0.6)) ** 2 * 0.5),  # carga
    (0, freq_sine(glide(0.6, 200, 900, 1.5)) * np.linspace(0, 1, n_of(0.6)) ** 2 * 0.25),
    (0.6, thump(1.0, 90, 28, 0.22) * 1.2),
    (0.6, click(0.06, 800, 12000, 0.012)),
    (0.6, lp(band(1.0, 60, 3000), 1500) * env(1.0, 0.2) * 0.8),
    (0.62, modes(1.8, 330, [(1, 0.8, 0.35), (2.76, 0.6, 0.3), (5.4, 0.4, 0.2), (8.93, 0.25, 0.12)]) * 0.6),
    (0.65, debris(1.8, 500, 9000, 30, (0.01, 0.06)) * 0.5),
), size=2.0, wet=0.3)

S["combat_shatter"] = reverb(mix(1.6,
    (0, click(0.05, 1500, 15000, 0.008)),
    (0, thump(0.4, 160, 45, 0.09) * 0.8),
    (0.005, debris(1.4, 2500, 14000, 45, (0.004, 0.025)) * 0.7),
    (0.02, debris(1.0, 300, 2500, 12, (0.02, 0.07)) * 0.5),
    *[(rng.uniform(0, 0.25), modes(0.7, rng.uniform(1800, 4200), [(1, 0.15, 0.3), (2.32, 0.1, 0.15)]) * 0.5, rng.uniform(-0.8, 0.8)) for _ in range(5)],
), size=1.4, wet=0.25, bright=11000)

d = 2.4
rumble = lp(pink(d), 140) * adsr(d, 0.05, 0.6, 0.6, 1.0)
S["combat_quake"] = reverb(mix(d,
    (0, rumble / (np.abs(rumble).max() + 1e-9) * 0.9),
    (0, thump(1.0, 70, 25, 0.3) * 0.9),
    (0.05, debris(2.2, 150, 2000, 30, (0.02, 0.08)) * 0.45),
), size=1.2, wet=0.15, bright=4000)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, y in S.items():
        secs = write_ogg(os.path.join(OUT, name + ".ogg"), y, loop=(name == "drill_loop"))
        print(f"{name:16s} {secs:.2f}s")
