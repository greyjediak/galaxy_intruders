`timescale 1ns / 1ps
module keeb_decoder (
    input  logic clk, rst,
    input  logic [7:0] code,        // ps2_rx.data
    input  logic code_valid,        // ps2_rx.valid
    output logic kb_left, kb_right, // held levels
    output logic kb_shoot,           // 1-clk pulse per press
    output logic kb_enter,   // start
    output logic kb_reset
);
    logic is_ext, is_break, space_held, space_prev, game_rst, game_start, rst_prev, start_prev;
    logic arrow_left, arrow_right, a_held, d_held;
    always_ff @(posedge clk) begin
        if (rst) begin
            {is_ext, is_break, arrow_left, arrow_right, a_held, d_held, space_held, game_rst, game_start} <= '0;
        end else if (code_valid) begin
            if      (code == 8'hE0) is_ext   <= 1'b1;
            else if (code == 8'hF0) is_break <= 1'b1;
            else begin
                if (code == 8'h6B || code == 8'h6A) arrow_left <= ~is_break;   // E0 6B arrow; this board's USB chip sends 6A
                if (code == 8'h74) arrow_right <= ~is_break;   // E0 74 arrow, or 74 if the E0 never arrives
                if (!is_ext && code == 8'h1C) a_held <= ~is_break;
                if (!is_ext && code == 8'h23) d_held <= ~is_break;
                if (!is_ext && code == 8'h29) space_held <= ~is_break;
                if (!is_ext && code == 8'h76) game_rst <= ~is_break;
                if(!is_ext && code == 8'h5A) game_start <= ~is_break;
                is_ext <= 1'b0;  is_break <= 1'b0;   // code finished
            end
        end
    end
    assign kb_left  = arrow_left  | a_held;    // left arrow or A
    assign kb_right = arrow_right | d_held;    // right arrow or D

    always_ff @(posedge clk) space_prev <= rst ? 1'b0 : space_held;
    assign kb_shoot = space_held & ~space_prev;   // holding space = one shot, auto-repeat ignored

    // enter and esc are also 1-clk pulses, so holding them can't skip through controller states
    always_ff @(posedge clk) begin
        if (rst) {rst_prev, start_prev} <= '0;
        else     {rst_prev, start_prev} <= {game_rst, game_start};
    end
    assign kb_reset = game_rst & ~rst_prev;
    assign kb_enter = game_start & ~start_prev;
endmodule
