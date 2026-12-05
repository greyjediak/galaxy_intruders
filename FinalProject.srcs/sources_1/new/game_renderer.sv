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
    input logic [N_MISSILES-1:0] missile_active,
    input logic [N_MISSILES-1:0][9:0] missile_x, missile_y,
    output logic[3:0] vgaRed, vgaGreen, vgaBlue,
    output logic Hsync, Vsync
    );
    
    // animation counter
    logic [1:0] anim;                                  // 0..3
    logic [$clog2(ANIM_PERIOD+1)-1:0] anim_cnt;
    always_ff @(posedge clk) begin
        if (rst) begin
            anim <= '0;  anim_cnt <= '0;
        end else if (frame_tick) begin
            if (anim_cnt == ANIM_PERIOD - 1) begin anim_cnt <= '0; anim <= anim + 1'b1; end
            else                                   anim_cnt <= anim_cnt + 1'b1;
        end
    end
    
    /*  STAGE 0 box tests and ROM addresses*/
    logic in_rocket, in_flame, in_missile, in_enemy, enemy_is_ast;
    logic [9:0]  r_col, r_row, flame_col, flame_row, enemy_col, enemy_row;
    logic [13:0] r_addr, flame_addr, asteroid_addr, alien_addr;
    
    always_comb begin
        in_rocket = in_box(x, y, player_x, PLAYER_Y, PLAYER_W, PLAYER_H);
        r_col =  x - player_x;
        r_row = y - PLAYER_Y;
        r_addr = r_row * PLAYER_W + r_col; //row * 80 +col
        
        // flame inside rocket box position
        in_flame  = in_box(x, y, player_x + FLAME_DX, PLAYER_Y + FLAME_DY, FLAME_W, FLAME_H);
        flame_col    = x - player_x - FLAME_DX;
        flame_row    = y - PLAYER_Y - FLAME_DY;
        flame_addr   = {anim, flame_row[5:0], flame_col[5:0]};              // frame * 4096 + row * 64 + col
   
   
        // missiles
        in_missile = 1'b0;
        for (int i = 0; i < N_MISSILES; i++)
            if (missile_active[i] && in_box(x, y, missile_x[i], missile_y[i], MISSILE_W, MISSILE_H))
                in_missile = 1'b1;
        
        /// obstacles
        in_enemy = 1'b0; enemy_is_ast = 1'b0; enemy_col = '0; enemy_row = '0;
        for (int e = N_ENEMY - 1; e>=0; e--)
            if (enemy_active[e] && in_box(x,y, enemy_x[e], enemy_y[e], ENEMY_W, ENEMY_H)) begin
                in_enemy = 1'b1;
                enemy_is_ast = enemy_type[e];
                enemy_col = x - enemy_x[e];
                enemy_row = y - enemy_y[e];
             end
       alien_addr = {anim, enemy_row[5:0], enemy_col[5:0]}; // 4 frames
       asteroid_addr = {anim, enemy_row[5:0], enemy_col[5:0]}; // 4 frames
    end       
    /*  STAGE 1 */
    logic [11:0] r_data, fl_data, al_data, ast_data, star_data;
    // read in the rocket
    read_sprite_mem #(.DEPTH(PLAYER_W*PLAYER_H),            
                        .MEM_FILE("rocket_blue.mem")
                        ) u_rk_rom (
                        .clk(clk), 
                        .addr(r_addr),  
                        .data(r_data)
    );
    //read in four frame flame animation
    read_sprite_mem #(.DEPTH(4*FLAME_W*FLAME_H),
                      .MEM_FILE("flame_4_frame.mem")
                      ) u_fl_rom (
                        .clk(clk), 
                        .addr(flame_addr),
                        .data(fl_data)
    );
    // read in 2 frame alien animation
    read_sprite_mem #(.DEPTH(ALIEN_FRAMES*ENEMY_W*ENEMY_H), 
                      .MEM_FILE("alien1.mem")
    ) u_al_rom(
        .clk(clk), 
        .addr(alien_addr),
        .data(al_data)
   );
    read_sprite_mem #(.DEPTH(ASTEROID_FRAMES*ENEMY_W*ENEMY_H),
                      .MEM_FILE("asteroid.mem")
    ) u_ast_rom(
        .clk(clk),
        .addr(asteroid_addr),
        .data(ast_data)
   );
    
    // DRWA THE MR BACKGROUND
    scroll_background u_bg (.clk(clk), .rst(rst), .x(x), .y(y), .frame_tick(frame_tick), .rgb(star_data));
    
    // capture variables
    logic in_rocket_d, in_flame_d, in_missile_d, in_enemy_d, enemy_is_ast_d;
    logic video_on_d, hsync_d, vsync_d;
    
    always_ff @(posedge clk) begin
        in_rocket_d <= in_rocket;
        in_flame_d <= in_flame;
        in_missile_d <= in_missile;
        in_enemy_d <= in_enemy;
        enemy_is_ast_d <= enemy_is_ast;
        video_on_d <= video_on;
        hsync_d <= hsync_in;
        vsync_d <= vsync_in; 
    end
   
    /*  STAGE 2 */
    logic [11:0] en_data, rgb_next, rgb_reg;
    assign en_data = enemy_is_ast_d ? ast_data : al_data;
    
    always_comb begin
        if (!video_on_d) rgb_next = 12'h000;
        else if (in_missile_d)
            rgb_next =  MISSILE_COLOR;
            else if (in_rocket_d && r_data != TRANSPARENT) rgb_next = r_data;
            else if (in_flame_d && fl_data != TRANSPARENT) rgb_next = fl_data;
            else if (in_enemy_d && en_data != TRANSPARENT) rgb_next =  en_data;
            else rgb_next = star_data;
     end
     always_ff @(posedge clk) begin
        if (rst) rgb_reg <= 12'h000;
        else     rgb_reg <= rgb_next;
    end
    
    assign vgaRed   = rgb_reg[11:8];
    assign vgaGreen = rgb_reg[7:4];
    assign vgaBlue  = rgb_reg[3:0];
    
    assign Vsync = vsync_d;
    assign Hsync = hsync_d;

endmodule
