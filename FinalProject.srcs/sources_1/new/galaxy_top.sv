`timescale 1ns / 1ps
// Controls: arrows move, space shoots, enter starts, esc resets (or btnL/btnR/btnU/btnD/btnC)
// sw[1:0] = difficulty, read at start and every frame while playing

module galaxy_top
   import game_pkg::*;
    #(parameter bit ENABLE_KEYBOARD = 1'b1) //0 = baseline (buttons only), 1 = advanced (buttons + PS/2)
(
    input  logic        clk,
    input  logic        btnC, btnU, btnL, btnR, btnD,
    input  logic [15:0] sw,
    input  logic        PS2Clk, PS2Data,
    output logic [3:0]  vgaRed, vgaGreen, vgaBlue,
    output logic        Hsync, Vsync,
    output logic [15:0] led,
    output logic [6:0]  seg,
    output logic [3:0]  an,
    output logic        dp
);
    // power-on reset (btnC is the game reset, not this)
    logic [3:0] por = 4'hF;
    logic       rst;
    always_ff @(posedge clk) if (por != 0) por <= por - 1'b1;
    assign rst = (por != 0);

    // VGA timing
    logic [9:0] x, y;
    logic       video_on, pix_tick, frame_tick, hsync_c, vsync_c;
    vga_controller u_vga (
        .clk(clk), .rst(rst), .hsync(hsync_c), .vsync(vsync_c), .video_on(video_on),
        .pix_tick(pix_tick), .frame_tick(frame_tick), .x(x), .y(y)
    );

    // buttons
    logic btn_left, btn_right, btn_shoot, btn_start, btn_reset;
    button_input u_btn (
        .clk(clk), .rst(rst), .btnC(btnC), .btnU(btnU), .btnL(btnL), .btnR(btnR), .btnD(btnD),
        .cmd_left(btn_left), .cmd_right(btn_right), .cmd_shoot(btn_shoot),
        .cmd_start(btn_start), .cmd_reset(btn_reset)
    );

    // keyboard
    logic       us_tick, ps2_data_s, ps2_clk_fall, kb_valid;
    logic [7:0] kb_code;
    logic       kb_left, kb_right, kb_shoot, kb_enter, kb_reset;

    generate
        if (ENABLE_KEYBOARD) begin : g_kb
            tick_generator #(.DIVISOR(100)) u_us (.clk(clk), .rst(rst), .tick(us_tick));   // 1 us for the ps2_rx timeout
            ps2_sync u_ps2_sync (
                .clk(clk), .rst(rst), .ps2_clk(PS2Clk), .ps2_data(PS2Data),
                .data_s(ps2_data_s), .clk_fall(ps2_clk_fall)
            );
            ps2_rx u_ps2_rx (
                .clk(clk), .rst(rst), .clk_fall(ps2_clk_fall), .data_s(ps2_data_s), .tick(us_tick),
                .data(kb_code), .valid(kb_valid), .frame_err(), .timeout()
            );
            keeb_decoder u_kb (
                .clk(clk), .rst(rst), .code(kb_code), .code_valid(kb_valid),
                .kb_left(kb_left), .kb_right(kb_right), .kb_shoot(kb_shoot),
                .kb_enter(kb_enter), .kb_reset(kb_reset)
            );
        end else begin : g_no_kb
            //baseline: keyboard commands tied off so the game only sees buttons
            assign {kb_left, kb_right, kb_shoot, kb_enter, kb_reset} = '0;
            assign {us_tick, ps2_data_s, ps2_clk_fall, kb_valid} = '0;
            assign kb_code = '0;
        end
    endgenerate
    
    // game
    logic [9:0]                  player_x;
    logic [N_ENEMY-1:0]          invader_alive, invader_type;
    logic [N_ENEMY-1:0][9:0]     invader_x, invader_y;
    logic [N_MISSILES-1:0]       active_missile;
    logic [N_MISSILES-1:0][9:0]  missile_x, missile_y;
    logic [15:0]                 score_bcd;
    logic                        led_idle, led_busy, led_done;
    logic [1:0]                  diff_mode;

    game_fsmd u_game (
        .clk(clk), .rst(rst), .frame_tick(frame_tick), .sw_diff(sw[1:0]),
        .btn_left(btn_left), .btn_right(btn_right), .btn_shoot(btn_shoot),
        .btn_start(btn_start), .btn_reset(btn_reset),
        .kb_left(kb_left), .kb_right(kb_right), .kb_shoot(kb_shoot),
        .kb_start(kb_enter), .kb_reset(kb_reset),
        .player_x(player_x),
        .invader_alive(invader_alive), .invader_type(invader_type),
        .invader_x(invader_x), .invader_y(invader_y),
        .active_missile(active_missile), .missile_x(missile_x), .missile_y(missile_y),
        .score_bcd(score_bcd), .led_idle(led_idle), .led_busy(led_busy), .led_done(led_done),
        .diff_mode(diff_mode)
    );

    // picture
    game_renderer u_draw (
        .clk(clk), .rst(rst), .x(x), .y(y), .video_on(video_on),
        .hsync_in(hsync_c), .vsync_in(vsync_c), .frame_tick(frame_tick),
        .player_x(player_x),
        .enemy_active(invader_alive), .enemy_type(invader_type), .enemy_x(invader_x), .enemy_y(invader_y),
        .missile_active(active_missile), .missile_x(missile_x), .missile_y(missile_y),
        .vgaRed(vgaRed), .vgaGreen(vgaGreen), .vgaBlue(vgaBlue), .Hsync(Hsync), .Vsync(Vsync)
    );

    // score on the 7-seg, updates live as points are earned and holds on game over
    seg7_score u_score (
        .clk(clk), .rst(rst), .score_bcd(score_bcd), .display(led_busy | led_done),
        .seg(seg), .an(an), .dp(dp)
    );

    // LEDs: game state, held arrow keys, difficulty
    assign led = {diff_mode, 9'b0, kb_right, kb_left, led_done, led_busy, led_idle};
endmodule
