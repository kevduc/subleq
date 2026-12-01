; ============================================================================
; BOUNCING PRISM TRAIL (Readable Starter SUBLEQ Program)
; ============================================================================
; Moves a glowing cursor diagonally across the 32x32 screen, bouncing off
; walls and cycling through palette colors 8..15.
; Hold SPACE / UP / W (IN_ACTION) to invert direction!
; ============================================================================

loop:
  ; Compute VRAM address = VRAM + y * 32 + x
  subleq addr, addr
  subleq Z, Z
  subleq y, Z
  subleq Z, addr
  ; Multiply y by 32 via 5 doublings
  subleq Z, Z
  subleq addr, Z
  subleq Z, addr
  subleq Z, Z
  subleq addr, Z
  subleq Z, addr
  subleq Z, Z
  subleq addr, Z
  subleq Z, addr
  subleq Z, Z
  subleq addr, Z
  subleq Z, addr
  subleq Z, Z
  subleq addr, Z
  subleq Z, addr

  subleq Z, Z
  subleq x, Z
  subleq Z, addr
  subleq NEG_VRAM, addr

  ; Self-modify target address and write color into VRAM
  subleq clr_op, clr_op
  subleq clr_op + 1, clr_op + 1
  subleq Z, Z
  subleq addr, Z
  subleq Z, clr_op
  subleq Z, clr_op + 1
clr_op:
  subleq 0, 0

  subleq write_op + 1, write_op + 1
  subleq Z, Z
  subleq addr, Z
  subleq Z, write_op + 1
  subleq T, T
  subleq color, T
write_op:
  subleq T, 0

  ; Cycle color (1..15)
  subleq NEG_ONE, color
  subleq T, T
  subleq NEG_16, T
  subleq color, T, wrap_color
  subleq Z, Z, move_x
wrap_color:
  subleq color, color
  subleq NEG_8, color

move_x:
  subleq Z, Z
  subleq dx, Z
  subleq Z, x

  ; Bounce left (x <= 0) or right (x >= 31)
  subleq T, T
  subleq Z, Z
  subleq x, Z
  subleq Z, T, flip_dx
  subleq T, T
  subleq NEG_31, T
  subleq x, T, flip_dx
  subleq Z, Z, move_y

flip_dx:
  subleq T, T
  subleq dx, T
  subleq dx, dx
  subleq Z, Z
  subleq T, Z
  subleq Z, dx

move_y:
  subleq Z, Z
  subleq dy, Z
  subleq Z, y

  ; Bounce top (y <= 0) or bottom (y >= 31)
  subleq T, T
  subleq Z, Z
  subleq y, Z
  subleq Z, T, flip_dy
  subleq T, T
  subleq NEG_31, T
  subleq y, T, flip_dy
  subleq Z, Z, sync

flip_dy:
  subleq T, T
  subleq dy, T
  subleq dy, dy
  subleq Z, Z
  subleq T, Z
  subleq Z, dy

sync:
  subleq ONE, SYNC_VBLANK, loop

Z:       .word 0
T:       .word 0
ONE:     .word 1
NEG_ONE: .word -1
NEG_8:   .word -8
NEG_16:  .word -16
NEG_31:  .word -31
NEG_VRAM:.word -VRAM

x:       .word 5
y:       .word 11
dx:      .word 1
dy:      .word 1
color:   .word 8
addr:    .word 0
