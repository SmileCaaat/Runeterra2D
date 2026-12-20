"""Synthesize the two short cues needed by the combat project from scratch."""
from pathlib import Path
from math import exp, pi, sin, tanh
from random import Random
from struct import pack
import wave

folder = Path(__file__).resolve().parents[2] / "assets/audio/combat"
rate = 44100
tau = 2.0 * pi


def fall(t, a, d):
    return (1.0 - exp(-t / a)) * exp(-t / d) if t > 0 else 0.0


def render(name, length, hit, peak):
    rng = Random(74891)
    frames = []
    filtered = 0.0
    for i in range(round(rate * length)):
        t = i / rate
        raw = rng.uniform(-1.0, 1.0)
        filtered += 0.19 * (raw - filtered)
        if hit:
            # Dented plate, a second latch, then a suspended metal ring.
            pulse = 0.60 * sin(tau * (94 * t + 2.9 * (1 - exp(-t*62)))) * fall(t, .0006, .036)
            crack = (.68*filtered + .23*raw) * (fall(t, .0005, .034)+.73*fall(t-.037, .0003, .027))
            modes = [(307, .22, .11), (569, .21, .21), (922, .17, .114), (1519, .12, .176),
                     (1748, .12, .097), (2138, .086, .138), (3551, .09, .063), (4609, .05, .04)]
            bell = sum(w * sin(tau*f*t) * (fall(t, .0015, d) + .38*fall(t-.037, .001, d*.5))
                       for f, w, d in modes)
            sample = tanh(1.55 * (pulse + crack + bell))
        else:
            # A rising, wind-blown chord with a soft splash on the third note.
            sample = .44 * filtered * fall(t, .052, .159)
            for delay, f, gain in [(0., 392, .28), (.074, 587.33, .26), (.142, 783.99, .24),
                                   (.225, 987.77, .18), (.301, 1174.66, .14)]:
                u = max(t - delay, 0.0)
                phase = tau * (f*u - .62*(1-exp(-u*37)))
                sample += gain*(sin(phase)+.26*sin(2.002*phase)+.11*sin(3.03*phase))*fall(u, .009, .23)
            sample += .06*sin(tau*(170*t+540*t*t))*fall(t, .054, .1)
        frames.append(sample * min(1.,(length-t)/.12))
    for delay, amount in ((.053, .13), (.079, .085), (.118, .061)):
        shift = round(rate * delay)
        for i in range(shift, len(frames)):
            frames[i] += amount * frames[i-shift]
    gain = peak * 32767. / max(map(abs, frames))
    with wave.open(str(folder / name), 'wb') as w:
        w.setparams((1, 2, rate, 0, 'NONE', 'not compressed'))
        w.writeframes(b"".join(pack("<h", round(f * gain)) for f in frames))


if __name__ == "__main__":
    folder.mkdir(parents=True, exist_ok=True)
    render("plate_fracture.wav", .94, True, .765)
    render("river_blessing.wav", 1.75, False, .59)
