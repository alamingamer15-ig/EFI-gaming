NASM ?= nasm
CC ?= clang
LD ?= ld.lld
OBJCOPY ?= llvm-objcopy

BUILD := build
CFLAGS := -ffreestanding -fno-stack-protector -fno-pic -mno-red-zone -mcmodel=small -O2 -Wall -Wextra -Werror
LDFLAGS := -nostdlib -static -T linker.ld

.PHONY: all clean
all: $(BUILD)/bios.img

$(BUILD):
	mkdir -p $(BUILD)

$(BUILD)/boot.bin: boot.asm | $(BUILD)
	$(NASM) -f bin $< -o $@

$(BUILD)/stage2.o: stage2.asm | $(BUILD)
	$(NASM) -f elf64 $< -o $@

$(BUILD)/main.o: main.c | $(BUILD)
	$(CC) --target=x86_64-elf $(CFLAGS) -c $< -o $@

$(BUILD)/stage2.elf: $(BUILD)/stage2.o $(BUILD)/main.o linker.ld
	$(LD) $(LDFLAGS) -o $@ $(BUILD)/stage2.o $(BUILD)/main.o

$(BUILD)/stage2.bin: $(BUILD)/stage2.elf
	$(OBJCOPY) -O binary $< $@
	test "$$(stat -c%s $@)" -le 32768

$(BUILD)/bios.img: $(BUILD)/boot.bin $(BUILD)/stage2.bin
	truncate -s 1474560 $@
	dd if=$(BUILD)/boot.bin of=$@ conv=notrunc status=none
	dd if=$(BUILD)/stage2.bin of=$@ bs=512 seek=1 conv=notrunc status=none

clean:
	rm -rf $(BUILD)
