; @icon: 89A-9AB-ABC
; @desc: Animated 16-color raster waves. Left/Right change scroll; hold Space to flip the angle.
; ============================================================================
; INTERACTIVE 16-COLOR RASTER PLASMA
; ============================================================================
; Streams animated 16-color raster bars across all 1,024 cells of VRAM.
;
; Interactive Controls:
;   Left  (A / Left)    -> Scroll waves left / reverse
;   Right (D / Right)   -> Scroll waves right / turbo
;   Action (Space)      -> Hold to flip diagonal wave angle!
; ============================================================================

frame:
  ; Default drift +1, overridden by Left (-2) or Right (+3)
  step_dir, step_dir
  NEG_ONE, step_dir

  T, T
  NEG_ONE, T
  IN_LEFT, T, go_rev
  Z, Z, chk_fast
go_rev:
  step_dir, step_dir
  TWO, step_dir              ; step_dir = -2
  Z, Z, start_draw

chk_fast:
  T, T
  NEG_ONE, T
  IN_RIGHT, T, go_fast
  Z, Z, start_draw
go_fast:
  step_dir, step_dir
  NEG_3, step_dir            ; step_dir = +3

start_draw:
  ptr, ptr
  NEG_VRAM, ptr
  row, row

row_loop:
  col, col

col_loop:
  ; shade = row (+/- col depending on Space) + phase
  shade, shade
  Z, Z
  row, Z
  Z, shade

  ; If Space held, subtract col instead of adding col (flips diagonal!)
  T, T
  NEG_ONE, T
  IN_ACTION, T, flip_diag
  Z, Z
  col, Z
  Z, shade
  Z, Z, add_phase
flip_diag:
  col, shade

add_phase:
  Z, Z
  phase, Z
  Z, shade

  ; Clear & write mem[ptr] = shade
  c_op, c_op
  c_op + 1, c_op + 1
  Z, Z
  ptr, Z
  Z, c_op
  Z, c_op + 1
c_op:
  0, 0

  w_op + 1, w_op + 1
  Z, Z
  ptr, Z
  Z, w_op + 1
  T, T
  shade, T
w_op:
  T, 0

  NEG_ONE, ptr
  NEG_ONE, col
  T, T
  NEG_32, T
  col, T, next_row
  Z, Z, col_loop

next_row:
  NEG_ONE, row
  T, T
  NEG_32, T
  row, T, end_frame
  Z, Z, row_loop

end_frame:
  Z, Z
  step_dir, Z
  Z, phase
  ONE, SYNC_VBLANK, frame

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
