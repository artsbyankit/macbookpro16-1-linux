# DESC: Power-cut safety - data on disk within ~5 s, logs every 10 s, no 90 s shutdown hangs (important without a battery)
put_file /etc/sysctl.d/90-mbp-powerloss.conf <<'S'
# Little unwritten data in memory: a power cut loses seconds, not half a minute (MacBookPro16,1 kit)
vm.dirty_background_bytes = 16777216
vm.dirty_bytes = 67108864
vm.dirty_expire_centisecs = 500
vm.dirty_writeback_centisecs = 300
S
run sudo sysctl --system >/dev/null

# Logs reach the disk every 10 s (default 5 min) - so the log still shows what happened before a power cut
put_file /etc/systemd/journald.conf.d/90-mbp-powerloss.conf <<'S'
[Journal]
SyncIntervalSec=10s
S
# Shutdown never waits 90 s for a stuck service (default) - important when you shut down and then pull the plug
put_file /etc/systemd/system.conf.d/90-mbp-fast-shutdown.conf <<'S'
[Manager]
DefaultTimeoutStopSec=8s
S
put_file /etc/systemd/user.conf.d/90-mbp-fast-shutdown.conf <<'S'
[Manager]
DefaultTimeoutStopSec=5s
S
run sudo systemctl daemon-reload
run sudo systemctl restart systemd-journald
