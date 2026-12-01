; ============================================================================
; MEMORY FAULT DIAGNOSTIC DEMO
; ============================================================================
; Draws a warning stripe across the top of VRAM, then intentionally attempts
; to read from an invalid out-of-bounds memory address (9,999,999) so you can
; inspect how the CPU catches and reports hardware memory faults.
; ============================================================================

start:
  ; Draw 8 Crimson warning pixels on Row 2
  subleq NEG_8, VRAM + 68
  subleq NEG_10, VRAM + 69
  subleq NEG_8, VRAM + 70
  subleq NEG_10, VRAM + 71
  subleq NEG_8, VRAM + 72
  subleq NEG_10, VRAM + 73
  subleq NEG_8, VRAM + 74
  subleq NEG_10, VRAM + 75

  ; Intentional out-of-bounds read at Operand A = 9999999!
fault_here:
  subleq 9999999, scratch, HALT

NEG_8:   .word -8
NEG_10:  .word -10
scratch: .word 0
