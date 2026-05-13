/* Linker script for the MCS51 BSP skeleton */
/* idata window: 0x00-0x7F, with 0x00-0x2F reserved for register banks/bit RAM */
/* xdata: 4KB at 0x0000-0x0FFF (prototype assumption from the target notes) */
/* code: flash starting at 0x0000, up to 32KB */

MEMORY {
    FLASH  (rx) : ORIGIN = 0x0000, LENGTH = 32K
    IDATA  (rw) : ORIGIN = 0x0030, LENGTH = 80
    XDATA  (rw) : ORIGIN = 0x0000, LENGTH = 4K
}

SECTIONS {
    .reset 0x0000 : {
        KEEP(*(.reset))
        KEEP(*(.reset.*))
    } > FLASH

    .vector_int0 0x0003 : { KEEP(*(.vectors.0003_int0)) } > FLASH
    .vector_timer0 0x000B : { KEEP(*(.vectors.000B_timer0)) } > FLASH
    .vector_int1 0x0013 : { KEEP(*(.vectors.0013_int1)) } > FLASH
    .vector_timer1 0x001B : { KEEP(*(.vectors.001B_timer1)) } > FLASH
    .vector_uart0 0x0023 : { KEEP(*(.vectors.0023_uart0)) } > FLASH
    .vector_timer2 0x002B : { KEEP(*(.vectors.002B_timer2)) } > FLASH

    .text 0x0033 : {
        *(.text.start)
        *(.text .text.*)
    } > FLASH

    .rodata : {
        *(.rodata .rodata.*)
    } > FLASH

    .data : {
        _data_start = .;
        *(.data .data.*)
        _data_end = .;
    } > IDATA AT > FLASH
    _data_load_start = LOADADDR(.data);

    .bss : {
        _bss_start = .;
        *(.bss .bss.*)
        *(COMMON)
        _bss_end = .;
    } > IDATA

    _stack_top = ORIGIN(IDATA) + LENGTH(IDATA) - 1;

    ASSERT(SIZEOF(.reset) <= 3, "reset vector must stay within the 3-byte reset slot");
    ASSERT(SIZEOF(.vector_int0) <= 8, "INT0 stub must stay within its 8-byte vector slot");
    ASSERT(SIZEOF(.vector_timer0) <= 8, "Timer0 stub must stay within its 8-byte vector slot");
    ASSERT(SIZEOF(.vector_int1) <= 8, "INT1 stub must stay within its 8-byte vector slot");
    ASSERT(SIZEOF(.vector_timer1) <= 8, "Timer1 stub must stay within its 8-byte vector slot");
    ASSERT(SIZEOF(.vector_uart0) <= 8, "UART0 stub must stay within its 8-byte vector slot");
    ASSERT(SIZEOF(.vector_timer2) <= 8, "Timer2 stub must stay within its 8-byte vector slot");

    /DISCARD/ : {
        *(.eh_frame)
        *(.ARM.exidx*)
    }
}
