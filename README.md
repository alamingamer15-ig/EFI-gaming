# EFI-gaming

**Forget gaming in Windows. We're gaming in firmware.**

EFI-gaming is an early-stage project exploring standalone games that run directly on x86-64 firmware boot paths, without an operating system.

The repository is developing two boot paths:

- **UEFI:** GameLoader is a UEFI application and launches separate EFI applications.
- **Legacy BIOS / CSM:** a custom BIOS bootstrap loads a second stage, enters x86-64 long mode, and transfers control to 64-bit code.

This is not an operating system. GameLoader does not hand off to an OS kernel.

## Legacy BIOS / CSM

The BIOS/ directory contains the initial legacy-BIOS bootstrap:

1. BIOS loads the 512-byte boot sector.
2. The boot sector loads the 64-sector second-stage area from the FAT12 reserved sectors.
3. The second stage enables A20, builds identity-mapped paging structures, and enters 64-bit long mode.
4. A freestanding x86-64 C entry point writes a status screen and a QEMU debug marker.

The bootstrap is deliberately split into a small 16-bit firmware entry and a 64-bit execution environment. **Games and GameLoader are intended to be x86-64; the 16-bit code exists only because legacy BIOS starts in real mode.**

### BIOS disk layout

The BIOS boot image is a 1.44 MiB FAT12 volume. It reserves the first 65 sectors so the boot sector and second stage do not overlap the FAT tables. It creates this directory layout:

```text
/
└── boot/
    └── gameloader/
        └── games/
            ├── game-one.bin
            └── game-two.bin
```

Only files ending in .bin are copied from Games/ into /boot/gameloader/games/. The .bin files are intended to be independently bootable 64-bit x86-64 game images.

**Current limitation:** the filesystem image and directory are now created and checked, but the BIOS runtime does not yet enumerate the FAT12 directory, load game files, or transfer control to them. The interactive menu and bootable-game handoff/return contract remain future work.

Build the BIOS image:

```sh
make -C BIOS CC=clang LD=ld.lld OBJCOPY=llvm-objcopy
```

Output: BIOS/build/bios.img.

Run BIOS tests locally (requires QEMU, NASM, Clang/LLD, dosfstools and mtools):

```sh
make -C BIOS CC=clang LD=ld.lld OBJCOPY=llvm-objcopy test
```

The test suite checks the FAT12 volume layout and boots the floppy image in QEMU. CI also boots the final El Torito ISO in QEMU.

## UEFI

The UEFI implementation remains under GameLoader/. It builds BOOTX64.EFI and currently launches other UEFI applications through firmware services.

## Source layout

```text
EFI-gaming/
├── BIOS/          # Legacy BIOS bootstrap, FAT12 image and QEMU tests
├── GameLoader/    # UEFI GameLoader implementation
└── Games/         # Separate game source directories / .bin images
```

GameLoader and game source code stay in separate directories.

## Status

**Early development.** CI builds the UEFI application and BIOS long-mode bootstrap, packages the BIOS and UEFI boot images into an ISO, and runs QEMU boot checks. BIOS game discovery and launching are not implemented yet.

---

*No OS required. Just firmware and games.*
