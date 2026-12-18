#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
IMAGE="$ROOT/BIOS/build/bios.img"
test -s "$IMAGE"
test "$(stat -c%s "$IMAGE")" -eq 1474560
test "$(od -An -tx1 -j510 -N2 "$IMAGE" | tr -d ' \n')" = "55aa"
mdir -i "$IMAGE" ::/boot/gameloader >/dev/null
mdir -i "$IMAGE" ::/boot/gameloader/games >/dev/null
fsinfo="$(fsck.fat -vn "$IMAGE" 2>&1 || true)"
grep -qi 'FAT12' <<< "$fsinfo"
grep -Eqi '65 reserved sectors|reserved sectors[[:space:]]+65' <<< "$fsinfo"
echo "FAT12 image layout test passed."
