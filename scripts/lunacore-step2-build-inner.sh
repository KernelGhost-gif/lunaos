#!/usr/bin/env bash
set -Eeuo pipefail

die() { printf '[lunacore-step2] ERROR: %s\n' "$*" >&2; exit 1; }
log() { printf '[lunacore-step2] %s\n' "$*"; }

L4_ROOT="$ORBIT_ROOT/L4"
L4_MANIFEST="$L4_ROOT/Cargo.toml"
RUST_SEL4_MANIFEST="$RUST_SEL4_ROOT/Cargo.toml"
ARTIFACTS="$WORK/artifacts"
ORBIT_TARGET="$WORK/target-orbit"
RUST_SEL4_TARGET="$WORK/target-rust-sel4"
TOOLCHAIN="nightly-2026-10-28"
TARGET="aarch64-sel4"
ROOT_TASK="$ORBIT_TARGET/$TARGET/release/orbit.elf"
LOADER="$RUST_SEL4_TARGET/aarch64-unknown-none/release/sel4-kernel-loader"
PAYLOAD_TOOL="$RUST_SEL4_TARGET/release/sel4-kernel-loader-add-payload"
QEMU_LOG="$ARTIFACTS/qemu-success.serial.log"
FAIL_LOG="$ARTIFACTS/qemu-missing-disk.serial.log"
BOOT_IMAGE="$ARTIFACTS/lunacore-qemu.elf"
DISK_IMAGE="$ARTIFACTS/lunacore-test-disk.raw"

mkdir -p "$ARTIFACTS" "$L4_ROOT/.cargo"

log "Installing the exact Rust toolchain and rust-src component"
rustup toolchain install "$TOOLCHAIN" --profile minimal --component rust-src
export RUSTUP_TOOLCHAIN="$TOOLCHAIN"
rustc --version --verbose | tee "$ARTIFACTS/rustc-version.txt"
cargo --version | tee "$ARTIFACTS/cargo-version.txt"
nix --version | tee "$ARTIFACTS/nix-version.txt"
"$QEMU_BIN" --version | tee "$ARTIFACTS/qemu-version.txt"
"$CROSS_GCC" --version | head -n 1 | tee "$ARTIFACTS/cross-compiler-version.txt"

log "Preparing Cargo target configuration without changing the pinned source"
cp "$L4_ROOT/toolchain/cargo-config.toml" "$L4_ROOT/.cargo/config.toml"
export CARGO_HOME="${CARGO_HOME:-$HOME/.cargo}"
export CARGO_TARGET_DIR="$ORBIT_TARGET"
export CC="$CROSS_GCC"
export AR="$CROSS_AR"
export SEL4_PREFIX
export SEL4_KERNEL="$SEL4_PREFIX/bin/kernel.elf"
export SEL4_PLATFORM_INFO="$SEL4_PREFIX/support/platform_gen.json"
export RUST_TARGET_PATH="$L4_ROOT/toolchain/targets"
export SOURCE_DATE_EPOCH=0 TZ=UTC LC_ALL=C LANG=C
export CARGO_INCREMENTAL=0
export RUSTFLAGS="-Zunstable-options --remap-path-prefix=$WORK=/build"
export CARGO_TARGET_AARCH64_SEL4_LINKER=rust-lld

cd "$L4_ROOT"

build_root_task() {
  cargo build \
    --manifest-path "$L4_MANIFEST" \
    --locked \
    --release \
    --target "$TARGET" \
    -Z build-std=core,alloc,compiler_builtins \
    -Z build-std-features=compiler-builtins-mem
}

log "First deterministic root-task build"
build_root_task
[[ -s "$ROOT_TASK" ]] || die "root task ELF missing: $ROOT_TASK"
cp "$ROOT_TASK" "$ARTIFACTS/lunacore-root-task.first.elf"
FIRST_SHA="$(sha256sum "$ROOT_TASK" | awk '{print $1}')"

log "Clean rebuild of the same locked root task"
cargo clean --manifest-path "$L4_MANIFEST" --package orbit
build_root_task
SECOND_SHA="$(sha256sum "$ROOT_TASK" | awk '{print $1}')"
[[ "$FIRST_SHA" == "$SECOND_SHA" ]] || die "root task is not byte-for-byte reproducible: $FIRST_SHA != $SECOND_SHA"
cp "$ROOT_TASK" "$ARTIFACTS/lunacore-root-task.elf"
printf '%s  %s\n' "$FIRST_SHA" "lunacore-root-task.elf" > "$ARTIFACTS/root-task-reproducibility.sha256"

log "Building the pinned upstream seL4 kernel loader"
export CARGO_TARGET_DIR="$RUST_SEL4_TARGET"
cd "$RUST_SEL4_ROOT"
cargo build \
  --manifest-path "$RUST_SEL4_MANIFEST" \
  --locked \
  --release \
  --target aarch64-unknown-none \
  -Z build-std=core,alloc,compiler_builtins \
  -Z build-std-features=compiler-builtins-mem \
  --package sel4-kernel-loader

log "Building the host-side pinned payload assembly tool"
cargo build \
  --manifest-path "$RUST_SEL4_MANIFEST" \
  --locked \
  --release \
  --package sel4-kernel-loader-add-payload

[[ -s "$LOADER" ]] || die "seL4 kernel loader ELF missing: $LOADER"
[[ -x "$PAYLOAD_TOOL" ]] || die "payload tool missing: $PAYLOAD_TOOL"

log "Combining the seL4 kernel and unchanged LunaCore root task into a boot ELF"
"$PAYLOAD_TOOL" \
  --sel4-prefix "$SEL4_PREFIX" \
  --loader "$LOADER" \
  --app "$ROOT_TASK" \
  --out-file "$BOOT_IMAGE" \
  --verbose 2> "$ARTIFACTS/payload-build.log"
[[ -s "$BOOT_IMAGE" ]] || die "boot ELF was not produced"

log "Checking ELF machine and class before emulator execution"
python3 - "$BOOT_IMAGE" "$ROOT_TASK" <<'PY'
import struct
import sys

for name in sys.argv[1:]:
    with open(name, "rb") as stream:
        header = stream.read(64)
    if len(header) < 20 or header[:4] != b"\x7fELF":
        raise SystemExit(f"{name}: not an ELF file")
    elf_class = header[4]
    endian = "<" if header[5] == 1 else ">" if header[5] == 2 else None
    if endian is None:
        raise SystemExit(f"{name}: invalid ELF endianness")
    machine = struct.unpack(endian + "H", header[18:20])[0]
    if elf_class != 2 or machine != 183:
        raise SystemExit(f"{name}: expected ELF64 AArch64 (class=2,machine=183), got class={elf_class}, machine={machine}")
    print(f"{name}: ELF64 AArch64 verified")
PY

truncate -s 16M "$DISK_IMAGE"

QEMU_COMMON=(
  -machine virt,virtualization=on
  -cpu cortex-a57
  -smp 2
  -m 2048M
  -display none
  -monitor none
  -serial stdio
  -no-reboot
  -kernel "$BOOT_IMAGE"
)

log "Positive QEMU boot with the expected VirtIO block device"
set +e
timeout --signal=TERM --kill-after=3s 30s \
  "$QEMU_BIN" "${QEMU_COMMON[@]}" \
  -drive "if=none,id=lunacore_disk,format=raw,file=$DISK_IMAGE" \
  -device virtio-blk-device,drive=lunacore_disk \
  > "$QEMU_LOG" 2>&1
QEMU_STATUS=$?
set -e

# LunaCore intentionally enters its interactive serial TUI after the ready marker.
# A timeout is therefore the expected way to stop a successful boot observation.
[[ "$QEMU_STATUS" -eq 124 || "$QEMU_STATUS" -eq 137 ]] || die "QEMU exited unexpectedly after the positive boot (status $QEMU_STATUS)"
READY_COUNT="$(grep -Fc 'LUNACORE_READY' "$QEMU_LOG" || true)"
[[ "$READY_COUNT" -eq 1 ]] || die "expected exactly one LUNACORE_READY marker, got $READY_COUNT"
grep -Fq 'virtio-blk ready:' "$QEMU_LOG" || die "ready marker appeared without successful VirtIO block initialization output"
READY_LINE="$(grep -n 'LUNACORE_READY' "$QEMU_LOG" | head -n1 | cut -d: -f1)"
BLOCK_LINE="$(grep -n 'virtio-blk ready:' "$QEMU_LOG" | head -n1 | cut -d: -f1)"
(( BLOCK_LINE < READY_LINE )) || die "LUNACORE_READY did not follow VirtIO block initialization"
printf 'positive_qemu_status=%s\nready_marker_count=%s\nvirtio_ready_line=%s\nlunacore_ready_line=%s\n' \
  "$QEMU_STATUS" "$READY_COUNT" "$BLOCK_LINE" "$READY_LINE" \
  > "$ARTIFACTS/qemu-positive-result.txt"

log "Negative QEMU boot with no VirtIO block device"
set +e
timeout --signal=TERM --kill-after=2s 12s \
  "$QEMU_BIN" "${QEMU_COMMON[@]}" \
  > "$FAIL_LOG" 2>&1
FAIL_STATUS=$?
set -e

if grep -Fq 'LUNACORE_READY' "$FAIL_LOG"; then
  die "LunaCore emitted its ready marker despite there being no block device"
fi
if ! grep -Fq 'failed to initialize virtio-blk' "$FAIL_LOG"; then
  die "missing-disk run did not expose the expected root-task initialization failure (status $FAIL_STATUS)"
fi
printf 'negative_qemu_status=%s\nready_marker_count=0\nexpected_failure=failed to initialize virtio-blk\n' \
  "$FAIL_STATUS" > "$ARTIFACTS/qemu-negative-result.txt"

log "Recording exact source, kernel, root-task, loader and boot-image hashes"
python3 - "$LOCK" "$ARTIFACTS" "$SEL4_PREFIX" "$QEMU_BIN" "$CROSS_GCC" "$FIRST_SHA" "$SECOND_SHA" <<'PY'
import hashlib
import json
import sys
from pathlib import Path

lock_path, artifacts_dir, sel4_prefix, qemu_bin, cross_gcc, first_sha, second_sha = sys.argv[1:]
artifacts = Path(artifacts_dir)

def digest(path):
    h = hashlib.sha256()
    with open(path, "rb") as stream:
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()

with open(lock_path, encoding="utf-8") as stream:
    lock = json.load(stream)

files = [
    artifacts / "lunacore-root-task.elf",
    artifacts / "lunacore-qemu.elf",
    artifacts / "qemu-success.serial.log",
    artifacts / "qemu-missing-disk.serial.log",
    Path(sel4_prefix) / "bin/kernel.elf",
]
record = {
    "result": "PASS",
    "scope": "AArch64 qemu-arm-virt, seL4 EL2, two vCPUs, TCG",
    "source_lock": lock,
    "resolved": {
        "sel4_prefix": sel4_prefix,
        "qemu_binary": qemu_bin,
        "cross_compiler": cross_gcc,
        "root_task_first_build_sha256": first_sha,
        "root_task_clean_rebuild_sha256": second_sha,
    },
    "sha256": {
        str(path): digest(path)
        for path in files
    },
    "what_this_proves": [
        "The pinned seL4 17.0.0 kernel and existing LunaCore AArch64 root task were built and combined into an ELF64 AArch64 boot image.",
        "The root-task ELF was byte-for-byte identical across two clean Cargo builds with locked inputs.",
        "The image booted under this pinned QEMU qemu-arm-virt configuration, found and initialized the supplied VirtIO block device, then emitted exactly one LUNACORE_READY marker.",
        "The no-block-device negative boot did not emit LUNACORE_READY and reported the expected block-device initialization failure."
    ],
    "what_this_does_not_prove": [
        "It does not prove seL4's formal or complete security properties.",
        "It does not prove the kernel, loader, firmware or QEMU are free of defects.",
        "It does not validate the proposed Linux guest architecture, ORBIT integration, key handoff, production authentication, physical hardware or hostile-device behavior.",
        "It does not validate LunaCore encryption correctness or confidentiality."
    ],
    "artifacts": [
        "lunacore-root-task.elf",
        "lunacore-qemu.elf",
        "qemu-success.serial.log",
        "qemu-missing-disk.serial.log",
        "qemu-positive-result.txt",
        "qemu-negative-result.txt",
        "root-task-reproducibility.sha256"
    ]
}
with open(artifacts / "step2-validation-report.json", "w", encoding="utf-8") as stream:
    json.dump(record, stream, indent=2, sort_keys=True)
    stream.write("\n")
PY

(
  cd "$ARTIFACTS"
  find . -maxdepth 1 -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS
)

log "Positive QEMU log: $QEMU_LOG"
log "Negative QEMU log: $FAIL_LOG"
log "Step 2 artifacts: $ARTIFACTS"

# Step 4 is a separate workspace and boot image. Step 2 has completed its
# unchanged clean-build comparison and positive/negative QEMU regression first.
export ARTIFACTS RUST_SEL4_TARGET
log "Starting the independent Step 4 capability-isolation image"
bash "$ROOT/scripts/lunacore-step4-build.sh"
