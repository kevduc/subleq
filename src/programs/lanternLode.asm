; @title: Lantern Lode
; @icon: 070-7A7-0C0
; @desc: Dig from the surface to the boss cave. Arrows dig, geodes upgrade your drill, and Space flashes your lantern.
;
; Nine geodes are scattered through the descent. Three upgrade the drill to
; cut sandstone and six let it cut basalt. Carry more for a faster lantern recharge.
; Harder rock needs repeated strokes. Lava and cave creatures are lethal.
; Flash the lantern near the boss to damage it. Move when the pink warning
; appears above you. Defeat drops your geodes in a gold and pink pile.
; Space returns you to the surface. Dig back to the pile to recover it.
; Drill upgrades and tunnels survive a defeat.
; HUD: geodes (magenta), drill (cyan), boss health (red), lantern (gold).

.const COLS = 16
.const ROWS = 56
.const VIEW = 14
.const TILES = COLS * ROWS
.const DROP_OFFSET = TILES       ; each pile count sits one board-length past its tile
.const VIEW_TILES = COLS * VIEW
.const GEODE = 4
.const WALL = 6
.const LAVA = 7
.const MINER = 8
.const LIT_MINER = 9
.const CAUGHT_MINER = 10
.const CRAWLER_LEFT = 11
.const CRAWLER_RIGHT = 12
.const BURROWER_UP = 13
.const BURROWER_DOWN = 14
.const HUNTER_LEFT = 15
.const HUNTER_RIGHT = 16
.const BOSS_LEFT = 17
.const BOSS_RIGHT = 21
.const WARNING_TILE = 25
.const EMBER_TILE = 26
.const GRASS_TILE = 27
.const GEODE_PILE = 28

start:
  geodes, geodes
  geodes_dug, geodes_dug
  victory_wait, victory_wait
  tier, tier
  =-1, tier
  recharge, recharge
  =-108, recharge
  ; Copy the authored terrain to mutable RAM.

  read_seed, read_seed
  =-(terrain), read_seed
  clear_seed, clear_seed
  =-(board), clear_seed
  clear_seed + 1, clear_seed + 1
  =-(board), clear_seed + 1
  write_seed + 1, write_seed + 1
  =-(board), write_seed + 1
  clear_pile, clear_pile
  clear_pile + 1, clear_pile + 1
  =-drops, clear_pile
  =-drops, clear_pile + 1
  remaining, remaining
  =-(TILES), remaining
copy_seed:
  ink, ink
read_seed:
  0, ink
clear_seed:
  0, 0
write_seed:
  ink, 0
clear_pile:
  0, 0
  =-1, read_seed
  =-1, clear_seed
  =-1, clear_seed + 1
  =-1, write_seed + 1
  =-1, clear_pile
  =-1, clear_pile + 1
  =1, remaining, retry
  Z, Z, copy_seed

retry:
  mode, mode
  arena_entered, arena_entered
  crawler, crawler
  =-(board + 164), crawler
  crawler_step, crawler_step
  =-1, crawler_step
  burrower, burrower
  =-(board + 444), burrower
  burrower_step, burrower_step
  =-16, burrower_step
  hunter, hunter
  =-(board + 646), hunter
  hunter_step, hunter_step
  =-1, hunter_step
  boss, boss
  =-(board + 839), boss
  boss_step, boss_step
  =-1, boss_step
  boss_hp, boss_hp
  =-3, boss_hp
  crawler_wait, crawler_wait
  =-19, crawler_wait
  burrower_wait, burrower_wait
  =-12, burrower_wait
  hunter_wait, hunter_wait
  =-7, hunter_wait
  boss_wait, boss_wait
  =-14, boss_wait
  attack_wait, attack_wait
  =-54, attack_wait
  hazard, hazard
  hazard_y, hazard_y
  warning, warning
  fall_wait, fall_wait
  flash, flash
  boss_hit, boss_hit
  cooldown, cooldown
  dig_target, dig_target
  player_wait, player_wait
  player, player
  =-(board + 2 * COLS + 3), player
  player_x, player_x
  =-3, player_x
  player_y, player_y
  =-2, player_y
  Z, Z, draw

; A fresh Action press flashes the lantern or retries after a defeat.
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
  =1, mode, retry
  Z, Z, start
lantern_press:
  =0, cooldown, light_lantern
  Z, Z, game_tick
light_lantern:
  flash, flash
  =-22, flash
  T, T
  cooldown, cooldown
  recharge, T
  T, cooldown
  boss_hit, boss_hit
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
  move_x, move_x
  =-1, move_x
  move_y, move_y
  T, T
  player, T
  =-1, T
  Z, Z, move_to
go_right:
  move_x, move_x
  =1, move_x
  move_y, move_y
  T, T
  player, T
  =1, T
  Z, Z, move_to
go_up:
  =0, player_y, before_patrols
  move_x, move_x
  move_y, move_y
  =-1, move_y
  T, T
  player, T
  =-16, T
  Z, Z, move_to
go_down:
  move_x, move_x
  move_y, move_y
  =1, move_y
  T, T
  player, T
  =16, T
move_to:
  =-5, player_wait
  candidate, candidate
  T, candidate
  read_ground, read_ground
  T, read_ground
  ground, ground
read_ground:
  0, ground                    ; negative tile ID
  U, U
  ground, U
  T, T
  =-LAVA, T
  U, T, caught
  =1, T, before_patrols        ; bedrock blocks every drill
  =1, T, enter_tile            ; sky is open
  =1, T, collect_geode
  =3, T, drill_rock
  Z, Z, enter_tile

drill_rock:
  T, T
  ground, T
  tier, T, check_target

  SND2_NOTE, SND2_NOTE
  =-18, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-4, SND2_VOL
  SND2_LEN, SND2_LEN
  =-4, SND2_LEN
  Z, Z, before_patrols
check_target:
  U, U
  candidate, U
  T, T
  U, T
  dig_target, T, match_target
  Z, Z, new_target
match_target:
  =-1, T, new_target
  Z, Z, drill_stroke
new_target:
  dig_target, dig_target
  U, dig_target
  hits, hits
  ground, hits
drill_stroke:
  SND2_NOTE, SND2_NOTE
  =-23, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-4, SND2_VOL
  SND2_LEN, SND2_LEN
  =-4, SND2_LEN
  =1, hits, clear_tile
  Z, Z, before_patrols
clear_tile:
  T, T
  candidate, T
  erase_ground, erase_ground
  erase_ground + 1, erase_ground + 1
  T, erase_ground
  T, erase_ground + 1
erase_ground:
  0, 0
  Z, Z, enter_tile

collect_geode:
  =-1, geodes
  =-1, geodes_dug

  SND0_NOTE, SND0_NOTE
  =-62, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-9, SND0_VOL
  SND0_LEN, SND0_LEN
  =-12, SND0_LEN
  T, T
  =-6, T
  geodes_dug, T, check_basalt_upgrade
  =3, T, upgrade_sandstone
  Z, Z, clear_geode
check_basalt_upgrade:
  =-1, T, clear_geode
upgrade_basalt:
  tier, tier
  =-3, tier
  SND0_NOTE, SND0_NOTE
  =-72, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-9, SND0_VOL
  SND0_LEN, SND0_LEN
  =-18, SND0_LEN
  Z, Z, clear_geode
upgrade_sandstone:
  =-1, T, clear_geode
  tier, tier
  =-2, tier
  SND0_NOTE, SND0_NOTE
  =-67, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-9, SND0_VOL
  SND0_LEN, SND0_LEN
  =-18, SND0_LEN
clear_geode:
  T, T
  candidate, T
  erase_geode, erase_geode
  erase_geode + 1, erase_geode + 1
  T, erase_geode
  T, erase_geode + 1
erase_geode:
  0, 0
enter_tile:
  dig_target, dig_target
  move_x, player_x
  move_y, player_y

  T, T
  player, player
  candidate, T
  T, player

  ; Pick up any geodes left here by an earlier defeat.
  T, T
  =DROP_OFFSET, T
  player, T
  read_pile, read_pile
  T, read_pile
  ink, ink
read_pile:
  0, ink
  U, U
  ink, U, refresh_recharge
  ink, geodes
  empty_pile, empty_pile
  empty_pile + 1, empty_pile + 1
  T, empty_pile
  T, empty_pile + 1
empty_pile:
  0, 0
  SND0_NOTE, SND0_NOTE
  =-76, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-9, SND0_VOL
  SND0_LEN, SND0_LEN
  =-16, SND0_LEN

refresh_recharge:
  recharge, recharge
  =-108, recharge
  T, T
  =-9, T
  geodes, T, fast_recharge
  =3, T, medium_recharge
  =3, T, mild_recharge
  Z, Z, enter_arena
fast_recharge:
  =14, recharge
medium_recharge:
  =14, recharge
mild_recharge:
  =14, recharge
enter_arena:
  T, T
  =-48, T
  player_y, T, check_arena
  Z, Z, before_patrols
check_arena:
  =0, arena_entered, first_entry
  Z, Z, before_patrols
first_entry:
  =-1, arena_entered
  Z, Z, before_patrols

; Check contact both before and after movement so crossing paths still counts.
before_patrols:
  contact_return + 2, contact_return + 2
  =-(crawl_tick), contact_return + 2
  Z, Z, contact
after_patrols:
  contact_return + 2, contact_return + 2
  =-(draw), contact_return + 2
  Z, Z, contact
contact:
crawler_contact:
  T, T
  U, U
  player, U
  U, T
  crawler, T, match_crawler
  Z, Z, burrower_contact
match_crawler:
  =-1, T, burrower_contact
  =0, flash, caught
  crawler, crawler
  =-(board + 173), crawler
  crawler_step, crawler_step
  =-1, crawler_step
  SND1_NOTE, SND1_NOTE
  =-47, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-7, SND1_VOL
  SND1_LEN, SND1_LEN
  =-8, SND1_LEN
burrower_contact:
  T, T
  U, U
  player, U
  U, T
  burrower, T, match_burrower
  Z, Z, hunter_contact
match_burrower:
  =-1, T, hunter_contact
  =0, flash, caught
  burrower, burrower
  =-(board + 492), burrower
  burrower_step, burrower_step
  =-16, burrower_step
  SND1_NOTE, SND1_NOTE
  =-47, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-7, SND1_VOL
  SND1_LEN, SND1_LEN
  =-8, SND1_LEN
hunter_contact:
  T, T
  U, U
  player, U
  U, T
  hunter, T, match_hunter
  Z, Z, arena_contact
match_hunter:
  =-1, T, arena_contact
  =0, flash, caught
  hunter, hunter
  =-(board + 653), hunter
  hunter_step, hunter_step
  =-1, hunter_step
  SND1_NOTE, SND1_NOTE
  =-47, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-7, SND1_VOL
  SND1_LEN, SND1_LEN
  =-8, SND1_LEN
arena_contact:
  =0, arena_entered, contact_return
  T, T
  =-48, T
  player_y, T, boss_contact
  Z, Z, contact_return
boss_contact:
  =0, boss_hp, contact_return
  T, T
  U, U
  player, U
  U, T
  boss, T, boss_body_start
  =1, T, boss_body_start
  =15, T, boss_body_start
  =1, T, boss_body_start
  Z, Z, ember_contact
boss_body_start:
  =-1, T, ember_contact
  =0, flash, caught
ember_contact:
  =0, hazard, contact_return
  =0, warning, check_ember
  Z, Z, contact_return
check_ember:
  T, T
  U, U
  player, U
  U, T
  hazard, T, match_ember
  Z, Z, contact_return
match_ember:
  =-1, T, contact_return
  Z, Z, caught
contact_return:
  Z, Z, draw
; Patrols start slow near the surface. The basalt hunter tracks your column.
crawl_tick:
  =1, crawler_wait, step_crawler
  Z, Z, burrow_tick
step_crawler:
  crawler_wait, crawler_wait
  =-19, crawler_wait
  crawler_step, crawler
  T, T
  =-(board + 173), T
  crawler, T, turn_crawler_back
  T, T
  =-(-(board + 162)), T
  U, U
  crawler, U
  U, T
  Z, T, turn_crawler_forward
  Z, Z, burrow_tick
turn_crawler_back:
  crawler_step, crawler_step
  =-1, crawler_step
  Z, Z, burrow_tick
turn_crawler_forward:
  crawler_step, crawler_step
  =1, crawler_step
  Z, Z, burrow_tick
burrow_tick:
  =1, burrower_wait, step_burrower
  Z, Z, hunt_tick
step_burrower:
  burrower_wait, burrower_wait
  =-12, burrower_wait
  burrower_step, burrower
  T, T
  =-(board + 492), T
  burrower, T, turn_burrower_back
  T, T
  =-(-(board + 348)), T
  U, U
  burrower, U
  U, T
  Z, T, turn_burrower_forward
  Z, Z, hunt_tick
turn_burrower_back:
  burrower_step, burrower_step
  =-16, burrower_step
  Z, Z, hunt_tick
turn_burrower_forward:
  burrower_step, burrower_step
  =16, burrower_step
  Z, Z, hunt_tick
hunt_tick:
  T, T
  =-33, T
  player_y, T, hunter_active
  Z, Z, after_patrols
hunter_active:
  =1, hunter_wait, step_hunter
  Z, Z, arena_tick
step_hunter:
  hunter_wait, hunter_wait
  =-7, hunter_wait
  ; Compare X against the miner without leaving the creature's lane.
  T, T
  =-(board + 640), T
  U, U
  player_x, U
  U, T
  hunter, T, hunter_try_left
  T, T
  =-(board + 653), T
  hunter, T, arena_tick
  =-1, hunter
  hunter_step, hunter_step
  =1, hunter_step
  Z, Z, arena_tick
hunter_try_left:
  =-1, T, hunter_left
  Z, Z, arena_tick
hunter_left:
  T, T
  =-(-(board + 642)), T
  U, U
  hunter, U
  U, T
  Z, T, arena_tick
  =1, hunter
  hunter_step, hunter_step
  =-1, hunter_step
  Z, Z, arena_tick
; The boss can take only one hit per flash and moves faster on each hit.
arena_tick:
  T, T
  =-48, T
  player_y, T, boss_tick
  Z, Z, after_patrols
boss_tick:
  =1, boss_wait, step_boss
  Z, Z, boss_pulse
step_boss:
  boss_wait, boss_wait
  =-5, boss_wait
  U, U
  boss_hp, U
  U, boss_wait
  U, boss_wait
  U, boss_wait
  ; Compare X against the miner without leaving the creature’s lane.
  T, T
  =-(board + 832), T
  U, U
  player_x, U
  U, T
  boss, T, boss_try_left
  T, T
  =-(board + 844), T
  boss, T, boss_pulse
  =-1, boss
  boss_step, boss_step
  =1, boss_step
  Z, Z, boss_pulse
boss_try_left:
  =-1, T, boss_left
  Z, Z, boss_pulse
boss_left:
  T, T
  =-(-(board + 834)), T
  U, U
  boss, U
  U, T
  Z, T, boss_pulse
  =1, boss
  boss_step, boss_step
  =-1, boss_step
  Z, Z, boss_pulse
boss_pulse:
  =0, flash, cave_hazard
  =0, boss_hit, boss_range
  Z, Z, cave_hazard
boss_range:
  T, T
  =-49, T
  player_y, T, boss_horizontal
  Z, Z, cave_hazard
boss_horizontal:
  T, T
  =-(board + 832), T
  U, U
  player_x, U
  U, T
  boss, T
  =4, T, boss_range_left
  Z, Z, cave_hazard
boss_range_left:
  =-9, T, cave_hazard
  boss_hit, boss_hit
  =-1, boss_hit
  =1, boss_hp, victorious
  SND1_NOTE, SND1_NOTE
  =-31, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-10, SND1_VOL
  SND1_LEN, SND1_LEN
  =-12, SND1_LEN
  Z, Z, cave_hazard
victorious:
  mode, mode
  =-2, mode
  hazard, hazard
  SND0_NOTE, SND0_NOTE
  =-72, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-11, SND0_VOL
  SND0_LEN, SND0_LEN
  =-26, SND0_LEN
  SND1_NOTE, SND1_NOTE
  =-79, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-8, SND1_VOL
  SND1_LEN, SND1_LEN
  =-30, SND1_LEN
  Z, Z, draw
; A warning marks the target column before a hot ember falls.
cave_hazard:
  =0, hazard, wait_attack
  =0, warning, fall
  =1, warning, drop_start
  Z, Z, after_patrols
drop_start:
  SND2_NOTE, SND2_NOTE
  =-31, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-7, SND2_VOL
  SND2_LEN, SND2_LEN
  =-8, SND2_LEN
  Z, Z, after_patrols
fall:
  =1, fall_wait, fall_step
  Z, Z, after_patrols
fall_step:
  fall_wait, fall_wait
  =-4, fall_wait
  =-16, hazard
  =-1, hazard_y
  T, T
  =-55, T
  hazard_y, T, clear_hazard
  Z, Z, after_patrols
clear_hazard:
  hazard, hazard
  Z, Z, after_patrols
wait_attack:
  =1, attack_wait, warn_column
  Z, Z, after_patrols
warn_column:
  attack_wait, attack_wait
  =-26, attack_wait
  U, U
  boss_hp, U
  U, attack_wait
  U, attack_wait
  U, attack_wait
  U, attack_wait
  U, attack_wait
  hazard, hazard
  =-(board + 768), hazard
  U, U
  player_x, U
  U, hazard
  hazard_y, hazard_y
  =-48, hazard_y
  warning, warning
  =-14, warning
  fall_wait, fall_wait
  =-4, fall_wait
  SND2_NOTE, SND2_NOTE
  =-52, SND2_NOTE
  SND2_VOL, SND2_VOL
  =-6, SND2_VOL
  SND2_LEN, SND2_LEN
  =-8, SND2_LEN
  Z, Z, after_patrols
caught:
  mode, mode
  =-1, mode
  SND1_NOTE, SND1_NOTE
  =-22, SND1_NOTE
  SND1_VOL, SND1_VOL
  =-12, SND1_VOL
  SND1_LEN, SND1_LEN
  =-23, SND1_LEN
  =0, geodes, draw
  ; Drop at the current tile. A failed step into lava leaves the pile on safe ground.
  T, T
  =DROP_OFFSET, T
  player, T
  add_to_pile + 1, add_to_pile + 1
  T, add_to_pile + 1
  ink, ink
  geodes, ink
add_to_pile:
  ink, 0
  geodes, geodes
  recharge, recharge
  =-108, recharge
  Z, Z, draw

; The camera follows six tiles above the miner and stops at either end.
draw:
  camera_y, camera_y
  T, T
  =-6, T
  player_y, T, follow_camera
  Z, Z, begin_render
follow_camera:
  T, camera_y
  T, T
  =-(ROWS - VIEW), T
  camera_y, T, clamp_camera
  Z, Z, begin_render
clamp_camera:
  camera_y, camera_y
  =-(ROWS - VIEW), camera_y
begin_render:
  T, T
  =-(-board), T
  camera_y, T
  camera_y, T
  camera_y, T
  camera_y, T
  camera_y, T
  camera_y, T
  camera_y, T
  camera_y, T
  camera_y, T
  camera_y, T
  camera_y, T
  camera_y, T
  camera_y, T
  camera_y, T
  camera_y, T
  camera_y, T
  tile, tile
  T, tile
  screen, screen
  =-(VRAM + 96), screen
  tiles_left, tiles_left
  =-(VIEW_TILES), tiles_left
  row_left, row_left
  =-(COLS), row_left
draw_tile:
  U, U
  tile, U
  T, T
  U, T
  player, T, sprite_player
  Z, Z, draw_crawler
sprite_player:
  =-1, T, draw_crawler
  =0, mode, miner_charge
  T, T
  =-2, T
  mode, T, miner_charge
  tile_id, tile_id
  =-(CAUGHT_MINER), tile_id
  Z, Z, select_pattern
miner_charge:
  =0, flash, miner_plain
  tile_id, tile_id
  =-(LIT_MINER), tile_id
  Z, Z, select_pattern
miner_plain:
  tile_id, tile_id
  =-(MINER), tile_id
  Z, Z, select_pattern
draw_crawler:
  T, T
  U, T
  crawler, T, sprite_crawler
  Z, Z, draw_burrower
sprite_crawler:
  =-1, T, draw_burrower
  =0, crawler_step, crawler_other_way
  tile_id, tile_id
  =-(CRAWLER_LEFT), tile_id
  Z, Z, select_pattern
crawler_other_way:
  tile_id, tile_id
  =-(CRAWLER_RIGHT), tile_id
  Z, Z, select_pattern
draw_burrower:
  T, T
  U, T
  burrower, T, sprite_burrower
  Z, Z, draw_hunter
sprite_burrower:
  =-1, T, draw_hunter
  =0, burrower_step, burrower_other_way
  tile_id, tile_id
  =-(BURROWER_UP), tile_id
  Z, Z, select_pattern
burrower_other_way:
  tile_id, tile_id
  =-(BURROWER_DOWN), tile_id
  Z, Z, select_pattern
draw_hunter:
  T, T
  U, T
  hunter, T, sprite_hunter
  Z, Z, draw_hazard
sprite_hunter:
  =-1, T, draw_hazard
  =0, hunter_step, hunter_other_way
  tile_id, tile_id
  =-(HUNTER_LEFT), tile_id
  Z, Z, select_pattern
hunter_other_way:
  tile_id, tile_id
  =-(HUNTER_RIGHT), tile_id
  Z, Z, select_pattern
draw_hazard:
  T, T
  U, T
  hazard, T, sprite_hazard
  Z, Z, draw_boss
sprite_hazard:
  =-1, T, draw_boss
  =0, warning, draw_ember
  tile_id, tile_id
  =-(WARNING_TILE), tile_id
  Z, Z, select_pattern
draw_ember:
  tile_id, tile_id
  =-(EMBER_TILE), tile_id
  Z, Z, select_pattern
draw_boss:
  =0, arena_entered, draw_ground
  =0, boss_hp, draw_ground
  T, T
  U, T
  boss, T, boss_top_left
  =1, T, boss_top_right
  =15, T, boss_bottom_left
  =1, T, boss_bottom_right
  Z, Z, draw_ground
boss_top_left:
  =-1, T, draw_ground
  tile_id, tile_id
  =-(BOSS_LEFT + 0), tile_id
  Z, Z, boss_orientation
boss_top_right:
  =-1, T, draw_ground
  tile_id, tile_id
  =-(BOSS_LEFT + 1), tile_id
  Z, Z, boss_orientation
boss_bottom_left:
  =-1, T, draw_ground
  tile_id, tile_id
  =-(BOSS_LEFT + 2), tile_id
  Z, Z, boss_orientation
boss_bottom_right:
  =-1, T, draw_ground
  tile_id, tile_id
  =-(BOSS_LEFT + 3), tile_id
  Z, Z, boss_orientation
boss_orientation:
  =0, boss_step, boss_face_right
  Z, Z, select_pattern
boss_face_right:
  =-4, tile_id
  Z, Z, select_pattern
draw_ground:
  T, T
  =DROP_OFFSET, T
  tile, T
  read_pile_pixel, read_pile_pixel
  T, read_pile_pixel
  ink, ink
read_pile_pixel:
  0, ink
  =-1, ink, draw_geode_pile
  read_tile, read_tile
  ink, ink
  tile_id, tile_id
  U, read_tile
read_tile:
  0, ink
  ink, tile_id
  ; Draw a grassy edge on the first row of clay.
  T, T
  =-1, T
  tile_id, T, surface_check
  Z, Z, select_pattern
surface_check:
  =-1, T, select_pattern
  T, T
  =-(board + 5 * COLS), T
  tile, T, select_pattern
  =16, T, surface_grass
  Z, Z, select_pattern
surface_grass:
  tile_id, tile_id
  =-GRASS_TILE, tile_id
  Z, Z, select_pattern
draw_geode_pile:
  tile_id, tile_id
  =-GEODE_PILE, tile_id
  ; Tile patterns are four palette entries in raster order.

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

; HUD: collected geodes, current drill, boss health and lantern readiness.
hud:
  clear_pip, clear_pip
  =-(VRAM + 1), clear_pip
  clear_pip + 1, clear_pip + 1
  =-(VRAM + 1), clear_pip + 1
  paint_pip + 1, paint_pip + 1
  =-(VRAM + 1), paint_pip + 1
  pips, pips
  =-9, pips
  T, T
  filled, filled
  geodes, T
  T, filled
  lit_ink, lit_ink
  =14, lit_ink
  bar_return + 2, bar_return + 2
  =-(hud_drill), bar_return + 2
  Z, Z, hud_pip
hud_drill:
  clear_pip, clear_pip
  =-(VRAM + 13), clear_pip
  clear_pip + 1, clear_pip + 1
  =-(VRAM + 13), clear_pip + 1
  paint_pip + 1, paint_pip + 1
  =-(VRAM + 13), paint_pip + 1
  pips, pips
  =-3, pips
  T, T
  filled, filled
  tier, T
  T, filled
  lit_ink, lit_ink
  =12, lit_ink
  bar_return + 2, bar_return + 2
  =-(hud_boss_check), bar_return + 2
  Z, Z, hud_pip
hud_boss_check:
  =0, arena_entered, hide_boss
hud_boss:
  clear_pip, clear_pip
  =-(VRAM + 22), clear_pip
  clear_pip + 1, clear_pip + 1
  =-(VRAM + 22), clear_pip + 1
  paint_pip + 1, paint_pip + 1
  =-(VRAM + 22), paint_pip + 1
  pips, pips
  =-3, pips
  T, T
  filled, filled
  boss_hp, T
  T, filled
  lit_ink, lit_ink
  =8, lit_ink
  bar_return + 2, bar_return + 2
  =-(hud_status), bar_return + 2
  Z, Z, hud_pip
hud_pip:
  ink, ink
  =5, ink
  =1, filled, last_pip_color
  Z, Z, lit_pip
last_pip_color:
  =-1, filled, clear_pip
  =1, filled
lit_pip:
  T, T
  ink, ink
  lit_ink, T
  T, ink
clear_pip:
  0, 0
paint_pip:
  ink, 0
  =-1, clear_pip
  =-1, clear_pip + 1
  =-1, paint_pip + 1
  =1, pips, bar_return
  Z, Z, hud_pip
bar_return:
  Z, Z, hud_status
hide_boss:
  VRAM + 22, VRAM + 22
  VRAM + 23, VRAM + 23
  VRAM + 24, VRAM + 24
hud_status:
  VRAM + 30, VRAM + 30
  =0, mode, show_charge
  T, T
  =-2, T
  mode, T, victory_lamp
  =-8, VRAM + 30
  Z, Z, end_frame
victory_lamp:
  =1, victory_wait, reset_lamp
  Z, Z, pulse_lamp
reset_lamp:
  victory_wait, victory_wait
  =-24, victory_wait
pulse_lamp:
  T, T
  =-12, T
  victory_wait, T, gold_lamp
  =-11, VRAM + 30
  Z, Z, end_frame
gold_lamp:
  =-10, VRAM + 30
  Z, Z, end_frame
show_charge:
  =0, cooldown, gold_lamp
  =-5, VRAM + 30
end_frame:
  =1, SYNC_VBLANK, frame
; Tile art, in 2 x 2 pixel patterns. The boss occupies four adjacent tiles.
patterns:
  .word 1, 1, 1, 1    ; tunnel
  .word 4, 4, 4, 2    ; clay
  .word 4, 9, 2, 4    ; sandstone
  .word 5, 1, 5, 5    ; basalt
  .word 14, 7, 13, 14 ; geode
  .word 12, 12, 12, 12 ; sky
  .word 5, 5, 1, 5    ; bedrock
  .word 9, 10, 8, 9   ; lava
  .word 10, 7, 2, 2   ; miner with plum boots
  .word 7, 7, 10, 10  ; lantern flash
  .word 8, 8, 4, 8    ; defeated miner
  .word 7, 2, 2, 2    ; crawler left
  .word 2, 7, 2, 2    ; crawler right
  .word 7, 7, 6, 6    ; burrower up
  .word 6, 6, 7, 7    ; burrower down
  .word 7, 13, 12, 13 ; hunter left
  .word 13, 7, 13, 12 ; hunter right
  .word 0, 8, 7, 8    ; boss left: top left
  .word 8, 0, 8, 9    ; boss left: top right
  .word 9, 8, 0, 8    ; boss left: bottom left
  .word 8, 9, 8, 0    ; boss left: bottom right
  .word 0, 8, 9, 8    ; boss right: top left
  .word 8, 0, 8, 7    ; boss right: top right
  .word 9, 8, 0, 8    ; boss right: bottom left
  .word 8, 9, 8, 0    ; boss right: bottom right
  .word 14, 1, 1, 14  ; ember warning
  .word 1, 9, 10, 8   ; falling ember
  .word 11, 3, 4, 4   ; grassy lip
  .word 14, 10, 10, 14 ; dropped geodes
pixel_steps: .word -1, -31, -1
; Tile IDs: . tunnel, c clay, s sandstone, b basalt, * geode, space sky,
; # bedrock, ~ lava. Row 47 narrows to the entrance of the final cave.
terrain:

  .word 6, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 6  ;  0 #              #
  .word 6, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 6  ;  1 #              #
  .word 6, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 6  ;  2 #              #
  .word 6, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 5, 6  ;  3 #              #
  .word 6, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 6  ;  4 #cccccccccccccc#
  .word 6, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 6  ;  5 #cc.ccccccccccc#
  .word 6, 0, 1, 1, 1, 4, 1, 1, 1, 1, 1, 1, 1, 1, 0, 6  ;  6 #.ccc*cccccccc.#
  .word 6, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 6  ;  7 #ccccccccccc.cc#
  .word 6, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 4, 1, 1, 1, 6  ;  8 #ccccccccc.*ccc#
  .word 6, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 6  ;  9 #ccccccc.cccccc#
  .word 6, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 6  ; 10 #c............c#
  .word 6, 1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 6  ; 11 #ccc.cccccccccc#
  .word 6, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 6  ; 12 #c.cccccccccccc#
  .word 6, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 6  ; 13 #cccccccccccc.c#
  .word 6, 1, 1, 1, 1, 1, 1, 4, 1, 1, 1, 0, 1, 1, 1, 6  ; 14 #cccccc*ccc.ccc#
  .word 6, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 6  ; 15 #cccccccc.ccccc#
  .word 6, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 6  ; 16 #cccccc.ccccccc#
  .word 6, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 6  ; 17 #cccc.ccccccccc#
  .word 6, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 2, 6  ; 18 #ssssssssssssss#
  .word 6, 2, 1, 2, 2, 2, 1, 2, 2, 2, 2, 2, 2, 1, 2, 6  ; 19 #scssscsssssscs#
  .word 6, 2, 2, 2, 2, 1, 2, 2, 2, 1, 2, 2, 2, 2, 2, 6  ; 20 #sssscssscsssss#
  .word 6, 1, 2, 2, 2, 2, 4, 2, 1, 2, 2, 2, 0, 2, 2, 6  ; 21 #cssss*scsss.ss#
  .word 6, 2, 2, 2, 1, 2, 2, 2, 2, 2, 2, 1, 0, 2, 2, 6  ; 22 #ssscssssssc.ss#
  .word 6, 2, 2, 1, 2, 2, 2, 1, 2, 2, 2, 2, 0, 2, 1, 6  ; 23 #sscssscssss.sc#
  .word 6, 2, 2, 2, 2, 2, 1, 2, 2, 2, 1, 2, 0, 2, 2, 6  ; 24 #ssssscssscs.ss#
  .word 6, 2, 1, 2, 2, 2, 2, 2, 2, 1, 2, 2, 0, 1, 2, 6  ; 25 #scsssssscss.cs#
  .word 6, 1, 2, 2, 2, 1, 2, 2, 2, 2, 2, 2, 0, 2, 2, 6  ; 26 #cssscssssss.ss#
  .word 6, 2, 2, 4, 1, 2, 2, 2, 1, 2, 2, 2, 0, 2, 2, 6  ; 27 #ss*cssscsss.ss#
  .word 6, 2, 2, 2, 2, 2, 2, 1, 2, 2, 2, 1, 0, 2, 2, 6  ; 28 #sssssscsssc.ss#
  .word 6, 2, 2, 1, 2, 2, 2, 2, 2, 2, 1, 2, 0, 2, 1, 6  ; 29 #sscsssssscs.sc#
  .word 6, 2, 1, 2, 2, 2, 1, 2, 2, 4, 2, 2, 0, 1, 2, 6  ; 30 #scssscss*ss.cs#
  .word 6, 2, 2, 2, 2, 1, 2, 2, 2, 1, 2, 2, 2, 2, 2, 6  ; 31 #sssscssscsssss#
  .word 6, 1, 2, 2, 2, 2, 2, 2, 1, 2, 2, 2, 1, 2, 2, 6  ; 32 #csssssscssscss#
  .word 6, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3, 6  ; 33 #bbbbbbbbbbbbbb#
  .word 6, 3, 3, 2, 3, 3, 3, 2, 3, 3, 3, 3, 3, 3, 2, 6  ; 34 #bbsbbbsbbbbbbs#
  .word 6, 3, 3, 3, 4, 3, 2, 3, 3, 3, 2, 3, 3, 3, 3, 6  ; 35 #bbb*bsbbbsbbbb#
  .word 6, 3, 2, 3, 3, 3, 3, 3, 3, 2, 3, 3, 3, 2, 3, 6  ; 36 #bsbbbbbbsbbbsb#
  .word 6, 2, 3, 3, 3, 2, 3, 3, 3, 3, 3, 3, 2, 3, 3, 6  ; 37 #sbbbsbbbbbbsbb#
  .word 6, 3, 3, 3, 2, 7, 7, 7, 2, 3, 3, 3, 3, 3, 3, 6  ; 38 #bbbs~~~sbbbbbb#
  .word 6, 3, 3, 3, 3, 3, 7, 2, 3, 3, 3, 2, 3, 3, 3, 6  ; 39 #bbbbb~sbbbsbbb#
  .word 6, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 6  ; 40 #b............s#
  .word 6, 3, 2, 3, 3, 3, 2, 3, 3, 4, 3, 3, 3, 2, 3, 6  ; 41 #bsbbbsbb*bbbsb#
  .word 6, 3, 3, 3, 3, 2, 3, 3, 3, 2, 3, 3, 3, 3, 3, 6  ; 42 #bbbbsbbbsbbbbb#
  .word 6, 2, 3, 3, 3, 3, 3, 3, 2, 3, 7, 7, 7, 3, 3, 6  ; 43 #sbbbbbbsb~~~bb#
  .word 6, 3, 3, 3, 2, 3, 3, 3, 3, 3, 3, 7, 3, 3, 3, 6  ; 44 #bbbsbbbbbb~bbb#
  .word 6, 3, 3, 2, 7, 7, 3, 2, 3, 3, 3, 3, 4, 3, 2, 6  ; 45 #bbs~~bsbbbb*bs#
  .word 6, 3, 3, 3, 3, 3, 2, 3, 3, 3, 2, 3, 3, 3, 3, 6  ; 46 #bbbbbsbbbsbbbb#
  .word 6, 6, 6, 6, 6, 6, 6, 6, 0, 6, 6, 6, 6, 6, 6, 6  ; 47 ########.#######
  .word 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6  ; 48 #..............#
  .word 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6  ; 49 #..............#
  .word 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6  ; 50 #..............#
  .word 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6  ; 51 #..............#
  .word 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6  ; 52 #..............#
  .word 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6  ; 53 #..............#
  .word 6, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 6  ; 54 #..............#
  .word 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 6  ; 55 ################

; Working state and the mutable copy of the terrain.
Z: .word 0
T: .word 0
U: .word 0
mode: .word 0
geodes: .word 0
geodes_dug: .word 0
arena_entered: .word 0
victory_wait: .word 0
tier: .word 0
recharge: .word 0
remaining: .word 0
crawler: .word 0
crawler_step: .word 0
burrower: .word 0
burrower_step: .word 0
hunter: .word 0
hunter_step: .word 0
boss: .word 0
boss_step: .word 0
boss_hp: .word 0
crawler_wait: .word 0
burrower_wait: .word 0
hunter_wait: .word 0
boss_wait: .word 0
attack_wait: .word 0
hazard: .word 0
hazard_y: .word 0
warning: .word 0
fall_wait: .word 0
flash: .word 0
boss_hit: .word 0
cooldown: .word 0
dig_target: .word 0
player_wait: .word 0
player: .word 0
player_x: .word 0
player_y: .word 0
action_prev: .word 0
move_x: .word 0
move_y: .word 0
candidate: .word 0
ground: .word 0
hits: .word 0
camera_y: .word 0
tile: .word 0
screen: .word 0
tiles_left: .word 0
row_left: .word 0
ink: .word 0
tile_id: .word 0
pixel: .word 0
pixel_count: .word 0
pips: .word 0
lit_ink: .word 0
filled: .word 0
board: .fill TILES, 0
drops: .fill TILES, 0
