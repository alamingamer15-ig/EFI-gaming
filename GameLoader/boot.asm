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
    mov [0x0500], dl             ; Preserve BIOS boot drive for the EDD thunk.
    ; Cache the first MBR partition's start and length for runtime bounds.
    mov eax, [0x7c00 + 446 + 8]
    mov [0x0504], eax
    mov eax, [0x7c00 + 446 + 12]
    mov [0x0508], eax
    mov al, [0x7c00 + 446 + 4]
    mov [0x050c], al
    ; Load 128 sectors total in two BIOS-safe 64-sector chunks. The second
    ; destination starts at physical 0x10000 to avoid a 64 KiB boundary crossing.
    mov si, dap
    mov dl, [drive]
    mov ah, 0x42
    int 0x13
    jc error
    mov word [dap + 4], 0
    mov word [dap + 6], 0x1000
    mov dword [dap + 8], 65
    mov dword [dap + 12], 0
    mov si, dap
    mov dl, [drive]
    mov ah, 0x42
    int 0x13
    jc error
    mov dl, [drive]
    jmp 0:0x8000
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
