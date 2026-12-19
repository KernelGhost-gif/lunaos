#![no_main]
use libfuzzer_sys::fuzz_target;
use luna_policyc::{
    compile_seccomp, evaluate_seccomp, hard_banned_syscalls, is_hard_banned_syscall,
    normalize_absolute_path, Arch, SeccompData, SECCOMP_RET_KILL_PROCESS,
};

fuzz_target!(|data: &[u8]| {
    let arch = if data.first().copied().unwrap_or(0) & 1 == 0 { Arch::X86_64 } else { Arch::Aarch64 };
    let program = compile_seccomp(arch, "strict-desktop-v1").expect("fixed profile compiles");
    for syscall in hard_banned_syscalls(arch) {
        assert_eq!(
            evaluate_seccomp(&program, SeccompData { arch: arch.audit_arch(), nr: *syscall, args: [0; 6] }),
            SECCOMP_RET_KILL_PROCESS
        );
    }
    if data.len() >= 8 {
        let nr = u32::from_le_bytes(data[1..5].try_into().expect("four bytes"));
        let runtime_arch = u32::from_le_bytes(data[5..9.min(data.len())].get(..4).unwrap_or(&[0;4]).try_into().unwrap());
        let action = evaluate_seccomp(&program, SeccompData { arch: runtime_arch, nr, args: [0;6] });
        if runtime_arch != arch.audit_arch() || is_hard_banned_syscall(arch, nr) {
            assert_eq!(action, SECCOMP_RET_KILL_PROCESS);
        }
    }
    if let Ok(text) = std::str::from_utf8(data) {
        if let Ok(path) = normalize_absolute_path(text) {
            assert!(path.as_str().starts_with('/'));
            assert!(!path.as_str().split('/').any(|part| part == "." || part == ".."));
            assert!(!path.as_str().contains('\0'));
        }
    }
});
