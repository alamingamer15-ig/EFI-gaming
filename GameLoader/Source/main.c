#include "uefi.h"

#define ARRAY_COUNT(a) (sizeof(a) / sizeof((a)[0]))
#define MAX_GAMES 24
#define NAME_CAP 64
#define PATH_CAP 260
#define CONFIG_CAP 8192

static EFI_SYSTEM_TABLE *g_st;
static EFI_HANDLE g_image_handle;
static EFI_FILE_PROTOCOL *g_root;

static CHAR16 *const g_title = u"EFI-gaming / GameLoader";
static CHAR16 *const g_main_items[] = {
    u"Games",
    u"Exit to firmware"
};
static CHAR16 *const g_power_items[] = {
    u"Reset",
    u"Shut down"
};

static EFI_GUID g_loaded_image_guid = {
    0x5B1B31A1, 0x9562, 0x11D2, {0x8E, 0x3F, 0x00, 0xA0, 0xC9, 0x69, 0x72, 0x3B}
};
static EFI_GUID g_simple_fs_guid = {
    0x964E5B22, 0x6459, 0x11D2, {0x8E, 0x39, 0x00, 0xA0, 0xC9, 0x69, 0x72, 0x3B}
};
static EFI_GUID g_file_info_guid = {
    0x09576E92, 0x6D3F, 0x11D2, {0x8E, 0x39, 0x00, 0xA0, 0xC9, 0x69, 0x72, 0x3B}
};

typedef struct {
    CHAR16 name[NAME_CAP];
    CHAR16 path[PATH_CAP];
} GAME_ENTRY;

static GAME_ENTRY g_games[MAX_GAMES];
static UINTN g_game_count;

static void print(CHAR16 *text)
{
    g_st->ConOut->OutputString(g_st->ConOut, text);
}

static void print_ascii(const char *text)
{
    CHAR16 buffer[256];
    UINTN i = 0;

    while (text[i] && i < ARRAY_COUNT(buffer) - 1) {
        buffer[i] = (UINT8)text[i];
        ++i;
    }
    buffer[i] = 0;
    print(buffer);
}

static void clear_screen(void)
{
    g_st->ConOut->ClearScreen(g_st->ConOut);
    g_st->ConOut->SetCursorPosition(g_st->ConOut, 0, 0);
}

static void set_color(UINTN color)
{
    g_st->ConOut->SetAttribute(g_st->ConOut, color);
}

static void draw_menu(CHAR16 *title, CHAR16 **items, UINTN count, UINTN selected)
{
    clear_screen();
    set_color(0x0F);
    print(title);
    print(u"\r\n----------------------------------------\r\n");

    for (UINTN i = 0; i < count; ++i) {
        if (i == selected) {
            set_color(0x70);
            print(u"  > ");
        } else {
            set_color(0x0F);
            print(u"    ");
        }
        print(items[i]);
        print(u"\r\n");
    }

    set_color(0x08);
    print(u"\r\nUp/Down: Navigate   Enter: Select");
    print(u"\r\nEsc: Power options");
    set_color(0x0F);
}

static EFI_STATUS read_key(EFI_INPUT_KEY *key)
{
    for (;;) {
        EFI_STATUS status = g_st->ConIn->ReadKeyStroke(g_st->ConIn, key);
        if (status != EFI_NOT_READY)
            return status;

        EFI_EVENT event = g_st->ConIn->WaitForKey;
        UINTN event_index = 0;
        status = g_st->BootServices->WaitForEvent(1, &event, &event_index);
        if (EFI_ERROR(status))
            return status;
    }
}

static UINTN navigate(UINTN selected, UINTN count, EFI_INPUT_KEY key)
{
    if (key.ScanCode == EFI_SCAN_UP)
        return selected == 0 ? count - 1 : selected - 1;
    if (key.ScanCode == EFI_SCAN_DOWN)
        return (selected + 1) % count;
    return selected;
}

static BOOLEAN ascii_to_char16(const char *src, CHAR16 *dst, UINTN capacity)
{
    UINTN i = 0;
    while (src[i]) {
        if (i + 1 >= capacity || (UINT8)src[i] > 0x7F)
            return 0;
        dst[i] = (UINT8)src[i];
        ++i;
    }
    dst[i] = 0;
    return 1;
}

static void trim_ascii(char *text)
{
    UINTN start = 0;
    UINTN end = 0;

    while (text[start] == ' ' || text[start] == '\t')
        ++start;
    while (text[start + end])
        ++end;
    while (end && (text[start + end - 1] == ' ' ||
                   text[start + end - 1] == '\t' ||
                   text[start + end - 1] == '\r'))
        --end;

    UINTN i = 0;
    while (i < end) {
        text[i] = text[start + i];
        ++i;
    }
    text[i] = 0;
}

static EFI_STATUS open_file(CHAR16 *path, EFI_FILE_PROTOCOL **file)
{
    if (!g_root)
        return EFI_ABORTED;
    return g_root->Open(g_root, file, path, EFI_FILE_MODE_READ, 0);
}

static EFI_STATUS read_whole_file(CHAR16 *path, void **buffer, UINTN *length)
{
    EFI_FILE_PROTOCOL *file = 0;
    EFI_FILE_INFO *info = 0;
    UINTN info_size = 0;
    UINTN data_size;
    void *data = 0;
    EFI_STATUS status = open_file(path, &file);

    if (EFI_ERROR(status))
        return status;

    status = file->GetInfo(file, &g_file_info_guid, &info_size, 0);
    if (status != EFI_BUFFER_TOO_SMALL || info_size < sizeof(EFI_FILE_INFO)) {
        file->Close(file);
        return EFI_ABORTED;
    }

    status = g_st->BootServices->AllocatePool(EFI_LOADER_DATA, info_size, (void **)&info);
    if (EFI_ERROR(status)) {
        file->Close(file);
        return status;
    }

    status = file->GetInfo(file, &g_file_info_guid, &info_size, info);
    if (EFI_ERROR(status)) {
        g_st->BootServices->FreePool(info);
        file->Close(file);
        return status;
    }

    if (info->FileSize > (UINT64)(~(UINTN)0)) {
        g_st->BootServices->FreePool(info);
        file->Close(file);
        return EFI_ABORTED;
    }

    data_size = (UINTN)info->FileSize;
    g_st->BootServices->FreePool(info);
    if (data_size == (UINTN)(~(UINTN)0)) {
        file->Close(file);
        return EFI_ABORTED;
    }

    status = g_st->BootServices->AllocatePool(EFI_LOADER_DATA,
                                               data_size + 1,
                                               &data);
    if (EFI_ERROR(status)) {
        file->Close(file);
        return status;
    }

    UINTN read_size = data_size;
    status = file->Read(file, &read_size, data);
    file->Close(file);

    if (EFI_ERROR(status) || read_size != data_size) {
        g_st->BootServices->FreePool(data);
        return EFI_ABORTED;
    }

    ((UINT8 *)data)[data_size] = 0;
    *buffer = data;
    *length = data_size;
    return EFI_SUCCESS;
}

static void load_game_config(void)
{
    static CHAR16 config_path[] = u"\\EFI\\EFI-gaming\\games.cfg";
    char *config;
    void *raw = 0;
    UINTN length = 0;

    g_game_count = 0;
    EFI_STATUS status = read_whole_file(config_path, &raw, &length);
    if (EFI_ERROR(status))
        return;

    if (length >= CONFIG_CAP) {
        g_st->BootServices->FreePool(raw);
        return;
    }

    config = (char *)raw;
    config[length] = 0;

    UINTN pos = 0;
    while (pos < length && g_game_count < MAX_GAMES) {
        char line[PATH_CAP + NAME_CAP + 2];
        UINTN n = 0;

        while (pos < length && config[pos] != '\n' &&
               n < sizeof(line) - 1)
            line[n++] = config[pos++];
        if (pos < length && config[pos] == '\n')
            ++pos;
        line[n] = 0;
        trim_ascii(line);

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
        trim_ascii(name);
        trim_ascii(path);

        if (!name[0] || path[0] != '\\')
            continue;

        GAME_ENTRY *entry = &g_games[g_game_count];
        if (!ascii_to_char16(name, entry->name, NAME_CAP) ||
            !ascii_to_char16(path, entry->path, PATH_CAP))
            continue;

        ++g_game_count;
    }

    g_st->BootServices->FreePool(raw);
}

static void launch_game(GAME_ENTRY *game)
{
    void *image_data = 0;
    UINTN image_size = 0;
    EFI_HANDLE child_image = 0;
    EFI_STATUS status = read_whole_file(game->path, &image_data, &image_size);

    clear_screen();
    set_color(0x0F);
    print(u"Launching: ");
    print(game->name);
    print(u"\r\n");

    if (EFI_ERROR(status)) {
        print(u"Could not read the game image. Press any key.");
        EFI_INPUT_KEY key;
        read_key(&key);
        return;
    }

    status = g_st->BootServices->LoadImage(
        0, g_image_handle, 0, image_data, image_size, &child_image);

    if (EFI_ERROR(status)) {
        print(u"LoadImage failed. Press any key.");
        EFI_INPUT_KEY key;
        read_key(&key);
        g_st->BootServices->FreePool(image_data);
        return;
    }

    status = g_st->BootServices->StartImage(child_image, 0, 0);
    g_st->BootServices->UnloadImage(child_image);
    g_st->BootServices->FreePool(image_data);

    clear_screen();
    print(u"Game returned to GameLoader.\r\n");
    if (EFI_ERROR(status))
        print(u"The game returned an EFI error status.\r\n");
    print(u"Press any key to continue.");
    EFI_INPUT_KEY key;
    read_key(&key);
}

static void games_screen(void)
{
    load_game_config();

    if (!g_game_count) {
        clear_screen();
        set_color(0x0F);
        print(u"Games\r\n");
        print(u"----------------------------------------\r\n");
        print(u"No games configured. Add entries to:\r\n");
        print(u"\\EFI\\EFI-gaming\\games.cfg\r\n");
        print(u"Format: Display Name|\\EFI\\EFI-gaming\\Games\\Game.efi\r\n");
        print(u"\r\nPress any key to return.");
        EFI_INPUT_KEY key;
        read_key(&key);
        return;
    }

    UINTN selected = 0;
    for (;;) {
        clear_screen();
        set_color(0x0F);
        print(u"Games\r\n----------------------------------------\r\n");
        for (UINTN i = 0; i < g_game_count; ++i) {
            if (i == selected) {
                set_color(0x70);
                print(u"  > ");
            } else {
                set_color(0x0F);
                print(u"    ");
            }
            print(g_games[i].name);
            print(u"\r\n");
        }
        set_color(0x08);
        print(u"\r\nUp/Down: Navigate   Enter: Launch   Esc: Back");
        set_color(0x0F);

        EFI_INPUT_KEY key = {0, 0};
        if (EFI_ERROR(read_key(&key)))
            continue;
        if (key.ScanCode == EFI_SCAN_ESC)
            return;
        if (key.ScanCode == EFI_SCAN_UP || key.ScanCode == EFI_SCAN_DOWN) {
            selected = navigate(selected, g_game_count, key);
            continue;
        }
        if (key.UnicodeChar == u'\r')
            launch_game(&g_games[selected]);
    }
}

static void power_menu(void)
{
    UINTN selected = 0;
    const UINTN count = ARRAY_COUNT(g_power_items);

    for (;;) {
        draw_menu(u"Power options", (CHAR16 **)g_power_items, count, selected);
        EFI_INPUT_KEY key = {0, 0};

        if (EFI_ERROR(read_key(&key)))
            continue;
        if (key.ScanCode == EFI_SCAN_ESC)
            return;
        if (key.ScanCode == EFI_SCAN_UP || key.ScanCode == EFI_SCAN_DOWN) {
            selected = navigate(selected, count, key);
            continue;
        }
        if (key.UnicodeChar != u'\r')
            continue;

        if (selected == 0)
            g_st->RuntimeServices->ResetSystem(EFI_RESET_COLD, EFI_SUCCESS, 0, 0);
        else
            g_st->RuntimeServices->ResetSystem(EFI_RESET_SHUTDOWN, EFI_SUCCESS, 0, 0);
    }
}

static EFI_STATUS initialize_filesystem(void)
{
    EFI_LOADED_IMAGE_PROTOCOL *loaded_image = 0;
    EFI_SIMPLE_FILE_SYSTEM_PROTOCOL *filesystem = 0;

    EFI_STATUS status = g_st->BootServices->HandleProtocol(
        g_image_handle, &g_loaded_image_guid, (void **)&loaded_image);
    if (EFI_ERROR(status) || !loaded_image)
        return EFI_ABORTED;

    status = g_st->BootServices->HandleProtocol(
        loaded_image->DeviceHandle, &g_simple_fs_guid, (void **)&filesystem);
    if (EFI_ERROR(status) || !filesystem)
        return EFI_ABORTED;

    return filesystem->OpenVolume(filesystem, &g_root);
}

EFI_STATUS EFIAPI efi_main(EFI_HANDLE image_handle, EFI_SYSTEM_TABLE *system_table)
{
    g_image_handle = image_handle;

    if (!system_table || !system_table->ConOut || !system_table->ConIn ||
        !system_table->BootServices || !system_table->RuntimeServices)
        return EFI_INVALID_PARAMETER;

    g_st = system_table;
    initialize_filesystem();

    UINTN selected = 0;
    const UINTN count = ARRAY_COUNT(g_main_items);

    for (;;) {
        EFI_INPUT_KEY key = {0, 0};
        draw_menu(g_title, (CHAR16 **)g_main_items, count, selected);

        if (EFI_ERROR(read_key(&key)))
            continue;
        if (key.ScanCode == EFI_SCAN_ESC) {
            power_menu();
            continue;
        }
        if (key.ScanCode == EFI_SCAN_UP || key.ScanCode == EFI_SCAN_DOWN) {
            selected = navigate(selected, count, key);
            continue;
        }
        if (key.UnicodeChar != u'\r')
            continue;

        if (selected == 0)
            games_screen();
        else
            return EFI_SUCCESS;
    }
}
