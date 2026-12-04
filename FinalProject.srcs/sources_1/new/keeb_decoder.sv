module keeb_decoder (
    input  logic clk, rst,
    input  logic [7:0] code,        // ps2_rx.data
    input  logic code_valid,        // ps2_rx.valid
    output logic kb_left, kb_right, // held levels
    output logic kb_shoot,           // 1-clk pulse per press
    output logic kb_enter,   // start
    output logic kb_reset
);
    logic is_ext, is_break, space_held, space_prev, game_rst, game_start;
    always_ff @(posedge clk) begin
        if (rst) begin
            {is_ext, is_break, kb_left, kb_right, space_held} <= '0;
        end else if (code_valid) begin
            if      (code == 8'hE0) is_ext   <= 1'b1;
            else if (code == 8'hF0) is_break <= 1'b1;
            else begin
                if ( is_ext && code == 8'h6B) kb_left    <= ~is_break;
                if ( is_ext && code == 8'h74) kb_right   <= ~is_break;
                if (!is_ext && code == 8'h29) space_held <= ~is_break;
                if (!is_ext && code == 8'h1B) game_rst <= ~is_break;
                if(!is_ext && code == 8'h0D) game_start <= ~is_break;
                is_ext <= 1'b0;  is_break <= 1'b0;   // code finished
            end
        end
    end
    always_ff @(posedge clk) space_prev <= rst ? 1'b0 : space_held;
    assign kb_shoot = space_held & ~space_prev;   // holding space = one shot, auto-repeat ignored
    
    // TODO; enable a reset when escape is pressed, start if not started
endmodule