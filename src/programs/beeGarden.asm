; @title: Bee Garden
; @icon: 0E0-EAE-030
; @desc: Move a bee with the arrows and collect flowers. A first lesson in input, drawing, sound and random numbers.
; BEE GARDEN
;
; Try the arrow keys or WASD. The yellow pixel is you. Fly into the pink
; flower to hear a note and light up a green score pixel at the top.
;
; SUBLEQ gives us one instruction:
;   A, B          Subtract the value at A from the value at B. Keep it in B.
;   A, B, label   Do the same, then jump to the label if B is zero or less.
; `=1` means "use the number 1" as the value to subtract.
; So `=1, x` takes 1 away, and `=-1, x` adds 1.
; `zero, zero, label` always jumps because subtracting a value from itself
; gives zero. Read the sections below in order, then try changing a value.
; A label such as `start:` names the line that follows it.

.const BEE = 10
.const FLOWER = 14
.const BEE_START = VRAM + 16 * 32 + 15
.const FLOWER_EAST = VRAM + 16 * 32 + 20
.const FLOWER_NORTHEAST = VRAM + 10 * 32 + 20
.const FLOWER_NORTHWEST = VRAM + 10 * 32 + 10
.const FLOWER_SOUTH = VRAM + 22 * 32 + 10

start:
  =-BEE, BEE_START            ; starting on a black pixel, add the bee's color
  zero, zero, plant_flower

; 1. INPUT: the machine puts 1 in IN_LEFT while Left is held, 0 otherwise.
frame:
  =1, wait, read_keys
  zero, zero, next_frame
read_keys:
  wait, wait
  check, check
  =-1, check
  IN_LEFT, check, go_left      ; 1 - IN_LEFT is zero if Left is held
  IN_RIGHT, check, go_right    ; if Left was idle, check is still 1
  IN_UP, check, go_up
  IN_DOWN, check, go_down
  zero, zero, next_frame

; Keep the bee inside the screen and leave row 0 free for the score.
; One step sideways changes the pixel address by 1. One row changes it by 32.
go_left:
  check, check
  negative, negative
  x, negative
  negative, check
  =0, check, next_frame        ; already at column 0?
  =1, x
  =1, bee_pixel
  zero, zero, move_bee
go_right:
  check, check
  =-31, check
  x, check, next_frame         ; 31 - x <= 0 means the right edge
  =-1, x
  =-1, bee_pixel
  zero, zero, move_bee
go_up:
  check, check
  negative, negative
  y, negative
  negative, check
  =1, check, next_frame        ; row 1 is the first row we can use
  =1, y
  =32, bee_pixel
  zero, zero, move_bee
go_down:
  check, check
  =-31, check
  y, check, next_frame
  =-1, y
  =-32, bee_pixel

move_bee:
  =-4, wait                   ; wait four frames between steps
erase_old:
  =BEE, BEE_START             ; subtract the bee's color to leave black

; 2. DRAWING: the screen is 32 pixels wide. VRAM is its first pixel.
; The address of a pixel is VRAM + row * 32 + column.
; A pixel stores a color number. Try changing BEE from 10 (yellow) to 12 (blue).
draw_bee:
  erase_old + 1, erase_old + 1
  read_pixel, read_pixel
  paint_bee + 1, paint_bee + 1
  negative, negative
  bee_pixel, negative
  ; An instruction is stored as numbers in memory. "+ 1" is its second number.
  ; Put the bee's address into the instructions that erase, read and paint it.
  negative, erase_old + 1
  negative, read_pixel
  negative, paint_bee + 1

  check, check
read_pixel:
  0, check                    ; check = minus the old color
  difference, difference
  check, difference
  =BEE, difference             ; difference = old color - new color
paint_bee:
  difference, 0                ; old color - difference leaves the bee's color
  =-1, check, collect          ; the flower is the only nonempty pixel we can enter
  zero, zero, next_frame

collect:
  check, check
  =-32, check
  score, check, chime          ; when the score row is full, leave it lit
score_pixel:
  =-11, VRAM                   ; light a green pixel in row 0
  =-1, score_pixel + 1         ; next time, draw one pixel to the right
  =-1, score

; 3. SOUND: write a note, a volume and a duration to sound channel 0.
; Clear each setting by subtracting it from itself, then add its new value.
; Try a different note, or make it last longer by changing 8 to 16.
chime:
  SND0_NOTE, SND0_NOTE
  =-41, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-8, SND0_VOL                ; volume goes from 0 (silent) to 15 (loud)
  SND0_LEN, SND0_LEN
  =-8, SND0_LEN                ; duration in frames

; 4. RANDOM: every read of IN_RANDOM gives a new number from 0 to 32767.
; Take one sample and split the range into four equal groups of 8192.
; Adding 8192 to the negative sample tests whether it reaches each cutoff.
plant_flower:
  check, check
  IN_RANDOM, check             ; check = 0 - random number
  =-8192, check, next_group     ; jump if 8192 - random <= 0
  zero, zero, plant_east
next_group:
  =-8192, check, last_group     ; now test 16384 - random
  zero, zero, plant_northeast
last_group:
  =-8192, check, plant_south    ; now test 24576 - random
  zero, zero, plant_northwest

; Black is 0. If a spot already has the yellow bee, try a new sample.
plant_east:
  check, check
  =-1, check
  FLOWER_EAST, check, plant_flower
  =-FLOWER, FLOWER_EAST
  zero, zero, next_frame
plant_northeast:
  check, check
  =-1, check
  FLOWER_NORTHEAST, check, plant_flower
  =-FLOWER, FLOWER_NORTHEAST
  zero, zero, next_frame
plant_northwest:
  check, check
  =-1, check
  FLOWER_NORTHWEST, check, plant_flower
  =-FLOWER, FLOWER_NORTHWEST
  zero, zero, next_frame
plant_south:
  check, check
  =-1, check
  FLOWER_SOUTH, check, plant_flower
  =-FLOWER, FLOWER_SOUTH

next_frame:
  =1, SYNC_VBLANK, frame       ; show the screen and wait for the next frame

; Starting values. ".word" reserves one memory slot for each number.
zero:       .word 0
check:      .word 0
negative:   .word 0
difference: .word 0
wait:       .word 0
score:      .word 0
x:          .word 15
y:          .word 16
bee_pixel:  .word BEE_START
