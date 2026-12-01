`timescale 1ns / 1ps
// This is the tick generator for the VGA monitor for now, but it's parameterized,
// use for other things if needed
module tick_generator #(
    parameter int DIVISOR = 100            // one tick every DIVISOR clock cycles
)(
    input  logic clk,
    input  logic rst,
    output logic tick
);
    logic [$clog2(DIVISOR)-1:0] count;

    always_ff @(posedge clk) begin
        if (rst || count == DIVISOR - 1) count <= '0;
        else                             count <= count + 1'b1;
    end

    assign tick = (count == DIVISOR - 1);  // high for 1 cycle out of every DIVISOR
endmodule