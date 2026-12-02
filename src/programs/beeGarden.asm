; @icon: 0E0-EAE-030
; @desc: Tutorial: steer a bee with the arrows to collect flowers. Shows input, drawing and sound step by step.
; ============================================================================
; BEE GARDEN: a small tutorial ROM
; ============================================================================
; Read this file top to bottom: it shows the three basics of this machine.
;
;   1. INPUT   IN_LEFT / IN_RIGHT / IN_UP / IN_DOWN read 1 while the key is held.
;   2. DRAWING VRAM is a 32x32 grid of words; a cell's value is its color (0..15).
;              Cell (x, y) is at address VRAM + y*32 + x.
;   3. SOUND   SND0_NOTE (piano key, 49 = A4), SND0_VOL (0..15) and SND0_LEN
;              (frames until the chip goes quiet by itself) play a square wave.
;
; Every instruction is  A, B, C:  mem[B] -= mem[A], then jump to C if the result
; is <= 0. With only 2 operands it just continues. `=5` is a literal: the
; assembler stores the value 5 somewhere and uses that address.
;
; Z and T are scratch cells. Common patterns used below:
;   x, x                    -> x = 0
;   Z, Z / a, Z / Z, b      -> b += a        (Z = -a, then b - (-a))
;   b, b / Z, Z / a, Z / Z, b  -> b = a      (clear, then add)
;   Z, Z, label             -> jump to label (0 - 0 = 0 <= 0 always jumps)
;
; Controls: arrows / WASD move the bee.
; ============================================================================

start:
  ret_addr + 2, ret_addr + 2       ; work out where the bee is drawn
  =-after_start_addr, ret_addr + 2
  Z, Z, bee_address
after_start_addr:
  ret_flower + 2, ret_flower + 2   ; plant the first flower
  =-frame, ret_flower + 2
  Z, Z, new_flower

; ============================================================================
; MAIN LOOP: runs once per frame (60 times a second)
; ============================================================================
frame:
  ; ---- 1. INPUT ------------------------------------------------------------
  ; The bee moves at most one cell every 4 frames, so `wait` counts down first.
  =1, wait, read_keys              ; wait -= 1; when it reaches 0 we may move
  Z, Z, render

read_keys:
  wait, wait                       ; stay ready (0) until a key moves the bee
  ; "is Left held?"  T = 1 - IN_LEFT is <= 0 only when IN_LEFT is 1
  T, T
  =-1, T                           ; T = 1
  IN_LEFT, T, key_left
  T, T
  =-1, T
  IN_RIGHT, T, key_right
  T, T
  =-1, T
  IN_UP, T, key_up
  T, T
  =-1, T
  IN_DOWN, T, key_down
  Z, Z, render                     ; no key held

key_left:                          ; only if bx > 0 (stay on screen)
  T, T
  Z, Z
  bx, Z
  Z, T                             ; T = bx
  =0, T, render                    ; bx <= 0 -> at the left edge
  =1, bx                           ; bx -= 1
  Z, Z, moved
key_right:                         ; only if bx < 31
  T, T
  =-31, T                          ; T = 31
  bx, T, render                    ; 31 - bx <= 0 -> at the right edge
  =-1, bx                          ; bx += 1
  Z, Z, moved
key_up:                            ; only if by > 1 (row 0 is the score)
  T, T
  Z, Z
  by, Z
  Z, T                             ; T = by
  =1, T, render                    ; by - 1 <= 0 -> at the top
  =1, by                           ; by -= 1
  Z, Z, moved
key_down:                          ; only if by < 31
  T, T
  =-31, T
  by, T, render
  =-1, by                          ; by += 1

moved:
  ; erase the bee where it was (b_addr still points at the old cell)
  p_addr, p_addr
  Z, Z
  b_addr, Z
  Z, p_addr
  p_col, p_col                     ; color 0 = black
  ret_plot + 2, ret_plot + 2
  =-after_erase, ret_plot + 2
  Z, Z, plot
after_erase:
  ret_addr + 2, ret_addr + 2       ; new address from the new bx, by
  =-after_move_addr, ret_addr + 2
  Z, Z, bee_address
after_move_addr:
  wait, wait
  =-4, wait                        ; next move in 4 frames
  ; ---- 3. SOUND: a soft low buzz for each step ------------------------------
  SND1_NOTE, SND1_NOTE
  =-28, SND1_NOTE                  ; piano key 28 (a low C)
  SND1_VOL, SND1_VOL
  =-3, SND1_VOL                    ; quiet
  SND1_LEN, SND1_LEN
  =-3, SND1_LEN                    ; stops by itself after 3 frames

  ; ---- 2. DRAWING ------------------------------------------------------------
render:
  p_addr, p_addr
  Z, Z
  b_addr, Z
  Z, p_addr
  p_col, p_col
  =-10, p_col                      ; color 10 = yellow bee
  ret_plot + 2, ret_plot + 2
  =-check_flower, ret_plot + 2
  Z, Z, plot

  ; ---- Did the bee reach the flower?  (b_addr == f_addr) -----------------------
  ; Two values are equal when a - b <= 0 AND b - a <= 0.
check_flower:
  T, T
  Z, Z
  b_addr, Z
  Z, T                             ; T = b_addr
  f_addr, T, maybe_same            ; b_addr - f_addr <= 0 ?
  Z, Z, end_frame
maybe_same:
  T, T
  Z, Z
  f_addr, Z
  Z, T                             ; T = f_addr
  b_addr, T, collect               ; f_addr - b_addr <= 0 too -> same cell!
  Z, Z, end_frame

collect:
  ; score pip on row 0, at x = score
  p_addr, p_addr
  Z, Z
  score, Z
  Z, p_addr
  =-VRAM, p_addr                   ; p_addr = VRAM + score
  p_col, p_col
  =-11, p_col                      ; lime
  ret_plot + 2, ret_plot + 2
  =-after_pip, ret_plot + 2
  Z, Z, plot
after_pip:
  =-1, score
  ; ---- 3. SOUND: a chime that rises with the score -----------------------------
  SND0_NOTE, SND0_NOTE
  Z, Z
  score, Z
  Z, SND0_NOTE
  =-40, SND0_NOTE                  ; note = 40 + score
  SND0_VOL, SND0_VOL
  =-10, SND0_VOL
  SND0_LEN, SND0_LEN
  =-8, SND0_LEN
  ; 32 flowers fill the row: clear it and start counting again
  T, T
  =-32, T
  score, T, full_row               ; 32 - score <= 0
  Z, Z, plant
full_row:
  score, score
  pix, pix
  =-VRAM, pix
clear_row:
  cr_op, cr_op
  cr_op + 1, cr_op + 1
  Z, Z
  pix, Z
  Z, cr_op
  Z, cr_op + 1
cr_op:
  0, 0
  =-1, pix
  T, T
  =-(VRAM + 32), T
  pix, T, plant                    ; past the end of row 0
  Z, Z, clear_row
plant:
  ret_flower + 2, ret_flower + 2
  =-end_frame, ret_flower + 2
  Z, Z, new_flower

end_frame:
  =1, SYNC_VBLANK, frame           ; wait for the next frame, then loop

; ============================================================================
; SUBROUTINES (the caller writes its return address into ret_x + 2 first)
; ============================================================================

; plot: mem[p_addr] = p_col  (needs both operands of an instruction rewritten)
plot:
  pc_op, pc_op
  pc_op + 1, pc_op + 1
  Z, Z
  p_addr, Z
  Z, pc_op
  Z, pc_op + 1                     ; pc_op is now  "p_addr, p_addr"
pc_op:
  0, 0                             ; clear the cell
  pw_op + 1, pw_op + 1
  Z, Z
  p_addr, Z
  Z, pw_op + 1                     ; pw_op is now  "T, p_addr"
  T, T
  p_col, T                         ; T = -color
pw_op:
  T, 0                             ; cell = 0 - (-color) = color
ret_plot:
  Z, Z, 0

; bee_address: b_addr = VRAM + by * 32 + bx   (multiply by 32 = double 5 times)
bee_address:
  b_addr, b_addr
  Z, Z
  by, Z
  Z, b_addr                        ; b_addr = by
  Z, Z
  b_addr, Z
  Z, b_addr                        ; x2
  Z, Z
  b_addr, Z
  Z, b_addr                        ; x4
  Z, Z
  b_addr, Z
  Z, b_addr                        ; x8
  Z, Z
  b_addr, Z
  Z, b_addr                        ; x16
  Z, Z
  b_addr, Z
  Z, b_addr                        ; x32
  Z, Z
  bx, Z
  Z, b_addr                        ; + bx
  =-VRAM, b_addr                   ; + VRAM
ret_addr:
  Z, Z, 0

; new_flower: a magenta flower on a random cell below row 0, not under the bee
new_flower:
  r, r
  IN_RANDOM, r                     ; r = -random (0..32767); each read is a new number
  T, T
  r, T                             ; T = random
nf_mod:                            ; T = T mod 1024 (a cell offset on the screen)
  T2, T2
  =-1023, T2                       ; T2 = 1023
  T, T2, nf_sub                    ; 1023 - T <= 0 -> T >= 1024? (or == 1023)
  Z, Z, nf_offset
nf_sub:
  T2, T2
  =-1024, T2
  T, T2, nf_take                   ; 1024 - T <= 0 -> T >= 1024
  Z, Z, nf_offset                  ; T == 1023
nf_take:
  =1024, T
  Z, Z, nf_mod
nf_offset:
  T2, T2
  Z, Z
  T, Z
  Z, T2                            ; T2 = offset
  =31, T2, new_flower              ; offset <= 31 is row 0 (the score): try again
  f_addr, f_addr
  Z, Z
  T, Z
  Z, f_addr
  =-VRAM, f_addr                   ; f_addr = VRAM + offset
  ; not under the bee
  T, T
  Z, Z
  f_addr, Z
  Z, T
  b_addr, T, nf_maybe_bee
  Z, Z, nf_draw
nf_maybe_bee:
  T, T
  Z, Z
  b_addr, Z
  Z, T
  f_addr, T, new_flower            ; same cell as the bee: try again
nf_draw:
  p_addr, p_addr
  Z, Z
  f_addr, Z
  Z, p_addr
  p_col, p_col
  =-14, p_col                      ; color 14 = magenta flower
  ret_plot + 2, ret_plot + 2
  =-ret_flower, ret_plot + 2
  Z, Z, plot
ret_flower:
  Z, Z, 0

; ============================================================================
; DATA
; ============================================================================
Z:       .word 0
T:       .word 0
T2:      .word 0
bx:      .word 15                  ; bee column
by:      .word 16                  ; bee row
b_addr:  .word 0
f_addr:  .word 0
wait:    .word 0
score:   .word 0
r:       .word 0
pix:     .word 0
p_addr:  .word 0
p_col:   .word 0
