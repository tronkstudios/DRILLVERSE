"""Voces de balbuceo de los NPC (como en los juegos de diálogo con «voces» que no son palabras).
Salida: assets/sounds/babble_<voz>.ogg. Uso: python tools/make_babble.py   (necesita numpy, scipy y ffmpeg)

Cada archivo es una tira de SLOTS sílabas, una cada SLOT segundos. Babble.lua elige una al azar y la reproduce
con PlaybackRegion, así cada voz es un solo audio para subir. Las sílabas se hacen con síntesis de formantes:
una fuente glotal (con vibrato, jitter y algo de aire) pasa por tres resonancias que dan la vocal, y delante
puede ir una consonante (p, t, k, m, n, s, b, l).
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "audio"))
import numpy as np
from dsp import *  # noqa

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "sounds")
SLOTS, SLOT = 12, 0.25  # tienen que coincidir con Babble.lua

VOWELS = {  # F1, F2, F3 (Hz), voz adulta media
    "a": (800, 1250, 2550), "e": (480, 1850, 2600), "i": (320, 2250, 3000),
    "o": (520, 880, 2500), "u": (350, 780, 2350),
}
CONSONANTS = ["", "p", "t", "k", "m", "n", "s", "b", "l", ""]

VOICES = {
    # pitch (Hz), escala de formantes, aire, jitter, duración de vocal, inflexión
    "grave":   dict(pitch=105, fscale=0.88, breath=0.06, jitter=0.012, dur=0.11, bend=0.06),
    "medio":   dict(pitch=165, fscale=1.0, breath=0.07, jitter=0.01, dur=0.095, bend=0.08),
    "agudo":   dict(pitch=250, fscale=1.1, breath=0.08, jitter=0.01, dur=0.085, bend=0.1),
    "anciano": dict(pitch=135, fscale=0.95, breath=0.16, jitter=0.035, dur=0.12, bend=0.05, tremolo=6.5),
    "nina":    dict(pitch=330, fscale=1.22, breath=0.09, jitter=0.008, dur=0.08, bend=0.14),
    "robot":   dict(pitch=150, fscale=1.0, breath=0.0, jitter=0.0, dur=0.09, bend=0.0, robot=True),
}


def glottal(freq, breath, jitter, robot=False):
    n = len(freq)
    f = freq * (1 + jitter * lp(rng.standard_normal(n), 30) * 8)
    if robot:
        src = square(f, 0.3) * 0.7 + saw(f) * 0.3
    else:
        # pulso glotal suavizado: sierra filtrada (cae ~12 dB/oct como una voz)
        src = lp(saw(f), 1200, 0.6) * 1.4 + saw(f) * 0.15
    src += lp(rng.standard_normal(n), 2500) * breath * 2
    return src


def formants(src, vowel, fscale, robot=False):
    F = [v * fscale for v in VOWELS[vowel]]
    q = (6, 9, 11) if not robot else (12, 14, 16)
    gains = (1.0, 0.55, 0.3)
    y = sum(bp(src, f, qq) * g for f, qq, g in zip(F, q, gains))
    # los filtros de formante dejan pasar algo de agudo: se recorta para que no sisee
    return lp(lp(y, 5000 if robot else 4200), 6000 if robot else 5000)


def consonant(c, fscale):
    if c in ("p", "b"):
        return band(0.012, 300, 2500) * env(0.012, 0.003) * (0.6 if c == "p" else 0.35)
    if c == "t":
        return band(0.015, 2500, 7000) * env(0.015, 0.004) * 0.5
    if c == "k":
        return band(0.02, 1200, 3500) * env(0.02, 0.006) * 0.5
    if c == "s":
        return hp(band(0.05, 4000, 10000), 4500) * adsr(0.05, 0.01, 0.02, 0.8, 0.01) * 0.35
    if c in ("m", "n", "l"):
        f = 180 * fscale
        return sine(0.035, f) * adsr(0.035, 0.008, 0.02, 0.8, 0.008) * 0.25
    return np.zeros(0)


def syllable(voice):
    p = VOICES[voice]
    robot = p.get("robot", False)
    vowel = rng.choice(list(VOWELS))
    cons = rng.choice(CONSONANTS)
    d = p["dur"] * rng.uniform(0.85, 1.2)
    base = p["pitch"] * rng.uniform(0.92, 1.1)
    x = np.linspace(0, 1, n_of(d))
    # inflexión: sube y baja un poco, como al hablar
    contour = 1 + p["bend"] * (rng.uniform(-1, 1) * x + 0.5 * np.sin(np.pi * x) * rng.uniform(-1, 1))
    vib = 1 + 0.012 * np.sin(2 * np.pi * 5.5 * t(d))
    if "tremolo" in p:
        vib *= 1 + 0.03 * np.sin(2 * np.pi * p["tremolo"] * t(d))
    freq = base * contour * (vib if not robot else 1)
    if robot:
        freq = np.round(freq / 25) * 25  # escalones de tono
    v = formants(glottal(freq, p["breath"], p["jitter"], robot), vowel, p["fscale"], robot)
    v *= adsr(d, 0.008, 0.05, 0.75, 0.03)
    if robot:
        v *= 0.75 + 0.25 * np.sign(np.sin(2 * np.pi * 70 * t(d)))  # modulación metálica
        v = np.round(v / (np.abs(v).max() + 1e-9) * 12) / 12  # un poco de «bitcrush»
    v /= np.abs(v).max() + 1e-9
    c = consonant(cons, p["fscale"])
    return np.concatenate([c, v]) if len(c) else v


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for i, voice in enumerate(VOICES):
        seed(100 + i)
        strip = np.zeros(n_of(SLOTS * SLOT))
        for k in range(SLOTS):
            s = syllable(voice)[: n_of(SLOT * 0.9)]
            s = fade(s, 0.002, 0.012)
            strip[n_of(k * SLOT) : n_of(k * SLOT) + len(s)] += s
        # sala muy corta para que no suene «seco de ordenador», pero sin que una sílaba pise la siguiente
        y = reverb(strip, size=0.18, wet=0.12, bright=8000, pre=0.004, keep_tail=False)
        secs = write_ogg(os.path.join(OUT, f"babble_{voice}.ogg"), y, loop=True)
        print(f"babble_{voice:8s} {secs:.2f}s")
