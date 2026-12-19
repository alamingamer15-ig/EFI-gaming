#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
IMAGE="$ROOT/GameLoader/build/bios.img"
test -s "$IMAGE"
test "$(stat -c%s "$IMAGE")" -eq 1474560
test "$(od -An -tx1 -j510 -N2 "$IMAGE" | tr -d ' \n')" = "55aa"
test "$(od -An -tu2 -j14 -N2 "$IMAGE" | tr -d ' ')" = "65"
grep -aFq "FAT12   " "$IMAGE"
mdir -i "$IMAGE" ::/boot/gameloader >/dev/null
mdir -i "$IMAGE" ::/boot/gameloader/games >/dev/null
echo "FAT12 image layout test passed."
