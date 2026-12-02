; @title: Gravity Lab
; @icon: 090-0C0-0B0
; @desc: Three balls, one gravity setting. Arrows steer sideways or adjust gravity. Space replays the drop.
;
; Orange, cyan and lime keep 1/4, 1/2 and 3/4 of their downward speed on impact.
; Up decreases gravity. Down increases it. Four pips show the setting.
; Positions are measured in sixteenths of a pixel, and time in display frames.
; We apply acceleration to velocity, then velocity to position each frame.

.const UNIT = 16
.const X_MIN = UNIT
.const X_MAX = 8 * UNIT
.const CEILING = 3 * UNIT
.const FLOOR = 28 * UNIT
.const RELEASE_Y = 5 * UNIT
.const VISIBLE_BOUNCE = 12
.const FIRST_BALL = VRAM + 5 * 32 + 4

start:
  count, count
  =-31, count
draw_edges:
draw_ceiling:
  =-5, VRAM + 2 * 32
draw_floor:
  =-6, VRAM + 30 * 32
  =-1, draw_ceiling + 1
  =-1, draw_floor + 1
  =1, count, start_walls
  Z, Z, draw_edges
start_walls:
  =-27, count
draw_walls:
wall_a:
  =-5, VRAM + 3 * 32
wall_b:
  =-5, VRAM + 3 * 32 + 10
wall_c:
  =-5, VRAM + 3 * 32 + 20
wall_d:
  =-5, VRAM + 3 * 32 + 30
  =-32, wall_a + 1
  =-32, wall_b + 1
  =-32, wall_c + 1
  =-32, wall_d + 1
  =1, count, draw_legend
  Z, Z, draw_walls
draw_legend:
  =-9, VRAM + 4
  =-12, VRAM + 14
  =-11, VRAM + 24
  Z, Z, reset_drop

; Space resets positions and speeds but preserves the gravity setting.
frame:
  T, T
  =-1, T
  IN_ACTION, T, action_held
  action_prev, action_prev
  Z, Z, gravity_input
action_held:
  =0, action_prev, action_pressed
  Z, Z, gravity_input
action_pressed:
  =-1, action_prev
reset_drop:
  x, x
  =-(4 * UNIT), x
  vx, vx
  =-6, vx
  soft_y, soft_y
  medium_y, medium_y
  spring_y, spring_y
  =-RELEASE_Y, soft_y
  =-RELEASE_Y, medium_y
  =-RELEASE_Y, spring_y
  soft_v, soft_v
  medium_v, medium_v
  spring_v, spring_v
  Z, Z, begin_bodies

gravity_input:
  =1, gravity_wait, check_gravity_keys
  Z, Z, steer
check_gravity_keys:
  gravity_wait, gravity_wait
  T, T
  =-1, T
  IN_UP, T, lighter
  IN_DOWN, T, heavier
  Z, Z, steer
lighter:
  T, T
  gravity, T
  =-2, T, lower_gravity        ; 2 - gravity <= 0
  Z, Z, steer
lower_gravity:
  =1, gravity
  Z, Z, gravity_changed
heavier:
  T, T
  =-4, T
  gravity, T, steer
  =-1, gravity
gravity_changed:
  =-12, gravity_wait

; All lanes get the same sideways impulse. Wall contact reverses velocity.
steer:
  T, T
  =-1, T
  IN_LEFT, T, push_left
  IN_RIGHT, T, push_right
  Z, Z, advance_x
push_left:
  =2, vx
  T, T
  vx, T
  =12, T, advance_x
  vx, vx
  =12, vx
  Z, Z, advance_x
push_right:
  =-2, vx
  T, T
  =-12, T
  vx, T, cap_right
  Z, Z, advance_x
cap_right:
  vx, vx
  =-12, vx
advance_x:
  T, T
  vx, T
  T, x
  U, U
  x, U
  T, T
  U, T
  =X_MIN, T, hit_left_wall
  T, T
  =-X_MAX, T
  x, T, hit_right_wall
  Z, Z, begin_bodies
hit_left_wall:
  x, x
  =-X_MIN, x
  Z, Z, reflect_x
hit_right_wall:
  x, x
  =-X_MAX, x
reflect_x:
  U, U
  vx, U
  T, T
  U, T
  vx, vx
  T, vx

begin_bodies:
  ; Divide x by 16 to find the screen column of the first lane.
  lane, lane
  =-VRAM, lane
  T, T
  x, T
  U, U
  T, U
  =-1, U
x_pixels:
  =UNIT, U, start_bodies
  =-1, lane
  Z, Z, x_pixels
start_bodies:
  remaining, remaining
  =-3, remaining
  body, body
  =-bodies, body
  read_color, read_color
  =-colors, read_color
  read_tone, read_tone
  =-tones, read_tone

; Each ball stores its height, speed and last pixel address in a three-word record.
update_body:
  T, T
  body, T
  read_y, read_y
  save_y + 1, save_y + 1
  T, read_y
  T, save_y + 1
  =1, T
  read_v, read_v
  save_v + 1, save_v + 1
  T, read_v
  T, save_v + 1
  =1, T
  read_position, read_position
  save_position + 1, save_position + 1
  T, read_position
  T, save_position + 1
  old_y, old_y
  old_v, old_v
read_y:
  0, old_y
read_v:
  0, old_v

  T, T
  gravity, T
  v, v
  old_v, v
  T, v                        ; velocity += gravity
  T, T
  v, T
  y, y
  old_y, y
  T, y                        ; position += velocity
  U, U
  y, U
  T, T
  U, T
  =CEILING, T, ceiling_contact
  T, T
  =-FLOOR, T
  y, T, floor_contact
  Z, Z, save_body
ceiling_contact:
  y, y
  =-CEILING, y
  U, U
  v, U
  T, T
  U, T
  v, v
  T, v
  Z, Z, save_body

floor_contact:
  y, y
  =-FLOOR, y
  T, T
  =-VISIBLE_BOUNCE, T
  v, T, bounce
  v, v                        ; small impacts settle on the floor
  Z, Z, save_body
bounce:
  ; Scale impact speed by 1, 2 or 3, then divide by 4 and turn it upward.
  impact, impact
  v, impact
  T, T
  =-2, T
  remaining, T, check_material
  v, impact
  Z, Z, scale_second
check_material:
  =-1, T, scaled_impact        ; orange keeps one quarter, cyan keeps two
scale_second:
  v, impact
scaled_impact:
  T, T
  impact, T
  =-1, T
  v, v
divide_impact:
  =4, T, bounce_note
  =1, v
  Z, Z, divide_impact
bounce_note:
  SND0_NOTE, SND0_NOTE
  T, T
read_tone:
  0, T
  T, SND0_NOTE
  SND0_VOL, SND0_VOL
  =-6, SND0_VOL
  SND0_LEN, SND0_LEN
  =-6, SND0_LEN

save_body:
  ink, ink
  old_y, ink
  y, ink
save_y:
  ink, 0
  ink, ink
  old_v, ink
  v, ink
save_v:
  ink, 0
  old_position, old_position
read_position:
  0, old_position
  pixel, pixel
  old_position, pixel
  ink, ink
  square_return + 2, square_return + 2
  =-place_ball, square_return + 2
  Z, Z, fill_square
place_ball:
  T, T
  lane, T
  pixel, pixel
  T, pixel
  T, T
  y, T
  U, U
  T, U
  =-1, U
y_pixels:
  =UNIT, U, paint_ball
  =-32, pixel
  Z, Z, y_pixels
paint_ball:
  ink, ink
  old_position, ink
  pixel, ink
save_position:
  ink, 0
  ink, ink
read_color:
  0, ink
  square_return + 2, square_return + 2
  =-next_body, square_return + 2
  Z, Z, fill_square
next_body:
  =-3, body
  =-10, lane
  =-1, read_color
  =-1, read_tone
  =1, remaining, draw_gravity
  Z, Z, update_body

; Draw or erase a 2x2 square at pixel. The rectangle stays inside its own lane.
fill_square:
  count, count
  =-4, count
  step_pixel, step_pixel
  =-pixel_steps, step_pixel
fill_pixel:
  T, T
  pixel, T
  clear_pixel, clear_pixel
  clear_pixel + 1, clear_pixel + 1
  color_pixel + 1, color_pixel + 1
  T, clear_pixel
  T, clear_pixel + 1
  T, color_pixel + 1
clear_pixel:
  0, 0
color_pixel:
  ink, 0
  =1, count, square_return
step_pixel:
  0, pixel
  =-1, step_pixel
  Z, Z, fill_pixel
square_return:
  Z, Z, 0

draw_gravity:
  VRAM + 27, VRAM + 27
  VRAM + 28, VRAM + 28
  VRAM + 29, VRAM + 29
  VRAM + 30, VRAM + 30
  =-7, VRAM + 27
  T, T
  gravity, T
  =-2, T, second_pip
  Z, Z, sync
second_pip:
  =-7, VRAM + 28
  =-1, T, third_pip
  Z, Z, sync
third_pip:
  =-7, VRAM + 29
  =-1, T, fourth_pip
  Z, Z, sync
fourth_pip:
  =-7, VRAM + 30
sync:
  =1, SYNC_VBLANK, frame

colors: .word 9, 12, 11
tones: .word 45, 52, 57
pixel_steps: .word -1, -31, -1
bodies:
soft_y: .word RELEASE_Y
soft_v: .word 0
.word FIRST_BALL
medium_y: .word RELEASE_Y
medium_v: .word 0
.word FIRST_BALL + 10
spring_y: .word RELEASE_Y
spring_v: .word 0
.word FIRST_BALL + 20

Z: .word 0
T: .word 0
U: .word 0
x: .word 0
vx: .word 0
y: .word 0
v: .word 0
gravity: .word 2
gravity_wait: .word 0
action_prev: .word 0
lane: .word 0
remaining: .word 0
count: .word 0
body: .word 0
old_y: .word 0
old_v: .word 0
old_position: .word 0
pixel: .word 0
ink: .word 0
impact: .word 0
