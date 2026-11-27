# DESC: Put the GPU to work - hardware video decoding in Firefox/Chromium/Brave/mpv, AV1 hidden (Navi 14 can't decode it)
pkg_install vainfo
command -v vainfo >/dev/null && vainfo 2>/dev/null | grep -qE 'VAProfile(VP9|H264)' && info "VA-API works: $(vainfo 2>/dev/null | sed -n 's/.*Driver version: //p' | head -1)"
# Firefox: every profile
for p in "$HOME"/.mozilla/firefox/*.default* "$HOME"/.config/mozilla/firefox/*.default*; do
  [ -d "$p" ] || continue
  if [ "$DRY_RUN" = 1 ]; then info "[dry-run] would write $p/user.js"; continue; fi
  cat >"$p/user.js" <<'F'
// MacBookPro16,1 kit: GPU (VA-API) video decoding on the Radeon Pro 5500M - cooler CPU
user_pref("media.ffmpeg.vaapi.enabled", true);
user_pref("media.hardware-video-decoding.force-enabled", true);
user_pref("gfx.webrender.all", true);
// Navi 14 has no AV1 hardware decoder: hide AV1 so YouTube sends VP9 (hardware-decoded) instead of CPU-heavy AV1
user_pref("media.av1.enabled", false);
F
  info "Firefox profile tuned: $(basename "$p")"
done
# Chromium family: flags files (read by the Arch/AUR launchers; on other distros add the flags to the .desktop Exec line)
for f in brave-flags.conf chromium-flags.conf chrome-flags.conf; do
  if [ "$DRY_RUN" = 1 ]; then info "[dry-run] would write ~/.config/$f"; continue; fi
  cat >"$HOME/.config/$f" <<'F'
--enable-features=AcceleratedVideoDecodeLinuxGL,AcceleratedVideoDecodeLinuxZeroCopyGL,AcceleratedVideoEncoder,VaapiIgnoreDriverChecks
--disable-features=Dav1dVideoDecoder
--ozone-platform-hint=auto
F
done
info "Chromium-based browsers rename these flags often: verify in chrome://media-internals (kVideoDecoderName = VaapiVideoDecoder / VideoDecoderPipeline). Firefox is the most reliable for GPU video on Linux."
# mpv
if [ "$DRY_RUN" != 1 ]; then mkdir -p "$HOME/.config/mpv"; grep -qs '^hwdec' "$HOME/.config/mpv/mpv.conf" || printf 'hwdec=vaapi\nvo=gpu-next\n' >>"$HOME/.config/mpv/mpv.conf"; fi
