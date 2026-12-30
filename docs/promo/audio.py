#!/usr/bin/env python3
"""Synthesize the 15s soundtrack for the opi 9:16 promo -> audio.wav (48 kHz stereo)."""
import os

import numpy as np
from scipy import signal
from scipy.io import wavfile

HERE = os.path.dirname(os.path.abspath(__file__))
SR = 48000
DUR = 15.0
N = int(SR * DUR)
rng = np.random.default_rng(7)
L = np.zeros(N)
R = np.zeros(N)


def add(t0, sig, gain=1.0, pan=0.0):
    i0 = int(round(t0 * SR))
    if i0 >= N or i0 + len(sig) <= 0:
        return
    m = min(len(sig), N - i0)
    a = (pan + 1) * np.pi / 4
    L[i0:i0 + m] += sig[:m] * gain * np.cos(a) * 1.4142
    R[i0:i0 + m] += sig[:m] * gain * np.sin(a) * 1.4142


def tt(d):
    return np.arange(int(d * SR)) / SR


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def smooth(x):
    x = np.clip(x, 0, 1)
    return x * x * (3 - 2 * x)


# ---------- instruments ----------
def pad_note(f, dur):
    t = tt(dur)
    env = smooth(t / 1.1) * smooth((dur - t) / 1.1)
    sig = np.zeros_like(t)
    for det, ph in ((0.997, 0.3), (1.003, 1.9)):
        sig += np.sin(2 * np.pi * f * det * t + ph)
        sig += 0.28 * np.sin(2 * np.pi * 2 * f * det * t + ph * 1.7)
    return sig * env / 4.5


def bass_note(f, dur):
    t = tt(dur)
    env = smooth(t / 0.04) * smooth((dur - t) / 0.4)
    return (np.sin(2 * np.pi * f * t) + 0.22 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t * 4)) * env


def pluck(f, dur=0.55):
    t = tt(dur)
    env = np.minimum(1, t / 0.004) * np.exp(-t * 7.0)
    sig = np.sin(2 * np.pi * f * t)
    sig += 0.38 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t * 10)
    sig += 0.12 * np.sin(2 * np.pi * 3 * f * t) * np.exp(-t * 16)
    return sig * env


def bell(f, dur=1.4):
    t = tt(dur)
    env = np.minimum(1, t / 0.003) * np.exp(-t * 3.4)
    sig = np.sin(2 * np.pi * f * t) + 0.45 * np.sin(2 * np.pi * 2.76 * f * t) * np.exp(-t * 6.5)
    sig += 0.2 * np.sin(2 * np.pi * 5.4 * f * t) * np.exp(-t * 9)
    return sig * env


def kick():
    t = tt(0.42)
    f = 46 + 78 * np.exp(-t * 28)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-t * 10) * np.minimum(1, t / 0.003)


def hat():
    n = int(0.06 * SR)
    x = rng.standard_normal(n)
    sos = signal.butter(4, 7000, "hp", fs=SR, output="sos")
    x = signal.sosfilt(sos, x)
    t = np.arange(n) / SR
    return x * np.exp(-t * 75) * 0.5


def click(f=1700, bright=1.0):
    n = int(0.035 * SR)
    t = np.arange(n) / SR
    x = rng.standard_normal(n)
    sos = signal.butter(2, [min(f * 0.7, 8000), min(f * 2.2, 14000)], "bp", fs=SR, output="sos")
    x = signal.sosfilt(sos, x) * np.exp(-t * 190)
    tone = np.sin(2 * np.pi * f * t) * np.exp(-t * 210) * 0.55 * bright
    return x * 0.6 + tone


def pop(f0=420, f1=760, dur=0.16):
    t = tt(dur)
    f = f0 + (f1 - f0) * np.minimum(1, t / 0.05)
    ph = 2 * np.pi * np.cumsum(f) / SR
    return np.sin(ph) * np.exp(-t * 32) * np.minimum(1, t / 0.003)


def whoosh(dur=0.5, lo=500, hi=3600):
    n = int(dur * SR)
    x = rng.standard_normal(n)
    z = signal.sosfilt(signal.butter(2, [lo, hi], "bp", fs=SR, output="sos"), x)
    t = np.arange(n) / SR
    env = np.sin(np.pi * (t / dur)) ** 1.6
    return z * env * 0.5


def blip(f=1040, dur=0.22):
    t = tt(dur)
    return np.sin(2 * np.pi * f * t) * np.exp(-t * 22) * np.minimum(1, t / 0.004)


def add_pluck(t0, f, gain=0.09, pan=0.0, dur=0.55):
    add(t0, pluck(f, dur), gain, pan)
    add(t0 + 0.375, pluck(f, dur), gain * 0.34, -pan)
    add(t0 + 0.75, pluck(f, dur), gain * 0.12, pan)


# ---------- arrangement ----------
CHORDS = [
    (0.00, 3.75, 48, [60, 64, 67, 71, 74]),   # Cmaj9
    (3.75, 7.50, 45, [57, 60, 64, 67, 71]),   # Am9
    (7.50, 10.00, 41, [53, 57, 60, 64, 67]),  # Fmaj9
    (10.00, 11.25, 43, [55, 59, 62, 64, 69]), # G6/9
    (11.25, 15.00, 48, [60, 64, 67, 71, 74]), # Cmaj9
]

for a, b, root, notes in CHORDS:
    dur = b - a + 1.0
    for i, m in enumerate(notes):
        add(a, pad_note(hz(m), dur), 0.028, pan=(-0.5 + i * 0.25))
    add(a, bass_note(hz(root - 12), min(b - a + 0.2, 3.9)), 0.065, 0.0)
    add(a, bass_note(hz(root), min(b - a, 2.4)), 0.022, 0.0)

PATTERN = [0, 2, 4, 1, 3, 2, 4, 1]
STEP = 0.3
k = 0
while k * STEP < 14.35:
    te = k * STEP
    chord = next(c for c in CHORDS if c[0] <= te < c[1])
    tones = chord[3]
    m = tones[PATTERN[k % len(PATTERN)] % len(tones)] + 12
    acc = 1.0 if k % 4 == 0 else (0.72 if k % 2 == 0 else 0.58)
    add_pluck(te, hz(m), 0.03 * acc, pan=0.32 if k % 2 else -0.32)
    k += 1

# drums: 2.40 -> 11.7, light
kt = 2.40
while kt < 11.7:
    add(kt, kick(), 0.13, 0.0)
    kt += 1.2
kt = 2.40 + 0.3
while kt < 11.7:
    add(kt, hat(), 0.024, 0.25 if int(kt / 0.3) % 2 else -0.25)
    kt += 0.6

# scene 1: header / headline / pet / chips
add(0.02, whoosh(0.7, 600, 5000), 0.16)
add(0.32, blip(hz(84), 0.35), 0.05, -0.2)
add(0.52, blip(hz(88), 0.35), 0.045, 0.2)
add(0.55, pop(340, 600, 0.16), 0.1)
for i in range(4):
    add(1.14 + i * 0.075, blip(hz(88 + i * 2), 0.1), 0.03, -0.3 + i * 0.2)

# transitions
for tr in (2.40, 6.30, 9.05, 11.80):
    add(tr, whoosh(0.5, 400, 3200), 0.12)

# scene 2: typing demo
add(2.40 + 0.24, pop(300, 480, 0.2), 0.09)
for i, dt in enumerate([0.62, 0.80, 0.98, 1.16, 1.34, 1.52]):
    add(2.40 + dt, click(1500 + (i % 3) * 160), 0.11, -0.15 + (i % 2) * 0.3)
add(2.40 + 1.58, blip(hz(79), 0.18), 0.05)
add(2.40 + 1.68, click(900, 1.3), 0.12)
add(2.40 + 1.88, blip(hz(88), 0.4), 0.09, -0.1)
add(2.40 + 1.90, blip(hz(91), 0.45), 0.08, 0.12)
for i, dt in enumerate([2.02, 2.16, 2.30, 2.44, 2.58, 2.72, 2.86]):
    add(2.40 + dt, click(1560 + (i % 3) * 170), 0.1, 0.2 - (i % 2) * 0.35)
add(2.40 + 2.90, blip(hz(81), 0.18), 0.05)
add(2.40 + 3.00, click(900, 1.3), 0.12)
add(2.40 + 3.18, pop(380, 680, 0.18), 0.11)
for j, m in enumerate((84, 88, 91)):
    add(2.40 + 3.18 + j * 0.055, bell(hz(m), 1.1), 0.075, -0.25 + j * 0.25)
add(2.40 + 3.22, pop(520, 880, 0.12), 0.05)

# scene 3: engine + six platform tiles (ascending)
add(6.30 + 0.36, pop(300, 500, 0.2), 0.1)
for i, m in enumerate((72, 74, 76, 79, 81, 84)):
    add(6.30 + 0.74 + i * 0.11, pop(420 + i * 45, 760 + i * 70, 0.14), 0.085, -0.4 + i * 0.16)
    add(6.30 + 0.74 + i * 0.11, blip(hz(m), 0.2), 0.035, -0.4 + i * 0.16)

# scene 4: three cards + privacy badges
for i, dt in enumerate((0.32, 0.64, 0.96)):
    add(9.05 + dt, pop(300 + i * 40, 500 + i * 60, 0.2), 0.09, -0.2 + i * 0.2)
for i in range(3):
    add(9.05 + 1.16 + i * 0.08, blip(hz(84 + i * 2), 0.12), 0.035, -0.25 + i * 0.25)

# scene 5: closing
add(11.80 + 0.14, pop(330, 580, 0.18), 0.1)
add(11.80 + 0.42, blip(hz(84), 0.5), 0.055, -0.15)
add(11.80 + 0.58, blip(hz(88), 0.5), 0.05, 0.15)
add(11.80 + 0.74, blip(hz(91), 0.5), 0.045, 0.0)
for i in range(4):
    add(11.80 + 0.92 + i * 0.06, blip(hz(88 + i * 2), 0.1), 0.028, -0.3 + i * 0.2)
add(11.80 + 1.16, click(1400, 0.6), 0.05)
add(11.80 + 2.02, click(1500, 0.6), 0.05)
for j, m in enumerate((84, 88, 91, 96)):
    add(13.10 + j * 0.07, bell(hz(m), 1.5), 0.075, -0.3 + j * 0.2)

# ---------- master ----------
L = signal.sosfilt(signal.butter(2, 32, "hp", fs=SR, output="sos"), L)
R = signal.sosfilt(signal.butter(2, 32, "hp", fs=SR, output="sos"), R)

t_full = np.arange(N) / SR
fade = np.minimum(1, t_full / 0.15) * np.minimum(1, (DUR - t_full) / 1.1)
fade = smooth(fade)
L *= fade
R *= fade

peak = max(np.max(np.abs(L)), np.max(np.abs(R)), 1e-9)
L = L / peak * 0.89
R = R / peak * 0.89

out = np.stack([L, R], axis=1)
wavfile.write(os.path.join(HERE, "audio.wav"), SR, (np.clip(out, -1, 1) * 32767).astype(np.int16))
rms = np.sqrt(np.mean(out ** 2))
print(f"audio.wav  peak={np.max(np.abs(out)):.3f}  rms={rms:.3f}  ({20*np.log10(rms):.1f} dBFS)")
