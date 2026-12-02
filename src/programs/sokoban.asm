; @title: Crate Pusher
; @icon: 656-A99-949
; @desc: Box-pushing puzzle with 10 levels. Arrows walk and push; Space restarts the level.
; ============================================================================
; CRATE PUSHER (a box-pushing warehouse puzzle)
; ============================================================================
; Push every crate onto a goal tile. You can push one crate at a time and you
; can never pull. 10 original levels of rising difficulty, then a win screen.
;
; Display: 10x10 tile map of 3x3-pixel tiles at x = 1..30, y = 2..31.
; HUD on row 0: one pip per level (lime = solved, yellow = current,
; slate = still to come).
;
; Tiles: stone walls, navy floor, magenta goal marks, orange crates,
; green crates on goals, and the warehouse keeper (peach head, cyan overalls).
;
; Controls:
;   Arrows / WASD (IN_LEFT, IN_RIGHT, IN_UP, IN_DOWN)
;                  -> walk / push one tile per press; holding auto-repeats
;                     after a short delay
;   Space (IN_ACTION) -> restart the current level
;                     (on the win screen: play again from level 1)
;   On the win screen, arrows let the keeper walk around the heart.
;
; Levels are stored packed: 5 tiles per word in base 8 (20 words per level),
; unpacked with subtraction loops when a level loads.
; Tile codes: 0 outside, 1 wall, 2 floor, 3 goal, 4 crate, 5 crate on goal,
; 6 keeper on floor, 7 keeper on goal. A crate adds 2 to the tile under it.
; ============================================================================

.const MAP         = VRAM + 65       ; top-left pixel of tile (0,0): row 2, x 1
.const HUD         = VRAM + 1        ; first level pip (row 0)
.const NLEVELS     = 10
.const LEVEL_WORDS = 20
.const CEL_FRAMES  = 72              ; celebration length after a solved level
.const REP_DELAY   = 14              ; frames held before auto-repeat starts
.const REP_RATE    = 6               ; frames between auto-repeated steps
.const FLASH_RATE  = 5               ; frames between crate sparkle toggles
.const JINGLE_STEP = 8               ; frames between jingle notes

start:
  level, level

; ============================================================================
; load_cur: unpack level `level` (index NLEVELS = win art) into `board`,
; place the keeper, reset effects, then render the frame.
; ============================================================================
load_cur:
  cheat_idx, cheat_idx
  src, src
  NEG_LEVELS, src
  k, k
  Z, Z
  level, Z
  Z, k                       ; k = level
  Z, Z
lc_mul:
  Z, k, lc_mul_done          ; k <= 0 -> done
  NEG_LEVEL_WORDS, src       ; src += 20
  ONE, k
  Z, Z, lc_mul
lc_mul_done:
  dst, dst
  NEG_BOARD, dst             ; dst = board
  wn, wn
  NEG_LEVEL_WORDS, wn        ; 20 packed words
lw_loop:
  ; w = mem[src] + 1   (kept one above the remainder so "w <= 0" means "< 0")
  rd_src, rd_src
  src, Z
  Z, rd_src
  Z, Z
  w, w
rd_src:
  0, Z
  Z, w
  Z, Z
  NEG_ONE, w
  NEG_ONE, src
  dvp, dvp
  NEG_DIVS, dvp              ; dvp = DIVS
  dn, dn
  NEG_FIVE, dn               ; 5 tiles per word
ld_digit:
  rd_div, rd_div
  dvp, Z
  Z, rd_div
  Z, Z
  dval, dval
rd_div:
  0, Z
  Z, dval                    ; dval = 4096, 512, 64, 8, 1
  Z, Z
  digit, digit
ld_sub:
  dval, w, ld_under          ; w -= dval; <= 0 -> went below zero
  NEG_ONE, digit
  Z, Z, ld_sub
ld_under:
  dval, Z
  Z, w                       ; w += dval (undo the last subtraction)
  Z, Z
  ; keeper tile (6 or 7)? remember its address, store the floor/goal under it
  T, T
  digit, Z
  Z, T                       ; T = digit
  Z, Z
  FIVE, T, ld_store          ; digit <= 5 -> plain tile
  FOUR, digit                ; 6 -> 2 (floor), 7 -> 3 (goal)
  pa, pa
  dst, Z
  Z, pa                      ; pa = dst
  Z, Z
ld_store:
  st_c, st_c
  st_c + 1, st_c + 1
  st_w + 1, st_w + 1
  dst, Z
  Z, st_c
  Z, st_c + 1
  Z, st_w + 1
  Z, Z
  ndig, ndig
  digit, ndig                ; ndig = -digit
st_c:
  0, 0                       ; mem[dst] = 0
st_w:
  ndig, 0                    ; mem[dst] = digit
  NEG_ONE, dst
  NEG_ONE, dvp
  ONE, dn, ld_word_done
  Z, Z, ld_digit
ld_word_done:
  ONE, wn, ld_done
  Z, Z, lw_loop
ld_done:
  ; The win screen uses black floor so the player can walk around the art.
  spr_tab + 2, spr_tab + 2
  Z, mode, ld_floor
  =-spr_out, spr_tab + 2
  Z, Z, ld_effects
ld_floor:
  =-spr_floor, spr_tab + 2
ld_effects:
  spr_tab + 5, spr_tab + 5
  NEG_SPR_BOXG, spr_tab + 5  ; crates on goals drawn plain (not sparkling)
  flt, flt
  NEG_ONE, flt
  Z, bot, render
  Z, Z, cheat_load_route

; ============================================================================
; Per-frame loop
; ============================================================================
frame:
  ; --- Action: rising edge -> aedge > 0 ---
  cur, cur
  IN_ACTION, cur             ; cur = -action
  aedge, aedge
  cur, aedge                 ; aedge = action
  prev_a, aedge              ; aedge = action - prev_a
  prev_a, prev_a
  cur, prev_a                ; prev_a = action
  T, T
  NEG_TWO, T
  bot, T, takeover           ; state 2: keyboard or arcade takeover requested
  Z, Z, read_dpad
takeover:
  bot, bot
  aedge, aedge               ; Space cancels autoplay without restarting the board
read_dpad:

  ; --- D-pad: dir id (1 L, 2 R, 3 U, 4 D; priority in that order), offset ---
  dir, dir
  dofs, dofs
  T, T
  IN_LEFT, T
  NEG_ONE, T, d_left         ; 1 - left <= 0 -> held
  T, T
  IN_RIGHT, T
  NEG_ONE, T, d_right
  T, T
  IN_UP, T
  NEG_ONE, T, d_up
  T, T
  IN_DOWN, T
  NEG_ONE, T, d_down
  prev_d, prev_d             ; nothing held
  Z, Z, d_done
d_left:
  NEG_ONE, dir
  ONE, dofs                  ; -1
  Z, Z, d_got
d_right:
  NEG_TWO, dir
  NEG_ONE, dofs              ; +1
  Z, Z, d_got
d_up:
  NEG_THREE, dir
  TEN, dofs                  ; -10
  Z, Z, d_got
d_down:
  NEG_FOUR, dir
  NEG_TEN, dofs              ; +10
d_got:
  T, T
  dir, Z
  Z, T                       ; T = dir
  Z, Z
  prev_d, T                  ; T = dir - prev_d
  prev_d, prev_d
  dir, Z
  Z, prev_d                  ; prev_d = dir
  Z, Z
  Z, T, d_le
  Z, Z, d_fresh              ; changed direction -> fresh press
d_le:
  NEG_ONE, T, d_fresh        ; T < 0 -> changed
  ONE, rep, d_repeat         ; same key still held: count down
  dofs, dofs                 ; no step this frame
  Z, Z, d_done
d_repeat:
  rep, rep
  NEG_REP_RATE, rep
  Z, Z, d_done
d_fresh:
  rep, rep
  NEG_REP_DELAY, rep
  Z, bot, cheat_track
d_done:

  ; --- dispatch on mode: 0 playing, 1 celebrating, 2 win screen ---
  T, T
  mode, Z
  Z, T                       ; T = mode
  Z, Z
  Z, T, playing
  ONE, T, celebrating
  ; win screen: Action plays again from level 1
  Z, aedge, flash
  level, level
  mode, mode
  Z, Z, load_cur

celebrating:
  ONE, cel, cel_end
  ONE, jt, jg_play
  Z, Z, flash
jg_play:
  jt, jt
  NEG_JINGLE_STEP, jt
  rd_jp, rd_jp
  jp, Z
  Z, rd_jp
  Z, Z
  note, note
rd_jp:
  0, Z
  Z, note                    ; note = mem[jp]
  Z, Z
  T, T
  note, Z
  Z, T
  Z, Z
  Z, T, flash                ; 0 = end of tune
  SND0_NOTE, SND0_NOTE
  note, Z
  Z, SND0_NOTE
  Z, Z
  SND0_VOL, SND0_VOL
  NEG_7, SND0_VOL
  SND0_LEN, SND0_LEN
  NEG_10, SND0_LEN
  NEG_ONE, jp
  Z, Z, flash
cel_end:
  NEG_ONE, level             ; next level
  mode, mode                 ; mode = 0 (playing)
  T, T
  level, Z
  Z, T
  Z, Z
  NINE, T, load_cur          ; level <= 9 -> play it
  bot, bot                   ; the win screen ends autoplay
  NEG_TWO, mode              ; all solved -> win screen (level 10 = win art)
  SND0_NOTE, SND0_NOTE
  NEG_64, SND0_NOTE
  SND1_NOTE, SND1_NOTE
  NEG_68, SND1_NOTE
  SND2_NOTE, SND2_NOTE
  NEG_71, SND2_NOTE
  SND0_VOL, SND0_VOL
  NEG_6, SND0_VOL
  SND1_VOL, SND1_VOL
  NEG_6, SND1_VOL
  SND2_VOL, SND2_VOL
  NEG_6, SND2_VOL
  SND0_LEN, SND0_LEN
  NEG_45, SND0_LEN
  SND1_LEN, SND1_LEN
  NEG_45, SND1_LEN
  SND2_LEN, SND2_LEN
  NEG_45, SND2_LEN
  Z, Z, load_cur

; --- crates on goals sparkle during celebrations and on the win screen ---
flash:
  ONE, flt, fl_tog
  Z, Z, flash_draw
fl_tog:
  flt, flt
  NEG_FLASH_RATE, flt
  T, T
  spr_tab + 5, Z
  Z, T                       ; T = current sprite pointer
  Z, Z
  spr_tab + 5, spr_tab + 5
  NEG_SPR_SUM, spr_tab + 5
  T, spr_tab + 5             ; swap spr_boxg <-> spr_spark
flash_draw:
  T, T
  NEG_TWO, T
  mode, T, pl_dir            ; allow movement on the win screen
  Z, Z, render

playing:
  Z, bot, pl_manual
  Z, Z, cheat_play
pl_manual:
  Z, aedge, pl_dir           ; no fresh Action
  Z, Z, cheat_confirm
restart_cur:
  SND1_NOTE, SND1_NOTE       ; restart blip
  NEG_37, SND1_NOTE
  SND1_VOL, SND1_VOL
  NEG_5, SND1_VOL
  SND1_LEN, SND1_LEN
  NEG_4, SND1_LEN
  Z, Z, load_cur
pl_dir:
  T, T
  dofs, Z
  Z, T                       ; T = dofs
  Z, Z
  Z, T, pl_le
  Z, Z, do_move              ; dofs > 0
pl_le:
  NEG_ONE, T, do_move        ; dofs < 0
  Z, Z, render               ; dofs = 0: no step

; ============================================================================
; do_move: step the keeper by dofs, pushing at most one crate.
; ============================================================================
do_move:
  a1, a1
  pa, Z
  dofs, Z
  Z, a1                      ; a1 = pa + dofs
  Z, Z
  rd_a1, rd_a1
  a1, Z
  Z, rd_a1
  Z, Z
  t1, t1
rd_a1:
  0, Z
  Z, t1                      ; t1 = mem[a1]
  Z, Z
  T, T
  t1, Z
  Z, T
  Z, Z
  ONE, T, mv_bump            ; wall / outside
  TWO, T, mv_walk            ; floor / goal (t1 <= 3)
  T, T
  NEG_TWO, T
  mode, T, mv_bump           ; keep the heart intact on the win screen
  ; crate ahead: look one more tile along
  a2, a2
  a1, Z
  dofs, Z
  Z, a2                      ; a2 = a1 + dofs
  Z, Z
  rd_a2, rd_a2
  a2, Z
  Z, rd_a2
  Z, Z
  t2, t2
rd_a2:
  0, Z
  Z, t2                      ; t2 = mem[a2]
  Z, Z
  T, T
  t2, Z
  Z, T
  Z, Z
  ONE, T, mv_bump            ; wall behind the crate
  TWO, T, mv_push            ; free floor / goal behind it
  Z, Z, mv_bump              ; another crate behind it
mv_push:
  ; T = t2 - 3: 0 when the crate lands on a goal
  wr2 + 1, wr2 + 1
  wr1 + 1, wr1 + 1
  a2, Z
  Z, wr2 + 1
  Z, Z
  a1, Z
  Z, wr1 + 1
  Z, Z
wr2:
  NEG_TWO, 0                 ; mem[a2] += 2 (crate arrives)
wr1:
  TWO, 0                     ; mem[a1] -= 2 (crate leaves)
  SND1_NOTE, SND1_NOTE       ; push thud
  NEG_25, SND1_NOTE
  SND1_VOL, SND1_VOL
  NEG_8, SND1_VOL
  SND1_LEN, SND1_LEN
  NEG_5, SND1_LEN
  NEG_ONE, T, mv_walk        ; landed on plain floor
  SND2_NOTE, SND2_NOTE       ; on a goal: chime
  NEG_68, SND2_NOTE
  SND2_VOL, SND2_VOL
  NEG_6, SND2_VOL
  SND2_LEN, SND2_LEN
  NEG_12, SND2_LEN
mv_walk:
  pa, pa
  a1, Z
  Z, pa                      ; pa = a1
  Z, Z
  SND0_NOTE, SND0_NOTE       ; footstep tick
  NEG_61, SND0_NOTE
  SND0_VOL, SND0_VOL
  NEG_3, SND0_VOL
  SND0_LEN, SND0_LEN
  NEG_2, SND0_LEN
  Z, Z, render
mv_bump:
  SND1_NOTE, SND1_NOTE       ; soft bump
  NEG_18, SND1_NOTE
  SND1_VOL, SND1_VOL
  NEG_4, SND1_VOL
  SND1_LEN, SND1_LEN
  NEG_2, SND1_LEN

; ============================================================================
; render: HUD pips, then the 10x10 tile map (and count loose crates)
; ============================================================================
render:
  ptr, ptr
  NEG_HUD, ptr
  k, k
  level, Z
  Z, k                       ; k = level (pips before it are solved)
  Z, Z
  j, j
  NEG_NLEVELS, j
hud_loop:
  negcol, negcol
  T, T
  k, Z
  Z, T
  Z, Z
  Z, T, hud_le
  ELEVEN, negcol             ; solved: lime (negcol = -color)
  Z, Z, hud_put
hud_le:
  NEG_ONE, T, hud_future
  TEN, negcol                ; current: yellow
  Z, Z, hud_put
hud_future:
  FIVE, negcol               ; to come: slate
hud_put:
  ha, ha
  ha + 1, ha + 1
  hb + 1, hb + 1
  hc, hc
  hc + 1, hc + 1
  hd + 1, hd + 1
  ptr, Z
  Z, ha
  Z, ha + 1
  Z, hb + 1
  ONE, Z                     ; Z = -(ptr + 1)
  Z, hc
  Z, hc + 1
  Z, hd + 1
  Z, Z
ha:
  0, 0
hb:
  negcol, 0                  ; mem[ptr] = color
hc:
  0, 0
hd:
  negcol, 0                  ; mem[ptr + 1] = color
  NEG_3, ptr
  ONE, k
  ONE, j, hud_done
  Z, Z, hud_loop
hud_done:

  vptr, vptr
  NEG_MAP, vptr
  bp, bp
  NEG_BOARD, bp
  pcnt, pcnt
  pa, Z
  Z, pcnt
  Z, Z
  BOARD_ADDR, pcnt
  NEG_ONE, pcnt              ; pcnt = keeper index + 1
  loose, loose
  rows, rows
  NEG_10, rows
rb_row:
  cols, cols
  NEG_10, cols
rb_tile:
  rd_bp, rd_bp
  bp, Z
  Z, rd_bp
  Z, Z
  t, t
rd_bp:
  0, Z
  Z, t                       ; t = board[i]
  Z, Z
  ; count loose crates (t == 4)
  T, T
  t, Z
  Z, T
  Z, Z
  FOUR, T, rb_le4
  Z, Z, rb_keeper
rb_le4:
  NEG_ONE, T, rb_keeper      ; t < 4
  NEG_ONE, loose
rb_keeper:
  ONE, pcnt, rb_is_keeper
  Z, Z, rb_spr
rb_is_keeper:
  pcnt, pcnt
  NEG_1000, pcnt             ; never matches again this frame
  NEG_FOUR, t                ; 2 -> 6 keeper, 3 -> 7 keeper on goal
rb_spr:
  rd_spr, rd_spr
  NEG_SPR_TAB, rd_spr
  t, Z
  Z, rd_spr                  ; rd_spr = spr_tab + t
  Z, Z
  sp, sp
rd_spr:
  0, Z
  Z, sp                      ; sp = sprite pointer
  Z, Z
  dp, dp
  vptr, Z
  Z, dp                      ; dp = vptr
  Z, Z
  rr, rr
  NEG_3, rr
px_row:
  cc, cc
  NEG_3, cc
px_col:
  cp_rd, cp_rd
  cp_cl, cp_cl
  cp_cl + 1, cp_cl + 1
  cp_wr + 1, cp_wr + 1
  sp, Z
  Z, cp_rd
  Z, Z
  dp, Z
  Z, cp_cl
  Z, cp_cl + 1
  Z, cp_wr + 1
  Z, Z
  T2, T2
cp_rd:
  0, T2                      ; T2 = -color
cp_cl:
  0, 0                       ; mem[dp] = 0
cp_wr:
  T2, 0                      ; mem[dp] = color
  NEG_ONE, sp
  NEG_ONE, dp
  ONE, cc, px_row_done
  Z, Z, px_col
px_row_done:
  NEG_29, dp                 ; next pixel row of the tile
  ONE, rr, px_done
  Z, Z, px_row
px_done:
  NEG_3, vptr
  NEG_ONE, bp
  ONE, cols, rb_row_done
  Z, Z, rb_tile
rb_row_done:
  NEG_66, vptr               ; next tile row (3 pixel rows down)
  ONE, rows, rb_done
  Z, Z, rb_row
rb_done:
  ; level solved? (only while playing)
  T, T
  mode, Z
  Z, T
  Z, Z
  Z, T, rb_check
  Z, Z, sync
rb_check:
  Z, loose, solved           ; no loose crates left
  Z, Z, sync
solved:
  mode, mode
  NEG_ONE, mode              ; celebrate
  cel, cel
  NEG_CEL_FRAMES, cel
  jt, jt
  NEG_ONE, jt                ; first jingle note next frame
  jp, jp
  NEG_JINGLE, jp
  flt, flt
  NEG_ONE, flt
sync:
  ONE, SYNC_VBLANK, frame

; ============================================================================
; Data
; ============================================================================
Z:                .word 0
T:                .word 0
T2:               .word 0
ONE:              .word 1
TWO:              .word 2
FOUR:             .word 4
FIVE:             .word 5
NINE:             .word 9
ELEVEN:           .word 11
TEN:              .word 10
NEG_ONE:          .word -1
NEG_TWO:          .word -2
NEG_THREE:        .word -3
NEG_FOUR:         .word -4
NEG_FIVE:         .word -5
NEG_TEN:          .word -10
NEG_2:            .word -2
NEG_3:            .word -3
NEG_4:            .word -4
NEG_5:            .word -5
NEG_6:            .word -6
NEG_7:            .word -7
NEG_8:            .word -8
NEG_10:           .word -10
NEG_11:           .word -11
NEG_12:           .word -12
NEG_18:           .word -18
NEG_25:           .word -25
NEG_29:           .word -29
NEG_37:           .word -37
NEG_45:           .word -45
NEG_61:           .word -61
NEG_64:           .word -64
NEG_66:           .word -66
NEG_68:           .word -68
NEG_71:           .word -71
NEG_1000:         .word -1000
NEG_NLEVELS:      .word -NLEVELS
NEG_LEVEL_WORDS:  .word -LEVEL_WORDS
NEG_CEL_FRAMES:   .word -CEL_FRAMES
NEG_REP_DELAY:    .word -REP_DELAY
NEG_REP_RATE:     .word -REP_RATE
NEG_FLASH_RATE:   .word -FLASH_RATE
NEG_JINGLE_STEP:  .word -JINGLE_STEP
NEG_HUD:          .word -HUD
NEG_MAP:          .word -MAP
NEG_BOARD:        .word -board
BOARD_ADDR:       .word board
NEG_LEVELS:       .word -levels
NEG_DIVS:         .word -divs
NEG_JINGLE:       .word -jingle
NEG_SPR_TAB:      .word -spr_tab
NEG_SPR_BOXG:     .word -spr_boxg
NEG_SPR_SUM:      .word -(spr_boxg + spr_spark)

level:   .word 0      ; 0..9 = level being played, 10 = win screen
mode:    .word 0      ; 0 playing, 1 celebrating, 2 win screen
pa:      .word 0      ; keeper address inside board
cel:     .word 0
jt:      .word 0
jp:      .word 0
note:    .word 0
flt:     .word 0
cur:     .word 0
aedge:   .word 0
prev_a:  .word 0
dir:     .word 0
prev_d:  .word 0
dofs:    .word 0
rep:     .word 0
a1:      .word 0
a2:      .word 0
t1:      .word 0
t2:      .word 0
src:     .word 0
dst:     .word 0
w:       .word 0
wn:      .word 0
dvp:     .word 0
dn:      .word 0
dval:    .word 0
digit:   .word 0
ndig:    .word 0
k:       .word 0
j:       .word 0
ptr:     .word 0
negcol:  .word 0
vptr:    .word 0
bp:      .word 0
pcnt:    .word 0
loose:   .word 0
rows:    .word 0
cols:    .word 0
t:       .word 0
sp:      .word 0
dp:      .word 0
rr:      .word 0
cc:      .word 0

divs:    .word 4096, 512, 64, 8, 1
jingle:  .word 52, 56, 59, 64, 0          ; C5 E5 G5 C6

; sprite table, indexed by tile code (entry 5 toggles to spr_spark to sparkle)
spr_tab: .word spr_out, spr_wall, spr_floor, spr_goal, spr_box, spr_boxg, spr_keep, spr_keepg
spr_out:   .word 0, 0, 0,    0, 0, 0,    0, 0, 0
spr_wall:  .word 6, 6, 5,    6, 5, 5,    5, 5, 1
spr_floor: .word 1, 1, 1,    1, 1, 1,    1, 1, 1
spr_goal:  .word 1, 2, 1,    2, 14, 2,   1, 2, 1
spr_box:   .word 10, 9, 9,   9, 4, 9,    9, 9, 4
spr_boxg:  .word 11, 3, 11,  3, 11, 3,   11, 3, 11
spr_spark: .word 7, 10, 7,   10, 7, 10,  7, 10, 7
spr_keep:  .word 1, 15, 1,   12, 12, 12, 12, 1, 12
spr_keepg: .word 2, 15, 2,   12, 14, 12, 12, 2, 12

board:   .fill 100, 0

; Levels: 10x10 tiles each, 5 tiles per word, base 8, most significant first.
; Legend in the comments: _ outside, (hash) wall, - floor, . goal, $ crate,
; * crate on goal, @ keeper, + keeper on goal.
levels:
; --- level 1 ---
;   __________
;   __________
;   __________
;   __######__
;   __#----#__
;   __#@$-.#__
;   __#----#__
;   __######__
;   __________
;   __________
  .word 0, 0, 0, 0, 0, 0, 73, 4672, 82, 9280
  .word 116, 9792, 82, 9280, 73, 4672, 0, 0, 0, 0
; --- level 2 ---
;   __________
;   __________
;   _########_
;   _#---#--#_
;   _#-$-$--#_
;   _#@-#-..#_
;   _#---#--#_
;   _########_
;   __________
;   __________
  .word 0, 0, 0, 0, 585, 4680, 658, 5256, 674, 17544
  .word 913, 9928, 658, 5256, 585, 4680, 0, 0, 0, 0
; --- level 3 ---
;   __________
;   _#######__
;   _#-----#__
;   _#-$#$-#__
;   _#-.@.-#__
;   _#-$#$-#__
;   _#-.-.-#__
;   _#######__
;   __________
;   __________
  .word 0, 0, 585, 4672, 658, 9280, 673, 17472, 670, 13376
  .word 673, 17472, 666, 13376, 585, 4672, 0, 0, 0, 0
; --- level 4 ---
;   __________
;   __######__
;   __#.---#__
;   __#.##-##_
;   __#-$---#_
;   __#-#$#-#_
;   __#--@--#_
;   __###---#_
;   ____#####_
;   __________
  .word 0, 0, 73, 4672, 90, 9280, 89, 5192, 84, 9352
  .word 81, 17032, 82, 25736, 73, 9352, 1, 4680, 0, 0
; --- level 5 ---
;   __________
;   __#####___
;   __#@--###_
;   __#-$$--#_
;   __##-#--#_
;   __#-.#-.#_
;   __#.-$--#_
;   __#-----#_
;   __#######_
;   __________
  .word 0, 0, 73, 4608, 114, 8776, 84, 17544, 74, 5256
  .word 83, 5320, 90, 17544, 82, 9352, 73, 4680, 0, 0
; --- level 6 ---
;   __________
;   ___#####__
;   _###---#__
;   _#.-$--##_
;   _#..$-$-#_
;   _#-#-$--#_
;   _#-#@-###_
;   _#.---#___
;   _######___
;   __________
  .word 0, 0, 9, 4672, 586, 9280, 724, 9288, 732, 10376
  .word 650, 17544, 654, 8776, 722, 8704, 585, 4608, 0, 0
; --- level 7 ---
;   __________
;   _########_
;   _#.---#-#_
;   _#-$--$-#_
;   _#-#-##-#_
;   _#--.*.-#_
;   _##-$-#-#_
;   __#-@---#_
;   __#######_
;   __________
  .word 0, 0, 585, 4680, 722, 8840, 674, 10376, 650, 4744
  .word 659, 22152, 596, 8840, 86, 9352, 73, 4680, 0, 0
; --- level 8 ---
;   ##########
;   #--------#
;   #---$--$-#
;   #-##-###-#
;   #-#....#-#
;   #-#-##-#-#
;   #--$-@-$-#
;   ###-##--##
;   __#----#__
;   __######__
  .word 4681, 4681, 5266, 9361, 5268, 9489, 5194, 4689, 5211, 13905
  .word 5201, 5201, 5282, 25873, 4689, 5257, 82, 9280, 73, 4672
; --- level 9 ---
;   __________
;   _#######__
;   _#.---.#__
;   _#-$$$-#__
;   _#-$@$-##_
;   _#.$$$--#_
;   _#..-...#_
;   _########_
;   __________
;   __________
  .word 0, 0, 585, 4672, 722, 9792, 676, 17472, 678, 17480
  .word 740, 17544, 730, 14024, 585, 4680, 0, 0, 0, 0
; --- level 10 ---
;   ##########
;   #--#-----#
;   #-$--$---#
;   #-#*##.#-#
;   #--.@.-$-#
;   ##-#**#-##
;   #--$----.#
;   #-##-##--#
;   #----#---#
;   ##########
  .word 4681, 4681, 5258, 9361, 5394, 17553, 5225, 5713, 5278, 13585
  .word 4749, 21129, 5282, 9369, 5194, 4753, 5266, 5265, 4681, 4681
; --- win screen art (shown after level 10) ---
;   __________
;   _-**--**-_
;   _********_
;   _********_
;   _********_
;   _-******-_
;   _--****--_
;   _---**---_
;   _---@----_
;   __________
  .word 0, 0, 1386, 11088, 2925, 23400, 2925, 23400, 2925, 23400
  .word 1389, 23376, 1197, 23184, 1173, 21648, 1174, 9360, 0, 0

; ============================================================================
; CHEAT MODE: Left, Right, Left, Right, Up, Up, then Space.
; Restart the current level and play its route, then each remaining level.
; Any key press during autoplay returns control to the player.
; ============================================================================

.const BOT_STEP_FRAMES = 4
.const RUN_STRIDE = 16

; Check fresh arrow presses using the same direction IDs as the manual controls.
cheat_track:
  Z, mode, cheat_read        ; only track the combo while playing
  Z, Z, d_done
cheat_read:
  rd_cheat, rd_cheat
  =-cheat_seq, rd_cheat
  cheat_idx, Z
  Z, rd_cheat
  Z, Z
  T, T
rd_cheat:
  0, T
  dir, Z
  Z, T                       ; T = dir - expected
  Z, Z
  Z, T, cheat_match_check
  Z, Z, cheat_miss
cheat_match_check:
  NEG_ONE, T, cheat_miss      ; difference < 0
  NEG_ONE, cheat_idx
  Z, Z, d_done
cheat_miss:
  cheat_idx, cheat_idx
  T, T
  =-1, T
  dir, T, cheat_prefix       ; a Left can start the next attempt
  Z, Z, d_done
cheat_prefix:
  NEG_ONE, cheat_idx
  Z, Z, d_done

; Space starts autoplay only after the full six-arrow combo.
cheat_confirm:
  T, T
  =-6, T
  cheat_idx, T, cheat_on
  Z, Z, restart_cur
cheat_on:
  NEG_ONE, bot
  Z, Z, load_cur

cheat_load_route:
  rd_route, rd_route
  =-cheat_routes, rd_route
  level, Z
  Z, rd_route
  Z, Z
  bot_ptr, bot_ptr
rd_route:
  0, Z
  Z, bot_ptr
  Z, Z
  bot_wait, bot_wait
  bot_run, bot_run
  Z, Z, render

; Take one ordinary move every BOT_STEP_FRAMES.
cheat_play:
  ONE, bot_wait, bot_step
  Z, Z, sync
bot_step:
  bot_wait, bot_wait
  =-BOT_STEP_FRAMES, bot_wait
  Z, bot_run, bot_read_run
  Z, Z, bot_move
bot_read_run:
  rd_run, rd_run
  bot_ptr, Z
  Z, rd_run
  Z, Z
  bot_run, bot_run
rd_run:
  0, Z
  Z, bot_run
  Z, Z
  Z, bot_run, bot_exhausted   ; guard against a route ending before the level is solved
  NEG_ONE, bot_ptr
  rd_offset, rd_offset
  =-bot_offsets, rd_offset
bot_decode:
  =RUN_STRIDE, bot_run, bot_offset
  NEG_ONE, rd_offset
  Z, Z, bot_decode
bot_offset:
  =-RUN_STRIDE, bot_run
  bot_delta, bot_delta
rd_offset:
  0, Z
  Z, bot_delta
  Z, Z
bot_move:
  ONE, bot_run
  dofs, dofs
  bot_delta, Z
  Z, dofs
  Z, Z, do_move
bot_exhausted:
  bot, bot
  Z, Z, load_cur

AUTOPLAY_STATE:              ; host interface: 0 off, 1 on, 2 takeover requested
bot:         .word 0
cheat_idx:   .word 0
bot_ptr:     .word 0
bot_wait:    .word 0
bot_run:     .word 0
bot_delta:   .word 0
cheat_seq:   .word 1, 2, 1, 2, 3, 3, 0
bot_offsets: .word -1, 1, -10, 10
cheat_routes:
  .word cheat_route_1, cheat_route_2, cheat_route_3, cheat_route_4, cheat_route_5
  .word cheat_route_6, cheat_route_7, cheat_route_8, cheat_route_9, cheat_route_10

; Each word is 16 * direction index (L/R/U/D) + run length (1..16).
; Zero marks the end of a route.
cheat_route_1:
  .word 18, 0
cheat_route_2:
  .word 34, 18, 49, 17, 49, 18, 34, 1, 49, 2, 33, 2, 49, 20, 33, 17
  .word 49, 0
cheat_route_3:
  .word 1, 49, 1, 35, 17, 49, 33, 19, 50, 1, 49, 17, 35, 1, 49, 0
cheat_route_4:
  .word 18, 34, 3, 19, 50, 4, 35, 51, 18, 33, 49, 18, 34, 3, 17, 50
  .word 2, 34, 0
cheat_route_5:
  .word 17, 51, 1, 50, 19, 36, 1, 17, 52, 2, 33, 17, 49, 18, 34, 1
  .word 34, 1, 33, 2, 49, 17, 50, 1, 50, 20, 34, 1, 34, 1, 33, 1
  .word 50, 33, 19, 52, 2, 33, 1, 18, 49, 17, 33, 0
cheat_route_6:
  .word 49, 2, 35, 17, 33, 17, 33, 18, 49, 3, 18, 49, 2, 18, 33, 17
  .word 49, 2, 50, 17, 33, 1, 34, 18, 49, 2, 19, 49, 2, 33, 1, 50
  .word 17, 49, 2, 0
cheat_route_7:
  .word 1, 34, 17, 34, 1, 17, 50, 2, 34, 50, 17, 50, 20, 36, 2, 33
  .word 1, 49, 2, 50, 19, 3, 34, 18, 49, 33, 2, 50, 18, 1, 50, 17
  .word 33, 0
cheat_route_8:
  .word 17, 34, 3, 50, 2, 36, 18, 33, 17, 49, 18, 33, 18, 49, 2, 33
  .word 2, 50, 34, 18, 49, 1, 33, 1, 49, 3, 52, 18, 34, 17, 1, 50
  .word 2, 36, 19, 49, 33, 20, 52, 1, 49, 1, 34, 51, 3, 35, 0
cheat_route_9:
  .word 33, 1, 33, 18, 1, 50, 17, 1, 34, 17, 49, 17, 49, 33, 2, 50
  .word 1, 17, 34, 1, 49, 1, 33, 50, 33, 18, 49, 1, 17, 34, 18, 50
  .word 34, 2, 50, 17, 49, 1, 35, 17, 49, 1, 50, 18, 2, 34, 17, 49
  .word 33, 17, 49, 0
cheat_route_10:
  .word 3, 34, 17, 1, 50, 21, 35, 2, 49, 17, 33, 17, 49, 18, 50, 1
  .word 50, 3, 50, 3, 34, 17, 34, 1, 34, 19, 33, 20, 51, 4, 20, 34
  .word 2, 49, 34, 2, 49, 17, 33, 17, 49, 18, 50, 2, 17, 50, 3, 50
  .word 3, 34, 22, 0
