# programs/test_pipe_step1.s
# Step 1 pipeline smoke test (with 3 NOPs between dependent instructions)
.text
.globl _start

_start:
    addi  x1, x0, 10        # PC=0x1000 -> x1 = 0x0000000A
    addi  x2, x0, 5         # PC=0x1004 -> x2 = 0x00000005
    lui   x3, 0x12345       # PC=0x1008 -> x3 = 0x12345000
    auipc x4, 0x1           # PC=0x100C -> x4 = 0x0000200C
    nop
    nop
    nop
    add   x5, x1, x2        # x5 = 15 (0x0000000F)
    sub   x6, x1, x2        # x6 = 5  (0x00000005)
    nop
    nop
    nop
    sw    x5, 64(x0)        # mem[64] = 0x0000000F
    nop
    nop
    nop
    lw    x7, 64(x0)        # x7 = 0x0000000F
    nop
    nop
    nop

end:
    .word 0x00000000
