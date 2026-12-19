#include <stdint.h>
#include <ext4.h>

extern int bios_edd_transfer(uint64_t lba, uint32_t count,
                             void *buffer, int write);
extern volatile uint32_t bios_partition_start;
extern volatile uint32_t bios_partition_size;

static void disk_trace(char c) { __asm__ volatile("outb %0,$0xE9" : : "a"(c)); }

static uint8_t usb_sector_buffer[512] __attribute__((aligned(16)));

static int usb_open(struct ext4_blockdev *bdev) {
    uint64_t first = bios_partition_start;
    uint64_t count = bios_partition_size;
    if (!first || !count || first + count < first)
        return EINVAL;
    bdev->part_offset = first * 512u;
    bdev->part_size = count * 512u;
    bdev->bdif->ph_bcnt = first + count;
    return EOK;
}

static int usb_read(struct ext4_blockdev *bdev, void *buffer,
                    uint64_t lba, uint32_t count) {
    if (!count || lba >= bdev->bdif->ph_bcnt ||
        (uint64_t)count > bdev->bdif->ph_bcnt - lba)
        return EIO;
    return bios_edd_transfer(lba, count, buffer, 0) == 0 ? EOK : EIO;
}

static int usb_write(struct ext4_blockdev *bdev, const void *buffer,
                     uint64_t lba, uint32_t count) {
    (void)bdev; (void)buffer; (void)lba; (void)count;
    return EROFS;
}

static int usb_close(struct ext4_blockdev *bdev) {
    (void)bdev;
    return EOK;
}

static struct ext4_blockdev_iface usb_iface = {
    .open = usb_open,
    .bread = usb_read,
    .bwrite = usb_write,
    .close = usb_close,
    .lock = 0,
    .unlock = 0,
    .ph_bsize = 512,
    .ph_bcnt = 0,
    .ph_bbuf = usb_sector_buffer,
    .ph_refctr = 0,
    .bread_ctr = 0,
    .bwrite_ctr = 0,
    .p_user = 0
};

static struct ext4_blockdev usb_device = {
    .bdif = &usb_iface,
    .part_offset = 0,
    .part_size = 0,
    .bc = 0,
    .lg_bsize = 0,
    .lg_bcnt = 0,
    .cache_write_back = 0,
    .fs = 0,
    .journal = 0
};

int gameloader_ext2_mount(void) {
    disk_trace('A');
    int r = ext4_device_register(&usb_device, "usb0");
    disk_trace('B');
    if (r != EOK && r != EEXIST)
        return r;
    disk_trace('C');
    r = ext4_mount("usb0", "/", true);
    disk_trace('D');
    return r;
}

int gameloader_ext2_games_dir_exists(void) {
    return ext4_inode_exist("/boot/gameloader/games", EXT4_DE_DIR) == EOK;
}
