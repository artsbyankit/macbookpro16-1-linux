# DESC: No-battery protection - cap CPU power so the charger never browns out (only applied if the battery is dead)
if ! battery_dead && [ "${FORCE_POWERCAP:-0}" != 1 ]; then info "battery looks usable - skipped (FORCE_POWERCAP=1 to apply anyway)"; return 0; fi
[ -d /sys/class/powercap/intel-rapl:0 ] || { warn "no intel-rapl powercap - skipped"; return 0; }
run sudo install -m 755 "$KIT_DIR/files/mbp-powercap" /usr/local/bin/mbp-powercap
put_file /etc/systemd/system/mbp-powercap.service <<'U'
[Unit]
Description=Cap CPU power so the charger can carry the Mac without a battery
DefaultDependencies=no
After=sysinit.target
[Service]
Type=oneshot
ExecStart=/usr/local/bin/mbp-powercap
RemainAfterExit=yes
[Install]
WantedBy=sysinit.target
U
run sudo systemctl daemon-reload; run sudo systemctl enable --now mbp-powercap
info "CPU capped at ${PL1:-30} W sustained / ${PL2:-40} W bursts. NEVER clear BD PROCHOT on a battery-less Mac (docs/FIXES.md)."
