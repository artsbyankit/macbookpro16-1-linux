# DESC: Speakers like macOS - raw 6-speaker output + measured EQ (t2-apple-audio-dsp), louder without squashing, virtual bass
is_mbp161 || { warn "speaker tuning files are for MacBookPro16,1 only - skipped"; return 0; }
grep -q AppleT2 /proc/asound/cards 2>/dev/null || { warn "no T2 audio card - install a T2 kernel first"; return 0; }
wait_pkg_lock
pkg_install git lsp-plugins swh-plugins
if [ "$PKG_FAMILY" = arch ]; then aur_install bankstown || true
else info "virtual bass: install the 'bankstown' LV2 plugin if your distro has it (Fedora/Ubuntu: build from https://github.com/chadmed/bankstown), then re-run this module"; fi
src="${TMPDIR:-/tmp}/t2-apple-audio-dsp"
run rm -rf "$src"; run git clone --depth 1 https://github.com/lemmyg/t2-apple-audio-dsp "$src"
[ "$DRY_RUN" = 1 ] && { info "[dry-run] would patch configs/16_1/graph.json and run install-ucm.sh + install.sh"; return 0; }
python3 "$KIT_DIR/files/patch-dsp-graph.py" "$src/configs/16_1/graph.json"
# the 16,1 microphone DSP needs triforce-lv2; only keep it when available (else the mic node could disappear)
ls /usr/lib*/lv2 2>/dev/null | grep -qi triforce || python3 - "$src/configs/wireplumber.conf" <<'PY'
import re, sys
p = sys.argv[1]; s = open(p).read()
m = re.search(r'\{\s*matches = \[\s*\{ alsa\.id = "t2-16_1", node\.name = "alsa_input\.platform-sound\.RawMics" \}\s*\]\s*actions = \{\s*create-filter = \{[^}]*\}\s*\}\s*\}', s)
if m: open(p, "w").write(s.replace(m.group(0), "# 16_1 mic DSP left out: triforce-lv2 not installed"))
PY
( cd "$src" && ./install-ucm.sh && bash install.sh )
# steady T2 speaker clock: fixed 2048 quantum + bigger ALSA buffer (FIXES 17)
run install -Dm644 "$KIT_DIR/files/audio/pipewire-60-fixed-quantum.conf" "$HOME/.config/pipewire/pipewire.conf.d/60-fixed-quantum.conf"
run install -Dm644 "$KIT_DIR/files/audio/wireplumber-60-t2-speakers-buffer.conf" "$HOME/.config/wireplumber/wireplumber.conf.d/60-t2-speakers-buffer.conf"
systemctl --user restart wireplumber pipewire pipewire-pulse 2>/dev/null || true
info "Choose 'MacBook Pro T2 DSP Speakers' as output (it becomes default after a restart). Never use the 'Raw Speaker' / 'Apple Audio Device' nodes directly."
