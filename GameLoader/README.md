# GameLoader

GameLoader is the main x86-64 UEFI application for EFI-gaming.

## Build

The initial build uses Clang targeting Windows x64 COFF and LLVM's linker:

```sh
make
```

Required tools:

- `clang`
- `lld-link`
- `make`

The output is `build/BOOTX64.EFI`.

## Current functionality

- UEFI text-mode menu.
- Up/Down navigation and Enter selection.
- Games screen placeholder.
- Reboot and shutdown through UEFI Runtime Services.
- Exit back to the firmware's boot manager.

Game discovery and loading are not implemented yet.
