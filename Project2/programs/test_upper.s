# programs/test_upper.s
# Tests: lui, auipc
.text
.globl _start

_start:
    lui   x1, 0x12345       # PC = 0x1000
    addi  x2, x1, 0x678     # PC = 0x1004
    lui   x3, 0xfffff       # PC = 0x1008
    auipc x4, 0x00000       # PC = 0x100c
    auipc x5, 0x10000       # PC = 0x1010

end:
    .word 0x00000000
