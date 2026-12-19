#define _GNU_SOURCE
#include <errno.h>
#include <stdio.h>
#include <sys/ptrace.h>
#include <sys/syscall.h>
#include <unistd.h>

int main(void) {
    (void)ptrace(PTRACE_TRACEME, 0, 0, 0);
    (void)syscall(SYS_unshare, 0x10000000);
#ifdef SYS_bpf
    (void)syscall(SYS_bpf, 0, 0, 0);
#endif
    puts("unexpectedly survived all privilege probes");
    return 12;
}
