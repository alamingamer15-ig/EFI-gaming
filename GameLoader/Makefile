CLANG ?= clang
LLD_LINK ?= lld-link

BUILD_DIR := build
TARGET := $(BUILD_DIR)/BOOTX64.EFI
OBJECTS := $(BUILD_DIR)/main.obj $(BUILD_DIR)/config.obj
SOURCE := Source/main.c
INCLUDE := Include

CFLAGS := --target=x86_64-pc-windows-msvc -std=c11 -O2 -Wall -Wextra \
          -ffreestanding -fshort-wchar -fno-stack-protector \
          -fno-asynchronous-unwind-tables -mno-red-zone -I$(INCLUDE)

LDFLAGS := /subsystem:efi_application /entry:efi_main /nodefaultlib \
           /machine:x64 /opt:ref /out:$(TARGET)

.PHONY: all clean

all: $(TARGET)

$(TARGET): $(OBJECTS)
	$(LLD_LINK) $(LDFLAGS) $(OBJECTS)

$(BUILD_DIR)/main.obj: $(SOURCE) $(INCLUDE)/uefi.h $(INCLUDE)/config.h
	mkdir -p $(BUILD_DIR)
	$(CLANG) $(CFLAGS) -c $(SOURCE) -o $@

$(BUILD_DIR)/config.obj: Source/config.c $(INCLUDE)/uefi.h $(INCLUDE)/config.h
	mkdir -p $(BUILD_DIR)
	$(CLANG) $(CFLAGS) -c Source/config.c -o $@

clean:
	rm -rf $(BUILD_DIR)
