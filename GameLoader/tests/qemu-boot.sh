#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
IMAGE="$ROOT/GameLoader/build/bios.img"
LOG="$ROOT/GameLoader/build/qemu-debug.log"
command -v qemu-system-x86_64 >/dev/null
test -s "$IMAGE"
rm -f "$LOG"
set +e
timeout 10s qemu-system-x86_64 -machine pc -m 128M -drive "file=$IMAGE,format=raw,if=ide" -boot c -display none -serial none -monitor none -no-reboot -no-shutdown -debugcon "file:$LOG" -global isa-debugcon.iobase=0xe9
status=$?
set -e
if [[ "$status" -ne 124 ]]; then echo "Unexpected QEMU exit: $status" >&2; cat "$LOG" >&2 || true; exit 1; fi
grep -Fq "BOOTABLE-GAMING:LONG_MODE_OK" "$LOG"
grep -Fq "EXT2:MOUNT_OK" "$LOG"
grep -Fq "EXT2:GAMES_DIR_OK" "$LOG"
echo "QEMU BIOS + EXT2 mount test passed."
