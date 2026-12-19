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

extern int bios_edd_transfer(uint64_t lba, uint32_t count, void *buffer, int write);
extern volatile uint32_t bios_partition_start;
extern int gameloader_ext2_mount(void);
extern int gameloader_ext2_games_dir_exists(void);

static uint8_t edd_probe_sector[1024] __attribute__((aligned(16)));

void bios_main(void) {
    for (unsigned i = 0; i < 2000; i++) VGA[i] = 0x0f20;
    put(2, 2, "bootable-gaming - BIOS / x86-64");
    debug("BOOTABLE-GAMING:LONG_MODE_OK\n");

    debug("EDD:SUPERBLOCK_PROBE_START\n");
    if (bios_edd_transfer((uint64_t)bios_partition_start + 2u, 2,
                          edd_probe_sector, 0) == 0) {
        uint16_t magic = *(const uint16_t *)(edd_probe_sector + 56);
        debug(magic == 0xEF53 ? "EDD:SB_MAGIC_OK\n" : "EDD:SB_MAGIC_BAD\n");
    } else {
        debug("EDD:SB_READ_FAIL\n");
    }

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
