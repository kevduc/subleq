; @icon: 0A0-A8A-AAA
; ============================================================================
; INTERACTIVE HARDWARE FAULT TESTER
; ============================================================================
; Renders 3 status beacons and lets you trigger different CPU memory faults
; on demand to inspect how SUBLEQ-1 reports hardware exceptions:
;
;   Left   (A / Left)    -> Trigger MEM_WRITE_READONLY (write to IN_LEFT)
;   Action (Space / Up)  -> Trigger MEM_READ_OOB       (read mem[9,999,999])
;   Right  (D / Right)   -> Trigger PC_OUT_OF_BOUNDS   (branch to PC = -99)
; ============================================================================

start:
  ; Draw 3 color-coded fault target badges across Row 15
  ; Left badge (Amber 9): Read-Only MMIO Write
  NEG_9, VRAM + 484
  NEG_9, VRAM + 485
  NEG_9, VRAM + 486
  ; Center badge (Crimson 8): Out-of-Bounds Read
  NEG_8, VRAM + 494
  NEG_8, VRAM + 495
  NEG_8, VRAM + 496
  NEG_8, VRAM + 497
  ; Right badge (Magenta 14): Invalid Branch PC
  NEG_14, VRAM + 505
  NEG_14, VRAM + 506
  NEG_14, VRAM + 507

wait_trigger:
  ; Pulse center beacon on Row 12
  NEG_ONE, pulse
  VRAM + 399, VRAM + 399
  T, T
  pulse, T
  T, VRAM + 399

  ; Action (Space / Up) -> Out-of-Bounds Memory Read
  T, T
  NEG_ONE, T
  IN_ACTION, T, trigger_read_oob

  ; Left (A / Left) -> Write to Read-Only Input Register
  T, T
  NEG_ONE, T
  IN_LEFT, T, trigger_readonly_mmio

  ; Right (D / Right) -> Jump to Invalid Negative PC (-99)
  T, T
  NEG_ONE, T
  IN_RIGHT, T, trigger_bad_pc

  ONE, SYNC_VBLANK, wait_trigger

trigger_read_oob:
  9999999, scratch, HALT

trigger_readonly_mmio:
  ONE, IN_LEFT, HALT

trigger_bad_pc:
  Z, Z, -99

Z:       .word 0
T:       .word 0
ONE:     .word 1
NEG_ONE: .word -1
NEG_8:   .word -8
NEG_9:   .word -9
NEG_14:  .word -14
pulse:   .word 8
scratch: .word 0
