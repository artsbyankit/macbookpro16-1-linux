# Instructions for AI assistants

You are helping someone set up Linux on a **MacBookPro16,1** (or a close T2 Mac) with this kit. Follow this order and
these rules. Explain each step to the person in plain language before running it.

## Safety rules (do not break these)

1. **Never clear BD PROCHOT** (MSR 0x1FC) on a Mac with a dead or missing battery. It caused instant power-offs on the
   machine this kit was built on. Use the power cap (`20-power-cap`) instead.
2. **Never play test sounds, tones or noise** on the speakers unless the person asks for it right then. Pets and people
   are around. Silent measurements must first prove the output is muted (the raw hardware sink is hidden from `pactl`).
3. **Never type, store or repeat passwords.** Let the person type sudo passwords themselves.
4. **Don't change the bootloader or the GPU mode** (Intel iGPU) without the person's explicit OK and a fallback boot
   entry. Test new entries with a one-shot boot (`tools/limine-igpu-entries.py --oneshot`). See docs/IGPU.md.
5. On a battery-less Mac, **`sync` after every change** — a power cut loses seconds-old writes.
6. Before removing packages, show the list and get a yes.

## Order

1. **Identify.** `cat /sys/class/dmi/id/product_name`, `/etc/os-release`, `uname -r`. Run `./install.sh 10-check`.
2. **Base first.** If the check shows no T2 driver / no Wi-Fi / no audio card: follow docs/DISTROS.md for that distro.
   Wi-Fi firmware must come from macOS (tools in DISTROS.md). Don't continue until keyboard, Wi-Fi and audio work.
3. **Package manager free?** On Arch-family, if `/var/lib/pacman/db.lck` exists, check for a running pacman / automatic
   updater (`pgrep -a pacman`) and wait; remove the lock only if nothing is running.
4. **Dry run.** `./install.sh --dry-run --all` — show the person what will change.
5. **Apply.** `./install.sh --all` (or individual modules). The power cap is applied automatically only when the battery
   reads 0 % / not charging.
6. **Restart**, then verify:
   - `powerprofilesctl get` → balanced; idle CPU < 1.5 GHz.
   - `systemctl status mbp-fans mbp-powercap`.
   - Sound output default = "MacBook Pro T2 DSP Speakers" (`pactl get-default-sink` → `audio_effect.t2-161-speakers`).
   - GPU video: Firefox `about:support` → Media → hardware decoding; or `chrome://media-internals`.
7. Tell the person what changed, in plain words, and where docs/FIXES.md explains it.

## Diagnosing (patterns seen on this hardware)

| Symptom | Look at | Usual cause |
|---|---|---|
| Instant power-off under load, battery dead | `input_power_limit` vs RAPL PL1/PL2 | charger overload → `20-power-cap` |
| CPU stuck at 800 MHz | `rdmsr 0x1FC` bit 0 | SMC PROCHOT (dead battery) — expected; power cap reduces it. Do NOT clear it. |
| Fans loud at idle | SMC temps (`sensors`) | a bogus drive sensor → `30-fans` |
| Idle CPU at 4 GHz | `powerprofilesctl get`, `systemctl list-unit-files | grep -i perf` | a service forcing performance → `40-power-profile` |
| Speakers quiet | default sink | apps on the raw node, or stock DSP gain → `60-audio-dsp` |
| pacman "exists in filesystem" | `pacman -Qkk <pkg>` | file list damaged by a power cut → `pacman -S --overwrite '*' <pkg>` |
| Commands fail instantly over SSH | login shell | fish: don't use `$?` — wrap in `bash -c` |
| No `00:02.0` in `lspci` | bootloader protocol | Limine `protocol: linux` skips the EFI stub's apple_set_os → docs/IGPU.md |
| `mce: [Hardware Error]` at every boot, same address | `TSC 0`, address ~0xff7d…. | firmware leftover → `mce=nobootlog` (FIXES 14) |
| Log dates 1970 / "Jan 01" early in boot | `timedatectl` RTC time | no battery → RTC reset; NTP fixes it |
