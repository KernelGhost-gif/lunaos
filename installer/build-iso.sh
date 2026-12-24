#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
set -Eeuo pipefail

ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
INSTALLER="$ROOT/installer"
OUT_DIR=${1:-"$ROOT/dist"}
# Resolve relative output paths before entering the temporary live-build tree.
mkdir -p "$OUT_DIR"
OUT_DIR=$(cd "$OUT_DIR" && pwd)
WORK_DIR=$(mktemp -d "${TMPDIR:-/tmp}/lunaos-live-build.XXXXXX")
cleanup() { rm -rf "$WORK_DIR"; }
trap cleanup EXIT

[[ $EUID -eq 0 ]] || { echo 'Run with sudo: sudo ./installer/build-iso.sh' >&2; exit 1; }
command -v lb >/dev/null 2>&1 || { echo 'live-build is required.' >&2; exit 1; }

cd "$WORK_DIR"
lb config \
    --mode debian \
    --distribution trixie \
    --architectures amd64 \
    --binary-images iso-hybrid \
    --bootloaders grub-pc,grub-efi \
    --archive-areas 'main contrib non-free-firmware' \
    --apt-recommends false \
    --debian-installer none \
    --security false \
    --linux-packages none \
    --initsystem systemd \
    --iso-application 'LunaOS Experimental Installer' \
    --iso-publisher 'LunaOS Project' \
    --iso-volume 'LUNAOS_TUI_01' \
    --bootappend-live 'boot=live components username=luna hostname=lunaos quiet'

mkdir -p config/package-lists \
    config/includes.chroot/usr/local/bin \
    config/includes.chroot/usr/local/sbin \
    config/includes.chroot/etc/skel \
    config/includes.chroot/etc/systemd/system/getty@tty1.service.d \
    config/includes.chroot/etc/sudoers.d
cat > config/package-lists/lunaos-installer.list.chroot <<'PACKAGES'
live-boot
live-config
live-config-systemd
systemd-sysv
sudo
whiptail
util-linux
parted
dosfstools
e2fsprogs
debootstrap
grub2-common
grub-pc-bin
grub-efi-amd64-bin
efibootmgr
network-manager
wpasupplicant
iproute2
udev
ca-certificates
linux-image-amd64
PACKAGES
install -m 0755 "$INSTALLER/bin/lunaos-installer" config/includes.chroot/usr/local/bin/lunaos-installer
install -m 0755 "$INSTALLER/lib/lunaos-install" config/includes.chroot/usr/local/sbin/lunaos-install
cat > config/includes.chroot/etc/skel/.bash_profile <<'PROFILE'
if [ "$(tty 2>/dev/null || true)" = /dev/tty1 ] && [ -z "${LUNAOS_TUI_STARTED:-}" ]; then
    export LUNAOS_TUI_STARTED=1
    /usr/local/bin/lunaos-installer || true
fi
PROFILE
cat > config/includes.chroot/etc/systemd/system/getty@tty1.service.d/autologin.conf <<'GETTY'
[Service]
ExecStart=
ExecStart=-/sbin/agetty --autologin luna --noclear %I $TERM
GETTY
cat > config/includes.chroot/etc/sudoers.d/lunaos-installer <<'SUDOERS'
Defaults:luna env_keep += "LUNAOS_DISK_ERASE_CONFIRM"
luna ALL=(root) NOPASSWD: /usr/local/sbin/lunaos-install
SUDOERS
chmod 0440 config/includes.chroot/etc/sudoers.d/lunaos-installer

lb build
ISO=$(find "$WORK_DIR" -maxdepth 1 -type f \
    \( -name '*.hybrid.iso' -o -name 'live-image-amd64.iso' \) | head -n 1)
[[ -n "$ISO" && -s "$ISO" ]] || { echo 'live-build did not produce an ISO.' >&2; exit 1; }
mkdir -p "$OUT_DIR"
cp "$ISO" "$OUT_DIR/lunaos-installer-amd64.iso"
sha256sum "$OUT_DIR/lunaos-installer-amd64.iso" > "$OUT_DIR/lunaos-installer-amd64.iso.sha256"
echo "Created: $OUT_DIR/lunaos-installer-amd64.iso"
