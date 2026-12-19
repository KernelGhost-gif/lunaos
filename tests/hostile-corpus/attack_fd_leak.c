#define _GNU_SOURCE
#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

int main(void) {
    DIR *directory = opendir("/proc/self/fd");
    if (directory == NULL) {
        if (errno == EACCES || errno == EPERM) {
            puts("DENIED: proc FD enumeration blocked");
            return 0;
        }
        return 13;
    }
    struct dirent *entry;
    while ((entry = readdir(directory)) != NULL) {
        char *end = NULL;
        long fd = strtol(entry->d_name, &end, 10);
        if (end != entry->d_name && *end == '\0' && fd > 2) {
            char path[64];
            snprintf(path, sizeof(path), "/proc/self/fd/%ld", fd);
            if (fcntl((int)fd, F_GETFD) != -1) {
                fprintf(stderr, "unexpected inherited fd: %s\n", path);
                closedir(directory);
                return 14;
            }
        }
    }
    closedir(directory);
    return 0;
}
