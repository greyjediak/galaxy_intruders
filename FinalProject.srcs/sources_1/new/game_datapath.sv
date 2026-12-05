`timescale 1ns / 1ps

//Datapath logic for the game states and advancements for the full FSMD
//screen is 640 x 480, coordinates are 10 bits wide
// The datapath and the renderer are the main visual controls for the game.
// game_pkg holds every sprite size plus sprite box rules.
// datapath holds movement, hit tracking, score, and alien death
// game renderer controls pixel color based on the game state


module game_datapath 
    import game_pkg::*;
(
    input logic clk,
    input logic rst,

    //Control signals
    input logic start_game,
    input logic step_en,    //Advance a sigle frame

    //Player inputs
    input logic cmd_left,
    input logic cmd_right,
    input logic cmd_shoot,
    
    // difficulty (from input_difficulty)
    input  logic [7:0] spawn_period,             // frames between new enemies
    input  logic [1:0] fall_speed,               // pixels per frame
    input  logic [1:0] asteroid_ratio,           // asteroids out of every 4 spawns (0 = none)

    output logic player_dead,   //status signal to controller
    output logic [9:0] player_x,    //player movement, y does not change

    output logic [N_ENEMY-1:0]          enemy_active,
    output logic [N_ENEMY-1:0]          enemy_type,     // ALIEN or ASTEROID
    output logic [N_ENEMY-1:0][9:0]     enemy_x, enemy_y,
    output logic [N_MISSILES-1:0]       missile_active,
    output logic [N_MISSILES-1:0][9:0]  missile_x, missile_y,
    output logic [15:0]                 score_bcd       // 4 BCD digits for seg7_score
);

    // randomly generate obstacles
    logic [15:0] rnd;
    rand_obstacle u_rand (.clk(clk), .rst(rst), .random(rnd));
    
    logic                        shoot_pending;
    logic [7:0]                  spawn_cnt, spawn_cnt_next;
    logic [9:0]                  player_x_next;
    logic [N_ENEMY-1:0]          enemy_active_next, enemy_type_next;
    logic [N_ENEMY-1:0][9:0]     enemy_x_next, enemy_y_next;
    logic [N_MISSILES-1:0]       missile_active_next;
    logic [N_MISSILES-1:0][9:0]  missile_x_next, missile_y_next;
    logic [15:0]                 score_bcd_next;
    logic                        player_dead_next;

    logic fired, spawned;

    // The game state only changes on step_en (once per frame, ~420,000 clocks apart), so the
    // collision checks are worked out ahead of time in three short registered stages that are
    // recomputed every clock. Each step_en then just applies the stored results.
    // All stages clear on rst/start_game so nothing from the previous game carries over.
    //   A: hit_mx, crash_mx, fall_mx       overlap and fall-off tests
    //   B: kill_e, kill_m, kill_pts        which missile destroys which enemy, points earned
    //   C: score_plus                      score_bcd + kill_pts in BCD
    logic [N_MISSILES-1:0][N_ENEMY-1:0] hit_mx;     // missile m overlaps enemy e
    logic [N_ENEMY-1:0]                 crash_mx;   // enemy e overlaps the rocket body
    logic [N_ENEMY-1:0]                 fall_mx;    // enemy e reaches the bottom this frame
    logic [N_ENEMY-1:0]                 kill_e, kill_e_c;
    logic [N_MISSILES-1:0]              kill_m, kill_m_c;
    logic [4:0]                         kill_pts;   // tens of points this frame (at most 8)
    int                                 kill_pts_c;
    logic [15:0]                        score_plus;

    // stage B logic: each missile destroys at most one enemy, each enemy is destroyed at most once,
    // and an enemy that falls off the bottom this frame can't be hit
    always_comb begin
        kill_e_c = '0;  kill_m_c = '0;  kill_pts_c = 0;
        for (int m = 0; m < N_MISSILES; m++)
            for (int e = 0; e < N_ENEMY; e++)
                if (!kill_m_c[m] && !kill_e_c[e] && hit_mx[m][e] && !fall_mx[e]) begin
                    kill_e_c[e] = 1'b1;
                    kill_m_c[m] = 1'b1;
                    kill_pts_c += (enemy_type[e] == ASTEROID) ? PTS_ASTEROID : PTS_ALIEN;
                end
    end

    always_ff @(posedge clk) begin
        if (rst || start_game) begin
            hit_mx     <= '0;
            crash_mx   <= '0;
            fall_mx    <= '0;
            kill_e     <= '0;
            kill_m     <= '0;
            kill_pts   <= '0;
            score_plus <= '0;
        end else begin
            // stage A
            for (int m = 0; m < N_MISSILES; m++)
                for (int e = 0; e < N_ENEMY; e++)
                    hit_mx[m][e] <= missile_active[m] && enemy_active[e] &&
                                    boxes_overlap(missile_x[m], missile_y[m], MISSILE_W, MISSILE_H,
                                                  enemy_x[e],   enemy_y[e],   ENEMY_W,   ENEMY_H);
            for (int e = 0; e < N_ENEMY; e++) begin
                crash_mx[e] <= enemy_active[e] &&
                               boxes_overlap(enemy_x[e], enemy_y[e], ENEMY_W, ENEMY_H,
                                             player_x,   PLAYER_Y,   PLAYER_W, PLAYER_BODY_H);
                fall_mx[e]  <= enemy_active[e] && (enemy_y[e] + fall_speed >= SCREEN_H - ENEMY_H);
            end
            // stage B
            kill_e   <= kill_e_c;
            kill_m   <= kill_m_c;
            kill_pts <= 5'(kill_pts_c);
            // stage C
            score_plus <= bcd_add_tens(score_bcd, kill_pts);
        end
    end

    always_comb begin
        // defaults: hold
        player_x_next       = player_x;
        enemy_active_next   = enemy_active;
        enemy_type_next     = enemy_type;
        enemy_x_next        = enemy_x;
        enemy_y_next        = enemy_y;
        missile_active_next = missile_active;
        missile_x_next      = missile_x;
        missile_y_next      = missile_y;
        spawn_cnt_next      = spawn_cnt;
        score_bcd_next      = score_bcd;
        player_dead_next    = player_dead;
        fired = 1'b0;  spawned = 1'b0;

        if (step_en) begin
            // 1. ROCKET: left/right, both held = stay, never leaves the screen
            if (cmd_left && !cmd_right && player_x >= PLAYER_SPEED)
                player_x_next = player_x - PLAYER_SPEED;
            else if (cmd_right && !cmd_left && player_x + PLAYER_SPEED <= SCREEN_W - PLAYER_W)
                player_x_next = player_x + PLAYER_SPEED;

            // 2. MISSILES: active ones fly up; a pending shot takes the first free slot
            for (int m = 0; m < N_MISSILES; m++) begin
                if (missile_active[m]) begin
                    if (missile_y[m] < MISSILE_SPEED) missile_active_next[m] = 1'b0;   // off the top (no wrap)
                    else                              missile_y_next[m] = missile_y[m] - MISSILE_SPEED;
                end else if (shoot_pending && !fired) begin
                    missile_active_next[m] = 1'b1;
                    missile_x_next[m]      = player_x + (PLAYER_W - MISSILE_W) / 2;  // rocket nose
                    missile_y_next[m]      = PLAYER_Y - MISSILE_H;
                    fired = 1'b1;
                end
            end

            // 3. ENEMIES FALL: an alien reaching the bottom ends the game (Not in current version), an asteroid just leaves
            for (int e = 0; e < N_ENEMY; e++)
                if (enemy_active[e]) begin
                    if (fall_mx[e]) begin
                        enemy_active_next[e] = 1'b0;
                        // originally game over when an alien missed, can add back in for speed of users on E-day
                        //if (enemy_type[e] == ALIEN) player_dead_next = 1'b1;
                    end else
                        enemy_y_next[e] = enemy_y[e] + fall_speed;
                end

            //
            if (spawn_cnt < spawn_period)
                spawn_cnt_next = spawn_cnt + 1'b1;
            else if (rnd[9:0] <= SCREEN_W - ENEMY_W) begin// x past the right edge: retry next frame
                for (int e = 0; e < N_ENEMY; e++)
                    if (!enemy_active[e] && !spawned) begin
                        enemy_active_next[e] = 1'b1;
                        enemy_type_next[e]   = (rnd[15:14] < asteroid_ratio) ? ASTEROID : ALIEN;
                        enemy_x_next[e]      = rnd[9:0];
                        enemy_y_next[e]      = '0;
                        spawned = 1'b1;
                    end
                if (spawned) spawn_cnt_next = '0;// all slots full: keep waiting
            end

            // 5. HITS: each missile can destroy one enemy; an enemy can only be destroyed once
            for (int e = 0; e < N_ENEMY; e++)
                if (kill_e[e]) enemy_active_next[e] = 1'b0;
            for (int m = 0; m < N_MISSILES; m++)
                if (kill_m[m]) missile_active_next[m] = 1'b0;
            if (kill_pts != 0) score_bcd_next = score_plus;

            // cRASH: any enemy touching the rocket body ends the game
            for (int e = 0; e < N_ENEMY; e++)
                if (crash_mx[e])
                    player_dead_next = 1'b1;
        end
    end

    // ---- registers ----
    always_ff @(posedge clk) begin
        if (rst || start_game) begin
            player_x       <= PLAYER_START_X;
            enemy_active   <= '0;
            enemy_type     <= '0;
            enemy_x        <= '0;
            enemy_y        <= '0;
            missile_active <= '0;
            missile_x      <= '0;
            missile_y      <= '0;
            spawn_cnt      <= '0;
            score_bcd      <= '0;
            player_dead    <= 1'b0;
        end else begin
            player_x       <= player_x_next;
            enemy_active   <= enemy_active_next;
            enemy_type     <= enemy_type_next;
            enemy_x        <= enemy_x_next;
            enemy_y        <= enemy_y_next;
            missile_active <= missile_active_next;
            missile_x      <= missile_x_next;
            missile_y      <= missile_y_next;
            spawn_cnt      <= spawn_cnt_next;
            score_bcd      <= score_bcd_next;
            player_dead    <= player_dead_next;
        end
    end

    // a shoot press can land between frames, so remember it until the next step
    always_ff @(posedge clk) begin
        if (rst || start_game) shoot_pending <= 1'b0;
        else if (cmd_shoot)    shoot_pending <= 1'b1;
        else if (step_en)      shoot_pending <= 1'b0;    // used (or dropped if all slots busy)
    end
endmodule