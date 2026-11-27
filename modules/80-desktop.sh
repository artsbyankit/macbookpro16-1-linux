# DESC: Desktop: auto-brightness off, no boot-time update collisions, Wi-Fi power-save off
if systemctl list-unit-files iio-sensor-proxy.service --no-legend 2>/dev/null | grep -q .; then
  info "ambient light sensor service masked (auto-brightness off)"; run sudo systemctl mask --now iio-sensor-proxy.service
fi
# Arch/CachyOS weekly auto-update timers with Persistent=true run right at boot and hold the package lock: wait 15 min
for u in $(systemctl list-unit-files --no-legend 2>/dev/null | awk '{print $1}' | grep -E '^(auto-update|.*autoupdate).*\.service$'); do
  info "delaying $u to 15 min after boot"
  put_file "/etc/systemd/system/$u.d/after-boot.conf" <<'C'
[Service]
TimeoutStartSec=infinity
ExecStartPre=/bin/sh -c 'u=$(cut -d. -f1 /proc/uptime); [ "$u" -lt 900 ] && sleep $((900 - u)); true'
C
done
put_file /etc/NetworkManager/conf.d/90-mbp-wifi-powersave-off.conf <<'C'
[connection]
# Broadcom brcmfmac on T2 Macs: power-save causes stalls/drops
wifi.powersave = 2
C
run sudo systemctl daemon-reload
