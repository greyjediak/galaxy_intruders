`timescale 1ns / 1ps

//Datapath logic for the game states and advancements for the full FSMD
//screen is 640 x 480, coordinates are 10 bits wide
//**WIP** Needs filled in data
// The datapath and the renderer are the main visual controls for the game.
// game_pkg holds every sprite size plus sprite box rules.
// datapath holds movement, hit tracking, score, and alien death
// game renderer controls pixel color based on the game state


module game_datapath (
    input logic clk,
    input logic rst,
    input logic vga_rst,
    //Control signals
    input logic start_game,
    input logic step_en,    //Advance a game step

    //Player inputs
    input logic cmd_left,
    input logic cmd_right,
    input logic cmd_shoot,

    input logic [7:0] step_period,  //Configuration from input difficulty

    output logic player_dead,   //status signal to controller
    output logic [9:0] player_x,    //player movement, y does not change

    //TODO: overall grid size or change positions/movement areas
    output logic [31:0] invader_alive,  //1 bit per invader, 0 = dead 1 = alive
    output logic [9:0] invader_x,
    output logic [9:0] invader_y,
    output logic active_missile,
    output logic [9:0] missile_x,
    output logic [9:0] missile_y,
    output logic [15:0] score_bcd   //Four BCD digits for the seven segment score display
);

    localparam logic [9:0] SCREEN_W = 10'd640;
    localparam logic [9:0] SCREEN_H = 10'd480;

    localparam int POINTS_PER_KILL = 10; //assume each invader killed gives 10 points

    //local logic for frame counts and shoot timing
    logic [7:0] step_count;
    logic shoot_pending;

    //Next state values
    logic [9:0] player_x_next, invader_x_next, invader_y_next, missile_x_next, missile_y_next;
    logic [31:0] invader_alive_next;
    logic [15:0] score_bcd_next;
    logic [7:0] step_count_next;
    logic active_missile_next, player_dead_next;
    
    module game_renderer
#(
    parameter int ANIM_PERIOD = 8 // frames per animation step
)(
    .clk(clk),
    .rst(vga_rst), // from vga controller, not game rst
    .x(player_x), 
    .y(player_y),
    .video_on(video_on), // TODO
    .hsync_in(hsync_on), 
    .vsync_in(vsync_in),
    .frame_tick(frame_tick),
    .player_x(player_x),
    input logic [N_ENEMY-1:0] enemy_active,
    input logic [N_ENEMY-1:0] enemy_type,
    input logic [N_ENEMY-1:0][9:0] enemy_x, enemy_y,
    input logic [N_MISSILE-1:0] missile_active,
    input logic [N_MISSILE-1:0][9:0] missile_x, missile_y,
    output logic[3:0] vgaRed, vgaGreen, vgaBlue,
    output logic Hsync, Vsync
    );

    always_comb begin
        //Defaults
        player_x_next = player_x;
        invader_alive_next = invader_alive;
        invader_x_next = invader_x;
        invader_y_next = invader_y;
        step_count_next = step_count;
        active_missile_next = active_missile;
        missile_x_next = missile_x;
        missile_y_next = missile_y;
        score_bcd_next = score_bcd;
        player_dead_next = player_dead;


        //start

        if (step_en) begin
            //TODO: ship movement where it moves left and right by a value of speed per step
            //both pressed = do nothing, ship needs to remain inside the screen boundarues

            //TODO: missile movement where if active_missile, then move it up by missile speed and remove when leaving the screen boundary
            //if shoot_pending, start new missile at ship and allow one missile at a time (or two?)

            //TODO: hit detection, if the missile reaches a live invader, clear the invader's bit in invader_alive_next,
            //remove missile, add POINTS_PER_KILL to score_bcd_next

            //TODO: invaders, descending movement. every step_period frames, count with step_count, then move the formation down by Y

            //TODO: player_dead_next set when invaders reach the ship

            //TODO: when all invaders are dead, reset the formation and keep score, start another invader formation with increasing score 
            //until player dies or game is reset

        end
    end

    always_ff @(posedge clk) begin
        if (rst || start_game) begin
            player_x <= PLAYER_START_X;
            invader_alive <= '1;
            invader_x <= INV_START_X;
            invader_y <= INV_START_Y;
            step_count <= '0;
            active_missile <= 1'b0;
            missile_x <= '0;
            missile_y <= '0;
            score_bcd <= '0;
            player_dead <= 1'b0;
        end
        else begin
            player_x <= player_x_next;
            invader_alive <= invader_alive_next;
            invader_x <= invader_x_next;
            invader_y <= invader_y_next;
            step_count <= step_count_next;
            active_missile <= active_missile_next;
            missile_x <= missile_x_next;
            missile_y <= missile_y_next;
            score_bcd <= score_bcd_next;
            player_dead <= player_dead_next;
        end
    end

    //shoot pulse can occur between frames, so remember it until the next step
    always_ff @(posedge clk) begin
        if (rst || start_game)
            shoot_pending <= 1'b0;
        else if (cmd_shoot)
            shoot_pending <= 1'b1;
        else if (step_en)
            shoot_pending <= 1'b1;
    end


endmodule