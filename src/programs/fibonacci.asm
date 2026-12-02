; @icon: CCC-CEE-000
; ============================================================================
; FIBONACCI EXPLORER
; ============================================================================
; Shows F(n) as an "area bar": exactly F(n) pixels filling the 28 lower rows
; left-to-right, top-to-bottom (896 cells, so up to F(15) = 610 fits).
; Row 1 is a HUD of 15 pips: one per index, the current index n in white,
; earlier ones lit in the mode color, later ones dim slate.
;
; Stack mode splits the same area into two runs laid end to end:
;   F(n-1) pixels in cyan, then F(n-2) pixels in magenta
; which together cover exactly the F(n) cells: F(n) = F(n-1) + F(n-2).
; (Using F(0) = 0 and F(-1) = 1, the identity holds from n = 1.)
;
; Controls (one step per key press, holding does not repeat):
;   Right (D)            -> next Fibonacci number (n + 1, stops at n = 15)
;   Left  (A)            -> previous Fibonacci number (n - 1, stops at n = 1)
;   Action (Space)       -> toggle stack mode on / off
; ============================================================================

.const AREA       = VRAM + 128          ; first cell of row 4
.const AREA_CELLS = 896                 ; rows 4..31
.const MAX_N      = 15                  ; F(15) = 610 <= 896 < F(16) = 987

; --- one-time setup: navy separator line on row 3 ---------------------------
start:
  ptr, ptr
  NEG_SEP_ROW, ptr
  cnt, cnt
  NEG_32, cnt
  negcol, negcol
  ONE, negcol                ; negcol = -1 (navy)
  fill_ret + 2, fill_ret + 2
  RET_SEP, fill_ret + 2
  Z, Z, fill
after_sep:

; ============================================================================
; Per-frame loop
; ============================================================================
frame:
  ; --- Right: rising-edge detect -> n += 1 (clamped at MAX_N) ---
  cur, cur
  IN_RIGHT, cur              ; cur = -right
  T, T
  cur, T                     ; T = right
  prev_r, T                  ; T = right - prev_r  (> 0 only on a fresh press)
  prev_r, prev_r
  cur, prev_r                ; prev_r = right
  Z, T, chk_left
  T, T
  Z, Z
  n, Z
  Z, T                       ; T = n
  Z, Z
  N_MAX_MINUS_1, T, inc_n    ; n <= MAX_N - 1 -> may step
  Z, Z, chk_left
inc_n:
  NEG_ONE, n

chk_left:
  ; --- Left: rising-edge detect -> n -= 1 (clamped at 1) ---
  cur, cur
  IN_LEFT, cur
  T, T
  cur, T
  prev_l, T
  prev_l, prev_l
  cur, prev_l
  Z, T, chk_action
  T, T
  Z, Z
  n, Z
  Z, T                       ; T = n
  Z, Z
  ONE, T, chk_action         ; n <= 1 -> stay
  ONE, n

chk_action:
  ; --- Action: rising-edge detect -> mode = 1 - mode ---
  cur, cur
  IN_ACTION, cur
  T, T
  cur, T
  prev_a, T
  prev_a, prev_a
  cur, prev_a
  Z, T, compute
  T, T
  Z, Z
  mode, Z
  Z, T                       ; T = mode
  Z, Z
  mode, mode
  T, mode                    ; mode = -old
  NEG_ONE, mode              ; mode = 1 - old

; --- p1 = F(n), p2 = F(n-1), fm2 = F(n-2) ----------------------------------
compute:
  p1, p1                     ; p1 = F(0) = 0
  p2, p2
  NEG_ONE, p2                ; p2 = F(-1) = 1
  i, i
  Z, Z
  n, Z
  Z, i                       ; i = n (>= 1)
  Z, Z
fib_loop:
  nx, nx
  p1, Z
  p2, Z
  Z, nx                      ; nx = p1 + p2
  Z, Z
  p2, p2
  p1, Z
  Z, p2                      ; p2 = p1
  Z, Z
  p1, p1
  nx, Z
  Z, p1                      ; p1 = nx
  Z, Z
  ONE, i, fib_done
  Z, Z, fib_loop
fib_done:
  fm2, fm2
  p1, Z
  Z, fm2
  Z, Z
  p2, fm2                    ; fm2 = F(n) - F(n-1) = F(n-2)

  ; --- pick segments by mode ---
  T, T
  Z, Z
  mode, Z
  Z, T                       ; T = mode
  Z, Z
  Z, T, plain_mode
stack_mode:
  s1, s1
  Z, Z
  p2, Z
  Z, s1                      ; s1 = F(n-1)
  s2, s2
  Z, Z
  fm2, Z
  Z, s2                      ; s2 = F(n-2)
  nc1, nc1
  COL_CYAN, nc1
  Z, Z, draw_hud
plain_mode:
  s1, s1
  Z, Z
  p1, Z
  Z, s1                      ; s1 = F(n)
  s2, s2                     ; s2 = 0
  nc1, nc1
  COL_YELLOW, nc1

; --- HUD: 15 pips on row 1 at x = 1, 3, ..., 29 -----------------------------
draw_hud:
  ptr, ptr
  NEG_PIP0, ptr
  k, k
  Z, Z
  n, Z
  Z, k                       ; k = n
  j, j
  NEG_MAX_N, j               ; j = 15 pips
pip_loop:
  negcol, negcol
  T, T
  Z, Z
  k, Z
  Z, T                       ; T = k
  Z, Z
  Z, T, pip_dim              ; k <= 0 -> past n
  ONE, T, pip_cur            ; k == 1 -> this pip is n
  Z, Z
  nc1, Z
  Z, negcol                  ; negcol = nc1 (lit, mode color)
  Z, Z, pip_draw
pip_cur:
  COL_WHITE, negcol
  Z, Z, pip_draw
pip_dim:
  COL_SLATE, negcol
pip_draw:
  Z, Z
  cnt, cnt
  NEG_ONE, cnt               ; cnt = 1
  fill_ret + 2, fill_ret + 2
  RET_PIP, fill_ret + 2
  Z, Z, fill
after_pip:
  NEG_ONE, ptr               ; skip the gap cell (fill already advanced 1)
  ONE, k
  ONE, j, draw_area
  Z, Z, pip_loop

; --- area: s1 cells of color 1, s2 cells of color 2, rest black -------------
draw_area:
  ptr, ptr
  NEG_AREA, ptr
  cnt, cnt
  Z, Z
  s1, Z
  Z, cnt
  Z, Z
  negcol, negcol
  Z, Z
  nc1, Z
  Z, negcol                  ; negcol = nc1
  Z, Z
  fill_ret + 2, fill_ret + 2
  RET_SEG1, fill_ret + 2
  Z, Z, fill
after_seg1:
  cnt, cnt
  Z, Z
  s2, Z
  Z, cnt
  Z, Z
  negcol, negcol
  COL_MAGENTA, negcol
  fill_ret + 2, fill_ret + 2
  RET_SEG2, fill_ret + 2
  Z, Z, fill
after_seg2:
  cnt, cnt
  NEG_AREA_CELLS, cnt
  s1, cnt
  s2, cnt                    ; cnt = 896 - s1 - s2 (> 0, ends exactly at VRAM end)
  negcol, negcol             ; black
  fill_ret + 2, fill_ret + 2
  RET_SEG3, fill_ret + 2
  Z, Z, fill
after_seg3:
  ONE, SYNC_VBLANK, frame

; ============================================================================
; fill: write `cnt` cells of color -negcol starting at ptr; ptr += cnt.
; Returns through fill_ret + 2 (patched by the caller). cnt <= 0 is a no-op.
; ============================================================================
fill:
  T, T
  Z, Z
  cnt, Z
  Z, T
  Z, Z
  Z, T, fill_ret             ; nothing to draw
fill_loop:
  f_clr, f_clr
  f_clr + 1, f_clr + 1
  f_wr + 1, f_wr + 1
  ptr, Z
  Z, f_clr
  Z, f_clr + 1
  Z, f_wr + 1
  Z, Z
f_clr:
  0, 0                       ; mem[ptr] = 0
f_wr:
  negcol, 0                  ; mem[ptr] = -negcol = color
  NEG_ONE, ptr
  ONE, cnt, fill_ret
  Z, Z, fill_loop
fill_ret:
  Z, Z, 0

; ============================================================================
; Data
; ============================================================================
Z:              .word 0
T:              .word 0
ONE:            .word 1
NEG_ONE:        .word -1
NEG_32:         .word -32
NEG_MAX_N:      .word -MAX_N
N_MAX_MINUS_1:  .word MAX_N - 1
NEG_AREA_CELLS: .word -AREA_CELLS
NEG_SEP_ROW:    .word -(VRAM + 96)
NEG_PIP0:       .word -(VRAM + 33)
NEG_AREA:       .word -AREA
COL_WHITE:      .word 7
COL_SLATE:      .word 5
COL_YELLOW:     .word 10
COL_CYAN:       .word 12
COL_MAGENTA:    .word 14
RET_SEP:        .word -after_sep
RET_PIP:        .word -after_pip
RET_SEG1:       .word -after_seg1
RET_SEG2:       .word -after_seg2
RET_SEG3:       .word -after_seg3

n:       .word 8                ; current index (1..MAX_N), starts at F(8) = 21
mode:    .word 0                ; 0 = plain, 1 = stack
prev_l:  .word 0
prev_r:  .word 0
prev_a:  .word 0
cur:     .word 0
p1:      .word 0
p2:      .word 0
fm2:     .word 0
nx:      .word 0
i:       .word 0
s1:      .word 0
s2:      .word 0
nc1:     .word 0
k:       .word 0
j:       .word 0
ptr:     .word 0
cnt:     .word 0
negcol:  .word 0
