"""Música de Drillverse: «Pradera» (lobby, tranquila) y «Frenesí» (combate). Bucles que cierran sin corte.
Salida: assets/music/*.ogg. Uso: python tools/make_music.py   (necesita numpy, scipy y ffmpeg)

Es un secuenciador pequeño: cada instrumento se sintetiza nota a nota (piano eléctrico FM, bajo, marimba,
pad, supersierras, batería) y se mezcla con compresión lateral (el «bombeo» con el bombo) y sala.
La cola de la sala del final se suma al principio para que el bucle no se note.
"""
import os, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "audio"))
import numpy as np
from dsp import *  # noqa

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "music")

NOTE = {"C": 0, "C#": 1, "Db": 1, "D": 2, "D#": 3, "Eb": 3, "E": 4, "F": 5, "F#": 6, "Gb": 6, "G": 7, "G#": 8,
        "Ab": 8, "A": 9, "A#": 10, "Bb": 10, "B": 11}


def hz(name):
    """'A4' -> 440. Admite sostenidos y bemoles: 'F#3', 'Bb2'."""
    pitch, octave = name[:-1], int(name[-1])
    return 440 * 2 ** ((NOTE[pitch] + 12 * (octave + 1) - 69) / 12)


class Track:
    def __init__(self, bpm, bars, beats=4, swing=0.0):
        self.bpm, self.bars, self.beats, self.swing = bpm, bars, beats, swing
        self.beat = 60 / bpm
        self.length = bars * beats * self.beat
        self.tail = 3.0
        self.buses = {}

    def time(self, bar, beat):
        """Tiempo en segundos de (compás, pulso). Con swing, las corcheas de contratiempo se retrasan."""
        b = beat
        frac = b % 1
        if self.swing and abs(frac - 0.5) < 1e-6:
            b = int(b) + 0.5 + self.swing
        return (bar * self.beats + b) * self.beat

    def add(self, bus, start, sig, p=None):
        if bus not in self.buses:
            self.buses[bus] = np.zeros((2, n_of(self.length + self.tail)))
        sig = pan(sig, p) if (p is not None and sig.ndim == 1) else to_stereo(sig)
        i = n_of(start)
        seg = sig[:, : self.buses[bus].shape[1] - i]
        self.buses[bus][:, i : i + seg.shape[1]] += seg

    def bus(self, name):
        return self.buses.get(name, np.zeros((2, n_of(self.length + self.tail))))


def loop_fold(y, length):
    """Suma lo que sobra después del final del bucle al principio: el bucle cierra sin corte."""
    n = n_of(length)
    out = y[:, :n].copy()
    extra = y[:, n:]
    out[:, : extra.shape[1]] += extra[:, : n]
    return out


def sidechain(times, n, depth=0.5, release=0.18):
    g = np.ones(n)
    for s in times:
        i = n_of(s)
        L = n_of(release * 1.5)
        seg = 1 - depth * np.exp(-np.arange(L) / (SR * release / 3))
        g[i : i + L] = np.minimum(g[i : i + L], seg[: len(g[i : i + L])])
    return g


# ------------------------------------------------------------------ instrumentos

def epiano(f, d, vel=0.8):
    """Piano eléctrico FM: cuerpo 1:1 con índice que cae + «campanita» 14:1 al golpear."""
    x = t(d)
    idx = 1.8 * vel * np.exp(-x / 0.6) + 0.25
    body = np.sin(2 * np.pi * f * x + idx * np.sin(2 * np.pi * f * x))
    tine = np.sin(2 * np.pi * f * x + 2.5 * vel * np.exp(-x / 0.03) * np.sin(2 * np.pi * f * 14 * x)) * np.exp(-x / 0.08) * 0.3
    y = (body + tine) * adsr(d, 0.003, 0.9, 0.35, 0.12) * vel
    return y * (1 + 0.15 * np.sin(2 * np.pi * 4.5 * x))  # trémolo suave


def marimba(f, d=1.0, vel=0.8):
    x = t(d)
    y = sum(np.sin(2 * np.pi * f * r * x) * np.exp(-x / dec) * a for r, dec, a in [(1, 0.45, 1), (3.93, 0.09, 0.35), (9.2, 0.03, 0.12)])
    y[: n_of(0.004)] += band(0.004, 2000, 8000) * 0.2
    return y * vel


def bass_round(f, d, vel=0.9):
    y = sine(d, f) + lp(saw(np.full(n_of(d), f)), f * 3) * 0.35 + sine(d, f * 2) * 0.12
    return y * adsr(d, 0.006, 0.25, 0.7, 0.06) * vel


def pad(freqs, d, vel=0.4, cutoff=1800):
    y = 0
    for f in freqs:
        for det in (-0.08, 0.0, 0.07):
            y = y + saw(np.full(n_of(d), f * 2 ** (det / 12)) * (1 + 0.002 * sine(d, 0.3 + det)))
    y = lp(y, cutoff, 0.5) / (len(freqs) * 3)
    return y * adsr(d, d * 0.3, 0.5, 0.9, d * 0.3) * vel


def supersaw(freqs, d, vel=0.6, cutoff=3500):
    y = 0
    for f in freqs:
        for det in (-0.2, -0.11, -0.04, 0.03, 0.1, 0.19):
            y = y + saw(np.full(n_of(d), f * 2 ** (det / 12)))
    y = lp(y, glide(d, cutoff, cutoff * 0.4, 0.5), 0.9) / (len(freqs) * 6)
    return y * adsr(d, 0.004, 0.12, 0.55, 0.05) * vel


def saw_bass(f, d, vel=0.9, cutoff=900):
    y = saw(np.full(n_of(d), f)) * 0.7 + square(np.full(n_of(d), f / 2), 0.5) * 0.4
    y = lp(y, f + cutoff * env(d, 0.08, 0.001) + 120, 1.2)
    return drive(y * adsr(d, 0.003, 0.1, 0.8, 0.02) * vel, 2.2) * 0.8


def pluck(f, d, vel=0.6, cutoff=5000):
    y = square(np.full(n_of(d), f), 0.35) * 0.6 + saw(np.full(n_of(d), f * 1.003)) * 0.4
    y = lp(y, f + cutoff * env(d, 0.05, 0.001), 1.0)
    return y * env(d, 0.12, 0.002) * vel


def kick(d=0.45, punch=1.0, f0=150, f1=45):
    y = freq_sine(glide(d, f0, f1, 0.25)) * env(d, 0.16, 0.001)
    y[: n_of(0.006)] += band(0.006, 1500, 6000) * 0.35 * punch
    return drive(y * 1.2, 1.5)


def snare(d=0.3, bright=1.0):
    body = (sine(d, 185) * 0.6 + sine(d, 330) * 0.3) * env(d, 0.05, 0.001)
    sn = bp(band(d, 1500, 9000 * bright), 3500, 0.8) * env(d, 0.09, 0.001)
    return body * 0.7 + sn


def clap(d=0.3):
    y = np.zeros(n_of(d))
    for k in range(4):
        b = bp(band(0.04, 800, 4000), 1300, 1.2) * env(0.04, 0.008)
        i = n_of(k * 0.009); y[i : i + len(b)] += b * (0.6 if k < 3 else 1)
    tail = bp(band(d, 800, 5000), 1500, 1.0) * env(d, 0.06)
    return y + tail * 0.5


def hat(d=0.06, open_=False):
    dd = 0.3 if open_ else d
    y = hp(band(dd, 6000, 16000), 7000) * env(dd, 0.12 if open_ else 0.018, 0.0005)
    return y


def brush(d=0.25):
    return bp(pink(d), 3000, 0.7) * adsr(d, 0.03, 0.08, 0.3, 0.1)


def crash(d=2.0):
    return hp(band(d, 3000, 15000), 3500) * env(d, 0.6, 0.001) * 0.6


def tom(f, d=0.35):
    return freq_sine(glide(d, f * 1.6, f, 0.3)) * env(d, 0.12, 0.001)


def vinyl(d):
    y = band(d, 1000, 6000) * 0.02
    clicks = np.zeros(n_of(d))
    for _ in range(int(d * 3)):
        i = rng.integers(0, len(clicks) - 50)
        clicks[i : i + 50] += band(50 / SR, 2000, 9000)[:50] * rng.uniform(0.05, 0.2) * np.exp(-np.arange(50) / 8)
    return y + clicks


def chord(names):
    return [hz(n) for n in names]


# ------------------------------------------------------------------ Pradera (lobby)

def pradera():
    seed(11)
    tr = Track(bpm=86, bars=16, swing=0.08)
    prog = [  # cuatro acordes, cada uno un compás, repetidos 4 veces
        (chord(["F3", "A3", "C4", "E4"]), "F2"),
        (chord(["E3", "G3", "B3", "D4"]), "E2"),
        (chord(["D3", "F3", "A3", "C4", "E4"]), "D2"),
        (chord(["Bb2", "D3", "F3", "A3", "C4"]), "Bb1"),
    ]
    for bar in range(16):
        notes, root = prog[bar % 4]
        rf = hz(root)
        # Piano eléctrico: acorde en el 1 y un golpecito en el «y» del 2, notas un pelín escalonadas.
        for k, f in enumerate(notes):
            tr.add("keys", tr.time(bar, 0) + k * 0.012, epiano(f, tr.beat * 2.3, 0.55 + rng.uniform(-0.05, 0.05)), -0.25 + k * 0.12)
            if bar % 2 == 1 or k < 3:
                tr.add("keys", tr.time(bar, 2.5) + k * 0.01, epiano(f, tr.beat * 1.3, 0.35), -0.2 + k * 0.1)
        # Bajo redondo: raíz, quinta y una nota de paso.
        bl = [(0, rf, 1.4), (1.5, rf, 0.5), (2, rf * 1.5, 1.0), (3.5, rf * (2 ** (10 / 12) if bar % 4 == 3 else 2 ** (2 / 12)), 0.5)]
        for beat, f, dur in bl:
            tr.add("bass", tr.time(bar, beat), bass_round(f, tr.beat * dur, 0.85))
        # Batería suave (desde el compás 2): bombo, «rim» con escobilla y charles con swing.
        if bar >= 1:
            for beat in (0, 1.5, 2.75) if bar % 2 else (0, 2.5):
                tr.add("drums", tr.time(bar, beat), kick(0.4, 0.6, 120, 48) * 0.9)
            for beat in (1, 3):
                tr.add("drums", tr.time(bar, beat), brush() * 0.6 + snare(0.25, 0.6) * 0.25, 0.1)
            for beat in np.arange(0, 4, 0.5):
                tr.add("drums", tr.time(bar, beat), hat(0.05) * (0.35 if beat % 1 else 0.22), 0.35)
        # Pad cálido en la segunda mitad.
        if bar >= 8:
            tr.add("pad", tr.time(bar, 0), pad([f / 2 for f in notes[:3]] + [notes[3]], tr.beat * 4.4, 0.35), None)
    # Melodía de marimba en los compases 4-7 y 12-15 (pentatónica de Fa).
    phrase = [(0, "C5", 1), (1, "A4", 0.5), (1.5, "C5", 0.5), (2, "D5", 1.5), (4, "E5", 1), (5, "D5", 0.5), (5.5, "C5", 0.5),
              (6, "A4", 2), (8, "G4", 1), (9, "A4", 0.5), (9.5, "C5", 0.5), (10, "F5", 1.5), (12, "E5", 0.5), (12.5, "D5", 0.5),
              (13, "C5", 1), (14, "A4", 2)]
    for start in (4, 12):
        for beat, name, dur in phrase:
            bar, b = start + int(beat // 4), beat % 4
            tr.add("lead", tr.time(bar, b), marimba(hz(name), 1.2, 0.5 + rng.uniform(-0.05, 0.05)), rng.uniform(-0.3, 0.3))
            if rng.random() < 0.3:  # eco de octava, flojito
                tr.add("lead", tr.time(bar, b) + tr.beat * 0.75, marimba(hz(name) * 2, 0.8, 0.15), 0.5)
    kicks = [tr.time(b, k) for b in range(1, 16) for k in ((0, 1.5, 2.75) if b % 2 else (0, 2.5))]
    n = n_of(tr.length + tr.tail)
    sc = sidechain(kicks, n, 0.25, 0.2)
    def rv(name, size, wet, bright, side=False):
        b = tr.bus(name)
        y = np.stack([reverb(b[c], size, wet, bright, keep_tail=False)[c] for c in range(2)])
        return y * (sc if side else 1)
    out = (rv("keys", 2.0, 0.3, 7000, True) * 0.8 + rv("bass", 0.3, 0.05, 3000, True) * 0.38
           + np.stack([fft_filter(c, 45, 12000) for c in tr.bus("drums")]) * 0.5
           + rv("pad", 2.5, 0.4, 6000, True) * 0.45 + rv("lead", 2.2, 0.35, 10000) * 0.75)
    out = np.stack([fft_filter(c, 28, 18000, tilt=1.2) for c in out])  # un poco más de brillo
    out[:, : n] += np.stack([vinyl(tr.length + tr.tail)] * 2) * 0.5
    out = loop_fold(out, tr.length)
    return drive(normalize(out, 0.95) * 1.1, 1.3), tr.length


# ------------------------------------------------------------------ Frenesí (combate)

def frenesi():
    seed(23)
    tr = Track(bpm=160, bars=16)
    prog = [(["D3", "F3", "A3"], "D2"), (["Bb2", "D3", "F3"], "Bb1"), (["C3", "E3", "G3"], "C2"), (["A2", "C#3", "E3"], "A1")]
    kicks = []
    for bar in range(16):
        names, root = prog[bar % 4]
        notes, rf = chord(names), hz(root)
        sec = bar // 4  # secciones de 4 compases: 0 entra, 1 sube, 2 y 3 a tope
        # Batería
        kpat = (0, 1, 2, 3) if sec >= 1 else (0, 2, 2.75)
        if sec >= 2 and bar % 2:
            kpat = (0, 1, 1.75, 2, 3, 3.5)
        for beat in kpat:
            tr.add("drums", tr.time(bar, beat), kick(0.35, 1.0, 170, 48)); kicks.append(tr.time(bar, beat))
        for beat in (1, 3):
            tr.add("drums", tr.time(bar, beat), snare(0.28) * 0.75 + (clap(0.28) * 0.5 if sec >= 1 else 0), 0.05)
        for beat in np.arange(0, 4, 0.25 if sec >= 1 else 0.5):
            accent = 0.5 if beat % 1 == 0.5 else 0.3
            tr.add("drums", tr.time(bar, beat), hat(0.04) * accent, 0.3 if (beat * 4) % 2 else -0.2)
        if bar % 4 == 0:
            tr.add("drums", tr.time(bar, 0), crash(2.2), -0.3)
        if bar % 8 == 7:  # redoble de toms al final de cada 8 compases
            for k, beat in enumerate(np.arange(2, 4, 0.25)):
                tr.add("drums", tr.time(bar, beat), tom(hz("D3") * (1.5 - k * 0.07), 0.25) * 0.8, -0.5 + k * 0.14)
        # Bajo: corcheas con octava, distorsionado.
        for k, beat in enumerate(np.arange(0, 4, 0.5)):
            f = rf * (2 if k % 4 == 3 else 1)
            tr.add("bass", tr.time(bar, beat), saw_bass(f, tr.beat * 0.45, 0.9, 700 + 500 * (k % 2)))
        # Arpegio de semicorcheas (desde la sección 1).
        if sec >= 1:
            arp = notes + [notes[0] * 2, notes[1] * 2, notes[2] * 2, notes[1] * 2, notes[0] * 2]
            for k, beat in enumerate(np.arange(0, 4, 0.25)):
                f = arp[k % len(arp)] * 2
                tr.add("arp", tr.time(bar, beat), pluck(f, tr.beat * 0.3, 0.45), 0.4 * np.sin(k * 0.7))
        # Golpes de supersierra a contratiempo (secciones 2 y 3).
        if sec >= 2:
            for beat in (0.5, 1.5, 2.5, 3.5) if bar % 2 == 0 else (0.5, 1.5, 2.5, 3, 3.5):
                tr.add("stab", tr.time(bar, beat), supersaw([f * 2 for f in notes], tr.beat * 0.4, 0.55))
    # Melodía heroica en la sección 3.
    lead = [(0, "D5", 1.5), (1.5, "E5", 0.5), (2, "F5", 1), (3, "A5", 1), (4, "G5", 1.5), (5.5, "F5", 0.5), (6, "D5", 2),
            (8, "E5", 1.5), (9.5, "F5", 0.5), (10, "G5", 1), (11, "E5", 1), (12, "C#5", 1), (13, "E5", 1), (14, "A5", 2)]
    for start in (12,):
        for beat, name, dur in lead:
            f = hz(name)
            y = supersaw([f], tr.beat * dur, 0.7, 5000) * 0.8 + pluck(f * 2, tr.beat * dur, 0.2)
            tr.add("lead", tr.time(start + int(beat // 4), beat % 4), y)
    for start in (8,):  # en la sección 2, la misma melodía una octava abajo y más suave
        for beat, name, dur in lead:
            tr.add("lead", tr.time(start + int(beat // 4), beat % 4), pluck(hz(name), tr.beat * dur, 0.35, 3000))
    n = n_of(tr.length + tr.tail)
    sc = sidechain(kicks, n, 0.45, 0.14)
    def rv(name, size, wet, bright, side=False):
        b = tr.bus(name)
        y = np.stack([reverb(b[c], size, wet, bright, keep_tail=False)[c] for c in range(2)])
        return y * (sc if side else 1)
    arp = tr.bus("arp")
    delay = np.zeros_like(arp); dl = n_of(tr.beat * 0.75)
    delay[0, dl:] += arp[1, :-dl] * 0.35; delay[1, dl:] += arp[0, :-dl] * 0.35  # eco ping-pong
    tr.buses["arp"] = arp + delay
    out = (np.stack([fft_filter(c, 25, 16000) for c in tr.bus("drums")]) * 0.6 + tr.bus("bass") * sc * 0.55
           + rv("arp", 1.2, 0.2, 9000, True) * 0.35 + rv("stab", 1.4, 0.25, 9000, True) * 0.45 + rv("lead", 1.6, 0.25, 10000) * 0.5)
    out = np.stack([fft_filter(c, 28, 18000, tilt=0.5) for c in out])
    out = loop_fold(out, tr.length)
    return drive(normalize(out, 0.95) * 1.25, 1.6), tr.length


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for name, fn in (("music_lobby", pradera), ("music_combat", frenesi)):
        y, length = fn()
        secs = write_ogg(os.path.join(OUT, name + ".ogg"), y, quality=6, loop=True)
        print(f"{name:14s} {secs:.1f}s (bucle de {length:.1f}s)")
