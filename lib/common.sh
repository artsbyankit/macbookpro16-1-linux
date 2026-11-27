# shellcheck shell=bash
# Shared helpers for the MacBookPro16,1 Linux kit. Sourced by install.sh and modules/*.sh.

KIT_DIR="${KIT_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
DRY_RUN="${DRY_RUN:-0}"

say()  { printf '\033[1m==> %s\033[0m\n' "$*"; }
info() { printf '    %s\n' "$*"; }
warn() { printf '\033[33m!!  %s\033[0m\n' "$*" >&2; }
die()  { printf '\033[31mxx  %s\033[0m\n' "$*" >&2; exit 1; }

# run a command, or only print it with --dry-run
run() {
  if [ "$DRY_RUN" = 1 ]; then printf '    [dry-run] %s\n' "$*"; else "$@"; fi
}
# write stdin to a root-owned file (mode 644), or show it with --dry-run
put_file() {  # put_file /path [mode]
  local dst=$1 mode=${2:-644} tmp
  tmp=$(mktemp); cat >"$tmp"
  if [ "$DRY_RUN" = 1 ]; then printf '    [dry-run] would write %s:\n' "$dst"; sed 's/^/        | /' "$tmp"; rm -f "$tmp"; return; fi
  sudo install -D -m "$mode" "$tmp" "$dst"; rm -f "$tmp"
}
# flush to disk after every step: on a Mac with a dead battery a power cut can lose seconds-old writes
saved() { [ "$DRY_RUN" = 1 ] || sync; }

# ---------- hardware ----------
dmi_product() { cat /sys/class/dmi/id/product_name 2>/dev/null; }
is_mbp161()   { [ "$(dmi_product)" = "MacBookPro16,1" ]; }
is_t2_mac()   { lspci -nn 2>/dev/null | grep -q '106b:1801'; }          # Apple T2 Bridge Controller
hwmon_by_name() { local h; for h in /sys/class/hwmon/hwmon*; do [ "$(cat "$h/name" 2>/dev/null)" = "$1" ] && { echo "$h"; return 0; }; done; return 1; }
smc_hwmon()   { hwmon_by_name macsmc_hwmon || hwmon_by_name applesmc; }   # new macsmc driver (kernel 7.x) or older applesmc
battery_dead() {                                                         # 0 % and not charging while on mains = no usable battery
  local b
  for b in /sys/class/power_supply/*; do
    [ "$(cat "$b/type" 2>/dev/null)" = Battery ] || continue
    [ "$(cat "$b/capacity" 2>/dev/null)" = 0 ] && return 0
  done
  return 1
}

# ---------- distro / packages ----------
. /etc/os-release 2>/dev/null || true
DISTRO_ID="${ID:-unknown}"; DISTRO_LIKE="${ID_LIKE:-}"
pkg_family() {
  case " $DISTRO_ID $DISTRO_LIKE " in
    *" arch "*|*" cachyos "*|*" endeavouros "*|*" manjaro "*) echo arch ;;
    *" fedora "*|*" rhel "*) echo fedora ;;
    *" debian "*|*" ubuntu "*) echo debian ;;
    *" opensuse"*|*" suse "*) echo suse ;;
    *" nixos "*) echo nixos ;;
    *) echo unknown ;;
  esac
}
PKG_FAMILY=$(pkg_family)

# pkg name mapping: logical name -> per-family package name ("-" = not packaged there)
pkg_name() {
  local f=$PKG_FAMILY
  case "$1" in
    lsp-plugins) case $f in arch) echo lsp-plugins-lv2;; debian) echo lsp-plugins-lv2;; fedora) echo lsp-plugins-lv2;; suse) echo lsp-plugins;; *) echo -;; esac ;;
    swh-plugins) case $f in arch) echo swh-plugins;; debian) echo swh-lv2;; fedora) echo ladspa-swh-plugins;; suse) echo swh-plugins;; *) echo -;; esac ;;
    msr-tools)   case $f in arch|debian|fedora|suse) echo msr-tools;; *) echo -;; esac ;;
    git)         echo git ;;
    vainfo)      case $f in arch) echo libva-utils;; debian) echo vainfo;; fedora) echo libva-utils;; suse) echo libva-utils;; *) echo -;; esac ;;
    *) echo "$1" ;;
  esac
}
pkg_install() {   # pkg_install logical-name...
  local names=() n
  for n in "$@"; do n=$(pkg_name "$n"); [ "$n" = - ] || names+=("$n"); done
  [ ${#names[@]} -eq 0 ] && return 0
  case $PKG_FAMILY in
    arch)   run sudo pacman -S --needed --noconfirm "${names[@]}" ;;
    debian) run sudo apt-get install -y "${names[@]}" ;;
    fedora) run sudo dnf install -y "${names[@]}" ;;
    suse)   run sudo zypper --non-interactive install "${names[@]}" ;;
    nixos)  warn "NixOS: add these to your configuration.nix instead: ${names[*]}"; return 0 ;;
    *)      warn "Unknown distro - please install manually: ${names[*]}"; return 0 ;;
  esac
}
# AUR helper for Arch-family only
aur_install() {
  [ "$PKG_FAMILY" = arch ] || return 1
  local h; for h in paru yay; do command -v $h >/dev/null && { run $h -S --needed --noconfirm "$@"; return; }; done
  warn "No AUR helper (paru/yay) found - install '$*' from the AUR yourself"; return 1
}
# Arch: another pacman (e.g. an automatic updater at boot) holds the lock -> wait instead of failing
wait_pkg_lock() {
  [ "$PKG_FAMILY" = arch ] || return 0
  local i; for i in $(seq 1 120); do [ -e /var/lib/pacman/db.lck ] || return 0; [ $i = 1 ] && info "package manager busy (another update running) - waiting..."; sleep 5; done
  warn "pacman lock still present after 10 min - if no pacman is running, it is stale: sudo rm /var/lib/pacman/db.lck"
}
