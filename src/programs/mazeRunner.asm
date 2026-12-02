; @title: Maze Runner
; @icon: DDD-0AD-DDB
; @desc: Race through 5 mazes to the lime exit; the clock starts on your first move. Arrows run; Space restarts the level.
; ============================================================================
; MAZE RUNNER
; ============================================================================
; Five 15x15-cell mazes (31x31 pixels, rows 1..31), stored as one word per row
; (bit 30 = leftmost column, 1 = wall). Run from the top-left to the lime exit
; in the bottom-right corner before the time bar on row 0 runs out; your path
; leaves a navy trail. Row 0: time bar (left) and level pips (right).
;
; Controls:
;   Arrows / WASD -> run (hold to keep running)
;   Space         -> restart the level (and continue after winning)
; ============================================================================

.const WALL = 13                  ; indigo (anything >= 12 blocks)
.const TRAIL = 1                  ; deep navy
.const EXIT = 11                  ; lime
.const PLAYER = 10                ; yellow
.const DEATH = 8                  ; crimson: where earlier attempts ran out of time
.const START = VRAM + 2 * 32 + 1  ; maze cell (1,1)
.const GOAL = VRAM + 30 * 32 + 29 ; maze cell (29,29)
.const STEP_FRAMES = 3            ; one pixel every 3 frames while held
.const TICK_FRAMES = 60           ; the time bar loses one pixel per second

start:
  level, level
  death_n, death_n

; ---------------------------------------------------------------------------
; Load the current level: decode its maze into VRAM and reset the clock
; ---------------------------------------------------------------------------
load_level:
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
  ; src = maze_1 + level * 31
  src, src
  =-maze_1, src
  T, T
  Z, Z
  level, Z
  Z, T                             ; T = level
src_loop:
  =0, T, src_done
  =-31, src
  =1, T
  Z, Z, src_loop
src_done:
  ptr, ptr
  =-(VRAM + 32), ptr               ; maze starts on row 1
  rows, rows
  =-31, rows
row_loop:
  ; w = mem[src]
  rd_w, rd_w
  Z, Z
  src, Z
  Z, rd_w
  T, T
rd_w:
  0, T
  w, w
  T, w
  bitp, bitp
  =-pow2, bitp
  cols, cols
  =-31, cols
col_loop:
  ; bit = mem[bitp]
  rd_b, rd_b
  Z, Z
  bitp, Z
  Z, rd_b
  T, T
rd_b:
  0, T
  bit, bit
  T, bit
  ; clear the cell, then wall if w >= bit
  c_op, c_op
  c_op + 1, c_op + 1
  Z, Z
  ptr, Z
  Z, c_op
  Z, c_op + 1
c_op:
  0, 0
  T, T
  Z, Z
  bit, Z
  Z, T                             ; T = bit
  w, T, is_wall                    ; bit - w <= 0 -> wall
  Z, Z, next_col
is_wall:
  bit, w
  w_op + 1, w_op + 1
  Z, Z
  ptr, Z
  Z, w_op + 1
w_op:
  =-WALL, 0
next_col:
  =-1, ptr
  =-1, bitp
  =1, cols, row_end
  Z, Z, col_loop
row_end:
  =-1, ptr                         ; column 31 stays empty (the level pips live there)
  =-1, src
  =1, rows, maze_done
  Z, Z, row_loop
maze_done:
  GOAL, GOAL
  =-EXIT, GOAL
  p, p
  =-START, p
  START, START
  =-PLAYER, START
  ; clock: budget[level] seconds
  rd_t, rd_t
  =-budget, rd_t
  Z, Z
  level, Z
  Z, rd_t
  T, T
rd_t:
  0, T
  time_left, time_left
  T, time_left
  tick, tick
  =-TICK_FRAMES, tick
  move_wait, move_wait
  started, started                 ; the clock waits for the first move
  ret_hud + 2, ret_hud + 2
  =-intro_blink, ret_hud + 2       ; then show where the runner starts
  Z, Z, draw_hud

; ---------------------------------------------------------------------------
; Main loop
; ---------------------------------------------------------------------------
frame:
  ; Space restarts the level
  T, T
  =-1, T
  IN_ACTION, T, load_level
  ; clock (only once the runner has moved)
  T, T
  Z, Z
  started, Z
  Z, T
  =0, T, move
  =1, tick, second
  Z, Z, move
second:
  tick, tick
  =-TICK_FRAMES, tick
  =1, time_left, timeout
  ; tick sound: a low tock, a higher one in the last 5 seconds
  SND1_NOTE, SND1_NOTE
  =-40, SND1_NOTE
  T, T
  Z, Z
  time_left, Z
  Z, T
  =5, T, tick_urgent               ; time_left - 5 <= 0
  Z, Z, tick_sound
tick_urgent:
  SND1_NOTE, SND1_NOTE
  =-64, SND1_NOTE
tick_sound:
  SND1_VOL, SND1_VOL
  =-6, SND1_VOL
  SND1_LEN, SND1_LEN
  =-3, SND1_LEN
  ret_hud + 2, ret_hud + 2
  =-move, ret_hud + 2
  Z, Z, draw_hud

move:
  =1, move_wait, try_move          ; still cooling down?
  Z, Z, sync
try_move:
  move_wait, move_wait             ; ready (0) until a move happens
  delta, delta
  T, T
  =-1, T
  IN_LEFT, T, go_left
  T, T
  =-1, T
  IN_RIGHT, T, go_right
  T, T
  =-1, T
  IN_UP, T, go_up
  T, T
  =-1, T
  IN_DOWN, T, go_down
  Z, Z, sync
go_left:
  =1, delta
  Z, Z, step
go_right:
  =-1, delta
  Z, Z, step
go_up:
  =32, delta
  Z, Z, step
go_down:
  =-32, delta

step:
  ; target = p + delta; v = mem[target]
  target, target
  Z, Z
  p, Z
  delta, Z
  Z, target
  rd_v, rd_v
  Z, Z
  target, Z
  Z, rd_v
  T, T
rd_v:
  0, T
  v, v
  T, v
  ; wall? (v >= 12)
  T, T
  =-12, T
  v, T, sync                       ; 12 - v <= 0 -> blocked
  ; leave a trail, move, draw the runner
  tr_op + 1, tr_op + 1
  Z, Z
  p, Z
  Z, tr_op + 1
  tr_c, tr_c
  tr_c + 1, tr_c + 1
  Z, Z
  p, Z
  Z, tr_c
  Z, tr_c + 1
tr_c:
  0, 0
tr_op:
  =-TRAIL, 0
  p, p
  Z, Z
  target, Z
  Z, p
  pl_c, pl_c
  pl_c + 1, pl_c + 1
  Z, Z
  p, Z
  Z, pl_c
  Z, pl_c + 1
pl_c:
  0, 0
  pl_w + 1, pl_w + 1
  Z, Z
  p, Z
  Z, pl_w + 1
pl_w:
  =-PLAYER, 0
  move_wait, move_wait
  =-STEP_FRAMES, move_wait
  ; first move of the level starts the clock, with a "go" note
  T, T
  Z, Z
  started, Z
  Z, T
  =0, T, start_clock
  Z, Z, footstep
start_clock:
  started, started
  =-1, started
  tick, tick
  =-TICK_FRAMES, tick
  SND2_NOTE, SND2_NOTE
  =-59, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-9, SND2_VOL
  SND2_LEN, SND2_LEN
  =-10, SND2_LEN
footstep:
  ; soft footstep
  SND0_NOTE, SND0_NOTE
  =-64, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-2, SND0_VOL
  SND0_LEN, SND0_LEN
  =-1, SND0_LEN
  ; reached the exit? (v >= 11)
  T, T
  =-10, T
  v, T, escaped                    ; 10 - v <= 0 -> exit tile

  Z, Z, sync                       ; a normal step ends the frame (skip the intro below)

; ---------------------------------------------------------------------------
; Intro: the runner blinks 3 times at the start, with a beep each time
; ---------------------------------------------------------------------------
intro_blink:
  bi, bi
  =-3, bi
blink_loop:
  START, START
  =-PLAYER, START
  SND1_NOTE, SND1_NOTE
  =-57, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-7, SND1_VOL
  SND1_LEN, SND1_LEN
  =-5, SND1_LEN
  wf_cnt, wf_cnt
  =-9, wf_cnt
  ret_wait + 2, ret_wait + 2
  =-blink_off, ret_wait + 2
  Z, Z, wait_frames
blink_off:
  START, START                     ; floor
  wf_cnt, wf_cnt
  =-9, wf_cnt
  ret_wait + 2, ret_wait + 2
  =-blink_next, ret_wait + 2
  Z, Z, wait_frames
blink_next:
  =1, bi, blink_done
  Z, Z, blink_loop
blink_done:
  START, START
  =-PLAYER, START
  move_wait, move_wait             ; keys held during the intro act right away

sync:
  ; redraw the death marks every frame (walking over them must not erase them),
  ; except under the runner
  mi, mi
mark_loop:
  T, T
  Z, Z
  death_n, Z
  Z, T
  mi, T                            ; T = death_n - mi
  =0, T, mark_done                 ; no marks left
  ; d = deaths[mi]
  md_rd, md_rd
  =-deaths, md_rd
  Z, Z
  mi, Z
  Z, md_rd
  T, T
md_rd:
  0, T                             ; T = -d
  d, d
  T, d                             ; d = deaths[mi]
  ; skip it if d == p
  T, T
  Z, Z
  d, Z
  Z, T
  p, T, mark_le                    ; d - p <= 0 ?
  Z, Z, mark_draw
mark_le:
  T, T
  Z, Z
  p, Z
  Z, T
  d, T, mark_next                  ; p - d <= 0 too -> runner is on it
mark_draw:
  mk_c, mk_c
  mk_c + 1, mk_c + 1
  Z, Z
  d, Z
  Z, mk_c
  Z, mk_c + 1
mk_c:
  0, 0
  mk_w + 1, mk_w + 1
  Z, Z
  d, Z
  Z, mk_w + 1
mk_w:
  =-DEATH, 0
mark_next:
  =-1, mi
  Z, Z, mark_loop
mark_done:
  =1, SYNC_VBLANK, frame

; ---------------------------------------------------------------------------
; Level cleared / time out / all done
; ---------------------------------------------------------------------------
escaped:
  SND2_NOTE, SND2_NOTE
  =-64, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-10, SND2_VOL
  SND2_LEN, SND2_LEN
  =-20, SND2_LEN
  wf_cnt, wf_cnt
  =-40, wf_cnt
  ret_wait + 2, ret_wait + 2
  =-after_escape_wait, ret_wait + 2
  Z, Z, wait_frames
after_escape_wait:
  =-1, level
  death_n, death_n                 ; a new maze starts with no death marks
  T, T
  =-5, T
  level, T, all_done               ; 5 - level <= 0 -> every maze cleared
  Z, Z, load_level

timeout:
  ; remember where the runner was (up to 16 per level) to mark it on the next attempts
  T, T
  =-16, T
  death_n, T, death_full           ; 16 - death_n <= 0 -> list full
  ; slot = deaths + death_n: clear it, then store p
  slot, slot
  =-deaths, slot
  Z, Z
  death_n, Z
  Z, slot
  dc_op, dc_op
  dc_op + 1, dc_op + 1
  Z, Z
  slot, Z
  Z, dc_op
  Z, dc_op + 1
dc_op:
  0, 0                             ; deaths[death_n] = 0
  dw_op + 1, dw_op + 1
  Z, Z
  slot, Z
  Z, dw_op + 1
  T, T
  p, T                             ; T = -p
dw_op:
  T, 0                             ; deaths[death_n] = p
  =-1, death_n
death_full:
  ; buzz and flash the time row crimson, then retry the level
  SND2_NOTE, SND2_NOTE
  =-20, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-12, SND2_VOL
  SND2_LEN, SND2_LEN
  =-30, SND2_LEN
  f_ptr, f_ptr
  =-VRAM, f_ptr
  f_len, f_len
  =-32, f_len
  f_neg, f_neg
  =8, f_neg
  ret_fill + 2, ret_fill + 2
  =-after_timeout_fill, ret_fill + 2
  Z, Z, fill
after_timeout_fill:
  wf_cnt, wf_cnt
  =-60, wf_cnt
  ret_wait + 2, ret_wait + 2
  =-load_level, ret_wait + 2
  Z, Z, wait_frames

all_done:
  ; victory: the whole maze floor lights up lime; Space plays again from level 1
  SND2_NOTE, SND2_NOTE
  =-76, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-10, SND2_VOL
  SND2_LEN, SND2_LEN
  =-45, SND2_LEN
  level, level
  death_n, death_n
  f_ptr, f_ptr
  =-VRAM, f_ptr
  f_len, f_len
  =-32, f_len
  f_neg, f_neg
  =11, f_neg
  ret_fill + 2, ret_fill + 2
  =-win_wait, ret_fill + 2
  Z, Z, fill
win_wait:
  T, T
  =-1, T
  IN_ACTION, T, win_release
  =1, SYNC_VBLANK, win_wait
win_release:
  ; wait for Space to be released so the restart does not skip straight on
  T, T
  =-1, T
  IN_ACTION, T, win_hold
  Z, Z, load_level
win_hold:
  =1, SYNC_VBLANK, win_release

; ---------------------------------------------------------------------------
; draw_hud: time bar (x 0..23) and level pips (x 27..31) on row 0
; ---------------------------------------------------------------------------
draw_hud:
  f_ptr, f_ptr
  =-VRAM, f_ptr
  f_len, f_len
  =-32, f_len
  f_neg, f_neg
  ret_fill + 2, ret_fill + 2
  =-hud_bar, ret_fill + 2
  Z, Z, fill
hud_bar:
  ; cyan bar, crimson when 5 seconds or less remain
  f_neg, f_neg
  =12, f_neg
  T, T
  Z, Z
  time_left, Z
  Z, T
  =5, T, hud_low
  Z, Z, hud_draw
hud_low:
  f_neg, f_neg
  =8, f_neg
hud_draw:
  f_ptr, f_ptr
  =-VRAM, f_ptr
  f_len, f_len
  Z, Z
  time_left, Z
  Z, f_len
  ret_fill + 2, ret_fill + 2
  =-hud_pips, ret_fill + 2
  Z, Z, fill
hud_pips:
  ; level pips, vertical in the bottom-right corner (column 31, rows 27..31, level 1 at
  ; the bottom): magenta up to the current level, deep navy for the levels still ahead
  pp, pp
  =-(VRAM + 31 * 32 + 31), pp
  pi, pi
pip_loop:
  pip_c, pip_c
  pip_c + 1, pip_c + 1
  Z, Z
  pp, Z
  Z, pip_c
  Z, pip_c + 1
pip_c:
  0, 0
  pip_w + 1, pip_w + 1
  Z, Z
  pp, Z
  Z, pip_w + 1
  ; color: magenta if pi <= level, else navy
  pip_col, pip_col
  =14, pip_col                     ; -14
  T, T
  Z, Z
  pi, Z
  Z, T
  level, T, pip_write              ; pi - level <= 0 -> reached
  pip_col, pip_col
  =1, pip_col                      ; -1
pip_write:
pip_w:
  pip_col, 0
  =32, pp                          ; one row up
  =-1, pi
  T, T
  =-5, T
  pi, T, ret_hud                   ; 5 - pi <= 0 -> all 5 drawn
  Z, Z, pip_loop
ret_hud:
  Z, Z, 0

; ---------------------------------------------------------------------------
; fill: writes color -f_neg into f_len (>= 0) cells from f_ptr
; ---------------------------------------------------------------------------
fill:
  T, T
  Z, Z
  f_len, Z
  Z, T
  =0, T, ret_fill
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

; wait_frames: yields wf_cnt (>= 1) frames
wait_frames:
  =1, SYNC_VBLANK, wf_next
wf_next:
  =1, wf_cnt, ret_wait
  Z, Z, wait_frames
ret_wait:
  Z, Z, 0

; ============================================================================
Z:         .word 0
T:         .word 0
level:     .word 0
p:         .word 0
target:    .word 0
delta:     .word 0
v:         .word 0
move_wait: .word 0
tick:      .word 0
time_left: .word 0
started:   .word 0
death_n:   .word 0
mi:        .word 0
d:         .word 0
slot:      .word 0
pp:        .word 0
pi:        .word 0
pip_col:   .word 0
bi:        .word 0
deaths:    .fill 16, 0
wf_cnt:    .word 0
src:       .word 0
ptr:       .word 0
rows:      .word 0
cols:      .word 0
w:         .word 0
bit:       .word 0
bitp:      .word 0
f_ptr:     .word 0
f_len:     .word 0
f_neg:     .word 0

; seconds per level
budget:    .word 12, 16, 18, 21, 24

pow2:      .word 1073741824, 536870912, 268435456, 134217728, 67108864, 33554432, 16777216, 8388608
           .word 4194304, 2097152, 1048576, 524288, 262144, 131072, 65536, 32768
           .word 16384, 8192, 4096, 2048, 1024, 512, 256, 128
           .word 64, 32, 16, 8, 4, 2, 1

; level 1: shortest path 80 steps
maze_1:
  .word 2147483647, 1359020289, 1434285437, 1413760065
  .word 1473765245, 1427132741, 1434279255, 1410417745
  .word 1442281437, 1427443797, 1465245525, 1346638149
  .word 1602190685, 1145110865, 1977482583, 1427177745
  .word 1467449341, 1347485765, 1608376157, 1075122449
  .word 1607849431, 1364481105, 1431795581, 1158743361
  .word 2105015647, 1157891137, 1442698741, 1359025173
  .word 1602191325, 1073807361, 2147483647
; level 2: shortest path 136 steps
maze_2:
  .word 2147483647, 1073807681, 2147343703, 1078006033
  .word 1600092157, 1162104833, 1970757629, 1158693185
  .word 1566569823, 1094730821, 2139054069, 1090588677
  .word 1568528381, 1363218693, 1465875925, 1413825809
  .word 1475695997, 1346721093, 1599954263, 1091588369
  .word 1576916989, 1359238161, 1467438549, 1414598981
  .word 1440604029, 1359282433, 1607858047, 1146360897
  .word 1968692725, 1091584005, 2147483647
; level 3: shortest path 176 steps
maze_3:
  .word 2147483647, 1073742849, 2147481597, 1073759237
  .word 1610571253, 1073828113, 1610471261, 1359221829
  .word 1440216925, 1141965121, 2147352055, 1074070545
  .word 1475704287, 1410618705, 1977079125, 1158747205
  .word 1576884093, 1342198849, 1610610655, 1073742913
  .word 1610612093, 1074860305, 2144689621, 1078284613
  .word 1576884093, 1157907461, 1467481949, 1363165265
  .word 1566563831, 1145046017, 2147483647
; level 4: shortest path 216 steps
maze_4:
  .word 2147483647, 1145307137, 1968570237, 1427378449
  .word 1442305503, 1159009361, 1565882197, 1162954053
  .word 1969184093, 1413566545, 1442142197, 1159024661
  .word 1599954903, 1078215761, 2146956637, 1074857285
  .word 1608351093, 1090851089, 2105368061, 1162167365
  .word 1565881685, 1095832853, 1600124405, 1360020501
  .word 1442668533, 1157713941, 2105497045, 1094784261
  .word 1600124413, 1077937153, 2147483647
; level 5: shortest path 292 steps
maze_5:
  .word 2147483647, 1145062401, 1969051645, 1427181829
  .word 1442315637, 1426326597, 1434312669, 1162167313
  .word 1565881845, 1158956037, 1979146237, 1157906437
  .word 1568538589, 1162150977, 1970623871, 1430607185
  .word 1465767253, 1346441541, 1608482653, 1145323845
  .word 1568013661, 1359282513, 1476230517, 1426145541
  .word 1433894909, 1146372161, 1599561567, 1091850513
  .word 2113265149, 1074003969, 2147483647
; path lengths 80,136,176,216,292
