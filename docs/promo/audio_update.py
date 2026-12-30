#!/usr/bin/env python3
"""Synthesize the 32s soundtrack for the 9:16 v1.31.21 update video (stdlib only)."""
import math
import os
import wave
from array import array

HERE = os.path.dirname(os.path.abspath(__file__))
SR = 48000
DUR = 32.0
N = int(SR * DUR)
TBL_N = 4096
MASK = TBL_N - 1
TBL = [math.sin(2 * math.pi * i / TBL_N) for i in range(TBL_N)]
L = array("f", [0.0]) * N
R = array("f", [0.0]) * N
SEED = [123456789]


def rnd():
    SEED[0] = (1103515245 * SEED[0] + 12345) & 0x7fffffff
    return SEED[0] / 0x40000000 - 1.0


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def pan_gains(pan):
    a = (pan + 1) * math.pi / 4
    return math.cos(a) * 1.4142, math.sin(a) * 1.4142


def smooth(x):
    if x <= 0:
        return 0.0
    if x >= 1:
        return 1.0
    return x * x * (3 - 2 * x)


def add_note(t0, freq, dur, gain, pan=0.0, attack=0.01, release=0.1, decay=0.0, harm=0.0):
    i0 = int(round(t0 * SR))
    m = min(int(dur * SR), N - i0)
    if i0 >= N or m <= 0:
        return
    gl, gr = pan_gains(pan)
    gl *= gain
    gr *= gain
    inc = freq * TBL_N / SR
    ph = 0.0
    inv_a = 1.0 / max(1.0, attack * SR)
    inv_r = 1.0 / max(1.0, release * SR)
    dk = math.exp(-decay / SR) if decay else 1.0
    dec = 1.0
    for j in range(m):
        env = smooth(j * inv_a) * smooth((m - j) * inv_r)
        if decay:
            env *= dec
            dec *= dk
        v = TBL[int(ph) & MASK]
        if harm:
            v += harm * TBL[int(ph * 2) & MASK]
        v *= env
        k = i0 + j
        L[k] += v * gl
        R[k] += v * gr
        ph += inc
        if ph >= TBL_N:
            ph -= TBL_N


def add_kick(t0, gain=0.12):
    i0 = int(round(t0 * SR))
    m = min(int(0.42 * SR), N - i0)
    if i0 >= N or m <= 0:
        return
    ph = 0.0
    dec = 1.0
    dk = math.exp(-10 / SR)
    for j in range(m):
        t = j / SR
        f = 46 + 78 * math.exp(-t * 28)
        ph += f * TBL_N / SR
        v = TBL[int(ph) & MASK] * dec * min(1.0, t / 0.003)
        k = i0 + j
        L[k] += v * gain
        R[k] += v * gain
        dec *= dk


def add_hat(t0, gain=0.022, pan=0.25):
    i0 = int(round(t0 * SR))
    m = min(int(0.06 * SR), N - i0)
    if i0 >= N or m <= 0:
        return
    gl, gr = pan_gains(pan)
    gl *= gain
    gr *= gain
    dec = 1.0
    dk = math.exp(-75 / SR)
    prev = 0.0
    for j in range(m):
        x = rnd()
        v = (x - prev) * 0.5 * dec
        prev = x
        k = i0 + j
        L[k] += v * gl
        R[k] += v * gr
        dec *= dk


def add_whoosh(t0, dur=0.5, gain=0.11):
    i0 = int(round(t0 * SR))
    m = min(int(dur * SR), N - i0)
    if i0 >= N or m <= 0:
        return
    prev = 0.0
    for j in range(m):
        x = rnd()
        lp = prev + (x - prev) * 0.12
        v = (x - lp) * (math.sin(math.pi * j / m) ** 1.6) * gain
        prev = lp
        k = i0 + j
        L[k] += v * 0.9
        R[k] += v * 1.1


def add_blip(t0, freq, dur=0.3, gain=0.05, pan=0.0):
    add_note(t0, freq, dur, gain, pan, attack=0.004, release=0.02, decay=22)


def add_pluck(t0, freq, gain=0.03, pan=0.0):
    add_note(t0, freq, 0.55, gain, pan, attack=0.004, release=0.03, decay=7, harm=0.38)
    add_note(t0 + 0.375, freq, 0.55, gain * 0.34, -pan, attack=0.004, release=0.03, decay=7, harm=0.38)
    add_note(t0 + 0.75, freq, 0.55, gain * 0.12, pan, attack=0.004, release=0.03, decay=7, harm=0.38)


def add_bell(t0, freq, dur=1.2, gain=0.06, pan=0.0):
    add_note(t0, freq, dur, gain, pan, attack=0.003, release=0.1, decay=3.4, harm=0.45)


CHORDS = [
    (0.0, 48, [60, 64, 67, 71]),
    (4.0, 45, [57, 60, 64, 67]),
    (8.0, 41, [53, 57, 60, 64]),
    (12.0, 43, [55, 59, 62, 64]),
    (16.0, 45, [57, 60, 64, 67]),
    (20.0, 41, [53, 57, 60, 64]),
    (24.0, 43, [55, 59, 62, 64]),
    (28.0, 48, [60, 64, 67, 71]),
]

for a, root, notes in CHORDS:
    for i, m in enumerate(notes):
        add_note(a, hz(m), 5.1, 0.026, -0.5 + i * 0.33, attack=1.2, release=1.2, harm=0.28)
    add_note(a, hz(root - 12), 4.2, 0.06, 0.0, attack=0.04, release=0.45, harm=0.22)

PATTERN = [0, 2, 3, 1, 2, 0, 3, 1]
STEP = 0.3
k = 0
while k * STEP < 31.4:
    te = k * STEP
    chord = next(c for c in CHORDS if c[0] <= te < c[0] + 4.0)
    tones = chord[2]
    m = tones[PATTERN[k % len(PATTERN)] % len(tones)] + 12
    acc = 1.0 if k % 4 == 0 else (0.72 if k % 2 == 0 else 0.58)
    add_pluck(te, hz(m), 0.028 * acc, pan=0.32 if k % 2 else -0.32)
    k += 1

kt = 3.4 + 0.9
while kt < 28.4:
    add_kick(kt, 0.11)
    kt += 1.2
kt = 3.4 + 1.2
while kt < 28.0:
    add_hat(kt, 0.022, 0.25 if int(kt / 0.3) % 2 else -0.25)
    kt += 0.6

# intro
add_whoosh(0.02, 0.7, 0.15)
add_blip(0.28, hz(84), 0.35, 0.05, -0.2)
add_blip(0.46, hz(88), 0.35, 0.045, 0.2)
add_note(0.55, 500, 0.16, 0.1, 0.0, attack=0.003, release=0.02, decay=32)
for i in range(3):
    add_blip(1.2 + i * 0.08, hz(88 + i * 2), 0.12, 0.03, -0.3 + i * 0.3)

for tr in (3.4, 8.2, 14.0, 19.2, 24.0, 28.4):
    add_whoosh(tr - 0.28, 0.55, 0.11)

# s2 keyboard + roots
add_blip(3.4 + 0.35, hz(79), 0.2, 0.05)
add_note(3.4 + 0.7, 1200, 0.035, 0.08, -0.3, attack=0.002, release=0.005, decay=190, harm=0.4)
for i in range(5):
    add_note(3.4 + 0.8 + i * 0.1, 1400 + (i % 3) * 150, 0.03, 0.07, -0.3 + (i % 3) * 0.3,
             attack=0.002, release=0.005, decay=190, harm=0.4)
add_blip(3.4 + 1.55, 900, 0.2, 0.05)
add_blip(3.4 + 1.75, hz(88), 0.3, 0.07)
for j, m in enumerate((84, 88, 91)):
    add_bell(3.4 + 1.82 + j * 0.06, hz(m), 1.2, 0.07, -0.25 + j * 0.25)

# s3 devices + cards + speed
add_blip(8.2 + 0.35, hz(76), 0.2, 0.05)
for i, m in enumerate((72, 74, 76)):
    add_blip(8.2 + 0.52 + i * 0.12, hz(m), 0.2, 0.05, -0.35 + i * 0.35)
for i in range(3):
    add_blip(8.2 + 0.95 + i * 0.24, hz(79 + i * 2), 0.14, 0.035, -0.2 + i * 0.2)
add_whoosh(8.2 + 2.1, 0.5, 0.08)
for j, m in enumerate((84, 88, 91)):
    add_bell(8.2 + 2.45 + j * 0.05, hz(m), 1.1, 0.055, -0.2 + j * 0.2)

# s4 files safe
add_blip(14.0 + 0.35, hz(76), 0.2, 0.05)
add_note(14.0 + 0.85, 1250, 0.03, 0.07, 0.0, attack=0.002, release=0.005, decay=190, harm=0.4)
for i in range(4):
    add_blip(14.0 + 1.1 + i * 0.15, hz(81 + i * 2), 0.12, 0.03, -0.25 + i * 0.16)

# s5 security
add_blip(19.2 + 0.5, hz(74), 0.3, 0.045)
add_blip(19.2 + 0.68, hz(79), 0.35, 0.045)
for i in range(4):
    add_note(19.2 + 0.9 + i * 0.15, 1500 + (i % 2) * 200, 0.03, 0.05, -0.2 + i * 0.12,
             attack=0.002, release=0.005, decay=190, harm=0.4)

# s6 fixes grid
for i in range(4):
    add_blip(24.0 + 0.42 + i * 0.2, hz(76 + i * 3), 0.18, 0.035, -0.3 + i * 0.2)

# s7 closing
add_blip(28.4 + 0.36, hz(84), 0.5, 0.055, -0.15)
add_blip(28.4 + 0.52, hz(88), 0.5, 0.05, 0.15)
add_blip(28.4 + 0.68, hz(91), 0.5, 0.045, 0.0)
for i in range(4):
    add_blip(28.4 + 0.85 + i * 0.06, hz(88 + i * 2), 0.1, 0.028, -0.3 + i * 0.2)
for j, m in enumerate((84, 88, 91, 96)):
    add_bell(30.2 + j * 0.08, hz(m), 1.6, 0.065, -0.3 + j * 0.2)

# fade + normalize
fade_n = int(0.15 * SR)
fade_out_n = int(1.2 * SR)
peak = 0.0
for i in range(N):
    g = 1.0
    if i < fade_n:
        g = smooth(i / fade_n)
    elif i > N - fade_out_n:
        g = smooth((N - i) / fade_out_n)
    L[i] *= g
    R[i] *= g
    a = abs(L[i]); b = abs(R[i])
    if a > peak: peak = a
    if b > peak: peak = b
scale = 0.89 / max(peak, 1e-9)
out = array("h")
for i in range(N):
    out.append(int(max(-1.0, min(1.0, L[i] * scale)) * 32767))
    out.append(int(max(-1.0, min(1.0, R[i] * scale)) * 32767))
path = os.path.join(HERE, "audio-update.wav")
with wave.open(path, "wb") as w:
    w.setnchannels(2)
    w.setsampwidth(2)
    w.setframerate(SR)
    w.writeframes(out.tobytes())
print("audio-update.wav", os.path.getsize(path), "bytes")
