# MacBook Pro 16" (2019, MacBookPro16,1) on Linux — make it feel like macOS

A tested, documented tune-up kit for the **16-inch 2019 MacBook Pro** (Apple T2, Intel i7/i9, AMD Radeon Pro 5300M/5500M)
on **any Linux distro** — Arch/CachyOS/EndeavourOS, Ubuntu/Debian/Mint, Fedora, openSUSE (NixOS: reference only).

macOS gets a lot out of this hardware: tuned speakers, quiet fans, cool idle, video decoded by the GPU. Out of the box,
Linux on a T2 Mac gets little of that. This kit closes the gap — and it also keeps Macs with a **dead battery** running
safely, because these machines are often second-hand and unrepaired.

Everything here was built and measured on a real MacBookPro16,1. **[docs/FIXES.md](docs/FIXES.md)** records every fix:
the symptom, the measurements, the change, how it was verified, and how to undo it — including what went wrong.

## What it does

| Module | What you get |
|---|---|
| `10-check` | Health check: T2 kernel, audio, Wi-Fi/BT firmware, Touch Bar, fans, battery, kernel parameters. Changes nothing. |
| `20-power-cap` | **Dead battery?** Caps CPU power (30 W / 40 W) so the 96 W charger never browns out — no more sudden power-offs. |
| `30-fans` | Quiet fans driven by **real** temperatures (CPU/GPU/SSD), immune to faulty SMC sensors. Hot-climate curve. |
| `40-power-profile` | Balanced mode that sticks: ~0.9 GHz and cool at idle, full boost when busy. |
| `50-powerloss` | Writes data to disk within ~5 s and logs every 10 s, so a power cut loses seconds; shutdown never hangs 90 s. |
| `60-audio-dsp` | **macOS-like speakers**: all 6 drivers, measured EQ, virtual bass + gentle bass shelf, louder without squashing, safety limiters, steady speaker clock. |
| `70-gpu-video` | Video decoding on the GPU (Firefox, Chromium/Brave, mpv), AV1 hidden so YouTube uses hardware VP9. |
| `80-desktop` | Auto-brightness off, Wi-Fi power-save off, auto-updaters don't collide with you at boot. |
| `90-cleanup-report` | Lists packages that don't apply to this hardware. Removes nothing. |

## Quick start

1. Get a working T2 base for your distro (kernel, Wi-Fi firmware) — **[docs/DISTROS.md](docs/DISTROS.md)**.
2. Then:
   ```bash
   git clone https://github.com/artsbyankit/macbookpro16-1-linux
   cd macbookpro16-1-linux
   ./install.sh --dry-run --all   # see exactly what would change
   ./install.sh --all             # apply (asks for sudo once)
   ```
3. Restart once. Pick **"MacBook Pro T2 DSP Speakers"** as the sound output.

Run single modules: `./install.sh 30-fans 60-audio-dsp`. List them: `./install.sh --list`. Every module is safe to re-run.

## Using an AI assistant

Point your assistant (Claude, etc.) at **[AGENTS.md](AGENTS.md)**: it explains the order, the checks, and the
safety rules (never clear PROCHOT on a battery-less Mac, never play test sounds without asking, etc.).

## Hardware notes

Model details, sensors, what works and what doesn't: **[docs/HARDWARE.md](docs/HARDWARE.md)**.
**GPU:** by default everything runs on the **AMD Radeon**; the Intel UHD 630 stays hidden (most stable — [FIXES 18](docs/FIXES.md)).
Optional extras: [Intel iGPU drives the screen, Radeon on demand](docs/IGPU.md) (works, but see the freeze in FIXES 16; `tools/limine-igpu-entries.py`, `files/amd-apps`, `files/screen-gpu`) · [measuring your own speakers](docs/SPEAKER-MEASUREMENT.md) ·
[troubleshooting](docs/TROUBLESHOOTING.md).

## Credits

- [t2linux](https://wiki.t2linux.org/) — the T2 kernel, firmware tools and the whole base this stands on.
- [lemmyg/t2-apple-audio-dsp](https://github.com/lemmyg/t2-apple-audio-dsp) — measured speaker DSP for T2 MacBooks.
- [chadmed/bankstown](https://github.com/chadmed/bankstown) — virtual bass (from Asahi Linux).
- LSP and SWH plugins.

## License

MIT — see [LICENSE](LICENSE). No warranty: you run this on your own hardware.
