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
  subleq ptr, ptr
  subleq NEG_VRAM, ptr              ; ptr = VRAM
  subleq count, count
  subleq NEG_1024, count            ; count = 1024

clear_vram_loop:
  subleq clr_vram_op, clr_vram_op
  subleq clr_vram_op + 1, clr_vram_op + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, clr_vram_op
  subleq Z, clr_vram_op + 1
clr_vram_op:
  subleq 0, 0                       ; mem[ptr] = 0
  subleq NEG_ONE, ptr               ; ptr += 1
  subleq ONE, count, clear_vram_done
  subleq Z, Z, clear_vram_loop
clear_vram_done:

  ; --- 2. Draw solid top border wall on Row 1 (y = 1, color 6 Silver) ---
  subleq ptr, ptr
  subleq NEG_ROW1, ptr              ; ptr = VRAM + 32
  subleq count, count
  subleq NEG_32, count              ; 32 columns

draw_wall_loop:
  subleq wall_op + 1, wall_op + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, wall_op + 1
wall_op:
  subleq NEG_COL_WALL, 0            ; mem[ptr] = 6
  subleq NEG_ONE, ptr
  subleq ONE, count, draw_wall_done
  subleq Z, Z, draw_wall_loop
draw_wall_done:

  ; --- 3. Draw 4 rows x 8 bricks (32 bricks total, 4 pixels wide each) ---
  ; Row 3: Crimson (8) with Plum cap (2)
  subleq ptr, ptr
  subleq NEG_ROW3, ptr
  subleq col_main, col_main
  subleq NEG_8, col_main
  subleq col_cap, col_cap
  subleq NEG_2, col_cap
  subleq ret_brick_row + 2, ret_brick_row + 2
  subleq NEG_RET_R3, ret_brick_row + 2
  subleq Z, Z, draw_brick_row
after_r3:

  ; Row 4: Amber Orange (9) with Umber cap (4)
  subleq ptr, ptr
  subleq NEG_ROW4, ptr
  subleq col_main, col_main
  subleq NEG_9, col_main
  subleq col_cap, col_cap
  subleq NEG_4, col_cap
  subleq ret_brick_row + 2, ret_brick_row + 2
  subleq NEG_RET_R4, ret_brick_row + 2
  subleq Z, Z, draw_brick_row
after_r4:

  ; Row 5: Solar Yellow (10) with Amber cap (9)
  subleq ptr, ptr
  subleq NEG_ROW5, ptr
  subleq col_main, col_main
  subleq NEG_10, col_main
  subleq col_cap, col_cap
  subleq NEG_9, col_cap
  subleq ret_brick_row + 2, ret_brick_row + 2
  subleq NEG_RET_R5, ret_brick_row + 2
  subleq Z, Z, draw_brick_row
after_r5:

  ; Row 6: Neon Lime (11) with Emerald cap (3)
  subleq ptr, ptr
  subleq NEG_ROW6, ptr
  subleq col_main, col_main
  subleq NEG_11, col_main
  subleq col_cap, col_cap
  subleq NEG_3, col_cap
  subleq ret_brick_row + 2, ret_brick_row + 2
  subleq NEG_RET_R6, ret_brick_row + 2
  subleq Z, Z, draw_brick_row
after_r6:

  ; --- 4. Initialize Game State ---
  subleq bricks_left, bricks_left
  subleq NEG_32, bricks_left        ; 32 bricks

  subleq lives, lives
  subleq NEG_3, lives               ; 3 lives

  subleq score_x, score_x
  subleq NEG_8, score_x             ; HUD score bar starts at x = 8 on Row 0

  ; Draw best-score shadow pips (Deep Navy 1) on Row 0 for x = 8 .. best_x - 1.
  ; best_x lives in RAM, so it survives game restarts until a full CPU reset.
  subleq ptr, ptr
  subleq NEG_VRAM, ptr
  subleq NEG_8, ptr                 ; ptr = VRAM + 8
  subleq count, count
  subleq Z, Z
  subleq best_x, Z
  subleq Z, count                   ; count = best_x
  subleq EIGHT, count, best_done    ; count = best_x - 8; nothing to draw if <= 0
best_loop:
  subleq bs_op + 1, bs_op + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, bs_op + 1
bs_op:
  subleq NEG_BEST_COL, 0            ; mem[ptr] = 1 (cell was cleared above)
  subleq NEG_ONE, ptr
  subleq ONE, count, best_done
  subleq Z, Z, best_loop
best_done:

  ; Draw 3 Crimson life pips at (1,0), (3,0), (5,0)
  subleq NEG_8, VRAM + 1
  subleq NEG_8, VRAM + 3
  subleq NEG_8, VRAM + 5

  ; Center paddle at x = 13 (width 6 -> 13..18)
  subleq paddle_x, paddle_x
  subleq NEG_13, paddle_x

  ; Spawn ball moving up-right from above paddle
  subleq ball_x, ball_x
  subleq NEG_15, ball_x
  subleq ball_y, ball_y
  subleq NEG_27, ball_y
  subleq ball_dx, ball_dx
  subleq NEG_ONE, ball_dx           ; +1
  subleq ball_dy, ball_dy
  subleq ONE, ball_dy               ; -1
  subleq ball_tick, ball_tick

  subleq Z, Z, frame_loop

; ----------------------------------------------------------------------------
; Subroutine: draw_brick_row
; Draws 8 bricks starting at `ptr`; each brick is [col_main, col_main, col_main, col_cap]
; ----------------------------------------------------------------------------
draw_brick_row:
  subleq count, count
  subleq NEG_8, count               ; 8 bricks per row
  subleq neg_c_main, neg_c_main
  subleq col_main, neg_c_main       ; neg_c_main = -col_main
  subleq neg_c_cap, neg_c_cap
  subleq col_cap, neg_c_cap         ; neg_c_cap = -col_cap

brick_row_loop:
  ; Pixel 0
  subleq br_p0 + 1, br_p0 + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, br_p0 + 1
br_p0:
  subleq neg_c_main, 0
  subleq NEG_ONE, ptr

  ; Pixel 1
  subleq br_p1 + 1, br_p1 + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, br_p1 + 1
br_p1:
  subleq neg_c_main, 0
  subleq NEG_ONE, ptr

  ; Pixel 2
  subleq br_p2 + 1, br_p2 + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, br_p2 + 1
br_p2:
  subleq neg_c_main, 0
  subleq NEG_ONE, ptr

  ; Pixel 3 (accent cap)
  subleq br_p3 + 1, br_p3 + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, br_p3 + 1
br_p3:
  subleq neg_c_cap, 0
  subleq NEG_ONE, ptr

  subleq ONE, count, ret_brick_row
  subleq Z, Z, brick_row_loop
ret_brick_row:
  subleq Z, Z, 0

; ============================================================================
; MAIN 60Hz GAME LOOP
; ============================================================================
frame_loop:
  ; --- 1. Erase ball at current (ball_x, ball_y) ---
  subleq plot_x, plot_x
  subleq Z, Z
  subleq ball_x, Z
  subleq Z, plot_x
  subleq plot_y, plot_y
  subleq Z, Z
  subleq ball_y, Z
  subleq Z, plot_y
  subleq plot_c, plot_c             ; color 0 (erase)
  subleq ret_plot + 2, ret_plot + 2
  subleq NEG_RET_ERASE_BALL, ret_plot + 2
  subleq Z, Z, plot_pixel
after_erase_ball:

  ; --- 2. Handle Paddle Input ---
  ; Check IN_LEFT >= 1: (1 - IN_LEFT <= 0 => branches to do_move_left)
  subleq T1, T1
  subleq NEG_ONE, T1
  subleq IN_LEFT, T1, do_move_left
  subleq Z, Z, check_right_input
do_move_left:
  ; Move paddle left if paddle_x > 0 (skip if paddle_x <= 0)
  subleq T1, T1
  subleq Z, Z
  subleq paddle_x, Z
  subleq Z, T1, check_right_input   ; if paddle_x <= 0, skip
  subleq ONE, paddle_x

check_right_input:
  subleq T1, T1
  subleq NEG_ONE, T1
  subleq IN_RIGHT, T1, do_move_right
  subleq Z, Z, draw_paddle_row
do_move_right:
  ; Move paddle right if paddle_x < 26 (skip if paddle_x >= 26)
  subleq T1, T1
  subleq NEG_26, T1                 ; T1 = 26
  subleq paddle_x, T1, draw_paddle_row ; if 26 - paddle_x <= 0 (paddle_x >= 26), skip
  subleq NEG_ONE, paddle_x          ; paddle_x += 1

  ; --- 3. Render Paddle on Row 29 ---
draw_paddle_row:
  ; Clear all 32 cells of Row 29
  subleq ptr, ptr
  subleq NEG_ROW29, ptr
  subleq count, count
  subleq NEG_32, count
clr_pad_loop:
  subleq cp_op, cp_op
  subleq cp_op + 1, cp_op + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, cp_op
  subleq Z, cp_op + 1
cp_op:
  subleq 0, 0
  subleq NEG_ONE, ptr
  subleq ONE, count, clr_pad_done
  subleq Z, Z, clr_pad_loop
clr_pad_done:

  ; Draw 6-pixel paddle [7, 12, 12, 12, 12, 7] at VRAM + 928 + paddle_x
  subleq ptr, ptr
  subleq NEG_ROW29, ptr
  subleq Z, Z
  subleq paddle_x, Z
  subleq Z, ptr                     ; ptr = VRAM + 928 + paddle_x

  ; Left tip (White 7)
  subleq pd0 + 1, pd0 + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, pd0 + 1
pd0:
  subleq NEG_7, 0
  subleq NEG_ONE, ptr

  ; 4 Cyan body pixels (color 12)
  subleq count, count
  subleq NEG_4, count
pd_mid_loop:
  subleq pdm + 1, pdm + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, pdm + 1
pdm:
  subleq NEG_12, 0
  subleq NEG_ONE, ptr
  subleq ONE, count, pd_mid_done
  subleq Z, Z, pd_mid_loop
pd_mid_done:

  ; Right tip (White 7)
  subleq pd5 + 1, pd5 + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, pd5 + 1
pd5:
  subleq NEG_7, 0

  ; --- 4. Ball Speed Divider (moves every 2 frames so paddle is faster!) ---
  subleq NEG_ONE, ball_tick         ; ball_tick += 1
  subleq T1, T1
  subleq NEG_2, T1                  ; T1 = 2
  subleq ball_tick, T1, do_ball_step ; if ball_tick >= 2, step ball!
  subleq Z, Z, draw_ball_and_sync

do_ball_step:
  subleq ball_tick, ball_tick       ; reset ball_tick = 0

  ; --- 5. Horizontal Ball Movement & Wall Bounce ---
  subleq cand_x, cand_x
  subleq Z, Z
  subleq ball_x, Z
  subleq Z, cand_x
  subleq Z, Z
  subleq ball_dx, Z
  subleq Z, cand_x                  ; cand_x = ball_x + ball_dx

  ; Check left wall: cand_x <= -1
  subleq T1, T1
  subleq Z, Z
  subleq cand_x, Z
  subleq Z, T1                      ; T1 = cand_x
  subleq NEG_ONE, T1, bounce_wall_x ; cand_x - (-1) <= 0  =>  cand_x <= -1

  ; Check right wall: cand_x >= 32
  subleq T1, T1
  subleq NEG_32, T1                 ; T1 = 32
  subleq cand_x, T1, bounce_wall_x  ; 32 - cand_x <= 0  =>  cand_x >= 32
  subleq Z, Z, commit_x

bounce_wall_x:
  ; Negate ball_dx: ball_dx = -ball_dx
  subleq T1, T1
  subleq ball_dx, T1                ; T1 = -ball_dx
  subleq ball_dx, ball_dx
  subleq Z, Z
  subleq T1, Z
  subleq Z, ball_dx
  ; Recompute cand_x = ball_x + ball_dx
  subleq cand_x, cand_x
  subleq Z, Z
  subleq ball_x, Z
  subleq Z, cand_x
  subleq Z, Z
  subleq ball_dx, Z
  subleq Z, cand_x

commit_x:
  ; Check side-hit against brick at (cand_x, ball_y) if ball_y in 3..6
  subleq T1, T1
  subleq NEG_3, T1
  subleq ball_y, T1, check_side_upper ; ball_y >= 3
  subleq Z, Z, apply_cand_x
check_side_upper:
  subleq T1, T1
  subleq Z, Z
  subleq ball_y, Z
  subleq Z, T1
  subleq SIX, T1, probe_side_brick  ; ball_y <= 6
  subleq Z, Z, apply_cand_x

probe_side_brick:
  subleq plot_x, plot_x
  subleq Z, Z
  subleq cand_x, Z
  subleq Z, plot_x
  subleq plot_y, plot_y
  subleq Z, Z
  subleq ball_y, Z
  subleq Z, plot_y
  subleq ret_peek + 2, ret_peek + 2
  subleq NEG_RET_PEEK_SIDE, ret_peek + 2
  subleq Z, Z, peek_pixel
after_peek_side:
  ; If peek_val <= 0, empty space -> apply cand_x
  subleq T1, T1
  subleq Z, Z
  subleq peek_val, Z
  subleq Z, T1, apply_cand_x        ; peek_val <= 0 -> no brick

  ; Side brick hit! Destroy brick at (cand_x, ball_y) and negate ball_dx
  subleq hit_x, hit_x
  subleq Z, Z
  subleq cand_x, Z
  subleq Z, hit_x
  subleq hit_y, hit_y
  subleq Z, Z
  subleq ball_y, Z
  subleq Z, hit_y
  subleq ret_destroy + 2, ret_destroy + 2
  subleq NEG_RET_DESTROY_SIDE, ret_destroy + 2
  subleq Z, Z, destroy_brick_at
after_destroy_side:
  ; Negate ball_dx
  subleq T1, T1
  subleq ball_dx, T1
  subleq ball_dx, ball_dx
  subleq Z, Z
  subleq T1, Z
  subleq Z, ball_dx
  subleq Z, Z, step_vertical

apply_cand_x:
  subleq ball_x, ball_x
  subleq Z, Z
  subleq cand_x, Z
  subleq Z, ball_x

  ; --- 6. Vertical Ball Movement, Ceiling, Paddle & Brick Collisions ---
step_vertical:
  subleq cand_y, cand_y
  subleq Z, Z
  subleq ball_y, Z
  subleq Z, cand_y
  subleq Z, Z
  subleq ball_dy, Z
  subleq Z, cand_y                  ; cand_y = ball_y + ball_dy

  ; Check top border wall at Row 1: cand_y <= 1
  subleq T1, T1
  subleq Z, Z
  subleq cand_y, Z
  subleq Z, T1
  subleq ONE, T1, bounce_ceiling    ; cand_y - 1 <= 0  =>  cand_y <= 1
  subleq Z, Z, check_paddle_hit

bounce_ceiling:
  subleq ball_dy, ball_dy
  subleq NEG_ONE, ball_dy           ; ball_dy = +1 (downward)
  subleq cand_y, cand_y
  subleq NEG_2, cand_y              ; cand_y = 2
  subleq Z, Z, apply_cand_y

check_paddle_hit:
  ; Only check paddle when moving down and cand_y == 29
  subleq T1, T1
  subleq NEG_29, T1
  subleq cand_y, T1, maybe_row_29   ; cand_y >= 29
  subleq Z, Z, check_vert_brick
maybe_row_29:
  subleq T1, T1
  subleq Z, Z
  subleq cand_y, Z
  subleq Z, T1
  subleq POS_29, T1, test_paddle_x  ; cand_y <= 29 -> cand_y == 29!
  subleq Z, Z, check_bottom_miss

test_paddle_x:
  ; Check ball_x >= paddle_x
  subleq T1, T1
  subleq Z, Z
  subleq paddle_x, Z
  subleq Z, T1                      ; T1 = paddle_x
  subleq ball_x, T1, pad_ge_left    ; paddle_x - ball_x <= 0  =>  ball_x >= paddle_x
  subleq Z, Z, apply_cand_y         ; missed left of paddle

pad_ge_left:
  ; Compute offset = ball_x - paddle_x; hit if offset <= 5
  subleq pad_off, pad_off
  subleq Z, Z
  subleq ball_x, Z
  subleq Z, pad_off
  subleq paddle_x, pad_off          ; pad_off = ball_x - paddle_x
  subleq T1, T1
  subleq Z, Z
  subleq pad_off, Z
  subleq Z, T1
  subleq FIVE, T1, paddle_bounced   ; pad_off <= 5 -> HIT PADDLE!
  subleq Z, Z, apply_cand_y         ; missed right of paddle

paddle_bounced:
  subleq ball_dy, ball_dy
  subleq ONE, ball_dy               ; ball_dy = -1 (upward)
  subleq cand_y, cand_y
  subleq NEG_28, cand_y             ; place ball right above paddle

  ; Angle control: left edge (pad_off <= 1) -> dx = -1; right edge (pad_off >= 4) -> dx = +1
  subleq T1, T1
  subleq Z, Z
  subleq pad_off, Z
  subleq Z, T1
  subleq ONE, T1, angle_left

  subleq T1, T1
  subleq NEG_4, T1
  subleq pad_off, T1, angle_right
  subleq Z, Z, apply_cand_y

angle_left:
  subleq ball_dx, ball_dx
  subleq ONE, ball_dx               ; dx = -1
  subleq Z, Z, apply_cand_y

angle_right:
  subleq ball_dx, ball_dx
  subleq NEG_ONE, ball_dx           ; dx = +1
  subleq Z, Z, apply_cand_y

  ; --- 7. Vertical Brick Collision (cand_y in 3..6) ---
check_vert_brick:
  subleq T1, T1
  subleq NEG_3, T1
  subleq cand_y, T1, vert_y_ge_3    ; cand_y >= 3
  subleq Z, Z, apply_cand_y
vert_y_ge_3:
  subleq T1, T1
  subleq Z, Z
  subleq cand_y, Z
  subleq Z, T1
  subleq SIX, T1, probe_vert_brick  ; cand_y <= 6
  subleq Z, Z, apply_cand_y

probe_vert_brick:
  subleq plot_x, plot_x
  subleq Z, Z
  subleq ball_x, Z
  subleq Z, plot_x
  subleq plot_y, plot_y
  subleq Z, Z
  subleq cand_y, Z
  subleq Z, plot_y
  subleq ret_peek + 2, ret_peek + 2
  subleq NEG_RET_PEEK_VERT, ret_peek + 2
  subleq Z, Z, peek_pixel
after_peek_vert:
  subleq T1, T1
  subleq Z, Z
  subleq peek_val, Z
  subleq Z, T1, apply_cand_y        ; peek_val <= 0 -> no brick

  ; Hit brick at (ball_x, cand_y)!
  subleq hit_x, hit_x
  subleq Z, Z
  subleq ball_x, Z
  subleq Z, hit_x
  subleq hit_y, hit_y
  subleq Z, Z
  subleq cand_y, Z
  subleq Z, hit_y
  subleq ret_destroy + 2, ret_destroy + 2
  subleq NEG_RET_DESTROY_VERT, ret_destroy + 2
  subleq Z, Z, destroy_brick_at
after_destroy_vert:
  ; Negate ball_dy
  subleq T1, T1
  subleq ball_dy, T1
  subleq ball_dy, ball_dy
  subleq Z, Z
  subleq T1, Z
  subleq Z, ball_dy

  ; Check if all 32 bricks are cleared!
  subleq T1, T1
  subleq Z, Z
  subleq bricks_left, Z
  subleq Z, T1, win_screen          ; bricks_left <= 0 -> WIN!
  subleq Z, Z, draw_ball_and_sync

  ; --- 8. Bottom Miss Check (cand_y >= 31) ---
check_bottom_miss:
  subleq T1, T1
  subleq NEG_31, T1
  subleq cand_y, T1, ball_missed    ; cand_y >= 31
  subleq Z, Z, apply_cand_y

ball_missed:
  ; Lose one life and erase corresponding HUD life pip
  subleq T1, T1
  subleq NEG_3, T1
  subleq lives, T1, erase_life_3    ; lives >= 3
  subleq T1, T1
  subleq NEG_2, T1
  subleq lives, T1, erase_life_2    ; lives >= 2
  subleq VRAM + 1, VRAM + 1
  subleq Z, Z, after_life_pip
erase_life_3:
  subleq VRAM + 5, VRAM + 5
  subleq Z, Z, after_life_pip
erase_life_2:
  subleq VRAM + 3, VRAM + 3

after_life_pip:
  subleq ONE, lives, game_over_screen ; if lives <= 0 -> game over!

  ; Respawn ball above paddle
  subleq ball_x, ball_x
  subleq Z, Z
  subleq paddle_x, Z
  subleq Z, ball_x
  subleq NEG_2, ball_x              ; ball_x = paddle_x + 2
  subleq ball_y, ball_y
  subleq NEG_27, ball_y
  subleq ball_dy, ball_dy
  subleq ONE, ball_dy               ; ball_dy = -1
  subleq Z, Z, draw_ball_and_sync

apply_cand_y:
  subleq ball_y, ball_y
  subleq Z, Z
  subleq cand_y, Z
  subleq Z, ball_y

  ; --- 9. Draw Ball (Solar Yellow 10) & VBlank Sync ---
draw_ball_and_sync:
  subleq plot_x, plot_x
  subleq Z, Z
  subleq ball_x, Z
  subleq Z, plot_x
  subleq plot_y, plot_y
  subleq Z, Z
  subleq ball_y, Z
  subleq Z, plot_y
  subleq plot_c, plot_c
  subleq NEG_10, plot_c             ; Solar Yellow ball
  subleq ret_plot + 2, ret_plot + 2
  subleq NEG_RET_DRAW_BALL, ret_plot + 2
  subleq Z, Z, plot_pixel
after_draw_ball:
  ; Single SUBLEQ instruction yields until 60Hz VBlank AND jumps to frame_loop!
  subleq ONE, SYNC_VBLANK, frame_loop

; ============================================================================
; WIN / GAME OVER STATES (Press Space/Up/Action or Left/Right after pause)
; The score on Row 0 is left intact; the banner is painted on Row 31.
; ============================================================================
win_screen:
  subleq banner_c, banner_c
  subleq NEG_11, banner_c           ; Neon Lime victory banner
  subleq Z, Z, end_round
game_over_screen:
  subleq banner_c, banner_c
  subleq NEG_8, banner_c            ; Crimson game over banner

end_round:
  ; best_x = max(best_x, score_x)
  subleq T1, T1
  subleq Z, Z
  subleq score_x, Z
  subleq Z, T1                      ; T1 = score_x
  subleq best_x, T1, paint_banner   ; score_x - best_x <= 0 -> keep best
  subleq best_x, best_x
  subleq Z, Z
  subleq score_x, Z
  subleq Z, best_x                  ; new best!

paint_banner:
  subleq neg_banner, neg_banner
  subleq banner_c, neg_banner       ; neg_banner = -banner_c
  subleq ptr, ptr
  subleq NEG_ROW31, ptr
  subleq count, count
  subleq NEG_32, count
banner_loop:
  subleq bn_clr, bn_clr
  subleq bn_clr + 1, bn_clr + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, bn_clr
  subleq Z, bn_clr + 1
bn_clr:
  subleq 0, 0
  subleq bn_op + 1, bn_op + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, bn_op + 1
bn_op:
  subleq neg_banner, 0
  subleq NEG_ONE, ptr
  subleq ONE, count, wait_restart_init
  subleq Z, Z, banner_loop

wait_restart_init:
  subleq count, count
  subleq NEG_30, count              ; 0.5s cooldown before input restarts

cooldown_loop:
  subleq ONE, count, wait_for_key
  subleq ONE, SYNC_VBLANK, cooldown_loop

wait_for_key:
  subleq T1, T1
  subleq NEG_ONE, T1
  subleq IN_ACTION, T1, init_game
  subleq T1, T1
  subleq NEG_ONE, T1
  subleq IN_LEFT, T1, init_game
  subleq T1, T1
  subleq NEG_ONE, T1
  subleq IN_RIGHT, T1, init_game
  subleq ONE, SYNC_VBLANK, wait_for_key

; ============================================================================
; SUBROUTINE: destroy_brick_at (aligns hit_x to 4-pixel boundary & clears 4px)
; ============================================================================
destroy_brick_at:
  ; Align hit_x down to multiple of 4: aligned_x = (hit_x / 4) * 4
  subleq aligned_x, aligned_x
  subleq rem_x, rem_x
  subleq Z, Z
  subleq hit_x, Z
  subleq Z, rem_x

align4_loop:
  subleq T1, T1
  subleq NEG_4, T1                  ; T1 = 4
  subleq rem_x, T1, align4_step     ; if rem_x >= 4, subtract 4
  subleq Z, Z, align4_done
align4_step:
  subleq FOUR, rem_x
  subleq NEG_4, aligned_x
  subleq Z, Z, align4_loop
align4_done:

  ; Compute VRAM address = VRAM + hit_y * 32 + aligned_x
  subleq ptr, ptr
  subleq Z, Z
  subleq hit_y, Z
  subleq Z, ptr
  ; ptr *= 32 (5 doublings)
  subleq Z, Z
  subleq ptr, Z
  subleq Z, ptr
  subleq Z, Z
  subleq ptr, Z
  subleq Z, ptr
  subleq Z, Z
  subleq ptr, Z
  subleq Z, ptr
  subleq Z, Z
  subleq ptr, Z
  subleq Z, ptr
  subleq Z, Z
  subleq ptr, Z
  subleq Z, ptr
  ; + aligned_x + VRAM
  subleq Z, Z
  subleq aligned_x, Z
  subleq Z, ptr
  subleq NEG_VRAM, ptr

  ; Clear 4 pixels of brick
  subleq count, count
  subleq NEG_4, count
clr_brick_loop:
  subleq cb_op, cb_op
  subleq cb_op + 1, cb_op + 1
  subleq Z, Z
  subleq ptr, Z
  subleq Z, cb_op
  subleq Z, cb_op + 1
cb_op:
  subleq 0, 0
  subleq NEG_ONE, ptr
  subleq ONE, count, clr_brick_done
  subleq Z, Z, clr_brick_loop
clr_brick_done:

  ; Decrement bricks_left and draw a Cyan score pip on Row 0
  subleq ONE, bricks_left
  subleq T1, T1
  subleq NEG_31, T1
  subleq score_x, T1, skip_score_pip ; clamp score_x <= 31
  subleq sp_clr, sp_clr
  subleq sp_clr + 1, sp_clr + 1
  subleq Z, Z
  subleq score_x, Z
  subleq Z, sp_clr
  subleq Z, sp_clr + 1
  subleq NEG_VRAM, sp_clr
  subleq NEG_VRAM, sp_clr + 1
sp_clr:
  subleq 0, 0                       ; clear cell (may hold a best-score shadow pip)
  subleq sp_op + 1, sp_op + 1
  subleq Z, Z
  subleq score_x, Z
  subleq Z, sp_op + 1
  subleq NEG_VRAM, sp_op + 1
sp_op:
  subleq NEG_12, 0
  subleq NEG_ONE, score_x
skip_score_pip:
ret_destroy:
  subleq Z, Z, 0

; ============================================================================
; SUBROUTINE: plot_pixel (mem[VRAM + plot_y * 32 + plot_x] = plot_c)
; ============================================================================
plot_pixel:
  subleq v_addr, v_addr
  subleq Z, Z
  subleq plot_y, Z
  subleq Z, v_addr
  ; v_addr *= 32
  subleq Z, Z
  subleq v_addr, Z
  subleq Z, v_addr
  subleq Z, Z
  subleq v_addr, Z
  subleq Z, v_addr
  subleq Z, Z
  subleq v_addr, Z
  subleq Z, v_addr
  subleq Z, Z
  subleq v_addr, Z
  subleq Z, v_addr
  subleq Z, Z
  subleq v_addr, Z
  subleq Z, v_addr
  ; + plot_x + VRAM
  subleq Z, Z
  subleq plot_x, Z
  subleq Z, v_addr
  subleq NEG_VRAM, v_addr

  ; Clear target cell first
  subleq pp_clr, pp_clr
  subleq pp_clr + 1, pp_clr + 1
  subleq Z, Z
  subleq v_addr, Z
  subleq Z, pp_clr
  subleq Z, pp_clr + 1
pp_clr:
  subleq 0, 0

  ; Write plot_c
  subleq pp_wr + 1, pp_wr + 1
  subleq Z, Z
  subleq v_addr, Z
  subleq Z, pp_wr + 1
  subleq T1, T1
  subleq plot_c, T1                 ; T1 = -plot_c
pp_wr:
  subleq T1, 0
ret_plot:
  subleq Z, Z, 0

; ============================================================================
; SUBROUTINE: peek_pixel (peek_val = mem[VRAM + plot_y * 32 + plot_x])
; ============================================================================
peek_pixel:
  subleq v_addr, v_addr
  subleq Z, Z
  subleq plot_y, Z
  subleq Z, v_addr
  ; v_addr *= 32
  subleq Z, Z
  subleq v_addr, Z
  subleq Z, v_addr
  subleq Z, Z
  subleq v_addr, Z
  subleq Z, v_addr
  subleq Z, Z
  subleq v_addr, Z
  subleq Z, v_addr
  subleq Z, Z
  subleq v_addr, Z
  subleq Z, v_addr
  subleq Z, Z
  subleq v_addr, Z
  subleq Z, v_addr
  ; + plot_x + VRAM
  subleq Z, Z
  subleq plot_x, Z
  subleq Z, v_addr
  subleq NEG_VRAM, v_addr

  subleq peek_val, peek_val
  subleq pk_rd, pk_rd
  subleq Z, Z
  subleq v_addr, Z
  subleq Z, pk_rd
  subleq T1, T1
pk_rd:
  subleq 0, T1                      ; T1 = -mem[v_addr]
  subleq T1, peek_val               ; peek_val = mem[v_addr]
ret_peek:
  subleq Z, Z, 0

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
