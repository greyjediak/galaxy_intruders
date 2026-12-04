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
    localparam int ALIEN_FRAMES = 2;
    localparam int ASTEROID_FRAMES = 4; // rotating ateroid from sprite sheet
    
    // Missiles: plain non aseprite rectangles 
    localparam int N_MISSILE     = 4;                             // missile slots
    localparam int MISSILE_W     = 4;
    localparam int MISSILE_H     = 12;
    localparam int MISSILE_SPEED = 8;                             // pixels per frame (480 per second)

    localparam int PTS_ALIEN = 1;
    localparam int PTS_ASTEROID = 2;
    
    //localparam int POINTS_PER_KILL = 10;
    
    /*  BOX OVERLAP LOGIC   */
    function automatic logic boxes_overlap(
        input logic [9:0] ax, ay, 
        input int aw, input ah,
        input logic [9:0] bx, by,
        input int bw, bh);
    );
    return (ax < bx +bw) && (bx < ax + aw) && (ay < by +bh) && (by < ay + ah);
    endfunction
    
    // add score keeper?
endpackage