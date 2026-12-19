BITS 64
section .text
global bios_edd_transfer
global bios_boot_drive
global bios_partition_start
global bios_partition_size
global bios_partition_type
extern gdt_descriptor

%define RM_SEG    0x6000
%define RM_WRITE_PHYS 0x60020
%define RM_WRITE_OFF  0x0020
%define RM_STATUS 0x60021
%define RM_FLAGS  0x60022
%define RM_AH     0x60023
%define RM_DAP    0x60030

bios_edd_transfer:
    cld
    test esi, esi
    jz bios_bad
    test rdx, rdx
    jz bios_bad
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
    movzx ebx, byte [rel bios_boot_drive]
    mov r15, rdi
    mov r13d, esi
    mov r12, rdx
    mov r14d, ecx

bios_loop:
    test r13d, r13d
    jz bios_ok
    ; Use the reserved conventional-memory window at physical 0x60000.
    ; Stage two validated it against the INT 12h conventional-memory limit.
    mov byte [abs RM_WRITE_PHYS], r14b
    mov byte [abs RM_STATUS], 0
    mov word [abs RM_DAP], 0x0010
    mov word [abs RM_DAP + 2], 1
    mov word [abs RM_DAP + 4], 0
    mov word [abs RM_DAP + 6], 0x6100
    mov [abs RM_DAP + 8], r15
    mov dword [abs RM_DAP + 12], 0
    test r14d, r14d
    jz .do_read
    mov rsi, r12
    mov edi, 0x61000
    mov ecx, 512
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
    mov eax, cr0
    and eax, 0xfffffffe
    mov cr0, eax
    jmp word 0x0000:rm16_entry

BITS 16
rm16_entry:
    mov al, 'R'
    out 0xe9, al
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ax, 0x5000
    mov ss, ax
    mov sp, 0xFFFE
    a32 o32 lidt [real_idtr]
    ; The boot drive is carried in BL across the mode transition.
    mov ax, RM_SEG
    mov ds, ax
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

    ; EDD specifies AH=41h as the capability probe. Require the fixed-disk
    ; packet-access bit before issuing AH=42h/AH=43h.
    mov al, 'V'
    out 0xe9, al
    mov ah, 0x41
    ; Preserve the boot drive before loading the EDD signature into BX.
    ; Keep the returned BX available until its 0xAA55 signature is checked.
    push bx
    mov bx, 0x55aa
    push dx
    sti
    int 0x13
    pop dx
    cli
    jc .edd_cf_set
    mov al, '1'
    out 0xe9, al
    cmp bx, 0xaa55
    jne .edd_sig_bad
    mov al, '2'
    out 0xe9, al
    test cx, 1
    jz .edd_caps_bad
    mov al, '3'
    out 0xe9, al
    pop bx
    mov al, 'v'
    out 0xe9, al

    ; Reload every documented input after the probe; BIOS calls may alter
    ; general registers and segment registers.
    xor ax, ax
    mov ds, ax
    a32 mov dl, [bios_boot_drive]
    mov ax, RM_SEG
    mov ds, ax
    mov dl, bl
    mov si, 0x0030
    mov al, 'P'
    out 0xe9, al
    mov ah, 0x42
    xor al, al
    cmp byte [RM_WRITE_OFF], 0
    je .call_bios
    mov ah, 0x43
    xor al, al
.call_bios:
    sti
    int 0x13
    jmp .capture_result

.edd_cf_set:
    mov al, 'c'
    out 0xe9, al
    jmp .edd_fail_restore_bx
.edd_sig_bad:
    mov al, 'b'
    out 0xe9, al
    jmp .edd_fail_restore_bx
.edd_caps_bad:
    mov al, 'x'
    out 0xe9, al
.edd_fail_restore_bx:
    pop bx
.edd_fail:
    mov ah, 1
    stc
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
    mov esi, 0x61000
    mov rdi, r12
    mov ecx, 512
    rep movsb
bios_advance:
    inc r15
    add r12, 512
    dec r13d
    jmp bios_loop
bios_ok:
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
