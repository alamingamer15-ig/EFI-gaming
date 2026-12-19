# bootable-gaming

**Forget gaming in Windows. We're gaming in firmware.**

An early-stage standalone x86-64 game loader for legacy BIOS / CSM. This is not an operating system.

## Raw USB disk layout

- LBA 0: 512-byte MBR boot sector.
- LBA 1–64: fixed-location second-stage loader, loaded using BIOS EDD.
- LBA 2048 onward: EXT2 partition (MBR type 0x83).

The image is a raw 64 MiB disk image intended for USB writing, not a CD image.

## EXT2 integration

The EXT2 and block-device implementation is imported from openDNX and integrated into GameLoader's freestanding build. The loader wraps the partition in the block API, initializes a primary-master ATA PIO backend, mounts EXT2, and checks for /boot/gameloader/games.

Driver author: **Arafat Hossain Ishan** (openDNX); adapted for bootable-gaming by the project developer. GPL-2.0 notices and the repository license are retained.

Important limitation: the current block backend is primary-master ATA PIO. It works with QEMU IDE and compatible IDE hardware, but does not yet support generic BIOS USB mass-storage devices. A BIOS EDD thunk or USB storage driver is still required for broad physical USB support.

The current EXT2 driver has a limited feature set and should not be trusted with valuable save data until its write paths and crash consistency have been audited and tested.

## Files

/boot/gameloader/games/*.bin
/boot/gameloader/saves/

Game files are copied from Games/*.bin. Current runtime mounts EXT2 and verifies the games directory. Directory enumeration, game loading, and handoff remain future work.

## Build

Requirements: NASM, Clang, LLD, LLVM objcopy, Make, e2fsprogs, util-linux, sudo, and QEMU.

    make -C GameLoader CC=clang LD=ld.lld OBJCOPY=llvm-objcopy
    make -C GameLoader test

Output: GameLoader/build/bios.img (64 MiB raw disk image).
