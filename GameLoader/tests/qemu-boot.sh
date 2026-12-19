#!/usr/bin/env bash
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
IMAGE="$ROOT/GameLoader/build/bios.img"
LOG="$ROOT/GameLoader/build/qemu-debug.log"
TRACE="$ROOT/GameLoader/build/qemu-trace.log"
command -v qemu-system-x86_64 >/dev/null
test -s "$IMAGE"

run_boot_test() {
    local label="$1"
    shift
    rm -f "$LOG" "$TRACE"
    set +e
    timeout 12s qemu-system-x86_64 -machine pc -m 128M "$@" \
        -boot order=c -display none -serial none -monitor none \
        -no-reboot -no-shutdown \
        -d int,cpu_reset,guest_errors,unimp,pcall -D "$TRACE" \
        -debugcon "file:$LOG" -global isa-debugcon.iobase=0xe9
    local status=$?
    set -e
    if [[ "$status" -ne 124 ]]; then
        echo "Unexpected QEMU $label exit: $status" >&2
        cat "$LOG" >&2 || true
        tail -n 300 "$TRACE" >&2 || true
        exit 1
    fi
    if ! grep -Fq "BOOTABLE-GAMING:LONG_MODE_OK" "$LOG" ||
       ! grep -Fq "BIOS_EDD:READY" "$LOG" ||
       ! grep -Fq "EXT2:MOUNT_OK" "$LOG" ||
       ! grep -Fq "EXT2:GAMES_DIR_OK" "$LOG"; then
        echo "QEMU $label boot reached an unexpected state:" >&2
        cat "$LOG" >&2 || true
        echo "===== QEMU diagnostic trace (last 300 lines) =====" >&2
        tail -n 300 "$TRACE" >&2 || true
        exit 1
    fi
    echo "QEMU BIOS + EXT2 $label test passed."
}

# IDE remains a useful firmware regression test.
run_boot_test "IDE" -drive "file=$IMAGE,format=raw,if=ide"

# The important path: SeaBIOS boots a USB mass-storage device and the runtime
# uses the preserved BIOS drive number for EDD reads/writes after entering x64.
run_boot_test "USB mass-storage" -usb \
    -drive "if=none,id=usbdrive,file=$IMAGE,format=raw" \
    -device usb-storage,drive=usbdrive,bootindex=1
