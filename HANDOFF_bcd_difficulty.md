# Handoff: score counter and difficulty settings

Two pieces are left before the full game (`galaxy_top`) builds and plays. Everything else is written and tested: the keyboard, VGA, sprites, movement, shooting, spawning, hits, and crashes.

| Piece | File | What it does |
|---|---|---|
| 1. Score counter | `FinalProject.srcs/sources_1/new/game_pkg.sv` | Adds points to the score, which is stored as 4 decimal (BCD) digits |
| 2. Difficulty settings | `FinalProject.srcs/sources_1/new/input_difficulty.sv` | Turns `sw[1:0]` into how often enemies appear, how fast they fall, and how many are asteroids |

The code below has already been checked. With both pieces in place, `galaxy_top` builds with no errors, and the test in step 3 passes.

---

## 1. Score counter: `bcd_add_tens` in `game_pkg.sv`

### What it needs to do
The score is a 16-bit value holding 4 decimal digits, 4 bits each. This format is called BCD (binary-coded decimal).

| Bits | Digit |
|---|---|
| `[15:12]` | thousands |
| `[11:8]` | hundreds |
| `[7:4]` | tens |
| `[3:0]` | ones (always 0, because every score is a multiple of 10) |

`seg7_score` shows each 4-bit group as one digit, so every group must stay between 0 and 9.

The datapath already calls the function once per frame, at `game_datapath.sv` line 133:

```systemverilog
if (kills != 0) score_bcd_next = bcd_add_tens(score_bcd, kills);
```

`kills` counts tens of points: an alien adds 1 (`PTS_ALIEN`) and an asteroid adds 2 (`PTS_ASTEROID`). Up to 4 missiles can hit in the same frame, so `kills` can be as large as 8.

The rules:
1. Add `n` to the tens digit.
2. If the tens digit passes 9, subtract 10 and add 1 to hundreds. Do the same from hundreds into thousands.
3. Leave the ones digit unchanged.
4. If the result would go past 9990, return 9990.

| Score in | `n` | Score out |
|---|---|---|
| `0000` | 1 | `0010` |
| `0090` | 1 | `0100` |
| `0080` | 8 | `0160` |
| `0990` | 2 | `1010` |
| `9990` | 1 | `9990` |

### The code
In `game_pkg.sv`, replace the line `// add score keeper?` (just above `endpackage`) with:

```systemverilog
    // Add n tens to a 4-digit BCD score (n = 1 adds 10 points). n is at most 8 per frame.
    // Carries ripple tens -> hundreds -> thousands; the ones digit is always 0. Stops at 9990.
    function automatic logic [15:0] bcd_add_tens(input logic [15:0] s, input int n);
        int tens, hundreds, thousands;
        tens      = s[7:4] + n;
        hundreds  = s[11:8];
        thousands = s[15:12];
        if (tens > 9)      begin tens -= 10;      hundreds++;  end
        if (hundreds > 9)  begin hundreds -= 10;  thousands++; end
        if (thousands > 9) return 16'h9990;
        return {4'(thousands), 4'(hundreds), 4'(tens), s[3:0]};
    endfunction
```

Why one subtraction is enough: the tens digit is at most 9 and `n` is at most 8, so the sum is at most 17. A carry can only ever be 1. `4'(x)` keeps the low 4 bits of `x`.

---

## 2. Difficulty settings: `input_difficulty.sv`

### What it needs to do
Keep the switch synchronizer and the `capture_configuration` latch exactly as they are. The difficulty is read from `sw[1:0]` once, when the game starts.

Replace the old `step_period` output with three outputs. `game_fsmd` already connects them, and `game_datapath` already uses them.

| Output | Width | Meaning |
|---|---|---|
| `spawn_period` | `[7:0]` | Frames between new enemies (60 frames = 1 second) |
| `fall_speed` | `[1:0]` | Pixels each enemy falls per frame |
| `asteroid_ratio` | `[1:0]` | How many out of every 4 new enemies are asteroids. 0 = aliens only, 2 = half |

Each mode is set as follows:

| `sw[1:0]` | Mode | `spawn_period` | `fall_speed` | `asteroid_ratio` | In 1 minute (measured) |
|---|---|---|---|---|---|
| `00` | Easy: aliens only | 90 (1.5 s) | 1 | 0 | 39 aliens, 0 asteroids |
| `01` | Medium: aliens + asteroids | 60 (1 s) | 1 | 2 | 25 aliens, 33 asteroids |
| `10` | Hard: more of each | 40 (0.67 s) | 2 | 2 | 39 aliens, 46 asteroids |
| `11` | Extreme: more of each | 24 (0.4 s) | 3 | 2 | 72 aliens, 67 asteroids |

Hard and extreme give more of *both* kinds because enemies appear faster while the mix stays about half and half. At most 8 enemies can be on screen at once (`N_ENEMY` in `game_pkg`). The mix is random, so the counts vary a little from run to run.

To retune the game, only change the numbers in the `case`.

### The code
Replace the whole file with:

```systemverilog
`timescale 1ns / 1ps

//runtime configuration using sw[1:0] to determine game difficulty
//the input switches are synchronized using 2 FFs as they occur outside of the Basys3 clock
//easy = aliens only, medium = aliens + asteroids, hard and extreme = more of each

module input_difficulty (
    input logic clk,
    input logic rst,    //active high synchronous reset
    input logic [1:0] sw_diff,  //Basys3 switches sw[1:0]
    input logic capture_configuration, //Capture switch configuration on game start
    output logic [1:0] diff_mode,
    output logic [7:0] spawn_period,    //frames between new enemies (60 frames = 1 s)
    output logic [1:0] fall_speed,      //pixels each enemy falls per frame
    output logic [1:0] asteroid_ratio   //asteroids out of every 4 spawns (0 = aliens only)
);
    // ASYNC_REG keeps synchronizer registers intact and physically close to resolve metastability
    (* ASYNC_REG = "TRUE" *) logic [1:0] sw_meta, sw_sync;

    always_ff @(posedge clk) begin
        if (rst) begin
            sw_meta <= '0;
            sw_sync <= '0;
            diff_mode <= '0;
        end
        else begin
            sw_meta <= sw_diff;
            sw_sync <= sw_meta;
        if (capture_configuration)
            diff_mode <= sw_sync;
        end
    end

    // Game difficulty logic for each switch configuration
    always_comb begin
        case (diff_mode)
            2'b00: begin spawn_period = 8'd90; fall_speed = 2'd1; asteroid_ratio = 2'd0; end // Easy: aliens only, 1 enemy per 1.5 s
            2'b01: begin spawn_period = 8'd60; fall_speed = 2'd1; asteroid_ratio = 2'd2; end // Medium: half aliens, half asteroids, 1 per 1 s
            2'b10: begin spawn_period = 8'd40; fall_speed = 2'd2; asteroid_ratio = 2'd2; end // Hard: 1 per 0.67 s, falls 2x as fast
            2'b11: begin spawn_period = 8'd24; fall_speed = 2'd3; asteroid_ratio = 2'd2; end // Extreme: 1 per 0.4 s, falls 3x as fast
            default: begin spawn_period = 8'd60; fall_speed = 2'd1; asteroid_ratio = 2'd2; end
        endcase
    end
endmodule
```

---

## 3. Check your work

### In simulation
1. In Vivado's Sources panel, under **Simulation Sources**, add `FinalProject.srcs/sim_1/new/tb_bcd_difficulty.sv` if it isn't listed. Right-click it and choose **Set as Top**.
2. Click **Run Simulation → Run Behavioral Simulation**, then **Run All**.
3. The Tcl console should show:

```
bcd_add_tens: 8000 cases, 0 errors
    easy spawn_period=90 fall=1 ratio=0/4 | 1 minute: 39 aliens, 0 asteroids
  medium spawn_period=60 fall=1 ratio=2/4 | 1 minute: 25 aliens, 33 asteroids
    hard spawn_period=40 fall=2 ratio=2/4 | 1 minute: 39 aliens, 46 asteroids
 extreme spawn_period=24 fall=3 ratio=2/4 | 1 minute: 72 aliens, 67 asteroids
ALL CHECKS PASSED
```

### On the board
1. Under **Design Sources**, make sure these files are listed: `galaxy_top.sv`, `alien1.mem`, `asteroid.mem`, `stars.mem`, `rocket_blue.mem` and `flame_4_frame.mem`. If a `.mem` file is missing, its sprite draws as black squares.
2. Right-click `galaxy_top` → **Set as Top**, then generate the bitstream and program the board.
3. Set `sw[1:0]`, then press **Enter** (or `btnD`) to start.
   - Controls: ←/→ (or A/D, or `btnL`/`btnR`) move, Space (or `btnU`) shoots, Esc (or `btnC`) resets.
   - LEDs: `led[0]` idle, `led[1]` playing, `led[2]` game over. `led[15:14]` show the difficulty that was captured.
4. Check that easy shows only aliens and that medium and above add asteroids. When you lose, the score appears on the 7-segment display.

## If something goes wrong
| Symptom | Likely cause |
|---|---|
| `cannot find port 'spawn_period'` (or `fall_speed`, `asteroid_ratio`) | `input_difficulty.sv` still has the old `step_period` output |
| `bcd_add_tens` is undefined | The function isn't inside `package game_pkg ... endpackage` |
| The 7-seg shows blanks or wrong digits | A digit went above 9. Re-check the carry steps |
| Asteroids on easy | `asteroid_ratio` isn't 0 for `2'b00` |
| The difficulty doesn't change | Change the switches *before* pressing Enter; they're only read at game start |
