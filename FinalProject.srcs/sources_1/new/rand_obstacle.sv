`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 12/03/2026 11:54:50 PM
// Design Name: 
// Module Name: rand_obstacle
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module rand_obstacle#(
    parameter logic [15:0] SEED = 16'h1111
)(
    input logic clk,
    input logic rst,
    output logic [15:0] random
    );
    
    always_ff @(posedge clk) begin
        if (rst) random <= SEED;
        // shift left new bit 
        else random <= {random[14:0], random[15] ^ random[13] ^ random[12] ^ random[10]};
        end
endmodule
