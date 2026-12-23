# LunaCore Step 2 — Reproducible Build and QEMU Boot Validation

## Objective

Establish one repeatable build and boot path for the existing AArch64 seL4 root-task implementation. This is a platform-validation exercise, not an architecture redesign.

## Selected target

- Architecture: AArch64.
- Platform: QEMU `virt` / seL4 `qemu-arm-virt`.
- seL4 release: 17.0.0, pinned to commit `62e345c240a15671484530b4e6e069ce266c28d7`.
- Kernel configuration: the pinned `rust-sel4` `worlds.default` configuration. At the pinned revision this resolves to the `qemu-arm-virt` EL2 configuration, Cortex-A57, two vCPUs, 2048 MiB.
- Emulator: QEMU 9.0.0 built by the pinned `rust-sel4` Nix package expression, using TCG (not KVM).
- Root task: the existing `Neonwave175/Orbit` `L4` package at the commit recorded in `platform/lunacore/step2.lock.json`.

No x86_64 target is built in this step.

## Reproducibility inputs

`platform/lunacore/step2.lock.json` is the machine-readable source lock. It records the exact Orbit and `rust-sel4` revisions; manifest, Cargo.lock, target-spec and toolchain blob hashes; seL4 commit; Rust nightly; Nixpkgs archive revision and SHA-256; QEMU source hash and patch hashes; Nix installer action revision; and target parameters.

The build script checks out Orbit into a SHA-256 Git object repository and `rust-sel4` into a SHA-1 Git object repository. It checks the pinned Git blob IDs before compilation. Cargo runs in locked mode and validates registry package checksums from the committed lockfiles.

The upstream Orbit code is kept unchanged in the pinned source checkout except for the isolated diagnostic patch `patches/lunacore/0001-ready-marker.patch`. That patch adds a single serial marker immediately after the existing VirtIO block initialisation and its sector-count output. It does not modify device mappings, kernel configuration, capabilities, policy state, disk handling, cryptography, or control flow.

## Build and test entry point

Run on a Linux host with Git, Nix, and Python 3 available:

```bash
bash scripts/lunacore-step2-build.sh
```

The workflow `.github/workflows/lunacore-step2.yml` runs this same command. It installs Nix 2.35.6, uses the pinned Nixpkgs snapshot and QEMU package, installs the pinned Rust nightly and `rust-src`, builds the seL4 kernel and root task, builds the upstream kernel loader and payload tool, then assembles the boot ELF.

The root task is built twice with a Cargo clean between builds. The two root-task ELF SHA-256 hashes must match byte-for-byte. This is a same-runner reproducibility check for the locked root-task build; it is not a claim of independent-host or cross-host reproducibility.

## QEMU validation

The positive test attaches a temporary 16 MiB raw disk through a VirtIO block device and starts the AArch64 image with the pinned QEMU configuration. LunaCore is expected to initialise the VirtIO block device, print its sector count, and then emit exactly one:

```text
LUNACORE_READY
```

The current TUI is interactive and intentionally continues running after this point. The harness therefore uses a bounded timeout after checking the marker and output ordering.

The negative test boots the same image without a block device. The expected path is failure at the existing `read::init(...).expect("failed to initialize virtio-blk")` call. The test requires the error text and requires that `LUNACORE_READY` is absent. This verifies that the marker does not certify an incomplete initialization path.

## Meaning of a passing result

A passing workflow means that, for the pinned source and build inputs on the recorded hosted Linux runner:

1. the seL4 kernel and current AArch64 root task compiled and were combined by the pinned loader tooling;
2. the root-task ELF matched across two clean Cargo builds;
3. the image booted in the specified QEMU virtual machine, found the supplied VirtIO block device and reached the code point marked `LUNACORE_READY`;
4. the missing-block-device boot did not reach that marker and exposed the expected initialization failure.

It does not prove the image boots on physical hardware, the kernel or loader are defect-free, or any whole-system security claim.

## Explicit non-claims and scope boundaries

This test does not prove seL4's complete formal security properties or the correctness of its configuration beyond the measured build and boot. It does not validate a Linux guest, the future guest/VMM boundary, ORBIT services or enforcement, key provisioning or handoff, production authentication, secure boot/update chains, hostile-device safety, or physical platform firmware.

It also does not certify the current disk-encryption implementation. The existing test key and cryptographic code are outside this validation and remain unchanged. The ready marker is an initialization milestone only; it is not a security attestation.

No Linux guest, ORBIT integration, encryption-key handoff, production authentication, package manager, Tell runtime, or desktop integration is introduced here.

## CI artifacts

The workflow uploads the build record, checksums, root-task and boot ELFs, QEMU serial logs for both positive and negative boots, compiler/tool version records, and the reproducibility comparison under the artifact name `lunacore-step2-aarch64-<commit>`.

The detailed machine-readable result is `step2-validation-report.json`. A successful artifact must contain `"result": "PASS"`, a successful marker/order assertion, a negative missing-device result, and matching root-task build hashes.
