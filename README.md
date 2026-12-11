# SUBLEQ-1 // One-Instruction Computer Emulator

Live Webapp: **https://kevduc.github.io/subleq/**

A browser-based **OISC (One-Instruction Set Computer)** CPU emulator powered exclusively by the 3-word `SUBLEQ` instruction (`Subtract and Branch if Less than or Equal to Zero`), featuring a 32×32 16-color retro display and a playable **Breakout** clone written in 100% pure SUBLEQ.

## Features

- **Installable web app**: Use your browser's install command, or **Share → Add to Home Screen** in Safari on iPhone. After the first online visit, the emulator and built-in ROMs can run offline. Ask AI needs a connection to Gemini.
- **Pure Single-Instruction CPU**: Executes `mem[B] = mem[B] - mem[A]; if (mem[B] <= 0) PC = C else PC += 3` (`PC = -1` halts cleanly).
- **Starts Immediately in Breakout**: Playable with `A` / `D` or `Left` / `Right` arrows (plus on-screen arcade buttons).
- **Edit Instructions Live**:
  - Supports both **`.asm` SUBLEQ assembly** (labels, comments, expressions like `VRAM + 32` or self-modifying `ptr_op + 1`, `.const`, `.word`, `.fill`, `.org`) and **raw integer lists** (`9 10 3 ...`).
  - **Virtualized Live Memory Inspector** (`A, B, C` triples or 8-word grid) with click-to-poke editing and real-time highlighting of `PC` and self-modifying memory writes.
- **Configurable Memory Size (Advanced Settings)**: Default `65,536` words (64K), customizable from `2,048` up to `4,194,304` words (16 MB) with dynamic top-of-memory `MMIO` + `VRAM` relocation.
- **Program Library, Local Save & Import/Export**:
  - Load from built-in presets (*Breakout*, *Bouncing Prism Trail*, *16-Color Raster Plasma*, *Visual Fibonacci Bars*, *Memory Fault Diagnostic Demo*) or locally saved programs stored in **IndexedDB**.
  - Import & drag-and-drop `.asm`, `.s`, `.subleq`, `.sq`, `.txt`, and `.json` files.
  - Export as `.asm`, raw `.subleq` words, or `.json` bundles.
- **Hardware Fault Diagnostics**: Detects and reports out-of-bounds reads (`MEM_READ_OOB`), invalid writes (`MEM_WRITE_OOB`), read-only MMIO writes (`MEM_WRITE_READONLY`), invalid jump targets (`PC_OUT_OF_BOUNDS`), and optional runaway loop watchdogs with source-line & memory linking.
  - Enable **Return zero for out-of-bounds reads** under **Settings → CPU** to substitute zero for invalid operand A reads. These reads fault by default.

## Drawing a moving pixel

Open [Bouncing Ball](docs/bouncing-ball.asm) in the emulator and choose **Assemble & Run**. The example is also in Ask AI's system prompt.

- The display is row-major. The pixel at `(x, y)` lives at `VRAM + 32*y + x`. The example stores the row offset directly and moves it by 32 words at a time.
- Write the pixel's address to `paint + 1`, the destination word of `paint: =-7, 0`. Preserve the literal in the first operand. For `erase: 0, 0`, write the address into both operand words to clear the pixel by subtracting it from itself. Plain `0` is address zero. `=0` refers to a literal zero, so subtracting it leaves the destination unchanged.
- Draw, yield with `=1, SYNC_VBLANK, erase`, erase the old pixel, then update the position. A negative step increases the position because SUBLEQ subtracts it.
- Put `; @title: Bouncing Ball`, `; @icon: …`, and `; @desc: …` at the top to include the ROM's metadata with its source.

## ROM cheat-mode conventions

- Use **Left, Right, Left, Right, Up, Up, then Space**. Count fresh directional presses so holding Up counts once. Breakout accepts the combination while waiting to serve. Crate Pusher, Rift Relay, Switchyard Sprint and Stormlight Ascent accept it during play, restart the current level on activation, and autoplay the remaining levels.
- Keep the tracker, autoplay logic, and any route data in a clearly labelled `CHEAT MODE` section at the end of new ROMs. The normal input and movement loops should call into that section.
- Expose a writable `AUTOPLAY_STATE` word. The ROM writes `0` for manual play and `1` for autoplay. The emulator writes `2` on a fresh regular key press or an on-screen arcade press while autoplay is active. Consume `2` promptly, return to manual play at the current position, and preserve progress. Stop autoplay at the win screen.
- Test the full combination, a complete autoplay run, and takeover without a reset.

## Local Development

```bash
npm install
npm run dev
npm test
npm run build
```
