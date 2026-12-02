; @icon: 89B-0A0-CCC
; ============================================================================
; SUBLEQ BREAKOUT (Pure Single-Instruction Computer Edition)
; ============================================================================
; Display: 32x32 16-color retro grid mapped at VRAM .. VRAM+1023
; Controls:
;   Left  (ArrowLeft / A) -> MMIO IN_LEFT
;   Right (ArrowRight / D) -> MMIO IN_RIGHT
;   Start (Space / ArrowUp / W) -> MMIO IN_ACTION
;
; Every single operation in this game — loops, paddle input, 2D physics,
; self-modifying VRAM pointers, brick alignment, lives, and score HUD —
; executes using ONLY the 3-word SUBLEQ instruction:
;   mem[B] = mem[B] - mem[A]; if (mem[B] <= 0) goto C
; ============================================================================

init_game:
  ; --- 1. Clear entire 32x32 VRAM (1024 words) ---
  ptr, ptr
  NEG_VRAM, ptr              ; ptr = VRAM
  count, count
  NEG_1024, count            ; count = 1024

clear_vram_loop:
  clr_vram_op, clr_vram_op
  clr_vram_op + 1, clr_vram_op + 1
  Z, Z
  ptr, Z
  Z, clr_vram_op
  Z, clr_vram_op + 1
clr_vram_op:
  0, 0                       ; mem[ptr] = 0
  NEG_ONE, ptr               ; ptr += 1
  ONE, count, clear_vram_done
  Z, Z, clear_vram_loop
clear_vram_done:

  ; --- 2. Draw solid top border wall on Row 1 (y = 1, color 6 Silver) ---
  ptr, ptr
  NEG_ROW1, ptr              ; ptr = VRAM + 32
  count, count
  NEG_32, count              ; 32 columns

draw_wall_loop:
  wall_op + 1, wall_op + 1
  Z, Z
  ptr, Z
  Z, wall_op + 1
wall_op:
  NEG_COL_WALL, 0            ; mem[ptr] = 6
  NEG_ONE, ptr
  ONE, count, draw_wall_done
  Z, Z, draw_wall_loop
draw_wall_done:

  ; --- 3. Draw 4 rows x 8 bricks (32 bricks total, 4 pixels wide each) ---
  ; Row 3: Crimson (8) with Plum cap (2)
  ptr, ptr
  NEG_ROW3, ptr
  col_main, col_main
  NEG_8, col_main
  col_cap, col_cap
  NEG_2, col_cap
  ret_brick_row + 2, ret_brick_row + 2
  NEG_RET_R3, ret_brick_row + 2
  Z, Z, draw_brick_row
after_r3:

  ; Row 4: Amber Orange (9) with Umber cap (4)
  ptr, ptr
  NEG_ROW4, ptr
  col_main, col_main
  NEG_9, col_main
  col_cap, col_cap
  NEG_4, col_cap
  ret_brick_row + 2, ret_brick_row + 2
  NEG_RET_R4, ret_brick_row + 2
  Z, Z, draw_brick_row
after_r4:

  ; Row 5: Solar Yellow (10) with Amber cap (9)
  ptr, ptr
  NEG_ROW5, ptr
  col_main, col_main
  NEG_10, col_main
  col_cap, col_cap
  NEG_9, col_cap
  ret_brick_row + 2, ret_brick_row + 2
  NEG_RET_R5, ret_brick_row + 2
  Z, Z, draw_brick_row
after_r5:

  ; Row 6: Neon Lime (11) with Emerald cap (3)
  ptr, ptr
  NEG_ROW6, ptr
  col_main, col_main
  NEG_11, col_main
  col_cap, col_cap
  NEG_3, col_cap
  ret_brick_row + 2, ret_brick_row + 2
  NEG_RET_R6, ret_brick_row + 2
  Z, Z, draw_brick_row
after_r6:

  ; --- 4. Initialize Game State ---
  bricks_left, bricks_left
  NEG_32, bricks_left        ; 32 bricks

  lives, lives
  NEG_3, lives               ; 3 lives

  score_x, score_x
  NEG_8, score_x             ; HUD score bar starts at x = 8 on Row 0

  ; Draw best-score shadow pips (Deep Navy 1) on Row 0 for x = 8 .. best_x - 1.
  ; best_x lives in RAM, so it survives game restarts until a full CPU reset.
  ptr, ptr
  NEG_VRAM, ptr
  NEG_8, ptr                 ; ptr = VRAM + 8
  count, count
  Z, Z
  best_x, Z
  Z, count                   ; count = best_x
  EIGHT, count, best_done    ; count = best_x - 8; nothing to draw if <= 0
best_loop:
  bs_op + 1, bs_op + 1
  Z, Z
  ptr, Z
  Z, bs_op + 1
bs_op:
  NEG_BEST_COL, 0            ; mem[ptr] = 1 (cell was cleared above)
  NEG_ONE, ptr
  ONE, count, best_done
  Z, Z, best_loop
best_done:

  ; Draw 3 Crimson life pips at (1,0), (3,0), (5,0)
  NEG_8, VRAM + 1
  NEG_8, VRAM + 3
  NEG_8, VRAM + 5

  ; Center paddle at x = 13 (width 6 -> 13..18)
  paddle_x, paddle_x
  NEG_13, paddle_x

  ; Spawn ball moving up-right from above paddle
  ball_x, ball_x
  NEG_15, ball_x
  ball_y, ball_y
  NEG_27, ball_y
  ball_dx, ball_dx
  NEG_ONE, ball_dx           ; +1
  ball_dy, ball_dy
  ONE, ball_dy               ; -1
  ball_tick, ball_tick

  Z, Z, frame_loop

; ----------------------------------------------------------------------------
; Subroutine: draw_brick_row
; Draws 8 bricks starting at `ptr`; each brick is [col_main, col_main, col_main, col_cap]
; ----------------------------------------------------------------------------
draw_brick_row:
  count, count
  NEG_8, count               ; 8 bricks per row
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
  NEG_ONE, ptr

  ; Pixel 1
  br_p1 + 1, br_p1 + 1
  Z, Z
  ptr, Z
  Z, br_p1 + 1
br_p1:
  neg_c_main, 0
  NEG_ONE, ptr

  ; Pixel 2
  br_p2 + 1, br_p2 + 1
  Z, Z
  ptr, Z
  Z, br_p2 + 1
br_p2:
  neg_c_main, 0
  NEG_ONE, ptr

  ; Pixel 3 (accent cap)
  br_p3 + 1, br_p3 + 1
  Z, Z
  ptr, Z
  Z, br_p3 + 1
br_p3:
  neg_c_cap, 0
  NEG_ONE, ptr

  ONE, count, ret_brick_row
  Z, Z, brick_row_loop
ret_brick_row:
  Z, Z, 0

; ============================================================================
; MAIN 60Hz GAME LOOP
; ============================================================================
frame_loop:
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
  NEG_RET_ERASE_BALL, ret_plot + 2
  Z, Z, plot_pixel
after_erase_ball:

  ; --- 2. Handle Paddle Input ---
  ; Check IN_LEFT >= 1: (1 - IN_LEFT <= 0 => branches to do_move_left)
  T1, T1
  NEG_ONE, T1
  IN_LEFT, T1, do_move_left
  Z, Z, check_right_input
do_move_left:
  ; Move paddle left if paddle_x > 0 (skip if paddle_x <= 0)
  T1, T1
  Z, Z
  paddle_x, Z
  Z, T1, check_right_input   ; if paddle_x <= 0, skip
  ONE, paddle_x

check_right_input:
  T1, T1
  NEG_ONE, T1
  IN_RIGHT, T1, do_move_right
  Z, Z, draw_paddle_row
do_move_right:
  ; Move paddle right if paddle_x < 26 (skip if paddle_x >= 26)
  T1, T1
  NEG_26, T1                 ; T1 = 26
  paddle_x, T1, draw_paddle_row ; if 26 - paddle_x <= 0 (paddle_x >= 26), skip
  NEG_ONE, paddle_x          ; paddle_x += 1

  ; --- 3. Render Paddle on Row 29 ---
draw_paddle_row:
  ; Clear all 32 cells of Row 29
  ptr, ptr
  NEG_ROW29, ptr
  count, count
  NEG_32, count
clr_pad_loop:
  cp_op, cp_op
  cp_op + 1, cp_op + 1
  Z, Z
  ptr, Z
  Z, cp_op
  Z, cp_op + 1
cp_op:
  0, 0
  NEG_ONE, ptr
  ONE, count, clr_pad_done
  Z, Z, clr_pad_loop
clr_pad_done:

  ; Draw 6-pixel paddle [7, 12, 12, 12, 12, 7] at VRAM + 928 + paddle_x
  ptr, ptr
  NEG_ROW29, ptr
  Z, Z
  paddle_x, Z
  Z, ptr                     ; ptr = VRAM + 928 + paddle_x

  ; Left tip (White 7)
  pd0 + 1, pd0 + 1
  Z, Z
  ptr, Z
  Z, pd0 + 1
pd0:
  NEG_7, 0
  NEG_ONE, ptr

  ; 4 Cyan body pixels (color 12)
  count, count
  NEG_4, count
pd_mid_loop:
  pdm + 1, pdm + 1
  Z, Z
  ptr, Z
  Z, pdm + 1
pdm:
  NEG_12, 0
  NEG_ONE, ptr
  ONE, count, pd_mid_done
  Z, Z, pd_mid_loop
pd_mid_done:

  ; Right tip (White 7)
  pd5 + 1, pd5 + 1
  Z, Z
  ptr, Z
  Z, pd5 + 1
pd5:
  NEG_7, 0

  ; --- 4. Ball Speed Divider (moves every 2 frames so paddle is faster!) ---
  NEG_ONE, ball_tick         ; ball_tick += 1
  T1, T1
  NEG_2, T1                  ; T1 = 2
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
  NEG_ONE, T1, bounce_wall_x ; cand_x - (-1) <= 0  =>  cand_x <= -1

  ; Check right wall: cand_x >= 32
  T1, T1
  NEG_32, T1                 ; T1 = 32
  cand_x, T1, bounce_wall_x  ; 32 - cand_x <= 0  =>  cand_x >= 32
  Z, Z, commit_x

bounce_wall_x:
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
  NEG_3, T1
  ball_y, T1, check_side_upper ; ball_y >= 3
  Z, Z, apply_cand_x
check_side_upper:
  T1, T1
  Z, Z
  ball_y, Z
  Z, T1
  SIX, T1, probe_side_brick  ; ball_y <= 6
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
  NEG_RET_PEEK_SIDE, ret_peek + 2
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
  NEG_RET_DESTROY_SIDE, ret_destroy + 2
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
  ONE, T1, bounce_ceiling    ; cand_y - 1 <= 0  =>  cand_y <= 1
  Z, Z, check_paddle_hit

bounce_ceiling:
  ball_dy, ball_dy
  NEG_ONE, ball_dy           ; ball_dy = +1 (downward)
  cand_y, cand_y
  NEG_2, cand_y              ; cand_y = 2
  Z, Z, apply_cand_y

check_paddle_hit:
  ; Only check paddle when moving down and cand_y == 29
  T1, T1
  NEG_29, T1
  cand_y, T1, maybe_row_29   ; cand_y >= 29
  Z, Z, check_vert_brick
maybe_row_29:
  T1, T1
  Z, Z
  cand_y, Z
  Z, T1
  POS_29, T1, test_paddle_x  ; cand_y <= 29 -> cand_y == 29!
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
  FIVE, T1, paddle_bounced   ; pad_off <= 5 -> HIT PADDLE!
  Z, Z, apply_cand_y         ; missed right of paddle

paddle_bounced:
  ball_dy, ball_dy
  ONE, ball_dy               ; ball_dy = -1 (upward)
  cand_y, cand_y
  NEG_28, cand_y             ; place ball right above paddle

  ; Angle control: left edge (pad_off <= 1) -> dx = -1; right edge (pad_off >= 4) -> dx = +1
  T1, T1
  Z, Z
  pad_off, Z
  Z, T1
  ONE, T1, angle_left

  T1, T1
  NEG_4, T1
  pad_off, T1, angle_right
  Z, Z, apply_cand_y

angle_left:
  ball_dx, ball_dx
  ONE, ball_dx               ; dx = -1
  Z, Z, apply_cand_y

angle_right:
  ball_dx, ball_dx
  NEG_ONE, ball_dx           ; dx = +1
  Z, Z, apply_cand_y

  ; --- 7. Vertical Brick Collision (cand_y in 3..6) ---
check_vert_brick:
  T1, T1
  NEG_3, T1
  cand_y, T1, vert_y_ge_3    ; cand_y >= 3
  Z, Z, apply_cand_y
vert_y_ge_3:
  T1, T1
  Z, Z
  cand_y, Z
  Z, T1
  SIX, T1, probe_vert_brick  ; cand_y <= 6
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
  NEG_RET_PEEK_VERT, ret_peek + 2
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
  NEG_RET_DESTROY_VERT, ret_destroy + 2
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
  NEG_31, T1
  cand_y, T1, ball_missed    ; cand_y >= 31
  Z, Z, apply_cand_y

ball_missed:
  ; Lose one life and erase corresponding HUD life pip
  T1, T1
  NEG_3, T1
  lives, T1, erase_life_3    ; lives >= 3
  T1, T1
  NEG_2, T1
  lives, T1, erase_life_2    ; lives >= 2
  VRAM + 1, VRAM + 1
  Z, Z, after_life_pip
erase_life_3:
  VRAM + 5, VRAM + 5
  Z, Z, after_life_pip
erase_life_2:
  VRAM + 3, VRAM + 3

after_life_pip:
  ONE, lives, game_over_screen ; if lives <= 0 -> game over!

  ; Respawn ball above paddle
  ball_x, ball_x
  Z, Z
  paddle_x, Z
  Z, ball_x
  NEG_2, ball_x              ; ball_x = paddle_x + 2
  ball_y, ball_y
  NEG_27, ball_y
  ball_dy, ball_dy
  ONE, ball_dy               ; ball_dy = -1
  Z, Z, draw_ball_and_sync

apply_cand_y:
  ball_y, ball_y
  Z, Z
  cand_y, Z
  Z, ball_y

  ; --- 9. Draw Ball (Solar Yellow 10) & VBlank Sync ---
draw_ball_and_sync:
  plot_x, plot_x
  Z, Z
  ball_x, Z
  Z, plot_x
  plot_y, plot_y
  Z, Z
  ball_y, Z
  Z, plot_y
  plot_c, plot_c
  NEG_10, plot_c             ; Solar Yellow ball
  ret_plot + 2, ret_plot + 2
  NEG_RET_DRAW_BALL, ret_plot + 2
  Z, Z, plot_pixel
after_draw_ball:
  ; Single SUBLEQ instruction yields until 60Hz VBlank AND jumps to frame_loop!
  ONE, SYNC_VBLANK, frame_loop

; ============================================================================
; WIN / GAME OVER STATES (Press Space/Up/Action or Left/Right after pause)
; The score on Row 0 is left intact; the banner is painted on Row 31.
; ============================================================================
win_screen:
  banner_c, banner_c
  NEG_11, banner_c           ; Neon Lime victory banner
  Z, Z, end_round
game_over_screen:
  banner_c, banner_c
  NEG_8, banner_c            ; Crimson game over banner

end_round:
  ; best_x = max(best_x, score_x)
  T1, T1
  Z, Z
  score_x, Z
  Z, T1                      ; T1 = score_x
  best_x, T1, paint_banner   ; score_x - best_x <= 0 -> keep best
  best_x, best_x
  Z, Z
  score_x, Z
  Z, best_x                  ; new best!

paint_banner:
  neg_banner, neg_banner
  banner_c, neg_banner       ; neg_banner = -banner_c
  ptr, ptr
  NEG_ROW31, ptr
  count, count
  NEG_32, count
banner_loop:
  bn_clr, bn_clr
  bn_clr + 1, bn_clr + 1
  Z, Z
  ptr, Z
  Z, bn_clr
  Z, bn_clr + 1
bn_clr:
  0, 0
  bn_op + 1, bn_op + 1
  Z, Z
  ptr, Z
  Z, bn_op + 1
bn_op:
  neg_banner, 0
  NEG_ONE, ptr
  ONE, count, wait_restart_init
  Z, Z, banner_loop

wait_restart_init:
  count, count
  NEG_30, count              ; 0.5s cooldown before input restarts

cooldown_loop:
  ONE, count, wait_for_key
  ONE, SYNC_VBLANK, cooldown_loop

wait_for_key:
  T1, T1
  NEG_ONE, T1
  IN_ACTION, T1, init_game
  T1, T1
  NEG_ONE, T1
  IN_LEFT, T1, init_game
  T1, T1
  NEG_ONE, T1
  IN_RIGHT, T1, init_game
  ONE, SYNC_VBLANK, wait_for_key

; ============================================================================
; SUBROUTINE: destroy_brick_at (aligns hit_x to 4-pixel boundary & clears 4px)
; ============================================================================
destroy_brick_at:
  ; Align hit_x down to multiple of 4: aligned_x = (hit_x / 4) * 4
  aligned_x, aligned_x
  rem_x, rem_x
  Z, Z
  hit_x, Z
  Z, rem_x

align4_loop:
  T1, T1
  NEG_4, T1                  ; T1 = 4
  rem_x, T1, align4_step     ; if rem_x >= 4, subtract 4
  Z, Z, align4_done
align4_step:
  FOUR, rem_x
  NEG_4, aligned_x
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
  NEG_VRAM, ptr

  ; Clear 4 pixels of brick
  count, count
  NEG_4, count
clr_brick_loop:
  cb_op, cb_op
  cb_op + 1, cb_op + 1
  Z, Z
  ptr, Z
  Z, cb_op
  Z, cb_op + 1
cb_op:
  0, 0
  NEG_ONE, ptr
  ONE, count, clr_brick_done
  Z, Z, clr_brick_loop
clr_brick_done:

  ; Decrement bricks_left and draw a Cyan score pip on Row 0
  ONE, bricks_left
  T1, T1
  NEG_31, T1
  score_x, T1, skip_score_pip ; clamp score_x <= 31
  sp_clr, sp_clr
  sp_clr + 1, sp_clr + 1
  Z, Z
  score_x, Z
  Z, sp_clr
  Z, sp_clr + 1
  NEG_VRAM, sp_clr
  NEG_VRAM, sp_clr + 1
sp_clr:
  0, 0                       ; clear cell (may hold a best-score shadow pip)
  sp_op + 1, sp_op + 1
  Z, Z
  score_x, Z
  Z, sp_op + 1
  NEG_VRAM, sp_op + 1
sp_op:
  NEG_12, 0
  NEG_ONE, score_x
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
  NEG_VRAM, v_addr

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
  NEG_VRAM, v_addr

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
; CONSTANTS & VARIABLES
; ============================================================================
Z:          .word 0
T1:         .word 0
ONE:        .word 1
FOUR:       .word 4
FIVE:       .word 5
SIX:        .word 6
EIGHT:      .word 8
POS_29:     .word 29

NEG_ONE:    .word -1
NEG_2:      .word -2
NEG_3:      .word -3
NEG_4:      .word -4
NEG_7:      .word -7
NEG_8:      .word -8
NEG_9:      .word -9
NEG_10:     .word -10
NEG_11:     .word -11
NEG_12:     .word -12
NEG_13:     .word -13
NEG_15:     .word -15
NEG_26:     .word -26
NEG_27:     .word -27
NEG_28:     .word -28
NEG_29:     .word -29
NEG_30:     .word -30
NEG_31:     .word -31
NEG_32:     .word -32
NEG_1024:   .word -1024
NEG_COL_WALL: .word -6
NEG_BEST_COL: .word -1

NEG_VRAM:   .word -VRAM
NEG_ROW1:   .word -(VRAM + 32)
NEG_ROW3:   .word -(VRAM + 96)
NEG_ROW4:   .word -(VRAM + 128)
NEG_ROW5:   .word -(VRAM + 160)
NEG_ROW6:   .word -(VRAM + 192)
NEG_ROW29:  .word -(VRAM + 928)
NEG_ROW31:  .word -(VRAM + 992)

NEG_RET_R3:           .word -after_r3
NEG_RET_R4:           .word -after_r4
NEG_RET_R5:           .word -after_r5
NEG_RET_R6:           .word -after_r6
NEG_RET_ERASE_BALL:   .word -after_erase_ball
NEG_RET_DRAW_BALL:    .word -after_draw_ball
NEG_RET_PEEK_SIDE:    .word -after_peek_side
NEG_RET_PEEK_VERT:    .word -after_peek_vert
NEG_RET_DESTROY_SIDE: .word -after_destroy_side
NEG_RET_DESTROY_VERT: .word -after_destroy_vert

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
score_x:    .word 8
best_x:     .word 8
banner_c:   .word 0
neg_banner: .word 0
