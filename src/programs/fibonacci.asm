; @title: Fibonacci Explorer
; @icon: 600-AA0-CCE
; @desc: Fibonacci numbers as pixel bars. Arrows step through n; Space shows how F(n-1) + F(n-2) builds F(n).
; ============================================================================
; FIBONACCI EXPLORER
; ============================================================================
; The sequence as a vertical list of bars: F(k) is a bar of exactly F(k) pixels
; (long bars wrap onto the next rows), one item under the other.
;
; Stack mode (Space) shows how F(n) is built: F(n-1) as a cyan bar, F(n-2) under
; it as a magenta bar, a grey sum line, and below it F(n) made of exactly those
; two pieces laid end to end (the cyan length, then the magenta length).
;
; Row 0 shows the index n as white pips.
;
; Controls (one step per press):
;   Right / Down  -> scroll to later numbers
;   Left  / Up    -> scroll back
;   Space         -> toggle stack mode
;
; Written with `=value` literals (no hand-made NEG_* constants) and without the
; optional `subleq` mnemonic.
; ============================================================================

.const MAX_N = 16                 ; F(16) = 987 still fits on screen alone
.const END = VRAM + 1024          ; one past the last VRAM cell

frame:
  ; ---- Right/Down: next (edge detected) -----------------------------------
  T, T
  IN_RIGHT, T
  IN_DOWN, T                       ; T = -(right + down)
  =-1, T, next_held                ; T + 1 <= 0 -> held
  next_prev, next_prev
  Z, Z, check_back
next_held:
  T, T
  Z, Z
  next_prev, Z
  Z, T                             ; T = held last frame?
  next_prev, next_prev
  =-1, next_prev
  =0, T, do_next                   ; not held before -> fresh press
  Z, Z, check_back
do_next:
  T, T
  =-MAX_N, T                       ; T = MAX_N
  n, T, check_back                 ; MAX_N - n <= 0 -> already at the end
  =-1, n                           ; n += 1

  ; ---- Left/Up: back (edge detected) -------------------------------------
check_back:
  T, T
  IN_LEFT, T
  IN_UP, T
  =-1, T, back_held
  back_prev, back_prev
  Z, Z, check_action
back_held:
  T, T
  Z, Z
  back_prev, Z
  Z, T
  back_prev, back_prev
  =-1, back_prev
  =0, T, do_back
  Z, Z, check_action
do_back:
  T, T
  Z, Z
  n, Z
  Z, T                             ; T = n
  =1, T, check_action              ; n - 1 <= 0 -> already at the start
  =1, n                            ; n -= 1

  ; ---- Space: toggle stack mode (edge detected) --------------------------
check_action:
  T, T
  =-1, T
  IN_ACTION, T, act_held           ; 1 - action <= 0 -> held
  act_prev, act_prev
  Z, Z, draw
act_held:
  T, T
  Z, Z
  act_prev, Z
  Z, T
  act_prev, act_prev
  =-1, act_prev
  =0, T, toggle
  Z, Z, draw
toggle:
  T, T
  Z, Z
  stack, Z
  Z, T                             ; T = stack
  stack, stack
  =-1, stack
  T, stack                         ; stack = 1 - stack

  ; ---- Draw ---------------------------------------------------------------
draw:
  ; clear the screen
  f_ptr, f_ptr
  =-VRAM, f_ptr
  f_len, f_len
  =-1024, f_len
  f_neg, f_neg
  ret_fill + 2, ret_fill + 2
  =-after_clear, ret_fill + 2
  Z, Z, fill
after_clear:
  ; HUD: n white pips on row 0
  f_ptr, f_ptr
  =-VRAM, f_ptr
  f_len, f_len
  Z, Z
  n, Z
  Z, f_len
  f_neg, f_neg
  =7, f_neg
  ret_fill + 2, ret_fill + 2
  =-after_hud, ret_fill + 2
  Z, Z, fill
after_hud:

  ; F(0) = 0 and F(-1) = 1, so starting from a = 1, b = 0 gives F(1) = 1, F(2) = 1, ...
  a, a
  =-1, a
  b, b
  k, k
  =-1, k
  ; fast-forward to the first visible item n
skip_loop:
  T, T
  Z, Z
  n, Z
  Z, T
  k, T, items                      ; n - k <= 0 -> reached n
  ret_step + 2, ret_step + 2
  =-skip_loop, ret_step + 2
  Z, Z, step

items:
  odd, odd                         ; first visible item is always yellow
  row_start, row_start
  =-(VRAM + 32), row_start         ; first item on row 1
  T, T
  Z, Z
  stack, Z
  Z, T
  =0, T, item_loop                 ; list view
  Z, Z, equation                   ; stack mode: the equation view
item_loop:
  ; stop when the next item would start below the screen
  T, T
  =-END, T
  row_start, T, frame_end          ; END - row_start <= 0
  ; c = a + b = F(k)
  c, c
  Z, Z
  a, Z
  b, Z
  Z, c

  ; stack mode splits items k >= 3; F(1), F(2) stay plain
  T, T
  Z, Z
  stack, Z
  Z, T
  =0, T, plain
  T, T
  Z, Z
  k, Z
  Z, T
  =2, T, plain                     ; k - 2 <= 0

  ; F(k-1) cyan, then F(k-2) magenta right after it
  f_ptr, f_ptr
  Z, Z
  row_start, Z
  Z, f_ptr
  f_len, f_len
  Z, Z
  b, Z
  Z, f_len
  f_neg, f_neg
  =12, f_neg
  ret_fill + 2, ret_fill + 2
  =-after_left, ret_fill + 2
  Z, Z, fill
after_left:
  f_ptr, f_ptr
  Z, Z
  row_start, Z
  b, Z
  Z, f_ptr                         ; right after the F(k-1) part
  f_len, f_len
  Z, Z
  a, Z
  Z, f_len
  f_neg, f_neg
  =14, f_neg
  ret_fill + 2, ret_fill + 2
  =-advance, ret_fill + 2
  Z, Z, fill

plain:
  ; color by index: bar_colors[(k - 1) mod 15], so each F(k) keeps its color while scrolling
  T, T
  Z, Z
  k, Z
  Z, T
  =1, T                            ; T = k - 1
mod15:
  T2, T2
  =-14, T2                         ; T2 = 14
  T, T2, mod15_sub                  ; 14 - T <= 0 -> T >= 14, maybe subtract
  Z, Z, mod15_done
mod15_sub:
  T2, T2
  =-15, T2
  T, T2, mod15_take                 ; 15 - T <= 0 -> T >= 15, subtract 15
  Z, Z, mod15_done                  ; T == 14
mod15_take:
  =15, T
  Z, Z, mod15
mod15_done:
  rd_col, rd_col
  =-bar_colors, rd_col
  Z, Z
  T, Z
  Z, rd_col                        ; rd_col's A operand = bar_colors + T
  f_neg, f_neg
rd_col:
  0, f_neg                         ; f_neg = -bar_colors[T]
plain_draw:
  T, T
  Z, Z
  k, Z
  Z, T
  =2, T, small                     ; F(1), F(2) in stack mode use slate
  Z, Z, plain_go
small:
  T, T
  Z, Z
  stack, Z
  Z, T
  =0, T, plain_go
  f_neg, f_neg
  =6, f_neg
plain_go:
  f_ptr, f_ptr
  Z, Z
  row_start, Z
  Z, f_ptr
  f_len, f_len
  Z, Z
  c, Z
  Z, f_len
  ret_fill + 2, ret_fill + 2
  =-advance, ret_fill + 2
  Z, Z, fill

advance:
  ; move row_start past the rows this bar used, plus one empty row
  rem, rem
  Z, Z
  c, Z
  Z, rem
rows_loop:
  =-32, row_start
  =32, rem, rows_done              ; rem - 32 <= 0 -> last row of the bar
  Z, Z, rows_loop
rows_done:
  =-32, row_start                  ; gap row
  ; flip the colour parity, then step the sequence
  T, T
  Z, Z
  odd, Z
  Z, T
  odd, odd
  =-1, odd
  T, odd                           ; odd = 1 - odd
  ret_step + 2, ret_step + 2
  =-item_loop, ret_step + 2
  Z, Z, step

; ============================================================================
; Equation view (stack mode), with a = F(n-2), b = F(n-1):
;   F(n-1) in cyan
;   F(n-2) in magenta
;   ---------------- (grey sum line)
;   F(n) = the cyan length followed by the magenta length
; ============================================================================
equation:
  f_ptr, f_ptr
  Z, Z
  row_start, Z
  Z, f_ptr
  f_len, f_len
  Z, Z
  b, Z
  Z, f_len
  f_neg, f_neg
  =12, f_neg
  ret_fill + 2, ret_fill + 2
  =-eq_top_done, ret_fill + 2
  Z, Z, fill
eq_top_done:
  adv_len, adv_len
  Z, Z
  b, Z
  Z, adv_len
  ret_adv + 2, ret_adv + 2
  =-eq_mid, ret_adv + 2
  Z, Z, advance_by
eq_mid:
  f_ptr, f_ptr
  Z, Z
  row_start, Z
  Z, f_ptr
  f_len, f_len
  Z, Z
  a, Z
  Z, f_len
  f_neg, f_neg
  =14, f_neg
  ret_fill + 2, ret_fill + 2
  =-eq_mid_done, ret_fill + 2
  Z, Z, fill
eq_mid_done:
  adv_len, adv_len
  Z, Z
  a, Z
  Z, adv_len
  ret_adv + 2, ret_adv + 2
  =-eq_line, ret_adv + 2
  Z, Z, advance_by
eq_line:
  ; sum line across the whole row, then a gap row
  f_ptr, f_ptr
  Z, Z
  row_start, Z
  Z, f_ptr
  f_len, f_len
  =-32, f_len
  f_neg, f_neg
  =5, f_neg
  ret_fill + 2, ret_fill + 2
  =-eq_line_done, ret_fill + 2
  Z, Z, fill
eq_line_done:
  =-64, row_start
  ; F(n): cyan part (F(n-1) cells) then magenta part (F(n-2) cells)
  f_ptr, f_ptr
  Z, Z
  row_start, Z
  Z, f_ptr
  f_len, f_len
  Z, Z
  b, Z
  Z, f_len
  f_neg, f_neg
  =12, f_neg
  ret_fill + 2, ret_fill + 2
  =-eq_sum_mid, ret_fill + 2
  Z, Z, fill
eq_sum_mid:
  f_ptr, f_ptr
  Z, Z
  row_start, Z
  b, Z
  Z, f_ptr
  f_len, f_len
  Z, Z
  a, Z
  Z, f_len
  f_neg, f_neg
  =14, f_neg
  ret_fill + 2, ret_fill + 2
  =-frame_end, ret_fill + 2
  Z, Z, fill

; advance_by: row_start moves past a bar of adv_len cells (at least one row) plus a gap row
advance_by:
  =-32, row_start
  =32, adv_len, adv_done           ; adv_len - 32 <= 0 -> that was the bar's last row
  Z, Z, advance_by
adv_done:
  =-32, row_start
ret_adv:
  Z, Z, 0

frame_end:
  =1, SYNC_VBLANK, frame

; ============================================================================
; step: (a, b) <- (b, a + b), k += 1
; ============================================================================
step:
  T, T
  Z, Z
  a, Z
  b, Z
  Z, T                             ; T = a + b
  a, a
  Z, Z
  b, Z
  Z, a                             ; a = b
  b, b
  Z, Z
  T, Z
  Z, b                             ; b = a + b
  =-1, k
ret_step:
  Z, Z, 0

; ============================================================================
; fill: writes color -f_neg into f_len cells from f_ptr, clipped to the screen
; ============================================================================
fill:
  T2, T2
  =-END, T2
  f_ptr, T2                        ; T2 = cells left on screen
  =0, T2, ret_fill
  T3, T3
  Z, Z
  T2, Z
  Z, T3
  f_len, T3, clip                  ; room - len <= 0 -> clip to room
  Z, Z, f_check
clip:
  f_len, f_len
  Z, Z
  T2, Z
  Z, f_len
f_check:
  T3, T3
  Z, Z
  f_len, Z
  Z, T3
  =0, T3, ret_fill                 ; nothing to draw
f_loop:
  f_clr, f_clr
  f_clr + 1, f_clr + 1
  Z, Z
  f_ptr, Z
  Z, f_clr
  Z, f_clr + 1
f_clr:
  0, 0
  f_wr + 1, f_wr + 1
  Z, Z
  f_ptr, Z
  Z, f_wr + 1
f_wr:
  f_neg, 0
  =-1, f_ptr
  =1, f_len, ret_fill
  Z, Z, f_loop
ret_fill:
  Z, Z, 0

; ============================================================================
Z:         .word 0
T:         .word 0
T2:        .word 0
T3:        .word 0
n:         .word 1                 ; first visible index: start at the beginning
bar_colors: .word 8, 9, 10, 11, 3, 12, 1, 13, 14, 2, 4, 15, 7, 6, 5  ; all 15 non-black colors
stack:     .word 0
odd:       .word 0
next_prev: .word 0
back_prev: .word 0
act_prev:  .word 0
a:         .word 0
b:         .word 0
c:         .word 0
k:         .word 0
rem:       .word 0
adv_len:   .word 0
row_start: .word 0
f_ptr:     .word 0
f_len:     .word 0
f_neg:     .word 0
