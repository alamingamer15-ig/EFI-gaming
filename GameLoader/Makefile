NASM ?= nasm
CC ?= clang
LD ?= ld.lld
OBJCOPY ?= llvm-objcopy
BUILD := build
CFLAGS := --target=x86_64-elf -ffreestanding -fno-builtin -fno-stack-protector -fno-pic -mno-red-zone -mcmodel=small -O2 -Wall -Wextra -Ifs/lwext4/include -I.
LDFLAGS := -nostdlib -static -T linker.ld
LWEXT4_SRCS := $(wildcard fs/lwext4/src/*.c)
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
	test "$$(stat -c%s $@)" -le 65536
$(BUILD)/bios.img: $(BUILD)/boot.bin $(BUILD)/stage2.bin package-image.sh
	bash package-image.sh
test-layout: $(BUILD)/bios.img
	bash tests/image-layout.sh
test-qemu: $(BUILD)/bios.img
	bash tests/qemu-boot.sh
test: test-layout test-qemu
clean:
	rm -rf $(BUILD)
