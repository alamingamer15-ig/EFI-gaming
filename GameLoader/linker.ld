OUTPUT_FORMAT(elf64-x86-64)
ENTRY(stage2_start)
SECTIONS
{
    . = 0x8000;
    .text : { *(.text*) }
    .rodata : { *(.rodata*) }
    .data : { *(.data*) }
    __bss_start = .;
    .bss : { *(COMMON) *(.bss*) }
    __bss_end = .;
    /DISCARD/ : { *(.comment*) *(.note*) *(.eh_frame*) }
}
