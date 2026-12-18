# GameLoader

GameLoader is the x86-64 UEFI application that presents a menu and launches other UEFI applications as games. It does not hand off to a kernel.

## Build

Requires Clang, \`lld-link\`, and Make:

\`\`\`sh
make
\`\`\`

The output is \`build/BOOTX64.EFI\`.

## Runtime layout

Place the loader and its configuration on the EFI System Partition:

\`\`\`text
EFI/
└── EFI-gaming/
    ├── BOOTX64.EFI
    ├── games.cfg
    └── Games/
        ├── ExampleGame/
        │   └── ExampleGame.efi
        └── AnotherGame.efi
\`\`\`

The configuration file is read from \`\EFI\EFI-gaming\games.cfg\`. It is plain ASCII, with one game per line:

\`\`\`text
Example Game|\EFI\EFI-gaming\Games\ExampleGame\ExampleGame.efi
Another Game|\EFI\EFI-gaming\Games\AnotherGame.efi
\`\`\`

Blank lines and lines beginning with \`#\` are ignored. Names and paths must be ASCII. Paths are absolute paths from the filesystem root and must begin with a backslash. Up to 24 entries are loaded.

## Controls

- Up / Down: navigate.
- Enter: select or launch.
- Esc in the main menu: open the power menu.
- Esc in the power menu: return to GameLoader.
- Esc in the games list: return to the main menu.

The power menu provides **Reset** (cold reset) and **Shut down**, using UEFI Runtime Services.

## Game launching

GameLoader obtains the filesystem containing its own EFI image, reads each configured game image into memory, and launches it with UEFI Boot Services \`LoadImage()\` and \`StartImage()\`. When the game returns from its EFI entry point, GameLoader unloads the child image, frees the image buffer, and resumes its menu.

Games are independent UEFI applications. A game should return from its entry point (or call UEFI \`Exit()\`) when it wants to return to GameLoader.

## Current limitations

- x86-64 UEFI only.
- Configuration and game paths must be ASCII.
- The loader reads files from the same filesystem/device as GameLoader.
- Firmware/QEMU execution testing is still required; a successful CI compile does not guarantee firmware compatibility.
