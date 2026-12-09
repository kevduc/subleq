; @title: Switchyard Sprint
; @icon: C0A-CAC-9C9
; @desc: A clockwork puzzle-platformer. Find a key in each room and race through timed gates before they close.
;
; Left/Right steer the courier. Space or Up jumps. Down restarts the room.
; Pick up the yellow key to turn the purple exit green. Pink plates open pink
; barriers for a limited time. Avoid red spikes and the patrolling drones.
; The top lights show the current room, your key, and the gate timer.
; Space retries after a crash or starts again after the final room.

.const WIDTH = 16
.const ROOM_TILES = 224
.const ROOM_COUNT = 4
.const RECORD_WORDS = 5
.const STEP_FRAMES = 5

; A room record contains the map, spawn, drone limits and gate duration.
start:
  room_number, room_number
  =-1, room_number
  room_record, room_record
  =-(rooms), room_record
load_room:
  key_held, key_held
  gate_time, gate_time
  rise, rise
  buffered_jump, buffered_jump
  mode, mode
  tick_wait, tick_wait
  =-(STEP_FRAMES), tick_wait
  drone_wait, drone_wait
  =-3, drone_wait
  drone_step, drone_step
  =-(-1), drone_step
  T, T
  read_record, read_record
  room_record, T
  T, read_record
  erase_record, erase_record
  =-(room_map), erase_record
  erase_record + 1, erase_record + 1
  =-(room_map), erase_record + 1
  store_record + 1, store_record + 1
  =-(room_map), store_record + 1
  fields, fields
  =-(RECORD_WORDS), fields
copy_record:
  T, T
read_record:
  0, T
erase_record:
  0, 0
store_record:
  T, 0
  =-1, read_record
  =-1, erase_record
  =-1, erase_record + 1
  =-1, store_record + 1
  =1, fields, room_ready
  Z, Z, copy_record
room_ready:
  T, T
  player, player
  spawn, T
  T, player
  T, T
  drone, drone
  drone_min, T
  T, drone
  Z, Z, draw
; Capture a fresh jump press every frame, even between movement ticks.
frame:
  T, T
  =-1, T
  IN_ACTION, T, action_down
  IN_UP, T, action_down
  action_held, action_held
  Z, Z, frame_tick
action_down:
  =0, action_held, fresh_action
  Z, Z, frame_tick
fresh_action:
  action_held, action_held
  =-1, action_held
  =0, mode, queue_jump
  T, T
  =-1, T
  mode, T, restart_or_win
  Z, Z, load_room
restart_or_win:
  =-1, T, start
  Z, Z, load_room
queue_jump:
  buffered_jump, buffered_jump
  =-1, buffered_jump
frame_tick:
  =0, mode, active_frame
  =1, win_wait, idle_effect
  Z, Z, end_frame
idle_effect:
  win_wait, win_wait
  =-16, win_wait
  =0, win_phase, alternate_victory
  win_phase, win_phase
  Z, Z, idle_draw
alternate_victory:
  win_phase, win_phase
  =-1, win_phase
idle_draw:
  T, T
  =-2, T
  mode, T, draw
  Z, Z, end_frame
active_frame:
  =1, tick_wait, tick
  Z, Z, end_frame
tick:
  tick_wait, tick_wait
  =-(STEP_FRAMES), tick_wait
  T, T
  =-1, T
  IN_DOWN, T, load_room
  =0, gate_time, try_jump
  =1, gate_time
try_jump:
  =0, buffered_jump, vertical
  buffered_jump, buffered_jump
  T, T
  candidate, candidate
  player, T
  T, candidate
  =-WIDTH, candidate
  probe_back + 2, probe_back + 2
  =-(jump_ground), probe_back + 2
  Z, Z, probe
jump_ground:
  =0, blocked, vertical
  rise, rise
  =-4, rise
  SND0_NOTE, SND0_NOTE
  =-57, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-6, SND0_VOL
  SND0_LEN, SND0_LEN
  =-6, SND0_LEN
vertical:
  T, T
  candidate, candidate
  player, T
  T, candidate
  =0, rise, falling
  =1, rise
  =WIDTH, candidate
  probe_back + 2, probe_back + 2
  =-(up_probed), probe_back + 2
  Z, Z, probe
up_probed:
  =0, blocked, vertical_move
  rise, rise
  Z, Z, horizontal
falling:
  =-WIDTH, candidate
  probe_back + 2, probe_back + 2
  =-(down_probed), probe_back + 2
  Z, Z, probe
down_probed:
  =0, blocked, vertical_move
  Z, Z, horizontal
vertical_move:
  T, T
  player, player
  candidate, T
  T, player
  inspect_back + 2, inspect_back + 2
  =-(horizontal), inspect_back + 2
  Z, Z, inspect_tile
horizontal:
  T, T
  =-1, T
  IN_LEFT, T, move_left
  IN_RIGHT, T, move_right
  Z, Z, drone_tick
move_left:
  T, T
  candidate, candidate
  player, T
  T, candidate
  =1, candidate
  Z, Z, horizontal_probe
move_right:
  T, T
  candidate, candidate
  player, T
  T, candidate
  =-1, candidate
horizontal_probe:
  probe_back + 2, probe_back + 2
  =-(horizontal_probed), probe_back + 2
  Z, Z, probe
horizontal_probed:
  =0, blocked, horizontal_move
  Z, Z, drone_tick
horizontal_move:
  T, T
  player, player
  candidate, T
  T, player
  inspect_back + 2, inspect_back + 2
  =-(drone_tick), inspect_back + 2
  Z, Z, inspect_tile
; Probe the tile under the candidate address and classify it as solid or open.
probe:
  T, T
  U, U
  tile_type, tile_type
  blocked, blocked
  read_tile, read_tile
  room_map, T
  candidate, T
  T, read_tile
read_tile:
  0, U
  U, tile_type
  =1, tile_type, wall_check
  =5, tile_type, gate_check
  Z, Z, probe_back
wall_check:
  =-1, tile_type, probe_back
  Z, Z, solid
gate_check:
  =-1, tile_type, probe_back
  =0, gate_time, solid
  Z, Z, probe_back
solid:
  blocked, blocked
  =-1, blocked
probe_back:
  Z, Z, vertical
; Resolve the courier's contacts after each axis, then check the drone again.
inspect_tile:
  T, T
  U, U
  read_contact, read_contact
  room_map, T
  player, T
  T, read_contact
read_contact:
  0, U
  T, T
  U, T
  =2, T, spike_contact
  =1, T, key_contact
  =1, T, exit_contact
  =1, T, pad_contact
  Z, Z, drone_contact
spike_contact:
  =-1, T, drone_contact
  Z, Z, crash
key_contact:
  =0, key_held, take_key
  Z, Z, drone_contact
take_key:
  key_held, key_held
  =-1, key_held
  SND0_NOTE, SND0_NOTE
  =-72, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-9, SND0_VOL
  SND0_LEN, SND0_LEN
  =-12, SND0_LEN
  Z, Z, drone_contact
exit_contact:
  =0, key_held, drone_contact
  Z, Z, finish_room
pad_contact:
  =0, gate_time, engage_pad
  Z, Z, recharge_pad
engage_pad:
  SND1_NOTE, SND1_NOTE
  =-45, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-8, SND1_VOL
  SND1_LEN, SND1_LEN
  =-10, SND1_LEN
recharge_pad:
  T, T
  gate_time, gate_time
  fuse_length, T
  T, gate_time
  Z, Z, drone_contact
drone_tick:
  inspect_back + 2, inspect_back + 2
  =-(draw), inspect_back + 2
  =0, drone, draw
  =1, drone_wait, move_drone
  Z, Z, drone_contact
move_drone:
  drone_wait, drone_wait
  =-3, drone_wait
  drone_step, drone
  U, U
  T, T
  drone_max, U
  U, T
  drone, T, turn_drone_left
  U, U
  T, T
  drone, U
  U, T
  drone_min, T, turn_drone_right
  Z, Z, drone_contact
turn_drone_left:
  drone_step, drone_step
  =-1, drone_step
  Z, Z, drone_contact
turn_drone_right:
  drone_step, drone_step
  =-(-1), drone_step
drone_contact:
  T, T
  U, U
  player, U
  U, T
  drone, T, drone_match
  Z, Z, inspect_back
drone_match:
  =-1, T, inspect_back
  Z, Z, crash
inspect_back:
  Z, Z, draw
crash:
  mode, mode
  =-1, mode
  win_wait, win_wait
  =-16, win_wait
  SND0_NOTE, SND0_NOTE
  =-27, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-12, SND0_VOL
  SND0_LEN, SND0_LEN
  =-18, SND0_LEN
  Z, Z, draw
finish_room:
  T, T
  =-(ROOM_COUNT), T
  room_number, T, victory
  =-1, room_number
  =-RECORD_WORDS, room_record
  SND0_NOTE, SND0_NOTE
  =-79, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-9, SND0_VOL
  SND0_LEN, SND0_LEN
  =-12, SND0_LEN
  Z, Z, load_room
victory:
  mode, mode
  =-2, mode
  win_wait, win_wait
  =-16, win_wait
  win_phase, win_phase
  drone, drone
  gate_time, gate_time
  room_map, room_map
  =-(victory_map), room_map
  player, player
  =1, player
  SND0_NOTE, SND0_NOTE
  =-72, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-10, SND0_VOL
  SND0_LEN, SND0_LEN
  =-28, SND0_LEN
  SND1_NOTE, SND1_NOTE
  =-79, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-7, SND1_VOL
  SND1_LEN, SND1_LEN
  =-34, SND1_LEN
  SND2_NOTE, SND2_NOTE
  =-84, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-4, SND2_VOL
  SND2_LEN, SND2_LEN
  =-40, SND2_LEN
  Z, Z, draw

; Each room tile is a 2×2 sprite. HUD pixels sit above the playfield.
draw:
  T, T
  ground_read, ground_read
  room_map, T
  T, ground_read
  tile, tile
  screen, screen
  =-(VRAM + 96), screen
  tiles_left, tiles_left
  =-(ROOM_TILES), tiles_left
  row_left, row_left
  =-(WIDTH), row_left
draw_tile:
  U, U
  tile, U
  T, T
  U, T
  player, T, sprite_player
  Z, Z, draw_drone
sprite_player:
  =-1, T, draw_drone
  =0, mode, living_courier
  tile_id, tile_id
  =-9, tile_id
  Z, Z, select_pattern
living_courier:
  tile_id, tile_id
  =-8, tile_id
  Z, Z, select_pattern
draw_drone:
  =0, drone, draw_ground
  T, T
  U, T
  drone, T, sprite_drone
  Z, Z, draw_ground
sprite_drone:
  =-1, T, draw_ground
  =0, drone_step, drone_right
  tile_id, tile_id
  =-13, tile_id
  Z, Z, select_pattern
drone_right:
  tile_id, tile_id
  =-14, tile_id
  Z, Z, select_pattern
draw_ground:
  ink, ink
  tile_id, tile_id
ground_read:
  0, ink
  ink, tile_id
  T, T
  ink, T
  =3, T, key_art
  =1, T, ground_exit
  =2, T, gate_art
  =10, T, ground_spark
  =2, T, door_lintel
  Z, Z, select_pattern
key_art:
  =-1, T, select_pattern
  =0, key_held, select_pattern
  tile_id, tile_id
  =-10, tile_id
  Z, Z, select_pattern
ground_exit:
  =0, key_held, select_pattern
  tile_id, tile_id
  =-12, tile_id
  Z, Z, select_pattern
gate_art:
  =-1, T, select_pattern
  =0, gate_time, select_pattern
  tile_id, tile_id
  =-11, tile_id
  Z, Z, select_pattern
ground_spark:
  =-1, T, select_pattern
  =0, win_phase, select_pattern
  tile_id, tile_id
  =-17, tile_id
  Z, Z, select_pattern
door_lintel:
  =-1, T, select_pattern
  =0, key_held, select_pattern
  tile_id, tile_id
  =-19, tile_id
  Z, Z, select_pattern

select_pattern:
  T, T
  =patterns, T
  tile_id, T
  tile_id, T
  tile_id, T
  tile_id, T
  read_color, read_color
  T, read_color
  pixel, pixel
  T, T
  screen, T
  T, pixel
  pixel_count, pixel_count
  =-4, pixel_count
  next_pixel, next_pixel
  =-pixel_steps, next_pixel
paint_pixel:
  T, T
  pixel, T
  erase_pixel, erase_pixel
  erase_pixel + 1, erase_pixel + 1
  write_color + 1, write_color + 1
  T, erase_pixel
  T, erase_pixel + 1
  T, write_color + 1
  ink, ink
read_color:
  0, ink
erase_pixel:
  0, 0
write_color:
  ink, 0
  =1, pixel_count, tile_done
  =-1, read_color
next_pixel:
  0, pixel
  =-1, next_pixel
  Z, Z, paint_pixel
tile_done:
  =-1, tile
  =-1, ground_read
  =-2, screen
  =1, tiles_left, hud
  =1, row_left, next_screen_row
  Z, Z, draw_tile
next_screen_row:
  =-32, screen
  =-WIDTH, row_left
  Z, Z, draw_tile

; HUD: one cyan pip per room, a key lamp, and pink gate-time pips.
hud:
  T, T
  room_number, T
room_pip_0:
  VRAM + 2, VRAM + 2
  =-5, VRAM + 2
  =-1, T, light_room_0
  Z, Z, room_pip_1
light_room_0:
  VRAM + 2, VRAM + 2
  =-12, VRAM + 2
  Z, Z, room_pip_1
room_pip_1:
  VRAM + 3, VRAM + 3
  =-5, VRAM + 3
  =-1, T, light_room_1
  Z, Z, room_pip_2
light_room_1:
  VRAM + 3, VRAM + 3
  =-12, VRAM + 3
  Z, Z, room_pip_2
room_pip_2:
  VRAM + 4, VRAM + 4
  =-5, VRAM + 4
  =-1, T, light_room_2
  Z, Z, room_pip_3
light_room_2:
  VRAM + 4, VRAM + 4
  =-12, VRAM + 4
  Z, Z, room_pip_3
room_pip_3:
  VRAM + 5, VRAM + 5
  =-5, VRAM + 5
  =-1, T, light_room_3
  Z, Z, room_pip_4
light_room_3:
  VRAM + 5, VRAM + 5
  =-12, VRAM + 5
  Z, Z, room_pip_4
room_pip_4:
  VRAM + 11, VRAM + 11
  =-5, VRAM + 11
  =0, key_held, timer_hud
  VRAM + 11, VRAM + 11
  =-10, VRAM + 11
timer_hud:
  timer_pixels, timer_pixels
  =-9, timer_pixels
  T, T
  timer_remaining, timer_remaining
  gate_time, T
  T, timer_remaining
  clear_gate_pip, clear_gate_pip
  =-(VRAM + 19), clear_gate_pip
  clear_gate_pip + 1, clear_gate_pip + 1
  =-(VRAM + 19), clear_gate_pip + 1
  write_gate_pip + 1, write_gate_pip + 1
  =-(VRAM + 19), write_gate_pip + 1
gate_pip:
  ink, ink
  =-(-5), ink
  =0, timer_remaining, clear_gate_pip
  =2, timer_remaining
  ink, ink
  =-(-14), ink
clear_gate_pip:
  0, 0
write_gate_pip:
  ink, 0
  =-1, clear_gate_pip
  =-1, clear_gate_pip + 1
  =-1, write_gate_pip + 1
  =1, timer_pixels, status_hud
  Z, Z, gate_pip
status_hud:
  VRAM + 30, VRAM + 30
  =-11, VRAM + 30
  =0, mode, end_frame
  T, T
  =-1, T
  mode, T, failed_hud
  VRAM + 30, VRAM + 30
  =-10, VRAM + 30
  Z, Z, end_frame
failed_hud:
  VRAM + 30, VRAM + 30
  =-8, VRAM + 30
end_frame:
  =1, SYNC_VBLANK, frame

; Tile palette in raster order. Each row draws one two-by-two sprite.
patterns:
  .word 0, 0, 0, 0     ; air
  .word 5, 6, 5, 1     ; riveted steel
  .word 0, 8, 8, 9     ; spikes
  .word 10, 7, 0, 10   ; key
  .word 13, 2, 13, 14  ; locked doorway and lock
  .word 0, 0, 14, 13   ; switch
  .word 14, 2, 14, 2   ; closed barrier
  .word 0, 1, 1, 0     ; background support
  .word 15, 7, 12, 12  ; courier
  .word 8, 7, 8, 4     ; crashed courier
  .word 0, 0, 0, 0     ; collected key
  .word 2, 0, 2, 0     ; open barrier
  .word 11, 0, 11, 0   ; open doorway
  .word 7, 9, 8, 9     ; drone facing left
  .word 9, 7, 9, 8     ; drone facing right
  .word 12, 12, 12, 12 ; victory lettering
  .word 0, 7, 10, 0    ; victory spark
  .word 14, 0, 0, 7    ; victory spark alternate
  .word 13, 13, 13, 2  ; locked doorway lintel
  .word 11, 11, 11, 0  ; open doorway lintel
pixel_steps: .word -1, -31, -1

; Each record contains a map, spawn offset, drone endpoints and timer ticks.
rooms:
  .word room_1, 194, 0, 0, 18  ; Loading bay
  .word room_2, 194, 0, 0, 18  ; Relay bridge
  .word room_3, 194, 195, 202, 16  ; Sorting tower
  .word room_4, 194, 135, 139, 14  ; Dispatch vault

; Tile map: # steel, ^ spikes, K key, E exit, D lintel, S switch, | barrier, : backdrop.

room_1: ; Loading bay
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ################
  .word 1, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 7, 0, 1  ; #......:.....:.#
  .word 1, 0, 7, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1  ; #.:............#
  .word 1, 0, 7, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 7, 0, 1  ; #.:....:.....:.#
  .word 1, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 7, 0, 1  ; #......:.....:.#
  .word 1, 0, 7, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1  ; #.:............#
  .word 1, 0, 7, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 7, 0, 1  ; #.:....:.....:.#
  .word 1, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 7, 0, 1  ; #......:.....:.#
  .word 1, 0, 7, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1  ; #.:............#
  .word 1, 0, 0, 0, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 0, 1  ; #......K.......#
  .word 1, 0, 0, 0, 0, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 1  ; #....#####.....#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 18, 0, 1 ; #............D.#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 2, 0, 4, 0, 1  ; #.........^^.E.#
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ################

room_2: ; Relay bridge
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ################
  .word 1, 0, 7, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 1  ; #.:.....|......#
  .word 1, 0, 7, 0, 0, 0, 0, 7, 6, 0, 0, 0, 0, 7, 0, 1  ; #.:....:|....:.#
  .word 1, 0, 0, 0, 0, 0, 0, 7, 6, 0, 0, 0, 0, 7, 0, 1  ; #......:|....:.#
  .word 1, 0, 7, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 1  ; #.:.....|......#
  .word 1, 0, 7, 0, 0, 0, 0, 7, 6, 0, 0, 0, 0, 7, 0, 1  ; #.:....:|....:.#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 1  ; #.......|......#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 1  ; #.......|......#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 3, 0, 0, 0, 1  ; #.......|..K...#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 6, 0, 1, 1, 1, 0, 0, 1  ; #.......|.###..#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 0, 0, 1  ; #.......|......#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 0, 18, 0, 1 ; #.......|....D.#
  .word 1, 0, 0, 5, 0, 2, 2, 0, 6, 0, 0, 0, 0, 4, 0, 1  ; #..S.^^.|....E.#
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ################

room_3: ; Sorting tower
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ################
  .word 1, 0, 7, 0, 0, 0, 0, 7, 0, 0, 0, 6, 0, 7, 0, 1  ; #.:....:...|.:.#
  .word 1, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 6, 0, 7, 0, 1  ; #......:...|.:.#
  .word 1, 0, 7, 0, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 1  ; #.:........|...#
  .word 1, 0, 7, 0, 0, 0, 0, 7, 0, 0, 0, 6, 0, 18, 0, 1 ; #.:....:...|.D.#
  .word 1, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 6, 0, 4, 0, 1  ; #......:...|.E.#
  .word 1, 0, 7, 0, 0, 0, 0, 0, 5, 0, 0, 6, 1, 1, 1, 1  ; #.:.....S..|####
  .word 1, 0, 0, 0, 0, 0, 1, 1, 1, 1, 1, 6, 0, 0, 0, 1  ; #.....#####|...#
  .word 1, 0, 0, 0, 3, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 1  ; #...K......|...#
  .word 1, 0, 1, 1, 1, 1, 0, 0, 0, 0, 0, 6, 0, 0, 0, 1  ; #.####.....|...#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 1  ; #..........|...#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6, 0, 0, 0, 1  ; #..........|...#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6, 2, 2, 0, 1  ; #..........|^^.#
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ################

room_4: ; Dispatch vault
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ################
  .word 1, 0, 0, 0, 0, 0, 6, 7, 0, 0, 0, 0, 6, 7, 0, 1  ; #.....|:....|:.#
  .word 1, 0, 7, 0, 0, 0, 6, 0, 0, 0, 0, 0, 6, 0, 0, 1  ; #.:...|.....|..#
  .word 1, 0, 7, 0, 0, 0, 6, 7, 0, 0, 0, 0, 6, 7, 0, 1  ; #.:...|:....|:.#
  .word 1, 0, 0, 0, 0, 0, 6, 7, 0, 0, 0, 0, 6, 7, 0, 1  ; #.....|:....|:.#
  .word 1, 0, 7, 0, 0, 0, 6, 0, 0, 0, 0, 0, 6, 0, 18, 1 ; #.:...|.....|.D#
  .word 1, 0, 7, 0, 0, 0, 6, 7, 0, 0, 5, 0, 6, 7, 4, 1  ; #.:...|:..S.|:E#
  .word 1, 0, 0, 0, 0, 0, 6, 7, 0, 1, 1, 1, 6, 1, 1, 1  ; #.....|:.###|###
  .word 1, 0, 0, 0, 0, 0, 6, 0, 3, 0, 0, 0, 6, 0, 0, 1  ; #.....|.K...|..#
  .word 1, 0, 0, 0, 0, 0, 6, 1, 1, 1, 1, 1, 6, 0, 0, 1  ; #.....|#####|..#
  .word 1, 0, 0, 0, 5, 0, 6, 0, 0, 0, 0, 0, 6, 0, 0, 1  ; #...S.|.....|..#
  .word 1, 0, 0, 1, 1, 1, 6, 0, 0, 0, 0, 0, 6, 0, 0, 1  ; #..###|.....|..#
  .word 1, 0, 0, 2, 2, 2, 6, 0, 0, 2, 2, 2, 6, 0, 0, 1  ; #..^^^|..^^^|..#
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ################

victory_map:
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ################
  .word 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1  ; #..............#
  .word 1, 0, 0, 16, 0, 0, 0, 0, 0, 0, 0, 0, 16, 0, 0, 1  ; #..*........*..#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 16, 0, 0, 0, 0, 0, 0, 1  ; #.......*......#
  .word 1, 0, 15, 0, 0, 0, 15, 0, 15, 15, 15, 0, 15, 0, 15, 1  ; #.w...w.iii.n.n#
  .word 1, 0, 15, 0, 0, 0, 15, 0, 0, 15, 0, 0, 15, 15, 15, 1  ; #.w...w..i..nnn#
  .word 1, 0, 15, 0, 15, 0, 15, 0, 0, 15, 0, 0, 15, 15, 15, 1  ; #.w.w.w..i..nnn#
  .word 1, 0, 15, 0, 15, 0, 15, 0, 0, 15, 0, 0, 15, 0, 15, 1  ; #.w.w.w..i..n.n#
  .word 1, 0, 0, 15, 0, 15, 0, 0, 15, 15, 15, 0, 15, 0, 15, 1  ; #..w.w..iii.n.n#
  .word 1, 0, 0, 0, 0, 16, 0, 0, 0, 0, 0, 0, 16, 0, 0, 1  ; #....*......*..#
  .word 1, 0, 0, 16, 0, 0, 0, 0, 0, 16, 0, 0, 0, 0, 0, 1  ; #..*.....*.....#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1  ; #..............#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1  ; #..............#
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ################

; The first five words are loaded from the selected room record.
room_map: .word 0
spawn: .word 0
drone_min: .word 0
drone_max: .word 0
fuse_length: .word 0
Z: .word 0
T: .word 0
U: .word 0
room_number: .word 0
room_record: .word 0
fields: .word 0
player: .word 0
drone: .word 0
drone_step: .word 0
drone_wait: .word 0
key_held: .word 0
gate_time: .word 0
rise: .word 0
buffered_jump: .word 0
mode: .word 0
tick_wait: .word 0
action_held: .word 0
win_wait: .word 0
win_phase: .word 0
candidate: .word 0
tile_type: .word 0
blocked: .word 0
tile: .word 0
screen: .word 0
tiles_left: .word 0
row_left: .word 0
ink: .word 0
tile_id: .word 0
pixel: .word 0
pixel_count: .word 0
timer_pixels: .word 0
timer_remaining: .word 0
