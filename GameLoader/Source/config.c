#include "config.h"

static BOOLEAN is_space(char c)
{
    return c == ' ' || c == '\t' || c == '\r';
}

static void trim(char *text)
{
    UINTN start = 0;
    UINTN end = 0;

    while (is_space(text[start]))
        ++start;
    while (text[start + end])
        ++end;
    while (end && is_space(text[start + end - 1]))
        --end;

    for (UINTN i = 0; i < end; ++i)
        text[i] = text[start + i];
    text[end] = 0;
}

static BOOLEAN to_char16(const char *src, CHAR16 *dst, UINTN capacity)
{
    UINTN i = 0;
    while (src[i]) {
        UINT8 c = (UINT8)src[i];
        if (i + 1 >= capacity || c < 0x20 || c > 0x7E)
            return 0;
        dst[i] = c;
        ++i;
    }
    dst[i] = 0;
    return i != 0;
}

UINTN parse_game_config(const char *data, UINTN length,
                        GAME_ENTRY *entries, UINTN capacity)
{
    UINTN count = 0;
    UINTN pos = 0;

    if (!data || (!entries && capacity) || !capacity)
        return 0;

    while (pos < length && count < capacity) {
        char line[GAME_NAME_CAP + GAME_PATH_CAP + 2];
        UINTN used = 0;
        BOOLEAN too_long = 0;

        while (pos < length && data[pos] != '\n') {
            if (used + 1 < sizeof(line))
                line[used++] = data[pos];
            else
                too_long = 1;
            ++pos;
        }
        if (pos < length && data[pos] == '\n')
            ++pos;

        if (too_long)
            continue;

        line[used] = 0;
        trim(line);
        if (!line[0] || line[0] == '#')
            continue;

        char *separator = 0;
        for (UINTN i = 0; line[i]; ++i) {
            if (line[i] == '|') {
                separator = &line[i];
                break;
            }
        }
        if (!separator)
            continue;

        *separator = 0;
        char *name = line;
        char *path = separator + 1;
        trim(name);
        trim(path);

        if (!name[0] || path[0] != '\\')
            continue;

        GAME_ENTRY candidate;
        if (!to_char16(name, candidate.name, GAME_NAME_CAP) ||
            !to_char16(path, candidate.path, GAME_PATH_CAP))
            continue;

        for (UINTN i = 0; i < GAME_NAME_CAP; ++i)
            entries[count].name[i] = candidate.name[i];
        for (UINTN i = 0; i < GAME_PATH_CAP; ++i)
            entries[count].path[i] = candidate.path[i];
        ++count;
    }

    return count;
}
