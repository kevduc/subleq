; @icon: 28E-8E9-E9A
; ============================================================================
; INTERACTIVE 16-COLOR RASTER PLASMA
; ============================================================================
; Streams animated 16-color raster bars across all 1,024 cells of VRAM.
;
; Interactive Controls:
;   Left  (A / Left)    -> Scroll waves left / reverse
;   Right (D / Right)   -> Scroll waves right / turbo
;   Action (Space / Up) -> Hold to flip diagonal wave angle!
; ============================================================================

frame:
  ; Default drift +1, overridden by Left (-2) or Right (+3)
  subleq step_dir, step_dir
  subleq NEG_ONE, step_dir

  subleq T, T
  subleq NEG_ONE, T
  subleq IN_LEFT, T, go_rev
  subleq Z, Z, chk_fast
go_rev:
  subleq step_dir, step_dir
  subleq TWO, step_dir              ; step_dir = -2
  subleq Z, Z, start_draw

chk_fast:
  subleq T, T
  subleq NEG_ONE, T
  subleq IN_RIGHT, T, go_fast
  subleq Z, Z, start_draw
go_fast:
  subleq step_dir, step_dir
  subleq NEG_3, step_dir            ; step_dir = +3

start_draw:
  subleq ptr, ptr
  subleq NEG_VRAM, ptr
  subleq row, row

row_loop:
  subleq col, col

col_loop:
  ; shade = row (+/- col depending on Space/Up) + phase
  subleq shade, shade
  subleq Z, Z
  subleq row, Z
  subleq Z, shade

  ; If Space / Up held, subtract col instead of adding col (flips diagonal!)
  subleq T, T
  subleq NEG_ONE, T
  subleq IN_ACTION, T, flip_diag
  subleq Z, Z
  subleq col, Z
  subleq Z, shade
  subleq Z, Z, add_phase
flip_diag:
  subleq col, shade

add_phase:
  subleq Z, Z
  subleq phase, Z
  subleq Z, shade

  ; Clear & write mem[ptr] = shade
  subleq c_op, c_op
  subleq c_op + 1, c_op + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, c_op
  subleq Z, c_op + 1
c_op:
  subleq 0, 0

  subleq w_op + 1, w_op + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, w_op + 1
  subleq T, T
  subleq shade, T
w_op:
  subleq T, 0

  subleq NEG_ONE, ptr
  subleq NEG_ONE, col
  subleq T, T
  subleq NEG_32, T
  subleq col, T, next_row
  subleq Z, Z, col_loop

next_row:
  subleq NEG_ONE, row
  subleq T, T
  subleq NEG_32, T
  subleq row, T, end_frame
  subleq Z, Z, row_loop

end_frame:
  subleq Z, Z
  subleq step_dir, Z
  subleq Z, phase
  subleq ONE, SYNC_VBLANK, frame

Z:        .word 0
T:        .word 0
ONE:      .word 1
TWO:      .word 2
NEG_ONE:  .word -1
NEG_3:    .word -3
NEG_32:   .word -32
NEG_VRAM: .word -VRAM

ptr:      .word 0
row:      .word 0
col:      .word 0
shade:    .word 0
phase:    .word 0
step_dir: .word 1
