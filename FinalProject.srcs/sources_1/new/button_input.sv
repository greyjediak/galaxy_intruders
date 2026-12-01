`timescale 1ns / 1ps

//481 Baseline Requirement/simpler version for the 581 comparison extension
//Same command interface as the keyboard logic,
//Player input using the Basys3 buttons

//btnL = move left, btnR = move right, debounce levels are high when button is pressed and held
//btnU = shoot, btnD = start, btnC = reset, once per debounce press

module button_input #(parameter int DEBOUNCE_CYCLES = 1_000_000) (
    input logic clk,
    input logic rst,
    input logic btnC,
    input logic btnU,
    input logic btnL,
    input logic btnR,
    input logic btnD,
    output logic cmd_left,
    output logic cmd_right,
    output logic cmd_shoot,
    output logic cmd_start,
    output logic cmd_reset
);

    //Debounced button logic
    logic left_db, right_db, shoot_db, reset_db, start_db;
    logic shoot_prev, start_prev, reset_prev;

    debouncer #(.DEBOUNCE_CYCLES(DEBOUNCE_CYCLES)) u_dbL (
        .clk(clk), 
        .rst(rst), 
        .noisy(btnL), 
        .debounced(left_db)
    );

    debouncer #(.DEBOUNCE_CYCLES(DEBOUNCE_CYCLES)) u_dbR (
        .clk(clk), 
        .rst(rst), 
        .noisy(btnR), 
        .debounced(right_db)
    );

    debouncer #(.DEBOUNCE_CYCLES(DEBOUNCE_CYCLES)) u_dbU (
        .clk(clk), 
        .rst(rst), 
        .noisy(btnU), 
        .debounced(shoot_db)
    );

    debouncer #(.DEBOUNCE_CYCLES(DEBOUNCE_CYCLES)) u_dbD (
        .clk(clk), 
        .rst(rst), 
        .noisy(btnD), 
        .debounced(start_db)
    );

    debouncer #(.DEBOUNCE_CYCLES(DEBOUNCE_CYCLES)) u_dbC (
        .clk(clk), 
        .rst(rst), 
        .noisy(btnC), 
        .debounced(reset_db)
    );

    //Sequential block logic for determining the previous clock's debounced level
    //Checks the last clock edge to ensure a 0 to 1 edge behavior is detected for one pulse button inputs
    always_ff @(posedge clk) begin
        if (rst) begin
            shoot_prev <= 1'b0;
            start_prev <= 1'b0;
            reset_prev <= 1'b0;
        end
        else begin
            shoot_prev <= shoot_db;
            start_prev <= start_db;
            reset_prev <= reset_db;
        end
    end

    //Button inputs to move the rocket while pressed and held
    assign cmd_left = left_db;
    assign cmd_right = right_db;
    //Button inputs high for one clock cycle when debounced button goes from 0 to 1
    assign cmd_shoot = shoot_db & ~shoot_prev;
    assign cmd_reset = reset_db & ~reset_prev;
    assign cmd_start = start_db & ~start_prev;

endmodule