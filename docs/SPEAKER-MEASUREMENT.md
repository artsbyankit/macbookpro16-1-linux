# Measuring your own speakers (optional, loud!)

The DSP's EQ was measured on one 16,1. Units differ a little; a quick measurement with a phone tunes yours.
**It plays a loud sweep — make sure people and pets are OK with that first.**

1. On the Mac: `python3 tools/make_sweep.py` → `sweep.wav` (3 soft clicks, then a 10 s sweep 40 Hz → 20 kHz at −12 dBFS).
2. Set output volume ~60 %. Hold a phone (voice recorder, no "enhance" modes) 30 cm in front of the screen, centred.
3. `pw-play sweep.wav` and record it. Copy the recording to the Mac.
4. `python3 tools/analyse.py recording.m4a` → 1/3-octave response + up to 6 suggested EQ bands (max ±6 dB) and
   `response.png`. Add them to the graph as `bq_peaking` builtin nodes before the convolvers.

A phone mic isn't flat, so only trust broad trends (±3 dB over an octave or more).

## Live method with a USB mic (used on the test machine, 27 Nov 2026)

Better than a phone: the Mac records directly, so you can measure → adjust → re-measure in minutes.

1. Plug in a USB mic (tested: FIFINE K669, cardioid). Place it ~10 cm in front of the keyboard, centred, front facing the
   keyboard. Record 5 s of silence first to know the room noise (was −53 dBFS RMS).
2. Add a flat 6-band EQ (`bq_peaking`, Gain 0) per channel between `virtualbass` and `copyL`/`copyR` in the DSP graph
   (example: `files/graph-16_1-tuned-example.json`). Restart PipeWire once - from then on gains are changed **live**:
   `pw-cli set-param <node-id> Props '{ params = [ "eqL4:Gain" -7.5 "eqR4:Gain" -7.5 ] }'`.
3. `tools/measure.py 2 r1` - plays the sweep twice at 60 % volume (restores your volume afterwards), records, deconvolves,
   gates reflections (5 ms above 600 Hz, 40 ms below) and prints 1/3-octave levels relative to 400–2500 Hz.
   **Align the window to the impulse onset** (first sample > 10 % of max), not to the highest peak - after a treble cut
   the peak moves and a peak-aligned window cuts off the woofers (looks like an 8 dB bass loss that isn't real).
4. Cut peaks broadly; never boost a narrow dip (1.6 kHz here: woofer/tweeter interference at the mic, moves with position).

**Result on the test machine** (≈45 s of sound per round, 4 rounds): 2.5–3.15 kHz +8 dB → +2–3; 5 kHz +6.7 → +2.9;
spread 200 Hz–10 kHz 3.6 → 2.2 dB. EQ: 220 Hz −1 dB Q1.4 · 1 kHz −2.5 dB Q2 · 2.9 kHz −7.5 dB Q1.4 · 5.2 kHz −4 dB Q2.
These are **this unit + this mic**; measure your own.

**Judge it blind:** `tools/abtest` (run in a terminal while music plays). Each of 8 rounds randomly assigns the old and the
tuned sound to X/Y, **loudness-matched** (A-weighted pink-noise estimate of the EQ's level change - the tuned set is ~3 dB
quieter, and louder always "sounds better"). Press x/y to switch instantly, 1/2/0 to vote; results revealed at the end.
Edit `TUNED` in the script to your own EQ values.

**Owner's verdict on the test machine:** after listening, the owner preferred the original (un-EQ'd) DSP profile and
reverted it. The measured EQ is an option, not a default - trust your ears over the graph.
