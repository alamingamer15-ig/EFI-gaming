# EFI-gaming

**Forget gaming in Windows. We're gaming in EFI.**

EFI-gaming is an early-stage project exploring games that run directly in a UEFI environment, without needing an operating system to be running first.

The project is centered around **GameLoader**, a UEFI application that provides a menu for launching other UEFI games.

## How it works

- GameLoader runs as a UEFI application.
- Each game is a separate `.efi` application.
- GameLoader discovers the available games from a configuration file and lets the user choose one to launch.
- When a game exits normally, control returns to GameLoader.

This is a UEFI game launcher, **not an operating system or a traditional OS bootloader**. It does not load or hand off control to a kernel.

## Project goals

- Build for **x86-64 UEFI** first.
- Write the project in **C**.
- Develop our own UEFI definitions and support layer instead of depending on GNU-EFI or EDK II.
- Provide a simple keyboard-driven game menu.
- Launch individual EFI games and return to the menu when they exit.
- Add basic firmware power options, such as reboot and shutdown.

The project will still follow the UEFI specification and firmware interfaces.

## Planned layout

An example layout for the game files and configuration:

```text
/boot/gameloader/
├── games.cfg
└── EFI/
    ├── dinogame.efi
    └── another-game.efi
```

Example `games.cfg` entry:

```ini
Dino Game = /boot/gameloader/EFI/dinogame.efi
```

## Controls

| Key | Action |
| --- | --- |
| ↑ / ↓ | Navigate the game list |
| Enter | Launch the selected game |
| Esc (menu) | Open the power options |

Games can use Esc to return to GameLoader, provided they handle the key and exit back to the launcher.

## Status

**Early development.** The design and project structure are being worked out. Build instructions and releases will be added when they are ready.

---

*No OS required. Just firmware and games.*
