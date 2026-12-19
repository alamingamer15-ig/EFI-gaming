# bootable-gaming

**Forget gaming in Windows. We're gaming in firmware.**

bootable-gaming is an early-stage project for standalone games that boot directly on x86-64 PCs through **legacy BIOS / CSM**, without an operating system.

There is one boot path: legacy BIOS. The UEFI implementation has been removed. The `GameLoader/` directory now contains the legacy BIOS bootloader source.

This is not an operating system. GameLoader is firmware-launched software, not a kernel.

## Legacy BIOS boot flow

The `GameLoader/` directory contains the bootloader:

1. Legacy BIOS loads the 512-byte boot sector at physical address `0x7C00`.
2. The boot sector reads the reserved second-stage sectors from the FAT12 disk image using BIOS disk services.
3. The second stage enables A20, builds identity-mapped paging structures, enables long mode, and transfers control to 64-bit code.
4. The freestanding C entry point currently displays a status screen and emits a QEMU debug marker.

The boot sector and early second-stage code execute in 16-bit real mode because that is how legacy BIOS starts. The loader then enters **64-bit long mode**. The target is an x86-64-capable CPU; a 32-bit-only processor cannot run this loader.

## Disk image layout

The build produces a 1.44 MiB FAT12 image with this layout:

```text
/
└── boot/
    └── gameloader/
        └── games/
            ├── game-one.bin
            └── game-two.bin
```

Files ending in `.bin` are copied from `Games/` into the games directory. They are intended to be independently bootable 64-bit x86-64 game images.

**Current limitation:** the BIOS runtime does not yet enumerate the FAT12 directory, load game images, or transfer control to them. The interactive menu and game handoff/return protocol are still future work.

## Build

Requirements: NASM, Clang, LLD, LLVM objcopy, Make, dosfstools, mtools, and QEMU for tests.

Build the BIOS disk image:

```sh
make -C GameLoader CC=clang LD=ld.lld OBJCOPY=llvm-objcopy
```

Output: `GameLoader/build/bios.img`.

Run the BIOS tests:

```sh
make -C GameLoader CC=clang LD=ld.lld OBJCOPY=llvm-objcopy test
```

The tests check the FAT12 image layout and boot the image in QEMU. GitHub Actions also builds and tests a BIOS-only El Torito ISO.

## Source layout

```text
bootable-gaming/
├── GameLoader/  # Legacy BIOS boot sector, long-mode stage 2, C code and tests
└── Games/       # Independent bootable game images / game sources
```

## Status

**Early development.** The legacy BIOS bootstrap reaches x86-64 long mode. Game discovery, the menu, and bootable-game launching are not implemented yet.

---

*No OS required. Just firmware and games.*
