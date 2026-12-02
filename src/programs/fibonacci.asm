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
  subleq a, a
  subleq NEG_ONE, a
  subleq b, b
  subleq NEG_ONE, b

  subleq row_base, row_base
  subleq NEG_START_VRAM, row_base
  subleq steps, steps
  subleq NEG_8, steps

  subleq bar_col, bar_col
  subleq Z, Z
  subleq base_hue, Z
  subleq Z, bar_col

fib_loop:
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
  ; Clear cell then write bar_col
  subleq c_bar, c_bar
  subleq c_bar + 1, c_bar + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, c_bar
  subleq Z, c_bar + 1
c_bar:
  subleq 0, 0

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
  ; Advance Fibonacci: next_f = a + b; a = b; b = next_f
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
  subleq T, T
  subleq NEG_16, T
  subleq bar_col, T, wrap_bar_col
  subleq Z, Z, next_bar
wrap_bar_col:
  subleq bar_col, bar_col
  subleq NEG_8, bar_col

next_bar:
  subleq ONE, steps, input_loop
  subleq Z, Z, fib_loop

input_loop:
  ; Space / Up -> Clean HALT (-1)!
  subleq T, T
  subleq NEG_ONE, T
  subleq IN_ACTION, T, HALT

  ; Left -> shift palette -1
  subleq T, T
  subleq NEG_ONE, T
  subleq IN_LEFT, T, hue_prev
  subleq Z, Z, chk_hue_next
hue_prev:
  subleq ONE, base_hue
  subleq T, T
  subleq Z, Z
  subleq base_hue, Z
  subleq Z, T
  subleq SEVEN, T, reset_hue_high
  subleq ONE, SYNC_VBLANK, redraw
reset_hue_high:
  subleq base_hue, base_hue
  subleq NEG_15, base_hue
  subleq ONE, SYNC_VBLANK, redraw

chk_hue_next:
  ; Right -> shift palette +1
  subleq T, T
  subleq NEG_ONE, T
  subleq IN_RIGHT, T, hue_next
  subleq ONE, SYNC_VBLANK, input_loop

hue_next:
  subleq NEG_ONE, base_hue
  subleq T, T
  subleq NEG_16, T
  subleq base_hue, T, reset_hue_low
  subleq ONE, SYNC_VBLANK, redraw
reset_hue_low:
  subleq base_hue, base_hue
  subleq NEG_8, base_hue
  subleq ONE, SYNC_VBLANK, redraw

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
