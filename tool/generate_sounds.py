"""Regenerates every sound in assets/sounds.

Run it from the repo root:  python3 tool/generate_sounds.py
Pure Python, no libraries, so the sounds are reproducible and licence-free.
"""
import math
import os
import random
import struct
import wave

SR = 44100
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'assets', 'sounds')


def write(name, samples):
    os.makedirs(OUT, exist_ok=True)
    data = b''.join(struct.pack('<h', max(-32767, min(32767, int(s * 32767)))) for s in samples)
    with wave.open(os.path.join(OUT, name), 'wb') as handle:
        handle.setnchannels(1)
        handle.setsampwidth(2)
        handle.setframerate(SR)
        handle.writeframes(data)


def env(i, n, attack=0.004, release=0.9):
    t = i / n
    a = min(1.0, t / attack) if attack > 0 else 1.0
    return a * ((1 - t) ** release)


def gun(name, dur, f0, f1, grit, body, decay):
    n = int(dur * SR)
    out, phase = [], 0.0
    for i in range(n):
        t = i / n
        f = f0 * (1 - t) ** 2.2 + f1
        phase += 2 * math.pi * f / SR
        saw = 2 * ((phase / (2 * math.pi)) % 1.0) - 1
        tone = body * saw + (1 - body) * math.sin(phase)
        noise = (random.random() * 2 - 1) * grit * (1 - t) ** 2
        out.append((tone + noise) * env(i, n, 0.002, decay) * 0.55)
    write(name, out)


def main():
    gun('fire_pistol.wav', 0.16, 1500, 320, 0.12, 0.55, 1.0)
    gun('fire_smg.wav', 0.09, 1100, 420, 0.18, 0.45, 1.4)
    gun('fire_rifle.wav', 0.20, 900, 220, 0.20, 0.60, 0.9)
    gun('fire_sniper.wav', 0.45, 700, 90, 0.25, 0.65, 0.7)

    # hit: noise burst plus a low thump
    n = int(0.26 * SR)
    out, phase = [], 0.0
    for i in range(n):
        t = i / n
        f = 320 * (1 - t) + 90
        phase += 2 * math.pi * f / SR
        body = math.sin(phase) * (1 - t) ** 1.4
        noise = (random.random() * 2 - 1) * (1 - t) ** 3
        out.append((0.7 * body + 0.5 * noise) * env(i, n, 0.002, 0.7) * 0.7)
    write('hit.wav', out)

    # miss: short dull blip
    n = int(0.14 * SR)
    out, phase = [], 0.0
    for i in range(n):
        t = i / n
        f = 210 * (1 - t) + 150
        phase += 2 * math.pi * f / SR
        out.append(math.sin(phase) * env(i, n, 0.003, 1.6) * 0.32)
    write('miss.wav', out)

    # grenade: low boom with a tail
    n = int(1.1 * SR)
    out, phase = [], 0.0
    for i in range(n):
        t = i / n
        f = 140 * (1 - t) ** 1.6 + 45
        phase += 2 * math.pi * f / SR
        boom = math.sin(phase) * (1 - t) ** 1.5
        noise = (random.random() * 2 - 1) * (1 - t) ** 2.4
        out.append((0.8 * boom + 0.7 * noise) * 0.75)
    write('grenade.wav', out)

    # reload: two mechanical clicks
    n = int(0.5 * SR)
    out = [0.0] * n
    for start, amp in ((0.0, 0.5), (0.22, 0.7)):
        off, length = int(start * SR), int(0.05 * SR)
        for i in range(length):
            if off + i >= n:
                break
            out[off + i] += (random.random() * 2 - 1) * amp * (1 - i / length) ** 3
    write('reload.wav', out)

    # pickup: two bright notes
    n = int(0.35 * SR)
    out = [0.0] * n
    for start, freq in ((0.0, 880.0), (0.12, 1320.0)):
        off, length, phase = int(start * SR), int(0.16 * SR), 0.0
        for i in range(length):
            if off + i >= n:
                break
            phase += 2 * math.pi * freq / SR
            out[off + i] += math.sin(phase) * (1 - i / length) ** 2 * 0.32
    write('pickup.wav', out)

    # round end: three ascending notes
    n = int(0.9 * SR)
    out = [0.0] * n
    for start, freq in ((0.00, 440.0), (0.22, 554.4), (0.44, 659.3)):
        off, length, phase = int(start * SR), int(0.34 * SR), 0.0
        for i in range(length):
            if off + i >= n:
                break
            phase += 2 * math.pi * freq / SR
            out[off + i] += (math.sin(phase) + 0.35 * math.sin(2 * phase)) * (1 - i / length) ** 1.8 * 0.3
    write('round_end.wav', out)


if __name__ == '__main__':
    main()
    print('sounds written to', OUT)
