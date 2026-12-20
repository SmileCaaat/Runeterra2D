"""Render an original chamber score from the CC0 VSCO 2 Community Edition WAVs.

Offline only. Sessions are repeatable and self-contained. No sampler or Python
dependency is needed in the player or the community server.
"""
from __future__ import annotations

from functools import lru_cache
from pathlib import Path
import math
import re

import numpy as np
from scipy import signal
import soundfile as sf


SR = 44100
ROOT: Path
# Library folder, default dynamic layer, stereo position and note release.
PARTS = {
    "flute": ("Woodwinds/Flute/susvib", 1, -.18, .123),
    "pipe": ("Woodwinds/Flute/susNV", 1, -.18, .098),
    "piccolo": ("Woodwinds/Flute/stac", 2, -.22, .062),
    "reed": ("Woodwinds/Clarinet/susLong", 2, .24, .103),
    "oboe": ("Woodwinds/Oboe/Vib", 1, -.08, .130),
    "horn": ("Brass/F Horn/sus", 2, .14, .172),
    "call": ("Brass/F Horn/stac", 2, .22, .101),
    "trumpet": ("Brass/Trumpet/sus", 1, -.11, .140),
    "brass": ("Brass/Tenor Trombone/sus", 2, .23, .145),
    "violin": ("Strings/Violin Section/susVib", 1, -.38, .218),
    "viola": ("Strings/Viola Section/susvib", 1, .09, .204),
    "cello": ("Strings/Cello Section/susvib", 1, .29, .232),
    "bow": ("Strings/Violin Section/Spic", 2, -.42, .103),
    "saw": ("Strings/Cello Section/spic", 2, .29, .115),
    "tremolo": ("Strings/Violin Section/Trem", 1, -.35, .213),
    "pluck": ("Strings/Viola Section/pizz", 1, .16, .170),
    "snap": ("Strings/Violin Section/Pizz", 1, -.39, .13),
    "pizz": ("Strings/Cello Section/pizzT", 2, .32, .166),
    "bass": ("Strings/Solo Contrabass/Pizz", 2, .08, .205),
    "deep": ("Strings/Solo Contrabass/SusNV", 1, .08, .267),
    "harp": ("Strings/Harp", 2, -.33, .285),
    "keys": ("Keys/Upright Nr1", 1, -.11, .260),
    "bell": ("Percussion/Glock", 1, .44, .425),
}
HITS = {
    "big": "BDrumNewhit_v6_rr1_Sum",
    "boom": "BDrumNewhit_v4_rr2_Sum",
    "cym": "cymbal-crash1_mp_rr2",
    "shimmer": "cymbal-crash1_pp_rr1",
    "brush": "Tamb1-Shake_v1_rr1_Sum",
    "tamb": "Tamb1-Hit_v1_rr2_Sum",
    "stick": "Claves1_Hit_v1_rr2_Sum",
    "wood": "LogDrumHi_MedM_v1_rr1_Sum",
    "knock": "LogDrumLo_MedM_v2_rr1_Sum",
    "skin": "Conga-Tap1_v1_rr2_Sum",
    "hand": "Tumba-HitN_v2_rr1_Sum",
    "rim": "Conga-HitN_v2_rr2_Sum",
    "snare": "Snare2-HitNS_v5_rr1_Sum",
    "side": "Snare2-HitNS_v3_rr2_Sum",
    "smith": "Anvil_Hit1_v1_Sum",
    "chime": "Triangle6-Hit_v1_rr1_Sum",
    "harness": "Sleighbells_Hit_v1_rr1_Mid",
    "gavel": "Timpani/Timpani3_Hit_v4_rr1_Sum",
    "anvil": "BrakeDrum1_Hammer_v1_Sum",
    "coin": "Triangle3-HitM_v1_rr1_Sum",
}
PITCH = re.compile(r"(?:^|_)([A-G])(#?)(\d)(?:_|$)")
SCALE = dict(zip("CDEFGAB", [0, 2, 4, 5, 7, 9, 11]))
SHORT = {"snap", "pizz", "pluck", "bass", "saw", "bow", "call", "piccolo"}
PLUCKED = {"harp", "keys", "bell"}


def setup(source: Path):
    global ROOT
    ROOT = source
    for file in HITS.values():
        if not (ROOT / "Percussion" / (file + ".wav")).is_file():
            raise FileNotFoundError(file)
    for part in PARTS:
        samples(part)


@lru_cache(None)
def samples(part):
    candidates = []
    src = ROOT / PARTS[part][0]
    for f in sorted(src.glob("*.wav")):
        match = PITCH.search(f.stem)
        if not match:
            continue
        octave = int(match[3]) + (1 if part in ("harp", "keys") else 2)
        midi = 12 * octave + SCALE[match[1]] + int(bool(match[2]))
        layer = re.search(r"_v(\d)", f.stem)
        value = int(layer[1]) if layer else (1 if "_pp" in f.stem else 2)
        candidates.append((midi, value, f))
    if not candidates:
        raise FileNotFoundError(src)
    return candidates


def norm(a):
    return float(np.sqrt(np.mean(a*a)))


def color(a, freq, kind="lowpass", order=2):
    return signal.sosfilt(signal.butter(order, freq, kind, fs=SR, output="sos"), a, axis=0).astype("f4")


def fade(a, attack, tail):
    n = min(len(a)//2, round(attack*SR))
    if n:
        a[:n] *= .5-.5*np.cos(np.linspace(0, np.pi, n))
    n = min(len(a), round(tail*SR))
    if n:
        a[-n:] *= .5+.5*np.cos(np.linspace(0, np.pi, n))
    return a


@lru_cache(210)
def read(f, struck):
    with sf.SoundFile(f) as inp:
        sr = inp.samplerate
        a = inp.read(sr*7, dtype="float32", always_2d=True).mean(axis=1)
    if sr != SR:
        a = signal.resample_poly(a, SR, sr).astype("f4")
    a = color(a, 38, "highpass")
    # Preserve the natural attack, cutting only the varying space before it.
    region = a[:round(SR*1.1)]
    lead = int(np.argmax(np.abs(region) > np.max(np.abs(region)) * (.033 if struck else .134)))
    a = a[max(0, lead-round(SR*(.007 if struck else .046))):]
    rms = norm(a[:round(SR*(.18 if struck else .78))])
    return a / max(rms, np.max(np.abs(a))/13, .00002)


def stretch(src, rate, duration):
    t = np.arange(min(round(duration*SR), int((len(src)-1)/rate)), dtype=np.float32)*rate
    j = t.astype("i4")
    return src[j]+(src[j+1]-src[j])*(t-j.astype("f4"))


def note(part, key, seconds, layer=None, rr=0, cents=0.):
    folder, default, pan, release = PARTS[part]
    aim = layer or default
    def cost(row):
        return abs(row[0]-key)*1.8+abs(row[1]-aim)
    midi, value, _ = min(samples(part), key=cost)
    paths = [f for k, v, f in samples(part) if k == midi and v == value]
    struck = part in SHORT or part in PLUCKED
    a = read(paths[rr % len(paths)], struck)
    out = stretch(a, 2**((key-midi+cents/100)/12), max(.07, seconds)+release)
    if not struck:
        # Shape the bow/air pressure into the phrase rather than cutting
        # successive sustained notes at a hard MIDI boundary.
        n = min(len(out), int(SR*.95))
        out /= max(.58, norm(out[:n]))
        out *= np.interp(np.arange(len(out)), [0, .37*len(out), .82*len(out), len(out)],
                         [.84, 1.05, .95, .70]).astype("f4")
    return fade(out, .002 if struck else min(seconds*.15, .038), release)


def strike(name, rate=1., length=1., reverse=False):
    a = read(ROOT/"Percussion"/(HITS[name]+".wav"), True)
    out = stretch(a, rate, length)
    fade(out, .0007, min(length*.48, .36))
    return out[::-1] if reverse else out


def hall(a, wet, decay, loop, seed):
    """Early stage reflections and a diffuse, decorrelated hall release."""
    rng = np.random.default_rng(seed)
    t = np.arange(round(SR*decay*1.25))/SR
    m = a.mean(axis=1)
    out = a.copy()
    for side in range(2):
        r = rng.normal(0, 1, len(t))*np.exp(-6.9*t/decay)*np.clip((t-.019)/.078, 0, 1)
        for pos, power in [(28, 18), (44, -13), (62, 10), (89, -9), (123, 8)]:
            k = round((pos+rng.uniform(-4, 4))*SR/1000)
            if k < len(r):
                r[k] += power
        r /= np.linalg.norm(r)
        tail = signal.oaconvolve(m, r.astype("f4"))
        tail = color(color(tail, 138, "highpass"), 5530)
        if loop:
            tail[:len(r)-1] += tail[len(m):]
        out[:, side] += tail[:len(m)] * wet
    return out


class Score:
    def __init__(self, seconds, seed, loop=True, tempo=60):
        self.a = np.zeros((round(seconds*SR), 2), dtype="f4")
        self.step = 60./tempo
        self.rng = np.random.default_rng(seed)
        self.loop = loop
        self.seed = seed
        self.rr = 0

    def add(self, sec, wave, gain, pan=0.):
        i = round(sec*SR)
        if self.loop:
            i %= len(self.a)
        if i < 0:
            wave, i = wave[-i:], 0
        if not len(wave) or i >= len(self.a):
            return
        l = min(len(wave), len(self.a)-i)
        for ch, amp in enumerate((math.sqrt(1-pan), math.sqrt(1+pan))):
            self.a[i:i+l, ch] += wave[:l]*(amp*gain)
            if self.loop and l < len(wave):
                self.a[:len(wave)-l, ch] += wave[l:]*(amp*gain)

    def play(self, at, part, key, beats, strength, *, pan=None, layer=None):
        self.rr += 1
        rng = self.rng
        if pan is None:
            pan = PARTS[part][2]
        lead = .007 if part in SHORT|PLUCKED else .057
        sec = at*self.step + rng.normal(0, .009) - lead
        wave = note(part, key, self.step*beats, layer, self.rr, rng.uniform(-3.8, 3.8))
        self.add(sec, wave, strength*rng.uniform(.96, 1.04), pan)

    def hit(self, at, name, strength, rate=1., length=1., pan=0., reverse=False):
        wave = strike(name, rate*self.rng.uniform(.984, 1.016), length, reverse)
        sec = at*self.step + self.rng.uniform(-.007, .007)
        self.add(sec-(len(wave)/SR if reverse else 0), wave, strength, pan)

    def mix(self, wet=.35, decay=1.95, cut=15000):
        out = hall(self.a, wet, decay, self.loop, self.seed) if wet else self.a
        out = color(color(out, 37, "highpass"), cut)
        if not self.loop:
            for channel in out.T:
                fade(channel, .002, min(.32, len(channel)/SR*.14))
        return out
