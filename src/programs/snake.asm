; @title: Snake
; @icon: 0B0-0B8-0B0
; @desc: Classic snake: eat the red food to grow, don't hit the walls or yourself. Arrows steer; Space restarts.
; ============================================================================
; SNAKE
; ============================================================================
; Row 0: score pips. Rows 1..31: the field, walled in. The snake's cells are
; kept in a ring buffer of screen addresses (tail .. head), so moving is just
; "push the new head, pop the tail".
;
; Controls: arrows / WASD steer (the snake waits for the first press),
;           Space restarts after a crash.
; Up to two turns can be entered before the snake takes its next step.
; ============================================================================

.const WALL = 5                   ; slate
.const BODY = 3                   ; emerald
.const HEAD = 11                  ; lime
.const FOOD = 8                   ; crimson
.const RING = 256                 ; ring buffer size (max snake length)

new_game:
  ; clear the screen
  ptr, ptr
  =-VRAM, ptr
  cnt, cnt
  =-1024, cnt
clear_loop:
  cl_op, cl_op
  cl_op + 1, cl_op + 1
  Z, Z
  ptr, Z
  Z, cl_op
  Z, cl_op + 1
cl_op:
  0, 0
  =-1, ptr
  =1, cnt, walls
  Z, Z, clear_loop

walls:
  ; top (row 1) and bottom (row 31) walls
  p_col, p_col
  =-WALL, p_col
  ptr, ptr
  =-(VRAM + 32), ptr
  cnt, cnt
  =-32, cnt
wall_rows:
  ret_plot + 2, ret_plot + 2
  =-wall_rows_next, ret_plot + 2
  p_addr, p_addr
  Z, Z
  ptr, Z
  Z, p_addr
  Z, Z, plot
wall_rows_next:
  p_addr, p_addr
  Z, Z
  ptr, Z
  Z, p_addr
  =-(30 * 32), p_addr              ; the same column on row 31
  ret_plot + 2, ret_plot + 2
  =-wall_rows_step, ret_plot + 2
  Z, Z, plot
wall_rows_step:
  =-1, ptr
  =1, cnt, side_walls
  Z, Z, wall_rows
side_walls:
  ; left (column 0) and right (column 31) walls, rows 2..30
  ptr, ptr
  =-(VRAM + 64), ptr
  cnt, cnt
  =-29, cnt
wall_cols:
  p_addr, p_addr
  Z, Z
  ptr, Z
  Z, p_addr
  ret_plot + 2, ret_plot + 2
  =-wall_cols_right, ret_plot + 2
  Z, Z, plot
wall_cols_right:
  =-31, p_addr
  ret_plot + 2, ret_plot + 2
  =-wall_cols_step, ret_plot + 2
  Z, Z, plot
wall_cols_step:
  =-32, ptr
  =1, cnt, init_snake
  Z, Z, wall_cols

init_snake:
  ; 3 cells in the middle, heading right: tail (14,16), (15,16), head (16,16)
  head_i, head_i
  tail_i, tail_i
  new, new
  =-(VRAM + 16 * 32 + 14), new
  ret_push + 2, ret_push + 2
  =-init_2, ret_push + 2
  Z, Z, push
init_2:
  =-1, new
  ret_push + 2, ret_push + 2
  =-init_3, ret_push + 2
  Z, Z, push
init_3:
  =-1, new
  ret_push + 2, ret_push + 2
  =-init_done, ret_push + 2
  Z, Z, push
init_done:
  ; head color
  p_addr, p_addr
  Z, Z
  head, Z
  Z, p_addr
  p_col, p_col
  =-HEAD, p_col
  ret_plot + 2, ret_plot + 2
  =-init_state, ret_plot + 2
  Z, Z, plot
init_state:
  dir, dir
  =-1, dir                         ; +1 = right
  turn_first, turn_first
  turn_second, turn_second
  turn_count, turn_count
  held, held
  held + 1, held + 1
  held + 2, held + 2
  held + 3, held + 3
  score, score
  speed, speed
  =-8, speed                       ; frames per step
  timer, timer
  =-8, timer
  started, started
  ret_food + 2, ret_food + 2
  =-frame, ret_food + 2
  Z, Z, place_food

; ============================================================================
; MAIN LOOP
; ============================================================================
frame:
  ; Check all four arrows, and queue only new presses.
  ptr, ptr
  cnt, cnt
  =-4, cnt
scan_arrow:
  read_arrow_addr, read_arrow_addr
  =-arrow_registers, read_arrow_addr
  clear_held, clear_held
  =-held, clear_held
  Z, Z
  ptr, Z
  Z, read_arrow_addr
  Z, clear_held
  clear_held + 1, clear_held + 1
  read_held, read_held
  remember_held + 1, remember_held + 1
  Z, Z
  clear_held, Z
  Z, clear_held + 1
  Z, read_held
  Z, remember_held + 1
  T, T
read_arrow_addr:
  0, T
  read_arrow, read_arrow
  T, read_arrow
  T, T
  =-1, T
read_arrow:
  0, T, arrow_pressed
clear_held:
  0, 0
  Z, Z, next_arrow
arrow_pressed:
  T, T
read_held:
  0, T
  =-1, T, next_arrow               ; still held from the previous frame
remember_held:
  =-1, 0
  started, started
  =-1, started                     ; the first arrow starts the game

  ; Compare against the last queued turn, or the current heading if empty.
  T, T
  =-2, T
  turn_count, T, next_arrow        ; both slots occupied
  previous_dir, previous_dir
  T, T
  turn_count, T
  T2, T2
  T, T2, queue_first               ; no pending turn
  Z, Z
  turn_first, Z
  Z, previous_dir
  store_turn + 1, store_turn + 1
  =-turn_second, store_turn + 1
  Z, Z, check_turn
queue_first:
  Z, Z
  dir, Z
  Z, previous_dir
  store_turn + 1, store_turn + 1
  =-turn_first, store_turn + 1
check_turn:
  read_direction, read_direction
  =-arrow_directions, read_direction
  Z, Z
  ptr, Z
  Z, read_direction
  T, T
read_direction:
  0, T
  key, key
  T, key
  ; Reject both repeated headings and immediate reversals.
  T, T
  previous_dir, T
  key, T, check_reverse            ; -(key + previous_dir)
  Z, Z, check_repeat
check_reverse:
  T2, T2
  T, T2, next_arrow                ; key + previous_dir == 0
check_repeat:
  T, T
  Z, Z
  key, Z
  Z, T
  previous_dir, T, maybe_repeat
  Z, Z, queue_turn
maybe_repeat:
  T2, T2
  T, T2, next_arrow                ; key == previous_dir
queue_turn:
  Z, Z
  key, Z
store_turn:
  Z, 0
  =-1, turn_count
next_arrow:
  =-1, ptr
  =1, cnt, steer_done
  Z, Z, scan_arrow
steer_done:

  ; ---- wait for the first arrow, then step every `speed` frames -----------
  T, T
  Z, Z
  started, Z
  Z, T
  =0, T, sync
  =1, timer, step
  Z, Z, sync

step:
  timer, timer
  Z, Z
  speed, Z
  Z, timer
  T, T
  turn_count, T
  T2, T2
  T, T2, steer_head                ; first slot empty
  dir, dir
  Z, Z
  turn_first, Z
  Z, dir
  turn_first, turn_first
  Z, Z
  turn_second, Z
  Z, turn_first
  turn_second, turn_second
  =1, turn_count
steer_head:
  ; target = head + dir, v = mem[target]
  new, new
  Z, Z
  head, Z
  dir, Z
  Z, new
  rd_v, rd_v
  Z, Z
  new, Z
  Z, rd_v
  T, T
rd_v:
  0, T
  v, v
  T, v

  ; food? (v == FOOD)
  T, T
  Z, Z
  v, Z
  Z, T
  =FOOD, T, not_food_hi            ; v - FOOD <= 0 ?
  Z, Z, not_food
not_food_hi:
  T, T
  =-FOOD, T
  v, T, eat                        ; FOOD - v <= 0 too -> food
not_food:
  ; empty cell -> move; the tail's own cell is fine too (it moves away)
  T, T
  Z, Z
  v, Z
  Z, T
  =0, T, move                      ; v <= 0 -> empty
  ; target == tail?
  rd_bi, rd_bi
  Z, Z
  tail_i, Z
  Z, rd_bi
  =-ring, rd_bi
  T, T
rd_bi:
  0, T
  tail, tail
  T, tail                          ; tail = ring[tail_i]
  T, T
  Z, Z
  new, Z
  Z, T
  tail, T, maybe_tail              ; new - tail <= 0 ?
  Z, Z, crash
maybe_tail:
  T, T
  Z, Z
  tail, Z
  Z, T
  new, T, move                     ; tail - new <= 0 too -> chasing the tail
  Z, Z, crash

move:
  ; pop the tail: erase its cell
  ret_pop + 2, ret_pop + 2
  =-move_push, ret_pop + 2
  Z, Z, pop
move_push:
  ret_grow + 2, ret_grow + 2
  =-after_move_sound, ret_grow + 2
  Z, Z, advance_head
after_move_sound:
  Z, Z, sync

eat:
  ret_grow + 2, ret_grow + 2
  =-after_grow, ret_grow + 2
  Z, Z, advance_head
after_grow:
  ; score pip on row 0 (up to 32)
  T, T
  =-32, T
  score, T, eat_sound              ; 32 - score <= 0 -> row full
  p_addr, p_addr
  Z, Z
  score, Z
  Z, p_addr
  =-VRAM, p_addr
  p_col, p_col
  =-HEAD, p_col
  ret_plot + 2, ret_plot + 2
  =-eat_sound, ret_plot + 2
  Z, Z, plot
eat_sound:
  =-1, score
  SND0_NOTE, SND0_NOTE
  Z, Z
  score, Z
  Z, SND0_NOTE
  =-50, SND0_NOTE                  ; rises with the score
  SND0_VOL, SND0_VOL
  =-10, SND0_VOL
  SND0_LEN, SND0_LEN
  =-6, SND0_LEN
  ; faster every 4 foods, down to 3 frames per step
  T, T
  Z, Z
  speed, Z
  Z, T
  =3, T, eat_food                  ; speed - 3 <= 0 -> already at the fastest
  T, T
  Z, Z
  score, Z
  Z, T
eat_mod4:                          ; subtract 4 until T <= 0; T ends at 0 exactly when score % 4 == 0
  =4, T, eat_mod_done
  Z, Z, eat_mod4
eat_mod_done:
  T2, T2
  T, T2                            ; T2 = -T
  =0, T2, eat_faster               ; -T <= 0 too -> T == 0 -> every 4th food
  Z, Z, eat_food
eat_faster:
  =1, speed
eat_food:
  ret_food + 2, ret_food + 2
  =-sync, ret_food + 2
  Z, Z, place_food

crash:
  SND2_NOTE, SND2_NOTE
  =-22, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-12, SND2_VOL
  SND2_LEN, SND2_LEN
  =-40, SND2_LEN
  ; flash the snake crimson / lime 3 times, end crimson
  flashes, flashes
  =-3, flashes
crash_loop:
  p_col, p_col
  =-FOOD, p_col
  ret_paint + 2, ret_paint + 2
  =-crash_wait1, ret_paint + 2
  Z, Z, paint_snake
crash_wait1:
  wf, wf
  =-10, wf
  ret_wait + 2, ret_wait + 2
  =-crash_lit, ret_wait + 2
  Z, Z, wait_frames
crash_lit:
  p_col, p_col
  =-HEAD, p_col
  ret_paint + 2, ret_paint + 2
  =-crash_wait2, ret_paint + 2
  Z, Z, paint_snake
crash_wait2:
  wf, wf
  =-10, wf
  ret_wait + 2, ret_wait + 2
  =-crash_next, ret_wait + 2
  Z, Z, wait_frames
crash_next:
  =1, flashes, crash_end
  Z, Z, crash_loop
crash_end:
  p_col, p_col
  =-FOOD, p_col
  ret_paint + 2, ret_paint + 2
  =-wait_release, ret_paint + 2
  Z, Z, paint_snake
wait_release:                      ; Space must be released, then pressed
  T, T
  =-1, T
  IN_ACTION, T, wr_hold
  Z, Z, wait_press
wr_hold:
  =1, SYNC_VBLANK, wait_release
wait_press:
  T, T
  =-1, T
  IN_ACTION, T, new_game
  =1, SYNC_VBLANK, wait_press

sync:
  =1, SYNC_VBLANK, frame

; ============================================================================
; SUBROUTINES
; ============================================================================

; advance_head: old head becomes body, push `new`, draw it as the head
advance_head:
  p_addr, p_addr
  Z, Z
  head, Z
  Z, p_addr
  p_col, p_col
  =-BODY, p_col
  ret_plot + 2, ret_plot + 2
  =-ah_push, ret_plot + 2
  Z, Z, plot
ah_push:
  ret_push + 2, ret_push + 2
  =-ah_head, ret_push + 2
  Z, Z, push
ah_head:
  p_addr, p_addr
  Z, Z
  head, Z
  Z, p_addr
  p_col, p_col
  =-HEAD, p_col
  ret_plot + 2, ret_plot + 2
  =-ret_grow, ret_plot + 2
  Z, Z, plot
ret_grow:
  Z, Z, 0

; push: ring[head_i] = new, head = new, head_i += 1 (wraps), draws it as body
push:
  slot, slot
  =-ring, slot
  Z, Z
  head_i, Z
  Z, slot
  pc_op, pc_op
  pc_op + 1, pc_op + 1
  Z, Z
  slot, Z
  Z, pc_op
  Z, pc_op + 1
pc_op:
  0, 0                             ; ring[head_i] = 0
  pw_op + 1, pw_op + 1
  Z, Z
  slot, Z
  Z, pw_op + 1
  T, T
  new, T                           ; T = -new
pw_op:
  T, 0                             ; ring[head_i] = new
  head, head
  Z, Z
  new, Z
  Z, head
  =-1, head_i
  T, T
  =-RING, T
  head_i, T, push_wrap             ; RING - head_i <= 0
  Z, Z, push_draw
push_wrap:
  head_i, head_i
push_draw:
  p_addr, p_addr
  Z, Z
  new, Z
  Z, p_addr
  p_col, p_col
  =-BODY, p_col
  ret_plot + 2, ret_plot + 2
  =-ret_push, ret_plot + 2
  Z, Z, plot
ret_push:
  Z, Z, 0

; pop: erase ring[tail_i] from the screen, tail_i += 1 (wraps)
pop:
  rd_t, rd_t
  =-ring, rd_t
  Z, Z
  tail_i, Z
  Z, rd_t
  T, T
rd_t:
  0, T
  p_addr, p_addr
  T, p_addr                        ; p_addr = ring[tail_i]
  p_col, p_col
  ret_plot + 2, ret_plot + 2
  =-pop_next, ret_plot + 2
  Z, Z, plot
pop_next:
  =-1, tail_i
  T, T
  =-RING, T
  tail_i, T, pop_wrap
  Z, Z, ret_pop
pop_wrap:
  tail_i, tail_i
ret_pop:
  Z, Z, 0

; paint_snake: every cell from tail to head in color p_col
paint_snake:
  pi, pi
  Z, Z
  tail_i, Z
  Z, pi
ps_loop:
  ; done when pi == head_i
  T, T
  Z, Z
  pi, Z
  Z, T
  head_i, T, ps_le
  Z, Z, ps_draw
ps_le:
  T, T
  Z, Z
  head_i, Z
  Z, T
  pi, T, ret_paint
ps_draw:
  rd_p, rd_p
  =-ring, rd_p
  Z, Z
  pi, Z
  Z, rd_p
  T, T
rd_p:
  0, T
  p_addr, p_addr
  T, p_addr
  ret_plot + 2, ret_plot + 2
  =-ps_next, ret_plot + 2
  Z, Z, plot
ps_next:
  =-1, pi
  T, T
  =-RING, T
  pi, T, ps_wrap
  Z, Z, ps_loop
ps_wrap:
  pi, pi
  Z, Z, ps_loop
ret_paint:
  Z, Z, 0

; place_food: a random empty cell below row 0
place_food:
  T, T
  IN_RANDOM, T
  r, r
  T, r                             ; r = random 0..32767
pf_mod:                            ; r = r mod 1024
  T, T
  =-1023, T
  r, T, pf_sub                     ; 1023 - r <= 0
  Z, Z, pf_pick
pf_sub:
  T, T
  =-1024, T
  r, T, pf_take
  Z, Z, pf_pick
pf_take:
  =1024, r
  Z, Z, pf_mod
pf_pick:
  T, T
  Z, Z
  r, Z
  Z, T
  =31, T, place_food               ; row 0: try again
  food, food
  Z, Z
  r, Z
  Z, food
  =-VRAM, food
  rd_f, rd_f
  Z, Z
  food, Z
  Z, rd_f
  T, T
rd_f:
  0, T                             ; T = -mem[food]
  T2, T2
  T, T2                            ; T2 = mem[food]
  =0, T2, pf_draw                  ; empty cell
  Z, Z, place_food
pf_draw:
  p_addr, p_addr
  Z, Z
  food, Z
  Z, p_addr
  p_col, p_col
  =-FOOD, p_col
  ret_plot + 2, ret_plot + 2
  =-ret_food, ret_plot + 2
  Z, Z, plot
ret_food:
  Z, Z, 0

; plot: mem[p_addr] = p_col
plot:
  pl_c, pl_c
  pl_c + 1, pl_c + 1
  Z, Z
  p_addr, Z
  Z, pl_c
  Z, pl_c + 1
pl_c:
  0, 0
  pl_w + 1, pl_w + 1
  Z, Z
  p_addr, Z
  Z, pl_w + 1
  T3, T3
  p_col, T3
pl_w:
  T3, 0
ret_plot:
  Z, Z, 0

; wait_frames: yields wf (>= 1) frames
wait_frames:
  =1, SYNC_VBLANK, wf_next
wf_next:
  =1, wf, ret_wait
  Z, Z, wait_frames
ret_wait:
  Z, Z, 0

; ============================================================================
Z:       .word 0
T:       .word 0
T2:      .word 0
T3:      .word 0
ptr:     .word 0
cnt:     .word 0
p_addr:  .word 0
p_col:   .word 0
head:    .word 0
tail:    .word 0
new:     .word 0
v:       .word 0
key:     .word 0
dir:     .word 0
turn_first:    .word 0
turn_second:   .word 0
turn_count:    .word 0
previous_dir:  .word 0
held:             .fill 4, 0
arrow_registers:  .word IN_UP, IN_DOWN, IN_LEFT, IN_RIGHT
arrow_directions: .word -32, 32, -1, 1
score:   .word 0
speed:   .word 0
timer:   .word 0
started: .word 0
food:    .word 0
r:       .word 0
slot:    .word 0
pi:      .word 0
flashes: .word 0
wf:      .word 0
head_i:  .word 0
tail_i:  .word 0
ring:    .fill 256, 0
