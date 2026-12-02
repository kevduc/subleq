; @title: Fault Tester
; @icon: A0A-0A0-98E
; @desc: Trigger real CPU faults on demand: Left, Space and Right each raise a different one.
; ============================================================================
; INTERACTIVE HARDWARE FAULT TESTER
; ============================================================================
; Lets you trigger real CPU memory faults on demand to inspect how SUBLEQ-1
; reports hardware exceptions. The three keycaps at the bottom of the screen
; map to the three inputs; the pressed key lights up as its fault fires.
;
;   Left   (A / Left)    -> Trigger MEM_WRITE_READONLY (write to IN_LEFT)
;   Action (Space)       -> Trigger MEM_READ_OOB       (read mem[9,999,999])
;   Right  (D / Right)   -> Trigger PC_OUT_OF_BOUNDS   (branch to PC = -99)
;
; Screen (mirror-symmetric about the vertical centre line):
;   rows  0-2   hazard tape, stripes marching inward toward the centre
;   rows  4-17  warning triangle whose "!" flashes black / crimson
;   rows 20-27  three 8x8 keycaps at x = 2 / 12 / 22:
;               orange <- (Left), crimson spacebar (Action), magenta -> (Right)
;   rows 29-31  hazard tape (same as the top)
;
; All art lives in the data tables at the end and is copied to VRAM by one
; rectangle-blit subroutine; nothing is drawn pixel-by-pixel in code.
; ============================================================================

start:
  ; --- paint the whole idle screen once: SCREEN (32x32) -> VRAM ---
  b_src, b_src
  NEG_SCREEN, b_src
  b_ss, b_ss
  NEG_32, b_ss
  b_dst, b_dst
  NEG_VRAM, b_dst
  b_w, b_w
  NEG_32, b_w
  b_h, b_h
  NEG_32, b_h
  blit_ret + 2, blit_ret + 2
  NEG_RET_FRAME, blit_ret + 2
  Z, Z, blit

; ============================================================================
; Per-frame loop
; ============================================================================
frame:
  ; Action (Space) -> Out-of-Bounds Memory Read
  T, T
  NEG_ONE, T
  IN_ACTION, T, press_action

  ; Left (A / Left) -> Write to Read-Only Input Register
  T, T
  NEG_ONE, T
  IN_LEFT, T, press_left

  ; Right (D / Right) -> Jump to Invalid Negative PC (-99)
  T, T
  NEG_ONE, T
  IN_RIGHT, T, press_right

  ; --- idle animation clock: advance one step every TICK frames ---
  ONE, tick, advance
  Z, Z, draw

advance:
  tick, tick
  NEG_TICK, tick
  ONE, src_l                 ; left tape scrolls right (toward the centre)
  NEG_ONE, src_r             ; right tape scrolls left (mirror image)
  ONE, phase, wrap           ; after 6 steps the stripe pattern repeats
  Z, Z, draw

wrap:
  phase, phase
  NEG_PERIOD, phase
  src_l, src_l
  NEG_STRIP_L_END, src_l     ; src_l = STRIP_L + 6 (same picture as + 0)
  src_r, src_r
  NEG_STRIP_R, src_r         ; src_r = STRIP_R
  ; toggle the "!": bang_state is 2 while dark is showing, 1 while red
  ONE, bang_state, bang_to_dark
  bang_src, bang_src         ; was dark (2 -> 1): show red
  NEG_BANG_RED, bang_src
  Z, Z, draw
bang_to_dark:
  NEG_2, bang_state        ; was red (1 -> 0): back to 2, show dark
  bang_src, bang_src
  NEG_BANG_DARK, bang_src

; --- redraw the animated parts: 4 hazard-tape halves + the "!" ---
draw:
  ; top-left tape
  b_src, b_src
  Z, Z
  src_l, Z
  Z, b_src
  b_dst, b_dst
  NEG_TAPE_TL, b_dst
  ret_slot, ret_slot
  NEG_RET_D1, ret_slot
  Z, Z, blit_tape
d1:
  ; top-right tape
  b_src, b_src
  Z, Z
  src_r, Z
  Z, b_src
  b_dst, b_dst
  NEG_TAPE_TR, b_dst
  ret_slot, ret_slot
  NEG_RET_D2, ret_slot
  Z, Z, blit_tape
d2:
  ; bottom-left tape
  b_src, b_src
  Z, Z
  src_l, Z
  Z, b_src
  b_dst, b_dst
  NEG_TAPE_BL, b_dst
  ret_slot, ret_slot
  NEG_RET_D3, ret_slot
  Z, Z, blit_tape
d3:
  ; bottom-right tape
  b_src, b_src
  Z, Z
  src_r, Z
  Z, b_src
  b_dst, b_dst
  NEG_TAPE_BR, b_dst
  ret_slot, ret_slot
  NEG_RET_D4, ret_slot
  Z, Z, blit_tape
d4:
  ; "!" glyph (2 wide x 8 tall)
  b_src, b_src
  Z, Z
  bang_src, Z
  Z, b_src
  b_ss, b_ss
  NEG_2, b_ss
  b_dst, b_dst
  NEG_BANG_POS, b_dst
  b_w, b_w
  NEG_2, b_w
  b_h, b_h
  NEG_8, b_h
  blit_ret + 2, blit_ret + 2
  NEG_RET_SYNC, blit_ret + 2
  Z, Z, blit
sync:
  ONE, SYNC_VBLANK, frame

; Helper: blit a 16x3 tape half (b_src, b_dst set by caller; returns to ret_slot)
blit_tape:
  b_ss, b_ss
  NEG_STRIP_LEN, b_ss
  b_w, b_w
  NEG_16, b_w
  b_h, b_h
  NEG_3, b_h
  blit_ret + 2, blit_ret + 2
  Z, Z
  ret_slot, Z
  Z, blit_ret + 2
  Z, Z, blit

; ============================================================================
; Fault triggers: light the pressed keycap, then raise the real fault.
; ============================================================================
press_action:
  b_src, b_src
  NEG_LIT_ACTION, b_src
  b_dst, b_dst
  NEG_KEY_ACTION, b_dst
  ret_slot, ret_slot
  NEG_RET_OOB, ret_slot
  Z, Z, blit_key
trigger_read_oob:
  9999999, scratch, HALT

press_left:
  b_src, b_src
  NEG_LIT_LEFT, b_src
  b_dst, b_dst
  NEG_KEY_LEFT, b_dst
  ret_slot, ret_slot
  NEG_RET_RO, ret_slot
  Z, Z, blit_key
trigger_readonly_mmio:
  ONE, IN_LEFT, HALT

press_right:
  b_src, b_src
  NEG_LIT_RIGHT, b_src
  b_dst, b_dst
  NEG_KEY_RIGHT, b_dst
  ret_slot, ret_slot
  NEG_RET_PC, ret_slot
  Z, Z, blit_key
trigger_bad_pc:
  Z, Z, -99

; Helper: blit an 8x8 keycap (b_src, b_dst set by caller; returns to ret_slot)
blit_key:
  b_ss, b_ss
  NEG_8, b_ss
  b_w, b_w
  NEG_8, b_w
  b_h, b_h
  NEG_8, b_h
  blit_ret + 2, blit_ret + 2
  Z, Z
  ret_slot, Z
  Z, blit_ret + 2
  Z, Z, blit

; ============================================================================
; blit: copy a b_w x b_h rectangle from b_src (row stride b_ss) to VRAM at
; b_dst (row stride 32). Clobbers b_src, b_dst, b_h, n, Z.
; The four pixel-loop operands below are self-modifying pointers.
; ============================================================================
blit:
  rd, rd                     ; point the pixel loop at the current row
  Z, Z
  b_src, Z
  Z, rd
  wc, wc
  wc + 1, wc + 1
  wr + 1, wr + 1
  Z, Z
  b_dst, Z
  Z, wc
  Z, wc + 1
  Z, wr + 1
  n, n                       ; n = b_w
  Z, Z
  b_w, Z
  Z, n
blit_px:
  Z, Z
rd:
  0, Z                       ; Z = -src[i]
wc:
  0, 0                       ; dst[i] = 0
wr:
  Z, 0                       ; dst[i] = src[i]
  NEG_ONE, rd
  NEG_ONE, wc
  NEG_ONE, wc + 1
  NEG_ONE, wr + 1
  ONE, n, blit_row_done
  Z, Z, blit_px
blit_row_done:
  Z, Z                       ; next row: src += b_ss, dst += 32
  b_ss, Z
  Z, b_src
  NEG_32, b_dst
  ONE, b_h, blit_ret
  Z, Z, blit
blit_ret:
  Z, Z, 0                    ; return address patched by the caller

; ============================================================================
; Variables & constants
; ============================================================================
Z:         .word 0
T:         .word 0
n:         .word 0
scratch:   .word 0
b_src:     .word 0
b_ss:      .word 0
b_dst:     .word 0
b_w:       .word 0
b_h:       .word 0
ret_slot:  .word 0
tick:      .word 6
phase:     .word 6
src_l:     .word STRIP_L + 6
src_r:     .word STRIP_R
bang_state: .word 2
bang_src:  .word BANG_DARK

ONE:        .word 1
NEG_ONE:    .word -1
NEG_2:      .word -2
NEG_3:      .word -3
NEG_8:      .word -8
NEG_16:     .word -16
NEG_32:     .word -32
NEG_TICK:   .word -6
NEG_PERIOD: .word -6
NEG_STRIP_LEN: .word -22

NEG_VRAM:        .word -VRAM
NEG_SCREEN:      .word -SCREEN
NEG_STRIP_L_END: .word -(STRIP_L + 6)
NEG_STRIP_R:     .word -STRIP_R
NEG_BANG_DARK:   .word -BANG_DARK
NEG_BANG_RED:    .word -BANG_RED
NEG_LIT_LEFT:    .word -LIT_LEFT
NEG_LIT_ACTION:  .word -LIT_ACTION
NEG_LIT_RIGHT:   .word -LIT_RIGHT

NEG_TAPE_TL:   .word -VRAM
NEG_TAPE_TR:   .word -(VRAM + 16)
NEG_TAPE_BL:   .word -(VRAM + 29 * 32)
NEG_TAPE_BR:   .word -(VRAM + 29 * 32 + 16)
NEG_BANG_POS:  .word -(VRAM + 8 * 32 + 15)
NEG_KEY_LEFT:  .word -(VRAM + 20 * 32 + 2)
NEG_KEY_ACTION: .word -(VRAM + 20 * 32 + 12)
NEG_KEY_RIGHT: .word -(VRAM + 20 * 32 + 22)

NEG_RET_FRAME: .word -frame
NEG_RET_D1:    .word -d1
NEG_RET_D2:    .word -d2
NEG_RET_D3:    .word -d3
NEG_RET_D4:    .word -d4
NEG_RET_SYNC:  .word -sync
NEG_RET_OOB:   .word -trigger_read_oob
NEG_RET_RO:    .word -trigger_readonly_mmio
NEG_RET_PC:    .word -trigger_bad_pc

; ============================================================================
; Art tables (generated pixel art; palette index per word)
; ============================================================================
; ---- Full idle screen, 32 rows x 32 words (palette index per pixel) ----
SCREEN:
  .word 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10
  .word 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0
  .word 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0
  .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 9, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 9, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 9, 10, 10, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 9, 10, 10, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 9, 10, 0, 0, 10, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 9, 10, 0, 0, 10, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 9, 10, 10, 0, 0, 10, 10, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 9, 10, 10, 0, 0, 10, 10, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 9, 10, 10, 10, 0, 0, 10, 10, 10, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 9, 10, 10, 10, 10, 10, 10, 10, 10, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 9, 10, 10, 10, 10, 0, 0, 10, 10, 10, 10, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 9, 10, 10, 10, 10, 0, 0, 10, 10, 10, 10, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 9, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 10, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0
  .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 9, 0, 0, 0, 0, 0, 0, 0, 0, 0
  .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  .word 0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0
  .word 0, 0, 1, 1, 1, 9, 1, 1, 1, 1, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 1, 1, 1, 1, 14, 1, 1, 1, 0, 0
  .word 0, 0, 1, 1, 9, 9, 1, 1, 1, 1, 0, 0, 1, 8, 1, 1, 1, 1, 8, 1, 0, 0, 1, 1, 1, 1, 14, 14, 1, 1, 0, 0
  .word 0, 0, 1, 9, 9, 9, 9, 9, 9, 1, 0, 0, 1, 8, 1, 1, 1, 1, 8, 1, 0, 0, 1, 14, 14, 14, 14, 14, 14, 1, 0, 0
  .word 0, 0, 1, 9, 9, 9, 9, 9, 9, 1, 0, 0, 1, 8, 8, 8, 8, 8, 8, 1, 0, 0, 1, 14, 14, 14, 14, 14, 14, 1, 0, 0
  .word 0, 0, 1, 1, 9, 9, 1, 1, 1, 1, 0, 0, 1, 8, 8, 8, 8, 8, 8, 1, 0, 0, 1, 1, 1, 1, 14, 14, 1, 1, 0, 0
  .word 0, 0, 1, 1, 1, 9, 1, 1, 1, 1, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 1, 1, 1, 1, 14, 1, 1, 1, 0, 0
  .word 0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 1, 1, 1, 1, 1, 1, 0, 0, 0
  .word 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0
  .word 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10
  .word 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0
  .word 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0

; ---- Hazard stripe strips: 3 rows x 22 words (left half; right half is its mirror) ----
STRIP_L:
  .word 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0
  .word 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10
  .word 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10
STRIP_R:
  .word 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10
  .word 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0
  .word 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0, 0, 10, 10, 10, 0, 0

; ---- "!" glyph, 2 wide x 8 tall: dark (black) and flash (crimson) ----
BANG_DARK:
  .word 0, 0
  .word 0, 0
  .word 0, 0
  .word 0, 0
  .word 0, 0
  .word 10, 10
  .word 0, 0
  .word 0, 0
BANG_RED:
  .word 8, 8
  .word 8, 8
  .word 8, 8
  .word 8, 8
  .word 8, 8
  .word 10, 10
  .word 8, 8
  .word 8, 8

; ---- Pressed (lit) panel faces, 8x8 each ----
LIT_LEFT:
  .word 0, 9, 9, 9, 9, 9, 9, 0
  .word 9, 9, 9, 7, 9, 9, 9, 9
  .word 9, 9, 7, 7, 9, 9, 9, 9
  .word 9, 7, 7, 7, 7, 7, 7, 9
  .word 9, 7, 7, 7, 7, 7, 7, 9
  .word 9, 9, 7, 7, 9, 9, 9, 9
  .word 9, 9, 9, 7, 9, 9, 9, 9
  .word 0, 9, 9, 9, 9, 9, 9, 0
LIT_ACTION:
  .word 0, 8, 8, 8, 8, 8, 8, 0
  .word 8, 8, 8, 8, 8, 8, 8, 8
  .word 8, 7, 8, 8, 8, 8, 7, 8
  .word 8, 7, 8, 8, 8, 8, 7, 8
  .word 8, 7, 7, 7, 7, 7, 7, 8
  .word 8, 7, 7, 7, 7, 7, 7, 8
  .word 8, 8, 8, 8, 8, 8, 8, 8
  .word 0, 8, 8, 8, 8, 8, 8, 0
LIT_RIGHT:
  .word 0, 14, 14, 14, 14, 14, 14, 0
  .word 14, 14, 14, 14, 7, 14, 14, 14
  .word 14, 14, 14, 14, 7, 7, 14, 14
  .word 14, 7, 7, 7, 7, 7, 7, 14
  .word 14, 7, 7, 7, 7, 7, 7, 14
  .word 14, 14, 14, 14, 7, 7, 14, 14
  .word 14, 14, 14, 14, 7, 14, 14, 14
  .word 0, 14, 14, 14, 14, 14, 14, 0
