"""Offline master. WAVs are retained only in the selected scratch directory."""
from pathlib import Path
import argparse
import subprocess

import numpy as np
import soundfile as sf

import ensemble
from ensemble import SR, norm
import score
import foley


PIECES = ('marches', 'plaza', 'fireside', 'crossing', 'challenge', 'courtyard', 'victory', 'homeward')
BEDS = ('breeze', 'hearth', 'smithy')


def master(folder, name, raw, song):
    # Shave only the tallest orchestral peaks before conversion to Vorbis.
    # One-shots are calibrated separately so a short hover never masks a chord.
    peak = np.max(np.abs(raw))
    if not np.isfinite(peak) or peak == 0.:
        raise ValueError(name)
    scale = .132/norm(raw) if song else min(.535/peak, .078/norm(raw))
    a = .86*np.tanh(raw*(scale/.86))
    tmp = folder/(name + ".wav")
    sf.write(tmp, a, SR, subtype="PCM_24")
    subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-i", str(tmp),
                    "-c:a", "libvorbis", "-q:a", "6", "-fflags", "+bitexact", "-flags:a", "+bitexact",
                    str(folder/(name + ".ogg"))], check=True)
    print(f"{name:18} {len(a)/SR:8.2f}s   rms {20*np.log10(norm(a)):5.1f}dB   peak {20*np.log10(abs(a).max()):5.1f}dB")


def main():
    cli = argparse.ArgumentParser()
    cli.add_argument("--library", type=Path, required=True)
    cli.add_argument("--output", type=Path, required=True)
    cli.add_argument("cues", nargs="*")
    args = cli.parse_args()
    args.output.mkdir(parents=True, exist_ok=True)
    ensemble.setup(args.library)
    for name in args.cues or (*PIECES, *BEDS, *foley.FX):
        if name in PIECES:
            master(args.output, name, getattr(score, name)(), True)
        elif name in BEDS:
            master(args.output, name, getattr(foley, name)(), True)
        else:
            master(args.output, name, foley.effect(name), False)


if __name__ == "__main__":
    main()
