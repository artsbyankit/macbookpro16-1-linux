# Every fix — circumstances, diagnosis, what was changed, how it was checked, how to undo

This kit was built on one real **MacBookPro16,1** (16" 2019, i9-9880H, Radeon Pro 5500M, 1 TB) running **CachyOS**
(KDE Plasma 6, kernel 7.3), with a **dead battery** and one **shorted sensor**. Each fix below starts with what the owner
actually noticed, then what was measured. Numbers are real measurements from that machine.

---

## 1. Sudden power-offs under load (no battery)

**Circumstance.** The battery was dead: the Mac switched off the moment the charger was unplugged. During a long
package build the screen went black and the Mac died "like pulling the plug" — fans to max for 1–2 s, then off.

**Diagnosis.**
- Charger input limit (SMC, `/sys/class/power_supply/macsmc-ac/input_power_limit`): **91.5 W** (96 W Apple charger).
- CPU limits as shipped (`/sys/class/powercap/intel-rapl:0`): **PL1 100 W, PL2 125 W** — plus up to 50 W for the GPU.
- Apple sizes those limits assuming the **battery covers peaks**. Without it, any heavy moment pulls more than the
  charger delivers → voltage drop → instant shutdown. The SMC's "**BD PROCHOT**" throttle (the 800 MHz drops owners see on
  battery-less Macs) is Apple's brake for exactly this.

**What went wrong first (don't repeat it).** A first attempt *cleared* BD PROCHOT (MSR 0x1FC bit 0) to stop the
800 MHz drops. Seconds later the CPU turboed, fans spun up, and the Mac browned out — **twice**. Clearing PROCHOT on a
battery-less Mac removes the only thing keeping it alive. The kit never does this.

**Fix.** Cap CPU package power to what the charger can carry: **30 W sustained / 40 W bursts**
(`files/mbp-powercap`, `mbp-powercap.service`, module `20-power-cap`). Single-core turbo still reaches 4.8 GHz; all-core
runs ≈3 GHz. Applied only when the battery reads 0 % / not charging (or `FORCE_POWERCAP=1`).

**Check.** `cat /sys/class/powercap/intel-rapl:0/constraint_{0,1}_power_limit_uw` → 30000000 / 40000000. No more
power-offs during full-load builds afterwards.

**Undo.** `sudo systemctl disable --now mbp-powercap` and reboot (limits return to firmware defaults).

---

## 2. Fans always loud — a shorted sensor fooling the SMC

**Circumstance.** Fans ran ~4,400 rpm while nearly idle. A repair shop had noted a shorted IC near the right-side SSD.

**Diagnosis.** SMC sensors (`macsmc_hwmon`): **"Drive 1 OOBv3 … TH1a/TH1b" = 87–89 °C**, and the SMC's "Max" drive
values (TH0F/TH0X) inherited it, while the real SSD ("Drive 0" TH0a/b, and `nvme` Composite) read **36–38 °C**. The Mac has
one SSD — "Drive 1" is the broken chip. The SMC's own fan logic trusts it.

Also found: two fan programs fighting — an older `fan-curve` script and `t2fanrd` (built for the older `applesmc`
interface, not the new `macsmc` driver).

**Fix.** One controller, `files/mbp-fans`, using **only CPU package, GPU and NVMe** temperatures. Curve: minimum rpm at
≤ 50 °C, maximum at ≥ 82 °C (hot-climate tuned; the room it was built in is often 30–40 °C), linear between, 5 % steps,
max fans on any read error. It **tests first** (`mbp-fans --test`: min for 12 s, max for 12 s) and only enables itself
if the SMC accepts speeds. Supports both `macsmc_hwmon` (needs `fan_control=Y`, set automatically) and `applesmc`.
Older `fan-curve`/`t2fanrd` are disabled.

**Check.** Idle in a hot room: fans ~2,980 rpm (was ~4,400); YouTube playback CPU 58 °C (was 70–75 °C).

**Undo.** `sudo systemctl disable --now mbp-fans` (the SMC takes control back).

---

## 3. CPU hot and fast while idle — a forced "performance" mode

**Circumstance.** Even idle, the CPU sat at 3.7–4.4 GHz and 70–75 °C. Setting KDE's power mode to *balanced* never
survived a reboot.

**Diagnosis.**
- `powerprofilesctl get` → `performance`; EPP `performance`.
- A leftover `cpu-performance.service` (`cpupower frequency-set -g performance` at every boot) plus `cpupower.service`
  forced it back each boot, overriding KDE.
- KDE (powerdevil) had no saved profile, so it also defaulted to performance on AC.

**Fix.** Module `40-power-profile`: disable those services, `powerprofilesctl set balanced`, and write
`PowerProfile=balanced` into KDE's `powerdevilrc` for AC/Battery/LowBattery.

**Check.** Idle: ~920 MHz and 64 °C (was ~4 GHz, 70–75 °C); boosts instantly under load; survives reboot.

**Undo.** `powerprofilesctl set performance`.

---

## 4. Speakers squashed ("loud gets quieter, quiet gets louder"), then too quiet

**Circumstance.** Built-in speakers sounded compressed compared with macOS; headphones and Bluetooth were fine.

**Diagnosis.**
- No software compressor anywhere (no EasyEffects, no PipeWire filters). The default "Speakers" output goes through the
  **T2's own processed path**. macOS instead drives the **raw** six speakers and applies Apple's tuning in software.
- The T2 exposes no mixer controls to turn its processing off.

**Fix, part 1.** [lemmyg/t2-apple-audio-dsp](https://github.com/lemmyg/t2-apple-audio-dsp): switches to the raw
6-channel output (2 woofers + 1 tweeter per side) and applies FIR EQ measured on a 16,1 with a calibrated mic. Its
**loudness-compensation** stages (LSP `loud_comp`, tied to the volume slider) were **removed** for plain volume.

**Circumstance 2.** "Clearer, but very quiet — even at max."

**Diagnosis 2.**
- First, apps were still playing to the *raw parent node* (`Apple Audio Device 0`), not the DSP sink → fixed by making
  `MacBook Pro T2 DSP Speakers` the default.
- Then measured (pink noise −11 dBFS RMS in, recorded from the hardware sink monitor):
  woofers peaked **−22 dBFS**, tweeters **−27 dBFS**. The FIR filters cut 1–3 kHz by 15–25 dB (they were measured at low
  level with lots of headroom).

**Fix 2.** `files/patch-dsp-graph.py`: woofers ×17.8 (+25 dB), tweeters ×22.4 (+27 dB; tweeters measured 3 dB short),
**safety limiter added to the tweeters** (stock graph only limits woofers). Both limiters act only near full scale.

**Check 2.** Same test: woofers −15.5 dBFS peak, tweeters −13.1 dBFS peak — all six channels active, balanced.

**Part 3 — virtual bass.** Added the `bankstown` LV2 bass enhancer (like macOS's psychoacoustic bass on this
chassis). Needed Rust to build it — see fix 7 for why that first failed.

**Undo.** `cd t2-apple-audio-dsp && bash uninstall.sh && ./uninstall-ucm.sh`.

**Lesson.** Never play test signals on someone's speakers without asking. The hidden hardware sink can't be muted with
`pactl` (it isn't listed) — prove a mute works before any "silent" measurement.

---

## 5. Built-in microphone dead

**Circumstance.** Mic didn't work in macOS either.

**Diagnosis.** Recording the 3-mic array (`s24-32le`, 3 ch): mics 1–2 stuck at the minimum value (−2147483648), mic 3
stuck at 0 — not one sample changed in 5 s. A working mic always shows tiny changes. → Hardware (mic array/flex cable).

**Fix.** None possible in software. Use a Bluetooth headset, USB mic, or a headset in the 3.5 mm jack. (The kit's
audio module leaves the mic DSP out unless `triforce-lv2` exists, so the mic node never disappears.)

---

## 6. Power-cut safety (no battery)

**Circumstance.** Two power cuts during setup **lost files written seconds earlier** — a whole systemd unit vanished.

**Diagnosis.** Default writeback: dirty data may sit in RAM up to 30 s (`vm.dirty_expire_centisecs=3000`).

**Fix.** Module `50-powerloss`: expire 5 s, writeback every 3 s, small dirty limits. The installer also `sync`s after
every module. ext4 journaling + `fsck` at boot handle the rest.

**Undo.** `sudo rm /etc/sysctl.d/90-mbp-powerloss.conf && sudo sysctl --system`.

---

## 7. Package manager damaged by the power cuts

**Circumstance.** A build crashed with `rustc: SIGBUS`; reinstalling Rust failed with
`rust: /usr/bin/cargo exists in filesystem` for every file.

**Diagnosis.** `pacman -Qkk rust` → 85 altered files; the cut had also damaged pacman's record of Rust's file list.
Separately, attempts failed instantly because an **automatic weekly updater** ran a full update right after each boot
(`Persistent=true`) and held the package lock.

**Fix.** `sudo pacman -S --overwrite '*' rust` (replace its own files). Delay the auto-updater 15 min after boot
(module `80-desktop`). `pacman -Qkk` afterwards: 0 altered files. A stale `/var/lib/pacman/db.lck` from 7 Nov (an older
power cut) had also blocked every update — removed after confirming no pacman was running.

---

## 8. Auto-brightness

**Circumstance.** Owner didn't want automatic brightness.

**Fix.** Module `80-desktop` masks `iio-sensor-proxy` (it only serves the ambient light sensor on this model; KDE needs
the package installed, so it is masked, not removed). **Undo:** `sudo systemctl unmask --now iio-sensor-proxy`.

---

## 9. CPU heat while watching YouTube → video on the GPU

**Circumstance.** Brave used 35–58 % CPU playing YouTube; the CPU ran hot.

**Diagnosis.**
- `vainfo`: Mesa radeonsi on Navi 14 decodes H.264, HEVC, VP9 in hardware — **no AV1**.
- YouTube prefers AV1 when the browser advertises it → software AV1 decode, the heaviest path.
- Chromium/Brave VA-API flags change between versions; on Brave 1.100 the flags didn't take effect.

**Fix.** Module `70-gpu-video`: Firefox `user.js` with VA-API forced on and **AV1 disabled** (YouTube then sends VP9,
hardware-decoded); Firefox made the default browser; Chromium-family flags files written too, with a note to verify in
`chrome://media-internals`. mpv set to `hwdec=vaapi`.

---

## 10. Things checked and left alone

- **Display, compositing:** already on the Radeon (Apple firmware hides the Intel iGPU from Linux).
- **Intel iGPU:** possible but needs a boot-time "apple-set-os" step — see [IGPU.md](IGPU.md). Not applied by default.
- **Kernel log:** two `mce: Machine Check` lines at boot right after the power cuts (the CPU reporting the abrupt
  shutdown); Wi-Fi `p2p` errors (Wi-Fi Direct unsupported, harmless); rotation-sensor / intel-lpss / ACPI messages
  (normal on Intel Macs). No missing firmware, no failed services.
- **Sleep:** lid/suspend were set to "ignore" by the owner. t2linux warns **not** to unload the T2 modules before suspend.
- **Removed as not applicable:** `usb_modeswitch` (3G modems), `nfs-utils`, `bind` (DNS server), `t2fanrd` (conflicts).
  Kept: Thunderbolt (bolt), Bluetooth, KDE Connect, VPN, `apple-bcm-firmware-fetcher`.
