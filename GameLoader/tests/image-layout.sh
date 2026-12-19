#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
IMAGE="$ROOT/GameLoader/build/bios.img"
test -s "$IMAGE"
test "$(stat -c%s "$IMAGE")" -eq $((131072 * 512))
test "$(od -An -tx1 -j510 -N2 "$IMAGE" | tr -d ' \n')" = "55aa"
START="$(od -An -tu4 -j454 -N4 "$IMAGE" | tr -d ' ')"
test "$START" = "2048"
MAGIC_OFFSET=$((2048 * 512 + 1024 + 56))
MAGIC="$(od -An -tx1 -j"$MAGIC_OFFSET" -N2 "$IMAGE" | tr -d ' \n')"
test "$MAGIC" = "53ef"
echo "MBR + stage2 reservation + EXT2 partition layout passed."
