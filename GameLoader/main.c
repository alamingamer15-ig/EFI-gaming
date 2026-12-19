#include <stdint.h>
#include "fs/block.h"
#include "fs/ext2.h"
#define VGA ((volatile uint16_t*)0xB8000)
extern int gameloader_bios_disk_init(void);
extern dnl_block_device_t *gameloader_bios_disk_device(void);
extern volatile uint32_t bios_partition_start, bios_partition_size;
extern volatile uint8_t bios_partition_type;
typedef struct { dnl_block_device_t *disk; uint64_t first, count; } part_t;
static part_t part;
static dnl_block_device_t partdev;
static dnl_ext2_fs_t fs;
static void debug(const char *s) {
    while (*s) __asm__ volatile("outb %0,$0xE9"::"a"(*s++));
}
static void put(unsigned x, unsigned y, const char *s) {
    volatile uint16_t *p = VGA + y * 80 + x;
    while (*s) *p++ = 0x0f00 | (uint8_t)*s++;
}
static int rd(void *c, uint64_t l, uint32_t n, void *b) {
    part_t *p = c;
    if (l >= p->count || (uint64_t)n > p->count - l) return -1;
    return dnl_block_read(p->disk, p->first + l, n, b);
}
static int wr(void *c, uint64_t l, uint32_t n, const void *b) {
    part_t *p = c;
    if (l >= p->count || (uint64_t)n > p->count - l) return -1;
    return dnl_block_write(p->disk, p->first + l, n, b);
}
static int fl(void *c) {
    return dnl_block_flush(((part_t *)c)->disk);
}
static const dnl_block_ops_t part_ops = { rd, wr, fl };

void bios_main(void) {
    for (unsigned i = 0; i < 2000; i++) VGA[i] = 0x0f20;
    put(2, 2, "bootable-gaming - BIOS / x86-64");
    debug("BOOTABLE-GAMING:LONG_MODE_OK\n");
    if (gameloader_bios_disk_init()) {
        put(2, 4, "BIOS EDD disk init failed");
        debug("BIOS_EDD:INIT_FAIL\n");
        goto halt;
    }
    part.disk = gameloader_bios_disk_device();
    part.first = bios_partition_start;
    part.count = bios_partition_size;
    if (bios_partition_type != 0x83 ||
        part.first == 0 || part.count == 0 ||
        part.first > part.disk->block_count ||
        part.count > part.disk->block_count - part.first) {
        put(2, 4, "Invalid MBR EXT2 partition");
        debug("MBR:PARTITION_INVALID\n");
        goto halt;
    }
    if (dnl_block_device_init(&partdev, &part_ops, &part,
                              part.count, 512, 0)) {
        put(2, 4, "Partition block device failed");
        goto halt;
    }
    put(2, 4, "BIOS EDD USB/disk backend active");
    debug("BIOS_EDD:READY\n");
    if (dnl_ext2_mount(&fs, &partdev)) {
        put(2, 6, "EXT2 mount failed");
        debug("EXT2:MOUNT_FAIL\n");
        goto halt;
    }
    put(2, 6, "EXT2 filesystem mounted");
    debug("EXT2:MOUNT_OK\n");
    dnl_ext2_inode_t inode;
    uint32_t ino;
    if (dnl_ext2_lookup(&fs, "/boot/gameloader/games", &inode, &ino) == 0) {
        put(2, 8, "Games directory found");
        debug("EXT2:GAMES_DIR_OK\n");
    } else {
        put(2, 8, "Games directory missing");
        debug("EXT2:GAMES_DIR_MISSING\n");
    }
    put(2, 10, dnl_ext2_writable(&fs) ? "EXT2 writes enabled" :
                                         "EXT2 read-only");
halt:
    for (;;) __asm__ volatile("hlt");
}
