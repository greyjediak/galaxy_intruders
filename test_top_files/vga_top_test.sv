`timescale 1ns / 1ps
// Hardware initial test for vga_controller
// visible screen shows one color, set by 12 switches
// sw[11:8] = red, sw[7:4] = green, sw[3:0] = blue
// adapted from https://github.com/BlagojeBlagojevic/vga_verilog/blob/main/top.v

module vga_top_test(
    input logic clk,
    input logic btnC,
    input logic [11:0] sw,
    output logic [3:0] vgaRed,
    output logic [3:0] vgaGreen,
    output logic [3:0] vgaBlue,
    output logic Hsync,
    output logic Vsync
    );
    
    logic rst;
    assign rst = btnC;
    logic video_on;
    logic pix_tick, frame_tick; // unused here, declared so they aren't implicit nets
    logic [9:0] x, y;           // unused here, must be 10 bits
    
    vga_controller u_vga (
        .clk(clk),
        .rst(rst),
        .hsync(Hsync),
        .vsync(Vsync),
        .video_on(video_on),
        .pix_tick(pix_tick),
        .frame_tick(frame_tick),
        .x(x),
        .y(y)
    );
    
    logic [11:0] rgb_reg;
    always_ff @(posedge clk) begin 
        if(rst) rgb_reg <= 12'h000;
        else rgb_reg <= video_on ? sw : 12'h000; // must be black outside 640x480
    end
    assign vgaRed = rgb_reg[11:8];
    assign vgaGreen = rgb_reg[7:4];
    assign vgaBlue = rgb_reg[3:0];
    
    
   
endmodule
