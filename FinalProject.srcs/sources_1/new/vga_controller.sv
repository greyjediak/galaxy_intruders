`timescale 1ns / 1ps
module vga_controller(
        input logic clk,
        input logic rst,
        input logic hsync,
        input logic vsync,
        output logic pix_tick,
        output logic [9:0] x,
        output logic [9:0] y
    );
    
    // total horizontal width of screen
    parameter int HD = 640;//horziontal display area width
    parameter int HF = 48; // horizontal front porch width
    parameter int HB = 16; // horizontal back porch width
    parameter int HR = 96; // horizaontal retrace width
    parameter int HMAX = HD+HF+HB+HR-1; // max value of horizontal counter = 799
    
    // total vertical length of screen allegedly is 525 pixels
    parameter int VD = 480;
    parameter int VF = 10;
    parameter int VB = 33; // vertical back porch length
    parameter int VR = 2; // vertical retrace length 
    parameter int VMAX = VD+VF+VB+VR-1;
    
    logic [9:0] v_count_reg, v_count_next;
    logic [9:0] h_count_reg, h_count_next;
    logic [9:0] v_sync_reg, h_sync_reg;
    logic [9:0] v_sync_next, h_sync_next;
    
    always @(posedge clk)
        if(rst)begin
            v_count_reg <= '0;
            h_count_reg <= '0;
            v_sync_reg <= 1'b1;
            h_sync_reg <= 1'b0;
        end
        else begin
            v_count_reg <= v_count_next;
            h_count_reg <= h_count_next;
            v_sync_reg <= v_sync_next;
            h_sync_reg <= h_sync_next;
        end
            
    
endmodule
