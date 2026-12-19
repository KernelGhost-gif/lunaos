#include <stdio.h>
/* Fail-closed signature, rollback and KVM errors are tested in luna-launchd.
 * A standalone launcher must not bypass the typed Rust launch API. */
int main(void) {
    puts("DEFERRED: launchd integration tests own fail-closed assertions");
    return 0;
}
