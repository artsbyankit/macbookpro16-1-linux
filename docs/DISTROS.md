# Getting a T2 Linux base on your distro

The kit tunes a **working** T2 install. First get keyboard, trackpad, Wi-Fi, audio and fans working with a T2-capable
kernel. Source: the [t2linux wiki](https://wiki.t2linux.org/) (follow it if anything here is out of date).

| Distro | Kernel / base | Notes |
|---|---|---|
| **CachyOS** | stock `linux-cachyos` (has T2 support built in) | Tested. `apple-t2-audio-config`, `apple-bcm-firmware-fetcher` in repos; bankstown in AUR. |
| **Arch / EndeavourOS** | `linux-t2` from the arch-mact2 repo | Add to `/etc/pacman.conf`:<br>`[arch-mact2]`<br>`Server = https://mirror.funami.tech/arch-mact2/os/x86_64`<br>`SigLevel = Never`<br>then `sudo pacman -Syu linux-t2 apple-t2-audio-config apple-bcm-firmware-fetcher`. Guided installer: `t2archinstall`. |
| **Ubuntu / Kubuntu / Mint** | T2 ISO: https://github.com/t2linux/T2-Ubuntu/releases (Mint: https://github.com/t2linux/T2-Mint) | Non-ISO: add the repo from https://github.com/AdityaGarg8/t2-ubuntu-repo, then `sudo apt install linux-t2 apple-t2-audio-config`. Black screen with Ubuntu's GRUB → boot through rEFInd. |
| **Debian / Pop!_OS / Zorin** | t2-ubuntu-repo | `sudo apt install linux-t2 apple-t2-audio-config t2-touchid` |
| **Fedora** | T2 ISO https://github.com/t2linux/fedora-iso/releases, or on vanilla Fedora: | `sudo dnf copr enable sharpenedblade/t2linux`<br>`sudo dnf swap --from-repo="copr:copr.fedorainfracloud.org:sharpenedblade:t2linux" kernel kernel`<br>`sudo dnf install t2linux-release` |
| **NixOS** | `nixos-hardware.nixosModules.apple-t2` | ISO: https://github.com/t2linux/nixos-t2-iso. Use the kit's files as reference for your configuration.nix (the installer only prints package names on NixOS). |

## Kernel parameters

t2linux recommends on every distro: `intel_iommu=on iommu=pt pm_async=off`. **If the Intel iGPU drives the screen**
(docs/IGPU.md) use `intel_iommu=on,igfx_off` instead - see FIXES 16 (GPU hang)

- **GRUB:** add to `GRUB_CMDLINE_LINUX` in `/etc/default/grub`, then `sudo grub-mkconfig -o /boot/grub/grub.cfg`
  (Ubuntu: `sudo update-grub`).
- **systemd-boot:** append to the `options` line in `/boot/loader/entries/*.conf`.
- **Limine (CachyOS):** append to `KERNEL_CMDLINE[default]` in `/etc/default/limine`, then `sudo limine-update`.

## Wi-Fi and Bluetooth

Firmware must come from macOS (Apple doesn't let distros ship it):
- macOS still installed: `get-apple-firmware get_from_macos` (Ubuntu/Debian/NixOS) / `apple-bcm-firmware-fetcher` (Arch).
- macOS removed: `get_from_online` (needs wired internet) or the helper https://wiki.t2linux.org/tools/firmware.sh.
- **Never** install `broadcom-wl` — the right driver is `brcmfmac`.
- Wi-Fi drops with wpa_supplicant ≥ 2.11: use `iwd`, or add `brcmfmac.feature_disable=0x82000` to kernel parameters.
- Bluetooth glitches on 2.4 GHz Wi-Fi: prefer 5 GHz.

## Touch Bar

Built into kernels ≥ 6.15 (`hid-appletb-kbd`, `hid-appletb-bl`, `appletbdrm`). Mode: `/etc/modprobe.d/tb.conf` with
`options hid-appletb-kbd mode=1` (0 = Esc only, 1 = F-keys, 2 = media). Custom layouts: `tiny-dfr`
(`pacman -S tiny-dfr` / `apt install tiny-dfr` / `dnf install rust-tiny-dfr`).

## Touch ID

Ubuntu/Debian only: `sudo apt install t2-touchid` (uses fingers enrolled in macOS).
