`timescale 1ns / 1ps
// read onlyh sprite memory, loaded in from .mem file
// data comes out one clock cycle after the address goes in.


module read_sprite_mem #(
    parameter int DEPTH = 1024,
    parameter int WIDTH = 12, // bits per pixel
    parameter MEM_FILE = ""
)(
        input logic clk,
        input logic [$clog2(DEPTH)-1:0] addr,
        output logic [WIDTH-1:0] data
    );
    
    logic [WIDTH-1:0] mem [0:DEPTH-1];
    initial $readmemh(MEM_FILE, mem);
    
    always_ff @(posedge clk) data <= mem[addr];
endmodule
