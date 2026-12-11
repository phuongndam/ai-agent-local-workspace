"""Background music WAV made by an algorithm (no model, no download, no copyright): chords, bass, arpeggio,
optional drums, simple reverb. Same seed = same track.

  python music.py --seconds 20 --mood calm --out bed.wav [--bpm 90] [--key A] [--seed 7]

Moods: calm (pads, slow), lofi (soft drums, warm), upbeat (drums, faster arpeggio), epic (big pads, low drums).
"""
import argparse
import pathlib

import numpy as np
import soundfile as sf

SR = 44100
NOTES = {"C": 0, "C#": 1, "D": 2, "D#": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "G#": 8, "A": 9, "A#": 10, "B": 11}
MOODS = {  # bpm, progression (scale degrees in a minor or major key), minor?, drums, arp steps per beat
    "calm":   (78,  [0, 5, 3, 4], False, False, 2),
    "lofi":   (84,  [1, 4, 0, 5], False, True, 2),
    "upbeat": (118, [0, 4, 5, 3], False, True, 4),
    "epic":   (96,  [0, 5, 2, 6], True, True, 2),
}
MAJOR, MINOR = [0, 2, 4, 5, 7, 9, 11], [0, 2, 3, 5, 7, 8, 10]


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def env(n, attack, release):
    e = np.ones(n)
    a, r = min(n, int(attack * SR)), min(n, int(release * SR))
    if a: e[:a] = np.linspace(0, 1, a)
    if r: e[-r:] *= np.linspace(1, 0, r)
    return e


def lowpass(x, cutoff):
    a = np.exp(-2 * np.pi * cutoff / SR)
    y = np.empty_like(x)
    acc = 0.0
    for i in range(len(x)):  # one-pole filter; fine for these short tracks
        acc = (1 - a) * x[i] + a * acc
        y[i] = acc
    return y


def reverb(x, mix=0.25):
    out = x.copy()
    for d, g in ((0.0297, 0.6), (0.0371, 0.55), (0.0411, 0.5), (0.0437, 0.45), (0.083, 0.35)):
        k = int(d * SR)
        y = x.copy()
        for _ in range(4):
            y = np.concatenate([np.zeros(k), y[:-k]]) * g
            out[: len(y)] += y * mix
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--seconds", type=float, required=True)
    ap.add_argument("--mood", default="calm", choices=MOODS)
    ap.add_argument("--bpm", type=float)
    ap.add_argument("--key", default="A", choices=NOTES)
    ap.add_argument("--seed", type=int, default=1)
    ap.add_argument("--out", required=True)
    a = ap.parse_args()
    rng = np.random.default_rng(a.seed)
    bpm, prog, minor, drums, arp_steps = MOODS[a.mood]
    bpm = a.bpm or bpm
    scale = MINOR if minor else MAJOR
    root = 45 + NOTES[a.key]                      # A2 = 45
    beat = 60 / bpm
    bar = 4 * beat
    n = int((a.seconds + 1.5) * SR)
    L, R = np.zeros(n), np.zeros(n)
    t_bar = int(bar * SR)
    prog = prog if a.seed % 2 else prog[::-1]

    for b in range(int(np.ceil(a.seconds / bar)) + 1):
        start = b * t_bar
        if start >= n: break
        deg = prog[b % len(prog)]
        chord = [root + 12 + scale[(deg + i) % 7] + 12 * ((deg + i) // 7) for i in (0, 2, 4, 7)]
        seg = min(t_bar + int(0.8 * SR), n - start)
        t = np.arange(seg) / SR
        pad = sum(np.sin(2 * np.pi * hz(m) * t * (1 + det)) for m in chord for det in (-0.002, 0.002)) / 8
        pad *= env(seg, 0.6 if a.mood != "upbeat" else 0.1, 0.8)
        L[start:start + seg] += pad * 0.5
        R[start:start + seg] += pad * 0.5
        bass = np.sin(2 * np.pi * hz(root + scale[deg % 7] - 12 * (scale[deg % 7] > 7)) * t) * env(seg, 0.02, 0.5) * 0.35
        L[start:start + seg] += bass
        R[start:start + seg] += bass
        steps = int(4 * arp_steps)
        for s in range(steps):
            p0 = start + int(s * t_bar / steps)
            m = chord[rng.integers(0, len(chord))] + 12
            ln = min(int(0.45 * SR), n - p0)
            if ln <= 0: continue
            tt = np.arange(ln) / SR
            pl = np.sin(2 * np.pi * hz(m) * tt) * np.exp(-tt * 7) * 0.12
            pan = 0.5 + 0.35 * np.sin(s)
            L[p0:p0 + ln] += pl * (1 - pan)
            R[p0:p0 + ln] += pl * pan
        if drums:
            for k in range(4 * (2 if a.mood == "upbeat" else 1)):
                p0 = start + int(k * t_bar / (4 * (2 if a.mood == "upbeat" else 1)))
                ln = min(int(0.25 * SR), n - p0)
                if ln <= 0: continue
                tt = np.arange(ln) / SR
                if k % 2 == 0:   # kick
                    kick = np.sin(2 * np.pi * (50 + 90 * np.exp(-tt * 30)) * tt) * np.exp(-tt * 12) * 0.6
                    L[p0:p0 + ln] += kick; R[p0:p0 + ln] += kick
                hat = rng.standard_normal(ln) * np.exp(-tt * 60) * (0.05 if a.mood == "lofi" else 0.08)
                L[p0:p0 + ln] += hat; R[p0:p0 + ln] += hat * 0.8
                if k % 4 == 2 or (a.mood == "upbeat" and k % 4 == 3):
                    sn = rng.standard_normal(ln) * np.exp(-tt * 18) * 0.18
                    L[p0:p0 + ln] += sn; R[p0:p0 + ln] += sn

    cutoff = {"calm": 3000, "lofi": 1800, "upbeat": 6000, "epic": 4000}[a.mood]
    L, R = lowpass(L, cutoff), lowpass(R, cutoff)
    L, R = reverb(L, 0.3), reverb(R, 0.3)
    st = np.stack([L, R], axis=1)[: int(a.seconds * SR)]
    st *= env(len(st), 1.0, 2.0)[:, None]
    st /= max(1e-9, np.abs(st).max()) / 0.89
    out = pathlib.Path(a.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    sf.write(str(out), st.astype(np.float32), SR, subtype="PCM_16")
    print(f"OK: {out} ({a.seconds:.1f}s, {a.mood}, {bpm:.0f} bpm, key {a.key}, seed {a.seed})")


if __name__ == "__main__":
    main()
