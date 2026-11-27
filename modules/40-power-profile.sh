# DESC: Balanced power mode that survives reboots (cool idle, full boost when busy)
for s in cpu-performance cpupower; do
  systemctl is-enabled "$s.service" >/dev/null 2>&1 && { info "disabling $s.service (it forces a fixed CPU governor at boot)"; run sudo systemctl disable --now "$s.service"; }
done
if command -v powerprofilesctl >/dev/null; then run sudo powerprofilesctl set balanced
elif command -v tuned-adm >/dev/null; then run sudo tuned-adm profile balanced
else warn "no power-profiles-daemon/tuned - install one for desktop power modes"; fi
if [ -n "${XDG_CURRENT_DESKTOP:-}" ] && command -v kwriteconfig6 >/dev/null; then   # KDE re-applies its own profile per power state
  for g in AC Battery LowBattery; do run kwriteconfig6 --file powerdevilrc --group $g --group Performance --key PowerProfile balanced; done
fi
