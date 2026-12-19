#include <stdint.h>
#include <ext4.h>

#define VGA ((volatile uint16_t*)0xB8000)

static void debug(const char *s) {
    while (*s) __asm__ volatile("outb %0,$0xE9"::"a"(*s++));
}

static void put(unsigned x, unsigned y, const char *s) {
    volatile uint16_t *p = VGA + y * 80 + x;
    while (*s) *p++ = 0x0f00 | (uint8_t)*s++;
}

extern int gameloader_ext2_mount(void);
extern int gameloader_ext2_games_dir_exists(void);

void bios_main(void) {
    for (unsigned i = 0; i < 2000; i++) VGA[i] = 0x0f20;
    put(2, 2, "bootable-gaming - BIOS / x86-64");
    debug("BOOTABLE-GAMING:LONG_MODE_OK\n");

    put(2, 4, "Mounting USB EXT2...");
    int r = gameloader_ext2_mount();
    if (r != EOK) {
        put(2, 6, "EXT2 mount failed");
        debug("LWEXT4:EXT2_MOUNT_FAIL\n");
        goto halt;
    }

    put(2, 6, "EXT2 filesystem mounted");
    debug("LWEXT4:EXT2_MOUNT_OK\n");

    if (gameloader_ext2_games_dir_exists()) {
        put(2, 8, "Games directory found");
        debug("LWEXT4:GAMES_DIR_OK\n");
    } else {
        put(2, 8, "Games directory missing");
        debug("LWEXT4:GAMES_DIR_MISSING\n");
    }
halt:
    for (;;) __asm__ volatile("hlt");
}
