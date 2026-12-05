`timescale 1ns / 1ps

//Controller state logic for game FSMD
//States include IDLE, BUSY, DONE, then back to IDLE
//IDLE waits for cmd_start or similar button, then the difficulty switches are latched
//BUSY goes through frame ticks and datapath advances game steps
//DONE holds the final screen and score is output to the seg7 display, then goes back to IDLE
//**WIP** Make sure it follows states and expected logic properly

module game_controller (
    input logic clk,
    input logic rst,
    input logic frame_tick, //one clock pulse per video frame, vga controller
    input logic cmd_start,  //button or keyboard input
    input logic cmd_reset,
    input logic player_dead,    //status from datapath

    output logic start_game,
    output logic capture_configuration, 
    output logic step_en,   //advance datapath

    output logic led_idle,
    output logic led_busy,
    output logic led_done   //drive display on the seg7 display
);

    typedef enum logic [1:0] {
        IDLE,
        BUSY,
        DONE
    } state_t;
    state_t state, next_state;

    always_ff @(posedge clk) begin
        if (rst) begin
            state <= IDLE;
        end
        else begin
            state <= next_state;
        end
    end

    //Next state logic
    always_comb begin
        next_state = state;

        case (state)
            IDLE: begin
                if (cmd_start)
                    next_state = BUSY;
            end
            BUSY: begin
                if (cmd_reset)
                    next_state = IDLE;
                else if (player_dead)
                    next_state = DONE;
            end
            DONE: begin
                if (cmd_start || cmd_reset)
                    next_state = IDLE;
            end
            default:
                next_state = IDLE;
        endcase
    end

    //Output signal logic
    always_comb begin
        start_game = 1'b0;
        capture_configuration = 1'b0;
        step_en = 1'b0;

        case (state)
            IDLE: begin
                if (cmd_start) begin    //Clear datapath for next game, latch sw[1:0] for difficulty
                    start_game = 1'b1;
                    capture_configuration = 1'b1;
                end
            end
            BUSY: begin
                if (cmd_reset)
                    start_game = 1'b1; 
                else begin
                    step_en = frame_tick;   //game step per frame
                    capture_configuration = frame_tick;  //re-read sw[1:0] each frame so difficulty can change mid-game
                end
            end
            DONE: begin
                if (cmd_start || cmd_reset)
                    start_game = 1'b1;
            end
            default: ;
        endcase
    end

    //LEDs on for the state the game is in
    assign led_idle = (state == IDLE);
    assign led_busy = (state == BUSY);
    assign led_done = (state == DONE);

endmodule