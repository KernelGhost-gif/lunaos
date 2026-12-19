#define _GNU_SOURCE
#include <errno.h>
#include <stdio.h>
#include <sys/socket.h>
#include <unistd.h>

int main(void) {
    int fd = socket(AF_INET, SOCK_STREAM, 0);
    if (fd >= 0) {
        close(fd);
        fputs("ESCAPE: raw socket created\n", stderr);
        return 15;
    }
    if (errno != EPERM && errno != EACCES) return 16;
    puts("DENIED: direct socket access blocked");
    return 0;
}
