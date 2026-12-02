; @title: Circuit Rover
; @icon: DDD-C58-DDD
; @desc: Maze chase: sweep up sparks, dodge the drones. Arrows steer; Space pauses.
; ============================================================================
; CIRCUIT ROVER  -  a maze-chase game in 100% SUBLEQ
; ============================================================================
; A little maintenance rover (cyan) sweeps the glowing charge sparks (slate)
; off a circuit board while three security drones patrol the traces.
; Grab one of the 4 blinking overcharge cells (white) and for a few seconds the
; drones turn emerald: ram them for bonus points! Clear every spark to advance.
;
; Controls:
;   Arrows / WASD -> steer (IN_LEFT / IN_RIGHT / IN_UP / IN_DOWN). A requested
;                    turn is buffered until the trace allows it; the rover keeps
;                    rolling until it hits a wall.
;   Space / Enter -> IN_ACTION: pause / resume, restart after Game Over.
;
; Drones:  crimson Hunter chases the rover, orange Cutter aims 3 cells ahead of
;          it, magenta Drifter wanders at random. Scared drones flee.
; HUD (row 0): rover lives (cyan pips) at left, score bar at right
;          (one pip per 20 points; dot 1, overcharge 5, drone 20).
;
; Layout: VRAM holds the live maze. Cell values: 0 empty, 5 spark, 6/7
; overcharge, >= 16 wall (value & 15 is the colour, so 29 draws indigo).
; Every frame: erase actors -> game logic -> redraw actors -> SYNC_VBLANK.
; Conventions: Z is a scratch register that is back to 0 after every idiom;
; subroutines return through the C operand of their *_ret slot, patched by the
; caller with a .word -return_label constant (Rret_N). peek/poke take negated
; operands (na = -address, nv = -value) so callers can set them in 2 steps.
; ============================================================================

start:
  ; Full game reset: clear VRAM, score, lives
  ptr, ptr
  K_VRAM, ptr
  cnt, cnt
  K_M1024, cnt
clr_loop:
  na, na    ; na = -ptr
  ptr, na
  nv, nv
  poke_ret + 2, poke_ret + 2    ; call poke
  Rret_1, poke_ret + 2
  Z, Z, poke
ret_1:
  K_M1, ptr
  K_1, cnt, clr_done
  Z, Z, clr_loop
clr_done:
  lives, lives
  K_M3, lives
  score, score
  score_sub, score_sub
  pip_ptr, pip_ptr
  K_PIP0, pip_ptr
  pip_col, pip_col
  K_M10, pip_col
  paused, paused
  draw_lives_ret + 2, draw_lives_ret + 2    ; call draw_lives
  Rret_2, draw_lives_ret + 2
  Z, Z, draw_lives
ret_2:
new_level:
  ; Start building the maze, one row per frame
  state, state
  K_0, state
  build_n, build_n
  K_M31, build_n
  rp, rp
  K_ROWS, rp
  pl, pl
  K_ROW1, pl
  pr, pr
  K_ROW1R, pr
  dots_left, dots_left
  drawn, drawn
  scared_t, scared_t
  Z, Z, frame_end

; ---- MAIN FRAME LOOP ----
frame:
  ; 1. Erase actors (hero first, then drones in reverse draw order)
  Z, drawn, erased    ; if drawn <= 0 goto erased
  na, na    ; na = -hpos
  hpos, na
  nv, nv
  poke_ret + 2, poke_ret + 2    ; call poke
  Rret_3, poke_ret + 2
  Z, Z, poke
ret_3:
  na, na    ; na = -ch_tab + 18
  ch_tab + 18, na
  nv, nv    ; nv = -ch_tab + 20
  ch_tab + 20, nv
  poke_ret + 2, poke_ret + 2    ; call poke
  Rret_4, poke_ret + 2
  Z, Z, poke
ret_4:
  na, na    ; na = -ch_tab + 9
  ch_tab + 9, na
  nv, nv    ; nv = -ch_tab + 11
  ch_tab + 11, nv
  poke_ret + 2, poke_ret + 2    ; call poke
  Rret_5, poke_ret + 2
  Z, Z, poke
ret_5:
  na, na    ; na = -ch_tab + 0
  ch_tab + 0, na
  nv, nv    ; nv = -ch_tab + 2
  ch_tab + 2, nv
  poke_ret + 2, poke_ret + 2    ; call poke
  Rret_6, poke_ret + 2
  Z, Z, poke
ret_6:
  drawn, drawn
erased:
  ; 2. Blink phase: bk counts 0..15, bl = 1 for half of it
  K_M1, bk
  t, t    ; t = bk - K_15
  bk, Z
  Z, t
  Z, Z
  K_15, t
  Z, t, bk_ok    ; if t <= 0 goto bk_ok
  bk, bk
bk_ok:
  bl, bl
  K_M1, bl
  t, t    ; t = bk - K_8
  bk, Z
  Z, t
  Z, Z
  K_8, t
  Z, t, bl_ok    ; if t <= 0 goto bl_ok
  bl, bl
bl_ok:
  ; 3. Action button edge (press = 1 - prev)
  a_edge, a_edge
  IN_ACTION, Z
  Z, a_edge
  Z, Z
  prev_a, a_edge    ; a_edge -= prev_a
  prev_a, prev_a
  IN_ACTION, Z
  Z, prev_a
  Z, Z
  ; 4. Dispatch on state
  t, t    ; t = state
  state, Z
  Z, t
  Z, Z
  Z, t, st_build    ; if t <= 0 goto st_build
  K_1, t, st_ready
  K_1, t, st_play
  K_1, t, st_dying
  K_1, t, st_win
  Z, Z, st_over

; ---- STATE BUILD: draw one maze row per frame ----
st_build:
  na, na    ; na = -rp
  rp, na
  peek_ret + 2, peek_ret + 2    ; call peek
  Rret_7, peek_ret + 2
  Z, Z, peek
ret_7:
  w, w    ; w = pv
  pv, Z
  Z, w
  Z, Z
  cnt, cnt
  K_M16, cnt
bcell:
  nv, nv
  K_29, nv
  Z, w, bput    ; sign bit set -> wall
  nv, nv
  K_5, nv
  K_M2, dots_left
bput:
  na, na    ; na = -pl
  pl, na
  poke_ret + 2, poke_ret + 2    ; call poke
  Rret_8, poke_ret + 2
  Z, Z, poke
ret_8:
  na, na    ; na = -pr
  pr, na
  poke_ret + 2, poke_ret + 2    ; call poke
  Rret_9, poke_ret + 2
  Z, Z, poke
ret_9:
  t, t    ; w <<= 1
  w, t
  t, w
  K_M1, pl
  K_1, pr
  K_1, cnt, brow_done
  Z, Z, bcell
brow_done:
  K_M16, pl
  K_M48, pr
  K_M1, rp
  K_1, build_n, build_done
  Z, Z, frame_end
build_done:
  power_blink_ret + 2, power_blink_ret + 2    ; call power_blink
  Rret_10, power_blink_ret + 2
  Z, Z, power_blink
ret_10:
  ; Rover start cell holds no spark
  VRAM + 26 * 32 + 15, VRAM + 26 * 32 + 15
  K_1, dots_left
  reset_actors_ret + 2, reset_actors_ret + 2    ; call reset_actors
  Rret_11, reset_actors_ret + 2
  Z, Z, reset_actors
ret_11:
  state, state
  K_M1, state
  timer, timer
  K_M90, timer
  SND1_NOTE, SND1_NOTE    ; sound ch1: note 40, vol 6, 8 frames
  K_M40, SND1_NOTE
  SND1_VOL, SND1_VOL
  K_M6, SND1_VOL
  SND1_LEN, SND1_LEN
  K_M8, SND1_LEN
  Z, Z, draw_phase

; ---- STATE READY: rover blinks before the round starts ----
st_ready:
  power_blink_ret + 2, power_blink_ret + 2    ; call power_blink
  Rret_12, power_blink_ret + 2
  Z, Z, power_blink
ret_12:
  hcol, hcol
  K_M7, hcol
  Z, bl, rd_c    ; if bl <= 0 goto rd_c
  hcol, hcol
  K_M12, hcol
rd_c:
  K_1, timer, rd_go
  Z, Z, draw_phase
rd_go:
  state, state
  K_M2, state
  SND1_NOTE, SND1_NOTE    ; sound ch1: note 52, vol 6, 8 frames
  K_M52, SND1_NOTE
  SND1_VOL, SND1_VOL
  K_M6, SND1_VOL
  SND1_LEN, SND1_LEN
  K_M8, SND1_LEN
  Z, Z, draw_phase

; ---- STATE PLAY ----
st_play:
  hcol, hcol
  K_M12, hcol
  Z, a_edge, no_pause    ; if a_edge <= 0 goto no_pause
  ; Action toggles pause
  t, t    ; t = -paused
  paused, t
  K_M1, t
  paused, paused    ; paused = t
  t, Z
  Z, paused
  Z, Z
no_pause:
  Z, paused, running    ; if paused <= 0 goto running
  hcol, hcol
  K_M6, hcol
  Z, bl, draw_phase    ; if bl <= 0 goto draw_phase
  hcol, hcol
  K_M12, hcol
  Z, Z, draw_phase
running:
  power_blink_ret + 2, power_blink_ret + 2    ; call power_blink
  Rret_13, power_blink_ret + 2
  Z, Z, power_blink
ret_13:
  ; Overcharge countdown
  Z, scared_t, sc_done    ; if scared_t <= 0 goto sc_done
  K_1, scared_t, sc_end
  Z, Z, sc_done
sc_end:
  ch_tab + 7, ch_tab + 7
  ch_tab + 16, ch_tab + 16
  ch_tab + 25, ch_tab + 25
sc_done:
  ; Steering: remember the last direction held (buffered turn)
  t, t
  K_M1, t
  IN_LEFT, t, k_14    ; IN_LEFT held?
  Z, Z, k_14_n
k_14:
  wdp, wdp
  K_1, wdp
k_14_n:
  t, t
  K_M1, t
  IN_RIGHT, t, k_15    ; IN_RIGHT held?
  Z, Z, k_15_n
k_15:
  wdp, wdp
  K_M1, wdp
k_15_n:
  t, t
  K_M1, t
  IN_UP, t, k_16    ; IN_UP held?
  Z, Z, k_16_n
k_16:
  wdp, wdp
  K_32, wdp
k_16_n:
  t, t
  K_M1, t
  IN_DOWN, t, k_17    ; IN_DOWN held?
  Z, Z, k_17_n
k_17:
  wdp, wdp
  K_M32, wdp
k_17_n:
  K_M1, htick
  t, t    ; t = htick - K_6
  htick, Z
  Z, t
  Z, Z
  K_6, t
  K_M1, t, hero_wait    ; move every 6 frames
  htick, htick
  ; Buffered turn: take it when the cell in that direction is open
  t, t    ; t = wdp
  wdp, Z
  Z, t
  Z, Z
  Z, t, z_18
  Z, Z, nz_19
z_18:
  K_M1, t, nz_19
  Z, Z, no_turn
nz_19:
  na, na
  hpos, na
  wdp, na
  peek_ret + 2, peek_ret + 2    ; call peek
  Rret_20, peek_ret + 2
  Z, Z, peek
ret_20:
  K_15, pv, turn_ok
  Z, Z, no_turn
turn_ok:
  hdp, hdp    ; hdp = wdp
  wdp, Z
  Z, hdp
  Z, Z
  wdp, wdp
no_turn:
  na, na
  hpos, na
  hdp, na
  peek_ret + 2, peek_ret + 2    ; call peek
  Rret_21, peek_ret + 2
  Z, Z, peek
ret_21:
  t, t    ; t = pv
  pv, Z
  Z, t
  Z, Z
  K_15, t, hero_go
  Z, Z, hero_wait
hero_go:
  hdp, Z    ; hpos += hdp
  Z, hpos
  Z, Z
  Z, pv, hero_wait    ; empty cell
  nv, nv    ; na still points at the new cell
  poke_ret + 2, poke_ret + 2    ; call poke
  Rret_22, poke_ret + 2
  Z, Z, poke
ret_22:
  K_1, dots_left
  K_5, pv, eat_dot
  ; Overcharge cell: drones become vulnerable
  addpts, addpts
  K_M5, addpts
  add_score_ret + 2, add_score_ret + 2    ; call add_score
  Rret_23, add_score_ret + 2
  Z, Z, add_score
ret_23:
  scared_t, scared_t
  K_M420, scared_t
  ch_tab + 7, ch_tab + 7
  K_M1, ch_tab + 7
  ch_tab + 16, ch_tab + 16
  K_M1, ch_tab + 16
  ch_tab + 25, ch_tab + 25
  K_M1, ch_tab + 25
  SND1_NOTE, SND1_NOTE    ; sound ch1: note 28, vol 8, 14 frames
  K_M28, SND1_NOTE
  SND1_VOL, SND1_VOL
  K_M8, SND1_VOL
  SND1_LEN, SND1_LEN
  K_M14, SND1_LEN
  Z, Z, eat_done
eat_dot:
  addpts, addpts
  K_M1, addpts
  add_score_ret + 2, add_score_ret + 2    ; call add_score
  Rret_24, add_score_ret + 2
  Z, Z, add_score
ret_24:
  SND0_NOTE, SND0_NOTE    ; sound ch0: note 64, vol 3, 2 frames
  K_M64, SND0_NOTE
  SND0_VOL, SND0_VOL
  K_M3, SND0_VOL
  SND0_LEN, SND0_LEN
  K_M2, SND0_LEN
eat_done:
  Z, dots_left, s_25    ; if dots_left > 0 goto hero_wait
  Z, Z, hero_wait
s_25:
  ; Board cleared!
  state, state
  K_M4, state
  timer, timer
  K_M120, timer
  SND1_NOTE, SND1_NOTE    ; sound ch1: note 61, vol 7, 40 frames
  K_M61, SND1_NOTE
  SND1_VOL, SND1_VOL
  K_M7, SND1_VOL
  SND1_LEN, SND1_LEN
  K_M40, SND1_LEN
hero_wait:
  Z, Z, draw_phase

; ---- STATE DYING: rover flashes crimson/white, then respawn or game over ----
st_dying:
  hcol, hcol
  K_M7, hcol
  Z, bl, dy_c    ; if bl <= 0 goto dy_c
  hcol, hcol
  K_M8, hcol
dy_c:
  K_1, timer, dy_end
  Z, Z, draw_phase
dy_end:
  K_1, lives
  draw_lives_ret + 2, draw_lives_ret + 2    ; call draw_lives
  Rret_26, draw_lives_ret + 2
  Z, Z, draw_lives
ret_26:
  Z, lives, game_over    ; if lives <= 0 goto game_over
  reset_actors_ret + 2, reset_actors_ret + 2    ; call reset_actors
  Rret_27, reset_actors_ret + 2
  Z, Z, reset_actors
ret_27:
  state, state
  K_M1, state
  timer, timer
  K_M60, timer
  Z, Z, draw_phase
game_over:
  state, state
  K_M5, state
  timer, timer
  K_M60, timer
  SND1_NOTE, SND1_NOTE    ; sound ch1: note 13, vol 8, 45 frames
  K_M13, SND1_NOTE
  SND1_VOL, SND1_VOL
  K_M8, SND1_VOL
  SND1_LEN, SND1_LEN
  K_M45, SND1_LEN
  Z, Z, frame_end

; ---- STATE WIN: walls flash white, then a fresh board ----
st_win:
  wc, wc
  K_M29, wc
  Z, bl, wn_c    ; if bl <= 0 goto wn_c
  wc, wc
  K_M23, wc
wn_c:
  recolor_ret + 2, recolor_ret + 2    ; call recolor
  Rret_28, recolor_ret + 2
  Z, Z, recolor
ret_28:
  K_1, timer, wn_end
  Z, Z, draw_phase
wn_end:
  Z, Z, new_level

; ---- STATE GAME OVER: walls pulse crimson/plum; Action restarts ----
st_over:
  wc, wc
  K_M18, wc
  Z, bl, ov_c    ; if bl <= 0 goto ov_c
  wc, wc
  K_M24, wc
ov_c:
  recolor_ret + 2, recolor_ret + 2    ; call recolor
  Rret_29, recolor_ret + 2
  Z, Z, recolor
ret_29:
  Z, timer, ov_wait    ; if timer <= 0 goto ov_wait
  K_1, timer
  Z, Z, frame_end
ov_wait:
  Z, a_edge, frame_end    ; if a_edge <= 0 goto frame_end
  Z, Z, start

; ---- DRAW PHASE: update (when playing) and draw each drone, then the rover ----
draw_phase:
  cbase, cbase
  K_CHTAB, cbase
  ci, ci
  K_M3, ci
ch_loop:
  mc_src, mc_src    ; mc_src = cbase
  cbase, Z
  Z, mc_src
  Z, Z
  mc_dst, mc_dst
  K_CUR, mc_dst
  mc_n, mc_n
  K_M9, mc_n
  memcpy_ret + 2, memcpy_ret + 2    ; call memcpy
  Rret_30, memcpy_ret + 2
  Z, Z, memcpy
ret_30:
  t, t    ; t = state - K_2
  state, Z
  Z, t
  Z, Z
  K_2, t
  Z, t, z_31
  Z, Z, ch_draw
z_31:
  K_M1, t, ch_draw
  Z, paused, s_32    ; if paused > 0 goto ch_draw
  Z, Z, ch_draw
s_32:
  chaser_update_ret + 2, chaser_update_ret + 2    ; call chaser_update
  Rret_33, chaser_update_ret + 2
  Z, Z, chaser_update
ret_33:
ch_draw:
  na, na    ; na = -c_pos
  c_pos, na
  peek_ret + 2, peek_ret + 2    ; call peek
  Rret_34, peek_ret + 2
  Z, Z, peek
ret_34:
  c_under, c_under    ; c_under = pv
  pv, Z
  Z, c_under
  Z, Z
  nv, nv    ; nv = -c_color
  c_color, nv
  Z, c_sc, ch_put    ; if c_sc <= 0 goto ch_put
  nv, nv
  K_3, nv
  t, t    ; t = scared_t - K_120
  scared_t, Z
  Z, t
  Z, Z
  K_120, t
  Z, t, s_35    ; if t > 0 goto ch_put
  Z, Z, ch_put
s_35:
  Z, bl, ch_put    ; if bl <= 0 goto ch_put
  nv, nv
  K_7, nv
ch_put:
  poke_ret + 2, poke_ret + 2    ; call poke
  Rret_36, poke_ret + 2
  Z, Z, poke
ret_36:
  mc_src, mc_src
  K_CUR, mc_src
  mc_dst, mc_dst    ; mc_dst = cbase
  cbase, Z
  Z, mc_dst
  Z, Z
  mc_n, mc_n
  K_M9, mc_n
  memcpy_ret + 2, memcpy_ret + 2    ; call memcpy
  Rret_37, memcpy_ret + 2
  Z, Z, memcpy
ret_37:
  K_M9, cbase
  K_1, ci, ch_done
  Z, Z, ch_loop
ch_done:
  na, na    ; na = -hpos
  hpos, na
  nv, nv    ; nv = -hcol
  hcol, nv
  poke_ret + 2, poke_ret + 2    ; call poke
  Rret_38, poke_ret + 2
  Z, Z, poke
ret_38:
  drawn, drawn
  K_M1, drawn
frame_end:
  ONE, SYNC_VBLANK, frame    ; yield to the next 60 Hz frame

; ---- SUBROUTINE peek: pv = mem[-na] ----
peek:
  pk_rd, pk_rd
  na, pk_rd    ; patch read address
  T, T
pk_rd:
  0, T
  pv, pv    ; pv = -T
  T, pv
peek_ret:
  Z, Z, 0    ; return (patched by caller)

; ---- SUBROUTINE poke: mem[-na] = -nv ----
poke:
  pw_clr, pw_clr
  pw_clr + 1, pw_clr + 1
  pw_set + 1, pw_set + 1
  na, pw_clr
  na, pw_clr + 1
  na, pw_set + 1
pw_clr:
  0, 0
pw_set:
  nv, 0
poke_ret:
  Z, Z, 0    ; return (patched by caller)

; ---- SUBROUTINE memcpy: copy mc_n words from mc_src to mc_dst ----
memcpy:
mc_loop:
  mc_rd, mc_rd    ; mc_rd = mc_src
  mc_src, Z
  Z, mc_rd
  Z, Z
  mc_w1, mc_w1
  mc_w1 + 1, mc_w1 + 1
  mc_w2 + 1, mc_w2 + 1
  mc_dst, Z
  Z, mc_w1
  Z, mc_w1 + 1
  Z, mc_w2 + 1
  Z, Z
  T, T
mc_rd:
  0, T
mc_w1:
  0, 0
mc_w2:
  T, 0
  K_M1, mc_src
  K_M1, mc_dst
  K_1, mc_n, memcpy_ret
  Z, Z, mc_loop
memcpy_ret:
  Z, Z, 0    ; return (patched by caller)

; ---- SUBROUTINE recolor: every wall cell (>= 16) on rows 1..31 becomes colour wc ----
recolor:
  rc_p, rc_p
  K_ROW1, rc_p
  rc_n, rc_n
  K_M992, rc_n
  rc_neg, rc_neg    ; rc_neg = -wc
  wc, rc_neg
rc_loop:
  rc_rd, rc_rd
  rc_w1, rc_w1
  rc_w1 + 1, rc_w1 + 1
  rc_w2 + 1, rc_w2 + 1
  rc_p, Z
  Z, rc_rd
  Z, rc_w1
  Z, rc_w1 + 1
  Z, rc_w2 + 1
  Z, Z
  T, T
rc_rd:
  0, T    ; T = -cell
  K_M15, T, rc_wall    ; T = 15 - cell <= 0 -> wall
  Z, Z, rc_next
rc_wall:
rc_w1:
  0, 0
rc_w2:
  rc_neg, 0
rc_next:
  K_M1, rc_p
  K_1, rc_n, recolor_ret
  Z, Z, rc_loop
recolor_ret:
  Z, Z, 0    ; return (patched by caller)

; ---- SUBROUTINE power_blink: overcharge cells still present alternate white/silver ----
power_blink:
  pb_p, pb_p
  K_PWTAB, pb_p
  pb_n, pb_n
  K_M4, pb_n
pb_loop:
  na, na    ; na = -pb_p
  pb_p, na
  peek_ret + 2, peek_ret + 2    ; call peek
  Rret_39, peek_ret + 2
  Z, Z, peek
ret_39:
  na, na    ; na = -pv
  pv, na
  peek_ret + 2, peek_ret + 2    ; call peek
  Rret_40, peek_ret + 2
  Z, Z, peek
ret_40:
  K_4, pv, pb_skip    ; eaten (0) -> leave it
  nv, nv
  K_6, nv
  Z, bl, pb_put    ; if bl <= 0 goto pb_put
  nv, nv
  K_7, nv
pb_put:
  poke_ret + 2, poke_ret + 2    ; call poke
  Rret_41, poke_ret + 2
  Z, Z, poke
ret_41:
pb_skip:
  K_M1, pb_p
  K_1, pb_n, power_blink_ret
  Z, Z, pb_loop
power_blink_ret:
  Z, Z, 0    ; return (patched by caller)

; ---- SUBROUTINE add_score: score += addpts; one HUD pip per 20 points ----
add_score:
  addpts, Z    ; score += addpts
  Z, score
  Z, Z
  addpts, Z    ; score_sub += addpts
  Z, score_sub
  Z, Z
as_loop:
  t, t    ; t = score_sub - K_20
  score_sub, Z
  Z, t
  Z, Z
  K_20, t
  K_M1, t, add_score_ret
  K_20, score_sub
  na, na    ; na = -pip_ptr
  pip_ptr, na
  nv, nv    ; nv = -pip_col
  pip_col, nv
  poke_ret + 2, poke_ret + 2    ; call poke
  Rret_42, poke_ret + 2
  Z, Z, poke
ret_42:
  K_M1, pip_ptr
  t, t    ; t = pip_ptr - K_PIPEND
  pip_ptr, Z
  Z, t
  Z, Z
  K_PIPEND, t
  K_M1, t, as_loop
  pip_ptr, pip_ptr
  K_PIP0, pip_ptr
  K_M1, pip_col
  t, t    ; t = pip_col - K_15
  pip_col, Z
  Z, t
  Z, Z
  K_15, t
  Z, t, as_loop    ; if t <= 0 goto as_loop
  pip_col, pip_col
  K_M9, pip_col
  Z, Z, as_loop
add_score_ret:
  Z, Z, 0    ; return (patched by caller)

; ---- SUBROUTINE draw_lives: cyan pips at (1,0) (3,0) (5,0) ----
draw_lives:
  VRAM + 1, VRAM + 1
  VRAM + 3, VRAM + 3
  VRAM + 5, VRAM + 5
  t, t    ; t = lives
  lives, Z
  Z, t
  Z, Z
  Z, t, draw_lives_ret    ; if t <= 0 goto draw_lives_ret
  K_M12, VRAM + 1
  K_1, t, draw_lives_ret
  K_M12, VRAM + 3
  K_1, t, draw_lives_ret
  K_M12, VRAM + 5
draw_lives_ret:
  Z, Z, 0    ; return (patched by caller)

; ---- SUBROUTINE reset_actors: rover and drones back to their start cells ----
reset_actors:
  hpos, hpos
  K_HSTART, hpos
  hdp, hdp
  K_1, hdp
  wdp, wdp
  htick, htick
  scared_t, scared_t
  mc_src, mc_src
  K_CHINIT, mc_src
  mc_dst, mc_dst
  K_CHTAB, mc_dst
  mc_n, mc_n
  K_M27, mc_n
  memcpy_ret + 2, memcpy_ret + 2    ; call memcpy
  Rret_43, memcpy_ret + 2
  Z, Z, memcpy
ret_43:
reset_actors_ret:
  Z, Z, 0    ; return (patched by caller)

; ---- SUBROUTINE collide: current drone vs rover ----
collide:
  t, t    ; t = c_pos - hpos
  c_pos, Z
  Z, t
  Z, Z
  hpos, t
  Z, t, z_44
  Z, Z, collide_ret
z_44:
  K_M1, t, collide_ret
  Z, c_sc, cl_kill    ; if c_sc <= 0 goto cl_kill
  ; Scared drone rammed: bonus, back to its dock
  c_pos, c_pos    ; c_pos = c_home
  c_home, Z
  Z, c_pos
  Z, Z
  c_sc, c_sc
  c_dp, c_dp
  c_tick, c_tick
  addpts, addpts
  K_M20, addpts
  add_score_ret + 2, add_score_ret + 2    ; call add_score
  Rret_45, add_score_ret + 2
  Z, Z, add_score
ret_45:
  SND1_NOTE, SND1_NOTE    ; sound ch1: note 70, vol 8, 6 frames
  K_M70, SND1_NOTE
  SND1_VOL, SND1_VOL
  K_M8, SND1_VOL
  SND1_LEN, SND1_LEN
  K_M6, SND1_LEN
  Z, Z, collide_ret
cl_kill:
  state, state
  K_M3, state
  timer, timer
  K_M60, timer
  SND1_NOTE, SND1_NOTE    ; sound ch1: note 22, vol 9, 30 frames
  K_M22, SND1_NOTE
  SND1_VOL, SND1_VOL
  K_M9, SND1_VOL
  SND1_LEN, SND1_LEN
  K_M30, SND1_LEN
collide_ret:
  Z, Z, 0    ; return (patched by caller)

; ---- SUBROUTINE try_dir: score candidate (td_dp, td_s); keep the best open one ----
try_dir:
  na, na
  c_pos, na
  td_dp, na
  peek_ret + 2, peek_ret + 2    ; call peek
  Rret_46, peek_ret + 2
  Z, Z, peek
ret_46:
  K_15, pv, td_open
  Z, Z, try_dir_ret
td_open:
  Z, c_sc, td_chase    ; if c_sc <= 0 goto td_chase
  ; Scared: flee (invert the preference)
  t, t    ; t = -td_s
  td_s, t
  td_s, td_s    ; td_s = t
  t, Z
  Z, td_s
  Z, Z
td_chase:
  Z, rnd, td_rev    ; if rnd <= 0 goto td_rev
  td_s, td_s    ; Drifter: random preference
  IN_RANDOM, td_s
td_rev:
  t, t    ; t = td_dp
  td_dp, Z
  Z, t
  Z, Z
  c_dp, Z    ; t += c_dp
  Z, t
  Z, Z
  Z, t, z_47
  Z, Z, td_fwd
z_47:
  K_M1, t, td_fwd
  K_100000, td_s    ; turning back is a last resort
td_fwd:
  t, t    ; t = best_s - td_s
  best_s, Z
  Z, t
  Z, Z
  td_s, t
  Z, t, s_48    ; if t > 0 goto try_dir_ret
  Z, Z, try_dir_ret
s_48:
  best_s, best_s    ; best_s = td_s
  td_s, Z
  Z, best_s
  Z, Z
  best_dp, best_dp    ; best_dp = td_dp
  td_dp, Z
  Z, best_dp
  Z, Z
try_dir_ret:
  Z, Z, 0    ; return (patched by caller)

; ---- SUBROUTINE chaser_update: move the current drone one cell when its timer fires ----
chaser_update:
  collide_ret + 2, collide_ret + 2    ; call collide
  Rret_49, collide_ret + 2
  Z, Z, collide
ret_49:
  K_M1, c_tick
  per, per    ; per = c_period
  c_period, Z
  Z, per
  Z, Z
  Z, c_sc, cu_per    ; if c_sc <= 0 goto cu_per
  per, per
  K_M13, per
cu_per:
  t, t    ; t = c_tick - per
  c_tick, Z
  Z, t
  Z, Z
  per, t
  K_M1, t, chaser_update_ret
  c_tick, c_tick
  ; Target = rover (Cutter: 3 cells ahead of it)
  tpos, tpos    ; tpos = hpos
  hpos, Z
  Z, tpos
  Z, Z
  t, t    ; t = c_kind
  c_kind, Z
  Z, t
  Z, Z
  Z, t, cu_tgt    ; if t <= 0 goto cu_tgt
  K_1, t, cu_amb
  Z, Z, cu_tgt
cu_amb:
  hdp, Z    ; tpos += hdp
  Z, tpos
  Z, Z
  hdp, Z    ; tpos += hdp
  Z, tpos
  Z, Z
  hdp, Z    ; tpos += hdp
  Z, tpos
  Z, Z
cu_tgt:
  ; rnd = 1 (random step) for the Drifter, and on ~1 step in 8 for the others; never when scared
  rnd, rnd
  Z, c_sc, s_50    ; if c_sc > 0 goto cu_nr
  Z, Z, cu_nr
s_50:
  t, t
  IN_RANDOM, t
  K_M4000, t    ; t > 0 with probability 4000/32768
  T, T    ; T = c_kind - K_2
  c_kind, Z
  Z, T
  Z, Z
  K_2, T
  Z, T, z_51
  Z, Z, cu_rk
z_51:
  K_M1, T, cu_rk
  t, t
  K_M1, t
cu_rk:
  Z, t, cu_nr    ; if t <= 0 goto cu_nr
  rnd, rnd
  K_M1, rnd
cu_nr:
  ; sr = 32*(tx - x), sd = 32*(ty - y): greedy step toward the target
  cx_in, cx_in    ; cx_in = tpos
  tpos, Z
  Z, cx_in
  Z, Z
  colx_ret + 2, colx_ret + 2    ; call colx
  Rret_52, colx_ret + 2
  Z, Z, colx
ret_52:
  dxv, dxv    ; dxv = cx
  cx, Z
  Z, dxv
  Z, Z
  cx_in, cx_in    ; cx_in = c_pos
  c_pos, Z
  Z, cx_in
  Z, Z
  colx_ret + 2, colx_ret + 2    ; call colx
  Rret_53, colx_ret + 2
  Z, Z, colx
ret_53:
  cx, dxv    ; dxv = target x - drone x
  sr, sr    ; sr = dxv
  dxv, Z
  Z, sr
  Z, Z
  T, T
  sr, T
  T, sr
  T, T
  sr, T
  T, sr
  T, T
  sr, T
  T, sr
  T, T
  sr, T
  T, sr
  T, T
  sr, T
  T, sr
  sd, sd    ; sd = tpos - c_pos
  tpos, Z
  Z, sd
  Z, Z
  c_pos, sd
  dxv, sd    ; sd -= dxv
  best_s, best_s
  K_10000000, best_s
  best_dp, best_dp
  td_dp, td_dp
  K_M1, td_dp
  td_s, td_s    ; td_s = sr
  sr, Z
  Z, td_s
  Z, Z
  try_dir_ret + 2, try_dir_ret + 2    ; call try_dir
  Rret_54, try_dir_ret + 2
  Z, Z, try_dir
ret_54:
  td_dp, td_dp
  K_M32, td_dp
  td_s, td_s    ; td_s = sd
  sd, Z
  Z, td_s
  Z, Z
  try_dir_ret + 2, try_dir_ret + 2    ; call try_dir
  Rret_55, try_dir_ret + 2
  Z, Z, try_dir
ret_55:
  td_dp, td_dp
  K_1, td_dp
  td_s, td_s    ; td_s = -sr
  sr, td_s
  try_dir_ret + 2, try_dir_ret + 2    ; call try_dir
  Rret_56, try_dir_ret + 2
  Z, Z, try_dir
ret_56:
  td_dp, td_dp
  K_32, td_dp
  td_s, td_s    ; td_s = -sd
  sd, td_s
  try_dir_ret + 2, try_dir_ret + 2    ; call try_dir
  Rret_57, try_dir_ret + 2
  Z, Z, try_dir
ret_57:
  best_dp, Z    ; c_pos += best_dp
  Z, c_pos
  Z, Z
  c_dp, c_dp    ; c_dp = best_dp
  best_dp, Z
  Z, c_dp
  Z, Z
  collide_ret + 2, collide_ret + 2    ; call collide
  Rret_58, collide_ret + 2
  Z, Z, collide
ret_58:
chaser_update_ret:
  Z, Z, 0    ; return (patched by caller)

; ---- SUBROUTINE colx: cx = column of VRAM address cx_in ----
colx:
  cx, cx    ; cx = cx_in
  cx_in, Z
  Z, cx
  Z, Z
  K_PVRAM, cx
  K_M1, cx    ; work with x + 1 so the loop test is <= 0
cx_loop:
  K_32, cx, cx_done
  Z, Z, cx_loop
cx_done:
  K_M31, cx
colx_ret:
  Z, Z, 0    ; return (patched by caller)

; ---- DATA ----
ONE: .word 1
; Maze wall bitmap, rows 1..31: bit 31-x set = wall at column x (left half, mirrored); bit 0 = sentinel
maze_rows:
  .word -65535    ; y= 1 ################################
  .word -2147287039    ; y= 2 #.............####.............#
  .word -1078263807    ; y= 3 #.#######.###.####.###.#######.#
  .word -1078263807    ; y= 4 #.#######.###.####.###.#######.#
  .word -1078263807    ; y= 5 #.#######.###.####.###.#######.#
  .word -2147483647    ; y= 6 #..............................#
  .word -1141178367    ; y= 7 #.###.#######.####.#######.###.#
  .word -1141178367    ; y= 8 #.###.#######.####.#######.###.#
  .word -1141178367    ; y= 9 #.###.#######.####.#######.###.#
  .word -2088763391    ; y=10 #.....###..............###.....#
  .word -71630847    ; y=11 #####.###.###.####.###.###.#####
  .word -71630847    ; y=12 #####.###.###.####.###.###.#####
  .word -71630847    ; y=13 #####.###.###.####.###.###.#####
  .word -134217727    ; y=14 #####......................#####
  .word -67436543    ; y=15 #####.#######.####.#######.#####
  .word -67436543    ; y=16 #####.#######.####.#######.#####
  .word -67436543    ; y=17 #####.#######.####.#######.#####
  .word -2147287039    ; y=18 #.............####.............#
  .word -1078263807    ; y=19 #.#######.###.####.###.#######.#
  .word -1078263807    ; y=20 #.#######.###.####.###.#######.#
  .word -1078263807    ; y=21 #.#######.###.####.###.#######.#
  .word -2147483647    ; y=22 #..............................#
  .word -1145110527    ; y=23 #.###.###.############.###.###.#
  .word -1145110527    ; y=24 #.###.###.############.###.###.#
  .word -1145110527    ; y=25 #.###.###.############.###.###.#
  .word -2143813631    ; y=26 #.........###......###.........#
  .word -1074069503    ; y=27 #.###########.####.###########.#
  .word -1074069503    ; y=28 #.###########.####.###########.#
  .word -1074069503    ; y=29 #.###########.####.###########.#
  .word -2147483647    ; y=30 #..............................#
  .word -65535    ; y=31 ################################
; Overcharge cell addresses
pw_tab:
  .word VRAM + 2 * 32 + 1
  .word VRAM + 2 * 32 + 30
  .word VRAM + 22 * 32 + 1
  .word VRAM + 22 * 32 + 30
; Drone start records: pos, dp, under, colour, kind, tick, period, scared, home
ch_init:
  .word VRAM + 14 * 32 + 14, -1, 0, 8, 0, 0, 8, 0, VRAM + 14 * 32 + 14    ; Hunter (crimson): heads straight for the rover
  .word VRAM + 14 * 32 + 17, 1, 0, 9, 1, 0, 8, 0, VRAM + 14 * 32 + 17    ; Cutter (orange): aims 3 cells ahead of the rover
  .word VRAM + 14 * 32 + 16, 1, 0, 14, 2, 0, 7, 0, VRAM + 14 * 32 + 16    ; Drifter (magenta): wanders at random
ch_tab:
  .fill 27, 0
; Current drone working copy (same layout as a record)
cur:
c_pos: .word 0
c_dp: .word 0
c_under: .word 0
c_color: .word 0
c_kind: .word 0
c_tick: .word 0
c_period: .word 0
c_sc: .word 0
c_home: .word 0
; Variables
Z: .word 0
T: .word 0
t: .word 0
w: .word 0
ptr: .word 0
cnt: .word 0
na: .word 0
nv: .word 0
pv: .word 0
rnd: .word 0
state: .word 0
timer: .word 0
drawn: .word 0
bk: .word 0
bl: .word 0
a_edge: .word 0
prev_a: .word 0
paused: .word 0
lives: .word 0
score: .word 0
score_sub: .word 0
addpts: .word 0
pip_ptr: .word 0
pip_col: .word 0
dots_left: .word 0
scared_t: .word 0
build_n: .word 0
rp: .word 0
pl: .word 0
pr: .word 0
wc: .word 0
hcol: .word 0
hpos: .word 0
hdp: .word 0
wdp: .word 0
htick: .word 0
cbase: .word 0
ci: .word 0
mc_src: .word 0
mc_dst: .word 0
mc_n: .word 0
rc_p: .word 0
rc_n: .word 0
rc_neg: .word 0
pb_p: .word 0
pb_n: .word 0
per: .word 0
tpos: .word 0
cx: .word 0
cx_in: .word 0
dxv: .word 0
sr: .word 0
sd: .word 0
best_s: .word 0
best_dp: .word 0
td_dp: .word 0
td_s: .word 0
; Constants
K_VRAM: .word -(VRAM)
K_M1024: .word -1024
Rret_1: .word -ret_1
K_M1: .word -1
K_1: .word 1
K_M3: .word -3
K_PIP0: .word -(VRAM + 8)
K_M10: .word -10
Rret_2: .word -ret_2
K_0: .word 0
K_M31: .word -31
K_ROWS: .word -(maze_rows)
K_ROW1: .word -(VRAM + 32)
K_ROW1R: .word -(VRAM + 63)
Rret_3: .word -ret_3
Rret_4: .word -ret_4
Rret_5: .word -ret_5
Rret_6: .word -ret_6
K_15: .word 15
K_8: .word 8
Rret_7: .word -ret_7
K_M16: .word -16
K_29: .word 29
K_5: .word 5
K_M2: .word -2
Rret_8: .word -ret_8
Rret_9: .word -ret_9
K_M48: .word -48
Rret_10: .word -ret_10
Rret_11: .word -ret_11
K_M90: .word -90
K_M40: .word -40
K_M6: .word -6
K_M8: .word -8
Rret_12: .word -ret_12
K_M7: .word -7
K_M12: .word -12
K_M52: .word -52
Rret_13: .word -ret_13
K_32: .word 32
K_M32: .word -32
K_6: .word 6
Rret_20: .word -ret_20
Rret_21: .word -ret_21
Rret_22: .word -ret_22
K_M5: .word -5
Rret_23: .word -ret_23
K_M420: .word -420
K_M28: .word -28
K_M14: .word -14
Rret_24: .word -ret_24
K_M64: .word -64
K_M4: .word -4
K_M120: .word -120
K_M61: .word -61
Rret_26: .word -ret_26
Rret_27: .word -ret_27
K_M60: .word -60
K_M13: .word -13
K_M45: .word -45
K_M29: .word -29
K_M23: .word -23
Rret_28: .word -ret_28
K_M18: .word -18
K_M24: .word -24
Rret_29: .word -ret_29
K_CHTAB: .word -(ch_tab)
K_CUR: .word -(cur)
K_M9: .word -9
Rret_30: .word -ret_30
K_2: .word 2
Rret_33: .word -ret_33
Rret_34: .word -ret_34
K_3: .word 3
K_120: .word 120
K_7: .word 7
Rret_36: .word -ret_36
Rret_37: .word -ret_37
Rret_38: .word -ret_38
K_M992: .word -992
K_M15: .word -15
K_PWTAB: .word -(pw_tab)
Rret_39: .word -ret_39
Rret_40: .word -ret_40
K_4: .word 4
Rret_41: .word -ret_41
K_20: .word 20
Rret_42: .word -ret_42
K_PIPEND: .word VRAM + 32
K_HSTART: .word -(VRAM + 26 * 32 + 15)
K_CHINIT: .word -(ch_init)
K_M27: .word -27
Rret_43: .word -ret_43
K_M20: .word -20
Rret_45: .word -ret_45
K_M70: .word -70
K_M22: .word -22
K_M30: .word -30
Rret_46: .word -ret_46
K_100000: .word 100000
Rret_49: .word -ret_49
K_M4000: .word -4000
Rret_52: .word -ret_52
Rret_53: .word -ret_53
K_10000000: .word 10000000
Rret_54: .word -ret_54
Rret_55: .word -ret_55
Rret_56: .word -ret_56
Rret_57: .word -ret_57
Rret_58: .word -ret_58
K_PVRAM: .word VRAM
