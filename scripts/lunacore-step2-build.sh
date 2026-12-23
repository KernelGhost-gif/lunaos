#!/usr/bin/env bash
set -Eeuo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LOCK="$ROOT/platform/lunacore/step2.lock.json"
PATCH="$ROOT/patches/lunacore/0001-ready-marker.patch"
WORK="${LUNACORE_STEP2_WORKDIR:-$ROOT/out/lunacore-step2}"
SOURCES="$WORK/sources"
ORBIT_ROOT="$SOURCES/Orbit"
RUST_SEL4_ROOT="$SOURCES/rust-sel4"

die() { printf '[lunacore-step2] ERROR: %s\n' "$*" >&2; exit 1; }
log() { printf '[lunacore-step2] %s\n' "$*"; }

[[ -f "$LOCK" ]] || die "missing lock file: $LOCK"
[[ -f "$PATCH" ]] || die "missing diagnostic patch: $PATCH"
command -v git >/dev/null || die "git is required"
command -v nix-build >/dev/null || die "Nix is required"
command -v nix-shell >/dev/null || die "nix-shell is required"
command -v python3 >/dev/null || die "python3 is required"

lock_value() {
  python3 - "$LOCK" "$1" <<'PY'
import json
import sys

with open(sys.argv[1], encoding="utf-8") as stream:
    value = json.load(stream)
for component in sys.argv[2].split("."):
    value = value[component]
if isinstance(value, (dict, list)):
    print(json.dumps(value, separators=(",", ":")))
else:
    print(value)
PY
}

ORBIT_URL="$(lock_value orbit.repository)"
ORBIT_REV="$(lock_value orbit.revision)"
RUST_SEL4_URL="$(lock_value rust_sel4.repository)"
RUST_SEL4_REV="$(lock_value rust_sel4.revision)"
RUST_TOOLCHAIN="$(lock_value rust_sel4.rust_toolchain)"

clone_at() {
  local url="$1"
  local revision="$2"
  local destination="$3"
  local object_format="$4"
  mkdir -p "$(dirname "$destination")"
  git init --quiet --object-format="$object_format" --initial-branch=step2 "$destination"
  git -C "$destination" remote add origin "$url"
  git -C "$destination" fetch --quiet --depth 1 origin "$revision"
  git -C "$destination" checkout --quiet --detach FETCH_HEAD
  local actual
  actual="$(git -C "$destination" rev-parse HEAD)"
  [[ "$actual" == "$revision" ]] || die "revision mismatch for $url: wanted $revision, got $actual"
}

rm -rf "$WORK"
mkdir -p "$SOURCES" "$WORK/artifacts"

log "Fetching exact source revisions"
clone_at "$ORBIT_URL" "$ORBIT_REV" "$ORBIT_ROOT" "sha256"
clone_at "$RUST_SEL4_URL" "$RUST_SEL4_REV" "$RUST_SEL4_ROOT" "sha1"

verify_blob() {
  local repository="$1"
  local revision="$2"
  local path="$3"
  local lock_key="$4"
  local expected actual
  expected="$(lock_value "$lock_key")"
  actual="$(git -C "$repository" rev-parse "$revision:$path")"
  [[ "$actual" == "$expected" ]] || die "locked blob mismatch for $path: expected $expected, got $actual"
}

log "Verifying content hashes for manifests, lockfiles, target and toolchain files"
verify_blob "$ORBIT_ROOT" "$ORBIT_REV" "L4/Cargo.toml" "orbit.l4_manifest_git_blob"
verify_blob "$ORBIT_ROOT" "$ORBIT_REV" "L4/Cargo.lock" "orbit.l4_cargo_lock_git_blob"
verify_blob "$ORBIT_ROOT" "$ORBIT_REV" "L4/toolchain/cargo-config.toml" "orbit.l4_cargo_config_git_blob"
verify_blob "$ORBIT_ROOT" "$ORBIT_REV" "L4/toolchain/rust-toolchain.toml" "orbit.l4_toolchain_git_blob"
verify_blob "$ORBIT_ROOT" "$ORBIT_REV" "L4/toolchain/targets/aarch64-sel4.json" "orbit.l4_target_spec_git_blob"
verify_blob "$ORBIT_ROOT" "$ORBIT_REV" "L4/src/main.rs" "orbit.l4_main_git_blob_before_ready_marker"
verify_blob "$RUST_SEL4_ROOT" "$RUST_SEL4_REV" "Cargo.lock" "rust_sel4.cargo_lock_git_blob"
verify_blob "$RUST_SEL4_ROOT" "$RUST_SEL4_REV" "rust-toolchain.toml" "rust_sel4.rust_toolchain_git_blob"
verify_blob "$RUST_SEL4_ROOT" "$RUST_SEL4_REV" "support/targets/aarch64-sel4.json" "rust_sel4.aarch64_target_spec_git_blob"

log "Applying the one-line diagnostic serial marker overlay"
git -C "$ORBIT_ROOT" apply --check "$PATCH" || die "ready-marker patch does not apply cleanly"
git -C "$ORBIT_ROOT" apply "$PATCH"
git -C "$ORBIT_ROOT" diff --check
[[ "$(git -C "$ORBIT_ROOT" diff --name-only)" == "L4/src/main.rs" ]] || die "unexpected ORBIT source modification"
[[ "$(grep -Fc 'LUNACORE_READY' "$ORBIT_ROOT/L4/src/main.rs")" -eq 1 ]] || die "expected exactly one LUNACORE_READY source marker"

log "Building pinned seL4 kernel, QEMU and AArch64 bare-metal C toolchain"
(
  cd "$RUST_SEL4_ROOT"
  nix-build -A worlds.default.seL4 --no-out-link > "$WORK/sel4-prefix.txt"
  nix-build -A pkgs.build.this.qemuForSeL4 --no-out-link > "$WORK/qemu-store.txt"
  nix-build -A pkgs.host.aarch64.none.stdenv.cc --no-out-link > "$WORK/cross-cc-store.txt"
)

SEL4_PREFIX="$(cat "$WORK/sel4-prefix.txt")"
QEMU_STORE="$(cat "$WORK/qemu-store.txt")"
CROSS_CC_STORE="$(cat "$WORK/cross-cc-store.txt")"
QEMU_BIN="$QEMU_STORE/bin/qemu-system-aarch64"
CROSS_GCC=""
for candidate in "$CROSS_CC_STORE"/bin/*gcc; do
  if [[ -x "$candidate" && "$candidate" != *gcc-ar* && "$candidate" != *gcc-nm* && "$candidate" != *gcc-ranlib* ]]; then
    CROSS_GCC="$candidate"
    break
  fi
done

[[ -s "$SEL4_PREFIX/bin/kernel.elf" ]] || die "seL4 kernel.elf was not produced"
[[ -f "$SEL4_PREFIX/libsel4/include/kernel/gen_config.json" ]] || die "seL4 generated config missing"
[[ -f "$SEL4_PREFIX/support/platform_gen.json" ]] || die "seL4 platform info missing"
[[ -f "$SEL4_PREFIX/support/kernel.dtb" ]] || die "seL4 device tree missing"
[[ -x "$QEMU_BIN" ]] || die "pinned QEMU binary missing"
[[ -n "$CROSS_GCC" ]] || die "AArch64 bare-metal cross compiler missing"

CROSS_AR="${CROSS_GCC%gcc}ar"
[[ -x "$CROSS_AR" ]] || die "AArch64 cross ar missing"

export ROOT LOCK PATCH WORK SOURCES ORBIT_ROOT RUST_SEL4_ROOT
export SEL4_PREFIX QEMU_STORE QEMU_BIN CROSS_CC_STORE CROSS_GCC CROSS_AR
export RUST_TOOLCHAIN
export SOURCE_DATE_EPOCH=0 TZ=UTC LC_ALL=C LANG=C
export CARGO_INCREMENTAL=0
export SEL4_KERNEL="$SEL4_PREFIX/bin/kernel.elf"
export SEL4_PLATFORM_INFO="$SEL4_PREFIX/support/platform_gen.json"
export RUST_TARGET_PATH="$ORBIT_ROOT/L4/toolchain/targets"
export RUSTFLAGS="-Zunstable-options --remap-path-prefix=$WORK=/build"
export CC="$CROSS_GCC"
export AR="$CROSS_AR"
export CARGO_TARGET_AARCH64_SEL4_LINKER=rust-lld

log "Building root task, kernel loader, boot payload and running QEMU checks"
(
  cd "$RUST_SEL4_ROOT"
  nix-shell -A shellForHacking --run "bash '$ROOT/scripts/lunacore-step2-build-inner.sh'"
)

log "LunaCore Step 2 build, reproducibility and QEMU validation completed"
log "Results: $WORK/artifacts"
