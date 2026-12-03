; @title: Life Lab
; @icon: 0B0-00B-BBB
; @desc: Conway's Game of Life. Left/Right change the seed, Up/Down change the speed, and Space pauses or resumes.
;
; Seeds: Gliders, Pulsar, Diehard, R-pentomino, Glider Gun, Random.
; A magenta cursor marks the seed and cyan pips show speed. The top-right light
; blinks green while running and stays gold while paused. The outer cells stay dead.
; A dead cell is born with exactly three live neighbors. A live cell survives
; with two or three. The whole board is calculated before any cell is replaced.

.const LIVE = 11
.const WIDTH = 30
.const HEIGHT = 27
.const START = VRAM + 3 * 32 + 1
.const SEEDS = 6
.const MAX_SPEED = 5
.const BLINK_HALF = 15

start:
  Z, Z, seed

; The five controls act on a fresh press. A different button also works
; while another key was previously held, so there is no global key latch.
frame:
  T, T
  =-1, T
  IN_ACTION, T, key_action
  IN_LEFT, T, key_left
  IN_RIGHT, T, key_right
  IN_UP, T, key_up
  IN_DOWN, T, key_down
  previous_key, previous_key
  Z, Z, tick
key_action:
  dispatch + 2, dispatch + 2
  =-toggle_pause, dispatch + 2
  Z, Z, accept_key
key_left:
  dispatch + 2, dispatch + 2
  =-select_left, dispatch + 2
  Z, Z, accept_key
key_right:
  dispatch + 2, dispatch + 2
  =-select_right, dispatch + 2
  Z, Z, accept_key
key_up:
  dispatch + 2, dispatch + 2
  =-speed_up, dispatch + 2
  Z, Z, accept_key
key_down:
  dispatch + 2, dispatch + 2
  =-speed_down, dispatch + 2
accept_key:
  U, U
  dispatch + 2, U
  T, T
  U, T
  previous_key, T, maybe_held
  Z, Z, new_key
maybe_held:
  =-1, T, new_key
  Z, Z, tick
new_key:
  previous_key, previous_key
  U, previous_key
dispatch:
  Z, Z, 0

toggle_pause:
  =0, paused, pause
  paused, paused
  blink_wait, blink_wait
  Z, Z, hud
pause:
  =-1, paused
  Z, Z, hud

select_left:
  =1, preset, wrap_left
  Z, Z, seed
wrap_left:
  =-SEEDS, preset
  Z, Z, seed
select_right:
  =-1, preset
  T, T
  =-(SEEDS + 1), T
  preset, T, wrap_right
  Z, Z, seed
wrap_right:
  preset, preset
  =-1, preset
  Z, Z, seed

speed_up:
  T, T
  =-MAX_SPEED, T
  speed, T, hud
  =-1, speed
  Z, Z, change_speed
speed_down:
  T, T
  speed, T
  =-2, T, lower_speed
  Z, Z, hud
lower_speed:
  =1, speed
change_speed:
  wait, wait
  Z, Z, set_delay

; Clear the visible board and use a table of live cell addresses for each seed.
seed:
  generation, generation
  wait, wait
  clear_board, clear_board
  clear_board + 1, clear_board + 1
  =-(VRAM + 3 * 32), clear_board
  =-(VRAM + 3 * 32), clear_board + 1
  count, count
  =-(HEIGHT * 32), count
clear_board:
  0, 0
  =-1, clear_board
  =-1, clear_board + 1
  =1, count, choose_seed
  Z, Z, clear_board
choose_seed:
  T, T
  =-SEEDS, T
  preset, T, random_seed
  T, T
  =(seed_table - 1), T
  preset, T
  seed_index, seed_index
  T, seed_index
  T, T
seed_index:
  0, T
  read_seed, read_seed
  T, read_seed
load_seed_cell:
  T, T
read_seed:
  0, T
  =-1, T, place_seed_cell
  Z, Z, set_delay
place_seed_cell:
  =1, T
  paint_seed + 1, paint_seed + 1
  T, paint_seed + 1
paint_seed:
  =-LIVE, 0
  =-1, read_seed
  Z, Z, load_seed_cell

; A sample below 5400 in the unsigned 15-bit range seeds a live cell.
random_seed:
  random_pixel + 1, random_pixel + 1
  =-START, random_pixel + 1
  rows_left, rows_left
  =-HEIGHT, rows_left
  columns_left, columns_left
  =-WIDTH, columns_left
random_cell:
  T, T
  =-5400, T
  IN_RANDOM, T, advance_random
random_pixel:
  =-LIVE, 0
advance_random:
  =-1, random_pixel + 1
  =1, columns_left, next_random_row
  Z, Z, random_cell
next_random_row:
  =1, rows_left, set_delay
  =-2, random_pixel + 1
  =-WIDTH, columns_left
  Z, Z, random_cell

tick:
  =0, paused, countdown
  Z, Z, sync
countdown:
  =1, wait, next_generation
  Z, Z, sync

; Each neighbor is either 0 or LIVE, so summing the pixel words also counts
; neighbors. The padding is always black, so the edges do not wrap.
next_generation:
  cell, cell
  =-START, cell
  columns_left, columns_left
  =-WIDTH, columns_left
  count, count
  =-(WIDTH * HEIGHT), count
  clear_next, clear_next
  clear_next + 1, clear_next + 1
  born + 1, born + 1
  =-next_board, clear_next
  =-next_board, clear_next + 1
  =-next_board, born + 1
calculate_cell:
  T, T
  cell, T
  =-33, T                     ; negative address of the north-west neighbor
  nw, nw
  T, nw
  =1, T
  n, n
  T, n
  =1, T
  ne, ne
  T, ne
  =30, T
  w, w
  T, w
  =1, T
  current, current
  T, current
  =1, T
  e, e
  T, e
  =30, T
  sw, sw
  T, sw
  =1, T
  s, s
  T, s
  =1, T
  se, se
  T, se

  sum, sum
nw: 0, sum
n:  0, sum
ne: 0, sum
w:  0, sum
e:  0, sum
sw: 0, sum
s:  0, sum
se: 0, sum
clear_next:
  0, 0
  =-(3 * LIVE), sum, three_or_more
  =LIVE, sum, two_neighbors
  Z, Z, next_cell
three_or_more:
  =-1, sum, next_cell         ; four or more remains negative
  Z, Z, born
two_neighbors:
  T, T
  =-1, T
current:
  0, T, born                  ; survive only if the current cell is alive
  Z, Z, next_cell
born:
  =-LIVE, 0
next_cell:
  =-1, cell
  =-1, clear_next
  =-1, clear_next + 1
  =-1, born + 1
  =1, count, publish_board
  =1, columns_left, next_row
  Z, Z, calculate_cell
next_row:
  =-2, cell
  =-WIDTH, columns_left
  Z, Z, calculate_cell

; Publish the finished generation. Nothing above reads from a changing board.
publish_board:
  read_next, read_next
  =-next_board, read_next
  clear_cell, clear_cell
  clear_cell + 1, clear_cell + 1
  show_cell + 1, show_cell + 1
  =-START, clear_cell
  =-START, clear_cell + 1
  =-START, show_cell + 1
  columns_left, columns_left
  =-WIDTH, columns_left
  =-(WIDTH * HEIGHT), count
publish_cell:
  T, T
read_next:
  0, T
clear_cell:
  0, 0
show_cell:
  T, 0
  =-1, read_next
  =-1, clear_cell
  =-1, clear_cell + 1
  =-1, show_cell + 1
  =1, count, published
  =1, columns_left, next_publish_row
  Z, Z, publish_cell
next_publish_row:
  =-2, clear_cell
  =-2, clear_cell + 1
  =-2, show_cell + 1
  =-WIDTH, columns_left
  Z, Z, publish_cell
published:
  =-1, generation
set_delay:
  T, T
  =(speed_table - 1), T
  speed, T
  read_delay, read_delay
  T, read_delay
  T, T
read_delay:
  0, T
  wait, wait
  T, wait

hud:
  T, T
  preset, T
  cursor, cursor
  T, cursor
  filled, filled
  bar_color, bar_color
  =14, bar_color
  bar_address, bar_address
  =-(VRAM + 1), bar_address
  count, count
  =-SEEDS, count
  bar_return + 2, bar_return + 2
  =-speed_bar, bar_return + 2
  Z, Z, draw_bar
speed_bar:
  T, T
  speed, T
  filled, filled
  T, filled
  bar_color, bar_color
  =12, bar_color
  bar_address, bar_address
  =-(VRAM + 14), bar_address
  count, count
  =-MAX_SPEED, count
  bar_return + 2, bar_return + 2
  =-sync, bar_return + 2
  Z, Z, draw_bar
sync:
  VRAM + 30, VRAM + 30
  =0, paused, blink
  =-10, VRAM + 30
  Z, Z, yield_frame
blink:
  =1, blink_wait, restart_blink
  Z, Z, blink_phase
restart_blink:
  blink_wait, blink_wait
  =-(2 * BLINK_HALF), blink_wait
blink_phase:
  T, T
  =-(BLINK_HALF + 1), T
  blink_wait, T, running_light
  =-5, VRAM + 30
  Z, Z, yield_frame
running_light:
  =-11, VRAM + 30
yield_frame:
  =1, SYNC_VBLANK, frame

draw_bar:
  T, T
  bar_address, T
  erase_pip, erase_pip
  erase_pip + 1, erase_pip + 1
  paint_pip + 1, paint_pip + 1
  T, erase_pip
  T, erase_pip + 1
  T, paint_pip + 1
draw_pip:
  ink, ink
  =0, cursor, fill_pip
  =1, cursor, active_pip
  Z, Z, empty_pip
fill_pip:
  =0, filled, empty_pip
  =1, filled
active_pip:
  T, T
  bar_color, T
  T, ink
  Z, Z, erase_pip
empty_pip:
  =5, ink
erase_pip:
  0, 0
paint_pip:
  ink, 0
  =-1, erase_pip
  =-1, erase_pip + 1
  =-1, paint_pip + 1
  =1, count, bar_return
  Z, Z, draw_pip
bar_return:
  Z, Z, 0

speed_table: .word 16, 12, 8, 5, 2
seed_table: .word gliders, pulsar, diehard, rpento, glider_gun
Z: .word 0
T: .word 0
U: .word 0
preset: .word 1
speed: .word 3
paused: .word 0
blink_wait: .word 0
previous_key: .word 0
wait: .word 0
generation: .word 0
cell: .word 0
sum: .word 0
count: .word 0
columns_left: .word 0
rows_left: .word 0
cursor: .word 0
filled: .word 0
bar_color: .word 0
bar_address: .word 0
ink: .word 0
next_board: .fill WIDTH * HEIGHT, 0

; Seed data. Each word is a live pixel address, with 0 as the end marker.
gliders:
  .word VRAM + 166, VRAM + 199, VRAM + 229, VRAM + 230, VRAM + 231, VRAM + 280
  .word VRAM + 311, VRAM + 345, VRAM + 344, VRAM + 343, VRAM + 810, VRAM + 779
  .word VRAM + 745, VRAM + 746, VRAM + 747
  .word 0
pulsar:
  .word VRAM + 394, VRAM + 332, VRAM + 426, VRAM + 333, VRAM + 458, VRAM + 334
  .word VRAM + 586, VRAM + 338, VRAM + 618, VRAM + 339, VRAM + 650, VRAM + 340
  .word VRAM + 399, VRAM + 492, VRAM + 431, VRAM + 493, VRAM + 463, VRAM + 494
  .word VRAM + 591, VRAM + 498, VRAM + 623, VRAM + 499, VRAM + 655, VRAM + 500
  .word VRAM + 401, VRAM + 556, VRAM + 433, VRAM + 557, VRAM + 465, VRAM + 558
  .word VRAM + 593, VRAM + 562, VRAM + 625, VRAM + 563, VRAM + 657, VRAM + 564
  .word VRAM + 406, VRAM + 716, VRAM + 438, VRAM + 717, VRAM + 470, VRAM + 718
  .word VRAM + 598, VRAM + 722, VRAM + 630, VRAM + 723, VRAM + 662, VRAM + 724
  .word 0
diehard:
  .word VRAM + 497, VRAM + 523, VRAM + 524, VRAM + 556, VRAM + 560, VRAM + 561
  .word VRAM + 562
  .word 0
rpento:
  .word VRAM + 463, VRAM + 464, VRAM + 494, VRAM + 495, VRAM + 527
  .word 0
; cvojan and vivi's compact period-24 gun, with a fishhook at the exit.
; https://conwaylife.com/forums/viewtopic.php?p=151297
glider_gun:
  .word VRAM + 105, VRAM + 106, VRAM + 138, VRAM + 170, VRAM + 172, VRAM + 203
  .word VRAM + 204, VRAM + 279, VRAM + 309, VRAM + 312, VRAM + 341, VRAM + 344
  .word VRAM + 374, VRAM + 394, VRAM + 395, VRAM + 427, VRAM + 459, VRAM + 461
  .word VRAM + 492, VRAM + 493, VRAM + 561, VRAM + 562, VRAM + 563, VRAM + 592
  .word VRAM + 596, VRAM + 623, VRAM + 629, VRAM + 650, VRAM + 651, VRAM + 655
  .word VRAM + 661, VRAM + 682, VRAM + 685, VRAM + 687, VRAM + 693, VRAM + 720
  .word VRAM + 753, VRAM + 757, VRAM + 778, VRAM + 780, VRAM + 781, VRAM + 789
  .word VRAM + 805, VRAM + 806, VRAM + 809, VRAM + 811, VRAM + 820, VRAM + 837
  .word VRAM + 842, VRAM + 853, VRAM + 854, VRAM + 855, VRAM + 873, VRAM + 887
  .word VRAM + 902, VRAM + 905
  .word 0
