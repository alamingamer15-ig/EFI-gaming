BITS 16
section .text
global stage2_start
extern bios_main
extern __bss_start
extern __bss_end
extern bios_boot_drive
extern bios_partition_start
extern bios_partition_size
extern bios_partition_type
extern bios_saved_gdtr

stage2_start:
    cli
    cld
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov [bios_boot_drive], dl
    ; Copy partition metadata from the still-resident MBR before any BIOS
    ; service can reuse low-memory scratch space.
    mov eax, [0x7c00 + 446 + 8]
    mov [bios_partition_start], eax
    mov eax, [0x7c00 + 446 + 12]
    mov [bios_partition_size], eax
    mov al, [0x7c00 + 446 + 4]
    mov [bios_partition_type], al
    mov sp, 0x7C00

    ; Enable A20 through the fast gate.
    in al, 0x92
    or al, 2
    and al, 0xFE
    out 0x92, al

    ; Clear and build identity-mapped paging structures below 64 KiB.
    mov edi, 0x1000
    xor eax, eax
    mov ecx, 3072
    rep stosd

    mov dword [0x1000], 0x2003
    mov dword [0x2000], 0x3003

    mov edi, 0x3000
    mov eax, 0x00000083
    mov ecx, 512
.map_pages:
    mov [edi], eax
    mov dword [edi + 4], 0
    add eax, 0x200000
    add edi, 8
    loop .map_pages

    o32 sgdt [bios_saved_gdtr]
    lgdt [gdt_descriptor]

    ; Real mode -> 32-bit protected mode.
    mov eax, cr0
    or eax, 1
    mov cr0, eax
    jmp 0x18:protected_mode_start

BITS 32
protected_mode_start:
    mov ax, 0x10
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov esp, 0x7C00

    mov eax, cr4
    or eax, 1 << 5
    mov cr4, eax

    mov eax, 0x1000
    mov cr3, eax

    mov ecx, 0xC0000080
    rdmsr
    or eax, 1 << 8
    wrmsr

    ; Enable paging only after PE, PAE and LME are all active.
    mov eax, cr0
    or eax, 1 << 31
    mov cr0, eax
    jmp 0x08:long_mode_start

BITS 64
long_mode_start:
    mov ax, 0x10
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov fs, ax
    mov gs, ax
    mov rsp, 0x7C00
    xor rbp, rbp

    ; The ELF loader does not copy .bss from the disk image. Clear it before
    ; C globals (including the EXT2 buffers and BIOS block device) are used.
    cld
    lea rdi, [rel __bss_start]
    lea rcx, [rel __bss_end]
    sub rcx, rdi
    xor eax, eax
    rep stosb
    call bios_main

.hang:
    cli
    hlt
    jmp .hang

BITS 16
align 8
gdt:
    dq 0
    dq 0x00AF9A000000FFFF       ; 0x08: 64-bit code
    dq 0x00CF92000000FFFF       ; 0x10: 32-bit data
    dq 0x00CF9A000000FFFF       ; 0x18: 32-bit code
gdt_end:
global gdt_descriptor
gdt_descriptor:
    dw gdt_end - gdt - 1
    dd gdt
