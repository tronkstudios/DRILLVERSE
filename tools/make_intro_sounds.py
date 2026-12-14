"""Sintetiza los sonidos de la intro de Drillverse (logos de LDF y Tronkstudios). Todo original, sin samples.
Salida: assets/sounds/intro_*.ogg. Uso: python3 tools/make_intro_sounds.py   (necesita numpy y ffmpeg)
"""
import os, subprocess, wave
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sounds")
SR = 44100
rng = np.random.default_rng(1987)

def t(d): return np.arange(int(SR * d)) / SR
def env(d, decay, attack=0.002):
    x = t(d)
    return np.minimum(x / attack, 1) * np.exp(-x / decay)
def band(d, lo, hi, n=None):
    n = n or int(SR * d)
    spec = np.fft.rfft(rng.standard_normal(n))
    f = np.fft.rfftfreq(n, 1 / SR)
    spec[(f < lo) | (f > hi)] = 0
    y = np.fft.irfft(spec, n)
    return y / (np.abs(y).max() + 1e-9)
def tone(d, f, decay, phase=0.0):
    return np.sin(2 * np.pi * f * t(d) + phase) * env(d, decay)
def mix(d, *parts):
    y = np.zeros(int(SR * d))
    for start, sig in parts:
        i = int(SR * start)
        seg = sig[: len(y) - i]
        y[i : i + len(seg)] += seg
    return y
def sweep_band(d, f0, f1, width, curve=1.0):
    """Ruido filtrado cuyo centro sube de f0 a f1 (filtro por bloques cortos con solape)."""
    n = int(SR * d); hop = 512; win = 2048
    y = np.zeros(n + win); w = np.hanning(win)
    for s in range(0, n, hop):
        k = (s / n) ** curve
        fc = f0 * (f1 / f0) ** k
        seg = rng.standard_normal(win) * w
        spec = np.fft.rfft(seg); f = np.fft.rfftfreq(win, 1 / SR)
        spec *= np.exp(-((f - fc) / (fc * width)) ** 2)
        y[s : s + win] += np.fft.irfft(spec, win) * w
    y = y[:n]
    return y / (np.abs(y).max() + 1e-9)
def fade(y, a=0.01, b=0.05):
    na, nb = int(SR * a), int(SR * b)
    y = y.copy()
    if na: y[:na] *= np.linspace(0, 1, na)
    if nb: y[-nb:] *= np.linspace(1, 0, nb)
    return y

S = {}

# Aparición del logo de LDF: un golpe grave y suave con un aire que se abre.
d = 3.0
x = t(d)
pad = sum(np.sin(2 * np.pi * f * x) * a for f, a in [(55, 0.6), (82.4, 0.35), (110, 0.25), (164.8, 0.12)])
pad *= np.minimum(x / 0.6, 1) * np.exp(-np.maximum(x - 0.6, 0) / 1.1)
air = band(d, 2000, 7000) * np.minimum(x / 1.0, 1) * np.exp(-x / 0.9) * 0.12
S["intro_ldf"] = fade(mix(d, (0, pad), (0, tone(d, 41, 0.35) * 0.8), (0, air)), 0.004, 0.4)

# Taladro de la intro: zumbido agudo de motor que gira rápido. Bucle perfecto de 0,5 s (frecuencias múltiplo de 2 Hz).
x = t(0.5); n = len(x)
whine = sum(np.sin(2 * np.pi * 220 * k * x) / k ** 0.8 for k in range(1, 9))
whine *= 1 + 0.25 * np.sin(2 * np.pi * 60 * x)
spec = np.fft.rfft(rng.standard_normal(n)); f = np.fft.rfftfreq(n, 1 / SR); spec[(f < 2500) | (f > 9000)] = 0
hiss = np.fft.irfft(spec, n)
S["intro_drill"] = whine / np.abs(whine).max() * 0.55 + hiss / np.abs(hiss).max() * 0.18

# Corte del metal mientras el logo se forma: chirrido áspero con chispazos. Bucle de 0,5 s.
grit = band(0.5, 1800, 11000, n) * (0.6 + 0.4 * np.abs(np.sin(2 * np.pi * 34 * x)))
ring = sum(np.sin(2 * np.pi * fr * x) * a for fr, a in [(1846, 0.2), (2770, 0.14), (4154, 0.1)])
crack = np.zeros(n)
for _ in range(26):
    s = rng.integers(0, n - 800)
    crack[s : s + 800] += band(800 / SR, 4000, 14000, 800) * np.exp(-np.arange(800) / 120) * rng.uniform(0.3, 0.9)
S["intro_grind"] = (grit * 0.5 + ring + crack * 0.45) / 1.4

# Afilado: la cuchilla que roza el metal (ruido que sube) y acaba en un «shiing» limpio que resuena.
d = 1.5
scrape = sweep_band(0.55, 1500, 9000, 0.25, 0.7) * np.minimum(t(0.55) / 0.12, 1) * 0.55
ringing = sum(tone(1.2, fr, dec) * a for fr, dec, a in [(2637, 0.55, 0.32), (3951, 0.4, 0.22), (5274, 0.3, 0.16), (7040, 0.22, 0.1), (1318.5, 0.7, 0.18)])
ringing *= 1 + 0.12 * np.sin(2 * np.pi * 6 * t(1.2))
flash = band(0.08, 6000, 15000) * env(0.08, 0.02) * 0.4
S["intro_sharpen"] = fade(mix(d, (0, scrape), (0.42, ringing), (0.42, flash)), 0.02, 0.2)

# Destello: campanitas que suben, con brillo.
d = 1.4
notes = [1568, 2093, 2637, 3136, 4186, 5274]
bells = [(0.05 + i * 0.06, (tone(1.0, fr, 0.28) * 0.5 + tone(1.0, fr * 2.01, 0.12) * 0.2) * (0.6 + i * 0.06)) for i, fr in enumerate(notes)]
sheen = (0, band(d, 6000, 14000) * np.minimum(t(d) / 0.3, 1) * np.exp(-t(d) / 0.45) * 0.15)
S["intro_shine"] = fade(mix(d, sheen, *bells) * 0.7, 0.005, 0.3)

def write_ogg(name, y):
    y = y / (np.abs(y).max() + 1e-9) * 0.89
    tmp = os.path.join(OUT, name + ".wav")
    with wave.open(tmp, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((y * 32767).astype(np.int16).tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "5", os.path.join(OUT, name + ".ogg")], check=True)
    os.remove(tmp)

os.makedirs(OUT, exist_ok=True)
for name, y in S.items():
    write_ogg(name, y)
    print(name, f"{len(y) / SR:.2f}s")
