.section .text
.globl _start
_start:
    # 1. Base data pointer x10 = 0x8000 (above TEXT_END)
    lui  x10, 0x8

    # 2. LUI sign-extension: x1 = 0xFFFF_FFFF_8000_0000
    lui  x1, 0x80000

    # 3. 6-bit shifts: x2 = (1 << 33) = 0x2_0000_0000
    addi x2, x0, 1
    slli x2, x2, 33

    # 4. ADDIW wrap + sign-ext: x3 = 0x7FFF_FFFF + 1 -> 0xFFFF_FFFF_8000_0000
    lui   x3, 0x80000
    addi  x3, x3, -1          # 0xFFFF_FFFF_7FFF_FFFF
    addiw x3, x3, 1           # 0xFFFF_FFFF_8000_0000

    # 5. ADDW / SUBW: x4 = addw(x3, 1) = 0xFFFF_FFFF_8000_0001; x5 = subw(0, 1) = -1
    addi x6, x0, 1
    addw x4, x3, x6
    subw x5, x0, x6

    # 6. SD / LD / LWU / LW at 0x8000
    sd   x2, 0(x10)           # store 0x0000_0002_0000_0000
    ld   x7, 0(x10)           # x7 = 0x0000_0002_0000_0000
    sw   x1, 8(x10)           # store 0x8000_0000 at 0x8008
    lwu  x8, 8(x10)           # x8 = 0x0000_0000_8000_0000
    lw   x9, 8(x10)           # x9 = 0xFFFF_FFFF_8000_0000

    # 7. SRLW vs SRAW
    addi  x11, x0, 4
    srlw  x12, x1, x11        # 0x0000_0000_0800_0000
    sraw  x13, x1, x11        # 0xFFFF_FFFF_F800_0000

done:
    jal x0, done
