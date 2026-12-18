NASM ?= nasm
CC ?= clang
LD ?= ld.lld
OBJCOPY ?= llvm-objcopy

BUILD := build
CFLAGS := -ffreestanding -fno-stack-protector -fno-pic -mno-red-zone -mcmodel=small -O2 -Wall -Wextra -Werror
LDFLAGS := -nostdlib -static -T linker.ld

.PHONY: all image test test-layout test-qemu clean
all: image

image: $(BUILD)/bios.img

$(BUILD):
	mkdir -p $(BUILD)

$(BUILD)/boot.bin: boot.asm | $(BUILD)
	$(NASM) -f bin $< -o $@
	test "$$(stat -c%s $@)" -eq 512

$(BUILD)/stage2.o: stage2.asm | $(BUILD)
	$(NASM) -f elf64 $< -o $@

$(BUILD)/main.o: main.c | $(BUILD)
	$(CC) --target=x86_64-elf $(CFLAGS) -c $< -o $@

$(BUILD)/stage2.elf: $(BUILD)/stage2.o $(BUILD)/main.o linker.ld
	$(LD) $(LDFLAGS) -o $@ $(BUILD)/stage2.o $(BUILD)/main.o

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
