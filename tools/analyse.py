#!/usr/bin/env python3
"""Speaker measurement, step 2: phone recording -> frequency response -> gentle correction EQ (max +/-6 dB).
Usage: python3 analyse.py phone_recording.(wav|m4a)   (needs numpy, ffmpeg for m4a)
Deconvolves the recording with the inverse of the exponential sweep (Farina method), smooths to 1/3 octave, compares with
a gentle laptop target (flat 200 Hz-8 kHz, -3 dB/oct below 150 Hz the speakers can't reach anyway) and prints
up to 6 peaking-EQ bands for the PipeWire filter graph (builtin bq_peaking). Writes response.png if matplotlib exists."""
import sys, os, subprocess, json, numpy as np, wave
SR, F1, F2, T = 48000, 40.0, 20000.0, 10.0
src = sys.argv[1]
if not src.endswith(".wav"):
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", src, "-ac", "1", "-ar", str(SR), "/tmp/rec.wav"], check=True); src = "/tmp/rec.wav"
w = wave.open(src); n = w.getnframes(); ch = w.getnchannels(); sw = w.getsampwidth()
raw = np.frombuffer(w.readframes(n), dtype={2: np.int16, 4: np.int32}[sw]).astype(np.float64)
rec = raw.reshape(-1, ch).mean(1); rec /= np.max(np.abs(rec)) + 1e-12
if w.getframerate() != SR: sys.exit("convert to 48 kHz first")
t = np.arange(int(SR * T)) / SR; K = T / np.log(F2 / F1)
sweep = np.sin(2 * np.pi * F1 * K * (np.exp(t / K) - 1))
inv = sweep[::-1] * np.exp(-t / K)                                   # Farina inverse filter
N = 1 << int(np.ceil(np.log2(len(rec) + len(inv))))
ir = np.fft.irfft(np.fft.rfft(rec, N) * np.fft.rfft(inv, N), N)
pk = int(np.argmax(np.abs(ir))); ir = ir[max(0, pk - 200): pk + int(0.25 * SR)]   # first 250 ms: direct sound + early room
H = np.abs(np.fft.rfft(ir * np.hanning(len(ir)), 1 << 16)); f = np.fft.rfftfreq(1 << 16, 1 / SR)
fc = 20 * 2 ** (np.arange(0, 30, 1 / 3))                              # 1/3-octave bands 20 Hz - 20 kHz
fc = fc[(fc > 60) & (fc < 18000)]
lvl = np.array([20 * np.log10(np.mean(H[(f > c / 2 ** (1 / 6)) & (f < c * 2 ** (1 / 6))]) + 1e-12) for c in fc])
ref = np.mean(lvl[(fc > 500) & (fc < 4000)]); lvl -= ref
target = np.where(fc < 150, -3 * np.log2(150 / fc), 0.0)
err = lvl - target
bands = []
for c, e in sorted(zip(fc, err), key=lambda x: -abs(x[1])):
    if 100 < c < 14000 and abs(e) > 2 and all(abs(np.log2(c / b["freq"])) > 0.5 for b in bands):
        bands.append({"freq": round(float(c)), "gain": round(float(-np.clip(e, -6, 6)), 1), "Q": 1.4})
    if len(bands) == 6: break
print("1/3-octave response (dB, 0 = 500 Hz-4 kHz average):")
for c, l in zip(fc, lvl): print(f"  {c:7.0f} Hz {l:+6.1f}  {'#' * int(max(0, l + 20))}")
print("\nsuggested EQ bands:", json.dumps(bands))
json.dump({"fc": fc.tolist(), "level": lvl.tolist(), "bands": bands}, open("response.json", "w"))
try:
    import matplotlib; matplotlib.use("Agg"); import matplotlib.pyplot as plt
    plt.semilogx(fc, lvl, label="measured"); plt.semilogx(fc, target, "--", label="target"); plt.grid(True, which="both", alpha=.3)
    plt.legend(); plt.xlabel("Hz"); plt.ylabel("dB"); plt.title("MacBook Pro 16 speakers (phone mic)"); plt.savefig("response.png", dpi=120)
except ImportError: pass
