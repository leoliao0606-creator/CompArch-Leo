# programs/test_cpp_bench.s
# Compiled from C++ (Bubble Sort of 10 ints + Binary Search for 42 -> returns 6 in a0/x10)
# Bare-metal startup sets sp = 0x1000 (top of 4kB data RAM), calls _Z4testv, then halts.
.text
.globl _start

_start:
    li   sp, 0x1000
    jal  ra, _Z4testv
end:
    .word 0x00000000

_Z4testv:
    addi sp, sp, -48
    li   a0, 0
    li   a1, 64
    sw   a1, 8(sp)
    addi a1, sp, 12
    li   a2, 25
    sw   a2, 12(sp)
    li   a2, 12
    sw   a2, 16(sp)
    li   a2, 22
    sw   a2, 20(sp)
    li   a2, 11
    sw   a2, 24(sp)
    li   a2, 90
    sw   a2, 28(sp)
    li   a2, 34
    sw   a2, 32(sp)
    li   a2, 7
    sw   a2, 36(sp)
    li   a2, 56
    sw   a2, 40(sp)
    li   a2, 42
    sw   a2, 44(sp)
    addi a2, sp, 8
    li   a3, 9
    j    .LBB0_2
.LBB0_1:
    addi a0, a0, 1
    beq  a0, a3, .LBB0_6
.LBB0_2:
    slli a4, a0, 2
    sub  a4, a2, a4
    addi a4, a4, 40
    mv   a5, a1
    j    .LBB0_4
.LBB0_3:
    addi a5, a5, 4
    beq  a5, a4, .LBB0_1
.LBB0_4:
    lw   a6, -4(a5)
    lw   a7, 0(a5)
    bge  a7, a6, .LBB0_3
    sw   a7, -4(a5)
    sw   a6, 0(a5)
    j    .LBB0_3
.LBB0_6:
    li   a1, 0
    li   a3, 9
    addi a2, sp, 8
    li   a4, 42
    j    .LBB0_9
.LBB0_7:
    mv   a0, a6
.LBB0_8:
    beq  a5, a4, .LBB0_15
.LBB0_9:
    blt  a3, a1, .LBB0_14
    sub  a5, a3, a1
    srai a5, a5, 1
    add  a6, a5, a1
    slli a5, a6, 2
    add  a5, a2, a5
    lw   a5, 0(a5)
    beq  a5, a4, .LBB0_7
    blt  a5, a4, .LBB0_13
    addi a3, a6, -1
    j    .LBB0_8
.LBB0_13:
    addi a1, a6, 1
    j    .LBB0_8
.LBB0_14:
    li   a0, -1
.LBB0_15:
    addi sp, sp, 48
    ret
