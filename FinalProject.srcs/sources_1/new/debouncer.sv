`timescale 1ns / 1ps

//Debouncer module for any button inputs, follows similar logic of tick/pulse generators 

module debouncer #(parameter int DEBOUNCE_CYCLES = 1_000_000) (
    input logic clk,
    input logic rst,   //Synchronous, active high
    input logic noisy, //Button input signal
    output logic debounced
    );

    //Set a local count parameter that if DEBOUNCE_CYCLES is less than or equal to 1,
    //COUNT_W is 1, otherwise COUNT_W is log_2(DEBOUNCE_CYCLES)
    localparam int COUNT_W = (DEBOUNCE_CYCLES <= 1) ? 1: $clog2(DEBOUNCE_CYCLES);
    
    // ASYNC_REG keeps synchronizer registers intact and physically close to resolve metastability
    (* ASYNC_REG = "TRUE" *) logic meta;
    (* ASYNC_REG = "TRUE" *) logic sync;
    logic state;
    logic [COUNT_W-1:0] count;  //Sets width of the counter for cycles

    always_ff @(posedge clk) begin
        if (rst) begin
            meta <= 1'b0;
            sync <= 1'b0;
            state <= 1'b0;
            count <= '0;
        end
        else begin
            meta <= noisy;
            sync <= meta;
            if (sync == state) begin
                count <= '0;
            end
            //Once sync settles at 1 for N cycles, state accepts new sync value and output changes once
            else if (count == (DEBOUNCE_CYCLES - 1)) begin
                state <= sync;
                count <= '0;
            end
            else begin
                count <= count + 1'b1;
            end
        end

    end

    //The output is updated when count == DEBOUNCE_CYCLES - 1
    assign debounced = state;

endmodule
