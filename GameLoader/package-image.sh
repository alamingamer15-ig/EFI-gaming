#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD="$ROOT/GameLoader/build"
IMAGE="$BUILD/bios.img"
PART="$BUILD/ext2-partition.img"
MOUNT="$BUILD/mnt"
SECTORS=131072
PART_START=2048
mkdir -p "$BUILD" "$MOUNT"
truncate -s $((SECTORS * 512)) "$IMAGE"
printf 'label: dos\nunit: sectors\n\nstart=%s, type=83\n' "$PART_START" | sfdisk "$IMAGE" >/dev/null
dd if="$BUILD/boot.bin" of="$IMAGE" bs=446 count=1 conv=notrunc status=none
dd if="$BUILD/stage2.bin" of="$IMAGE" bs=512 seek=1 conv=notrunc status=none
PART_SECTORS=$((SECTORS - PART_START))
truncate -s $((PART_SECTORS * 512)) "$PART"
mkfs.ext2 -F -b 1024 -I 128 -O ^has_journal,^dir_index,^extent,^64bit,^metadata_csum "$PART" >/dev/null
sudo mount -o loop "$PART" "$MOUNT"
cleanup(){ sudo umount "$MOUNT" 2>/dev/null || true; }
trap cleanup EXIT
sudo mkdir -p "$MOUNT/boot/gameloader/games" "$MOUNT/boot/gameloader/saves"
if [[ -d "$ROOT/Games" ]]; then
 while IFS= read -r -d '' game; do sudo cp "$game" "$MOUNT/boot/gameloader/games/$(basename "$game")"; done < <(find "$ROOT/Games" -type f -iname '*.bin' -print0)
fi
sync
sudo umount "$MOUNT"
trap - EXIT
dd if="$PART" of="$IMAGE" bs=512 seek="$PART_START" conv=notrunc status=none
test "$(od -An -tx1 -j510 -N2 "$IMAGE" | tr -d ' \n')" = "55aa"
