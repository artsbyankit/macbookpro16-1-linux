# DESC: Report (only) packages/services this hardware does not use - removes nothing
info "Installed but not useful on a MacBookPro16,1 (remove only if you are sure you don't need them):"
for p in usb_modeswitch usb-modeswitch nfs-utils nfs-common bind bind9 t2fanrd broadcom-wl broadcom-wl-dkms; do
  case $PKG_FAMILY in
    arch) pacman -Qq "$p" >/dev/null 2>&1 && info "  - $p" ;;
    debian) dpkg -s "$p" >/dev/null 2>&1 && info "  - $p" ;;
    fedora|suse) rpm -q "$p" >/dev/null 2>&1 && info "  - $p" ;;
  esac
done
info "  (never install broadcom-wl: brcmfmac is the right Wi-Fi driver on T2 Macs; t2fanrd conflicts with mbp-fans)"
