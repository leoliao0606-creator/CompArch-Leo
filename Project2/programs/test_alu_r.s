# programs/test_alu_r.s
# Tests: add, sub, sll, slt, sltu, xor, srl, sra, or, and
.text
.globl _start

_start:
    addi x1, x0, 10
    addi x2, x0, 5
    addi x3, x0, -1
    addi x4, x0, 4
    addi x5, x0, 36         # low 5 bits = 4
    lui  x6, 0x80000        # MSB = 1
    addi x7, x0, 0x0f0
    addi x8, x0, 0x055

    add  x10, x1, x2
    sub  x11, x1, x2
    sub  x12, x2, x1
    sll  x13, x2, x5
    slt  x14, x3, x2
    sltu x15, x3, x2
    xor  x16, x7, x8
    srl  x17, x6, x4
    sra  x18, x6, x4
    or   x19, x7, x8
    and  x20, x7, x8

    add  x0, x1, x2         # verify x0 stays 0

end:
    .word 0x00000000
