BITS 16
ORG 0x7C00
start:
    cli
    xor ax, ax
    mov ds, ax
    mov es, ax
    mov ss, ax
    mov sp, 0x7C00
    sti
    mov [drive], dl
    ; Load up to 191 sectors total in BIOS-safe chunks. Keep each transfer
    ; below the common 127-sector EDD limit and avoid 64 KiB boundary crossings.
    mov si, dap
    mov dl, [drive]
    mov ah, 0x42
    int 0x13
    pushf
    xor ax, ax
    mov ds, ax
    mov es, ax
    pop ax
    test al, 1
    jnz error
    mov word [dap + 2], 127
    mov word [dap + 4], 0
    mov word [dap + 6], 0x1000
    mov dword [dap + 8], 65
    mov dword [dap + 12], 0
    mov si, dap
    mov dl, [drive]
    mov ah, 0x42
    int 0x13
    pushf
    xor ax, ax
    mov ds, ax
    mov es, ax
    pop ax
    test al, 1
    jnz error
    mov dl, [drive]
    mov al, 'M'
    out 0xe9, al
    mov al, dl
    call debug_hex8
    jmp 0:0x8000
debug_hex8:
    push ax
    push bx
    mov bl, al
    shr al, 4
    call debug_nibble
    mov al, bl
    and al, 0x0f
    call debug_nibble
    pop bx
    pop ax
    ret
debug_nibble:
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
error:
    mov si, msg
.loop:
    lodsb
    test al, al
    jz .halt
    mov ah, 0x0e
    int 0x10
    jmp .loop
.halt:
    cli
    hlt
    jmp .halt
drive db 0
align 4
dap:
    db 0x10, 0
    dw 64
    dw 0x8000, 0
    dq 1
msg db 'BIOS EDD read failed', 0
times 446-($-$$) db 0
times 64 db 0
dw 0xaa55
