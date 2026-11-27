# DESC: Power-cut safety - write data to disk within ~5 s instead of 30 s (important without a battery)
put_file /etc/sysctl.d/90-mbp-powerloss.conf <<'S'
# Little unwritten data in memory: a power cut loses seconds, not half a minute (MacBookPro16,1 kit)
vm.dirty_background_bytes = 16777216
vm.dirty_bytes = 67108864
vm.dirty_expire_centisecs = 500
vm.dirty_writeback_centisecs = 300
S
run sudo sysctl --system >/dev/null
