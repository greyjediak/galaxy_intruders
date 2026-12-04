`timescale 1ns / 1ps
// Shared numbers for the game logic and the renderer.
// Every position is the TOP-LEFT corner of a sprite's box, in screen pixels.

package game_pkg;
    localparam int SCREEN_W = 640;
    localparam int SCREEN_H = 480;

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

    // Missiles: plain rectangles, no artwork
    localparam int N_MISSILE     = 4;                             // missile slots
    localparam int MISSILE_W     = 4;
    localparam int MISSILE_H     = 12;
    localparam int MISSILE_SPEED = 8;                             // pixels per frame (480 per second)

    localparam int POINTS_PER_KILL = 10;
endpackage