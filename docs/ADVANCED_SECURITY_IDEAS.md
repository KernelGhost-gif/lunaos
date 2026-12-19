# Advanced security ideas for LunaOS

These ideas extend standard Linux hardening with stronger boundaries and operational controls. They are candidates, not claims that the current repository has implemented them.

## 1. Risk-tiered execution: containers by default, microVMs for hostile code

A namespace container shares the host kernel. That is useful isolation, but a kernel vulnerability may cross every container boundary. Add two execution tiers:

- **Standard tier:** dedicated ORBIT container, SELinux domain, Landlock ruleset, seccomp allow-list, cgroup limits and brokered portals.
- **High-risk tier:** KVM microVM for browser content renderers, unknown executables, document converters, build scripts and user-supplied code. Give the guest a minimal kernel/rootfs, no host devices, no host network and a narrow virtio-vsock portal. Keep shared folders, clipboard, drag-and-drop and GPU passthrough disabled unless a reviewed design proves they are safe.

This spends more memory and startup time where a kernel escape would have the greatest impact. It does not eliminate hypervisor vulnerabilities; the VMM and device model become part of the trusted computing base and require fuzzing.

## 2. A capability policy compiler, not scattered handwritten rules

Define one signed, versioned application manifest and compile it into a set of enforcement artifacts: ORBIT namespace/mount/cgroup setup, SELinux app domain and file labels, Landlock filesystem/network rules, seccomp allow-list, network-egress policy, portal capabilities and audit policy digest.

The compiler must fail closed if any required control is unsupported. It should emit a human-readable “why allowed / why denied” explanation and a deterministic digest of all generated policy. The broker checks that digest at launch and records it in the audit trail. This prevents the UI, installer and launcher from interpreting permission intent differently.

The app-manifest schema lives at security/policies/app-manifest.schema.json.

## 3. Short-lived, identity-bound capabilities

A grant should not be a global boolean such as “camera allowed.” Bind it to the verified publisher, package digest, app instance, resource, permitted operation, session, expiry and policy generation.

The broker should authenticate the caller using Unix socket peer credentials and, where available, a pidfd-backed process identity. A capability token should be audience-bound to the one broker/service that can use it, non-transferable where possible, rate-limited and single-purpose. Do not treat a PID alone as a stable identity because PIDs are reused.

A permission revocation increments the app's policy generation and terminates or reconfigures the associated portal session. File descriptors already granted directly cannot always be revoked from the receiver; use short-lived descriptors or proxy portals for resources where immediate revocation is a requirement.

## 4. Network access as an explicit capability

Default to no network interface or route in the app namespace. When network is granted, route traffic through a host-controlled per-app egress broker that uses app identity and policy digest. Support destination, port, protocol, DNS and duration constraints. Deny access to loopback services, link-local metadata endpoints, private host management networks and other apps unless separately granted.

A broker should normalize and resolve destinations carefully, handle DNS rebinding, and enforce policy on the actual connection destination rather than trusting a hostname string supplied once by the UI. Do not give the application CAP_NET_ADMIN, raw sockets or direct access to host firewall control.

## 5. Ephemeral-by-default application state

Use a read-only, content-addressed app image and a fresh writable overlay per launch. Persist only the app's designated data directory and explicit user-selected files. Offer a “private session” mode that discards the complete writable overlay, caches and temporary credentials on exit.

A clean overlay reduces persistence and makes rollback/recovery easier. It does not replace malware scanning or data backups, and deleting state is not secure erasure on SSDs or copy-on-write storage.

## 6. Compartmentalize the desktop session

Separate the compositor, shell, notification service, portal broker, secrets service and application installer into distinct unprivileged services and SELinux domains. The shell should not be able to read app secrets. A compromised notification renderer should not be able to install packages. The compositor should hand out only the surfaces, input and capture permissions needed by a client.

Legacy X11 apps should run inside a compatibility microVM or at least a separate restricted display server, not on the primary unrestricted desktop display. Shared D-Bus should be replaced by narrow typed interfaces and explicit portal endpoints.

## 7. Boot-state-bound secrets and recovery

Use TPM 2.0 measured boot to bind disk-unlock or high-value service secrets to an approved boot state, with recovery keys held separately. Measurements should include bootloader, kernel, initramfs, command line and policy bundle. A failed measurement should trigger a controlled recovery path, not automatic destruction of data. Provide a user-visible way to inspect boot integrity and rotate/revoke keys.

Measured boot alone records state; the verifier and secret-release policy determine whether the measurement is trusted. Keep an offline recovery path for firmware updates and lost TPMs.

## 8. Security regression corpus

Maintain small, reproducible malicious-app fixtures and run them inside disposable VMs on every runtime change. Test cross-app /proc, /sys, /dev, Unix socket, shared-memory and filesystem visibility; symlink, hardlink, magic-link and concurrent rename races; denied namespace, mount, ptrace, BPF, perf, keyring and module operations; descriptor inheritance and stale capability tokens; DNS rebinding and private-network bypass; fork bombs, memory pressure, disk exhaustion and orphaned descendants; portal revocation and broker crashes; tampered packages, compromised mirrors, stale metadata and update rollback.

Store the exact kernel version, configuration hash, ORBIT commit, app policy digest and VM image digest with every test result. A test must distinguish a prevented attack from one that could not run because the test environment lacked the relevant kernel facility.

## 9. Supply-chain quarantine and staged activation

Install packages into an isolated staging area. Verify signatures, TUF metadata freshness, hashes, publisher identity, dependency closure, SBOM and policy compatibility before activation. Scan and statically inspect content in a disposable sandbox. Promote to the content-addressed store only after all checks pass.

For updates, use A/B slots and retain a known-good bootable system image until health checks pass. The update client itself should have a minimal signed update role and no arbitrary root shell interface.

## 10. Privacy-preserving security telemetry

Generate structured local security events for policy denials, unexpected syscalls, broker failures, failed integrity checks and sandbox teardown errors. Keep telemetry local by default. Users should be able to inspect and export a redacted diagnostic bundle. Do not upload document names, URLs, microphone history or process arguments to a remote service by default.

## Prioritization

1. Correct per-app identity and sandbox launch boundary.
2. Landlock plus per-profile seccomp allow-list plus SELinux enforcing.
3. Brokered portal permissions and network-off-by-default.
4. Immutable verified base image and signed rollback-resistant updates.
5. Adversarial regression corpus and fuzzing.
6. KVM microVM tier for explicitly high-risk code.
7. TPM-bound secrets, privacy-preserving audit UX and independently reviewed attestation.

A feature is not “done” until its policy is enforced by the kernel or trusted broker and a negative integration test proves the forbidden operation fails.
