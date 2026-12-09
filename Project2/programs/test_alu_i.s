# programs/test_alu_i.s
# Tests: addi, slti, sltiu, xori, ori, andi, slli, srli, srai
.text
.globl _start

_start:
    addi  x1, x0, 10
    addi  x2, x0, -5
    lui   x3, 0x80000       # MSB = 1
    addi  x4, x0, 0x0f0

    addi  x10, x1, -3
    slti  x11, x2, 1
    slti  x12, x1, 5
    sltiu x13, x2, 1
    sltiu x14, x2, -1       # -1 sign-extends to 0xffffffff
    xori  x15, x4, -1
    ori   x16, x4, 0x055
    andi  x17, x4, 0x055
    slli  x18, x1, 4
    srli  x19, x3, 4
    srai  x20, x3, 4

end:
    .word 0x00000000
