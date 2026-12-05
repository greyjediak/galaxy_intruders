# Galaxy Intruders

## Project Summary
Galaxy Intruders is a space shooter game that runs on the Basys3 FPGA board. You fly a ship with a USB keyboard and press space to shoot lasers at aliens. The game is shown on a VGA monitor.

- **Keyboard input:** The USB keyboard plugs into the Basys3's USB port. The onboard PIC24 microcontroller turns key presses into PS/2 signals that the FPGA can read. Our logic syncs those signals to the Basys3 clock, shifts the bits into a shift register to get each scan code, and stores the codes in a FIFO. The game logic reads key presses from the FIFO.
- **VGA output:** This part isn't built yet. We're using a full-size VGA monitor, and we might draw the game in only a square part of the screen (not decided yet).
- **Gameplay:** Move the ship, shoot aliens with space, reset the game, and change the difficulty.

> Features are still changing. Treat this summary as the plan, not a final spec.

## Hardware
- Digilent Basys3 board (Artix-7, part `xc7a35tcpg236-1`)
- USB keyboard, plugged into the Basys3's USB port (labeled **USB HOST**, not the micro-USB programming port)
- VGA monitor and VGA cable
- Micro-USB cable, to power and program the Basys3 from your computer

## Repository Layout
```
FinalProject.xpr                    // Vivado project file; open this in Vivado
FinalProject.srcs/sources_1/new/    // our SystemVerilog design files (.sv)
FinalProject.srcs/sim_1/nes/        // simulations for input difficulty, game fsmd, seven seg display, and keyboard
sprites/                            // sprite art (.aseprite files and pngs)
.gitignore                          // tells git which files to skip
README.md                           // this file
GitTips.md                          // Version control guide for new to Github + Vivado
vga_time_corrected.png // measurements and calcs for VGA monitor porch areas.
480/481_Design_Report.pdf
demo.mov

```
Vivado creates other folders when you open or build the project (`.cache`, `.hw`, `.runs`, `.sim`, `.ip_user_files`). Those are ignored on purpose, so don't commit them.

### Design Files
| Name | Description |
|---|---|
| `galaxy_top` | Top-level module for fsmd, renderer, scorekeeping, ties everything together into the one comprehensive game. |
| `button_input` | Button input logic for controlling the rocket, shooting, start, and reset behaviors on the Basys3 FPGA. |
| `debouncer` | Debouncing logic, behaving like a tick/pulse generator, to debounce any button inputs every parameterized DEBOUNCE_CYCLES clock cycles. |
| `tick_generator` | Tick logic for generating a single clock cycle pulse, or tick, every parameterized CYCLES clock cycles. |
| `ps2_sync` | Receiver for the raw PS2Clk and PS2Data signals, cleans data and turns ps2clk into one cycle pulse |
| `ps2_rx` | Receiver for the 11 bit keyboard frame data, checks start and stop bit, controls timeout and reset of the keyboard |
| `keeb_decoder` | Receives keyboard code and valid flag, decodes the values for left arrow, right arrow, shoot, start, and reset |
| `game_fsmd` | Top level module for controller and datapath. Receives keyboard/button input and sends outputs positions and player/invader status to the renderer. |
| `game_controller` | Controls game states IDLE, BUSY, DONE based on enter and reset inputs |
| `input_difficulty` | sw[1:0] controls runtime configuration of difficulty, which can be set mid-game. Outputs variable spawn period, fall speeds, and ratios of different enemies |
| `game_datapath` | Game logic for coordinate advancement, movement, hitbox tracking, score, and alien death |
| `rand_obstacle` | 16 bit LFSR that steps every clock |
| `game_renderer` | 3 stage game state to pixel control, first, find the sprite box the pixel is in, second, ROMs answer one clk later, third, pick from the non transparent later. The sprites draw in order of layer|
| `read_sprite_mem` | Takes in sprite .mem files and outputs the data bits |
| `scroll_background` | Variable speed scroller for the singular 64x64 pixel background mem tile. Uses read_sprite_mem and draws the star tiles. |
| `vga_controller` | VGA timing for a 60Hz 640x480 monitor grid. Handles display area and porch dimensions, as well as syncing pixel and frame controls. |
| `seg7_score` | seven segment display output control given the current score input |

---

## IP
Files that were adapted or copied from external sources have citation.

## Common Problems
| Problem | Fix |
|---|---|
| Vivado says the board part is missing | Install the Basys3 board files (see First-Time Setup, step 1.4). |
| Vivado asks to upgrade the project | You're using a different Vivado version. Close it without upgrading and install 2025.2. |
| `git push` gets "permission denied" or a 403 error | You haven't accepted the collaborator invite yet, or you're signed in to a different GitHub account. |
| Your new file isn't on GitHub | Check that it's inside the repo folder and that you committed it. Run `git status` to see. |
| Git wants to commit lots of `.runs`, `.cache`, or `.log` files | Those should be ignored. Don't commit them. Ask before you change `.gitignore`. |

## AI Usage and Accreditation
Claude was used to help debug frame error mismatch and drawing, and a severe timing constraint due to the datapath checked every missile against every enemy, picked which ones were hit, and added the points to the BCD score. That was 20 logic levels, which is far too slow for a 10 ns clock. It was resolved by the hit checks are now done ahead of time in three short registered stages: 
Stage A: checks every missile against every enemy, every enemy against the rocket, and which enemies reach the bottom (hit_mx, crash_mx, fall_mx).
Stage B: picks which missile destroys which enemy and adds up the points (kill_e, kill_m, kill_pts).
Stage C: works out the new BCD score (score_plus).

No other part of the architecture, score counting, sprite drawing, or report was generated by AI. The sprites and their frames were drawn by hand in Aseprite, exported as sprite sheets pngs, then rendered through .mem files. The VGA and keyboard interface were adapted and used from open source repositories and forums, each of which are cited in the file that utilizes it. The png2mem python script was also adapted from an open source Github repository and is cited in the included python file.

## Improvements
Currently, the rocket's hitbox is larger than the rocket itself, due to the pointed cone at the top. This can be improved by adding a check when a pixel belonging to an obstacle is in the overlap of the box belonging to the rocket, but if the pixel is our transparent magenta color, it does not count as a hit. Additionally, the obstacles move with the scrolling screen, a better illusion would be to have the columns scroll and drop on their own at different speeds. The extreme/difficult mode is also non-playable, which can be improved by tuning the speeds in input_difficulty.sv. An additional improvement would be to add a lives counter and heart sprite so that the player can take hits and not lose the game immediately. 