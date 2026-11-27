#!/usr/bin/env python3
"""Add Intel-iGPU boot entries to a Limine config (MacBookPro16,1 / dual-GPU T2 Macs).

Why: Apple firmware hides the Intel iGPU unless the OS calls Apple's "set_os" at boot. The Linux kernel's own EFI
stub does that on dual-GPU Macs, but Limine's normal `protocol: linux` skips the stub. This adds two entries that
boot the SAME kernel and initramfs through the EFI stub (`protocol: efi`):

  "<OS> (EFI, AMD screen)"    iGPU visible, Radeon still drives the screen
  "<OS> (EFI, Intel screen)"  + apple_gmux.force_igd=1: Intel drives the screen, Radeon used on demand

Your existing entries are untouched and stay the default. Test an entry ONCE without a menu:
  sudo tools/limine-igpu-entries.py --oneshot "CachyOS (EFI, Intel screen)" && sudo systemctl reboot
If the screen stays black, power-cycle: the one-shot is used up and the normal default boots.
When happy: files/screen-gpu intel   (or edit default_entry yourself).

Usage: sudo tools/limine-igpu-entries.py [--conf /boot/limine.conf] [--name CachyOS] [--oneshot ENTRY]
Re-running replaces the two entries (do it after changing kernel parameters: their cmdline is copied, not linked).
"""
import argparse, re, shutil, sys, time

ap = argparse.ArgumentParser()
ap.add_argument('--conf', default='/boot/limine.conf')
ap.add_argument('--name', default=None, help='label prefix (default: first OS folder name)')
ap.add_argument('--oneshot', default=None, help='boot this entry once on next start (Boot Loader Interface)')
a = ap.parse_args()

def oneshot(entry):
    # Limine identifies entries by name with spaces and punctuation turned into '-'
    ident = re.sub(r'[^A-Za-z0-9.]', '-', entry)
    var = '/sys/firmware/efi/efivars/LoaderEntryOneShot-4a67b082-0a4c-41cf-b6c7-440b29bb8c4f'
    data = b'\x07\x00\x00\x00' + (ident + '\0').encode('utf-16-le')
    with open(var, 'wb') as f:   # efivarfs needs one single write
        f.write(data)
    print(f'next start only: {ident}')

if a.oneshot:
    oneshot(a.oneshot); sys.exit()

s = open(a.conf).read()
m = re.search(r'^/\+?([^\n/]+)\n(?:.*\n)*?\s*protocol: linux\n(?:.*\n)*?\s*module_path: (\S+)\n\s*path: (\S+)\n\s*cmdline: (.*)\n', s, re.M)
if not m:
    sys.exit('no "protocol: linux" entry with module_path/path/cmdline found - nothing changed')
osname = a.name or m.group(1).strip()
initrd = m.group(2).split('#')[0]
kernel = m.group(3).split('#')[0]
cmd = re.sub(r'\s*apple_gmux\.force_igd=\S+', '', m.group(4))
esp_rel = lambda p: '\\' + p.split('():/', 1)[1].replace('/', '\\')

def entry(label, extra, note):
    return (f'/{label}\ncomment: Manual entry (limine-igpu-entries.py). {note}\nprotocol: efi\npath: {kernel}\n'
            f'cmdline: initrd={esp_rel(initrd)} {cmd}{extra}\n')

amd, intel = f'{osname} (EFI, AMD screen)', f'{osname} (EFI, Intel screen)'
for lbl in (amd, intel):   # drop old copies
    s = re.sub(r'\n?/' + re.escape(lbl) + r'\n(?:(?!/).*\n?)*', '\n', s)
s = s.rstrip('\n') + '\n\n' + entry(amd, '', 'EFI stub boot: iGPU revealed, Radeon drives the screen.') \
    + '\n' + entry(intel, ' apple_gmux.force_igd=1', 'EFI stub boot: Intel drives the screen, Radeon on demand.')
shutil.copy2(a.conf, f'{a.conf}.bak-{int(time.time())}')
open(a.conf, 'w').write(s)
print(f'added: "{amd}", "{intel}" (backup next to {a.conf})')
