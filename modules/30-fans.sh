# DESC: Fans from real temperatures only (CPU/GPU/SSD), ignoring bad SMC drive sensors - tested before enabling
smc_hwmon >/dev/null || { warn "no SMC hwmon - skipped"; return 0; }
for old in t2fanrd fan-curve; do
  systemctl list-unit-files "$old.service" --no-legend 2>/dev/null | grep -q . && { info "disabling $old (only one fan controller may run)"; run sudo systemctl disable --now "$old.service"; }
done
run sudo install -m 755 "$KIT_DIR/files/mbp-fans" /usr/local/bin/mbp-fans
if [ "$DRY_RUN" = 1 ] || sudo /usr/local/bin/mbp-fans --test; then
  put_file /etc/systemd/system/mbp-fans.service <<'U'
[Unit]
Description=Fan control from real temperatures (ignores bad SMC drive sensors)
After=systemd-modules-load.service mbp-powercap.service
[Service]
Environment=MBP_FANS_LOW=50 MBP_FANS_HIGH=82
ExecStart=/usr/local/bin/mbp-fans
Restart=always
RestartSec=2
[Install]
WantedBy=multi-user.target
U
  run sudo systemctl daemon-reload; run sudo systemctl enable --now mbp-fans
else
  warn "SMC ignores fan speed requests on this machine - fans stay automatic"
fi
