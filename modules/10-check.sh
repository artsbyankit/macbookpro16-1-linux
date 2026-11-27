# DESC: Health check - model, T2 kernel support, Wi-Fi/BT firmware, audio, fans, battery (changes nothing)
ok()  { printf '    \033[32mOK\033[0m  %s\n' "$*"; }
bad() { printf '    \033[33m--\033[0m  %s\n' "$*"; }
[ "$(dmi_product)" = MacBookPro16,1 ] && ok "MacBookPro16,1" || bad "model is $(dmi_product)"
if lsmod | grep -qE '^(apple_bce|t2bce|bce)' || ls /sys/bus/pci/drivers 2>/dev/null | grep -qiE 'bce' || grep -q AppleT2 /proc/asound/cards 2>/dev/null; then ok "T2 bridge working (keyboard, trackpad, audio, camera)"; else bad "no T2 bridge driver - install a T2 kernel (docs/DISTROS.md)"; fi
grep -q "AppleT2" /proc/asound/cards 2>/dev/null && ok "T2 audio: $(sed -n 's/.*\(AppleT2[^ ]*\).*/\1/p' /proc/asound/cards | head -1)" || bad "no T2 audio card"
ip link 2>/dev/null | grep -q wlan && ok "Wi-Fi interface present" || bad "no Wi-Fi - firmware from macOS needed (docs/DISTROS.md#wi-fi-and-bluetooth)"
[ -d /sys/class/bluetooth ] && ls /sys/class/bluetooth | grep -q hci && ok "Bluetooth present" || bad "no Bluetooth adapter"
smc_hwmon >/dev/null && ok "SMC sensors/fans via $(basename "$(cat "$(smc_hwmon)/name")")" || bad "no SMC hwmon (fans run on firmware auto only)"
lsmod | grep -q hid_appletb_kbd && ok "Touch Bar keyboard driver" || bad "no Touch Bar driver (kernel >= 6.15 or T2 kernel)"
battery_dead && bad "battery dead (0 %, not charging) - no-battery protections recommended" || ok "battery usable"
grep -qw pm_async=off /proc/cmdline && ok "pm_async=off set" || bad "kernel params intel_iommu=on iommu=pt pm_async=off not set (recommended by t2linux; docs/DISTROS.md#kernel-parameters)"
