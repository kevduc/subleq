; @title: Breakout
; @icon: 89B-0A0-CCC
; @desc: Classic brick breaker with music. Left/Right move the paddle; Space serves the ball.
; ============================================================================
; SUBLEQ BREAKOUT (Pure Single-Instruction Computer Edition)
; ============================================================================
; Display: 32x32 16-color retro grid mapped at VRAM .. VRAM+1023
; Controls:
;   Left  (ArrowLeft / A) -> MMIO IN_LEFT
;   Right (ArrowRight / D) -> MMIO IN_RIGHT
;   Serve / Restart (Space)     -> MMIO IN_ACTION (the ball rests on the paddle until served)
;   Cheat: while the ball waits on the paddle, press Left Right Left Right Up Up,
;          then Space: a bot steers the paddle until you press any key
;
; Every single operation in this game — loops, paddle input, 2D physics,
; self-modifying VRAM pointers, brick alignment, lives, and score HUD —
; executes using ONLY the 3-word SUBLEQ instruction:
;   mem[B] = mem[B] - mem[A]; if (mem[B] <= 0) goto C
; An operand like =-1 reads -1 from the assembler's literal pool.
; Subtracting that value adds one to the destination.
; ============================================================================

init_game:
  bot, bot                   ; a new game starts without the cheat
  cheat_idx, cheat_idx
  ; music: start song_intro
  music_ptr, music_ptr
  =-song_intro, music_ptr
  music_left, music_left
  =-1, music_left
  ; --- 1. Clear entire 32x32 VRAM (1024 words) ---
  ptr, ptr
  =-VRAM, ptr                ; ptr = VRAM
  count, count
  =-1024, count              ; count = 1024

clear_vram_loop:
  clr_vram_op, clr_vram_op
  clr_vram_op + 1, clr_vram_op + 1
  Z, Z
  ptr, Z
  Z, clr_vram_op
  Z, clr_vram_op + 1
clr_vram_op:
  0, 0                       ; mem[ptr] = 0
  =-1, ptr                   ; ptr += 1
  =1, count, clear_vram_done
  Z, Z, clear_vram_loop
clear_vram_done:

  ; --- 2. Draw solid top border wall on Row 1 (y = 1, color 6 Silver) ---
  ptr, ptr
  =-(VRAM + 32), ptr         ; ptr = VRAM + 32
  count, count
  =-32, count                ; 32 columns

draw_wall_loop:
  wall_op + 1, wall_op + 1
  Z, Z
  ptr, Z
  Z, wall_op + 1
wall_op:
  =-6, 0                     ; mem[ptr] = 6
  =-1, ptr
  =1, count, draw_wall_done
  Z, Z, draw_wall_loop
draw_wall_done:

  ; --- 3. Draw 4 rows x 8 bricks (32 bricks total, 4 pixels wide each) ---
  ; Row 3: Crimson (8) with Plum cap (2)
  ptr, ptr
  =-(VRAM + 96), ptr
  col_main, col_main
  =-8, col_main
  col_cap, col_cap
  =-2, col_cap
  ret_brick_row + 2, ret_brick_row + 2
  =-after_r3, ret_brick_row + 2
  Z, Z, draw_brick_row
after_r3:
  wf_cnt, wf_cnt
  =-4, wf_cnt
  ret_wait + 2, ret_wait + 2
  =-after_r3_wait, ret_wait + 2
  Z, Z, wait_frames
after_r3_wait:

  ; Row 4: Amber Orange (9) with Umber cap (4)
  ptr, ptr
  =-(VRAM + 128), ptr
  col_main, col_main
  =-9, col_main
  col_cap, col_cap
  =-4, col_cap
  ret_brick_row + 2, ret_brick_row + 2
  =-after_r4, ret_brick_row + 2
  Z, Z, draw_brick_row
after_r4:
  wf_cnt, wf_cnt
  =-4, wf_cnt
  ret_wait + 2, ret_wait + 2
  =-after_r4_wait, ret_wait + 2
  Z, Z, wait_frames
after_r4_wait:

  ; Row 5: Solar Yellow (10) with Amber cap (9)
  ptr, ptr
  =-(VRAM + 160), ptr
  col_main, col_main
  =-10, col_main
  col_cap, col_cap
  =-9, col_cap
  ret_brick_row + 2, ret_brick_row + 2
  =-after_r5, ret_brick_row + 2
  Z, Z, draw_brick_row
after_r5:
  wf_cnt, wf_cnt
  =-4, wf_cnt
  ret_wait + 2, ret_wait + 2
  =-after_r5_wait, ret_wait + 2
  Z, Z, wait_frames
after_r5_wait:

  ; Row 6: Neon Lime (11) with Emerald cap (3)
  ptr, ptr
  =-(VRAM + 192), ptr
  col_main, col_main
  =-11, col_main
  col_cap, col_cap
  =-3, col_cap
  ret_brick_row + 2, ret_brick_row + 2
  =-after_r6, ret_brick_row + 2
  Z, Z, draw_brick_row
after_r6:
  wf_cnt, wf_cnt
  =-4, wf_cnt
  ret_wait + 2, ret_wait + 2
  =-after_r6_wait, ret_wait + 2
  Z, Z, wait_frames
after_r6_wait:

  ; --- 4. Initialize Game State ---
  bricks_left, bricks_left
  =-32, bricks_left        ; 32 bricks

  lives, lives
  =-3, lives               ; 3 lives

  score_x, score_x
  =-4, score_x               ; HUD score bar starts at x = 4 on Row 0

  ; Draw best-score shadow pips (Slate 5) on Row 0 for x = 4 .. best_x - 1.
  ; best_x lives in RAM, so it survives game restarts until a full CPU reset.
  ptr, ptr
  =-VRAM, ptr
  =-4, ptr                   ; ptr = VRAM + 4
  count, count
  Z, Z
  best_x, Z
  Z, count                   ; count = best_x
  =4, count, best_done       ; count = best_x - 4; nothing to draw if <= 0
best_loop:
  bs_op + 1, bs_op + 1
  Z, Z
  ptr, Z
  Z, bs_op + 1
bs_op:
  =-5, 0            ; mem[ptr] = 1 (cell was cleared above)
  =-1, ptr
  =1, count, best_done
  Z, Z, best_loop
best_done:

  ; Draw 3 Crimson life pips packed at (0,0), (1,0), (2,0)
  =-8, VRAM + 0
  =-8, VRAM + 1
  =-8, VRAM + 2

  ; Center paddle at x = 13 (width 6 -> 13..18)
  paddle_x, paddle_x
  =-13, paddle_x

  ; Spawn ball moving up-right from above paddle
  ball_x, ball_x
  =-15, ball_x
  ball_y, ball_y
  =-27, ball_y
  ball_dx, ball_dx
  =-1, ball_dx           ; +1
  ball_dy, ball_dy
  =1, ball_dy               ; -1
  ball_tick, ball_tick

  ; Start: show the paddle; the ball rests on it until Action serves it
  ret_paddle + 2, ret_paddle + 2
  =-after_start_paddle, ret_paddle + 2
  Z, Z, show_paddle
after_start_paddle:
  stuck, stuck
  =-1, stuck
  Z, Z, frame_loop

; ----------------------------------------------------------------------------
; Subroutine: draw_brick_row
; Draws 8 bricks starting at `ptr`; each brick is [col_main, col_main, col_main, col_cap]
; ----------------------------------------------------------------------------
draw_brick_row:
  count, count
  =-8, count               ; 8 bricks per row
  neg_c_main, neg_c_main
  col_main, neg_c_main       ; neg_c_main = -col_main
  neg_c_cap, neg_c_cap
  col_cap, neg_c_cap         ; neg_c_cap = -col_cap

brick_row_loop:
  ; Pixel 0
  br_p0 + 1, br_p0 + 1
  Z, Z
  ptr, Z
  Z, br_p0 + 1
br_p0:
  neg_c_main, 0
  =-1, ptr

  ; Pixel 1
  br_p1 + 1, br_p1 + 1
  Z, Z
  ptr, Z
  Z, br_p1 + 1
br_p1:
  neg_c_main, 0
  =-1, ptr

  ; Pixel 2
  br_p2 + 1, br_p2 + 1
  Z, Z
  ptr, Z
  Z, br_p2 + 1
br_p2:
  neg_c_main, 0
  =-1, ptr

  ; Pixel 3 (accent cap)
  br_p3 + 1, br_p3 + 1
  Z, Z
  ptr, Z
  Z, br_p3 + 1
br_p3:
  neg_c_cap, 0
  =-1, ptr

  =1, count, ret_brick_row
  Z, Z, brick_row_loop
ret_brick_row:
  Z, Z, 0

; ============================================================================
; MAIN 60Hz GAME LOOP
; ============================================================================
frame_loop:
  ret_music + 2, ret_music + 2
  =-after_music_frame, ret_music + 2
  Z, Z, music_tick
after_music_frame:
  ; --- 1. Erase ball at current (ball_x, ball_y) ---
  plot_x, plot_x
  Z, Z
  ball_x, Z
  Z, plot_x
  plot_y, plot_y
  Z, Z
  ball_y, Z
  Z, plot_y
  plot_c, plot_c             ; color 0 (erase)
  ret_plot + 2, ret_plot + 2
  =-after_erase_ball, ret_plot + 2
  Z, Z, plot_pixel
after_erase_ball:

  ; --- 2. Handle Paddle Input ---
  ; Bot mode (cheat): steer the paddle so its centre (paddle_x + 2) follows the ball
  T1, T1
  Z, Z
  bot, Z
  Z, T1
  =0, T1, manual_input
  =1, T1, bot_steer
  bot, bot                   ; state 2: keyboard or arcade takeover requested
  Z, Z, manual_input
bot_steer:
  T1, T1
  Z, Z
  ball_x, Z
  Z, T1
  =2, T1
  paddle_x, T1               ; T1 = ball_x - 2 - paddle_x
  =0, T1, bot_not_right
  Z, Z, do_move_right
bot_not_right:
  =-1, T1, do_move_left      ; T1 + 1 <= 0 -> ball is to the left
  Z, Z, draw_paddle_row
manual_input:
  ; Check IN_LEFT >= 1: (1 - IN_LEFT <= 0 => branches to do_move_left)
  T1, T1
  =-1, T1
  IN_LEFT, T1, do_move_left
  Z, Z, check_right_input
do_move_left:
  ; Move paddle left if paddle_x > 0 (skip if paddle_x <= 0)
  T1, T1
  Z, Z
  paddle_x, Z
  Z, T1, check_right_input   ; if paddle_x <= 0, skip
  =1, paddle_x

check_right_input:
  T1, T1
  =-1, T1
  IN_RIGHT, T1, do_move_right
  Z, Z, draw_paddle_row
do_move_right:
  ; Move paddle right if paddle_x < 26 (skip if paddle_x >= 26)
  T1, T1
  =-26, T1                 ; T1 = 26
  paddle_x, T1, draw_paddle_row ; if 26 - paddle_x <= 0 (paddle_x >= 26), skip
  =-1, paddle_x          ; paddle_x += 1

  ; --- 3. Render Paddle on Row 29 ---
draw_paddle_row:
  ; Clear all 32 cells of Row 29
  ptr, ptr
  =-(VRAM + 928), ptr
  count, count
  =-32, count
clr_pad_loop:
  cp_op, cp_op
  cp_op + 1, cp_op + 1
  Z, Z
  ptr, Z
  Z, cp_op
  Z, cp_op + 1
cp_op:
  0, 0
  =-1, ptr
  =1, count, clr_pad_done
  Z, Z, clr_pad_loop
clr_pad_done:

  ; Draw 6-pixel paddle [7, 12, 12, 12, 12, 7] at VRAM + 928 + paddle_x
  ptr, ptr
  =-(VRAM + 928), ptr
  Z, Z
  paddle_x, Z
  Z, ptr                     ; ptr = VRAM + 928 + paddle_x

  ; Left tip (White 7)
  pd0 + 1, pd0 + 1
  Z, Z
  ptr, Z
  Z, pd0 + 1
pd0:
  =-7, 0
  =-1, ptr

  ; 4 Cyan body pixels (color 12)
  count, count
  =-4, count
pd_mid_loop:
  pdm + 1, pdm + 1
  Z, Z
  ptr, Z
  Z, pdm + 1
pdm:
  =-12, 0
  =-1, ptr
  =1, count, pd_mid_done
  Z, Z, pd_mid_loop
pd_mid_done:

  ; Right tip (White 7)
  pd5 + 1, pd5 + 1
  Z, Z
  ptr, Z
  Z, pd5 + 1
pd5:
  =-7, 0

  ; --- 4. Serve: the ball rides on the paddle until a fresh Action press ---
  T1, T1
  Z, Z
  stuck, Z
  Z, T1
  =0, T1, not_stuck          ; stuck <= 0 -> ball in play
  ball_x, ball_x
  Z, Z
  paddle_x, Z
  Z, ball_x
  =-2, ball_x                ; ball_x = paddle_x + 2
  ball_y, ball_y
  =-28, ball_y               ; just above the paddle

  ; bot mode serves by itself
  T1, T1
  Z, Z
  bot, Z
  Z, T1
  =0, T1, cheat_track
  Z, Z, do_serve

  ; --- Cheat code while waiting to serve: Left Right Left Right Up Up, then Space ---
cheat_track:
  ; cur_dir = 1 left, 2 right, 3 up, 4 down, 0 none
  cur_dir, cur_dir
  T1, T1
  =-1, T1
  IN_LEFT, T1, cd_left
  T1, T1
  =-1, T1
  IN_RIGHT, T1, cd_right
  T1, T1
  =-1, T1
  IN_UP, T1, cd_up
  T1, T1
  =-1, T1
  IN_DOWN, T1, cd_down
  Z, Z, cd_have
cd_left:
  =-1, cur_dir
  Z, Z, cd_have
cd_right:
  =-2, cur_dir
  Z, Z, cd_have
cd_up:
  =-3, cur_dir
  Z, Z, cd_have
cd_down:
  =-4, cur_dir
cd_have:
  ; only a fresh press counts: cur_dir > 0 and cur_dir != prev_dir
  T1, T1
  Z, Z
  cur_dir, Z
  Z, T1
  =0, T1, cd_store           ; nothing held
  prev_dir, T1, cd_le        ; cur - prev <= 0 ?
  Z, Z, cd_fresh
cd_le:
  T2, T2
  Z, Z
  prev_dir, Z
  Z, T2
  cur_dir, T2, cd_store      ; prev - cur <= 0 too -> same key still held
cd_fresh:
  ; expected = cheat_seq[cheat_idx]
  rd_cs, rd_cs
  =-cheat_seq, rd_cs
  Z, Z
  cheat_idx, Z
  Z, rd_cs
  T1, T1
rd_cs:
  0, T1                      ; T1 = -expected
  cd_e, cd_e
  T1, cd_e                   ; cd_e = expected
  ; equal iff cur - expected <= 0 and expected - cur <= 0
  T1, T1
  Z, Z
  cur_dir, Z
  Z, T1                      ; T1 = cur
  cd_e, T1, cd_le2           ; cur - expected <= 0 ?
  Z, Z, cd_miss
cd_le2:
  T2, T2
  Z, Z
  cd_e, Z
  Z, T2                      ; T2 = expected
  cur_dir, T2, cd_match      ; expected - cur <= 0 -> equal
cd_miss:
  ; wrong key: start over (a Left may already begin the code again)
  cheat_idx, cheat_idx
  T1, T1
  Z, Z
  cur_dir, Z
  Z, T1
  =1, T1, cd_restart         ; cur - 1 <= 0 -> it was Left
  Z, Z, cd_store
cd_restart:
  =-1, cheat_idx
  Z, Z, cd_store
cd_match:
  =-1, cheat_idx
cd_store:
  prev_dir, prev_dir
  Z, Z
  cur_dir, Z
  Z, prev_dir

  T1, T1
  =-1, T1
  IN_ACTION, T1, serve_pressed ; 1 - IN_ACTION <= 0 -> Action held
  Z, Z, draw_ball_and_sync
serve_pressed:
  T1, T1
  Z, Z
  act_prev, Z
  Z, T1
  =0, T1, check_cheat        ; held now but not last frame -> serve
  Z, Z, draw_ball_and_sync
check_cheat:
  T1, T1
  =-6, T1
  cheat_idx, T1, cheat_on    ; 6 - cheat_idx <= 0 -> the whole code was entered
  cheat_idx, cheat_idx
  Z, Z, do_serve
cheat_on:
  bot, bot
  =-1, bot                   ; the paddle plays by itself until takeover
  cheat_idx, cheat_idx
  SND2_NOTE, SND2_NOTE
  =-76, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-10, SND2_VOL
  SND2_LEN, SND2_LEN
  =-14, SND2_LEN
do_serve:
  ; sound: rising "pew" as the ball leaves the paddle
  SND1_NOTE, SND1_NOTE
  =-59, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-9, SND1_VOL
  SND1_LEN, SND1_LEN
  =-5, SND1_LEN
  stuck, stuck
  ball_dy, ball_dy
  =1, ball_dy                ; up
  ball_dx, ball_dx
  =-1, ball_dx               ; right
  ball_tick, ball_tick
  Z, Z, draw_ball_and_sync

not_stuck:
  ; --- 5. Ball Speed Divider (moves every 2 frames so paddle is faster!) ---
  =-1, ball_tick         ; ball_tick += 1
  T1, T1
  =-2, T1                  ; T1 = 2
  ball_tick, T1, do_ball_step ; if ball_tick >= 2, step ball!
  Z, Z, draw_ball_and_sync

do_ball_step:
  ball_tick, ball_tick       ; reset ball_tick = 0

  ; --- 5. Horizontal Ball Movement & Wall Bounce ---
  cand_x, cand_x
  Z, Z
  ball_x, Z
  Z, cand_x
  Z, Z
  ball_dx, Z
  Z, cand_x                  ; cand_x = ball_x + ball_dx

  ; Check left wall: cand_x <= -1
  T1, T1
  Z, Z
  cand_x, Z
  Z, T1                      ; T1 = cand_x
  =-1, T1, bounce_wall_x ; cand_x - (-1) <= 0  =>  cand_x <= -1

  ; Check right wall: cand_x >= 32
  T1, T1
  =-32, T1                 ; T1 = 32
  cand_x, T1, bounce_wall_x  ; 32 - cand_x <= 0  =>  cand_x >= 32
  Z, Z, commit_x

bounce_wall_x:
  ; sound: wall tick (F4)
  SND1_NOTE, SND1_NOTE
  =-45, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-5, SND1_VOL
  SND1_LEN, SND1_LEN
  =-2, SND1_LEN
  ; Negate ball_dx: ball_dx = -ball_dx
  T1, T1
  ball_dx, T1                ; T1 = -ball_dx
  ball_dx, ball_dx
  Z, Z
  T1, Z
  Z, ball_dx
  ; Recompute cand_x = ball_x + ball_dx
  cand_x, cand_x
  Z, Z
  ball_x, Z
  Z, cand_x
  Z, Z
  ball_dx, Z
  Z, cand_x

commit_x:
  ; Check side-hit against brick at (cand_x, ball_y) if ball_y in 3..6
  T1, T1
  =-3, T1
  ball_y, T1, check_side_upper ; ball_y >= 3
  Z, Z, apply_cand_x
check_side_upper:
  T1, T1
  Z, Z
  ball_y, Z
  Z, T1
  =6, T1, probe_side_brick  ; ball_y <= 6
  Z, Z, apply_cand_x

probe_side_brick:
  plot_x, plot_x
  Z, Z
  cand_x, Z
  Z, plot_x
  plot_y, plot_y
  Z, Z
  ball_y, Z
  Z, plot_y
  ret_peek + 2, ret_peek + 2
  =-after_peek_side, ret_peek + 2
  Z, Z, peek_pixel
after_peek_side:
  ; If peek_val <= 0, empty space -> apply cand_x
  T1, T1
  Z, Z
  peek_val, Z
  Z, T1, apply_cand_x        ; peek_val <= 0 -> no brick

  ; Side brick hit! Destroy brick at (cand_x, ball_y) and negate ball_dx
  hit_x, hit_x
  Z, Z
  cand_x, Z
  Z, hit_x
  hit_y, hit_y
  Z, Z
  ball_y, Z
  Z, hit_y
  ret_destroy + 2, ret_destroy + 2
  =-after_destroy_side, ret_destroy + 2
  Z, Z, destroy_brick_at
after_destroy_side:
  ; Negate ball_dx
  T1, T1
  ball_dx, T1
  ball_dx, ball_dx
  Z, Z
  T1, Z
  Z, ball_dx
  Z, Z, step_vertical

apply_cand_x:
  ball_x, ball_x
  Z, Z
  cand_x, Z
  Z, ball_x

  ; --- 6. Vertical Ball Movement, Ceiling, Paddle & Brick Collisions ---
step_vertical:
  cand_y, cand_y
  Z, Z
  ball_y, Z
  Z, cand_y
  Z, Z
  ball_dy, Z
  Z, cand_y                  ; cand_y = ball_y + ball_dy

  ; Check top border wall at Row 1: cand_y <= 1
  T1, T1
  Z, Z
  cand_y, Z
  Z, T1
  =1, T1, bounce_ceiling    ; cand_y - 1 <= 0  =>  cand_y <= 1
  Z, Z, check_paddle_hit

bounce_ceiling:
  ; sound: ceiling tick (F4)
  SND1_NOTE, SND1_NOTE
  =-45, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-5, SND1_VOL
  SND1_LEN, SND1_LEN
  =-2, SND1_LEN
  ball_dy, ball_dy
  =-1, ball_dy           ; ball_dy = +1 (downward)
  cand_y, cand_y
  =-2, cand_y              ; cand_y = 2
  Z, Z, apply_cand_y

check_paddle_hit:
  ; Only check paddle when moving down and cand_y == 29
  T1, T1
  =-29, T1
  cand_y, T1, maybe_row_29   ; cand_y >= 29
  Z, Z, check_vert_brick
maybe_row_29:
  T1, T1
  Z, Z
  cand_y, Z
  Z, T1
  =29, T1, test_paddle_x  ; cand_y <= 29 -> cand_y == 29!
  Z, Z, check_bottom_miss

test_paddle_x:
  ; Check ball_x >= paddle_x
  T1, T1
  Z, Z
  paddle_x, Z
  Z, T1                      ; T1 = paddle_x
  ball_x, T1, pad_ge_left    ; paddle_x - ball_x <= 0  =>  ball_x >= paddle_x
  Z, Z, apply_cand_y         ; missed left of paddle

pad_ge_left:
  ; Compute offset = ball_x - paddle_x; hit if offset <= 5
  pad_off, pad_off
  Z, Z
  ball_x, Z
  Z, pad_off
  paddle_x, pad_off          ; pad_off = ball_x - paddle_x
  T1, T1
  Z, Z
  pad_off, Z
  Z, T1
  =5, T1, paddle_bounced   ; pad_off <= 5 -> HIT PADDLE!
  Z, Z, apply_cand_y         ; missed right of paddle

paddle_bounced:
  ; sound: paddle bonk (C5)
  SND0_NOTE, SND0_NOTE
  =-52, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-10, SND0_VOL
  SND0_LEN, SND0_LEN
  =-3, SND0_LEN
  ball_dy, ball_dy
  =1, ball_dy               ; ball_dy = -1 (upward)
  cand_y, cand_y
  =-28, cand_y             ; place ball right above paddle

  ; Angle control: left edge (pad_off <= 1) -> dx = -1; right edge (pad_off >= 4) -> dx = +1
  T1, T1
  Z, Z
  pad_off, Z
  Z, T1
  =1, T1, angle_left

  T1, T1
  =-4, T1
  pad_off, T1, angle_right
  Z, Z, apply_cand_y

angle_left:
  ball_dx, ball_dx
  =1, ball_dx               ; dx = -1
  Z, Z, apply_cand_y

angle_right:
  ball_dx, ball_dx
  =-1, ball_dx           ; dx = +1
  Z, Z, apply_cand_y

  ; --- 7. Vertical Brick Collision (cand_y in 3..6) ---
check_vert_brick:
  T1, T1
  =-3, T1
  cand_y, T1, vert_y_ge_3    ; cand_y >= 3
  Z, Z, apply_cand_y
vert_y_ge_3:
  T1, T1
  Z, Z
  cand_y, Z
  Z, T1
  =6, T1, probe_vert_brick  ; cand_y <= 6
  Z, Z, apply_cand_y

probe_vert_brick:
  plot_x, plot_x
  Z, Z
  ball_x, Z
  Z, plot_x
  plot_y, plot_y
  Z, Z
  cand_y, Z
  Z, plot_y
  ret_peek + 2, ret_peek + 2
  =-after_peek_vert, ret_peek + 2
  Z, Z, peek_pixel
after_peek_vert:
  T1, T1
  Z, Z
  peek_val, Z
  Z, T1, apply_cand_y        ; peek_val <= 0 -> no brick

  ; Hit brick at (ball_x, cand_y)!
  hit_x, hit_x
  Z, Z
  ball_x, Z
  Z, hit_x
  hit_y, hit_y
  Z, Z
  cand_y, Z
  Z, hit_y
  ret_destroy + 2, ret_destroy + 2
  =-after_destroy_vert, ret_destroy + 2
  Z, Z, destroy_brick_at
after_destroy_vert:
  ; Negate ball_dy
  T1, T1
  ball_dy, T1
  ball_dy, ball_dy
  Z, Z
  T1, Z
  Z, ball_dy

  ; Check if all 32 bricks are cleared!
  T1, T1
  Z, Z
  bricks_left, Z
  Z, T1, win_screen          ; bricks_left <= 0 -> WIN!
  Z, Z, draw_ball_and_sync

  ; --- 8. Bottom Miss Check (cand_y >= 31) ---
check_bottom_miss:
  T1, T1
  =-31, T1
  cand_y, T1, ball_missed    ; cand_y >= 31
  Z, Z, apply_cand_y

ball_missed:
  ; Lose one life and erase corresponding HUD life pip
  T1, T1
  =-3, T1
  lives, T1, erase_life_3    ; lives >= 3
  T1, T1
  =-2, T1
  lives, T1, erase_life_2    ; lives >= 2
  VRAM + 0, VRAM + 0
  Z, Z, after_life_pip
erase_life_3:
  VRAM + 2, VRAM + 2
  Z, Z, after_life_pip
erase_life_2:
  VRAM + 1, VRAM + 1

after_life_pip:
  ; sound: life lost: low buzz (C3)
  SND2_NOTE, SND2_NOTE
  =-28, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-12, SND2_VOL
  SND2_LEN, SND2_LEN
  =-24, SND2_LEN
  ; Death animation: paddle flashes crimson 3 times
  anim_i, anim_i
  =-3, anim_i
death_flash_loop:
  ret_flash_on + 2, ret_flash_on + 2
  =-after_flash_on, ret_flash_on + 2
  Z, Z, flash_paddle_on
after_flash_on:
  wf_cnt, wf_cnt
  =-6, wf_cnt
  ret_wait + 2, ret_wait + 2
  =-after_flash_on_wait, ret_wait + 2
  Z, Z, wait_frames
after_flash_on_wait:
  ret_flash_off + 2, ret_flash_off + 2
  =-after_flash_off, ret_flash_off + 2
  Z, Z, flash_paddle_off
after_flash_off:
  wf_cnt, wf_cnt
  =-6, wf_cnt
  ret_wait + 2, ret_wait + 2
  =-after_flash_off_wait, ret_wait + 2
  Z, Z, wait_frames
after_flash_off_wait:
  =1, anim_i, death_flash_done
  Z, Z, death_flash_loop
death_flash_done:
  =1, lives, game_over_screen ; if lives <= 0 -> game over!

  ; Respawn ball above paddle
  ball_x, ball_x
  Z, Z
  paddle_x, Z
  Z, ball_x
  =-2, ball_x              ; ball_x = paddle_x + 2
  ball_y, ball_y
  =-27, ball_y
  ball_dy, ball_dy
  =1, ball_dy               ; ball_dy = -1
  ret_paddle + 2, ret_paddle + 2
  =-after_respawn_paddle, ret_paddle + 2
  Z, Z, show_paddle
after_respawn_paddle:
  ; music: start song_ready
  music_ptr, music_ptr
  =-song_ready, music_ptr
  music_left, music_left
  =-1, music_left
  stuck, stuck
  =-1, stuck
  Z, Z, draw_ball_and_sync

apply_cand_y:
  ball_y, ball_y
  Z, Z
  cand_y, Z
  Z, ball_y

  ; --- 9. Draw Ball (Solar Yellow 10) & VBlank Sync ---
draw_ball_and_sync:
  ; every frame: all bricks gone (side or vertical hit) -> win
  T1, T1
  Z, Z
  bricks_left, Z
  Z, T1
  =0, T1, win_screen
  plot_x, plot_x
  Z, Z
  ball_x, Z
  Z, plot_x
  plot_y, plot_y
  Z, Z
  ball_y, Z
  Z, plot_y
  plot_c, plot_c
  =-10, plot_c             ; Solar Yellow ball
  ret_plot + 2, ret_plot + 2
  =-after_draw_ball, ret_plot + 2
  Z, Z, plot_pixel
after_draw_ball:
  act_prev, act_prev
  Z, Z
  IN_ACTION, Z
  Z, act_prev
  ; Single SUBLEQ instruction yields until 60Hz VBlank AND jumps to frame_loop!
  =1, SYNC_VBLANK, frame_loop

; ============================================================================
; WIN / GAME OVER STATES (Press Space/Action or Left/Right after pause)
; The score on Row 0 is left intact; the banner is painted on Row 31.
; ============================================================================
win_screen:
  ; a win always ends with the full score bar (x = 4..31) in cyan
  fs_ptr, fs_ptr
  =-(VRAM + 4), fs_ptr
  fs_len, fs_len
  =-28, fs_len
  fs_neg_col, fs_neg_col
  =12, fs_neg_col
  ret_fill + 2, ret_fill + 2
  =-win_bar_done, ret_fill + 2
  Z, Z, fill_span
win_bar_done:
  score_x, score_x
  =-32, score_x              ; best score = a full bar
  ; music: start song_win
  music_ptr, music_ptr
  =-song_win, music_ptr
  music_left, music_left
  =-1, music_left
  msg_ptr, msg_ptr
  =-msg_youwin, msg_ptr
  neg_banner, neg_banner
  =10, neg_banner            ; Solar Yellow text
  neg_text_alt, neg_text_alt
  =7, neg_text_alt           ; blinks to white
  neg_curtain, neg_curtain
  =3, neg_curtain         ; Emerald curtain
  Z, Z, end_round
game_over_screen:
  ; music: start song_gameover
  music_ptr, music_ptr
  =-song_gameover, music_ptr
  music_left, music_left
  =-1, music_left
  msg_ptr, msg_ptr
  =-msg_gameover, msg_ptr
  neg_banner, neg_banner
  =7, neg_banner             ; Phosphor White text
  neg_text_alt, neg_text_alt
  =8, neg_text_alt           ; blinks to crimson
  neg_curtain, neg_curtain
  =2, neg_curtain           ; Plum curtain

end_round:
  ; best_x = max(best_x, score_x)
  T1, T1
  Z, Z
  score_x, Z
  Z, T1                      ; T1 = score_x
  best_x, T1, curtain_init   ; score_x - best_x <= 0 -> keep best
  best_x, best_x
  Z, Z
  score_x, Z
  Z, best_x                  ; new best!

curtain_init:
  ; Curtain rises from Row 31 to Row 2, one row per frame (score Row 0 stays visible)
  cur_ptr, cur_ptr
  =-(VRAM + 992), cur_ptr
  anim_i, anim_i
  =-30, anim_i
curtain_loop:
  fs_ptr, fs_ptr
  Z, Z
  cur_ptr, Z
  Z, fs_ptr
  fs_len, fs_len
  =-32, fs_len
  fs_neg_col, fs_neg_col
  Z, Z
  neg_curtain, Z
  Z, fs_neg_col
  ret_fill + 2, ret_fill + 2
  =-after_curtain_row, ret_fill + 2
  Z, Z, fill_span
after_curtain_row:
  wf_cnt, wf_cnt
  =-1, wf_cnt
  ret_wait + 2, ret_wait + 2
  =-after_curtain_wait, ret_wait + 2
  Z, Z, wait_frames
after_curtain_wait:
  =32, cur_ptr            ; next row up
  =1, anim_i, curtain_done
  Z, Z, curtain_loop
curtain_done:

  ; Two-line message (GAME OVER / YOU WIN) blinks 3 times, then stays lit
  anim_i, anim_i
  =-3, anim_i
msg_loop:
  msg_negcol, msg_negcol
  Z, Z
  neg_banner, Z
  Z, msg_negcol
  ret_message + 2, ret_message + 2
  =-after_msg_on, ret_message + 2
  Z, Z, draw_message
after_msg_on:
  wf_cnt, wf_cnt
  =-12, wf_cnt
  ret_wait + 2, ret_wait + 2
  =-after_msg_on_wait, ret_wait + 2
  Z, Z, wait_frames
after_msg_on_wait:
  msg_negcol, msg_negcol
  Z, Z
  neg_text_alt, Z
  Z, msg_negcol
  ret_message + 2, ret_message + 2
  =-after_msg_alt, ret_message + 2
  Z, Z, draw_message
after_msg_alt:
  wf_cnt, wf_cnt
  =-12, wf_cnt
  ret_wait + 2, ret_wait + 2
  =-after_msg_alt_wait, ret_wait + 2
  Z, Z, wait_frames
after_msg_alt_wait:
  =1, anim_i, msg_done
  Z, Z, msg_loop
msg_done:
  msg_negcol, msg_negcol
  Z, Z
  neg_banner, Z
  Z, msg_negcol
  ret_message + 2, ret_message + 2
  =-after_msg_final, ret_message + 2
  Z, Z, draw_message
after_msg_final:
  Z, Z, wait_restart_init

wait_restart_init:
  count, count
  =-30, count              ; 0.5s cooldown before input restarts

cooldown_loop:
  =1, count, wait_for_key
  ret_music + 2, ret_music + 2
  =-after_music_cool, ret_music + 2
  Z, Z, music_tick
after_music_cool:
  =1, SYNC_VBLANK, cooldown_loop

wait_for_key:
  T1, T1
  =-1, T1
  IN_ACTION, T1, init_game
  T1, T1
  =-1, T1
  IN_LEFT, T1, init_game
  T1, T1
  =-1, T1
  IN_RIGHT, T1, init_game
  ret_music + 2, ret_music + 2
  =-after_music_key, ret_music + 2
  Z, Z, music_tick
after_music_key:
  =1, SYNC_VBLANK, wait_for_key

; ============================================================================
; SUBROUTINE: destroy_brick_at (aligns hit_x to 4-pixel boundary & clears 4px)
; ============================================================================
destroy_brick_at:
  ; sound: brick break blip (E6)
  SND0_NOTE, SND0_NOTE
  =-64, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-10, SND0_VOL
  SND0_LEN, SND0_LEN
  =-4, SND0_LEN
  ; Align hit_x down to multiple of 4: aligned_x = (hit_x / 4) * 4
  aligned_x, aligned_x
  rem_x, rem_x
  Z, Z
  hit_x, Z
  Z, rem_x

align4_loop:
  T1, T1
  =-4, T1                  ; T1 = 4
  rem_x, T1, align4_step     ; if rem_x >= 4, subtract 4
  Z, Z, align4_done
align4_step:
  =4, rem_x
  =-4, aligned_x
  Z, Z, align4_loop
align4_done:

  ; Compute VRAM address = VRAM + hit_y * 32 + aligned_x
  ptr, ptr
  Z, Z
  hit_y, Z
  Z, ptr
  ; ptr *= 32 (5 doublings)
  Z, Z
  ptr, Z
  Z, ptr
  Z, Z
  ptr, Z
  Z, ptr
  Z, Z
  ptr, Z
  Z, ptr
  Z, Z
  ptr, Z
  Z, ptr
  Z, Z
  ptr, Z
  Z, ptr
  ; + aligned_x + VRAM
  Z, Z
  aligned_x, Z
  Z, ptr
  =-VRAM, ptr

  ; Clear 4 pixels of brick
  count, count
  =-4, count
clr_brick_loop:
  cb_op, cb_op
  cb_op + 1, cb_op + 1
  Z, Z
  ptr, Z
  Z, cb_op
  Z, cb_op + 1
cb_op:
  0, 0
  =-1, ptr
  =1, count, clr_brick_done
  Z, Z, clr_brick_loop
clr_brick_done:

  ; Decrement bricks_left and draw a Cyan score pip on Row 0
  =1, bricks_left
  T1, T1
  =-32, T1
  score_x, T1, skip_score_pip ; 32 - score_x <= 0 -> past the last cell (x = 31)
  sp_clr, sp_clr
  sp_clr + 1, sp_clr + 1
  Z, Z
  score_x, Z
  Z, sp_clr
  Z, sp_clr + 1
  =-VRAM, sp_clr
  =-VRAM, sp_clr + 1
sp_clr:
  0, 0                       ; clear cell (may hold a best-score shadow pip)
  sp_op + 1, sp_op + 1
  Z, Z
  score_x, Z
  Z, sp_op + 1
  =-VRAM, sp_op + 1
sp_op:
  =-12, 0
  =-1, score_x
skip_score_pip:
ret_destroy:
  Z, Z, 0

; ============================================================================
; SUBROUTINE: plot_pixel (mem[VRAM + plot_y * 32 + plot_x] = plot_c)
; ============================================================================
plot_pixel:
  v_addr, v_addr
  Z, Z
  plot_y, Z
  Z, v_addr
  ; v_addr *= 32
  Z, Z
  v_addr, Z
  Z, v_addr
  Z, Z
  v_addr, Z
  Z, v_addr
  Z, Z
  v_addr, Z
  Z, v_addr
  Z, Z
  v_addr, Z
  Z, v_addr
  Z, Z
  v_addr, Z
  Z, v_addr
  ; + plot_x + VRAM
  Z, Z
  plot_x, Z
  Z, v_addr
  =-VRAM, v_addr

  ; Clear target cell first
  pp_clr, pp_clr
  pp_clr + 1, pp_clr + 1
  Z, Z
  v_addr, Z
  Z, pp_clr
  Z, pp_clr + 1
pp_clr:
  0, 0

  ; Write plot_c
  pp_wr + 1, pp_wr + 1
  Z, Z
  v_addr, Z
  Z, pp_wr + 1
  T1, T1
  plot_c, T1                 ; T1 = -plot_c
pp_wr:
  T1, 0
ret_plot:
  Z, Z, 0

; ============================================================================
; SUBROUTINE: peek_pixel (peek_val = mem[VRAM + plot_y * 32 + plot_x])
; ============================================================================
peek_pixel:
  v_addr, v_addr
  Z, Z
  plot_y, Z
  Z, v_addr
  ; v_addr *= 32
  Z, Z
  v_addr, Z
  Z, v_addr
  Z, Z
  v_addr, Z
  Z, v_addr
  Z, Z
  v_addr, Z
  Z, v_addr
  Z, Z
  v_addr, Z
  Z, v_addr
  Z, Z
  v_addr, Z
  Z, v_addr
  ; + plot_x + VRAM
  Z, Z
  plot_x, Z
  Z, v_addr
  =-VRAM, v_addr

  peek_val, peek_val
  pk_rd, pk_rd
  Z, Z
  v_addr, Z
  Z, pk_rd
  T1, T1
pk_rd:
  0, T1                      ; T1 = -mem[v_addr]
  T1, peek_val               ; peek_val = mem[v_addr]
ret_peek:
  Z, Z, 0

; ============================================================================
; ANIMATION SUBROUTINES
; Each has one return slot (ret_* + 2) patched by the caller before jumping in.
; ============================================================================

; wait_frames: yields wf_cnt (>= 1) VBlank frames
wait_frames:
  ret_music + 2, ret_music + 2
  =-after_music_wait, ret_music + 2
  Z, Z, music_tick
after_music_wait:
  =1, SYNC_VBLANK, wf_next
wf_next:
  =1, wf_cnt, ret_wait
  Z, Z, wait_frames
ret_wait:
  Z, Z, 0

; fill_span: writes color -fs_neg_col into fs_len (>= 1) cells starting at fs_ptr
fill_span:
  fs_clr, fs_clr
  fs_clr + 1, fs_clr + 1
  Z, Z
  fs_ptr, Z
  Z, fs_clr
  Z, fs_clr + 1
fs_clr:
  0, 0
  fs_wr + 1, fs_wr + 1
  Z, Z
  fs_ptr, Z
  Z, fs_wr + 1
fs_wr:
  fs_neg_col, 0
  =-1, fs_ptr
  =1, fs_len, ret_fill
  Z, Z, fill_span
ret_fill:
  Z, Z, 0

; show_paddle: draws the paddle [7, 12, 12, 12, 12, 7] at paddle_x on Row 29
show_paddle:
  fs_ptr, fs_ptr
  =-(VRAM + 928), fs_ptr
  Z, Z
  paddle_x, Z
  Z, fs_ptr
  fs_len, fs_len
  =-6, fs_len
  fs_neg_col, fs_neg_col
  =7, fs_neg_col
  ret_fill + 2, ret_fill + 2
  =-after_sp_tips, ret_fill + 2
  Z, Z, fill_span
after_sp_tips:
  fs_ptr, fs_ptr
  =-(VRAM + 928), fs_ptr
  Z, Z
  paddle_x, Z
  Z, fs_ptr
  =-1, fs_ptr
  fs_len, fs_len
  =-4, fs_len
  fs_neg_col, fs_neg_col
  =12, fs_neg_col
  ret_fill + 2, ret_fill + 2
  =-after_sp_body, ret_fill + 2
  Z, Z, fill_span
after_sp_body:
ret_paddle:
  Z, Z, 0

; flash_paddle_on / flash_paddle_off: paddle span in Crimson / erased
flash_paddle_on:
  fs_ptr, fs_ptr
  =-(VRAM + 928), fs_ptr
  Z, Z
  paddle_x, Z
  Z, fs_ptr
  fs_len, fs_len
  =-6, fs_len
  fs_neg_col, fs_neg_col
  =8, fs_neg_col
  ret_fill + 2, ret_fill + 2
  =-after_fp_on, ret_fill + 2
  Z, Z, fill_span
after_fp_on:
ret_flash_on:
  Z, Z, 0

flash_paddle_off:
  fs_ptr, fs_ptr
  =-(VRAM + 928), fs_ptr
  Z, Z
  paddle_x, Z
  Z, fs_ptr
  fs_len, fs_len
  =-6, fs_len
  fs_neg_col, fs_neg_col
  ret_fill + 2, ret_fill + 2
  =-after_fp_off, ret_fill + 2
  Z, Z, fill_span
after_fp_off:
ret_flash_off:
  Z, Z, 0


; ============================================================================
; MUSIC PLAYER (called once per frame)
; A song is a list of (melody note, bass note, frames) records ending with frames = 0.
; Melody plays on SND2, bass on SND0; notes are piano keys (49 = A4, 0 = rest).
; ============================================================================
music_tick:
  T2, T2
  Z, Z
  music_ptr, Z
  Z, T2
  =0, T2, ret_music          ; no song playing
  =1, music_left, mt_load    ; current note still sounding? -> done for this frame
  Z, Z, ret_music
mt_load:
  rd_op_1, rd_op_1
  Z, Z
  music_ptr, Z
  Z, rd_op_1
  =-2, rd_op_1
  T3, T3
rd_op_1:
  0, T3
  mt_dur, mt_dur
  T3, mt_dur
  T2, T2
  Z, Z
  mt_dur, Z
  Z, T2
  =0, T2, mt_stop            ; frames = 0 -> end of song
  rd_op_2, rd_op_2
  Z, Z
  music_ptr, Z
  Z, rd_op_2
  T3, T3
rd_op_2:
  0, T3
  mt_note, mt_note
  T3, mt_note
  SND2_NOTE, SND2_NOTE
  Z, Z
  mt_note, Z
  Z, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-10, SND2_VOL
  SND2_LEN, SND2_LEN
  Z, Z
  mt_dur, Z
  Z, SND2_LEN
  =1, SND2_LEN               ; release one frame early: notes stay distinct
  rd_op_3, rd_op_3
  Z, Z
  music_ptr, Z
  Z, rd_op_3
  =-1, rd_op_3
  T3, T3
rd_op_3:
  0, T3
  mt_note, mt_note
  T3, mt_note
  SND0_NOTE, SND0_NOTE
  Z, Z
  mt_note, Z
  Z, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-7, SND0_VOL
  SND0_LEN, SND0_LEN
  Z, Z
  mt_dur, Z
  Z, SND0_LEN
  =1, SND0_LEN
  music_left, music_left
  Z, Z
  mt_dur, Z
  Z, music_left
  =-3, music_ptr             ; next record
  Z, Z, ret_music
mt_stop:
  music_ptr, music_ptr
ret_music:
  Z, Z, 0

; ============================================================================
; draw_message: 12-row x 15-column message bitmap at msg_ptr (one word per row,
; bit 14 = leftmost pixel), drawn centred on rows 10..21 in color -msg_negcol.
; Only lit pixels are written.
; ============================================================================
draw_message:
  tx_src, tx_src
  Z, Z
  msg_ptr, Z
  Z, tx_src
  tx_dst, tx_dst
  =-(VRAM + 328), tx_dst     ; row 10, column 8
  tx_negcol, tx_negcol
  Z, Z
  msg_negcol, Z
  Z, tx_negcol
  tx_rows, tx_rows
  =-12, tx_rows
tx_row_loop:
  rd_op_4, rd_op_4
  Z, Z
  tx_src, Z
  Z, rd_op_4
  T3, T3
rd_op_4:
  0, T3
  tx_v, tx_v
  T3, tx_v
  tx_p, tx_p
  Z, Z
  tx_dst, Z
  Z, tx_p
  tx_bp, tx_bp
  =-pow2_tab, tx_bp
  tx_cols, tx_cols
  =-15, tx_cols
tx_col_loop:
  rd_op_5, rd_op_5
  Z, Z
  tx_bp, Z
  Z, rd_op_5
  T3, T3
rd_op_5:
  0, T3
  tx_b, tx_b
  T3, tx_b
  T2, T2
  Z, Z
  tx_b, Z
  Z, T2
  tx_v, T2, tx_set            ; bit - value <= 0 -> pixel lit
  Z, Z, tx_next
tx_set:
  tx_b, tx_v                 ; clear that bit from the row value
  tx_clr, tx_clr
  tx_clr + 1, tx_clr + 1
  Z, Z
  tx_p, Z
  Z, tx_clr
  Z, tx_clr + 1
tx_clr:
  0, 0
  tx_wr + 1, tx_wr + 1
  Z, Z
  tx_p, Z
  Z, tx_wr + 1
tx_wr:
  tx_negcol, 0
tx_next:
  =-1, tx_p
  =-1, tx_bp
  =1, tx_cols, tx_row_end
  Z, Z, tx_col_loop
tx_row_end:
  =-1, tx_src
  =-32, tx_dst
  =1, tx_rows, ret_message
  Z, Z, tx_row_loop
ret_message:
  Z, Z, 0

; ============================================================================
; SCRATCH & GAME DATA
; ============================================================================
Z:          .word 0
T1:         .word 0

; Mutable game state
ptr:        .word 0
v_addr:     .word 0
count:      .word 0
col_main:   .word 0
col_cap:    .word 0
neg_c_main: .word 0
neg_c_cap:  .word 0
paddle_x:   .word 13
pad_off:    .word 0
ball_x:     .word 15
ball_y:     .word 27
ball_dx:    .word 1
ball_dy:    .word -1
ball_tick:  .word 0
cand_x:     .word 0
cand_y:     .word 0
hit_x:      .word 0
hit_y:      .word 0
aligned_x:  .word 0
rem_x:      .word 0
plot_x:     .word 0
plot_y:     .word 0
plot_c:     .word 0
peek_val:   .word 0
bricks_left:.word 32
lives:      .word 3
score_x:    .word 4
best_x:     .word 4
neg_banner: .word 0
neg_curtain: .word 0
cur_ptr:    .word 0
anim_i:     .word 0
bl_i:       .word 0
wf_cnt:     .word 0
fs_ptr:     .word 0
fs_len:     .word 0
fs_neg_col: .word 0

; --- Music: (melody, bass, frames) records, frames = 0 ends the song ---
song_intro:
  .word 52, 28, 6
  .word 56, 0, 6
  .word 59, 35, 6
  .word 64, 0, 10
  .word 61, 33, 6
  .word 64, 0, 6
  .word 59, 35, 8
  .word 0, 0, 4
  .word 64, 40, 16
  .word 0, 0, 0
song_ready:
  .word 59, 0, 6
  .word 64, 0, 6
  .word 59, 0, 6
  .word 64, 35, 12
  .word 0, 0, 0
song_gameover:
  .word 55, 30, 14
  .word 54, 29, 14
  .word 53, 28, 14
  .word 52, 27, 40
  .word 0, 0, 0
song_win:
  .word 52, 28, 6
  .word 52, 0, 6
  .word 52, 0, 6
  .word 56, 32, 8
  .word 52, 0, 6
  .word 56, 0, 6
  .word 59, 35, 20
  .word 0, 0, 4
  .word 64, 40, 30
  .word 0, 0, 0

; --- 3x5 font text: one word per row, 15 columns, bit 14 = leftmost ---
msg_gameover:  .word 30551, 17780, 22390, 21844, 30039, 0, 0, 30070, 21829, 21862, 21829, 29301  ; GAME / OVER
msg_youwin:  .word 5588, 5460, 2388, 2388, 2524, 0, 0, 5592, 5268, 7316, 7316, 5588  ; YOU / WIN
pow2_tab: .word 16384, 8192, 4096, 2048, 1024, 512, 256, 128, 64, 32, 16, 8, 4, 2, 1

T2:         .word 0
T3:         .word 0
stuck:      .word 0
AUTOPLAY_STATE:              ; host interface: 0 off, 1 on, 2 takeover requested
bot:        .word 0
cheat_idx:  .word 0
cur_dir:    .word 0
prev_dir:   .word 0
cd_e:       .word 0
; cheat code: Left Right Left Right Up Up (1 left, 2 right, 3 up, 4 down), 0 ends it
cheat_seq:  .word 1, 2, 1, 2, 3, 3, 0
act_prev:   .word 0
music_ptr:  .word 0
music_left: .word 0
mt_dur:     .word 0
mt_note:    .word 0
msg_ptr:    .word 0
msg_negcol: .word 0
neg_text_alt: .word 0
tx_src:     .word 0
tx_dst:     .word 0
tx_negcol:  .word 0
tx_rows:    .word 0
tx_cols:    .word 0
tx_v:       .word 0
tx_b:       .word 0
tx_p:       .word 0
tx_bp:      .word 0
