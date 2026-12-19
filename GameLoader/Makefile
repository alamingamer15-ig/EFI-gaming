NASM ?= nasm
CC ?= clang
LD ?= ld.lld
OBJCOPY ?= llvm-objcopy
BUILD := build
CFLAGS := --target=x86_64-elf -ffreestanding -fno-stack-protector -fno-pic -mno-red-zone -mcmodel=small -O2 -Wall -Wextra -I.
LDFLAGS := -nostdlib -static -T linker.ld
OBJS := $(BUILD)/stage2.o $(BUILD)/bios_edd.o $(BUILD)/main.o $(BUILD)/block.o $(BUILD)/ext2.o $(BUILD)/bios_disk.o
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
$(BUILD)/main.o: main.c fs/block.h fs/ext2.h | $(BUILD)
	$(CC) $(CFLAGS) -c $< -o $@
$(BUILD)/block.o: fs/block.c fs/block.h | $(BUILD)
	$(CC) $(CFLAGS) -c $< -o $@
$(BUILD)/ext2.o: fs/ext2.c fs/ext2.h fs/block.h | $(BUILD)
	$(CC) $(CFLAGS) -c $< -o $@
$(BUILD)/bios_disk.o: bios_disk.c fs/block.h | $(BUILD)
	$(CC) $(CFLAGS) -c $< -o $@
$(BUILD)/stage2.elf: $(OBJS) linker.ld
	$(LD) $(LDFLAGS) -o $@ $(OBJS)
$(BUILD)/stage2.bin: $(BUILD)/stage2.elf
	$(OBJCOPY) -O binary $< $@
	test "$$(stat -c%s $@)" -le 32768
$(BUILD)/bios.img: $(BUILD)/boot.bin $(BUILD)/stage2.bin package-image.sh
	bash package-image.sh
test-layout: $(BUILD)/bios.img
	bash tests/image-layout.sh
test-qemu: $(BUILD)/bios.img
	bash tests/qemu-boot.sh
test: test-layout test-qemu
clean:
	rm -rf $(BUILD)
