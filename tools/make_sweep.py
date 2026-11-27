#!/usr/bin/env python3
"""Speaker measurement, step 1 (prepared 27 Nov 2026 - play ONLY when the owner says the cat is away).
Makes sweep.wav: 2 s silence, 3 soft clicks (for timing), 1 s silence, a 10 s exponential sine sweep 40 Hz -> 20 kHz
at -12 dBFS, 2 s silence. Also writes sweep_ref.npy-free reference as sweep_ref.wav (the bare sweep) for the analysis.
Run on the MacBook:  python3 make_sweep.py   then   pw-play sweep.wav   (volume ~60%)."""
import math, struct, wave
SR, F1, F2, T, AMP = 48000, 40.0, 20000.0, 10.0, 0.25
K = T / math.log(F2 / F1)
sweep = [AMP * math.sin(2 * math.pi * F1 * K * (math.exp(i / SR / K) - 1)) for i in range(int(SR * T))]
fade = int(0.05 * SR)
for i in range(fade):
    g = i / fade; sweep[i] *= g; sweep[-1 - i] *= g
def click():
    return [0.15 * math.exp(-i / 60) * math.sin(2 * math.pi * 2000 * i / SR) for i in range(int(0.02 * SR))]
sig = [0.0] * (2 * SR)
for _ in range(3): sig += click() + [0.0] * int(0.48 * SR)
sig += [0.0] * SR + sweep + [0.0] * (2 * SR)
def write(name, data):
    w = wave.open(name, "w"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR)
    w.writeframes(b"".join(struct.pack("<hh", int(x * 32767), int(x * 32767)) for x in data)); w.close()
write("sweep.wav", sig); write("sweep_ref.wav", sweep)
print(f"sweep.wav: {len(sig) / SR:.1f} s (sweep {F1:.0f} Hz-{F2 / 1000:.0f} kHz, -12 dBFS)")
