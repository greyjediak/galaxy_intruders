`timescale 1ns / 1ps
// Shared numbers for the game logic and the renderer.
// Every position is the TOP-LEFT corner of a sprite's box, in screen pixels.

package game_pkg;
    localparam int SCREEN_W = 640;
    localparam int SCREEN_H = 480;
    localparam logic [11:0]TRANSPARENT = 12'hF0F; // magenta background, the greenscreen behind the sprites
    localparam logic [11:0] MISSILE_COLOR = 12'hFF4; // later want to integrate sprite missiles

    // Rocket: 80 x 160 box (the body fills the top 117 rows, the flame hangs below it)
    localparam int PLAYER_W       = 80;
    localparam int PLAYER_H       = 160;
    localparam int PLAYER_BODY_H  = 117;                          // hitbox height: body only, no flame
    localparam int PLAYER_Y       = SCREEN_H - PLAYER_H;          // 320: rocket sits on the bottom edge
    localparam int PLAYER_START_X = (SCREEN_W - PLAYER_W) / 2;    // 280: centred
    localparam int PLAYER_SPEED   = 4;                            // pixels per frame (240 per second)

    
    // Enemies: aliens and asteroids are both 64 x 64
    localparam int N_ENEMY = 8;                                   // enemy slots
    localparam int ENEMY_W = 64;
    localparam int ENEMY_H = 64;
    localparam logic ALIEN = 1'b0, ASTEROID = 1'b1;
    localparam int ALIEN_FRAMES = 4;
    localparam int ASTEROID_FRAMES = 4; // rotating ateroid from sprite sheet
    
    // Missiles: plain non aseprite rectangles 
    localparam int N_MISSILES     = 4;                             // missile slots
    localparam int MISSILE_W     = 4;
    localparam int MISSILE_H     = 12;
    localparam int MISSILE_SPEED = 8;                             // pixels per frame (480 per second)

    // flame placed insiide the rocket box
    localparam int FLAME_W = 64, FLAME_H = 64;
    localparam int FLAME_DX = 8, FLAME_DY = 96;
    localparam int PTS_ALIEN = 1;
    localparam int PTS_ASTEROID = 2;
    
    //localparam int POINTS_PER_KILL = 10;
    
    // figure out is point inside the box whose top left corner is bx, by
    function automatic logic in_box(input logic [9:0] point_x, point_y, box_x, box_y, input int w, h);
        // x has to be in the box and inside the parameters of the width and box, same with y,
        return (point_x >= box_x) && (point_x < box_x + w) && (point_y >= box_y) && (point_y < box_y +h);
    endfunction
    
    /*  BOX OVERLAP LOGIC   */
    function automatic logic boxes_overlap(
        input logic [9:0] ax, ay, 
        input int aw, ah,
        input logic [9:0] box_x, box_y,
        input int box_w, box_h
    );
    return (ax < box_x + box_w) && (box_x < ax + aw) && (ay < box_y +box_h) && (box_y < ay + ah);
    endfunction
    
    //Adds n tens to the 4-digit BCD score, where one alien kill = 10 pts. carries ripple tens, hundreds, thousands 
    function automatic logic [15:0] bcd_add_tens(input logic [15:0] s, input int n);
        int tens, hundreds, thousands;
        tens = s[7:4] + n;
        hundreds = s[11:8];
        thousands = s[15:12];

        if (tens > 9) begin
            tens -= 10;
            hundreds++;
        end
        if (hundreds > 9) begin
            hundreds -= 10;
            thousands++;
        end
        if (thousands > 9) 
            return 16'h9990;
        
        return {4'(thousands), 4'(hundreds), 4'(tens), s[3:0]};
    endfunction

endpackage