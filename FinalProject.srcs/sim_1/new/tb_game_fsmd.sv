`timescale 1ns / 1ps

/* Testbench for the game fsmd that integrates the datapath, controller, difficulty, and random logic
   Tests reset, IDLE -> BUSY -> DONE -> IDLE states, status LEDS, step_en advancements
   Tests the button and keyboard commands and every difficulty config
   Tests rocket movement, missiles, enemy behavior, BCD score
   Verifies the ways player can lose
   *Datapath random number generation is forced for tests to verify behavior, otherwise 
   linear feedback shift register test releases forced behavior and uses real random values

    Files needed to run include game_pkg, game_fsmd, game_controller, game_datapath, input_difficulty, rand_obstacle
    To Run: set tb_game_fsmd.sv as top in hierarchy
    -> Run Behavioral Simulation -> Run All to see full tests
*/

module tb_game_fsmd;
    import game_pkg::*;

    parameter bit LIVE_DIFFICULTY = 1'b1; //difficulty is reread every frame while BUSY
 
    logic clk, rst, frame_tick;
    logic [1:0] sw_diff;
    logic btn_left, btn_right, btn_shoot, btn_start, btn_reset;
    logic kb_left, kb_right, kb_shoot, kb_start, kb_reset;
    logic [9:0] player_x;
    logic [N_ENEMY-1:0] invader_alive, invader_type;
    logic [N_ENEMY-1:0][9:0] invader_x, invader_y;
    logic [N_MISSILES-1:0] active_missile;
    logic [N_MISSILES-1:0][9:0] missile_x, missile_y;
    logic [15:0] score_bcd;
    logic led_idle, led_busy, led_done;
    logic [1:0] diff_mode;

    localparam logic [9:0] expected_start_x = 10'd280;  //(640 - 80) / 2
    localparam logic [9:0] expected_max_x = 10'd560;  //640 - 80
    localparam logic [9:0] expected_speed = 10'd4;    //rocket pixels per frame
    localparam logic [9:0] expected_missile_x = 10'd318;  //280 + (80 - 4) / 2
    localparam logic [9:0] expected_missile_y = 10'd308;  //320 - 12
 
    //Command numbers used by set_cmd/pulse_cmd
    localparam int left = 0, right = 1, shoot = 2, start = 3, reset = 4;
 
    //Values forced onto rnd: [15:14] picks the enemy type, [9:0] is the spawn x
    localparam logic [15:0] no_spawn = 16'hFFFF;  //x = 1023 is off screen
    localparam logic [1:0]  pick_alien = 2'b11;  //3 is never below asteroid_ratio
    localparam logic [1:0]  pick_rock = 2'b00;   //asteroid whenever ratio > 0
 
    int errors = 0;
    
    game_fsmd dut ( //DUT instantiation
        .clk(clk), .rst(rst), .frame_tick(frame_tick), .sw_diff(sw_diff),
        .btn_left(btn_left), .btn_right(btn_right), .btn_shoot(btn_shoot),
        .btn_start(btn_start), .btn_reset(btn_reset),
        .kb_left(kb_left), .kb_right(kb_right), .kb_shoot(kb_shoot),
        .kb_start(kb_start), .kb_reset(kb_reset),
        .player_x(player_x),
        .invader_alive(invader_alive), .invader_type(invader_type),
        .invader_x(invader_x), .invader_y(invader_y),
        .active_missile(active_missile),
        .missile_x(missile_x), .missile_y(missile_y),
        .score_bcd(score_bcd),
        .led_idle(led_idle), .led_busy(led_busy), .led_done(led_done),
        .diff_mode(diff_mode)
    );

    //Generate simulated clock signal
    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    //Error output check
    task automatic check(
        input logic condition,
        input string message
    );

        if (condition !== 1'b1) begin
            $error("%s", message);
            errors++;
        end
    endtask

    //Frames between spawns
    function automatic logic [7:0] expected_period(
        input logic [1:0] d
    );
        case (d)
            2'b00: return 8'd90;
            2'b01: return 8'd60;
            2'b10: return 8'd40;
            default: return 8'd24;
        endcase
    endfunction
 
    //Pixels an enemy falls per frame
    function automatic logic [1:0] expected_fall(
        input logic [1:0] d
    );
        case (d)
            2'b00: return 2'd1;
            2'b01: return 2'd1;
            2'b10: return 2'd2;
            default: return 2'd3;
        endcase
    endfunction
 
    //Asteroid ratio spawns, Easy only makes aliens
    function automatic logic [1:0] expected_ratio(
        input logic [1:0] d
    );
        return (d == 2'b00) ? 2'd0 : 2'd2;
    endfunction
 
    logic [15:0] tb_rnd; //value forced onto the datapath random number
    int n_steps = 0; //number of clock edges where step_en was high
    logic check_en = 1'b0; //check enable after reset
 
    always @(posedge clk) begin
        if (dut.step_en === 1'b1) //call controller signal
            n_steps++;
    end
 
    //Check DUT to the controller rules on every falling edge
    always @(negedge clk) begin
        if (check_en) begin
            //Exactly one state LED is on at a time
            if ($countones({led_idle, led_busy, led_done}) != 1) begin
                $error("state LEDs wrong, idle=%0b busy=%0b done=%0b", led_idle, led_busy, led_done);
                errors++;
            end
 
            //The game only steps on a frame tick while BUSY and never during a reset
            if (dut.step_en !== (led_busy & frame_tick & ~(btn_reset | kb_reset))) begin
                $error("step_en mismatch, got %0b (busy=%0b frame_tick=%0b)", dut.step_en, led_busy, frame_tick);
                errors++;
            end
 
            //Difficulty is captured on start, and every frame while BUSY if live
            if (dut.capture_configuration !== ((led_idle & (btn_start | kb_start)) | (LIVE_DIFFICULTY & led_busy & frame_tick & ~(btn_reset | kb_reset)))) begin
                $error("capture_configuration mismatch, got %0b", dut.capture_configuration);
                errors++;
            end
        end
    end
 
    //Wait n clocks, inputs are driven just after posedge so they never race the negedge checker
    task automatic wait_clks(
        input int n
    );
        repeat (n) @(posedge clk);
        #1;
    endtask
 
    //Drive one command from the buttons or the keyboard
    task automatic set_cmd(
        input int cmd,
        input logic use_kb,
        input logic value
    );
        case (cmd)
            left: begin
                if (use_kb) 
                    kb_left  = value; 
                else 
                    btn_left  = value;
            end
            right: begin 
                if (use_kb) 
                    kb_right = value; 
                else 
                    btn_right = value;
            end
            shoot: begin
                if (use_kb) 
                    kb_shoot = value; 
                else 
                    btn_shoot = value;
            end
            start: begin
                if (use_kb) 
                    kb_start = value; 
                else 
                    btn_start = value;
            end
            reset: begin
                if (use_kb) 
                    kb_reset = value; 
                else 
                    btn_reset = value;
            end
            default: $fatal(1, "unknown command %0d", cmd);
        endcase
    endtask
 
    //One clock wide command pulse, like button_input and keeb_decoder produce
    task automatic pulse_cmd(
        input int cmd,
        input logic use_kb
    );
        wait_clks(1);
        set_cmd(cmd, use_kb, 1'b1);
        wait_clks(1);
        set_cmd(cmd, use_kb, 1'b0);
        wait_clks(1);
    endtask
 
    //Run n video frames. The gap after each tick lets the 3 stage collision pipeline settle
    task automatic frames(
        input int n
    );
        repeat (n) begin
            wait_clks(1);
            frame_tick = 1'b1;
            wait_clks(1);
            frame_tick = 1'b0;
            wait_clks(6);
        end
    endtask
 
    task automatic set_rnd(
        input logic [15:0] value
    );
        tb_rnd = value;
        force dut.u_dp.rnd = tb_rnd;  //force test specific value of tb_rnd
    endtask
 
    //Step frames until one new enemy appears, then block any further spawns
    task automatic spawn_enemy(
        input logic [9:0] x,
        input logic [1:0] pick
    );
        int prev, n;
        prev = $countones(invader_alive);
        n = 0;
        set_rnd({pick, 4'b0000, x});

        while ($countones(invader_alive) == prev && n < 200) begin
            frames(1);
            n++;
        end

        set_rnd(no_spawn);
        check($countones(invader_alive) == prev + 1,
              $sformatf("Timeout: no enemy spawned at x=%0d within 200 frames", x));
    endtask
 
    task automatic fire(
        input logic use_kb
    );
        pulse_cmd(shoot, use_kb);
        frames(1);
    endtask
 
    //Step frames until enemy slot is gone
    task automatic run_until_gone(
        input int e,
        input int max_frames
    );
        int n;
        n = 0;
        while (invader_alive[e] === 1'b1 && n < max_frames) begin
            frames(1);
            n++;
        end
        check(invader_alive[e] !== 1'b1,
              $sformatf("Timeout: enemy %0d still alive after %0d frames", e, max_frames));
    endtask
 
    //Step frames until DONE, return how many frames it took and whether it gave up
    task automatic run_until_done(
        input int max_frames,
        output int n,
        output logic timed_out
    );
        n = 0;
        while (led_done !== 1'b1 && n < max_frames) begin
            frames(1);
            n++;
        end
        timed_out = (led_done !== 1'b1);
    endtask
 
    //Compare the state LEDs, exp = {idle, busy, done}
    task automatic check_state(
        input logic [2:0] exp,
        input string name
    );
        check({led_idle, led_busy, led_done} === exp,
              $sformatf("%s: expected LEDs idle/busy/done=%0b, got %0b%0b%0b", name, exp, led_idle, led_busy, led_done));
    endtask
 
    //Datapath values right after a clear
    task automatic check_cleared(
        input string name
    );
        check(player_x === expected_start_x && score_bcd === 16'h0000 && invader_alive === '0 && active_missile === '0 && dut.player_dead === 1'b0,
              $sformatf("%s: datapath not cleared (x=%0d score=%0h enemies=%0b missiles=%0b)", name, player_x, score_bcd, invader_alive, active_missile));
    endtask
 
    //Switches pass through a 2 FF synchronizer, so let them settle before start
    task automatic start_game_with(
        input logic [1:0] diff,
        input logic use_kb
    );
        sw_diff = diff;
        wait_clks(4);
        pulse_cmd(start, use_kb);
    endtask
 
    //Stand in for the datapath reporting that the player died
    task automatic kill_player();
        wait_clks(1);
        force dut.player_dead = 1'b1;
        wait_clks(1);
        release dut.player_dead;
        wait_clks(1);
    endtask
 
    //In-game reset back to IDLE
    task automatic quit_game();
        pulse_cmd(reset, 1'b0);
        if (led_idle !== 1'b1)
            pulse_cmd(reset, 1'b0);
    endtask
 
    int snap_steps, n;  //snapshot of n_steps and counter
    logic [9:0] y0; //prev enemy y position
    logic [1:0] expected_mode;
    logic ok, timed_out;
 
    // Test sequence
    initial begin
        rst = 1'b1; //Defaults
        frame_tick = 1'b0;
        sw_diff = 2'b00;
        {btn_left, btn_right, btn_shoot, btn_start, btn_reset} = '0;
        {kb_left, kb_right, kb_shoot, kb_start, kb_reset} = '0;
        set_rnd(no_spawn);
 
        //Initial reset
        wait_clks(5);
        rst = 1'b0;
        wait_clks(1);
        check_en = 1'b1;
 
        //Test 1: Reset values //
        check_state(3'b100, "After reset");
        check_cleared("After reset");
        check(diff_mode === 2'b00, $sformatf("After reset expected diff_mode=00, got %0b", diff_mode));
 
        //Check nothing advances while IDLE
        snap_steps = n_steps;
        pulse_cmd(shoot, 1'b0);
        set_cmd(left, 1'b0, 1'b1);
        frames(5);
        set_cmd(left, 1'b0, 1'b0);
        check(n_steps == snap_steps, "Game steps ran in IDLE");
        check_cleared("Commands in IDLE");
        pulse_cmd(reset, 1'b0);
        check_state(3'b100, "Reset command in IDLE");
 
        //Test 3 + Test 5: Normal transaction completion + 
        //Behavior when request or config is chanegd during active operation //
        //Button start, one step per frame, extra starts ignored
        start_game_with(2'b00, 1'b0);
        check_state(3'b010, "Button start");
        check_cleared("New game");
        snap_steps = n_steps;
        frames(10);
        check(n_steps - snap_steps == 10,
              $sformatf("Expected 10 game steps in 10 frames, got %0d", n_steps - snap_steps));
        pulse_cmd(start, 1'b0);
        pulse_cmd(start, 1'b1);
        check_state(3'b010, "Start commands in BUSY");
 
        //Death goes to DONE and the game freezes
        kill_player();
        check_state(3'b001, "After player_dead");
        snap_steps = n_steps;
        frames(5);
        check(n_steps == snap_steps, "Game steps ran in DONE");
        sw_diff = 2'b11;
        frames(2);
        check(diff_mode === 2'b00, "Switches changed diff_mode in DONE");
        check_state(3'b001, "DONE with no command");
        pulse_cmd(start, 1'b0);
        check_state(3'b100, "Start in DONE");
        check_cleared("Leaving DONE");
 
        //Test 4: Second game/valid transaction without rst, keyboard start and keyboard reset
        start_game_with(2'b10, 1'b1);
        check_state(3'b010, "Keyboard start");
        check_cleared("Second game start");
        kill_player();
        check_state(3'b001, "Second game death");
        pulse_cmd(reset, 1'b1);
        check_state(3'b100, "Keyboard reset in DONE");
 
        //Test 2: every difficulty setting/runtime configuration
        for (int d = 0; d < 4; d++) begin
            start_game_with(2'(d), d[0]);
            check(diff_mode === 2'(d) && dut.spawn_period === expected_period(2'(d)) && dut.fall_speed === expected_fall(2'(d)) && dut.asteroid_ratio === expected_ratio(2'(d)),
                  $sformatf("Difficulty %0d config wrong: period=%0d speed=%0d ratio=%0d", d, dut.spawn_period, dut.fall_speed, dut.asteroid_ratio));
 
            //First enemy shows up after spawn_period frames of counting, plus the spawn frame
            set_rnd({pick_rock, 4'b0000, 10'd0});
            n = 0;

            while (invader_alive === '0 && n < 200) begin
                frames(1);
                n++;
            end

            set_rnd(no_spawn);
            check(n == expected_period(2'(d)) + 1,
                  $sformatf("Difficulty %0d: expected first spawn on frame %0d, got %0d", d, expected_period(2'(d)) + 1, n));
            check(invader_type[0] === ((d == 0) ? ALIEN : ASTEROID),
                  $sformatf("Difficulty %0d: wrong enemy type", d));
            check(invader_y[0] === 10'd0,
                  $sformatf("Expected enemy to enter at y=0, got %0d", invader_y[0]));
            frames(1);
            check(invader_y[0] === 10'(expected_fall(2'(d))),
                  $sformatf("Difficulty %0d: expected enemy to fall %0d, got %0d", d, expected_fall(2'(d)), invader_y[0]));
 
            pulse_cmd(reset, d[0]);
            check_state(3'b100, "Reset command in BUSY");
            check_cleared("In-game reset");
        end
 
        //Test 5: Switch change during a game
        start_game_with(2'b00, 1'b0);
        spawn_enemy(10'd0, pick_alien);
        sw_diff = 2'b10;
        wait_clks(5);
        check(diff_mode === 2'b00, "Switches changed diff_mode between frames");
        y0 = invader_y[0];
        frames(1);
        expected_mode = LIVE_DIFFICULTY ? 2'b10 : 2'b00;
        check(diff_mode === expected_mode,
              $sformatf("After a frame expected diff_mode=%0b, got %0b", expected_mode, diff_mode));
        check(invader_y[0] === y0 + 10'd1, "The frame that captures the switch should use the old speed");
        frames(1);
        check(invader_y[0] === y0 + 10'd1 + 10'(expected_fall(expected_mode)), "The next frame should use the new configuration");
        quit_game();
 
        //Reset and death in the same cycle; reset wins
        start_game_with(2'b01, 1'b0);
        wait_clks(1);
        btn_reset = 1'b1;
        force dut.player_dead = 1'b1;
        wait_clks(1);
        btn_reset = 1'b0;
        release dut.player_dead;
        wait_clks(1);
        check_state(3'b100, "Reset and player_dead together");
 
        //Check board reset in the middle of a game
        start_game_with(2'b11, 1'b0);
        spawn_enemy(10'd100, pick_alien);
        fire(1'b0);
        rst = 1'b1;
        wait_clks(2);
        rst = 1'b0;
        wait_clks(1);
        check_state(3'b100, "After mid-game reset");
        check(diff_mode === 2'b00, $sformatf("After mid-game rst expected diff_mode=00, got %0b", diff_mode));
        check_cleared("After mid-game reset");
 
        //Test 6: Boundary cases
        //Rocket movement and edges, k = 0 buttons, k = 1 keyboard
        for (int k = 0; k < 2; k++) begin
            start_game_with(2'b00, k[0]);
 
            set_cmd(left, k[0], 1'b1);
            frames(1);
            check(player_x === expected_start_x - expected_speed,
                  $sformatf("One frame left: expected x=%0d, got %0d", expected_start_x - expected_speed, player_x));
            frames(100);
            check(player_x === 10'd0, $sformatf("Left edge: expected x=0, got %0d", player_x));
            set_cmd(left, k[0], 1'b0);
 
            set_cmd(right, k[0], 1'b1);
            frames(1);
            check(player_x === expected_speed,
                  $sformatf("One frame right: expected x=%0d, got %0d", expected_speed, player_x));
            frames(200);
            check(player_x === expected_max_x,
                  $sformatf("Right edge: expected x=%0d, got %0d", expected_max_x, player_x));
 
            set_cmd(left, k[0], 1'b1);
            frames(5);
            check(player_x === expected_max_x, "Left and right held together should not move");
            set_cmd(left, k[0], 1'b0);
            set_cmd(right, k[0], 1'b0);
 
            quit_game();
        end
 
        //Check missile launch, flight, and removal at the top
        start_game_with(2'b00, 1'b0);
        pulse_cmd(shoot, 1'b0);
        check(active_missile === '0, "Missile should wait for a frame before launching");
        frames(1);
        check(active_missile === 4'b0001 && missile_x[0] === expected_missile_x && missile_y[0] === expected_missile_y,
              $sformatf("Missile launch: expected (%0d, %0d), got (%0d, %0d)", expected_missile_x, expected_missile_y, missile_x[0], missile_y[0]));
        frames(1);
        check(missile_y[0] === expected_missile_y - 10'd8,
              $sformatf("Missile should move up 8 per frame, y=%0d", missile_y[0]));
        frames(37);
        check(active_missile[0] === 1'b1 && missile_y[0] === 10'd4,
              $sformatf("Expected missile at y=4, got %0d", missile_y[0]));
        frames(1);
        check(active_missile === '0, "Missile should be removed at the top, not wrap");
        quit_game();
 
        //Four missile slots, a fifth shot is dropped
        start_game_with(2'b00, 1'b1);
        repeat (4) fire(1'b1);
        check(active_missile === 4'b1111,
              $sformatf("Expected four missiles in flight, got %0b", active_missile));
        fire(1'b1);
        check(active_missile === 4'b1111, "Fifth shot disturbed the missiles in flight");
        frames(60);
        check(active_missile === '0, "Dropped shot was fired later");
        quit_game();
 
        //Hits and score; asteroid = 20, alien = 10
        start_game_with(2'b10, 1'b0);
        spawn_enemy(10'd288, pick_rock);
        check(invader_type[0] === ASTEROID, "Expected an asteroid");
        fire(1'b0);
        run_until_gone(0, 40);
        check(invader_alive === '0 && active_missile === '0, "Asteroid and missile were not removed");
        check(score_bcd === 16'h0020, $sformatf("Asteroid hit: expected score 0020, got %0h", score_bcd));
        spawn_enemy(10'd288, pick_alien);
        fire(1'b0);
        run_until_gone(0, 40);
        check(score_bcd === 16'h0030, $sformatf("Alien hit: expected score 0030, got %0h", score_bcd));
        check_state(3'b010, "After hits");
        quit_game();
 
        //One enemy only uses up one missile
        start_game_with(2'b00, 1'b0);
        spawn_enemy(10'd288, pick_alien);
        fire(1'b0);
        fire(1'b0);
        run_until_gone(0, 40);
        check($countones(active_missile) == 1, "Second missile should keep flying");
        check(score_bcd === 16'h0010, $sformatf("Expected score 0010, got %0h", score_bcd));
        quit_game();
 
        //Easy game: score a kill, then an alien reaches the bottom
        start_game_with(2'b00, 1'b0);
        spawn_enemy(10'd288, pick_alien);
        fire(1'b0);
        run_until_gone(0, 40);
        check(score_bcd === 16'h0010,
                $sformatf("Expected score 0010 after kill, got %0h", score_bcd));

        spawn_enemy(10'd0, pick_alien);
        run_until_gone(0, 500);

        // Alien should disappear, but the game should continue
        check(invader_alive[0] === 1'b0, "Alien should disappear after reaching the bottom");
        check_state(3'b010, "Alien reaching the bottom should not end the game");
        check(dut.player_dead === 1'b0, "Alien reaching the bottom incorrectly killed the player");

        frames(5);
        check_state(3'b010, "Game should remain BUSY after alien leaves");
        check(score_bcd === 16'h0010,
                $sformatf("Expected score 0010 to hold, got %0h", score_bcd));

        quit_game();
        
        //Second full game without rst, Hard: asteroid leaving is harmless, collision ends it
        start_game_with(2'b10, 1'b1);
        check_state(3'b010, "Second full game");
        check_cleared("Second full game start");
        spawn_enemy(10'd0, pick_rock);
        frames(207);
        check(invader_alive[0] === 1'b1 && invader_y[0] === 10'd414,
              $sformatf("Expected asteroid at y=414, got %0d", invader_y[0]));
        frames(1);
        check(invader_alive === '0, "Asteroid should leave the screen");
        check_state(3'b010, "Asteroid leaving the screen");
        spawn_enemy(10'd280, pick_rock);
        run_until_done(300, n, timed_out);
        check(!timed_out, "Timeout: collision did not end the Hard game within 300 frames");
        check_state(3'b001, "Collision with the rocket");
        check(invader_y[0] >= 10'd257 && invader_y[0] <= 10'd260,
              $sformatf("Expected death at first contact (y 257-260), got y=%0d", invader_y[0]));
        pulse_cmd(reset, 1'b1);
        check_state(3'b100, "Reset after Hard game");
 
         //LFSR, verifies random value placements on easy mode, runs for 1000 frames
        //Checks enemies appear, none spawn off-screen, Easy mode spawns aliens only
        release dut.u_dp.rnd;
        rst = 1'b1; //reload the LFSR seed so it does not continue from the forced value
        wait_clks(2);
        rst = 1'b0;
        wait_clks(1);
        start_game_with(2'b00, 1'b0);
        ok = 1'b1;
        n = 0;
        
        repeat (300) begin
            frames(1);
            for (int e = 0; e < N_ENEMY; e++)
                if (invader_alive[e]) begin
                    n++;
                    if (invader_x[e] > 10'd576 || invader_type[e] !== ALIEN)
                        ok = 1'b0;
                end
        end
        
        check(n > 0, "The LFSR produced no enemies");
        check(ok, "An LFSR enemy was off screen or not an alien");
        quit_game();
 
        //BCD score helper; carries and saturation
        check(bcd_add_tens(16'h0090, 1) === 16'h0100, "BCD carry into hundreds failed");
        check(bcd_add_tens(16'h0990, 2) === 16'h1010, "BCD carry into thousands failed");
        check(bcd_add_tens(16'h9990, 1) === 16'h9990, "Score should saturate at 9990");
 
        //Test 7: Timeout
        //A game with no enemies never ends, the wait must give up
        set_rnd(no_spawn);
        start_game_with(2'b00, 1'b0);
        run_until_done(50, n, timed_out);
        check(timed_out === 1'b1 && n == 50,
              $sformatf("Bounded wait should give up after 50 frames, gave up after %0d", n));
        check_state(3'b010, "Game with no enemies");
        quit_game();
 
        //Summary
        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED with %0d error(s)", errors);
        $finish;
    end
 
    // full run takes under 1 ms, so 5 ms means something is stuck
    initial begin
        #5_000_000;
        $error("Timeout: testbench ran past 5 ms");
        errors++;
        $display("TEST FAILED with %0d error(s)", errors);
        $finish;
    end

endmodule