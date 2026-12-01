; ============================================================================
; RETRO 16-COLOR RASTER BARS
; ============================================================================
; Streams animated diagonal color bars across all 1,024 cells of VRAM,
; showcasing the 16-color palette and 60Hz VBlank synchronization.
; ============================================================================

frame:
  subleq ptr, ptr
  subleq NEG_VRAM, ptr
  subleq row, row

row_loop:
  subleq col, col

col_loop:
  ; shade = row + col + phase (low 4 bits masked automatically by VRAM hardware)
  subleq shade, shade
  subleq Z, Z
  subleq row, Z
  subleq Z, shade
  subleq Z, Z
  subleq col, Z
  subleq Z, shade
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
  subleq NEG_ONE, phase
  subleq ONE, SYNC_VBLANK, frame

Z:        .word 0
T:        .word 0
ONE:      .word 1
NEG_ONE:  .word -1
NEG_32:   .word -32
NEG_VRAM: .word -VRAM

ptr:      .word 0
row:      .word 0
col:      .word 0
shade:    .word 0
phase:    .word 0
