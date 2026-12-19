BITS 64
section .text
global bios_edd_transfer
global bios_boot_drive
global bios_partition_start
global bios_partition_size
global bios_partition_type
extern gdt_descriptor

%define RM_SEG    0x5800
%define RM_HANDOFF_PHYS 0x58000
%define RM_WRITE_PHYS 0x58020
%define RM_WRITE_OFF  0x0020
%define RM_STATUS 0x58021
%define RM_FLAGS  0x58022
%define RM_AH     0x58023
%define RM_DAP    0x7e00

bios_edd_transfer:
    cld
    test esi, esi
    jz bios_bad
    test rdx, rdx
    jz bios_bad
    cmp esi, 127
    ja bios_bad
    push rbx
    push rbp
    push r12
    push r13
    push r14
    push r15
    mov al, 'I'
    out 0xe9, al
    mov al, [rel bios_boot_drive]
    call bios_debug_hex8
    mov al, 'V'
    out 0xe9, al
    mov al, [abs 0x4c]
    call bios_debug_hex8
    mov al, [abs 0x4d]
    call bios_debug_hex8
    mov al, [abs 0x4e]
    call bios_debug_hex8
    mov al, [abs 0x4f]
    call bios_debug_hex8
    movzx ebx, byte [rel bios_boot_drive]
    movzx eax, cl
    shl eax, 8
    or ebx, eax
    mov r15, rdi
    ; Emit the actual physical LBA and sector count passed by lwext4.
    mov al, 'L'
    out 0xe9, al
    mov rax, r15
    mov r10d, 8
.lba_hex:
    call bios_debug_hex8
    shr rax, 8
    dec r10d
    jnz .lba_hex
    mov al, 'N'
    out 0xe9, al
    mov eax, esi
    mov r10d, 4
.count_hex:
    call bios_debug_hex8
    shr eax, 8
    dec r10d
    jnz .count_hex
    mov r13d, esi
    mov r12, rdx
    mov r14d, ecx

bios_once:
    ; Use the low conventional-memory BIOS bounce buffer.
    mov byte [abs RM_STATUS], 0
    mov word [abs RM_DAP], 0x0010
    mov word [abs RM_DAP + 2], r13w
    mov word [abs RM_DAP + 4], 0
    mov word [abs RM_DAP + 6], 0x4000
    mov [abs RM_DAP + 8], r15
    mov dword [abs RM_DAP + 12], 0
    ; Dump the exact 16-byte DAP as constructed before entering firmware.
    mov al, 'D'
    out 0xe9, al
    mov rsi, RM_DAP
    mov ecx, 16
.dap_hex:
    mov al, [rsi]
    call bios_debug_hex8
    inc rsi
    dec ecx
    jnz .dap_hex
    test r14d, r14d
    jz .do_read
    mov rsi, r12
    mov edi, 0x40000
    mov ecx, r13d
    shl ecx, 9
    rep movsb
.do_read:
    mov al, 'A'
    out 0xe9, al
    mov [rel saved_rsp], rsp
    cli
    jmp far [rel pm32_pointer]

BITS 32
pm32_entry:
    mov al, 'B'
    out 0xe9, al
    mov ax, 0x10
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov eax, cr0
    and eax, 0x7fffffff
    mov cr0, eax
    mov ecx, 0xC0000080
    rdmsr
    and eax, 0xfffffeff
    wrmsr
    mov eax, cr4
    and eax, 0xffffffdf
    mov cr4, eax

    ; Enter a 16-bit protected-mode code/data pair before clearing PE.
    ; This gives the subsequent real-mode far jump a true 16-bit CS cache.
    mov ax, 0x28
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    mov ss, ax
    mov esp, 0x7C00
    jmp word 0x20:pm16_entry

BITS 16
pm16_entry:
    mov eax, cr0
    and eax, 0xfffffffe
    mov cr0, eax
    jmp word 0x0000:rm16_entry

rm16_entry:
    mov al, 'R'
    out 0xe9, al
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov fs, ax
    mov gs, ax
    ; Match the known-working MBR BIOS stack convention.
    xor ax, ax
    mov ss, ax
    mov sp, 0x7C00
    a32 o32 lidt [real_idtr]
    ; Carry the BIOS boot drive in BL across the mode transition.
    xor dx, dx
    mov dl, bl
    mov al, 'T'
    out 0xe9, al

    ; Print the actual scratch drive byte without calling a helper. This
    ; distinguishes a bad handoff from an EDD/firmware failure.
    mov al, dl
    mov ah, al
    shr al, 4
    cmp al, 9
    jbe .drive_hi_digit
    add al, 'A' - 10
    jmp .drive_hi_emit
.drive_hi_digit:
    add al, '0'
.drive_hi_emit:
    out 0xe9, al
    mov al, ah
    and al, 0x0f
    cmp al, 9
    jbe .drive_lo_digit
    add al, 'A' - 10
    jmp .drive_lo_emit
.drive_lo_digit:
    add al, '0'
.drive_lo_emit:
    out 0xe9, al

    ; The MBR already used AH=42h successfully to load stage two.
    ; Trace each setup instruction before issuing the packet read.
    mov al, '1'
    out 0xe9, al
    mov al, '2'
    out 0xe9, al
    mov dl, bl
    mov al, '3'
    out 0xe9, al
    mov si, 0x7e00
    mov al, '4'
    out 0xe9, al
    mov al, '5'
    out 0xe9, al
    ; Select AH=42 read or AH=43 write from the carried flag in BH.
    test bh, bh
    jnz .do_write
    mov al, 'R'
    out 0xe9, al
    mov ah, 0x42
    jmp .issue_edd
.do_write:
    mov al, 'W'
    out 0xe9, al
    mov ah, 0x43
.issue_edd:
    mov si, 0x7e00
    xor dx, dx
    mov dl, bl
    xor al, al
    xor al, al
.call_bios:
    sti
    int 0x13
    jmp .capture_result

.capture_result:
    pushf
    push ax
    cli
    mov ax, RM_SEG
    mov ds, ax
    pop dx
    pop bx
    mov [0x0022], bl
    mov [0x0023], dh
    and bl, 1
    mov [0x0021], bl
    xor ax, ax
    mov ds, ax
    mov al, 'D'
    out 0xe9, al
    mov al, 'F'
    out 0xe9, al
    mov al, 'h'
    out 0xe9, al
    a32 o32 lgdt [gdt_descriptor]
    mov eax, cr0
    or eax, 1
    mov cr0, eax
    jmp dword 0x18:pm32_return

BITS 32
pm32_return:
    mov al, 'E'
    out 0xe9, al
    mov ax, 0x10
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov eax, cr4
    or eax, 1 << 5
    mov cr4, eax
    mov ecx, 0xC0000080
    rdmsr
    or eax, 1 << 8
    wrmsr
    mov eax, 0x1000
    mov cr3, eax
    mov eax, cr0
    or eax, 0x80000001
    mov cr0, eax
    jmp far [lm64_pointer]

BITS 64
lm64_return:
    mov al, 'F'
    out 0xe9, al
    mov rsp, [rel saved_rsp]
    cld
    cmp byte [abs RM_STATUS], 0
    jne bios_bad_after
    test r14d, r14d
    jnz bios_advance
    mov esi, 0x40000
    mov rdi, r12
    mov ecx, r13d
    shl ecx, 9
    rep movsb
bios_advance:
    xor eax, eax
    jmp bios_out
bios_bad_after:
    mov eax, -1
bios_out:
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
bios_bad:
    mov eax, -1
    ret

bios_debug_hex8:
    push ax
    push bx
    mov bl, al
    shr al, 4
    call bios_debug_nibble
    mov al, bl
    and al, 0x0f
    call bios_debug_nibble
    pop bx
    pop ax
    ret
bios_debug_nibble:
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

align 8
pm32_pointer:
    dq pm32_entry
    dw 0x18
lm64_pointer:
    dd lm64_return
    dw 0x08
align 4
real_idtr:
    dw 0x03ff
    dd 0
saved_rsp: dq 0
bios_boot_drive: db 0
bios_partition_start: dd 0
bios_partition_size: dd 0
bios_partition_type: db 0
