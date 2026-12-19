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

stage2_start:
    mov al, 'S'
    out 0xe9, al
    mov al, dl
    call stage2_hex8
    cli
    cld
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00

    ; Keep handoff data and BIOS packets out of the first 4 KiB:
    ; Linux documents 0x0000-0x0fff as BIOS/MBR-reserved, and GRUB
    ; likewise keeps its own state in its loaded image/allocated buffers.
    ; Reserve 0x60000-0x62000, after checking conventional memory with INT 12h.
    mov ax, 0x6000
    mov es, ax
    mov [es:0x0000], dl
    mov al, 's'
    out 0xe9, al
    mov al, [es:0x0000]
    call stage2_hex8
    mov eax, [0x7c00 + 446 + 8]
    mov [es:0x0004], eax
    mov eax, [0x7c00 + 446 + 12]
    mov [es:0x0008], eax
    mov al, [0x7c00 + 446 + 4]
    mov [es:0x000c], al

    ; INT 12h reports conventional memory in KiB, excluding the EBDA.
    ; 0x62000 is 392 KiB; require the entire reserved window to be below it.
    int 0x12
    cmp ax, 392
    jb .low_memory
    xor ax, ax
    mov ds, ax
    mov es, ax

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

    ; Load the stage-two GDT for the protected/long-mode transition.
    lgdt [gdt_descriptor]

    ; Real mode -> 32-bit protected mode.
    mov eax, cr0
    or eax, 1
    mov cr0, eax
    jmp 0x18:protected_mode_start

.low_memory:
    mov al, '!'
    out 0xe9, al
    cli
.low_memory_halt:
    hlt
    jmp .low_memory_halt

BITS 16
stage2_hex8:
    push ax
    push bx
    mov bl, al
    shr al, 4
    call stage2_nibble
    mov al, bl
    and al, 0x0f
    call stage2_nibble
    pop bx
    pop ax
    ret
stage2_nibble:
    and al, 0x0f
    cmp al, 9
    jbe .digit
    add al, 'A' - 10
    jmp .emit
.digit:
    add al, '0'
.emit:
    out 0xe9, al
    ret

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
    ; Restore the boot metadata after clearing .bss.
    mov al, byte [abs 0x60000]
    mov [rel bios_boot_drive], al
    mov eax, dword [abs 0x60004]
    mov [rel bios_partition_start], eax
    mov eax, dword [abs 0x60008]
    mov [rel bios_partition_size], eax
    mov al, byte [abs 0x6000c]
    mov [rel bios_partition_type], al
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
    dq 0x00009A000000FFFF       ; 0x20: 16-bit code
    dq 0x000092000000FFFF       ; 0x28: 16-bit data
gdt_end:
global gdt_descriptor
gdt_descriptor:
    dw gdt_end - gdt - 1
    dd gdt
