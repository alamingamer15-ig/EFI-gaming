#include <stdint.h>

#define VGA ((volatile uint16_t *)0xB8000)
#define VGA_WIDTH 80
#define VGA_HEIGHT 25
#define COLOR 0x0F

static void clear_screen(void) {
    for (unsigned i = 0; i < VGA_WIDTH * VGA_HEIGHT; ++i)
        VGA[i] = ((uint16_t)COLOR << 8) | ' ';
}

static void write_at(unsigned x, unsigned y, const char *s) {
    volatile uint16_t *p = VGA + y * VGA_WIDTH + x;
    while (*s)
        *p++ = ((uint16_t)COLOR << 8) | (uint8_t)*s++;
}

void bios_main(void) {
    clear_screen();
    write_at(2, 2, "EFI-gaming - Legacy BIOS / CSM");
    write_at(2, 4, "64-bit long mode: ACTIVE");
    write_at(2, 6, "BIOS bootstrap successfully transferred control to x86-64.");
    write_at(2, 8, "GameLoader menu and bootable-game handoff are not implemented yet.");
    write_at(2, 10, "This build verifies the 16-bit BIOS -> 64-bit transition.");
    for (;;) __asm__ volatile ("hlt");
}
