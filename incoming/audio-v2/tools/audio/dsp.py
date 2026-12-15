"""Bloques de síntesis compartidos por los generadores de audio de Drillverse (efectos, voces y música).
Todo se genera aquí: no hay samples de terceros. Necesita numpy, scipy (pip install numpy scipy) y ffmpeg.
"""
import os, subprocess, wave
import numpy as np
from scipy.signal import lfilter

SR = 44100
rng = np.random.default_rng(2026)


def seed(n):
    global rng
    rng = np.random.default_rng(n)


def t(d):
    return np.arange(int(SR * d)) / SR


def n_of(d):
    return int(SR * d)


# ------------------------------------------------------------------ envolventes

def env(d, decay, attack=0.002):
    x = t(d)
    return np.minimum(x / max(attack, 1e-5), 1) * np.exp(-x / decay)


def adsr(d, a=0.01, dc=0.1, s=0.7, r=0.2):
    n = n_of(d); x = t(d)
    e = np.where(x < a, x / max(a, 1e-5), s + (1 - s) * np.exp(-(x - a) / max(dc, 1e-5)))
    rel = n_of(r)
    if rel and rel < n:
        e[-rel:] *= np.linspace(1, 0, rel) ** 2
    return e


def fade(y, a=0.003, b=0.03):
    y = y.copy(); na, nb = n_of(a), n_of(b)
    if na: y[..., :na] *= np.linspace(0, 1, na)
    if nb: y[..., -nb:] *= np.linspace(1, 0, nb)
    return y


# ------------------------------------------------------------------ fuentes

def noise(d):
    return rng.standard_normal(n_of(d))


def band(d, lo, hi):
    n = n_of(d)
    spec = np.fft.rfft(rng.standard_normal(n)); f = np.fft.rfftfreq(n, 1 / SR)
    spec[(f < lo) | (f > hi)] = 0
    y = np.fft.irfft(spec, n)
    return y / (np.abs(y).max() + 1e-9)


def pink(d):
    n = n_of(d)
    spec = np.fft.rfft(rng.standard_normal(n)); f = np.fft.rfftfreq(n, 1 / SR)
    spec[1:] /= np.sqrt(f[1:]); spec[0] = 0
    y = np.fft.irfft(spec, n)
    return y / (np.abs(y).max() + 1e-9)


def sine(d, f, phase=0.0):
    return np.sin(2 * np.pi * f * t(d) + phase)


def freq_sine(freq):
    """Seno con frecuencia variable (array)."""
    return np.sin(2 * np.pi * np.cumsum(freq) / SR)


def glide(d, f0, f1, curve=1.0):
    x = t(d); k = (x / d) ** curve
    return f0 * (f1 / f0) ** k


def saw(freq):
    """Diente de sierra con poca distorsión (polyBLEP) a partir de una frecuencia (array)."""
    freq = np.asarray(freq, dtype=float)
    dt = freq / SR
    phase = np.cumsum(dt) % 1.0
    y = 2 * phase - 1
    # polyBLEP
    m = phase < dt
    tt = phase[m] / dt[m]; y[m] -= tt + tt - tt * tt - 1
    m = phase > 1 - dt
    tt = (phase[m] - 1) / dt[m]; y[m] -= tt * tt + tt + tt + 1
    return y


def square(freq, width=0.5):
    freq = np.asarray(freq, dtype=float)
    a = saw(freq)
    shift = np.cumsum(freq / SR) + width
    b = 2 * (shift % 1.0) - 1
    return (a - b) * 0.5


# ------------------------------------------------------------------ filtros

def _coefs(kind, f0, q, A):
    w0 = 2 * np.pi * min(f0, SR * 0.45) / SR
    cw, sw = np.cos(w0), np.sin(w0); al = sw / (2 * q)
    if kind == "lp":
        b = [(1 - cw) / 2, 1 - cw, (1 - cw) / 2]; a = [1 + al, -2 * cw, 1 - al]
    elif kind == "hp":
        b = [(1 + cw) / 2, -(1 + cw), (1 + cw) / 2]; a = [1 + al, -2 * cw, 1 - al]
    elif kind == "bp":
        b = [al, 0, -al]; a = [1 + al, -2 * cw, 1 - al]
    elif kind == "peak":
        b = [1 + al * A, -2 * cw, 1 - al * A]; a = [1 + al / A, -2 * cw, 1 - al / A]
    else:
        raise ValueError(kind)
    return np.array(b) / a[0], np.array(a) / a[0]


def biquad(y, kind, f0, q=0.707, gain_db=0.0):
    """Filtro biquad (RBJ). f0 puede ser un número o un array (filtro que se mueve)."""
    y = np.asarray(y, dtype=float)
    A = 10 ** (gain_db / 40)
    if np.isscalar(f0):
        b, a = _coefs(kind, f0, q, A)
        return lfilter(b, a, y)
    f0 = np.asarray(f0, dtype=float)
    out = np.zeros(len(y)); zi = np.zeros(2); step = 64
    for s in range(0, len(y), step):
        b, a = _coefs(kind, f0[min(s, len(f0) - 1)], q, A)
        out[s : s + step], zi = lfilter(b, a, y[s : s + step], zi=zi)
    return out


def lp(y, f, q=0.707):
    return biquad(y, "lp", f, q)


def hp(y, f, q=0.707):
    return biquad(y, "hp", f, q)


def bp(y, f, q=2.0):
    return biquad(y, "bp", f, q)


def onepole_lp(y, f):
    a = np.exp(-2 * np.pi * f / SR)
    return lfilter([1 - a], [1, -a], y)


def fft_filter(y, lo=0, hi=SR / 2, tilt=0.0):
    """Filtro rápido en frecuencia (para piezas largas). tilt en dB/octava respecto a 1 kHz."""
    n = len(y); m = 1 << (n - 1).bit_length()
    spec = np.fft.rfft(y, m); f = np.fft.rfftfreq(m, 1 / SR)
    g = ((f >= lo) & (f <= hi)).astype(float)
    if tilt:
        g *= (np.maximum(f, 20) / 1000) ** (tilt / 6.02)
    return np.fft.irfft(spec * g, m)[:n]


def drive(y, amount=2.0):
    return np.tanh(y * amount) / np.tanh(amount)


# ------------------------------------------------------------------ espacio

def conv(a, b):
    n = len(a) + len(b) - 1; m = 1 << (n - 1).bit_length()
    return np.fft.irfft(np.fft.rfft(a, m) * np.fft.rfft(b, m), m)[:n]


def room_ir(size, bright=7000, pre=0.01):
    ir = band(size, 100, bright) * np.exp(-t(size) / (size / 6))
    early = np.zeros(n_of(0.05))
    for _ in range(8):
        early[rng.integers(0, len(early))] += rng.uniform(0.2, 0.6) * rng.choice([-1, 1])
    ir[: len(early)] += early
    ir = np.concatenate([np.zeros(n_of(pre)), ir])
    return ir / np.sqrt((ir ** 2).sum())


def reverb(y, size=1.2, wet=0.25, bright=7000, pre=0.01, keep_tail=True):
    """Mono o estéreo -> estéreo con una sala sintética (una cola distinta por oído)."""
    if y.ndim == 1:
        y = np.stack([y, y])
    outs = []
    for ch in range(2):
        w = conv(y[ch], room_ir(size, bright, pre))
        if not keep_tail:
            w = w[: y.shape[1]]
        outs.append(w)
    n = len(outs[0])
    dry = np.zeros((2, n)); dry[:, : y.shape[1]] = y
    return dry * (1 - wet) + np.stack(outs) * wet * 2.2


def pan(y, p):
    """p de -1 (izquierda) a 1 (derecha). Mono -> estéreo."""
    a = (p + 1) * np.pi / 4
    return np.stack([y * np.cos(a), y * np.sin(a)])


def widen(y, ms=0.012, amount=0.35):
    if y.ndim == 2:
        y = y.mean(0)
    d = n_of(ms / 1000 * 1000) if ms < 1 else int(ms)
    r = np.concatenate([np.zeros(d), y])[: len(y)]
    return np.stack([y, y * (1 - amount) + r * amount])


def to_stereo(y):
    return y if y.ndim == 2 else np.stack([y, y])


# ------------------------------------------------------------------ mezcla

def mix(d, *parts):
    """parts: (inicio_s, señal, [pan o None]). Devuelve estéreo de duración d."""
    out = np.zeros((2, n_of(d)))
    for part in parts:
        start, sig = part[0], part[1]
        p = part[2] if len(part) > 2 else None
        sig = pan(sig, p) if (p is not None and sig.ndim == 1) else to_stereo(sig)
        i = n_of(start)
        if i >= out.shape[1]:
            continue
        seg = sig[:, : out.shape[1] - i]
        out[:, i : i + seg.shape[1]] += seg
    return out


def normalize(y, peak=0.89):
    return y / (np.abs(y).max() + 1e-9) * peak


def trim_tail(y, thresh=0.0015):
    a = np.abs(y).max(axis=0) if y.ndim == 2 else np.abs(y)
    idx = np.where(a > a.max() * thresh)[0]
    return y[..., : idx[-1] + 1] if len(idx) else y


def write_ogg(path, y, quality=6, loop=False):
    y = to_stereo(y)
    if not loop:
        y = fade(trim_tail(y), 0.001, 0.03)
    y = normalize(y)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    tmp = path + ".wav"
    with wave.open(tmp, "wb") as w:
        w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((y.T * 32767).astype(np.int16).tobytes())
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", str(quality), path], check=True)
    os.remove(tmp)
    return y.shape[1] / SR
