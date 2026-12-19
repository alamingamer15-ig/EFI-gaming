NASM ?= nasm
CC ?= clang
LD ?= ld.lld
OBJCOPY ?= llvm-objcopy
BUILD := build
CFLAGS := --target=x86_64-elf -ffreestanding -fno-builtin -fno-stack-protector -fno-pic -mno-red-zone -mcmodel=small -O2 -Wall -Wextra -Ifs/lwext4/include -I.
LDFLAGS := -nostdlib -static -T linker.ld
# Explicit EXT2-only source set. EXT3/EXT4 extent, journal, xattr and mkfs
# implementations are deliberately not built or linked.
LWEXT4_SRCS := fs/lwext4/src/ext4.c \
 fs/lwext4/src/ext4_balloc.c \
 fs/lwext4/src/ext4_bcache.c \
 fs/lwext4/src/ext4_bitmap.c \
 fs/lwext4/src/ext4_block_group.c \
 fs/lwext4/src/ext4_blockdev.c \
 fs/lwext4/src/ext4_crc32.c \
 fs/lwext4/src/ext4_debug.c \
 fs/lwext4/src/ext4_dir.c \
 fs/lwext4/src/ext4_dir_idx.c \
 fs/lwext4/src/ext4_fs.c \
 fs/lwext4/src/ext4_hash.c \
 fs/lwext4/src/ext4_ialloc.c \
 fs/lwext4/src/ext4_inode.c \
 fs/lwext4/src/ext4_super.c \
 fs/lwext4/src/ext4_trans.c
LWEXT4_OBJS := $(patsubst fs/lwext4/src/%.c,$(BUILD)/lwext4_%.o,$(LWEXT4_SRCS))
OBJS := $(BUILD)/stage2.o $(BUILD)/bios_edd.o $(BUILD)/main.o $(BUILD)/bios_disk.o $(BUILD)/lwext4_port.o $(LWEXT4_OBJS)
.PHONY: all image test test-layout test-qemu clean
all: image
image: $(BUILD)/bios.img
$(BUILD):
	mkdir -p $@
$(BUILD)/boot.bin: boot.asm | $(BUILD)
	$(NASM) -f bin $< -o $@
	test "$$(stat -c%s $@)" -eq 512
$(BUILD)/stage2.o: stage2.asm | $(BUILD)
	$(NASM) -f elf64 $< -o $@
$(BUILD)/bios_edd.o: bios_edd.asm | $(BUILD)
	$(NASM) -f elf64 $< -o $@
$(BUILD)/main.o: main.c fs/lwext4/include/ext4.h | $(BUILD)
	$(CC) $(CFLAGS) -c $< -o $@
$(BUILD)/bios_disk.o: bios_disk.c fs/lwext4/include/ext4_blockdev.h | $(BUILD)
	$(CC) $(CFLAGS) -c $< -o $@
$(BUILD)/lwext4_port.o: fs/lwext4/port/lwext4_port.c | $(BUILD)
	$(CC) $(CFLAGS) -Ifs/lwext4/port -c $< -o $@
$(BUILD)/lwext4_%.o: fs/lwext4/src/%.c | $(BUILD)
	$(CC) $(CFLAGS) -c $< -o $@
$(BUILD)/stage2.elf: $(OBJS) linker.ld
	$(LD) $(LDFLAGS) -o $@ $(OBJS)
$(BUILD)/stage2.bin: $(BUILD)/stage2.elf
	$(OBJCOPY) -O binary $< $@
	test "$$(stat -c%s $@)" -le 97792
$(BUILD)/bios.img: $(BUILD)/boot.bin $(BUILD)/stage2.bin package-image.sh
	bash package-image.sh
test-layout: $(BUILD)/bios.img
	bash tests/image-layout.sh
test-qemu: $(BUILD)/bios.img
	bash tests/qemu-boot.sh
test: test-layout test-qemu
clean:
	rm -rf $(BUILD)
