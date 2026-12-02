; @title: 16-Color Plasma
; @icon: 89A-9AB-ABC
; @desc: Animated 16-color raster waves. Up/Down rotate the flow, Left/Right change speed; hold Space to mirror.
; ============================================================================
; 16-COLOR PLASMA
; ============================================================================
; Every frame paints all 1,024 VRAM cells with  color = (A*row + B*col + phase) & 15,
; which gives diagonal stripes of consecutive palette colors that flow across
; the screen. (A, B) is one of 8 directions, 45 degrees apart.
;
; Controls:
;   Up / Down  -> rotate the flow direction (one 45-degree step per press)
;   Left       -> reverse, Right -> faster
;   Space      -> hold to mirror the stripes
;
; Syntax showcase:
;   - The `subleq` mnemonic is optional: `subleq A, B, C` and `A, B, C` assemble
;     to the same three words. This file mixes both styles on purpose.
;   - `=value` is a literal: the assembler stores the value once after the
;     program and uses its address, so no hand-written constant table is needed.
; ============================================================================

frame:
  ; ---- Up: rotate one way (edge detected) ----------------------------------
  subleq T, T
  subleq IN_UP, T                  ; T = -up
  subleq =-1, T, up_held           ; T + 1 <= 0 -> Up is held
  up_prev, up_prev                 ; not held: remember that
  Z, Z, check_down
up_held:
  T, T
  Z, Z
  up_prev, Z
  Z, T                             ; T = was it held last frame?
  up_prev, up_prev
  =-1, up_prev
  =0, T, rotate_up                 ; fresh press
  Z, Z, check_down
rotate_up:
  =-1, dir                         ; dir += 1
  subleq T, T
  subleq =-8, T                    ; T = 8
  subleq dir, T, wrap_up           ; 8 - dir <= 0 -> wrap to 0
  Z, Z, check_down
wrap_up:
  =8, dir

  ; ---- Down: rotate the other way (edge detected) --------------------------
check_down:
  T, T
  IN_DOWN, T
  =-1, T, down_held
  down_prev, down_prev
  Z, Z, speed
down_held:
  T, T
  Z, Z
  down_prev, Z
  Z, T
  down_prev, down_prev
  =-1, down_prev
  =0, T, rotate_down
  Z, Z, speed
rotate_down:
  =1, dir                          ; dir -= 1
  T, T
  Z, Z
  dir, Z
  Z, T                             ; T = dir
  =-1, T, wrap_down                ; dir + 1 <= 0 -> wrap to 7
  Z, Z, speed
wrap_down:
  =-8, dir

  ; ---- Left / Right: flow speed (held) ---------------------------------------
speed:
  step, step
  =-1, step                        ; default drift +1
  T, T
  =-1, T
  IN_LEFT, T, go_reverse           ; 1 - left <= 0 -> held
  Z, Z, check_fast
go_reverse:
  step, step
  =2, step                         ; -2
  Z, Z, load_dir
check_fast:
  T, T
  =-1, T
  IN_RIGHT, T, go_fast
  Z, Z, load_dir
go_fast:
  step, step
  =-3, step                        ; +3

  ; ---- (A, B) = direction table entry, read via self-modified operands -------
load_dir:
  subleq rd_a, rd_a
  subleq Z, Z
  subleq dir, Z
  subleq Z, rd_a
  subleq =-dir_a, rd_a             ; rd_a's A operand = dir_a + dir
  T, T
rd_a:
  0, T                             ; T = -dir_a[dir]
  ra, ra
  T, ra                            ; ra = dir_a[dir]
  rd_b, rd_b
  Z, Z
  dir, Z
  Z, rd_b
  =-dir_b, rd_b
  T, T
rd_b:
  0, T
  rb, rb
  T, rb                            ; rb = dir_b[dir]

  ; Space held -> mirror: rb = -rb
  T, T
  =-1, T
  IN_ACTION, T, mirror
  Z, Z, draw
mirror:
  T, T
  rb, T                            ; T = -rb
  rb, rb
  Z, Z
  T, Z                             ; Z = rb
  Z, rb                            ; rb = -rb
  Z, Z

  ; ---- Paint the frame --------------------------------------------------------
draw:
  ptr, ptr
  =-VRAM, ptr
  row_v, row_v
  Z, Z
  phase, Z
  Z, row_v                         ; row value starts at phase
  rows, rows
  =-32, rows
row_loop:
  v, v
  Z, Z
  row_v, Z
  Z, v                             ; v = row_v
  cols, cols
  =-32, cols
col_loop:
  c_op, c_op
  c_op + 1, c_op + 1
  Z, Z
  ptr, Z
  Z, c_op
  Z, c_op + 1
c_op:
  0, 0                             ; clear mem[ptr]
  w_op + 1, w_op + 1
  Z, Z
  ptr, Z
  Z, w_op + 1
  T, T
  v, T                             ; T = -v
w_op:
  T, 0                             ; mem[ptr] = v
  =-1, ptr
  Z, Z
  rb, Z
  Z, v                             ; v += B
  subleq =1, cols, next_row
  subleq Z, Z, col_loop
next_row:
  Z, Z
  ra, Z
  Z, row_v                         ; next row starts A further along
  =1, rows, end_frame
  Z, Z, row_loop

end_frame:
  Z, Z
  step, Z
  Z, phase                         ; phase += step
  subleq =1, SYNC_VBLANK, frame    ; wait for the next frame

; ============================================================================
; 8 directions, 45 degrees apart: (B, A) = (1,1) (0,1) (-1,1) (-1,0) (-1,-1) (0,-1) (1,-1) (1,0)
dir_a:  .word 1, 1, 1, 0, -1, -1, -1, 0
dir_b:  .word 1, 0, -1, -1, -1, 0, 1, 1

Z:         .word 0
T:         .word 0
dir:       .word 0
up_prev:   .word 0
down_prev: .word 0
step:      .word 1
ra:        .word 0
rb:        .word 0
phase:     .word 0
ptr:       .word 0
row_v:     .word 0
v:         .word 0
rows:      .word 0
cols:      .word 0
