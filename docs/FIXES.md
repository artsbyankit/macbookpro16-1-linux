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

**Fix 2** (later toned down — see fix 17). `files/patch-dsp-graph.py`: woofers ×17.8 (+25 dB), tweeters ×22.4 (+27 dB; tweeters measured 3 dB short),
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

- **Intel iGPU:** now working - see fix 11.
- **Kernel log:** two `mce: Machine Check` lines at boot right after the power cuts (the CPU reporting the abrupt
  shutdown); Wi-Fi `p2p` errors (Wi-Fi Direct unsupported, harmless); rotation-sensor / intel-lpss / ACPI messages
  (normal on Intel Macs). No missing firmware, no failed services.
- **Sleep:** lid/suspend were set to "ignore" by the owner. t2linux warns **not** to unload the T2 modules before suspend.
- **Removed as not applicable:** `usb_modeswitch` (3G modems), `nfs-utils`, `bind` (DNS server), `t2fanrd` (conflicts).
  Kept: Thunderbolt (bolt), Bluetooth, KDE Connect, VPN, `apple-bcm-firmware-fetcher`.

---

## 11. Intel iGPU hidden → revealed, and now drives the screen

**Circumstance.** Owner wanted work offloaded to the GPUs and a cool, stable daily machine. `lspci` showed only the
Radeon; `00:02.0` (Intel UHD 630) was missing.

**Diagnosis.** Apple firmware shows the iGPU only if the OS calls `set_os` at boot. The kernel's EFI stub does that on
dual-GPU Macs (`strings vmlinuz` → `Failed to set OS vendor via apple_set_os`), but **Limine's `protocol: linux` never runs
the stub**.

**Fix.** Boot the same kernel through its stub with Limine `protocol: efi` (`tools/limine-igpu-entries.py`), tested with a
**one-shot** boot (no menu, auto-fallback), then `apple_gmux.force_igd=1` in a second one-shot, then made default.
Heavy apps go to the Radeon (`files/amd-apps`, KDE "Run using dedicated graphics card" via `switcheroo-control`).
Choose the screen GPU with `files/screen-gpu intel|amd`. Details and numbers: [IGPU.md](IGPU.md).

**Check.** `lspci` lists both GPUs; `dmesg` → `apple_gmux: Switching to IGD`; Radeon idles at ~3 W / 51 °C;
`DRI_PRIME=1 glxinfo -B` → radeonsi.

---

## 12. Boot and shutdown speed, autologin

**Circumstance.** Owner wanted the Mac on and off as fast as possible, with no password at login (it is a personal
machine at home).

**Measured** (`systemd-analyze`): firmware 30.5 s + Limine 5.8 s + kernel 0.5 s + initrd 5.2 s + userspace 2.2 s = 44 s.

**Fixes.**
- Limine: `timeout: 0`, `quiet: yes`, `remember_last_entry: no` → loader **5.8 s → 0.2 s**. Menu still reachable for one
  boot with `systemctl reboot --boot-loader-menu=10`.
- Shutdown: `DefaultTimeoutStopSec=8s` (user 5 s) so a stuck service can't hold shutdown for 90 s (module `50-powerloss`).
- Apple's `efi-boot-device(-data)` still pointed at a deleted macOS volume. Re-pointed to the ESP's
  `\EFI\BOOT\BOOTX64.EFI` (full Apple-style device path). **No measurable gain** - the ~30 s firmware stage is the T2 chip
  booting (Apple logo); Linux can't shorten it. Left in place (correct and harmless; NVRAM reset ⌘⌥PR undoes it).
- Autologin (Plasma Login Manager): `/etc/plasmalogin.conf` → `[Autologin] User=<you> Session=plasma`. No password is
  stored anywhere. Side effect: KDE Wallet can't auto-unlock (it needs the typed password) - apps that keep secrets
  there (Chromium/Brave, some KDE accounts) may ask for it once. Wi-Fi saved system-wide (`psk-flags=0`) is unaffected.

**Result.** 44.3 s → ~40 s total; ~10 s of that is Linux.

---

## 13. Shutting down by pulling the charger (no battery)

**Circumstance.** With a dead battery, the owner's "shutdown" is unplugging the charger.

**What depends on a battery or a clean shutdown, and what was done:**
| Thing | Risk on a power cut | Done |
|---|---|---|
| File data in RAM | lost if < 30 s old | 5 s expiry (fix 6) |
| System log | journald syncs every **5 min** by default | `SyncIntervalSec=10s` |
| Package updates | a cut mid-update damages packages (fix 7) | updater shows "Updating - keep the charger plugged in" / "Safe to unplug" notifications |
| Real-time clock | no battery → RTC resets to 1970 each power-on | NTP fixes it in seconds; early log lines show wrong dates (cosmetic) |
| ext4 / ESP | journal replay / `fsck.fat` at boot | already automatic; checked clean |
| Suspend / lid | n/a | lid & suspend set to ignore |
| UPower critical action | battery reads 0 % "pending-charge" | on mains it does nothing |

**Habit.** Close and save your own documents before unplugging; browsers restore tabs after a crash.

---

## 14. "Hardware Error" text after the Apple logo

**Circumstance.** Every boot showed `mce: [Hardware Error]: CPU 0: Machine Check: 0 Bank 12/13: ee0000000040110a`.

**Diagnosis.** Identical on every boot, including after clean restarts: `TSC 0`, `microcode 0`, address `0xff7dda00` (the
firmware flash region below 4 GB). It is a record the Mac firmware leaves during its own start-up, not a failing CPU or
RAM. Nothing is logged while Linux runs.

**Fix.** Kernel parameter `mce=nobootlog` (don't print machine checks left over from before boot). Real errors at runtime
are still reported. Added with the t2linux-recommended `intel_iommu=on iommu=pt pm_async=off` via
`/etc/limine-entry-tool.d/20-t2linux.conf`.

---

## 15. Daily-stability audit (4 independent read-only audits, 27 Nov 2026)

Boot/storage, power/thermal, graphics/video, audio/network/desktop were audited separately; findings and fixes:

| Finding | Why it mattered | Fix |
|---|---|---|
| "Weekly" updater ran **every boot** | RTC resets (no battery) → timer stamps look "in the future" → `Persistent=true` catches up each boot; a power cut mid-`pacman -Syu` damages packages | Updater keeps its own stamp (`/var/lib/auto-update/last-ok`), exits if < 6 days |
| Boot clock started at the systemd build date | wrong log times, timers confused | `clock-save.timer` touches `/var/lib/systemd/timesync/clock` every minute once NTP synced → next boot starts at the last saved minute (`files/units/clock-save.*`). Other maintenance timers (fstrim, man-db, plocate…) still run once per boot - harmless |
| **Radeon 50 W (cap not adjustable) + CPU 40 W + ~15 W rest > 91.5 W charger** | brown-out when a heavy app uses the Radeon | `mbp-powerguard`: while the Radeon draws > 12 W the CPU cap drops to 22/28 W; back to 30/40 W after 10 s below 8 W |
| Fan service had no fail-safe | if it crashed 5× in 10 s the fans would stay at the last speed | `StartLimitIntervalSec=0`, `ExecStopPost` sets fans to max |
| Fans jumped on 1-s bursts; SSD (+20 °C offset) kept them at 25 % | noise | temperature smoothing, step down 5 % / 3 s, SSD offset +10 °C |
| Battery reads 0 % "Critical/Dead" | an AC-detect glitch could trigger UPower's critical action | `CriticalPowerAction=Ignore` (+ `AllowRiskyCriticalPowerAction=true`), KDE `BatteryCriticalAction=0` |
| Panel blank ~10 s at boot | i915 loaded late | `MODULES=(i915)` in mkinitcpio (CachyOS: rebuild with `limine-mkinitcpio`) |
| Render nodes swap order between boots | Brave/mpv/Firefox could decode on the Radeon | point them at `/dev/dri/by-path/pci-0000:00:02.0-render` (Brave `--render-node-override`, mpv `vaapi-device`, Firefox `MOZ_DRM_DEVICE` in `~/.config/environment.d`) |
| mpv had no config | software decoding | `~/.config/mpv/mpv.conf` `hwdec=vaapi` |
| NetworkManager auto profile for the internal T2 link; two mDNS stacks (avahi + resolved), LLMNR spam in UFW log | noise | `no-auto-default=t2_ncm` (t2linux wiki), resolved `MulticastDNS=no LLMNR=no` |
| `apple-bce` in modules-load (renamed) | boot error | `t2bce_vhci` |
| KDE Wallet popup with autologin | can't auto-unlock | wallet disabled; Brave `--password-store=basic` |
| GPU setup could break on a kernel update | gmux/i915/amdgpu live in the kernel | `IgnorePkg = linux-cachyos linux-cachyos-headers linux-firmware linux-firmware-*` (update deliberately, then test); LTS kernel and Mesa keep updating. Pacman hook `files/95-mbp-igpu-entries.hook` re-syncs the EFI-stub entries after kernel/Limine updates |

**Left as is (explained):** Radeon can't runtime-suspend (Apple firmware gives no ATPX/_PR3; ~3 W idle); amdgpu EDID errors on its disconnected eDP (panel muxed to Intel); `Failed to find VBIOS tables` (no Intel VBT on Macs); Bluetooth runs on ROM firmware (no `BCM.hcd`); Wi-Fi Direct unsupported; old Limine 12.9.3 at `EFI\BOOT\BOOTX64.EFI` kept (proven to boot; updating it untested with `timeout: 0`); NVMe 306 unsafe shutdowns (history), 0 media errors, 1 % used.

---

## 16. Whole-system freeze: Intel GPU hang (after switching the screen to the iGPU)

**Circumstance.** ~40 min after boot, while Firefox played YouTube, the Mac froze completely (no screen updates, no
network ping) and needed a hard power-off.

**Diagnosis** (previous boot's journal):
```
i915 0000:00:02.0: [drm] Resetting rcs0 for preemption time out
i915 0000:00:02.0: [drm] *ERROR* GT0: rcs0 reset request timed out
i915 0000:00:02.0: [drm] GPU HANG: ecode 9:1:85d7fffa, in Renderer [pid]   (Firefox's WebRender process)
```
The render engine hung and the **reset itself failed**, taking the system down. First hang in all logged boots; it began
after enabling `intel_iommu=on` (t2linux recommendation) together with the iGPU driving the screen - the kernel then logs
`VT-d active for gfx access`. IOMMU translation for gen9/9.5 Intel graphics is a long-known source of i915 hangs.

**Fix.** `intel_iommu=on,igfx_off` (IOMMU stays on for everything else, e.g. the T2 devices) and `i915.enable_psr=0`
(Panel Self Refresh on the Apple eDP panel is another frequent cause of i915 freezes; negligible power cost).

**Check.** `VT-d active for gfx access` no longer in `dmesg`; `/sys/module/i915/parameters/enable_psr` = 0. If a hang
ever repeats: `screen-gpu amd` (Radeon drives the screen again) and report the `GPU HANG` line.

---

## 17. Speakers: fuzz on videos, painful at max, then more bass (29 Nov 2026)

**Circumstance.** "Lack of bass." After a max-bass try: "constant noise while a video plays", "hurts the ear at max
volume", and a crack when pausing or closing Firefox.

**Diagnosis** (recorded at the hardware sink monitor, then with a USB mic — FIFINE K669 — 10–20 cm from the grille):
- The fix-4 gains (+25 dB woofers, +27 dB tweeters) push normal content far above full scale, so both limiters were
  squashing almost all the time → fuzz on video sound and harsh, painful highs at max. Not dropouts: `pw-top` showed 0
  errors; idle output is digital silence, so the hiss heard when idle is the amplifier itself while the speakers are on.
- **Pause crack.** 12 scripted start/stop cycles (`pw-play`) and ~25 real Firefox play/pause cycles: every stop goes to
  clean silence in the signal, no burst or replayed buffer afterwards. The mic shows a short (~2 ms) click exactly at the
  stop, quieter than a drum hit. Cause: the player (Firefox) cuts the sound instantly with no fade-out; the system can't
  add one, because it only learns of the pause after the sound is gone. Keeping the speakers always on did not remove it,
  and added idle hiss → reverted.
- The stock `t2-apple-audio-dsp` graph (no gain, no bass) was tried again: clean but too quiet and thin.

**Fix.** `files/patch-dsp-graph.py` now builds the "balanced" graph:
- woofers ×7.1 (+17 dB), tweeters ×6.3 (+16 dB) — 8 and 11 dB less than fix 4; limiters release in 250 ms;
- virtual bass (bankstown) `amt 4.6, sat 1.5/1.5, blend 0.8, 30–200 Hz` + **+3.5 dB low shelf at 120 Hz**;
- `files/audio/pipewire-60-fixed-quantum.conf`: 48 kHz, quantum fixed at 2048 (Firefox asks for 2048, the graph used to
  drop back to 1024 on stop — the T2 path is no longer re-clocked on every play/pause);
- `files/audio/wireplumber-60-t2-speakers-buffer.conf`: `api.alsa.headroom` / `period-size` 1024 on the raw T2 node
  (`alsa_output.hw_t2-16_1_0` on current UCM; older setups name it `…platform-sound.RawSpeakers`).
Speakers still suspend when idle (default), so no idle hiss.

**Check.** The patched stock graph is node-for-node identical to the one in use. PipeWire test-loads it with no errors;
the settings survive a reboot. Owner: no fuzz, fine at max volume, bass good; a faint click on pause remains (player).

**Undo.** Re-run the patcher with `--woofer-gain 17.8 --tweeter-gain 22.4` for the old loud version, or reinstall the stock
graph from `t2-apple-audio-dsp`; delete the two `60-*.conf` files from `~/.config/pipewire` / `~/.config/wireplumber`.

---

## 18. Everything on the Radeon — Intel iGPU off (owner's choice, 27–29 Nov 2026)

After the i915 freeze (fix 16) the owner chose the simplest, most stable setup: **the AMD Radeon drives the screen and
does all graphics; the Intel UHD 630 stays hidden.** This is the plain `protocol: linux` boot entry, which does not call
Apple's `set_os`, so the firmware hides the iGPU (`lspci` shows only the Radeon; `card1-eDP-1` is the panel).
`files/screen-gpu plain` selects it (now the default); `screen-gpu intel` / `amd` still switch to the iGPU setups of
[IGPU.md](IGPU.md). Cost: ~3 W more at idle than Intel-on-screen (the Radeon can't runtime-suspend on these Macs).
Video decoding is done by the Radeon (VA-API: H.264, HEVC, VP9; no AV1).
