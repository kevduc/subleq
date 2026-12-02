; @icon: 00A-0BA-CBA
; ============================================================================
; INTERACTIVE FIBONACCI BARS
; ============================================================================
; Computes the first 8 Fibonacci numbers (1, 1, 2, 3, 5, 8, 13, 21) in RAM
; and plots proportional color bars on the 32x32 display.
;
; Interactive Controls:
;   Left / Right (A / D) -> Shift color palette across the Fibonacci bars
;   Action (Space / Up)  -> Execute clean CPU HALT (PC = -1)
; ============================================================================

redraw:
  a, a
  NEG_ONE, a
  b, b
  NEG_ONE, b

  row_base, row_base
  NEG_START_VRAM, row_base
  steps, steps
  NEG_8, steps

  bar_col, bar_col
  Z, Z
  base_hue, Z
  Z, bar_col

fib_loop:
  ptr, ptr
  Z, Z
  row_base, Z
  Z, ptr
  NEG_2, ptr

  cnt, cnt
  Z, Z
  a, Z
  Z, cnt

bar_loop:
  ; Clear cell then write bar_col
  c_bar, c_bar
  c_bar + 1, c_bar + 1
  Z, Z
  ptr, Z
  Z, c_bar
  Z, c_bar + 1
c_bar:
  0, 0

  w_bar + 1, w_bar + 1
  Z, Z
  ptr, Z
  Z, w_bar + 1
  T, T
  bar_col, T
w_bar:
  T, 0

  NEG_ONE, ptr
  ONE, cnt, bar_done
  Z, Z, bar_loop

bar_done:
  ; Advance Fibonacci: next_f = a + b; a = b; b = next_f
  next_f, next_f
  Z, Z
  a, Z
  Z, next_f
  Z, Z
  b, Z
  Z, next_f

  a, a
  Z, Z
  b, Z
  Z, a

  b, b
  Z, Z
  next_f, Z
  Z, b

  ; Move down 3 rows (+96 words) and advance color
  NEG_96, row_base
  NEG_ONE, bar_col
  T, T
  NEG_16, T
  bar_col, T, wrap_bar_col
  Z, Z, next_bar
wrap_bar_col:
  bar_col, bar_col
  NEG_8, bar_col

next_bar:
  ONE, steps, input_loop
  Z, Z, fib_loop

input_loop:
  ; Space / Up -> Clean HALT (-1)!
  T, T
  NEG_ONE, T
  IN_ACTION, T, HALT

  ; Left -> shift palette -1
  T, T
  NEG_ONE, T
  IN_LEFT, T, hue_prev
  Z, Z, chk_hue_next
hue_prev:
  ONE, base_hue
  T, T
  Z, Z
  base_hue, Z
  Z, T
  SEVEN, T, reset_hue_high
  ONE, SYNC_VBLANK, redraw
reset_hue_high:
  base_hue, base_hue
  NEG_15, base_hue
  ONE, SYNC_VBLANK, redraw

chk_hue_next:
  ; Right -> shift palette +1
  T, T
  NEG_ONE, T
  IN_RIGHT, T, hue_next
  ONE, SYNC_VBLANK, input_loop

hue_next:
  NEG_ONE, base_hue
  T, T
  NEG_16, T
  base_hue, T, reset_hue_low
  ONE, SYNC_VBLANK, redraw
reset_hue_low:
  base_hue, base_hue
  NEG_8, base_hue
  ONE, SYNC_VBLANK, redraw

Z:              .word 0
T:              .word 0
ONE:            .word 1
SEVEN:          .word 7
NEG_ONE:        .word -1
NEG_2:          .word -2
NEG_8:          .word -8
NEG_15:         .word -15
NEG_16:         .word -16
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
base_hue: .word 8
