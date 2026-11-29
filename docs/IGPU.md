# Intel iGPU for the screen, Radeon on demand

**Status on the test machine (MacBookPro16,1, CachyOS, kernel 7.3, Limine 12): working, but no longer the default.**
The owner runs **everything on the AMD Radeon with the Intel iGPU hidden** (`screen-gpu plain`, the default) after the
i915 freeze in [FIXES 16](FIXES.md) — see FIXES 18. This page stays as the how-to for the optional Intel setup.

macOS drives the internal display with the Intel UHD 630 and wakes the Radeon only for heavy work ("automatic graphics
switching"). Linux can do the same once two things happen:

1. **Reveal the iGPU.** Apple firmware hides it (no `00:02.0` in `lspci`) unless the booting OS calls Apple's `set_os`
   protocol before the kernel starts. The **Linux kernel's EFI stub does this by itself** on dual-GPU Macs (check:
   `strings vmlinuz | grep apple_set_os` shows the stub's error messages). So the kernel just has to be started *through
   its EFI stub*:
   - systemd-boot, rEFInd, GRUB (EFI handover) - already do; nothing to change.
   - **Limine `protocol: linux` skips the stub** → iGPU stays hidden. Fix: boot the same kernel with **`protocol: efi`**
     (Limine chainloads `vmlinuz` as an EFI program, the initramfs is passed as `initrd=` on the command line).
     `tools/limine-igpu-entries.py` writes these entries for you.
2. **Make it drive the screen:** kernel parameter `apple_gmux.force_igd=1` (or `/etc/modprobe.d/apple-gmux.conf`:
   `options apple-gmux force_igd=y`). The kernel log then says `apple_gmux: Switching to IGD`.

## How it was done (and tested without risk)

```bash
sudo tools/limine-igpu-entries.py                 # adds "<OS> (EFI, AMD screen)" and "<OS> (EFI, Intel screen)"
sudo tools/limine-igpu-entries.py --oneshot "CachyOS (EFI, AMD screen)" && sudo systemctl reboot
```
The **one-shot** (Boot Loader Interface variable `LoaderEntryOneShot`) boots an entry once, with no menu and no need to
be at the keyboard. If it fails, power-cycle: the one-shot is used up and the normal default boots. Steps used:

| Boot | Result |
|---|---|
| EFI stub, no force_igd | `00:02.0 Intel UHD Graphics 630` appears, `i915` loads, Radeon still drives the screen. Desktop fine. |
| EFI stub + `apple_gmux.force_igd=1` | `Switching to IGD`; Intel eDP enabled, Radeon eDP disabled; brightness via `gmux_backlight` works. |

Select with `files/screen-gpu intel` (it edits `default_entry`). Back to the default: `screen-gpu plain` (Radeon only, iGPU hidden), restart.

## Measured (idle, desktop, room ~30 °C)
- Radeon idle while Intel drives the screen: **~2.6–3 W, 51 °C**; whole Mac (SMC `PSTR`) **~16.8 W**.
- Video: Intel VA-API (`iHD`) decodes H.264, HEVC, VP9 (8/10-bit); no AV1 on either GPU → keep AV1 off in the browser.

## Using the Radeon for heavy apps
- Per app, any time: KDE right-click → **"Run using dedicated graphics card"** (needs `switcheroo-control` running).
- Always: list `.desktop` names in `~/.config/amd-apps.list` and run **`files/amd-apps`** (adds
  `PrefersNonDefaultGPU=true`). Re-run after app updates (the kit's weekly updater does).
- Once from a terminal: `amd-apps run blender`, or `DRI_PRIME=1 <app>` (OpenGL and Vulkan).
- Blender: viewport/EEVEE run on the Radeon this way. Cycles GPU render needs AMD HIP (ROCm); the 5500M (gfx1012,
  RDNA1) is not officially supported by ROCm - expect CPU rendering unless you try it yourself.

## Caveats
- The `protocol: efi` entries are **manual**: `limine-update` keeps them, but their `cmdline` is a copy - re-run
  `tools/limine-igpu-entries.py` after changing kernel parameters. Paths are stable across kernel updates.
- External displays are wired to the Radeon (it wakes for them).
- t2linux notes: black screen after resume → try `i915.enable_guc=3` (or 2). "Toggling dGPU power doesn't work"
  (vgaswitcheroo OFF) - not used here; the Radeon just idles.
- i915 logs `Failed to find VBIOS tables (VBT)` - normal on Macs.
- **Use `intel_iommu=on,igfx_off` and `i915.enable_psr=0`** with the Intel screen: plain `intel_iommu=on` led to a GPU
  hang with a failed reset (whole-system freeze) - FIXES 16.

## Undo
`screen-gpu amd` (Radeon drives the screen, iGPU still visible) or set `default_entry` back to the generated
`protocol: linux` entry (iGPU hidden again), then restart.
