; @title: Bouncing Ball
; @icon: 700-070-007
; @desc: A white pixel bounces inside the 32 by 32 display.

frame:
  ; T becomes the negative of the pixel's address.
  T, T
  =VRAM, T
  x, T
  row, T

  ; Write that address into the instruction words themselves.
  ; Set both operands of the eraser and only the destination of the painter.
  erase, erase
  erase + 1, erase + 1
  paint + 1, paint + 1
  T, erase
  T, erase + 1
  T, paint + 1
paint:
  =-7, 0

  ; Present this frame before erasing its pixel.
  =1, SYNC_VBLANK, erase
erase:
  0, 0

  ; A negative step moves right or down because SUBLEQ subtracts it.
  x_step, x, face_right
  T, T
  =-31, T
  x, T, face_left
  Z, Z, move_y
face_right:
  x_step, x_step
  =1, x_step
  Z, Z, move_y
face_left:
  x_step, x_step
  =-1, x_step

move_y:
  y_step, row, face_down
  T, T
  =-(31 * 32), T
  row, T, face_up
  Z, Z, frame
face_down:
  y_step, y_step
  =32, y_step
  Z, Z, frame
face_up:
  y_step, y_step
  =-32, y_step
  Z, Z, frame

Z:      .word 0
T:      .word 0
x:      .word 4
row:    .word 6 * 32
x_step: .word -1
y_step: .word -32
