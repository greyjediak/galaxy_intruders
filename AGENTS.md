# AGENTS.md: Galaxy Intruders (Basys 3, SystemVerilog)

Guidance for AI coding agents and teammates working in this repo. Read `README.md` for the hardware list and setup.

## What this is
A space shooter for the Digilent Basys 3 (Artix-7 `xc7a35tcpg236-1`, 100 MHz clock). It draws on a 640×480 @ 60 Hz VGA monitor and reads a USB keyboard through the board's PS/2 bridge. The rocket moves side to side along the bottom; aliens and asteroids fall from the top; space fires missiles. `sw[1:0]` picks the difficulty, and the final score shows on the 7-segment display.

Tools: **Vivado 2025.2**. Do not upgrade the project to another version.

## Layout
```
FinalProject.xpr                          Vivado project (open this)
FinalProject.srcs/sources_1/new/          design .sv files and sprite .mem files
FinalProject.srcs/sim_1/new/              testbenches
FinalProject.srcs/constrs_1/imports/ECE 580/Basys-3-Master.xdc   pin constraints
sprites/                                  .aseprite art, png2mem.py converter
HANDOFF_bcd_difficulty.md                 open work: score counter + difficulty
```
Vivado-generated folders (`.cache`, `.hw`, `.runs`, `.sim`, `.ip_user_files`) are ignored. Never commit them, and ask before changing `.gitignore`.

## Top-level modules (pick one with Set as Top)
| Top | Purpose | Needs |
|---|---|---|
| `galaxy_top` | Full game | everything; builds once `HANDOFF_bcd_difficulty.md` is done |
| `kb_test_top` | Monitor + keyboard + all sprites, no game logic. Debug LEDs: `[0]` left, `[1]` right, `[2]` toggles on space, `[3]` PS/2 frame error, `[4]` PS/2 timeout, `[15:8]` last scan code | works now |
| `rocket_test_top` | Rocket + flame over scrolling stars at a fixed spot | works now |
| `vga_top_test` | Solid colour from `sw[11:0]` | works now |

## Module map (full game)
```
galaxy_top
├─ vga_controller      x, y (0-799 / 0-524), video_on, hsync/vsync, frame_tick (1 per frame at line 480)
├─ button_input        debounced btnL/R (held), btnU/D/C (1-clk pulses) -> btn_*
├─ tick_generator #100 -> ps2_sync -> ps2_rx -> keeb_decoder -> kb_*
├─ game_fsmd
│   ├─ game_controller  IDLE -> BUSY -> DONE; step_en = frame_tick while BUSY
│   ├─ input_difficulty sw[1:0] latched at start -> spawn_period, fall_speed, asteroid_ratio
│   └─ game_datapath    all game state; uses rand_obstacle (16-bit LFSR)
├─ game_renderer       game state -> pixel colour (reads only); scroll_background + read_sprite_mem ROMs
└─ seg7_score          score_bcd on the 7-seg when the game is over
```

## Design rules: keep these intact
- **`game_pkg.sv` is the single source of sizes and geometry.** Screen size, sprite sizes, speeds, slot counts, colours, `in_box`, `boxes_overlap` and `bcd_add_tens` all live there. The datapath (hit tests) and renderer (drawing) must use the same functions so hits match what is drawn. Never hard-code a size in another file.
- **Positions are the top-left corner of a sprite's box**, in screen pixels, 10 bits unsigned.
- **10-bit unsigned subtraction wraps.** Check before subtracting (`if (y < SPEED) ... else y - SPEED`). Comparisons against `int` localparams are done at 32 bits, so `x + SPEED <= SCREEN_W - W` is safe.
- **The datapath changes state only when `step_en` is high** (once per frame, during vertical blanking). The renderer never changes game state. Randomness (`rand_obstacle`) belongs in the datapath only; using it in the renderer would make the picture flicker.
- **Slots, not grids.** `N_ENEMY` enemy slots (`enemy_active/type/x/y`) and `N_MISSILES` missile slots. A new object takes the first free slot.
- **Renderer pipeline is 3 stages and must stay aligned:**
  - Stage 0: box tests and ROM addresses.
  - Stage 1: every ROM (`read_sprite_mem`, `scroll_background`) answers 1 clk later, so every flag is delayed 1 clk to match.
  - Stage 2: pick the front-most non-transparent layer, then register it.
  - Hsync/Vsync are delayed to stay level with the colour.
  - A pixel lasts 4 clocks (`pix_tick`), so an extra pipeline stage is free if timing fails, but delay sync and flags with it.
- **Layer order, front to back:** missile, rocket, flame, enemy, stars. Blanking (`!video_on`) must output black.
- **Sprites:**
  - `TRANSPARENT = 12'hF0F` (magenta) means "draw what's behind".
  - Animation frames are stacked in one `.mem`: address = `{frame, row, col}` for 64-wide art.
  - `ALIEN_FRAMES` and `ASTEROID_FRAMES` in `game_pkg` must match the `.mem` line counts (4096 lines per 64×64 frame).
- **Commands:**
  - Move = held level.
  - Shoot, start and reset = 1-clock pulses. Holding Enter must not skip DONE → IDLE → BUSY.
  - Buttons and keyboard are OR'd in `game_fsmd`.
- **Every `.sv` file starts with `` `timescale 1ns / 1ps ``.** `xelab` refuses to build when some modules have one and others don't.
- **Naming across the boundary:** the datapath and renderer use `enemy_*` / `missile_active`; `game_fsmd` and `galaxy_top` call the same signals `invader_alive`, `invader_type`, `invader_x/y`, `active_missile`. Connect by name; don't rename one side without the other.
- **When editing a teammate's file**, keep their variable names, comments and formatting unless asked otherwise.

## Sprites and `.mem` files
- Art lives in `sprites/*.aseprite`. Export a PNG from Aseprite (vertical strip for animations), then run:
  `python sprites/png2mem.py in.png out.mem --mode 12bit`
  Transparent and pure-magenta pixels become `F0F`.
- Put the `.mem` in `FinalProject.srcs/sources_1/new/` **and add it to the Vivado project** (Add Sources). Synthesis only finds `$readmemh` files that are in the project; a missing one gives an all-zero ROM, which draws black boxes.

## Hardware quirks (found on the board)
- **The Basys 3 USB-to-PS/2 chip sends the left arrow as `6A`**, not the standard `E0 6B`; the right arrow is the normal `E0 74`. `keeb_decoder` accepts `6A` and `6B`, with or without `E0`. A and D are backup left/right keys. Don't remove those.
- Some gaming or wireless keyboards don't work with the board's USB port. Test with a plain wired one.
- Use the **USB HOST** port, not the micro-USB programming port.
- `btnC` is the *game* reset in `galaxy_top`; the logic reset there is a power-on counter. In the test tops, `btnC` is the logic reset.

## Building and testing
- **Board:** set the top, then Generate Bitstream, then program. "No ports matched" critical warnings for pins a test top doesn't use are expected.
- **Simulation in Vivado:** set a testbench in `sim_1` as the simulation top.
  - `tb_ps2_keyboard`: the PS/2 receiver.
  - `tb_seg7_score`: the 7-seg display.
  - `tb_bcd_difficulty`: the score counter and difficulty spawns.
- **Command line** (Git Bash, Vivado 2025.2 at `C:\AMDDesignTools\2025.2`):
  - Run from a scratch folder containing copies of the `.mem` files.
  - Compile `game_pkg.sv` first, then the rest.
  ```sh
  B=/c/AMDDesignTools/2025.2/Vivado/bin; S=".../FinalProject.srcs/sources_1/new"
  cmd //c "$B/xvlog.bat" --sv "$S/game_pkg.sv" "$S"/<other files>.sv tb_x.sv
  cmd //c "$B/xelab.bat" tb_x -s snap -debug off
  cmd //c "$B/xsim.bat" snap -R
  ```
- **Visual check without a board:** a testbench can rebuild frames from Hsync/Vsync and the colour pins (sample on the 3rd clock of each 4-clock pixel) and write a PPM image. Verified frame renders exist for `rocket_test_top` and `kb_test_top`.

## Current status (Dec 2026)
- **Done and verified:**
  - VGA timing, rocket/flame/alien/asteroid sprites, scrolling stars.
  - PS/2 receive and decode, buttons.
  - Datapath: movement, up to 4 missiles, random spawning, hits, crashes, scoring calls.
  - Renderer, `game_fsmd`, `galaxy_top`, XDC (clock, switches, buttons, LEDs, 7-seg, VGA, PS/2).
- **Open:** `bcd_add_tens` in `game_pkg.sv` and the new outputs of `input_difficulty.sv`. See `HANDOFF_bcd_difficulty.md` for the specification and code.
- **Tunable in `game_pkg`:**
  - `PLAYER_SPEED` (4 px/frame), `MISSILE_SPEED` (8 px/frame), `N_MISSILES` (4).
  - Points: `PTS_ALIEN` (10), `PTS_ASTEROID` (20).
  - Hitbox height `PLAYER_BODY_H`.
- **Difficulty tuning:** the `case` in `input_difficulty.sv`.
