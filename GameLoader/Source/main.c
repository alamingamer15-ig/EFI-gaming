#include "uefi.h"

#define ARRAY_COUNT(a) (sizeof(a) / sizeof((a)[0]))

static EFI_SYSTEM_TABLE *g_st;

static CHAR16 *const g_title = u"EFI-gaming / GameLoader";
static CHAR16 *const g_main_items[] = {
    u"Games",
    u"Power options",
    u"Exit to firmware"
};
static CHAR16 *const g_power_items[] = {
    u"Return to GameLoader",
    u"Reboot",
    u"Shut down"
};

static void print(CHAR16 *text)
{
    g_st->ConOut->OutputString(g_st->ConOut, text);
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
    print(u"\r\nEsc: Back / Power options");
    set_color(0x0F);
}

static EFI_STATUS read_key(EFI_INPUT_KEY *key)
{
    EFI_STATUS status;

    for (;;) {
        status = g_st->ConIn->ReadKeyStroke(g_st->ConIn, key);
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
    if (key.ScanCode == EFI_SCAN_UP) {
        return selected == 0 ? count - 1 : selected - 1;
    }

    if (key.ScanCode == EFI_SCAN_DOWN) {
        return (selected + 1) % count;
    }

    return selected;
}

static void power_menu(void)
{
    UINTN selected = 0;
    const UINTN count = ARRAY_COUNT(g_power_items);

    for (;;) {
        EFI_INPUT_KEY key = {0, 0};
        draw_menu(u"Power options", (CHAR16 **)g_power_items, count, selected);

        if (EFI_ERROR(read_key(&key)))
            continue;

        if (key.ScanCode == EFI_SCAN_ESC) {
            return;
        }

        if (key.ScanCode == EFI_SCAN_UP || key.ScanCode == EFI_SCAN_DOWN) {
            selected = navigate(selected, count, key);
            continue;
        }

        if (key.UnicodeChar != u'\r')
            continue;

        switch (selected) {
        case 0:
            return;
        case 1:
            g_st->RuntimeServices->ResetSystem(EFI_RESET_COLD, EFI_SUCCESS, 0, 0);
            break;
        case 2:
            g_st->RuntimeServices->ResetSystem(EFI_RESET_SHUTDOWN, EFI_SUCCESS, 0, 0);
            break;
        default:
            break;
        }
    }
}

static void games_screen(void)
{
    clear_screen();
    set_color(0x0F);
    print(u"Games\r\n");
    print(u"----------------------------------------\r\n");
    print(u"No games are configured yet.\r\n");
    print(u"\r\nPress any key to return.");
    EFI_INPUT_KEY key;
    read_key(&key);
}

EFI_STATUS EFIAPI efi_main(EFI_HANDLE image_handle, EFI_SYSTEM_TABLE *system_table)
{
    (void)image_handle;

    if (system_table == 0 || system_table->ConOut == 0 ||
        system_table->ConIn == 0 || system_table->BootServices == 0 ||
        system_table->RuntimeServices == 0) {
        return EFI_INVALID_PARAMETER;
    }

    g_st = system_table;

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

        switch (selected) {
        case 0:
            games_screen();
            break;
        case 1:
            power_menu();
            break;
        case 2:
            return EFI_SUCCESS;
        default:
            break;
        }
    }
}
