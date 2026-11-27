# Measuring your own speakers (optional, loud!)

The DSP's EQ was measured on one 16,1. Units differ a little; a quick measurement with a phone tunes yours.
**It plays a loud sweep — make sure people and pets are OK with that first.**

1. On the Mac: `python3 tools/make_sweep.py` → `sweep.wav` (3 soft clicks, then a 10 s sweep 40 Hz → 20 kHz at −12 dBFS).
2. Set output volume ~60 %. Hold a phone (voice recorder, no "enhance" modes) 30 cm in front of the screen, centred.
3. `pw-play sweep.wav` and record it. Copy the recording to the Mac.
4. `python3 tools/analyse.py recording.m4a` → 1/3-octave response + up to 6 suggested EQ bands (max ±6 dB) and
   `response.png`. Add them to the graph as `bq_peaking` builtin nodes before the convolvers.

A phone mic isn't flat, so only trust broad trends (±3 dB over an octave or more).
