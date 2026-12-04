`timescale 1ns / 1ps

module scroll_background #(
    parameter int SPEED = 1 // pixels the stars move down per frame (1 -> 60 pixels per second)
)(
    input  logic        clk,
    input  logic        rst,
    input  logic [9:0]  x,                  // pixel being drawn now, from vga_controller
    input  logic [9:0]  y,
    input  logic        frame_tick, 
    output logic [11:0] rgb
);
    // 6 bits = 0..63, the height of the tile which wraps around on its own
    logic [5:0] scroll;
    always_ff @(posedge clk) begin
        if (rst)             scroll <= '0;
        else if (frame_tick) scroll <= scroll + 6'(SPEED);
    end

    logic [5:0] tile_col, tile_row;
    assign tile_col = x[5:0];               // x mod 64
    assign tile_row = y[5:0] - scroll;      // (y - scroll) mod 64

        read_sprite_mem #(.DEPTH(64*64), .MEM_FILE("stars.mem")) u_star_rom (
        .clk  (clk),
        .addr ({tile_row, tile_col}),       // row * 64 + column
        .data (rgb)
    );
endmodule