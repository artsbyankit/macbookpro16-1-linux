#!/usr/bin/env bash
# MacBookPro16,1 (16" 2019, Apple T2) Linux tune-up kit - make Linux feel like macOS did on this hardware.
#
#   ./install.sh                 interactive: pick modules
#   ./install.sh --all           every safe module (no-battery fixes only if the battery is detected as dead)
#   ./install.sh --dry-run ...   show exactly what would change, change nothing
#   ./install.sh MODULE...       run only these (names from modules/, e.g. 30-fans 60-audio-dsp)
#   ./install.sh --list          list modules
#
# Every module is safe to run again. Read docs/FIXES.md for what each one does and why.
set -u   # no pipefail: "cmd | grep -q" would report false failures (grep exits early)
KIT_DIR="$(cd "$(dirname "$0")" && pwd)"; export KIT_DIR
. "$KIT_DIR/lib/common.sh"

ALL=0; LIST=0; PICK=()
for a in "$@"; do
  case $a in
    --dry-run) DRY_RUN=1 ;;
    --all) ALL=1 ;;
    --list) LIST=1 ;;
    -h|--help) sed -n 2,10p "$0"; exit 0 ;;
    *) PICK+=("$a") ;;
  esac
done
export DRY_RUN

mods=()
for m in "$KIT_DIR"/modules/*.sh; do mods+=("$(basename "$m" .sh)"); done
desc() { sed -n 's/^# DESC: //p' "$KIT_DIR/modules/$1.sh"; }

if [ $LIST = 1 ]; then for m in "${mods[@]}"; do printf '  %-18s %s\n' "$m" "$(desc "$m")"; done; exit 0; fi

say "Machine: $(dmi_product)   distro: ${PRETTY_NAME:-unknown} (family: $PKG_FAMILY)   kernel: $(uname -r)"
is_t2_mac || die "This is not an Apple T2 Mac - stopping."
is_mbp161 || warn "Built and tested on MacBookPro16,1. Your model ($(dmi_product)) is a T2 Mac too: most modules apply, but check docs/HARDWARE.md."
battery_dead && warn "Battery reads 0 % / not charging - the no-battery protections (power cap, power-loss safety) will be applied."
[ "$DRY_RUN" = 1 ] && warn "DRY RUN - nothing will be changed."

run_list=()
if [ ${#PICK[@]} -gt 0 ]; then run_list=("${PICK[@]}")
elif [ $ALL = 1 ]; then run_list=("${mods[@]}")
else
  for m in "${mods[@]}"; do
    read -r -p "  Run $m - $(desc "$m")? [Y/n] " ans
    case ${ans:-y} in [Yy]*) run_list+=("$m") ;; esac
  done
fi

# sudo only when a module will change something (check/report modules are read-only)
needs_sudo=0; for m in "${run_list[@]}"; do case ${m%.sh} in 10-check|90-cleanup-report) ;; *) needs_sudo=1 ;; esac; done
if [ "$DRY_RUN" != 1 ] && [ $needs_sudo = 1 ]; then sudo true || die "sudo is needed"; fi

failed=()
for m in "${run_list[@]}"; do
  f="$KIT_DIR/modules/${m%.sh}.sh"; [ -f "$f" ] || { warn "no module $m"; continue; }
  say "[$m] $(desc "${m%.sh}")"
  if ( . "$f" ); then saved; else warn "$m reported a problem (see above) - continuing"; failed+=("$m"); fi
done

echo
if [ ${#failed[@]} -eq 0 ]; then say "All done. Restart once so every change is active."
else warn "Finished with problems in: ${failed[*]} - see docs/TROUBLESHOOTING.md"; fi
