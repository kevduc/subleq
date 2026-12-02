; @title: Prism Weaver
; @icon: C0E-0A0-E0C
; @desc: Non-repeating Lissajous prism tapestry. Left/Right steer; hold Space to pause.
; ============================================================================
; INTERACTIVE PRISM WEAVER (SUBLEQ Lissajous Graphics)
; ============================================================================
; Weaves a non-repeating multi-color Lissajous prism tapestry inside a framed
; asymmetric chamber (x: 1..30, y: 1..27 -> coprime periods, never retraces!).
;
; Interactive Controls:
;   Left  (A / Left)   -> Steer Up-Left  (dx = -1, dy = -1)
;   Right (D / Right)  -> Steer Down-Right (dx = +1, dy = +1)
;   Action (Space)      -> Hold to PAUSE prism motion
; ============================================================================

init:
  ; Draw Slate Charcoal border along top (y=0) and bottom chamber floor (y=28)
  ptr, ptr
  NEG_VRAM, ptr
  bcnt, bcnt
  NEG_32, bcnt
top_border:
  tb_w + 1, tb_w + 1
  Z, Z
  ptr, Z
  Z, tb_w + 1
tb_w:
  NEG_5, 0
  NEG_ONE, ptr
  ONE, bcnt, bottom_border_init
  Z, Z, top_border

bottom_border_init:
  ptr, ptr
  NEG_ROW28, ptr
  bcnt, bcnt
  NEG_32, bcnt
bottom_border:
  bb_w + 1, bb_w + 1
  Z, Z
  ptr, Z
  Z, bb_w + 1
bb_w:
  NEG_5, 0
  NEG_ONE, ptr
  ONE, bcnt, frame_loop
  Z, Z, bottom_border

frame_loop:
  ; --- Check Interactive Inputs ---
  ; Hold Space (IN_ACTION >= 1) -> Pause motion!
  T, T
  NEG_ONE, T
  IN_ACTION, T, paused_sync

  ; Press Left -> steer dx = -1, dy = -1
  T, T
  NEG_ONE, T
  IN_LEFT, T, steer_left
  Z, Z, check_right

steer_left:
  dx, dx
  ONE, dx                    ; dx = -1
  dy, dy
  ONE, dy                    ; dy = -1
  Z, Z, run_substeps

check_right:
  ; Press Right -> steer dx = +1, dy = +1
  T, T
  NEG_ONE, T
  IN_RIGHT, T, steer_right
  Z, Z, run_substeps

steer_right:
  dx, dx
  NEG_ONE, dx                ; dx = +1
  dy, dy
  NEG_ONE, dy                ; dy = +1

run_substeps:
  ; Advance 3 pixels per 60Hz frame for a fast, lively weave!
  subcnt, subcnt
  NEG_3, subcnt

step_prism:
  ; Compute VRAM address = VRAM + y * 32 + x
  addr, addr
  Z, Z
  y, Z
  Z, addr
  ; Multiply y by 32 (5 doublings)
  Z, Z
  addr, Z
  Z, addr
  Z, Z
  addr, Z
  Z, addr
  Z, Z
  addr, Z
  Z, addr
  Z, Z
  addr, Z
  Z, addr
  Z, Z
  addr, Z
  Z, addr

  Z, Z
  x, Z
  Z, addr
  NEG_VRAM, addr

  ; Clear & write color at mem[addr]
  clr_op, clr_op
  clr_op + 1, clr_op + 1
  Z, Z
  addr, Z
  Z, clr_op
  Z, clr_op + 1
clr_op:
  0, 0

  write_op + 1, write_op + 1
  Z, Z
  addr, Z
  Z, write_op + 1
  T, T
  color, T
write_op:
  T, 0

  ; Cycle bright palette colors 8..15
  NEG_ONE, color
  T, T
  NEG_16, T
  color, T, wrap_color
  Z, Z, move_x
wrap_color:
  color, color
  NEG_8, color

move_x:
  Z, Z
  dx, Z
  Z, x                       ; x += dx

  ; Asymmetric X bounds 1..30 (period 29). On a wall, clamp x and point dx away from it,
  ; so steering into a wall can never push the prism out of the chamber.
  T, T
  Z, Z
  x, Z
  Z, T                       ; T = x
  ONE, T, hit_left           ; x <= 1
  T, T
  NEG_30, T                  ; T = 30
  x, T, hit_right            ; x >= 30
  Z, Z, move_y
hit_left:
  x, x
  NEG_ONE, x                 ; x = 1
  dx, dx
  NEG_ONE, dx                ; dx = +1
  Z, Z, move_y
hit_right:
  x, x
  NEG_30, x                  ; x = 30
  dx, dx
  ONE, dx                    ; dx = -1

move_y:
  Z, Z
  dy, Z
  Z, y                       ; y += dy

  ; Asymmetric Y bounds 1..27 (period 26; gcd(29,26)=1!), same clamp-and-point-away rule
  T, T
  Z, Z
  y, Z
  Z, T                       ; T = y
  ONE, T, hit_top            ; y <= 1
  T, T
  NEG_27, T                  ; T = 27
  y, T, hit_bottom           ; y >= 27
  Z, Z, next_substep
hit_top:
  y, y
  NEG_ONE, y                 ; y = 1
  dy, dy
  NEG_ONE, dy                ; dy = +1
  Z, Z, next_substep
hit_bottom:
  y, y
  NEG_27, y                  ; y = 27
  dy, dy
  ONE, dy                    ; dy = -1

next_substep:
  ONE, subcnt, paused_sync
  Z, Z, step_prism

paused_sync:
  ONE, SYNC_VBLANK, frame_loop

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
