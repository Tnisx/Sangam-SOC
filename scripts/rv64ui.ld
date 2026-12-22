OUTPUT_ARCH("riscv")
ENTRY(_start)

SECTIONS {
  . = 0x00000000;
  .text.init : { *(.text.init) }
  .text : { *(.text) *(.text.*) }
  . = 0x00008000;
  .tohost : { *(.tohost) }
  . = ALIGN(0x1000);
  .data : { *(.data) *(.data.*) }
  .bss  : { *(.bss) *(.bss.*) }
  _end = .;
}
