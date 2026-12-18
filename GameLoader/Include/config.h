#ifndef GAMELOADER_CONFIG_H
#define GAMELOADER_CONFIG_H

#include "uefi.h"

#define GAME_NAME_CAP 64
#define GAME_PATH_CAP 260

typedef struct {
    CHAR16 name[GAME_NAME_CAP];
    CHAR16 path[GAME_PATH_CAP];
} GAME_ENTRY;

/* Parses Display Name|\\absolute\\efi\\path lines.
   Invalid, non-ASCII, blank, and comment lines are ignored.
   Returns the number of entries written, up to capacity. */
UINTN parse_game_config(const char *data, UINTN length,
                        GAME_ENTRY *entries, UINTN capacity);

#endif
