; @title: Rift Relay
; @icon: 0CB-0B0-BC0
; @desc: Explore six scrolling relay stations. Jump gaps, dodge patrols and collect three gold keys to unlock each portal.
; ============================================================================
; RIFT RELAY
; ============================================================================
; Left/Right or A/D: move. Space or Up: jump.
; Gold keys power each portal. A silver center means locked, plum means open.
; Avoid red floor patrols, green lift patrols, and lavender spikes.
; Falls and hits retry the station.
; The robot's four visible pixels are its collision box.
; The camera follows on both axes. Pips show charge (left) and station (right).
; ============================================================================

.const TICK = 2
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
.const ENEMY_BODY = 8
.const ENEMY = 9
.const LIFT_BODY = 19
.const LIFT_LENS = 27
.const CELL = 10
.const OPEN = 11
.const SPIKE = 13
.const PORTAL_FRAME = 30          ; magenta in VRAM, passable around the portal center
.const PORTAL_INTERIOR = 2        ; plum when the portal is open
.const KEY_BOW_TOP = 41
.const KEY_BOW_LEFT = 57
.const KEY_SHAFT_NEAR = 74
.const KEY_SHAFT_FAR = 90
.const KEY_BOW_BOTTOM = 105
.const KEY_TOOTH = 121
.const BODY = 12
.const LENS = 15

start:
  room, room
  warp_left, warp_left
load_room:
  cells, cells
  cheat_idx, cheat_idx
  rise, rise
  queued_jump, queued_jump
  grounded, grounded
  =-1, grounded
  tick, tick
  px, px
  =-3, px
  facing, facing
  =-1, facing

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
  =1, music_wait, music_step
  Z, Z, frame_input
frame_input:
  T, T
  =-2, T
  bot, T, cheat_takeover
  =1, T, run_tick
  Z, Z, cheat_input
manual_frame:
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
  =0, bot, manual_move
  Z, Z, auto_move
manual_move:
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
  facing, facing
  Z, facing

vertical:
  =0, queued_jump, vertical_step
  queued_jump, queued_jump
  =0, grounded, vertical_step
  rise, rise
  =-JUMP, rise
  =0, warp_left, jump_sound
  Z, Z, vertical_step
jump_sound:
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
  body_dispatch + 2, body_dispatch + 2
  =-check_contact, body_dispatch + 2
  ret_body + 2, ret_body + 2
  =-render_view, ret_body + 2
  Z, Z, scan_body

check_contact:
  =7, contact, body_next
  =2, contact, crash
  =1, contact, collect_center
  =1, contact, room_done
  =(LIFT_LENS - OPEN), contact, crash
  =(PORTAL_FRAME - LIFT_LENS), contact, body_next
  ; The high bits of each key pixel index an offset back to its center.
  ; Touch any part to collect and erase the whole key.
  sprite_base, sprite_base
  Z, Z
  body_read, Z
  Z, sprite_base
  read_key_offset, read_key_offset
  =-key_contact_offsets, read_key_offset
  =(KEY_BOW_TOP + 1 - PORTAL_FRAME), contact, key_touch_offset
next_key_offset:
  =-1, read_key_offset
  =16, contact, key_touch_offset
  Z, Z, next_key_offset
key_touch_offset:
  T, T
read_key_offset:
  0, T
  T, sprite_base
  Z, Z, collect
collect_center:
  sprite_base, sprite_base
  Z, Z
  body_read, Z
  Z, sprite_base
collect:
  sprite_table, sprite_table
  =-cell_erase_pixels, sprite_table
  ret_sprite + 2, ret_sprite + 2
  =-charge_relay, ret_sprite + 2
  Z, Z, stamp_sprite
charge_relay:
  =-1, cells
  ; A short high strike over a slightly longer, lower metallic ring.
  warp_left, warp_left
  SND0_NOTE, SND0_NOTE
  =-82, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-10, SND0_VOL
  SND0_LEN, SND0_LEN
  =-3, SND0_LEN
  SND1_NOTE, SND1_NOTE
  =-63, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-5, SND1_VOL
  SND1_LEN, SND1_LEN
  =-6, SND1_LEN
  T, T
  =-CELLS, T
  cells, T, open_hatch
  Z, Z, body_next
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
  Z, Z, body_next

crash:
  warp_left, warp_left
  SND1_NOTE, SND1_NOTE
  =-22, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-8, SND1_VOL
  SND1_LEN, SND1_LEN
  =-17, SND1_LEN
  Z, Z, load_room
room_done:
  ; Two pitches sweep apart through the transition. Station music has channel 2.
  warp_left, warp_left
  =-13, warp_left
  SND0_NOTE, SND0_NOTE
  =-50, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-6, SND0_VOL
  SND0_LEN, SND0_LEN
  =-10, SND0_LEN
  SND1_NOTE, SND1_NOTE
  =-48, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-8, SND1_VOL
  SND1_LEN, SND1_LEN
  =-15, SND1_LEN
  =-1, room
  T, T
  =-ROOMS, T
  room, T, clear_screen_setup
  Z, Z, load_room
victory_hud:
  bot, bot
  SND2_VOL, SND2_VOL
  ; All six station lights turn lime.
  =-OPEN, VRAM + 26
  =-OPEN, VRAM + 27
  =-OPEN, VRAM + 28
  =-OPEN, VRAM + 29
  =-OPEN, VRAM + 30
  =-OPEN, VRAM + 31
  win_action_prev, win_action_prev
  T, T
  IN_ACTION, T
  T, win_action_prev
  win_finished, win_finished
  win_timer, win_timer
  data_ptr, data_ptr
  =-victory_sequence, data_ptr
  Z, Z, win_animate
win_frame:
  T, T
  =-1, T
  IN_ACTION, T, win_press
  win_action_prev, win_action_prev
  Z, Z, win_animate
win_press:
  =0, win_action_prev, start
win_animate:
  =0, win_finished, win_count
  Z, Z, win_sync
win_count:
  =1, win_timer, win_next_pose
  Z, Z, win_sync
win_next_pose:
  ret_data + 2, ret_data + 2
  =-win_pose_read, ret_data + 2
  Z, Z, next_data
win_pose_read:
  T, T
  neg_value, T
  =0, T, win_animation_done
  win_pose, win_pose
  neg_value, win_pose
  ret_data + 2, ret_data + 2
  =-win_note_read, ret_data + 2
  Z, Z, next_data
win_note_read:
  SND2_NOTE, SND2_NOTE
  neg_value, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-6, SND2_VOL
  ret_data + 2, ret_data + 2
  =-win_duration_read, ret_data + 2
  Z, Z, next_data
win_duration_read:
  win_timer, win_timer
  neg_value, win_timer
  SND2_LEN, SND2_LEN
  neg_value, SND2_LEN
  =1, SND2_LEN
  sprite_base, sprite_base
  =-VRAM, sprite_base
  sprite_table, sprite_table
  =-victory_erase, sprite_table
  ret_sprite + 2, ret_sprite + 2
  =-win_draw_pose, ret_sprite + 2
  Z, Z, stamp_sprite
win_draw_pose:
  sprite_table, sprite_table
  Z, Z
  win_pose, Z
  Z, sprite_table
  ret_sprite + 2, ret_sprite + 2
  =-win_sync, ret_sprite + 2
  Z, Z, stamp_sprite
win_animation_done:
  =-1, win_finished
win_sync:
  =0, warp_left, win_vblank
  warp_return + 2, warp_return + 2
  =-win_vblank, warp_return + 2
  Z, Z, warp_step
win_vblank:
  =1, SYNC_VBLANK, win_frame

sync:
  =0, warp_left, game_vblank
  warp_return + 2, warp_return + 2
  =-game_vblank, warp_return + 2
  Z, Z, warp_step
game_vblank:
  =1, SYNC_VBLANK, frame

warp_step:
  =-2, SND0_NOTE
  =2, SND1_NOTE
  =1, warp_left
warp_return:
  Z, Z, 0
warp_left: .word 0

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
  =OPEN, Z, view_open_portal
  =(15 - OPEN), Z, view_store
  =(PORTAL_FRAME - 15), Z, view_tagged_color
  =-PORTAL_FRAME, Z
view_key_color:
  =16, Z, view_key_palette
  T, T, view_key_color            ; remove the key pixel's high bits
view_key_palette:
  T, T
  =16, T
  Z, T
  Z, Z, view_store
view_tagged_color:
  =-16, T                         ; patrol and portal tags use the low palette color
  Z, Z, view_store
view_sky:
  =SKY, T
  Z, Z, view_store
view_open_portal:
  =-1, Z, view_store              ; values below OPEN keep their palette color
  T, T
  =PORTAL_INTERIOR, T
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
  sprite_table, sprite_table
  =0, facing, sprite_left
  =-robot_right_pixels, sprite_table
  Z, Z, sprite_ready
sprite_left:
  =-robot_left_pixels, sprite_table
sprite_ready:
  ret_sprite + 2, ret_sprite + 2
  =-overlay_hud, ret_sprite + 2
  Z, Z, stamp_sprite

; Paint or erase a sprite using (offset, color) pairs. Offset -999 ends it.
stamp_sprite:
  read_sprite_offset, read_sprite_offset
  read_sprite_color, read_sprite_color
  Z, Z
  sprite_table, Z
  Z, read_sprite_offset
  Z, read_sprite_color
  =-1, read_sprite_color
stamp_next:
  neg_offset, neg_offset
read_sprite_offset:
  0, neg_offset
  T, T
  =-999, T
  neg_offset, T, ret_sprite
  ptr, ptr
  Z, Z
  sprite_base, Z
  Z, ptr
  neg_offset, ptr
  T, T
read_sprite_color:
  0, T
  sprite_clear, sprite_clear
  sprite_clear + 1, sprite_clear + 1
  sprite_write + 1, sprite_write + 1
  Z, Z
  ptr, Z
  Z, sprite_clear
  Z, sprite_clear + 1
  Z, sprite_write + 1
sprite_clear:
  0, 0
sprite_write:
  T, 0
  =-2, read_sprite_offset
  =-2, read_sprite_color
  Z, Z, stamp_next
ret_sprite:
  Z, Z, 0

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
  =1, count, patrols_ready
  Z, Z, patrol_copy
patrols_ready:
  Z, Z, start_music
station_ready:
  =0, bot, render_view
  Z, Z, cheat_load_route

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
  sprite_base, sprite_base
  Z, Z
  enemy_pos, Z
  Z, sprite_base
  sprite_table, sprite_table
  =-enemy_erase_pixels, sprite_table
  ret_sprite + 2, ret_sprite + 2
  =-paint_patrol, ret_sprite + 2
  Z, Z, stamp_sprite
paint_patrol:
  sprite_base, sprite_base
  Z, Z
  enemy_target, Z
  Z, sprite_base
  sprite_table, sprite_table
  T, T
  Z, Z
  neg_value, Z
  Z, T
  =1, T, patrol_stride_low
  Z, Z, paint_lift
patrol_stride_low:
  =-3, T, paint_lift              ; speed below -1 or above +1 means vertical
  =-enemy_pixels, sprite_table
  Z, Z, patrol_sprite_ready
paint_lift:
  =-lift_pixels, sprite_table
patrol_sprite_ready:
  ret_sprite + 2, ret_sprite + 2
  =-save_patrol, ret_sprite + 2
  Z, Z, stamp_sprite
save_patrol:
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

; Try a candidate position. The same four pixels are used for solid and
; contact checks, so the robot's visible footprint matches its collision box.
try_move:
  blocked, blocked
  T, T
  Z, Z
  candidate, Z
  Z, T
  =(world + 2 * WIDTH - 1), T, move_blocked
  body_dispatch + 2, body_dispatch + 2
  =-check_solid, body_dispatch + 2
  ret_body + 2, ret_body + 2
  =-move_clear, ret_body + 2
  Z, Z, scan_body
check_solid:
  =0, contact, body_next
  =LOCKED, contact, move_blocked
  Z, Z, body_next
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

scan_body:
  body_offset, body_offset
  =-body_offsets, body_offset
body_pixel:
  body_read, body_read
  Z, Z
  candidate, Z
  Z, body_read
  T, T
body_offset:
  0, T
  T, body_read
  T, T
body_read:
  0, T
  contact, contact
  T, contact
body_dispatch:
  Z, Z, 0
body_next:
  =-1, body_offset
  T, T
  =-body_offsets_end, T
  body_offset, T, ret_body
  Z, Z, body_pixel
ret_body:
  Z, Z, 0

; ============================================================================
; STATION MUSIC (channel 2, shared tempo within each track)
; ============================================================================

start_music:
  song_lookup, song_lookup
  =-song_table, song_lookup
  Z, Z
  room, Z
  Z, song_lookup
  T, T
song_lookup:
  0, T
  song_tempo_read, song_tempo_read
  song_start, song_start
  T, song_tempo_read
  T, song_start
  =-1, song_start
  T, T
song_tempo_read:
  0, T
  music_tempo, music_tempo
  T, music_tempo
  music_wait, music_wait
  Z, Z, song_rewind
song_rewind:
  song_read, song_read
  Z, Z
  song_start, Z
  Z, song_read
  =0, music_wait, station_ready
  Z, Z, read_note
music_step:
  music_wait, music_wait
  Z, Z
  music_tempo, Z
  Z, music_wait
read_note:
  T, T
song_read:
  0, T
  =-1, song_read
  SND2_VOL, SND2_VOL
  =0, T, music_note
  Z, Z, song_rewind            ; positive T means the end marker was read
music_note:
  SND2_NOTE, SND2_NOTE
  T, SND2_NOTE
  =0, SND2_NOTE, frame_input   ; a zero note is a rest
  =-3, SND2_VOL
  SND2_LEN, SND2_LEN
  Z, Z
  music_wait, Z
  Z, SND2_LEN
  =2, SND2_LEN
  Z, Z, frame_input

; Tempo in frames, then piano-key notes. Zero rests, -1 loops.
song_table: .word dockline_song, freight_song, spine_song, lower_song, switchyard_song, crown_song
dockline_song:
  .word 22, 40, 47, 44, 47, 42, 49, 47, 0, 40, 47, 52, 47, 44, 42, 40, 0, -1
freight_song:
  .word 18, 33, 0, 40, 36, 33, 43, 40, 0, 35, 42, 38, 45, 40, 36, 33, 0, -1
spine_song:
  .word 16, 37, 44, 49, 44, 40, 47, 52, 47, 42, 49, 54, 49, 44, 47, 49, 0, -1
lower_song:
  .word 25, 30, 37, 42, 0, 32, 39, 44, 0, 33, 40, 45, 44, 37, 32, 30, 0, -1
switchyard_song:
  .word 12, 35, 42, 45, 47, 35, 42, 45, 0, 38, 45, 47, 50, 37, 44, 47, 0, -1
crown_song:
  .word 14, 33, 40, 45, 48, 33, 40, 45, 52, 36, 43, 48, 55, 35, 42, 47, 0, -1
song_start:  .word 0
music_tempo: .word 0
music_wait:  .word 0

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
facing:      .word 1
hatch:       .word 0
ptr:         .word 0
count:       .word 0
data_ptr:    .word 0
neg_value:   .word 0
candidate:   .word 0
blocked:     .word 0
contact:     .word 0
cam_x:       .word 0
cam_y:       .word 0
sprite_base: .word 0
sprite_table: .word 0
neg_offset:  .word 0
rows_left:   .word 0
enemy_data:  .word 0
enemy_wait:  .word 0
enemy_pos:   .word 0
enemy_min:   .word 0
enemy_max:   .word 0
enemy_target: .word 0
enemy_state: .fill ENEMY_WORDS, 0

body_offsets:
  .word 0, 1, -WIDTH, 1 - WIDTH
body_offsets_end:

; The pale lens turns with the robot. Both poses use the same hitbox.
robot_right_pixels:
  .word -32, BODY, -31, LENS, 0, BODY, 1, BODY, -999
robot_left_pixels:
  .word -32, LENS, -31, BODY, 0, BODY, 1, BODY, -999
enemy_pixels:
  .word -WIDTH, ENEMY, 1 - WIDTH, ENEMY, 0, ENEMY_BODY, 1, ENEMY_BODY, -999
lift_pixels:
  .word -WIDTH, LIFT_LENS, 1 - WIDTH, LIFT_LENS, 0, LIFT_BODY, 1, LIFT_BODY, -999
enemy_erase_pixels:
  .word -WIDTH, 0, 1 - WIDTH, 0, 0, 0, 1, 0, -999
key_contact_offsets:
  .word WIDTH + 1, 2, -1, -2, 1 - WIDTH, -2 - WIDTH
cell_erase_pixels:
  .word -WIDTH - 1, 0, -2, 0, 0, 0, 1, 0, 2, 0, WIDTH - 1, 0, WIDTH + 2, 0, -999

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
  .word world + 55 * WIDTH + 11, 1, KEY_BOW_TOP
  .word world + 56 * WIDTH + 10, 1, KEY_BOW_LEFT
  .word world + 56 * WIDTH + 12, 1, CELL
  .word world + 56 * WIDTH + 13, 1, KEY_SHAFT_NEAR
  .word world + 56 * WIDTH + 14, 1, KEY_SHAFT_FAR
  .word world + 57 * WIDTH + 11, 1, KEY_BOW_BOTTOM
  .word world + 57 * WIDTH + 14, 1, KEY_TOOTH
  .word world + 52 * WIDTH + 35, 1, KEY_BOW_TOP
  .word world + 53 * WIDTH + 34, 1, KEY_BOW_LEFT
  .word world + 53 * WIDTH + 36, 1, CELL
  .word world + 53 * WIDTH + 37, 1, KEY_SHAFT_NEAR
  .word world + 53 * WIDTH + 38, 1, KEY_SHAFT_FAR
  .word world + 54 * WIDTH + 35, 1, KEY_BOW_BOTTOM
  .word world + 54 * WIDTH + 38, 1, KEY_TOOTH
  .word world + 46 * WIDTH + 79, 1, KEY_BOW_TOP
  .word world + 47 * WIDTH + 78, 1, KEY_BOW_LEFT
  .word world + 47 * WIDTH + 80, 1, CELL
  .word world + 47 * WIDTH + 81, 1, KEY_SHAFT_NEAR
  .word world + 47 * WIDTH + 82, 1, KEY_SHAFT_FAR
  .word world + 48 * WIDTH + 79, 1, KEY_BOW_BOTTOM
  .word world + 48 * WIDTH + 82, 1, KEY_TOOTH
  .word world + 46 * WIDTH + 93, 1, PORTAL_FRAME
  .word world + 47 * WIDTH + 92, 1, PORTAL_FRAME
  .word world + 47 * WIDTH + 94, 1, PORTAL_FRAME
  .word world + 48 * WIDTH + 92, 1, PORTAL_FRAME
  .word world + 48 * WIDTH + 93, 1, LOCKED
  .word world + 48 * WIDTH + 94, 1, PORTAL_FRAME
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
  .word world + 55 * WIDTH + 10, 1, KEY_BOW_TOP
  .word world + 56 * WIDTH + 9, 1, KEY_BOW_LEFT
  .word world + 56 * WIDTH + 11, 1, CELL
  .word world + 56 * WIDTH + 12, 1, KEY_SHAFT_NEAR
  .word world + 56 * WIDTH + 13, 1, KEY_SHAFT_FAR
  .word world + 57 * WIDTH + 10, 1, KEY_BOW_BOTTOM
  .word world + 57 * WIDTH + 13, 1, KEY_TOOTH
  .word world + 44 * WIDTH + 42, 1, KEY_BOW_TOP
  .word world + 45 * WIDTH + 41, 1, KEY_BOW_LEFT
  .word world + 45 * WIDTH + 43, 1, CELL
  .word world + 45 * WIDTH + 44, 1, KEY_SHAFT_NEAR
  .word world + 45 * WIDTH + 45, 1, KEY_SHAFT_FAR
  .word world + 46 * WIDTH + 42, 1, KEY_BOW_BOTTOM
  .word world + 46 * WIDTH + 45, 1, KEY_TOOTH
  .word world + 32 * WIDTH + 76, 1, KEY_BOW_TOP
  .word world + 33 * WIDTH + 75, 1, KEY_BOW_LEFT
  .word world + 33 * WIDTH + 77, 1, CELL
  .word world + 33 * WIDTH + 78, 1, KEY_SHAFT_NEAR
  .word world + 33 * WIDTH + 79, 1, KEY_SHAFT_FAR
  .word world + 34 * WIDTH + 76, 1, KEY_BOW_BOTTOM
  .word world + 34 * WIDTH + 79, 1, KEY_TOOTH
  .word world + 39 * WIDTH + 58, 2, ENEMY
  .word world + 40 * WIDTH + 58, 2, ENEMY_BODY
  .word world + 26 * WIDTH + 93, 1, PORTAL_FRAME
  .word world + 27 * WIDTH + 92, 1, PORTAL_FRAME
  .word world + 27 * WIDTH + 94, 1, PORTAL_FRAME
  .word world + 28 * WIDTH + 92, 1, PORTAL_FRAME
  .word world + 28 * WIDTH + 93, 1, LOCKED
  .word world + 28 * WIDTH + 94, 1, PORTAL_FRAME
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
  .word world + 51 * WIDTH + 27, 1, KEY_BOW_TOP
  .word world + 52 * WIDTH + 26, 1, KEY_BOW_LEFT
  .word world + 52 * WIDTH + 28, 1, CELL
  .word world + 52 * WIDTH + 29, 1, KEY_SHAFT_NEAR
  .word world + 52 * WIDTH + 30, 1, KEY_SHAFT_FAR
  .word world + 53 * WIDTH + 27, 1, KEY_BOW_BOTTOM
  .word world + 53 * WIDTH + 30, 1, KEY_TOOTH
  .word world + 39 * WIDTH + 87, 1, KEY_BOW_TOP
  .word world + 40 * WIDTH + 86, 1, KEY_BOW_LEFT
  .word world + 40 * WIDTH + 88, 1, CELL
  .word world + 40 * WIDTH + 89, 1, KEY_SHAFT_NEAR
  .word world + 40 * WIDTH + 90, 1, KEY_SHAFT_FAR
  .word world + 41 * WIDTH + 87, 1, KEY_BOW_BOTTOM
  .word world + 41 * WIDTH + 90, 1, KEY_TOOTH
  .word world + 21 * WIDTH + 43, 1, KEY_BOW_TOP
  .word world + 22 * WIDTH + 42, 1, KEY_BOW_LEFT
  .word world + 22 * WIDTH + 44, 1, CELL
  .word world + 22 * WIDTH + 45, 1, KEY_SHAFT_NEAR
  .word world + 22 * WIDTH + 46, 1, KEY_SHAFT_FAR
  .word world + 23 * WIDTH + 43, 1, KEY_BOW_BOTTOM
  .word world + 23 * WIDTH + 46, 1, KEY_TOOTH
  .word world + 44 * WIDTH + 61, 1, SPIKE
  .word world + 45 * WIDTH + 60, 3, SPIKE
  .word world + 18 * WIDTH + 24, 1, SPIKE
  .word world + 19 * WIDTH + 23, 3, SPIKE
  .word world + 48 * WIDTH + 49, 2, ENEMY
  .word world + 49 * WIDTH + 49, 2, ENEMY_BODY
  .word world + 37 * WIDTH + 70, 2, LIFT_LENS
  .word world + 38 * WIDTH + 70, 2, LIFT_BODY
  .word world + 15 * WIDTH + 3, 1, PORTAL_FRAME
  .word world + 16 * WIDTH + 2, 1, PORTAL_FRAME
  .word world + 16 * WIDTH + 4, 1, PORTAL_FRAME
  .word world + 17 * WIDTH + 2, 1, PORTAL_FRAME
  .word world + 17 * WIDTH + 3, 1, LOCKED
  .word world + 17 * WIDTH + 4, 1, PORTAL_FRAME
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
  .word world + 28 * WIDTH + 24, 1, KEY_BOW_TOP
  .word world + 29 * WIDTH + 23, 1, KEY_BOW_LEFT
  .word world + 29 * WIDTH + 25, 1, CELL
  .word world + 29 * WIDTH + 26, 1, KEY_SHAFT_NEAR
  .word world + 29 * WIDTH + 27, 1, KEY_SHAFT_FAR
  .word world + 30 * WIDTH + 24, 1, KEY_BOW_BOTTOM
  .word world + 30 * WIDTH + 27, 1, KEY_TOOTH
  .word world + 48 * WIDTH + 55, 1, KEY_BOW_TOP
  .word world + 49 * WIDTH + 54, 1, KEY_BOW_LEFT
  .word world + 49 * WIDTH + 56, 1, CELL
  .word world + 49 * WIDTH + 57, 1, KEY_SHAFT_NEAR
  .word world + 49 * WIDTH + 58, 1, KEY_SHAFT_FAR
  .word world + 50 * WIDTH + 55, 1, KEY_BOW_BOTTOM
  .word world + 50 * WIDTH + 58, 1, KEY_TOOTH
  .word world + 51 * WIDTH + 90, 1, KEY_BOW_TOP
  .word world + 52 * WIDTH + 89, 1, KEY_BOW_LEFT
  .word world + 52 * WIDTH + 91, 1, CELL
  .word world + 52 * WIDTH + 92, 1, KEY_SHAFT_NEAR
  .word world + 52 * WIDTH + 93, 1, KEY_SHAFT_FAR
  .word world + 53 * WIDTH + 90, 1, KEY_BOW_BOTTOM
  .word world + 53 * WIDTH + 93, 1, KEY_TOOTH
  .word world + 29 * WIDTH + 29, 1, SPIKE
  .word world + 30 * WIDTH + 28, 3, SPIKE
  .word world + 55 * WIDTH + 73, 1, SPIKE
  .word world + 56 * WIDTH + 72, 3, SPIKE
  .word world + 49 * WIDTH + 50, 2, ENEMY
  .word world + 50 * WIDTH + 50, 2, ENEMY_BODY
  .word world + 42 * WIDTH + 80, 2, LIFT_LENS
  .word world + 43 * WIDTH + 80, 2, LIFT_BODY
  .word world + 23 * WIDTH + 94, 1, PORTAL_FRAME
  .word world + 24 * WIDTH + 93, 1, PORTAL_FRAME
  .word world + 24 * WIDTH + 95, 1, PORTAL_FRAME
  .word world + 25 * WIDTH + 93, 1, PORTAL_FRAME
  .word world + 25 * WIDTH + 94, 1, LOCKED
  .word world + 25 * WIDTH + 95, 1, PORTAL_FRAME
  .word 0
lower_circuit_patrols:
  .word world + 50 * WIDTH + 50, world + 50 * WIDTH + 49, world + 50 * WIDTH + 52, 1
  .word world + 43 * WIDTH + 80, world + 36 * WIDTH + 80, world + 48 * WIDTH + 80, WIDTH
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
  .word world + 50 * WIDTH + 24, 1, KEY_BOW_TOP
  .word world + 51 * WIDTH + 23, 1, KEY_BOW_LEFT
  .word world + 51 * WIDTH + 25, 1, CELL
  .word world + 51 * WIDTH + 26, 1, KEY_SHAFT_NEAR
  .word world + 51 * WIDTH + 27, 1, KEY_SHAFT_FAR
  .word world + 52 * WIDTH + 24, 1, KEY_BOW_BOTTOM
  .word world + 52 * WIDTH + 27, 1, KEY_TOOTH
  .word world + 27 * WIDTH + 87, 1, KEY_BOW_TOP
  .word world + 28 * WIDTH + 86, 1, KEY_BOW_LEFT
  .word world + 28 * WIDTH + 88, 1, CELL
  .word world + 28 * WIDTH + 89, 1, KEY_SHAFT_NEAR
  .word world + 28 * WIDTH + 90, 1, KEY_SHAFT_FAR
  .word world + 29 * WIDTH + 87, 1, KEY_BOW_BOTTOM
  .word world + 29 * WIDTH + 90, 1, KEY_TOOTH
  .word world + 13 * WIDTH + 33, 1, KEY_BOW_TOP
  .word world + 14 * WIDTH + 32, 1, KEY_BOW_LEFT
  .word world + 14 * WIDTH + 34, 1, CELL
  .word world + 14 * WIDTH + 35, 1, KEY_SHAFT_NEAR
  .word world + 14 * WIDTH + 36, 1, KEY_SHAFT_FAR
  .word world + 15 * WIDTH + 33, 1, KEY_BOW_BOTTOM
  .word world + 15 * WIDTH + 36, 1, KEY_TOOTH
  .word world + 45 * WIDTH + 42, 1, SPIKE
  .word world + 46 * WIDTH + 41, 3, SPIKE
  .word world + 33 * WIDTH + 69, 1, SPIKE
  .word world + 34 * WIDTH + 68, 3, SPIKE
  .word world + 9 * WIDTH + 20, 1, SPIKE
  .word world + 10 * WIDTH + 19, 3, SPIKE
  .word world + 39 * WIDTH + 57, 2, ENEMY
  .word world + 40 * WIDTH + 57, 2, ENEMY_BODY
  .word world + 28 * WIDTH + 83, 2, ENEMY
  .word world + 29 * WIDTH + 83, 2, ENEMY_BODY
  .word world + 22 * WIDTH + 43, 2, LIFT_LENS
  .word world + 23 * WIDTH + 43, 2, LIFT_BODY
  .word world + 5 * WIDTH + 3, 1, PORTAL_FRAME
  .word world + 6 * WIDTH + 2, 1, PORTAL_FRAME
  .word world + 6 * WIDTH + 4, 1, PORTAL_FRAME
  .word world + 7 * WIDTH + 2, 1, PORTAL_FRAME
  .word world + 7 * WIDTH + 3, 1, LOCKED
  .word world + 7 * WIDTH + 4, 1, PORTAL_FRAME
  .word 0
switchyard_patrols:
  .word world + 40 * WIDTH + 57, world + 40 * WIDTH + 54, world + 40 * WIDTH + 59, 1
  .word world + 29 * WIDTH + 83, world + 29 * WIDTH + 82, world + 29 * WIDTH + 84, -1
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
  .word world + 37 * WIDTH + 90, 1, KEY_BOW_TOP
  .word world + 38 * WIDTH + 89, 1, KEY_BOW_LEFT
  .word world + 38 * WIDTH + 91, 1, CELL
  .word world + 38 * WIDTH + 92, 1, KEY_SHAFT_NEAR
  .word world + 38 * WIDTH + 93, 1, KEY_SHAFT_FAR
  .word world + 39 * WIDTH + 90, 1, KEY_BOW_BOTTOM
  .word world + 39 * WIDTH + 93, 1, KEY_TOOTH
  .word world + 11 * WIDTH + 3, 1, KEY_BOW_TOP
  .word world + 12 * WIDTH + 2, 1, KEY_BOW_LEFT
  .word world + 12 * WIDTH + 4, 1, CELL
  .word world + 12 * WIDTH + 5, 1, KEY_SHAFT_NEAR
  .word world + 12 * WIDTH + 6, 1, KEY_SHAFT_FAR
  .word world + 13 * WIDTH + 3, 1, KEY_BOW_BOTTOM
  .word world + 13 * WIDTH + 6, 1, KEY_TOOTH
  .word world + 6 * WIDTH + 57, 1, KEY_BOW_TOP
  .word world + 7 * WIDTH + 56, 1, KEY_BOW_LEFT
  .word world + 7 * WIDTH + 58, 1, CELL
  .word world + 7 * WIDTH + 59, 1, KEY_SHAFT_NEAR
  .word world + 7 * WIDTH + 60, 1, KEY_SHAFT_FAR
  .word world + 8 * WIDTH + 57, 1, KEY_BOW_BOTTOM
  .word world + 8 * WIDTH + 60, 1, KEY_TOOTH
  .word world + 50 * WIDTH + 45, 1, SPIKE
  .word world + 51 * WIDTH + 44, 3, SPIKE
  .word world + 20 * WIDTH + 36, 1, SPIKE
  .word world + 21 * WIDTH + 35, 3, SPIKE
  .word world + 7 * WIDTH + 76, 1, SPIKE
  .word world + 8 * WIDTH + 75, 3, SPIKE
  .word world + 54 * WIDTH + 24, 2, ENEMY
  .word world + 55 * WIDTH + 24, 2, ENEMY_BODY
  .word world + 32 * WIDTH + 76, 2, ENEMY
  .word world + 33 * WIDTH + 76, 2, ENEMY_BODY
  .word world + 8 * WIDTH + 67, 2, LIFT_LENS
  .word world + 9 * WIDTH + 67, 2, LIFT_BODY
  .word world + 6 * WIDTH + 93, 1, PORTAL_FRAME
  .word world + 7 * WIDTH + 92, 1, PORTAL_FRAME
  .word world + 7 * WIDTH + 94, 1, PORTAL_FRAME
  .word world + 8 * WIDTH + 92, 1, PORTAL_FRAME
  .word world + 8 * WIDTH + 93, 1, LOCKED
  .word world + 8 * WIDTH + 94, 1, PORTAL_FRAME
  .word 0
beacon_crown_patrols:
  .word world + 55 * WIDTH + 24, world + 55 * WIDTH + 22, world + 55 * WIDTH + 28, 1
  .word world + 33 * WIDTH + 76, world + 33 * WIDTH + 74, world + 33 * WIDTH + 78, -1
  .word world + 9 * WIDTH + 67, world + 4 * WIDTH + 67, world + 17 * WIDTH + 67, WIDTH

; Victory screen: WIN banner with an animated relay robot and keys.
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
  .word 0

; Each pose has a jingle note and a frame count.
victory_sequence:
  .word victory_pose_1, 57, 7
  .word victory_pose_2, 61, 7
  .word victory_pose_3, 64, 7
  .word victory_pose_4, 69, 7
  .word victory_pose_5, 73, 7
  .word victory_pose_6, 76, 22
  .word 0
victory_erase:
  .word 559, 0, 560, 0, 591, 0, 592, 0
  .word 623, 0, 624, 0, 647, 0, 655, 0
  .word 656, 0, 662, 0, 678, 0, 679, 0
  .word 680, 0, 681, 0, 682, 0, 687, 0
  .word 688, 0, 693, 0, 694, 0, 695, 0
  .word 696, 0, 697, 0, 710, 0, 711, 0
  .word 712, 0, 713, 0, 714, 0, 719, 0
  .word 720, 0, 725, 0, 726, 0, 727, 0
  .word 728, 0, 729, 0, 742, 0, 743, 0
  .word 744, 0, 745, 0, 746, 0, 757, 0
  .word 758, 0, 759, 0, 760, 0, 761, 0
  .word 775, 0, 778, 0, 790, 0, 793, 0
  .word -999
victory_pose_1:
  .word 719, BODY, 720, BODY, 687, BODY, 688, LENS
  .word 711, ENEMY, 742, ENEMY, 744, CELL, 745, CELL
  .word 746, CELL, 775, ENEMY, 778, ENEMY, 726, ENEMY
  .word 757, ENEMY, 759, CELL, 760, CELL, 761, CELL
  .word 790, ENEMY, 793, ENEMY
  .word -999
victory_pose_2:
  .word 655, BODY, 656, BODY, 623, BODY, 624, LENS
  .word 679, ENEMY, 710, ENEMY, 712, CELL, 713, CELL
  .word 714, CELL, 743, ENEMY, 746, ENEMY, 694, ENEMY
  .word 725, ENEMY, 727, CELL, 728, CELL, 729, CELL
  .word 758, ENEMY, 761, ENEMY
  .word -999
victory_pose_3:
  .word 591, BODY, 592, BODY, 559, BODY, 560, LENS
  .word 647, ENEMY, 678, ENEMY, 680, CELL, 681, CELL
  .word 682, CELL, 711, ENEMY, 714, ENEMY, 662, ENEMY
  .word 693, ENEMY, 695, CELL, 696, CELL, 697, CELL
  .word 726, ENEMY, 729, ENEMY
  .word -999
victory_pose_4:
  .word 655, BODY, 656, BODY, 623, BODY, 624, LENS
  .word 679, ENEMY, 710, ENEMY, 712, CELL, 713, CELL
  .word 714, CELL, 743, ENEMY, 746, ENEMY, 694, ENEMY
  .word 725, ENEMY, 727, CELL, 728, CELL, 729, CELL
  .word 758, ENEMY, 761, ENEMY
  .word -999
victory_pose_5:
  .word 719, BODY, 720, BODY, 687, BODY, 688, LENS
  .word 711, ENEMY, 742, ENEMY, 744, CELL, 745, CELL
  .word 746, CELL, 775, ENEMY, 778, ENEMY, 726, ENEMY
  .word 757, ENEMY, 759, CELL, 760, CELL, 761, CELL
  .word 790, ENEMY, 793, ENEMY
  .word -999
victory_pose_6:
  .word 719, BODY, 720, BODY, 687, BODY, 688, LENS
  .word 711, ENEMY, 742, ENEMY, 744, CELL, 745, CELL
  .word 746, CELL, 775, ENEMY, 778, ENEMY, 726, ENEMY
  .word 757, ENEMY, 759, CELL, 760, CELL, 761, CELL
  .word 790, ENEMY, 793, ENEMY
  .word -999
win_finished:    .word 0
win_timer:       .word 0
win_pose:        .word 0
win_action_prev: .word 0

; Off-screen terrain and entities, rebuilt from the station data.
world: .fill WORLD_SIZE, 0

; ============================================================================
; CHEAT MODE: Left, Right, Left, Right, Up, Up, then Space.
; Restart the current station, play through the remaining stations, and
; return control on any fresh key press or on-screen arcade input.
; ============================================================================

cheat_input:
  cheat_dir, cheat_dir
  T, T
  =-1, T
  IN_LEFT, T, cheat_left
  IN_RIGHT, T, cheat_right
  IN_UP, T, cheat_up
  IN_DOWN, T, cheat_down
  cheat_prev_dir, cheat_prev_dir
  Z, Z, cheat_action
cheat_left:
  =-1, cheat_dir
  Z, Z, cheat_direction
cheat_right:
  =-2, cheat_dir
  Z, Z, cheat_direction
cheat_up:
  =-3, cheat_dir
  Z, Z, cheat_direction
cheat_down:
  =-4, cheat_dir
cheat_direction:
  T, T
  Z, Z
  cheat_dir, Z
  Z, T
  cheat_prev_dir, T
  cheat_prev_dir, cheat_prev_dir
  Z, cheat_prev_dir
  =0, T, cheat_maybe_held
  Z, Z, cheat_fresh
cheat_maybe_held:
  =-1, T, cheat_fresh
  Z, Z, cheat_action
cheat_fresh:
  cheat_expected, cheat_expected
  =-cheat_sequence, cheat_expected
  Z, Z
  cheat_idx, Z
  Z, cheat_expected
  T, T
cheat_expected:
  0, T
  Z, Z
  cheat_dir, Z
  Z, T
  =0, T, cheat_maybe_equal
  Z, Z, cheat_miss
cheat_maybe_equal:
  =-1, T, cheat_miss
  =-1, cheat_idx
  Z, Z, cheat_action
cheat_miss:
  cheat_idx, cheat_idx
  T, T
  Z, Z
  cheat_dir, Z
  Z, T
  =1, T, cheat_prefix
  Z, Z, cheat_action
cheat_prefix:
  =-1, cheat_idx
cheat_action:
  T, T
  =-1, T
  IN_ACTION, T, cheat_action_held
  cheat_prev_action, cheat_prev_action
  Z, Z, manual_frame
cheat_action_held:
  =0, cheat_prev_action, cheat_confirm
  Z, Z, manual_frame
cheat_confirm:
  =-1, cheat_prev_action
  T, T
  =-6, T
  cheat_idx, T, cheat_start
  cheat_idx, cheat_idx
  Z, Z, manual_frame
cheat_start:
  =-1, bot
  Z, Z, load_room

cheat_takeover:
  bot, bot
  cheat_idx, cheat_idx
  cheat_prev_dir, cheat_prev_dir
  cheat_prev_action, cheat_prev_action
  queued_jump, queued_jump
  jump_prev, jump_prev
  Z, Z, manual_frame

cheat_load_route:
  route_lookup, route_lookup
  =-route_table, route_lookup
  Z, Z
  room, Z
  Z, route_lookup
  T, T
route_lookup:
  0, T
  route_read, route_read
  T, route_read
  Z, Z, render_view

; One command per physics tick. Add ten to a direction to jump on that tick.
; Commands: -1 left, 0 coast, 1 right. 99 ends the route.
auto_move:
  T, T
route_read:
  0, T
  =-1, route_read
  auto_command, auto_command
  T, auto_command
  =-2, T, auto_jump
  Z, Z, auto_direction
auto_jump:
  =-97, T, route_exhausted
  =10, auto_command
  queued_jump, queued_jump
  =-1, queued_jump
auto_direction:
  =0, auto_command, auto_left_or_idle
  Z, Z, try_right
auto_left_or_idle:
  =-1, auto_command, try_left
  Z, Z, vertical
route_exhausted:
  bot, bot
  Z, Z, vertical

AUTOPLAY_STATE:           ; host interface: 0 off, 1 on, 2 takeover requested
bot:               .word 0
cheat_idx:         .word 0
cheat_dir:         .word 0
cheat_prev_dir:    .word 0
cheat_prev_action: .word 0
auto_command:     .word 0
cheat_sequence:   .word 1, 2, 1, 2, 3, 3, 0
route_table:       .word route_dockline, route_freight_lift, route_relay_spine, route_lower_circuit, route_switchyard, route_beacon_crown
route_dockline:
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 11, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
  .word 1, 1, 1, 11, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 11, 1, 1, 1, 1, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 99
route_freight_lift:
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 11, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 11, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 11, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, 0, 1, 0, 11, 1, 1, 1, 1, 1, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 11, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 99
route_relay_spine:
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 11, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 11, 1, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 11, 1, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 11, 1, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1
  .word -1, -1, -1, -1, -1, -1, -1, -1, 9, -1, -1, -1, -1, -1, -1, 1, 1, 1
  .word 0, 9, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1
  .word -1, -1, -1, -1, 9, -1, -1, -1, -1, -1, -1, -1, 1, -1, -1, -1, -1, -1
  .word -1, -1, -1, -1, -1, -1, 9, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1
  .word 1, 0, 0, 9, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1
  .word -1, -1, -1, -1, -1, -1, -1, -1, 99
route_lower_circuit:
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
  .word 1, 1, 1, 11, 1, 1, 1, 1, -1, -1, 0, 0, 1, 1, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, -1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
  .word 1, 1, 1, 11, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, 1, -1, -1, -1, -1, -1, 9, -1, -1, -1, -1, -1, -1
  .word 0, 1, 1, 1, 11, 1, 1, 1, 1, -1, -1, -1, -1, -1, -1, -1, 11, 0
  .word -1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 11, 1, 1, 0, 1, 1, 1
  .word 1, 1, 1, 1, 99
route_switchyard:
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 11, 1, 1, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 11, 1, 1, 1, 1, 1, 1, 1
  .word 1, 1, 1, 0, 0, 11, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
  .word 1, 1, 11, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 11, 1, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, -1, -1, -1, 0, 0, 11, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 9, -1, -1, -1, -1, -1, -1, -1, -1
  .word -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 9, -1
  .word -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 9, -1
  .word -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 9, -1
  .word -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 9, -1, -1
  .word -1, -1, -1, -1, -1, -1, 1, 1, -1, -1, -1, 99
route_beacon_crown:
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 11, 1, 1, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 11, 1, 1, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, 0, -1, 0, 11, 1, 1, 1, 1, 1, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 11, 1, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 11, 1, 1, 1, 1, 1, 1
  .word 0, 0, 1, 1, -1, -1, -1, -1, 9, -1, -1, -1, -1, -1, -1, -1, -1, -1
  .word -1, 0, 1, 10, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1
  .word -1, -1, -1, -1, -1, -1, -1, 9, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1
  .word -1, -1, -1, 0, 9, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1
  .word -1, -1, 9, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, -1, 9
  .word -1, -1, -1, -1, -1, -1, -1, 1, -1, -1, -1, 1, 1, 1, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 11, 1, 1, 1, 1, 0
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 11
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1
  .word 1, 1, 11, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, -1, 0, 11, 1
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, -1, 0, -1, 11, 1, 1, 1, 1, 1
  .word 1, 1, 1, 1, 1, 1, -1, 99
