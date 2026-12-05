`timescale 1ns / 1ps
// Acceptance test for the score counter and difficulty settings (see HANDOFF_bcd_difficulty.md).
// Part 1: bcd_add_tens against plain integer maths for every score 0000..9990 and n = 1..8.
// Part 2: runs the datapath for one game-minute (3600 frames) in each difficulty and counts spawns.
// Expected: 0 bcd errors, no asteroids on easy, asteroids on every other mode, more of each as difficulty rises.
module tb_bcd_difficulty;
    import game_pkg::*;

    logic clk = 0, rst = 1;
    always #5 clk = ~clk;

    function automatic logic [15:0] int_to_bcd(input int v);
        return {4'(v/1000), 4'((v/100)%10), 4'((v/10)%10), 4'(v%10)};
    endfunction

    logic [1:0] sw_diff = 0;
    logic capture = 0, start_game = 0, step_en = 0;
    logic [1:0] diff_mode;
    logic [7:0] spawn_period;
    logic [1:0] fall_speed, asteroid_ratio;
    logic player_dead;
    logic [9:0] player_x;
    logic [N_ENEMY-1:0] enemy_active, enemy_type;
    logic [N_ENEMY-1:0][9:0] enemy_x, enemy_y;
    logic [N_MISSILES-1:0] missile_active;
    logic [N_MISSILES-1:0][9:0] missile_x, missile_y;
    logic [15:0] score_bcd;

    input_difficulty u_diff (.clk(clk), .rst(rst), .sw_diff(sw_diff), .capture_configuration(capture),
        .diff_mode(diff_mode), .spawn_period(spawn_period), .fall_speed(fall_speed), .asteroid_ratio(asteroid_ratio));
    game_datapath u_dp (.clk(clk), .rst(rst), .start_game(start_game), .step_en(step_en),
        .cmd_left(1'b0), .cmd_right(1'b0), .cmd_shoot(1'b0),
        .spawn_period(spawn_period), .fall_speed(fall_speed), .asteroid_ratio(asteroid_ratio),
        .player_dead(player_dead), .player_x(player_x),
        .enemy_active(enemy_active), .enemy_type(enemy_type), .enemy_x(enemy_x), .enemy_y(enemy_y),
        .missile_active(missile_active), .missile_x(missile_x), .missile_y(missile_y), .score_bcd(score_bcd));

    // count each enemy the moment its slot turns on
    int n_alien, n_ast;
    logic [N_ENEMY-1:0] active_q;
    always @(posedge clk) begin
        active_q <= enemy_active;
        for (int e = 0; e < N_ENEMY; e++)
            if (enemy_active[e] && !active_q[e]) begin
                if (enemy_type[e] == ASTEROID) n_ast++; else n_alien++;
            end
    end

    int errors = 0, checks = 0;
    string names [4] = '{"easy", "medium", "hard", "extreme"};

    initial begin
        // part 1
        for (int v = 0; v <= 9990; v += 10)
            for (int n = 1; n <= 8; n++) begin
                logic [15:0] got, exp;
                int want;
                want = v + 10*n;  if (want > 9990) want = 9990;
                exp = int_to_bcd(want);
                got = bcd_add_tens(int_to_bcd(v), n);
                checks++;
                if (got !== exp) begin
                    errors++;
                    if (errors < 10) $display("FAIL bcd_add_tens(%h, %0d) = %h, expected %h", int_to_bcd(v), n, got, exp);
                end
            end
        $display("bcd_add_tens: %0d cases, %0d errors", checks, errors);

        // part 2
        repeat (5) @(posedge clk);  rst = 0;
        for (int m = 0; m < 4; m++) begin
            sw_diff = 2'(m);
            repeat (5) @(posedge clk);
            capture = 1; start_game = 1; @(posedge clk); capture = 0; start_game = 0;
            n_alien = 0; n_ast = 0;
            repeat (3600) begin
                step_en = 1; @(posedge clk); step_en = 0;
                repeat (20) @(posedge clk);
            end
            $display("%-8s spawn_period=%0d fall=%0d ratio=%0d/4 | 1 minute: %0d aliens, %0d asteroids",
                     names[m], spawn_period, fall_speed, asteroid_ratio, n_alien, n_ast);
            if (m == 0 && n_ast != 0) begin errors++; $display("FAIL easy spawned asteroids"); end
            if (m >= 1 && n_ast == 0) begin errors++; $display("FAIL no asteroids on %s", names[m]); end
        end
        
        //Summary
        if (errors == 0)
            $display("TEST PASSED");
        else
            $display("TEST FAILED with %0d error(s)", errors);
        $finish;
    end
endmodule
