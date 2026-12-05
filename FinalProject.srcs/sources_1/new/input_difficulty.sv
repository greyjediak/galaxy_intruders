`timescale 1ns / 1ps

//runtime configuration using sw[1:0] to determine game difficulty
//the input switches are synchronized using 2 FFs as they occur outside of the Basys3 clock
//easy = aliens only, medium = aliens + asteroids, hard and extreme = more of each

module input_difficulty (
    input logic clk,
    input logic rst,    //active high synchronous reset
    input logic [1:0] sw_diff,  //Basys3 switches sw[1:0]
    input logic capture_configuration, //Capture switch configuration on game start and each frame while playing
    output logic [1:0] diff_mode,
    output logic [7:0] spawn_period, //frames between new enemies
    output logic [1:0] fall_speed,  //pixels each enemy falls per frame
    output logic [1:0] asteroid_ratio //asteroids out of every four spawns
);
    // ASYNC_REG keeps synchronizer registers intact and physically close to resolve metastability
    (* ASYNC_REG = "TRUE" *) logic [1:0] sw_meta, sw_sync;

    always_ff @(posedge clk) begin
        if (rst) begin
            sw_meta <= '0;
            sw_sync <= '0;
            diff_mode <= '0;
        end
        else begin
            sw_meta <= sw_diff;
            sw_sync <= sw_meta;
        if (capture_configuration)
            diff_mode <= sw_sync;
        end
    end

    // Game difficulty logic for each switch configuration
    always_comb begin
        case (diff_mode)
            // Easy: aliens only, 1 enemy per 1.5s 
            2'b00: begin spawn_period = 8'd90; fall_speed = 2'd1; asteroid_ratio = 2'd0; end
            // Medium/Normal: half aliens, half asteroids, 1 per 1s
            2'b01: begin spawn_period = 8'd60; fall_speed = 2'd1; asteroid_ratio = 2'd2; end
            // Hard: 1 per 0.67s, falls 2x faster
            2'b10: begin spawn_period = 8'd40; fall_speed = 2'd2; asteroid_ratio = 2'd2; end
            // Impossible mode, don't attempt if you care about not losing: 1 per 0.4s falls 3x faster
            2'b11: begin spawn_period = 8'd24;  fall_speed = 2'd3; asteroid_ratio = 2'd2; end
            default: begin spawn_period = 8'd60; fall_speed = 2'd1; asteroid_ratio = 2'd2; end
        endcase 
    end
endmodule 


