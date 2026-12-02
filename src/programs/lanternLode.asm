; @title: Lantern Lode
; @icon: 070-7A7-0C0
; @desc: Dig for five geodes in each of three caverns. Arrows dig, Space flashes your lantern. Return to the green lift with the haul.
;
; Clay and amber soil are diggable. Slate is solid. The crawler and glowworm
; patrol their tunnels. A lantern flash sends them back on contact, then needs
; time to recharge. The blue lift turns green when all five geodes are found.
; Space retries a lost cavern or starts over after the last lift.

.const COLS = 16
.const ROWS = 14
.const TILES = COLS * ROWS
.const GEODES = 5
.const GEM = 3
.const LIFT = 4
.const OPEN_LIFT = 5
.const WALL = 6
.const MINER = 7
.const LIT_MINER = 8
.const CRAWLER = 9
.const WORM = 10
.const LOST_MINER = 11
.const FLASH_FRAMES = 36
.const RECHARGE_FRAMES = 132

start:
  level, level
load_cavern:
  mode, mode
  gems_left, gems_left
  =-GEODES, gems_left
  cooldown, cooldown
  flash, flash
  player_wait, player_wait
  enemy_period, enemy_period
  =-20, enemy_period
  level, enemy_period
  level, enemy_period
  level, enemy_period
  level, enemy_period
  enemy_wait, enemy_wait
  =-20, enemy_wait
  player, player
  =-(board + 2 * COLS + 2), player
  crawler, crawler
  =-(board + 5 * COLS + 4), crawler
  crawler_step, crawler_step
  =-1, crawler_step
  worm, worm
  =-(board + 10 * COLS + 11), worm
  worm_step, worm_step
  =COLS, worm_step

  ; Copy the level's tile map into mutable RAM.
  T, T
  =maps, T
  level, T
  read_map, read_map
  T, read_map
  T, T
read_map:
  0, T
  read_seed, read_seed
  T, read_seed
  clear_seed, clear_seed
  clear_seed + 1, clear_seed + 1
  write_seed + 1, write_seed + 1
  =-board, clear_seed
  =-board, clear_seed + 1
  =-board, write_seed + 1
  remaining, remaining
  =-TILES, remaining
copy_seed:
  ink, ink
read_seed:
  0, ink
clear_seed:
  0, 0
write_seed:
  ink, 0
  =-1, read_seed
  =-1, clear_seed
  =-1, clear_seed + 1
  =-1, write_seed + 1
  =1, remaining, draw
  Z, Z, copy_seed

; Input, lantern timing, and movement.
frame:
  =0, flash, check_cooldown
  =1, flash
check_cooldown:
  =0, cooldown, action_input
  =1, cooldown
action_input:
  T, T
  =-1, T
  IN_ACTION, T, action_held
  action_prev, action_prev
  Z, Z, game_tick
action_held:
  =0, action_prev, action_pressed
  Z, Z, game_tick
action_pressed:
  =-1, action_prev
  =0, mode, lantern_press
  =1, mode, load_cavern        ; loss uses 1, victory uses 2
  Z, Z, start
lantern_press:
  =0, cooldown, light_lantern
  Z, Z, game_tick
light_lantern:
  =-FLASH_FRAMES, flash
  =-RECHARGE_FRAMES, cooldown
  SND0_NOTE, SND0_NOTE
  =-57, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-7, SND0_VOL
  SND0_LEN, SND0_LEN
  =-10, SND0_LEN
game_tick:
  =0, mode, player_tick
  Z, Z, draw
player_tick:
  =1, player_wait, directions
  Z, Z, before_patrols
directions:
  player_wait, player_wait
  T, T
  =-1, T
  IN_LEFT, T, go_left
  IN_RIGHT, T, go_right
  IN_UP, T, go_up
  IN_DOWN, T, go_down
  Z, Z, before_patrols

go_left:
  T, T
  player, T
  =-1, T
  Z, Z, move_to
go_right:
  T, T
  player, T
  =1, T
  Z, Z, move_to
go_up:
  T, T
  player, T
  =-COLS, T
  Z, Z, move_to
go_down:
  T, T
  player, T
  =COLS, T
move_to:
  =-5, player_wait
  candidate, candidate
  T, candidate
  read_ground, read_ground
  T, read_ground
  dig, dig
  dig + 1, dig + 1
  T, dig
  T, dig + 1
  ground, ground
read_ground:
  0, ground                    ; ground = negative tile ID
  U, U
  ground, U
  T, T
  =-WALL, T
  U, T, before_patrols         ; solid border and rock
  player, player
  T, T
  candidate, T
  T, player
  T, T
  =-OPEN_LIFT, T
  U, T, cavern_clear
  =(OPEN_LIFT - LIFT), T, before_patrols  ; leave the closed lift in the board
  =(LIFT - GEM), T, collect_geode
  =2, T, dig                             ; IDs 1 and 2 are soil, ID 0 is tunnel
  Z, Z, before_patrols
dig:
  0, 0
  SND2_NOTE, SND2_NOTE
  =-23, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-3, SND2_VOL
  SND2_LEN, SND2_LEN
  =-3, SND2_LEN
  Z, Z, before_patrols

collect_geode:
  dig_gem, dig_gem
  dig_gem + 1, dig_gem + 1
  T, T
  candidate, T
  T, dig_gem
  T, dig_gem + 1
dig_gem:
  0, 0
  SND0_NOTE, SND0_NOTE
  =-60, SND0_NOTE
  gems_left, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-9, SND0_VOL
  SND0_LEN, SND0_LEN
  =-12, SND0_LEN
  =1, gems_left, open_lift
  Z, Z, before_patrols
open_lift:
  =(LIFT - OPEN_LIFT), board + 2 * COLS + 2
  Z, Z, before_patrols

cavern_clear:
  SND0_NOTE, SND0_NOTE
  =-69, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-8, SND0_VOL
  SND0_LEN, SND0_LEN
  =-20, SND0_LEN
  =-1, level
  T, T
  =-3, T
  level, T, victory
  Z, Z, load_cavern
victory:
  =-2, mode
  victory_wait, victory_wait
  SND1_NOTE, SND1_NOTE
  =-76, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-6, SND1_VOL
  SND1_LEN, SND1_LEN
  =-28, SND1_LEN
  Z, Z, draw

; Creatures patrol open tunnels and check contact before and after moving.
before_patrols:
  collision_return + 2, collision_return + 2
  =-patrol_tick, collision_return + 2
  Z, Z, contact
patrol_tick:
  =1, enemy_wait, move_patrols
  Z, Z, draw
move_patrols:
  enemy_wait, enemy_wait
  T, T
  enemy_period, T
  T, enemy_wait
  crawler_step, crawler
  T, T
  =-(board + 5 * COLS + 13), T
  crawler, T, crawler_west
  T, T
  U, U
  crawler, U
  U, T
  =(board + 5 * COLS + 2), T, crawler_east
  Z, Z, crawl_done
crawler_west:
  crawler_step, crawler_step
  =-1, crawler_step
  Z, Z, crawl_done
crawler_east:
  crawler_step, crawler_step
  =1, crawler_step
crawl_done:
  worm_step, worm
  T, T
  =-(board + 11 * COLS + 11), T
  worm, T, worm_north
  T, T
  U, U
  worm, U
  U, T
  =(board + 3 * COLS + 11), T, worm_south
  Z, Z, patrol_done
worm_north:
  worm_step, worm_step
  =-COLS, worm_step
  Z, Z, patrol_done
worm_south:
  worm_step, worm_step
  =COLS, worm_step
patrol_done:
  collision_return + 2, collision_return + 2
  =-draw, collision_return + 2
contact:
  U, U
  player, U
  T, T
  U, T
  crawler, T, crawler_check
  Z, Z, worm_contact
crawler_check:
  =-1, T, worm_contact
  =0, flash, caught
  T, T
  =-(board + 5 * COLS + 13), T
  crawler, T, repel_crawler_west
  crawler, crawler
  =-(board + 5 * COLS + 13), crawler
  crawler_step, crawler_step
  =-1, crawler_step
  Z, Z, repel_sound
repel_crawler_west:
  crawler, crawler
  =-(board + 5 * COLS + 2), crawler
  crawler_step, crawler_step
  =1, crawler_step
  Z, Z, repel_sound
worm_contact:
  T, T
  U, T
  worm, T, worm_check
  Z, Z, collision_return
worm_check:
  =-1, T, collision_return
  =0, flash, caught
  T, T
  =-(board + 11 * COLS + 11), T
  worm, T, repel_worm_north
  worm, worm
  =-(board + 11 * COLS + 11), worm
  worm_step, worm_step
  =-COLS, worm_step
  Z, Z, repel_sound
repel_worm_north:
  worm, worm
  =-(board + 3 * COLS + 11), worm
  worm_step, worm_step
  =COLS, worm_step
repel_sound:
  SND1_NOTE, SND1_NOTE
  =-47, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-8, SND1_VOL
  SND1_LEN, SND1_LEN
  =-9, SND1_LEN
collision_return:
  Z, Z, 0
caught:
  =-1, mode
  SND1_NOTE, SND1_NOTE
  =-22, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-9, SND1_VOL
  SND1_LEN, SND1_LEN
  =-22, SND1_LEN

; Draw a four-pixel tile for each board cell, with sprites over the terrain.
draw:
  tile, tile
  =-board, tile
  screen, screen
  =-(VRAM + 3 * 32), screen
  row_left, row_left
  =-COLS, row_left
  tiles_left, tiles_left
  =-TILES, tiles_left
draw_tile:
  U, U
  tile, U
  T, T
  U, T
  player, T, miner_check
  Z, Z, draw_crawler
miner_check:
  =-1, T, draw_crawler
  tile_id, tile_id
  mode_test, mode_test
  =-1, mode_test
  mode, mode_test, miner_status
  =0, flash, miner_plain
  =-LIT_MINER, tile_id
  Z, Z, select_pattern
miner_status:
  =-1, mode_test, miner_plain
  =-LOST_MINER, tile_id
  Z, Z, select_pattern
miner_plain:
  =-MINER, tile_id
  Z, Z, select_pattern
draw_crawler:
  T, T
  U, T
  crawler, T, draw_crawler_check
  Z, Z, draw_worm
draw_crawler_check:
  =-1, T, draw_worm
  tile_id, tile_id
  =-CRAWLER, tile_id
  Z, Z, select_pattern
draw_worm:
  T, T
  U, T
  worm, T, draw_worm_check
  Z, Z, draw_ground
draw_worm_check:
  =-1, T, draw_ground
  tile_id, tile_id
  =-WORM, tile_id
  Z, Z, select_pattern
draw_ground:
  read_tile, read_tile
  U, read_tile
  T, T
read_tile:
  0, T
  tile_id, tile_id
  T, tile_id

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
  =-2, screen
  =1, tiles_left, hud
  =1, row_left, next_screen_row
  Z, Z, draw_tile
next_screen_row:
  =-32, screen
  =-COLS, row_left
  Z, Z, draw_tile

; Top row: geode progress on the left, lantern on the right, stage in between.
hud:
  T, T
  =-GEODES, T
  gems_left, T
  pip_count, pip_count
  =-GEODES, pip_count
  clear_pip, clear_pip
  clear_pip + 1, clear_pip + 1
  paint_pip + 1, paint_pip + 1
  =-(VRAM + 1), clear_pip
  =-(VRAM + 1), clear_pip + 1
  =-(VRAM + 1), paint_pip + 1
hud_pip:
clear_pip:
  0, 0
  ink, ink
  =5, ink
  =0, T, paint_pip
  =1, T
  =9, ink
paint_pip:
  ink, 0                       ; magenta geodes and slate empty pips
  =-1, clear_pip
  =-1, clear_pip + 1
  =-1, paint_pip + 1
  =1, pip_count, hud_status
  Z, Z, hud_pip
hud_status:
  VRAM + 30, VRAM + 30
  =0, mode, show_charge
  =-8, VRAM + 30
  Z, Z, stage_lights
show_charge:
  =0, cooldown, lantern_ready
  =-5, VRAM + 30
  Z, Z, stage_lights
lantern_ready:
  =-10, VRAM + 30
stage_lights:
  VRAM + 14, VRAM + 14
  VRAM + 15, VRAM + 15
  VRAM + 16, VRAM + 16
  T, T
  =-2, T
  mode, T, victory_lights
  =-12, VRAM + 14
  =0, level, end_frame
  =-12, VRAM + 15
  T, T
  =-2, T
  level, T, stage_three
  Z, Z, end_frame
stage_three:
  =-12, VRAM + 16
  Z, Z, end_frame
victory_lights:
  VRAM + 30, VRAM + 30
  =-11, VRAM + 30
  =1, victory_wait, reset_victory_pulse
  Z, Z, victory_pulse
reset_victory_pulse:
  victory_wait, victory_wait
  =-24, victory_wait
victory_pulse:
  T, T
  =-12, T
  victory_wait, T, gold_lights
  =-7, VRAM + 14
  =-7, VRAM + 15
  =-7, VRAM + 16
  Z, Z, end_frame
gold_lights:
  =-10, VRAM + 14
  =-10, VRAM + 15
  =-10, VRAM + 16
end_frame:
  =1, SYNC_VBLANK, frame

patterns:
  .word 1, 1, 1, 1              ; tunnel
  .word 4, 4, 4, 2              ; clay
  .word 4, 9, 4, 4              ; amber soil
  .word 14, 7, 13, 14           ; geode
  .word 5, 12, 5, 12            ; closed lift
  .word 3, 11, 3, 11            ; open lift
  .word 5, 6, 5, 5              ; slate
  .word 10, 7, 12, 12           ; miner and headlamp
  .word 15, 7, 10, 10           ; flashing miner
  .word 8, 8, 9, 7              ; crawler
  .word 11, 7, 3, 3             ; glowworm
  .word 8, 7, 8, 8              ; caught miner
pixel_steps: .word -1, -31, -1
maps: .word upper_map, middle_map, deep_map

Z: .word 0
T: .word 0
U: .word 0
level: .word 0
mode: .word 0
victory_wait: .word 0
gems_left: .word 0
cooldown: .word 0
flash: .word 0
action_prev: .word 0
player_wait: .word 0
enemy_period: .word 0
enemy_wait: .word 0
player: .word 0
crawler: .word 0
crawler_step: .word 0
worm: .word 0
worm_step: .word 0
remaining: .word 0
candidate: .word 0
ground: .word 0
tile: .word 0
tile_id: .word 0
screen: .word 0
row_left: .word 0
tiles_left: .word 0
mode_test: .word 0
pixel: .word 0
pixel_count: .word 0
ink: .word 0
pip_count: .word 0
board: .fill TILES, 0

; Cavern tile maps: . tunnel, c clay, a amber soil, * geode, L lift, # slate.
upper_map:
  .word 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6  ; ################
  .word 6, 2, 1, 2, 1, 1, 2, 1, 2, 1, 1, 2, 1, 2, 1, 6  ; #acaccacaccacac#
  .word 6, 1, 4, 1, 2, 1, 1, 6, 6, 2, 1, 1, 2, 1, 2, 6  ; #cLcacc##accaca#
  .word 6, 1, 1, 6, 1, 3, 1, 1, 6, 1, 2, 0, 1, 2, 1, 6  ; #cc#c*cc#ca.cac#
  .word 6, 2, 1, 6, 2, 1, 2, 1, 1, 2, 1, 0, 3, 1, 2, 6  ; #ac#acaccac.*ca#
  .word 6, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 6  ; #c............c#
  .word 6, 2, 1, 2, 1, 1, 2, 1, 2, 1, 1, 0, 1, 2, 1, 6  ; #acaccacacc.cac#
  .word 6, 1, 2, 1, 2, 6, 1, 3, 1, 2, 1, 0, 2, 1, 2, 6  ; #caca#c*cac.aca#
  .word 6, 1, 1, 2, 1, 6, 6, 1, 2, 6, 2, 0, 1, 2, 1, 6  ; #ccac##ca#a.cac#
  .word 6, 2, 1, 1, 2, 1, 2, 1, 1, 6, 1, 0, 1, 1, 2, 6  ; #accacacc#c.cca#
  .word 6, 1, 2, 3, 1, 2, 1, 2, 1, 6, 6, 0, 2, 1, 1, 6  ; #ca*cacac##.acc#
  .word 6, 2, 1, 2, 1, 6, 6, 1, 2, 1, 1, 0, 1, 3, 1, 6  ; #acac##cacc.c*c#
  .word 6, 1, 2, 1, 2, 1, 6, 2, 1, 2, 1, 1, 2, 1, 2, 6  ; #cacac#acaccaca#
  .word 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6  ; ################
middle_map:
  .word 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6  ; ################
  .word 6, 1, 2, 1, 2, 6, 1, 2, 1, 2, 1, 1, 2, 1, 2, 6  ; #caca#cacaccaca#
  .word 6, 1, 4, 2, 1, 6, 1, 1, 2, 1, 2, 1, 1, 3, 1, 6  ; #cLac#ccacacc*c#
  .word 6, 2, 1, 1, 2, 6, 2, 1, 6, 6, 1, 0, 1, 1, 2, 6  ; #acca#ac##c.cca#
  .word 6, 1, 2, 3, 1, 2, 1, 2, 1, 6, 2, 0, 2, 1, 1, 6  ; #ca*cacac#a.acc#
  .word 6, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 6  ; #a............c#
  .word 6, 1, 2, 1, 2, 1, 1, 2, 1, 2, 1, 0, 6, 6, 2, 6  ; #cacaccacac.##a#
  .word 6, 1, 1, 2, 1, 2, 1, 6, 6, 1, 2, 0, 1, 3, 1, 6  ; #ccacac##ca.c*c#
  .word 6, 2, 1, 1, 2, 1, 2, 6, 1, 2, 1, 0, 1, 1, 2, 6  ; #accaca#cac.cca#
  .word 6, 1, 2, 1, 6, 2, 1, 2, 1, 1, 2, 0, 2, 1, 1, 6  ; #cac#acacca.acc#
  .word 6, 2, 1, 2, 6, 1, 3, 1, 2, 1, 1, 0, 1, 2, 1, 6  ; #aca#c*cacc.cac#
  .word 6, 1, 2, 1, 6, 1, 1, 6, 6, 2, 1, 0, 2, 1, 2, 6  ; #cac#cc##ac.aca#
  .word 6, 1, 1, 2, 1, 2, 1, 1, 2, 3, 6, 6, 1, 2, 1, 6  ; #ccacacca*##cac#
  .word 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6  ; ################
deep_map:
  .word 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6  ; ################
  .word 6, 1, 1, 2, 1, 2, 1, 1, 3, 1, 2, 1, 1, 2, 1, 6  ; #ccacacc*caccac#
  .word 6, 2, 4, 1, 6, 6, 6, 1, 6, 6, 1, 2, 6, 1, 2, 6  ; #aLc###c##ca#ca#
  .word 6, 1, 2, 1, 1, 2, 6, 2, 1, 6, 2, 0, 6, 1, 1, 6  ; #cacca#ac#a.#cc#
  .word 6, 2, 1, 2, 1, 1, 6, 1, 2, 1, 1, 0, 1, 3, 1, 6  ; #acacc#cacc.c*c#
  .word 6, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 6  ; #c............a#
  .word 6, 1, 1, 2, 6, 2, 1, 1, 2, 1, 2, 0, 1, 2, 1, 6  ; #cca#accaca.cac#
  .word 6, 2, 1, 1, 6, 6, 6, 1, 1, 2, 1, 0, 1, 1, 2, 6  ; #acc###ccac.cca#
  .word 6, 1, 2, 3, 1, 2, 1, 2, 1, 1, 2, 0, 2, 1, 1, 6  ; #ca*cacacca.acc#
  .word 6, 2, 1, 6, 6, 1, 2, 6, 6, 1, 1, 0, 1, 2, 1, 6  ; #ac##ca##cc.cac#
  .word 6, 1, 2, 1, 2, 1, 1, 2, 6, 3, 1, 0, 6, 1, 2, 6  ; #cacacca#*c.#ca#
  .word 6, 1, 1, 2, 1, 2, 1, 1, 6, 1, 6, 0, 6, 2, 1, 6  ; #ccacacc#c#.#ac#
  .word 6, 2, 1, 1, 2, 1, 2, 1, 1, 2, 6, 2, 1, 3, 2, 6  ; #accacacca#ac*a#
  .word 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6  ; ################
