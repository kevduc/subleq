; @icon: C0E-0A0-E0C
; ============================================================================
; INTERACTIVE PRISM WEAVER (SUBLEQ Lissajous Graphics)
; ============================================================================
; Weaves a non-repeating multi-color Lissajous prism tapestry inside a framed
; asymmetric chamber (x: 1..30, y: 1..27 -> coprime periods, never retraces!).
;
; Interactive Controls:
;   Left  (A / Left)   -> Steer Up-Left  (dx = -1, dy = -1)
;   Right (D / Right)  -> Steer Down-Right (dx = +1, dy = +1)
;   Action (Space / Up) -> Hold to PAUSE prism motion
; ============================================================================

init:
  ; Draw Slate Charcoal border along top (y=0) and bottom chamber floor (y=28)
  subleq ptr, ptr
  subleq NEG_VRAM, ptr
  subleq bcnt, bcnt
  subleq NEG_32, bcnt
top_border:
  subleq tb_w + 1, tb_w + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, tb_w + 1
tb_w:
  subleq NEG_5, 0
  subleq NEG_ONE, ptr
  subleq ONE, bcnt, bottom_border_init
  subleq Z, Z, top_border

bottom_border_init:
  subleq ptr, ptr
  subleq NEG_ROW28, ptr
  subleq bcnt, bcnt
  subleq NEG_32, bcnt
bottom_border:
  subleq bb_w + 1, bb_w + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, bb_w + 1
bb_w:
  subleq NEG_5, 0
  subleq NEG_ONE, ptr
  subleq ONE, bcnt, frame_loop
  subleq Z, Z, bottom_border

frame_loop:
  ; --- Check Interactive Inputs ---
  ; Hold Space / Up (IN_ACTION >= 1) -> Pause motion!
  subleq T, T
  subleq NEG_ONE, T
  subleq IN_ACTION, T, paused_sync

  ; Press Left -> steer dx = -1, dy = -1
  subleq T, T
  subleq NEG_ONE, T
  subleq IN_LEFT, T, steer_left
  subleq Z, Z, check_right

steer_left:
  subleq dx, dx
  subleq ONE, dx                    ; dx = -1
  subleq dy, dy
  subleq ONE, dy                    ; dy = -1
  subleq Z, Z, run_substeps

check_right:
  ; Press Right -> steer dx = +1, dy = +1
  subleq T, T
  subleq NEG_ONE, T
  subleq IN_RIGHT, T, steer_right
  subleq Z, Z, run_substeps

steer_right:
  subleq dx, dx
  subleq NEG_ONE, dx                ; dx = +1
  subleq dy, dy
  subleq NEG_ONE, dy                ; dy = +1

run_substeps:
  ; Advance 3 pixels per 60Hz frame for a fast, lively weave!
  subleq subcnt, subcnt
  subleq NEG_3, subcnt

step_prism:
  ; Compute VRAM address = VRAM + y * 32 + x
  subleq addr, addr
  subleq Z, Z
  subleq y, Z
  subleq Z, addr
  ; Multiply y by 32 (5 doublings)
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

  ; Clear & write color at mem[addr]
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

  ; Cycle bright palette colors 8..15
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

  ; Asymmetric X bounds: bounce at x <= 1 or x >= 30 (period 29)
  subleq T, T
  subleq Z, Z
  subleq x, Z
  subleq Z, T
  subleq ONE, T, flip_dx
  subleq T, T
  subleq NEG_30, T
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

  ; Asymmetric Y bounds: bounce at y <= 1 or y >= 27 (period 26; gcd(29,26)=1!)
  subleq T, T
  subleq Z, Z
  subleq y, Z
  subleq Z, T
  subleq ONE, T, flip_dy
  subleq T, T
  subleq NEG_27, T
  subleq y, T, flip_dy
  subleq Z, Z, next_substep

flip_dy:
  subleq T, T
  subleq dy, T
  subleq dy, dy
  subleq Z, Z
  subleq T, Z
  subleq Z, dy

next_substep:
  subleq ONE, subcnt, paused_sync
  subleq Z, Z, step_prism

paused_sync:
  subleq ONE, SYNC_VBLANK, frame_loop

Z:        .word 0
T:        .word 0
ONE:      .word 1
NEG_ONE:  .word -1
NEG_3:    .word -3
NEG_5:    .word -5
NEG_8:    .word -8
NEG_16:   .word -16
NEG_27:   .word -27
NEG_30:   .word -30
NEG_32:   .word -32
NEG_VRAM: .word -VRAM
NEG_ROW28:.word -(VRAM + 896)

x:        .word 3
y:        .word 11
dx:       .word 1
dy:       .word 1
color:    .word 8
addr:     .word 0
ptr:      .word 0
bcnt:     .word 0
subcnt:   .word 0
