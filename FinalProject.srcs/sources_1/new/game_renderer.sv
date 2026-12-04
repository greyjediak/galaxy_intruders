`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
/////////////////////////////////////////////////////
// tURNS GAME STATE INTO PIXELS
// STAGE 0: WHAT SPRITE BOX IS THE PIXEL IN, WHICH ROM ADDRESS
// STAGE 1: ROMS ANSWER ONE CLK LATER SO DELAY FLAGS ONE CLK
// STAGE 2; PICK THE FROM MOST NON TRANSPARENT LAYER
// missile -> rocket -> flame -> intruder -> scrolling backdrop

module game_renderer
import game_pkg::*;
#(
    parameter int ANIM_PERIOD = 8 // frames per animation step
)(
    input logic clk,
    input logic rst, // from vga controller, not game rst
    input logic [9:0] x, y,
    input logic video_on,
    input logic hsync_in, vsync_in,
    input logic frame_tick,
    input logic [9:0] player_x,
    input logic [N_ENEMY-1:0] enemy_active,
    input logic [N_ENEMY-1:0] enemy_type,
    input logic [N_ENEMY-1:0][9:0] enemy_x, enemy_y,
    input logic [N_MISSILE-1:0] missile_active,
    input logic [N_MISSILE-1:0][9:0] missile_x, missile_y,
    output logic[3:0] vgaRed, vgaGreen, vgaBlue,
    output logic Hsync, Vsync
    );
    
    /*  STAGE 0 */
    logic in_rocket, in_flame, in_missile, in_enemy, enemy_is_ast;
    logic [9:0]  rk_col, rk_row, fl_col, fl_row, en_col, en_row;
    logic [13:0] rk_addr, fl_addr, ast_addr;
    logic [12:0] al_addr;
    
    /*  STAGE 1 */
     logic [11:0] rk_data, fl_data, al_data, ast_data, star_data;
    read_sprite_mem #(.DEPTH(PLAYER_W*PLAYER_H),            
                        .MEM_FILE("rocket_blue.mem")
                        ) u_rk_rom (
                        .clk(clk), 
                        .addr(rk_addr),  
                        .data(rk_data)
    );
    read_sprite_mem #(.DEPTH(4*FLAME_W*FLAME_H),
                      .MEM_FILE("flame_4_frame.mem")
                      ) u_fl_rom (
                        .clk(clk), 
                        .addr(fl_addr),  
                        .data(fl_data)
    );
    read_sprite_mem #(.DEPTH(ALIEN_FRAMES*ENEMY_W*ENEMY_H), 
                      .MEM_FILE("alien1.mem")
    ) u_al_rom(
        .clk(clk), 
        .addr(al_addr),  
        .data(al_data)
   );
    
    // DRWA THE MR BACKGROUND
    scroll_background u_bg (.clk(clk), .rst(rst), .x(x), .y(y), .frame_tick(frame_tick), .rgb(star_data));
    read_sprite_mem #(.DEPTH(ASTEROID_FRAMES*ENEMY_W*ENEMY_H),   .MEM_FILE("asteroid.mem")) 
    /*  STAGE 2 */
    logic [11:0] en_data, rgb_next, rgb_reg;
    assign en_data = enemy_is_ast_d ? ast_data : al_data;
    
    assign vgaRed   = rgb_reg[11:8];
    assign vgaGreen = rgb_reg[7:4];
    assign vgaBlue  = rgb_reg[3:0];

endmodule
