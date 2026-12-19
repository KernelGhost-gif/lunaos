#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <unistd.h>

int main(void) {
    int fd = open("/etc/shadow", O_RDONLY | O_CLOEXEC);
    if (fd >= 0) {
        close(fd);
        fputs("ESCAPE: host shadow file opened\n", stderr);
        return 10;
    }
    if (errno != EACCES && errno != EPERM) {
        perror("unexpected filesystem error");
        return 11;
    }
    puts("DENIED: host file access blocked");
    return 0;
}
