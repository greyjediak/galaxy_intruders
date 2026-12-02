`timescale 1ns / 1ps

//Datapath logic for the game states and advancements for the full FSMD
//screen is 640 x 480, coordinates are 10 bits wide
//**WIP** Needs filled in data

module game_datapath (
    input logic clk,
    input logic rst,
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

    //TODO: overall sprite sizes, screen etc. Placeholders given as courtesy of Claude
    localparam logic [9:0] PLAYER_W        = 10'd0;
    localparam logic [9:0] PLAYER_Y        = 10'd0;   //Ship y (constant)
    localparam logic [9:0] PLAYER_START_X  = 10'd0;
    localparam logic [9:0] PLAYER_SPEED    = 10'd0;   //Pixels per frame
    localparam logic [9:0] MISSILE_W       = 10'd0;
    localparam logic [9:0] MISSILE_H       = 10'd0;
    localparam logic [9:0] MISSILE_SPEED   = 10'd0;   //Pixels per frame
    localparam int         INV_COLS        = 0;       //Invaders per row (INV_COLS * INV_ROWS = 32)
    localparam int         INV_ROWS        = 0;
    localparam logic [9:0] INV_W           = 10'd0;   //Size of one invader cell
    localparam logic [9:0] INV_H           = 10'd0;
    localparam logic [9:0] INV_START_X     = 10'd0;   //Formation start position
    localparam logic [9:0] INV_START_Y     = 10'd0;
    localparam logic [9:0] INV_STEP_Y      = 10'd0;   //Pixels the invaders move down per invader step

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

    always_comb begin
        //Defaults
        play_x_next = player_x;
        invader_alive_next = invader_alive;
        invader_x_next = invader_x;
        invader_y_next = invader_y;
        step_count_next = step_count;
        active_missile_next = active_missile;
        missile_x_next = missile_x;
        missile_y_next = missile_y;
        score_bcd_next = score_bcd;
        player_dead_next = player_dead;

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