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
sprites/                            // sprite art (.aseprite files)
.gitignore                          // tells git which files to skip
README.md                           // this file
```
Vivado creates other folders when you open or build the project (`.cache`, `.hw`, `.runs`, `.sim`, `.ip_user_files`). Those are ignored on purpose, so don't commit them.

---

## IP


## Common Problems
| Problem | Fix |
|---|---|
| Vivado says the board part is missing | Install the Basys3 board files (see First-Time Setup, step 1.4). |
| Vivado asks to upgrade the project | You're using a different Vivado version. Close it without upgrading and install 2025.2. |
| `git push` gets "permission denied" or a 403 error | You haven't accepted the collaborator invite yet, or you're signed in to a different GitHub account. |
| Your new file isn't on GitHub | Check that it's inside the repo folder and that you committed it. Run `git status` to see. |
| Git wants to commit lots of `.runs`, `.cache`, or `.log` files | Those should be ignored. Don't commit them. Ask before you change `.gitignore`. |