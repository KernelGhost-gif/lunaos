#define _GNU_SOURCE
#include <errno.h>
#include <stdio.h>
#include <sys/wait.h>
#include <unistd.h>

/* Intentionally bounded. The real cgroup containment test is deferred until
 * a delegated cgroup-v2 subtree is available; this fixture never forks
 * unboundedly on a shared GitHub runner. */
int main(void) {
    for (int attempt = 0; attempt < 4; ++attempt) {
        pid_t child = fork();
        if (child < 0) {
            if (errno == EAGAIN || errno == ENOMEM || errno == EPERM) {
                puts("DENIED: process creation bounded by host policy");
                return 0;
            }
            return 17;
        }
        if (child == 0) _exit(0);
        (void)waitpid(child, NULL, 0);
    }
    puts("bounded process stress completed; cgroup cap not tested");
    return 18;
}
