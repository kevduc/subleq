; ============================================================================
; VISUAL FIBONACCI BARS (Computes & Halts Cleanly)
; ============================================================================
; Computes the first 8 Fibonacci numbers (1, 1, 2, 3, 5, 8, 13, 21) in RAM,
; plots horizontal bars on the 32x32 display, then executes a clean HALT (-1).
; Great for single-stepping with the "Step" button!
; ============================================================================

start:
  subleq row_base, row_base
  subleq NEG_START_VRAM, row_base
  subleq steps, steps
  subleq NEG_8, steps

fib_loop:
  ; Draw `a` pixels on current row starting at col 2
  subleq ptr, ptr
  subleq Z, Z
  subleq row_base, Z
  subleq Z, ptr
  subleq NEG_2, ptr

  subleq cnt, cnt
  subleq Z, Z
  subleq a, Z
  subleq Z, cnt

bar_loop:
  subleq w_bar + 1, w_bar + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, w_bar + 1
  subleq T, T
  subleq bar_col, T
w_bar:
  subleq T, 0

  subleq NEG_ONE, ptr
  subleq ONE, cnt, bar_done
  subleq Z, Z, bar_loop

bar_done:
  ; Advance Fibonacci: next = a + b; a = b; b = next
  subleq next_f, next_f
  subleq Z, Z
  subleq a, Z
  subleq Z, next_f
  subleq Z, Z
  subleq b, Z
  subleq Z, next_f

  subleq a, a
  subleq Z, Z
  subleq b, Z
  subleq Z, a

  subleq b, b
  subleq Z, Z
  subleq next_f, Z
  subleq Z, b

  ; Move down 3 rows (+96 words) and advance color
  subleq NEG_96, row_base
  subleq NEG_ONE, bar_col

  subleq ONE, steps, done
  subleq Z, Z, fib_loop

done:
  ; Branch to HALT (-1)
  subleq Z, Z, HALT

Z:              .word 0
T:              .word 0
ONE:            .word 1
NEG_ONE:        .word -1
NEG_2:          .word -2
NEG_8:          .word -8
NEG_96:         .word -96
NEG_START_VRAM: .word -(VRAM + 128)

a:        .word 1
b:        .word 1
next_f:   .word 0
row_base: .word 0
ptr:      .word 0
cnt:      .word 0
steps:    .word 0
bar_col:  .word 8
