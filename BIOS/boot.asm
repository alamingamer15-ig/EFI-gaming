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
    mov [boot_drive], dl

    ; Read the following 64 sectors using ordinary floppy CHS reads.
    ; This works with the 1.44 MiB El Torito floppy-emulation boot image.
    mov word [load_offset], 0x8000
    mov word [load_segment], 0
    mov byte [sector], 2
    mov byte [head], 0
    mov byte [cylinder], 0
    mov word [sectors_left], 64

.read_sector:
    mov ax, [load_segment]
    mov es, ax
    mov bx, [load_offset]
    mov ah, 0x02
    mov al, 1
    mov ch, [cylinder]
    mov cl, [sector]
    mov dh, [head]
    mov dl, [boot_drive]
    int 0x13
    jc disk_error

    add word [load_offset], 512
    jnc .no_segment_carry
    add word [load_segment], 0x1000
.no_segment_carry:

    inc byte [sector]
    cmp byte [sector], 19
    jb .same_track
    mov byte [sector], 1
    xor byte [head], 1
    cmp byte [head], 0
    jne .same_track
    inc byte [cylinder]
.same_track:

    dec word [sectors_left]
    jnz .read_sector

    mov dl, [boot_drive]
    jmp 0x0000:0x8000

disk_error:
    xor ax, ax
    mov ds, ax
    mov si, error_message
.print:
    lodsb
    test al, al
    jz .halt
    mov ah, 0x0E
    int 0x10
    jmp .print
.halt:
    cli
    hlt
    jmp .halt

boot_drive db 0
load_offset dw 0
load_segment dw 0
sector db 0
head db 0
cylinder db 0
sectors_left dw 0
error_message db 'BIOS boot image read failed', 0

times 510-($-$$) db 0
dw 0xAA55
