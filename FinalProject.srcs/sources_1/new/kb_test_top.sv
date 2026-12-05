`timescale 1ns / 1ps
// Hardware test: monitor + keyboard + every sprite, with no game logic, difficulty, or score.
//   left/right arrows move the rocket, space fires a missile (no hits)
//   one alien and one asteroid sit still so both sprites and their animations can be checked
//   btnC = reset
// LEDs: led[0] = left held, led[1] = right held, led[2] flips on each space press,
//       led[3] = a PS/2 byte failed its start/parity/stop check, led[4] = a byte stalled mid-frame
//       (both stay lit until btnC), led[15:8] = last good scan code (e.g. 6B left, 74 right, 29 space)

module kb_test_top
    import game_pkg::*;
(
    input  logic        clk,
    input  logic        btnC,
    input  logic        PS2Clk, PS2Data,
    output logic [3:0]  vgaRed, vgaGreen, vgaBlue,
    output logic        Hsync, Vsync,
    output logic [15:0] led
);
    logic rst;
    assign rst = btnC;

    // VGA timing
    logic [9:0] x, y;
    logic       video_on, pix_tick, frame_tick, hsync_c, vsync_c;
    vga_controller u_vga (
        .clk(clk), .rst(rst), .hsync(hsync_c), .vsync(vsync_c), .video_on(video_on),
        .pix_tick(pix_tick), .frame_tick(frame_tick), .x(x), .y(y)
    );

    // keyboard
    logic       us_tick, ps2_data_s, ps2_clk_fall, kb_valid;
    logic [7:0] kb_code;
    logic       kb_left, kb_right, kb_shoot, kb_enter, kb_reset;
    tick_generator #(.DIVISOR(100)) u_us (.clk(clk), .rst(rst), .tick(us_tick));
    ps2_sync u_ps2_sync (
        .clk(clk), .rst(rst), .ps2_clk(PS2Clk), .ps2_data(PS2Data),
        .data_s(ps2_data_s), .clk_fall(ps2_clk_fall)
    );
    logic       kb_frame_err, kb_timeout, err_seen, timeout_seen;
    ps2_rx u_ps2_rx (
        .clk(clk), .rst(rst), .clk_fall(ps2_clk_fall), .data_s(ps2_data_s), .tick(us_tick),
        .data(kb_code), .valid(kb_valid), .frame_err(kb_frame_err), .timeout(kb_timeout)
    );
    // sticky receive-error flags: stay lit until btnC
    always_ff @(posedge clk) begin
        if (rst) begin
            err_seen     <= 1'b0;
            timeout_seen <= 1'b0;
        end else begin
            if (kb_frame_err) err_seen     <= 1'b1;
            if (kb_timeout)   timeout_seen <= 1'b1;
        end
    end
    keeb_decoder u_kb (
        .clk(clk), .rst(rst), .code(kb_code), .code_valid(kb_valid),
        .kb_left(kb_left), .kb_right(kb_right), .kb_shoot(kb_shoot),
        .kb_enter(kb_enter), .kb_reset(kb_reset)
    );

    // rocket and one missile, updated once per frame
    logic [9:0]                  player_x;
    logic [N_MISSILES-1:0]       missile_active;
    logic [N_MISSILES-1:0][9:0]  missile_x, missile_y;
    logic                        shoot_pending, shoot_led;

    always_ff @(posedge clk) begin
        if (rst) begin
            player_x       <= PLAYER_START_X;
            missile_active <= '0;
            missile_x      <= '0;
            missile_y      <= '0;
            shoot_pending  <= 1'b0;
            shoot_led      <= 1'b0;
        end else begin
            if (frame_tick) begin
                if (kb_left && !kb_right && player_x >= PLAYER_SPEED)
                    player_x <= player_x - PLAYER_SPEED;
                else if (kb_right && !kb_left && player_x + PLAYER_SPEED <= SCREEN_W - PLAYER_W)
                    player_x <= player_x + PLAYER_SPEED;

                if (missile_active[0]) begin
                    if (missile_y[0] < MISSILE_SPEED) missile_active[0] <= 1'b0;
                    else                              missile_y[0] <= missile_y[0] - MISSILE_SPEED;
                end else if (shoot_pending) begin
                    missile_active[0] <= 1'b1;
                    missile_x[0]      <= player_x + (PLAYER_W - MISSILE_W) / 2;
                    missile_y[0]      <= PLAYER_Y - MISSILE_H;
                end
                shoot_pending <= 1'b0;
            end
            if (kb_shoot) begin                // after the frame update so a press on a frame_tick isn't lost
                shoot_pending <= 1'b1;
                shoot_led     <= ~shoot_led;
            end
        end
    end

    // two still enemies: alien on the left, asteroid on the right
    logic [N_ENEMY-1:0]      enemy_active, enemy_type;
    logic [N_ENEMY-1:0][9:0] enemy_x, enemy_y;
    always_comb begin
        enemy_active = '0;  enemy_type = '0;  enemy_x = '0;  enemy_y = '0;
        enemy_active[0] = 1'b1;  enemy_type[0] = ALIEN;     enemy_x[0] = 10'd160;  enemy_y[0] = 10'd80;
        enemy_active[1] = 1'b1;  enemy_type[1] = ASTEROID;  enemy_x[1] = 10'd416;  enemy_y[1] = 10'd80;
    end

    game_renderer u_draw (
        .clk(clk), .rst(rst), .x(x), .y(y), .video_on(video_on),
        .hsync_in(hsync_c), .vsync_in(vsync_c), .frame_tick(frame_tick),
        .player_x(player_x),
        .enemy_active(enemy_active), .enemy_type(enemy_type), .enemy_x(enemy_x), .enemy_y(enemy_y),
        .missile_active(missile_active), .missile_x(missile_x), .missile_y(missile_y),
        .vgaRed(vgaRed), .vgaGreen(vgaGreen), .vgaBlue(vgaBlue), .Hsync(Hsync), .Vsync(Vsync)
    );

    assign led = {kb_code, 3'b0, timeout_seen, err_seen, shoot_led, kb_right, kb_left};
endmodule
