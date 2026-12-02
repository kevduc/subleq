; @title: Drone Siege
; @icon: 808-090-0C0
; @desc: Take cover behind destructible barriers and hold off waves of drones. Left/Right move, Space fires.
; ============================================================================
; DRONE SIEGE (an original fixed shooter)
; ============================================================================
; A 6x4 formation of drones marches side to side, dropping a row at each edge,
; and gets faster as it thins out. Shoot them all to bring the next, faster
; wave. Bombs cost a life; 3 lives. If the drones reach your row it is over.
; Three barriers absorb shots and bombs one tile at a time and rebuild each wave.
;
; Row 0: score pips (left, lime) and lives (right, cyan).
; Controls: Left/Right move, Space fires (one shot at a time), Space restarts.
; ============================================================================

.const SHIP = 12                  ; cyan
.const SHOT = 7                   ; white
.const BOMB = 10                  ; yellow
.const BARRIER = 13               ; indigo, above all projectile and ship colors
.const COLS = 6
.const ROWS = 4
.const SHIP_Y = 29                ; ship occupies rows 29 (tip) and 30 (base)
.const BARRIER_TOP = VRAM + 24 * 32
.const BARRIER_MID = BARRIER_TOP + 32
.const BARRIER_BASE = BARRIER_MID + 32

new_game:
  score, score
  lives, lives
  =-3, lives
  wave, wave

new_wave:
  ; clear the screen
  ptr, ptr
  =-VRAM, ptr
  cnt, cnt
  =-1024, cnt
cls_loop:
  cs_op, cs_op
  cs_op + 1, cs_op + 1
  Z, Z
  ptr, Z
  Z, cs_op
  Z, cs_op + 1
cs_op:
  0, 0
  =-1, ptr
  =1, cnt, cls_done
  Z, Z, cls_loop
cls_done:
  ; every drone alive
  ptr, ptr
  =-alive, ptr
  cnt, cnt
  =-(COLS * ROWS), cnt
alive_loop:
  al_c, al_c
  al_c + 1, al_c + 1
  Z, Z
  ptr, Z
  Z, al_c
  Z, al_c + 1
al_c:
  0, 0
  al_w + 1, al_w + 1
  Z, Z
  ptr, Z
  Z, al_w + 1
al_w:
  =-1, 0
  =-1, ptr
  =1, cnt, build_barriers
  Z, Z, alive_loop
build_barriers:
  ; Read each barrier tile's VRAM address and paint it on the cleared screen.
  barrier_read, barrier_read
  =-barrier_tiles, barrier_read
  cnt, cnt
  =-(barrier_tiles_end - barrier_tiles), cnt
barrier_loop:
  T, T
barrier_read:
  0, T
  barrier_write + 1, barrier_write + 1
  T, barrier_write + 1
barrier_write:
  =-BARRIER, 0
  =-1, barrier_read
  =1, cnt, alive_done
  Z, Z, barrier_loop
alive_done:
  alive_n, alive_n
  =-(COLS * ROWS), alive_n
  fx, fx
  =-1, fx
  fy, fy
  =-2, fy
  fdir, fdir
  =-1, fdir
  shot_on, shot_on
  bomb_on, bomb_on
  bomb_timer, bomb_timer
  =-90, bomb_timer
  shipx, shipx
  =-14, shipx
  ret_speed + 2, ret_speed + 2
  =-nw_speed_done, ret_speed + 2
  Z, Z, set_speed
nw_speed_done:
  ftimer, ftimer
  Z, Z
  fstep, Z
  Z, ftimer
  ret_form + 2, ret_form + 2
  =-nw_ship, ret_form + 2
  form_erase, form_erase
  Z, Z, draw_formation
nw_ship:
  ship_col, ship_col
  =-SHIP, ship_col
  ret_ship + 2, ret_ship + 2
  =-nw_hud, ret_ship + 2
  Z, Z, draw_ship
nw_hud:
  ret_hud + 2, ret_hud + 2
  =-frame, ret_hud + 2
  Z, Z, draw_hud

; ============================================================================
; MAIN LOOP
; ============================================================================
frame:
  ; ---- ship: one pixel every 2 frames ------------------------------------
  =1, ship_wait, ship_input
  Z, Z, fire
ship_input:
  ship_wait, ship_wait
  =-2, ship_wait
  T, T
  =-1, T
  IN_LEFT, T, ship_left
  T, T
  =-1, T
  IN_RIGHT, T, ship_right
  Z, Z, fire
ship_left:
  T, T
  Z, Z
  shipx, Z
  Z, T
  =0, T, fire                      ; shipx <= 0
  ret_ship + 2, ret_ship + 2
  =-sl_move, ret_ship + 2
  ship_col, ship_col
  Z, Z, draw_ship                  ; erase (color 0)
sl_move:
  =1, shipx
  Z, Z, ship_redraw
ship_right:
  T, T
  =-29, T
  shipx, T, fire                   ; 29 - shipx <= 0
  ret_ship + 2, ret_ship + 2
  =-sr_move, ret_ship + 2
  ship_col, ship_col
  Z, Z, draw_ship
sr_move:
  =-1, shipx
ship_redraw:
  ship_col, ship_col
  =-SHIP, ship_col
  ret_ship + 2, ret_ship + 2
  =-fire, ret_ship + 2
  Z, Z, draw_ship

  ; ---- fire: a fresh Space press, one shot on screen at a time ------------
fire:
  T, T
  =-1, T
  IN_ACTION, T, fire_held
  act_prev, act_prev
  Z, Z, shot
fire_held:
  T, T
  Z, Z
  act_prev, Z
  Z, T
  act_prev, act_prev
  =-1, act_prev
  =0, T, fire_new                  ; not held last frame
  Z, Z, shot
fire_new:
  T, T
  Z, Z
  shot_on, Z
  Z, T
  =0, T, fire_go                   ; no shot in flight
  Z, Z, shot
fire_go:
  shot_on, shot_on
  =-1, shot_on
  sx, sx
  Z, Z
  shipx, Z
  Z, sx
  =-1, sx                          ; from the ship's tip
  sy, sy
  =-(SHIP_Y), sy
  SND0_NOTE, SND0_NOTE
  =-64, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-6, SND0_VOL
  SND0_LEN, SND0_LEN
  =-3, SND0_LEN

  ; ---- shot: up one pixel per frame --------------------------------------
shot:
  T, T
  Z, Z
  shot_on, Z
  Z, T
  =0, T, bomb                      ; nothing in flight
  ; erase the old pixel (only if it is still the shot)
  px, px
  Z, Z
  sx, Z
  Z, px
  py, py
  Z, Z
  sy, Z
  Z, py
  ret_peek + 2, ret_peek + 2
  =-shot_old, ret_peek + 2
  Z, Z, peek
shot_old:
  T, T
  Z, Z
  pv, Z
  Z, T
  =SHOT, T, shot_old2              ; pv - SHOT <= 0 ?
  Z, Z, shot_up
shot_old2:
  T, T
  =-SHOT, T
  pv, T, shot_erase                ; SHOT - pv <= 0 too -> it is the shot
  Z, Z, shot_up
shot_erase:
  p_col, p_col
  ret_plot + 2, ret_plot + 2
  =-shot_up, ret_plot + 2
  Z, Z, plot_at
shot_up:
  =1, sy
  T, T
  Z, Z
  sy, Z
  Z, T
  =1, T, shot_gone                 ; sy <= 1: off the top
  py, py
  Z, Z
  sy, Z
  Z, py
  ret_peek + 2, ret_peek + 2
  =-shot_check, ret_peek + 2
  Z, Z, peek
shot_check:
  T, T
  Z, Z
  pv, Z
  Z, T
  =0, T, shot_draw                 ; empty: keep flying
  ; A drone color scores a hit. Barriers and other objects stop the shot.
  T, T
  Z, Z
  pv, Z
  Z, T
  =BOMB, T, shot_hit_lo            ; pv <= BOMB ?
  =(SHIP - BOMB), T, shot_gone     ; shot/ship colors just stop
  ret_plot + 2, ret_plot + 2
  =-shot_gone, ret_plot + 2
  Z, Z, break_barrier
shot_hit_lo:
  T, T
  =-BOMB, T
  pv, T, shot_gone                 ; pv == BOMB: shots and bombs cancel out
  Z, Z, hit_drone
shot_draw:
  p_col, p_col
  =-SHOT, p_col
  ret_plot + 2, ret_plot + 2
  =-bomb, ret_plot + 2
  Z, Z, plot_at
shot_gone:
  shot_on, shot_on
  Z, Z, bomb

hit_drone:
  ; which drone? col = (sx - fx) div 5, row = (sy - fy) div 3
  shot_on, shot_on
  hc, hc
  T, T
  Z, Z
  sx, Z
  Z, T
  fx, T                            ; T = sx - fx
  =-1, T                           ; + 1: offsets 0..4 -> column 0, 5..9 -> column 1, ...
hd_col:
  =5, T, hd_col_done
  =-1, hc
  Z, Z, hd_col
hd_col_done:
  hr, hr
  T, T
  Z, Z
  sy, Z
  Z, T
  fy, T                            ; T = sy - fy
  =-1, T                           ; + 1: offsets 0..2 -> row 0, 3..5 -> row 1, ...
hd_row:
  =3, T, hd_row_done
  =-1, hr
  Z, Z, hd_row
hd_row_done:
  ; mark it dead: alive[hr * 6 + hc] = 0
  di, di
  Z, Z
  hr, Z
  Z, di
  Z, di                            ; 2 hr
  Z, di                            ; 3 hr
  Z, Z
  di, Z
  Z, di                            ; 6 hr
  Z, Z
  hc, Z
  Z, di                            ; + hc
  kill_op, kill_op
  kill_op + 1, kill_op + 1
  =-alive, kill_op
  =-alive, kill_op + 1
  Z, Z
  di, Z
  Z, kill_op
  Z, kill_op + 1
kill_op:
  0, 0
  =1, alive_n
  ; erase it: sprite at (fx + 5 hc, fy + 3 hr) in black
  spx, spx
  Z, Z
  fx, Z
  Z, spx
  T, T
  Z, Z
  hc, Z
  Z, T
hd_spx:
  =0, T, hd_spx_done
  =-5, spx
  =1, T
  Z, Z, hd_spx
hd_spx_done:
  spy, spy
  Z, Z
  fy, Z
  Z, spy
  T, T
  Z, Z
  hr, Z
  Z, T
hd_spy:
  =0, T, hd_spy_done
  =-3, spy
  =1, T
  Z, Z, hd_spy
hd_spy_done:
  sp_col, sp_col
  ret_sprite + 2, ret_sprite + 2
  =-hd_score, ret_sprite + 2
  Z, Z, draw_sprite
hd_score:
  =-1, score
  SND2_NOTE, SND2_NOTE
  =-30, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-10, SND2_VOL
  SND2_LEN, SND2_LEN
  =-6, SND2_LEN
  ret_speed + 2, ret_speed + 2
  =-hd_hud, ret_speed + 2
  Z, Z, set_speed
hd_hud:
  ret_hud + 2, ret_hud + 2
  =-hd_wave_check, ret_hud + 2
  Z, Z, draw_hud
hd_wave_check:
  T, T
  Z, Z
  alive_n, Z
  Z, T
  =0, T, wave_cleared
  Z, Z, bomb

wave_cleared:
  SND1_NOTE, SND1_NOTE
  =-64, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-10, SND1_VOL
  SND1_LEN, SND1_LEN
  =-30, SND1_LEN
  =-1, wave
  wf, wf
  =-45, wf
  ret_wait + 2, ret_wait + 2
  =-new_wave, ret_wait + 2
  Z, Z, wait_frames

  ; ---- bombs: one at a time, dropped from a random column ------------------
bomb:
  T, T
  Z, Z
  bomb_on, Z
  Z, T
  =0, T, bomb_maybe_spawn
  =1, bomb_wait, bomb_move         ; falls one pixel every 2 frames
  Z, Z, march
bomb_move:
  bomb_wait, bomb_wait
  =-2, bomb_wait
  px, px
  Z, Z
  bx, Z
  Z, px
  py, py
  Z, Z
  by, Z
  Z, py
  ret_peek + 2, ret_peek + 2
  =-bomb_old, ret_peek + 2
  Z, Z, peek
bomb_old:
  T, T
  Z, Z
  pv, Z
  Z, T
  =BOMB, T, bomb_old2
  Z, Z, bomb_down
bomb_old2:
  T, T
  =-BOMB, T
  pv, T, bomb_erase
  Z, Z, bomb_down
bomb_erase:
  p_col, p_col
  ret_plot + 2, ret_plot + 2
  =-bomb_down, ret_plot + 2
  Z, Z, plot_at
bomb_down:
  =-1, by
  T, T
  =-31, T
  by, T, bomb_gone                 ; 31 - by <= 0: hit the ground
  py, py
  Z, Z
  by, Z
  Z, py
  ret_peek + 2, ret_peek + 2
  =-bomb_check, ret_peek + 2
  Z, Z, peek
bomb_check:
  T, T
  Z, Z
  pv, Z
  Z, T
  =0, T, bomb_draw                 ; empty
  T, T
  Z, Z
  pv, Z
  Z, T
  =SHIP, T, bomb_ship_lo
  ret_plot + 2, ret_plot + 2
  =-bomb_gone, ret_plot + 2
  Z, Z, break_barrier
bomb_ship_lo:
  T, T
  =-SHIP, T
  pv, T, ship_hit                  ; pv == SHIP
  Z, Z, bomb_gone                  ; something else: the bomb fizzles
bomb_draw:
  p_col, p_col
  =-BOMB, p_col
  ret_plot + 2, ret_plot + 2
  =-march, ret_plot + 2
  Z, Z, plot_at
bomb_gone:
  bomb_on, bomb_on
  bomb_timer, bomb_timer
  =-40, bomb_timer
  Z, Z, march

bomb_maybe_spawn:
  =1, bomb_timer, bomb_spawn
  Z, Z, march
bomb_spawn:
  bomb_timer, bomb_timer
  =-15, bomb_timer                 ; retry soon if this column is empty
  ; c = random mod 6
  T, T
  IN_RANDOM, T
  r, r
  T, r
bs_mod1024:
  T, T
  =-1023, T
  r, T, bs_m1
  Z, Z, bs_mod6
bs_m1:
  T, T
  =-1024, T
  r, T, bs_m2
  Z, Z, bs_mod6
bs_m2:
  =1024, r
  Z, Z, bs_mod1024
bs_mod6:
  T, T
  =-5, T
  r, T, bs_m6                      ; 5 - r <= 0 -> r >= 5
  Z, Z, bs_col
bs_m6:
  T, T
  =-6, T
  r, T, bs_take6                   ; 6 - r <= 0 -> r >= 6
  Z, Z, bs_col
bs_take6:
  =6, r
  Z, Z, bs_mod6
bs_col:
  ; lowest living drone in column r: rows 3, 2, 1, 0
  hr, hr
  =-3, hr
bs_row:
  di, di
  Z, Z
  hr, Z
  Z, di
  Z, di
  Z, di                            ; 3 hr
  Z, Z
  di, Z
  Z, di                            ; 6 hr
  Z, Z
  r, Z
  Z, di                            ; + column
  rd_alive, rd_alive
  =-alive, rd_alive
  Z, Z
  di, Z
  Z, rd_alive
  T, T
rd_alive:
  0, T                             ; T = -alive[di]
  =-1, T, bs_found                 ; T + 1 <= 0 -> alive
  T, T
  Z, Z
  hr, Z
  Z, T
  =0, T, march                     ; checked row 0: column empty
  =1, hr
  Z, Z, bs_row
bs_found:
  ; bomb starts just below that drone: (fx + 5r + 1, fy + 3 hr + 2)
  bx, bx
  Z, Z
  fx, Z
  Z, bx
  =-1, bx
  T, T
  Z, Z
  r, Z
  Z, T
bs_bx:
  =0, T, bs_bx_done
  =-5, bx
  =1, T
  Z, Z, bs_bx
bs_bx_done:
  by, by
  Z, Z
  fy, Z
  Z, by
  =-1, by                          ; the move below adds the second row
  T, T
  Z, Z
  hr, Z
  Z, T
bs_by:
  =0, T, bs_by_done
  =-3, by
  =1, T
  Z, Z, bs_by
bs_by_done:
  bomb_on, bomb_on
  =-1, bomb_on
  bomb_wait, bomb_wait

  ; ---- formation march ---------------------------------------------------------
march:
  =1, ftimer, march_step
  Z, Z, sync
march_step:
  ftimer, ftimer
  Z, Z
  fstep, Z
  Z, ftimer
  ; march beat: two alternating low notes
  SND1_NOTE, SND1_NOTE
  =-16, SND1_NOTE
  T, T
  Z, Z
  beat, Z
  Z, T
  =0, T, beat_a
  SND1_NOTE, SND1_NOTE
  =-13, SND1_NOTE
beat_a:
  T, T
  Z, Z
  beat, Z
  Z, T
  beat, beat
  =-1, beat
  T, beat                          ; beat = 1 - beat
  SND1_VOL, SND1_VOL
  =-5, SND1_VOL
  SND1_LEN, SND1_LEN
  =-4, SND1_LEN
  ; erase, move, redraw
  ret_form + 2, ret_form + 2
  =-march_edges, ret_form + 2
  form_erase, form_erase
  =-1, form_erase
  Z, Z, draw_formation
march_edges:
  ; columns in use: minc .. maxc
  ret_span + 2, ret_span + 2
  =-march_dir, ret_span + 2
  Z, Z, formation_span
march_dir:
  T, T
  Z, Z
  fdir, Z
  Z, T
  =0, T, march_left
  ; moving right: right edge = fx + 5 maxc + 2 >= 31 -> drop
  T, T
  Z, Z
  edge_r, Z
  Z, T
  =30, T, march_go                 ; edge_r <= 30 -> room
  Z, Z, march_drop
march_left:
  T, T
  Z, Z
  edge_l, Z
  Z, T
  =1, T, march_drop                ; edge_l <= 1 -> drop
march_go:
  Z, Z
  fdir, Z
  Z, fx
  Z, Z, march_draw
march_drop:
  =-1, fy
  T, T
  fdir, T
  fdir, fdir
  Z, Z
  T, Z
  Z, fdir                          ; fdir = -fdir
march_draw:
  ret_form + 2, ret_form + 2
  =-march_landed, ret_form + 2
  form_erase, form_erase
  Z, Z, draw_formation
march_landed:
  ; lowest drone row reaches the ship's rows -> game over
  T, T
  =-(SHIP_Y - 1), T
  edge_b, T, game_over             ; SHIP_Y - 1 - edge_b <= 0
  Z, Z, sync

ship_hit:
  bomb_on, bomb_on
  bomb_timer, bomb_timer
  =-60, bomb_timer
  SND2_NOTE, SND2_NOTE
  =-18, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-12, SND2_VOL
  SND2_LEN, SND2_LEN
  =-30, SND2_LEN
  =1, lives
  ret_hud + 2, ret_hud + 2
  =-sh_flash, ret_hud + 2
  Z, Z, draw_hud
sh_flash:
  flashes, flashes
  =-3, flashes
sh_flash_loop:
  ship_col, ship_col
  =-8, ship_col
  ret_ship + 2, ret_ship + 2
  =-sh_wait1, ret_ship + 2
  Z, Z, draw_ship
sh_wait1:
  wf, wf
  =-8, wf
  ret_wait + 2, ret_wait + 2
  =-sh_lit, ret_wait + 2
  Z, Z, wait_frames
sh_lit:
  ship_col, ship_col
  =-SHIP, ship_col
  ret_ship + 2, ret_ship + 2
  =-sh_wait2, ret_ship + 2
  Z, Z, draw_ship
sh_wait2:
  wf, wf
  =-8, wf
  ret_wait + 2, ret_wait + 2
  =-sh_next, ret_wait + 2
  Z, Z, wait_frames
sh_next:
  =1, flashes, sh_done
  Z, Z, sh_flash_loop
sh_done:
  T, T
  Z, Z
  lives, Z
  Z, T
  =0, T, game_over
  Z, Z, sync

game_over:
  SND2_NOTE, SND2_NOTE
  =-14, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-12, SND2_VOL
  SND2_LEN, SND2_LEN
  =-60, SND2_LEN
  ship_col, ship_col
  =-8, ship_col
  ret_ship + 2, ret_ship + 2
  =-go_release, ret_ship + 2
  Z, Z, draw_ship
go_release:                        ; Space released, then pressed, starts again
  T, T
  =-1, T
  IN_ACTION, T, go_hold
  Z, Z, go_press
go_hold:
  =1, SYNC_VBLANK, go_release
go_press:
  T, T
  =-1, T
  IN_ACTION, T, go_restart
  =1, SYNC_VBLANK, go_press
go_restart:
  act_prev, act_prev
  =-1, act_prev                    ; that press must not also fire
  Z, Z, new_game

sync:
  =1, SYNC_VBLANK, frame

; ============================================================================
; SUBROUTINES
; ============================================================================

; set_speed: fstep = 3 + alive_n - 2 * wave, at least 3 (frames per march step)
set_speed:
  fstep, fstep
  Z, Z
  alive_n, Z
  Z, fstep                         ; fstep = alive_n
  =-3, fstep                       ; + 3
  T, T
  Z, Z
  wave, Z
  Z, T                             ; T = wave
  T, fstep
  T, fstep                         ; - 2 wave
  T, T
  Z, Z
  fstep, Z
  Z, T
  =3, T, ss_min                    ; fstep <= 3 -> clamp
  Z, Z, ret_speed
ss_min:
  fstep, fstep
  =-3, fstep
ret_speed:
  Z, Z, 0

; formation_span: edge_l, edge_r (x of the outermost living drones), edge_b (lowest row y)
formation_span:
  minc, minc
  =-COLS, minc
  maxc, maxc
  =1, maxc                         ; -1
  maxr, maxr
  =1, maxr
  hr, hr
fs_row:
  hc, hc
fs_col:
  di, di
  Z, Z
  hr, Z
  Z, di
  Z, di
  Z, di
  Z, Z
  di, Z
  Z, di
  Z, Z
  hc, Z
  Z, di                            ; di = 6 hr + hc
  rd_fs, rd_fs
  =-alive, rd_fs
  Z, Z
  di, Z
  Z, rd_fs
  T, T
rd_fs:
  0, T
  =-1, T, fs_alive                 ; alive
  Z, Z, fs_next
fs_alive:
  ; minc = min(minc, hc), maxc = max(maxc, hc), maxr = max(maxr, hr)
  T, T
  Z, Z
  hc, Z
  Z, T
  minc, T, fs_max                  ; hc - minc <= 0 ... (hc <= minc)
  Z, Z, fs_maxc
fs_max:
  minc, minc
  Z, Z
  hc, Z
  Z, minc
fs_maxc:
  T, T
  Z, Z
  maxc, Z
  Z, T
  hc, T, fs_setmax                 ; maxc - hc <= 0 -> hc >= maxc
  Z, Z, fs_maxr
fs_setmax:
  maxc, maxc
  Z, Z
  hc, Z
  Z, maxc
fs_maxr:
  T, T
  Z, Z
  maxr, Z
  Z, T
  hr, T, fs_setr
  Z, Z, fs_next
fs_setr:
  maxr, maxr
  Z, Z
  hr, Z
  Z, maxr
fs_next:
  =-1, hc
  T, T
  =-COLS, T
  hc, T, fs_row_end
  Z, Z, fs_col
fs_row_end:
  =-1, hr
  T, T
  =-ROWS, T
  hr, T, fs_edges
  Z, Z, fs_row
fs_edges:
  ; edge_l = fx + 5 minc, edge_r = fx + 5 maxc + 2, edge_b = fy + 3 maxr + 1
  edge_l, edge_l
  Z, Z
  fx, Z
  Z, edge_l
  T, T
  Z, Z
  minc, Z
  Z, T
fs_l:
  =0, T, fs_l_done
  =-5, edge_l
  =1, T
  Z, Z, fs_l
fs_l_done:
  edge_r, edge_r
  Z, Z
  fx, Z
  Z, edge_r
  =-2, edge_r
  T, T
  Z, Z
  maxc, Z
  Z, T
fs_r:
  =0, T, fs_r_done
  =-5, edge_r
  =1, T
  Z, Z, fs_r
fs_r_done:
  edge_b, edge_b
  Z, Z
  fy, Z
  Z, edge_b
  =-1, edge_b
  T, T
  Z, Z
  maxr, Z
  Z, T
fs_b:
  =0, T, ret_span
  =-3, edge_b
  =1, T
  Z, Z, fs_b
ret_span:
  Z, Z, 0

; draw_formation: every living drone, in its row color (or black when form_erase = 1)
draw_formation:
  hr, hr
df_row:
  hc, hc
  ; row color = row_colors[hr], or 0 when erasing
  rd_rc, rd_rc
  =-row_colors, rd_rc
  Z, Z
  hr, Z
  Z, rd_rc
  T, T
rd_rc:
  0, T
  sp_col, sp_col
  T, sp_col                        ; sp_col = row_colors[hr]
  T, T
  Z, Z
  form_erase, Z
  Z, T
  =0, T, df_col
  sp_col, sp_col
df_col:
  di, di
  Z, Z
  hr, Z
  Z, di
  Z, di
  Z, di
  Z, Z
  di, Z
  Z, di
  Z, Z
  hc, Z
  Z, di
  rd_df, rd_df
  =-alive, rd_df
  Z, Z
  di, Z
  Z, rd_df
  T, T
rd_df:
  0, T
  =-1, T, df_draw
  Z, Z, df_next
df_draw:
  spx, spx
  Z, Z
  fx, Z
  Z, spx
  T, T
  Z, Z
  hc, Z
  Z, T
df_x:
  =0, T, df_x_done
  =-5, spx
  =1, T
  Z, Z, df_x
df_x_done:
  spy, spy
  Z, Z
  fy, Z
  Z, spy
  T, T
  Z, Z
  hr, Z
  Z, T
df_y:
  =0, T, df_y_done
  =-3, spy
  =1, T
  Z, Z, df_y
df_y_done:
  ret_sprite + 2, ret_sprite + 2
  =-df_next, ret_sprite + 2
  Z, Z, draw_sprite
df_next:
  =-1, hc
  T, T
  =-COLS, T
  hc, T, df_row_end
  Z, Z, df_col
df_row_end:
  =-1, hr
  T, T
  =-ROWS, T
  hr, T, ret_form
  Z, Z, df_row
ret_form:
  Z, Z, 0

; draw_sprite: a drone at (spx, spy) in color sp_col:   # . #
;                                                        . # .
draw_sprite:
  p_col, p_col
  Z, Z
  sp_col, Z
  Z, p_col
  px, px
  Z, Z
  spx, Z
  Z, px
  py, py
  Z, Z
  spy, Z
  Z, py
  ret_plot + 2, ret_plot + 2
  =-ds_2, ret_plot + 2
  Z, Z, plot_at
ds_2:
  =-2, px
  ret_plot + 2, ret_plot + 2
  =-ds_3, ret_plot + 2
  Z, Z, plot_at
ds_3:
  =1, px
  =-1, py
  ret_plot + 2, ret_plot + 2
  =-ret_sprite, ret_plot + 2
  Z, Z, plot_at
ret_sprite:
  Z, Z, 0

; draw_ship: tip at (shipx + 1, SHIP_Y), base (shipx .. shipx + 2, SHIP_Y + 1), color ship_col
draw_ship:
  p_col, p_col
  Z, Z
  ship_col, Z
  Z, p_col
  px, px
  Z, Z
  shipx, Z
  Z, px
  =-1, px
  py, py
  =-(SHIP_Y), py
  ret_plot + 2, ret_plot + 2
  =-dsh_2, ret_plot + 2
  Z, Z, plot_at
dsh_2:
  =1, px
  =-1, py
  ret_plot + 2, ret_plot + 2
  =-dsh_3, ret_plot + 2
  Z, Z, plot_at
dsh_3:
  =-1, px
  ret_plot + 2, ret_plot + 2
  =-dsh_4, ret_plot + 2
  Z, Z, plot_at
dsh_4:
  =-1, px
  ret_plot + 2, ret_plot + 2
  =-ret_ship, ret_plot + 2
  Z, Z, plot_at
ret_ship:
  Z, Z, 0

; draw_hud: row 0 = score pips (lime, up to 28) and lives (cyan) on the right
draw_hud:
  ptr, ptr
  =-VRAM, ptr
  cnt, cnt
  =-32, cnt
hud_clear:
  hc_op, hc_op
  hc_op + 1, hc_op + 1
  Z, Z
  ptr, Z
  Z, hc_op
  Z, hc_op + 1
hc_op:
  0, 0
  =-1, ptr
  =1, cnt, hud_score
  Z, Z, hud_clear
hud_score:
  ; min(score, 28) lime pips from x = 0
  cnt, cnt
  Z, Z
  score, Z
  Z, cnt
  T, T
  =-28, T
  cnt, T, hud_cap                  ; 28 - score <= 0
  Z, Z, hud_score_go
hud_cap:
  cnt, cnt
  =-28, cnt
hud_score_go:
  p_col, p_col
  =-11, p_col
  py, py
  px, px
hud_score_loop:
  T, T
  Z, Z
  cnt, Z
  Z, T
  =0, T, hud_lives
  ret_plot + 2, ret_plot + 2
  =-hud_score_next, ret_plot + 2
  Z, Z, plot_at
hud_score_next:
  =-1, px
  =1, cnt
  Z, Z, hud_score_loop
hud_lives:
  ; lives as cyan pips at x = 31, 30, 29
  p_col, p_col
  =-SHIP, p_col
  px, px
  =-31, px
  cnt, cnt
  Z, Z
  lives, Z
  Z, cnt
hud_lives_loop:
  T, T
  Z, Z
  cnt, Z
  Z, T
  =0, T, ret_hud
  ret_plot + 2, ret_plot + 2
  =-hud_lives_next, ret_plot + 2
  Z, Z, plot_at
hud_lives_next:
  =1, px
  =1, cnt
  Z, Z, hud_lives_loop
ret_hud:
  Z, Z, 0

; A projectile removes the barrier tile at (px, py).
break_barrier:
  p_col, p_col
; plot_at: mem[VRAM + py * 32 + px] = p_col
plot_at:
  p_addr, p_addr
  Z, Z
  py, Z
  Z, p_addr
  Z, Z
  p_addr, Z
  Z, p_addr
  Z, Z
  p_addr, Z
  Z, p_addr
  Z, Z
  p_addr, Z
  Z, p_addr
  Z, Z
  p_addr, Z
  Z, p_addr
  Z, Z
  p_addr, Z
  Z, p_addr                        ; py * 32
  Z, Z
  px, Z
  Z, p_addr
  =-VRAM, p_addr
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

; peek: pv = mem[VRAM + py * 32 + px]
peek:
  pk_a, pk_a
  Z, Z
  py, Z
  Z, pk_a
  Z, Z
  pk_a, Z
  Z, pk_a
  Z, Z
  pk_a, Z
  Z, pk_a
  Z, Z
  pk_a, Z
  Z, pk_a
  Z, Z
  pk_a, Z
  Z, pk_a
  Z, Z
  pk_a, Z
  Z, pk_a
  Z, Z
  px, Z
  Z, pk_a
  =-VRAM, pk_a
  pk_rd, pk_rd
  Z, Z
  pk_a, Z
  Z, pk_rd
  T3, T3
pk_rd:
  0, T3
  pv, pv
  T3, pv
ret_peek:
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
; Drone colors must stay below BOMB (10), and the barrier color above SHIP.
row_colors: .word 8, 9, 4, 3      ; crimson, orange, umber, emerald (top to bottom)
barrier_tiles:
  .word BARRIER_TOP + 4, BARRIER_TOP + 5, BARRIER_TOP + 6
  .word BARRIER_TOP + 14, BARRIER_TOP + 15, BARRIER_TOP + 16
  .word BARRIER_TOP + 24, BARRIER_TOP + 25, BARRIER_TOP + 26
  .word BARRIER_MID + 3, BARRIER_MID + 4, BARRIER_MID + 5, BARRIER_MID + 6, BARRIER_MID + 7
  .word BARRIER_MID + 13, BARRIER_MID + 14, BARRIER_MID + 15, BARRIER_MID + 16, BARRIER_MID + 17
  .word BARRIER_MID + 23, BARRIER_MID + 24, BARRIER_MID + 25, BARRIER_MID + 26, BARRIER_MID + 27
  .word BARRIER_BASE + 3, BARRIER_BASE + 7, BARRIER_BASE + 13, BARRIER_BASE + 17, BARRIER_BASE + 23, BARRIER_BASE + 27
barrier_tiles_end:

Z:          .word 0
T:          .word 0
T3:         .word 0
ptr:        .word 0
cnt:        .word 0
score:      .word 0
lives:      .word 0
wave:       .word 0
alive_n:    .word 0
fx:         .word 0
fy:         .word 0
fdir:       .word 0
fstep:      .word 0
ftimer:     .word 0
form_erase: .word 0
beat:       .word 0
shipx:      .word 0
ship_wait:  .word 0
ship_col:   .word 0
act_prev:   .word 0
shot_on:    .word 0
sx:         .word 0
sy:         .word 0
bomb_on:    .word 0
bomb_wait:  .word 0
bomb_timer: .word 0
bx:         .word 0
by:         .word 0
r:          .word 0
hc:         .word 0
hr:         .word 0
di:         .word 0
minc:       .word 0
maxc:       .word 0
maxr:       .word 0
edge_l:     .word 0
edge_r:     .word 0
edge_b:     .word 0
spx:        .word 0
spy:        .word 0
sp_col:     .word 0
px:         .word 0
py:         .word 0
pv:         .word 0
p_addr:     .word 0
pk_a:       .word 0
p_col:      .word 0
flashes:    .word 0
wf:         .word 0
alive:      .fill 24, 0
