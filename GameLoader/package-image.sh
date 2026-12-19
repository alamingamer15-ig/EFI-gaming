#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$ROOT/GameLoader/build"
IMAGE="$BUILD/bios.img"
mkdir -p "$BUILD"
truncate -s 1474560 "$IMAGE"
mkfs.fat -F 12 -R 65 -n EFI_GAMING "$IMAGE" >/dev/null
dd if="$BUILD/boot.bin" of="$IMAGE" conv=notrunc status=none
dd if="$BUILD/stage2.bin" of="$IMAGE" bs=512 seek=1 conv=notrunc status=none
mmd -i "$IMAGE" ::/boot
mmd -i "$IMAGE" ::/boot/gameloader
mmd -i "$IMAGE" ::/boot/gameloader/games
if [[ -d "$ROOT/Games" ]]; then
    while IFS= read -r -d '' game; do
        mcopy -o -i "$IMAGE" "$game" "::/boot/gameloader/games/$(basename "$game")"
    done < <(find "$ROOT/Games" -type f -iname '*.bin' -print0)
fi
mdir -i "$IMAGE" ::/boot/gameloader >/dev/null
mdir -i "$IMAGE" ::/boot/gameloader/games >/dev/null
test "$(od -An -tx1 -j510 -N2 "$IMAGE" | tr -d ' \n')" = "55aa"
