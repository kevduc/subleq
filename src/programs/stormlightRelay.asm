; @title: Stormlight Ascent
; @icon: 0C0-ACA-1C1
; @desc: Climb three storm towers, jump over sparks, and carry both fuses to each rooftop beacon.
;
; Left/Right move, Up/Down climb ladders, and Space jumps. A new Space
; press after a shock retries the tower. Lose three lives and the relay resets.
; Carry both gold fuses to energize the violet rooftop beacon.
; HUD: towers on the left, fuses in the middle, and lives on the right.

.const WIDTH = 16
.const TILE_COUNT = 224
.const RECORD_WORDS = 7
.const TOWER_COUNT = 3
.const STEP_FRAMES = 6

; Reset the relay or load the current tower record.
start:
  tower, tower
  =-1, tower
  lives, lives
  =-3, lives
  tower_record, tower_record
  =-towers, tower_record
  music_read, music_read
  =-theme, music_read
  music_wait, music_wait
  =-1, music_wait
load_tower:
  mode, mode
  fuse_a, fuse_a
  fuse_b, fuse_b
  rise, rise
  jump_buffer, jump_buffer
  tick_wait, tick_wait
  =-STEP_FRAMES, tick_wait
  T, T
  read_record, read_record
  tower_record, T
  T, read_record
  erase_record, erase_record
  =-tower_map, erase_record
  erase_record + 1, erase_record + 1
  =-tower_map, erase_record + 1
  store_record + 1, store_record + 1
  =-tower_map, store_record + 1
  fields, fields
  =-RECORD_WORDS, fields
load_field:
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
  =1, fields, stage_ready
  Z, Z, load_field
stage_ready:
  T, T
  player, player
  spawn, T
  T, player
  T, T
  spark_a, spark_a
  spark_a_low, T
  T, spark_a
  T, T
  spark_b, spark_b
  spark_b_low, T
  T, spark_b
  spark_a_step, spark_a_step
  =1, spark_a_step
  spark_b_step, spark_b_step
  =1, spark_b_step
  T, T
  spark_wait, spark_wait
  spark_speed, T
  T, spark_wait
  Z, Z, draw
frame:
  =0, mode, music_tick
  Z, Z, read_jump
music_tick:
  =1, music_wait, next_note
  Z, Z, read_jump
next_note:
  T, T
music_read:
  0, T
  Z, T, play_note
  music_read, music_read
  =-theme, music_read
  Z, Z, next_note
play_note:
  SND2_NOTE, SND2_NOTE
  T, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-3, SND2_VOL
  SND2_LEN, SND2_LEN
  =-9, SND2_LEN
  music_wait, music_wait
  =-13, music_wait
  =-1, music_read
read_jump:
  T, T
  =-1, T
  IN_ACTION, T, action_down
  action_held, action_held
  Z, Z, frame_tick
action_down:
  =0, action_held, press_action
  Z, Z, frame_tick
press_action:
  action_held, action_held
  =-1, action_held
  =0, mode, queue_jump
  T, T
  =-1, T
  mode, T
  =-1, T, start
  Z, Z, load_tower
queue_jump:
  jump_buffer, jump_buffer
  =-1, jump_buffer
frame_tick:
  =0, mode, running
  T, T
  =-3, T
  mode, T, pulse_victory
  Z, Z, end_frame
pulse_victory:
  =1, win_wait, flash_victory
  Z, Z, end_frame
flash_victory:
  win_wait, win_wait
  =-16, win_wait
  =0, win_phase, win_gold
  win_phase, win_phase
  Z, Z, draw
win_gold:
  win_phase, win_phase
  =-1, win_phase
  Z, Z, draw
running:
  =1, tick_wait, tick
  Z, Z, end_frame
; Resolve one vertical step, then one horizontal step. Ladders hold the courier in place.
tick:
  tick_wait, tick_wait
  =-STEP_FRAMES, tick_wait
  =0, jump_buffer, vertical
  jump_buffer, jump_buffer
  T, T
  candidate, candidate
  player, T
  T, candidate
  =-WIDTH, candidate
  probe_back + 2, probe_back + 2
  =-jump_support, probe_back + 2
  Z, Z, probe
jump_support:
  =0, blocked, vertical
  rise, rise
  =-3, rise
  SND0_NOTE, SND0_NOTE
  =-56, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-8, SND0_VOL
  SND0_LEN, SND0_LEN
  =-7, SND0_LEN
vertical:
  =0, rise, check_ladder
  =1, rise
  T, T
  candidate, candidate
  player, T
  T, candidate
  =WIDTH, candidate
  probe_back + 2, probe_back + 2
  =-up_probed, probe_back + 2
  Z, Z, probe
up_probed:
  =0, blocked, move_vertical
  rise, rise
  Z, Z, horizontal
check_ladder:
  T, T
  candidate, candidate
  player, T
  T, candidate
  probe_back + 2, probe_back + 2
  =-ladder_probed, probe_back + 2
  Z, Z, probe
ladder_probed:
  T, T
  =-2, T
  tile_type, T, maybe_ladder
  Z, Z, fall
maybe_ladder:
  =-1, T, fall
  T, T
  =-1, T
  IN_UP, T, climb_up
  IN_DOWN, T, climb_down
  Z, Z, horizontal
climb_up:
  =WIDTH, candidate
  Z, Z, climb_check
climb_down:
  =-WIDTH, candidate
climb_check:
  probe_back + 2, probe_back + 2
  =-climb_probed, probe_back + 2
  Z, Z, probe
climb_probed:
  T, T
  =-2, T
  tile_type, T, climb_match
  Z, Z, horizontal
climb_match:
  =-1, T, horizontal
  Z, Z, move_vertical
fall:
  T, T
  candidate, candidate
  player, T
  T, candidate
  =-WIDTH, candidate
  probe_back + 2, probe_back + 2
  =-fall_probed, probe_back + 2
  Z, Z, probe
fall_probed:
  =0, blocked, move_vertical
  Z, Z, horizontal
move_vertical:
  T, T
  player, player
  candidate, T
  T, player
  inspect_back + 2, inspect_back + 2
  =-horizontal, inspect_back + 2
  Z, Z, inspect
horizontal:
  T, T
  =-1, T
  IN_LEFT, T, move_left
  IN_RIGHT, T, move_right
  Z, Z, spark_tick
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
  =-horizontal_probed, probe_back + 2
  Z, Z, probe
horizontal_probed:
  =0, blocked, move_horizontal
  Z, Z, spark_tick
move_horizontal:
  T, T
  player, player
  candidate, T
  T, player
  inspect_back + 2, inspect_back + 2
  =-spark_tick, inspect_back + 2
  Z, Z, inspect
probe:
  T, T
  U, U
  read_tile, read_tile
  tile_type, tile_type
  blocked, blocked
  tower_map, T
  candidate, T
  T, read_tile
read_tile:
  0, U
  U, tile_type
  T, T
  U, T
  =1, T, maybe_solid
  Z, Z, probe_back
maybe_solid:
  =-1, T, probe_back
solid:
  blocked, blocked
  =-1, blocked
probe_back:
  Z, Z, vertical
; Check spark collisions before collecting, and once more after the sparks move.
inspect:
  collision_back + 2, collision_back + 2
  =-features, collision_back + 2
  Z, Z, check_sparks
features:
  T, T
  candidate, candidate
  player, T
  T, candidate
  probe_back + 2, probe_back + 2
  =-interact, probe_back + 2
  Z, Z, probe
interact:
  T, T
  U, T
  =3, T, charge_a
  =1, T, charge_b
  =1, T, beacon
  Z, Z, inspect_back
charge_a:
  =-1, T, inspect_back
  =0, fuse_a, collect_a
  Z, Z, inspect_back
collect_a:
  fuse_a, fuse_a
  =-1, fuse_a
  SND0_NOTE, SND0_NOTE
  =-71, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-9, SND0_VOL
  SND0_LEN, SND0_LEN
  =-12, SND0_LEN
  Z, Z, inspect_back
charge_b:
  =0, fuse_b, collect_b
  Z, Z, inspect_back
collect_b:
  fuse_b, fuse_b
  =-1, fuse_b
  SND0_NOTE, SND0_NOTE
  =-76, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-9, SND0_VOL
  SND0_LEN, SND0_LEN
  =-12, SND0_LEN
  Z, Z, inspect_back
beacon:
  =0, fuse_a, inspect_back
  =0, fuse_b, inspect_back
  Z, Z, tower_clear
inspect_back:
  Z, Z, horizontal
spark_tick:
  collision_back + 2, collision_back + 2
  =-draw, collision_back + 2
  =1, spark_wait, spark_step
  Z, Z, check_sparks
spark_step:
  T, T
  spark_wait, spark_wait
  spark_speed, T
  T, spark_wait
  spark_a_step, spark_a
  U, U
  T, T
  spark_a_high, U
  U, T
  spark_a, T, spark_a_west
  U, U
  T, T
  spark_a, U
  U, T
  spark_a_low, T, spark_a_east
  Z, Z, move_spark_b
spark_a_west:
  spark_a_step, spark_a_step
  =-1, spark_a_step
  Z, Z, move_spark_b
spark_a_east:
  spark_a_step, spark_a_step
  =1, spark_a_step
  Z, Z, move_spark_b
move_spark_b:
  spark_b_step, spark_b
  U, U
  T, T
  spark_b_high, U
  U, T
  spark_b, T, spark_b_west
  U, U
  T, T
  spark_b, U
  U, T
  spark_b_low, T, spark_b_east
  Z, Z, check_sparks
spark_b_west:
  spark_b_step, spark_b_step
  =-1, spark_b_step
  Z, Z, check_sparks
spark_b_east:
  spark_b_step, spark_b_step
  =1, spark_b_step
  Z, Z, check_sparks
check_sparks:
  U, U
  player, U
  T, T
  U, T
  spark_a, T, hit_spark_a
  Z, Z, test_spark_b
hit_spark_a:
  =-1, T, test_spark_b
  Z, Z, zap
test_spark_b:
  T, T
  U, T
  spark_b, T, hit_spark_b
  Z, Z, collision_back
hit_spark_b:
  =-1, T, collision_back
  Z, Z, zap
collision_back:
  Z, Z, draw
zap:
  SND2_VOL, SND2_VOL
  SND1_NOTE, SND1_NOTE
  =-26, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-12, SND1_VOL
  SND1_LEN, SND1_LEN
  =-20, SND1_LEN
  mode, mode
  =-1, mode
  =1, lives, outage
  Z, Z, draw
outage:
  mode, mode
  =-2, mode
  Z, Z, draw
tower_clear:
  T, T
  =-TOWER_COUNT, T
  tower, T, victory
  =-1, tower
  =-RECORD_WORDS, tower_record
  SND1_NOTE, SND1_NOTE
  =-83, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-10, SND1_VOL
  SND1_LEN, SND1_LEN
  =-16, SND1_LEN
  Z, Z, load_tower
victory:
  mode, mode
  =-3, mode
  tower_map, tower_map
  =-victory_map, tower_map
  player, player
  =1, player
  spark_a, spark_a
  =1, spark_a
  spark_b, spark_b
  =1, spark_b
  win_wait, win_wait
  =-16, win_wait
  win_phase, win_phase
  SND0_NOTE, SND0_NOTE
  =-71, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-11, SND0_VOL
  SND0_LEN, SND0_LEN
  =-32, SND0_LEN
  SND1_NOTE, SND1_NOTE
  =-78, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-8, SND1_VOL
  SND1_LEN, SND1_LEN
  =-36, SND1_LEN
  SND2_NOTE, SND2_NOTE
  =-83, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-6, SND2_VOL
  SND2_LEN, SND2_LEN
  =-44, SND2_LEN
  Z, Z, draw

; Render the tile map and overlay the courier and moving sparks.
draw:
  T, T
  ground_read, ground_read
  tower_map, T
  T, ground_read
  tile, tile
  screen, screen
  =-(VRAM + 96), screen
  tiles_left, tiles_left
  =-TILE_COUNT, tiles_left
  row_left, row_left
  =-WIDTH, row_left
draw_tile:
  U, U
  tile, U
  T, T
  U, T
  player, T, draw_player_sprite
  Z, Z, draw_spark_a
draw_player_sprite:
  =-1, T, draw_spark_a
  =0, mode, courier_alive
  tile_id, tile_id
  =-9, tile_id
  Z, Z, select_pattern
courier_alive:
  tile_id, tile_id
  =-8, tile_id
  Z, Z, select_pattern
draw_spark_a:
  T, T
  U, T
  spark_a, T, draw_spark_a_sprite
  Z, Z, draw_spark_b
draw_spark_a_sprite:
  =-1, T, draw_spark_b
  tile_id, tile_id
  =-10, tile_id
  Z, Z, select_pattern
draw_spark_b:
  T, T
  U, T
  spark_b, T, draw_spark_b_sprite
  Z, Z, draw_ground
draw_spark_b_sprite:
  =-1, T, draw_ground
  tile_id, tile_id
  =-11, tile_id
  Z, Z, select_pattern
draw_ground:
  ink, ink
  tile_id, tile_id
  T, T
ground_read:
  0, ink
  ink, tile_id
  ink, T
  =3, T, fuse_a_art
  =1, T, fuse_b_art
  =1, T, beacon_art
  =7, T, beacon_victory_art
  Z, Z, select_pattern
fuse_a_art:
  =-1, T, select_pattern
  =0, fuse_a, select_pattern
  tile_id, tile_id
  =0, tile_id
  Z, Z, select_pattern
fuse_b_art:
  =0, fuse_b, select_pattern
  tile_id, tile_id
  =0, tile_id
  Z, Z, select_pattern
beacon_art:
  =0, fuse_a, select_pattern
  =0, fuse_b, select_pattern
  tile_id, tile_id
  =-6, tile_id
  Z, Z, select_pattern
beacon_victory_art:
  =-1, T, select_pattern
  =0, win_phase, select_pattern
  tile_id, tile_id
  =-13, tile_id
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

; Top strip: tower, fuses, and lives.
hud:
  T, T
  =-3, T
  mode, T, clear_hud
  T, T
  tower, T
  VRAM + 2, VRAM + 2
  =-5, VRAM + 2
  =-1, T, tower_lit_0
  Z, Z, tower_next_0
tower_lit_0:
  VRAM + 2, VRAM + 2
  =-12, VRAM + 2
tower_next_0:
  VRAM + 3, VRAM + 3
  =-5, VRAM + 3
  =-1, T, tower_lit_1
  Z, Z, tower_next_1
tower_lit_1:
  VRAM + 3, VRAM + 3
  =-12, VRAM + 3
tower_next_1:
  VRAM + 4, VRAM + 4
  =-5, VRAM + 4
  =-1, T, tower_lit_2
  Z, Z, tower_next_2
tower_lit_2:
  VRAM + 4, VRAM + 4
  =-12, VRAM + 4
tower_next_2:
  VRAM + 14, VRAM + 14
  =-5, VRAM + 14
  =0, fuse_a, fuse_two_hud
  VRAM + 14, VRAM + 14
  =-10, VRAM + 14
fuse_two_hud:
  VRAM + 17, VRAM + 17
  =-5, VRAM + 17
  =0, fuse_b, lives_hud
  VRAM + 17, VRAM + 17
  =-10, VRAM + 17
lives_hud:
  T, T
  lives, T
  VRAM + 25, VRAM + 25
  =-5, VRAM + 25
  =-1, T, life_lit_0
  Z, Z, life_next_0
life_lit_0:
  VRAM + 25, VRAM + 25
  =-14, VRAM + 25
life_next_0:
  VRAM + 27, VRAM + 27
  =-5, VRAM + 27
  =-1, T, life_lit_1
  Z, Z, life_next_1
life_lit_1:
  VRAM + 27, VRAM + 27
  =-14, VRAM + 27
life_next_1:
  VRAM + 29, VRAM + 29
  =-5, VRAM + 29
  =-1, T, life_lit_2
  Z, Z, life_next_2
life_lit_2:
  VRAM + 29, VRAM + 29
  =-14, VRAM + 29
life_next_2:
  Z, Z, end_frame
clear_hud:
  VRAM + 2, VRAM + 2
  VRAM + 3, VRAM + 3
  VRAM + 4, VRAM + 4
  VRAM + 14, VRAM + 14
  VRAM + 17, VRAM + 17
  VRAM + 25, VRAM + 25
  VRAM + 27, VRAM + 27
  VRAM + 29, VRAM + 29
end_frame:
  =1, SYNC_VBLANK, frame

; Tile patterns in raster order.
patterns:
  .word 0, 0, 0, 0      ; air
  .word 13, 5, 1, 5     ; deck
  .word 6, 6, 6, 1      ; silver ladder
  .word 10, 7, 1, 10    ; fuse A
  .word 10, 7, 1, 10    ; fuse B
  .word 13, 13, 2, 13   ; unpowered beacon
  .word 12, 7, 12, 12   ; powered beacon
  .word 0, 1, 0, 0      ; distant rain
  .word 12, 7, 3, 12    ; courier
  .word 8, 7, 4, 8      ; shocked courier
  .word 9, 10, 8, 9     ; amber spark
  .word 8, 7, 9, 8      ; hot spark
  .word 12, 12, 6, 12   ; victory signal
  .word 10, 7, 10, 10   ; victory signal lit
pixel_steps: .word -1, -31, -1

; A quiet storm motif. Zero is a rest. The negative sentinel loops the phrase.
theme:
  .word 43, 0, 50, 0, 47, 0, 50, 52, 45, 0, 52, 0, 48, 47, 45, 0
  .word 43, 50, 55, 0, 54, 50, 47, 0, 41, 48, 53, 0, 50, 47, 43, 0, -1

; Map, spawn, two spark lanes, and ticks between spark steps.
towers:
  .word tower_1, 194, 150, 154, 105, 109, 4  ; Rain intake
  .word tower_2, 205, 155, 158, 99, 105, 3  ; Wind gallery
  .word tower_3, 199, 147, 156, 99, 108, 2  ; Lightning mast
; Map legend: # deck, H ladder, F fuse, B beacon, : distant rain.

tower_1: ; Rain intake
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ################
  .word 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1  ; #..............#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 1  ; #........:.....#
  .word 1, 0, 7, 5, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 1  ; #.:B...H.......#
  .word 1, 1, 1, 1, 1, 1, 1, 2, 1, 1, 1, 1, 1, 1, 1, 1  ; #######H########
  .word 1, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 7, 0, 0, 0, 1  ; #......H...:...#
  .word 1, 0, 0, 0, 7, 0, 0, 2, 0, 0, 0, 2, 0, 4, 0, 1  ; #...:..H...H.F.#
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 1, 1, 1, 1  ; ###########H####
  .word 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 7, 0, 1  ; #..........H.:.#
  .word 1, 0, 3, 0, 2, 0, 7, 0, 0, 0, 0, 2, 0, 0, 0, 1  ; #.F.H.:....H...#
  .word 1, 1, 1, 1, 2, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ####H###########
  .word 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1  ; #...H..........#
  .word 1, 0, 0, 0, 2, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 1  ; #...H...:......#
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ################

tower_2: ; Wind gallery
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ################
  .word 1, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0, 0, 1  ; #.....:........#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1  ; #..............#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 5, 0, 1  ; #..........H.B.#
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 2, 1, 1, 1, 1  ; ###########H####
  .word 1, 7, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 1  ; #:.........H...#
  .word 1, 0, 4, 0, 2, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 1  ; #.F.H......H...#
  .word 1, 1, 1, 1, 2, 1, 1, 0, 0, 1, 1, 1, 1, 1, 1, 1  ; ####H##..#######
  .word 1, 0, 0, 7, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1  ; #..:H..........#
  .word 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 2, 3, 0, 1  ; #...H.......HF.#
  .word 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 1, 1, 2, 1, 1, 1  ; ########..##H###
  .word 1, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 2, 0, 0, 1  ; #....:......H..#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 1  ; #...........H..#
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ################

tower_3: ; Lightning mast
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ################
  .word 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1  ; #..............#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 7, 0, 0, 1  ; #...........:..#
  .word 1, 0, 0, 5, 0, 7, 0, 0, 2, 0, 0, 0, 0, 4, 0, 1  ; #..B.:..H....F.#
  .word 1, 1, 1, 1, 1, 0, 0, 1, 2, 1, 1, 1, 1, 1, 1, 1  ; #####..#H#######
  .word 1, 0, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 0, 0, 7, 1  ; #.......H.....:#
  .word 1, 0, 3, 0, 2, 0, 0, 7, 2, 0, 0, 2, 0, 0, 0, 1  ; #.F.H..:H..H...#
  .word 1, 1, 1, 1, 2, 1, 0, 0, 0, 1, 1, 2, 1, 1, 1, 1  ; ####H#...##H####
  .word 1, 0, 0, 0, 2, 0, 0, 0, 0, 0, 0, 2, 0, 0, 0, 1  ; #...H......H...#
  .word 1, 0, 2, 0, 2, 0, 0, 0, 0, 7, 0, 2, 0, 2, 0, 1  ; #.H.H....:.H.H.#
  .word 1, 1, 2, 1, 1, 1, 1, 0, 0, 1, 1, 1, 1, 2, 1, 1  ; ##H####..####H##
  .word 1, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 1  ; #.H..........H.#
  .word 1, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 7, 0, 2, 0, 1  ; #.H........:.H.#
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ################

victory_map:
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ################
  .word 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1  ; #..............#
  .word 1, 0, 0, 0, 0, 0, 0, 12, 12, 0, 0, 0, 0, 0, 0, 1  ; #......oo......#
  .word 1, 0, 0, 12, 12, 0, 0, 0, 0, 0, 0, 12, 12, 0, 0, 1  ; #..oo......oo..#
  .word 1, 0, 0, 0, 0, 12, 12, 0, 0, 12, 12, 0, 0, 0, 0, 1  ; #....oo..oo....#
  .word 1, 0, 12, 12, 0, 0, 0, 0, 0, 0, 0, 0, 12, 12, 0, 1  ; #.oo........oo.#
  .word 1, 0, 0, 0, 0, 0, 12, 12, 12, 12, 0, 0, 0, 0, 0, 1  ; #.....oooo.....#
  .word 1, 0, 0, 0, 0, 12, 12, 12, 12, 12, 12, 0, 0, 0, 0, 1  ; #....oooooo....#
  .word 1, 0, 0, 0, 0, 12, 12, 0, 0, 12, 12, 0, 0, 0, 0, 1  ; #....oo..oo....#
  .word 1, 0, 0, 0, 0, 12, 12, 12, 12, 12, 12, 0, 0, 0, 0, 1  ; #....oooooo....#
  .word 1, 0, 0, 0, 0, 0, 0, 12, 12, 0, 0, 0, 0, 0, 0, 1  ; #......oo......#
  .word 1, 0, 0, 0, 0, 0, 12, 12, 12, 12, 0, 0, 0, 0, 0, 1  ; #.....oooo.....#
  .word 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1  ; #..............#
  .word 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1  ; ################

; The first seven words are copied from each tower record.
tower_map: .word 0
spawn: .word 0
spark_a_low: .word 0
spark_a_high: .word 0
spark_b_low: .word 0
spark_b_high: .word 0
spark_speed: .word 0
Z: .word 0
T: .word 0
U: .word 0
tower: .word 0
lives: .word 0
tower_record: .word 0
fields: .word 0
mode: .word 0
player: .word 0
spark_a: .word 0
spark_b: .word 0
spark_a_step: .word 0
spark_b_step: .word 0
spark_wait: .word 0
fuse_a: .word 0
fuse_b: .word 0
rise: .word 0
jump_buffer: .word 0
action_held: .word 0
tick_wait: .word 0
win_wait: .word 0
win_phase: .word 0
music_wait: .word 0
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
