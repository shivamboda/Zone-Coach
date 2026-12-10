"""Synthesise the tutorial's sound effects and a quiet music bed (no samples,
so there is nothing to license).

    tools/voice_pack/.venv/Scripts/python tools/tutorial_video/gen_sfx.py
"""

import json
from pathlib import Path

import numpy as np
import soundfile as sf

HERE = Path(__file__).resolve().parent
R = 44100
rng = np.random.default_rng(7)


def env(n, a, d):
    t = np.arange(n) / R
    return np.minimum(1, t / max(a, 1e-4)) * np.exp(-t / d)


def lowpass(x, k):
    """One-pole low-pass; k in (0,1], smaller = darker. k may be an array."""
    y = np.zeros_like(x)
    k = np.broadcast_to(k, x.shape)
    acc = 0.0
    for i in range(len(x)):
        acc += k[i] * (x[i] - acc)
        y[i] = acc
    return y


def norm(x, peak=0.9):
    return (x / (np.max(np.abs(x)) + 1e-9) * peak).astype(np.float32)


def whoosh(dur=0.55):
    n = int(R * dur)
    t = np.linspace(0, 1, n)
    noise = rng.standard_normal(n)
    sweep = lowpass(noise, 0.02 + 0.35 * np.sin(np.pi * t) ** 2)
    return norm(sweep * np.sin(np.pi * t) ** 1.5, 0.7)


def pop(f0=880):
    n = int(R * 0.16)
    t = np.arange(n) / R
    f = f0 * (1 + 0.9 * np.exp(-t * 40))
    return norm(np.sin(2 * np.pi * np.cumsum(f) / R) * env(n, 0.002, 0.045), 0.6)


def click():
    n = int(R * 0.06)
    return norm(lowpass(rng.standard_normal(n), 0.5) * env(n, 0.0005, 0.008) + 0.6 * pop(1500)[:n], 0.5)


def impact():
    n = int(R * 0.9)
    t = np.arange(n) / R
    boom = np.sin(2 * np.pi * (45 + 80 * np.exp(-t * 18)) * t) * env(n, 0.003, 0.28)
    hiss = lowpass(rng.standard_normal(n), 0.15) * env(n, 0.001, 0.12)
    return norm(boom + 0.35 * hiss, 0.85)


def bed(seconds):
    """120 bpm: soft kick, off-beat hats and a slow minor pad."""
    n = int(R * seconds)
    out = np.zeros(n)
    beat = 0.5
    kick_n = int(R * 0.35)
    kt = np.arange(kick_n) / R
    kick = np.sin(2 * np.pi * (48 + 90 * np.exp(-kt * 30)) * kt) * env(kick_n, 0.002, 0.12)
    hat_n = int(R * 0.05)
    hat = np.diff(rng.standard_normal(hat_n + 1)) * env(hat_n, 0.0005, 0.012)
    b = 0
    while b * beat < seconds:
        i = int(b * beat * R)
        out[i : i + kick_n] += 0.55 * kick[: n - i]
        j = int((b + 0.5) * beat * R)
        if j < n:
            out[j : j + hat_n] += 0.12 * hat[: n - j]
        b += 1
    # pad: Am - F - C - G, 4 beats each
    chords = [[220, 261.6, 329.6], [174.6, 220, 261.6], [196, 261.6, 329.6], [196, 246.9, 293.7]]
    bar = int(R * beat * 4)
    t = np.arange(bar) / R
    shape = np.minimum(1, t / 0.6) * np.minimum(1, (bar / R - t) / 0.4)
    k = 0
    for start in range(0, n, bar):
        seg = np.zeros(bar)
        for f in chords[k % 4]:
            for det in (-0.6, 0.6):
                seg += np.sin(2 * np.pi * (f + det) * t) + 0.25 * np.sin(4 * np.pi * (f + det) * t)
        seg *= shape * 0.05
        m = min(bar, n - start)
        out[start : start + m] += seg[:m]
        k += 1
    fade = np.ones(n)
    fi, fo = int(R * 1.0), int(R * 2.5)
    fade[:fi] = np.linspace(0, 1, fi)
    fade[-fo:] = np.linspace(1, 0, fo)
    return norm(out * fade, 0.8)


def main():
    d = HERE / "public" / "sfx"
    d.mkdir(parents=True, exist_ok=True)
    for name, x in [("whoosh", whoosh()), ("pop", pop()), ("click", click()), ("impact", impact())]:
        sf.write(d / f"{name}.wav", x, R)
    duration = json.loads((HERE / "src" / "timeline.json").read_text())["duration"]
    sf.write(d / "bed.wav", bed(duration + 0.5), R)
    print("ok")


if __name__ == "__main__":
    main()
