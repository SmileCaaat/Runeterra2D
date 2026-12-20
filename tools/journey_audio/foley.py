"""Hand-built cues. The cloth, paper, air and birds are procedural."""
import numpy as np

from ensemble import Score, SR, color, fade, norm

FX = ("hover", "click", "page", "shut", "pin", "step", "arrive", "join", "seat",
      "promote", "funds", "stamp", "alert", "deny", "bell", "march", "return")


def noise(s, t, duration, power, bottom, top, pan, attack=.02):
    a = s.rng.standard_normal(round(duration*SR)).astype("f4")
    a = color(color(a, bottom, "highpass"), top)
    a /= norm(a)
    s.add(t, fade(a, attack, duration*.72), power, pan)


def ring(s, t, freq, duration, level, pan, harmonics=(1., 2.012, 3.71)):
    a = np.arange(round(SR*duration))/SR
    w = sum(np.sin(2*np.pi*(freq*h)*a)*np.exp((-6-j*3.6)*a/duration)/(1+j)**1.5
            for j, h in enumerate(harmonics))
    s.add(t, fade(w, .001, duration*.08), level, pan)


def effect(name):
    n = FX.index(name)
    length = (.088, .194, .388, .333, .357, .29, 1.03, 1.65, .405,
              2.27, .82, .62, 1.20, .47, .72, .76, 1.43)[n]
    s = Score(length, 1040+n, loop=False)
    if name in ("hover", "click", "seat", "shut"):
        f = {"hover":1013, "click":635, "seat":419, "shut":277}[name]
        s.hit(.006, "wood", .47, f/718, .096)
        ring(s, .003, f, .14, 1.34, -.03, (1., 2.7, 4.14))
        noise(s, .002, .043, .25, 80, 2260, 0., .0013)
        if name != "hover":
            s.hit(.043, "skin", .23, .81, .16)
            ring(s, .027, f*1.49, .17, .57, .03)
        if name == "seat":
            s.hit(.106, "knock", .36, .86, .19)
            s.hit(.11, "coin", .069, .73, .22)
        if name == "shut":
            noise(s, .009, .23, .19, 230, 3200, .05, .03)
            s.hit(.14, "hand", .58, .86, .16)
    elif name == "page":
        for i in range(4):
            noise(s, .005+i*.052, .133, [.32,.21,.34,.17][i], 620, 7330-i*910, -.28+i*.19, .029)
        s.hit(.182, "skin", .31, .83, .12)
        s.hit(.201, "brush", .107, .75, .14)
    elif name in ("pin", "step"):
        s.hit(.011, "skin", .54, .82, .18)
        s.hit(.036, "knock", .46, .83 if name=="pin" else 1.12, .21)
        if name == "pin":
            ring(s, .018, 587.33, .30, 1.18, .08)
            ring(s, .056, 880, .27, .89, -.08)
        else:
            noise(s, .003, .18, .19, 400, 3400, -.04)
    elif name in ("join", "promote", "arrive", "return"):
        tune = {"join": [57, 64, 69, 74], "promote": [50, 57, 62, 66, 74],
                "arrive": [62, 69], "return": [59, 62, 67, 74]}[name]
        for i, key in enumerate(tune):
            t = .015 + i*(.114 if name != "promote" else .161)
            s.play(t, "harp", key, .87, .45, pan=-.23+.115*i)
            if i == len(tune)-1 or i == len(tune)-3:
                s.play(t, "bell", key+12, .88, .197)
        if name == "promote":
            s.play(.40, "horn", 62, .31, .43)
            s.play(.72, "horn", 69, .81, .48)
            s.hit(.654, "boom", .4, 1.14, 1.)
        if name in ("return", "join"):
            s.hit(.011, "skin", .28, .85, .21)
            s.hit(.021, "chime", .061, .70, .92)
    elif name == "funds":
        for i, freq in enumerate([1229., 1432., 1610., 1734.]):
            t=.02+i*.059
            s.hit(t, "coin", .11, 1.27-.09*i, .37, -.22+.12*i)
            ring(s, t, freq, .54, .93, .18-.1*i, (1., 1.94, 3.36))
        s.hit(.016, "wood", .45, .87, .16)
    elif name == "stamp":
        noise(s, .001, .15, .21, 1900, 6100, -.2)
        s.hit(.095, "hand", .74, .76, .35)
        s.hit(.113, "knock", .43, .68, .32)
        s.hit(.12, "smith", .076, .88, .32)
    elif name == "alert":
        s.hit(.01, "boom", .93, .93, .96)
        s.hit(.038, "anvil", .115, .72, .62)
        s.play(.06, "call", 50, .35, .36)
        s.play(.34, "call", 57, .49, .43)
    elif name == "deny":
        s.hit(.013, "knock", .46, .87, .136)
        s.hit(.143, "knock", .42, .68, .153)
        ring(s, .01, 294., .21, .48, 0.)
        ring(s, .14, 220., .24, .52, 0.)
    elif name == "bell":
        s.play(.03, "bell", 86, .47, .39)
        s.play(.02, "harp", 69, .38, .43)
    elif name == "march":
        for i, t in enumerate((.014, .13, .34, .427)):
            s.hit(t, "knock", .33, .78+.08*(i%2), .23, -.22+i*.13)
            s.hit(t, "skin", .43, .80, .196)
            noise(s, t+.012, .137, .127, 560, 2900, 0., .015)
        s.hit(.103, "harness", .049, 1.1, .46)
    return s.mix(.12 if length < .45 else .25, min(.95, length*.8), 12500)


def breeze():
    s = Score(41, 875)
    # A very distant forest edge. Air and isolated, variably pitched calls.
    for i in range(24):
        t = s.rng.uniform(0, 41)
        noise(s, t, s.rng.uniform(5, 13), s.rng.uniform(.1, .22), 130, 870,
              s.rng.uniform(-.77, .77), 2.6)
        noise(s, t, s.rng.uniform(1, 5), .049, 1500, 3310,
              s.rng.uniform(-.73, .73), .43)
    for start, key, pan in [(.78, 2104, .52), (8.57, 1715, -.71), (21.04, 2264, -.49),
                            (29.45, 1850, .72), (36.31, 2364, -.75)]:
        for i in range(s.rng.integers(2, 5)):
            dur = s.rng.uniform(.10, .254)
            t = np.arange(round(SR*dur))/SR
            f = key*s.rng.uniform(.78, 1.08)
            pitch = f*(1+.3*np.sin(np.pi*(t/dur-.27))-.14*t/dur+.024*np.sin(t*134))
            sound = np.sin(np.cumsum(pitch)*(np.pi*2/SR))
            s.add(start+i*.312, fade(sound, .03, .12), .21, pan)
    return s.mix(.49, 1.9, 6100)


def hearth():
    s = Score(33, 598)
    for i in range(20):
        noise(s, i*1.65, 5.17, .15, 83, 490, s.rng.uniform(-.54,.54), 1.28)
        noise(s, i*1.65, 5.27, .063, 630, 2950, s.rng.uniform(-.55,.55), 1.09)
    for _ in range(390):
        t = s.rng.uniform(0, 33)
        pan = s.rng.uniform(-.79, .09)
        noise(s, t, s.rng.uniform(.009, .062), s.rng.uniform(.05, .24),
              360, s.rng.uniform(1100, 5750), pan, .001)
        if s.rng.random() < .081:
            noise(s, t, .113, .47, 170, 2100, pan, .001)
    return s.mix(.13, .62, 9900)


def smithy():
    s = Score(39, 991)
    for i in range(25):
        noise(s, i*1.56, 5., .14, 153, 820, s.rng.uniform(-.65,.51), 1.6)
        noise(s, i*1.56, 5.34, .05, 865, 3120, s.rng.uniform(-.82,.82), 1.58)
    for t in (2.51, 3.48, 4.29, 16., 16.83, 31.14, 32.41):
        s.hit(t, "smith", .16, .73, 1.51, -.66)
        s.hit(t, "wood", .23, .71, .24, -.66)
    for t in (.65, 14., 26.78):
        for i in range(11):
            at = t+i*.304
            s.hit(at, "knock", .11+.047*np.sin(np.pi*i/11), .68, .25, .75-i*.09)
            s.hit(at+.123, "skin", .11, .86, .19, .76-i*.09)
            if i%3 == 0:
                s.hit(at, "harness", .021, .90, .7, .73-i*.08)
    return s.mix(.45, 1.65, 7480)
