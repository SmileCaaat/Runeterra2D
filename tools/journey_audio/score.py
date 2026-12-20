"""The Wayfarers. Six original cues and two codas, tied by the rising fifth."""
from ensemble import Score

# Six-voice open voicings. The lowest note also drives the pizzicato bass.
CHORDS = {
    "D":   (38, 45, 50, 57, 62, 66, 76),
    "D/F": (42, 50, 57, 62, 66, 69, 76),
    "Dm":  (38, 45, 50, 57, 62, 65, 76),
    "D/C": (36, 45, 50, 57, 60, 66, 74),
    "Dm/C": (36, 45, 50, 57, 62, 65, 72),
    "G":   (31, 43, 50, 59, 62, 67, 69),
    "G/B": (35, 43, 50, 55, 59, 62, 69),
    "Gm":  (31, 43, 50, 58, 62, 67, 69),
    "Gs":  (31, 43, 50, 57, 62, 67, 71),
    "A":   (33, 45, 52, 57, 61, 64, 71),
    "A7":  (33, 45, 52, 55, 61, 64, 69),
    "As":  (33, 45, 52, 57, 62, 64, 71),
    "Am":  (33, 45, 52, 57, 60, 64, 71),
    "Bm":  (35, 42, 50, 54, 59, 62, 69),
    "Bm/G": (31, 43, 54, 59, 62, 66, 71),
    "Em":  (40, 47, 52, 55, 59, 64, 74),
    "F#m": (42, 49, 54, 57, 61, 66, 76),
    "E":   (40, 47, 52, 56, 59, 64, 74),
    "F":   (41, 48, 53, 57, 60, 65, 72),
    "F/A": (33, 41, 48, 57, 60, 65, 72),
    "Bb":  (34, 41, 50, 53, 58, 62, 69),
    "C":   (36, 43, 48, 55, 60, 64, 74),
    "C/E": (40, 48, 55, 60, 64, 67, 74),
    "C/G": (31, 43, 48, 55, 60, 64, 72),
    "D7":  (38, 45, 50, 57, 60, 66, 69),
    "G/D": (38, 43, 50, 55, 59, 62, 67),
    "Bb/D": (38, 46, 50, 58, 62, 65, 69),
}


def air(s, at, part, bars, power, shift=0, span=3., gate=.94):
    """One integer per note, followed by its duration in quarter notes."""
    for bar in bars.split("|"):
        beat = 0.
        for cell in bar.split():
            pitch, beats = cell.split(":")
            length = float(beats)
            if pitch != "-":
                level = 1.08 if beat == 0 else (.83 if length <= .33 else .96)
                s.play(at+beat, part, int(pitch)+shift, length*gate, power*level)
            beat += length
        if abs(beat-span) > .001:
            raise ValueError((bar, beat, span))
        at += span


def carpet(s, start, c, beats, amount=1., high=True):
    s.play(start, "cello", c[1], beats, .32*amount)
    s.play(start+.022, "viola", c[3], beats*.97, .20*amount)
    s.play(start-.02, "violin", c[4], beats*.98, .16*amount)
    if high:
        s.play(start+.036, "violin", c[5], beats, .16*amount, pan=-.51)


THEME = ("69:.5 74:.75 76:.25 78:1.5|76:.75 74:.25 71:.5 69:1 -:.5|"
         "66:.5 69:.5 71:.5 74:1 69:.5|71:2 -:.5 69:.5|"
         "76:.75 78:.25 79:.5 78:1 76:.5|74:1.5 71:.5 69:.5 66:.5|"
         "67:.5 71:.5 74:.5 76:1 74:.5|73:1.5 -:1 69:.5")
ANSWER = ("78:1 76:.5 74:.75 71:.25 69:.5|71:1.5 67:1.5|"
          "69:.5 74:.5 76:.5 78:1 81:.5|76:2.5 -:.5|"
          "74:1 76:.5 79:1 83:.5|81:.75 78:.25 76:.5 74:1.5|"
          "71:.75 69:.25 67:.5 69:1 73:.5|74:2.5 -:.5")


def marches():
    """Across the Blue Pass · two broad pulses to a bar, four answered phrases."""
    changes = ("D G D/F G Em Bm G A | D G Bm G Em D/F G A | Bm G D A Em D/F G D | "
               "Bm F#m G D/F Em Bm G As | D G Bm G Em D/F G A | Bm G D A Em D/F A D")
    s = Score(96, 910, tempo=90)
    for i, name in enumerate(changes.replace("|", "").split()):
        c = CHORDS[name]
        t = i*3
        section, n = divmod(i, 8)
        energy = [.69, .9, 1., .76, 1., .81][section]
        if section == 0 and n < 4:
            energy *= .83
        if i >= 46:
            energy *= .68
        carpet(s, t, c, 3.03, energy, section in (2, 4, 5))
        s.play(t, "bass", c[0], 1.28, .64*energy)
        if section in (1, 2, 4, 5):
            s.play(t+1.5, "pizz", c[2], .56, .34*energy)
            s.hit(t, "hand", .25*energy, .76, pan=.18)
            s.hit(t+1.5, "skin", .19*energy, .79, pan=.27)
            if n in (2, 6):
                s.hit(t+2.5, "rim", .10, 1.12, pan=.32)
            if section in (2, 4):
                s.hit(t+1.49, "brush", .053, pan=-.45)
                s.hit(t+2.48, "brush", .038, .93, pan=-.43)
                s.play(t+1., "pluck", c[4], .28, .23)
                s.play(t+2., "snap", c[5], .36, .18)
        # Octaves left open for a flute pickup in the first and fourth phrases.
        order = [[1, 2, 3, 4, 5, 3], [2, 3, 5, 4, 3, 2], [1, 3, 4, 5, 6, 5], [2, 4, 5, 6, 4, 3]][n%4]
        for j, v in enumerate(order):
            if j in (2, 5) and section in (2, 4):
                continue
            if i == 47 and j > 2:
                continue
            vol = [.42, .28, .35, .38, .31, .27][j]
            s.play(t+j*.5, "harp", c[v], 1.3, vol*(1.12 if section in (0, 3) else .77))
        if n == 0 and section in (1, 2, 4):
            s.hit(t, "shimmer", .13, .82, 2.4, .35, True)
            s.hit(t, "boom", .25, 1., 1.7)
        if i in (0, 4, 11, 16, 23, 32, 42, 47):
            s.play(t+.01, "bell", c[4]+24, 1.7, .105)
    air(s, 0, "pipe", " -:1 69:.5 74:1 76:.5|79:1.5 78:.75 76:.25 74:.5|74:2.5 -:.5| -:3", .46)
    air(s, 12, "reed", "71:1 67:.5 64:1 66:.5|62:2 59:1|62:1.5 64:1 67:.5|69:2 -:1", .45)
    air(s, 24, "flute", THEME, .56)
    air(s, 48, "reed", ANSWER, .51, -12)
    air(s, 48, "violin", ANSWER, .32)
    air(s, 72, "horn", "62:2 59:1|57:2.5 -:.5|59:1.5 62:1.5|66:2 -:1|"
        "67:1 66:.5 64:1 62:.5|59:1.5 54:1.5|55:1.5 59:1.5|57:2.5 -:.5", .39)
    air(s, 96, "violin", THEME, .47)
    air(s, 96, "reed", THEME, .33, -12)
    air(s, 120, "pipe", ANSWER, .51)
    return s.mix(.44, 2.55, 13200)


def fireside():
    """Letters by Lamplight · soft upright, low clarinet, muted colors."""
    chords = ("G D/F Em Bm G D/F Em As Bm G D As Em Bm G A "
              "D G Bm A G D/F Em A G D/F Bm F#m Em G As D").split()
    s = Score(32*4*60/76, 222, tempo=76)
    for i, name in enumerate(chords):
        c = CHORDS[name]
        t = 4*i
        if i < 16 or i > 23:
            s.play(t, "keys", c[0]+12, 3.7, .43)
            s.play(t+.018, "keys", c[2]+12, 3.3, .19)
        else:
            s.play(t, "bass", c[0], 1.7, .44)
            s.play(t+2, "pizz", c[1], .82, .24)
        s.play(t, "cello", c[0]+12, 4.09, .23)
        if i%8 not in [3, 7]:
            s.play(t, "viola", c[3], 4.04, .125)
        if 8 <= i < 24:
            s.play(t+.10, "violin", c[4]+12, 3.88, .083)
        pattern = [(0., 3), (.75, 4), (1., 5), (1.5, 6), (3., 5), (3.5, 4)]
        if i%2:
            pattern = [(.03, 4), (.08, 5), (1., 3), (2., 5), (2.5, 4), (3., 3)]
        for n, (dt, j) in enumerate(pattern):
            if i%8 == 7 and dt > 2:
                continue
            if i in (8, 10, 12, 24, 30) and n > 3:
                continue
            s.play(t+dt, "harp" if i%4 < 2 else "keys", c[j], 1.45, .26 if n < 2 else .18)
        if i%8 in (1, 5):
            s.hit(t+.42, "hand", .051, .67, 1.2, .44)
    air(s, 0, "reed", "-:2 59:1 62:1|66:2 64:.5 62:.5 59:1|55:3 59:1|54:2 -:2|"
        "55:1.5 57:.5 59:1 62:1|64:.75 66:.25 62:2 57:1|59:1.5 62:.5 64:2|62:3 -:1", .38, span=4.)
    air(s, 32, "pipe", "-:2.5 66:.5 69:1|71:2.5 67:.5 69:1|74:2 71:1 69:1|69:3 -:1|"
        "67:2 64:1 67:1|66:2 62:2|59:1 62:1 67:1 71:1|69:2.5 -:1.5", .29, span=4.)
    air(s, 64, "reed", "57:.5 62:1.5 64:.5 66:1.5|64:1 62:1 59:1 55:1|54:1 57:1 59:1 62:1|"
        "61:2.5 -:1.5|62:1 67:1 62:1.5 59:.5|57:2 54:1.5 57:.5|55:1 59:1 62:1 64:1|61:3 -:1", .355, span=4.)
    air(s, 96, "cello", "55:2 59:2|57:2 54:1 52:1|50:2 54:1 57:1|61:3 -:1|"
        "59:1 55:1 52:2|50:2 55:2|57:2.5 52:.5 57:1|50:3 -:1", .32, span=4.)
    return s.mix(.40, 1.74, 11200)


def plaza():
    """Brass Weathercocks · a little market dance in three."""
    chords = ("G C G D G Em Am D7 G D/F Em G/B C G/B D G "
              "Em Bm C G Am Em C D G C G D G Em Am D7 C G/B D G").split()
    s = Score(60, 53, tempo=108)
    for i, name in enumerate(chords):
        c, t = CHORDS[name], 3*i
        s.play(t, "bass", c[0], .94, .53)
        s.play(t+.02, "pizz", c[1], .68, .38)
        for j in (1., 2.):
            s.play(t+j, "pluck", c[3], .28, .26)
            s.play(t+j+.02, "snap", c[5], .39, .29 if j == 1 else .23)
        if i%4 == 3:
            s.play(t+2.5, "pizz", c[2], .34, .24)
        if i < 16 or i >= 24:
            s.hit(t, "hand", .23, .89)
            s.hit(t+1, "brush", .082, pan=-.28)
            if i%2:
                s.hit(t+2.5, "skin", .15, 1.18)
            if i in (7, 15, 31):
                s.hit(t+2.5, "tamb", .115, pan=.36)
            for j in range(6):
                if j == 4 and i%2 == 0:
                    continue
                s.play(t+j*.5, "harp", c[[2, 3, 5, 4, 3, 4][j]], .73, .153+.045*(j%3 == 0))
        if 8 <= i < 24 or i > 27:
            carpet(s, t, c, 2.96, .59, False)
        if i in (0, 8, 24, 32):
            s.play(t, "bell", c[4]+24, .91, .096)
            s.hit(t, "chime", .055, .95, 2.)
    tune = ("62:.5 67:.75 69:.25 71:1 74:.5|72:1 71:.5 69:.5 67:1|71:.5 74:1 76:.5 74:.5 71:.5|"
            "69:2 -:.5 62:.5|67:1.5 71:1 74:.5|76:1 74:.5 71:1 67:.5|69:.75 71:.25 72:.5 76:1 72:.5|69:2.5 -:.5")
    air(s, 0, "reed", tune, .43, gate=.80)
    air(s, 24, "flute", "79:1 78:.5 76:.5 74:1|76:.5 74:1 69:.5 66:1|67:1.5 71:1 76:.5|"
        "74:1 71:.5 69:.5 67:.5 -:.5|72:1 76:1 79:1|78:.5 79:.5 74:1 71:1|69:1 74:.5 72:.5 69:1|67:2 -:1", .46, gate=.87)
    air(s, 48, "oboe", "71:1.5 67:1 64:.5|66:.5 69:.5 71:2|72:1 76:1 72:.5 71:.5|"
        "67:2 -:1|69:1 72:.5 71:.5 69:1|67:1 71:1.5 67:.5|64:.75 67:.25 72:1 76:.5 74:.5|69:2.5 -:.5", .40)
    air(s, 72, "pipe", tune, .47, gate=.85)
    air(s, 72, "reed", tune, .24, -12, gate=.85)
    air(s, 96, "violin", "76:1 79:1 76:1|74:.5 71:.5 67:1 71:1|69:1 74:1 78:1|79:2.5 -:.5", .51)
    return s.mix(.36, 1.85)


def steel(duel):
    """Hold the Crossing / The West Gate · short encounters get the theme immediately."""
    route = ("Dm Bb F C Dm Gm Bb A Bb C Dm Dm/C Bb Gm As A "
             "Dm C Bb F/A Gm Dm Bb A Dm Bb F C Dm Gm Bb A Bb Gm Dm C Bb Gm A Dm")
    arena = ("Dm Bb/D G/D Dm Gm F/A Bb A F C Dm Bb Gm Dm As A "
             "Bb Gm Dm F/A C Gm Bb A Dm Bb/D G/D Dm Gm F/A Bb A Bb Gm Dm C Bb Gm A Dm")
    tempo = 124 if duel else 136
    s = Score(40*4*60/tempo, 250 if duel else 128, tempo=tempo)
    for i, name in enumerate((arena if duel else route).split()):
        c, t = CHORDS[name], 4*i
        energy = [.98, .82, .61, 1.1, .91][i//8]
        if 16 <= i < 20:
            energy *= .63
        # Groups of 3+3+2 below a square pulse, opening to a half-time bridge.
        for j in range(8):
            strong = j in (0, 3, 6)
            if i%4 == 3 and j == 7:
                continue
            if i in (16, 17, 18, 19) and not strong:
                continue
            low = [0, 1, 2, 0, 1, 2, 0, 2][j]
            s.play(t+j*.5, "saw", c[low]+(12 if c[low] < 36 else 0), .37, (.53 if strong else .28)*energy)
            if strong:
                s.play(t+j*.5+.01, "bow", c[4], .38, .35*energy)
                s.play(t+j*.5, "bow", c[5], .34, .23*energy, pan=-.08)
                s.hit(t+j*.5, "hand", .33*energy, .83 if j == 0 else .95, pan=.28)
            elif i%8 >= 4:
                s.play(t+j*.5, "bow", c[3]+12, .34, .20*energy)
        s.play(t, "deep", c[0], 3.98, .36*energy)
        if i//8 in (1, 4):
            carpet(s, t, c, 3.89, .96)
        if i < 8 or i >= 24:
            s.play(t, "brass", c[1], 1.36, .35, layer=3)
            s.play(t+1.5, "call", c[2], .68, .34)
            s.play(t+3., "call", c[3], .66, .27)
        if i%8 in (6, 7):
            s.play(t, "tremolo", c[5]+12, 3.93, .19)
        s.hit(t, "big" if i%2 == 0 else "boom", .90*energy, .94, 1.8)
        s.hit(t+2.5, "boom", .61*energy, 1.12, 1.2)
        if not 16 <= i < 20:
            s.hit(t+2, "snare", .21*energy, .75, .81, -.25)
            s.hit(t+3.5, "rim", .19, 1.27, .5, .39)
        if i%4 == 3:
            for j in range(4):
                s.hit(t+3+j*.25, "side", (.12+j*.035)*energy, .81+.015*j, .49, -.22)
        if i in (0, 4, 8, 16, 24, 28, 32):
            s.hit(t, "cym", .29 if i in (0, 24) else .16, .83, 3., -.22)
            s.hit(t, "boom", .53, .86, 2.)
        if i%8 == 0 and i != 0:
            s.hit(t, "shimmer", .20, .83, 1.68, .39, True)
    charge = ("57:.5 62:.75 64:.25 65:1.5 62:1|65:.5 69:1 67:.5 65:1 62:.5 -:.5|"
              "60:.5 65:1 67:.5 69:1 72:1|67:2 64:.5 62:.5 60:.5 -:.5|"
              "57:.5 62:.75 64:.25 65:1.5 69:1|70:1 69:.5 67:1.5 62:1|"
              "65:.5 62:1 65:.5 70:1 69:1|64:.5 61:.5 57:2 -:1")
    summons = ("62:1.5 57:.5 62:1 65:1|70:1.5 65:.5 62:1 -:1|"
               "62:1 67:1 71:1.5 69:.5|65:1 64:.5 62:1.5 -:1|"
               "67:.5 62:.5 58:1 62:1 67:1|65:.75 67:.25 69:2 65:1|"
               "62:1 65:.5 67:.5 70:1 69:1|64:.5 61:.5 57:2 -:1")
    theme = summons if duel else charge
    air(s, 0, "horn", theme, .63, span=4.)
    air(s, 0, "violin", theme, .34, 12, 4.)
    air(s, 32, "violin", "77:1.5 74:.5 70:1 74:1|76:1 79:1 76:1 72:1|74:3 76:1|"
        "77:2.5 76:.5 74:1|70:1 74:1 77:1 81:1|79:2 77:1 74:1|76:1.5 74:.5 69:1 74:1|73:3 -:1", .61, span=4.)
    air(s, 64, "cello", "50:1 53:1 57:2|55:1.5 52:.5 48:1 -:1|50:1 53:1 58:2|57:3 -:1|"
        "55:1 58:1 62:2|65:1.5 62:.5 57:2|58:1.5 62:.5 65:2|64:1 61:1 57:2", .66, span=4.)
    air(s, 96, "horn", theme, .56, span=4.)
    air(s, 96, "trumpet", theme, .33, 0, 4.)
    air(s, 96, "violin", theme, .38, 12, 4.)
    air(s, 128, "violin", "74:1.5 77:.5 81:1 82:1|79:1 77:.5 74:.5 70:2|"
        "69:1 74:.5 76:.5 77:1 81:1|79:1 76:1 72:1 67:1|70:1 74:.5 77:1.5 74:1|"
        "70:1.5 67:.5 70:1 74:1|73:1.5 69:.5 64:1 69:1|74:3 -:1", .51, span=4.)
    return s.mix(.39, 2.45, 12600)


def crossing():
    return steel(False)


def challenge():
    return steel(True)


def courtyard():
    """Sparring by Noon · room in the midrange for attack and cast sounds."""
    s = Score(64, 675, tempo=120)
    for i, name in enumerate(("Dm G Dm G F C G A Dm G Dm G Bb C As A "
                              "F C Dm F/A Gm Dm Bb C Dm G Dm G F C As A").split()):
        c, t = CHORDS[name], 4*i
        for j in range(8):
            k = [1, 3, 2, 4, 2, 1, 3, 4][j]
            s.play(t+j*.5, "pizz" if j%2 == 0 else "pluck", c[k], .38, .32 if j%2 == 0 else .17)
        s.hit(t, "hand", .46, .67)
        s.hit(t+2.5, "hand", .28, .86)
        s.hit(t+2., "skin", .20, .73)
        if i%2 == 1:
            s.hit(t+3.5, "wood", .09, .85)
        s.play(t, "bass", c[0], 2., .53)
        if i >= 8:
            carpet(s, t, c, 3.96, .74)
        if i%4 == 0:
            s.play(t, "horn", c[2], 2.5, .25)
            s.play(t+3., "horn", c[3], 1., .26)
        if 8 <= i < 16 or i >= 24:
            s.hit(t, "boom", .38, .95, 1.2)
            s.play(t+1.5, "bow", c[4], .36, .25)
            s.play(t+3., "bow", c[5], .39, .25)
    air(s, 32, "reed", "57:.5 62:1 64:.5 65:1 69:1|67:2 62:1 59:1|57:1 62:2 -:1|"
        "55:1 59:1 62:1 67:1|65:2 62:1 58:1|60:1 64:1 67:2|69:2 64:1 62:1|61:3 -:1", .36, span=4.)
    air(s, 64, "violin", "69:2 72:2|76:2 72:1 67:1|69:1 74:1 77:2|76:2 72:1 69:1|"
        "70:1.5 69:.5 67:1 62:1|65:1 69:2 74:1|70:2 65:1 62:1|64:3 -:1", .36, span=4.)
    return s.mix(.32, 1.83)


def victory():
    s = Score(6.25, 86, loop=False)
    for j, (t, key, length) in enumerate([(.05, 57, .22), (.32, 62, .32), (.71, 64, .24),
                                          (.995, 66, .47), (1.50, 69, 1.70)]):
        s.play(t, "horn", key, length, .57)
        s.play(t, "violin", key+12, length, .36)
        if j != 2:
            s.play(t, "bell", key+24, 1.3, .103)
    for t, name, length in [(.07, "G", .62), (.71, "As", .74), (1.50, "D", 2.6)]:
        c = CHORDS[name]
        carpet(s, t, c, length, 1.05)
        s.play(t, "deep", c[0], length, .44)
        for j, k in enumerate(c[1:]):
            s.play(t+j*.047, "harp", k, 1.6, .28)
    s.hit(.04, "boom", .78, 1.08)
    s.hit(1.51, "cym", .21, .92, 3.9)
    s.hit(1.51, "big", .74, .91, 2.)
    return s.mix(.47, 2.73)


def homeward():
    s = Score(6.8, 102, loop=False)
    carpet(s, .05, CHORDS["Bb"], 1.93, .93)
    carpet(s, 2., CHORDS["Dm"], 2.4, .81, False)
    for t, key, length in [(.07, 65, .64), (.75, 62, .47), (1.3, 58, .65), (2.01, 57, 1.93)]:
        s.play(t, "reed", key, length, .51)
        s.play(t, "keys", key-12, 2., .44)
    s.hit(.06, "boom", .55, .72, 2.7)
    return s.mix(.5, 2.92)
