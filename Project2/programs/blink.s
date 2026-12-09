# programs/blink.s
.text
.globl _start

_start:
    addi x10, x0, 0x80      # brightness (128 / 256)
    addi x11, x0, 300       # delay = 300 ms

loop:
    # Red + LED on
    sb  x10, -2(x0)
    sb  x0,  -3(x0)
    sb  x0,  -4(x0)
    sb  x10, -1(x0)
    jal x1,  delay

    # Yellow + LED off
    sb  x10, -2(x0)
    sb  x10, -3(x0)
    sb  x0,  -4(x0)
    sb  x0,  -1(x0)
    jal x1,  delay

    # Green + LED on
    sb  x0,  -2(x0)
    sb  x10, -3(x0)
    sb  x0,  -4(x0)
    sb  x10, -1(x0)
    jal x1,  delay

    # Cyan + LED off
    sb  x0,  -2(x0)
    sb  x10, -3(x0)
    sb  x10, -4(x0)
    sb  x0,  -1(x0)
    jal x1,  delay

    # Blue + LED on
    sb  x0,  -2(x0)
    sb  x0,  -3(x0)
    sb  x10, -4(x0)
    sb  x10, -1(x0)
    jal x1,  delay

    # Magenta + LED off
    sb  x10, -2(x0)
    sb  x0,  -3(x0)
    sb  x10, -4(x0)
    sb  x0,  -1(x0)
    jal x1,  delay

    jal x0,  loop

delay:
    lw   x3, -8(x0)         # start = millis
wait:
    lw   x4, -8(x0)         # now = millis
    sub  x4, x4, x3
    bltu x4, x11, wait
    jalr x0, x1, 0
