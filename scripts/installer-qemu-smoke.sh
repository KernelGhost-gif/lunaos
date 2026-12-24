#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-only
set -Eeuo pipefail

ISO=${1:?usage: installer-qemu-smoke.sh IMAGE.iso [SCREENSHOT.png]}
SCREENSHOT=${2:-screenshots/lunaos-installer.png}
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
mkdir -p "$(dirname "$SCREENSHOT")"
command -v qemu-system-x86_64 >/dev/null
command -v socat >/dev/null
command -v python3 >/dev/null

WORK=$(mktemp -d)
MON="$WORK/monitor.sock"
DISK="$WORK/test-disk.img"
RAW="$WORK/installer.ppm"
LOG="$WORK/qemu.log"
DIAG_LOG="$SCREENSHOT.qemu.log"
QEMU_PID=""
cleanup() {
    local status=$?
    if [[ $status -ne 0 && -f "$LOG" ]]; then
        cp "$LOG" "$DIAG_LOG" 2>/dev/null || true
        echo "QEMU diagnostics saved to: $DIAG_LOG" >&2
        cat "$LOG" >&2
    fi
    if [[ -n "$QEMU_PID" ]]; then
        kill "$QEMU_PID" 2>/dev/null || true
        wait "$QEMU_PID" 2>/dev/null || true
    fi
    rm -rf "$WORK"
    return "$status"
}
trap cleanup EXIT

[[ -s "$ISO" ]] || { echo "Installer ISO is missing or empty: $ISO" >&2; exit 1; }

# OVMF is a two-part pflash device: a read-only code image plus a writable
# variables store. Prefer matching 4 MiB images, then matching standard images.
OVMF_CODE=""
OVMF_VARS=""
for code in \
    /usr/share/OVMF/OVMF_CODE_4M.fd \
    /usr/share/ovmf/OVMF_CODE_4M.fd \
    /usr/share/OVMF/OVMF_CODE.fd \
    /usr/share/ovmf/OVMF_CODE.fd \
    /usr/share/qemu/OVMF_CODE.fd; do
    [[ -s "$code" ]] || continue
    vars="${code/CODE/VARS}"
    [[ -s "$vars" ]] || continue
    OVMF_CODE="$code"
    OVMF_VARS="$vars"
    break
done
if [[ -z "$OVMF_CODE" || -z "$OVMF_VARS" ]]; then
    echo "A matching non-empty OVMF_CODE/OVMF_VARS pair was not found." >&2
    find /usr/share -maxdepth 4 -type f -iname '*ovmf*.fd' -print 2>/dev/null >&2 || true
    exit 1
fi
cp "$OVMF_VARS" "$WORK/OVMF_VARS.fd"
chmod u+w "$WORK/OVMF_VARS.fd"

truncate -s 24G "$DISK"

qemu-system-x86_64 \
    -machine q35,accel=tcg -m 3072 -smp 2 \
    -drive "if=pflash,format=raw,readonly=on,file=$OVMF_CODE" \
    -drive "if=pflash,format=raw,file=$WORK/OVMF_VARS.fd" \
    -drive "if=virtio,file=$DISK,format=raw" \
    -cdrom "$ISO" -boot order=d \
    -display vnc=127.0.0.1:2 \
    -monitor "unix:$MON,server,nowait" \
    -serial none \
    -netdev user,id=net0 -device virtio-net-pci,netdev=net0 \
    -no-reboot -no-shutdown >"$LOG" 2>&1 &
QEMU_PID=$!

monitor_ready=0
for _ in $(seq 1 60); do
    if ! kill -0 "$QEMU_PID" 2>/dev/null; then
        echo 'QEMU exited before its monitor became ready.' >&2
        exit 1
    fi
    if [[ -S "$MON" ]] &&
        printf 'info status\n' |
            timeout 5s socat -T2 - "UNIX-CONNECT:$MON" >/dev/null 2>&1; then
        monitor_ready=1
        break
    fi
    sleep 1
done
[[ "$monitor_ready" -eq 1 ]] || {
    echo 'QEMU monitor did not become responsive.' >&2
    exit 1
}

# Give UEFI, the live kernel, systemd, and the installer session time to start.
sleep "${LUNAOS_QEMU_BOOT_WAIT:-120}"

if ! kill -0 "$QEMU_PID" 2>/dev/null; then
    echo 'QEMU exited during the live installer boot observation window.' >&2
    exit 1
fi
[[ -S "$MON" ]] || { echo 'QEMU monitor socket disappeared during boot.' >&2; exit 1; }

printf 'screendump %s\n' "$RAW" |
    timeout 15s socat -T10 - "UNIX-CONNECT:$MON" >/dev/null
[[ -s "$RAW" ]] || { echo 'QEMU did not produce a framebuffer screenshot.' >&2; exit 1; }

python3 - "$RAW" "$SCREENSHOT" <<'PY'
from PIL import Image
import sys

source, target = sys.argv[1:]
image = Image.open(source).convert("RGB")
if image.width < 640 or image.height < 400:
    raise SystemExit(f"unexpected framebuffer dimensions: {image.size}")

sample = image.resize((160, 100))
pixels = list(sample.getdata())
non_dark = sum(1 for r, g, b in pixels if max(r, g, b) > 35) / len(pixels)
unique = len(set(pixels))
if non_dark < 0.08 or unique < 16:
    raise SystemExit(
        f"installer framebuffer appears blank "
        f"(non-dark={non_dark:.1%}, unique-colors={unique})"
    )

image.save(target)
print(
    f"QEMU screenshot: {target} "
    f"({image.width}x{image.height}, non-dark={non_dark:.1%}, colors={unique})"
)
PY

echo "QEMU installer framebuffer validation complete."
