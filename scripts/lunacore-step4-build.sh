#!/usr/bin/env bash
set -euo pipefail

: "${ROOT:?Step 2 harness must export ROOT}"
: "${WORK:?Step 2 harness must export WORK}"
: "${ARTIFACTS:?Step 2 harness must export ARTIFACTS}"
: "${ORBIT_ROOT:?Step 2 harness must export ORBIT_ROOT}"
: "${RUST_SEL4_ROOT:?Step 2 harness must export RUST_SEL4_ROOT}"
: "${RUST_SEL4_TARGET:?Step 2 harness must export RUST_SEL4_TARGET}"
: "${SEL4_PREFIX:?Step 2 harness must export SEL4_PREFIX}"
: "${QEMU_BIN:?Step 2 harness must export QEMU_BIN}"
: "${RUST_TOOLCHAIN:?Step 2 harness must export RUST_TOOLCHAIN}"

STEP4_SOURCE="$ROOT/platform/lunacore/step4"
# The separate workspace is beside the pinned Orbit/L4 tree so its relative
# path dependencies resolve to the exact pinned rust-sel4 checkout.
STEP4_WORK="$ORBIT_ROOT/L4/phase4-work"
STEP4_TARGET="$WORK/target-step4"
STEP4_ARTIFACTS="$ARTIFACTS/step4"
STEP2_LOG="$ARTIFACTS/qemu-success.serial.log"
mkdir -p "$STEP4_ARTIFACTS"

grep -Fq 'LUNACORE_READY' "$STEP2_LOG" || {
  echo "Step 4 requires the unchanged Step 2 LUNACORE_READY regression baseline" >&2
  exit 1
}

rm -rf "$STEP4_WORK"
mkdir -p "$STEP4_WORK/.cargo"
cp -a "$STEP4_SOURCE/." "$STEP4_WORK/"
cp "$ORBIT_ROOT/L4/toolchain/cargo-config.toml" "$STEP4_WORK/.cargo/config.toml"
cmp "$STEP4_WORK/Cargo.lock" "$RUST_SEL4_ROOT/Cargo.lock"

test "$(git -C "$ORBIT_ROOT" rev-parse HEAD)" = "4c3453b2d3cec2699a04d53c904a9d8439de9557bf462ba65004b0439987a3c9"
test "$(git -C "$RUST_SEL4_ROOT" rev-parse HEAD)" = "f631577eb7def6fe6fb57fcaf7b8fd61bf144fcc"

export CARGO_TARGET_DIR="$STEP4_TARGET"
export RUST_TARGET_PATH="$ORBIT_ROOT/L4/toolchain/targets"
export RUST_TOOLCHAIN
export SOURCE_DATE_EPOCH=0 TZ=UTC LC_ALL=C LANG=C
export CARGO_INCREMENTAL=0
export RUSTFLAGS="-Zunstable-options --remap-path-prefix=$STEP4_WORK=/build"
export CARGO_TARGET_AARCH64_SEL4_LINKER=rust-lld

CHILD_DIR="$STEP4_TARGET/aarch64-unknown-none/release"
ROOT_ELF="$STEP4_TARGET/aarch64-sel4/release/lunacore-bootstrap.elf"

child_binary() {
  local name="$1"
  if [[ -s "$CHILD_DIR/$name" ]]; then
    printf '%s' "$CHILD_DIR/$name"
  elif [[ -s "$CHILD_DIR/$name.elf" ]]; then
    printf '%s' "$CHILD_DIR/$name.elf"
  else
    echo "Missing child ELF: $name" >&2
    return 1
  fi
}

build_children() {
  local lock_mode="${1:-locked}"
  local lock_args=()
  if [[ "$lock_mode" == "locked" ]]; then
    lock_args+=(--locked)
  elif [[ "$lock_mode" != "update-lock" ]]; then
    echo "Unknown Step 4 lock mode: $lock_mode" >&2
    return 2
  fi
  cargo +"$RUST_TOOLCHAIN" build \
    --manifest-path "$STEP4_WORK/Cargo.toml" \
    "${lock_args[@]}" --release --package spawn-task-child --bins \
    --target aarch64-unknown-none \
    -Z build-std=core,alloc,compiler_builtins \
    -Z build-std-features=compiler-builtins-mem
}

build_root() {
  CHILD_SERVICE_ELF="$(child_binary luna-service)" \
  CHILD_APP_ENDPOINT_ELF="$(child_binary app-endpoint)" \
  CHILD_APP_MEMORY_READ_ELF="$(child_binary app-memory-read)" \
  CHILD_APP_MEMORY_WRITE_ELF="$(child_binary app-memory-write)" \
  CHILD_APP_DEVICE_ELF="$(child_binary app-device)" \
  CHILD_APP_RESOURCE_ELF="$(child_binary app-resource)" \
  SEL4_KERNEL="$SEL4_PREFIX/bin/kernel.elf" \
  SEL4_PLATFORM_INFO="$SEL4_PREFIX/support/platform_gen.json" \
  cargo +"$RUST_TOOLCHAIN" build \
    --manifest-path "$STEP4_WORK/Cargo.toml" \
    --locked --release --package spawn-task --bin lunacore-bootstrap \
    --target aarch64-sel4 \
    -Z build-std=core,alloc,compiler_builtins \
    -Z build-std-features=compiler-builtins-mem
}

echo "STEP4_BUILD_BEGIN=1" | tee "$STEP4_ARTIFACTS/build-inputs.txt"
printf 'orbit_revision=%s\nrust_sel4_revision=%s\nsel4_prefix=%s\nrust_toolchain=%s\nqemu_binary=%s\n' \
  "$(git -C "$ORBIT_ROOT" rev-parse HEAD)" \
  "$(git -C "$RUST_SEL4_ROOT" rev-parse HEAD)" \
  "$SEL4_PREFIX" "$RUST_TOOLCHAIN" "$QEMU_BIN" >> "$STEP4_ARTIFACTS/build-inputs.txt"
find "$STEP4_SOURCE" -type f -print0 | sort -z | xargs -0 sha256sum \
  >> "$STEP4_ARTIFACTS/build-inputs.txt"

# Clean build 1: preserve all six child binaries and the bootstrap ELF.
cargo +"$RUST_TOOLCHAIN" clean --manifest-path "$STEP4_WORK/Cargo.toml"
# The pinned upstream lock predates the isolated two-member workspace.
# Resolve the workspace once using the pinned package versions, record the
# resulting lockfile as an artifact, and use --locked for every subsequent
# build (including the second clean reproduction).
build_children update-lock
cp "$STEP4_WORK/Cargo.lock" "$STEP4_ARTIFACTS/step4-Cargo.lock"
build_root
mkdir -p "$STEP4_ARTIFACTS/first-build"
for name in luna-service app-endpoint app-memory-read app-memory-write app-device app-resource; do
  cp "$(child_binary "$name")" "$STEP4_ARTIFACTS/first-build/$name"
done
test -s "$ROOT_ELF"
cp "$ROOT_ELF" "$STEP4_ARTIFACTS/first-build/lunacore-bootstrap.elf"

# Clean build 2 must reproduce every child executable and the bootstrap image.
cargo +"$RUST_TOOLCHAIN" clean --manifest-path "$STEP4_WORK/Cargo.toml"
build_children
build_root

: > "$STEP4_ARTIFACTS/binary-hashes.txt"
for name in luna-service app-endpoint app-memory-read app-memory-write app-device app-resource; do
  first="$(sha256sum "$STEP4_ARTIFACTS/first-build/$name" | awk '{print $1}')"
  second="$(sha256sum "$(child_binary "$name")" | awk '{print $1}')"
  test "$first" = "$second"
  printf '%s %s\n' "$name" "$second" >> "$STEP4_ARTIFACTS/binary-hashes.txt"
done
first_root="$(sha256sum "$STEP4_ARTIFACTS/first-build/lunacore-bootstrap.elf" | awk '{print $1}')"
second_root="$(sha256sum "$ROOT_ELF" | awk '{print $1}')"
test "$first_root" = "$second_root"
printf 'lunacore-bootstrap %s\n' "$second_root" >> "$STEP4_ARTIFACTS/binary-hashes.txt"
cp "$ROOT_ELF" "$STEP4_ARTIFACTS/lunacore-bootstrap.elf"

LOADER="$RUST_SEL4_TARGET/aarch64-unknown-none/release/sel4-kernel-loader"
PAYLOAD_TOOL="$RUST_SEL4_TARGET/release/sel4-kernel-loader-add-payload"
test -x "$LOADER"
test -x "$PAYLOAD_TOOL"
STEP4_BOOT_IMAGE="$STEP4_ARTIFACTS/lunacore-step4-qemu.elf"
"$PAYLOAD_TOOL" \
  --sel4-prefix "$SEL4_PREFIX" \
  --loader "$LOADER" \
  --app "$ROOT_ELF" \
  --out-file "$STEP4_BOOT_IMAGE" \
  --verbose 2> "$STEP4_ARTIFACTS/payload-build.log"
test -s "$STEP4_BOOT_IMAGE"

QEMU_LOG="$STEP4_ARTIFACTS/qemu-capability.serial.log"
QEMU_STATUS=0
timeout --signal=TERM --kill-after=5s 60s "$QEMU_BIN" \
  -machine virt,virtualization=on -cpu cortex-a57 -smp 2 -m 2048 \
  -display none -monitor none -serial stdio -no-reboot \
  -kernel "$STEP4_BOOT_IMAGE" > "$QEMU_LOG" 2>&1 || QEMU_STATUS=$?
printf 'qemu_exit_status=%s\n' "$QEMU_STATUS" > "$STEP4_ARTIFACTS/qemu-exit-status.txt"

python3 "$STEP4_SOURCE/scripts/check-step4-results.py" \
  "$QEMU_LOG" "$STEP4_ARTIFACTS" "$QEMU_STATUS"

cp "$STEP4_SOURCE/README.md" "$STEP4_ARTIFACTS/implementation-notes.md"
(
  cd "$STEP4_ARTIFACTS"
  find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS
)
echo "LUNACORE_STEP4_VALIDATION_COMPLETE"
