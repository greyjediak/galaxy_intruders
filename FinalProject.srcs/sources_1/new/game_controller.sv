`timescale 1ns / 1ps

//Controller state logic for game FSMD
//States include IDLE, BUSY, DONE, then back to IDLE
//IDLE waits for cmd_start or similar button, then the difficulty switches are latched
//BUSY goes through frame ticks and datapath advances game steps
//DONE holds the final screen and score is output to the seg7 display, then goes back to IDLE

module game_controller (

);

endmodule