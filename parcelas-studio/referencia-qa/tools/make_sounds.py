"""Sintetiza los efectos de sonido originales de Drillverse (sin samples de terceros).
Salida: assets/audio/*.ogg. Uso: python3 tools/make_sounds.py   (necesita numpy y ffmpeg)
"""
import os, subprocess, wave
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "audio")
SR = 44100
rng = np.random.default_rng(7)

def t(d): return np.arange(int(SR * d)) / SR
def env(d, decay, attack=0.002):
    x = t(d)
    return np.minimum(x / attack, 1) * np.exp(-x / decay)
def noise(d, lo, hi):
    n = int(SR * d)
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    spec[(f < lo) | (f > hi)] = 0
    y = np.fft.irfft(spec, n)
    return y / (np.abs(y).max() + 1e-9)
def tone(d, f, decay, phase=0.0):
    return np.sin(2 * np.pi * f * t(d) + phase) * env(d, decay)
def sweep(d, f0, f1, decay):
    x = t(d)
    f = f0 * (f1 / f0) ** (x / d)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * env(d, decay)
def mix(d, *parts):
    y = np.zeros(int(SR * d))
    for start, sig in parts:
        i = int(SR * start)
        seg = sig[: len(y) - i]
        y[i : i + len(seg)] += seg
    return y
def crumble(d, lo, hi, count, decay):
    parts = [(0, noise(0.2, lo, hi) * env(0.2, decay) * 1.2)]
    for _ in range(count):
        s = rng.uniform(0.02, d - 0.15)
        parts.append((s, noise(0.12, lo, hi * rng.uniform(0.6, 1)) * env(0.12, 0.03) * rng.uniform(0.3, 0.7) * (1 - s / d)))
    return mix(d, *parts)

S = {}
# --- Golpes por material ---
S["hit_stone"] = mix(0.18, (0, noise(0.18, 150, 2500) * env(0.18, 0.035)), (0, tone(0.18, 140, 0.04) * 0.7))
S["hit_crystal"] = mix(0.5, (0, noise(0.03, 3000, 12000) * env(0.03, 0.006) * 0.5),
    *[(0, tone(0.5, f, d) * a) for f, d, a in [(2093, 0.12, 0.6), (3136, 0.09, 0.4), (4186, 0.07, 0.3), (5588, 0.05, 0.2)]])
S["hit_metal"] = mix(0.45, (0, noise(0.04, 1500, 9000) * env(0.04, 0.008) * 0.6),
    *[(0, tone(0.45, f, d) * a) for f, d, a in [(523, 0.08, 0.5), (1187, 0.11, 0.5), (1873, 0.09, 0.4), (2791, 0.07, 0.3), (4120, 0.05, 0.2)]])
S["hit_lava"] = mix(0.4, (0, tone(0.4, 85, 0.07) * 0.9), (0, noise(0.2, 100, 900) * env(0.2, 0.04) * 0.6),
    (0.02, noise(0.38, 4000, 13000) * env(0.38, 0.11, 0.02) * 0.45))
S["hit_cosmic"] = mix(0.5, (0, sweep(0.5, 900, 2400, 0.1) * 0.5), (0, sweep(0.5, 1350, 3600, 0.08) * 0.3),
    (0.05, tone(0.45, 3520, 0.12) * 0.25 * (1 + 0.5 * np.sin(2 * np.pi * 18 * t(0.45)))), (0, tone(0.5, 110, 0.05) * 0.4))
# --- Roturas por material ---
S["break_stone"] = mix(0.7, (0, crumble(0.7, 100, 3000, 9, 0.06)), (0, tone(0.3, 70, 0.08) * 0.9))
S["break_crystal"] = mix(0.9, (0, crumble(0.6, 2500, 14000, 10, 0.03) * 0.6),
    *[(rng.uniform(0, 0.25), tone(0.6, f, 0.15) * 0.3) for f in (1568, 2093, 2637, 3136, 3951, 4699)])
S["break_metal"] = mix(0.9, (0, crumble(0.5, 400, 7000, 6, 0.04) * 0.7),
    *[(0, tone(0.9, f, d) * a) for f, d, a in [(311, 0.2, 0.5), (742, 0.25, 0.45), (1245, 0.2, 0.35), (2210, 0.15, 0.25), (3380, 0.1, 0.2)]])
S["break_lava"] = mix(1.0, (0, tone(0.5, 55, 0.14)), (0, crumble(0.6, 80, 1500, 6, 0.08) * 0.8),
    (0.05, noise(0.95, 3500, 13000) * env(0.95, 0.28, 0.03) * 0.5))
S["break_cosmic"] = mix(1.0, (0, sweep(1.0, 300, 3200, 0.3) * 0.45), (0, sweep(1.0, 2400, 200, 0.25) * 0.35),
    (0, noise(0.15, 500, 9000) * env(0.15, 0.03) * 0.5), *[(0.1 + i * 0.07, tone(0.4, f, 0.1) * 0.22) for i, f in enumerate((1760, 2217, 2637, 3520, 4435))])
# --- Interfaz ---
S["sell"] = mix(0.8, *[(i * 0.07, mix(0.5, (0, tone(0.5, f, 0.13) * 0.5), (0, tone(0.5, f * 2.76, 0.06) * 0.2))) for i, f in enumerate((1319, 1568, 2093, 2637))],
    (0, noise(0.05, 4000, 12000) * env(0.05, 0.01) * 0.3))
S["buy"] = mix(0.35, (0, tone(0.3, 659, 0.07) * 0.5), (0.08, tone(0.27, 988, 0.09) * 0.5))
S["rebirth"] = mix(1.6, (0, sweep(1.2, 110, 1760, 0.9) * 0.4 * np.linspace(0.1, 1, int(SR * 1.2))), (0, noise(1.2, 400, 6000) * np.linspace(0, 1, int(SR * 1.2)) ** 2 * 0.3),
    *[(1.15, tone(0.45, f, 0.16) * 0.3) for f in (523, 659, 784, 1047, 1568)])
S["click"] = mix(0.06, (0, tone(0.06, 880, 0.012) * 0.6), (0, noise(0.02, 2000, 8000) * env(0.02, 0.004) * 0.3))
S["bag_full"] = mix(0.4, (0, tone(0.18, 330, 0.08) * 0.5), (0.16, tone(0.24, 247, 0.1) * 0.5))
# --- Motor del taladro (bucle perfecto de 0,5 s: todas las frecuencias son múltiplos de 2 Hz) ---
x = t(0.5)
motor = sum(np.sin(2 * np.pi * 90 * k * x) / k for k in range(1, 12)) * (1 + 0.35 * np.sin(2 * np.pi * 30 * x))
n = int(SR * 0.5)
spec = np.fft.rfft(rng.standard_normal(n)); f = np.fft.rfftfreq(n, 1 / SR); spec[(f < 1500) | (f > 6000)] = 0
hiss = np.fft.irfft(spec, n)  # ruido periódico: también cierra el bucle
S["drill_loop"] = motor / np.abs(motor).max() * 0.6 + hiss / np.abs(hiss).max() * 0.15

os.makedirs(OUT, exist_ok=True)
for name, y in S.items():
    y = y / np.abs(y).max() * 0.85
    if name != "drill_loop":
        fade = int(SR * 0.01); y[-fade:] *= np.linspace(1, 0, fade)
    wav = os.path.join(OUT, name + ".wav")
    with wave.open(wav, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((y * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", wav, "-c:a", "libvorbis", "-q:a", "5", os.path.join(OUT, name + ".ogg")], check=True)
    os.remove(wav)
    print(name, "%.2fs" % (len(y) / SR))
