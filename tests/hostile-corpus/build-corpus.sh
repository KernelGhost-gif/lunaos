#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
OUT="$ROOT/target/hostile-corpus"
mkdir -p "$OUT"
for source in "$ROOT"/tests/hostile-corpus/attack_*.c; do
  name="$(basename "$source" .c)"
  gcc -std=c11 -O2 -Wall -Wextra -Werror -static "$source" -o "$OUT/$name"
done
printf 'Built %s hostile fixture binaries\n' "$(find "$OUT" -maxdepth 1 -type f -executable | wc -l)"
