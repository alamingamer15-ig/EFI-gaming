# EFI-gaming

**Forget gaming in Windows. We're gaming in firmware.**

EFI-gaming is an early-stage project exploring standalone games that run directly on x86-64 firmware boot paths, without an operating system.

The repository is developing two boot paths:

- **UEFI:** GameLoader is a UEFI application and launches separate EFI applications.
- **Legacy BIOS / CSM:** a custom BIOS bootstrap loads a second stage, enters x86-64 long mode, and transfers control to 64-bit code.

This is not an operating system. GameLoader does not hand off to an OS kernel.

## Legacy BIOS / CSM

The `BIOS/` directory contains the initial legacy-BIOS bootstrap:

1. The BIOS loads a 512-byte boot sector.
2. The boot sector loads the second stage from the BIOS boot image.
3. The second stage enables A20, builds identity-mapped paging structures, and enters 64-bit long mode.
4. A freestanding x86-64 C entry point writes a status screen.

The bootstrap is deliberately split into a small 16-bit firmware entry and a 64-bit execution environment. **Games and GameLoader are intended to be x86-64; the 16-bit code exists only because legacy BIOS starts in real mode.**

The current BIOS stage is a bring-up milestone, not a finished launcher: the interactive GameLoader menu, bootable-game image format, and game handoff/return contract are not implemented yet. A game is intended to be an independently bootable x86-64 image, not an ordinary library or child process.

Build the BIOS image:

```sh
make -C BIOS CC=clang LD=ld.lld OBJCOPY=llvm-objcopy
```

Output: `BIOS/build/bios.img` (1.44 MiB El Torito floppy-emulation image).

## UEFI

The UEFI implementation remains under `GameLoader/`. It builds `BOOTX64.EFI` and currently launches other UEFI applications through firmware services.

## Source layout

```text
EFI-gaming/
├── BIOS/          # Legacy BIOS bootstrap and x86-64 stage
├── GameLoader/    # UEFI GameLoader implementation
└── Games/         # Separate game source directories
```

GameLoader and game source code stay in separate directories.

## Status

**Early development.** The CI workflow builds the UEFI application and the BIOS long-mode bootstrap, then packages them into a dual BIOS/UEFI ISO. The BIOS path still needs runtime validation on a CSM machine or emulator, followed by the actual launcher and game-image handoff implementation.

---

*No OS required. Just firmware and games.*
