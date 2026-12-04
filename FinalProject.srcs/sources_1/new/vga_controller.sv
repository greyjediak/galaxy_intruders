`timescale 1ns / 1ps
// VGA timing for 640x480 @ 60Hz on the Basys 100MHz clock
// 800 pixels/line * 525 lines/frame * 60 frames/s = ~25.2M pixels/s
// per vga_tim.jpg
// Adapted from https://github.com/BlagojeBlagojevic/vga_verilog/tree/main.
// Author's HF and HB were swapped from standard, so this code reflects
// standard convention, with vga_tim_corrected.jpg illustrating the correct behavior
module vga_controller(
        input logic clk,
        input logic rst,
        output logic hsync,
        output logic vsync,
        output logic video_on, // high insided the 640x480 area
        output logic pix_tick, // one clk cycle out of every 4
        output logic frame_tick, // one clk cycle per frame at start of line 480
        output logic [9:0] x, // 0-799 visilbe when < 640
        output logic [9:0] y //0-524 visible when < 480
    );
    
    // total horizontal width of screen
    parameter int HD = 640;//horziontal display area width
    parameter int HF = 16; // horizontal front porch width
    parameter int HB = 48; // horizontal back porch width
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
    logic v_sync_reg, v_sync_next;
    logic h_sync_reg, h_sync_next;
    
    // tick for pixels: 25MHz
    tick_generator #(.DIVISOR(4)) u_pix_tick (
        .clk(clk),
        .rst(rst),
        .tick(pix_tick)
    );
    
    always @(posedge clk)
        if(rst)begin
            v_count_reg <= '0;
            h_count_reg <= '0;
            v_sync_reg <= 1'b1; //active low
            h_sync_reg <= 1'b1; // active low, idle high
        end
        else begin
            v_count_reg <= v_count_next;
            h_count_reg <= h_count_next;
            v_sync_reg <= v_sync_next;
            h_sync_reg <= h_sync_next;
        end
        
        // combinational horizontal
        always_comb begin
            h_count_next = h_count_reg; //default hold
            if (pix_tick) begin
                if (h_count_reg == HMAX) h_count_next = '0; // end of horizontal scan
                else h_count_next = h_count_reg+1'b1;    
            end // end if (pix_tick) begin  
        end // end always_comb begin
        
        // combinational vertical counter logic
        always_comb begin
            v_count_next = v_count_reg;
            if (pix_tick) begin
                if (h_count_reg == HMAX) begin
                    if ((v_count_reg == VMAX)) v_count_next = 0;
                    else v_count_next = v_count_reg + 1'b1;
                end // end h_count_reg == HMAX
            end // end always_comb begin
        end
        
        // sync pulses low during retrace region
        assign h_sync_next = ~((h_count_reg >= HD+HF) && h_count_reg <= (HD+HF+HR-1));
        assign v_sync_next = ~((v_count_reg >= VD+VF) && (v_count_reg <= VD+VF+VR-1)); // lines 490-491
        assign video_on = (h_count_reg < HD) && (v_count_reg < VD);
        assign frame_tick = pix_tick && (h_count_reg == 0) && (v_count_reg == VD);
        
        // OUputs
        assign hsync = h_sync_reg;
        assign vsync = v_sync_reg;
        assign x = h_count_reg;
        assign y = v_count_reg;
    
endmodule
