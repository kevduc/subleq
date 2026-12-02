; @icon: 0C0-FCF-0A0
; @desc: Guide a little relay robot across three rooms. Collect three signal cells to unlock each hatch. Arrows move, Space jumps.
; ============================================================================
; SIGNAL STEPS
; ============================================================================
; Left/Right or A/D: move. Space or Up: jump.
; Yellow cells power the hatch. Silver means locked, lime means open.
; Crimson spikes and falls restart the room. The top-left pips show the
; cells collected, and the top-right ticks show the room number.
; ============================================================================

.const TICK = 3
.const JUMP = 7
.const CELLS = 3
.const ROOMS = 3
.const LAST_ROW = VRAM + 31 * 32
.const TERRAIN = 5
.const LOCKED = 6
.const SPIKE = 8
.const CELL = 10
.const OPEN = 11
.const BODY = 12
.const LENS = 15

start:
  room, room
load_room:
  cells, cells
  rise, rise
  queued_jump, queued_jump
  grounded, grounded
  =-1, grounded
  tick, tick
  px, px
  =-2, px

  ; Clear VRAM, then paint the current room or the victory screen.
clear_screen_setup:
  ptr, ptr
  =-VRAM, ptr
  count, count
  =-1024, count
clear_screen:
  clear_a, clear_a
  clear_a + 1, clear_a + 1
  Z, Z
  ptr, Z
  Z, clear_a
  Z, clear_a + 1
clear_a:
  0, 0
  =-1, ptr
  =1, count, room_data
  Z, Z, clear_screen

room_data:
  T, T
  =-ROOMS, T
  room, T, win_data
  room_lookup, room_lookup
  =-room_table, room_lookup
  Z, Z
  room, Z
  Z, room_lookup
  data_ptr, data_ptr
  T, T
room_lookup:
  0, T
  T, data_ptr
  ret_data + 2, ret_data + 2
  =-room_spawn, ret_data + 2
  Z, Z, next_data
room_spawn:
  player, player
  neg_value, player
  ret_data + 2, ret_data + 2
  =-room_hatch, ret_data + 2
  Z, Z, next_data
room_hatch:
  hatch, hatch
  neg_value, hatch
  Z, Z, read_span
win_data:
  data_ptr, data_ptr
  =-victory_art, data_ptr
read_span:
  ret_data + 2, ret_data + 2
  =-span_address, ret_data + 2
  Z, Z, next_data
span_address:
  T, T
  neg_value, T
  =0, T, init_hud
  ptr, ptr
  neg_value, ptr
  ret_data + 2, ret_data + 2
  =-span_length, ret_data + 2
  Z, Z, next_data
span_length:
  count, count
  neg_value, count
  ret_data + 2, ret_data + 2
  =-span_pixel, ret_data + 2
  Z, Z, next_data
span_pixel:
  write_span + 1, write_span + 1
  Z, Z
  ptr, Z
  Z, write_span + 1
write_span:
  neg_value, 0
  =-1, ptr
  =1, count, read_span
  Z, Z, span_pixel

init_hud:
  T, T
  =-ROOMS, T
  room, T, victory_hud
  =-TERRAIN, VRAM
  =-TERRAIN, VRAM + 1
  =-TERRAIN, VRAM + 2
  =-BODY, VRAM + 29
  T, T
  =-1, T
  room, T, room_two_tick
  Z, Z, draw_player
room_two_tick:
  =-BODY, VRAM + 30
  =-1, T, room_three_tick
  Z, Z, draw_player
room_three_tick:
  =-BODY, VRAM + 31
  Z, Z, draw_player

; ============================================================================
; INPUT AND MOVEMENT
; ============================================================================
frame:
  ; Remember a new jump press even on frames between physics ticks.
  T, T
  =-1, T
  IN_ACTION, T, jump_held
  IN_UP, T, jump_held
  jump_prev, jump_prev
  Z, Z, run_tick
jump_held:
  =0, jump_prev, jump_pressed
  Z, Z, run_tick
jump_pressed:
  =-1, jump_prev
  queued_jump, queued_jump
  =-1, queued_jump
run_tick:
  =1, tick, step
  Z, Z, sync

step:
  tick, tick
  =-TICK, tick
  ; Erase the two pixels of the old player.
  erase_feet, erase_feet
  erase_feet + 1, erase_feet + 1
  erase_lens, erase_lens
  erase_lens + 1, erase_lens + 1
  Z, Z
  player, Z
  Z, erase_feet
  Z, erase_feet + 1
  =-32, Z                         ; Z = -(player - 32), one row above the feet
  Z, erase_lens
  Z, erase_lens + 1
erase_feet:
  0, 0
erase_lens:
  0, 0

  dx, dx
  T, T
  =-1, T
  IN_LEFT, T, try_left
  IN_RIGHT, T, try_right
  Z, Z, vertical
try_left:
  =0, px, vertical
  =1, dx
  Z, Z, try_side
try_right:
  T, T
  =-31, T
  px, T, vertical
  =-1, dx
try_side:
  candidate, candidate
  Z, Z
  player, Z
  dx, Z
  Z, candidate
  ret_move + 2, ret_move + 2
  =-side_done, ret_move + 2
  Z, Z, try_move
side_done:
  =0, blocked, update_x
  Z, Z, vertical
update_x:
  Z, Z
  dx, Z
  Z, px

vertical:
  =0, queued_jump, vertical_step
  queued_jump, queued_jump
  =0, grounded, vertical_step
  rise, rise
  =-JUMP, rise
  SND0_NOTE, SND0_NOTE
  =-56, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-5, SND0_VOL
  SND0_LEN, SND0_LEN
  =-5, SND0_LEN
vertical_step:
  grounded, grounded
  candidate, candidate
  Z, Z
  player, Z
  Z, candidate
  =0, rise, fall
  =1, rise
  =32, candidate
  ret_move + 2, ret_move + 2
  =-rise_done, ret_move + 2
  Z, Z, try_move
rise_done:
  =0, blocked, contacts
  rise, rise
  Z, Z, contacts
fall:
  =-32, candidate
  ret_move + 2, ret_move + 2
  =-fall_done, ret_move + 2
  Z, Z, try_move
fall_done:
  =0, blocked, contacts
  =-1, grounded

contacts:
  T, T
  =-LAST_ROW, T
  player, T, crash
  candidate, candidate
  Z, Z
  player, Z
  Z, candidate
  ret_probe + 2, ret_probe + 2
  =-feet_contact, ret_probe + 2
  Z, Z, probe
feet_contact:
  contact, contact
  Z, Z
  feet_color, Z
  Z, contact
  ret_contact + 2, ret_contact + 2
  =-lens_contact, ret_contact + 2
  Z, Z, check_contact
lens_contact:
  contact, contact
  Z, Z
  lens_color, Z
  Z, contact
  ret_contact + 2, ret_contact + 2
  =-draw_player, ret_contact + 2
  Z, Z, check_contact

check_contact:
  =7, contact, ret_contact
  =1, contact, crash
  =2, contact, collect
  Z, Z, room_done
collect:
  clear_hud_cell, clear_hud_cell
  clear_hud_cell + 1, clear_hud_cell + 1
  hud_cell + 1, hud_cell + 1
  =-VRAM, hud_cell + 1
  Z, Z
  cells, Z
  Z, hud_cell + 1
  Z, Z
  hud_cell + 1, Z
  Z, clear_hud_cell
  Z, clear_hud_cell + 1
clear_hud_cell:
  0, 0
hud_cell:
  =-OPEN, 0
  =-1, cells
  SND1_NOTE, SND1_NOTE
  =-69, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-7, SND1_VOL
  SND1_LEN, SND1_LEN
  =-8, SND1_LEN
  T, T
  =-CELLS, T
  cells, T, open_hatch
  Z, Z, ret_contact
open_hatch:
  clear_hatch, clear_hatch
  clear_hatch + 1, clear_hatch + 1
  set_hatch + 1, set_hatch + 1
  Z, Z
  hatch, Z
  Z, clear_hatch
  Z, clear_hatch + 1
  Z, set_hatch + 1
clear_hatch:
  0, 0
set_hatch:
  =-OPEN, 0
ret_contact:
  Z, Z, 0

crash:
  SND2_NOTE, SND2_NOTE
  =-22, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-8, SND2_VOL
  SND2_LEN, SND2_LEN
  =-17, SND2_LEN
  Z, Z, load_room
room_done:
  SND2_NOTE, SND2_NOTE
  =-76, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-9, SND2_VOL
  SND2_LEN, SND2_LEN
  =-22, SND2_LEN
  =-1, room
  T, T
  =-ROOMS, T
  room, T, clear_screen_setup
  Z, Z, load_room
victory_hud:
  ; All three relay lights turn lime. The banner shows the restart key.
  =-OPEN, VRAM + 29
  =-OPEN, VRAM + 30
  =-OPEN, VRAM + 31
win_release:
  T, T
  =-1, T
  IN_ACTION, T, win_held
  Z, Z, win_wait
win_held:
  =1, SYNC_VBLANK, win_release
win_wait:
  =1, SYNC_VBLANK, win_press
win_press:
  T, T
  =-1, T
  IN_ACTION, T, start
  Z, Z, win_wait

draw_player:
  draw_feet + 1, draw_feet + 1
  draw_lens + 1, draw_lens + 1
  Z, Z
  player, Z
  Z, draw_feet + 1
  =-32, Z
  Z, draw_lens + 1
draw_feet:
  =-BODY, 0
draw_lens:
  =-LENS, 0
sync:
  Z, Z
  =1, SYNC_VBLANK, frame

; ============================================================================
; HELPERS
; ============================================================================

; Try a candidate position. Both body pixels must clear the solid tiles.
try_move:
  blocked, blocked
  T, T
  Z, Z
  candidate, Z
  Z, T
  =(VRAM + 32), T, move_blocked
  ret_probe + 2, ret_probe + 2
  =-check_feet, ret_probe + 2
  Z, Z, probe
check_feet:
  T, T
  Z, Z
  feet_color, Z
  Z, T
  =0, T, check_lens
  =LOCKED, T, move_blocked
check_lens:
  T, T
  Z, Z
  lens_color, Z
  Z, T
  =0, T, move_clear
  =LOCKED, T, move_blocked
move_clear:
  player, player
  Z, Z
  candidate, Z
  Z, player
  Z, Z, ret_move
move_blocked:
  =-1, blocked
ret_move:
  Z, Z, 0

probe:
  read_feet, read_feet
  read_lens, read_lens
  Z, Z
  candidate, Z
  Z, read_feet
  =-32, Z
  Z, read_lens
  T, T
read_feet:
  0, T
  feet_color, feet_color
  T, feet_color
  T, T
read_lens:
  0, T
  lens_color, lens_color
  T, lens_color
ret_probe:
  Z, Z, 0

next_data:
  read_data, read_data
  Z, Z
  data_ptr, Z
  Z, read_data
  neg_value, neg_value
read_data:
  0, neg_value
  =-1, data_ptr
ret_data:
  Z, Z, 0

Z:           .word 0
T:           .word 0
room:        .word 0
cells:       .word 0
grounded:    .word 0
jump_prev:   .word 0
queued_jump: .word 0
rise:        .word 0
tick:        .word 0
player:      .word 0
px:          .word 0
dx:          .word 0
hatch:       .word 0
ptr:         .word 0
count:       .word 0
data_ptr:    .word 0
neg_value:   .word 0
candidate:   .word 0
blocked:     .word 0
feet_color:  .word 0
lens_color:  .word 0
contact:     .word 0

; Room header: spawn (feet), hatch. Each span is (VRAM address, length, color).
; A zero address ends the list. The coordinate expressions are y * 32 + x.
room_table: .word docks, gantry, array

docks:
  .word VRAM + 26 * 32 + 2, VRAM + 26 * 32 + 31
  .word VRAM + 27 * 32,      9, TERRAIN
  .word VRAM + 28 * 32,      9, 3
  .word VRAM + 27 * 32 + 13, 9, TERRAIN
  .word VRAM + 28 * 32 + 13, 9, 3
  .word VRAM + 27 * 32 + 26, 6, TERRAIN
  .word VRAM + 28 * 32 + 26, 6, 3
  .word VRAM + 26 * 32 + 4,  1, CELL
  .word VRAM + 26 * 32 + 17, 1, CELL
  .word VRAM + 26 * 32 + 28, 1, CELL
  .word VRAM + 26 * 32 + 31, 1, LOCKED
  .word 0

gantry:
  .word VRAM + 27 * 32 + 2, VRAM + 20 * 32 + 30
  .word VRAM + 28 * 32,      9, TERRAIN
  .word VRAM + 29 * 32,      9, 4
  .word VRAM + 24 * 32 + 13, 9, TERRAIN
  .word VRAM + 25 * 32 + 13, 9, 4
  .word VRAM + 21 * 32 + 25, 7, TERRAIN
  .word VRAM + 22 * 32 + 25, 7, 4
  .word VRAM + 27 * 32 + 5,  1, CELL
  .word VRAM + 23 * 32 + 17, 1, CELL
  .word VRAM + 20 * 32 + 28, 1, CELL
  .word VRAM + 20 * 32 + 30, 1, LOCKED
  .word 0

; Victory screen: WIN, the relay robot, and SPACE to restart.
victory_art:
  .word VRAM + 6 * 32 + 1, 2, OPEN
  .word VRAM + 7 * 32 + 1, 2, OPEN
  .word VRAM + 6 * 32 + 9, 2, OPEN
  .word VRAM + 7 * 32 + 9, 2, OPEN
  .word VRAM + 6 * 32 + 13, 6, OPEN
  .word VRAM + 7 * 32 + 13, 6, OPEN
  .word VRAM + 6 * 32 + 21, 2, OPEN
  .word VRAM + 7 * 32 + 21, 2, OPEN
  .word VRAM + 6 * 32 + 29, 2, OPEN
  .word VRAM + 7 * 32 + 29, 2, OPEN
  .word VRAM + 8 * 32 + 1, 2, OPEN
  .word VRAM + 9 * 32 + 1, 2, OPEN
  .word VRAM + 8 * 32 + 9, 2, OPEN
  .word VRAM + 9 * 32 + 9, 2, OPEN
  .word VRAM + 8 * 32 + 15, 2, OPEN
  .word VRAM + 9 * 32 + 15, 2, OPEN
  .word VRAM + 8 * 32 + 21, 4, OPEN
  .word VRAM + 9 * 32 + 21, 4, OPEN
  .word VRAM + 8 * 32 + 29, 2, OPEN
  .word VRAM + 9 * 32 + 29, 2, OPEN
  .word VRAM + 10 * 32 + 1, 2, OPEN
  .word VRAM + 11 * 32 + 1, 2, OPEN
  .word VRAM + 10 * 32 + 5, 2, OPEN
  .word VRAM + 11 * 32 + 5, 2, OPEN
  .word VRAM + 10 * 32 + 9, 2, OPEN
  .word VRAM + 11 * 32 + 9, 2, OPEN
  .word VRAM + 10 * 32 + 15, 2, OPEN
  .word VRAM + 11 * 32 + 15, 2, OPEN
  .word VRAM + 10 * 32 + 21, 2, OPEN
  .word VRAM + 11 * 32 + 21, 2, OPEN
  .word VRAM + 10 * 32 + 25, 2, OPEN
  .word VRAM + 11 * 32 + 25, 2, OPEN
  .word VRAM + 10 * 32 + 29, 2, OPEN
  .word VRAM + 11 * 32 + 29, 2, OPEN
  .word VRAM + 12 * 32 + 1, 2, OPEN
  .word VRAM + 13 * 32 + 1, 2, OPEN
  .word VRAM + 12 * 32 + 5, 2, OPEN
  .word VRAM + 13 * 32 + 5, 2, OPEN
  .word VRAM + 12 * 32 + 9, 2, OPEN
  .word VRAM + 13 * 32 + 9, 2, OPEN
  .word VRAM + 12 * 32 + 15, 2, OPEN
  .word VRAM + 13 * 32 + 15, 2, OPEN
  .word VRAM + 12 * 32 + 21, 2, OPEN
  .word VRAM + 13 * 32 + 21, 2, OPEN
  .word VRAM + 12 * 32 + 27, 4, OPEN
  .word VRAM + 13 * 32 + 27, 4, OPEN
  .word VRAM + 14 * 32 + 3, 2, OPEN
  .word VRAM + 15 * 32 + 3, 2, OPEN
  .word VRAM + 14 * 32 + 7, 2, OPEN
  .word VRAM + 15 * 32 + 7, 2, OPEN
  .word VRAM + 14 * 32 + 13, 6, OPEN
  .word VRAM + 15 * 32 + 13, 6, OPEN
  .word VRAM + 14 * 32 + 21, 2, OPEN
  .word VRAM + 15 * 32 + 21, 2, OPEN
  .word VRAM + 14 * 32 + 29, 2, OPEN
  .word VRAM + 15 * 32 + 29, 2, OPEN
  .word VRAM + 18 * 32 + 15, 2, LENS
  .word VRAM + 19 * 32 + 14, 4, BODY
  .word VRAM + 20 * 32 + 14, 4, BODY
  .word VRAM + 21 * 32 + 14, 4, BODY
  .word VRAM + 22 * 32 + 14, 1, LENS
  .word VRAM + 22 * 32 + 17, 1, LENS
  .word VRAM + 26 * 32 + 6, 3, LOCKED
  .word VRAM + 26 * 32 + 10, 2, LOCKED
  .word VRAM + 26 * 32 + 15, 1, LOCKED
  .word VRAM + 26 * 32 + 19, 2, LOCKED
  .word VRAM + 26 * 32 + 22, 3, LOCKED
  .word VRAM + 27 * 32 + 6, 1, LOCKED
  .word VRAM + 27 * 32 + 10, 1, LOCKED
  .word VRAM + 27 * 32 + 12, 1, LOCKED
  .word VRAM + 27 * 32 + 14, 1, LOCKED
  .word VRAM + 27 * 32 + 16, 1, LOCKED
  .word VRAM + 27 * 32 + 18, 1, LOCKED
  .word VRAM + 27 * 32 + 22, 1, LOCKED
  .word VRAM + 28 * 32 + 6, 3, LOCKED
  .word VRAM + 28 * 32 + 10, 2, LOCKED
  .word VRAM + 28 * 32 + 14, 3, LOCKED
  .word VRAM + 28 * 32 + 18, 1, LOCKED
  .word VRAM + 28 * 32 + 22, 2, LOCKED
  .word VRAM + 29 * 32 + 8, 1, LOCKED
  .word VRAM + 29 * 32 + 10, 1, LOCKED
  .word VRAM + 29 * 32 + 14, 1, LOCKED
  .word VRAM + 29 * 32 + 16, 1, LOCKED
  .word VRAM + 29 * 32 + 18, 1, LOCKED
  .word VRAM + 29 * 32 + 22, 1, LOCKED
  .word VRAM + 30 * 32 + 6, 3, LOCKED
  .word VRAM + 30 * 32 + 10, 1, LOCKED
  .word VRAM + 30 * 32 + 14, 1, LOCKED
  .word VRAM + 30 * 32 + 16, 1, LOCKED
  .word VRAM + 30 * 32 + 19, 2, LOCKED
  .word VRAM + 30 * 32 + 22, 3, LOCKED
  .word 0

array:
  .word VRAM + 27 * 32 + 2, VRAM + 20 * 32 + 30
  .word VRAM + 28 * 32,     11, TERRAIN
  .word VRAM + 29 * 32,     11, 2
  .word VRAM + 24 * 32 + 12, 7, TERRAIN
  .word VRAM + 25 * 32 + 12, 7, 2
  .word VRAM + 27 * 32 + 20, 6, TERRAIN
  .word VRAM + 28 * 32 + 20, 6, 2
  .word VRAM + 21 * 32 + 26, 6, TERRAIN
  .word VRAM + 22 * 32 + 26, 6, 2
  .word VRAM + 27 * 32 + 4,  1, CELL
  .word VRAM + 23 * 32 + 16, 1, CELL
  .word VRAM + 26 * 32 + 24, 1, CELL
  .word VRAM + 27 * 32 + 8,  1, SPIKE
  .word VRAM + 26 * 32 + 20, 1, SPIKE
  .word VRAM + 20 * 32 + 30, 1, LOCKED
  .word 0
