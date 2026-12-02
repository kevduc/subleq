; @icon: 0CB-0B0-BC0
; @desc: Explore six scrolling relay stations. Jump gaps, dodge patrols and collect three signal cells to unlock each hatch.
; ============================================================================
; RIFT RELAY
; ============================================================================
; Left/Right or A/D: move. Space or Up: jump.
; Yellow cells power each hatch. Silver means locked, lime means open.
; Avoid orange patrols and crimson spikes. Falls and hits retry the station.
; The camera follows on both axes. Pips show charge (left) and station (right).
; ============================================================================

.const TICK = 3
.const JUMP = 9
.const CELLS = 3
.const ROOMS = 6
.const WIDTH = 96
.const HEIGHT = 64
.const WORLD_SIZE = WIDTH * HEIGHT
.const ENEMY_WORDS = 12
.const PATROL_TICK = 2
.const SKY = 1
.const TERRAIN = 5
.const LOCKED = 6
.const SPIKE = 8
.const ENEMY = 9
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
  =-3, px

  ; Clear the world buffer for a station, or VRAM for the victory artwork.
clear_screen_setup:
  ptr, ptr
  count, count
  T, T
  =-ROOMS, T
  room, T, clear_victory
  =-world, ptr
  =-WORLD_SIZE, count
  Z, Z, clear_screen
clear_victory:
  =-VRAM, ptr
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
  =-room_spawn_y, ret_data + 2
  Z, Z, next_data
room_spawn_y:
  py, py
  neg_value, py
  ret_data + 2, ret_data + 2
  =-room_hatch, ret_data + 2
  Z, Z, next_data
room_hatch:
  hatch, hatch
  neg_value, hatch
  ret_data + 2, ret_data + 2
  =-room_patrols, ret_data + 2
  Z, Z, next_data
room_patrols:
  enemy_data, enemy_data
  neg_value, enemy_data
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
  =0, T, finish_scene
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

finish_scene:
  T, T
  =-ROOMS, T
  room, T, victory_hud
  Z, Z, init_patrols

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
  =1, enemy_wait, advance_patrols
move_player:
  dx, dx
  T, T
  =-1, T
  IN_LEFT, T, try_left
  IN_RIGHT, T, try_right
  Z, Z, vertical
try_left:
  T, T
  =-2, T
  px, T, left_clear
  Z, Z, vertical
left_clear:
  =1, dx
  Z, Z, try_side
try_right:
  T, T
  =-(WIDTH - 2), T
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
  =WIDTH, candidate
  ret_move + 2, ret_move + 2
  =-rise_done, ret_move + 2
  Z, Z, try_move
rise_done:
  =0, blocked, rose
  rise, rise
  Z, Z, contacts
rose:
  =1, py
  Z, Z, contacts
fall:
  =-WIDTH, candidate
  ret_move + 2, ret_move + 2
  =-fall_done, ret_move + 2
  Z, Z, try_move
fall_done:
  =0, blocked, fell
  =-1, grounded
  Z, Z, contacts
fell:
  =-1, py

contacts:
  T, T
  =-(world + (HEIGHT - 1) * WIDTH), T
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
  contact_addr, contact_addr
  Z, Z
  feet_color, Z
  Z, contact
  Z, Z
  player, Z
  Z, contact_addr
  ret_contact + 2, ret_contact + 2
  =-lens_contact, ret_contact + 2
  Z, Z, check_contact
lens_contact:
  contact, contact
  contact_addr, contact_addr
  Z, Z
  lens_color, Z
  Z, contact
  Z, Z
  player, Z
  =-WIDTH, Z
  Z, contact_addr
  ret_contact + 2, ret_contact + 2
  =-render_view, ret_contact + 2
  Z, Z, check_contact

check_contact:
  =7, contact, ret_contact
  =2, contact, crash
  =1, contact, collect
  Z, Z, room_done
collect:
  consume_cell, consume_cell
  consume_cell + 1, consume_cell + 1
  Z, Z
  contact_addr, Z
  Z, consume_cell
  Z, consume_cell + 1
consume_cell:
  0, 0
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
  ; The banner shows the restart key. All six station lights turn lime.
  =-OPEN, VRAM + 26
  =-OPEN, VRAM + 27
  =-OPEN, VRAM + 28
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

sync:
  Z, Z
  =1, SYNC_VBLANK, frame

; ============================================================================
; HELPERS
; ============================================================================

; Scroll a 32x32 window through the world. Clamp each axis independently.
render_view:
  cam_x, cam_x
  Z, Z
  px, Z
  Z, cam_x
  =15, cam_x, camera_left
  T, T
  =-(WIDTH - 32), T
  cam_x, T, camera_right
  Z, Z, camera_vertical
camera_left:
  cam_x, cam_x
  Z, Z, camera_vertical
camera_right:
  cam_x, cam_x
  =-(WIDTH - 32), cam_x
camera_vertical:
  cam_y, cam_y
  Z, Z
  py, Z
  Z, cam_y
  =16, cam_y, camera_top
  T, T
  =-(HEIGHT - 32), T
  cam_y, T, camera_bottom
  Z, Z, view_start
camera_top:
  cam_y, cam_y
  Z, Z, view_start
camera_bottom:
  cam_y, cam_y
  =-(HEIGHT - 32), cam_y
view_start:
  view_read, view_read
  =-world, view_read
  Z, Z
  cam_x, Z
  Z, view_read
  T, T
  Z, Z
  cam_y, Z
  Z, T
view_y:
  =0, T, view_setup
  =-WIDTH, view_read
  =1, T
  Z, Z, view_y
view_setup:
  view_clear, view_clear
  view_clear + 1, view_clear + 1
  view_write + 1, view_write + 1
  =-VRAM, view_clear
  =-VRAM, view_clear + 1
  =-VRAM, view_write + 1
  rows_left, rows_left
  =-32, rows_left
view_row:
  count, count
  =-32, count
view_pixel:
  T, T
view_read:
  0, T
  Z, Z
  T, Z
  =0, Z, view_sky
  Z, Z, view_store
view_sky:
  =SKY, T
view_store:
view_clear:
  0, 0
view_write:
  T, 0
  =-1, view_read
  =-1, view_clear
  =-1, view_clear + 1
  =-1, view_write + 1
  =1, count, view_next_row
  Z, Z, view_pixel
view_next_row:
  =1, rows_left, overlay_robot
  =-(WIDTH - 32), view_read
  Z, Z, view_row

; Overlay the robot without changing the world tiles used for collisions.
overlay_robot:
  sprite_base, sprite_base
  =-VRAM, sprite_base
  Z, Z
  px, Z
  Z, sprite_base
  cam_x, sprite_base
  T, T
  Z, Z
  py, Z
  Z, T
  cam_y, T
robot_y:
  =0, T, robot_sprite
  =-32, sprite_base
  =1, T
  Z, Z, robot_y
robot_sprite:
  data_ptr, data_ptr
  =-robot_pixels, data_ptr
robot_next_pixel:
  ret_data + 2, ret_data + 2
  =-robot_pixel_offset, ret_data + 2
  Z, Z, next_data
robot_pixel_offset:
  T, T
  =-99, T
  neg_value, T, overlay_hud       ; offset -99 ends the sprite
  ptr, ptr
  Z, Z
  sprite_base, Z
  Z, ptr
  neg_value, ptr
  ret_data + 2, ret_data + 2
  =-robot_pixel_color, ret_data + 2
  Z, Z, next_data
robot_pixel_color:
  robot_clear, robot_clear
  robot_clear + 1, robot_clear + 1
  robot_write + 1, robot_write + 1
  Z, Z
  ptr, Z
  Z, robot_clear
  Z, robot_clear + 1
  Z, robot_write + 1
robot_clear:
  0, 0
robot_write:
  neg_value, 0
  Z, Z, robot_next_pixel

overlay_hud:
  hud_clear, hud_clear
  hud_clear + 1, hud_clear + 1
  =-VRAM, hud_clear
  =-VRAM, hud_clear + 1
  count, count
  =-32, count
hud_clear:
  0, 0
  =-1, hud_clear
  =-1, hud_clear + 1
  =1, count, hud_pips
  Z, Z, hud_clear
hud_pips:
  =-TERRAIN, VRAM
  =-TERRAIN, VRAM + 1
  =-TERRAIN, VRAM + 2
  =-TERRAIN, VRAM + 26
  =-TERRAIN, VRAM + 27
  =-TERRAIN, VRAM + 28
  =-TERRAIN, VRAM + 29
  =-TERRAIN, VRAM + 30
  =-TERRAIN, VRAM + 31
  T, T
  Z, Z
  cells, Z
  Z, T
  charge_pip + 1, charge_pip + 1
  =-VRAM, charge_pip + 1
charge_loop:
  =0, T, room_pips
charge_pip:
  =-(OPEN - TERRAIN), 0
  =-1, charge_pip + 1
  =1, T
  Z, Z, charge_loop
room_pips:
  T, T
  =-1, T
  Z, Z
  room, Z
  Z, T
  room_pip + 1, room_pip + 1
  =-(VRAM + 26), room_pip + 1
room_pip:
  =-(BODY - TERRAIN), 0
  =-1, room_pip + 1
  =1, T, sync
  Z, Z, room_pip

; Each patrol has four words: position, minimum address, maximum address,
; signed stride. A zero position ends the list.
init_patrols:
  enemy_wait, enemy_wait
  patrol_read, patrol_read
  Z, Z
  enemy_data, Z
  Z, patrol_read
  patrol_clear, patrol_clear
  patrol_clear + 1, patrol_clear + 1
  patrol_write + 1, patrol_write + 1
  =-enemy_state, patrol_clear
  =-enemy_state, patrol_clear + 1
  =-enemy_state, patrol_write + 1
  count, count
  =-ENEMY_WORDS, count
patrol_copy:
  T, T
patrol_read:
  0, T
patrol_clear:
  0, 0
patrol_write:
  T, 0
  =-1, patrol_read
  =-1, patrol_clear
  =-1, patrol_clear + 1
  =-1, patrol_write + 1
  =1, count, render_view
  Z, Z, patrol_copy

advance_patrols:
  enemy_wait, enemy_wait
  =-PATROL_TICK, enemy_wait
  data_ptr, data_ptr
  =-enemy_state, data_ptr
patrol_next:
  T, T
  =-(enemy_state + ENEMY_WORDS), T
  data_ptr, T, move_player
  ret_data + 2, ret_data + 2
  =-read_patrol_position, ret_data + 2
  Z, Z, next_data
read_patrol_position:
  enemy_pos, enemy_pos
  neg_value, enemy_pos
  =0, enemy_pos, move_player
  ret_data + 2, ret_data + 2
  =-read_patrol_min, ret_data + 2
  Z, Z, next_data
read_patrol_min:
  enemy_min, enemy_min
  neg_value, enemy_min
  ret_data + 2, ret_data + 2
  =-read_patrol_max, ret_data + 2
  Z, Z, next_data
read_patrol_max:
  enemy_max, enemy_max
  neg_value, enemy_max
  ret_data + 2, ret_data + 2
  =-read_patrol_step, ret_data + 2
  Z, Z, next_data
read_patrol_step:
  enemy_target, enemy_target
  Z, Z
  enemy_pos, Z
  Z, enemy_target
  neg_value, enemy_target
  T, T
  Z, Z
  enemy_min, Z
  Z, T
  enemy_target, T, check_patrol_max
  Z, Z, reverse_patrol
check_patrol_max:
  T, T
  Z, Z
  enemy_target, Z
  Z, T
  enemy_max, T, commit_patrol
reverse_patrol:
  ; Replace the stride with its negation and keep the same position this tick.
  Z, Z
  data_ptr, Z
  =-1, Z
  reverse_clear, reverse_clear
  reverse_clear + 1, reverse_clear + 1
  reverse_write + 1, reverse_write + 1
  Z, reverse_clear
  Z, reverse_clear + 1
  Z, reverse_write + 1
  T, T
  neg_value, T
reverse_clear:
  0, 0
reverse_write:
  T, 0
  enemy_target, enemy_target
  Z, Z
  enemy_pos, Z
  Z, enemy_target
commit_patrol:
  enemy_erase, enemy_erase
  enemy_erase + 1, enemy_erase + 1
  Z, Z
  enemy_pos, Z
  Z, enemy_erase
  Z, enemy_erase + 1
enemy_erase:
  0, 0
  enemy_draw + 1, enemy_draw + 1
  Z, Z
  enemy_target, Z
  Z, enemy_draw + 1
enemy_draw:
  =-ENEMY, 0
  position_clear, position_clear
  position_clear + 1, position_clear + 1
  position_write + 1, position_write + 1
  Z, Z
  data_ptr, Z
  =-4, Z
  Z, position_clear
  Z, position_clear + 1
  Z, position_write + 1
  Z, Z
  enemy_target, Z
position_clear:
  0, 0
position_write:
  Z, 0
  Z, Z, patrol_next

; Try a candidate position. Both body pixels must clear the solid tiles.
try_move:
  blocked, blocked
  T, T
  Z, Z
  candidate, Z
  Z, T
  =(world + 2 * WIDTH - 1), T, move_blocked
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
  =-WIDTH, Z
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
py:          .word 0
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
contact_addr: .word 0
cam_x:       .word 0
cam_y:       .word 0
sprite_base: .word 0
rows_left:   .word 0
enemy_data:  .word 0
enemy_wait:  .word 0
enemy_pos:   .word 0
enemy_min:   .word 0
enemy_max:   .word 0
enemy_target: .word 0
enemy_state: .fill ENEMY_WORDS, 0

; Pairs of screen offsets and colors relative to the robot's feet.
robot_pixels:
  .word -64, LENS, -33, BODY, -32, BODY, -31, BODY
  .word -1, LENS, 0, BODY, 1, LENS, -99

; Station header: spawn address, feet row, hatch address, patrol table.
; The following spans are (world address, width, color), ending in zero.
room_table: .word dockline, freight_lift, relay_spine, lower_circuit, switchyard, beacon_crown

; Dockline
dockline:
  .word world + 57 * WIDTH + 3, 57, world + 48 * WIDTH + 93, dockline_patrols
  .word world + 58 * WIDTH + 0, 20, TERRAIN
  .word world + 59 * WIDTH + 0, 20, 3
  .word world + 55 * WIDTH + 25, 18, TERRAIN
  .word world + 56 * WIDTH + 25, 18, 3
  .word world + 52 * WIDTH + 47, 20, TERRAIN
  .word world + 53 * WIDTH + 47, 20, 3
  .word world + 49 * WIDTH + 71, 25, TERRAIN
  .word world + 50 * WIDTH + 71, 25, 3
  .word world + 57 * WIDTH + 12, 1, CELL
  .word world + 54 * WIDTH + 36, 1, CELL
  .word world + 48 * WIDTH + 80, 1, CELL
  .word world + 48 * WIDTH + 93, 1, LOCKED
  .word 0
dockline_patrols:
  .fill 12, 0

; Freight Lift
freight_lift:
  .word world + 57 * WIDTH + 3, 57, world + 28 * WIDTH + 93, freight_lift_patrols
  .word world + 58 * WIDTH + 0, 17, TERRAIN
  .word world + 59 * WIDTH + 0, 17, 4
  .word world + 53 * WIDTH + 21, 13, TERRAIN
  .word world + 54 * WIDTH + 21, 13, 4
  .word world + 47 * WIDTH + 37, 13, TERRAIN
  .word world + 48 * WIDTH + 37, 13, 4
  .word world + 41 * WIDTH + 52, 14, TERRAIN
  .word world + 42 * WIDTH + 52, 14, 4
  .word world + 35 * WIDTH + 68, 14, TERRAIN
  .word world + 36 * WIDTH + 68, 14, 4
  .word world + 29 * WIDTH + 83, 13, TERRAIN
  .word world + 30 * WIDTH + 83, 13, 4
  .word world + 57 * WIDTH + 11, 1, CELL
  .word world + 46 * WIDTH + 43, 1, CELL
  .word world + 34 * WIDTH + 77, 1, CELL
  .word world + 40 * WIDTH + 58, 1, ENEMY
  .word world + 28 * WIDTH + 93, 1, LOCKED
  .word 0
freight_lift_patrols:
  .word world + 40 * WIDTH + 58, world + 40 * WIDTH + 55, world + 40 * WIDTH + 62, 1
  .fill 8, 0

; Relay Spine
relay_spine:
  .word world + 57 * WIDTH + 3, 57, world + 17 * WIDTH + 3, relay_spine_patrols
  .word world + 58 * WIDTH + 0, 17, TERRAIN
  .word world + 59 * WIDTH + 0, 17, 2
  .word world + 54 * WIDTH + 22, 15, TERRAIN
  .word world + 55 * WIDTH + 22, 15, 2
  .word world + 50 * WIDTH + 42, 13, TERRAIN
  .word world + 51 * WIDTH + 42, 13, 2
  .word world + 46 * WIDTH + 58, 13, TERRAIN
  .word world + 47 * WIDTH + 58, 13, 2
  .word world + 42 * WIDTH + 75, 19, TERRAIN
  .word world + 43 * WIDTH + 75, 19, 2
  .word world + 34 * WIDTH + 73, 14, TERRAIN
  .word world + 35 * WIDTH + 73, 14, 2
  .word world + 28 * WIDTH + 55, 14, TERRAIN
  .word world + 29 * WIDTH + 55, 14, 2
  .word world + 24 * WIDTH + 38, 13, TERRAIN
  .word world + 25 * WIDTH + 38, 13, 2
  .word world + 20 * WIDTH + 19, 14, TERRAIN
  .word world + 21 * WIDTH + 19, 14, 2
  .word world + 18 * WIDTH + 0, 14, TERRAIN
  .word world + 19 * WIDTH + 0, 14, 2
  .word world + 53 * WIDTH + 28, 1, CELL
  .word world + 41 * WIDTH + 88, 1, CELL
  .word world + 23 * WIDTH + 44, 1, CELL
  .word world + 45 * WIDTH + 61, 1, SPIKE
  .word world + 19 * WIDTH + 24, 1, SPIKE
  .word world + 49 * WIDTH + 49, 1, ENEMY
  .word world + 38 * WIDTH + 70, 1, ENEMY
  .word world + 17 * WIDTH + 3, 1, LOCKED
  .word 0
relay_spine_patrols:
  .word world + 49 * WIDTH + 49, world + 49 * WIDTH + 46, world + 49 * WIDTH + 52, 1
  .word world + 38 * WIDTH + 70, world + 35 * WIDTH + 70, world + 42 * WIDTH + 70, WIDTH
  .fill 4, 0

; Lower Circuit
lower_circuit:
  .word world + 22 * WIDTH + 3, 22, world + 25 * WIDTH + 94, lower_circuit_patrols
  .word world + 23 * WIDTH + 0, 16, TERRAIN
  .word world + 24 * WIDTH + 0, 16, 4
  .word world + 31 * WIDTH + 20, 12, TERRAIN
  .word world + 32 * WIDTH + 20, 12, 4
  .word world + 39 * WIDTH + 36, 13, TERRAIN
  .word world + 40 * WIDTH + 36, 13, 4
  .word world + 51 * WIDTH + 47, 16, TERRAIN
  .word world + 52 * WIDTH + 47, 16, 4
  .word world + 57 * WIDTH + 67, 12, TERRAIN
  .word world + 58 * WIDTH + 67, 12, 4
  .word world + 54 * WIDTH + 83, 13, TERRAIN
  .word world + 55 * WIDTH + 83, 13, 4
  .word world + 46 * WIDTH + 82, 13, TERRAIN
  .word world + 47 * WIDTH + 82, 13, 4
  .word world + 39 * WIDTH + 70, 10, TERRAIN
  .word world + 40 * WIDTH + 70, 10, 4
  .word world + 33 * WIDTH + 81, 10, TERRAIN
  .word world + 34 * WIDTH + 81, 10, 4
  .word world + 26 * WIDTH + 91, 5, TERRAIN
  .word world + 27 * WIDTH + 91, 5, 4
  .word world + 30 * WIDTH + 25, 1, CELL
  .word world + 50 * WIDTH + 55, 1, CELL
  .word world + 53 * WIDTH + 91, 1, CELL
  .word world + 30 * WIDTH + 29, 1, SPIKE
  .word world + 56 * WIDTH + 73, 1, SPIKE
  .word world + 50 * WIDTH + 50, 1, ENEMY
  .word world + 43 * WIDTH + 80, 1, ENEMY
  .word world + 25 * WIDTH + 94, 1, LOCKED
  .word 0
lower_circuit_patrols:
  .word world + 50 * WIDTH + 50, world + 50 * WIDTH + 49, world + 50 * WIDTH + 53, 1
  .word world + 43 * WIDTH + 80, world + 32 * WIDTH + 80, world + 48 * WIDTH + 80, WIDTH
  .fill 4, 0

; Switchyard
switchyard:
  .word world + 57 * WIDTH + 3, 57, world + 7 * WIDTH + 3, switchyard_patrols
  .word world + 58 * WIDTH + 0, 15, TERRAIN
  .word world + 59 * WIDTH + 0, 15, 2
  .word world + 53 * WIDTH + 20, 11, TERRAIN
  .word world + 54 * WIDTH + 20, 11, 2
  .word world + 47 * WIDTH + 36, 11, TERRAIN
  .word world + 48 * WIDTH + 36, 11, 2
  .word world + 41 * WIDTH + 50, 11, TERRAIN
  .word world + 42 * WIDTH + 50, 11, 2
  .word world + 35 * WIDTH + 64, 11, TERRAIN
  .word world + 36 * WIDTH + 64, 11, 2
  .word world + 30 * WIDTH + 79, 16, TERRAIN
  .word world + 31 * WIDTH + 79, 16, 2
  .word world + 25 * WIDTH + 62, 12, TERRAIN
  .word world + 26 * WIDTH + 62, 12, 2
  .word world + 20 * WIDTH + 46, 12, TERRAIN
  .word world + 21 * WIDTH + 46, 12, 2
  .word world + 16 * WIDTH + 29, 13, TERRAIN
  .word world + 17 * WIDTH + 29, 13, 2
  .word world + 11 * WIDTH + 14, 11, TERRAIN
  .word world + 12 * WIDTH + 14, 11, 2
  .word world + 8 * WIDTH + 0, 10, TERRAIN
  .word world + 9 * WIDTH + 0, 10, 2
  .word world + 52 * WIDTH + 25, 1, CELL
  .word world + 29 * WIDTH + 87, 1, CELL
  .word world + 15 * WIDTH + 34, 1, CELL
  .word world + 46 * WIDTH + 42, 1, SPIKE
  .word world + 34 * WIDTH + 69, 1, SPIKE
  .word world + 10 * WIDTH + 20, 1, SPIKE
  .word world + 40 * WIDTH + 57, 1, ENEMY
  .word world + 29 * WIDTH + 83, 1, ENEMY
  .word world + 23 * WIDTH + 43, 1, ENEMY
  .word world + 7 * WIDTH + 3, 1, LOCKED
  .word 0
switchyard_patrols:
  .word world + 40 * WIDTH + 57, world + 40 * WIDTH + 54, world + 40 * WIDTH + 59, 1
  .word world + 29 * WIDTH + 83, world + 29 * WIDTH + 82, world + 29 * WIDTH + 85, -1
  .word world + 23 * WIDTH + 43, world + 19 * WIDTH + 43, world + 27 * WIDTH + 43, WIDTH

; Beacon Crown
beacon_crown:
  .word world + 59 * WIDTH + 3, 59, world + 8 * WIDTH + 93, beacon_crown_patrols
  .word world + 60 * WIDTH + 0, 15, TERRAIN
  .word world + 61 * WIDTH + 0, 15, 3
  .word world + 56 * WIDTH + 19, 13, TERRAIN
  .word world + 57 * WIDTH + 19, 13, 3
  .word world + 52 * WIDTH + 37, 13, TERRAIN
  .word world + 53 * WIDTH + 37, 13, 3
  .word world + 48 * WIDTH + 55, 10, TERRAIN
  .word world + 49 * WIDTH + 55, 10, 3
  .word world + 44 * WIDTH + 70, 12, TERRAIN
  .word world + 45 * WIDTH + 70, 12, 3
  .word world + 40 * WIDTH + 87, 9, TERRAIN
  .word world + 41 * WIDTH + 87, 9, 3
  .word world + 34 * WIDTH + 73, 10, TERRAIN
  .word world + 35 * WIDTH + 73, 10, 3
  .word world + 30 * WIDTH + 59, 10, TERRAIN
  .word world + 31 * WIDTH + 59, 10, 3
  .word world + 26 * WIDTH + 45, 9, TERRAIN
  .word world + 27 * WIDTH + 45, 9, 3
  .word world + 22 * WIDTH + 29, 11, TERRAIN
  .word world + 23 * WIDTH + 29, 11, 3
  .word world + 18 * WIDTH + 14, 10, TERRAIN
  .word world + 19 * WIDTH + 14, 10, 3
  .word world + 14 * WIDTH + 0, 10, TERRAIN
  .word world + 15 * WIDTH + 0, 10, 3
  .word world + 9 * WIDTH + 12, 12, TERRAIN
  .word world + 10 * WIDTH + 12, 12, 3
  .word world + 9 * WIDTH + 30, 13, TERRAIN
  .word world + 10 * WIDTH + 30, 13, 3
  .word world + 9 * WIDTH + 49, 15, TERRAIN
  .word world + 10 * WIDTH + 49, 15, 3
  .word world + 9 * WIDTH + 70, 13, TERRAIN
  .word world + 10 * WIDTH + 70, 13, 3
  .word world + 9 * WIDTH + 89, 7, TERRAIN
  .word world + 10 * WIDTH + 89, 7, 3
  .word world + 39 * WIDTH + 91, 1, CELL
  .word world + 13 * WIDTH + 4, 1, CELL
  .word world + 8 * WIDTH + 58, 1, CELL
  .word world + 51 * WIDTH + 45, 1, SPIKE
  .word world + 21 * WIDTH + 36, 1, SPIKE
  .word world + 8 * WIDTH + 76, 1, SPIKE
  .word world + 55 * WIDTH + 24, 1, ENEMY
  .word world + 33 * WIDTH + 76, 1, ENEMY
  .word world + 9 * WIDTH + 67, 1, ENEMY
  .word world + 8 * WIDTH + 93, 1, LOCKED
  .word 0
beacon_crown_patrols:
  .word world + 55 * WIDTH + 24, world + 55 * WIDTH + 22, world + 55 * WIDTH + 28, 1
  .word world + 33 * WIDTH + 76, world + 33 * WIDTH + 74, world + 33 * WIDTH + 78, -1
  .word world + 9 * WIDTH + 67, world + 4 * WIDTH + 67, world + 17 * WIDTH + 67, WIDTH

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

; Off-screen terrain and entities, rebuilt from the station data.
world: .fill WORLD_SIZE, 0
