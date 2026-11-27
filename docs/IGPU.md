# Optional: Intel iGPU for the screen, Radeon on demand (advanced)

macOS drives the internal display with the Intel UHD 630 and wakes the Radeon only for heavy work ("automatic graphics
switching") — cooler and quieter. On Linux this needs two things:

1. **Reveal the iGPU.** Apple firmware hides it unless the booting OS says it is macOS ("apple-set-os"). Kernels booted
   through the **EFI stub** (systemd-boot, rEFInd, GRUB with EFI handover) can do this; bootloaders that use the Linux
   boot protocol directly (e.g. **Limine**) skip it. rEFInd can also do it with `spoof_osx_version 10.15` in `refind.conf`.
   Check with `lspci -s 00:02.0` — the iGPU must appear there.
2. **Make it primary.** `/etc/modprobe.d/apple-gmux.conf`: `options apple-gmux force_igd=y` (or kernel parameter
   `apple_gmux.force_igd=1`). Verify: `glxinfo | grep "OpenGL renderer"` → Intel. Run heavy apps on the Radeon with
   `DRI_PRIME=1 <app>`.

**Known issues (t2linux):** black screen after resume (try `i915.enable_guc=3`, or 2); external displays are wired to the
Radeon; "toggling dGPU power doesn't work" (state page) even though a vgaswitcheroo `amdgpu-off.service` is documented.
Benefit reported: idle power "from around 20 to 9 Watts".

**Do it safely:** add a **second boot entry** with the change and keep your normal entry as default. If the new entry
shows a black screen, reboot and pick the old one. The kit does **not** apply this automatically.
