# Troubleshooting

- **"Pacman is currently in use" forever** — check `pgrep -a pacman`. If nothing runs, the lock is stale (power cut):
  `sudo rm /var/lib/pacman/db.lck`. Automatic updaters may hold it right after boot — `80-desktop` delays them.
- **`<pkg>: /usr/... exists in filesystem`** on reinstall — the package's file list was damaged by a power cut:
  `sudo pacman -S --overwrite '*' <pkg>`. Check damage with `pacman -Qkk` (ignore "Permission denied"/checksum-unreadable
  lines for root-only files — run as root for a clean result).
- **No "MacBook Pro T2 DSP Speakers"** — `cat /proc/asound/card0/id` must be `t2-16_1` (udev rename; reboot after
  install). `journalctl --user -u wireplumber` for filter errors. Missing plugin → the graph fails to load: install
  lsp-plugins / swh-plugins (and bankstown, or re-run `60-audio-dsp` which drops the bass stage if it's missing).
- **Sound quiet** — default sink must be `audio_effect.t2-161-speakers` (`pactl set-default-sink …`), not the raw node.
- **Fans stay loud** — `systemctl status mbp-fans`; `cat /sys/module/macsmc_hwmon/parameters/fan_control` must be `Y`;
  make sure no second fan daemon (t2fanrd, fan-curve) runs.
- **Balanced mode resets to performance** — `systemctl list-unit-files | grep -iE 'perf|cpupower'` and disable; set KDE's
  profile in System Settings → Power.
- **Over SSH, commands with `$?` fail on fish** — use `$status`, or run `bash -c '…'`.
- **Sudden power-off** — battery dead? Run `20-power-cap`. Never clear PROCHOT.
