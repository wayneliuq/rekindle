"""Makes every sound and all the music in game/sound/. Nothing is sampled: it is all worked out here.

    python3 tools/make_sound.py [names...]

Needs numpy and ffmpeg. The music loops without a seam: notes and echoes that run past the end are folded onto the start."""
import subprocess, sys
from pathlib import Path
import numpy as np

OUT = Path(__file__).resolve().parents[1] / "game/sound"
SR = 44100
rng = np.random.default_rng(984)


# ---------------- building blocks ----------------
def T(d): return np.arange(int(d * SR)) / SR
def noise(d): return rng.uniform(-1, 1, int(d * SR))
def fall(d, k): return np.exp(-T(d) * k)


def swell(x, a=0.005, r=0.02):
    """Fades the ends so nothing clicks."""
    n, m = max(1, int(a * SR)), max(1, int(r * SR))
    x = x.copy()
    x[:n] *= np.linspace(0, 1, n)[:len(x)]
    x[-m:] *= np.linspace(1, 0, m)
    return x


def band(x, lo=0, hi=SR / 2, soft=0.35):
    """Keeps the frequencies from lo to hi, with soft edges."""
    f = np.fft.rfft(x)
    hz = np.maximum(np.fft.rfftfreq(len(x), 1 / SR), 1e-3)
    g = 1 / (1 + (hz / hi) ** (2 / soft))
    if lo: g *= 1 / (1 + (lo / hz) ** (2 / soft))
    return np.fft.irfft(f * g, len(x))


def tone(hz, d, shape=(1,)):
    """A note from its overtones. `hz` can be a curve."""
    ph = 2 * np.pi * np.cumsum(np.broadcast_to(hz, int(d * SR))) / SR
    return sum(a * np.sin(ph * (i + 1)) for i, a in enumerate(shape))


def slide(a, b, d, k=6): return b + (a - b) * np.exp(-T(d) * k)


def bell(hz, d, k=3.0):
    return sum(a * np.sin(2 * np.pi * hz * r * T(d)) * fall(d, k * q) for r, a, q in ((1, 1, 1), (2.0, 0.5, 1.4), (2.76, 0.4, 2.2), (5.4, 0.2, 4), (0.5, 0.35, 0.7)))


def pluck(hz, d, bright=0.5, damp=0.996):
    """A string: a burst of noise going round, losing its edge each time."""
    n = max(2, round(SR / hz - 0.5))
    ring = band(rng.uniform(-1, 1, n), 0, 1500 + 7000 * bright)
    out = np.zeros(int(d * SR) + 1)
    for i in range(0, len(out), n):
        m = min(n, len(out) - i)
        out[i:i + m] = ring[:m]
        ring = damp * 0.5 * (ring + np.roll(ring, 1))
    out = np.interp(np.arange(int(d * SR)) * min(1.02, hz * (n + 0.5) / SR), np.arange(len(out)), out)  # a ring is a whole number of samples: bend it to the true note
    return swell(out / (np.abs(out).max() + 1e-9), 0.001, 0.05)


def add(a, b, at=0.0, k=1.0):
    i = int(at * SR)
    if len(a) < i + len(b): a = np.pad(a, (0, i + len(b) - len(a)))
    a[i:i + len(b)] += b * k
    return a


def room(x, d=0.8, wet=0.25, tone_hz=3500):
    ir = band(noise(d) * fall(d, 5.5 / d), 120, tone_hz)
    ir /= np.sqrt((ir ** 2).sum())
    n = len(x) + len(ir)
    return np.pad(x, (0, len(ir))) + wet * np.fft.irfft(np.fft.rfft(x, n) * np.fft.rfft(ir, n), n)


def mix(*parts):
    out = np.zeros(1)
    for p in parts: out = add(out, *p)
    return out


# ---------------- sounds ----------------
def thud(hz=70, d=0.35, k=14): return tone(slide(hz * 2.2, hz, d, 30), d) * fall(d, k)
def splash(d, lo, hi, k): return swell(band(noise(d), lo, hi) * fall(d, k), 0.01) * 2
def crackle(d, n): return mix(*[(band(noise(0.02), 1200, 7000) * fall(0.02, 200) * rng.uniform(0.3, 1), rng.uniform(0, d)) for _ in range(n)])
def chime(notes, gap=0.08, d=0.9): return room(mix(*[(bell(h, d, 4), i * gap, 0.5) for i, h in enumerate(notes)]), 1.0, 0.3)
def horn(hz, d, rise=0.12): return swell(band(tone(hz * (1 + 0.004 * np.sin(2 * np.pi * 5 * T(d))), d, [1, .8, .7, .5, .35, .25, .15, .1]), 60, 1500), rise, 0.35)


SOUNDS = {
    # shots and hits: short and quiet, there are many of them
    "arrow": lambda: mix((swell(band(noise(0.13), 1800, 6000), 0.004, 0.1) * 0.8, 0), (pluck(190, 0.12, 0.6, 0.93), 0, 0.5)),
    "stone": lambda: mix((thud(95, 0.2, 20), 0, 0.7), (swell(band(noise(0.3), 300, 1100), 0.05, 0.2), 0.02, 0.5)),
    "water": lambda: swell(band(noise(0.22), 700, 3600) * fall(0.22, 11), 0.012, 0.08) * 1.4,
    "ember": lambda: mix((swell(band(noise(0.28), 180, 1500) * fall(0.28, 9), 0.02, 0.1) * 1.6, 0), (crackle(0.15, 5), 0, 0.25)),
    "thorn": lambda: mix((swell(band(noise(0.09), 2500, 8000), 0.003, 0.07), 0, 0.7), (tone(slide(900, 420, 0.07), 0.07) * fall(0.07, 40), 0, 0.3)),
    "harpoon": lambda: mix((swell(band(noise(0.2), 900, 3000), 0.02, 0.15), 0, 0.8), (pluck(110, 0.25, 0.4, 0.95), 0, 0.6)),
    "crash": lambda: mix((thud(62, 0.3, 14), 0), (splash(0.25, 250, 2200, 14), 0, 0.5)),
    "kill": lambda: mix((swell(band(noise(0.3), 250, 1300) * fall(0.3, 11), 0.02, 0.1) * 1.4, 0), (tone(slide(210, 95, 0.25, 9), 0.25) * fall(0.25, 14), 0, 0.35)),
    # what the player does
    "tap": lambda: mix((tone(slide(620, 430, 0.05, 60), 0.05) * fall(0.05, 80), 0, 0.5), (band(noise(0.03), 900, 3500) * fall(0.03, 140), 0, 0.5)),
    "lift": lambda: swell(band(noise(0.12), 1400, 6500), 0.05, 0.06) * 0.8,
    "build": lambda: room(mix((thud(58, 0.45, 11), 0), (band(noise(0.18), 300, 2500) * fall(0.18, 28), 0, 0.9), (pluck(130, 0.3, 0.3, 0.96), 0.02, 0.3)), 0.5, 0.2),
    "equip": lambda: room(mix((bell(740, 0.35, 11), 0, 0.5), (bell(1110, 0.3, 14), 0.06, 0.35), (thud(110, 0.15, 25), 0, 0.5)), 0.4, 0.2),
    "trap": lambda: room(mix((pluck(85, 0.4, 0.8, 0.97), 0), (bell(310, 0.4, 10), 0.03, 0.5), (thud(70, 0.3, 14), 0.02, 0.8)), 0.6, 0.25),
    "discard": lambda: swell(band(noise(0.2), 900, 4200), 0.03, 0.14) * 0.8,
    "no": lambda: mix((tone(160, 0.12, [1, .5, .3]) * fall(0.12, 18), 0), (tone(120, 0.18, [1, .5, .3]) * fall(0.18, 16), 0.1)),
    "water-spell": lambda: room(mix((splash(1.1, 150, 2400, 3.2), 0), (thud(48, 0.7, 6), 0.05, 0.9), (splash(0.7, 1500, 6000, 5), 0.12, 0.35)), 1.0, 0.3),
    "fire-spell": lambda: room(mix((swell(band(noise(1.0), 90, 1100) * fall(1.0, 3.6), 0.05, 0.2) * 2.4, 0), (thud(52, 0.6, 7), 0, 0.9), (crackle(0.8, 26), 0.1, 0.4)), 0.9, 0.25),
    "earth-spell": lambda: room(mix((thud(44, 0.8, 5), 0), (band(noise(0.9), 60, 500) * fall(0.9, 4), 0, 2.2), *[(band(noise(0.08), 300, 1500) * fall(0.08, 40), rng.uniform(0.05, 0.7), 0.7) for _ in range(9)]), 0.8, 0.25),
    "frost-spell": lambda: room(mix((swell(band(noise(0.9), 700, 5200) * fall(0.9, 4.5), 0.06, 0.2) * 1.5, 0), (thud(46, 0.6, 7), 0.02, 0.7), *[(bell(hz, 0.5, 11), at, 0.16) for hz, at in ((2093, 0.05), (2637, 0.12), (3136, 0.2), (2349, 0.3), (3520, 0.38))], (crackle(0.6, 16), 0.1, 0.35)), 1.1, 0.35),
    "spell": lambda: room(mix((bell(392, 0.8, 4), 0, 0.5), (swell(band(noise(0.7), 600, 3500), 0.2, 0.4), 0, 0.3)), 1.0, 0.4),
    # what happens in the siege
    "wave": lambda: room(mix((horn(146.8, 1.0), 0), (horn(220.0, 0.9), 0.02, 0.5), (thud(50, 0.6, 7), 0, 0.8)), 1.4, 0.35, 2200),
    "boss": lambda: room(mix((horn(73.4, 2.0, 0.3), 0), (horn(77.8, 1.8, 0.4), 0.15, 0.8), (thud(40, 0.9, 4), 0, 1.2), (thud(40, 0.9, 4), 0.7, 1.2)), 2.0, 0.45, 1800),
    "boss-dead": lambda: room(mix((thud(38, 1.3, 3), 0, 1.3), (band(noise(1.3), 60, 900) * fall(1.3, 3), 0, 1.6), (bell(146.8, 1.8, 2), 0.35, 0.6), (bell(220, 1.8, 2), 0.5, 0.5), (bell(293.7, 1.8, 2), 0.65, 0.5)), 2.0, 0.4),
    "cleared": lambda: chime([293.7, 440.0, 587.3], 0.09, 1.0),
    "perk": lambda: chime([440.0, 587.3, 659.3, 880.0], 0.055, 0.9),
    "hurt": lambda: room(mix((thud(46, 0.5, 9), 0, 1.2), (band(noise(0.35), 120, 900) * fall(0.35, 12), 0, 1.5)), 0.7, 0.3),
    "lost": lambda: room(mix((thud(50, 0.6, 7), 0), *[(band(noise(0.16), 200, 1700) * fall(0.16, 22), t, 0.9) for t in (0.03, 0.12, 0.2, 0.31, 0.42, 0.56)]), 0.9, 0.3),
    "fallen": lambda: room(mix((bell(110, 3.2, 1.2), 0, 0.8), (bell(103.8, 3.0, 1.2), 0.9, 0.7), (bell(87.3, 3.4, 1.0), 1.8, 0.9), (horn(55, 3.5, 0.8), 0.2, 0.7)), 2.6, 0.5, 2000),
    # the castle
    "flip": lambda: mix((swell(band(noise(0.1), 1500, 6000), 0.03, 0.06), 0, 0.8), (thud(150, 0.08, 45), 0.06, 0.5)),
    "rare": lambda: chime([587.3, 740.0, 880.0, 1174.7, 1480.0], 0.07, 1.3),
    "coins": lambda: mix(*[(bell(rng.uniform(1500, 2300), 0.25, 18), i * 0.045, 0.4) for i in range(5)]),
    "learn": lambda: chime([329.6, 493.9, 659.3], 0.1, 1.1),
    "claim": lambda: chime([440.0, 554.4, 659.3, 880.0], 0.07, 1.1),
}


# ---------------- opening packs ----------------
def tearing(d, n):
    """Foil that rips: a hiss that gets brighter, full of small snaps."""
    x = band(noise(d), 1500, 9000) * np.linspace(0.35, 1, int(d * SR)) ** 1.5
    return swell(mix((x, 0, 0.55), *[(band(noise(0.012), 2500, 11000) * fall(0.012, 260), t, rng.uniform(0.5, 1.4)) for t in np.sort(rng.uniform(0, d - 0.02, n))]), 0.01, 0.05)
def riser(d):
    """Light that gathers: a note that climbs an octave and a fifth, a shimmer over it and a drum that beats faster."""
    k = T(d) / d
    hum = sum(tone(hz * 2 ** (k ** 1.6 * 1.585), d, [1, .5, .35, .2]) for hz in (110.0, 110.7, 165.0)) * k ** 1.4
    air = band(noise(d), 900, 7000) * k ** 3 * 2.4
    beats = np.cumsum([0.30, 0.22, 0.16, 0.12, 0.09]) * d
    return swell(mix((hum, 0, 0.5), (air, 0, 0.5), *[(thud(52, 0.2, 18), t, 0.5 + 0.12 * i) for i, t in enumerate(beats)]), 0.05, 0.015)
def triumph(notes, d, deep):
    """The hit when a Rare lands: a deep drum, a chord of horns and bells, and glitter that falls."""
    parts = [(thud(deep, 1.1, 4), 0, 1.5), (band(noise(0.5), 200, 5000) * fall(0.5, 9), 0, 0.8)]
    parts += [(horn(n / 2, d, 0.03) * fall(d, 1.6), 0.02, 0.34) for n in notes[:3]]
    parts += [(bell(n, d, 2.4), 0.03 + 0.045 * i, 0.36) for i, n in enumerate(notes)]
    parts += [(bell(rng.choice(notes) * rng.choice([2, 4]), 0.5, 9), rng.uniform(0.15, d * 0.7), 0.09) for _ in range(int(18 * d))]
    return room(mix(*parts), 1.8, 0.35, 5000)


SOUNDS |= {
    "whoosh": lambda: swell(band(noise(0.34), 350, 3200) * np.sin(np.linspace(0, np.pi, int(0.34 * SR))) ** 2, 0.02, 0.1),
    "pack": lambda: mix((thud(72, 0.3, 14), 0), (band(noise(0.09), 1200, 6000) * fall(0.09, 45), 0, 0.45)),
    "rip": lambda: tearing(0.24, 16),
    "open": lambda: room(mix((tearing(0.22, 20), 0, 0.5), (thud(55, 0.6, 7), 0.06, 1.0), (swell(band(noise(0.8), 500, 6000) * fall(0.8, 4), 0.03, 0.2), 0.05, 0.6), *[(bell(n, 0.9, 4), 0.08 + 0.05 * i, 0.16) for i, n in enumerate((587.3, 880.0, 1174.7))]), 1.2, 0.35),
    "glint": lambda: chime([1174.7, 1760.0], 0.06, 0.6),
    "riser": lambda: riser(0.80),
    "riser-long": lambda: riser(1.13),
    "rare-turn": lambda: triumph([587.3, 740.0, 880.0, 1174.7, 1480.0], 1.3, 46),
    "rare-grand": lambda: triumph([440.0, 587.3, 740.0, 880.0, 1174.7, 1480.0, 1760.0], 2.1, 38),
}


# ---------------- music ----------------
class Song:
    """A loop of `bars` bars. Everything is added in beats, and whatever passes the end comes round to the start."""
    def __init__(self, bpm, beats, bars):
        self.beat = 60 / bpm
        self.n = int(round(self.beat * beats * bars * SR))
        self.dry, self.wet = np.zeros((2, self.n)), np.zeros((2, self.n))

    def put(self, x, at, k=1.0, pan=0.0, wet=0.5):
        i = np.arange(len(x)) + int(at * self.beat * SR)
        lr = np.array([np.cos((pan + 1) * np.pi / 4), np.sin((pan + 1) * np.pi / 4)]) * k
        for c in (0, 1):
            np.add.at(self.dry[c], i % self.n, x * lr[c] * (1 - wet))
            np.add.at(self.wet[c], i % self.n, x * lr[c] * wet)

    def done(self, hall=3.0, dark=2600):
        out = []
        for c in (0, 1):
            ir = band(noise(hall) * fall(hall, 5.0 / hall), 150, dark)
            ir /= np.sqrt((ir ** 2).sum())
            whole = np.zeros(self.n)
            np.add.at(whole, np.arange(len(ir)) % self.n, ir)
            out.append(self.dry[c] + 1.3 * np.fft.irfft(np.fft.rfft(self.wet[c]) * np.fft.rfft(whole), self.n))
        return np.array(out)


def midi(n): return 440 * 2 ** ((n - 69) / 12)


def pad(notes, d):
    """Slow bowed strings: a few voices a little out of tune."""
    x = sum(tone(midi(n) * (1 + e), d, [1, .5, .33, .2, .12, .06]) for n in notes for e in (-0.0025, 0.0004, 0.003))
    return swell(band(x, 80, 1100), min(1.6, d * 0.35), min(2.0, d * 0.4)) / len(notes) / 3


def flute(n, d):
    t = T(d)
    x = tone(midi(n) * (1 + 0.005 * np.sin(2 * np.pi * 4.8 * t) * np.minimum(1, t * 2)), d, [1, .28, .1, .03])
    return swell(x + band(noise(d), midi(n), midi(n) * 4) * 0.12, 0.09, min(0.3, d * 0.4))


def drum(hz=62, d=0.7, k=8): return mix((thud(hz, d, k), 0), (band(noise(0.06), 200, 1500) * fall(0.06, 60), 0, 0.35))
def tick(): return band(noise(0.07), 2500, 7500) * fall(0.07, 55)


def tune(song, notes, voice, k, pan=0.0, wet=0.6, hold=1.0):
    """`notes`: (midi note or None, beats) one after another."""
    at = 0.0
    for n, d in notes:
        if n is not None: song.put(voice(n, d * song.beat * hold), at, k, pan, wet)
        at += d


def harp(n, d): return pluck(midi(n), max(d, 2.2), 0.35, 0.997)
def oud(n, d): return pluck(midi(n), max(d, 1.1), 0.7, 0.990)


def coast():
    """Vaelbrine: a lonely shore. D minor, slow; harp, low strings, a far bell and the sea."""
    s = Song(66, 4, 24)
    chords = [[38, 45, 53], [34, 41, 50], [41, 48, 57], [36, 43, 52], [38, 45, 53], [31, 43, 50], [34, 46, 53], [33, 45, 52]] * 3
    for i, c in enumerate(chords):
        s.put(pad(c, 5.2 * s.beat), i * 4, 0.75, 0, 0.6)
        steps = [c[0] + 12, c[1] + 12, c[2] + 12, c[1] + 24 if i % 2 else c[2] + 12 + 7, c[2] + 12, c[1] + 12]
        for j, n in enumerate(steps): s.put(harp(n, 2.4), i * 4 + j * (4 / 6), 0.20 + 0.05 * (j == 0), -0.35 + 0.12 * j, 0.5)
        if i % 4 == 0: s.put(bell(midi(74), 4.0, 1.1), i * 4, 0.07, 0.6, 0.85)
    air = [(None, 32), (69, 3), (67, 1), (65, 4), (65, 2), (67, 2), (64, 4), (62, 3), (65, 1), (70, 4), (69, 2), (65, 2), (64, 4),
           (74, 3), (72, 1), (69, 4), (67, 2), (69, 2), (67, 4), (65, 3), (64, 1), (62, 4), (65, 2), (61, 2), (62, 4)]
    tune(s, air, flute, 0.15, 0.2, 0.7, 1.05)
    t = np.arange(s.n) / SR
    for c in (0, 1):  # the sea breathes a whole number of times per loop
        s.dry[c] += band(rng.uniform(-1, 1, s.n), 150, 900) * (0.5 + 0.5 * np.sin(2 * np.pi * 12 * t / t[-1] + c * 0.7)) ** 2 * 0.055
    return s.done(3.4)


def glass():
    """Vulkrave: heat over glass. E phrygian; oud, hand drums, a drone that shimmers."""
    s = Song(84, 4, 24)
    for i in range(12): s.put(pad([28, 40, 47] if i % 4 != 3 else [29, 41, 48], 9 * s.beat), i * 8, 0.7, 0, 0.5)
    a = [(52, 1.5), (53, .5), (56, 1), (57, 1), (59, 2), (57, .5), (56, .5), (53, 1), (52, 3), (None, 1), (50, .5), (52, .5), (53, 1), (52, 2)]
    b = [(64, 1.5), (65, .5), (64, 1), (62, 1), (60, 1), (59, 1), (57, 1), (59, 1), (60, 1.5), (59, .5), (57, 1), (56, 1), (53, 1), (52, 3)]
    tune(s, a + b + a + [(None, 16)] + b + a, oud, 0.34, -0.2, 0.4)
    for bar in range(24):
        if bar % 8 == 0 and bar == 0: continue
        for at, k in ((0, .5), (1.5, .3), (2, .4), (3.5, .28)): s.put(drum(78, 0.5, 11), bar * 4 + at, k, 0.1, 0.35)
        for at in (0.5, 1, 2.5, 3, 3.75): s.put(tick(), bar * 4 + at, 0.05 + 0.03 * (at == 1), 0.4, 0.35)
        if bar % 6 == 5: s.put(bell(midi(83), 3.0, 1.6), bar * 4 + 2, 0.05, -0.6, 0.85)
    return s.done(2.6, 3200)


def hedge():
    """Thornmarch: fields that are not at rest. A dorian in three; flute over plucked strings and a slow drum."""
    s = Song(92, 3, 32)
    chords = [[33, 45, 52, 60], [33, 45, 52, 60], [31, 43, 50, 59], [31, 43, 50, 59], [38, 45, 54, 62], [38, 45, 54, 62], [33, 45, 52, 60], [28, 40, 52, 59]] * 4
    for i, c in enumerate(chords):
        s.put(pad(c[:3], 4 * s.beat), i * 3, 0.55, 0, 0.55)
        for j, n in enumerate((c[1], c[2], c[3], c[2], c[3], c[2])): s.put(pluck(midi(n + 12), 1.4, 0.5, 0.994), i * 3 + j * 0.5, 0.17 + 0.07 * (j == 0), 0.35 - 0.1 * j, 0.4)
        if i >= 8 and i % 2 == 0: s.put(drum(66, 0.7, 8), i * 3, 0.4, 0, 0.45)
        if i >= 8 and i % 2: s.put(drum(92, 0.4, 13), i * 3 + 2, 0.2, 0.2, 0.45)
    a = [(69, 2), (71, 1), (72, 2), (71, 1), (67, 3), (71, 2), (67, 1), (66, 2), (69, 1), (74, 3), (72, 1.5), (71, 1.5), (68, 2), (None, 1)]
    b = [(76, 2), (74, 1), (72, 2), (76, 1), (74, 3), (71, 2), (67, 1), (69, 1), (71, 1), (72, 1), (74, 2), (69, 1), (72, 2), (71, 1), (69, 2), (None, 1)]
    tune(s, [(None, 24)] + a + b + a, flute, 0.16, -0.1, 0.65, 1.02)
    return s.done(2.8)


def fells():
    """Coldharrow: snow over a mine that still works. C minor, very slow; low strings, a hammer far down, a few cold bells, the wind."""
    s = Song(60, 4, 24)
    chords = [[36, 43, 51], [32, 44, 51], [41, 48, 56], [31, 43, 50], [36, 43, 51], [34, 41, 50], [32, 39, 48], [31, 43, 47]] * 3
    for i, c in enumerate(chords):
        s.put(pad(c, 5.4 * s.beat), i * 4, 0.85, 0, 0.6)
        for j, n in enumerate((c[0] + 12, c[2] + 12, c[1] + 12, c[2] + 12)): s.put(harp(n, 3.0), i * 4 + j, 0.17 + 0.05 * (j == 0), -0.3 + 0.2 * j, 0.6)
        if i >= 4:  # three blows and a rest, as in the seam
            for at, k in ((0, .11), (1, .07), (2, .09)): s.put(bell(midi(91), 0.9, 7), i * 4 + at, k * 0.5, 0.55, 0.9)
            s.put(drum(50, 0.9, 6), i * 4, 0.42, 0, 0.55)
        if i % 4 == 2: s.put(bell(midi(79), 4.5, 1.0), i * 4 + 2, 0.06, -0.6, 0.9)
    air = [(None, 16), (67, 4), (63, 2), (65, 2), (68, 5), (67, 3), (62, 4), (59, 4), (63, 3), (65, 1), (67, 4), (72, 4), (70, 2), (68, 2), (67, 6), (None, 2),
           (75, 3), (74, 1), (72, 4), (68, 3), (70, 1), (67, 4), (65, 2), (63, 2), (62, 4), (60, 6), (59, 2)]
    tune(s, air, lambda n, d: horn(midi(n - 12), d, 0.12), 0.13, 0.15, 0.75)
    t = np.arange(s.n) / SR
    for c in (0, 1):  # gusts, a whole number of them per loop
        s.dry[c] += band(rng.uniform(-1, 1, s.n), 350, 1500) * (0.5 + 0.5 * np.sin(2 * np.pi * 7 * t / t[-1] + c * 1.1)) ** 3 * 0.05
    return s.done(3.8, 2200)


def hall():
    """The castle between sieges: one harp by a low fire. F major leaning on D minor."""
    s = Song(58, 4, 16)
    chords = [[41, 48, 57, 64], [38, 45, 57, 65], [34, 46, 53, 62], [36, 48, 55, 64], [41, 48, 57, 60], [33, 45, 52, 60], [34, 46, 53, 62], [36, 43, 53, 58]] * 2
    for i, c in enumerate(chords):
        s.put(pad(c[:3], 5 * s.beat), i * 4, 0.55, 0, 0.6)
        for j, n in enumerate((c[0], c[1], c[2], c[3], c[2] + 12, c[3], c[2], c[1])): s.put(harp(n + 12, 2.6), i * 4 + j * 0.5, 0.22, -0.4 + 0.1 * j, 0.5)
    tune(s, [(None, 32), (72, 3), (69, 1), (74, 2), (72, 2), (70, 3), (69, 1), (67, 4), (69, 3), (67, 1), (64, 4), (65, 2), (70, 2), (67, 4)], lambda n, d: bell(midi(n), d + 1.5, 1.8), 0.09, 0.3, 0.75)
    return s.done(3.6, 2200)


def boss():
    """Any realm's boss: low drums and a figure that keeps climbing. D minor."""
    s = Song(104, 4, 16)
    roots = [38, 38, 34, 34, 36, 36, 33, 33] * 2
    for i, r in enumerate(roots):
        third = 3 if r == 38 else 4
        s.put(pad([r, r + 7, r + 12], 4.6 * s.beat), i * 4, 0.8, 0, 0.4)
        for at, k in ((0, .7), (.75, .35), (1.5, .55), (2, .3), (2.5, .6), (3.25, .4), (3.5, .4)): s.put(drum(54, 0.6, 9), i * 4 + at, k, 0, 0.3)
        for j in range(8): s.put(oud(r + 12 + (0, 7, 12, 7, 12 + third, 12, 7, third if i % 2 else 7)[j], 0.6), i * 4 + j * 0.5, 0.24, -0.3 + 0.6 * (j % 2), 0.3)
        for at in range(4): s.put(tick(), i * 4 + at + 0.5, 0.06, 0.4, 0.3)
        if i % 4 == 0: s.put(horn(midi(r), 3.2, 0.4), i * 4, 0.30, 0, 0.6)
    tune(s, [(None, 32), (62, 3), (65, 1), (69, 2), (67, 2), (70, 3), (69, 1), (65, 4), (64, 3), (67, 1), (72, 2), (70, 2), (69, 4), (61, 4)], lambda n, d: horn(midi(n), d, 0.1), 0.16, 0.15, 0.6)
    return s.done(2.2, 2400)


MUSIC = {"coast": coast, "glass": glass, "hedge": hedge, "fells": fells, "hall": hall, "boss": boss}


def loud(x): return np.sqrt((x ** 2).mean())


def save(name, x, rate):
    x = np.atleast_2d(x)
    raw = (np.clip(x, -1, 1).T * 32767).astype("<i2").tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", str(len(x)), "-i", "-", "-c:a", "libvorbis", "-b:a", rate, str(OUT / f"{name}.ogg")], input=raw, check=True)
    print(f"{name:12} {x.shape[1] / SR:6.2f} s  loudness {loud(x):.3f}")


OUT.mkdir(exist_ok=True)
want = sys.argv[1:]
for name, make in SOUNDS.items():
    if want and name not in want: continue
    x = swell(make(), 0.001, 0.03)
    save(name, x / np.abs(x).max() * 0.8, "80k")
for name, make in MUSIC.items():
    if want and name not in want: continue
    x = make()
    x = np.tanh(x * 0.11 / loud(x) * 1.1)  # even loudness, soft peaks
    save("music-" + name, x, "112k")
