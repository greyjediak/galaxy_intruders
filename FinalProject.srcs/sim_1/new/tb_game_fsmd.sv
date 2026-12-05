`timescale 1ns / 1ps

/* Testbench for the game fsmd that integrates the datapath, controller, and difficulty logic
   

*/

module tb_game_fsmd;

    logic clk, rst, frame_tick;
    logic [1:0] sw_diff;
    logic btn_left, btn_right, btn_shoot, btn_start, btn_reset;
    logic kb_left, kb_right, kb_shoot, kb_start, kb_reset;
    logic [9:0] player_x, invader_x, invader_y, missile_x, missile_y;
    logic [31:0] invader_alice;
    logic active_missile;
    logic [15:0] score_bcd;
    logic led_idle, led_busy, led_done;
    logic [1:0] diff_mode;
    int errors = 0;

    localparam logic [9:0] expected_start_x = 10'd280;
    localparam logic [9:0] expected_max_x = 10'd560;
    localparam logic [9:0] expected_speed = 10'd4;

    localparam int left = 0, right = 1, shoot = 2, start = 3, reset = 4;

    game_fsmd dut ( //DUT instantiation
        .clk(clk), .rst(rst), .frame_tick(frame_tick), .sw_diff(sw_diff),
        .btn_left(btn_left), .btn_right(btn_right), .btn_shoot(btn_shoot),
        .btn_start(btn_start), .btn_reset(btn_reset),
        .kb_left(kb_left), .kb_right(kb_right), .kb_shoot(kb_shoot),
        .kb_start(kb_start), .kb_reset(kb_reset),
        .player_x(player_x), .invader_alive(invader_alive),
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

endmodule