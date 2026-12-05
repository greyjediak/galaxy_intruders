`timescale 1ns / 1ps

//top level module to combine controller, datapath, difficulty configurations

module game_fsmd 
    import game_pkg::*;
(
    input logic clk,
    input logic rst,    //synchronous active high
    input logic frame_tick,
    input logic [1:0] sw_diff,  //Basys3 sw[1:0]

    input logic btn_left,
    input logic btn_right,
    input logic btn_shoot,
    input logic btn_start,
    input logic btn_reset,

    //keyboard placeholders until connected fully
    input logic kb_left,    //A or left arrow
    input logic kb_right,   //D or right arrow
    input logic kb_shoot,   //space
    input logic kb_start,   //enter
    input logic kb_reset,    //esc

    //the sprite/VGA logic
    output logic [9:0] player_x,    //Ship y does not change
    output logic [N_ENEMY-1:0] invader_alive,
    output logic [N_ENEMY-1:0] invader_type,
    output logic [N_ENEMY-1:0][9:0] invader_x,
    output logic [N_ENEMY-1:0][9:0] invader_y,
    output logic [N_MISSILES-1:0] active_missile,
    output logic [N_MISSILES-1:0][9:0] missile_x,
    output logic [N_MISSILES-1:0][9:0] missile_y,

    //seg7_score and the LEDs
    output logic [15:0] score_bcd,
    output logic led_idle,
    output logic led_busy,
    output logic led_done, //Also connect to seg7_score display

    //Visibility of the captured configuration
    output logic [1:0] diff_mode
);
    logic cmd_left, cmd_right, cmd_shoot, cmd_start, cmd_reset;
    logic start_game, capture_configuration, step_en, player_dead;
    logic [7:0] spawn_period;
    logic [1:0] fall_speed, asteroid_ratio;

    assign cmd_left = btn_left  | kb_left;
    assign cmd_right = btn_right | kb_right;
    assign cmd_shoot = btn_shoot | kb_shoot;
    assign cmd_start = btn_start | kb_start;
    assign cmd_reset = btn_reset | kb_reset;

    game_controller u_ctrl (
        .clk(clk),
        .rst(rst),
        .frame_tick(frame_tick),
        .cmd_start(cmd_start),
        .cmd_reset(cmd_reset),
        .player_dead(player_dead),
        .start_game(start_game),
        .capture_configuration(capture_configuration),
        .step_en(step_en),
        .led_idle(led_idle),
        .led_busy(led_busy),
        .led_done(led_done)
    );

    input_difficulty u_diff (
        .clk(clk),
        .rst(rst),
        .sw_diff(sw_diff),
        .capture_configuration(capture_configuration),
        .diff_mode(diff_mode),
        .spawn_period(spawn_period),
        .fall_speed(fall_speed),
        .asteroid_ratio(asteroid_ratio)
    );

    game_datapath u_dp (
        .clk(clk),
        .rst(rst),
        .start_game(start_game),
        .step_en(step_en),
        .cmd_left(cmd_left),
        .cmd_right(cmd_right),
        .cmd_shoot(cmd_shoot),
        .spawn_period(spawn_period),
        .fall_speed(fall_speed),
        .asteroid_ratio(asteroid_ratio),
        .player_dead(player_dead),
        .player_x(player_x),
        .enemy_active(invader_alive),
        .enemy_type(invader_type),
        .enemy_x(invader_x),
        .enemy_y(invader_y),
        .missile_active(active_missile),
        .missile_x(missile_x),
        .missile_y(missile_y),
        .score_bcd(score_bcd)
    );

endmodule