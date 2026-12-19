BITS 64
section .text
global bios_edd_transfer
global bios_boot_drive
global bios_partition_start
global bios_partition_size
global bios_partition_type
global bios_saved_gdtr
extern gdt_descriptor

; int bios_edd_transfer(uint64_t lba, uint32_t count, void *buffer, int write)
; One-sector EDD requests use a low-memory bounce buffer for BIOS compatibility.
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
    ; Emit the saved firmware drive as two ASCII hex digits.
    call bios_debug_hex8
    mov r15, rdi
    mov r13d, esi
    mov r12, rdx
    mov r14d, ecx

bios_loop:
    test r13d, r13d
    jz bios_ok
    test r14d, r14d
    jz bios_read_call
    cld
    mov rsi, r12
    mov edi, 0x61000
    mov ecx, 512
    rep movsb

bios_read_call:
    mov al, 'A'
    out 0xe9, al
    mov [rel request_lba], r15
    mov [rel saved_rsp], rsp
    mov byte [rel request_status], 0
    mov byte [rel request_write], r14b
    cli
    ; First leave 64-bit submode while IA-32e paging is still active.
    jmp far [rel pm32_pointer]

BITS 32
pm32_entry:
    mov al, 'B'
    out 0xe9, al
    mov ax, 0x10
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov al, '1'
    out 0xe9, al
    ; Compatibility mode is now active, so it is safe to leave IA-32e.
    mov eax, cr0
    and eax, 0x7fffffff
    mov cr0, eax
    mov al, '2'
    out 0xe9, al
    mov ecx, 0xC0000080
    rdmsr
    and eax, 0xfffffeff
    wrmsr
    mov al, '3'
    out 0xe9, al
    mov eax, cr4
    and eax, 0xffffffdf
    mov cr4, eax
    mov al, '4'
    out 0xe9, al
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
    mov al, 'S'
    out 0xe9, al
    lidt [real_idtr]
    o32 lgdt [bios_saved_gdtr]
    ; Stage two is loaded at physical 0x8000. These offsets are relative
    ; to that base, so use segment 0x0800 (not segment zero).
    mov ax, 0x0800
    mov ds, ax
    mov es, ax
    mov al, 'T'
    out 0xe9, al
    mov si, dap - 0x8000
    mov eax, [request_lba - 0x8000]
    mov [dap - 0x8000 + 8], eax
    mov eax, [request_lba - 0x8000 + 4]
    mov [dap - 0x8000 + 12], eax
    mov dl, [bios_boot_drive - 0x8000]
    mov al, 'U'
    out 0xe9, al
    xor ax, ax
    mov ah, 0x42
    cmp byte [request_write - 0x8000], 0
    je bios_invoke
    mov ah, 0x43
    mov al, 0
bios_invoke:
    push ax
    mov al, 'C'
    out 0xe9, al
    cmp dl, 0x80
    jne bios_drive_other
    mov al, 'H'
    jmp bios_drive_mark
bios_drive_other:
    mov al, 'X'
bios_drive_mark:
    out 0xe9, al
    mov al, dl
    out 0xe9, al
    cmp byte [dap], 0x10
    jne bios_dap_bad
    mov al, 'S'
    jmp bios_dap_mark
bios_dap_bad:
    mov al, '!'
bios_dap_mark:
    out 0xe9, al
    mov al, [dap]
    out 0xe9, al
    cmp word [dap + 2], 1
    jne bios_count_bad
    mov al, '1'
    jmp bios_count_mark
bios_count_bad:
    mov al, '!'
bios_count_mark:
    out 0xe9, al
    mov al, [dap + 2]
    out 0xe9, al
    pop ax
    mov al, 'P'
    out 0xe9, al
    sti
    int 0x13
    mov al, 'D'
    out 0xe9, al
    pushf
    cli
    pop bx
    xor dx, dx
    mov ds, dx
    mov [bios_return_ah - 0x8000], ah
    mov [bios_return_flags - 0x8000], bl
    mov al, 'F'
    out 0xe9, al
    mov al, bl
    call bios_debug_hex8
    mov al, 'h'
    out 0xe9, al
    mov al, [bios_return_ah - 0x8000]
    call bios_debug_hex8
    test bl, 1
    mov ax, 0x0800
    mov ds, ax
    setnz byte [request_status - 0x8000]
    xor ax, ax
    mov ds, ax
    o32 lgdt [gdt_descriptor]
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
    cmp byte [rel request_status], 0
    jne bios_bad_after
    cmp r14d, 0
    jne bios_advance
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
align 16
dap:
    db 0x10, 0
    dw 1
    dw 0, 0x6100
    dq 0
request_lba: dq 0
saved_rsp: dq 0
request_status: db 0
request_write: db 0
bios_return_ah: db 0
bios_return_flags: db 0
bios_boot_drive: db 0
bios_partition_start: dd 0
bios_partition_size: dd 0
bios_partition_type: db 0
align 8
bios_saved_gdtr: times 6 db 0
