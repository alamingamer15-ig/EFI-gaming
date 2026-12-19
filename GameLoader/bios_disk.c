#include "fs/block.h"
#include <stdint.h>

extern int bios_edd_transfer(uint64_t lba, uint32_t count,
                             void *buffer, int write);

static int bios_read(void *context, uint64_t lba, uint32_t count, void *buffer) {
    (void)context;
    return bios_edd_transfer(lba, count, buffer, 0);
}

static int bios_write(void *context, uint64_t lba, uint32_t count,
                      const void *buffer) {
    (void)context;
    return bios_edd_transfer(lba, count, (void *)buffer, 1);
}

/* EDD has no portable cache-flush operation. BIOS write completion is the
 * strongest guarantee available through this interface. */
static int bios_flush(void *context) {
    (void)context;
    return 0;
}

static const dnl_block_ops_t bios_ops = {
    bios_read, bios_write, bios_flush
};
static dnl_block_device_t bios_device;

/* 64-bit EDD LBAs are accepted; actual capacity is bounded by the partition
 * wrapper and by BIOS read/write failures rather than an ATA geometry guess. */
int gameloader_bios_disk_init(void) {
    return dnl_block_device_init(&bios_device, &bios_ops, 0,
                                 0x100000000ull, 512, 0);
}

dnl_block_device_t *gameloader_bios_disk_device(void) {
    return &bios_device;
}
