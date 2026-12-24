#!/usr/bin/env python3
from pathlib import Path

root = Path(__file__).resolve().parents[2]
installer = (root / "installer/lib/lunaos-install").read_text()
tui = (root / "installer/bin/lunaos-installer").read_text()
builder = (root / "installer/build-iso.sh").read_text()

required = {
    "whole-disk check": 'lsblk -dnro TYPE "$DISK"' in installer,
    "explicit disk erase confirmation": 'LUNAOS_DISK_ERASE_CONFIRM' in installer,
    "minimum disk size guard": '16 * 1024 * 1024 * 1024' in installer,
    "UEFI bootloader": '--target=x86_64-efi' in installer,
    "legacy BIOS bootloader": '--target=i386-pc' in installer,
    "Debian bootstrap": 'debootstrap --arch=amd64' in installer,
    "experimental status disclosure": 'not yet delivered by this preview' in installer,
    "TUI destructive confirmation": 'FINAL DISK CONFIRMATION' in tui,
    "hybrid ISO output": 'iso-hybrid' in builder,
    "GRUB 2 BIOS and UEFI live boot": '--bootloaders grub-pc,grub-efi' in builder,
}
failed = [name for name, passed in required.items() if not passed]
for name, passed in required.items():
    print(f"{'PASS' if passed else 'FAIL'} {name}")
if failed:
    raise SystemExit(f"{len(failed)} installer checks failed")
