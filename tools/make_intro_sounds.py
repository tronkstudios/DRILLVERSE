"""Sintetiza los sonidos de la intro de Drillverse (logos de LDF y Tronkstudios). Todo original, sin samples.
Salida: assets/sounds/intro_*.ogg (estéreo). Uso: python3 tools/make_intro_sounds.py   (necesita numpy y ffmpeg)

Los bucles (intro_drill, intro_grind) duran 0,5 s y todas sus frecuencias son múltiplo de 2 Hz para que cierren sin
clic. Los demás llevan reverberación y van algo abiertos en estéreo.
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
def tone(d, f, decay, attack=0.002, phase=0.0):
    return np.sin(2 * np.pi * f * t(d) + phase) * env(d, decay, attack)
def chirp(d, f0, f1, curve=1.0):
    x = t(d); k = (x / d) ** curve
    f = f0 * (f1 / f0) ** k
    return np.sin(2 * np.pi * np.cumsum(f) / SR)
def sweep_band(d, f0, f1, q, curve=1.0):
    """Ruido con un filtro resonante que va de f0 a f1 (por bloques con solape)."""
    n = int(SR * d); hop = 256; win = 1024
    y = np.zeros(n + win); w = np.hanning(win)
    f = np.fft.rfftfreq(win, 1 / SR)
    for s in range(0, n, hop):
        fc = f0 * (f1 / f0) ** ((s / n) ** curve)
        spec = np.fft.rfft(rng.standard_normal(win) * w)
        spec *= 1 / (1 + ((f - fc) / (fc / q)) ** 2)
        y[s : s + win] += np.fft.irfft(spec, win) * w
    y = y[:n]
    return y / (np.abs(y).max() + 1e-9)
def mix(d, *parts):
    y = np.zeros(int(SR * d))
    for start, sig in parts:
        i = int(SR * start)
        seg = sig[: len(y) - i]
        y[i : i + len(seg)] += seg
    return y
def fade(y, a=0.005, b=0.05):
    y = y.copy(); na, nb = int(SR * a), int(SR * b)
    if na: y[..., :na] *= np.linspace(0, 1, na)
    if nb: y[..., -nb:] *= np.linspace(1, 0, nb)
    return y
def conv(a, b):
    n = len(a) + len(b) - 1; m = 1 << (n - 1).bit_length()
    return np.fft.irfft(np.fft.rfft(a, m) * np.fft.rfft(b, m), m)[:n]
def reverb(y, size=1.6, wet=0.3, bright=6000, pre=0.012):
    """Mono -> estéreo con una sala sintética (dos colas de ruido distintas, una por oído)."""
    out = []
    for _ in range(2):
        ir = band(size, 80, bright) * np.exp(-t(size) / (size / 5))
        ir = np.concatenate([np.zeros(int(SR * pre)), ir])
        ir /= np.sqrt((ir ** 2).sum())
        out.append(conv(y, ir))
    n = len(out[0])
    dry = np.zeros(n); dry[: len(y)] = y
    return np.stack([dry * (1 - wet) + out[0] * wet * 3, dry * (1 - wet) + out[1] * wet * 3])
def stereo(left, right): return np.stack([left, right])
def widen(y, ms=0.011):
    """Mono -> estéreo con un pequeño retardo en un lado."""
    d = int(SR * ms); r = np.concatenate([np.zeros(d), y])[: len(y)]
    return np.stack([y, y * 0.6 + r * 0.4])

S = {}

# LDF: golpe cinematográfico grave (sub que cae), un acorde abierto que florece y un brillo de aire. Larga cola.
d = 3.2
sub = chirp(d, 62, 34, 0.5) * env(d, 0.9, 0.004)
thump = band(0.25, 40, 400) * env(0.25, 0.05) * 0.8
bloom = sum(tone(d, f, 1.3, attack=0.5) * a for f, a in [(110, 0.3), (164.8, 0.22), (220, 0.16), (329.6, 0.1), (440, 0.06)])
bloom *= 1 + 0.08 * np.sin(2 * np.pi * 4.5 * t(d))
air = band(d, 3000, 11000) * np.minimum(t(d) / 0.7, 1) * np.exp(-t(d) / 0.8) * 0.12
S["intro_ldf"] = reverb(mix(d, (0, sub * 0.9), (0, thump), (0.02, bloom), (0, air)), size=2.6, wet=0.35, bright=5000)

# Barrido de entrada del taladro: un «fssshh» que cruza de izquierda a derecha.
d = 0.7
wh = sweep_band(d, 400, 3500, 3, 0.8) * np.sin(np.pi * np.clip(t(d) / d, 0, 1)) ** 1.5
pan = np.linspace(0, 1, len(wh))
S["intro_whoosh"] = stereo(wh * np.cos(pan * np.pi / 2), wh * np.sin(pan * np.pi / 2)) * 0.8

# Mordida: la broca choca con el metal (clonc metálico con chispazo).
d = 1.0
clank = sum(tone(d, f, dec) * a for f, dec, a in [(340, 0.25, 0.5), (938, 0.18, 0.4), (1837, 0.12, 0.3), (3036, 0.08, 0.2)])
snap = band(0.06, 800, 12000) * env(0.06, 0.012) * 0.9
knock = band(0.15, 60, 300) * env(0.15, 0.04) * 0.8
S["intro_bite"] = reverb(mix(d, (0, clank), (0, snap), (0, knock)), size=0.9, wet=0.25)

# Taladro (bucle 0,5 s): motor con armónicos, chirrido de engranajes que ondula y un siseo de escobillas.
x = t(0.5); n = len(x)
def motor(f0, gear):
    m = sum(np.sin(2 * np.pi * f0 * k * x) / k ** 0.9 for k in range(1, 14))
    m *= 1 + 0.3 * np.sin(2 * np.pi * 40 * x)
    g = np.sin(2 * np.pi * gear * x + 2.5 * np.sin(2 * np.pi * 8 * x)) * 0.35
    g += np.sin(2 * np.pi * gear * 2 * x + 1.5 * np.sin(2 * np.pi * 8 * x)) * 0.12
    return m / np.abs(m).max() * 0.6 + g
spec = np.fft.rfft(rng.standard_normal(n)); f = np.fft.rfftfreq(n, 1 / SR); spec[(f < 3000) | (f > 10000)] = 0
hiss = np.fft.irfft(spec, n); hiss = hiss / np.abs(hiss).max() * (0.6 + 0.4 * np.sin(2 * np.pi * 120 * x) ** 2)
S["intro_drill"] = stereo(motor(160, 1440) + hiss * 0.16, motor(162, 1446) + np.roll(hiss, n // 3) * 0.16)

# Corte del metal (bucle 0,5 s): chillido agudo que vibra, raspado áspero y chisporroteo.
def screech(shift):
    y = sum(np.sin(2 * np.pi * fr * x + depth * np.sin(2 * np.pi * rate * x + shift)) * a
            for fr, a, rate, depth in [(2350, 0.32, 14, 6), (3180, 0.2, 18, 8), (4740, 0.14, 22, 10), (1176, 0.12, 6, 3)])
    return y * (0.7 + 0.3 * np.sin(2 * np.pi * 6 * x + shift))
def periodic_noise(lo, hi):
    s = np.fft.rfft(rng.standard_normal(n)); s[(f < lo) | (f > hi)] = 0
    y = np.fft.irfft(s, n); return y / np.abs(y).max()
def crackle(count):
    c = np.zeros(n)
    for _ in range(count):
        s = rng.integers(0, n); L = rng.integers(200, 900)
        burst = periodic_noise(4000, 15000)[:L] * np.exp(-np.arange(L) / (L / 5)) * rng.uniform(0.3, 1)
        idx = (s + np.arange(L)) % n; c[idx] += burst
    return c
rasp = lambda: periodic_noise(900, 7000) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 34 * x)))
S["intro_grind"] = stereo(screech(0) + rasp() * 0.35 + crackle(30) * 0.5, screech(1.3) + rasp() * 0.35 + crackle(30) * 0.5)

# Afilado: la hoja roza (ruido resonante que sube, con un peine metálico) y acaba en un «shiiing» que vibra.
d = 2.4
scr = sweep_band(0.6, 1200, 8000, 8, 0.6) * np.minimum(t(0.6) / 0.15, 1) ** 2
comb = scr + np.concatenate([np.zeros(37), scr[:-37]]) * 0.8  # resonancia metálica (~1,2 kHz)
def bar(base, detune):
    # Barra metálica: parciales inarmónicos, cada uno con una copia desafinada que bate.
    y = 0
    for ratio, dec, a in [(1, 1.4, 0.35), (2.76, 1.0, 0.28), (5.40, 0.7, 0.2), (8.93, 0.45, 0.12), (13.3, 0.3, 0.07)]:
        fr = base * ratio
        y = y + (tone(1.9, fr, dec) + tone(1.9, fr + detune, dec)) * a * 0.5
    return y
flash = band(0.1, 5000, 15000) * env(0.1, 0.025) * 0.5
# Cada oído con un batido distinto: el «shiiing» parece girar.
left = reverb(mix(d, (0, comb * 0.5), (0.5, bar(1318.5, 2.5)), (0.5, flash)), size=2.0, wet=0.3, bright=9000)[0]
right = reverb(mix(d, (0, comb * 0.5), (0.5, bar(1318.5, 3.4)), (0.5, flash)), size=2.0, wet=0.3, bright=9000)[1]
S["intro_sharpen"] = stereo(left, right)

# Destello: lluvia de chispitas que sube de tono y un acorde de cristal que tiembla.
d = 1.8
pings = []
for i in range(22):
    s = 0.02 + i * 0.035 + rng.uniform(0, 0.02)
    fr = 1800 * 2 ** (i / 12 * 1.2) * rng.uniform(0.98, 1.02)
    pings.append((s, (tone(0.5, fr, 0.09) + tone(0.5, fr * 2.4, 0.04) * 0.3) * rng.uniform(0.25, 0.5)))
glass = sum(tone(d, fr, 0.5, attack=0.08) * a for fr, a in [(2093, 0.22), (2637, 0.18), (3136, 0.16), (4186, 0.12)])
glass *= 1 + 0.4 * np.sin(2 * np.pi * 9 * t(d))
sheen = band(d, 7000, 15000) * np.minimum(t(d) / 0.3, 1) * np.exp(-t(d) / 0.4) * 0.15
S["intro_shine"] = reverb(mix(d, (0, sheen), (0.3, glass), *pings), size=2.2, wet=0.4, bright=12000)

def write_ogg(name, y):
    if y.ndim == 1: y = np.stack([y, y])
    loop = name in ("intro_drill", "intro_grind")
    if not loop:
        loud = np.where(np.abs(y).max(axis=0) > np.abs(y).max() * 0.002)[0]
        y = fade(y[:, : loud[-1] + 1], 0.002, 0.25)  # sin la cola en silencio de la reverberación
    y = y / (np.abs(y).max() + 1e-9) * 0.89
    tmp = os.path.join(OUT, name + ".wav")
    with wave.open(tmp, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((y.T * 32767).astype(np.int16).tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "6", os.path.join(OUT, name + ".ogg")], check=True)
    os.remove(tmp)

os.makedirs(OUT, exist_ok=True)
for name, y in S.items():
    write_ogg(name, y)
    print(name, f"{y.shape[-1] / SR:.2f}s")
